-- Notifications push (Firebase Cloud Messaging)
--
--   appareils      : jetons FCM des téléphones de chaque utilisateur
--   notifications  : file d'attente ; les déclencheurs et tâches planifiées y ajoutent des lignes,
--                    la fonction serveur « envoyer-notifications » les envoie (appelée chaque minute)
--   config_interne : adresse des fonctions et clé d'appel (invisible des utilisateurs)
--
-- Préférences par utilisateur (profil) :
--   notif_abonnement : formule activée, échéance dans 3 jours / demain
--   notif_cours      : rappel 1 h avant un cours réservé, cours annulé ou déplacé
--   notif_equipe     : accueil → demandes de formule ; coach → inscrits de demain

create extension if not exists pg_net with schema extensions;
create extension if not exists pg_cron;

alter table public.profiles
  add column notif_abonnement boolean not null default true,
  add column notif_cours boolean not null default true,
  add column notif_equipe boolean not null default true;
grant update (notif_abonnement, notif_cours, notif_equipe) on public.profiles to authenticated;

create table public.appareils (
  jeton       text primary key,
  membre_id   uuid not null references public.profiles on delete cascade,
  plateforme  text not null check (plateforme in ('android', 'ios', 'web')),
  vu_le       timestamptz not null default now()
);
create index appareils_membre_idx on public.appareils (membre_id);
alter table public.appareils enable row level security;
grant select, insert, update, delete on public.appareils to service_role;

create table public.notifications (
  id          bigint generated always as identity primary key,
  membre_id   uuid not null references public.profiles on delete cascade,
  titre       text not null,
  corps       text not null,
  type        text not null check (type in ('abonnement', 'cours', 'equipe')),
  lien        text,              -- écran à ouvrir au toucher
  cle         text unique,       -- évite d'envoyer deux fois le même rappel
  creee_le    timestamptz not null default now(),
  envoyee_le  timestamptz,
  tentatives  int not null default 0,
  erreur      text
);
create index notifications_attente_idx on public.notifications (creee_le) where envoyee_le is null;
alter table public.notifications enable row level security;
grant select, insert, update, delete on public.notifications to service_role;

create table public.config_interne (cle text primary key, valeur text not null);
alter table public.config_interne enable row level security;
revoke all on public.config_interne from anon, authenticated;
grant select on public.config_interne to service_role;

