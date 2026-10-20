// Garde les écrans à jour sans « tirer pour rafraîchir » :
//  - en direct : un changement en base (Supabase Realtime) recharge les données concernées ;
//  - au retour dans l'app (premier plan) : tout est rechargé ;
//  - chaque minute au premier plan : planning et passages (les réservations des autres
//    membres ne sont pas envoyées en direct à un membre, RLS oblige).
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';
import 'providers.dart';

class RafraichissementAuto extends ConsumerStatefulWidget {
  const RafraichissementAuto({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<RafraichissementAuto> createState() => _RafraichissementAutoState();
}

class _RafraichissementAutoState extends ConsumerState<RafraichissementAuto> {
  RealtimeChannel? _canal;
  AppLifecycleListener? _cycle;
  Timer? _minute;
  Timer? _regroupement;
  final _tablesModifiees = <String>{};
  String? _moi;

  // Données à recharger quand une table change
  static final _parTable = <String, List<ProviderOrFamily>>{
    'passages': [passagesDuJourProvider, resumeMoisProvider],
    'abonnements': [mesAbonnementsProvider, membresProvider, paiementsRecentsProvider, resumeMoisProvider],
    'demandes_formule': [maDemandeProvider, membresProvider],
    'cours': [planningProvider, mesCoursCoachProvider, inscritsProvider],
    'reservations': [planningProvider, mesReservationsProvider, mesCoursCoachProvider, inscritsProvider],
    'profiles': [membresProvider, coachsProvider],
    'formules': [formulesProvider, toutesFormulesProvider],
    'settings': [reglagesProvider],
  };

  @override
  void initState() {
    super.initState();
    if (!estConfigure) return;
    _cycle = AppLifecycleListener(onResume: _auPremierPlan, onPause: () => _minute?.cancel());
    _demarrerMinute();
    ref.listenManual(sessionProvider, (_, session) => _abonner(session.value), fireImmediately: true);
  }

  @override
  void dispose() {
    _cycle?.dispose();
    _minute?.cancel();
    _regroupement?.cancel();
    _canal?.unsubscribe();
    super.dispose();
  }

  // Un canal par session : il suit la connexion et la déconnexion
  void _abonner(Session? session) {
    final id = session?.user.id;
    if (id == _moi) return;
    _moi = id;
    _canal?.unsubscribe();
    _canal = null;
    if (id == null) return;
    var canal = sb.channel('changements-$id');
    for (final table in _parTable.keys) {
      canal = canal.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (changement) => _signaler(table, changement),
      );
    }
    _canal = canal..subscribe();
  }

  // Plusieurs changements rapprochés (ex. un scan) ne déclenchent qu'un rechargement
  void _signaler(String table, PostgresChangePayload changement) {
    _tablesModifiees.add(table);
    final ligne = changement.newRecord.isNotEmpty ? changement.newRecord : changement.oldRecord;
    if (table == 'profiles' && ligne['id'] == _moi) _tablesModifiees.add('moi');
    _regroupement?.cancel();
    _regroupement = Timer(const Duration(milliseconds: 800), _recharger);
  }

  void _recharger() {
    final aRecharger = <ProviderOrFamily>{
      for (final t in _tablesModifiees) ...?_parTable[t],
      if (_tablesModifiees.contains('moi')) profilProvider,
    };
    _tablesModifiees.clear();
    if (!mounted) return;
    for (final p in aRecharger) {
      ref.invalidate(p);
    }
  }

  void _auPremierPlan() {
    _demarrerMinute();
    ref.invalidate(decalageHorlogeProvider);
    for (final p in {for (final l in _parTable.values) ...l, profilProvider}) {
      ref.invalidate(p);
    }
  }

  void _demarrerMinute() {
    _minute?.cancel();
    _minute = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted || _moi == null) return;
      ref.invalidate(planningProvider);
      ref.invalidate(passagesDuJourProvider);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
