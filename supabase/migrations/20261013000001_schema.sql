-- =====================================================================
-- Salle de sport : schéma complet
--   Profils (membres et équipe), formules, abonnements
--   Planning des cours collectifs avec réservation de places
--   Contrôle d'accès par QR code et historique des passages
--   Les écritures sensibles passent par des fonctions (RPC) vérifiées côté serveur
-- =====================================================================

-- ---------------------------------------------------------------------
-- Profils : un par compte, créé automatiquement à l'inscription
-- ---------------------------------------------------------------------
create table public.profiles (
  id          uuid primary key references auth.users on delete cascade,
  nom         text not null default '' check (char_length(nom) <= 120),
  telephone   text,
  role        text not null default 'membre' check (role in ('membre', 'staff', 'admin')),
  -- Jeton affiché dans le QR code du membre ; régénérable s'il a fuité
  qr_token    uuid not null unique default gen_random_uuid(),
  created_at  timestamptz not null default now()
);

create or replace function public.is_staff()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and role in ('staff', 'admin'));
$$;

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, nom, telephone)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'nom', ''),
    new.raw_user_meta_data ->> 'telephone'
  );
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Un membre ne peut modifier que son nom et son téléphone (droits par colonne).
-- Le rôle et le QR code ne changent que via l'éditeur SQL ou les fonctions ci-dessous.
revoke update on public.profiles from anon, authenticated;
grant update (nom, telephone) on public.profiles to authenticated;

-- ---------------------------------------------------------------------
-- Réglages de la salle (une seule ligne), affichés sur la vitrine
-- ---------------------------------------------------------------------
create table public.settings (
  id          int primary key default 1 check (id = 1),
  nom_salle   text not null default 'Dakar Fit',
  slogan      text not null default 'Ta salle, ton rythme.',
  whatsapp    text not null default '221770000000',
  adresse     text,
  horaires    text[] not null default '{"Lun – Ven : 6 h – 22 h", "Sam : 8 h – 20 h", "Dim : 9 h – 14 h"}',
  updated_at  timestamptz not null default now()
);
insert into public.settings default values;

-- ---------------------------------------------------------------------
-- Formules et abonnements
-- ---------------------------------------------------------------------
create table public.formules (
  id           uuid primary key default gen_random_uuid(),
  nom          text not null check (char_length(nom) between 1 and 80),
  description  text,
  duree_jours  integer not null check (duree_jours > 0),
  prix         integer not null check (prix >= 0),          -- en FCFA
  ordre        integer not null default 100,
  actif        boolean not null default true,
  created_at   timestamptz not null default now()
);

create table public.abonnements (
  id              uuid primary key default gen_random_uuid(),
  membre_id       uuid not null references public.profiles on delete cascade,
  formule_id      uuid not null references public.formules,
  debut           date not null,
  fin             date not null check (fin >= debut),
  montant         integer not null check (montant >= 0),
  moyen_paiement  text not null check (moyen_paiement in ('especes', 'wave', 'orange_money', 'carte')),
  annule          boolean not null default false,
  cree_par        uuid references public.profiles,
  created_at      timestamptz not null default now()
);
create index abonnements_membre_idx on public.abonnements (membre_id, fin desc);

-- Date de fin de l'abonnement en cours (null si aucun)
create or replace function public.fin_abonnement(p_membre uuid)
returns date language sql stable security definer set search_path = public as $$
  select max(fin) from abonnements
  where membre_id = p_membre and not annule and debut <= current_date;
$$;

-- L'équipe enregistre un paiement : le nouvel abonnement démarre
-- le lendemain de l'abonnement en cours, ou aujourd'hui s'il est expiré.
create or replace function public.enregistrer_abonnement(
  p_membre uuid, p_formule uuid, p_moyen text
) returns public.abonnements
language plpgsql security definer set search_path = public as $$
declare
  f formules;
  derniere_fin date;
  d date;
  a abonnements;
begin
  if not is_staff() then raise exception 'Réservé à l''équipe'; end if;

  select * into f from formules where id = p_formule and actif;
  if not found then raise exception 'Formule introuvable'; end if;

  select max(fin) into derniere_fin from abonnements where membre_id = p_membre and not annule;
  d := greatest(current_date, coalesce(derniere_fin + 1, current_date));

  insert into abonnements (membre_id, formule_id, debut, fin, montant, moyen_paiement, cree_par)
  values (p_membre, f.id, d, d + f.duree_jours - 1, f.prix, p_moyen, auth.uid())
  returning * into a;
  return a;
end;
$$;

-- ---------------------------------------------------------------------
-- Cours collectifs et réservations
-- ---------------------------------------------------------------------
create table public.cours (
  id          uuid primary key default gen_random_uuid(),
  titre       text not null check (char_length(titre) between 1 and 80),
  coach       text,
  salle       text,
  debut       timestamptz not null,
  duree_min   integer not null default 60 check (duree_min between 10 and 300),
  capacite    integer not null default 20 check (capacite > 0),
  annule      boolean not null default false,
  created_at  timestamptz not null default now()
);
create index cours_debut_idx on public.cours (debut);

create table public.reservations (
  cours_id    uuid not null references public.cours on delete cascade,
  membre_id   uuid not null references public.profiles on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (cours_id, membre_id)
);

