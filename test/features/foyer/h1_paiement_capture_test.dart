// H1 PAIEMENT (harmonisation du 17/12/2026) : l'ecran « Paiement » du tuteur
// sur le vrai routeur (`/tuteur/foyer/recharge`), avec les mots du lot
// (« Payer », « Profils a payer », la phrase des prix sans taxe ajoutee).
// 390 de large, francais et arabe, vraies polices.
//
// Saute sans CAPTURE_DIR. Usage : CAPTURE_DIR=docs/current/captures/E2E/h1-paiement \
//   flutter test --no-pub test/features/foyer/h1_paiement_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_politique_famille.dart';
import 'package:rewayah_academy/core/capacites/port_politiques_commerciales.dart';
import 'package:rewayah_academy/core/capacites/port_recharge_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../router/support_routeur.dart';
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';

const JeuFoyerFinance _jeu = JeuFoyerFinance.tousFinances;

FauxServiceAppairage _foyer() =>
    FauxServiceAppairage()
      ..elevesRendus = <EleveDuFoyer>[
        for (final FinancesProfil p in DonneesFinanceDemo.profils(_jeu))
          EleveDuFoyer(
            id: p.profilId,
            prenom: p.prenom,
            identifiantImmuable: 'STUD-FI-${p.profilId}',
            mode: InterfaceMode.standard,
            camera: CameraPolicy.allowed,
          ),
      ];

void main() {
  group('Capture H1 PAIEMENT', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      testWidgets('ecran Paiement du tuteur, ${langue.languageCode}, 390', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
        const Size taille = Size(390, 1400);
        tester.view.physicalSize = taille;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        late GoRouter routeur;
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              ...surchargesRouteur(
                FausseSourceSession(sessionActive(AppRole.guardian)),
                appairage: _foyer(),
              ),
              horsLigneProvider.overrideWith(
                (Ref _) => Stream<bool>.value(false),
              ),
              portPaiementsFoyerProvider.overrideWithValue(
                const PaiementsFoyerFinanceDemo(_jeu),
              ),
              portPolitiquesCommercialesProvider.overrideWithValue(
                const PolitiquesCommercialesDemo(),
              ),
              portPolitiqueFamilleProvider.overrideWithValue(
                const PolitiqueFamilleDemo(),
              ),
              portRechargeFoyerProvider.overrideWithValue(
                const RechargeFoyerFinanceDemo(_jeu),
              ),
            ],
            child: TranslationProvider(
              child: Consumer(
                builder: (BuildContext contexte, WidgetRef ref, Widget? _) {
                  routeur = ref.read(routeurProvider);
                  return MaterialApp.router(
                    theme: AppTheme.pour(
                      InterfaceMode.standard,
                      Brightness.light,
                    ),
                    locale: TranslationProvider.of(contexte).flutterLocale,
                    supportedLocales: AppLocaleUtils.supportedLocales,
                    localizationsDelegates:
                        GlobalMaterialLocalizations.delegates,
                    debugShowCheckedModeBanner: false,
                    routerConfig: routeur,
                  );
                },
              ),
            ),
          ),
        );
        await stabiliser(tester);
        routeur.go(Routes.tuteurFoyerRecharge);
        await stabiliser(tester);
        debugPrint(
          'PNG ${await capturerVue(tester, 'h1_paiement_tuteur_${langue.languageCode}_390')}',
        );
      });
    }
  });
}
