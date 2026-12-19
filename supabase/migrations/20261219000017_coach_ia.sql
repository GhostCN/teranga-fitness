-- Coach IA : programme d'entraînement personnalisé généré par Claude (Anthropic)
--
--   programmes_ia      : questionnaire du membre et programme généré (un seul actif par membre)
--   messages_coach_ia  : conversation avec le coach IA, rattachée au programme actif
--
-- Toutes les écritures passent par la fonction serveur « coach-ia » (clé de service) :
-- elle vérifie l'abonnement, applique les limites et appelle l'API Anthropic.
-- Le membre ne fait que lire ses propres lignes.
--
-- Accès : membres dont l'abonnement est en cours (et admins, pour tester).
-- Limites réglables : programmes par période de 7 jours, messages par jour.

alter table public.settings
  add column ia_programmes_semaine integer not null default 1 check (ia_programmes_semaine between 0 and 20),
  add column ia_messages_jour integer not null default 20 check (ia_messages_jour between 0 and 200);

create table public.programmes_ia (
  id             uuid primary key default gen_random_uuid(),
  membre_id      uuid not null references public.profiles on delete cascade,
  questionnaire  jsonb not null,
  programme      jsonb not null,
  actif          boolean not null default true,
  modele         text,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);
create index programmes_ia_membre_idx on public.programmes_ia (membre_id, created_at desc);
create unique index programmes_ia_un_actif on public.programmes_ia (membre_id) where actif;

create table public.messages_coach_ia (
  id            bigint generated always as identity primary key,
  membre_id     uuid not null references public.profiles on delete cascade,
  programme_id  uuid references public.programmes_ia on delete cascade,
  role          text not null check (role in ('user', 'assistant')),
  contenu       text not null check (char_length(contenu) <= 8000),
  created_at    timestamptz not null default now()
);
create index messages_coach_ia_membre_idx on public.messages_coach_ia (membre_id, created_at);

alter table public.programmes_ia enable row level security;
alter table public.messages_coach_ia enable row level security;

create policy "programmes IA : soi" on public.programmes_ia
  for select using (membre_id = auth.uid());
create policy "messages coach IA : soi" on public.messages_coach_ia
  for select using (membre_id = auth.uid());

grant select on public.programmes_ia, public.messages_coach_ia to authenticated;
grant select, insert, update, delete on public.programmes_ia, public.messages_coach_ia to service_role;

-- État du coach IA pour un membre : droit d'accès et quotas restants
create or replace function public.etat_coach_ia(p_membre uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  p profiles;
  s settings;
  fin date;
  autorise boolean;
  motif text;
  nb_prog int;
  plus_ancien timestamptz;
  nb_msg int;
begin
  select * into p from profiles where id = p_membre and supprime_le is null;
  if not found then
    return jsonb_build_object('autorise', false, 'motif', 'Compte introuvable');
  end if;
  select * into s from settings where id = 1;

  fin := fin_abonnement(p.id);
  autorise := p.role = 'admin' or (p.role = 'membre' and fin is not null and fin >= current_date);
  motif := case
    when autorise then null
    when p.role <> 'membre' then 'Le coach IA est réservé aux membres'
    when fin is null then 'Le coach IA est inclus avec un abonnement en cours'
    else 'Votre abonnement a expiré le ' || to_char(fin, 'DD/MM/YYYY') || ' : renouvelez-le pour retrouver le coach IA'
  end;

  select count(*), min(created_at) into nb_prog, plus_ancien
  from programmes_ia where membre_id = p.id and created_at > now() - interval '7 days';

  select count(*) into nb_msg
  from messages_coach_ia where membre_id = p.id and role = 'user' and created_at >= current_date;

  return jsonb_build_object(
    'autorise', autorise,
    'motif', motif,
    'programmes_restants', greatest(s.ia_programmes_semaine - nb_prog, 0),
    'prochain_programme', case when nb_prog >= s.ia_programmes_semaine then plus_ancien + interval '7 days' end,
    'messages_restants', greatest(s.ia_messages_jour - nb_msg, 0),
    'limite_programmes', s.ia_programmes_semaine,
    'limite_messages', s.ia_messages_jour
  );
end;
$$;
revoke execute on function public.etat_coach_ia(uuid) from public, anon, authenticated;
grant execute on function public.etat_coach_ia(uuid) to service_role;

-- Version appelable par l'application pour le membre connecté
create or replace function public.mon_coach_ia()
returns jsonb language sql stable security definer set search_path = public as $$
  select case when auth.uid() is null
    then jsonb_build_object('autorise', false, 'motif', 'Connexion requise')
    else etat_coach_ia(auth.uid()) end;
$$;
revoke execute on function public.mon_coach_ia() from public, anon;
grant execute on function public.mon_coach_ia() to authenticated;
