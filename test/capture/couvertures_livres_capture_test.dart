// Les couvertures dessinees dans les vrais ecrans : la Bibliotheque de
// l'enseignant, celle de l'eleve, l'etagere de la salle. `CAPTURE_AVANT=1`
// rend les memes ecrans sans les images. Saute sans CAPTURE_DIR.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/apprendre/document_planche.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/content_position.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couverture_ressource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couvertures_livres.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/vue_catalogue.dart';
import 'package:rewayah_academy/core/widgets/image_livre.dart';
import 'package:rewayah_academy/features/salle_enseignant/etagere_supports.dart';
import 'package:rewayah_academy/features/tc_catalogue/surface_bibliotheque.dart';

import '../features/apprendre/support_apprendre.dart';
import '../teaching_core/b/faux/faux_ports_b.dart';
import 'outil_capture.dart';

const List<(CouvertureLivre, String)> _livres = <(CouvertureLivre, String)>[
  (CouvertureLivre.amma, "Juz 'Amma en grands mots"),
  (CouvertureLivre.apprendre, 'Apprendre à lire'),
  (CouvertureLivre.ablutions, 'Les ablutions'),
  (CouvertureLivre.priere, 'La prière'),
  (CouvertureLivre.invocations, 'Les invocations quotidiennes'),
];

String _id(CouvertureLivre c) =>
    'c1a55e00-0000-4000-8000-${'${c.numero}'.padLeft(12, '0')}';

/// Le disque se lit hors du temps simule : on alterne les deux.
Future<void> _attendreImages(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  final bool avant = Platform.environment['CAPTURE_AVANT'] == '1';
  final String suffixe = avant ? 'avant' : 'apres';

  group('Capture : couvertures dans les ecrans', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(() {
      masquerRubanDebug();
      if (!avant) {
        ImageLivre.imageDesTests = (CouvertureLivre c) =>
            FileImage(File('web/livres/couvertures/${c.fichier}'));
      }
    });
    tearDown(() {
      ImageLivre.imageDesTests = null;
      LocaleSettings.setLocaleSync(AppLocale.fr);
    });

    for (final Size taille in const <Size>[Size(390, 844), Size(1280, 800)]) {
      final int l = taille.width.toInt();
      testWidgets('enseignant $l', (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 2);
        await tester.pumpWidget(
          hoteCapture(
            Scaffold(
              body: SurfaceBibliotheque(
                contexte: ContexteDecouverte.horsClasse,
                onChoisir: (LibraryResource _, ContentPosition? _) {},
              ),
            ),
            themeMode: ThemeMode.dark,
            surcharges: surchargesCatalogue(
              ressources: <LibraryResource>[
                ressource(
                  id: 'coran',
                  titre: 'Coran',
                  type: TypeRessource.quran,
                ),
                for (final (CouvertureLivre c, String nom) in _livres)
                  ressource(id: _id(c), titre: nom),
              ],
            ),
          ),
        );
        await _attendreImages(tester);
        await capturer(tester, 'couv-enseignant-$l-$suffixe');
      });

      testWidgets('eleve $l', (WidgetTester tester) async {
        await monterApprendre(
          tester,
          taille: taille,
          theme: ThemeMode.dark,
          documents: <DocumentPlanche>[
            coranDemo(),
            for (final (CouvertureLivre c, String nom) in _livres)
              documentDe(_id(c), nom),
          ],
        );
        await _attendreImages(tester);
        await capturerVue(tester, 'couv-eleve-$l-$suffixe');
      });
    }

    testWidgets('etagere de la salle', (WidgetTester tester) async {
      fixerVueCapture(tester, const Size(392, 900), 2);
      await tester.pumpWidget(
        hoteCapture(
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: EtagereSupports(
                onFermer: () {},
                supports: <SupportBibliotheque>[
                  SupportBibliotheque(
                    id: 'coran',
                    titre: 'Coran',
                    detail: t.salle.etagere.jamaisOuvert,
                    couverture: CouvertureRessource.coran('Coran'),
                    onOuvrir: () {},
                  ),
                  for (final (CouvertureLivre c, String nom) in _livres)
                    SupportBibliotheque(
                      id: _id(c),
                      titre: nom,
                      detail: t.salle.etagere.jamaisOuvert,
                      couverture: CouvertureRessource.pour(
                        ressource(id: _id(c), titre: nom),
                      ),
                      onOuvrir: () {},
                    ),
                ],
              ),
            ),
          ),
          themeMode: ThemeMode.dark,
        ),
      );
      await _attendreImages(tester);
      await capturer(tester, 'couv-salle-$suffixe');
    });
  });
}
