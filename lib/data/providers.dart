// Providers Riverpod : lectures Supabase et actions (RPC)
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';
import '../core/notifications.dart';
import 'models.dart';

// ---------------------------------------------------------------------
// Session et profil
// ---------------------------------------------------------------------

final sessionProvider = StreamProvider<Session?>((ref) async* {
  if (!estConfigure) {
    yield null;
    return;
  }
  yield sb.auth.currentSession;
  yield* sb.auth.onAuthStateChange.map((e) => e.session);
});

final profilProvider = FutureProvider<Profil?>((ref) async {
  final session = await ref.watch(sessionProvider.future);
  if (session == null) return null;
  final data = await sb.from('profiles').select().eq('id', session.user.id).single();
  return Profil.fromJson(data);
});

/// Écart entre l'horloge du serveur et celle du téléphone, pour le QR dynamique.
/// Hors connexion : on se fie à l'heure du téléphone.
final decalageHorlogeProvider = FutureProvider<Duration>((ref) async {
  if (!estConfigure) return Duration.zero;
  try {
    final avant = DateTime.now();
    final serveur = (await sb.rpc('heure_serveur') as num).toDouble();
    final apres = DateTime.now();
    final milieu = avant.add(apres.difference(avant) ~/ 2);
    return Duration(milliseconds: (serveur * 1000).round() - milieu.millisecondsSinceEpoch);
  } catch (_) {
    return Duration.zero;
  }
});

// ---------------------------------------------------------------------
// Données publiques
// ---------------------------------------------------------------------

final reglagesProvider = FutureProvider<Reglages>((ref) async {
  if (!estConfigure) return Reglages.parDefaut;
  final data = await sb.from('settings').select().single();
  return Reglages.fromJson(data);
});

final formulesProvider = FutureProvider<List<Formule>>((ref) async {
  if (!estConfigure) return const [];
  final data = await sb.from('formules').select().eq('actif', true).order('ordre', ascending: true);
  return data.map(Formule.fromJson).toList();
});

final planningProvider = FutureProvider<List<Cours>>((ref) async {
  if (!estConfigure) return const [];
  final data = await sb.from('planning').select().order('debut', ascending: true).limit(200);
  return data.map(Cours.fromJson).toList();
});

/// Coachs (comptes) affichés sur la vitrine et proposés à la création d'un cours
final coachsProvider = FutureProvider<List<Coach>>((ref) async {
  if (!estConfigure) return const [];
  final data = await sb.from('coachs_publics').select();
  return data.map(Coach.fromJson).toList();
});

// ---------------------------------------------------------------------
// Espace coach
// ---------------------------------------------------------------------

/// Cours du coach connecté : de la veille aux 14 prochains jours
final mesCoursCoachProvider = FutureProvider<List<Cours>>((ref) async {
  final profil = await ref.watch(profilProvider.future);
  if (profil == null) return const [];
  final data = await sb
      .from('planning')
      .select()
      .eq('coach_id', profil.id)
      .lte('debut', DateTime.now().add(const Duration(days: 14)).toUtc().toIso8601String())
      .order('debut', ascending: true);
  return data.map(Cours.fromJson).toList();
});

// ---------------------------------------------------------------------
// Espace membre
// ---------------------------------------------------------------------

final mesAbonnementsProvider = FutureProvider<List<Abonnement>>((ref) async {
  final profil = await ref.watch(profilProvider.future);
  if (profil == null) return const [];
  final data = await sb
      .from('abonnements')
      .select('id, debut, fin, montant, moyen_paiement, formules(nom)')
      .eq('membre_id', profil.id)
      .eq('annule', false)
      .order('fin', ascending: false);
  return data.map(Abonnement.fromJson).toList();
});

/// Formule demandée par le membre connecté, en attente de paiement à l'accueil
final maDemandeProvider = FutureProvider<DemandeFormule?>((ref) async {
  final profil = await ref.watch(profilProvider.future);
  if (profil == null) return null;
  final data =
      await sb
          .from('demandes_formule')
          .select('formule_id, created_at, formules(nom, prix)')
          .eq('membre_id', profil.id)
          .maybeSingle();
  return data == null ? null : DemandeFormule.fromJson(data);
});

