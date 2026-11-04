-- Réservation : la date du cours doit être couverte par un abonnement, y compris un abonnement
-- payé d'avance qui prend le relais plus tard (fin_abonnement ne voit que l'abonnement commencé,
-- ce qui bloquait un membre ayant renouvelé pour un cours après son échéance actuelle).
create or replace function public.reserver_cours(p_cours uuid)
returns void language plpgsql security definer set search_path = public as $$
declare
  c cours;
  pris int;
  jour date;
begin
  if auth.uid() is null then raise exception 'Connexion requise'; end if;

  -- Verrou sur le cours : deux membres ne peuvent pas prendre la dernière place
  select * into c from cours where id = p_cours and not annule for update;
  if not found then raise exception 'Cours introuvable'; end if;
  if c.debut < now() then raise exception 'Ce cours a déjà commencé'; end if;

  jour := (c.debut at time zone 'Africa/Dakar')::date;
  if not exists (select 1 from abonnements
                 where membre_id = auth.uid() and not annule and debut <= jour and fin >= jour) then
    raise exception 'Abonnement expiré à la date du cours';
  end if;

  select count(*) into pris from reservations where cours_id = p_cours;
  if pris >= c.capacite then raise exception 'Cours complet'; end if;

  insert into reservations (cours_id, membre_id) values (p_cours, auth.uid())
  on conflict do nothing;
end;
$$;
