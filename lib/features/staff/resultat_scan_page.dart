// Fiche adhérent après un scan : accès autorisé ou refusé, visible de loin
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../widgets/photo_membre.dart';
import '../../widgets/ui.dart';

class ResultatScanPage extends ConsumerWidget {
  const ResultatScanPage({super.key, required this.resultat});
  final ResultatScan resultat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = resultat;
    final ok = r.autorise;
    final couleur = ok ? TF.lime : const Color(0xFFB3121B);
    final nom = r.nom ?? 'Inconnu';

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const LogoTF(taille: 34),
            const SizedBox(width: 12),
            Text('Fiche adhérent', style: TF.titre(21, poids: FontWeight.w700)),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 24),
          children: [
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: TF.carte, borderRadius: BorderRadius.circular(TF.rCarte)),
              child: Column(
                children: [
                  Container(
                    color: couleur,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                    child: Row(
                      children: [
                        Icon(
                          ok ? Icons.verified_outlined : Icons.gpp_bad_outlined,
                          color: ok ? TF.surLime : Colors.white,
                          size: 30,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              ok ? 'ACCÈS AUTORISÉ' : 'ACCÈS REFUSÉ',
                              style: TF.titre(24, couleur: ok ? TF.surLime : Colors.white),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: (ok ? TF.surLime : Colors.white).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            heure(DateTime.now()),
                            style: TF.titre(18, couleur: ok ? TF.surLime : Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                PhotoMembre(
                                  membreId: r.membreId,
                                  nom: nom,
                                  aPhoto: r.photoLe != null,
                                  taille: 116,
                                  modifiable: r.membreId != null,
                                ),
                                Positioned(
                                  right: -4,
                                  bottom: -4,
                                  child: CircleAvatar(
                                    radius: 16,
                                    backgroundColor: ok ? TF.lime : TF.danger,
                                    child: Icon(
                                      ok ? Icons.check_rounded : Icons.close_rounded,
                                      size: 20,
                                      color: ok ? TF.surLime : Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (r.numero != null) Text('ADHÉRENT #${r.numero}', style: TF.etiquette()),
                                  Text(nom.toUpperCase(), style: TF.titre(26)),
                                  const SizedBox(height: 4),
                                  if (ok)
                                    Pastille(r.formule ?? 'Abonnement actif', couleur: TF.lime)
                                  else
                                    Text(
                                      r.motif ?? 'Accès refusé',
                                      style: TF.corps(15, couleur: const Color(0xFFFF8A80)),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (r.membreId != null && r.photoLe == null) ...[
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              const Icon(Icons.photo_camera_outlined, size: 18, color: TF.alerte),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Pas encore de photo : touchez l’avatar pour la prendre maintenant.',
                                  style: TF.corps(13, poids: FontWeight.w600, couleur: TF.alerte),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 18),
                        if (ok)
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(color: TF.sureleve, borderRadius: BorderRadius.circular(12)),
                            child: Row(
                              children: [
                                if (r.equipe) ...[
                                  Expanded(child: _Info('Accès', 'Permanent')),
                                  Expanded(
                                    child: _Info('Statut', r.role == 'coach' ? 'Coach du club' : 'Équipe Teranga'),
                                  ),
                                ] else ...[
                                  Expanded(child: _Info('Expiration', r.fin != null ? dateCourte(r.fin!) : '—')),
                                  Expanded(
                                    child: _Info(
                                      'Fréquentation',
                                      '${r.seancesMois} séance${r.seancesMois > 1 ? 's' : ''} ce mois',
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        else ...[
                          if (r.membreId != null && (r.fin == null || r.fin!.isBefore(aujourdhui())))
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFF3A1014),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.warning_amber_rounded, color: Color(0xFFFF8A80)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          r.fin == null
                                              ? 'Aucun abonnement'
                                              : 'Expiré depuis ${aujourdhui().difference(r.fin!).inDays} jour${aujourdhui().difference(r.fin!).inDays > 1 ? 's' : ''}',
                                          style: TF.corps(16, poids: FontWeight.w700, couleur: const Color(0xFFFF8A80)),
                                        ),
                                        if (r.fin != null)
                                          Text(
                                            'Date butoir dépassée : ${dateCourte(r.fin!)}',
                                            style: TF.corps(13, couleur: TF.texte2),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (r.membreId != null && (r.fin == null || r.fin!.isBefore(aujourdhui()))) ...[
                            const SizedBox(height: 14),
                            BoutonLime(
                              label: 'Renouveler maintenant',
                              icone: Icons.autorenew_rounded,
                              onPressed: () => _encaisser(context, ref),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            BoutonLime(
              label: 'Scanner le suivant',
              icone: Icons.qr_code_scanner_rounded,
              onPressed: () => context.pop(),
            ),
          ],
        ),
      ),
    );
  }

  // Ouvre l'encaissement pour ce membre, avec ses infos à jour
  Future<void> _encaisser(BuildContext context, WidgetRef ref) async {
    final membres = await ref.read(membresProvider.future);
    final m = membres.where((m) => m.id == resultat.membreId).firstOrNull;
    if (m != null && context.mounted) context.push(Routes.encaissement, extra: m);
  }
}

class _Info extends StatelessWidget {
  const _Info(this.label, this.valeur);
  final String label;
  final String valeur;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: TF.corps(13, poids: FontWeight.w600, couleur: TF.texte2)),
      const SizedBox(height: 4),
      Text(valeur, style: TF.corps(16, poids: FontWeight.w700)),
    ],
  );
}
