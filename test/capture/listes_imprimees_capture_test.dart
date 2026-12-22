// Captures des listes imprimees : le tableau debout et couche, la fiche d'une
// personne, et la feuille de choix. Noms d'exemple, portrait dessine. Sautees
// sans CAPTURE_DIR.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/documents/liste_imprimee.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/features/listes_imprimees/dessin_liste.dart';
import 'package:rewayah_academy/features/listes_imprimees/feuille_liste.dart';

import '../support/carte_membre.dart' show portraitDessine;
import '../support/listes_imprimees.dart';
import 'carte_membre_capture_test.dart' show exporter;
import 'outil_capture.dart';

void main() {
  group('Capture : listes imprimees', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      declarerPolicesCoranPretes();
    });

    testWidgets('pages', (WidgetTester tester) async {
      final ui.Image photo = (await tester.runAsync(portraitDessine))!;
      final Map<String, ui.Image> images = <String, ui.Image>{
        for (int i = 0; i < 40; i += 2) 'p$i': photo,
      };
      for (final (String nom, DessinListe d) in <(String, DessinListe)>[
        ('tableau-debout', dessinExemple(donnees: 3, personnes: 24)),
        (
          'tableau-couche-photos',
          dessinExemple(
            donnees: 6,
            personnes: 24,
            photos: true,
            images: images,
          ),
        ),
        ('tableau-suite', dessinExemple(donnees: 3, personnes: 40)),
        (
          'tableau-arabe',
          dessinExemple(donnees: 3, personnes: 12, arabe: true),
        ),
        (
          'fiche-sans-photo',
          dessinExemple(donnees: 6, personnes: 1, fiches: true, photos: true),
        ),
        (
          'fiche',
          dessinExemple(
            donnees: 6,
            personnes: 1,
            fiches: true,
            photos: true,
            images: images,
          ),
        ),
      ]) {
        await exporter(
          tester,
          nom,
          d.page(nom.endsWith('suite') ? 1 : 0),
          d.format,
          ppp: 100,
        );
      }
    });

    for (final (String nom, double largeur) in <(String, double)>[
      ('telephone', 390),
      ('ordinateur', 1280),
    ]) {
      testWidgets('feuille $nom', (WidgetTester tester) async {
        fixerVueCapture(tester, Size(largeur, 1300), 1);
        await tester.pumpWidget(
          hoteCapture(
            Builder(
              builder: (BuildContext c) {
                WidgetsBinding.instance.addPostFrameCallback(
                  (Duration _) =>
                      ouvrirFeuilleListe(c, sourceExemple(total: 38)),
                );
                return const SizedBox.expand();
              },
            ),
            surcharges: <Override>[
              portListeImprimeeProvider.overrideWithValue(FauxPortListe()),
            ],
          ),
        );
        await stabiliser(tester);
        await capturer(tester, 'feuille-$nom');
        await tester.tap(find.byKey(ClesListeImprimee.contenu));
        await stabiliser(tester);
        await tester.tap(find.byKey(ClesListeImprimee.photos));
        await stabiliser(tester);
        await capturer(tester, 'feuille-contenu-$nom');
      });
    }
  });
}
