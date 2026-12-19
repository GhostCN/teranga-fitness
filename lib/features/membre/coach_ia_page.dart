// Coach IA : programme d'entraînement personnalisé (généré par Claude), séances détaillées,
// accès au questionnaire et à la conversation avec le coach IA
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../widgets/ui.dart';

class CoachIaPage extends ConsumerWidget {
  const CoachIaPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(etatCoachIaProvider);
    final programme = ref.watch(monProgrammeIaProvider);

    Future<void> rafraichir() async {
      ref.invalidate(etatCoachIaProvider);
      ref.invalidate(monProgrammeIaProvider);
      await ref.read(monProgrammeIaProvider.future);
    }

    return Scaffold(
      appBar: EnteteTF(page: 'Coach IA', onProfil: () => context.go(Routes.profil)),
      body: RefreshIndicator(
        color: TF.lime,
        onRefresh: rafraichir,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 32),
          children: [
            Row(
              children: [
                Expanded(child: Text('Mon programme', style: TF.titre(26))),
                const Pastille('IA', couleur: TF.lime, icone: Icons.auto_awesome_rounded),
              ],
            ),
            const SizedBox(height: 4),
            Text('Un plan d’entraînement sur mesure, ajustable à tout moment', style: TF.corps(14, couleur: TF.texte2)),
            const SizedBox(height: 16),
            // Pendant un rafraîchissement, les données précédentes restent affichées
            if (etat.hasError && !etat.hasValue || programme.hasError && !programme.hasValue)
              EtatErreur(erreur: etat.error ?? programme.error!, onReessayer: rafraichir)
            else if (etat.hasValue && programme.hasValue)
              _Contenu(etat: etat.requireValue, programme: programme.requireValue)
            else
              const Squelette(lignes: 3, hauteur: 120),
          ],
        ),
      ),
    );
  }
}

class _Contenu extends StatelessWidget {
  const _Contenu({required this.etat, required this.programme});

  final EtatCoachIa etat;
  final ProgrammeIa? programme;

  @override
  Widget build(BuildContext context) {
    final p = programme;
    if (!etat.autorise) {
      return Column(
        children: [
          EtatVide(
            icone: Icons.lock_outline_rounded,
            titre: 'Coach IA réservé aux abonnés',
            texte: etat.motif ?? 'Un abonnement en cours est nécessaire.',
          ),
          BoutonLime(
            label: 'Voir les formules',
            icone: Icons.card_membership_rounded,
            onPressed: () => context.go(Routes.carte),
          ),
        ],
      );
    }
    if (p == null) return _Accueil(etat: etat);
    return _Programme(programme: p, etat: etat);
  }
}

// ---------------------------------------------------------------------
// Premier usage : présentation et bouton vers le questionnaire
// ---------------------------------------------------------------------

class _Accueil extends StatelessWidget {
  const _Accueil({required this.etat});

  final EtatCoachIa etat;

