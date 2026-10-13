// Composants de la charte Teranga Fitness
import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/format.dart';

// ---------------------------------------------------------------------
// Boutons
// ---------------------------------------------------------------------

class BoutonLime extends StatelessWidget {
  const BoutonLime({super.key, required this.label, required this.onPressed, this.icone, this.chargement = false});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icone;
  final bool chargement;

  @override
  Widget build(BuildContext context) => _BoutonPilule(
    label: label,
    onPressed: chargement ? null : onPressed,
    icone: icone,
    chargement: chargement,
    fond: TF.lime,
    texte: TF.surLime,
    police: TF.titre(16, poids: FontWeight.w700, couleur: TF.surLime),
  );
}

class BoutonSecondaire extends StatelessWidget {
  const BoutonSecondaire({
    super.key,
    required this.label,
    required this.onPressed,
    this.icone,
    this.couleur = TF.texte,
    this.chargement = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icone;
  final Color couleur;
  final bool chargement;

  @override
  Widget build(BuildContext context) => _BoutonPilule(
    label: label,
    onPressed: chargement ? null : onPressed,
    icone: icone,
    chargement: chargement,
    fond: TF.sureleve,
    texte: couleur,
    iconeCouleur: couleur == TF.texte ? TF.lime : couleur,
    police: TF.corps(16, poids: FontWeight.w700, couleur: couleur),
  );
}

class BoutonDanger extends StatelessWidget {
  const BoutonDanger({super.key, required this.label, required this.onPressed, this.icone});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icone;

  @override
  Widget build(BuildContext context) => _BoutonPilule(
    label: label,
    onPressed: onPressed,
    icone: icone,
    fond: const Color(0xFF3A1014),
    texte: TF.danger,
    police: TF.corps(16, poids: FontWeight.w700, couleur: TF.danger),
  );
}

/// Bouton de paiement local (Wave, Orange Money)
class BoutonPaiement extends StatelessWidget {
  const BoutonPaiement({super.key, required this.label, required this.couleur, required this.onPressed, this.icone});

  final String label;
  final Color couleur;
  final VoidCallback onPressed;
  final IconData? icone;

  @override
  Widget build(BuildContext context) => _BoutonPilule(
    label: label,
    onPressed: onPressed,
    icone: icone,
    fond: couleur,
    texte: Colors.white,
    hauteur: 48,
    police: TF.corps(15, poids: FontWeight.w700, couleur: Colors.white),
  );
}

class _BoutonPilule extends StatelessWidget {
  const _BoutonPilule({
    required this.label,
    required this.onPressed,
    required this.fond,
    required this.texte,
    required this.police,
    this.icone,
    this.iconeCouleur,
    this.chargement = false,
    this.hauteur = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icone;
  final Color fond;
  final Color texte;
  final Color? iconeCouleur;
  final TextStyle police;
  final bool chargement;
  final double hauteur;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: hauteur,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: fond,
          foregroundColor: texte,
          disabledBackgroundColor: fond.withValues(alpha: 0.5),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
        child:
            chargement
                ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: texte))
                : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icone != null) ...[
                      Icon(icone, size: 20, color: iconeCouleur ?? texte),
                      const SizedBox(width: 10),
                    ],
                    Flexible(child: Text(label, style: police, overflow: TextOverflow.ellipsis)),
                  ],
                ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Conteneurs
// ---------------------------------------------------------------------

class CarteTF extends StatelessWidget {
  const CarteTF({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.accent,
    this.couleurBord = TF.bord,
    this.fond = TF.carte,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accent; // bordure gauche de 4 px (carte mise en avant)
  final Color couleurBord;
  final Color fond;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final rayon = BorderRadius.circular(TF.rCarte);
    Widget contenu = Padding(padding: padding, child: child);
    if (accent != null) {
      contenu = Container(
        decoration: BoxDecoration(border: Border(left: BorderSide(color: accent!, width: 4))),
        child: contenu,
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: fond, borderRadius: rayon, border: Border.all(color: couleurBord)),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: rayon, onTap: onTap, child: ClipRRect(borderRadius: rayon, child: contenu)),
      ),
    );
  }
}

