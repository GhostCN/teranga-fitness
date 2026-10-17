// Validation d'un encaissement : choix de la formule et du moyen de paiement
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/liens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../widgets/photo_membre.dart';
import '../../widgets/ui.dart';

class EncaissementPage extends ConsumerStatefulWidget {
  const EncaissementPage({super.key, required this.membre});
  final MembreStaff membre;

  @override
  ConsumerState<EncaissementPage> createState() => _EncaissementPageState();
}

class _EncaissementPageState extends ConsumerState<EncaissementPage> {
  String? _formuleId;
  String _moyen = 'wave';
  bool _chargement = false;
  late DemandeFormule? _demande = widget.membre.demande;

  Future<void> _ecarterDemande() async {
    try {
      await Depot.annulerDemandeFormule(widget.membre.id);
      ref.invalidate(membresProvider);
      if (!mounted) return;
      setState(() => _demande = null);
      afficherMessage(context, 'Demande écartée');
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    }
  }

  static const _moyens = [
    ('wave', 'Wave', 'QR code / push mobile', Icons.waves_rounded, TF.wave),
    ('orange_money', 'Orange Money', 'Code marchand', Icons.phone_android_rounded, TF.orangeMoney),
    ('especes', 'Espèces', 'Caisse comptoir FCFA', Icons.payments_outlined, TF.especes),
    ('carte', 'Carte bancaire', 'TPE Visa / Mastercard', Icons.credit_card_rounded, TF.carteBancaire),
  ];

  Future<void> _encaisser(Formule f) async {
    final m = widget.membre;
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (c) => AlertDialog(
            backgroundColor: TF.sureleve,
            title: Text('Confirmer l’encaissement', style: TF.titre(20, poids: FontWeight.w700)),
            content: Text(
              '${f.nom} pour ${m.nom}\n${montant(f.prix)} FCFA en ${moyensPaiement[_moyen]}',
              style: TF.corps(15, couleur: TF.texte2),
            ),
            actions: [
              TextButton(onPressed: () => c.pop(false), child: const Text('Annuler')),
              FilledButton(onPressed: () => c.pop(true), child: const Text('Encaisser')),
            ],
          ),
    );
    if (ok != true) return;