final mesReservationsProvider = FutureProvider<Set<String>>((ref) async {
  final profil = await ref.watch(profilProvider.future);
  if (profil == null) return const {};
  final data = await sb.from('reservations').select('cours_id').eq('membre_id', profil.id);
  return {for (final r in data) r['cours_id'] as String};
});

// Coach IA : accès et quotas, programme actif, conversation
final etatCoachIaProvider = FutureProvider<EtatCoachIa>((ref) async {
  final profil = await ref.watch(profilProvider.future);
  if (profil == null) return const EtatCoachIa(autorise: false, motif: 'Connexion requise');
  final r = await sb.rpc('mon_coach_ia');
  return EtatCoachIa.fromJson(Map<String, dynamic>.from(r as Map));
});

final monProgrammeIaProvider = FutureProvider<ProgrammeIa?>((ref) async {
  final profil = await ref.watch(profilProvider.future);
  if (profil == null) return null;
  final data =
      await sb
          .from('programmes_ia')
          .select('id, questionnaire, programme, created_at, updated_at')
          .eq('membre_id', profil.id)
          .eq('actif', true)
          .maybeSingle();
  return data == null ? null : ProgrammeIa.fromJson(data);
});

final messagesCoachIaProvider = FutureProvider<List<MessageCoachIa>>((ref) async {
  final programme = await ref.watch(monProgrammeIaProvider.future);
  if (programme == null) return const [];
  final data = await sb
      .from('messages_coach_ia')
      .select('role, contenu, created_at')
      .eq('programme_id', programme.id)
      .order('created_at', ascending: true)
      .limit(200);
  return data.map(MessageCoachIa.fromJson).toList();
});

// ---------------------------------------------------------------------
// Espace équipe
// ---------------------------------------------------------------------

final membresProvider = FutureProvider<List<MembreStaff>>((ref) async {
  final data = await sb
      .from('profiles')
      .select(
        'id, nom, telephone, numero, role, abonnements!abonnements_membre_id_fkey(fin, annule, formules(nom)), '
        'demandes_formule(formule_id, created_at, formules(nom, prix))',
      )
      .isFilter('supprime_le', null)
      .order('nom', ascending: true);
  return data.map(MembreStaff.fromJson).toList();
});

final passagesDuJourProvider = FutureProvider<List<Passage>>((ref) async {
  final minuit = DateTime.now().copyWith(hour: 0, minute: 0, second: 0, millisecond: 0, microsecond: 0);
  final data = await sb
      .from('passages')
      .select('id, autorise, motif, formule, equipe, created_at, profiles!passages_membre_id_fkey(nom)')
      .gte('created_at', minuit.toUtc().toIso8601String())
      .order('created_at', ascending: false)
      .limit(100);
  return data.map(Passage.fromJson).toList();
});

/// Photo d'identification d'un membre (fichier privé, lisible par l'équipe et par le membre)
final photoMembreProvider = FutureProvider.family<Uint8List?, String>((ref, membreId) async {
  try {
    return await sb.storage.from('photos').download('$membreId.jpg');
  } on StorageException {
    return null;
  }
});

// Fonction serveur : le coach reçoit les noms sans les téléphones
final inscritsProvider = FutureProvider.family<List<Inscrit>, String>((ref, coursId) async {
  final data = await sb.rpc('inscrits_cours', params: {'p_cours': coursId});
  return [for (final j in data as List) Inscrit.fromJson(Map<String, dynamic>.from(j as Map))];
});

// ---------------------------------------------------------------------
// Gestion (admins)
// ---------------------------------------------------------------------

final resumeMoisProvider = FutureProvider<ResumeMois>((ref) async {
  final n = DateTime.now();
  String jour(DateTime d) => d.toIso8601String().substring(0, 10);
  final r = await sb.rpc('rapport_business', params: {'p_debut': jour(DateTime(n.year, n.month)), 'p_fin': jour(n)});
  return ResumeMois.fromJson(Map<String, dynamic>.from(r as Map));
});

