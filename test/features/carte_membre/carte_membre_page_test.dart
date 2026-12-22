// La page de la carte de membre, telle que chacun s'en sert : creer, refaire,
// annuler, telecharger, partager ; un enfant regarde la sienne, sans rien
// changer. Le dessin est prouve par les captures ; ici, les gestes.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/documents/carte_membre.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/features/carte_membre/carte_membre_page.dart';

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../support/carte_membre.dart';
import '../../support/harnais.dart';

Future<void> _attendre(WidgetTester tester) async {
  // Peindre une carte est un vrai travail du moteur, hors du temps simule.
  for (int i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _monter(
  WidgetTester tester,
  FauxPortCarteMembre port, {
  FauxEnregistrement? enregistrement,
  FauxPartage? partage,
}) async {
  tester.view.physicalSize = const Size(390, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      CarteMembrePage(onRetour: () {}),
      surcharges: surchargesCarteMembre(
        port,
        enregistrement: enregistrement,
        partage: partage,
      ),
    ),
  );
  await _attendre(tester);
}

Future<void> _toucher(WidgetTester tester, Key cle) async {
  await tester.ensureVisible(find.byKey(cle));
  await tester.pump();
  await tester.tap(find.byKey(cle));
  await _attendre(tester);
}

void main() {
  // Le dessin mesure ses textes : avec la police de remplacement des tests, une
  // carte vraie deborderait.
  setUpAll(() async {
    await chargerPolicesDuDepot();
    declarerPolicesCoranPretes();
  });

  testWidgets('creer : le serveur recoit la langue et la photo, puis la carte '
      'se telecharge', (WidgetTester tester) async {
    final FauxPortCarteMembre port = FauxPortCarteMembre(
      dossierExemple(aUnePhoto: false),
    );
    final FauxEnregistrement fichiers = FauxEnregistrement();
    await _monter(tester, port, enregistrement: fichiers);
    expect(find.text(t.carteMembre.etat.pasCreee), findsOneWidget);
    expect(find.byKey(ClesCarteMembre.telecharger), findsNothing);

    await _toucher(tester, ClesCarteMembre.creer);
    expect(port.creations.single.espace, EspaceCarte.eleve);
    expect(port.creations.single.langue, LangueCarte.fr);
    expect(port.creations.single.photo, isFalse);
    expect(port.creations.single.refaire, isFalse);
    expect(find.byKey(ClesCarteMembre.verso), findsOneWidget);

    await _toucher(tester, ClesCarteMembre.telecharger);
    expect(fichiers.fichiers.single.type, 'application/pdf');
    expect(
      String.fromCharCodes(fichiers.fichiers.single.octets.take(5)),
      '%PDF-',
    );
  });

  testWidgets('un refus du serveur se lit ; la carte reste a creer', (
    WidgetTester tester,
  ) async {
    final FauxPortCarteMembre port = FauxPortCarteMembre(
      dossierExemple(aUnePhoto: false),
    )..refus = RefusCarte.panne;
    await _monter(tester, port);
    await _toucher(tester, ClesCarteMembre.creer);
    expect(port.creations, isEmpty);
    expect(find.byKey(ClesCarteMembre.creer), findsOneWidget);
    expect(find.byKey(ClesCarteMembre.verso), findsNothing);
  });

  testWidgets('refaire demande une confirmation, puis remplace la carte', (
    WidgetTester tester,
  ) async {
    final FauxPortCarteMembre port = FauxPortCarteMembre(
      dossierExemple(creee: true, aUnePhoto: false),
    );
    await _monter(tester, port);
    await _toucher(tester, ClesCarteMembre.refaire);
    expect(port.creations, isEmpty);
    await _toucher(tester, ClesCarteMembre.refaireConfirmer);
    expect(port.creations.single.refaire, isTrue);
  });

  testWidgets(
    'un enfant voit la sienne : ni refaire, ni partager, ni annuler',
    (WidgetTester tester) async {
      await _monter(
        tester,
        FauxPortCarteMembre(
          dossierExemple(
            droit: DroitCarte.lecture,
            creee: true,
            mineur: true,
            aUnePhoto: false,
          ),
        ),
      );
      expect(find.byKey(ClesCarteMembre.telecharger), findsOneWidget);
      for (final Key cle in <Key>[
        ClesCarteMembre.refaire,
        ClesCarteMembre.partager,
        ClesCarteMembre.enregistrer,
        ClesCarteMembre.annuler,
        ClesCarteMembre.creer,
      ]) {
        expect(find.byKey(cle), findsNothing, reason: '$cle');
      }
    },
  );

  testWidgets('partager : une image, sans lien qui menerait a la personne', (
    WidgetTester tester,
  ) async {
    final FauxPartage partage = FauxPartage();
    await _monter(
      tester,
      FauxPortCarteMembre(dossierExemple(creee: true, aUnePhoto: false)),
      partage: partage,
    );
    await _toucher(tester, ClesCarteMembre.partager);
    expect(partage.partages, hasLength(1));
    expect(partage.partages.single.png.take(4), <int>[137, 80, 78, 71]);
    expect('${partage.partages.single.lien}', isNot(contains(codeExemple)));
  });

  for (final DroitCarte droit in <DroitCarte>[
    DroitCarte.soi,
    DroitCarte.tuteur,
    DroitCarte.direction,
  ]) {
    testWidgets('annuler une carte : la direction seulement (${droit.name})', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        FauxPortCarteMembre(
          dossierExemple(droit: droit, creee: true, aUnePhoto: false),
        ),
      );
      expect(
        find.byKey(ClesCarteMembre.annuler),
        droit == DroitCarte.direction ? findsOneWidget : findsNothing,
      );
    });
  }
}
