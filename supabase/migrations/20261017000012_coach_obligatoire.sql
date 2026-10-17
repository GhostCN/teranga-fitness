-- Chaque cours est affecté à un coach (un compte avec le rôle coach) : il le voit dans
-- son espace et fait l'appel. Vérifié à la création, et à chaque changement de coach.
-- Exception : la suppression du compte d'un coach retire son nom des cours à venir
-- (anonymiser_profil), l'équipe en réaffecte alors un autre.

create or replace function public.verifier_coach_cours()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.coach_id is null then
    if tg_op = 'INSERT' then
      raise exception 'Choisissez le coach du cours « % »', new.titre;
    end if;
    return new;
  end if;
  if not exists (select 1 from profiles where id = new.coach_id and role = 'coach' and supprime_le is null) then
    raise exception 'Le coach choisi pour « % » n''est pas un compte coach actif', new.titre;
  end if;
  -- Nom affiché (planning, vitrine) toujours celui du compte
  select nom into new.coach from profiles where id = new.coach_id;
  return new;
end;
$$;

create trigger cours_coach_obligatoire
  before insert or update of coach_id on public.cours
  for each row execute function public.verifier_coach_cours();

create or replace function public.verifier_coach_modele()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.coach_id is null then
    if tg_op = 'INSERT' then
      raise exception 'Choisissez le coach du cours récurrent « % »', new.titre;
    end if;
    return new;
  end if;
  if not exists (select 1 from profiles where id = new.coach_id and role = 'coach' and supprime_le is null) then
    raise exception 'Le coach choisi pour « % » n''est pas un compte coach actif', new.titre;
  end if;
  return new;
end;
$$;

create trigger modele_coach_obligatoire
  before insert or update of coach_id on public.modeles_cours
  for each row execute function public.verifier_coach_modele();
