-- =====================================================================
-- Données de démonstration : 6 mois d'activité (base LOCALE uniquement)
--   docker exec -i supabase_db_teranga-fitness psql -U postgres < supabase/dev/donnees_demo.sql
-- Crée ~160 membres fictifs, leurs abonnements, passages, cours et réservations.
-- =====================================================================
do $$
declare
  prenoms text[] := array['Awa','Moussa','Fatou','Ibrahima','Aminata','Cheikh','Mariama','Ousmane','Khady','Abdoulaye',
    'Ndeye','Mamadou','Coumba','Babacar','Astou','Modou','Seynabou','Pape','Rokhaya','Serigne','Aïssatou','Lamine',
    'Binta','Alioune','Dieynaba','Malick','Yacine','Saliou','Adja','El Hadji','Sokhna','Assane','Nafi','Omar'];
  noms text[] := array['Diop','Ndiaye','Fall','Sow','Ba','Diallo','Sarr','Gueye','Faye','Mbaye','Cissé','Sy','Diouf',
    'Thiam','Kane','Seck','Camara','Ndoye','Dieng','Niang','Wade','Touré','Sall','Mbengue','Diagne','Lô'];
  moyens text[] := array['wave','wave','wave','wave','orange_money','orange_money','orange_money','especes','especes','carte'];
  f_seance uuid; f_semaine uuid; f_mensuel uuid; f_trim uuid; f_annuel uuid;
  m uuid; i int; arrivee date; d date; f record; profil_type float; assiduite float;
  fin_abo date; prochain uuid; d_seance date; h int; jour date; c record; n int;
