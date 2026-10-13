#!/bin/sh
# Comptes de test pour le Supabase LOCAL uniquement (supabase start).
#   staff  : accueil@teranga.test / teranga-dev
#   membre : awa@teranga.test     / teranga-dev  (abonnement mensuel actif)
#   membre : moussa@teranga.test  / teranga-dev  (expire dans 3 jours)
#   membre : fatou@teranga.test   / teranga-dev  (expiré hier)
#   coach  : coach@teranga.test   / teranga-dev  (Fatou Sy, coach Zumba)
set -e
API=http://127.0.0.1:55421
ANON=$(supabase status -o json | python3 -c 'import json,sys;print(json.load(sys.stdin)["ANON_KEY"])')
for u in "accueil|Aminata Fall|771112233" "awa|Awa Sow|772223344" "moussa|Moussa Diop|768901234" "fatou|Fatou Ndiaye|702345678" "coach|Fatou Sy|776665544"; do
  IFS='|' read -r login nom tel <<EOT
$u
EOT
  curl -s -o /dev/null "$API/auth/v1/signup" -H "apikey: $ANON" -H 'Content-Type: application/json' \
    -d "{\"email\":\"$login@teranga.test\",\"password\":\"teranga-dev\",\"data\":{\"nom\":\"$nom\",\"telephone\":\"$tel\"}}"
done
docker exec -i supabase_db_teranga-fitness psql -U postgres -q <<'SQL'
update profiles set role = 'admin' where id = (select id from auth.users where email = 'accueil@teranga.test');
update profiles set role = 'coach', specialite = 'Zumba & cardio', bio = 'Danseuse, 8 ans de coaching à Dakar.'
where id = (select id from auth.users where email = 'coach@teranga.test');
insert into abonnements (membre_id, formule_id, debut, fin, montant, moyen_paiement, created_at)
select p.id, f.id, x.debut, x.fin, f.prix, x.moyen, x.debut + interval '10 hours'
from (values
  ('awa@teranga.test',    'Mensuel', current_date - 18, current_date + 11, 'wave'),
  ('awa@teranga.test',    'Séance',  current_date - 60, current_date - 60, 'especes'),
  ('moussa@teranga.test', 'Mensuel', current_date - 27, current_date + 2,  'orange_money'),
  ('fatou@teranga.test',  'Semaine', current_date - 7,  current_date - 1,  'especes')
) as x(email, formule, debut, fin, moyen)
join auth.users u on u.email = x.email
join profiles p on p.id = u.id
join formules f on f.nom = x.formule;
SQL
echo "Comptes de test créés"