/// Pastille de statut avec point coloré (« ● Actif · 12 jours »)
class Pastille extends StatelessWidget {
  const Pastille(this.texte, {super.key, required this.couleur, this.point = true, this.plein = false, this.icone});

  final String texte;
  final Color couleur;
  final bool point;
  final bool plein;
  final IconData? icone;

  @override
  Widget build(BuildContext context) {
    final avantPlan = plein ? TF.surLime : couleur;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: plein ? couleur : couleur.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icone != null)
            Padding(padding: const EdgeInsets.only(right: 5), child: Icon(icone, size: 14, color: avantPlan))
          else if (point)
            Container(
              width: 7,
              height: 7,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(color: avantPlan, shape: BoxShape.circle),
            ),
          Flexible(
            child: Text(
              texte,
              style: TF.corps(12, poids: FontWeight.w700, couleur: avantPlan),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Filtre en pilule (planning, membres)
class ChipFiltre extends StatelessWidget {
  const ChipFiltre({
    super.key,
    required this.label,
    required this.selectionne,
    required this.onTap,
    this.compteur,
    this.icone,
    this.couleur = TF.lime,
  });

  final String label;
  final bool selectionne;
  final VoidCallback onTap;
  final int? compteur;
  final IconData? icone;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    final texte = selectionne ? TF.surLime : TF.texte;
    return Material(
      color: selectionne ? couleur : TF.carte,
      shape: StadiumBorder(side: BorderSide(color: selectionne ? couleur : TF.bord)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icone != null) ...[
                Icon(icone, size: 16, color: selectionne ? texte : TF.texte2),
                const SizedBox(width: 6),
              ],
              Text(label, style: TF.corps(14, poids: FontWeight.w600, couleur: texte)),
              if (compteur != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(
                    color: selectionne ? TF.surLime.withValues(alpha: 0.15) : TF.sureleve,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('$compteur', style: TF.corps(12, poids: FontWeight.w700, couleur: texte)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class AvatarInitiales extends StatelessWidget {
  const AvatarInitiales(this.nom, {super.key, this.taille = 48, this.statut, this.fond = TF.sureleve});

  final String nom;
  final double taille;
  final Color? statut; // point de statut en bas à droite
  final Color fond;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: taille,
      height: taille,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CircleAvatar(
            radius: taille / 2,
            backgroundColor: fond,
            child: Text(initiales(nom), style: TF.titre(taille * 0.34, poids: FontWeight.w700)),
          ),
          if (statut != null)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: taille * 0.3,
                height: taille * 0.3,
                decoration: BoxDecoration(
                  color: statut,
                  shape: BoxShape.circle,
                  border: Border.all(color: TF.carte, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Logo : carré arrondi sombre avec éclair lime
class LogoTF extends StatelessWidget {
  const LogoTF({super.key, this.taille = 40});
  final double taille;

  @override
  Widget build(BuildContext context) => Container(
    width: taille,
    height: taille,
    decoration: BoxDecoration(color: TF.sureleve, borderRadius: BorderRadius.circular(taille * 0.3)),
    child: Icon(Icons.bolt_rounded, color: TF.lime, size: taille * 0.65),
  );
}

/// Montant « 20 000 » en Syne suivi de « FCFA » en petit
class PrixFcfa extends StatelessWidget {
  const PrixFcfa(this.valeur, {super.key, this.taille = 22, this.couleur = TF.texte, this.suffixe});

  final int valeur;
  final double taille;
  final Color couleur;
  final String? suffixe;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: montant(valeur), style: TF.titre(taille, couleur: couleur)),
              TextSpan(text: ' FCFA', style: TF.etiquette(couleur: TF.texte2)),
            ],
          ),
        ),
        if (suffixe != null) Text(suffixe!, style: TF.corps(12, couleur: TF.texte2)),
      ],
    );
  }
}

class TitreSection extends StatelessWidget {
  const TitreSection(this.titre, {super.key, this.droite, this.icone, this.sousTitre});

  final String titre;
  final String? droite;
  final IconData? icone;
  final String? sousTitre;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icone != null) ...[Icon(icone, color: TF.lime, size: 22), const SizedBox(width: 8)],
              Expanded(child: Text(titre, style: TF.titre(21, poids: FontWeight.w700))),
              if (droite != null) Text(droite!.toUpperCase(), style: TF.etiquette()),
            ],
          ),
          if (sousTitre != null) ...[
            const SizedBox(height: 4),
            Text(sousTitre!, style: TF.corps(14, couleur: TF.texte2)),
          ],
        ],
      ),
    );
  }
}

