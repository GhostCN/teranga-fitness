// Mot de passe oublié : code à 6 chiffres reçu par e-mail, puis nouveau mot de passe
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/config.dart';
import '../../core/saisie_telephone.dart';
import '../../data/providers.dart';
import '../../widgets/ui.dart';

class MotDePassePage extends StatefulWidget {
  const MotDePassePage({super.key, this.identifiant});
  final String? identifiant;

  @override
  State<MotDePassePage> createState() => _MotDePassePageState();
}

class _MotDePassePageState extends State<MotDePassePage> {
  final _form = GlobalKey<FormState>();
  late final _identifiant = TextEditingController(text: widget.identifiant);
  final _code = TextEditingController();
  final _mdp = TextEditingController();
  final _confirmation = TextEditingController();
  bool _codeEnvoye = false;
  bool _chargement = false;
  bool _mdpVisible = false;
  int _attente = 0; // secondes avant de pouvoir renvoyer un code
  Timer? _minuteur;

  @override
  void dispose() {
    _minuteur?.cancel();
    for (final c in [_identifiant, _code, _mdp, _confirmation]) {
      c.dispose();
    }
    super.dispose();
  }

  void _demarrerAttente() {
    _attente = 60;
    _minuteur?.cancel();
    _minuteur = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _attente--);
      if (_attente <= 0) t.cancel();
    });
  }

  Future<void> _envoyer() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _chargement = true);
    try {
      final message = await Depot.envoyerCodeMotDePasse(_identifiant.text.trim());
      if (!mounted) return;
      setState(() => _codeEnvoye = true);
      _demarrerAttente();
      afficherMessage(context, message);
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  Future<void> _valider() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _chargement = true);
    try {
      await Depot.reinitialiserMotDePasse(_identifiant.text.trim(), _code.text.trim(), _mdp.text);
      // Session ouverte : le routeur redirige vers l'espace de l'utilisateur
      if (mounted) afficherMessage(context, 'Mot de passe modifié, vous êtes connecté');
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  String? _validerIdentifiant(String? v) {
    final s = (v ?? '').trim();
    if (s.contains('@')) return null;
    final c = s.replaceAll(RegExp(r'\D'), '');
    return c.length == 9 || (c.length == 12 && c.startsWith('221')) ? null : 'E-mail ou numéro à 9 chiffres';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.canPop() ? context.pop() : context.go(Routes.connexion),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(TF.marge, 0, TF.marge, 32),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 72,
                    height: 72,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: TF.sureleve, borderRadius: BorderRadius.circular(22)),
                    child: const Icon(Icons.lock_reset_rounded, color: TF.lime, size: 36),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Mot de passe oublié', style: TF.titre(28)),
                const SizedBox(height: 6),
                Text(
                  _codeEnvoye
                      ? 'Saisissez le code à 6 chiffres reçu par e-mail et choisissez un nouveau mot de passe.'
                      : 'Indiquez votre e-mail ou votre numéro : nous envoyons un code à l’adresse e-mail de votre compte.',
                  style: TF.corps(15, couleur: TF.texte2),
                ),
                const SizedBox(height: 24),
                Text('E-mail ou numéro de téléphone', style: TF.corps(14, poids: FontWeight.w600, couleur: TF.texte2)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _identifiant,
                  enabled: !_codeEnvoye,
                  keyboardType: TextInputType.emailAddress,
                  inputFormatters: const [FormatIdentifiant()],
                  decoration: const InputDecoration(
                    hintText: 'moussa.diop@gmail.com ou 77 123 45 67',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  validator: _validerIdentifiant,
                ),
                if (_codeEnvoye) ...[
                  const SizedBox(height: 16),
                  Text('Code reçu par e-mail', style: TF.corps(14, poids: FontWeight.w600, couleur: TF.texte2)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _code,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                    textAlign: TextAlign.center,
                    style: TF.titre(26, couleur: TF.lime).copyWith(letterSpacing: 10),
                    decoration: const InputDecoration(hintText: '••••••'),
                    validator: (v) => (v ?? '').length == 6 ? null : 'Code à 6 chiffres',
                  ),
                  const SizedBox(height: 16),
                  Text('Nouveau mot de passe', style: TF.corps(14, poids: FontWeight.w600, couleur: TF.texte2)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _mdp,
                    obscureText: !_mdpVisible,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: InputDecoration(
                      hintText: '6 caractères minimum',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(_mdpVisible ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                        onPressed: () => setState(() => _mdpVisible = !_mdpVisible),
                      ),
                    ),
                    validator: (v) => (v ?? '').length < 6 ? '6 caractères minimum' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _confirmation,
                    obscureText: !_mdpVisible,
                    decoration: const InputDecoration(
                      hintText: 'Confirmer le mot de passe',
                      prefixIcon: Icon(Icons.lock_outline_rounded),
                    ),
                    validator: (v) => v == _mdp.text ? null : 'Les deux mots de passe sont différents',
                    onFieldSubmitted: (_) => _valider(),
                  ),
                ],
                const SizedBox(height: 24),
                BoutonLime(
                  label: _codeEnvoye ? 'Changer le mot de passe' : 'Recevoir un code',
                  icone: _codeEnvoye ? Icons.check_rounded : Icons.mail_outline_rounded,
                  chargement: _chargement,
                  onPressed: _codeEnvoye ? _valider : _envoyer,
                ),
                if (_codeEnvoye) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _attente > 0 || _chargement ? null : _envoyer,
                    child: Text(_attente > 0 ? 'Renvoyer le code dans $_attente s' : 'Renvoyer le code'),
                  ),
                  TextButton(
                    onPressed:
                        () => setState(() {
                          _codeEnvoye = false;
                          _code.clear();
                        }),
                    child: const Text('Changer d’e-mail ou de numéro'),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Pas d’e-mail reçu ? Vérifiez les courriers indésirables, ou demandez à l’accueil de vérifier l’adresse de votre compte.',
                  style: TF.corps(13, couleur: TF.texte3),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
