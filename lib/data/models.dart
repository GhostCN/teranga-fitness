// Modèles lus depuis Supabase (voir supabase/migrations)

typedef Json = Map<String, dynamic>;

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);

class Profil {
  final String id;
  final String nom;
  final String? telephone;
  final String role;
  final String qrToken;
  final String numero;
  final DateTime creeLe;
  final DateTime? photoLe;
  final bool notifAbonnement;
  final bool notifCours;
  final bool notifEquipe;

  const Profil({
    required this.id,
    required this.nom,
    required this.telephone,
    required this.role,
    required this.qrToken,
    required this.numero,
    required this.creeLe,
    this.photoLe,
    this.notifAbonnement = true,
    this.notifCours = true,
    this.notifEquipe = true,
  });

  bool get estStaff => role == 'staff' || role == 'admin';
  bool get estAdmin => role == 'admin';
  bool get estCoach => role == 'coach';

  factory Profil.fromJson(Json j) => Profil(
    id: j['id'] as String,
    nom: (j['nom'] as String?) ?? '',
    telephone: j['telephone'] as String?,
    role: j['role'] as String,
    qrToken: j['qr_token'] as String,
    numero: (j['numero'] as String?) ?? '',
    creeLe: DateTime.parse(j['created_at'] as String),
    photoLe: _date(j['photo_le']),
    notifAbonnement: (j['notif_abonnement'] as bool?) ?? true,
    notifCours: (j['notif_cours'] as bool?) ?? true,
    notifEquipe: (j['notif_equipe'] as bool?) ?? true,
  );
}

class Formule {
  final String id;
  final String nom;
  final String? description;
  final int dureeJours;
  final int prix;
  final int ordre;
  final bool actif;

  const Formule({
    required this.id,
    required this.nom,
    this.description,
    required this.dureeJours,
    required this.prix,
    this.ordre = 100,
    this.actif = true,
  });

  factory Formule.fromJson(Json j) => Formule(
    id: j['id'] as String,
    nom: j['nom'] as String,
    description: j['description'] as String?,
    dureeJours: j['duree_jours'] as int,
    prix: j['prix'] as int,
    ordre: (j['ordre'] as int?) ?? 100,
    actif: (j['actif'] as bool?) ?? true,
  );

  String get dureeLisible => switch (dureeJours) {
    1 => 'par passage',
    7 => '7 jours',
    30 => '/ mois',
    90 => 'pour 3 mois',
    365 => 'pour 1 an',
    _ => '$dureeJours jours',
  };
}

class Abonnement {
  final String id;
  final DateTime debut;
  final DateTime fin;
  final int montant;
  final String moyenPaiement;
  final String formule;

  const Abonnement({
    required this.id,
    required this.debut,
    required this.fin,
    required this.montant,
    required this.moyenPaiement,
    required this.formule,
  });

  factory Abonnement.fromJson(Json j) => Abonnement(
    id: j['id'] as String,
    debut: DateTime.parse(j['debut'] as String),
    fin: DateTime.parse(j['fin'] as String),
    montant: j['montant'] as int,
    moyenPaiement: j['moyen_paiement'] as String,
    formule: ((j['formules'] as Json?)?['nom'] as String?) ?? 'Formule',
  );
}

class Cours {
  final String id;
  final String titre;
  final String? coach;
  final String? coachId;
  final String? salle;
  final String categorie;
  final DateTime debut;
  final int dureeMin;
  final int capacite;
  final int placesRestantes;

  const Cours({
    required this.id,
    required this.titre,
    this.coach,
    this.coachId,
    this.salle,
    required this.categorie,
    required this.debut,
    required this.dureeMin,
    required this.capacite,
    required this.placesRestantes,
  });

  DateTime get fin => debut.add(Duration(minutes: dureeMin));
  int get inscrits => capacite - placesRestantes;
  bool get complet => placesRestantes <= 0;

  factory Cours.fromJson(Json j) => Cours(
    id: j['id'] as String,
    titre: j['titre'] as String,
    coach: j['coach'] as String?,
    coachId: j['coach_id'] as String?,
    salle: j['salle'] as String?,
    categorie: (j['categorie'] as String?) ?? 'autre',
    debut: DateTime.parse(j['debut'] as String).toLocal(),
    dureeMin: j['duree_min'] as int,
    capacite: j['capacite'] as int,
    placesRestantes: j['places_restantes'] as int,
  );
}

class Coach {
  final String nom;
  final String specialite;
  final String? id;
  final String? bio;
  const Coach(this.nom, this.specialite, {this.id, this.bio});

  factory Coach.fromJson(Json j) => Coach(
    (j['nom'] as String?) ?? '',
    (j['specialite'] as String?) ?? '',
    id: j['id'] as String?,
    bio: j['bio'] as String?,
  );
}

