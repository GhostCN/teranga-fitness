// Navigation : vitrine publique, espace membre et espace équipe (onglets)
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/models.dart';
import '../data/providers.dart';
import '../features/auth/connexion_page.dart';
import '../features/auth/mot_de_passe_page.dart';
import '../features/coach/mes_cours_page.dart';
import '../features/membre/carte_page.dart';
import '../features/membre/chat_coach_ia_page.dart';
import '../features/membre/coach_ia_page.dart';
import '../features/membre/planning_page.dart';
import '../features/membre/profil_page.dart';
import '../features/membre/questionnaire_ia_page.dart';
import '../features/staff/cours_page.dart';
import '../features/staff/encaissement_page.dart';
import '../features/staff/gestion_page.dart';
import '../features/staff/membres_page.dart';
import '../features/staff/resultat_scan_page.dart';
import '../features/staff/scanner_page.dart';
import '../features/vitrine/vitrine_page.dart';
import 'theme.dart';

abstract final class Routes {
  static const vitrine = '/';
  static const connexion = '/connexion';
  static const motDePasse = '/mot-de-passe';
  static const carte = '/membre/carte';
  static const planning = '/membre/planning';
  static const coachIa = '/membre/coach-ia';
  static const questionnaireIa = '/membre/coach-ia/questionnaire';
  static const chatIa = '/membre/coach-ia/chat';
  static const profil = '/membre/profil';
  static const accueilStaff = '/staff/accueil';
  static const membres = '/staff/membres';
  static const cours = '/staff/cours';
  static const gestion = '/staff/gestion';
  static const coursCoach = '/coach/cours';
  static const profilCoach = '/coach/profil';
  static const carteCoach = '/coach/carte';
  static const resultatScan = '/staff/resultat';
  static const encaissement = '/staff/encaisser';

  static String espace(Profil? p) => switch (p) {
    final p? when p.estStaff => accueilStaff,
    final p? when p.estCoach => coursCoach,
    _ => carte,
  };
}

final _racine = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  // Recalcule les redirections quand la session ou le profil change
  final rafraichir = ValueNotifier(0);
  ref.listen(profilProvider, (_, __) => rafraichir.value++);
  ref.onDispose(rafraichir.dispose);

  return GoRouter(
    navigatorKey: _racine,
    initialLocation: Routes.vitrine,
    refreshListenable: rafraichir,
    redirect: (context, state) {
      final profil = ref.read(profilProvider);
      if (profil.isLoading) return null;
      final p = profil.value;
      final chemin = state.matchedLocation;

      if (chemin == Routes.connexion || chemin == Routes.motDePasse) return p != null ? Routes.espace(p) : null;
      final protege = chemin.startsWith('/membre') || chemin.startsWith('/staff') || chemin.startsWith('/coach');
      if (protege && p == null) return Routes.connexion;
      if (chemin.startsWith('/staff') && p != null && !p.estStaff) return Routes.carte;
      if (chemin == Routes.gestion && p != null && !p.estAdmin) return Routes.accueilStaff;
      if (chemin.startsWith('/coach') && p != null && !p.estCoach && !p.estAdmin) return Routes.espace(p);
      return null;
    },
    routes: [
      GoRoute(path: Routes.vitrine, builder: (_, __) => const VitrinePage()),
      GoRoute(path: Routes.motDePasse, builder: (_, s) => MotDePassePage(identifiant: s.extra as String?)),
      GoRoute(
        path: Routes.connexion,
        builder: (_, s) => ConnexionPage(inscription: s.uri.queryParameters['mode'] == 'inscription'),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => _Onglets(shell: shell, onglets: _ongletsMembre),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: Routes.carte, builder: (_, __) => const CartePage())]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.planning, builder: (_, __) => const PlanningPage())]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.coachIa, builder: (_, __) => const CoachIaPage())]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.profil, builder: (_, __) => const ProfilPage())]),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => _Onglets(shell: shell, onglets: _ongletsCoach),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: Routes.coursCoach, builder: (_, __) => const MesCoursPage())]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.carteCoach, builder: (_, __) => const CartePage())]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.profilCoach, builder: (_, __) => const ProfilPage())]),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => _Onglets(shell: shell, onglets: _ongletsStaff),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: Routes.accueilStaff, builder: (_, __) => const ScannerPage())]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.membres, builder: (_, __) => const MembresPage())]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.cours, builder: (_, __) => const CoursStaffPage())]),
          // Dernier onglet, affiché aux admins uniquement
          StatefulShellBranch(routes: [GoRoute(path: Routes.gestion, builder: (_, __) => const GestionPage())]),
        ],
      ),
      // Coach IA : questionnaire et conversation en plein écran (sans les onglets)
      GoRoute(
        parentNavigatorKey: _racine,
        path: Routes.questionnaireIa,
        builder: (_, __) => const QuestionnaireIaPage(),
      ),
      GoRoute(parentNavigatorKey: _racine, path: Routes.chatIa, builder: (_, __) => const ChatCoachIaPage()),
      GoRoute(
        parentNavigatorKey: _racine,
        path: Routes.resultatScan,
        builder: (_, s) => ResultatScanPage(resultat: s.extra! as ResultatScan),
      ),
      GoRoute(
        parentNavigatorKey: _racine,
        path: Routes.encaissement,
        builder: (_, s) => EncaissementPage(membre: s.extra! as MembreStaff),
      ),
    ],
  );
});

typedef _Onglet = ({IconData icone, IconData iconeActive, String label});

const _ongletsMembre = <_Onglet>[
  (icone: Icons.qr_code_2_rounded, iconeActive: Icons.qr_code_2_rounded, label: 'Ma carte'),
  (icone: Icons.calendar_month_outlined, iconeActive: Icons.calendar_month_rounded, label: 'Planning'),
  (icone: Icons.auto_awesome_outlined, iconeActive: Icons.auto_awesome_rounded, label: 'Coach IA'),
  (icone: Icons.person_outline_rounded, iconeActive: Icons.person_rounded, label: 'Profil'),
];

const _ongletsCoach = <_Onglet>[
  (icone: Icons.sports_outlined, iconeActive: Icons.sports_rounded, label: 'Mes cours'),
  (icone: Icons.qr_code_2_rounded, iconeActive: Icons.qr_code_2_rounded, label: 'Ma carte'),
  (icone: Icons.person_outline_rounded, iconeActive: Icons.person_rounded, label: 'Profil'),
];

const _ongletsStaff = <_Onglet>[
  (icone: Icons.qr_code_scanner_rounded, iconeActive: Icons.qr_code_scanner_rounded, label: 'Accueil'),
  (icone: Icons.group_outlined, iconeActive: Icons.group_rounded, label: 'Membres'),
  (icone: Icons.calendar_month_outlined, iconeActive: Icons.calendar_month_rounded, label: 'Cours'),
  (icone: Icons.insights_outlined, iconeActive: Icons.insights_rounded, label: 'Gestion'),
];

class _Onglets extends ConsumerWidget {
  const _Onglets({required this.shell, required this.onglets});

  final StatefulNavigationShell shell;
  final List<_Onglet> onglets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // L'onglet Gestion (dernier) n'apparaît que pour les admins
    final admin = ref.watch(profilProvider).value?.estAdmin ?? false;
    final visibles = onglets == _ongletsStaff && !admin ? onglets.sublist(0, onglets.length - 1) : onglets;
    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: TF.bord))),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: [
            for (final o in visibles)
              NavigationDestination(icon: Icon(o.icone), selectedIcon: Icon(o.iconeActive), label: o.label),
          ],
        ),
      ),
    );
  }
}
