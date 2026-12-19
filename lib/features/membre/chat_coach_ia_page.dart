// Conversation avec le coach IA : questions sur le programme, technique, récupération.
// Le coach peut modifier le programme à la demande (la page programme se met à jour).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../widgets/ui.dart';

const _suggestions = [
  'Je n’ai que 30 minutes aujourd’hui',
  'Remplace un exercice que je n’aime pas',
  'Comment bien faire le squat ?',
  'J’ai des courbatures, je m’entraîne quand même ?',
];

class ChatCoachIaPage extends ConsumerStatefulWidget {
  const ChatCoachIaPage({super.key});

  @override
  ConsumerState<ChatCoachIaPage> createState() => _ChatCoachIaPageState();
}

class _ChatCoachIaPageState extends ConsumerState<ChatCoachIaPage> {
  final _saisie = TextEditingController();
  final _defilement = ScrollController();
  String? _enAttente; // message envoyé, en attente de la réponse

  @override
  void dispose() {
    _saisie.dispose();
    _defilement.dispose();
    super.dispose();
  }

  void _allerEnBas() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_defilement.hasClients) {
        _defilement.animateTo(
          _defilement.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _envoyer([String? texte]) async {
    final message = (texte ?? _saisie.text).trim();
    if (message.isEmpty || _enAttente != null) return;
    setState(() => _enAttente = message);
    _saisie.clear();
    _allerEnBas();
    try {
      final r = await Depot.discuterCoachIa(message);
      ref.invalidate(etatCoachIaProvider);
      if (r.programmeModifie) {
        // Recharge le programme, puis la conversation qui en dépend
        ref.invalidate(monProgrammeIaProvider);
        if (mounted) afficherMessage(context, 'Programme mis à jour');
      } else {
        ref.invalidate(messagesCoachIaProvider);
      }
      await ref.read(messagesCoachIaProvider.future);
      if (mounted) setState(() => _enAttente = null);
    } catch (e) {
      if (mounted) {
        _saisie.text = message;
        afficherMessage(context, messageErreur(e), erreur: true);
      }
    } finally {
      if (mounted) setState(() => _enAttente = null);
      _allerEnBas();
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(messagesCoachIaProvider);
    final etat = ref.watch(etatCoachIaProvider).value;
    final liste = messages.value ?? const <MessageCoachIa>[];
    final vide = liste.isEmpty && _enAttente == null;

    ref.listen(messagesCoachIaProvider, (_, __) => _allerEnBas());

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(color: TF.limeContainer, shape: BoxShape.circle),
              child: const Icon(Icons.auto_awesome_rounded, color: TF.lime, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Coach IA', style: TF.titre(19, poids: FontWeight.w700)),
                  if (etat != null)
                    Text(
                      '${etat.messagesRestants} message${etat.messagesRestants > 1 ? 's' : ''} restant${etat.messagesRestants > 1 ? 's' : ''} aujourd’hui',
                      style: TF.corps(12, couleur: TF.texte2),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child:
                messages.hasError && !messages.hasValue
                    ? Padding(
                      padding: const EdgeInsets.all(TF.marge),
                      child: EtatErreur(
                        erreur: messages.error!,
                        onReessayer: () => ref.invalidate(messagesCoachIaProvider),
                      ),
                    )
                    : !messages.hasValue
                    ? const Center(child: CircularProgressIndicator(color: TF.lime))
                    : vide
                    ? _Accueil(onSuggestion: _envoyer)
                    : ListView(
                      controller: _defilement,
                      padding: const EdgeInsets.all(TF.marge),
                      children: [
                        for (final m in liste) _Bulle(texte: m.contenu, duMembre: m.duMembre, heure: heure(m.date)),
                        if (_enAttente != null) ...[
                          _Bulle(texte: _enAttente!, duMembre: true),
                          const _Ecrit(),
                        ],
                      ],
                    ),
          ),
          _BarreSaisie(
            controleur: _saisie,
            actif: _enAttente == null && (etat?.messagesRestants ?? 1) > 0,
            onEnvoyer: _envoyer,
          ),
        ],
      ),
    );
  }
}

class _Accueil extends StatelessWidget {
  const _Accueil({required this.onSuggestion});

  final ValueChanged<String> onSuggestion;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(TF.marge),
    children: [
      const SizedBox(height: 12),
      const EtatVide(
        icone: Icons.chat_bubble_outline_rounded,
        titre: 'Pose ta question au coach IA',
        texte: 'Il connaît ton programme et peut l’adapter : exercice, durée, jours, difficulté.',
      ),
      Text('IDÉES', style: TF.etiquette()),
      const SizedBox(height: 8),
      for (final s in _suggestions)
        CarteTF(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          onTap: () => onSuggestion(s),
          child: Row(
            children: [
              Expanded(child: Text(s, style: TF.corps(14, poids: FontWeight.w600))),
              const Icon(Icons.north_east_rounded, size: 18, color: TF.lime),
            ],
          ),
        ),
    ],
  );
}

class _Bulle extends StatelessWidget {
  const _Bulle({required this.texte, required this.duMembre, this.heure});

  final String texte;
  final bool duMembre;
  final String? heure;

  @override
  Widget build(BuildContext context) => Align(
    alignment: duMembre ? Alignment.centerRight : Alignment.centerLeft,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: duMembre ? TF.lime : TF.carte,
          border: duMembre ? null : Border.all(color: TF.bord),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(duMembre ? 16 : 4),
            bottomRight: Radius.circular(duMembre ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SelectableText(
              texte,
              style: TF.corps(15, couleur: duMembre ? TF.surLime : TF.texte),
            ),
            if (heure != null) ...[
              const SizedBox(height: 2),
              Text(heure!, style: TF.corps(11, couleur: duMembre ? TF.surLime.withValues(alpha: 0.6) : TF.texte3)),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Indicateur « le coach écrit… »
class _Ecrit extends StatelessWidget {
  const _Ecrit();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: TF.carte,
        border: Border.all(color: TF.bord),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: TF.lime)),
          const SizedBox(width: 10),
          Text('Le coach écrit…', style: TF.corps(13, couleur: TF.texte2)),
        ],
      ),
    ),
  );
}

class _BarreSaisie extends StatelessWidget {
  const _BarreSaisie({required this.controleur, required this.actif, required this.onEnvoyer});

  final TextEditingController controleur;
  final bool actif;
  final VoidCallback onEnvoyer;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(color: TF.surface, border: Border(top: BorderSide(color: TF.bord))),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controleur,
                enabled: actif,
                minLines: 1,
                maxLines: 5,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onEnvoyer(),
                decoration: const InputDecoration(
                  hintText: 'Écris ton message…',
                  counterText: '',
                  contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: actif ? onEnvoyer : null,
              style: IconButton.styleFrom(
                backgroundColor: TF.lime,
                foregroundColor: TF.surLime,
                disabledBackgroundColor: TF.sureleve,
              ),
              icon: const Icon(Icons.arrow_upward_rounded),
            ),
          ],
        ),
      ),
    ),
  );
}
