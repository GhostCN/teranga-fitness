// Ma carte : QR code d'accès, formule en cours et historique des règlements
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/liens.dart';
import '../../core/qr_dynamique.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../widgets/photo_membre.dart';
import '../../widgets/ui.dart';

class CartePage extends ConsumerWidget {
  const CartePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profil = ref.watch(profilProvider).value;
    final abonnements = ref.watch(mesAbonnementsProvider);
    if (profil == null) return const Scaffold(body: Center(child: CircularProgressIndicator(color: TF.lime)));

    final prenom = profil.nom.split(' ').first;
    final equipe = profil.estCoach || profil.estStaff;
    final liste = abonnements.value;
    // Membre sans abonnement en cours ni à venir : les formules passent avant le QR
    final sansFormule = !equipe && liste != null && !liste.any((a) => !a.fin.isBefore(aujourdhui()));
    final nouveau = sansFormule && liste.isEmpty;

    return Scaffold(
      appBar: EnteteTF(
        page: 'Ma carte',
        onProfil: () => context.go(profil.estCoach ? Routes.profilCoach : Routes.profil),
      ),
      body: RefreshIndicator(
        color: TF.lime,
        onRefresh: () {
          ref.invalidate(maDemandeProvider);
          return ref.refresh(mesAbonnementsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 32),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nanga def, ${prenom.isEmpty ? 'champion' : prenom} ! 👋',
                        style: TF.titre(24, poids: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text('Membre depuis ${moisAnnee(profil.creeLe)} • ', style: TF.corps(13, couleur: TF.texte2)),
                          Pastille('#${profil.numero}', couleur: TF.lime, point: false),
                        ],
                      ),
                    ],
                  ),
                ),
                PhotoMembre(
                  membreId: profil.id,
                  nom: profil.nom,
                  aPhoto: profil.photoLe != null,
                  taille: 56,
                  statut: TF.succes,
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (sansFormule) ...[
              if (!nouveau) _FormuleEnCours(abonnements: liste),
              _Catalogue(nouveau: nouveau, formuleActuelle: liste.firstOrNull?.formule),
              const SizedBox(height: 8),
              _QrReplie(profil: profil),
              if (!nouveau) ...[
                const TitreSection('Historique des abonnements'),
                CarteTF(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < liste.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _LigneHistorique(liste[i]),
                      ],
                    ],
                  ),
                ),
              ],
            ] else
              CartePass(profil: profil),
            // Coachs et équipe : accès permanent, pas d'abonnement à afficher
            if (sansFormule)
              const SizedBox.shrink()
            else if (equipe)
              CarteTF(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(color: TF.limeContainer, shape: BoxShape.circle),
                      child: Icon(profil.estCoach ? Icons.sports_rounded : Icons.badge_outlined, color: TF.lime),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profil.estCoach ? 'Accès coach' : 'Accès équipe',
                            style: TF.corps(16, poids: FontWeight.w700),
                          ),
                          Text(
                            'Accès permanent à la salle, sans abonnement. Présentez ce QR code à l’accueil.',
                            style: TF.corps(13, couleur: TF.texte2),
                          ),
                        ],
                      ),
                    ),
                    const Pastille('Actif', couleur: TF.lime),
                  ],
                ),
              )
            else
              ...abonnements.when(
                loading: () => [const Squelette(lignes: 2, hauteur: 120)],
                error: (e, _) => [EtatErreur(erreur: e, onReessayer: () => ref.invalidate(mesAbonnementsProvider))],
                data:
                    (liste) => [
                      _FormuleEnCours(abonnements: liste),
                      TitreSection(
                        'Historique des abonnements',
                        droite: liste.isEmpty ? null : '${liste.length} règlement${liste.length > 1 ? 's' : ''}',
                      ),
                      if (liste.isEmpty)
                        const EtatVide(
                          icone: Icons.receipt_long_outlined,
                          titre: 'Aucun abonnement pour le moment',
                          texte: 'Passez à l’accueil pour activer votre première formule.',
                        )
                      else
                        CarteTF(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (var i = 0; i < liste.length; i++) ...[
                                if (i > 0) const Divider(height: 1),
                                _LigneHistorique(liste[i]),
                              ],
                            ],
                          ),
                        ),
                    ],
              ),
            const SizedBox(height: 8),
            if (!sansFormule)
              CarteTF(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(color: TF.sureleve, shape: BoxShape.circle),
                      child: const Icon(Icons.open_in_full_rounded, color: TF.lime, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Présentez simplement ce QR code à l’accueil ou au tourniquet.',
                        style: TF.corps(13, couleur: TF.texte2),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Carte d'accès avec QR dynamique (membre, coach, et équipe sur l'écran d'accueil staff)
class CartePass extends ConsumerStatefulWidget {
  const CartePass({super.key, required this.profil});
  final Profil profil;

  @override
  ConsumerState<CartePass> createState() => _CartePassState();
}

class _CartePassState extends ConsumerState<CartePass> {
  Timer? _minuteur;

  @override
  void initState() {
    super.initState();
    // Redessine chaque seconde : compte à rebours, et nouveau code toutes les 30 s
    _minuteur = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profil;
    final heure = DateTime.now().add(ref.watch(decalageHorlogeProvider).value ?? Duration.zero);
    final code = codeAcces(numero: p.numero, secret: p.qrToken, pas: pasQr(heure));
    final restantes = secondesRestantesQr(heure);

    return CarteTF(
      fond: TF.sureleve,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: TF.limeContainer, borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.badge_outlined, color: TF.lime, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PASS CLUB TERANGA', style: TF.etiquette()),
                    Text('Corniche & Almadies', style: TF.corps(16, poids: FontWeight.w600)),
                  ],
                ),
              ),
              const Pastille('SCAN LIVE', couleur: TF.lime),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(TF.rQr)),
            child: Column(
              children: [
                Row(
                  children: [
                    Text('TERANGA GATE KEY', style: TF.etiquette(couleur: TF.fond)),
                    const Spacer(),
                    const Icon(Icons.verified_user_outlined, color: TF.fond, size: 18),
                  ],
                ),
                const SizedBox(height: 12),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    QrImageView(
                      key: ValueKey(code),
                      data: code,
                      size: 220,
                      backgroundColor: Colors.white,
                      errorCorrectionLevel: QrErrorCorrectLevel.H,
                      eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: TF.fond),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: TF.fond,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(color: TF.lime, shape: BoxShape.circle),
                        child: const Icon(Icons.check_rounded, color: TF.fond, size: 22),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // Compte à rebours : un QR figé (capture d'écran) se repère tout de suite
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: restantes / periodeQr,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFE6E8EC),
                    color: restantes <= 5 ? TF.alerte : TF.fond,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Nouveau code dans $restantes s',
                  style: TF.corps(12, poids: FontWeight.w600, couleur: const Color(0xFF5C616E)),
                ),
                const SizedBox(height: 10),
                Text(p.nom.toUpperCase(), style: TF.titre(20, couleur: TF.fond), textAlign: TextAlign.center),
                Text(
                  p.estCoach
                      ? 'Coach · #${p.numero}'
                      : p.estStaff
                      ? 'Équipe · #${p.numero}'
                      : 'Adhérent #${p.numero}',
                  style: TF.corps(13, poids: FontWeight.w600, couleur: const Color(0xFF7A3A00)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lock_clock_outlined, color: TF.lime, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Code personnel qui change toutes les 30 secondes et ne sert qu’une fois. '
                  'Une capture d’écran ne permet pas d’entrer.',
                  style: TF.corps(13, couleur: TF.texte2),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FormuleEnCours extends ConsumerWidget {
  const _FormuleEnCours({required this.abonnements});
  final List<Abonnement> abonnements;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reglages = ref.watch(reglagesProvider).value ?? Reglages.parDefaut;
    final demande = ref.watch(maDemandeProvider).value;
    final jour = aujourdhui();
    final enCours = abonnements.where((a) => !a.debut.isAfter(jour) && !a.fin.isBefore(jour)).firstOrNull;
    // Fin réelle en tenant compte des renouvellements déjà payés
    final finMax = abonnements.isEmpty ? null : abonnements.first.fin;
    final restants = enCours == null ? 0 : joursRestants(finMax);
    final bientot = enCours != null && restants <= 7;
    final dernier = abonnements.firstOrNull;
    final message =
        demande != null
            ? 'Bonjour, j’ai demandé la formule ${demande.formule} dans l’application. Comment puis-je la régler ?'
            : 'Bonjour, je souhaite renouveler mon abonnement ${dernier?.formule ?? ''}.'.replaceAll('  ', ' ');

    return CarteTF(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('FORMULE EN COURS', style: TF.etiquette()),
                    const SizedBox(height: 2),
                    Text(enCours?.formule ?? 'Aucune formule active', style: TF.corps(18, poids: FontWeight.w700)),
                  ],
                ),
              ),
              if (enCours != null)
                Pastille('Actif · $restants jour${restants > 1 ? 's' : ''}', couleur: bientot ? TF.alerte : TF.lime)
              else
                const Pastille('Inactif', couleur: TF.inactif),
            ],
          ),
          if (enCours != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: TF.sureleve, borderRadius: BorderRadius.circular(12)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.notifications_active_outlined, color: bientot ? TF.alerte : TF.lime),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Échéance : ${dateLongue(finMax!)}',
                                style: TF.corps(15, poids: FontWeight.w700),
                              ),
                            ),
                            Text('J-$restants', style: TF.corps(12, poids: FontWeight.w700, couleur: TF.texte2)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Renouvelez avant l’échéance pour éviter toute coupure à l’entrée.',
                          style: TF.corps(13, couleur: TF.texte2),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (demande != null) ...[const SizedBox(height: 14), _DemandeEnAttente(demande, enCours: enCours != null)],
          const SizedBox(height: 14),
          if (enCours == null && demande == null)
            BoutonLime(
              label: 'Une question ? Écrire à l’accueil',
              icone: Icons.chat_outlined,
              onPressed: () => ouvrirWhatsApp(reglages.whatsapp, 'Bonjour, j’aimerais reprendre un abonnement.'),
            )
          else if (enCours == null)
            BoutonLime(
              label: 'Régler ma demande via WhatsApp',
              icone: Icons.bolt_rounded,
              onPressed: () => ouvrirWhatsApp(reglages.whatsapp, message),
            )
          else ...[
            BoutonLime(
              label:
                  demande != null ? 'Régler ma demande via WhatsApp' : 'Renouveler · ${montant(dernier!.montant)} FCFA',
              icone: Icons.bolt_rounded,
              onPressed: () => ouvrirWhatsApp(reglages.whatsapp, message),
            ),
            const SizedBox(height: 10),
            BoutonSecondaire(
              label: demande != null ? 'Choisir une autre formule' : 'Changer de formule',
              icone: Icons.swap_horiz_rounded,
              onPressed:
                  () => choisirFormule(
                    context,
                    actuelle: demande?.formuleId,
                    formuleActuelle: dernier?.formule,
                    abonnementEnCours: true,
                  ),
            ),
          ],
          // Boutons de paiement affichés seulement si la salle a renseigné ses liens marchands
          if (reglages.lienWave != null || reglages.codeOm != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (reglages.lienWave != null)
                  Expanded(
                    child: BoutonPaiement(
                      label: 'Wave',
                      couleur: TF.wave,
                      icone: Icons.account_balance_wallet_outlined,
                      onPressed: () => ouvrirLien(reglages.lienWave!),
                    ),
                  ),
                if (reglages.lienWave != null && reglages.codeOm != null) const SizedBox(width: 10),
                if (reglages.codeOm != null)
                  Expanded(
                    child: BoutonPaiement(
                      label: 'Orange Money',
                      couleur: TF.orangeMoney,
                      icone: Icons.payments_outlined,
                      onPressed:
                          () => showModalBottomSheet<void>(
                            context: context,
                            builder:
                                (_) => Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text('Paiement Orange Money', style: TF.titre(20, poids: FontWeight.w700)),
                                      const SizedBox(height: 12),
                                      Text('Code marchand', style: TF.corps(14, couleur: TF.texte2)),
                                      Text(reglages.codeOm!, style: TF.titre(32, couleur: TF.orangeMoney)),
                                      const SizedBox(height: 12),
                                      Text(
                                        'Montrez la confirmation de paiement à l’accueil pour activer votre abonnement.',
                                        style: TF.corps(14, couleur: TF.texte2),
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                ),
                          ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Formule demandée, en attente de paiement à l'accueil
class _DemandeEnAttente extends ConsumerStatefulWidget {
  const _DemandeEnAttente(this.demande, {required this.enCours});
  final DemandeFormule demande;
  final bool enCours;

  @override
  ConsumerState<_DemandeEnAttente> createState() => _DemandeEnAttenteState();
}

class _DemandeEnAttenteState extends ConsumerState<_DemandeEnAttente> {
  bool _chargement = false;

  Future<void> _annuler() async {
    setState(() => _chargement = true);
    try {
      await Depot.annulerDemandeFormule();
      ref.invalidate(maDemandeProvider);
      if (mounted) afficherMessage(context, 'Demande annulée');
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.demande;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 6),
      decoration: BoxDecoration(
        color: TF.wave.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: TF.wave.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.hourglass_top_rounded, color: TF.wave),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Demande : ${d.formule}${d.prix != null ? ' · ${montant(d.prix!)} FCFA' : ''}',
                      style: TF.corps(15, poids: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.enCours
                          ? 'Réglez-la à l’accueil : elle démarrera à la fin de votre abonnement en cours.'
                          : 'Réglez-la à l’accueil pour l’activer.',
                      style: TF.corps(13, couleur: TF.texte2),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _chargement ? null : _annuler,
              child: Text(_chargement ? 'Annulation…' : 'Annuler la demande'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Liste des formules : le membre en choisit une, l'équipe la voit à l'accueil
Future<void> choisirFormule(
  BuildContext context, {
  required String? actuelle,
  String? formuleActuelle,
  required bool abonnementEnCours,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (c) => _ChoixFormule(actuelle: actuelle, formuleActuelle: formuleActuelle, enCours: abonnementEnCours),
  );
}

class _ChoixFormule extends ConsumerStatefulWidget {
  const _ChoixFormule({required this.actuelle, required this.formuleActuelle, required this.enCours});
  final String? actuelle;
  final String? formuleActuelle;
  final bool enCours;

  @override
  ConsumerState<_ChoixFormule> createState() => _ChoixFormuleState();
}

class _ChoixFormuleState extends ConsumerState<_ChoixFormule> {
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(TF.marge, 24, TF.marge, 24),
          children: [
            Text('Choisir une formule', style: TF.titre(22, poids: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              widget.enCours
                  ? 'L’accueil verra votre choix. Une fois réglée, la nouvelle formule démarre à la fin de votre abonnement en cours : vous ne perdez aucun jour.'
                  : 'L’accueil verra votre choix. La formule est activée dès son règlement.',
              style: TF.corps(14, couleur: TF.texte2),
            ),
            const SizedBox(height: 16),
            _ListeFormules(
              demandee: widget.actuelle,
              formuleActuelle: widget.formuleActuelle,
              apresChoix: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// Membre sans formule active : les formules, leur contenu et leur prix, avant le QR
class _Catalogue extends ConsumerWidget {
  const _Catalogue({required this.nouveau, this.formuleActuelle});
  final bool nouveau;
  final String? formuleActuelle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demande = ref.watch(maDemandeProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (nouveau) ...[
          CarteTF(
            fond: TF.sureleve,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Bienvenue au club !', style: TF.corps(18, poids: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  'Choisissez votre formule ci-dessous, puis réglez-la à l’accueil (Wave, Orange Money, espèces ou carte). '
                  'Votre carte d’accès s’active aussitôt.',
                  style: TF.corps(14, couleur: TF.texte2),
                ),
                if (demande != null) ...[const SizedBox(height: 14), _DemandeEnAttente(demande, enCours: false)],
              ],
            ),
          ),
        ],
        TitreSection(nouveau ? 'Nos formules' : 'Reprendre une formule', icone: Icons.card_membership_rounded),
        _ListeFormules(demandee: demande?.formuleId, formuleActuelle: formuleActuelle),
      ],
    );
  }
}

class _ListeFormules extends ConsumerStatefulWidget {
  const _ListeFormules({required this.demandee, this.formuleActuelle, this.apresChoix});
  final String? demandee;
  final String? formuleActuelle;
  final VoidCallback? apresChoix;

  @override
  ConsumerState<_ListeFormules> createState() => _ListeFormulesState();
}

class _ListeFormulesState extends ConsumerState<_ListeFormules> {
  String? _envoi;

  Future<void> _choisir(Formule f) async {
    setState(() => _envoi = f.id);
    try {
      await Depot.demanderFormule(f.id);
      HapticFeedback.mediumImpact();
      ref.invalidate(maDemandeProvider);
      if (!mounted) return;
      widget.apresChoix?.call();
      afficherMessage(context, 'Demande envoyée : ${f.nom}. Réglez-la à l’accueil.');
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _envoi = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final formules = ref.watch(formulesProvider);
    return formules.when(
      loading: () => const Squelette(lignes: 3, hauteur: 88),
      error: (e, _) => EtatErreur(erreur: e, onReessayer: () => ref.invalidate(formulesProvider)),
      data:
          (liste) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final f in liste)
                _CarteFormule(
                  f,
                  demandee: f.id == widget.demandee,
                  actuelle: f.nom == widget.formuleActuelle,
                  envoi: _envoi == f.id,
                  onChoisir: _envoi == null && f.id != widget.demandee ? () => _choisir(f) : null,
                ),
            ],
          ),
    );
  }
}

class _CarteFormule extends StatelessWidget {
  const _CarteFormule(this.f, {required this.demandee, required this.actuelle, required this.envoi, this.onChoisir});
  final Formule f;
  final bool demandee;
  final bool actuelle;
  final bool envoi;
  final VoidCallback? onChoisir;

  @override
  Widget build(BuildContext context) {
    final parJour = f.dureeJours > 1 ? (f.prix / f.dureeJours).round() : null;
    return CarteTF(
      accent: demandee ? TF.wave : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(f.nom, style: TF.corps(17, poids: FontWeight.w700)),
                    if (demandee)
                      const Pastille('Demandée', couleur: TF.wave, point: false)
                    else if (actuelle)
                      const Pastille('Dernière formule', couleur: TF.lime, point: false),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [PrixFcfa(f.prix, taille: 20), Text(f.dureeLisible, style: TF.corps(12, couleur: TF.texte2))],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              '${f.dureeJours} jour${f.dureeJours > 1 ? 's' : ''}',
              if (f.description != null && f.description!.isNotEmpty) f.description!,
            ].join(' • '),
            style: TF.corps(14, couleur: TF.texte2),
          ),
          if (parJour != null) ...[
            const SizedBox(height: 2),
            Text('Soit ${montant(parJour)} FCFA par jour', style: TF.corps(12, couleur: TF.texte3)),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child:
                demandee
                    ? const BoutonSecondaire(label: 'Demande envoyée', icone: Icons.check_rounded, onPressed: null)
                    : BoutonSecondaire(
                      label: 'Choisir ${f.nom}',
                      icone: Icons.add_rounded,
                      chargement: envoi,
                      onPressed: onChoisir,
                    ),
          ),
        ],
      ),
    );
  }
}

/// QR replié tant que le membre n'a pas de formule : il sert à l'accueil pour le retrouver et encaisser
class _QrReplie extends StatefulWidget {
  const _QrReplie({required this.profil});
  final Profil profil;

  @override
  State<_QrReplie> createState() => _QrReplieState();
}

class _QrReplieState extends State<_QrReplie> {
  bool _ouvert = false;

  @override
  Widget build(BuildContext context) {
    if (_ouvert) return CartePass(profil: widget.profil);
    return CarteTF(
      onTap: () => setState(() => _ouvert = true),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(color: TF.sureleve, shape: BoxShape.circle),
            child: const Icon(Icons.qr_code_2_rounded, color: TF.lime),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mon QR code', style: TF.corps(16, poids: FontWeight.w700)),
                Text(
                  'À présenter à l’accueil pour régler votre formule. Il ouvrira la salle une fois l’abonnement actif.',
                  style: TF.corps(13, couleur: TF.texte2),
                ),
              ],
            ),
          ),
          const Icon(Icons.expand_more_rounded, color: TF.texte2),
        ],
      ),
    );
  }
}

