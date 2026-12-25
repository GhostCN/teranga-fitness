# Teranga Fitness : application de salle de sport

Application iOS / Android (et web) en **Flutter** (Riverpod + go_router) avec **Supabase**.
Design : maquettes Stitch « Teranga Fitness Dakar » (fond noir, lime `#C6FF3D`, police Plus Jakarta Sans).

## Fonctionnalités

**Vitrine** (sans compte) : formules et tarifs, prochains cours, coachs, adresse et itinéraire, horaires, contact WhatsApp.

**Espace membre**
- **Ma carte** : QR code d'accès, numéro d'adhérent (TF-1001…), jours restants, alerte d'échéance, renouvellement via WhatsApp (et liens Wave / Orange Money si renseignés), historique des règlements. **QR dynamique** : le code change toutes les 30 s (HMAC-SHA256 du secret du membre, calculé dans le téléphone, fonctionne hors connexion, horloge recalée sur le serveur), n'est accepté qu'une fois et seulement pendant ±30 s : une capture d'écran partagée ne sert à rien. Anti-retour : un membre déjà entré est refusé au scan pendant `delai_reentree_min` (120 min par défaut, réglable dans le back-office).
- **Choix de formule** : le membre choisit une formule (durée, contenu, prix, prix par jour) ; la demande apparaît à l'accueil et dans le back-office, et disparaît dès l'encaissement. Sans formule active (nouveau membre ou abonnement expiré), la carte affiche d'abord les formules et replie le QR (toujours utile à l'accueil pour retrouver le membre).
- **Planning** : 7 jours, filtres Cardio / Musculation / Combat / Mobilité, réservation et annulation. Le serveur refuse si le cours est complet, commencé, ou si l'abonnement ne couvre pas la date ; un verrou empêche deux membres de prendre la dernière place.
- **Coach IA** (onglet dédié) : le membre remplit un questionnaire (objectif, niveau, séances par semaine, durée, jours souhaités, âge, blessures, préférences) et reçoit un programme d'entraînement généré par l'IA (Gemini ou Claude, au choix) : séances détaillées (échauffement, exercices avec séries, répétitions et repos, retour au calme), progression et conseils. Il peut ensuite discuter avec le coach IA, qui connaît son programme et peut le modifier à sa demande. Réservé aux membres dont l'abonnement est en cours ; limites réglables : 1 nouveau programme par 7 jours et 20 messages par jour par défaut.
- **Profil** : nom, téléphone, aide WhatsApp, déconnexion.
- **Connexion** par e-mail ou par numéro de téléphone (un numéro = un seul compte).
- **Mot de passe oublié** : code à 6 chiffres envoyé par e-mail (demande par e-mail ou par numéro), nouveau mot de passe saisi dans l'application.
- **Suppression du compte** depuis le profil : profil anonymisé, réservations à venir annulées, connexion supprimée ; les paiements passés restent, sans nom, pour la comptabilité.

**Espace équipe** (rôle `staff` ou `admin`)
- **Accueil** : entrées du jour / capacité (membres uniquement : coachs et équipe entrent librement, hors statistiques), scanner QR (ou saisie du numéro TF-…, enregistrée comme entrée manuelle et non soumise à l'anti-retour), fiche « Accès autorisé / refusé » avec **photo du membre** (prise par l'accueil en touchant l'avatar, sur la fiche de scan ou d'encaissement ; le membre ne peut pas la changer), motif, formule, échéance et fréquentation du mois ; renouvellement direct si refusé.
- **Membres** : recherche (nom, téléphone, numéro), filtres Demandes / Actifs / Expirent sous 7 j / Expirés, relance WhatsApp pré-remplie, invitation d'un nouvel adhérent.
- **Encaissement** : formule (celle demandée dans l'app, sinon l'habituelle, est présélectionnée ; une demande peut être écartée) et moyen de paiement (Wave, Orange Money, espèces, carte). Le nouvel abonnement démarre le lendemain de l'échéance en cours.
- **Cours** : création (catégorie, **coach obligatoire**, date, heure, durée, places), taux de remplissage, appel des inscrits (pointage), annulation.

**Espace coach** (rôle `coach`) : sa carte QR d'accès à la salle (accès permanent, sans abonnement), ses cours du jour et des 14 prochains jours, remplissage, liste des inscrits (sans leur téléphone) et appel (pointage). Pas d'accès à l'encaissement, aux chiffres ni à la liste des membres. Sa fiche (spécialité, présentation) apparaît sur la vitrine.

