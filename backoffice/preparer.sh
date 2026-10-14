#!/bin/sh
# Prépare build/backoffice/ à mettre en ligne.
# Utilise assets/config.js (base Supabase EN LIGNE) ; les autres configurations
# (config1.js = base locale, config.example.js) ne sont pas copiées.
set -e
cd "$(dirname "$0")"
[ -f assets/config.js ] || { echo "assets/config.js manquant (voir config.example.js)"; exit 1; }
if grep -q "127.0.0.1\|localhost" assets/config.js; then
  echo "assets/config.js pointe vers une base locale : renseignez l'URL du projet en ligne"; exit 1
fi
rm -rf ../build/backoffice && mkdir -p ../build/backoffice/assets
# La page en ligne charge toujours assets/config.js
sed -E 's#assets/config[^"]*\.js#assets/config.js#' index.html > ../build/backoffice/index.html
# Pages publiques (politique de confidentialité, suppression de compte)
for f in *.html; do [ "$f" = index.html ] || cp "$f" ../build/backoffice/; done
for f in assets/*; do
  case "$f" in assets/config*.js) ;; *) cp "$f" ../build/backoffice/assets/ ;; esac
done
cp assets/config.js ../build/backoffice/assets/config.js
echo "Prêt : build/backoffice/ → $(grep -o "url: '[^']*'" assets/config.js)"