begin
  select id into f_seance  from formules where nom = 'Séance';
  select id into f_semaine from formules where nom = 'Semaine';
  select id into f_mensuel from formules where nom = 'Mensuel';
  select id into f_trim    from formules where nom = 'Trimestriel';
  select id into f_annuel  from formules where nom = 'Annuel';

  perform setseed(0.42);

  for i in 1..160 loop
    m := gen_random_uuid();
    -- Arrivées étalées sur 6 mois, un peu plus nombreuses à la rentrée
    arrivee := current_date - (power(random(), 1.3) * 180)::int;
    insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                            raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
    values ('00000000-0000-0000-0000-000000000000', m, 'authenticated', 'authenticated',
            'demo' || i || '@teranga.test', '', now(), '{}',
            jsonb_build_object(
              'nom', prenoms[1 + floor(random() * array_length(prenoms, 1))::int] || ' ' ||
                     noms[1 + floor(random() * array_length(noms, 1))::int],
              'telephone', (array['77','78','76','70'])[1 + floor(random() * 4)::int] ||
                     lpad((floor(random() * 10000000))::int::text, 7, '0')),
            arrivee, arrivee);
    update profiles set created_at = arrivee where id = m;

    -- Profil : 15 % passages ponctuels, 60 % mensuels, 25 % engagements longs
    profil_type := random();
    assiduite := 0.25 + random() * 0.6; -- probabilité de venir un jour donné
    d := arrivee;
    loop
      prochain := case
        when profil_type < 0.15 then (case when random() < 0.7 then f_seance else f_semaine end)
        when profil_type < 0.75 then (case when random() < 0.9 then f_mensuel else f_semaine end)
        else (case when random() < 0.8 then f_trim else f_annuel end)
      end;
      select * into f from formules where id = prochain;
      fin_abo := d + f.duree_jours - 1;
      insert into abonnements (membre_id, formule_id, debut, fin, montant, moyen_paiement, created_at)
      values (m, f.id, d, fin_abo, f.prix, moyens[1 + floor(random() * 10)::int],
              (d + interval '1 hour' * (7 + floor(random() * 13)))::timestamptz);

      -- Passages pendant l'abonnement, aux heures de pointe
      jour := d;
      while jour <= least(fin_abo, current_date) loop
        if random() < assiduite * (case extract(isodow from jour) when 7 then 0.35 when 6 then 0.7 else 1 end) then
          h := case when random() < 0.3 then 6 + floor(random() * 3)::int
                    when random() < 0.25 then 12 + floor(random() * 2)::int
                    else 17 + floor(random() * 4)::int end;
          insert into passages (membre_id, autorise, formule, created_at)
          values (m, true, f.nom, jour + make_interval(hours => h, mins => floor(random() * 60)::int));
        end if;
        jour := jour + 1;
      end loop;

      -- Renouvellement : moins probable pour les passages ponctuels, l'assiduité aide à rester
      exit when fin_abo >= current_date;
      exit when random() > (case when profil_type < 0.15 then 0.35 else 0.55 + assiduite * 0.4 end);
      d := fin_abo + 1 + (case when random() < 0.75 then 0 else floor(random() * 10)::int end);
      exit when d > current_date;
    end loop;

    -- Certains anciens membres reviennent à l'accueil après expiration : refusés
    if fin_abo < current_date and fin_abo > current_date - 30 and random() < 0.4 then
      insert into passages (membre_id, autorise, motif, formule, created_at)
      values (m, false, 'Abonnement expiré le ' || to_char(fin_abo, 'DD/MM/YYYY'), f.nom,
              (fin_abo + 1 + floor(random() * 5)::int) + interval '18 hours');
    end if;
  end loop;

  -- Coachs (comptes) et modèles hebdomadaires des cours
  delete from cours where modele_id is null and coach_id is null;  -- cours d'exemple du seed
  for c in select * from (values
    ('Awa Diallo', 'Boxe & renforcement', 'Ancienne boxeuse amateur, championne du Sénégal 2019.'),
    ('Moussa Sarr', 'Force & musculation', 'Préparateur physique, spécialiste de la prise de masse.'),
    ('Fatou Sy', 'Zumba & cardio', 'Danseuse, 8 ans de coaching à Dakar.'),
    ('Ibrahima Faye', 'Cross training & Hyrox', 'Coach certifié CrossFit L2.'),
    ('Aminata Ba', 'Yoga & mobilité', 'Professeure de yoga, récupération et souplesse.')
  ) as t(nom, specialite, bio) loop
    select p.id into m from profiles p join auth.users u on u.id = p.id
    where p.nom = c.nom and u.email like 'coach%@teranga.test';
    if m is null then
      m := gen_random_uuid();
      insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                              raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
      values ('00000000-0000-0000-0000-000000000000', m, 'authenticated', 'authenticated',
              'coach-' || lower(split_part(c.nom, ' ', 1)) || '@teranga.test', '', now(), '{}',
              jsonb_build_object('nom', c.nom, 'telephone', '77' || lpad((floor(random() * 10000000))::int::text, 7, '0')),
              now() - interval '1 year', now());
    end if;
    update profiles set role = 'coach', specialite = c.specialite, bio = c.bio where id = m;
    m := null;
  end loop;

  insert into modeles_cours (titre, categorie, coach_id, salle, jour, heure, duree_min, capacite)
  select t.titre, t.categorie, p.id, t.salle, j, t.heure::time, t.duree, t.capacite
  from (values
    ('Cardio boxe', 'combat', 'Awa Diallo', 'Studio 1', array[1, 3, 5], '07:00', 45, 15),
    ('Musculation guidée', 'musculation', 'Moussa Sarr', 'Plateau', array[2, 4, 6], '12:00', 60, 10),
    ('Zumba', 'cardio', 'Fatou Sy', 'Studio 1', array[2, 4, 6], '18:30', 60, 25),
    ('Cross training', 'cardio', 'Ibrahima Faye', 'Studio 2', array[1, 3, 5], '19:30', 50, 12),
    ('Yoga récupération', 'mobilite', 'Aminata Ba', 'Studio 2', array[3, 7], '09:00', 60, 15)
  ) as t(titre, categorie, coach, salle, jours, heure, duree, capacite)
  join profiles p on p.nom = t.coach and p.role = 'coach'
  cross join unnest(t.jours) as j;

  -- Séances des 8 dernières semaines et des 2 prochaines, avec inscriptions et présences
  for d_seance in select generate_series(current_date - 56, current_date + 14, interval '1 day')::date loop
    for c in select mc.*, p.nom as nom_coach from modeles_cours mc left join profiles p on p.id = mc.coach_id
             where mc.jour = extract(isodow from d_seance) loop
      insert into cours (titre, coach, coach_id, salle, categorie, debut, duree_min, capacite, modele_id)
      values (c.titre, c.nom_coach, c.coach_id, c.salle, c.categorie, d_seance + c.heure, c.duree_min, c.capacite, c.id)
      returning id into prochain;
      -- Remplissage : les séances lointaines sont encore peu réservées
      n := least(c.capacite, floor(c.capacite * (case c.titre
             when 'Zumba' then 0.75 when 'Cross training' then 0.9 when 'Cardio boxe' then 0.65
             when 'Yoga récupération' then 0.45 else 0.55 end) * (0.6 + random() * 0.6)
             * (case when d_seance > current_date then greatest(0.15, 1 - (d_seance - current_date) / 10.0) else 1 end))::int);
      insert into reservations (cours_id, membre_id, created_at, present_at)
      select prochain, a.membre_id, least(d_seance - 1, current_date),
             case when d_seance < current_date then d_seance + c.heure end
      from (select distinct membre_id from abonnements where d_seance between debut and fin and not annule) a
      order by random() limit n;
    end loop;
  end loop;
end $$;

-- Environ 18 % d'absents parmi les inscrits (plus au cours du matin)
update reservations r set present_at = null
from cours c
where c.id = r.cours_id and r.present_at is not null
  and random() < case when extract(hour from c.debut) < 10 then 0.3 else 0.15 end;

select
  (select count(*) from profiles) as membres,
  (select count(*) from abonnements) as abonnements,
  (select count(*) from passages) as passages,
  (select count(*) from cours) as cours,
  (select count(*) from reservations) as reservations;