**Gestion** (4ᵉ onglet, admins uniquement) : chiffre d'affaires du mois, revenu à sécuriser, membres qui décrochent, formules et tarifs, paiements récents (annulation avec motif), équipe (rôles), réglages de la salle.

## Back-office web et tableau de bord

Dossier `backoffice/` : pages HTML/JS statiques (sans compilation), réservées aux comptes **admin**.

- **Tableau de bord** (7 j, 30 j, mois en cours, 3 mois, 12 mois, comparé à la période précédente) :
  - chiffre d'affaires encaissé, panier moyen, évolution ;
  - « Ce qu'il faut retenir » : constats calculés (tendance, revenu à sécuriser, taux de renouvellement, heure de pointe, cours pleins ou vides, absentéisme, départs, part de Wave) ;
  - membres actifs, nouveaux adhérents, taux de renouvellement, entrées par jour, remplissage et présence aux cours ;
  - graphiques : chiffre d'affaires par jour/semaine/mois, membres actifs, ventes par formule, moyens de paiement (avec le montant d'espèces à rapprocher de la caisse), heures de pointe (jour × heure), remplissage par cours ;
  - actions à mener avec bouton WhatsApp : abonnements qui expirent sous 7 jours (montant à sécuriser), membres actifs qui ne viennent plus, anciens membres à reconquérir ; classement des plus assidus.
- **Planning** : semaine en calendrier (remplissage de chaque séance), cours récurrents (jour, heure, coach, salle, places), génération des séances sur 1 à 8 semaines sans doublon, modification ou annulation d'une séance avec liste des inscrits à prévenir par WhatsApp.
- **Paiements** : filtre par dates, moyen et membre, total, export CSV (Excel), annulation avec motif.
- **Membres** : recherche, filtres par statut et « Demandes app », fiche (historique, passages, dernière visite), **attribution d'un abonnement** (formule demandée présélectionnée, dates calculées, même règle que l'accueil), export CSV.
- **Formules**, **Équipe** (rôles membre, coach, staff, admin ; fiche des coachs), **Réglages**.
- Tableau de bord : performance par coach (séances, remplissage, présence).

Mise en ligne : copier `backoffice/assets/config.example.js` en `config1.js` (URL + clé publishable), puis déposer le dossier `backoffice/` sur n'importe quel hébergement statique (Netlify, Vercel, GitHub Pages…).

## Notifications push

| Pour | Notification | Quand |
|---|---|---|
| Membre | Formule activée | À l'encaissement |
| Membre | Abonnement qui se termine dans 3 jours / demain | Chaque jour à 9 h |
| Membre | Rappel de cours | 1 h avant un cours réservé |
| Membre | Cours annulé ou déplacé | À la modification |
| Coach | Cours de demain et nombre d'inscrits | Chaque jour à 19 h |
| Accueil | Nouvelle demande de formule | À la demande |

Chacun peut couper chaque type dans son profil. Fonctionnement : les déclencheurs et tâches planifiées (`pg_cron`) remplissent la table `notifications` ; chaque minute, la base appelle la fonction `envoyer-notifications`, qui envoie via Firebase Cloud Messaging et oublie les téléphones désinstallés.

**Mise en route (une seule fois)**

1. Projet Firebase (console.firebase.google.com), application Android `sn.terangafitness.app` : déposer `google-services.json` dans `android/app/` (hors git).
2. Paramètres du projet → Comptes de service → « Générer une nouvelle clé privée » (fichier JSON, à garder secret).
3. Secrets de la fonction et configuration de la base :

```bash
supabase secrets set NOTIF_CLE=<clé aléatoire> FCM_COMPTE_SERVICE="$(cat compte-service.json)"
supabase functions deploy envoyer-notifications
```

```sql
insert into config_interne values
  ('url_fonctions', 'https://<ref>.supabase.co/functions/v1'),
  ('cle_notifications', '<même clé aléatoire>');
```

iOS : nécessite le compte Apple Developer payant (clé APNs à déposer dans Firebase, `GoogleService-Info.plist`, capacité Push Notifications) ; l'app n'initialise Firebase que sur Android pour l'instant.

En local : `supabase/functions/.env` (NOTIF_CLE) et `config_interne` pointant vers `http://supabase_kong_teranga-fitness:8000/functions/v1`, puis `supabase functions serve --env-file supabase/functions/.env`.

## Coach IA (Gemini ou Claude)

