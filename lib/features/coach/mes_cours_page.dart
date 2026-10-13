// Espace coach : ses cours (aujourd'hui et à venir), leurs inscrits et l'appel
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../widgets/ui.dart';
import '../membre/planning_page.dart' show iconesCategorie;
import '../staff/cours_page.dart' show AppelInscrits;

class MesCoursPage extends ConsumerWidget {
  const MesCoursPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cours = ref.watch(mesCoursCoachProvider);
    final profil = ref.watch(profilProvider).value;

    return Scaffold(
      appBar: EnteteTF(page: 'Mes cours', onProfil: () => context.go(Routes.profilCoach)),
      body: RefreshIndicator(
        color: TF.lime,
        onRefresh: () => ref.refresh(mesCoursCoachProvider.future),
        child: cours.when(
          loading:
              () => ListView(
                padding: const EdgeInsets.all(TF.marge),
                children: const [Squelette(lignes: 3, hauteur: 150)],
              ),
          error:
              (e, _) => ListView(
                padding: const EdgeInsets.all(TF.marge),
                children: [EtatErreur(erreur: e, onReessayer: () => ref.invalidate(mesCoursCoachProvider))],
              ),
          data: (liste) {
            final aujourdhuiListe = liste.where((c) => DateUtils.isSameDay(c.debut, DateTime.now())).toList();
            final aVenir =
                liste
                    .where((c) => c.debut.isAfter(DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 1))))
                    .toList();
            final semaine = liste.where((c) => c.debut.isBefore(DateTime.now().add(const Duration(days: 7)))).toList();
            final places = semaine.fold<int>(0, (s, c) => s + c.capacite);
            final inscrits = semaine.fold<int>(0, (s, c) => s + c.inscrits);

            return ListView(
              padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 32),
              children: [
                Text(
                  'Bonjour ${profil?.nom.split(' ').first ?? 'coach'} 👋',
                  style: TF.titre(24, poids: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text('Vos cours et l’appel des inscrits', style: TF.corps(14, couleur: TF.texte2)),
                const SizedBox(height: 16),
                CarteTF(
                  child: Row(
                    children: [
                      _Stat('Cours sur 7 j', '${semaine.length}'),
                      _Stat('Inscrits', '$inscrits'),
                      _Stat('Remplissage', places == 0 ? '—' : '${(inscrits * 100 / places).round()} %'),
                    ],
                  ),
                ),
                const TitreSection('Aujourd’hui', droite: 'Appel'),
                if (aujourdhuiListe.isEmpty)
                  const EtatVide(icone: Icons.event_available_outlined, titre: 'Pas de cours aujourd’hui'),
                for (final c in aujourdhuiListe) _CarteCoursCoach(c, ouvert: true),
                const TitreSection('À venir', droite: '14 prochains jours'),
                if (aVenir.isEmpty)
                  const EtatVide(
                    icone: Icons.calendar_month_outlined,
                    titre: 'Aucun cours programmé',
                    texte: 'Le planning est géré par l’administration du club.',
                  ),
                for (final c in aVenir) _CarteCoursCoach(c),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.valeur);
  final String label;
  final String valeur;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: TF.etiquette()),
        const SizedBox(height: 4),
        Text(valeur, style: TF.titre(22, poids: FontWeight.w700)),
      ],
    ),
  );
}

class _CarteCoursCoach extends StatefulWidget {
  const _CarteCoursCoach(this.c, {this.ouvert = false});
  final Cours c;
  final bool ouvert;

  @override
  State<_CarteCoursCoach> createState() => _CarteCoursCoachState();
}

class _CarteCoursCoachState extends State<_CarteCoursCoach> {
  late bool _appel = widget.ouvert && widget.c.inscrits > 0;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final taux = c.capacite == 0 ? 0.0 : c.inscrits / c.capacite;
    return CarteTF(
      accent: _appel ? TF.lime : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${DateUtils.isSameDay(c.debut, DateTime.now()) ? '' : '${jourCourt(c.debut)} ${c.debut.day} · '}${heure(c.debut)}',
                  style: TF.titre(18, couleur: _appel ? TF.lime : TF.texte),
                ),
              ),
              Pastille(
                c.complet ? 'Complet' : '${c.inscrits}/${c.capacite}',
                couleur: c.complet ? TF.danger : (taux >= 0.8 ? TF.lime : TF.wave),
                icone: Icons.group_outlined,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(c.titre, style: TF.corps(17, poids: FontWeight.w700)),
          Row(
            children: [
              Icon(iconesCategorie[c.categorie] ?? Icons.sports_rounded, size: 15, color: TF.texte2),
              const SizedBox(width: 6),
              Text(
                '${c.dureeMin} min${c.salle != null ? '  •  ${c.salle}' : ''}',
                style: TF.corps(13, couleur: TF.texte2),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: taux.clamp(0, 1),
              minHeight: 6,
              color: TF.lime,
              backgroundColor: TF.sureleve,
            ),
          ),
          const SizedBox(height: 12),
          BoutonSecondaire(
            label: _appel ? 'Masquer la liste' : (c.inscrits == 0 ? 'Aucun inscrit' : 'Inscrits et appel'),
            icone: _appel ? Icons.expand_less_rounded : Icons.checklist_rounded,
            couleur: TF.lime,
            onPressed: c.inscrits == 0 ? null : () => setState(() => _appel = !_appel),
          ),
          if (_appel) AppelInscrits(coursId: c.id),
        ],
      ),
    );
  }
}
