// VT-PAIEMENT : captures du suivi des demandes avec le premier mois (a payer,
// paye en attente de Classe, a rembourser), a 390, 1280 et 1440, clair et
// sombre en francais, et 390 sombre en arabe. Rangees dans
// `docs/current/captures/E2E/VT-PAIEMENT/`. Sautees sans CAPTURE_DIR.
// Donnees fictives.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/port_garantie_demande.dart';
import 'package:rewayah_academy/core/offres/port_suivi_demandes.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/core/widgets/pile_cartes.dart';
import 'package:rewayah_academy/features/suivi_demandes/suivi_demandes_page.dart';

import 'outil_capture.dart';

class _Port implements PortGarantieDemande {
  @override
  Future<List<GarantieDemande>> lire() async => <GarantieDemande>[
    const GarantieDemande(
      demandeId: 'd1',
      eleveId: 'e1',
      etat: EtatGarantie.aPayer,
      montant: Montant(5500, 'USD'),
      delaiJours: 14,
      peutPayer: true,
    ),
    GarantieDemande(
      demandeId: 'd2',
      eleveId: 'e2',
      etat: EtatGarantie.enReserve,
      montant: const Montant(5060, 'USD'),
      echeance: DateTime(2026, 12, 25),
    ),
    const GarantieDemande(
      demandeId: 'd3',
      eleveId: 'e3',
      etat: EtatGarantie.aRembourser,
      montant: Montant(4675, 'USD'),
      motif: MotifGarantie.retraitFamille,
    ),
  ];
}

SuiviDemande _d(String id, String eleve, String prenom, EtapeDemande etape) =>
    SuiviDemande(
      demandeId: id,
      eleveId: eleve,
      prenom: prenom,
      etape: etape,
      creneau: CreneauDemande(
        occurrences: const <OccurrenceCreneau>[
          OccurrenceCreneau(jourIso: 2, heure: 19),
          OccurrenceCreneau(jourIso: 4, heure: 19),
          OccurrenceCreneau(jourIso: 6, heure: 19),
        ],
      ),
      fuseauIana: 'Europe/Paris',
      motif: etape == EtapeDemande.close ? MotifCloture.retraitFamille : null,
    );

Widget _hote(Widget ecran, {required ThemeMode themeMode}) => ProviderScope(
  overrides: <Override>[portGarantieDemandeProvider.overrideWithValue(_Port())],
  child: TranslationProvider(
    child: RepaintBoundary(
      key: cadreCapture,
      child: Builder(
        builder: (BuildContext context) => MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          darkTheme: AppTheme.pour(InterfaceMode.standard, Brightness.dark),
          themeMode: themeMode,
          locale: TranslationProvider.of(context).flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: GoRouter(
            initialLocation: '/',
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (BuildContext _, GoRouterState _) => ecran,
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);

void main() {
  group('Capture : VT-PAIEMENT', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    for (final (String, Size, ThemeMode, AppLocale) cas
        in <(String, Size, ThemeMode, AppLocale)>[
          ('390_clair', const Size(390, 844), ThemeMode.light, AppLocale.fr),
          ('390_sombre', const Size(390, 844), ThemeMode.dark, AppLocale.fr),
          ('1280_clair', const Size(1280, 800), ThemeMode.light, AppLocale.fr),
          ('1280_sombre', const Size(1280, 800), ThemeMode.dark, AppLocale.fr),
          ('1440_clair', const Size(1440, 900), ThemeMode.light, AppLocale.fr),
          ('1440_sombre', const Size(1440, 900), ThemeMode.dark, AppLocale.fr),
          ('390_ar_sombre', const Size(390, 844), ThemeMode.dark, AppLocale.ar),
        ]) {
      for (final bool suite in <bool>[false, true]) {
        testWidgets('suivi ${suite ? 'suite_' : ''}${cas.$1}', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(cas.$4));
          addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
          fixerVueCapture(tester, cas.$2, 1);
          await tester.pumpWidget(
            _hote(
              PageShell(
                titre: t.suiviDemandes.titre,
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppPage.largeurReglages,
                    ),
                    child: PileCartes(
                      children: <Widget>[
                        if (!suite)
                          CarteDemande(
                            demande: _d(
                              'd1',
                              'e1',
                              'Yusuf',
                              EtapeDemande.envoyee,
                            ),
                          ),
                        CarteDemande(
                          demande: _d(
                            'd2',
                            'e2',
                            'Mariam',
                            EtapeDemande.envoyee,
                          ),
                        ),
                        CarteDemande(
                          demande: _d('d3', 'e3', 'Adam', EtapeDemande.close),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              themeMode: cas.$3,
            ),
          );
          await stabiliser(tester);
          debugPrint(
            'PNG ${await capturer(tester, 'vt_paiement_${suite ? 'suite_' : ''}${cas.$1}')}',
          );
        });
      }
    }
  });
}
