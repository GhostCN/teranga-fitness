// QR d'accès dynamique : un code par période de 30 s, signé avec le secret du membre.
// Même calcul côté serveur dans valider_acces (migration qr_dynamique).
import 'dart:convert';

import 'package:crypto/crypto.dart';

const periodeQr = 30; // secondes

/// Période en cours (nombre de tranches de 30 s depuis 1970) pour une heure donnée
int pasQr(DateTime heure) => heure.millisecondsSinceEpoch ~/ 1000 ~/ periodeQr;

/// Secondes restantes avant le code suivant
int secondesRestantesQr(DateTime heure) => periodeQr - (heure.millisecondsSinceEpoch ~/ 1000) % periodeQr;

/// Contenu du QR : `TF1.<numero>.<pas>.<signature>`
String codeAcces({required String numero, required String secret, required int pas}) {
  final signature = Hmac(sha256, utf8.encode(secret)).convert(utf8.encode('$numero.$pas')).toString().substring(0, 16);
  return 'TF1.$numero.$pas.$signature';
}
