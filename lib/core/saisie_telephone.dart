// Saisie des numéros sénégalais au format « 77 123 45 67 » (2-3-2-2), espacés pendant la frappe.
import 'package:flutter/services.dart';

/// Espace 9 chiffres en 2-3-2-2 : « 771234567 » → « 77 123 45 67 »
String espacerTelephone(String chiffres) {
  final b = StringBuffer();
  for (var i = 0; i < chiffres.length; i++) {
    if (i == 2 || i == 5 || i == 7) b.write(' ');
    b.write(chiffres[i]);
  }
  return b.toString();
}

/// Ne garde que les 9 chiffres du numéro (retire un indicatif 221 éventuel)
String chiffresTelephone(String texte) {
  var c = texte.replaceAll(RegExp(r'\D'), '');
  if (c.length > 9 && c.startsWith('221')) c = c.substring(3);
  return c.length > 9 ? c.substring(0, 9) : c;
}

/// Champ téléphone : chiffres uniquement, 9 au maximum, espacés automatiquement
class FormatTelephoneSN extends TextInputFormatter {
  const FormatTelephoneSN();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue ancien, TextEditingValue nouveau) =>
      _formater(nouveau, chiffresTelephone(nouveau.text));
}

/// Champ « e-mail ou téléphone » : espace le numéro tant qu'aucune lettre ni @ n'est saisi
class FormatIdentifiant extends TextInputFormatter {
  const FormatIdentifiant();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue ancien, TextEditingValue nouveau) {
    final t = nouveau.text;
    if (t.isEmpty || RegExp(r'[^\d\s+\-().]').hasMatch(t)) return nouveau; // e-mail : texte libre
    return _formater(nouveau, chiffresTelephone(t));
  }
}

// Remet le curseur après le même nombre de chiffres qu'avant le formatage
TextEditingValue _formater(TextEditingValue valeur, String chiffres) {
  final texte = espacerTelephone(chiffres);
  final avantCurseur = valeur.text
      .substring(0, valeur.selection.end.clamp(0, valeur.text.length))
      .replaceAll(RegExp(r'\D'), '')
      .length
      .clamp(0, chiffres.length);
  var pos = 0;
  for (var vus = 0; pos < texte.length && vus < avantCurseur; pos++) {
    if (texte[pos] != ' ') vus++;
  }
  return TextEditingValue(text: texte, selection: TextSelection.collapsed(offset: pos));
}