/// En-tête des espaces connectés : logo, nom de la salle et page courante
class EnteteTF extends StatelessWidget implements PreferredSizeWidget {
  const EnteteTF({super.key, required this.page, this.staff = false, this.onProfil, this.retour = false});

  final String page;
  final bool staff;
  final bool retour;
  final VoidCallback? onProfil;

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 68,
      automaticallyImplyLeading: retour,
      titleSpacing: retour ? 0 : TF.marge,
      title: Row(
        children: [
          const LogoTF(taille: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        staff ? 'Teranga' : 'TERANGA FITNESS',
                        style: TF.titre(staff ? 22 : 17),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (staff) ...[const SizedBox(width: 8), const Pastille('STAFF', couleur: TF.lime, point: false)],
                  ],
                ),
                Text(
                  staff ? '● En ligne • $page' : page.toUpperCase(),
                  style: TF.corps(12, poids: FontWeight.w600, couleur: staff ? TF.texte2 : TF.texte2, espacement: 0.5),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        if (onProfil != null)
          Padding(
            padding: const EdgeInsets.only(right: TF.marge),
            child: IconButton.filled(
              onPressed: onProfil,
              style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: TF.fond),
              icon: const Icon(Icons.person_outline_rounded),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// États
// ---------------------------------------------------------------------

class EtatVide extends StatelessWidget {
  const EtatVide({super.key, required this.icone, required this.titre, this.texte});

  final IconData icone;
  final String titre;
  final String? texte;

  @override
  Widget build(BuildContext context) => CarteTF(
    padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
    child: SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(color: TF.limeContainer, shape: BoxShape.circle),
            child: Icon(icone, color: TF.lime, size: 28),
          ),
          const SizedBox(height: 12),
          Text(titre, style: TF.corps(16, poids: FontWeight.w700), textAlign: TextAlign.center),
          if (texte != null) ...[
            const SizedBox(height: 4),
            Text(texte!, style: TF.corps(14, couleur: TF.texte2), textAlign: TextAlign.center),
          ],
        ],
      ),
    ),
  );
}

class EtatErreur extends StatelessWidget {
  const EtatErreur({super.key, required this.erreur, required this.onReessayer});

  final Object erreur;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) => CarteTF(
    couleurBord: TF.danger.withValues(alpha: 0.5),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.wifi_off_rounded, color: TF.danger),
            const SizedBox(width: 10),
            Text('Chargement impossible', style: TF.corps(16, poids: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 6),
        Text('Vérifiez votre connexion internet puis réessayez.', style: TF.corps(14, couleur: TF.texte2)),
        const SizedBox(height: 12),
        BoutonSecondaire(label: 'Réessayer', icone: Icons.refresh_rounded, onPressed: onReessayer),
      ],
    ),
  );
}

/// Squelette de chargement : blocs gris pulsants
class Squelette extends StatefulWidget {
  const Squelette({super.key, this.lignes = 3, this.hauteur = 92});
  final int lignes;
  final double hauteur;

  @override
  State<Squelette> createState() => _SqueletteState();
}

class _SqueletteState extends State<Squelette> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 0.4, end: 1.0).animate(_anim),
    child: Column(
      children: [
        for (var i = 0; i < widget.lignes; i++)
          Container(
            height: widget.hauteur,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(color: TF.carte, borderRadius: BorderRadius.circular(TF.rCarte)),
          ),
      ],
    ),
  );
}

/// Affiche une erreur dans une barre en bas de l'écran
void afficherMessage(BuildContext context, String message, {bool erreur = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              erreur ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
              color: erreur ? TF.danger : TF.lime,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}
