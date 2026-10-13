// Vitrine publique : présentation, formules, cours du soir, coachs, accès
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/liens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../widgets/ui.dart';

class VitrinePage extends ConsumerWidget {
  const VitrinePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reglages = ref.watch(reglagesProvider).value ?? Reglages.parDefaut;
    final formules = ref.watch(formulesProvider);
    final planning = ref.watch(planningProvider);
    final profil = ref.watch(profilProvider).value;
    // Comptes coach en priorité, sinon la liste saisie dans les réglages
    final comptesCoach = ref.watch(coachsProvider).value ?? const <Coach>[];
    final coachs = comptesCoach.isNotEmpty ? comptesCoach : reglages.coachs;

    return Scaffold(
      body: RefreshIndicator(
        color: TF.lime,
        onRefresh: () async {
          ref.invalidate(reglagesProvider);
          ref.invalidate(formulesProvider);
          ref.invalidate(planningProvider);
          ref.invalidate(coachsProvider);
        },
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _Hero(reglages: reglages)),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: TF.marge),
              sliver: SliverList.list(
                children: [
                  const SizedBox(height: 20),
                  BoutonLime(
                    label: profil != null ? 'MON ESPACE' : 'SE CONNECTER / S’INSCRIRE',
                    icone: Icons.login_rounded,
                    onPressed: () => context.go(profil != null ? Routes.espace(profil) : Routes.connexion),
                  ),
                  const SizedBox(height: 12),
                  _BoutonWhatsApp(numero: reglages.whatsapp),
                  if (!estConfigure) ...[
                    const SizedBox(height: 16),
                    CarteTF(
                      couleurBord: TF.alerte,
                      child: Text(
                        'Mode démo : lancez l’application avec --dart-define-from-file=env.json pour charger les vraies données.',
                        style: TF.corps(13, couleur: TF.alerte),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  const _Chiffres(),
                  const TitreSection(
                    'Abonnements & Pass',
                    sousTitre: 'Flexibilité totale, zéro frais de dossier caché',
                  ),
                  ...formules.when(
                    loading: () => [const Squelette(lignes: 3, hauteur: 80)],
                    error: (e, _) => [EtatErreur(erreur: e, onReessayer: () => ref.invalidate(formulesProvider))],
                    data:
                        (liste) =>
                            liste.isEmpty
                                ? [const EtatVide(icone: Icons.sell_outlined, titre: 'Les formules s’afficheront ici')]
                                : [for (final f in liste) _CarteFormule(f, vedette: f.dureeJours == 30)],
                  ),
                  const TitreSection('Sessions du soir', sousTitre: 'Réservez votre place avant saturation'),
                  ...planning.when(
                    loading: () => [const Squelette(lignes: 2, hauteur: 80)],
                    error: (e, _) => [EtatErreur(erreur: e, onReessayer: () => ref.invalidate(planningProvider))],
                    data: (liste) {
                      final prochains = liste.where((c) => c.debut.isAfter(DateTime.now())).take(4).toList();
                      return prochains.isEmpty
                          ? [const EtatVide(icone: Icons.event_busy_rounded, titre: 'Le planning s’affichera ici')]
                          : [
                            for (final c in prochains)
                              _CarteSession(
                                c,
                                onTap: () => context.go(profil != null ? Routes.planning : Routes.connexion),
                              ),
                          ];
                    },
                  ),
                  if (coachs.isNotEmpty) ...[const TitreSection('L’équipe des coachs'), _Coachs(coachs)],
                  const SizedBox(height: 8),
                  _Acces(reglages: reglages),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.reglages});
  final Reglages reglages;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(TF.marge, MediaQuery.paddingOf(context).top + 16, TF.marge, 24),
      decoration: const BoxDecoration(
        // Dégradé sombre en attendant une photo de la salle (assets/images/hero.jpg)
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF26331A), TF.fond],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [const Pastille('LIVE ALMADIES', couleur: TF.succes), const Spacer(), const LogoTF(taille: 36)],
          ),
          const SizedBox(height: 40),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: TF.carte.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.schedule_rounded, color: TF.lime, size: 16),
                const SizedBox(width: 6),
                Text(
                  reglages.horaires.isNotEmpty ? reglages.horaires.first : 'Ouvert tous les jours',
                  style: TF.corps(12, poids: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Pastille('TERANGA CLUB', couleur: TF.lime, point: false, plein: true),
          const SizedBox(height: 10),
          Text(reglages.nomSalle.toUpperCase(), style: TF.titre(34)),
          const SizedBox(height: 6),
          Text('« ${reglages.slogan} »', style: TF.corps(15, couleur: TF.texte2)),
        ],
      ),
    );
  }
}

class _BoutonWhatsApp extends StatelessWidget {
  const _BoutonWhatsApp({required this.numero});
  final String numero;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: TF.carte,
      shape: const StadiumBorder(side: BorderSide(color: TF.bord)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => ouvrirWhatsApp(numero, 'Bonjour, je souhaite des informations sur les abonnements.'),
        child: SizedBox(
          height: 52,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.chat_rounded, color: TF.especes, size: 20),
              const SizedBox(width: 10),
              Text('Nous écrire sur WhatsApp', style: TF.corps(15, poids: FontWeight.w700, couleur: TF.especes)),
            ],
          ),
        ),
      ),
    );
  }
}

