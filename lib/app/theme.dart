// Charte graphique Teranga Fitness Dakar : couleurs, typographie et thème Material 3.
// Police unique : Plus Jakarta Sans (titres en 700–800, texte en 400–600).
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class TF {
  // Marque
  static const lime = Color(0xFFC6FF3D);
  static const limePressed = Color(0xFFAEE61B);
  static const limeContainer = Color(0xFF2A3A10);

  // Surfaces
  static const fond = Color(0xFF0E0F12);
  static const surface = Color(0xFF121316);
  static const carte = Color(0xFF191B20);
  static const sureleve = Color(0xFF23262E);
  static const bord = Color(0xFF2C303A);

  // Texte
  static const texte = Color(0xFFFFFFFF);
  static const texte2 = Color(0xFF9DA4B0);
  static const texte3 = Color(0xFF5C616E);
  static const surLime = Color(0xFF0E0F12);

  // Statuts
  static const succes = Color(0xFF10B981);
  static const alerte = Color(0xFFF59E0B);
  static const danger = Color(0xFFEF4444);
  static const inactif = Color(0xFF6B7280);

  // Paiements
  static const wave = Color(0xFF1DA1F2);
  static const orangeMoney = Color(0xFFFF7900);
  static const especes = Color(0xFF22C55E);
  static const carteBancaire = Color(0xFF3B82F6);

  // Rayons
  static const rCarte = 16.0;
  static const rChamp = 12.0;
  static const rQr = 20.0;

  // Espacements
  static const marge = 16.0;

  static TextStyle titre(double taille, {FontWeight poids = FontWeight.w800, Color couleur = texte}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: taille,
        fontWeight: poids,
        color: couleur,
        height: 1.15,
        letterSpacing: -0.5,
      );

  static TextStyle corps(
    double taille, {
    FontWeight poids = FontWeight.w400,
    Color couleur = texte,
    double? espacement,
  }) => GoogleFonts.plusJakartaSans(fontSize: taille, fontWeight: poids, color: couleur, letterSpacing: espacement);

  // Petit libellé en capitales (ex. « FORMULE EN COURS »)
  static TextStyle etiquette({Color couleur = texte2}) =>
      GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w700, color: couleur, letterSpacing: 0.8);
}

ThemeData construireTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  final police = GoogleFonts.plusJakartaSansTextTheme(
    base.textTheme,
  ).apply(bodyColor: TF.texte, displayColor: TF.texte);

  return base.copyWith(
    scaffoldBackgroundColor: TF.fond,
    colorScheme: const ColorScheme.dark(
      primary: TF.lime,
      onPrimary: TF.surLime,
      secondary: TF.wave,
      tertiary: TF.orangeMoney,
      surface: TF.surface,
      onSurface: TF.texte,
      surfaceContainer: TF.carte,
      surfaceContainerHigh: TF.sureleve,
      outline: TF.bord,
      error: TF.danger,
    ),
    textTheme: police.copyWith(
      displayLarge: TF.titre(36),
      headlineLarge: TF.titre(26, poids: FontWeight.w700),
      headlineMedium: TF.titre(22, poids: FontWeight.w700),
      titleLarge: TF.corps(18, poids: FontWeight.w700),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: TF.fond,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleTextStyle: TF.titre(20, poids: FontWeight.w700),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: TF.sureleve,
      hintStyle: TF.corps(15, couleur: TF.texte3),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      prefixIconColor: TF.texte2,
      suffixIconColor: TF.texte2,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(TF.rChamp), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(TF.rChamp), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TF.rChamp),
        borderSide: const BorderSide(color: TF.lime, width: 1.5),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: TF.surface,
      indicatorColor: TF.sureleve,
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TF.corps(12, poids: FontWeight.w600, couleur: s.contains(WidgetState.selected) ? TF.lime : TF.texte2),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? TF.lime : TF.texte2),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: TF.sureleve,
      contentTextStyle: TF.corps(14),
      behavior: SnackBarBehavior.floating,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: TF.sureleve,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    dividerColor: TF.bord,
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? TF.surLime : TF.texte),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? TF.lime : TF.sureleve),
    ),
  );
}
