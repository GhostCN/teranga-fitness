-- =====================================================================
-- Coachs et planning
--   Rôle coach : voit ses cours, leurs inscrits, et fait l'appel
--   Cours rattachés au compte du coach
--   Modèles hebdomadaires (cours récurrents) et génération des séances
-- =====================================================================

-- ---------------------------------------------------------------------
-- Rôle coach et fiche coach
-- ---------------------------------------------------------------------
alter table public.profiles drop constraint profiles_role_check;
alter table public.profiles
  add constraint profiles_role_check check (role in ('membre', 'coach', 'staff', 'admin')),
  add column specialite text check (char_length(specialite) <= 80),
  add column bio text check (char_length(bio) <= 400);

create or replace function public.is_coach()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and role = 'coach');
$$;

create or replace function public.definir_role(p_membre uuid, p_role text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Réservé aux administrateurs'; end if;
  if p_role not in ('membre', 'coach', 'staff', 'admin') then raise exception 'Rôle inconnu'; end if;
  if p_membre = auth.uid() and p_role <> 'admin' then
    raise exception 'Vous ne pouvez pas retirer vos propres droits d''administrateur';
  end if;
  update profiles set role = p_role where id = p_membre;
end;
$$;

create or replace function public.maj_fiche_coach(p_coach uuid, p_specialite text, p_bio text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Réservé aux administrateurs'; end if;
  update profiles
  set specialite = nullif(trim(p_specialite), ''), bio = nullif(trim(p_bio), '')
  where id = p_coach and role = 'coach';
  if not found then raise exception 'Ce compte n''est pas un coach'; end if;
end;
$$;

-- Coachs affichés sur la vitrine (lecture publique, sans téléphone ni e-mail)
create view public.coachs_publics with (security_invoker = false) as
  select id, nom, specialite, bio from profiles where role = 'coach' order by nom;
grant select on public.coachs_publics to anon, authenticated;

-- ---------------------------------------------------------------------
-- Cours rattachés à un coach et à un modèle hebdomadaire
-- ---------------------------------------------------------------------
create table public.modeles_cours (
  id           uuid primary key default gen_random_uuid(),
  titre        text not null check (char_length(titre) between 1 and 80),
  categorie    text not null default 'autre' check (categorie in ('cardio', 'musculation', 'combat', 'mobilite', 'autre')),
  coach_id     uuid references public.profiles on delete set null,
  salle        text,
  jour         int not null check (jour between 1 and 7),   -- 1 = lundi (ISO)
  heure        time not null,
  duree_min    int not null default 60 check (duree_min between 10 and 300),
  capacite     int not null default 20 check (capacite > 0),
  actif        boolean not null default true,
  created_at   timestamptz not null default now()
);

alter table public.cours
  add column coach_id uuid references public.profiles on delete set null,
  add column modele_id uuid references public.modeles_cours on delete set null;
create unique index cours_modele_debut_idx on public.cours (modele_id, debut) where modele_id is not null;
create index cours_coach_idx on public.cours (coach_id, debut);

-- Rattache les cours existants aux comptes coach portant le même prénom ou nom
update public.cours c set coach_id = p.id
from public.profiles p
where p.role = 'coach' and c.coach_id is null and c.coach is not null
  and (p.nom ilike c.coach || ' %' or p.nom ilike c.coach);

-- Le nom affiché vient du compte coach quand il existe
drop view public.planning;
create view public.planning with (security_invoker = false) as
  select c.id, c.titre, coalesce(p.nom, c.coach) as coach, c.coach_id, c.salle, c.categorie,
         c.debut, c.duree_min, c.capacite, c.modele_id,
         c.capacite - count(r.membre_id)::int as places_restantes
  from cours c
  left join profiles p on p.id = c.coach_id
  left join reservations r on r.cours_id = c.id
  where not c.annule and c.debut > now() - interval '1 hour'
  group by c.id, p.nom;
grant select on public.planning to anon, authenticated;

-- Génère les séances des modèles actifs sur une période (sans doublon)
create or replace function public.generer_planning(p_debut date, p_fin date)
returns int language plpgsql security definer set search_path = public as $$
declare
  n int;
begin
  if not is_admin() then raise exception 'Réservé aux administrateurs'; end if;
  if p_fin < p_debut or p_fin - p_debut > 120 then raise exception 'Période invalide (4 mois maximum)'; end if;

  insert into cours (titre, coach, coach_id, salle, categorie, debut, duree_min, capacite, modele_id)
  select m.titre, p.nom, m.coach_id, m.salle, m.categorie,
         (j::date + m.heure)::timestamp at time zone 'Africa/Dakar', m.duree_min, m.capacite, m.id
  from modeles_cours m
  left join profiles p on p.id = m.coach_id
  cross join generate_series(greatest(p_debut, current_date), p_fin, interval '1 day') j
  where m.actif and extract(isodow from j) = m.jour
    and (j::date + m.heure)::timestamp at time zone 'Africa/Dakar' > now()
  on conflict (modele_id, debut) where modele_id is not null do nothing;

  get diagnostics n = row_count;
  return n;
end;
$$;

-- ---------------------------------------------------------------------
-- Sécurité
-- ---------------------------------------------------------------------
alter table public.modeles_cours enable row level security;
create policy "modèles : équipe lit" on public.modeles_cours for select using (is_staff());
create policy "modèles : admin" on public.modeles_cours for all using (is_admin()) with check (is_admin());
grant select, insert, update, delete on public.modeles_cours to authenticated;

-- Le coach voit les inscrits de ses cours et fait l'appel
create policy "réservations : coach lit" on public.reservations
  for select using (exists (select 1 from cours c where c.id = cours_id and c.coach_id = auth.uid()));
create policy "réservations : coach pointe" on public.reservations
  for update using (exists (select 1 from cours c where c.id = cours_id and c.coach_id = auth.uid()))
  with check (exists (select 1 from cours c where c.id = cours_id and c.coach_id = auth.uid()));

-- … et le nom des membres inscrits à ses cours
create policy "profil : coach voit ses inscrits" on public.profiles
  for select using (exists (
    select 1 from reservations r join cours c on c.id = r.cours_id
    where r.membre_id = profiles.id and c.coach_id = auth.uid()
  ));

-- ---------------------------------------------------------------------
-- Reporting : performance par coach
-- ---------------------------------------------------------------------
create or replace function public.rapport_coachs(p_debut date, p_fin date)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Réservé aux administrateurs'; end if;
  return (
    with cp as (
      select coalesce(c.coach_id::text, lower(coalesce(c.coach, ''))) as cle,
             coalesce(p.nom, c.coach, 'Sans coach') as nom,
             c.capacite, c.debut,
             (select count(*) from reservations r where r.cours_id = c.id) as inscrits,
             (select count(r.present_at) from reservations r where r.cours_id = c.id) as presents
      from cours c left join profiles p on p.id = c.coach_id
      where not c.annule and c.debut::date between p_debut and p_fin
    )
    select coalesce(jsonb_agg(jsonb_build_object(
             'coach', nom, 'seances', seances, 'inscrits', inscrits, 'places', places,
             'presents', presents, 'inscrits_passes', inscrits_passes) order by seances desc), '[]')
    from (
      select cle, max(nom) as nom, count(*) as seances, sum(inscrits) as inscrits, sum(capacite) as places,
             coalesce(sum(presents) filter (where debut < now()), 0) as presents,
             coalesce(sum(inscrits) filter (where debut < now()), 0) as inscrits_passes
      from cp group by cle
    ) t
  );
end;
$$;
