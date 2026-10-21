-- Réglages des notifications, modifiables par les administrateurs (back-office et app, Gestion)
create table public.reglages_notifications (
  id                    int primary key default 1 check (id = 1),
  abonnement_active     boolean not null default true,  -- formule activée
  echeance_active       boolean not null default true,  -- fin d'abonnement proche
  echeance_jours        int[] not null default '{3,1}' check (array_length(echeance_jours, 1) between 1 and 5
                          and 0 <= all(echeance_jours) and 30 >= all(echeance_jours)),
  echeance_heure        int not null default 9 check (echeance_heure between 0 and 23),
  rappel_cours_active   boolean not null default true,
  rappel_cours_minutes  int not null default 60 check (rappel_cours_minutes between 15 and 1440),
  cours_modifie_active  boolean not null default true,  -- cours annulé ou déplacé
  coach_resume_active   boolean not null default true,  -- cours du lendemain
  coach_resume_heure    int not null default 19 check (coach_resume_heure between 0 and 23),
  demande_formule_active boolean not null default true, -- accueil : demande depuis l'app
  updated_at            timestamptz not null default now()
);
insert into public.reglages_notifications default values;

alter table public.reglages_notifications enable row level security;
create policy "réglages notifications : admins" on public.reglages_notifications
  for all using (is_admin()) with check (is_admin());
grant select, update on public.reglages_notifications to authenticated;
grant select on public.reglages_notifications to service_role;

-- Statistiques pour l'écran de réglages
create or replace function public.statistiques_notifications()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Réservé aux administrateurs'; end if;
  return jsonb_build_object(
    'telephones', (select count(*) from appareils),
    'utilisateurs', (select count(distinct membre_id) from appareils),
    'envoyees_7j', (select count(*) from notifications where envoyee_le > now() - interval '7 days' and erreur is null),
    'en_attente', (select count(*) from notifications where envoyee_le is null and tentatives < 3),
    'echecs_7j', (select count(*) from notifications where creee_le > now() - interval '7 days' and tentatives >= 3),
    'par_type', (select coalesce(jsonb_object_agg(type, n), '{}') from (
      select type, count(*) as n from notifications
      where envoyee_le > now() - interval '30 days' and erreur is null group by type) t)
  );
end;
$$;
revoke execute on function public.statistiques_notifications() from public, anon;
grant execute on function public.statistiques_notifications() to authenticated;

create or replace function public.reglage_notif() returns public.reglages_notifications
language sql stable security definer set search_path = public as $$
  select * from reglages_notifications where id = 1;
$$;
revoke execute on function public.reglage_notif() from public, anon, authenticated;

-- 1. Formule activée
create or replace function public.notif_abonnement_active()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  nom_formule text;
begin
  if not (reglage_notif()).abonnement_active then return new; end if;
  select nom into nom_formule from formules where id = new.formule_id;
  perform notifier(new.membre_id, 'abonnement',
    'Formule ' || nom_formule || ' activée ✅',
    case when new.debut > current_date
         then 'Elle prendra le relais le ' || date_fr(new.debut) || ', jusqu’au ' || date_fr(new.fin) || '.'
         else 'Valable jusqu’au ' || date_fr(new.fin) || '. Bonne séance !' end,
    '/membre/carte', 'abonnement:' || new.id);
  return new;
end;
$$;

-- 2. Échéance : jours et heure réglables (tâche lancée chaque heure)
create or replace function public.notifier_echeances()
returns void language plpgsql security definer set search_path = public as $$
declare
  cfg reglages_notifications := reglage_notif();
  r record;
  j int;
begin
  if not cfg.echeance_active
     or extract(hour from now() at time zone 'Africa/Dakar')::int <> cfg.echeance_heure then return; end if;
  for r in
    select a.membre_id, max(a.fin) as fin
    from abonnements a join profiles p on p.id = a.membre_id and p.role = 'membre'
    where not a.annule
    group by a.membre_id
    having max(a.fin) - current_date = any(cfg.echeance_jours)
  loop
    j := r.fin - current_date;
    perform notifier(r.membre_id, 'abonnement',
      case j when 0 then 'Votre abonnement se termine aujourd’hui'
             when 1 then 'Votre abonnement se termine demain'
             else 'Votre abonnement se termine dans ' || j || ' jours' end,
      'Renouvelez à l’accueil ou depuis l’app pour garder votre accès.',
      '/membre/carte', 'echeance:' || r.membre_id || ':' || r.fin || ':' || j);
  end loop;
end;
$$;

