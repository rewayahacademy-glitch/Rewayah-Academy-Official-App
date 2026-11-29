// AD-S : la coque admin sur le VRAI routeur et la vraie application, comme
// `main.dart` la monte en demonstration (`?demo=admin`) : chaque bouton est
// tape depuis la coquille reelle (K-07, K-13).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/app.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/widgets/admin_shell.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/features/admin_tableau/bento_vivant.dart';

import '../support/demo/mode_demonstration.dart';
import '../support/demo/repere_demonstration.dart';
import '../support/selecteur_section.dart';

Future<void> _stabiliser(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<GoRouter> _monter(
  WidgetTester tester,
  Size taille,
  String depart,
) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: surchargesDemoAdmin(environnement: 'staging'),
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

// La page du dessus, y compris une page empilee (`push`, BE-LISTE : le retour
// ramene d'ou l'on vient).
String _chemin(GoRouter routeur) =>
    routeur.routerDelegate.currentConfiguration.last.matchedLocation;

Finder _dans(Key cle, Finder cible) =>
    find.descendant(of: find.byKey(cle), matching: cible);

void main() {
  testWidgets('1440 : chaque entree de la barre 288 mene a sa route', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await _monter(
      tester,
      const Size(1440, 900),
      Routes.admin,
    );
    expect(
      tester.getSize(find.byKey(AdminShell.barreLateraleKey)).width,
      AdminShell.largeurBarreLaterale,
    );

    final List<AdminDomaine> domaines = domainesAdmin(voitDirection: false);
    for (int i = 0; i < domaines.length; i++) {
      final AdminDomaine domaine = domaines[i];
      final String avant = _chemin(routeur);
      final Finder entree = _dans(
        AdminShell.barreLateraleKey,
        find.text(domaine.libelle),
      );
      // Le panneau defile et ne construit que ce qui est proche de l'ecran.
      if (entree.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          entree,
          200,
          scrollable: _dans(
            AdminShell.barreLateraleKey,
            find.byType(Scrollable),
          ).first,
        );
      }
      await tester.tap(entree);
      await _stabiliser(tester);
      final String? cible = domaine.chemin;
      if (cible == null) {
        // Domaine sans fonction livree : inerte, la route ne bouge pas.
        expect(_chemin(routeur), avant, reason: domaine.name);
        continue;
      }
      expect(
        _chemin(routeur),
        startsWith(Uri.parse(cible).path),
        reason: domaine.name,
      );
      final NavigationDrawer tiroir = tester.widget<NavigationDrawer>(
        _dans(AdminShell.barreLateraleKey, find.byType(NavigationDrawer)),
      );
      expect(tiroir.selectedIndex, i, reason: domaine.name);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('768 : le rail 80 mene a Personnes puis a l Accueil', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await _monter(
      tester,
      const Size(768, 1024),
      Routes.admin,
    );
    expect(tester.getSize(find.byKey(AdminShell.railKey)).width, 80);
    // Icone seule dans le rail : aucun libelle peint, donc aucun libelle
    // coupe (revue AD-S) ; le libelle reste en infobulle et annonce.
    for (final AdminDomaine d in domainesAdmin(voitDirection: false)) {
      expect(_dans(AdminShell.railKey, find.text(d.libelle)), findsNothing);
      expect(
        _dans(AdminShell.railKey, find.byTooltip(d.libelle)),
        findsOneWidget,
      );
    }
    expect(
      find.bySemanticsLabel(RegExp(AdminDomaine.operations.libelle)),
      findsOneWidget,
    );

    // Directeur, 28/11/2026 : toucher un domaine ouvre sa page ; ses pages
    // s'ouvrent en menu a l'appui long.
    await tester.tap(
      _dans(AdminShell.railKey, find.byTooltip(AdminDomaine.equipe.libelle)),
    );
    await _stabiliser(tester);
    expect(_chemin(routeur), RoutesGestionEleves.equipe);
    await tester.longPress(
      _dans(AdminShell.railKey, find.byTooltip(AdminDomaine.equipe.libelle)),
    );
    await _stabiliser(tester);
    await tester.tap(find.text(t.admin.listeEnseignants.titre).last);
    await _stabiliser(tester);
    expect(_chemin(routeur), Routes.adminPersonnesEnseignants);

    await tester.tap(
      _dans(AdminShell.railKey, find.byTooltip(AdminDomaine.accueil.libelle)),
    );
    await _stabiliser(tester);
    expect(_chemin(routeur), Routes.admin);
    expect(tester.takeException(), isNull);
  });

  testWidgets('390 : Menu ouvre le tiroir, Personnes y mene', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await _monter(
      tester,
      const Size(390, 844),
      Routes.admin,
    );
    expect(find.byType(NavigationBar), findsNothing);

    await tester.tap(find.bySemanticsLabel(t.nav.admin.menu));
    await _stabiliser(tester);
    expect(find.byKey(AdminShell.tiroirKey), findsOneWidget);

    await tester.tap(
      _dans(AdminShell.tiroirKey, find.text(AdminDomaine.equipe.libelle)),
    );
    await _stabiliser(tester);
    expect(find.byKey(AdminShell.tiroirKey), findsNothing);
    // PERSONNES-UNE-PAGE (b) : « Personnes » ouvre la page unique.
    expect(_chemin(routeur), RoutesGestionEleves.equipe);
    expect(tester.takeException(), isNull);
  });

  testWidgets('1440 : la bascule de l en-tete change le theme', (
    WidgetTester tester,
  ) async {
    await _monter(tester, const Size(1440, 900), Routes.admin);

    await tester.tap(find.bySemanticsLabel(t.commun.theme.sombre));
    await _stabiliser(tester);
    expect(
      Theme.of(tester.element(find.byType(AdminShell))).brightness,
      Brightness.dark,
    );

    await tester.tap(find.bySemanticsLabel(t.commun.theme.clair));
    await _stabiliser(tester);
    expect(
      Theme.of(tester.element(find.byType(AdminShell))).brightness,
      Brightness.light,
    );
  });

  for (final Size taille in <Size>[
    const Size(1440, 900),
    const Size(390, 844),
  ]) {
    testWidgets('${taille.width.toInt()} : Mon compte, sous le repere '
        'Demonstration, mene a la deconnexion', (WidgetTester tester) async {
      final GoRouter routeur = await _monter(tester, taille, Routes.admin);
      expect(find.bySemanticsLabel('Mode Démonstration'), findsOneWidget);

      // NAV-REFONTE etape 4 : a partir de 600, le compte vit au pied de la
      // colonne ; son menu porte « Mon compte » et « Se deconnecter ». Au
      // telephone, « Mon compte » de la barre mene au Compte, comme avant.
      if (taille.width >= 600) {
        await tester.tap(find.byKey(NavShell.piedCompteKey));
        await _stabiliser(tester);
        expect(find.text(t.compte.deconnexion), findsOneWidget);
        await tester.tap(find.text(t.nav.compte).last);
      } else {
        await tester.tap(find.bySemanticsLabel(t.nav.compte));
      }
      await _stabiliser(tester);
      expect(_chemin(routeur), Routes.compte);
      final Finder sortie = find.text(t.compte.deconnexion);
      await tester.scrollUntilVisible(
        sortie,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(sortie, findsOneWidget);
    });
  }

  testWidgets('1440 : le pied de la barre 288 mene a Mon compte', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await _monter(
      tester,
      const Size(1440, 900),
      Routes.admin,
    );
    // NAV-REFONTE etape 4 : le pied de la barre ouvre le menu du compte.
    await tester.tap(
      _dans(AdminShell.barreLateraleKey, find.byKey(NavShell.piedCompteKey)),
    );
    await _stabiliser(tester);
    await tester.tap(find.text(t.nav.compte).last);
    await _stabiliser(tester);
    expect(_chemin(routeur), Routes.compte);
  });

  testWidgets('Dossiers : liste sans retour, la barre ramene a /admin', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await _monter(
      tester,
      const Size(1440, 900),
      Routes.admin,
    );
    expect(find.byType(DisqueRetour), findsNothing);

    await tester.tap(
      _dans(
        AdminShell.barreLateraleKey,
        find.text(AdminDomaine.equipe.libelle),
      ),
    );
    await _stabiliser(tester);
    // « Equipe » ouvre l'Equipe de la direction ; les dossiers a valider
    // s'ouvrent par leur adresse.
    expect(_chemin(routeur), RoutesGestionEleves.equipe);
    await choisirSection(tester, t.dossiers.titre);
    expect(_chemin(routeur), Routes.adminPersonnesDossiers);
    // L5 (LISTES-3) : la liste des dossiers est une liste de la coquille,
    // sans retour ; la barre laterale navigue.
    expect(find.byType(DisqueRetour), findsNothing);
    await tester.tap(
      _dans(
        AdminShell.barreLateraleKey,
        find.text(AdminDomaine.accueil.libelle),
      ),
    );
    await _stabiliser(tester);
    expect(_chemin(routeur), Routes.admin);
  });

  testWidgets('Personnes : la liste des dossiers et l onglet Comptes', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await _monter(
      tester,
      const Size(1440, 900),
      Routes.adminPersonnesDossiers,
    );
    // L5 des listes : plus de sous-titre (§5 quater.3), la liste est la page.
    expect(find.text(t.dossiers.file.actualiser), findsOneWidget);

    // PERSONNES-UNE-PAGE (e) : l'ancienne liste des Comptes s'ouvre depuis
    // le menu « Outils » de la page Personnes.
    await tester.tap(
      _dans(
        AdminShell.barreLateraleKey,
        find.text(AdminDomaine.equipe.libelle),
      ),
    );
    await _stabiliser(tester);
    await choisirSection(tester, t.admin.comptes.titre);
    await _stabiliser(tester);
    expect(_chemin(routeur), Routes.adminPersonnesComptes);
    final List<AdminDomaine> domaines = domainesAdmin(voitDirection: false);
    final NavigationDrawer tiroir = tester.widget<NavigationDrawer>(
      _dans(AdminShell.barreLateraleKey, find.byType(NavigationDrawer)),
    );
    // Les Comptes sont sous « Eleves et familles » dans la nouvelle barre.
    expect(
      tiroir.selectedIndex,
      domaines.indexOf(AdminDomaine.elevesFamilles),
    );
  });

  testWidgets('Accueil : la 2e ligne de dossier ouvre ce dossier-la', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await _monter(
      tester,
      const Size(1440, 900),
      Routes.admin,
    );
    // DASH-ADM-1, retabli dans VIVANT : les lignes sont celles de la case
    // « Dossiers à valider » (« Prenom · anciennete »), chacune vers son
    // dossier (D4 (a) ; contrat de navigation §2).
    final Finder lignes = find.descendant(
      of: find.byKey(BentoVivant.cleDossiers),
      matching: find.textContaining(' · '),
    );
    expect(lignes, findsAtLeastNWidgets(2));
    String prenomDe(int i) =>
        tester.widget<Text>(lignes.at(i)).data!.split(' · ').first.trim();
    final String premier = prenomDe(0);
    final String second = prenomDe(1);
    expect(second, isNot(premier));

    await tester.ensureVisible(lignes.at(1));
    await tester.tap(lignes.at(1));
    await _stabiliser(tester);

    expect(_chemin(routeur), Routes.adminPersonnesDossiers);
    // Le titre du dossier ouvert est le nom complet de la 2e ligne, pas
    // celui du premier de la file.
    Finder titreCommencantPar(String prenom) => find.byWidgetPredicate(
      (Widget w) => w is Text && (w.data?.startsWith('$prenom ') ?? false),
    );
    // L5 des listes : le dossier s'ouvre en page, titre « Dossier de/d'{nom} »
    // de la 2e ligne ; la liste (et le premier) n'est plus a cote.
    expect(
      find.byWidgetPredicate(
        (Widget w) =>
            w is Text &&
            (w.data?.startsWith(RegExp("Dossier d(e |')$second ")) ?? false),
      ),
      findsOneWidget,
    );
    expect(titreCommencantPar(premier), findsNothing);
    expect(
      find.byWidgetPredicate(
        (Widget w) => w is Text && (w.data?.startsWith('DEMO-D') ?? false),
      ),
      // AD-6 : l'identifiant immuable n'est plus affiche dans le detail.
      findsNothing,
    );
  });

  testWidgets('1440 : Recherche de l en-tete mene a la route trouvee', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await _monter(
      tester,
      const Size(1440, 900),
      Routes.admin,
    );
    await tester.tap(find.bySemanticsLabel(t.nav.admin.recherche));
    await _stabiliser(tester);
    await tester.enterText(
      find.byType(TextField),
      AdminDomaine.securite.libelle,
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _stabiliser(tester);

    expect(_chemin(routeur), startsWith(AdminDomaine.securite.chemin!));
    expect(find.byType(TextField), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