class Reglages {
  final String nomSalle;
  final String slogan;
  final String whatsapp;
  final String? adresse;
  final List<String> horaires;
  final int capacite;
  final List<Coach> coachs;
  final String? lienWave;
  final String? codeOm;

  const Reglages({
    required this.nomSalle,
    required this.slogan,
    required this.whatsapp,
    this.adresse,
    required this.horaires,
    required this.capacite,
    required this.coachs,
    this.lienWave,
    this.codeOm,
  });

  static const parDefaut = Reglages(
    nomSalle: 'Teranga Fitness',
    slogan: 'L’énergie de Dakar, la force en toi',
    whatsapp: '221778204040',
    adresse: 'Route des Almadies, Dakar',
    horaires: ['Lundi – Vendredi : 06:00 – 22:00', 'Samedi – Dimanche : 08:00 – 20:00'],
    capacite: 120,
    coachs: [Coach('Moussa Diop', 'Force & Hyrox'), Coach('Fatou Ndiaye', 'Cardio & Mobilité')],
  );

  factory Reglages.fromJson(Json j) => Reglages(
    nomSalle: j['nom_salle'] as String,
    slogan: j['slogan'] as String,
    whatsapp: j['whatsapp'] as String,
    adresse: j['adresse'] as String?,
    horaires: List<String>.from(j['horaires'] as List),
    capacite: (j['capacite'] as int?) ?? 120,
    coachs: [
      for (final c in (j['coachs'] as List? ?? const []))
        Coach((c as Json)['nom'] as String, (c['specialite'] as String?) ?? ''),
    ],
    lienWave: j['lien_wave'] as String?,
    codeOm: j['code_om'] as String?,
  );
}

/// Membre vu par l'équipe, avec la fin et la formule de son dernier abonnement
class MembreStaff {
  final String id;
  final String nom;
  final String? telephone;
  final String numero;
  final String role;
  final DateTime? fin;
  final String? formule;
  final DemandeFormule? demande; // formule demandée depuis l'app, à régler à l'accueil
  final DateTime? photoLe;

  const MembreStaff({
    required this.id,
    required this.nom,
    this.telephone,
    required this.numero,
    required this.role,
    this.fin,
    this.formule,
    this.demande,
    this.photoLe,
  });

  factory MembreStaff.fromJson(Json j) {
    final abos =
        [for (final a in (j['abonnements'] as List? ?? const [])) a as Json].where((a) => a['annule'] != true).toList()
          ..sort((a, b) => (b['fin'] as String).compareTo(a['fin'] as String));
    final dernier = abos.isEmpty ? null : abos.first;
    // Relation 1-1 : PostgREST renvoie un objet, ou une liste selon la version
    final d = j['demandes_formule'];
    final demande = d is List ? (d.isEmpty ? null : d.first as Json) : d as Json?;
    return MembreStaff(
      id: j['id'] as String,
      nom: (j['nom'] as String?) ?? '',
      telephone: j['telephone'] as String?,
      numero: (j['numero'] as String?) ?? '',
      role: j['role'] as String,
      fin: _date(dernier?['fin']),
      formule: (dernier?['formules'] as Json?)?['nom'] as String?,
      demande: demande == null ? null : DemandeFormule.fromJson(demande),
      photoLe: _date(j['photo_le']),
    );
  }
}

/// Formule choisie par un membre dans l'application, en attente de paiement à l'accueil
class DemandeFormule {
  final String formuleId;
  final String formule;
  final int? prix;
  final DateTime date;

  const DemandeFormule({required this.formuleId, required this.formule, this.prix, required this.date});

  factory DemandeFormule.fromJson(Json j) => DemandeFormule(
    formuleId: j['formule_id'] as String,
    formule: ((j['formules'] as Json?)?['nom'] as String?) ?? 'Formule',
    prix: (j['formules'] as Json?)?['prix'] as int?,
    date: DateTime.parse(j['created_at'] as String).toLocal(),
  );
}

class Passage {
  final int id;
  final bool autorise;
  final String? motif;
  final String? formule;
  final DateTime date;
  final String? nom;

  final bool equipe; // coach ou équipe : hors statistiques membres

  const Passage({
    required this.id,
    required this.autorise,
    this.motif,
    this.formule,
    required this.date,
    this.nom,
    this.equipe = false,
  });

  factory Passage.fromJson(Json j) => Passage(
    id: j['id'] as int,
    autorise: j['autorise'] as bool,
    motif: j['motif'] as String?,
    formule: j['formule'] as String?,
    date: DateTime.parse(j['created_at'] as String).toLocal(),
    nom: (j['profiles'] as Json?)?['nom'] as String?,
    equipe: (j['equipe'] as bool?) ?? false,
  );
}

