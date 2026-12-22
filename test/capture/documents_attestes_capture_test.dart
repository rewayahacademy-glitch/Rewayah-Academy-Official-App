// Captures du certificat d'inscription et de l'exemplaire signe, tels que
// l'application les exporte, puis la section « Autres documents ». Noms
// d'exemple. Sautees sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/documents/carte_membre.dart';
import 'package:rewayah_academy/core/documents/documents_attestes.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/features/documents_attestes/dessin_attestes.dart';
import 'package:rewayah_academy/features/documents_attestes/section_attestes.dart';

import '../support/documents_attestes.dart';
import 'carte_membre_capture_test.dart' show chargerMots, exporter, textesDe;
import 'outil_capture.dart';

/// Un texte aussi long que les engagements publies (2 000 signes).
final String _texteLong = List<String>.generate(
  6,
  (int i) =>
      'Point ${i + 1}.\nCeci est un texte d\'exemple, aussi long que '
      'celui que les enseignants signent. ${'Une phrase de plus pour la '
              'longueur. ' * 6}',
).join('\n\n');

void main() {
  group('Capture : documents attestes', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      declarerPolicesCoranPretes();
      await chargerMots();
    });

    testWidgets('pages', (WidgetTester tester) async {
      for (final (String nom, Map<String, Object?> json)
          in <(String, Map<String, Object?>)>[
            ('certificat-fr', certificatJson()),
            ('certificat-ar', certificatJson(langue: 'ar')),
            ('engagement-fr', engagementJson(texte: _texteLong)),
            ('engagement-accord', engagementJson(signataire: null)),
            (
              'engagement-long-fr',
              engagementJson(
                texte: '$_texteLong\n\n$_texteLong\n\n$_texteLong',
              ),
            ),
            ('recu-fr', recuJson()),
            ('recu-ar', recuJson(langue: 'ar')),
            ('recu-douze-enfants-fr', recuJson(eleves: 12)),
          ]) {
        final DocumentAtteste d = DocumentAtteste.depuis(json)!;
        final PapierAtteste papier = PapierAtteste(d, textesDe(d.langue));
        for (int i = 0; i < papier.pages; i++) {
          await exporter(
            tester,
            papier.pages == 1 ? nom : '$nom-${i + 1}',
            papier.page(i),
            PapierAtteste.format,
            ppp: 100,
          );
        }
      }
    });

    testWidgets('section', (WidgetTester tester) async {
      fixerVueCapture(tester, const Size(390, 640), 1);
      await tester.pumpWidget(
        hoteCapture(
          Padding(
            padding: const EdgeInsets.all(16),
            child: SectionDocumentsAttestes(
              personneId: 'p',
              demandee: 'p',
              fiche: () {},
            ),
          ),
          surcharges: <Override>[
            portDocumentsAttestesProvider.overrideWithValue(
              FauxPortAttestes(
                DocumentsPersonne(
                  certificat: true,
                  classe: 'Al-Fajr',
                  engagements: <EngagementSigne>[
                    EngagementSigne(
                      sorte: 'guardian_terms',
                      version: '2026-09-obs',
                      signeLe: DateTime.utc(2026, 11, 3),
                      langues: const <LangueCarte>[],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
      await stabiliser(tester);
      await capturer(tester, 'section-telephone');
    });
  });
}