class _LigneHistorique extends StatelessWidget {
  const _LigneHistorique(this.a);
  final Abonnement a;

  static const _couleurs = {
    'wave': TF.wave,
    'orange_money': TF.orangeMoney,
    'especes': TF.especes,
    'carte': TF.carteBancaire,
  };
  static const _icones = {
    'wave': Icons.waves_rounded,
    'orange_money': Icons.phone_android_rounded,
    'especes': Icons.payments_outlined,
    'carte': Icons.credit_card_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final jour = aujourdhui();
    final (statut, couleurStatut) =
        a.fin.isBefore(jour)
            ? ('Terminé', TF.inactif)
            : a.debut.isAfter(jour)
            ? ('À venir', TF.wave)
            : ('Actif', TF.lime);
    final couleur = _couleurs[a.moyenPaiement] ?? TF.texte2;

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: TF.sureleve, borderRadius: BorderRadius.circular(12)),
            child: Icon(_icones[a.moyenPaiement] ?? Icons.receipt_outlined, color: couleur),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.formule, style: TF.corps(15, poids: FontWeight.w700)),
                Text(
                  a.debut == a.fin ? dateCourte(a.debut) : '${dateCourte(a.debut)} au ${dateCourte(a.fin)}',
                  style: TF.corps(13, couleur: TF.texte2),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    Pastille(moyensPaiement[a.moyenPaiement] ?? a.moyenPaiement, couleur: couleur, point: false),
                    Pastille(statut, couleur: couleurStatut, point: false),
                  ],
                ),
              ],
            ),
          ),
          PrixFcfa(a.montant, taille: 17),
        ],
      ),
    );
  }
}
