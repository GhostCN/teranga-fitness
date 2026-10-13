-- =====================================================================
-- Back-office et reporting
--   Rôle admin : formules, réglages, équipe, annulation de paiements
--   rapport_business() : indicateurs du tableau de bord (réservé aux admins)
-- =====================================================================

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and role = 'admin');
$$;

-- Formules et réglages : modifiables par les admins uniquement
drop policy "formules : équipe" on public.formules;
create policy "formules : admin" on public.formules for all using (is_admin()) with check (is_admin());

drop policy "réglages : équipe" on public.settings;
create policy "réglages : admin" on public.settings for update using (is_admin());

-- Une formule déjà vendue ne se supprime pas : on la désactive
revoke delete on public.formules from authenticated;

-- ---------------------------------------------------------------------
-- Équipe
-- ---------------------------------------------------------------------
create or replace function public.definir_role(p_membre uuid, p_role text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Réservé aux administrateurs'; end if;
  if p_role not in ('membre', 'staff', 'admin') then raise exception 'Rôle inconnu'; end if;
  if p_membre = auth.uid() and p_role <> 'admin' then
    raise exception 'Vous ne pouvez pas retirer vos propres droits d''administrateur';
  end if;
  update profiles set role = p_role where id = p_membre;
end;
$$;

-- ---------------------------------------------------------------------
-- Annulation d'un paiement saisi par erreur
-- ---------------------------------------------------------------------
alter table public.abonnements
  add column motif_annulation text,
  add column annule_par uuid references public.profiles,
  add column annule_le timestamptz;

create or replace function public.annuler_abonnement(p_abonnement uuid, p_motif text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Réservé aux administrateurs'; end if;
  if coalesce(trim(p_motif), '') = '' then raise exception 'Indiquez le motif de l''annulation'; end if;
  update abonnements
  set annule = true, motif_annulation = trim(p_motif), annule_par = auth.uid(), annule_le = now()
  where id = p_abonnement and not annule;
  if not found then raise exception 'Paiement introuvable ou déjà annulé'; end if;
end;
$$;

-- Les modifications directes passent désormais par la fonction ci-dessus
drop policy "abonnements : équipe modifie" on public.abonnements;
revoke update on public.abonnements from authenticated;

-- ---------------------------------------------------------------------
-- Reporting
-- ---------------------------------------------------------------------
create or replace function public.rapport_business(p_debut date, p_fin date)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  nb_jours int := p_fin - p_debut + 1;
  prec_debut date := p_debut - (p_fin - p_debut + 1);
  prec_fin date := p_debut - 1;
  r jsonb;
begin
  if not is_admin() then raise exception 'Réservé aux administrateurs'; end if;
  if p_fin < p_debut then raise exception 'Période invalide'; end if;

  with
  abos as (
    select a.*, f.nom as formule, f.duree_jours, f.prix as prix_formule
    from abonnements a join formules f on f.id = a.formule_id
    where not a.annule
  ),
  -- Paiements de la période et de la période précédente (date d'encaissement)
  paie as (select * from abos where created_at::date between p_debut and p_fin),
  paie_prec as (select * from abos where created_at::date between prec_debut and prec_fin),
  premiers as (select membre_id, min(created_at)::date as premier from abos group by membre_id),
  -- Renouvellement : un abonnement d'au moins 7 jours arrivé à échéance dans la période
  -- est renouvelé si le membre a repayé entre 30 jours avant et 7 jours après l'échéance
  echus as (
    select a.* from abos a
    where a.duree_jours >= 7 and a.fin between p_debut and least(p_fin, current_date - 1)
  ),
  renouv as (
    select e.id, exists (
      select 1 from abos b
      where b.membre_id = e.membre_id and b.id <> e.id and b.created_at > e.created_at
        and b.created_at::date between e.fin - 30 and e.fin + 7
    ) as renouvele
    from echus e
  ),
  entrees as (select * from passages where autorise and created_at::date between p_debut and p_fin),
  cours_p as (
    select c.*, count(r.membre_id) as inscrits, count(r.present_at) as presents
    from cours c left join reservations r on r.cours_id = c.id
    where not c.annule and c.debut::date between p_debut and p_fin
    group by c.id
  ),
  dernier_passage as (
    select membre_id, max(created_at) as dernier from passages where autorise group by membre_id
  ),
  fin_actuelle as (
    select membre_id, max(fin) as fin from abos where debut <= current_date group by membre_id
  )
  select jsonb_build_object(
    'periode', jsonb_build_object('debut', p_debut, 'fin', p_fin, 'jours', nb_jours),

    'kpis', jsonb_build_object(
      'ca',              (select coalesce(sum(montant), 0) from paie),
      'ca_prec',         (select coalesce(sum(montant), 0) from paie_prec),
      'paiements',       (select count(*) from paie),
      'paiements_prec',  (select count(*) from paie_prec),
      'nouveaux',        (select count(*) from premiers where premier between p_debut and p_fin),
      'nouveaux_prec',   (select count(*) from premiers where premier between prec_debut and prec_fin),
      'actifs',          (select count(distinct membre_id) from abos where current_date between debut and fin),
      'actifs_debut',    (select count(distinct membre_id) from abos where p_debut between debut and fin),
      'entrees',         (select count(*) from entrees),
      'entrees_prec',    (select count(*) from passages where autorise and created_at::date between prec_debut and prec_fin),
      'refus',           (select count(*) from passages where not autorise and created_at::date between p_debut and p_fin),
      'echus',           (select count(*) from renouv),
      'renouveles',      (select count(*) from renouv where renouvele),
      'cours',           (select count(*) from cours_p),
      'places',          (select coalesce(sum(capacite), 0) from cours_p),
      'inscriptions',    (select coalesce(sum(inscrits), 0) from cours_p),
      'presences',       (select coalesce(sum(presents), 0) from cours_p where debut < now()),
      'inscriptions_passees', (select coalesce(sum(inscrits), 0) from cours_p where debut < now())
    ),

    -- Chiffre d'affaires et entrées par jour
    'par_jour', (
      select jsonb_agg(jsonb_build_object(
        'jour', j::date,
        'ca', coalesce((select sum(montant) from paie where created_at::date = j::date), 0),
        'entrees', (select count(*) from entrees where created_at::date = j::date),
        'actifs', (select count(distinct membre_id) from abos where j::date between debut and fin)
      ) order by j)
      from generate_series(p_debut, p_fin, interval '1 day') j
    ),

    'par_formule', (
      select coalesce(jsonb_agg(x order by (x->>'ca')::bigint desc), '[]') from (
        select jsonb_build_object('nom', formule, 'ca', sum(montant), 'nb', count(*)) as x
        from paie group by formule
      ) t
    ),

    'par_moyen', (
      select coalesce(jsonb_agg(x), '[]') from (
        select jsonb_build_object('moyen', moyen_paiement, 'ca', sum(montant), 'nb', count(*)) as x
        from paie group by moyen_paiement order by sum(montant) desc
      ) t
    ),

    -- Affluence : jour de la semaine (1 = lundi) × heure
    'affluence', (
      select coalesce(jsonb_agg(jsonb_build_object('jour', d, 'heure', h, 'n', n)), '[]') from (
        select extract(isodow from created_at)::int as d, extract(hour from created_at)::int as h, count(*) as n
        from entrees group by 1, 2
      ) t
    ),

    'cours', (
      select coalesce(jsonb_agg(x order by (x->>'remplissage')::numeric desc), '[]') from (
        select jsonb_build_object(
          'titre', titre,
          'seances', count(*),
          'inscrits', sum(inscrits),
          'places', sum(capacite),
          'remplissage', round(sum(inscrits)::numeric / nullif(sum(capacite), 0), 3),
          'presence', round(sum(presents) filter (where debut < now())::numeric
                            / nullif(sum(inscrits) filter (where debut < now()), 0), 3)
        ) as x
        from cours_p group by titre
      ) t
    ),

    -- Revenu à sécuriser : abonnements qui expirent dans les 7 jours sans renouvellement payé
    'a_relancer', (
      select coalesce(jsonb_agg(x order by x->>'fin'), '[]') from (
        select jsonb_build_object(
          'id', p.id, 'nom', p.nom, 'telephone', p.telephone, 'numero', p.numero,
          'fin', fa.fin, 'formule', a.formule, 'prix', a.prix_formule
        ) as x
        from fin_actuelle fa
        join profiles p on p.id = fa.membre_id
        join lateral (select formule, prix_formule from abos where membre_id = fa.membre_id order by fin desc limit 1) a on true
        where fa.fin between current_date and current_date + 7
          and not exists (select 1 from abos b where b.membre_id = fa.membre_id and b.debut > current_date)
      ) t
    ),

    -- Membres actifs qui ne viennent plus (risque de départ)
    'a_risque', (
      select coalesce(jsonb_agg(x order by x->>'dernier' nulls first), '[]') from (
        select jsonb_build_object(
          'id', p.id, 'nom', p.nom, 'telephone', p.telephone, 'numero', p.numero,
          'fin', fa.fin, 'dernier', dp.dernier
        ) as x
        from fin_actuelle fa
        join profiles p on p.id = fa.membre_id
        left join dernier_passage dp on dp.membre_id = fa.membre_id
        where fa.fin >= current_date and coalesce(dp.dernier, '-infinity') < now() - interval '10 days'
        limit 50
      ) t
    ),

    -- Anciens membres partis récemment (60 derniers jours), à reconquérir
    'partis', (
      select coalesce(jsonb_agg(x order by x->>'fin' desc), '[]') from (
        select jsonb_build_object(
          'id', p.id, 'nom', p.nom, 'telephone', p.telephone, 'numero', p.numero,
          'fin', fa.fin, 'formule', a.formule, 'prix', a.prix_formule,
          'venu_depuis', exists (select 1 from passages ps where ps.membre_id = p.id and ps.created_at::date > fa.fin)
        ) as x
        from fin_actuelle fa
        join profiles p on p.id = fa.membre_id
        join lateral (select formule, prix_formule from abos where membre_id = fa.membre_id order by fin desc limit 1) a on true
        where fa.fin between current_date - 60 and current_date - 1
          and a.formule <> 'Séance'
        limit 50
      ) t
    ),

    'fideles', (
      select coalesce(jsonb_agg(x order by (x->>'visites')::int desc), '[]') from (
        select jsonb_build_object('id', p.id, 'nom', p.nom, 'numero', p.numero, 'visites', count(*)) as x
        from entrees e join profiles p on p.id = e.membre_id
        group by p.id order by count(*) desc limit 5
      ) t
    )
  ) into r;

  return r;
end;
$$;
