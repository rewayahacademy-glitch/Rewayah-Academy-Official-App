// H19-G (19/12/2026) : « le retour recule toujours d'un pas, et revient ou
// l'on etait », cote direction, sur le VRAI routeur et l'application de
// demonstration de la direction (le harnais de BUREAU-NAV).
//
// - S2-1 : la fleche d'une page empilee recule dans l'historique du
//   navigateur, sans entree nouvelle : le retour du navigateur ne rouvre pas
//   la page fermee ;
// - S2-8 : la page des notifications s'empile sur la page d'ou l'on a ouvert
//   la cloche ; sa fleche y ramene, filtre compris ;
// - S2-9 : la loupe s'empile, elle n'efface pas la page d'avant ;
// - S2-13 : les retours ecrits en dur gardent la page et ses filtres ;
// - S3-1 : un dossier ouvert depuis « Enseignants » a « Enseignants » pour
//   parent, rechargement compris.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/app.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/admin_shell.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/features/alertes/ligne_alerte.dart';
import 'package:rewayah_academy/features/alertes/section_alertes.dart';
import 'package:rewayah_academy/features/com_messages/non_lus_messages.dart';
import 'package:rewayah_academy/features/notifications/notifications_page.dart';

import '../support/cloche.dart';
import '../support/demo/mode_demonstration.dart';
import '../support/demo/repere_demonstration.dart';
import '../support/navigateur_simule.dart';

Future<void> _stabiliser(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<GoRouter> _monter(
  WidgetTester tester,
  String depart, {
  Size taille = const Size(1440, 900),
  bool avecAlertes = false,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesDemoAdmin(
          environnement: 'staging',
          avecAlertes: avecAlertes,
        ),
        nonLusMessagesProvider.overrideWith((Ref _) async => 0),
      ],
      child: TranslationProvider(
        child: RewayahApp(
          builder: (BuildContext context, Widget? child) =>
              RepereDemonstration(child: child),
        ),
      ),
    ),
  );
  await _stabiliser(tester);
  final GoRouter routeur = ProviderScope.containerOf(
    tester.element(find.byType(RewayahApp)),
  ).read(routeurProvider);
  routeur.go(depart);
  await _stabiliser(tester);
  return routeur;
}

/// L'adresse complete de la page du dessus (requete comprise).
String _adresse(GoRouter routeur) {
  final RouteMatchList config = routeur.routerDelegate.currentConfiguration;
  final RouteMatchBase dernier = config.last;
  if (dernier is ImperativeRouteMatch) {
    return dernier.matches.uri.toString();
  }
  return config.uri.toString();
}

String _chemin(GoRouter routeur) => Uri.parse(_adresse(routeur)).path;

Future<void> _fleche(WidgetTester tester) async {
  await tester.tap(find.byType(DisqueRetour).last);
  await _stabiliser(tester);
}

const Map<String, String> _file = <String, String>{'etape': 'entretien'};

String get _listeFiltree => Uri(
  path: Routes.adminPersonnesCandidatures,
  queryParameters: _file,
).toString();

String get _dossier => Routes.adminPersonnesCandidaturePour(
  'CAND-2026-0001',
  fileDeLaListe: _file,
);