-- Planning public avec le nombre de places restantes
create or replace view public.planning with (security_invoker = false) as
  select c.id, c.titre, c.coach, c.salle, c.debut, c.duree_min, c.capacite,
         c.capacite - count(r.membre_id)::int as places_restantes
  from cours c
  left join reservations r on r.cours_id = c.id
  where not c.annule and c.debut > now() - interval '1 hour'
  group by c.id;

create or replace function public.reserver_cours(p_cours uuid)
returns void language plpgsql security definer set search_path = public as $$
declare
  c cours;
  pris int;
begin
  if auth.uid() is null then raise exception 'Connexion requise'; end if;

  -- Verrou sur le cours : deux membres ne peuvent pas prendre la dernière place
  select * into c from cours where id = p_cours and not annule for update;
  if not found then raise exception 'Cours introuvable'; end if;
  if c.debut < now() then raise exception 'Ce cours a déjà commencé'; end if;

  if coalesce(fin_abonnement(auth.uid()), current_date - 1) < c.debut::date then
    raise exception 'Abonnement expiré à la date du cours';
  end if;

  select count(*) into pris from reservations where cours_id = p_cours;
  if pris >= c.capacite then raise exception 'Cours complet'; end if;

  insert into reservations (cours_id, membre_id) values (p_cours, auth.uid())
  on conflict do nothing;
end;
$$;

create or replace function public.annuler_reservation(p_cours uuid)
returns void language sql security definer set search_path = public as $$
  delete from reservations where cours_id = p_cours and membre_id = auth.uid();
$$;

-- ---------------------------------------------------------------------
-- Contrôle d'accès
-- ---------------------------------------------------------------------
create table public.passages (
  id          bigint generated always as identity primary key,
  membre_id   uuid references public.profiles on delete set null,
  autorise    boolean not null,
  motif       text,
  scanne_par  uuid references public.profiles,
  created_at  timestamptz not null default now()
);
create index passages_date_idx on public.passages (created_at desc);

-- Appelée par le scanner de l'accueil avec le contenu du QR code
create or replace function public.valider_acces(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  m profiles;
  fin date;
  ok boolean;
  motif text;
begin
  if not is_staff() then raise exception 'Réservé à l''équipe'; end if;

  select * into m from profiles where qr_token = p_token;
  if not found then
    insert into passages (autorise, motif, scanne_par) values (false, 'QR inconnu', auth.uid());
    return jsonb_build_object('autorise', false, 'motif', 'QR code inconnu');
  end if;

  fin := fin_abonnement(m.id);
  ok := fin is not null and fin >= current_date;
  motif := case when fin is null then 'Aucun abonnement'
                when not ok then 'Abonnement expiré le ' || to_char(fin, 'DD/MM/YYYY') end;

  insert into passages (membre_id, autorise, motif, scanne_par)
  values (m.id, ok, motif, auth.uid());

  return jsonb_build_object(
    'autorise', ok, 'motif', motif,
    'nom', m.nom, 'telephone', m.telephone, 'fin', fin
  );
end;
$$;

-- Le membre régénère son QR code (l'ancien devient invalide)
create or replace function public.regenerer_qr()
returns uuid language sql security definer set search_path = public as $$
  update profiles set qr_token = gen_random_uuid() where id = auth.uid() returning qr_token;
$$;

-- ---------------------------------------------------------------------
-- Sécurité (RLS)
-- ---------------------------------------------------------------------
alter table public.profiles     enable row level security;
alter table public.settings     enable row level security;
alter table public.formules     enable row level security;
alter table public.abonnements  enable row level security;
alter table public.cours        enable row level security;
alter table public.reservations enable row level security;
alter table public.passages     enable row level security;

create policy "profil : soi ou équipe" on public.profiles
  for select using (id = auth.uid() or is_staff());
create policy "profil : modifier soi ou équipe" on public.profiles
  for update using (id = auth.uid() or is_staff());

create policy "réglages : lecture publique" on public.settings for select using (true);
create policy "réglages : équipe" on public.settings for update using (is_staff());

create policy "formules : lecture publique" on public.formules for select using (actif or is_staff());
create policy "formules : équipe" on public.formules for all using (is_staff()) with check (is_staff());

create policy "abonnements : soi ou équipe" on public.abonnements
  for select using (membre_id = auth.uid() or is_staff());
create policy "abonnements : équipe modifie" on public.abonnements
  for update using (is_staff());

create policy "cours : lecture publique" on public.cours for select using (true);
create policy "cours : équipe" on public.cours for all using (is_staff()) with check (is_staff());

create policy "réservations : soi ou équipe" on public.reservations
  for select using (membre_id = auth.uid() or is_staff());

create policy "passages : soi ou équipe" on public.passages
  for select using (membre_id = auth.uid() or is_staff());

-- Droits d'accès via l'API (Supabase ne les accorde plus automatiquement) ;
-- les politiques RLS ci-dessus restreignent ensuite les lignes visibles.
grant select on public.settings, public.formules, public.cours, public.planning to anon, authenticated;
grant select on public.profiles, public.abonnements, public.reservations, public.passages to authenticated;
grant update on public.settings, public.abonnements to authenticated;
grant insert, update, delete on public.formules, public.cours to authenticated;