-- Le téléphone connecté enregistre (ou reprend) son jeton
create or replace function public.enregistrer_appareil(p_jeton text, p_plateforme text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Connexion requise'; end if;
  insert into appareils (jeton, membre_id, plateforme) values (p_jeton, auth.uid(), p_plateforme)
  on conflict (jeton) do update set membre_id = auth.uid(), plateforme = excluded.plateforme, vu_le = now();
end;
$$;

-- À la déconnexion : ce téléphone ne reçoit plus les notifications du compte
create or replace function public.retirer_appareil(p_jeton text)
returns void language sql security definer set search_path = public as $$
  delete from appareils where jeton = p_jeton and membre_id = auth.uid();
$$;
revoke execute on function public.enregistrer_appareil(text, text) from public, anon;
revoke execute on function public.retirer_appareil(text) from public, anon;
grant execute on function public.enregistrer_appareil(text, text) to authenticated;
grant execute on function public.retirer_appareil(text) to authenticated;

-- Ajoute une notification si l'utilisateur l'accepte et a au moins un téléphone enregistré
create or replace function public.notifier(
  p_membre uuid, p_type text, p_titre text, p_corps text, p_lien text default null, p_cle text default null
) returns void language plpgsql security definer set search_path = public as $$
begin
  if not exists (
    select 1 from profiles p
    where p.id = p_membre and p.supprime_le is null
      and case p_type when 'abonnement' then p.notif_abonnement
                      when 'cours' then p.notif_cours
                      else p.notif_equipe end
  ) then return; end if;
  if not exists (select 1 from appareils where membre_id = p_membre) then return; end if;
  insert into notifications (membre_id, type, titre, corps, lien, cle)
  values (p_membre, p_type, p_titre, p_corps, p_lien, p_cle)
  on conflict (cle) do nothing;
end;
$$;
revoke execute on function public.notifier(uuid, text, text, text, text, text) from public, anon, authenticated;

create or replace function public.date_fr(d date) returns text language sql immutable as $$
  select (array['lundi','mardi','mercredi','jeudi','vendredi','samedi','dimanche'])[extract(isodow from d)::int]
         || ' ' || extract(day from d)::int
         || ' ' || (array['janvier','février','mars','avril','mai','juin','juillet','août','septembre',
                          'octobre','novembre','décembre'])[extract(month from d)::int];
$$;

-- 1. Formule activée (encaissement)
create or replace function public.notif_abonnement_active()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  nom_formule text;
begin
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
create trigger abonnement_notifier after insert on public.abonnements
  for each row when (not new.annule) execute function public.notif_abonnement_active();

-- 2. Échéance dans 3 jours / demain (chaque matin), sans renouvellement déjà payé
create or replace function public.notifier_echeances()
returns void language plpgsql security definer set search_path = public as $$
declare
  r record;
begin
  for r in
    select a.membre_id, max(a.fin) as fin
    from abonnements a join profiles p on p.id = a.membre_id and p.role = 'membre'
    where not a.annule
    group by a.membre_id
    having max(a.fin) in (current_date + 1, current_date + 3)
  loop
    perform notifier(r.membre_id, 'abonnement',
      case when r.fin = current_date + 1 then 'Votre abonnement se termine demain'
           else 'Votre abonnement se termine dans 3 jours' end,
      'Renouvelez à l’accueil ou depuis l’app pour garder votre accès.',
      '/membre/carte', 'echeance:' || r.membre_id || ':' || r.fin || ':' || (r.fin - current_date));
  end loop;
end;
$$;

-- 3. Rappel 1 h avant un cours réservé (vérifié toutes les 15 min)
create or replace function public.notifier_rappels_cours()
returns void language plpgsql security definer set search_path = public as $$
declare
  r record;
begin
  for r in
    select c.id, c.titre, c.debut, c.coach, c.salle, res.membre_id
    from cours c join reservations res on res.cours_id = c.id
    where not c.annule and c.debut between now() + interval '45 minutes' and now() + interval '75 minutes'
  loop
    perform notifier(r.membre_id, 'cours',
      'Rappel : ' || r.titre || ' à ' || to_char(r.debut at time zone 'Africa/Dakar', 'HH24"h"MI'),
      concat_ws(' · ', 'Avec ' || r.coach, r.salle) || '. À tout à l’heure !',
      '/membre/planning', 'rappel:' || r.id || ':' || r.membre_id);
  end loop;
end;
$$;

-- 4. Cours annulé ou déplacé : chaque inscrit est prévenu
create or replace function public.notif_cours_modifie()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  r record;
  titre text;
  corps text;
begin
  if old.debut < now() then return new; end if;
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
create trigger cours_notifier after update of annule, debut on public.cours
  for each row execute function public.notif_cours_modifie();

-- 5. Coachs : résumé des cours du lendemain (chaque soir)
create or replace function public.notifier_coachs_demain()
returns void language plpgsql security definer set search_path = public as $$
declare
  r record;
begin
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

-- 6. Accueil : nouvelle demande de formule depuis l'app
create or replace function public.notif_demande_formule()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  r record;
  nom_membre text;
  nom_formule text;
begin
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
create trigger demande_notifier after insert or update of formule_id on public.demandes_formule
  for each row execute function public.notif_demande_formule();

-- Compte supprimé : plus aucun téléphone ni notification en attente
create or replace function public.purger_appareils_compte_supprime()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  delete from appareils where membre_id = new.id;
  delete from notifications where membre_id = new.id and envoyee_le is null;
  return new;
end;
$$;
create trigger profil_supprime_purge_appareils
  after update of supprime_le on public.profiles
  for each row when (new.supprime_le is not null and old.supprime_le is null)
  execute function public.purger_appareils_compte_supprime();

-- Appel de la fonction d'envoi, seulement s'il y a des notifications en attente
create or replace function public.declencher_envoi_notifications()
returns void language plpgsql security definer set search_path = public, extensions as $$
declare
  url text := (select valeur from config_interne where cle = 'url_fonctions');
  cle text := (select valeur from config_interne where cle = 'cle_notifications');
begin
  if url is null or cle is null then return; end if;
  if not exists (select 1 from notifications where envoyee_le is null and tentatives < 3) then return; end if;
  perform net.http_post(
    url := url || '/envoyer-notifications',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-cle-notifications', cle),
    body := '{}'::jsonb
  );
end;
$$;

-- Tâches planifiées (heure du serveur = UTC = heure de Dakar)
select cron.schedule('notifications-envoi', '* * * * *', 'select public.declencher_envoi_notifications()');
select cron.schedule('notifications-echeances', '0 9 * * *', 'select public.notifier_echeances()');
select cron.schedule('notifications-rappels-cours', '*/15 * * * *', 'select public.notifier_rappels_cours()');
select cron.schedule('notifications-coachs', '0 19 * * *', 'select public.notifier_coachs_demain()');
select cron.schedule('notifications-menage', '0 3 * * *',
  $$delete from public.notifications where creee_le < now() - interval '30 days'$$);