Fonction serveur `coach-ia` (`supabase/functions/coach-ia`) : vérifie l'abonnement et les quotas (fonction SQL `etat_coach_ia`), appelle l'IA avec une sortie structurée imposée (outil `enregistrer_programme`), enregistre le programme dans `programmes_ia` et la conversation dans `messages_coach_ia`. Le membre ne peut que lire ses propres lignes ; la clé API ne quitte jamais le serveur. Les données du coach IA sont effacées à la suppression du compte.

Deux fournisseurs au choix, sans changement dans l'application :

| | Gemini (Google) | Claude (Anthropic) |
|---|---|---|
| Coût | offre gratuite (quotas limités, partagés par tous les membres) | payant à l'usage |
| Clé | aistudio.google.com → « Get API key » | console.anthropic.com |
| Données | offre gratuite : Google peut utiliser les échanges pour améliorer ses produits (questionnaire : âge, blessures) | non utilisées pour l'entraînement |

**Mise en route (une seule fois)**

```bash
supabase db push   # migration 20261219000017_coach_ia.sql

# Gemini (gratuit)
supabase secrets set IA_FOURNISSEUR=gemini GEMINI_API_KEY=...
# facultatif : modèle (par défaut gemini-3.8-flash), quotas visibles sur aistudio.google.com/rate-limit
supabase secrets set GEMINI_MODEL=gemini-3.8-flash

# ou Claude
supabase secrets set IA_FOURNISSEUR=claude ANTHROPIC_API_KEY=sk-ant-...
supabase secrets set ANTHROPIC_MODEL=claude-sonnet-5-5   # facultatif

supabase functions deploy coach-ia
supabase functions deploy supprimer-compte
```

Changer de fournisseur : modifier `IA_FOURNISSEUR` (et la clé correspondante), sans redéployer l'application.

**Limites** (table `settings`) :

```sql
update settings set ia_programmes_semaine = 1, ia_messages_jour = 20 where id = 1;
```

En local : mettre les mêmes variables dans `supabase/functions/.env`.

## Basculer entre la base locale et la base en ligne

```bash
./lancer.sh app local      # app sur la base locale (données fictives)
./lancer.sh app prod       # app sur la vraie base (mode release)
./lancer.sh web local      # app dans Chrome
./lancer.sh bo prod        # back-office sur http://localhost:8093  (bo local : port 8094)
```

Des options Flutter peuvent suivre, par exemple `-d <appareil>` pour choisir le téléphone. En `local`, le script démarre Docker et la base si besoin, et ouvre l'accès à la base pour un Android branché en USB. Un iPhone physique ne peut pas joindre la base locale : utiliser `prod` ou le simulateur.

## Adresses en ligne

| | Adresse | Dossier à déposer sur Netlify |
|---|---|---|
| App (version web) | https://verdant-conkies-906999.netlify.app/ | `build/app-web` (`fvm flutter build web --release --dart-define-from-file=env.json`, puis copie de `build/web`) |
| Back-office | https://tiny-puffpuff-8f9917.netlify.app/ | `build/backoffice` (`./backoffice/preparer.sh`) |

## Structure

```
lib/
├── main.dart
├── app/            theme.dart (charte), router.dart (routes + garde d'accès)
├── core/           config Supabase, formatage FCFA/dates, liens WhatsApp/appel
├── data/           models.dart, providers.dart (lectures Riverpod + actions RPC)
├── widgets/        ui.dart : boutons, cartes, pastilles, en-tête, états vides/erreur
└── features/
    ├── vitrine/    page publique
    ├── auth/       connexion / inscription
    ├── membre/     carte, planning, profil
    └── staff/      scanner, résultat de scan, membres, encaissement, cours, gestion
backoffice/         back-office web : index.html, assets/ (tableau de bord, gestion, graphiques)
supabase/
├── migrations/     schéma + sécurité RLS, données d'exemple, ajouts du design
└── dev/            comptes_test.sh, donnees_demo.sql (base locale uniquement)
```

## Lancer en local

Prérequis : Flutter 3.29 (`fvm use 3.29.1`), Docker Desktop, Supabase CLI.

```bash
supabase start                      # base locale + migrations (ports 55421-55429)
./supabase/dev/comptes_test.sh      # comptes de test (identifiants dans le script)
docker exec -i supabase_db_teranga-fitness psql -U postgres < supabase/dev/donnees_demo.sql   # 6 mois de données fictives
supabase status -o json             # récupérer PUBLISHABLE_KEY
```