    setState(() => _chargement = true);
    try {
      await Depot.encaisser(membreId: m.id, formuleId: f.id, moyen: _moyen);
      HapticFeedback.heavyImpact();
      ref.invalidate(membresProvider);
      if (!mounted) return;
      afficherMessage(context, '${f.nom} activé pour ${m.nom}');
      context.pop();
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.membre;
    final formules = ref.watch(formulesProvider);
    final j = joursRestants(m.fin);
    final (texteStatut, couleurStatut) =
        j == 0
            ? (m.fin == null ? 'Aucun abonnement' : 'Expiré', TF.danger)
            : j <= 7
            ? ('Expire dans ${j}j', TF.alerte)
            : ('Actif · ${j}j', TF.lime);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            const LogoTF(taille: 34),
            const SizedBox(width: 12),
            Text('Validation encaissement', style: TF.titre(19, poids: FontWeight.w700)),
          ],
        ),
      ),
      body: formules.when(
        loading: () => const Center(child: CircularProgressIndicator(color: TF.lime)),
        error:
            (e, _) => Padding(
              padding: const EdgeInsets.all(TF.marge),
              child: EtatErreur(erreur: e, onReessayer: () => ref.invalidate(formulesProvider)),
            ),
        data: (liste) {
          // Présélectionne la formule demandée dans l'app, sinon l'habituelle, sinon la mensuelle
          _formuleId ??=
              (liste.where((f) => f.id == _demande?.formuleId).firstOrNull ??
                      liste.where((f) => f.nom == m.formule).firstOrNull ??
                      liste.where((f) => f.dureeJours == 30).firstOrNull ??
                      liste.firstOrNull)
                  ?.id;
          final choisie = liste.where((f) => f.id == _formuleId).firstOrNull;

          return ListView(
            padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 32),
            children: [
              if (j > 0 && j <= 7)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: TF.alerte.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(color: TF.alerte, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Renouvellement prioritaire',
                          style: TF.corps(14, poids: FontWeight.w600, couleur: TF.alerte),
                        ),
                      ),
                      Text('ÉCHÉANCE J-$j', style: TF.etiquette(couleur: TF.alerte)),
                    ],
                  ),
                ),
              CarteTF(
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PhotoMembre(
                          membreId: m.id,
                          nom: m.nom,
                          aPhoto: m.photoLe != null,
                          taille: 72,
                          statut: couleurStatut,
                          modifiable: true,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(m.nom, style: TF.titre(21, poids: FontWeight.w700)),
                              Text('#${m.numero}', style: TF.corps(13, poids: FontWeight.w600, couleur: TF.texte2)),
                              if (m.telephone != null)
                                InkWell(
                                  onTap: () => appeler(m.telephone!),
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.phone_outlined, size: 16, color: TF.wave),
                                        const SizedBox(width: 6),
                                        Text(telephoneLisible(m.telephone), style: TF.corps(14, couleur: TF.wave)),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Pastille(texteStatut, couleur: couleurStatut, icone: Icons.timer_outlined),
                      ],
                    ),
                    if (m.fin != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: TF.sureleve, borderRadius: BorderRadius.circular(12)),
                        child: Row(
                          children: [
                            const Icon(Icons.open_in_full_rounded, size: 18, color: TF.texte2),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${m.formule ?? 'Formule'} actuel :',
                                style: TF.corps(14, couleur: TF.texte2),
                              ),
                            ),
                            Text('Fin le ${dateCourte(m.fin!)}', style: TF.corps(15, poids: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (_demande != null)
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.fromLTRB(14, 12, 4, 4),
                  decoration: BoxDecoration(
                    color: TF.wave.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.phone_iphone_rounded, size: 20, color: TF.wave),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Demandé dans l’app : ${_demande!.formule}',
                              style: TF.corps(14, poids: FontWeight.w700),
                            ),
                          ),
                          Text(dateCourte(_demande!.date), style: TF.corps(12, couleur: TF.texte2)),
                          const SizedBox(width: 10),
                        ],
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(onPressed: _ecarterDemande, child: const Text('Écarter la demande')),
                      ),
                    ],
                  ),
                ),
              const TitreSection('1. Formule à souscrire', icone: Icons.card_membership_rounded),
              for (final f in liste)
                _CarteChoixFormule(
                  f,
                  selectionnee: f.id == _formuleId,
                  habituelle: f.nom == m.formule,
                  demandee: f.id == _demande?.formuleId,
                  onTap: () => setState(() => _formuleId = f.id),
                ),
              const TitreSection('2. Mode d’encaissement', icone: Icons.payments_outlined),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.55,
                children: [
                  for (final (id, label, detail, icone, couleur) in _moyens)
                    _TuileMoyen(
                      label: label,
                      detail: detail,
                      icone: icone,
                      couleur: couleur,
                      selectionne: _moyen == id,
                      onTap: () => setState(() => _moyen = id),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              CarteTF(
                child: Row(
                  children: [
                    const Icon(Icons.receipt_long_outlined, color: TF.lime),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Le nouvel abonnement démarre le lendemain de l’échéance actuelle, ou aujourd’hui s’il est expiré.',
                        style: TF.corps(13, couleur: TF.texte2),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              BoutonLime(
                label: choisie == null ? 'Choisissez une formule' : 'Encaisser · ${montant(choisie.prix)} FCFA',
                icone: Icons.check_circle_outline_rounded,
                chargement: _chargement,
                onPressed: choisie == null ? null : () => _encaisser(choisie),
              ),
              if (m.telephone != null) ...[
                const SizedBox(height: 10),
                BoutonSecondaire(
                  label: 'Relancer sur WhatsApp',
                  icone: Icons.chat_outlined,
                  couleur: TF.especes,
                  onPressed:
                      () => ouvrirWhatsApp(
                        m.telephone!,
                        'Bonjour ${m.nom.split(' ').first}, c’est l’accueil Teranga Fitness. '
                        '${m.fin != null ? 'Votre abonnement se termine le ${dateCourte(m.fin!)}. ' : ''}'
                        'On vous attend pour le renouveler 💪',
                      ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _CarteChoixFormule extends StatelessWidget {
  const _CarteChoixFormule(
    this.f, {
    required this.selectionnee,
    required this.habituelle,
    this.demandee = false,
    required this.onTap,
  });

  final Formule f;
  final bool selectionnee;
  final bool habituelle;
  final bool demandee;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CarteTF(
      onTap: onTap,
      fond: selectionnee ? TF.sureleve : TF.carte,
      accent: selectionnee ? TF.lime : null,
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 28,
            height: 28,
            decoration: BoxDecoration(color: selectionnee ? TF.lime : TF.sureleve, shape: BoxShape.circle),
            child: Icon(Icons.check_rounded, size: 18, color: selectionnee ? TF.surLime : TF.texte3),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(f.nom, style: TF.corps(16, poids: FontWeight.w700)),
                    if (demandee) const Pastille('Demandée', couleur: TF.wave, point: false),
                    if (habituelle) const Pastille('Habituel', couleur: TF.lime, point: false),
                  ],
                ),
                Text(
                  '${f.dureeJours} jour${f.dureeJours > 1 ? 's' : ''}${f.description != null ? ' • ${f.description}' : ''}',
                  style: TF.corps(13, couleur: TF.texte2),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PrixFcfa(f.prix, taille: 20, couleur: selectionnee ? TF.lime : TF.texte),
        ],
      ),
    );
  }
}

class _TuileMoyen extends StatelessWidget {
  const _TuileMoyen({
    required this.label,
    required this.detail,
    required this.icone,
    required this.couleur,
    required this.selectionne,
    required this.onTap,
  });

  final String label;
  final String detail;
  final IconData icone;
  final Color couleur;
  final bool selectionne;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selectionne ? couleur : TF.carte,
      borderRadius: BorderRadius.circular(TF.rCarte),
      child: InkWell(
        borderRadius: BorderRadius.circular(TF.rCarte),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TF.rCarte),
            border: Border.all(color: selectionne ? couleur : TF.bord),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor:
                        selectionne ? Colors.white.withValues(alpha: 0.2) : couleur.withValues(alpha: 0.18),
                    child: Icon(icone, size: 20, color: selectionne ? Colors.white : couleur),
                  ),
                  const Spacer(),
                  if (selectionne) const Icon(Icons.check_circle_outline_rounded, color: Colors.white),
                ],
              ),
              const Spacer(),
              Text(label, style: TF.corps(15, poids: FontWeight.w700, couleur: Colors.white)),
              Text(
                detail,
                style: TF.corps(11, poids: FontWeight.w600, couleur: selectionne ? Colors.white70 : TF.texte2),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
