// Questionnaire du coach IA : objectif, niveau, disponibilités, contraintes.
// À l'envoi, la fonction serveur « coach-ia » génère le programme avec Claude (20 à 60 s).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/config.dart';
import '../../data/providers.dart';
import '../../widgets/ui.dart';

const _objectifs = {
  'perte_poids': ('Perte de poids', Icons.local_fire_department_rounded),
  'prise_muscle': ('Prise de muscle', Icons.fitness_center_rounded),
  'force': ('Force', Icons.sports_gymnastics_rounded),
  'endurance': ('Endurance', Icons.directions_run_rounded),
  'remise_forme': ('Remise en forme', Icons.favorite_border_rounded),
  'mobilite': ('Mobilité', Icons.self_improvement_rounded),
};

const _niveaux = {'debutant': 'Débutant', 'intermediaire': 'Intermédiaire', 'avance': 'Avancé'};
const _durees = [30, 45, 60, 75, 90];
const _jours = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];

class QuestionnaireIaPage extends ConsumerStatefulWidget {
  const QuestionnaireIaPage({super.key});

  @override
  ConsumerState<QuestionnaireIaPage> createState() => _QuestionnaireIaPageState();
}

class _QuestionnaireIaPageState extends ConsumerState<QuestionnaireIaPage> {
  String? _objectif;
  String? _niveau;
  int _seances = 3;
  int _duree = 60;
  final _joursPreferes = <String>{};
  String? _sexe;
  final _age = TextEditingController();
  final _contraintes = TextEditingController();
  final _preferences = TextEditingController();
  bool _envoi = false;

  @override
  void initState() {
    super.initState();
    // Reprend les réponses du programme précédent, s'il existe
    final q = ref.read(monProgrammeIaProvider).value?.questionnaire;
    if (q != null && q.isNotEmpty) {
      _objectif = _objectifs.containsKey(q['objectif']) ? q['objectif'] as String : null;
      _niveau = _niveaux.containsKey(q['niveau']) ? q['niveau'] as String : null;
      _seances = (q['jours_par_semaine'] as num?)?.toInt().clamp(2, 6) ?? 3;
      _duree = _durees.contains(q['duree_seance_min']) ? q['duree_seance_min'] as int : 60;
      _joursPreferes.addAll([for (final j in (q['jours_preferes'] as List?) ?? const []) '$j']);
      _sexe = q['sexe'] as String?;
      _age.text = q['age'] == null ? '' : '${q['age']}';
      _contraintes.text = (q['contraintes'] as String?) ?? '';
      _preferences.text = (q['preferences'] as String?) ?? '';
    }
  }

  @override
  void dispose() {
    _age.dispose();
    _contraintes.dispose();
    _preferences.dispose();
    super.dispose();
  }

  Future<void> _generer() async {
    final age = int.tryParse(_age.text.trim());
    if (_age.text.trim().isNotEmpty && (age == null || age < 15 || age > 90)) {
      afficherMessage(context, 'Indiquez un âge entre 15 et 90 ans', erreur: true);
      return;
    }
    setState(() => _envoi = true);
    try {
      await Depot.genererProgrammeIa({
        'objectif': _objectif,
        'niveau': _niveau,
        'jours_par_semaine': _seances,
        'duree_seance_min': _duree,
        'jours_preferes': [for (final j in _jours) if (_joursPreferes.contains(j)) j],
        'age': age,
        'sexe': _sexe,
        'contraintes': _contraintes.text.trim(),
        'preferences': _preferences.text.trim(),
      });
      HapticFeedback.mediumImpact();
      ref.invalidate(monProgrammeIaProvider);
      ref.invalidate(etatCoachIaProvider);
      if (!mounted) return;
      afficherMessage(context, 'Ton programme est prêt !');
      context.pop();
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final complet = _objectif != null && _niveau != null;
    return PopScope(
      canPop: !_envoi,
      child: Scaffold(
        appBar: AppBar(title: Text('Mon programme sur mesure', style: TF.titre(19, poids: FontWeight.w700))),
        body: _envoi ? const _Generation() : _formulaire(),
        bottomNavigationBar:
            _envoi
                ? null
                : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 12),
                    child: BoutonLime(
                      label: complet ? 'Générer mon programme' : 'Choisis un objectif et un niveau',
                      icone: Icons.auto_awesome_rounded,
                      onPressed: complet ? _generer : null,
                    ),
                  ),
                ),
      ),
    );
  }

  Widget _formulaire() => ListView(
    padding: const EdgeInsets.fromLTRB(TF.marge, 0, TF.marge, 24),
    children: [
      const TitreSection('Ton objectif principal'),
      _choix([
        for (final MapEntry(key: k, value: (label, icone)) in _objectifs.entries)
          ChipFiltre(
            label: label,
            icone: icone,
            selectionne: _objectif == k,
            onTap: () => setState(() => _objectif = k),
          ),
      ]),
      const TitreSection('Ton niveau'),
      _choix([
        for (final MapEntry(key: k, value: label) in _niveaux.entries)
          ChipFiltre(label: label, selectionne: _niveau == k, onTap: () => setState(() => _niveau = k)),
      ]),
      const TitreSection('Séances par semaine'),
      _choix([
        for (var n = 2; n <= 6; n++)
          ChipFiltre(label: '$n', selectionne: _seances == n, onTap: () => setState(() => _seances = n)),
      ]),
      const TitreSection('Durée d’une séance'),
      _choix([
        for (final d in _durees)
          ChipFiltre(label: '$d min', selectionne: _duree == d, onTap: () => setState(() => _duree = d)),
      ]),
      const TitreSection('Jours qui t’arrangent', sousTitre: 'Facultatif'),
      _choix([
        for (final j in _jours)
          ChipFiltre(
            label: j.substring(0, 3),
            selectionne: _joursPreferes.contains(j),
            onTap: () => setState(() => _joursPreferes.contains(j) ? _joursPreferes.remove(j) : _joursPreferes.add(j)),
          ),
      ]),
      const TitreSection('À propos de toi', sousTitre: 'Facultatif, pour mieux adapter le programme'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 110,
            child: TextField(
              controller: _age,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
              decoration: const InputDecoration(hintText: 'Âge', suffixText: 'ans'),
            ),
          ),
          for (final (v, label) in const [('homme', 'Homme'), ('femme', 'Femme')])
            ChipFiltre(label: label, selectionne: _sexe == v, onTap: () => setState(() => _sexe = _sexe == v ? null : v)),
        ],
      ),
      const TitreSection('Blessures ou douleurs ?', sousTitre: 'Ex. genou fragile, mal de dos, reprise après opération'),
      TextField(
        controller: _contraintes,
        maxLines: 3,
        maxLength: 400,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Aucune'),
      ),
      const TitreSection('Tes préférences', sousTitre: 'Ex. j’aime la boxe, je déteste courir, pas de matériel lourd'),
      TextField(
        controller: _preferences,
        maxLines: 3,
        maxLength: 400,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Facultatif'),
      ),
    ],
  );

  Widget _choix(List<Widget> puces) => Wrap(spacing: 8, runSpacing: 8, children: puces);
}

/// Écran d'attente pendant que Claude prépare le programme
class _Generation extends StatelessWidget {
  const _Generation();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 56, height: 56, child: CircularProgressIndicator(color: TF.lime, strokeWidth: 4)),
          const SizedBox(height: 24),
          Text('Ton coach prépare ton programme…', style: TF.titre(20, poids: FontWeight.w700), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
            'Cela prend généralement moins d’une minute. Garde l’application ouverte.',
            style: TF.corps(14, couleur: TF.texte2),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
