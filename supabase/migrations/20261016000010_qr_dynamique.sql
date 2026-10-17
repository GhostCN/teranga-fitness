-- QR d'accès dynamique et non partageable
--
-- Le QR affiché par l'application n'est plus le secret du membre (qr_token) mais un code
-- qui change toutes les 30 secondes :   TF1.<numero>.<pas>.<signature>
--   pas        = nombre de périodes de 30 s depuis 1970 (heure du serveur)
--   signature  = 16 premiers caractères hex de HMAC-SHA256(qr_token, "<numero>.<pas>")
-- Le téléphone le calcule seul (fonctionne hors connexion). Le serveur accepte le pas
-- courant et ses voisins (±1, soit environ une minute), une seule fois chacun.
-- Une capture d'écran partagée est donc inutilisable au bout d'une minute.
--
-- Anti-retour : un membre déjà entré ne peut pas réentrer avant settings.delai_reentree_min
-- (ex. un ami qui utiliserait le même compte pendant que le membre est dans la salle).

alter table public.profiles add column qr_dernier_pas bigint;
alter table public.passages add column mode text not null default 'qr' check (mode in ('qr', 'manuel'));
alter table public.settings add column delai_reentree_min integer not null default 120
  check (delai_reentree_min between 0 and 1440);

-- Heure du serveur : le téléphone corrige le décalage de sa propre horloge
create or replace function public.heure_serveur()
returns double precision language sql stable as $$
  select extract(epoch from clock_timestamp());
$$;
grant execute on function public.heure_serveur() to anon, authenticated;

