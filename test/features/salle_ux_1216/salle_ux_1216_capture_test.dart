// SALLE-UX-1216 : captures de l'avant-salle (points 3 et 4) et de la barre
// avant le debut (point 5), vraies polices, donnees fictives. Lancees avec
// `CAPTURE_DIR=$PWD/docs/current/captures/E2E/SALLE-UX-1216`, et
// `PREFIXE_CAPTURE=avant-` pour l'etat d'avant le correctif.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_essai.dart';
import '../salle_fin_entree/salle_fin_entree_test.dart' show monterArrivee;

class _ImageDemo extends StatelessWidget {
  const _ImageDemo();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Color(0xFF6B5B95), Color(0xFF2E2547)],
      ),
    ),
    child: Center(child: Icon(Icons.person, size: 96, color: Colors.white70)),
  );
}

final String _prefixe = Platform.environment['PREFIXE_CAPTURE'] ?? '';

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  setUp(masquerRubanDebug);

  group('SALLE-UX-1216 : captures', skip: sautSansCapture, () {
    for (final Size taille in <Size>[
      const Size(390, 1500),
      const Size(1280, 800),
      const Size(1440, 900),
    ]) {
      final String n = '${taille.width.toInt()}';
      for (final String role in <String>['teacher', 'student']) {
        testWidgets('$n $role : avant-salle, essai ouvert', (
          WidgetTester tester,
        ) async {
          debugDefaultTargetPlatformOverride = taille.width < 600
              ? TargetPlatform.android
              : null;
          try {
            await monterArrivee(
              tester,
              role: role,
              taille: taille,
              essai: FauxEssaiMateriel(
                imageDemo: const _ImageDemo(),
                liste: const <AppareilEssai>[
                  AppareilEssai(id: 'c1', libelle: 'Camera 1', camera: true),
                  AppareilEssai(id: 'c2', libelle: 'Camera 2', camera: true),
                  AppareilEssai(id: 'm1', libelle: 'Micro 1', camera: false),
                  AppareilEssai(id: 'm2', libelle: 'Micro 2', camera: false),
                ],
              ),
            );
            await stabiliser(tester);
            await capturerVue(
              tester,
              '$_prefixe$n-avant-salle-${role == 'teacher' ? 'enseignant' : 'eleve'}',
            );
            await tester.pumpWidget(const SizedBox());
          } finally {
            debugDefaultTargetPlatformOverride = null;
          }
        });
      }
    }
  });
}
