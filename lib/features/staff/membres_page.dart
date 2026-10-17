// Registre des membres : recherche, filtres par échéance, relance et encaissement
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/saisie_telephone.dart';
import '../../core/liens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../widgets/ui.dart';

enum _Filtre { tous, demandes, actifs, expirent, expires }

class MembresPage extends ConsumerStatefulWidget {
  const MembresPage({super.key});

  @override
  ConsumerState<MembresPage> createState() => _MembresPageState();
}

class _MembresPageState extends ConsumerState<MembresPage> {
  String _recherche = '';
  _Filtre _filtre = _Filtre.tous;

  bool _correspond(MembreStaff m, _Filtre f) {
    final j = joursRestants(m.fin);
    return switch (f) {
      _Filtre.tous => true,
      _Filtre.demandes => m.demande != null,
      _Filtre.actifs => j > 0,
      _Filtre.expirent => j > 0 && j <= 7,
      _Filtre.expires => j == 0,
    };
  }

  @override
  Widget build(BuildContext context) {
    final membres = ref.watch(membresProvider);
    final reglages = ref.watch(reglagesProvider).value ?? Reglages.parDefaut;

    return Scaffold(
      appBar: EnteteTF(page: 'Membres', staff: true, onProfil: () => context.go(Routes.profil)),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: TF.lime,
        foregroundColor: TF.surLime,
        shape: const StadiumBorder(),
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: Text('Nouvel adhérent', style: TF.corps(16, poids: FontWeight.w700, couleur: TF.surLime)),
        onPressed: () => _inviter(context, reglages),
      ),
      body: RefreshIndicator(
        color: TF.lime,
        onRefresh: () => ref.refresh(membresProvider.future),
        child: membres.when(
          loading:
              () => ListView(
                padding: const EdgeInsets.all(TF.marge),
                children: const [Squelette(lignes: 5, hauteur: 100)],
              ),
          error:
              (e, _) => ListView(
                padding: const EdgeInsets.all(TF.marge),
                children: [EtatErreur(erreur: e, onReessayer: () => ref.invalidate(membresProvider))],
              ),
          data: (tous) {
            final q = _recherche.trim().toLowerCase();
            final cherches =
                tous
                    .where(
                      (m) =>
                          q.isEmpty ||
                          m.nom.toLowerCase().contains(q) ||
                          (m.telephone ?? '').contains(q.replaceAll(' ', '')) ||
                          m.numero.toLowerCase().contains(q),
                    )
                    .toList();
            final liste = cherches.where((m) => _correspond(m, _filtre)).toList();
            // Les échéances les plus proches d'abord pour les relances
            if (_filtre == _Filtre.expirent) liste.sort((a, b) => a.fin!.compareTo(b.fin!));
            int compte(_Filtre f) => cherches.where((m) => _correspond(m, f)).length;

            return ListView(
              padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 100),
              children: [
                TextField(
                  onChanged: (v) => setState(() => _recherche = v),
                  decoration: InputDecoration(
                    hintText: 'Rechercher un membre (nom ou 77…)',
                    prefixIcon: const Icon(Icons.search_rounded),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: const BorderSide(color: TF.lime, width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(color: TF.lime, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Text('REGISTRE DU CLUB', style: TF.etiquette(couleur: TF.texte)),
                    const Spacer(),
                    Text('${tous.length} adhérents', style: TF.corps(13, poids: FontWeight.w700, couleur: TF.lime)),
                  ],
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (f, label, couleur) in [
                        (_Filtre.tous, 'Tous', TF.lime),
                        if (compte(_Filtre.demandes) > 0) (_Filtre.demandes, 'Demandes', TF.wave),
                        (_Filtre.actifs, 'Actifs', TF.lime),
                        (_Filtre.expirent, 'Expirent sous 7 j', TF.alerte),
                        (_Filtre.expires, 'Expirés', TF.danger),
                      ]) ...[
                        ChipFiltre(
                          label: label,
                          compteur: compte(f),
                          couleur: couleur,
                          selectionne: _filtre == f,
                          onTap: () => setState(() => _filtre = f),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (liste.isEmpty)
                  const EtatVide(
                    icone: Icons.person_search_outlined,
                    titre: 'Aucun membre trouvé',
                    texte: 'Modifiez la recherche ou le filtre.',
                  ),
                for (final m in liste) _CarteMembre(m),
              ],
            );
          },
        ),
      ),
    );
  }

  // Les comptes sont créés par les membres eux-mêmes : on leur envoie l'invitation
  void _inviter(BuildContext context, Reglages reglages) {
    final tel = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder:
          (c) => Padding(
            padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.viewInsetsOf(c).bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Nouvel adhérent', style: TF.titre(22, poids: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(
                  'Envoyez-lui l’invitation : il crée son compte dans l’application, puis vous encaissez sa formule ici.',
                  style: TF.corps(14, couleur: TF.texte2),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: tel,
                  autofocus: true,
                  keyboardType: TextInputType.phone,
                  inputFormatters: const [FormatTelephoneSN()],
                  decoration: const InputDecoration(prefixText: '+221  ', hintText: '77 123 45 67'),
                ),
                const SizedBox(height: 16),
                BoutonLime(
                  label: 'Inviter sur WhatsApp',
                  icone: Icons.chat_outlined,
                  onPressed: () {
                    ouvrirWhatsApp(
                      tel.text,
                      'Bienvenue chez ${reglages.nomSalle} ! Téléchargez notre application et créez votre compte membre, '
                      'puis présentez votre QR code à l’accueil pour activer votre abonnement 💪',
                    );
                    Navigator.pop(c);
                  },
                ),
              ],
            ),
          ),
    ).whenComplete(tel.dispose);
  }
}