/// Réponse de la fonction valider_acces
class ResultatScan {
  final bool autorise;
  final String? motif;
  final String? membreId;
  final String? nom;
  final String? numero;
  final String? telephone;
  final DateTime? fin;
  final String? formule;
  final int seancesMois;
  final String? role;
  final DateTime? photoLe;

  bool get equipe => role == 'coach' || role == 'staff' || role == 'admin';

  const ResultatScan({
    required this.autorise,
    this.motif,
    this.membreId,
    this.nom,
    this.numero,
    this.telephone,
    this.fin,
    this.formule,
    this.seancesMois = 0,
    this.role,
    this.photoLe,
  });

  factory ResultatScan.fromJson(Json j) => ResultatScan(
    role: j['role'] as String?,
    autorise: j['autorise'] as bool,
    motif: j['motif'] as String?,
    membreId: j['membre_id'] as String?,
    nom: j['nom'] as String?,
    numero: j['numero'] as String?,
    telephone: j['telephone'] as String?,
    fin: _date(j['fin']),
    formule: j['formule'] as String?,
    seancesMois: (j['seances_mois'] as int?) ?? 0,
    photoLe: _date(j['photo_le']),
  );
}

class Inscrit {
  final String membreId;
  final String nom;
  final String? telephone;
  final DateTime? presentLe;

  const Inscrit({required this.membreId, required this.nom, this.telephone, this.presentLe});

  factory Inscrit.fromJson(Json j) => Inscrit(
    membreId: j['membre_id'] as String,
    nom: (j['nom'] as String?) ?? 'Membre',
    telephone: j['telephone'] as String?, // vide pour un coach
    presentLe: j['present_at'] == null ? null : DateTime.parse(j['present_at'] as String).toLocal(),
  );
}

const moyensPaiement = {
  'wave': 'Wave',
  'orange_money': 'Orange Money',
  'especes': 'Espèces',
  'carte': 'Carte bancaire',
};

const categoriesCours = {
  'cardio': 'Cardio',
  'musculation': 'Musculation',
  'combat': 'Combat',
  'mobilite': 'Mobilité',
  'autre': 'Autre',
};

/// Paiement vu par un admin (onglet Gestion)
class Paiement {
  final String id;
  final String membre;
  final String numero;
  final String formule;
  final int montant;
  final String moyen;
  final DateTime date;
  final bool annule;
  final String? motifAnnulation;

  const Paiement({
    required this.id,
    required this.membre,
    required this.numero,
    required this.formule,
    required this.montant,
    required this.moyen,
    required this.date,
    required this.annule,
    this.motifAnnulation,
  });

  factory Paiement.fromJson(Json j) => Paiement(
    id: j['id'] as String,
    membre: ((j['membre'] as Json?)?['nom'] as String?) ?? 'Membre',
    numero: ((j['membre'] as Json?)?['numero'] as String?) ?? '',
    formule: ((j['formules'] as Json?)?['nom'] as String?) ?? 'Formule',
    montant: j['montant'] as int,
    moyen: j['moyen_paiement'] as String,
    date: DateTime.parse(j['created_at'] as String).toLocal(),
    annule: j['annule'] as bool,
    motifAnnulation: j['motif_annulation'] as String?,
  );
}

/// Résumé du mois pour l'onglet Gestion (fonction rapport_business)
class ResumeMois {
  final int ca;
  final int caPrecedent;
  final int paiements;
  final int actifs;
  final int nouveaux;
  final int echus;
  final int renouveles;
  final int aRelancer;
  final int aSecuriser;
  final int aRisque;

  const ResumeMois({
    required this.ca,
    required this.caPrecedent,
    required this.paiements,
    required this.actifs,
    required this.nouveaux,
    required this.echus,
    required this.renouveles,
    required this.aRelancer,
    required this.aSecuriser,
    required this.aRisque,
  });

  factory ResumeMois.fromJson(Json r) {
    final k = r['kpis'] as Json;
    final relancer = (r['a_relancer'] as List).cast<Json>();
    int n(String c) => (k[c] as num?)?.toInt() ?? 0;
    return ResumeMois(
      ca: n('ca'),
      caPrecedent: n('ca_prec'),
      paiements: n('paiements'),
      actifs: n('actifs'),
      nouveaux: n('nouveaux'),
      echus: n('echus'),
      renouveles: n('renouveles'),
      aRelancer: relancer.length,
      aSecuriser: relancer.fold(0, (s, m) => s + ((m['prix'] as num?)?.toInt() ?? 0)),
      aRisque: (r['a_risque'] as List).length,
    );
  }
}

// ---------------------------------------------------------------------
// Coach IA (programme d'entraînement généré par l'IA : Gemini ou Claude)
// ---------------------------------------------------------------------

