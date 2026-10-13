# Teranga Fitness : application de salle de sport

Application iOS / Android (et web) en **Flutter** (Riverpod + go_router) avec **Supabase**.
Design : maquettes Stitch « Teranga Fitness Dakar » (fond noir, lime `#C6FF3D`, Syne + Inter).

## Fonctionnalités

**Vitrine** (sans compte) : formules et tarifs, prochains cours, coachs, adresse et itinéraire, horaires, contact WhatsApp.

**Espace membre**
- **Ma carte** : QR code d'accès, numéro d'adhérent (TF-1001…), jours restants, alerte d'échéance, renouvellement via WhatsApp (et liens Wave / Orange Money si renseignés), historique des règlements. Le QR code peut être régénéré (l'ancien devient invalide).
- **Planning** : 7 jours, filtres Cardio / Musculation / Combat / Mobilité, réservation et annulation. Le serveur refuse si le cours est complet, commencé, ou si l'abonnement ne couvre pas la date ; un verrou empêche deux membres de prendre la dernière place.
- **Profil** : nom, téléphone, aide WhatsApp, déconnexion.

**Espace équipe** (rôle `staff` ou `admin`)
- **Accueil** : entrées du jour / capacité, scanner QR (ou saisie du numéro TF-…), fiche « Accès autorisé / refusé » avec motif, formule, échéance et fréquentation du mois ; renouvellement direct si refusé.
- **Membres** : recherche (nom, téléphone, numéro), filtres Actifs / Expirent sous 7 j / Expirés, relance WhatsApp pré-remplie, invitation d'un nouvel adhérent.
- **Encaissement** : formule (l'habituelle est présélectionnée) et moyen de paiement (Wave, Orange Money, espèces, carte). Le nouvel abonnement démarre le lendemain de l'échéance en cours.
- **Cours** : création (catégorie, date, heure, durée, places), taux de remplissage, appel des inscrits (pointage), annulation.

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
    └── staff/      scanner, résultat de scan, membres, encaissement, cours
supabase/
├── migrations/     schéma + sécurité RLS, données d'exemple, ajouts du design
└── dev/            comptes_test.sh (comptes de test pour la base locale)
```

## Lancer en local

Prérequis : Flutter 3.29 (`fvm use 3.29.1`), Docker Desktop, Supabase CLI.

```bash
supabase start                      # base locale + migrations (ports 55421-55429)
./supabase/dev/comptes_test.sh      # comptes de test (identifiants dans le script)
supabase status -o json             # récupérer PUBLISHABLE_KEY
```

Créer `env.local.json` (non versionné) sur le modèle de `env.example.json` avec `http://127.0.0.1:55421`, puis :

```bash
fvm flutter run --dart-define-from-file=env.local.json
```

Sans fichier d'environnement, l'application démarre en **mode démo** (vitrine seule).

## Mise en production

1. Créer un projet sur supabase.com, puis `supabase link --project-ref VOTRE-REF` et `supabase db push`.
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