-- Contrôle d'entrée commun au scan et à la saisie manuelle (non appelable directement)
create or replace function public.controler_entree(m public.profiles, p_mode text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  fin date;
  nom_formule text;
  ok boolean;
  motif text;
  seances int;
  derniere timestamptz;
  delai int;
begin
  -- Coachs et équipe : accès permanent, passage enregistré à part (hors statistiques membres)
  if m.role in ('coach', 'staff', 'admin') then
    insert into passages (membre_id, autorise, formule, equipe, scanne_par, mode)
    values (m.id, true, case m.role when 'coach' then 'Coach' else 'Équipe' end, true, auth.uid(), p_mode);
    return jsonb_build_object(
      'autorise', true, 'motif', null, 'membre_id', m.id, 'nom', m.nom, 'numero', m.numero,
      'telephone', m.telephone, 'fin', null, 'role', m.role,
      'formule', case m.role when 'coach' then 'Coach' else 'Équipe' end, 'seances_mois', 0
    );
  end if;

  fin := fin_abonnement(m.id);
  select f.nom into nom_formule
  from abonnements a join formules f on f.id = a.formule_id
  where a.membre_id = m.id and not a.annule and a.debut <= current_date
  order by a.fin desc limit 1;

  ok := fin is not null and fin >= current_date;
  motif := case when fin is null then 'Aucun abonnement'
                when not ok then 'Abonnement expiré le ' || to_char(fin, 'DD/MM/YYYY') end;

  -- Anti-retour, sur le scan uniquement : la saisie manuelle par l'accueil reste possible
  if ok and p_mode = 'qr' then
    select delai_reentree_min into delai from settings where id = 1;
    select max(created_at) into derniere from passages
    where membre_id = m.id and autorise and not equipe;
    if delai > 0 and derniere > now() - make_interval(mins => delai) then
      ok := false;
      motif := 'Déjà entré à ' || to_char(derniere at time zone 'Africa/Dakar', 'HH24:MI')
               || ' : compte utilisé deux fois ?';
    end if;
  end if;

  insert into passages (membre_id, autorise, motif, formule, scanne_par, mode)
  values (m.id, ok, motif, nom_formule, auth.uid(), p_mode);

  select count(*) into seances from passages
  where membre_id = m.id and autorise and created_at >= date_trunc('month', now());

  return jsonb_build_object(
    'autorise', ok, 'motif', motif, 'membre_id', m.id,
    'nom', m.nom, 'numero', m.numero, 'telephone', m.telephone,
    'fin', fin, 'formule', nom_formule, 'seances_mois', seances
  );
end;
$$;
revoke execute on function public.controler_entree(public.profiles, text) from public, anon, authenticated;

-- Scan d'un QR dynamique
drop function if exists public.valider_acces(uuid);
create or replace function public.valider_acces(p_token text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  parties text[];
  m profiles;
  pas bigint;
  pas_actuel bigint := floor(extract(epoch from clock_timestamp()) / 30);
  attendu text;
begin
  if not is_staff() then raise exception 'Réservé à l''équipe'; end if;

  parties := string_to_array(coalesce(p_token, ''), '.');
  if array_length(parties, 1) is distinct from 4 or parties[1] <> 'TF1' or parties[3] !~ '^\d{1,12}$' then
    insert into passages (autorise, motif, scanne_par) values (false, 'QR non reconnu', auth.uid());
    return jsonb_build_object('autorise', false, 'motif',
      case when p_token ~* '^[0-9a-f-]{36}$'
           then 'Ancien QR fixe : le membre doit mettre à jour l’application'
           else 'Ce QR code n’est pas une carte de membre' end);
  end if;

  pas := parties[3]::bigint;
  select * into m from profiles where numero = parties[2] and supprime_le is null;
  if found then
    attendu := left(encode(extensions.hmac(
      convert_to(m.numero || '.' || pas, 'UTF8'), convert_to(m.qr_token::text, 'UTF8'), 'sha256'), 'hex'), 16);
  end if;

  if not found or attendu is distinct from lower(parties[4]) then
    insert into passages (autorise, motif, scanne_par) values (false, 'QR invalide', auth.uid());
    return jsonb_build_object('autorise', false, 'motif', 'QR code invalide');
  end if;

  if pas < pas_actuel - 1 or pas > pas_actuel + 1 then
    insert into passages (membre_id, autorise, motif, scanne_par) values (m.id, false, 'QR expiré', auth.uid());
    return jsonb_build_object('autorise', false, 'motif',
      'QR expiré : capture d’écran ou heure du téléphone incorrecte. Demandez au membre d’ouvrir sa carte dans l’application.',
      'membre_id', m.id, 'nom', m.nom, 'numero', m.numero, 'telephone', m.telephone);
  end if;

  -- Usage unique : un code (ou un code plus ancien) déjà scanné est refusé
  update profiles set qr_dernier_pas = pas
  where id = m.id and (qr_dernier_pas is null or qr_dernier_pas < pas);
  if not found then
    insert into passages (membre_id, autorise, motif, scanne_par) values (m.id, false, 'QR déjà utilisé', auth.uid());
    return jsonb_build_object('autorise', false, 'motif',
      'QR déjà utilisé : demandez au membre d’attendre le code suivant (30 s max).',
      'membre_id', m.id, 'nom', m.nom, 'numero', m.numero, 'telephone', m.telephone);
  end if;

  return controler_entree(m, 'qr');
end;
$$;
revoke execute on function public.valider_acces(text) from public, anon;
grant execute on function public.valider_acces(text) to authenticated;

-- Saisie du numéro TF- par l'accueil (membre sans téléphone, téléphone déchargé…)
create or replace function public.valider_acces_numero(p_numero text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  m profiles;
begin
  if not is_staff() then raise exception 'Réservé à l''équipe'; end if;
  select * into m from profiles
  where numero = upper(case when p_numero ~* '^tf-' then p_numero else 'TF-' || p_numero end)
    and supprime_le is null;
  if not found then
    return jsonb_build_object('autorise', false, 'motif', 'Aucun adhérent avec ce numéro');
  end if;
  return controler_entree(m, 'manuel');
end;
$$;
revoke execute on function public.valider_acces_numero(text) from public, anon;
grant execute on function public.valider_acces_numero(text) to authenticated;

-- Changer son secret invalide aussi les codes déjà affichés
create or replace function public.regenerer_qr()
returns uuid language sql security definer set search_path = public as $$
  update profiles set qr_token = gen_random_uuid(), qr_dernier_pas = null where id = auth.uid() returning qr_token;
$$;
