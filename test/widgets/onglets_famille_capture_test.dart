// ONGLETS-FAMILLE phase 1 : image avant le code. Barre du tuteur actuelle
// contre la barre proposee (Accueil, Messages, Suivi, Compte). Temporaire.
// Saute sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';

import '../capture/outil_capture.dart';
import '../support/harnais.dart';

List<Destination> _proposees() => <Destination>[
  Destination(
    libelle: t.nav.tuteur.accueil,
    icone: AppIcons.accueil,
    chemin: Routes.tuteurAccueil,
  ),
  Destination(
    libelle: t.com.socle.lexique.messages,
    icone: AppIcons.discussion,
    chemin: Routes.tuteurMessages,
  ),
  Destination(
    libelle: t.nav.tuteur.suivi,
    icone: AppIcons.historique,
    chemin: Routes.tuteurSuivi,
  ),
  Destination(
    libelle: t.nav.tuteur.compte,
    icone: AppIcons.profil,
    chemin: Routes.tuteurCompte,
    enPied: true,
    compte: true,
  ),
];

void main() {
  setUpAll(chargerPolicesDuDepot);

  Future<void> rendre(
    WidgetTester tester,
    String nom,
    Size taille,
    List<Destination> destinations,
    int actif,
  ) async {
    fixerVueCapture(
      tester,
      taille,
      3,
      zoneSure: taille.width < 600
          ? const EdgeInsets.only(top: 47, bottom: 34)
          : EdgeInsets.zero,
    );
    await tester.pumpWidget(
      hoteCapture(
        NavShell(
          destinations: destinations,
          indexActif: actif,
          onAller: (_) {},
          child: const Scaffold(body: SizedBox.expand()),
        ),
        surcharges: <Override>[sansPersonneConnectee()],
      ),
    );
    await stabiliser(tester);
    await capturer(tester, nom);
  }

  group('capture', skip: sautSansCapture, () {
    final List<Destination> avant = destinationsPour(
      role: AppRole.guardian,
      mode: InterfaceMode.standard,
    );
    testWidgets('avant 390', (WidgetTester t0) async {
      await rendre(t0, 'avant-390', const Size(390, 844), avant, 0);
    });
    testWidgets('apres 390', (WidgetTester t0) async {
      await rendre(t0, 'apres-390', const Size(390, 844), _proposees(), 0);
    });
    testWidgets('apres 390 dans le Foyer', (WidgetTester t0) async {
      await rendre(t0, 'apres-foyer-390', const Size(390, 844), _proposees(), 3);
    });
    testWidgets('avant 1280', (WidgetTester t0) async {
      await rendre(t0, 'avant-1280', const Size(1280, 800), avant, 0);
    });
    testWidgets('apres 1280', (WidgetTester t0) async {
      await rendre(t0, 'apres-1280', const Size(1280, 800), _proposees(), 1);
    });
  });
}
