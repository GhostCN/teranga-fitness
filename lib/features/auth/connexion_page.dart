// Connexion et inscription des membres
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/config.dart';
import '../../core/saisie_telephone.dart';
import '../../core/liens.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../widgets/ui.dart';

class ConnexionPage extends ConsumerStatefulWidget {
  const ConnexionPage({super.key, this.inscription = false});
  final bool inscription;

  @override
  ConsumerState<ConnexionPage> createState() => _ConnexionPageState();
}

class _ConnexionPageState extends ConsumerState<ConnexionPage> {
  late bool _inscription = widget.inscription;
  final _form = GlobalKey<FormState>();
  final _nom = TextEditingController();
  final _tel = TextEditingController();
  final _email = TextEditingController();
  final _mdp = TextEditingController();
  bool _mdpVisible = false;
  bool _chargement = false;

  @override
  void dispose() {
    for (final c in [_nom, _tel, _email, _mdp]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _valider() async {
    if (!estConfigure) {
      afficherMessage(context, 'Mode démo : Supabase n’est pas configuré', erreur: true);
      return;
    }
    if (!_form.currentState!.validate()) return;
    setState(() => _chargement = true);
    try {
      if (_inscription) {
        final r = await sb.auth.signUp(
          email: _email.text.trim(),
          password: _mdp.text,
          data: {'nom': _nom.text.trim(), 'telephone': chiffresTelephone(_tel.text)},
        );
        if (r.session == null && mounted) {
          // Confirmation par e-mail activée dans Supabase
          afficherMessage(context, 'Compte créé : confirmez votre e-mail puis connectez-vous.');
          setState(() => _inscription = false);
        }
      } else {
        await Depot.seConnecter(_email.text.trim(), _mdp.text);
      }
      // La redirection vers l'espace membre ou équipe est faite par le routeur
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reglages = ref.watch(reglagesProvider).value ?? Reglages.parDefaut;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.canPop() ? context.pop() : context.go(Routes.vitrine),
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
                const Center(child: LogoTF(taille: 84)),
                const SizedBox(height: 16),
                const Center(child: Pastille('DAKAR • CORNICHE & ALMADIES', couleur: TF.lime)),
                const SizedBox(height: 12),
                Text('Bienvenue au Club', style: TF.titre(30), textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Text(
                  'L’énergie athlétique dakaroise combinée à l’esprit Teranga.',
                  style: TF.corps(15, couleur: TF.texte2),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                _Selecteur(inscription: _inscription, onChange: (v) => setState(() => _inscription = v)),
                const SizedBox(height: 20),
                if (_inscription) ...[
                  const _Libelle('Nom complet', droite: 'Requis'),
                  TextFormField(
                    controller: _nom,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.name],
                    decoration: const InputDecoration(
                      hintText: 'ex. Moussa Diop',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    validator: (v) => (v ?? '').trim().length < 2 ? 'Indiquez votre nom' : null,
                  ),
                  const SizedBox(height: 16),
                  const _Libelle('Numéro de téléphone'),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 56,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(color: TF.sureleve, borderRadius: BorderRadius.circular(TF.rChamp)),
                        alignment: Alignment.center,
                        child: Text('🇸🇳  +221', style: TF.corps(16, poids: FontWeight.w600)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _tel,
                          keyboardType: TextInputType.phone,
                          inputFormatters: const [FormatTelephoneSN()],
                          autofillHints: const [AutofillHints.telephoneNumberNational],
                          decoration: const InputDecoration(hintText: '77 123 45 67'),
                          validator: (v) {
                            final c = (v ?? '').replaceAll(RegExp(r'\D'), '');
                            return c.length == 9 ? null : 'Numéro à 9 chiffres';
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                _Libelle(_inscription ? 'Adresse e-mail' : 'E-mail ou numéro de téléphone'),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  // En connexion, un numéro saisi est espacé automatiquement (77 123 45 67)
                  inputFormatters: _inscription ? null : const [FormatIdentifiant()],
                  autofillHints: _inscription ? const [AutofillHints.email] : const [AutofillHints.username],
                  decoration: InputDecoration(
                    hintText: _inscription ? 'moussa.diop@gmail.com' : 'moussa.diop@gmail.com ou 77 123 45 67',
                    prefixIcon: Icon(_inscription ? Icons.mail_outline_rounded : Icons.person_outline_rounded),
                  ),
                  validator: (v) {
                    final s = (v ?? '').trim();
                    if (s.contains('@')) return null;
                    if (_inscription) return 'E-mail invalide';
                    final chiffres = s.replaceAll(RegExp(r'\D'), '');
                    return chiffres.length == 9 || (chiffres.length == 12 && chiffres.startsWith('221'))
                        ? null
                        : 'E-mail ou numéro à 9 chiffres';
                  },
                ),
                const SizedBox(height: 16),
                _Libelle('Mot de passe', droite: _inscription ? 'Min. 6 caractères' : null),
                TextFormField(
                  controller: _mdp,
                  obscureText: !_mdpVisible,
                  autofillHints: const [AutofillHints.password],
                  onFieldSubmitted: (_) => _valider(),
                  decoration: InputDecoration(
                    hintText: '••••••••',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(_mdpVisible ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                      onPressed: () => setState(() => _mdpVisible = !_mdpVisible),
                    ),
                  ),
                  validator: (v) => (v ?? '').length < 6 ? '6 caractères minimum' : null,
                ),
                if (!_inscription)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => context.push(Routes.motDePasse, extra: _email.text.trim()),
                      child: Text(
                        'Mot de passe oublié ?',
                        style: TF.corps(14, poids: FontWeight.w600, couleur: TF.lime),
                      ),
                    ),
                  ),
                if (_inscription) ...[
                  const SizedBox(height: 16),
                  CarteTF(
                    fond: TF.surface,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(color: TF.limeContainer, shape: BoxShape.circle),
                          child: const Icon(Icons.open_in_full_rounded, color: TF.lime, size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Votre abonnement est activé à l’accueil après paiement (Wave, Orange Money, espèces ou carte).',
                            style: TF.corps(13, couleur: TF.texte2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                BoutonLime(
                  label: _inscription ? 'Créer mon compte membre' : 'Se connecter',
                  icone: _inscription ? Icons.arrow_forward_rounded : Icons.login_rounded,
                  chargement: _chargement,
                  onPressed: _valider,
                ),
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: () => setState(() => _inscription = !_inscription),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: _inscription ? 'Déjà inscrit ? ' : 'Pas encore membre ? ',
                            style: TF.corps(14, couleur: TF.texte2),
                          ),
                          TextSpan(
                            text: _inscription ? 'Se connecter' : 'Créer un compte',
                            style: TF
                                .corps(14, poids: FontWeight.w700, couleur: TF.lime)
                                .copyWith(decoration: TextDecoration.underline, decorationColor: TF.lime),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                CarteTF(
                  onTap: () => ouvrirWhatsApp(reglages.whatsapp, 'Bonjour, j’ai besoin d’aide pour mon adhésion.'),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: TF.especes.withValues(alpha: 0.15), shape: BoxShape.circle),
                        child: const Icon(Icons.chat_outlined, color: TF.especes),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Besoin d’aide pour l’adhésion ?', style: TF.corps(15, poids: FontWeight.w700)),
                            Text('Écrivez à l’accueil sur WhatsApp', style: TF.corps(13, couleur: TF.texte2)),
                          ],
                        ),
                      ),
                      const Icon(Icons.open_in_new_rounded, color: TF.texte2, size: 20),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Selecteur extends StatelessWidget {
  const _Selecteur({required this.inscription, required this.onChange});
  final bool inscription;
  final ValueChanged<bool> onChange;

  @override
  Widget build(BuildContext context) {
    Widget onglet(String label, IconData icone, bool actif, bool valeur) => Expanded(
      child: Material(
        color: actif ? TF.lime : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onChange(valeur),
          child: SizedBox(
            height: 52,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icone, size: 20, color: actif ? TF.surLime : TF.texte),
                const SizedBox(width: 8),
                Text(label, style: TF.corps(16, poids: FontWeight.w700, couleur: actif ? TF.surLime : TF.texte)),
              ],
            ),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: TF.carte,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TF.bord),
      ),
      child: Row(
        children: [
          onglet('Connexion', Icons.login_rounded, !inscription, false),
          onglet('Inscription', Icons.how_to_reg_outlined, inscription, true),
        ],
      ),
    );
  }
}

class _Libelle extends StatelessWidget {
  const _Libelle(this.texte, {this.droite});
  final String texte;
  final String? droite;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(child: Text(texte, style: TF.corps(14, poids: FontWeight.w600, couleur: TF.texte2))),
        if (droite != null) Text(droite!, style: TF.corps(12, poids: FontWeight.w600, couleur: TF.lime)),
      ],
    ),
  );
}
