// Les documents sans image, a cote des livres : dans la Bibliotheque (grille et
// liste) et sur une planche des cinq sortes, dans les trois langues. Saute sans
// CAPTURE_DIR :
//   CAPTURE_DIR=<dossier> flutter test --no-pub \
//     test/capture/couvertures_documents_capture_test.dart

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/apprendre/corps_documents.dart';
import 'package:rewayah_academy/core/apprendre/document_planche.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couverture_ressource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/widgets/couverture_support.dart';
import 'package:rewayah_academy/core/widgets/image_livre.dart';

import '../features/apprendre/support_apprendre.dart';
import 'outil_capture.dart';

/// Des titres inventes pour ces images : aucun document ne les porte.
const List<(TypeRessource, String)> _documents = <(TypeRessource, String)>[
  (TypeRessource.pdf, 'Lettres'),
  (TypeRessource.pdf, "Le carnet de l'élève"),
  (TypeRessource.image, 'La carte des points de sortie des lettres'),
  (TypeRessource.audio, 'أحكام التجويد للمبتدئين'),
  (TypeRessource.video, 'Bien tenir son stylo'),
  (TypeRessource.lienExterne, 'Les horaires de prière'),
  (
    TypeRessource.pdf,
    "L'essentiel des règles de la récitation, expliqué pas à pas aux enfants "
        'et à leurs parents',
  ),
];

const List<(TypeRessource, String)> _planche = <(TypeRessource, String)>[
  (TypeRessource.pdf, 'Lettres'),
  (TypeRessource.image, 'La carte des points de sortie des lettres'),
  (TypeRessource.audio, 'Le tajwid à écouter'),
  (TypeRessource.video, 'How to hold the pen'),
  (TypeRessource.lienExterne, 'Prayer times around the world'),
  (TypeRessource.pdf, 'الحروف'),
  (TypeRessource.image, 'خريطة مخارج الحروف'),
  (TypeRessource.audio, 'أحكام التجويد للمبتدئين'),
  (TypeRessource.video, 'كيف أمسك القلم'),
  (
    TypeRessource.lienExterne,
    'كتاب القراءة الأوّل: الحروف والحركات والكلمات القصيرة مع تمارين يومية للأطفال '
        'والكبار',
  ),
  (TypeRessource.pdf, 'Compte_rendu_reunion_parents.pdf'),
  (TypeRessource.image, 'IMG_20261224_183045_HDR_version_finale_corrigee.jpeg'),
  (TypeRessource.audio, 'a8f5f167f44f4964e6c998dee827110c5e1f7a90'),
  (TypeRessource.video, 'Bien tenir\n\nson stylo\n'),
  (TypeRessource.lienExterne, 'Anticonstitutionnellement'),
];

/// Le disque se lit hors du temps simule : on alterne les deux.
Future<void> _attendreImages(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
}

List<DocumentPlanche> _bibliotheque() => <DocumentPlanche>[
  coranDemo(),
  documentDe('c1a55e00-0000-4000-8000-000000000002', 'Apprendre à lire'),
  documentDe('c1a55e00-0000-4000-8000-000000000004', 'La prière'),
  for (final (int i, (TypeRessource type, String titre)) in _documents.indexed)
    DocumentPlanche(
      id: 'document-$i',
      titre: titre,
      type: switch (SorteDocument.de(type)) {
        SorteDocument.document ||
        SorteDocument.image => TypeDocumentPlanche.document,
        SorteDocument.audio => TypeDocumentPlanche.audio,
        SorteDocument.video => TypeDocumentPlanche.video,
        SorteDocument.lien => TypeDocumentPlanche.lienExterne,
      },
      rayon: RayonPlanche.documentsDesCours,
      ouverture: const OuvrirDansLApplication(Routes.eleveCoran),
      couverture: CouvertureRessource(type: type),
    ),
];

void main() {
  group('Capture : documents sans image', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(() {
      masquerRubanDebug();
      ImageDuSite.imageDesTests = (String chemin) =>
          FileImage(File('web/livres/$chemin'));
    });
    tearDown(() {
      ImageDuSite.imageDesTests = null;
      LocaleSettings.setLocaleSync(AppLocale.fr);
    });

    for (final (String nom, Size taille, ThemeMode theme)
        in const <(String, Size, ThemeMode)>[
          ('telephone', Size(390, 1500), ThemeMode.light),
          ('tablette', Size(768, 1300), ThemeMode.light),
          ('ordinateur', Size(1280, 1100), ThemeMode.dark),
        ]) {
      testWidgets('bibliotheque, $nom', (WidgetTester tester) async {
        await monterApprendre(
          tester,
          taille: taille,
          theme: theme,
          documents: _bibliotheque(),
        );
        await _attendreImages(tester);
        await capturerVue(tester, 'documents-$nom');
        if (nom != 'telephone') return;
        await tester.tap(find.byKey(ClesDocuments.liste).first);
        await _attendreImages(tester);
        await capturerVue(tester, 'documents-$nom-liste');
      });
    }

    for (final double largeur in const <double>[112, 171, 240]) {
      testWidgets('planche, ${largeur.toInt()}', (WidgetTester tester) async {
        fixerVueCapture(
          tester,
          Size(largeur * 5 + 16 * 6, largeur * 4 + 16 * 4),
          2,
        );
        await tester.pumpWidget(
          hoteCapture(
            Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: <Widget>[
                    for (final (TypeRessource type, String titre) in _planche)
                      SizedBox(
                        width: largeur,
                        child: CouvertureSupport(
                          titre: titre,
                          couverture: CouvertureRessource(type: type),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        await _attendreImages(tester);
        await capturer(tester, 'planche-${largeur.toInt()}');
      });
    }
  });
}
