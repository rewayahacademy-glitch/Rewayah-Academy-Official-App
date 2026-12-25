// « Avant la classe », enseignant sur ordinateur (25/12/2026) : la carte de
// l'heure porte « Avant de rentrer », puis « Rejoindre la salle ». Mesuree trop
// courte, elle laissait sortir le bouton : il se voyait mais ne repondait plus
// au clic. On clique donc vraiment, au milieu et aux bords du bouton.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/features/journee/avant_de_rentrer.dart';
import 'package:rewayah_academy/features/salle/avant_salle.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, dossierCapture, masquerRubanDebug;
import '../../support/faux_essai.dart';
import '../../support/harnais.dart';

const Key _rejoindre = ValueKey<String>('avant-salle-rejoindre');

Future<void> _monter(
  WidgetTester tester, {
  required double largeur,
  required String? prevu,
  required Duration ouvreDans,
  VoidCallback? onRejoindre,
}) async {
  tester.view.physicalSize = Size(largeur, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    hote(
      Scaffold(
        body: AvantSalle(
          ouvertureUtc: DateTime.now().toUtc().add(ouvreDans),
          testerMateriel: true,
          suitLeCours: false,
          onRejoindre: (_) => onRejoindre?.call(),
          onRetour: () {},
          onReglages: (_) {},
          nomClasse: 'Al-Fajr',
          preparation: AvantDeRentrer(effectif: '4 élèves', prevu: prevu),
        ),
      ),
      surcharges: <Override>[
        essaiMaterielProvider.overrideWithValue(FauxEssaiMateriel()),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
      ],
    ),
  );
  for (int i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(masquerRubanDebug);
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  const String longue =
      'On reprend page 602, sourate Al-Maun, versets 1 à 7, puis les lettres '
      'épaisses et les lettres fines';

  for (final double largeur in <double>[390, 700, 1024, 1280, 1440]) {
    testWidgets('« Rejoindre » repond partout, ${largeur.toInt()} px', (
      WidgetTester tester,
    ) async {
      for (final String? prevu in <String?>[
        null,
        'On reprend page 602',
        longue,
      ]) {
        for (final double part in <double>[0.1, 0.5, 0.9]) {
          int entrees = 0;
          await _monter(
            tester,
            largeur: largeur,
            prevu: prevu,
            ouvreDans: const Duration(minutes: -1),
            onRejoindre: () => entrees++,
          );
          expect(tester.takeException(), isNull);
          final Finder bouton = find.byKey(_rejoindre);
          await tester.ensureVisible(bouton);
          await tester.pump();
          final Rect zone = tester.getRect(bouton);
          final Rect carte = tester.getRect(
            find.ancestor(of: bouton, matching: find.byType(AppCard)).first,
          );
          expect(zone.bottom, lessThanOrEqualTo(carte.bottom));
          await tester.tapAt(
            Offset(zone.center.dx, zone.top + zone.height * part),
          );
          await tester.pump();
          expect(entrees, 1, reason: '$prevu, a $part de la hauteur');
        }
      }
    });
  }

  testWidgets('avant l ouverture aussi, rien ne deborde', (
    WidgetTester tester,
  ) async {
    for (final double largeur in <double>[1024, 1280, 1440]) {
      await _monter(
        tester,
        largeur: largeur,
        prevu: longue,
        ouvreDans: const Duration(minutes: 10),
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(_rejoindre), findsNothing);
    }
  });

  group('captures', skip: dossierCapture == null, () {
    for (final (AppLocale langue, double largeur) in <(AppLocale, double)>[
      (AppLocale.fr, 1280),
      (AppLocale.fr, 1440),
      (AppLocale.ar, 1280),
    ]) {
      testWidgets('${langue.name} $largeur', (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        await _monter(
          tester,
          largeur: largeur,
          prevu: t.cahierC1.onReprendPage(page: 602),
          ouvreDans: const Duration(minutes: -1),
        );
        await capturerVue(
          tester,
          'avant-la-classe-enseignant-${largeur.toInt()}-${langue.name}',
        );
      });
    }
  });
}
