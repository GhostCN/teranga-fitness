// Planning des cours : choix du jour, filtre par catégorie, réservation
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../widgets/ui.dart';

const iconesCategorie = {
  'cardio': Icons.bolt_rounded,
  'musculation': Icons.fitness_center_rounded,
  'combat': Icons.sports_mma_rounded,
  'mobilite': Icons.self_improvement_rounded,
  'autre': Icons.sports_gymnastics_rounded,
};

class PlanningPage extends ConsumerStatefulWidget {
  const PlanningPage({super.key});

  @override
  ConsumerState<PlanningPage> createState() => _PlanningPageState();
}

class _PlanningPageState extends ConsumerState<PlanningPage> {
  DateTime _jour = aujourdhui();
  String? _categorie;
  String? _enCours; // cours en cours de réservation / annulation

  Future<void> _basculer(Cours c, bool reserve) async {
    setState(() => _enCours = c.id);
    try {
      if (reserve) {
        await Depot.annulerReservation(c.id);
      } else {
        await Depot.reserver(c.id);
        HapticFeedback.mediumImpact();
      }
      ref.invalidate(planningProvider);
      ref.invalidate(mesReservationsProvider);
      if (mounted) afficherMessage(context, reserve ? 'Place libérée' : 'Place réservée pour ${c.titre}');
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final planning = ref.watch(planningProvider);
    final mesResa = ref.watch(mesReservationsProvider).value ?? const <String>{};
    final jours = List.generate(7, (i) => aujourdhui().add(Duration(days: i)));

    return Scaffold(
      appBar: EnteteTF(page: 'Planning', onProfil: () => context.go(Routes.profil)),
      body: RefreshIndicator(
        color: TF.lime,
        onRefresh: () async {
          ref.invalidate(mesReservationsProvider);
          ref.invalidate(planningProvider);
          await ref.read(planningProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Planning des cours', style: TF.titre(26))),
                      const Pastille('LIVE DAKAR', couleur: TF.lime),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Réservez votre place à l’avance • Almadies & Corniche',
                    style: TF.corps(14, couleur: TF.texte2),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 86,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: TF.marge),
                scrollDirection: Axis.horizontal,
                itemCount: jours.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder:
                    (_, i) => _TuileJour(
                      jour: jours[i],
                      index: i,
                      selectionne: jours[i] == _jour,
                      onTap: () => setState(() => _jour = jours[i]),
                    ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 42,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: TF.marge),
                scrollDirection: Axis.horizontal,
                children: [
                  ChipFiltre(
                    label: 'Tous',
                    icone: Icons.apps_rounded,
                    selectionne: _categorie == null,
                    onTap: () => setState(() => _categorie = null),
                  ),
                  for (final e in categoriesCours.entries.where((e) => e.key != 'autre')) ...[
                    const SizedBox(width: 8),
                    ChipFiltre(
                      label: e.value,
                      icone: iconesCategorie[e.key],
                      selectionne: _categorie == e.key,
                      onTap: () => setState(() => _categorie = e.key),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: TF.marge),
              child: planning.when(
                loading: () => const Squelette(lignes: 3, hauteur: 180),
                error: (e, _) => EtatErreur(erreur: e, onReessayer: () => ref.invalidate(planningProvider)),
                data: (tous) {
                  final liste =
                      tous
                          .where((c) => DateUtils.isSameDay(c.debut, _jour))
                          .where((c) => _categorie == null || c.categorie == _categorie)
                          .toList();
                  return Column(
                    children: [
                      if (liste.isEmpty)
                        EtatVide(
                          icone: Icons.event_busy_rounded,
                          titre: 'Aucun cours ce jour-là',
                          texte:
                              _categorie != null
                                  ? 'Essayez une autre catégorie ou un autre jour.'
                                  : 'Consultez les jours suivants.',
                        ),
                      for (final c in liste)
                        _CarteCours(
                          c,
                          reserve: mesResa.contains(c.id),
                          chargement: _enCours == c.id,
                          onBasculer: () => _basculer(c, mesResa.contains(c.id)),
                        ),
                      const SizedBox(height: 4),
                      CarteTF(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: TF.limeContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.sports_score_rounded, color: TF.lime),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Ponctualité & Teranga', style: TF.corps(15, poids: FontWeight.w700)),
                                  Text(
                                    'Présentez-vous 10 min avant le début du cours pour votre check-in par QR code.',
                                    style: TF.corps(13, couleur: TF.texte2),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TuileJour extends StatelessWidget {
  const _TuileJour({required this.jour, required this.index, required this.selectionne, required this.onTap});

  final DateTime jour;
  final int index;
  final bool selectionne;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final libelle = switch (index) {
      0 => 'AUJ.',
      1 => 'DEMAIN',
      _ => jourCourt(jour),
    };
    final couleur = selectionne ? TF.surLime : TF.texte;
    return Material(
      color: selectionne ? TF.lime : TF.carte,
      borderRadius: BorderRadius.circular(TF.rCarte),
      child: InkWell(
        borderRadius: BorderRadius.circular(TF.rCarte),
        onTap: onTap,
        child: Container(
          width: 68,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TF.rCarte),
            border: Border.all(color: selectionne ? TF.lime : TF.bord),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(libelle, style: TF.corps(11, poids: FontWeight.w700, couleur: selectionne ? couleur : TF.texte2)),
              const SizedBox(height: 2),
              Text('${jour.day}', style: TF.titre(24, couleur: couleur)),
              Text(
                jourCourt(jour),
                style: TF.corps(11, poids: FontWeight.w600, couleur: selectionne ? couleur : TF.texte2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CarteCours extends StatelessWidget {
  const _CarteCours(this.c, {required this.reserve, required this.chargement, required this.onBasculer});

  final Cours c;
  final bool reserve;
  final bool chargement;
  final VoidCallback onBasculer;

  @override
  Widget build(BuildContext context) {
    final commence = c.debut.isBefore(DateTime.now());
    final (textePlaces, couleurPlaces) =
        c.complet
            ? ('Complet (0/${c.capacite})', TF.danger)
            : c.placesRestantes == 1
            ? ('Dernière place ! (1/${c.capacite})', TF.alerte)
            : ('${c.placesRestantes}/${c.capacite} places', TF.succes);

    return CarteTF(
      fond: reserve ? TF.sureleve : TF.carte,
      couleurBord: reserve ? TF.lime.withValues(alpha: 0.4) : TF.bord,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (reserve) const Pastille('Réservé', couleur: TF.lime, icone: Icons.check_circle_outline_rounded),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: reserve ? TF.limeContainer : TF.sureleve,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${heure(c.debut)} – ${heure(c.fin)} (${c.dureeMin} min)',
                  style: TF.corps(12, poids: FontWeight.w700, couleur: reserve ? TF.lime : TF.texte),
                ),
              ),
              Pastille(categoriesCours[c.categorie] ?? 'Autre', couleur: TF.wave, point: false),
              if (reserve)
                Pastille('${c.inscrits}/${c.capacite} places', couleur: TF.texte2, icone: Icons.group_outlined)
              else
                Pastille(textePlaces, couleur: couleurPlaces),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: reserve ? TF.fond : TF.sureleve,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(iconesCategorie[c.categorie] ?? Icons.sports_gymnastics_rounded, color: TF.lime, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.titre,
                      style: TF.titre(19, poids: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (c.coach != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.sports_rounded, size: 16, color: TF.lime),
                          const SizedBox(width: 6),
                          Text('Coach ${c.coach}', style: TF.corps(14, couleur: TF.texte2)),
                        ],
                      ),
                    ],
                    if (c.salle != null)
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 16, color: TF.texte2),
                          const SizedBox(width: 6),
                          Text(c.salle!, style: TF.corps(13, couleur: TF.texte2)),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (commence)
            const BoutonSecondaire(label: 'Cours commencé', icone: Icons.timer_off_outlined, onPressed: null)
          else if (reserve)
            BoutonSecondaire(
              label: 'Annuler ma place',
              icone: Icons.event_busy_outlined,
              couleur: const Color(0xFFFF8A80),
              chargement: chargement,
              onPressed: onBasculer,
            )
          else if (c.complet)
            const BoutonSecondaire(label: 'Cours complet', icone: Icons.block_rounded, onPressed: null)
          else
            BoutonLime(
              label: 'Réserver ma place',
              icone: Icons.event_available_rounded,
              chargement: chargement,
              onPressed: onBasculer,
            ),
        ],
      ),
    );
  }
}
