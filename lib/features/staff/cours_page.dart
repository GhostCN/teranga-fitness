// Gestion des cours : sessions du jour et à venir, appel des inscrits, création
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../widgets/ui.dart';
import '../membre/planning_page.dart' show iconesCategorie;

class CoursStaffPage extends ConsumerWidget {
  const CoursStaffPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planning = ref.watch(planningProvider);

    return Scaffold(
      appBar: EnteteTF(page: 'Cours', staff: true, onProfil: () => context.go(Routes.profil)),
      body: RefreshIndicator(
        color: TF.lime,
        onRefresh: () => ref.refresh(planningProvider.future),
        child: planning.when(
          loading:
              () => ListView(
                padding: const EdgeInsets.all(TF.marge),
                children: const [Squelette(lignes: 3, hauteur: 160)],
              ),
          error:
              (e, _) => ListView(
                padding: const EdgeInsets.all(TF.marge),
                children: [EtatErreur(erreur: e, onReessayer: () => ref.invalidate(planningProvider))],
              ),
          data: (tous) {
            final duJour = tous.where((c) => DateUtils.isSameDay(c.debut, DateTime.now())).toList();
            final aVenir =
                tous
                    .where((c) => c.debut.isAfter(DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 1))))
                    .toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 32),
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Gestion des cours', style: TF.titre(26))),
                    Pastille(
                      '${duJour.length} session${duJour.length > 1 ? 's' : ''}',
                      couleur: TF.lime,
                      icone: Icons.open_in_full_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                BoutonLime(
                  label: 'Nouveau cours',
                  icone: Icons.add_circle_outline_rounded,
                  onPressed:
                      () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => const _FormulaireCours(),
                      ),
                ),
                const TitreSection('Sessions du jour', droite: 'Aujourd’hui'),
                if (duJour.isEmpty)
                  const EtatVide(icone: Icons.event_available_outlined, titre: 'Aucune session aujourd’hui'),
                for (final c in duJour) _CarteCoursStaff(c),
                if (aVenir.isNotEmpty) ...[
                  const TitreSection('À venir', droite: '7 prochains jours'),
                  for (final c in aVenir.where((c) => c.debut.isBefore(DateTime.now().add(const Duration(days: 8)))))
                    _CarteCoursStaff(c, avecJour: true),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CarteCoursStaff extends ConsumerStatefulWidget {
  const _CarteCoursStaff(this.c, {this.avecJour = false});
  final Cours c;
  final bool avecJour;

  @override
  ConsumerState<_CarteCoursStaff> createState() => _CarteCoursStaffState();
}

class _CarteCoursStaffState extends ConsumerState<_CarteCoursStaff> {
  bool _appel = false;

  Future<void> _annuler() async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (c) => AlertDialog(
            backgroundColor: TF.sureleve,
            title: Text('Annuler ce cours ?', style: TF.titre(20, poids: FontWeight.w700)),
            content: Text(
              '${widget.c.titre} disparaîtra du planning des membres. Pensez à prévenir les ${widget.c.inscrits} inscrits.',
              style: TF.corps(14, couleur: TF.texte2),
            ),
            actions: [
              TextButton(onPressed: () => c.pop(false), child: const Text('Non')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: TF.danger, foregroundColor: Colors.white),
                onPressed: () => c.pop(true),
                child: const Text('Oui, annuler'),
              ),
            ],
          ),
    );
    if (ok != true) return;
    try {
      await Depot.annulerCours(widget.c.id);
      ref.invalidate(planningProvider);
      if (mounted) afficherMessage(context, 'Cours annulé');
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final taux = c.capacite == 0 ? 0.0 : c.inscrits / c.capacite;
    final (statut, couleur) =
        c.complet
            ? ('Complet', TF.danger)
            : taux >= 0.8
            ? ('Quasi plein', TF.lime)
            : ('En préparation', TF.wave);
    final barre = c.complet ? const Color(0xFFFF9C9C) : TF.lime;

    return CarteTF(
      accent: _appel ? TF.lime : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: widget.avecJour ? '${jourCourt(c.debut)} ${heure(c.debut)}' : heure(c.debut),
                        style: TF.titre(19, couleur: _appel ? TF.lime : TF.texte),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Pastille(statut, couleur: couleur, point: c.complet),
            ],
          ),
          const SizedBox(height: 4),
          Text(c.titre, style: TF.corps(17, poids: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Row(
            children: [
              Icon(iconesCategorie[c.categorie] ?? Icons.sports_rounded, size: 15, color: TF.texte2),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  [if (c.coach != null) 'Coach ${c.coach}', if (c.salle != null) c.salle].join('  •  '),
                  style: TF.corps(13, couleur: TF.texte2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: TF.sureleve, borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Taux de remplissage (${(taux * 100).round()} %)',
                        style: TF.corps(13, couleur: TF.texte2),
                      ),
                    ),
                    Text('${c.inscrits} / ${c.capacite} inscrits', style: TF.corps(15, poids: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: taux.clamp(0, 1),
                    minHeight: 8,
                    color: barre,
                    backgroundColor: TF.fond,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: BoutonSecondaire(
                  label: _appel ? 'Masquer l’appel' : 'Appel · ${c.inscrits} inscrit${c.inscrits > 1 ? 's' : ''}',
                  icone: _appel ? Icons.expand_less_rounded : Icons.checklist_rounded,
                  couleur: TF.lime,
                  onPressed: c.inscrits == 0 ? null : () => setState(() => _appel = !_appel),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 52,
                height: 52,
                child: IconButton.filled(
                  tooltip: 'Annuler le cours',
                  style: IconButton.styleFrom(backgroundColor: const Color(0xFF3A1014), foregroundColor: TF.danger),
                  onPressed: _annuler,
                  icon: const Icon(Icons.event_busy_outlined),
                ),
              ),
            ],
          ),
          if (_appel) AppelInscrits(coursId: c.id),
        ],
      ),
    );
  }
}

