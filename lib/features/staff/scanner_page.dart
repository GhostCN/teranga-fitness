// Accueil équipe : affluence du jour, scanner QR et derniers passages
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../membre/carte_page.dart';
import '../../widgets/ui.dart';

class ScannerPage extends ConsumerStatefulWidget {
  const ScannerPage({super.key});

  @override
  ConsumerState<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends ConsumerState<ScannerPage> {
  final _camera = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _occupe = false; // un scan est en cours de traitement
  bool _modeScan = false; // par défaut : le QR de la personne de l'accueil ; caméra éteinte
  Timer? _veille;

  @override
  void dispose() {
    _veille?.cancel();
    _camera.dispose();
    super.dispose();
  }

  void _ouvrirScan() {
    setState(() => _modeScan = true);
    _armerVeille();
  }

  Future<void> _fermerScan() async {
    _veille?.cancel();
    await _camera.stop();
    if (mounted) setState(() => _modeScan = false);
  }

  // La caméra s'éteint après une minute sans scan (batterie)
  void _armerVeille() {
    _veille?.cancel();
    _veille = Timer(const Duration(minutes: 1), () {
      if (mounted && !_occupe) _fermerScan();
    });
  }

  Future<void> _valider(String token) => _controler(() => Depot.validerAcces(token));

  // Le serveur vérifie le code (signature, expiration, usage unique, anti-retour)
  Future<void> _controler(Future<ResultatScan> Function() verification) async {
    if (_occupe) return;
    _occupe = true;
    HapticFeedback.mediumImpact();
    _veille?.cancel();
    if (_modeScan) await _camera.stop();
    ResultatScan resultat;
    try {
      resultat = await verification();
    } catch (e) {
      resultat = ResultatScan(autorise: false, motif: messageErreur(e));
    }
    ref.invalidate(passagesDuJourProvider);
    if (mounted) await context.push(Routes.resultatScan, extra: resultat);
    _occupe = false;
    if (mounted && _modeScan) {
      await _camera.start();
      _armerVeille();
    }
  }

  Future<void> _saisieManuelle() async {
    final numero = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => const _SaisieNumero(),
    );
    if (numero == null || numero.isEmpty) return;
    await _controler(() => Depot.validerAccesNumero(numero.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final passages = ref.watch(passagesDuJourProvider);
    final profil = ref.watch(profilProvider).value;
    final capacite = (ref.watch(reglagesProvider).value ?? Reglages.parDefaut).capacite;
    // Entrées des membres uniquement (coachs et équipe exclus)
    final entrees = passages.value?.where((p) => p.autorise && !p.equipe).length ?? 0;

    return Scaffold(
      appBar: EnteteTF(page: 'Accueil staff', staff: true, onProfil: () => context.go(Routes.profil)),
      body: RefreshIndicator(
        color: TF.lime,
        onRefresh: () => ref.refresh(passagesDuJourProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(TF.marge, 8, TF.marge, 32),
          children: [
            _Affluence(entrees: entrees, capacite: capacite),
            const SizedBox(height: 4),
            if (_modeScan)
              _ZoneScan(camera: _camera, onCode: _valider, onFermer: _fermerScan)
            else if (profil != null)
              _MonQr(profil: profil, onScanner: _ouvrirScan)
            else
              const Squelette(lignes: 1, hauteur: 320),
            const SizedBox(height: 12),
            BoutonSecondaire(
              label: 'Saisir un numéro d’adhérent',
              icone: Icons.keyboard_outlined,
              onPressed: _saisieManuelle,
            ),
            const TitreSection('Derniers passages scannés', icone: Icons.history_rounded, droite: 'Aujourd’hui'),
            ...passages.when(
              loading: () => [const Squelette(lignes: 3, hauteur: 72)],
              error: (e, _) => [EtatErreur(erreur: e, onReessayer: () => ref.invalidate(passagesDuJourProvider))],
              data:
                  (liste) =>
                      liste.isEmpty
                          ? [
                            const EtatVide(icone: Icons.qr_code_scanner_rounded, titre: 'Aucun passage pour l’instant'),
                          ]
                          : [for (final p in liste) _LignePassage(p)],
            ),
          ],
        ),
      ),
    );
  }
}

class _Affluence extends StatelessWidget {
  const _Affluence({required this.entrees, required this.capacite});
  final int entrees;
  final int capacite;

  @override
  Widget build(BuildContext context) {
    final taux = (entrees / capacite).clamp(0.0, 1.0);
    return CarteTF(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ENTRÉES DU JOUR', style: TF.etiquette()),
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: '$entrees', style: TF.titre(44, couleur: TF.lime)),
                          TextSpan(text: ' / $capacite', style: TF.titre(20)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Pastille('${(taux * 100).round()} % capacité', couleur: TF.lime, icone: Icons.trending_up_rounded),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(value: taux, minHeight: 8, color: TF.lime, backgroundColor: TF.sureleve),
          ),
        ],
      ),
    );
  }
}