final toutesFormulesProvider = FutureProvider<List<Formule>>((ref) async {
  final data = await sb.from('formules').select().order('ordre', ascending: true);
  return data.map(Formule.fromJson).toList();
});

final paiementsRecentsProvider = FutureProvider<List<Paiement>>((ref) async {
  final data = await sb
      .from('abonnements')
      .select(
        'id, montant, moyen_paiement, annule, motif_annulation, created_at, formules(nom), '
        'membre:profiles!abonnements_membre_id_fkey(nom, numero)',
      )
      .order('created_at', ascending: false)
      .limit(60);
  return data.map(Paiement.fromJson).toList();
});

// ---------------------------------------------------------------------
// Actions
// ---------------------------------------------------------------------

abstract final class Depot {
  /// Connexion par e-mail, ou par numéro de téléphone via la fonction serveur « connexion »
  static Future<void> seConnecter(String identifiant, String motDePasse) async {
    if (identifiant.contains('@')) {
      await sb.auth.signInWithPassword(email: identifiant, password: motDePasse);
      return;
    }
    final session = await _fonction('connexion', {'identifiant': identifiant, 'mot_de_passe': motDePasse});
    await sb.auth.setSession(session['refresh_token'] as String);
  }

  /// Mot de passe oublié, étape 1 : envoie un code à 6 chiffres à l'e-mail du compte
  static Future<String> envoyerCodeMotDePasse(String identifiant) async {
    final r = await _fonction('mot-de-passe-oublie', {'action': 'envoyer', 'identifiant': identifiant});
    return (r['message'] as String?) ?? 'Code envoyé par e-mail.';
  }

  /// Étape 2 : vérifie le code, change le mot de passe et ouvre la session
  static Future<void> reinitialiserMotDePasse(String identifiant, String code, String motDePasse) async {
    final session = await _fonction('mot-de-passe-oublie', {
      'action': 'verifier',
      'identifiant': identifiant,
      'code': code,
      'mot_de_passe': motDePasse,
    });
    await sb.auth.setSession(session['refresh_token'] as String);
  }

  /// Supprime le compte connecté (profil anonymisé, paiements conservés sans nom)
  static Future<void> supprimerMonCompte() async {
    await _fonction('supprimer-compte', const {});
    await sb.auth.signOut(scope: SignOutScope.local);
  }

  /// Coach IA : génère un nouveau programme à partir du questionnaire
  static Future<void> genererProgrammeIa(Map<String, dynamic> questionnaire) =>
      _fonction('coach-ia', {'action': 'generer', 'questionnaire': questionnaire});

  /// Coach IA : envoie un message ; renvoie la réponse et si le programme a changé
  static Future<({String reponse, bool programmeModifie})> discuterCoachIa(String message) async {
    final r = await _fonction('coach-ia', {'action': 'discuter', 'message': message});
    return (reponse: r['reponse'] as String, programmeModifie: (r['programme_modifie'] as bool?) ?? false);
  }

  // Appelle une fonction serveur et renvoie son message d'erreur en français
  static Future<Map<String, dynamic>> _fonction(String nom, Map<String, dynamic> corps) async {
    try {
      final r = await sb.functions.invoke(nom, body: corps);
      return Map<String, dynamic>.from(r.data as Map);
    } on FunctionException catch (e) {
      final details = e.details;
      throw AuthException(
        details is Map && details['error'] is String ? details['error'] as String : 'Service indisponible',
      );
    }
  }

  /// Déconnexion : ce téléphone ne reçoit plus les notifications du compte
  static Future<void> seDeconnecter() async {
    final jeton = jetonNotifications;
    if (jeton != null) {
      try {
        await sb.rpc('retirer_appareil', params: {'p_jeton': jeton});
      } catch (_) {}
    }
    await sb.auth.signOut();
  }

  /// Préférences : 'notif_abonnement', 'notif_cours' ou 'notif_equipe'
  static Future<void> majNotification(String id, String colonne, bool actif) =>
      sb.from('profiles').update({colonne: actif}).eq('id', id);