  @override
  Widget build(BuildContext context) {
    const etapes = [
      (Icons.checklist_rounded, 'Réponds à quelques questions', 'Objectif, niveau, disponibilités, blessures éventuelles.'),
      (Icons.auto_awesome_rounded, 'Reçois ton programme', 'Séances détaillées : exercices, séries, répétitions, repos.'),
      (Icons.chat_bubble_outline_rounded, 'Ajuste avec le coach IA', 'Pose tes questions, remplace un exercice, adapte ta semaine.'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CarteTF(
          accent: TF.lime,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ton coach personnel, 24 h/24', style: TF.titre(20, poids: FontWeight.w700)),
              const SizedBox(height: 12),
              for (final (icone, titre, texte) in etapes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(color: TF.limeContainer, shape: BoxShape.circle),
                        child: Icon(icone, color: TF.lime, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(titre, style: TF.corps(15, poids: FontWeight.w700)),
                            Text(texte, style: TF.corps(13, couleur: TF.texte2)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        BoutonLime(
          label: 'Créer mon programme',
          icone: Icons.arrow_forward_rounded,
          onPressed: etat.programmesRestants > 0 ? () => context.push(Routes.questionnaireIa) : null,
        ),
        const SizedBox(height: 12),
        const _Avertissement(),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// Programme actif
// ---------------------------------------------------------------------

class _Programme extends StatelessWidget {
  const _Programme({required this.programme, required this.etat});

  final ProgrammeIa programme;
  final EtatCoachIa etat;

  @override
  Widget build(BuildContext context) {
    final p = programme;
    final prochain = etat.prochainProgramme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CarteTF(
          accent: TF.lime,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p.titre, style: TF.titre(21, poids: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Pastille('${p.seances.length} séances / sem.', couleur: TF.lime, point: false),
                  Pastille('${p.dureeSemaines} semaines', couleur: TF.texte2, point: false),
                ],
              ),
              if (p.resume.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(p.resume, style: TF.corps(14, couleur: TF.texte2)),
              ],
              const SizedBox(height: 8),
              Text(
                p.majLe.isAfter(p.creeLe.add(const Duration(minutes: 1)))
                    ? 'Créé le ${dateCourte(p.creeLe.toLocal())} · ajusté le ${dateCourte(p.majLe.toLocal())}'
                    : 'Créé le ${dateCourte(p.creeLe.toLocal())}',
                style: TF.corps(12, couleur: TF.texte3),
              ),
            ],
          ),
        ),
        BoutonLime(
          label: 'Discuter avec le coach IA',
          icone: Icons.chat_bubble_outline_rounded,
          onPressed: () => context.push(Routes.chatIa),
        ),
        const TitreSection('Mes séances', icone: Icons.fitness_center_rounded),
        for (final s in p.seances) _CarteSeance(seance: s),
        if (p.progression.isNotEmpty) ...[
          const TitreSection('Progression', icone: Icons.trending_up_rounded),
          CarteTF(child: Text(p.progression, style: TF.corps(14, couleur: TF.texte2))),
        ],
        if (p.conseils.isNotEmpty) ...[
          const TitreSection('Conseils', icone: Icons.lightbulb_outline_rounded),
          CarteTF(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final c in p.conseils)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(Icons.check_rounded, size: 16, color: TF.lime),
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(c, style: TF.corps(14, couleur: TF.texte2))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        BoutonSecondaire(
          label: 'Nouveau programme',
          icone: Icons.refresh_rounded,
          onPressed: etat.programmesRestants > 0 ? () => context.push(Routes.questionnaireIa) : null,
        ),
        if (etat.programmesRestants == 0 && prochain != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Nouveau programme possible à partir du ${dateLongue(prochain.toLocal())}. '
              'D’ici là, demande des ajustements au coach IA.',
              style: TF.corps(13, couleur: TF.texte2),
              textAlign: TextAlign.center,
            ),
          ),
        const SizedBox(height: 16),
        const _Avertissement(),
      ],
    );
  }
}

class _CarteSeance extends StatelessWidget {
  const _CarteSeance({required this.seance});

  final SeanceIa seance;

  @override
  Widget build(BuildContext context) {
    final s = seance;
    return CarteTF(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          iconColor: TF.lime,
          collapsedIconColor: TF.texte2,
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          title: Text(s.jour.toUpperCase(), style: TF.etiquette(couleur: TF.lime)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              '${s.titre}${s.dureeMin > 0 ? ' · ${s.dureeMin} min' : ''}',
              style: TF.corps(16, poids: FontWeight.w700),
            ),
          ),
          children: [
            if (s.echauffement.isNotEmpty) _Bloc(titre: 'Échauffement', texte: s.echauffement),
            Text('EXERCICES', style: TF.etiquette()),
            const SizedBox(height: 6),
            for (final (i, e) in s.exercices.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: TF.sureleve, borderRadius: BorderRadius.circular(8)),
                      child: Text('${i + 1}', style: TF.corps(12, poids: FontWeight.w700, couleur: TF.lime)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.nom, style: TF.corps(15, poids: FontWeight.w600)),
                          Text(e.dosage, style: TF.corps(13, poids: FontWeight.w600, couleur: TF.lime)),
                          if (e.conseil != null) Text(e.conseil!, style: TF.corps(13, couleur: TF.texte2)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (s.retourAuCalme.isNotEmpty) _Bloc(titre: 'Retour au calme', texte: s.retourAuCalme),
          ],
        ),
      ),
    );
  }
}

class _Bloc extends StatelessWidget {
  const _Bloc({required this.titre, required this.texte});

  final String titre;
  final String texte;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titre.toUpperCase(), style: TF.etiquette()),
        const SizedBox(height: 4),
        Text(texte, style: TF.corps(14, couleur: TF.texte2)),
      ],
    ),
  );
}

class _Avertissement extends StatelessWidget {
  const _Avertissement();

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Icon(Icons.info_outline_rounded, size: 16, color: TF.texte3),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          'Programme généré par une intelligence artificielle, sans avis médical. '
          'En cas de douleur ou de malaise, arrête l’exercice et parles-en à un coach de la salle.',
          style: TF.corps(12, couleur: TF.texte3),
        ),
      ),
    ],
  );
}
