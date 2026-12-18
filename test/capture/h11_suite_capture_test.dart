// H11-SUITE (directeur, 18/12/2026 : « tout bouton qui attend le serveur
// montre son attente, tout geste courant se voit tout de suite ») : les
// captures R3 du lot, avec les vraies polices, dans
// `docs/current/captures/E2E/h11-suite/`. Saute sans CAPTURE_DIR.
//
//   CAPTURE_DIR=docs/current/captures/E2E/h11-suite \
//     flutter test --no-pub test/capture/h11_suite_capture_test.dart
//
// - pause : « Annuler la pause de février 2027 » au repos, puis en attente
//   (l'anneau a la place de la fleche, le lien ne repart pas) ;
// - camera : l'interrupteur de la camera de l'eleve pose tout de suite (la
//   legende change avant la reponse du serveur), puis revenu apres un refus,
//   l'avis en haut disant la cause vraie.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/calendrier/port_calendrier.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/foyer/fiche/camera_page.dart';

import '../fixtures/tuteur/foyers.dart';
import '../router/support_routeur.dart';
import '../support/calendrier_pauses_faux.dart';
import '../support/harnais.dart';
import 'outil_capture.dart';

Future<void> _attendre(WidgetTester tester, int ms) async {
  for (int i = 0; i < ms ~/ 50; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Le routeur de l'application, avec la couche des avis (comme `app.dart`) :
/// l'avis d'un geste refuse se lit en haut de la capture.
Future<GoRouter> _monter(
  WidgetTester tester, {
  required String depart,
  required Size taille,
  required List<Override> surcharges,
  ServiceAppairage? appairage,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesRouteur(
          FausseSourceSession(sessionActive(AppRole.guardian)),
          appairage: appairage,
        ),
        horsLigneProvider.overrideWith((Ref ref) => Stream<bool>.value(false)),
        ...surcharges,
      ],
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            routeur = ref.read(routeurProvider);
            return MaterialApp.router(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              builder: coucheAvisDeTest,
              routerConfig: routeur,
            );
          },
        ),
      ),
    ),
  );
  routeur.go(depart);
  await _attendre(tester, 1500);
  return routeur;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await chargerPolicesDuDepot();
  });

  group('H11-SUITE : captures des gestes', skip: sautSansCapture, () {
    for (final (String format, Size taille) in <(String, Size)>[
      ('tel', const Size(390, 844)),
      ('large', const Size(1440, 900)),
    ]) {
      testWidgets('pause-$format', (WidgetTester tester) async {
        masquerRubanDebug();
        final Completer<void> reponse = Completer<void>();
        final FausPauses port = FausPauses(
          lecture: lecturePausesServeur(
            pauses: <Object?>[
              pauseServeur(
                id: 'a',
                statut: 'acceptee',
                debut: '2027-02-01',
                fin: '2027-02-28',
                annulable: true,
              ),
            ],
          ),
        )..attenteAnnulation = reponse;
        await _monter(
          tester,
          depart: Routes.tuteurPause('eleve-mariam'),
          taille: taille,
          surcharges: <Override>[portPausesProvider.overrideWithValue(port)],
        );
        final Finder lien = find.text(t.pause.annuler(mois: 'février 2027'));
        await tester.ensureVisible(lien);
        await _attendre(tester, 600);
        await capturerVue(tester, 'pause-$format-1-repos');

        await tester.tap(lien);
        await _attendre(tester, 400);
        await capturerVue(tester, 'pause-$format-2-attente');

        reponse.complete();
        await _attendre(tester, 1000);
      });

      testWidgets('camera-$format', (WidgetTester tester) async {
        masquerRubanDebug();
        final Completer<void> reponse = Completer<void>();
        final FauxServiceAppairage appairage = FauxServiceAppairage()
          ..elevesRendus = FoyersFictifs.foyerA
          ..attenteEcriture = reponse;
        await _monter(
          tester,
          depart: Routes.ficheEleveSousPage(FoyersFictifs.a1.id, 'camera'),
          taille: taille,
          surcharges: const <Override>[],
          appairage: appairage,
        );
        await capturerVue(tester, 'camera-$format-1-repos');

        await tester.tap(find.byKey(CameraElevePage.interrupteurKey));
        await _attendre(tester, 400);
        // Le serveur n'a pas encore repondu : l'interrupteur et sa legende
        // sont deja poses.
        await capturerVue(tester, 'camera-$format-2-pose-tout-de-suite');

        appairage.erreurAJeter = Exception('refus');
        reponse.complete();
        await _attendre(tester, 800);
        await capturerVue(tester, 'camera-$format-3-revenu-apres-echec');
      });
    }
  });
}
