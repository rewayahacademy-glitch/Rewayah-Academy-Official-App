// « Voir nos prix » se trouve en un geste, sur telephone comme sur ordinateur :
// dans le Foyer et dans le Compte (directeur, 23/12/2026 : « Cette page, elle
// doit etre accessible aux familles »). La version des magasins n'en montre
// aucun (`docs/current/MAGASINS/00-LIRE-D-ABORD.md`).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/magasin/version_magasin.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/features/compte/compte_page.dart';
import 'package:rewayah_academy/features/compte/lignes_compte.dart';
import 'package:rewayah_academy/features/foyer/foyer_page.dart';
import 'package:rewayah_academy/features/foyer/nos_prix_page.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../router/support_routeur.dart';
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';
import '../accueil_adulte/support_accueil_adulte_route.dart';
import '../compte/support_compte.dart';

final Override _finances = portPaiementsFoyerProvider.overrideWithValue(
  const PaiementsFoyerFinanceDemo(JeuFoyerFinance.tousFinances),
);

void main() {
  tearDown(VersionMagasin.poserPourEssai);

  testWidgets('telephone, Foyer : le lien ouvre la page, la fleche revient', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await monterCompte(
      tester,
      depart: Routes.tuteurFoyer,
    );
    final Finder lien = find.byKey(FoyerPage.nosPrixKey);
    expect(lien, findsOneWidget);
    await tester.ensureVisible(lien);
    await tester.tap(lien);
    await stabiliser(tester);
    expect(lieu(routeur), Routes.tuteurFoyerPrix);
    expect(find.byType(NosPrixPage), findsOneWidget);
    await tester.tap(find.byType(DisqueRetour));
    await stabiliser(tester);
    expect(lieu(routeur), Routes.tuteurFoyer);
    expect(tester.takeException(), isNull);
  });

  for (final Size taille in <Size>[
    const Size(390, 844),
    const Size(1440, 900),
  ]) {
    testWidgets('${taille.width.toInt()}, Compte : la ligne ouvre la page, la '
        'fleche revient au Compte', (WidgetTester tester) async {
      final GoRouter routeur = await monterCompte(tester, taille: taille);
      final Finder ligne = find.byKey(cleLigneNosPrix);
      expect(ligne, findsOneWidget);
      await tester.ensureVisible(ligne);
      await tester.tap(ligne);
      await stabiliser(tester);
      expect(lieu(routeur), Routes.tuteurFoyerPrix);
      await tester.tap(find.byType(DisqueRetour));
      await stabiliser(tester);
      expect(lieu(routeur), Routes.tuteurCompte);
    });
  }

  testWidgets('eleve adulte : la meme ligne dans son Compte', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await monterAccueilAdulteReel(
      tester,
      surcharges: surchargesAccueilAdulte(),
      depart: Routes.compte,
      role: AppRole.student,
    );
    expect(find.byType(ComptePage), findsOneWidget);
    final Finder ligne = find.byKey(cleLigneNosPrix);
    await tester.ensureVisible(ligne);
    await tester.tap(ligne);
    await stabiliser(tester);
    expect(lieu(routeur), Routes.eleveFinancesPrix);
    expect(find.byType(NosPrixPage), findsOneWidget);
    await tester.tap(find.byType(DisqueRetour));
    await stabiliser(tester);
    expect(lieu(routeur), Routes.compte);
  });

  testWidgets('titulaire qui suit lui-meme les cours : la ligne est dans son '
      'Compte', (WidgetTester tester) async {
    final GoRouter routeur = await monterAccueilAdulteReel(
      tester,
      surcharges: surchargesAccueilAdulte(),
      depart: Routes.compte,
    );
    expect(lieu(routeur), Routes.tuteurCompte);
    final Finder ligne = find.byKey(cleLigneNosPrix);
    await tester.ensureVisible(ligne);
    await tester.tap(ligne);
    await stabiliser(tester);
    expect(find.byType(NosPrixPage), findsOneWidget);
    await tester.tap(find.byType(DisqueRetour));
    await stabiliser(tester);
    expect(lieu(routeur), Routes.tuteurCompte);
  });

  for (final InterfaceMode interface in <InterfaceMode>[
    InterfaceMode.standard,
    InterfaceMode.enfant,
  ]) {
    testWidgets('enfant (${interface.name}) : aucune ligne dans son Compte, '
        'les adresses directes le ramenent a son accueil', (
      WidgetTester tester,
    ) async {
      Future<GoRouter> ouvrir(String? depart) => monterRouteur(
        tester,
        depart,
        source: FausseSourceSession(
          sessionActive(AppRole.student, mode: interface),
        ),
        taille: const Size(390, 2400),
        interface: interface,
      );
      final GoRouter routeur = await ouvrir(null);
      await stabiliser(tester);
      final String accueil = lieu(routeur);
      expect(accueil, startsWith(Routes.eleve));

      routeur.go(Routes.compte);
      await stabiliser(tester);
      expect(lieu(routeur), Routes.compte);
      expect(find.byKey(cleLigneNosPrix), findsNothing);
      expect(find.text(t.argent.transparence.lien), findsNothing);

      for (final String adresse in <String>[
        Routes.eleveFinancesPrix,
        Routes.tuteurFoyerPrix,
      ]) {
        routeur.go(adresse);
        await stabiliser(tester);
        expect(find.byType(NosPrixPage), findsNothing, reason: adresse);
        expect(lieu(routeur), accueil, reason: adresse);
      }
    });
  }

  testWidgets('ordinateur, Foyer : le lien est sous « Vue financiere » quand '
      'les finances sont lisibles', (WidgetTester tester) async {
    await monterCompte(
      tester,
      depart: Routes.tuteurFoyer,
      taille: const Size(1280, 900),
      surcharges: <Override>[_finances],
    );
    expect(find.text(t.argent.transparence.lien), findsOneWidget);
  });

  testWidgets('version des magasins : aucun lien vers les prix', (
    WidgetTester tester,
  ) async {
    VersionMagasin.poserPourEssai(active: true);
    final GoRouter routeur = await monterCompte(
      tester,
      depart: Routes.tuteurFoyer,
    );
    expect(find.byType(FoyerPage), findsOneWidget);
    expect(find.byKey(FoyerPage.nosPrixKey), findsNothing);
    routeur.go(Routes.tuteurCompte);
    await stabiliser(tester);
    expect(find.byKey(cleLigneNosPrix), findsNothing);
  });

  group('captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final (String nom, String depart) in <(String, String)>[
      ('foyer', Routes.tuteurFoyer),
      ('compte', Routes.tuteurCompte),
    ]) {
      for (final Size taille in <Size>[
        const Size(390, 1300),
        const Size(1280, 1100),
      ]) {
        final String cas = 'lien-$nom-${taille.width.toInt()}';
        testWidgets(cas, (WidgetTester tester) async {
          masquerRubanDebug();
          await monterCompte(
            tester,
            depart: depart,
            taille: taille,
            surcharges: <Override>[_finances],
          );
          await capturerVue(tester, cas);
        });
      }
    }
  });
}
