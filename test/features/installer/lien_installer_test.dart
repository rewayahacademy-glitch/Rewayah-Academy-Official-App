// H14-C (directeur, 18/12/2026 : « il faut ajouter un lien de téléchargement
// de l'app là où c'est visible surtout pour les candidats sans oublier les
// élèves/famille » ; pilote : « une ligne discrète, jamais un bandeau de
// couleur sur un côté, cachée en mode application ») : le lien « Installer
// l'application sur ce téléphone ».
//
// Le lien seul (ou il se rend, ou il se tait, ou il mene), puis sa place sur
// l'accueil de l'eleve adulte. Ses places sur le dossier du candidat,
// l'accueil de la famille et la journee de l'enseignant sont gardees dans les
// tests de ces pages (accueil_candidat_test, titulaire_sans_appareil_test,
// journee_test).
//
// Captures (sautees sans CAPTURE_DIR) :
// CAPTURE_DIR=docs/current/captures/E2E/h14-liens flutter test --no-pub \
//   test/features/installer/lien_installer_test.dart --plain-name 'captures R3'

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/push/port_push.dart';
import 'package:rewayah_academy/core/push/reglages_push.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/lien_fleche.dart';
import 'package:rewayah_academy/features/accueil_adulte/accueil_adulte_page.dart';
import 'package:rewayah_academy/features/installer/installer_page.dart';

import '../../capture/outil_capture.dart'
    show
        capturerVue,
        chargerPolicesDuDepot,
        masquerRubanDebug,
        sautSansCapture,
        stabiliser;
import '../../router/support_routeur.dart' show lieu;
import '../../support/demo/adulte_demo.dart';
import '../../support/harnais.dart';
import '../accueil_adulte/support_accueil_adulte_route.dart';
import 'fausse_installation.dart';

const Key _page = ValueKey<String>('page-de-test');

/// Le lien seul, sur une page, et la page `/installer` simulee.
Future<void> _monter(
  WidgetTester tester,
  InstallationApplication appareil, {
  Size taille = const Size(390, 844),
  bool aussiSurOrdinateur = false,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteRoutant(
      depart: '/',
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => Scaffold(
            body: Column(
              key: _page,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text('AVANT'),
                LienInstallerApplication(
                  ecartAvant: Ecart.vSm,
                  ecartApres: Ecart.vSm,
                  aussiSurOrdinateur: aussiSurOrdinateur,
                ),
                const Text('APRES'),
              ],
            ),
          ),
        ),
        GoRoute(
          path: Routes.installer,
          builder: (BuildContext _, GoRouterState _) =>
              const Scaffold(body: Text('PAGE INSTALLER')),
        ),
      ],
      surcharges: <Override>[installationProvider.overrideWithValue(appareil)],
    ),
  );
  await tester.pumpAndSettle();
}

Finder get _lien => find.byKey(LienInstallerApplication.cle);

/// Le lien ne prend aucune place quand il se tait (ni lui, ni ses ecarts).
void _rienNePrendPlace(WidgetTester tester) {
  expect(_lien, findsNothing);
  expect(
    tester.getSize(find.byType(LienInstallerApplication)).height,
    0,
    reason: 'aucun ecart sans le lien',
  );
}

