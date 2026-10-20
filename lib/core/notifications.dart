// Notifications push (Firebase Cloud Messaging).
// Actives sur Android dès que android/app/google-services.json est présent ; sans lui, l'app
// fonctionne normalement, sans notifications. iOS : à brancher avec le compte Apple payant.
// L'envoi se fait côté serveur (fonction envoyer-notifications, migration notifications).
import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/router.dart';
import '../data/providers.dart';
import 'config.dart';

const _canal = AndroidNotificationChannel(
  'teranga',
  'Teranga Fitness',
  description: 'Abonnement, rappels de cours et informations de l’équipe',
  importance: Importance.high,
);

/// Jeton FCM de ce téléphone, retiré du compte à la déconnexion
String? jetonNotifications;

class NotificationsPush extends ConsumerStatefulWidget {
  const NotificationsPush({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<NotificationsPush> createState() => _NotificationsPushState();
}

class _NotificationsPushState extends ConsumerState<NotificationsPush> {
  final _locales = FlutterLocalNotificationsPlugin();
  final _abonnements = <StreamSubscription<dynamic>>[];
  bool _actif = false;

  @override
  void initState() {
    super.initState();
    _demarrer();
  }

  @override
  void dispose() {
    for (final a in _abonnements) {
      a.cancel();
    }
    super.dispose();
  }

  Future<void> _demarrer() async {
    if (!estConfigure || kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Firebase.initializeApp();
    } catch (_) {
      return; // pas de google-services.json : notifications désactivées
    }
    _actif = true;

    await _locales.initialize(
      const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_notification')),
      onDidReceiveNotificationResponse: (r) => _ouvrir(r.payload),
    );
    await _locales
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_canal);

    final fcm = FirebaseMessaging.instance;
    // App ouverte : Android n'affiche rien de lui-même, on montre la notification
    _abonnements.add(FirebaseMessaging.onMessage.listen(_afficher));
    // Notification touchée alors que l'app était en arrière-plan ou fermée
    _abonnements.add(FirebaseMessaging.onMessageOpenedApp.listen((m) => _ouvrir(m.data['lien'] as String?)));
    final initiale = await fcm.getInitialMessage();
    if (initiale != null) _ouvrir(initiale.data['lien'] as String?);
    // Jeton d'enregistrement classique, accepté par l'API d'envoi FCM v1 (champ « token »)
    // ignore: deprecated_member_use
    _abonnements.add(fcm.onTokenRefresh.listen(_enregistrer));

    ref.listenManual(sessionProvider, (_, s) => _connexion(s.value), fireImmediately: true);
  }

  Future<void> _connexion(Session? session) async {
    if (!_actif || session == null) return;
    final permission = await FirebaseMessaging.instance.requestPermission();
    if (permission.authorizationStatus == AuthorizationStatus.denied) return;
    // ignore: deprecated_member_use
    final jeton = await FirebaseMessaging.instance.getToken();
    if (jeton != null) await _enregistrer(jeton);
  }

  Future<void> _enregistrer(String jeton) async {
    jetonNotifications = jeton;
    if (sb.auth.currentSession == null) return;
    try {
      await sb.rpc('enregistrer_appareil', params: {'p_jeton': jeton, 'p_plateforme': 'android'});
    } catch (_) {
      // nouvel essai au prochain lancement
    }
  }

  void _afficher(RemoteMessage m) {
    final n = m.notification;
    if (n == null) return;
    _locales.show(
      m.hashCode,
      n.title,
      n.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _canal.id,
          _canal.name,
          channelDescription: _canal.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_notification',
          color: const Color(0xFFC6FF3D),
        ),
      ),
      payload: m.data['lien'] as String?,
    );
  }

  void _ouvrir(String? lien) {
    if (lien == null || lien.isEmpty || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(routerProvider).go(lien));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
