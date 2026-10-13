# Dakar Fit : application mobile de salle de sport

Application iOS / Android (et web) construite avec **Expo (React Native)** et **Supabase**.

## Fonctionnalités

**Vitrine** (sans compte, sert aussi de site web) : formules et tarifs, prochains cours, horaires, contact WhatsApp.

**Espace membre**
- **Ma carte** : QR code personnel à présenter à l'accueil, jours d'abonnement restants, alerte avant expiration, historique des paiements. Le QR code peut être régénéré (l'ancien devient invalide).
- **Planning** : cours collectifs par jour, places restantes, réservation / annulation. Réservation refusée si le cours est complet ou si l'abonnement ne couvre pas la date (vérifié côté serveur, avec verrou pour la dernière place).
- **Profil** : nom, téléphone, déconnexion.

**Espace équipe** (rôle `staff` ou `admin`)
- **Accueil** : scanner de QR codes → écran vert « Accès autorisé » ou rouge avec le motif (expiré, aucun abonnement, QR inconnu). Chaque passage est enregistré.
- **Membres** : recherche, filtres (actifs, expirent sous 7 jours, expirés), encaissement d'une formule (espèces, Wave, Orange Money, carte) et relance WhatsApp pré-remplie. Un renouvellement démarre le lendemain de l'abonnement en cours.
- **Cours** : création, liste des inscrits, annulation.

## Structure

```
salle-de-sport/
├── src/
│   ├── app/                    Écrans (Expo Router)
│   │   ├── index.tsx           Vitrine
│   │   ├── connexion.tsx       Connexion / inscription
│   │   ├── (membre)/           carte, planning, profil
│   │   └── (staff)/            scanner, membres, cours
│   ├── components/             Composants d'interface
│   └── lib/                    Client Supabase, authentification, formatage
└── supabase/migrations/
    ├── 20261013000001_schema.sql   Tables, fonctions (RPC), sécurité RLS
    └── 20261013000002_seed.sql     Formules et une semaine de cours d'exemple
```

## Mise en route

1. Créer un projet sur [supabase.com](https://supabase.com), puis appliquer les migrations :
   ```bash
   supabase link --project-ref VOTRE-REF
   supabase db push
   ```
2. Copier `.env.example` en `.env` et renseigner l'URL et la clé `anon` du projet.
3. Lancer l'application :
   ```bash
   npm install
   npx expo start
   ```
   Scanner le QR code avec **Expo Go** sur le téléphone, ou appuyer sur `w` pour la version web.
4. Créer un compte depuis l'application, puis le passer en équipe dans l'éditeur SQL de Supabase :
   ```sql
   update profiles set role = 'admin' where id = (select id from auth.users where email = 'vous@exemple.com');
   ```

Sans `.env`, l'application démarre en **mode démo** (vitrine seule).

## Publication sur les stores

```bash
npx eas-cli@latest build --platform all
npx eas-cli@latest submit
```