/// Appel des inscrits d'un cours (équipe et coach)
class AppelInscrits extends ConsumerWidget {
  const AppelInscrits({super.key, required this.coursId});
  final String coursId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inscrits = ref.watch(inscritsProvider(coursId));
    return inscrits.when(
      loading:
          () => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator(color: TF.lime)),
          ),
      error:
          (e, _) => Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(messageErreur(e), style: TF.corps(13, couleur: TF.danger)),
          ),
      data: (liste) {
        final presents = liste.where((i) => i.presentLe != null).length;
        return Column(
          children: [
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.verified_user_outlined, color: TF.lime, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text('Appel des présents', style: TF.corps(15, poids: FontWeight.w700))),
                Text(
                  '$presents/${liste.length} pointés',
                  style: TF.corps(13, poids: FontWeight.w600, couleur: TF.texte2),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final i in liste)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: TF.sureleve, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  children: [
                    AvatarInitiales(i.nom, taille: 40, fond: TF.fond),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(i.nom, style: TF.corps(15, poids: FontWeight.w600)),
                          Text(
                            i.presentLe != null ? 'Pointé à ${heure(i.presentLe!)}' : 'En attente',
                            style: TF.corps(
                              12,
                              poids: FontWeight.w600,
                              couleur: i.presentLe != null ? TF.lime : TF.texte2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () async {
                        try {
                          await Depot.pointer(coursId, i.membreId, i.presentLe == null);
                          ref.invalidate(inscritsProvider(coursId));
                        } catch (e) {
                          if (context.mounted) afficherMessage(context, messageErreur(e), erreur: true);
                        }
                      },
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: i.presentLe != null ? TF.lime : TF.fond,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: i.presentLe != null ? TF.lime : TF.bord, width: 2),
                        ),
                        child: i.presentLe != null ? const Icon(Icons.check_rounded, color: TF.surLime) : null,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _FormulaireCours extends ConsumerStatefulWidget {
  const _FormulaireCours();

  @override
  ConsumerState<_FormulaireCours> createState() => _FormulaireCoursState();
}

class _FormulaireCoursState extends ConsumerState<_FormulaireCours> {
  final _titre = TextEditingController();
  String? _coachId; // compte coach affecté au cours (obligatoire)
  final _salle = TextEditingController();
  String _categorie = 'cardio';
  DateTime _date = DateUtils.dateOnly(DateTime.now().add(const Duration(days: 1)));
  TimeOfDay _heure = const TimeOfDay(hour: 18, minute: 0);
  int _duree = 60;
  int _places = 15;
  bool _chargement = false;

  @override
  void dispose() {
    _titre.dispose();
    _salle.dispose();
    super.dispose();
  }

  Future<void> _creer() async {
    if (_titre.text.trim().isEmpty) {
      afficherMessage(context, 'Indiquez le titre du cours', erreur: true);
      return;
    }
    final coach = (ref.read(coachsProvider).value ?? const <Coach>[]).where((c) => c.id == _coachId).firstOrNull;
    if (coach == null) {
      afficherMessage(context, 'Choisissez le coach du cours', erreur: true);
      return;
    }
    final debut = DateTime(_date.year, _date.month, _date.day, _heure.hour, _heure.minute);
    if (debut.isBefore(DateTime.now())) {
      afficherMessage(context, 'Choisissez une date à venir', erreur: true);
      return;
    }
    setState(() => _chargement = true);
    try {
      await Depot.creerCours(
        titre: _titre.text.trim(),
        coach: coach.nom,
        coachId: coach.id,
        salle: _salle.text.trim().isEmpty ? null : _salle.text.trim(),
        categorie: _categorie,
        debut: debut,
        dureeMin: _duree,
        capacite: _places,
      );
      ref.invalidate(planningProvider);
      if (mounted) {
        Navigator.pop(context);
        afficherMessage(context, 'Cours ajouté au planning');
      }
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  Widget _compteur(String label, int valeur, int pas, int min, int max, ValueChanged<int> onChange) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: TF.carte, borderRadius: BorderRadius.circular(TF.rChamp)),
      child: Column(
        children: [
          Text(label, style: TF.corps(12, couleur: TF.texte2)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: valeur > min ? () => onChange(valeur - pas) : null,
                icon: const Icon(Icons.remove_rounded),
              ),
              Text('$valeur', style: TF.titre(20)),
              IconButton(
                onPressed: valeur < max ? () => onChange(valeur + pas) : null,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  // Coach obligatoire : un compte avec le rôle coach (il verra le cours et fera l'appel)
  Widget _choixCoach() {
    final coachs = ref.watch(coachsProvider);
    final liste = coachs.value ?? const <Coach>[];
    if (coachs.hasValue && liste.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: TF.alerte.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
        child: Text(
          'Aucun coach : un administrateur doit d’abord donner le rôle Coach à un compte (Gestion → Équipe, ou back-office).',
          style: TF.corps(14, poids: FontWeight.w600, couleur: TF.alerte),
        ),
      );
    }
    return DropdownButtonFormField<String>(
      value: _coachId,
      isExpanded: true,
      dropdownColor: TF.sureleve,
      decoration: const InputDecoration(hintText: 'Coach du cours *', prefixIcon: Icon(Icons.sports_rounded)),
      items: [
        for (final c in liste)
          DropdownMenuItem<String>(
            value: c.id,
            child: Text(c.specialite.isEmpty ? c.nom : '${c.nom} · ${c.specialite}', overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => setState(() => _coachId = v),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Nouveau cours', style: TF.titre(22, poids: FontWeight.w700)),
            const SizedBox(height: 16),
            TextField(
              controller: _titre,
              decoration: const InputDecoration(hintText: 'Titre (ex. Cross-Training Intense)'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _choixCoach()),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: _salle, decoration: const InputDecoration(hintText: 'Salle'))),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in categoriesCours.entries)
                  ChipFiltre(
                    label: e.value,
                    icone: iconesCategorie[e.key],
                    selectionne: _categorie == e.key,
                    onTap: () => setState(() => _categorie = e.key),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: BoutonSecondaire(
                    label: dateCourte(_date),
                    icone: Icons.calendar_today_outlined,
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateUtils.dateOnly(DateTime.now()),
                        lastDate: DateTime.now().add(const Duration(days: 90)),
                      );
                      if (d != null) setState(() => _date = d);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BoutonSecondaire(
                    label: _heure.format(context),
                    icone: Icons.schedule_rounded,
                    onPressed: () async {
                      final h = await showTimePicker(context: context, initialTime: _heure);
                      if (h != null) setState(() => _heure = h);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _compteur('Durée (min)', _duree, 5, 15, 180, (v) => setState(() => _duree = v)),
                const SizedBox(width: 10),
                _compteur('Places', _places, 1, 1, 100, (v) => setState(() => _places = v)),
              ],
            ),
            const SizedBox(height: 18),
            BoutonLime(
              label: 'Ajouter au planning',
              icone: Icons.check_rounded,
              chargement: _chargement,
              onPressed: _creer,
            ),
          ],
        ),
      ),
    );
  }
}
