-- Photo d'identification du membre, affichée à l'accueil après le scan.
-- Prise par l'équipe (et non par le membre) : on ne peut pas mettre la photo de quelqu'un d'autre.
-- Fichier privé photos/<id du membre>.jpg : lisible par l'équipe et par le membre lui-même.

alter table public.profiles add column photo_le timestamptz;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('photos', 'photos', false, 2097152, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

create policy "photos : équipe ou soi (lecture)" on storage.objects
  for select to authenticated
  using (bucket_id = 'photos' and (public.is_staff() or name = auth.uid()::text || '.jpg'));
create policy "photos : équipe (ajout)" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'photos' and public.is_staff());
create policy "photos : équipe (remplacement)" on storage.objects
  for update to authenticated
  using (bucket_id = 'photos' and public.is_staff())
  with check (bucket_id = 'photos' and public.is_staff());
create policy "photos : équipe (suppression)" on storage.objects
  for delete to authenticated
  using (bucket_id = 'photos' and public.is_staff());

-- Date de la photo (affichage et rafraîchissement du cache), mise à jour après l'envoi du fichier
create or replace function public.photo_enregistree(p_membre uuid, p_supprimee boolean default false)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not is_staff() then raise exception 'Réservé à l''équipe'; end if;
  update profiles set photo_le = case when p_supprimee then null else now() end where id = p_membre;
end;
$$;
revoke execute on function public.photo_enregistree(uuid, boolean) from public, anon;
grant execute on function public.photo_enregistree(uuid, boolean) to authenticated;

-- Le scan renvoie la date de la photo pour l'afficher sans requête inutile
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
  if m.role in ('coach', 'staff', 'admin') then
    insert into passages (membre_id, autorise, formule, equipe, scanne_par, mode)
    values (m.id, true, case m.role when 'coach' then 'Coach' else 'Équipe' end, true, auth.uid(), p_mode);
    return jsonb_build_object(
      'autorise', true, 'motif', null, 'membre_id', m.id, 'nom', m.nom, 'numero', m.numero,
      'telephone', m.telephone, 'fin', null, 'role', m.role, 'photo_le', m.photo_le,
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
    'nom', m.nom, 'numero', m.numero, 'telephone', m.telephone, 'photo_le', m.photo_le,
    'fin', fin, 'formule', nom_formule, 'seances_mois', seances
  );
end;
$$;
revoke execute on function public.controler_entree(public.profiles, text) from public, anon, authenticated;