int _entier(Object? v, [int defaut = 0]) => v is num ? v.toInt() : defaut;

/// Accès au coach IA et quotas restants (fonction SQL mon_coach_ia)
class EtatCoachIa {
  final bool autorise;
  final String? motif;
  final int programmesRestants;
  final DateTime? prochainProgramme;
  final int messagesRestants;
  final int limiteProgrammes;
  final int limiteMessages;

  const EtatCoachIa({
    required this.autorise,
    this.motif,
    this.programmesRestants = 0,
    this.prochainProgramme,
    this.messagesRestants = 0,
    this.limiteProgrammes = 0,
    this.limiteMessages = 0,
  });

  factory EtatCoachIa.fromJson(Json j) => EtatCoachIa(
    autorise: (j['autorise'] as bool?) ?? false,
    motif: j['motif'] as String?,
    programmesRestants: _entier(j['programmes_restants']),
    prochainProgramme: _date(j['prochain_programme']),
    messagesRestants: _entier(j['messages_restants']),
    limiteProgrammes: _entier(j['limite_programmes']),
    limiteMessages: _entier(j['limite_messages']),
  );
}

class ExerciceIa {
  final String nom;
  final int series;
  final String repetitions;
  final int reposSec;
  final String? conseil;

  const ExerciceIa({
    required this.nom,
    required this.series,
    required this.repetitions,
    required this.reposSec,
    this.conseil,
  });

  factory ExerciceIa.fromJson(Json j) => ExerciceIa(
    nom: (j['nom'] as String?) ?? 'Exercice',
    series: _entier(j['series'], 1),
    repetitions: '${j['repetitions'] ?? ''}',
    reposSec: _entier(j['repos_sec']),
    conseil: (j['conseil'] as String?)?.trim().isEmpty ?? true ? null : j['conseil'] as String,
  );

  /// « 4 × 10-12 · repos 90 s »
  String get dosage => '$series × $repetitions${reposSec > 0 ? ' · repos $reposSec s' : ''}';
}

class SeanceIa {
  final String jour;
  final String titre;
  final int dureeMin;
  final String echauffement;
  final List<ExerciceIa> exercices;
  final String retourAuCalme;

  const SeanceIa({
    required this.jour,
    required this.titre,
    required this.dureeMin,
    required this.echauffement,
    required this.exercices,
    required this.retourAuCalme,
  });

  factory SeanceIa.fromJson(Json j) => SeanceIa(
    jour: (j['jour'] as String?) ?? '',
    titre: (j['titre'] as String?) ?? 'Séance',
    dureeMin: _entier(j['duree_min']),
    echauffement: (j['echauffement'] as String?) ?? '',
    exercices: [
      for (final e in (j['exercices'] as List?) ?? const []) ExerciceIa.fromJson(Map<String, dynamic>.from(e as Map)),
    ],
    retourAuCalme: (j['retour_au_calme'] as String?) ?? '',
  );
}

class ProgrammeIa {
  final String id;
  final String titre;
  final String resume;
  final int dureeSemaines;
  final List<SeanceIa> seances;
  final String progression;
  final List<String> conseils;
  final Json questionnaire;
  final DateTime creeLe;
  final DateTime majLe;

  const ProgrammeIa({
    required this.id,
    required this.titre,
    required this.resume,
    required this.dureeSemaines,
    required this.seances,
    required this.progression,
    required this.conseils,
    required this.questionnaire,
    required this.creeLe,
    required this.majLe,
  });

  factory ProgrammeIa.fromJson(Json j) {
    final p = Map<String, dynamic>.from(j['programme'] as Map);
    return ProgrammeIa(
      id: j['id'] as String,
      titre: (p['titre'] as String?) ?? 'Mon programme',
      resume: (p['resume'] as String?) ?? '',
      dureeSemaines: _entier(p['duree_semaines'], 4),
      seances: [for (final s in (p['seances'] as List?) ?? const []) SeanceIa.fromJson(Map<String, dynamic>.from(s as Map))],
      progression: (p['progression'] as String?) ?? '',
      conseils: [for (final c in (p['conseils'] as List?) ?? const []) '$c'],
      questionnaire: Map<String, dynamic>.from((j['questionnaire'] as Map?) ?? const {}),
      creeLe: DateTime.parse(j['created_at'] as String),
      majLe: DateTime.parse((j['updated_at'] ?? j['created_at']) as String),
    );
  }
}

class MessageCoachIa {
  final bool duMembre;
  final String contenu;
  final DateTime date;

  const MessageCoachIa({required this.duMembre, required this.contenu, required this.date});

  factory MessageCoachIa.fromJson(Json j) => MessageCoachIa(
    duMembre: j['role'] == 'user',
    contenu: j['contenu'] as String,
    date: DateTime.parse(j['created_at'] as String),
  );
}