Créer `env.local.json` (non versionné) sur le modèle de `env.example.json` avec `http://127.0.0.1:55421`, puis :

```bash
fvm flutter run --dart-define-from-file=env.local.json
```

Sans fichier d'environnement, l'application démarre en **mode démo** (vitrine seule).

Sur un téléphone Android branché en USB, `127.0.0.1` désigne le téléphone : rediriger d'abord le port vers le Mac (à refaire après chaque rebranchement) :

```bash
adb reverse tcp:55421 tcp:55421
fvm flutter run --dart-define-from-file=env.local.json
```

Connexion par numéro de téléphone en local : lancer aussi `supabase functions serve` (fonction `connexion`).

Back-office en local : créer `backoffice/assets/config1.js` avec `http://127.0.0.1:55421`, puis `cd backoffice && python3 -m http.server 8094` et ouvrir http://localhost:8094.

## Mise en production

1. Créer un projet sur supabase.com, puis `supabase link --project-ref VOTRE-REF`, `supabase db push` et `supabase functions deploy` (connexion par téléphone, mot de passe oublié, suppression de compte).
   Dans *Authentication → Emails → Reset password*, remplacer le modèle par le contenu de `supabase/templates/code_mot_de_passe.html` (l'e-mail doit contenir le code `{{ .Token }}`).
2. Créer `env.json` avec l'URL et la clé publishable du projet.
3. Créer son compte dans l'application, puis dans l'éditeur SQL de Supabase :
   ```sql
   update profiles set role = 'admin' where id = (select id from auth.users where email = 'vous@exemple.com');
   ```
4. Adapter les réglages de la salle (table `settings`) : nom, slogan, WhatsApp, adresse, horaires, capacité, coachs, et si besoin `lien_wave` (lien marchand Wave) et `code_om` (code marchand Orange Money) pour afficher les boutons de paiement sur la carte membre.
5. Construire :
   ```bash
   fvm flutter build appbundle --dart-define-from-file=env.json   # Android
   fvm flutter build ipa --dart-define-from-file=env.json         # iOS
   ```

## À savoir

- Les chiffres de la vitrine (850 m², 12 coachs, vue océan) viennent de la maquette : à adapter dans `lib/features/vitrine/vitrine_page.dart`.
- Les comptes sont créés par les membres eux-mêmes ; « Nouvel adhérent » envoie une invitation WhatsApp.
- Le paiement se fait à l'accueil : l'application n'encaisse pas en ligne.

## Publication sur les stores

Textes, réponses aux questionnaires de confidentialité et captures : `store/fiche-store.md` et `store/captures/`.
Identifiant définitif des deux apps : `sn.terangafitness.app`. Icône et écran de démarrage : `assets/icone/` (régénérer avec `fvm dart run flutter_launcher_icons` et `fvm dart run flutter_native_splash:create`).

Avant chaque version, augmenter `version:` dans `pubspec.yaml` (ex. `1.0.1+2` : le nombre après `+` doit toujours augmenter).

### Android (Play Store)

1. Créer la clé de signature **une seule fois**, hors de OneDrive, et la sauvegarder (gestionnaire de mots de passe + copie sécurisée) :
   ```bash
   mkdir -p ~/cles-android && keytool -genkey -v -keystore ~/cles-android/teranga-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Copier `android/key.properties.example` en `android/key.properties` (jamais dans git) et le remplir.
3. Construire : `fvm flutter build appbundle --dart-define-from-file=env.json` → `build/app/outputs/bundle/release/app-release.aab`.
4. Play Console (compte développeur Google, 25 $ une fois) : créer l'app, activer **Play App Signing**, envoyer l'`.aab` en test interne, remplir la fiche, la sécurité des données et la classification.

### iOS (App Store)

1. Compte **Apple Developer Program** (99 $/an) au nom du club ou du gérant.
2. Sur developer.apple.com : créer l'identifiant d'app `sn.terangafitness.app`. Sur App Store Connect : créer l'app avec ce bundle ID.
3. Ouvrir `ios/Runner.xcworkspace` dans Xcode → *Signing & Capabilities* → cocher *Automatically manage signing* et choisir l'équipe.
4. Construire depuis un dossier **hors OneDrive** : `fvm flutter build ipa --dart-define-from-file=env.json`, puis envoyer `build/ios/ipa/*.ipa` avec l'app Transporter, ou *Product → Archive* dans Xcode.
5. Tester avec TestFlight, puis soumettre avec le compte de démonstration (voir `store/fiche-store.md`).
