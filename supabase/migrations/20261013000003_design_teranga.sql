-- =====================================================================
-- Ajouts pour le design Teranga Fitness
--   Numéro d'adhérent, catégories de cours, appel des inscrits,
--   capacité de la salle, coachs et liens de paiement affichés dans l'app
-- =====================================================================

-- Numéro d'adhérent lisible (TF-1001, TF-1002…)
create sequence public.numero_adherent_seq start 1001;
alter table public.profiles
  add column numero text unique default 'TF-' || nextval('public.numero_adherent_seq');
update public.profiles set numero = 'TF-' || nextval('public.numero_adherent_seq') where numero is null;
alter table public.profiles alter column numero set not null;

-- Catégorie des cours (filtres du planning)
alter table public.cours
  add column categorie text not null default 'autre'
  check (categorie in ('cardio', 'musculation', 'combat', 'mobilite', 'autre'));

update public.cours set categorie = case
  when titre ilike '%boxe%' then 'combat'
  when titre ilike '%muscu%' then 'musculation'
  when titre ilike any (array['%zumba%', '%cardio%', '%hiit%', '%cross%']) then 'cardio'
  else 'autre' end;

-- Appel : l'équipe pointe les inscrits présents
alter table public.reservations add column present_at timestamptz;

grant update (present_at) on public.reservations to authenticated;
create policy "réservations : équipe pointe" on public.reservations
  for update using (is_staff()) with check (is_staff());

-- Le planning expose la catégorie
drop view public.planning;
create view public.planning with (security_invoker = false) as
  select c.id, c.titre, c.coach, c.salle, c.categorie, c.debut, c.duree_min, c.capacite,
         c.capacite - count(r.membre_id)::int as places_restantes
  from cours c
  left join reservations r on r.cours_id = c.id
  where not c.annule and c.debut > now() - interval '1 hour'
  group by c.id;
grant select on public.planning to anon, authenticated;

-- Réglages affichés sur la vitrine et l'accueil
alter table public.settings
  add column capacite     integer not null default 120 check (capacite > 0),
  add column coachs       jsonb   not null default '[
    {"nom": "Moussa Diop",   "specialite": "Force & Hyrox"},
    {"nom": "Fatou Ndiaye",  "specialite": "Cardio & Mobilité"},
    {"nom": "Ibrahima Sow",  "specialite": "Boxe"}
  ]'::jsonb,
  -- Lien marchand Wave (https://pay.wave.com/m/…) ; boutons masqués si vide
  add column lien_wave    text,
  add column code_om      text;

update public.settings set
  nom_salle = 'Teranga Fitness',
  slogan    = 'L’énergie de Dakar, la force en toi',
  whatsapp  = '221778204040',
  adresse   = 'Route des Almadies, Dakar',
  horaires  = '{"Lundi – Vendredi : 06:00 – 22:00", "Samedi – Dimanche : 08:00 – 20:00"}';

-- Le résultat du scan renvoie aussi la formule, le numéro et la fréquentation du mois
alter table public.passages add column formule text;

create or replace function public.valider_acces(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  m profiles;
  fin date;
  nom_formule text;
  ok boolean;
  motif text;
  seances int;
begin
  if not is_staff() then raise exception 'Réservé à l''équipe'; end if;

  select * into m from profiles where qr_token = p_token;
  if not found then
    insert into passages (autorise, motif, scanne_par) values (false, 'QR inconnu', auth.uid());
    return jsonb_build_object('autorise', false, 'motif', 'QR code inconnu');
  end if;

  fin := fin_abonnement(m.id);
  select f.nom into nom_formule
  from abonnements a join formules f on f.id = a.formule_id
  where a.membre_id = m.id and not a.annule and a.debut <= current_date
  order by a.fin desc limit 1;

  ok := fin is not null and fin >= current_date;
  motif := case when fin is null then 'Aucun abonnement'
                when not ok then 'Abonnement expiré le ' || to_char(fin, 'DD/MM/YYYY') end;

  insert into passages (membre_id, autorise, motif, formule, scanne_par)
  values (m.id, ok, motif, nom_formule, auth.uid());

  select count(*) into seances from passages
  where membre_id = m.id and autorise and created_at >= date_trunc('month', now());

  return jsonb_build_object(
    'autorise', ok, 'motif', motif, 'membre_id', m.id,
    'nom', m.nom, 'numero', m.numero, 'telephone', m.telephone,
    'fin', fin, 'formule', nom_formule, 'seances_mois', seances
  );
end;
$$;