  static Future<void> reserver(String coursId) => sb.rpc('reserver_cours', params: {'p_cours': coursId});

  static Future<void> annulerReservation(String coursId) => sb.rpc('annuler_reservation', params: {'p_cours': coursId});

  static Future<void> regenererQr() => sb.rpc('regenerer_qr');

  static Future<void> majProfil(String id, {required String nom, required String telephone}) =>
      sb.from('profiles').update({'nom': nom, 'telephone': telephone}).eq('id', id);

  static Future<ResultatScan> validerAcces(String token) async {
    final r = await sb.rpc('valider_acces', params: {'p_token': token});
    return ResultatScan.fromJson(Map<String, dynamic>.from(r as Map));
  }

  /// Entrée saisie par l'accueil avec le numéro TF- (sans QR)
  static Future<ResultatScan> validerAccesNumero(String numero) async {
    final r = await sb.rpc('valider_acces_numero', params: {'p_numero': numero});
    return ResultatScan.fromJson(Map<String, dynamic>.from(r as Map));
  }

  /// Photo prise par l'accueil (remplace la précédente)
  static Future<void> enregistrerPhoto(String membreId, Uint8List octets, {String? type}) async {
    await sb.storage
        .from('photos')
        .uploadBinary(
          '$membreId.jpg',
          octets,
          fileOptions: FileOptions(upsert: true, contentType: type ?? 'image/jpeg', cacheControl: '60'),
        );
    await sb.rpc('photo_enregistree', params: {'p_membre': membreId});
  }

  static Future<void> encaisser({required String membreId, required String formuleId, required String moyen}) =>
      sb.rpc('enregistrer_abonnement', params: {'p_membre': membreId, 'p_formule': formuleId, 'p_moyen': moyen});

  static Future<void> demanderFormule(String formuleId) => sb.rpc('demander_formule', params: {'p_formule': formuleId});

  /// Sans membre : retire sa propre demande. Avec : l'équipe écarte la demande d'un membre
  static Future<void> annulerDemandeFormule([String? membreId]) =>
      sb.rpc('annuler_demande_formule', params: {'p_membre': membreId});

  static Future<void> creerCours({
    required String titre,
    String? coach,
    String? coachId,
    String? salle,
    required String categorie,
    required DateTime debut,
    required int dureeMin,
    required int capacite,
  }) => sb.from('cours').insert({
    'titre': titre,
    'coach': coach,
    'coach_id': coachId,
    'salle': salle,
    'categorie': categorie,
    'debut': debut.toUtc().toIso8601String(),
    'duree_min': dureeMin,
    'capacite': capacite,
  });

  static Future<void> annulerCours(String id) => sb.from('cours').update({'annule': true}).eq('id', id);

  static Future<void> enregistrerFormule({
    String? id,
    required String nom,
    String? description,
    required int dureeJours,
    required int prix,
    required int ordre,
    required bool actif,
  }) {
    final ligne = {
      'nom': nom,
      'description': description,
      'duree_jours': dureeJours,
      'prix': prix,
      'ordre': ordre,
      'actif': actif,
    };
    return id == null ? sb.from('formules').insert(ligne) : sb.from('formules').update(ligne).eq('id', id);
  }

  static Future<void> annulerPaiement(String id, String motif) =>
      sb.rpc('annuler_abonnement', params: {'p_abonnement': id, 'p_motif': motif});

  static Future<void> definirRole(String membreId, String role) =>
      sb.rpc('definir_role', params: {'p_membre': membreId, 'p_role': role});

  static Future<void> majReglages(Map<String, dynamic> valeurs) =>
      sb.from('settings').update({...valeurs, 'updated_at': DateTime.now().toUtc().toIso8601String()}).eq('id', 1);

  static Future<void> pointer(String coursId, String membreId, bool present) => sb
      .from('reservations')
      .update({'present_at': present ? DateTime.now().toUtc().toIso8601String() : null})
      .eq('cours_id', coursId)
      .eq('membre_id', membreId);
}