void main() {
  testWidgets('S2-1 : la fleche d un dossier empile recule dans le '
      'navigateur ; son retour ne rouvre pas le dossier', (
    WidgetTester tester,
  ) async {
    final NavigateurSimule navigateur = NavigateurSimule.installer(tester);
    final GoRouter routeur = await _monter(tester, _listeFiltree);
    unawaited(routeur.push<void>(_dossier));
    await _stabiliser(tester);
    expect(_adresse(routeur), _dossier);
    final int entrees = navigateur.entrees.length;
    final int rang = navigateur.rang;

    await _fleche(tester);
    expect(_adresse(routeur), _listeFiltree);
    // Avant H19-G : un `pop` publiait une entree nouvelle, et le retour du
    // navigateur rouvrait le dossier ferme.
    expect(navigateur.reculsDemandes, 1);
    expect(navigateur.entrees, hasLength(entrees));
    expect(navigateur.rang, rang - 1);

    // Le retour du navigateur, maintenant : il ne rouvre pas le dossier.
    await navigateur.retour();
    await _stabiliser(tester);
    expect(_adresse(routeur), isNot(_dossier));
    expect(tester.takeException(), isNull);
  });

  testWidgets('S2-8 : la page des notifications s empile sur la liste '
      'filtree ; sa fleche y ramene, filtre compris', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await _monter(tester, _listeFiltree);
    await tester.tap(
      find.bySemanticsLabel(t.commun.entete.notifications).first,
    );
    await _stabiliser(tester);
    await toucherVoirTout(tester);
    expect(_chemin(routeur), Routes.adminNotifications);
    expect(find.byType(NotificationsPage), findsOneWidget);

    await _fleche(tester);
    // Avant H19-G : l'Accueil de la direction.
    expect(_adresse(routeur), _listeFiltree);
    expect(tester.takeException(), isNull);
  });

  testWidgets('S2-8 : apres un lien direct, la fleche des notifications mene '
      'a l Accueil', (WidgetTester tester) async {
    final GoRouter routeur = await _monter(tester, Routes.adminNotifications);
    await _fleche(tester);
    expect(_chemin(routeur), Routes.admin);
  });

  testWidgets('S2-9 : la loupe s empile ; la fleche rend la liste filtree', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await _monter(tester, _listeFiltree);
    final VoidCallback? loupe = tester
        .widget<AdminShell>(find.byType(AdminShell))
        .onRechercheMetier;
    expect(loupe, isNotNull, reason: 'la recherche est servie en demo');
    loupe!();
    await _stabiliser(tester);
    expect(_chemin(routeur), Routes.recherche);
    expect(routeur.canPop(), isTrue);

    // La loupe touchee une seconde fois n'empile pas la recherche sur
    // elle-meme.
    tester
        .widget<AdminShell>(find.byType(AdminShell).last)
        .onRechercheMetier
        ?.call();
    await _stabiliser(tester);

    await _fleche(tester);
    // Avant H19-G : la recherche remplacait la liste ; le retour menait a
    // l'Accueil.
    expect(_adresse(routeur), _listeFiltree);
    expect(tester.takeException(), isNull);
  });

  testWidgets('S2-6 (direction) : « Mon compte » s empile ; la fleche rend la '
      'liste filtree', (WidgetTester tester) async {
    final GoRouter routeur = await _monter(tester, _listeFiltree);
    tester.widget<AdminShell>(find.byType(AdminShell)).onCompte();
    await _stabiliser(tester);
    expect(_chemin(routeur), Routes.compte);
    expect(routeur.canPop(), isTrue);
    await _fleche(tester);
    expect(_adresse(routeur), _listeFiltree);
  });

  group('S2-11 : les alertes ouvrent leur objet par-dessus', () {
    testWidgets('page des alertes : l objet s empile ; le retour rend les '
        'alertes', (WidgetTester tester) async {
      final GoRouter routeur = await _monter(
        tester,
        Routes.adminAlertes,
        avecAlertes: true,
      );
      final Finder ligne = find.byType(LigneAlerte);
      expect(ligne, findsWidgets);
      await tester.ensureVisible(ligne.first);
      await tester.tap(ligne.first);
      await _stabiliser(tester);
      // Avant H19-G : l'objet remplacait la page des alertes.
      expect(routeur.canPop(), isTrue);
      expect(_chemin(routeur), isNot(Routes.adminAlertes));

      // L'objet de demonstration est une liste de rubrique : sur ordinateur,
      // elle n'a pas de fleche (la barre laterale) ; la touche retour du
      // systeme fait ce que fait le retour du navigateur.
      await tester.binding.handlePopRoute();
      await _stabiliser(tester);
      expect(_chemin(routeur), Routes.adminAlertes);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tableau de bord : l objet d une alerte s empile ; le retour '
        'rend le tableau de bord', (WidgetTester tester) async {
      final GoRouter routeur = await _monter(
        tester,
        Routes.admin,
        avecAlertes: true,
      );
      final Finder ligne = find.descendant(
        of: find.byKey(SectionAlertes.cle),
        matching: find.byType(LigneAlerte),
      );
      expect(ligne, findsWidgets);
      await tester.ensureVisible(ligne.first);
      await tester.tap(ligne.first);
      await _stabiliser(tester);
      expect(routeur.canPop(), isTrue);
      expect(_chemin(routeur), isNot(Routes.admin));

      // L'objet de demonstration est une liste de rubrique : sur ordinateur,
      // elle n'a pas de fleche (la barre laterale) ; la touche retour du
      // systeme fait ce que fait le retour du navigateur.
      await tester.binding.handlePopRoute();
      await _stabiliser(tester);
      expect(_chemin(routeur), Routes.admin);
      expect(tester.takeException(), isNull);
    });
  });

  group('S3-1 : un dossier ouvert depuis « Enseignants »', () {
    testWidgets('l adresse garde l origine ; apres un lien direct, la fleche '
        'mene a Enseignants, pas aux Candidatures', (
      WidgetTester tester,
    ) async {
      final String dossier = Routes.adminPersonnesCandidaturePour(
        'CAND-2026-0001',
        depuisEnseignants: true,
      );
      final GoRouter routeur = await _monter(tester, dossier);
      expect(routeur.canPop(), isFalse);
      await _fleche(tester);
      expect(_chemin(routeur), Routes.adminPersonnesEnseignants);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sans l origine, le parent reste la liste des Candidatures', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monter(
        tester,
        Routes.adminPersonnesCandidaturePour('CAND-2026-0001'),
      );
      await _fleche(tester);
      expect(_chemin(routeur), Routes.adminPersonnesCandidatures);
    });
  });
}