void main() {
  group('H14-C : ou le lien a sa place', () {
    test('telephone ou tablette, application pas encore installee', () {
      for (final EtatInstallation e in EtatInstallation.values) {
        final bool attendu = switch (e) {
          EtatInstallation.proposable ||
          EtatInstallation.iosSafari ||
          EtatInstallation.iosAutre ||
          EtatInstallation.autre => true,
          _ => false,
        };
        expect(
          LienInstallerApplication.aSaPlace(e, mobile: true),
          attendu,
          reason: '$e',
        );
        expect(
          LienInstallerApplication.aSaPlace(e, mobile: false),
          isFalse,
          reason: 'ordinateur, $e',
        );
      }
      expect(LienInstallerApplication.aSaPlace(null, mobile: true), isFalse);
    });

    // H14 (pilote, 18/12/2026 : « sur l'accueil du candidat seulement, garde
    // une ligne discrète […] qui ouvre /installer ») : sur ordinateur,
    // `/installer` sert le telephone dans tous les etats lus.
    test('ordinateur, le candidat seulement : tout etat lu sur le web', () {
      for (final EtatInstallation e in EtatInstallation.values) {
        expect(
          LienInstallerApplication.aSaPlace(
            e,
            mobile: false,
            aussiSurOrdinateur: true,
          ),
          e != EtatInstallation.sansObjet,
          reason: 'ordinateur, candidat, $e',
        );
        // Au telephone, l'option ne change rien.
        expect(
          LienInstallerApplication.aSaPlace(
            e,
            mobile: true,
            aussiSurOrdinateur: true,
          ),
          LienInstallerApplication.aSaPlace(e, mobile: true),
          reason: 'telephone, candidat, $e',
        );
      }
      expect(
        LienInstallerApplication.aSaPlace(
          null,
          mobile: false,
          aussiSurOrdinateur: true,
        ),
        isFalse,
      );
    });
  });

  group('H14-C : le lien seul', () {
    for (final EtatInstallation e in <EtatInstallation>[
      EtatInstallation.proposable,
      EtatInstallation.iosSafari,
      EtatInstallation.iosAutre,
      EtatInstallation.autre,
    ]) {
      testWidgets('$e sur telephone : une ligne discrete, qui mene a '
          '/installer', (WidgetTester tester) async {
        await _monter(tester, FausseInstallation(e));
        expect(_lien, findsOneWidget);
        expect(find.text(t.installer.lien), findsOneWidget);
        // Un lien, pas un bouton ni un bandeau : `LienFleche`, au bord de
        // debut, sous ce qui le precede.
        expect(tester.widget(_lien), isA<LienFleche>());
        expect(
          tester.getTopLeft(_lien).dy,
          greaterThan(tester.getBottomLeft(find.text('AVANT')).dy),
        );
        await tester.tap(_lien);
        await tester.pumpAndSettle();
        expect(find.text('PAGE INSTALLER'), findsOneWidget);
      });
    }

    for (final EtatInstallation e in <EtatInstallation>[
      EtatInstallation.ouverte,
      EtatInstallation.installee,
      EtatInstallation.sansObjet,
    ]) {
      testWidgets('$e : rien (cache en mode application)', (
        WidgetTester tester,
      ) async {
        await _monter(tester, FausseInstallation(e));
        _rienNePrendPlace(tester);
      });
    }

    testWidgets('ordinateur : rien, quel que soit le navigateur', (
      WidgetTester tester,
    ) async {
      for (final EtatInstallation e in <EtatInstallation>[
        EtatInstallation.proposable,
        EtatInstallation.autre,
      ]) {
        await _monter(
          tester,
          FausseInstallation(e, mobile: false),
          taille: const Size(1440, 900),
        );
        _rienNePrendPlace(tester);
      }
    });

    testWidgets('ordinateur, le candidat : « Installer l application sur '
        'votre telephone », qui mene a /installer', (
      WidgetTester tester,
    ) async {
      for (final EtatInstallation e in <EtatInstallation>[
        EtatInstallation.proposable,
        EtatInstallation.autre,
        EtatInstallation.ouverte,
        EtatInstallation.installee,
      ]) {
        await _monter(
          tester,
          FausseInstallation(e, mobile: false),
          taille: const Size(1440, 900),
          aussiSurOrdinateur: true,
        );
        expect(_lien, findsOneWidget, reason: '$e');
        expect(find.text(t.installer.lienOrdinateur), findsOneWidget);
        expect(find.text(t.installer.lien), findsNothing);
        expect(tester.widget(_lien), isA<LienFleche>());
      }
      await tester.tap(_lien);
      await tester.pumpAndSettle();
      expect(find.text('PAGE INSTALLER'), findsOneWidget);
      await _monter(
        tester,
        const FausseInstallation(EtatInstallation.sansObjet, mobile: false),
        taille: const Size(1440, 900),
        aussiSurOrdinateur: true,
      );
      _rienNePrendPlace(tester);
    });

    testWidgets('appareil pas encore lu, ou lecture en echec : rien', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        const FausseInstallation(EtatInstallation.autre, jamais: true),
      );
      _rienNePrendPlace(tester);
      await _monter(
        tester,
        const FausseInstallation(EtatInstallation.autre, erreur: true),
      );
      _rienNePrendPlace(tester);
    });
  });

  group('H14-C : accueil de l eleve adulte', () {
    Future<GoRouter> monter(
      WidgetTester tester, {
      EtatInstallation lu = EtatInstallation.iosSafari,
      Size taille = const Size(390, 844),
      bool mobile = true,
    }) => monterAccueilAdulteReel(
      tester,
      depart: Routes.eleveAdulte,
      taille: taille,
      surcharges: <Override>[
        ...surchargesAccueilAdulte(
          accueil: Valeur(accueilDemo()),
          historique: Valeur(DonneesAdulteDemo.historiqueSeances()),
        ),
        appareil(lu: lu, mobile: mobile),
      ],
    );

    testWidgets('iPhone dans Safari : le lien sous la salutation, avant le '
        'contenu ; il mene a /installer', (WidgetTester tester) async {
      final GoRouter routeur = await monter(tester);
      expect(find.byType(AccueilAdultePage), findsOneWidget);
      expect(_lien, findsOneWidget);
      expect(
        tester.getTopLeft(_lien).dy,
        lessThan(
          tester.getTopLeft(find.byKey(AccueilAdultePage.voirMaClasseKey)).dy,
        ),
      );
      await tester.ensureVisible(_lien);
      await tester.tap(_lien);
      await stabiliser(tester);
      expect(lieu(routeur), Routes.installer);
      expect(find.byType(InstallerPage), findsOneWidget);
    });

    testWidgets('ouverte depuis l ecran d accueil : rien', (
      WidgetTester tester,
    ) async {
      await monter(tester, lu: EtatInstallation.ouverte);
      expect(find.byType(AccueilAdultePage), findsOneWidget);
      expect(_lien, findsNothing);
    });
  });

  group(
    'captures R3 : le lien sur l accueil de l eleve adulte',
    skip: sautSansCapture,
    () {
      setUpAll(chargerPolicesDuDepot);
      setUp(masquerRubanDebug);

      testWidgets('390, iPhone dans Safari', (WidgetTester tester) async {
        await monterAccueilAdulteReel(
          tester,
          depart: Routes.eleveAdulte,
          surcharges: <Override>[
            ...surchargesAccueilAdulte(
              accueil: Valeur(accueilDemo()),
              historique: Valeur(DonneesAdulteDemo.historiqueSeances()),
            ),
            appareil(),
          ],
        );
        await capturerVue(tester, '03-eleve-adulte-390-iphone');
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('390, ouverte depuis l ecran d accueil', (
        WidgetTester tester,
      ) async {
        await monterAccueilAdulteReel(
          tester,
          depart: Routes.eleveAdulte,
          surcharges: <Override>[
            ...surchargesAccueilAdulte(
              accueil: Valeur(accueilDemo()),
              historique: Valeur(DonneesAdulteDemo.historiqueSeances()),
            ),
            appareil(lu: EtatInstallation.ouverte),
          ],
        );
        await capturerVue(tester, '04-eleve-adulte-390-application');
        await tester.pumpWidget(const SizedBox());
      });

      // 1280 : un iPad a l'horizontale (Safari) ; 1440 : un ordinateur, sans
      // le lien.
      for (final (String nom, Size taille, bool mobile)
          in <(String, Size, bool)>[
            ('03-eleve-adulte-1280-ipad', const Size(1280, 900), true),
            ('04-eleve-adulte-1440-ordinateur', const Size(1440, 900), false),
          ]) {
        testWidgets(nom, (WidgetTester tester) async {
          await monterAccueilAdulteReel(
            tester,
            depart: Routes.eleveAdulte,
            taille: taille,
            surcharges: <Override>[
              ...surchargesAccueilAdulte(
                accueil: Valeur(accueilDemo()),
                historique: Valeur(DonneesAdulteDemo.historiqueSeances()),
              ),
              appareil(mobile: mobile),
            ],
          );
          expect(
            find.byKey(LienInstallerApplication.cle),
            mobile ? findsOneWidget : findsNothing,
          );
          await capturerVue(tester, nom);
          await tester.pumpWidget(const SizedBox());
        });
      }
    },
  );
}
