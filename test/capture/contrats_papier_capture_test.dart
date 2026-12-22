// Captures des contrats et des papiers pour les demarches, tels que
// l'application les exporte : le vrai texte du modele, des noms et des nombres
// d'exemple. Sautees sans CAPTURE_DIR.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/documents/documents_attestes.dart';
import 'package:rewayah_academy/core/livres/polices_livres.dart';
import 'package:rewayah_academy/features/documents_attestes/dessin_attestes.dart';

import '../support/documents_attestes.dart';
import 'carte_membre_capture_test.dart' show chargerMots, exporter, textesDe;
import 'outil_capture.dart';

/// Le modele du depot, chaque jeton remplace par une valeur d'exemple.
String _modele(String nom, String langue) =>
    File('docs/current/CONTRATS-1222/modeles/$nom.$langue.txt')
        .readAsStringSync()
        .replaceAllMapped(
          RegExp(r'\{([a-z_0-9]+)\}'),
          (Match m) => switch (m[1]) {
            'nom' => 'Idris Modèle',
            'matricule' => 'RA-26-1203',
            'signataire' => 'Yunus Exemple',
            _ => '30',
          },
        );

void main() {
  group('Capture : contrats', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      declarerPolicesCoranPretes();
      await chargerMots();
    });

    testWidgets('pages', (WidgetTester tester) async {
      for (final (String nom, Map<String, Object?> json, bool tout)
          in <(String, Map<String, Object?>, bool)>[
            (
              'contrat-enseignant-fr',
              contratJson(
                texte: _modele('contrat-enseignant', 'fr'),
                parties: <String, Object?>{
                  'pays': 'EG',
                  'naissance': '1994-03-12',
                  'nationalite': 'SN',
                  'adresse': '14 rue des Exemples, appartement 3, Le Caire',
                  'piece_fin': '4K72',
                },
              ),
              true,
            ),
            (
              'contrat-enseignant-ar',
              contratJson(
                langue: 'ar',
                texte: _modele('contrat-enseignant', 'ar'),
              ),
              false,
            ),
            (
              'contrat-famille-en',
              contratJson(
                langue: 'en',
                famille: true,
                texte: _modele('contrat-famille', 'en'),
              ),
              false,
            ),
            (
              'annexe-remuneration-fr',
              contratJson(
                piece: 'remuneration',
                texte: _modele('remuneration', 'fr'),
              ),
              true,
            ),
            ('collaboration-fr', collaborationJson(), true),
            ('collaboration-ar', collaborationJson(langue: 'ar'), true),
            ('activite-en', activiteJson(langue: 'en'), true),
            ('activite-24-mois-fr', activiteJson(mois: 24), true),
            ('versements-ar', versementsJson(langue: 'ar'), true),
            ('versements-30-fr', versementsJson(n: 30), true),
          ]) {
        final DocumentAtteste d = DocumentAtteste.depuis(json)!;
        final PapierAtteste papier = PapierAtteste(d, textesDe(d.langue));
        for (int i = 0; i < papier.pages; i++) {
          if (!tout && i > 0 && i < papier.pages - 1) continue;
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
  });
}