/// QR de la personne de l'accueil ; un appui ouvre le scanner
class _MonQr extends StatelessWidget {
  const _MonQr({required this.profil, required this.onScanner});
  final Profil profil;
  final VoidCallback onScanner;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(onTap: onScanner, child: CartePass(profil: profil)),
        BoutonLime(label: 'Scanner une carte membre', icone: Icons.qr_code_scanner_rounded, onPressed: onScanner),
      ],
    );
  }
}

class _ZoneScan extends StatelessWidget {
  const _ZoneScan({required this.camera, required this.onCode, required this.onFermer});
  final MobileScannerController camera;
  final ValueChanged<String> onCode;
  final VoidCallback onFermer; // retour au QR

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onFermer,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(TF.rCarte),
        child: AspectRatio(
          aspectRatio: 1,
          child: Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: camera,
                onDetect: (capture) {
                  final code = capture.barcodes.firstOrNull?.rawValue;
                  if (code != null) onCode(code.trim());
                },
                errorBuilder:
                    (context, erreur) => Container(
                      color: TF.carte,
                      padding: const EdgeInsets.all(24),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.no_photography_outlined, color: TF.texte2, size: 40),
                          const SizedBox(height: 12),
                          Text(
                            erreur.errorCode == MobileScannerErrorCode.permissionDenied
                                ? 'Autorisez l’accès à la caméra dans les réglages du téléphone.'
                                : 'Caméra indisponible. Utilisez la saisie manuelle.',
                            style: TF.corps(14, couleur: TF.texte2),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
              ),
              const IgnorePointer(child: CustomPaint(painter: _Viseur())),
              Positioned(
                top: 12,
                right: 12,
                child: IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: TF.sureleve.withValues(alpha: 0.9),
                    foregroundColor: TF.texte,
                  ),
                  icon: const Icon(Icons.flashlight_on_outlined),
                  onPressed: camera.toggleTorch,
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: TF.fond.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(color: TF.lime, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Visez le QR du membre · touchez pour revenir',
                          style: TF.corps(12, poids: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Coins lumineux du viseur
class _Viseur extends CustomPainter {
  const _Viseur();

  @override
  void paint(Canvas canvas, Size size) {
    final marge = size.width * 0.18;
    final long = size.width * 0.1;
    final p =
        Paint()
          ..color = TF.lime
          ..strokeWidth = 6
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
    final r = Rect.fromLTRB(marge, marge, size.width - marge, size.height - marge);
    for (final (coin, dx, dy) in [
      (r.topLeft, 1.0, 1.0),
      (r.topRight, -1.0, 1.0),
      (r.bottomLeft, 1.0, -1.0),
      (r.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawLine(coin, coin.translate(long * dx, 0), p);
      canvas.drawLine(coin, coin.translate(0, long * dy), p);
    }
    canvas.drawLine(
      Offset(r.left + 12, size.height / 2),
      Offset(r.right - 12, size.height / 2),
      Paint()
        ..color = TF.lime.withValues(alpha: 0.5)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LignePassage extends StatelessWidget {
  const _LignePassage(this.p);
  final Passage p;

  @override
  Widget build(BuildContext context) {
    final nom = p.nom ?? 'QR inconnu';
    return CarteTF(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          AvatarInitiales(nom, taille: 48, fond: p.autorise ? TF.sureleve : const Color(0xFF8B1A1A)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nom, style: TF.corps(16, poids: FontWeight.w700), overflow: TextOverflow.ellipsis),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '${heure(p.date)}  •  ', style: TF.corps(13, couleur: TF.texte2)),
                      TextSpan(
                        text: p.autorise ? (p.formule ?? 'Abonnement') : (p.motif ?? 'Refusé'),
                        style: TF.corps(
                          13,
                          poids: FontWeight.w600,
                          couleur: p.autorise ? TF.texte2 : const Color(0xFFFF8A80),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Pastille(
            p.autorise ? 'Autorisé' : 'Refusé',
            couleur: p.autorise ? TF.lime : TF.danger,
            plein: true,
            icone: p.autorise ? Icons.check_circle_outline_rounded : Icons.cancel_outlined,
          ),
        ],
      ),
    );
  }
}

class _SaisieNumero extends StatefulWidget {
  const _SaisieNumero();

  @override
  State<_SaisieNumero> createState() => _SaisieNumeroState();
}

class _SaisieNumeroState extends State<_SaisieNumero> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.viewInsetsOf(context).bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Numéro d’adhérent', style: TF.titre(22, poids: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('Indiqué sous le QR code du membre (ex. TF-1042).', style: TF.corps(14, couleur: TF.texte2)),
          const SizedBox(height: 16),
          TextField(
            controller: _ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(prefixText: 'TF-  ', hintText: '1042'),
            onSubmitted: (v) => Navigator.pop(context, v.trim()),
          ),
          const SizedBox(height: 16),
          BoutonLime(
            label: 'Valider l’accès',
            icone: Icons.check_rounded,
            onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
          ),
        ],
      ),
    );
  }
}
