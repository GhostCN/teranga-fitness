import 'package:flutter_test/flutter_test.dart';
import 'package:teranga_fitness/core/qr_dynamique.dart';

void main() {
  test('signature identique au serveur (HMAC-SHA256, 16 caractères)', () {
    // Valeur calculée indépendamment (Python hmac) pour ce secret et ce pas
    expect(
      codeAcces(numero: 'TF-1002', secret: '0b6f8c1e-1d2a-4c3b-9e8f-112233445566', pas: 59739400),
      'TF1.TF-1002.59739400.33d05dec00882e18',
    );
  });

  test('le code change toutes les 30 secondes', () {
    final t = DateTime.fromMillisecondsSinceEpoch(59739400 * 30 * 1000, isUtc: true);
    expect(pasQr(t), 59739400);
    expect(pasQr(t.add(const Duration(seconds: 29))), 59739400);
    expect(pasQr(t.add(const Duration(seconds: 30))), 59739401);
    expect(secondesRestantesQr(t.add(const Duration(seconds: 12))), 18);
  });
}
