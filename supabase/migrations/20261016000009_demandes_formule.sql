-- Demande de changement de formule par le membre depuis l'application.
-- Une seule demande en attente par membre ; elle disparaît dès que l'équipe
-- encaisse un abonnement (quelle que soit la formule), ou si le membre l'annule.

create table public.demandes_formule (
  membre_id   uuid primary key references public.profiles on delete cascade,
  formule_id  uuid not null references public.formules on delete cascade,
  created_at  timestamptz not null default now()
);

alter table public.demandes_formule enable row level security;
create policy "demandes : soi ou équipe" on public.demandes_formule
  for select using (membre_id = auth.uid() or is_staff());

grant select on public.demandes_formule to authenticated;
grant select, insert, update, delete on public.demandes_formule to service_role;

-- Le membre choisit (ou remplace) la formule qu'il souhaite régler à l'accueil
create or replace function public.demander_formule(p_formule uuid)
returns public.demandes_formule
language plpgsql security definer set search_path = public as $$
declare
  d demandes_formule;
begin
  if auth.uid() is null then raise exception 'Connexion requise'; end if;
  if not exists (select 1 from profiles where id = auth.uid() and role = 'membre' and supprime_le is null) then
    raise exception 'Réservé aux membres';
  end if;
  if not exists (select 1 from formules where id = p_formule and actif) then
    raise exception 'Formule introuvable';
  end if;

  insert into demandes_formule (membre_id, formule_id) values (auth.uid(), p_formule)
  on conflict (membre_id) do update set formule_id = excluded.formule_id, created_at = now()
  returning * into d;
  return d;
end;
$$;

-- Le membre retire sa demande, ou l'équipe l'écarte
create or replace function public.annuler_demande_formule(p_membre uuid default null)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_membre is null or p_membre = auth.uid() then
    delete from demandes_formule where membre_id = auth.uid();
  elsif is_staff() then
    delete from demandes_formule where membre_id = p_membre;
  else
    raise exception 'Réservé à l''équipe';
  end if;
end;
$$;

revoke execute on function public.demander_formule(uuid) from public, anon;
revoke execute on function public.annuler_demande_formule(uuid) from public, anon;
grant execute on function public.demander_formule(uuid) to authenticated;
grant execute on function public.annuler_demande_formule(uuid) to authenticated;

-- L'encaissement traite la demande en attente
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

  delete from demandes_formule where membre_id = p_membre;
  return a;
end;
$$;

-- Compte supprimé : sa demande disparaît avec ses autres données
create or replace function public.purger_demande_compte_supprime()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  delete from demandes_formule where membre_id = new.id;
  return new;
end;
$$;

create trigger profil_supprime_purge_demande
  after update of supprime_le on public.profiles
  for each row when (new.supprime_le is not null and old.supprime_le is null)
  execute function public.purger_demande_compte_supprime();
