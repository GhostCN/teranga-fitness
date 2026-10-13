import 'package:intl/intl.dart';

final _milliers = NumberFormat('#,##0', 'fr_FR');

/// 20000 → « 20 000 »
String montant(int n) => _milliers.format(n).replaceAll(' ', ' ').replaceAll(' ', ' ');

String dateCourte(DateTime d) => DateFormat('dd/MM/yyyy', 'fr_FR').format(d);
String dateLongue(DateTime d) => DateFormat('d MMMM', 'fr_FR').format(d);
String heure(DateTime d) => DateFormat('HH:mm', 'fr_FR').format(d.toLocal());
String jourCourt(DateTime d) => DateFormat('EEE', 'fr_FR').format(d).replaceAll('.', '').toUpperCase();
String moisAnnee(DateTime d) => DateFormat('MMM yyyy', 'fr_FR').format(d);

DateTime aujourdhui() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

/// Jours restants jusqu'à la date de fin incluse ; 0 si dépassée ou absente.
int joursRestants(DateTime? fin) {
  if (fin == null) return 0;
  final j = fin.difference(aujourdhui()).inDays + 1;
  return j < 0 ? 0 : j;
}

String initiales(String nom) {
  final mots = nom.trim().split(RegExp(r'\s+')).where((m) => m.isNotEmpty).toList();
  if (mots.isEmpty) return '?';
  if (mots.length == 1) return mots.first.substring(0, 1).toUpperCase();
  return (mots.first[0] + mots.last[0]).toUpperCase();
}

/// « 77 123 45 67 » → « 221771234567 » pour les liens wa.me
String numeroWhatsApp(String tel) {
  final chiffres = tel.replaceAll(RegExp(r'\D'), '');
  return chiffres.length == 9 ? '221$chiffres' : chiffres;
}

/// « 771234567 » → « +221 77 123 45 67 »
String telephoneLisible(String? tel) {
  if (tel == null || tel.isEmpty) return 'Pas de téléphone';
  var c = tel.replaceAll(RegExp(r'\D'), '');
  if (c.length == 12 && c.startsWith('221')) c = c.substring(3);
  if (c.length != 9) return tel;
  return '+221 ${c.substring(0, 2)} ${c.substring(2, 5)} ${c.substring(5, 7)} ${c.substring(7)}';
}
