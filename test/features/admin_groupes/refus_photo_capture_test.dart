// GESTION-ELEVES V1-S-PLACEMENT (29/11/2026) : capture R3 de la phrase du refus `photo_manquante` telle que la
// feuille « Ajouter un eleve » l'affiche (meme gabarit `ajouterErreur`, meme style d'erreur que groupes_page.dart).
// La feuille entiere n'est PAS montee ici : seulement la ligne d'erreur composee avec le vrai refus du serveur.
// Saute sans CAPTURE_DIR :
//   CAPTURE_DIR=docs/current/captures/E2E/ge-placement flutter test \
//     test/features/admin_groupes/refus_photo_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/admin_groupes/refus_serveur_libelles.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../capture/outil_capture.dart';

void main() {
  setUpAll(chargerPolicesDuDepot);

  group(
    'GE-PLACEMENT photo_manquante (captures R3)',
    skip: sautSansCapture,
    () {
      for (final (AppLocale langue, double largeur) cas
          in <(AppLocale, double)>[
            (AppLocale.fr, 390),
            (AppLocale.fr, 1440),
            (AppLocale.ar, 390),
          ]) {
        testWidgets('${cas.$1.name} ${cas.$2.toInt()}', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(cas.$1));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          tester.view.physicalSize = Size(cas.$2, 360);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final String phrase = phraseEchecServeurClasse(
            const PostgrestException(
              message: 'placement refuse : photo_manquante',
              code: 'P0001',
              details: 'photo_manquante',
            ),
          );
          await tester.pumpWidget(
            hoteCapture(
              Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Builder(
                        builder: (BuildContext context) => Text(
                          t.admin.groupes.ajouterErreur(message: phrase),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await stabiliser(tester);
          expect(find.textContaining('photo_manquante'), findsNothing);
          await capturerVue(
            tester,
            'refus_photo_manquante_${cas.$1.name}_${cas.$2.toInt()}',
          );
        });
      }
    },
  );
}