-- 3. Rappel avant un cours réservé : délai réglable (tâche lancée toutes les 15 min)
create or replace function public.notifier_rappels_cours()
returns void language plpgsql security definer set search_path = public as $$
declare
  cfg reglages_notifications := reglage_notif();
  r record;
begin
  if not cfg.rappel_cours_active then return; end if;
  for r in
    select c.id, c.titre, c.debut, c.coach, c.salle, res.membre_id
    from cours c join reservations res on res.cours_id = c.id
    where not c.annule
      and c.debut > now()
      and c.debut <= now() + make_interval(mins => cfg.rappel_cours_minutes + 15)
      and c.debut > now() + make_interval(mins => cfg.rappel_cours_minutes - 15)
  loop
    perform notifier(r.membre_id, 'cours',
      'Rappel : ' || r.titre || ' à ' || to_char(r.debut at time zone 'Africa/Dakar', 'HH24"h"MI'),
      concat_ws(' · ', 'Avec ' || r.coach, r.salle) || '. À tout à l’heure !',
      '/membre/planning', 'rappel:' || r.id || ':' || r.membre_id);
  end loop;
end;
$$;

-- 4. Cours annulé ou déplacé
create or replace function public.notif_cours_modifie()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  r record;
  titre text;
  corps text;
begin
  if old.debut < now() or not (reglage_notif()).cours_modifie_active then return new; end if;
  if new.annule and not old.annule then
    titre := new.titre || ' du ' || date_fr((old.debut at time zone 'Africa/Dakar')::date) || ' est annulé';
    corps := 'Votre réservation est libérée. Consultez le planning pour choisir un autre cours.';
  elsif new.debut <> old.debut and not new.annule then
    titre := new.titre || ' : nouvel horaire';
    corps := 'Le cours a lieu ' || date_fr((new.debut at time zone 'Africa/Dakar')::date)
             || ' à ' || to_char(new.debut at time zone 'Africa/Dakar', 'HH24"h"MI') || '.';
  else
    return new;
  end if;
  for r in select membre_id from reservations where cours_id = new.id loop
    perform notifier(r.membre_id, 'cours', titre, corps, '/membre/planning',
                     'cours-modifie:' || new.id || ':' || r.membre_id || ':' || extract(epoch from now())::bigint);
  end loop;
  return new;
end;
$$;

-- 5. Coachs : résumé du lendemain, heure réglable (tâche lancée chaque heure)
create or replace function public.notifier_coachs_demain()
returns void language plpgsql security definer set search_path = public as $$
declare
  cfg reglages_notifications := reglage_notif();
  r record;
begin
  if not cfg.coach_resume_active
     or extract(hour from now() at time zone 'Africa/Dakar')::int <> cfg.coach_resume_heure then return; end if;
  for r in
    select c.coach_id,
           count(*) as nb_cours,
           sum((select count(*) from reservations res where res.cours_id = c.id)) as inscrits,
           string_agg(c.titre || ' ' || to_char(c.debut at time zone 'Africa/Dakar', 'HH24"h"MI'), ', '
                      order by c.debut) as liste
    from cours c
    where not c.annule and c.coach_id is not null
      and (c.debut at time zone 'Africa/Dakar')::date = current_date + 1
    group by c.coach_id
  loop
    perform notifier(r.coach_id, 'equipe',
      'Demain : ' || r.nb_cours || ' cours, ' || r.inscrits || ' inscrit' || case when r.inscrits > 1 then 's' else '' end,
      r.liste, '/coach/cours', 'coach-demain:' || r.coach_id || ':' || (current_date + 1));
  end loop;
end;
$$;

-- 6. Accueil : demande de formule
create or replace function public.notif_demande_formule()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  r record;
  nom_membre text;
  nom_formule text;
begin
  if not (reglage_notif()).demande_formule_active then return new; end if;
  select nom into nom_membre from profiles where id = new.membre_id;
  select nom into nom_formule from formules where id = new.formule_id;
  for r in select id from profiles where role in ('staff', 'admin') and supprime_le is null loop
    perform notifier(r.id, 'equipe', 'Nouvelle demande de formule',
      nom_membre || ' souhaite la formule ' || nom_formule || '.', '/staff/membres',
      'demande:' || new.membre_id || ':' || extract(epoch from new.created_at)::bigint || ':' || r.id);
  end loop;
  return new;
end;
$$;

-- Heures réglables : ces tâches passent chaque heure et vérifient l'heure choisie
select cron.schedule('notifications-echeances', '0 * * * *', 'select public.notifier_echeances()');
select cron.schedule('notifications-coachs', '0 * * * *', 'select public.notifier_coachs_demain()');
