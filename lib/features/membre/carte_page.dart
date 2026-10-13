// Ma carte : QR code d'accès, formule en cours et historique des règlements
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
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../widgets/ui.dart';

class CartePage extends ConsumerWidget {
  const CartePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profil = ref.watch(profilProvider).value;
    final abonnements = ref.watch(mesAbonnementsProvider);
    if (profil == null) return const Scaffold(body: Center(child: CircularProgressIndicator(color: TF.lime)));

    final prenom = profil.nom.split(' ').first;

    return Scaffold(
      appBar: EnteteTF(
        page: 'Ma carte',
        onProfil: () => context.go(profil.estCoach ? Routes.profilCoach : Routes.profil),
      ),
      body: RefreshIndicator(
        color: TF.lime,
        onRefresh: () => ref.refresh(mesAbonnementsProvider.future),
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
                AvatarInitiales(profil.nom, taille: 56, statut: TF.succes),
              ],
            ),
            const SizedBox(height: 20),
            _CartePass(profil: profil),
            // Coachs et équipe : accès permanent, pas d'abonnement à afficher
            if (profil.estCoach || profil.estStaff)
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

class _CartePass extends ConsumerStatefulWidget {
  const _CartePass({required this.profil});
  final Profil profil;

  @override
  ConsumerState<_CartePass> createState() => _CartePassState();
}

class _CartePassState extends ConsumerState<_CartePass> {
  bool _regeneration = false;

  Future<void> _regenerer() async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (c) => AlertDialog(
            backgroundColor: TF.sureleve,
            title: Text('Nouveau QR code ?', style: TF.titre(20, poids: FontWeight.w700)),
            content: Text(
              'L’ancien QR code ne fonctionnera plus. À utiliser si quelqu’un d’autre l’a en sa possession.',
              style: TF.corps(14, couleur: TF.texte2),
            ),
            actions: [
              TextButton(onPressed: () => c.pop(false), child: const Text('Annuler')),
              FilledButton(onPressed: () => c.pop(true), child: const Text('Régénérer')),
            ],
          ),
    );
    if (ok != true) return;
    setState(() => _regeneration = true);
    try {
      await Depot.regenererQr();
      ref.invalidate(profilProvider);
      HapticFeedback.mediumImpact();
      if (mounted) afficherMessage(context, 'Nouveau QR code généré');
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _regeneration = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profil;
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
                      data: p.qrToken,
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
                const SizedBox(height: 12),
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
          const SizedBox(height: 16),
          BoutonSecondaire(
            label: 'Régénérer mon QR code',
            icone: Icons.sync_rounded,
            chargement: _regeneration,
            onPressed: _regenerer,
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
    final jour = aujourdhui();
    final enCours = abonnements.where((a) => !a.debut.isAfter(jour) && !a.fin.isBefore(jour)).firstOrNull;
    // Fin réelle en tenant compte des renouvellements déjà payés
    final finMax = abonnements.isEmpty ? null : abonnements.first.fin;
    final restants = enCours == null ? 0 : joursRestants(finMax);
    final bientot = enCours != null && restants <= 7;
    final dernier = abonnements.firstOrNull;
    final message = 'Bonjour, je souhaite renouveler mon abonnement ${dernier?.formule ?? ''}.'.replaceAll('  ', ' ');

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
          const SizedBox(height: 14),
          BoutonLime(
            label: dernier != null ? 'Renouveler · ${montant(dernier.montant)} FCFA' : 'Choisir une formule',
            icone: Icons.bolt_rounded,
            onPressed: () => ouvrirWhatsApp(reglages.whatsapp, message),
          ),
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
