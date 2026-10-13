import 'package:url_launcher/url_launcher.dart';

import 'format.dart';

Future<void> ouvrirWhatsApp(String numero, [String? message]) {
  final texte = message == null ? '' : '?text=${Uri.encodeComponent(message)}';
  return launchUrl(Uri.parse('https://wa.me/${numeroWhatsApp(numero)}$texte'), mode: LaunchMode.externalApplication);
}

Future<void> appeler(String numero) => launchUrl(Uri.parse('tel:+${numeroWhatsApp(numero)}'));

Future<void> ouvrirItineraire(String adresse) => launchUrl(
  Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(adresse)}'),
  mode: LaunchMode.externalApplication,
);

Future<void> ouvrirLien(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
