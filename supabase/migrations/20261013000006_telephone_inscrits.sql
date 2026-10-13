-- =====================================================================
-- Téléphone : format unique (9 chiffres) et un seul compte par numéro,
-- pour permettre la connexion par numéro de téléphone (fonction « connexion »).
-- Inscrits d'un cours : le coach voit les noms, pas les téléphones.
-- =====================================================================

-- « +221 77 123 45 67 », « 221771234567 », « 77-123-45-67 » → « 771234567 »
create or replace function public.normaliser_telephone(p text)
returns text language sql immutable as $$
  select case
    when p is null then null
    when length(regexp_replace(p, '\D', '', 'g')) = 12 and regexp_replace(p, '\D', '', 'g') like '221%'
      then right(regexp_replace(p, '\D', '', 'g'), 9)
    else nullif(regexp_replace(p, '\D', '', 'g'), '')
  end;
$$;

update public.profiles set telephone = normaliser_telephone(telephone);

create or replace function public.profils_normaliser_telephone()
returns trigger language plpgsql as $$
begin
  new.telephone := normaliser_telephone(new.telephone);
  return new;
end;
$$;

create trigger profiles_telephone
  before insert or update of telephone on public.profiles
  for each row execute function public.profils_normaliser_telephone();

create unique index profiles_telephone_unique on public.profiles (telephone) where telephone is not null;

-- ---------------------------------------------------------------------
-- Inscrits d'un cours
-- ---------------------------------------------------------------------
drop policy "profil : coach voit ses inscrits" on public.profiles;

-- Équipe : nom et téléphone ; coach du cours : nom seulement
create or replace function public.inscrits_cours(p_cours uuid)
returns table (membre_id uuid, nom text, telephone text, present_at timestamptz)
language plpgsql stable security definer set search_path = public as $$
declare
  equipe boolean := is_staff();
begin
  if not equipe and not exists (select 1 from cours where id = p_cours and coach_id = auth.uid()) then
    raise exception 'Accès réservé à l''équipe et au coach du cours';
  end if;
  return query
    select r.membre_id, p.nom, case when equipe then p.telephone end, r.present_at
    from reservations r join profiles p on p.id = r.membre_id
    where r.cours_id = p_cours
    order by r.created_at;
end;
$$;

-- Le rôle de service (fonctions serveur) n'a plus de droits automatiques sur les tables
grant select, insert, update, delete on all tables in schema public to service_role;
alter default privileges in schema public grant select, insert, update, delete on tables to service_role;