class _CarteMembre extends StatelessWidget {
  const _CarteMembre(this.m);
  final MembreStaff m;

  @override
  Widget build(BuildContext context) {
    final j = joursRestants(m.fin);
    final hier = m.fin != null && aujourdhui().difference(m.fin!).inDays == 1;
    final (texte, couleur) = switch (j) {
      0 when m.fin == null => ('Inactif · Aucun abonnement', TF.inactif),
      0 => (hier ? 'Expiré (hier)' : 'Expiré le ${dateCourte(m.fin!)}', TF.danger),
      <= 7 => ('Expire dans $j jour${j > 1 ? 's' : ''}', TF.alerte),
      _ => ('Actif · $j jours restants', TF.lime),
    };
    final relance = j > 0 && j <= 7 && m.telephone != null;
    final aEncaisser = j == 0;

    return CarteTF(
      onTap: () => context.push(Routes.encaissement, extra: m),
      child: Column(
        children: [
          Row(
            children: [
              AvatarInitiales(m.nom, taille: 56, statut: couleur),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: m.nom.isEmpty ? 'Sans nom' : m.nom,
                            style: TF.corps(17, poids: FontWeight.w700),
                          ),
                          if (m.formule != null)
                            TextSpan(
                              text: '  · ${m.formule}',
                              style: TF.corps(13, poids: FontWeight.w600, couleur: TF.texte2),
                            ),
                          if (m.role != 'membre')
                            TextSpan(text: '  · équipe', style: TF.corps(13, poids: FontWeight.w600, couleur: TF.lime)),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(telephoneLisible(m.telephone), style: TF.corps(14, couleur: TF.texte2)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Pastille(texte, couleur: couleur),
                        if (m.demande != null)
                          Pastille(
                            'Demande : ${m.demande!.formule}',
                            couleur: TF.wave,
                            icone: Icons.phone_iphone_rounded,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (!relance && !aEncaisser) const Icon(Icons.chevron_right_rounded, color: TF.texte2),
            ],
          ),
          if (relance || aEncaisser) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  relance ? Icons.notifications_active_outlined : Icons.event_busy_outlined,
                  size: 18,
                  color: relance ? TF.alerte : TF.danger,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    relance ? 'Relance recommandée' : 'Accès refusé au portillon',
                    style: TF.corps(13, poids: FontWeight.w600, couleur: TF.texte2),
                  ),
                ),
                if (relance)
                  _PetitBouton(
                    label: 'WhatsApp',
                    icone: Icons.chat_outlined,
                    fond: TF.especes.withValues(alpha: 0.15),
                    couleur: TF.especes,
                    onTap:
                        () => ouvrirWhatsApp(
                          m.telephone!,
                          'Bonjour ${m.nom.split(' ').first}, votre ${m.formule ?? 'abonnement'} se termine le ${dateCourte(m.fin!)}. '
                          'Passez à l’accueil ou renouvelez par Wave / Orange Money pour garder votre accès 💪',
                        ),
                  )
                else
                  _PetitBouton(
                    label: 'Encaisser',
                    icone: Icons.point_of_sale_rounded,
                    fond: TF.lime,
                    couleur: TF.surLime,
                    onTap: () => context.push(Routes.encaissement, extra: m),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PetitBouton extends StatelessWidget {
  const _PetitBouton({
    required this.label,
    required this.icone,
    required this.fond,
    required this.couleur,
    required this.onTap,
  });

  final String label;
  final IconData icone;
  final Color fond;
  final Color couleur;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: fond,
    shape: const StadiumBorder(),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 18, color: couleur),
            const SizedBox(width: 6),
            Text(label, style: TF.corps(14, poids: FontWeight.w700, couleur: couleur)),
          ],
        ),
      ),
    ),
  );
}
