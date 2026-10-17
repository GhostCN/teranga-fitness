# Fiches Play Store et App Store — Teranga Fitness

Textes prêts à copier. Les éléments entre [crochets] sont à compléter.

## Identité

| | |
|---|---|
| Nom de l'app | Teranga Fitness |
| Identifiant Android | `sn.terangafitness.app` |
| Bundle ID iOS | `sn.terangafitness.app` |
| Catégorie | Santé et remise en forme (Health & Fitness) |
| Langue principale | Français |
| Prix | Gratuit, sans achat intégré |
| Politique de confidentialité | `https://tiny-puffpuff-8f9917.netlify.app/confidentialite.html` |
| Suppression de compte (Google) | `https://tiny-puffpuff-8f9917.netlify.app/suppression-compte.html` |
| Assistance | WhatsApp +221 77 820 40 40 · [E-MAIL] |

## Textes

**Sous-titre App Store (30 caractères max)**
> Votre salle à Dakar

**Description courte Play Store (80 caractères max)**
> Votre carte d’accès, le planning des cours et vos abonnements Teranga Fitness.

**Mots-clés App Store (100 caractères max, séparés par des virgules)**
> salle de sport,fitness,dakar,musculation,cours,zumba,coach,abonnement,sénégal,qr,cardio,boxe

**Description longue**

> Teranga Fitness, la salle de sport des Almadies, dans votre poche.
>
> VOTRE CARTE D’ACCÈS
> Présentez votre QR code à l’accueil : plus besoin de carte plastique. Vous voyez à tout moment votre formule, la date d’échéance et l’historique de vos paiements.
>
> LE PLANNING DES COURS
> Cardio boxe, Zumba, Cross training, Musculation guidée, Yoga… Consultez les cours de la semaine, les places restantes, et réservez ou libérez votre place en un geste.
>
> CONNEXION SIMPLE
> Connectez-vous avec votre numéro de téléphone ou votre e-mail. Mot de passe oublié ? Recevez un code et choisissez-en un nouveau en quelques secondes.
>
> POUR LES COACHS
> Retrouvez vos cours, vos inscrits et faites l’appel directement depuis votre téléphone.
>
> POUR L’ÉQUIPE DU CLUB
> Scan des cartes à l’accueil, suivi des abonnements, encaissement (Wave, Orange Money, espèces, carte) et relances WhatsApp.
>
> Le paiement des abonnements se fait à l’accueil du club. L’application est réservée aux membres et à l’équipe de Teranga Fitness.

**Nouveautés (version 1.0.0)**
> Première version : carte d’accès QR, planning et réservation des cours, espace coach et espace équipe.

## Compte de démonstration pour la validation

Apple (et souvent Google) exigent un compte pour tester l'app. À créer **dans la base en ligne** :

1. Créer un compte membre « Démo App Store » dans l'app (e-mail dédié, ex. `demo@[votre-domaine]`).
2. Lui encaisser une formule Mensuel depuis l'espace équipe pour que la carte soit active.
3. Renseigner l'identifiant et le mot de passe dans *App Review Information* (Apple) et *Accès à l'application* (Google).
4. Préciser en note : « Le scanner de QR est réservé à l'équipe du club ; le compte de démonstration est un compte membre. »

## Google Play — Sécurité des données

| Question | Réponse |
|---|---|
| Collecte ou partage de données ? | Collecte : oui. Partage avec des tiers : non (prestataires techniques uniquement) |
| Chiffrement en transit | Oui |
| Suppression des données possible | Oui (dans l'app et via la page web) |
| Informations personnelles | Nom, adresse e-mail, numéro de téléphone, identifiants utilisateur — *Fonctionnement de l'app, Gestion du compte* — obligatoire |
| Informations financières | Historique d'achats (abonnements) — *Fonctionnement de l'app* — obligatoire. Aucune donnée de carte |
| Activité dans l'app | Autres actions (réservations, passages à l'accueil) — *Fonctionnement de l'app, Statistiques* |
| Photos et vidéos | Photos : oui — photo d'identification du membre prise par l'accueil (*Fonctionnement de l'app*, vérification à l'entrée), non partagée, supprimée avec le compte |
| Localisation, contacts, publicité | Non |

## App Store — Confidentialité de l'app (« App Privacy »)

Données **liées à l'utilisateur**, utilisées pour la **fonctionnalité de l'app** uniquement, **pas de suivi** :

- Coordonnées : nom, adresse e-mail, numéro de téléphone
- Contenu utilisateur : photos (photo d'identification prise à l'accueil)
- Identifiants : identifiant utilisateur
- Achats : historique d'achats
- Utilisation : interactions avec le produit (réservations, passages)

## Classification du contenu

Aucun contenu sensible : violence, nudité, jeux d'argent, achats intégrés → **Tout public** (PEGI 3 / 4+).

## Captures d'écran

Dossier `store/captures/` (générées depuis l'app avec les données de démonstration) :

| Store | Format exigé | Fichiers |
|---|---|---|
| App Store (iPhone 6,9") | 1320 × 2868 | `iphone-*.png` |
| Play Store (téléphone) | 1080 × 2340 (9:19,5, accepté) | `android-*.png` |
| Play Store — image de présentation | 1024 × 500 | `play-banniere.png` |

Icône haute résolution Play Store : `assets/icone/icone.png` réduite à 512 × 512 (`store/captures/play-icone-512.png`).
