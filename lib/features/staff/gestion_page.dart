// Gestion (admins) : résumé du mois, formules, paiements, équipe et réglages
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/saisie_telephone.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../widgets/ui.dart';

class GestionPage extends ConsumerWidget {
  const GestionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resume = ref.watch(resumeMoisProvider);

    void ouvrir(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

    return Scaffold(
      appBar: EnteteTF(page: 'Gestion', staff: true, onProfil: () => context.go(Routes.profil)),
      body: RefreshIndicator(
        color: TF.lime,
        onRefresh: () => ref.refresh(resumeMoisProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 32),
          children: [
            Text('Gestion du club', style: TF.titre(26)),
            const SizedBox(height: 4),
            Text('Chiffres du mois en cours et réglages', style: TF.corps(14, couleur: TF.texte2)),
            const SizedBox(height: 16),
            resume.when(
              loading: () => const Squelette(lignes: 2, hauteur: 140),
              error: (e, _) => EtatErreur(erreur: e, onReessayer: () => ref.invalidate(resumeMoisProvider)),
              data: (r) => _Resume(r),
            ),
            const TitreSection('Administration'),
            CarteTF(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _Entree(
                    icone: Icons.sell_outlined,
                    titre: 'Formules & tarifs',
                    sousTitre: 'Prix, durées, formules en vente',
                    onTap: () => ouvrir(const _FormulesPage()),
                  ),
                  const Divider(height: 1),
                  _Entree(
                    icone: Icons.receipt_long_outlined,
                    titre: 'Paiements récents',
                    sousTitre: 'Annuler une erreur de saisie',
                    onTap: () => ouvrir(const _PaiementsPage()),
                  ),
                  const Divider(height: 1),
                  _Entree(
                    icone: Icons.admin_panel_settings_outlined,
                    titre: 'Équipe',
                    sousTitre: 'Accès staff et administrateurs',
                    onTap: () => ouvrir(const _EquipePage()),
                  ),
                  const Divider(height: 1),
                  _Entree(
                    icone: Icons.notifications_active_outlined,
                    titre: 'Notifications',
                    sousTitre: 'Rappels, échéances, heures d’envoi',
                    onTap: () => ouvrir(const _NotificationsPage()),
                  ),
                  const Divider(height: 1),
                  _Entree(
                    icone: Icons.tune_rounded,
                    titre: 'Réglages de la salle',
                    sousTitre: 'Nom, horaires, coachs, liens de paiement',
                    onTap: () => ouvrir(const _ReglagesPage()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            CarteTF(
              fond: TF.surface,
              child: Row(
                children: [
                  const Icon(Icons.desktop_windows_outlined, color: TF.lime),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Le tableau de bord complet (graphiques, heures de pointe, exports Excel) est dans le back-office web, sur ordinateur.',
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

class _Resume extends StatelessWidget {
  const _Resume(this.r);
  final ResumeMois r;

  @override
  Widget build(BuildContext context) {
    final evolution = r.caPrecedent == 0 ? null : (r.ca - r.caPrecedent) / r.caPrecedent;
    final renouv = r.echus == 0 ? null : r.renouveles / r.echus;

    Widget stat(String label, String valeur) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: TF.etiquette()),
          const SizedBox(height: 4),
          Text(valeur, style: TF.titre(20, poids: FontWeight.w700)),
        ],
      ),
    );

    return Column(
      children: [
        CarteTF(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('CHIFFRE D’AFFAIRES DU MOIS', style: TF.etiquette()),
              const SizedBox(height: 6),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: montant(r.ca), style: TF.titre(36)),
                    TextSpan(text: '  FCFA', style: TF.etiquette()),
                  ],
                ),
              ),
              if (evolution != null) ...[
                const SizedBox(height: 4),
                Text(
                  '${evolution >= 0 ? '↑' : '↓'} ${(evolution.abs() * 100).round()} % vs la même durée avant',
                  style: TF.corps(13, poids: FontWeight.w700, couleur: evolution >= 0 ? TF.succes : TF.danger),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  stat('Paiements', '${r.paiements}'),
                  stat('Actifs', '${r.actifs}'),
                  stat('Renouvel.', renouv == null ? '—' : '${(renouv * 100).round()} %'),
                ],
              ),
            ],
          ),
        ),
        if (r.aRelancer > 0)
          CarteTF(
            couleurBord: TF.alerte.withValues(alpha: 0.5),
            onTap: () => context.go(Routes.membres),
            child: Row(
              children: [
                const Icon(Icons.notifications_active_outlined, color: TF.alerte),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${montant(r.aSecuriser)} FCFA à sécuriser', style: TF.corps(16, poids: FontWeight.w700)),
                      Text(
                        '${r.aRelancer} abonnement${r.aRelancer > 1 ? 's expirent' : ' expire'} dans les 7 jours : relancez-les',
                        style: TF.corps(13, couleur: TF.texte2),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: TF.texte2),
              ],
            ),
          ),
        if (r.aRisque > 0)
          CarteTF(
            child: Row(
              children: [
                const Icon(Icons.trending_down_rounded, color: TF.danger),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${r.aRisque} membre${r.aRisque > 1 ? 's' : ''} actif${r.aRisque > 1 ? 's' : ''} ',
                          style: TF.corps(14, poids: FontWeight.w700),
                        ),
                        TextSpan(text: 'ne sont pas venus depuis 10 jours.', style: TF.corps(14, couleur: TF.texte2)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Entree extends StatelessWidget {
  const _Entree({required this.icone, required this.titre, required this.sousTitre, required this.onTap});

  final IconData icone;
  final String titre;
  final String sousTitre;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    leading: Container(
      padding: const EdgeInsets.all(10),
      decoration: const BoxDecoration(color: TF.limeContainer, shape: BoxShape.circle),
      child: Icon(icone, color: TF.lime, size: 22),
    ),
    title: Text(titre, style: TF.corps(16, poids: FontWeight.w600)),
    subtitle: Text(sousTitre, style: TF.corps(13, couleur: TF.texte2)),
    trailing: const Icon(Icons.chevron_right_rounded, color: TF.texte2),
  );
}

AppBar _barre(String titre) => AppBar(title: Text(titre, style: TF.titre(20, poids: FontWeight.w700)));

// ---------------------------------------------------------------------
// Formules
// ---------------------------------------------------------------------

class _FormulesPage extends ConsumerWidget {
  const _FormulesPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formules = ref.watch(toutesFormulesProvider);
    return Scaffold(
      appBar: _barre('Formules & tarifs'),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: TF.lime,
        foregroundColor: TF.surLime,
        shape: const StadiumBorder(),
        icon: const Icon(Icons.add_rounded),
        label: Text('Nouvelle formule', style: TF.corps(15, poids: FontWeight.w700, couleur: TF.surLime)),
        onPressed: () => _editerFormule(context, ref, null),
      ),
      body: formules.when(
        loading: () => const Center(child: CircularProgressIndicator(color: TF.lime)),
        error:
            (e, _) => Padding(
              padding: const EdgeInsets.all(TF.marge),
              child: EtatErreur(erreur: e, onReessayer: () => ref.invalidate(toutesFormulesProvider)),
            ),
        data:
            (liste) => ListView(
              padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 100),
              children: [
                for (final f in liste)
                  CarteTF(
                    onTap: () => _editerFormule(context, ref, f),
                    child: Opacity(
                      opacity: f.actif ? 1 : 0.55,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(f.nom, style: TF.corps(16, poids: FontWeight.w700)),
                                    Pastille(f.actif ? 'En vente' : 'Masquée', couleur: f.actif ? TF.lime : TF.inactif),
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
                          PrixFcfa(f.prix, taille: 19),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
      ),
    );
  }
}

Future<void> _editerFormule(BuildContext context, WidgetRef ref, Formule? f) async {
  final nom = TextEditingController(text: f?.nom);
  final description = TextEditingController(text: f?.description);
  final duree = TextEditingController(text: '${f?.dureeJours ?? 30}');
  final prix = TextEditingController(text: f == null ? '' : '${f.prix}');
  final ordre = TextEditingController(text: '${f?.ordre ?? 100}');
  var actif = f?.actif ?? true;
  var chargement = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder:
        (c) => StatefulBuilder(
          builder:
              (c, setState) => Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(c).bottom + 20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        f == null ? 'Nouvelle formule' : 'Modifier la formule',
                        style: TF.titre(22, poids: FontWeight.w700),
                      ),
                      const SizedBox(height: 16),
                      TextField(controller: nom, decoration: const InputDecoration(hintText: 'Nom (ex. Étudiant)')),
                      const SizedBox(height: 10),
                      TextField(controller: description, decoration: const InputDecoration(hintText: 'Description')),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: duree,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              decoration: const InputDecoration(hintText: 'Durée', suffixText: 'jours'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: prix,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              decoration: const InputDecoration(hintText: 'Prix', suffixText: 'FCFA'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: ordre,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(hintText: 'Ordre d’affichage', prefixText: 'Ordre  '),
                      ),
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: actif,
                        onChanged: (v) => setState(() => actif = v),
                        title: Text('En vente', style: TF.corps(15, poids: FontWeight.w600)),
                        subtitle: Text(
                          'Masquée : n’apparaît plus à l’accueil ni sur la vitrine',
                          style: TF.corps(12, couleur: TF.texte2),
                        ),
                      ),
                      Text(
                        'Changer un prix n’affecte pas les abonnements déjà payés.',
                        style: TF.corps(12, couleur: TF.texte3),
                      ),
                      const SizedBox(height: 14),
                      BoutonLime(
                        label: 'Enregistrer',
                        icone: Icons.check_rounded,
                        chargement: chargement,
                        onPressed: () async {
                          final d = int.tryParse(duree.text) ?? 0;
                          final p = int.tryParse(prix.text);
                          if (nom.text.trim().isEmpty || d <= 0 || p == null) {
                            afficherMessage(c, 'Nom, durée et prix sont obligatoires', erreur: true);
                            return;
                          }
                          setState(() => chargement = true);
                          try {
                            await Depot.enregistrerFormule(
                              id: f?.id,
                              nom: nom.text.trim(),
                              description: description.text.trim().isEmpty ? null : description.text.trim(),
                              dureeJours: d,
                              prix: p,
                              ordre: int.tryParse(ordre.text) ?? 100,
                              actif: actif,
                            );
                            ref.invalidate(toutesFormulesProvider);
                            ref.invalidate(formulesProvider);
                            if (c.mounted) Navigator.pop(c);
                          } catch (e) {
                            setState(() => chargement = false);
                            if (c.mounted) afficherMessage(c, messageErreur(e), erreur: true);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
        ),
  );
  for (final c in [nom, description, duree, prix, ordre]) {
    c.dispose();
  }
}

// ---------------------------------------------------------------------
// Paiements récents
// ---------------------------------------------------------------------

class _PaiementsPage extends ConsumerWidget {
  const _PaiementsPage();

  static const _couleurs = {
    'wave': TF.wave,
    'orange_money': TF.orangeMoney,
    'especes': TF.especes,
    'carte': TF.carteBancaire,
  };

  Future<void> _annuler(BuildContext context, WidgetRef ref, Paiement p) async {
    final motif = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (c) => AlertDialog(
            backgroundColor: TF.sureleve,
            title: Text('Annuler ce paiement ?', style: TF.titre(20, poids: FontWeight.w700)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${p.formule} de ${p.membre} (${montant(p.montant)} FCFA). L’abonnement ne donnera plus accès à la salle.',
                  style: TF.corps(14, couleur: TF.texte2),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: motif,
                  autofocus: true,
                  decoration: const InputDecoration(hintText: 'Motif (ex. erreur de saisie)'),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => c.pop(false), child: const Text('Retour')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: TF.danger, foregroundColor: Colors.white),
                onPressed: () => c.pop(true),
                child: const Text('Annuler le paiement'),
              ),
            ],
          ),
    );
    final texte = motif.text.trim();
    motif.dispose();
    if (ok != true || !context.mounted) return;
    try {
      await Depot.annulerPaiement(p.id, texte);
      ref.invalidate(paiementsRecentsProvider);
      ref.invalidate(resumeMoisProvider);
      ref.invalidate(membresProvider);
      if (context.mounted) afficherMessage(context, 'Paiement annulé');
    } catch (e) {
      if (context.mounted) afficherMessage(context, messageErreur(e), erreur: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paiements = ref.watch(paiementsRecentsProvider);
    return Scaffold(
      appBar: _barre('Paiements récents'),
      body: RefreshIndicator(
        color: TF.lime,
        onRefresh: () => ref.refresh(paiementsRecentsProvider.future),
        child: paiements.when(
          loading: () => const Center(child: CircularProgressIndicator(color: TF.lime)),
          error:
              (e, _) => ListView(
                padding: const EdgeInsets.all(TF.marge),
                children: [EtatErreur(erreur: e, onReessayer: () => ref.invalidate(paiementsRecentsProvider))],
              ),
          data:
              (liste) => ListView.builder(
                padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 32),
                itemCount: liste.length,
                itemBuilder: (_, i) {
                  final p = liste[i];
                  final couleur = _couleurs[p.moyen] ?? TF.texte2;
                  return CarteTF(
                    padding: const EdgeInsets.all(14),
                    onTap: p.annule ? null : () => _annuler(context, ref, p),
                    child: Opacity(
                      opacity: p.annule ? 0.5 : 1,
                      child: Row(
                        children: [
                          AvatarInitiales(p.membre, taille: 44),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.membre,
                                  style: TF.corps(15, poids: FontWeight.w700),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${p.formule} · ${dateCourte(p.date)} ${heure(p.date)}',
                                  style: TF.corps(13, couleur: TF.texte2),
                                ),
                                const SizedBox(height: 4),
                                p.annule
                                    ? Pastille(
                                      'Annulé${p.motifAnnulation != null ? ' · ${p.motifAnnulation}' : ''}',
                                      couleur: TF.danger,
                                    )
                                    : Pastille(moyensPaiement[p.moyen] ?? p.moyen, couleur: couleur, point: false),
                              ],
                            ),
                          ),
                          PrixFcfa(p.montant, taille: 16),
                        ],
                      ),
                    ),
                  );
                },
              ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Équipe
// ---------------------------------------------------------------------

class _EquipePage extends ConsumerStatefulWidget {
  const _EquipePage();

  @override
  ConsumerState<_EquipePage> createState() => _EquipePageState();
}

class _EquipePageState extends ConsumerState<_EquipePage> {
  String _recherche = '';

  Future<void> _changer(MembreStaff m, String role) async {
    try {
      await Depot.definirRole(m.id, role);
      ref.invalidate(membresProvider);
      if (mounted) afficherMessage(context, '${m.nom} : ${_libelles[role]}');
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    }
  }

  static const _libelles = {'membre': 'Membre', 'coach': 'Coach', 'staff': 'Staff', 'admin': 'Admin'};

  Widget _ligne(MembreStaff m, String? moi) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    leading: AvatarInitiales(m.nom, taille: 42),
    title: Text(m.id == moi ? '${m.nom} (vous)' : m.nom, style: TF.corps(15, poids: FontWeight.w600)),
    subtitle: Text('${m.numero} · ${telephoneLisible(m.telephone)}', style: TF.corps(12, couleur: TF.texte2)),
    trailing: DropdownButton<String>(
      value: m.role,
      underline: const SizedBox.shrink(),
      dropdownColor: TF.sureleve,
      borderRadius: BorderRadius.circular(12),
      style: TF.corps(14, poids: FontWeight.w700, couleur: m.role == 'membre' ? TF.texte : TF.lime),
      items: [for (final e in _libelles.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
      onChanged: m.id == moi ? null : (r) => r != null && r != m.role ? _changer(m, r) : null,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final membres = ref.watch(membresProvider);
    final moi = ref.watch(profilProvider).value?.id;
    return Scaffold(
      appBar: _barre('Équipe'),
      body: membres.when(
        loading: () => const Center(child: CircularProgressIndicator(color: TF.lime)),
        error:
            (e, _) => Padding(
              padding: const EdgeInsets.all(TF.marge),
              child: EtatErreur(erreur: e, onReessayer: () => ref.invalidate(membresProvider)),
            ),
        data: (tous) {
          final equipe = tous.where((m) => m.role != 'membre').toList();
          final q = _recherche.trim().toLowerCase();
          final resultats =
              q.length < 2
                  ? <MembreStaff>[]
                  : tous
                      .where((m) => m.role == 'membre')
                      .where(
                        (m) =>
                            m.nom.toLowerCase().contains(q) ||
                            m.numero.toLowerCase().contains(q) ||
                            (m.telephone ?? '').contains(q),
                      )
                      .take(6)
                      .toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 32),
            children: [
              CarteTF(padding: EdgeInsets.zero, child: Column(children: [for (final m in equipe) _ligne(m, moi)])),
              const TitreSection(
                'Ajouter quelqu’un',
                sousTitre: 'La personne doit d’abord créer son compte dans l’application',
              ),
              TextField(
                onChanged: (v) => setState(() => _recherche = v),
                decoration: const InputDecoration(
                  hintText: 'Nom, téléphone ou numéro TF-…',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 10),
              if (resultats.isNotEmpty)
                CarteTF(padding: EdgeInsets.zero, child: Column(children: [for (final m in resultats) _ligne(m, moi)])),
              const SizedBox(height: 8),
              Text(
                'Coach : ses cours et l’appel des inscrits.\nStaff : scanner, encaisser, gérer les cours.\nAdmin : en plus, chiffres, formules, réglages, équipe et annulations.',
                style: TF.corps(13, couleur: TF.texte2),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Réglages
// ---------------------------------------------------------------------

class _ReglagesPage extends ConsumerStatefulWidget {
  const _ReglagesPage();

  @override
  ConsumerState<_ReglagesPage> createState() => _ReglagesPageState();
}

class _ReglagesPageState extends ConsumerState<_ReglagesPage> {
  final _c = {
    for (final k in [
      'nom_salle',
      'slogan',
      'whatsapp',
      'capacite',
      'adresse',
      'horaires',
      'coachs',
      'lien_wave',
      'code_om',
    ])
      k: TextEditingController(),
  };
  bool _rempli = false;
  bool _chargement = false;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _remplir(Reglages r) {
    _rempli = true;
    _c['nom_salle']!.text = r.nomSalle;
    _c['slogan']!.text = r.slogan;
    _c['whatsapp']!.text = espacerTelephone(chiffresTelephone(r.whatsapp));
    _c['capacite']!.text = '${r.capacite}';
    _c['adresse']!.text = r.adresse ?? '';
    _c['horaires']!.text = r.horaires.join('\n');
    _c['coachs']!.text = r.coachs.map((c) => '${c.nom} — ${c.specialite}').join('\n');
    _c['lien_wave']!.text = r.lienWave ?? '';
    _c['code_om']!.text = r.codeOm ?? '';
  }

  Future<void> _enregistrer() async {
    List<String> lignes(String k) => _c[k]!.text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    String? optionnel(String k) => _c[k]!.text.trim().isEmpty ? null : _c[k]!.text.trim();
    setState(() => _chargement = true);
    try {
      await Depot.majReglages({
        'nom_salle': _c['nom_salle']!.text.trim(),
        'slogan': _c['slogan']!.text.trim(),
        'whatsapp': '221${chiffresTelephone(_c['whatsapp']!.text)}',
        'capacite': int.tryParse(_c['capacite']!.text) ?? 120,
        'adresse': optionnel('adresse'),
        'horaires': lignes('horaires'),
        'coachs': [
          for (final l in lignes('coachs'))
            () {
              final morceaux = l.split(RegExp(r'\s+[—–-]\s+'));
              return {'nom': morceaux.first.trim(), 'specialite': morceaux.skip(1).join(' - ').trim()};
            }(),
        ],
        'lien_wave': optionnel('lien_wave'),
        'code_om': optionnel('code_om'),
      });
      ref.invalidate(reglagesProvider);
      if (mounted) afficherMessage(context, 'Réglages enregistrés');
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  Widget _champ(
    String cle,
    String label, {
    int lignes = 1,
    TextInputType? clavier,
    String? aide,
    List<TextInputFormatter>? formats,
    String? prefixe,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TF.corps(13, poids: FontWeight.w600, couleur: TF.texte2)),
        const SizedBox(height: 6),
        TextField(
          controller: _c[cle],
          minLines: lignes,
          maxLines: lignes == 1 ? 1 : lignes + 2,
          keyboardType: clavier,
          inputFormatters: formats,
          decoration: InputDecoration(hintText: aide, prefixText: prefixe),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final reglages = ref.watch(reglagesProvider);
    if (!_rempli && reglages.hasValue) _remplir(reglages.value!);
    return Scaffold(
      appBar: _barre('Réglages de la salle'),
      body:
          !_rempli
              ? const Center(child: CircularProgressIndicator(color: TF.lime))
              : ListView(
                padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 32),
                children: [
                  _champ('nom_salle', 'Nom de la salle'),
                  _champ('slogan', 'Slogan'),
                  _champ(
                    'whatsapp',
                    'WhatsApp de l’accueil',
                    clavier: TextInputType.phone,
                    aide: '77 820 40 40',
                    formats: const [FormatTelephoneSN()],
                    prefixe: '+221  ',
                  ),
                  _champ('capacite', 'Capacité (personnes)', clavier: TextInputType.number),
                  _champ('adresse', 'Adresse'),
                  _champ('horaires', 'Horaires (une ligne par plage)', lignes: 3),
                  _champ('coachs', 'Coachs (« Nom — spécialité », un par ligne)', lignes: 3),
                  _champ('lien_wave', 'Lien marchand Wave (optionnel)', aide: 'https://pay.wave.com/m/…'),
                  _champ('code_om', 'Code marchand Orange Money (optionnel)'),
                  Text(
                    'Les boutons Wave et Orange Money n’apparaissent sur la carte des membres que si ces champs sont remplis.',
                    style: TF.corps(12, couleur: TF.texte3),
                  ),
                  const SizedBox(height: 16),
                  BoutonLime(
                    label: 'Enregistrer',
                    icone: Icons.check_rounded,
                    chargement: _chargement,
                    onPressed: _enregistrer,
                  ),
                ],
              ),
    );
  }
}

// ---------------------------------------------------------------------
// Notifications (réglages de la salle, mêmes que le back-office)
// ---------------------------------------------------------------------

class _NotificationsPage extends ConsumerStatefulWidget {
  const _NotificationsPage();

  @override
  ConsumerState<_NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<_NotificationsPage> {
  Map<String, dynamic>? _r;
  Map<String, dynamic>? _stats;
  bool _chargement = false;

  static const _delais = {
    15: '15 min',
    30: '30 min',
    60: '1 h',
    90: '1 h 30',
    120: '2 h',
    180: '3 h',
    1440: 'la veille',
  };
  static const _jours = {7: 'J-7', 5: 'J-5', 3: 'J-3', 2: 'J-2', 1: 'J-1', 0: 'Jour J'};

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    try {
      final r = await sb.from('reglages_notifications').select().eq('id', 1).single();
      final s = await sb.rpc('statistiques_notifications');
      if (mounted) setState(() => (_r = r, _stats = Map<String, dynamic>.from(s as Map)));
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    }
  }

  Future<void> _enregistrer() async {
    final r = _r!;
    if (r['echeance_active'] == true && (r['echeance_jours'] as List).isEmpty) {
      afficherMessage(context, 'Choisissez au moins un jour pour la fin d’abonnement', erreur: true);
      return;
    }
    setState(() => _chargement = true);
    try {
      await sb
          .from('reglages_notifications')
          .update({...r..remove('id'), 'updated_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', 1);
      if (mounted) afficherMessage(context, 'Réglages des notifications enregistrés');
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  Widget _interrupteur(String cle, String titre, String detail, [Widget? reglage]) {
    final actif = _r![cle] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: actif,
          activeColor: TF.surLime,
          activeTrackColor: TF.lime,
          title: Text(titre, style: TF.corps(15, poids: FontWeight.w600)),
          subtitle: Text(detail, style: TF.corps(13, couleur: TF.texte2)),
          onChanged: (v) => setState(() => _r![cle] = v),
        ),
        if (reglage != null)
          Opacity(
            opacity: actif ? 1 : 0.4,
            child: IgnorePointer(
              ignoring: !actif,
              child: Padding(padding: const EdgeInsets.only(bottom: 12), child: reglage),
            ),
          ),
      ],
    );
  }

  Widget _menu(String cle, Map<int, String> choix, String Function(String) libelle) => DropdownButtonFormField<int>(
    value: _r![cle] as int,
    dropdownColor: TF.sureleve,
    isExpanded: true,
    items: [for (final e in choix.entries) DropdownMenuItem(value: e.key, child: Text(libelle(e.value)))],
    onChanged: (v) => setState(() => _r![cle] = v),
  );

  @override
  Widget build(BuildContext context) {
    final r = _r;
    final heures = {for (var h = 0; h < 24; h++) h: '${h.toString().padLeft(2, '0')} h 00'};
    return Scaffold(
      appBar: _barre('Notifications'),
      body:
          r == null
              ? const Center(child: CircularProgressIndicator(color: TF.lime))
              : ListView(
                padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 32),
                children: [
                  if (_stats != null)
                    CarteTF(
                      child: Row(
                        children: [
                          for (final (valeur, label) in [
                            (_stats!['utilisateurs'], 'utilisateurs\ninscrits'),
                            (_stats!['envoyees_7j'], 'envoyées\n(7 jours)'),
                            (_stats!['echecs_7j'], 'échecs\n(7 jours)'),
                          ])
                            Expanded(
                              child: Column(
                                children: [
                                  Text('$valeur', style: TF.titre(24, couleur: TF.lime)),
                                  Text(label, style: TF.corps(12, couleur: TF.texte2), textAlign: TextAlign.center),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  const TitreSection('Membres'),
                  _interrupteur('abonnement_active', 'Formule activée', 'Dès qu’un abonnement est encaissé'),
                  _interrupteur(
                    'echeance_active',
                    'Fin d’abonnement proche',
                    'Rappel pour renouveler',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final j in _jours.entries)
                              FilterChip(
                                label: Text(j.value),
                                selected: (r['echeance_jours'] as List).contains(j.key),
                                selectedColor: TF.limeContainer,
                                checkmarkColor: TF.lime,
                                labelStyle: TF.corps(
                                  13,
                                  poids: FontWeight.w700,
                                  couleur: (r['echeance_jours'] as List).contains(j.key) ? TF.lime : TF.texte,
                                ),
                                onSelected:
                                    (oui) => setState(() {
                                      final l = List<int>.from(r['echeance_jours'] as List);
                                      oui ? l.add(j.key) : l.remove(j.key);
                                      r['echeance_jours'] = l..sort((a, b) => b - a);
                                    }),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _menu('echeance_heure', heures, (h) => 'Envoi à $h'),
                      ],
                    ),
                  ),
                  _interrupteur(
                    'rappel_cours_active',
                    'Rappel avant un cours réservé',
                    'Pour limiter les absences',
                    _menu('rappel_cours_minutes', _delais, (d) => 'Envoyé $d avant'),
                  ),
                  _interrupteur('cours_modifie_active', 'Cours annulé ou déplacé', 'Prévient chaque inscrit'),
                  const TitreSection('Équipe'),
                  _interrupteur(
                    'coach_resume_active',
                    'Coachs : cours du lendemain',
                    'Liste des cours et nombre d’inscrits',
                    _menu('coach_resume_heure', heures, (h) => 'Envoi à $h'),
                  ),
                  _interrupteur(
                    'demande_formule_active',
                    'Accueil : demandes de formule',
                    'Quand un membre choisit une formule dans l’app',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Ces réglages valent pour toute la salle. Chacun peut en plus couper un type de notification dans son profil.',
                    style: TF.corps(12, couleur: TF.texte3),
                  ),
                  const SizedBox(height: 16),
                  BoutonLime(
                    label: 'Enregistrer',
                    icone: Icons.check_rounded,
                    chargement: _chargement,
                    onPressed: _enregistrer,
                  ),
                ],
              ),
    );
  }
}
