// Profil du membre : informations personnelles, aide et déconnexion
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/config.dart';
import '../../core/saisie_telephone.dart';
import '../../core/format.dart';
import '../../core/liens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../widgets/ui.dart';

class ProfilPage extends ConsumerStatefulWidget {
  const ProfilPage({super.key});

  @override
  ConsumerState<ProfilPage> createState() => _ProfilPageState();
}

class _ProfilPageState extends ConsumerState<ProfilPage> {
  final _nom = TextEditingController();
  final _tel = TextEditingController();
  String? _profilCharge;
  bool _enregistrement = false;

  @override
  void dispose() {
    _nom.dispose();
    _tel.dispose();
    super.dispose();
  }

  Future<void> _enregistrer(Profil p) async {
    setState(() => _enregistrement = true);
    try {
      await Depot.majProfil(p.id, nom: _nom.text.trim(), telephone: chiffresTelephone(_tel.text));
      ref.invalidate(profilProvider);
      if (mounted) afficherMessage(context, 'Modifications enregistrées');
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _enregistrement = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(profilProvider).value;
    final reglages = ref.watch(reglagesProvider).value ?? Reglages.parDefaut;
    final abonnements = ref.watch(mesAbonnementsProvider).value ?? const [];
    if (p == null) return const Scaffold(body: Center(child: CircularProgressIndicator(color: TF.lime)));

    // Pré-remplit les champs une seule fois par profil chargé
    if (_profilCharge != p.id) {
      _profilCharge = p.id;
      _nom.text = p.nom;
      _tel.text = espacerTelephone(chiffresTelephone(p.telephone ?? ''));
    }

    final jour = aujourdhui();
    final actif = abonnements.where((a) => !a.fin.isBefore(jour) && !a.debut.isAfter(jour)).firstOrNull;
    final email = sb.auth.currentUser?.email ?? '';

    return Scaffold(
      appBar: const EnteteTF(page: 'Profil'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 32),
        children: [
          CarteTF(
            child: Column(
              children: [
                Row(
                  children: [
                    AvatarInitiales(p.nom, taille: 80, statut: actif != null ? TF.lime : TF.inactif),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Pastille(
                            p.estStaff
                                ? 'ÉQUIPE TERANGA'
                                : p.estCoach
                                ? 'COACH TERANGA'
                                : 'MEMBRE #${p.numero}',
                            couleur: TF.lime,
                            icone: Icons.workspace_premium_outlined,
                          ),
                          const SizedBox(height: 6),
                          Text(p.nom.isEmpty ? 'Membre' : p.nom, style: TF.titre(22, poids: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(Icons.calendar_today_outlined, size: 14, color: TF.texte2),
                              const SizedBox(width: 6),
                              Text('Membre depuis ${moisAnnee(p.creeLe)}', style: TF.corps(13, couleur: TF.texte2)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: TF.sureleve, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: TF.fond, borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.fitness_center_rounded, color: TF.lime),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              actif?.formule ?? 'Aucune formule active',
                              style: TF.corps(15, poids: FontWeight.w700),
                            ),
                            Text(
                              actif != null
                                  ? 'Actif jusqu’au ${dateCourte(abonnements.first.fin)}'
                                  : 'Activez-la à l’accueil',
                              style: TF.corps(13, couleur: TF.texte2),
                            ),
                          ],
                        ),
                      ),
                      Pastille(
                        actif != null ? 'Actif' : 'Inactif',
                        couleur: actif != null ? TF.lime : TF.inactif,
                        point: false,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const TitreSection('Informations personnelles'),
          CarteTF(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Nom complet', style: TF.corps(14, poids: FontWeight.w600, couleur: TF.texte2)),
                const SizedBox(height: 8),
                TextField(
                  controller: _nom,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.person_outline_rounded),
                    suffixIcon: Icon(Icons.edit_outlined),
                  ),
                ),
                const SizedBox(height: 14),
                Text('Téléphone (Sénégal)', style: TF.corps(14, poids: FontWeight.w600, couleur: TF.texte2)),
                const SizedBox(height: 8),
                TextField(
                  controller: _tel,
                  keyboardType: TextInputType.phone,
                  inputFormatters: const [FormatTelephoneSN()],
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.phone_outlined), hintText: '77 123 45 67'),
                ),
                const SizedBox(height: 14),
                Text('Adresse e-mail', style: TF.corps(14, poids: FontWeight.w600, couleur: TF.texte2)),
                const SizedBox(height: 8),
                TextFormField(
                  initialValue: email,
                  enabled: false,
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.mail_outline_rounded)),
                ),
                const SizedBox(height: 16),
                BoutonSecondaire(
                  label: 'Enregistrer les modifications',
                  icone: Icons.check_rounded,
                  chargement: _enregistrement,
                  onPressed: () => _enregistrer(p),
                ),
              ],
            ),
          ),
          const TitreSection('Aide & accès'),
          CarteTF(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                if (p.estCoach) ...[
                  _Ligne(
                    icone: Icons.sports_rounded,
                    titre: 'Mes cours',
                    sousTitre: 'Inscrits et appel',
                    onTap: () => context.go(Routes.coursCoach),
                  ),
                  const Divider(height: 1),
                  _Ligne(
                    icone: Icons.qr_code_2_rounded,
                    titre: 'Ma carte de membre',
                    sousTitre: 'QR code d’accès à la salle',
                    onTap: () => context.go(Routes.carte),
                  ),
                  const Divider(height: 1),
                ],
                if (p.estStaff) ...[
                  _Ligne(
                    icone: Icons.admin_panel_settings_outlined,
                    titre: 'Espace équipe',
                    sousTitre: 'Scanner, membres et cours',
                    onTap: () => context.go(Routes.accueilStaff),
                  ),
                  const Divider(height: 1),
                ],
                _Ligne(
                  icone: Icons.storefront_outlined,
                  titre: 'Horaires & formules',
                  sousTitre: 'Voir la vitrine du club',
                  onTap: () => context.go(Routes.vitrine),
                ),
                const Divider(height: 1),
                _Ligne(
                  icone: Icons.chat_outlined,
                  couleur: TF.especes,
                  titre: 'Conciergerie WhatsApp',
                  sousTitre: '${telephoneLisible(reglages.whatsapp)} (assistance directe)',
                  trailing: Icons.open_in_new_rounded,
                  onTap: () => ouvrirWhatsApp(reglages.whatsapp),
                ),
              ],
            ),
          ),
          const TitreSection('Notifications', icone: Icons.notifications_outlined),
          _Notifications(profil: p),
          const SizedBox(height: 20),
          BoutonDanger(
            label: 'Se déconnecter',
            icone: Icons.logout_rounded,
            onPressed: () async {
              await Depot.seDeconnecter();
              if (context.mounted) context.go(Routes.vitrine);
            },
          ),
          const SizedBox(height: 16),
          Text(
            'Teranga Fitness Club Dakar',
            style: TF.corps(12, poids: FontWeight.w700, couleur: TF.texte2),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton.icon(
              onPressed: () => _supprimerCompte(context),
              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: TF.texte3),
              label: Text('Supprimer mon compte', style: TF.corps(13, couleur: TF.texte3)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Types de notifications reçues, selon le rôle
class _Notifications extends ConsumerWidget {
  const _Notifications({required this.profil});
  final Profil profil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = profil;
    final choix = [
      if (!p.estCoach && !p.estStaff) ...[
        (
          'notif_abonnement',
          p.notifAbonnement,
          'Mon abonnement',
          'Formule activée, échéance dans 3 jours et la veille',
        ),
        ('notif_cours', p.notifCours, 'Mes cours', 'Rappel 1 h avant, cours annulé ou déplacé'),
      ],
      if (p.estCoach)
        ('notif_equipe', p.notifEquipe, 'Mes cours de demain', 'Chaque soir : cours et nombre d’inscrits'),
      if (p.estStaff)
        ('notif_equipe', p.notifEquipe, 'Demandes de formule', 'Quand un membre choisit une formule dans l’app'),
    ];
    return CarteTF(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < choix.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            SwitchListTile(
              value: choix[i].$2,
              activeColor: TF.surLime,
              activeTrackColor: TF.lime,
              title: Text(choix[i].$3, style: TF.corps(15, poids: FontWeight.w600)),
              subtitle: Text(choix[i].$4, style: TF.corps(13, couleur: TF.texte2)),
              onChanged: (v) async {
                try {
                  await Depot.majNotification(p.id, choix[i].$1, v);
                  ref.invalidate(profilProvider);
                } catch (e) {
                  if (context.mounted) afficherMessage(context, messageErreur(e), erreur: true);
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _Ligne extends StatelessWidget {
  const _Ligne({
    required this.icone,
    required this.titre,
    required this.sousTitre,
    required this.onTap,
    this.couleur = TF.lime,
    this.trailing = Icons.chevron_right_rounded,
  });

  final IconData icone;
  final String titre;
  final String sousTitre;
  final VoidCallback onTap;
  final Color couleur;
  final IconData trailing;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    leading: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: couleur.withValues(alpha: 0.12), shape: BoxShape.circle),
      child: Icon(icone, color: couleur, size: 22),
    ),
    title: Text(titre, style: TF.corps(16, poids: FontWeight.w600)),
    subtitle: Text(sousTitre, style: TF.corps(13, couleur: TF.texte2)),
    trailing: Icon(trailing, color: couleur == TF.lime ? TF.texte2 : couleur),
  );
}

/// Suppression du compte : confirmation en tapant SUPPRIMER, puis fonction serveur
Future<void> _supprimerCompte(BuildContext context) async {
  final saisie = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder:
        (c) => StatefulBuilder(
          builder:
              (c, setState) => AlertDialog(
                backgroundColor: TF.sureleve,
                title: Text('Supprimer votre compte ?', style: TF.titre(20, poids: FontWeight.w700)),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '• Votre profil, votre téléphone et votre QR code sont effacés.\n'
                      '• Vos réservations à venir sont annulées.\n'
                      '• Vous ne pourrez plus vous connecter.\n'
                      '• Un abonnement en cours n’est pas remboursé.\n'
                      '• L’historique de vos paiements est conservé sans votre nom, pour la comptabilité du club.',
                      style: TF.corps(14, couleur: TF.texte2),
                    ),
                    const SizedBox(height: 14),
                    Text('Tapez SUPPRIMER pour confirmer', style: TF.corps(13, poids: FontWeight.w600)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: saisie,
                      autofocus: true,
                      textCapitalization: TextCapitalization.characters,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(hintText: 'SUPPRIMER'),
                    ),
                  ],
                ),
                actions: [
                  TextButton(onPressed: () => c.pop(false), child: const Text('Annuler')),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: TF.danger, foregroundColor: Colors.white),
                    onPressed: saisie.text.trim().toUpperCase() == 'SUPPRIMER' ? () => c.pop(true) : null,
                    child: const Text('Supprimer définitivement'),
                  ),
                ],
              ),
        ),
  );
  saisie.dispose();
  if (ok != true || !context.mounted) return;
  try {
    await Depot.supprimerMonCompte();
    if (context.mounted) {
      context.go(Routes.vitrine);
      afficherMessage(context, 'Votre compte a été supprimé');
    }
  } catch (e) {
    if (context.mounted) afficherMessage(context, messageErreur(e), erreur: true);
  }
}
