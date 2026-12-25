#!/bin/sh
# Lance l'app ou le back-office sur la base choisie.
#
#   ./lancer.sh app  local|prod  [options flutter, ex. -d <appareil>]
#   ./lancer.sh web  local|prod
#   ./lancer.sh bo   local|prod
#
#   local : base Supabase sur ce Mac (supabase start), avec les données fictives.
#           Joignable depuis le simulateur iOS, le navigateur et un Android branché en USB
#           (adb reverse), pas depuis un iPhone physique.
#   prod  : VRAIE base en ligne (vrais membres, vrais paiements).
set -e
cd "$(dirname "$0")"

CIBLE=$1; BASE=$2
[ $# -ge 2 ] && shift 2
case "$BASE" in
  local) ENV=env.local.json ;;
  prod)  ENV=env.json ;;
  *) grep '^#' "$0" | sed '1d; s/^# \{0,1\}//'; exit 1 ;;
esac
[ -f "$ENV" ] || { echo "$ENV manquant (voir env.example.json)"; exit 1; }

if [ "$BASE" = local ]; then
  # Démarre Docker puis la base locale si besoin
  if ! docker info >/dev/null 2>&1; then
    echo "Démarrage de Docker…"
    open -a Docker
    until docker info >/dev/null 2>&1; do sleep 3; done
  fi
  if ! supabase status >/dev/null 2>&1; then
    echo "Démarrage de la base locale…"
    supabase start
  fi
  ADB="$HOME/Library/Android/sdk/platform-tools/adb"
  if [ -x "$ADB" ] && "$ADB" devices | grep -q "device$"; then
    "$ADB" reverse tcp:55421 tcp:55421 >/dev/null && echo "Android branché : accès à la base locale activé"
  fi
  echo "▶ Base LOCALE (données fictives)"
else
  echo "▶ ⚠️  Base EN LIGNE : vraies données"
fi

case "$CIBLE" in
  app)
    if [ "$BASE" = prod ]; then fvm flutter run --release --dart-define-from-file="$ENV" "$@"
    else fvm flutter run --dart-define-from-file="$ENV" "$@"; fi ;;
  web)
    fvm flutter run -d chrome --web-port 8092 --dart-define-from-file="$ENV" "$@" ;;
  bo)
    if [ "$BASE" = prod ]; then
      ./backoffice/preparer.sh >/dev/null
      DOSSIER=build/backoffice; PORT=8093
    else
      # index.html charge assets/config1.js (base locale). Port différent de prod : sinon le
      # navigateur ressort de son cache la page de l'autre base
      DOSSIER=backoffice; PORT=8094
    fi
    echo "Back-office : http://localhost:$PORT  (Ctrl+C pour arrêter)"
    (sleep 1 && open http://localhost:$PORT) &
    cd "$DOSSIER" && python3 -m http.server $PORT ;;
  *) grep '^#' "$0" | sed '1d; s/^# \{0,1\}//'; exit 1 ;;
esac
