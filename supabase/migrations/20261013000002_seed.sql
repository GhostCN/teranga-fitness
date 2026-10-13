-- Données d'exemple : formules et une semaine de cours
insert into public.formules (nom, description, duree_jours, prix, ordre) values
  ('Séance',      'Accès libre pour une journée',              1,   2000, 10),
  ('Semaine',     'Accès illimité pendant 7 jours',            7,   7500, 20),
  ('Mensuel',     'Accès illimité + cours collectifs',        30,  20000, 30),
  ('Trimestriel', 'Accès illimité + cours collectifs',        90,  54000, 40),
  ('Annuel',      'Accès illimité + cours + 1 bilan coach',  365, 180000, 50);

insert into public.cours (titre, coach, salle, debut, duree_min, capacite)
select c.titre, c.coach, c.salle,
       date_trunc('day', now()) + (j || ' days')::interval + c.heure,
       c.duree, c.capacite
from generate_series(1, 7) as j
cross join (values
  ('Cardio boxe', 'Awa',     'Studio 1', interval '7 hours',  45, 15),
  ('Musculation guidée', 'Moussa', 'Plateau', interval '12 hours', 60, 10),
  ('Zumba', 'Fatou',        'Studio 1', interval '18 hours 30 minutes', 60, 25),
  ('Cross training', 'Ibrahima', 'Studio 2', interval '19 hours 30 minutes', 50, 12)
) as c(titre, coach, salle, heure, duree, capacite);