// Chiffres clés repris de la maquette : à adapter à la vraie salle
class _Chiffres extends StatelessWidget {
  const _Chiffres();

  @override
  Widget build(BuildContext context) {
    Widget tuile(IconData icone, String valeur, String label) => Expanded(
      child: CarteTF(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(
          children: [
            Icon(icone, color: TF.lime),
            const SizedBox(height: 8),
            Text(valeur, style: TF.titre(17, poids: FontWeight.w700)),
            Text(label, style: TF.corps(12, couleur: TF.texte2), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tuile(Icons.open_in_full_rounded, '850 m²', 'Plateau pro'),
          const SizedBox(width: 10),
          tuile(Icons.sports_gymnastics_rounded, '12', 'Coachs certifiés'),
          const SizedBox(width: 10),
          tuile(Icons.waves_rounded, 'Almadies', 'Vue océan'),
        ],
      ),
    );
  }
}

class _CarteFormule extends StatelessWidget {
  const _CarteFormule(this.f, {this.vedette = false});
  final Formule f;
  final bool vedette;

  @override
  Widget build(BuildContext context) {
    final contenu = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (vedette) ...[
                Row(
                  children: [
                    const Icon(Icons.star_border_rounded, color: TF.lime, size: 16),
                    const SizedBox(width: 4),
                    Text('FORMULE SIGNATURE', style: TF.etiquette(couleur: TF.lime)),
                  ],
                ),
                const SizedBox(height: 6),
              ],
              Text(f.nom, style: TF.corps(17, poids: FontWeight.w700)),
              if (f.description != null) ...[
                const SizedBox(height: 4),
                Text(f.description!, style: TF.corps(13, couleur: TF.texte2)),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        PrixFcfa(f.prix, couleur: TF.lime, suffixe: f.dureeLisible),
      ],
    );
    return CarteTF(
      fond: vedette ? TF.sureleve : TF.carte,
      accent: vedette ? TF.lime : null,
      child:
          vedette
              ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: const Pastille('LE PLUS CHOISI', couleur: TF.lime, point: false),
                  ),
                  const SizedBox(height: 8),
                  contenu,
                ],
              )
              : contenu,
    );
  }
}

class _CarteSession extends StatelessWidget {
  const _CarteSession(this.c, {required this.onTap});
  final Cours c;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (texte, couleur) =
        c.complet
            ? ('Complet', TF.danger)
            : c.placesRestantes <= 2
            ? ('Dernières places (${c.placesRestantes})', TF.alerte)
            : ('${c.placesRestantes} places restantes', TF.succes);
    return CarteTF(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 64,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(color: TF.sureleve, borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                Text(heure(c.debut), style: TF.titre(17, couleur: c.complet ? TF.texte2 : TF.lime)),
                Text('${c.dureeMin} min', style: TF.corps(11, couleur: TF.texte2)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.titre, style: TF.corps(16, poids: FontWeight.w700)),
                Text(
                  [if (c.coach != null) 'Coach ${c.coach}', if (c.salle != null) c.salle].join(' · '),
                  style: TF.corps(13, couleur: TF.texte2),
                ),
                const SizedBox(height: 6),
                Pastille(texte, couleur: couleur),
              ],
            ),
          ),
          Icon(c.complet ? Icons.hourglass_empty_rounded : Icons.add_circle_outline_rounded, color: TF.texte2),
        ],
      ),
    );
  }
}

class _Coachs extends StatelessWidget {
  const _Coachs(this.coachs);
  final List<Coach> coachs;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: coachs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder:
            (_, i) => SizedBox(
              width: 150,
              child: CarteTF(
                child: Column(
                  children: [
                    AvatarInitiales(coachs[i].nom, taille: 56),
                    const SizedBox(height: 10),
                    Text(
                      coachs[i].nom,
                      style: TF.corps(14, poids: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      coachs[i].specialite,
                      style: TF.corps(12, couleur: TF.lime),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
  }
}

class _Acces extends StatelessWidget {
  const _Acces({required this.reglages});
  final Reglages reglages;

  @override
  Widget build(BuildContext context) {
    return CarteTF(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on_outlined, color: TF.lime),
              const SizedBox(width: 8),
              Text('Localisation & accès', style: TF.titre(19, poids: FontWeight.w700)),
            ],
          ),
          if (reglages.adresse != null) ...[
            const SizedBox(height: 8),
            Text(reglages.adresse!, style: TF.corps(14, couleur: TF.texte2)),
            const SizedBox(height: 12),
            BoutonSecondaire(
              label: 'Itinéraire',
              icone: Icons.directions_rounded,
              onPressed: () => ouvrirItineraire(reglages.adresse!),
            ),
          ],
          const SizedBox(height: 12),
          for (final h in reglages.horaires)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.schedule_rounded, size: 16, color: TF.texte2),
                  const SizedBox(width: 8),
                  Expanded(child: Text(h, style: TF.corps(14, poids: FontWeight.w600))),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Text('PAIEMENTS ACCEPTÉS AU COMPTOIR', style: TF.etiquette()),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, couleur) in [
                ('Wave', TF.wave),
                ('Orange Money', TF.orangeMoney),
                ('Espèces', TF.especes),
                ('Visa / MC', TF.carteBancaire),
              ])
                Pastille(label, couleur: couleur, point: false),
            ],
          ),
        ],
      ),
    );
  }
}
