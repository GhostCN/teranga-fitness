import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teranga_fitness/core/saisie_telephone.dart';

TextEditingValue saisir(TextInputFormatter f, String texte, {int? curseur}) => f.formatEditUpdate(
  TextEditingValue.empty,
  TextEditingValue(text: texte, selection: TextSelection.collapsed(offset: curseur ?? texte.length)),
);

void main() {
  test('espace en 2-3-2-2', () {
    expect(espacerTelephone('771234567'), '77 123 45 67');
    expect(espacerTelephone('7712'), '77 12');
    expect(espacerTelephone('77'), '77');
  });

  test('chiffres : retire l’indicatif 221 et limite à 9', () {
    expect(chiffresTelephone('+221 77 123 45 67'), '771234567');
    expect(chiffresTelephone('77-123-45-678'), '771234567');
  });

  group('FormatTelephoneSN', () {
    const f = FormatTelephoneSN();

    test('frappe chiffre par chiffre', () {
      var v = TextEditingValue.empty;
      for (final c in '771234567'.split('')) {
        v = f.formatEditUpdate(
          v,
          TextEditingValue(text: v.text + c, selection: TextSelection.collapsed(offset: v.text.length + 1)),
        );
      }
      expect(v.text, '77 123 45 67');
      expect(v.selection.end, v.text.length);
    });

    test('collage avec indicatif', () {
      expect(saisir(f, '+221771234567').text, '77 123 45 67');
    });

    test('ignore lettres et chiffres en trop', () {
      expect(saisir(f, '77a1234567999').text, '77 123 45 67');
    });

    test('garde le curseur après le bon chiffre', () {
      // Curseur après « 771 » dans « 7712 » → après « 77 1 »
      final v = saisir(f, '7712', curseur: 3);
      expect(v.text, '77 12');
      expect(v.selection.end, 4);
    });
  });

  group('FormatIdentifiant', () {
    const f = FormatIdentifiant();
    test('espace un numéro', () => expect(saisir(f, '771234567').text, '77 123 45 67'));
    test('laisse un e-mail intact', () => expect(saisir(f, 'awa77@gmail.com').text, 'awa77@gmail.com'));
  });
}
