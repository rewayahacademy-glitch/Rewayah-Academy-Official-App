// Lot L6 (directeur, 04/12/2026 : « Ce bouton, il deborde, il sort du
// conteneur ») : sur la carte d'une demande qui porte un autre creneau, les
// boutons « Accepter » et « Refuser » restent entiers dans la carte, ont au
// moins 44 points de haut, et leur libelle n'est jamais coupe, aux six
// tailles de reference, en francais, en anglais et en arabe, et a 200 % de
// texte. Donnees de demonstration (prenom fictif).
//
// Captures : `CAPTURE_DIR=... flutter test <ce fichier>` (sautees sans).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/port_suivi_demandes.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/suivi_demandes/suivi_demandes_page.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, dossierCapture, masquerRubanDebug;
import '../../support/aucun_mot_coupe.dart';

class _Port implements PortSuiviDemandes {
  @override
  Stream<List<SuiviDemande>> suivre() =>
      Stream<List<SuiviDemande>>.value(<SuiviDemande>[
        SuiviDemande(
          demandeId: 'd1',
          eleveId: 'e1',
          prenom: 'Yusuf',
          etape: EtapeDemande.envoyee,
          creneau: CreneauDemande(
            occurrences: const <OccurrenceCreneau>[
              OccurrenceCreneau(jourIso: 2, heure: 19),
              OccurrenceCreneau(jourIso: 4, heure: 19),
            ],
          ),
          fuseauIana: 'Europe/Paris',
          priseEnCharge: false,
          contreProposition: ContrePropositionFamille(
            jours: const <int>[1, 3],
            heures: const <int>[18, 18],
            echeance: DateTime.utc(2026, 12, 18, 10),
          ),
        ),
      ]);
}

const Map<String, Size> _tailles = <String, Size>{
  '390x844': Size(390, 844),
  '844x390': Size(844, 390),
  '768x1024': Size(768, 1024),
  '1024x768': Size(1024, 768),
  '1280x800': Size(1280, 800),
  '1440x900': Size(1440, 900),
};

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    // Charge chaque langue une fois, hors du temps simule des tests : le
    // chargement differe d'une langue laisse sinon un minuteur en attente.
    for (final AppLocale l in <AppLocale>[AppLocale.en, AppLocale.ar]) {
      await LocaleSettings.setLocale(l);
    }
    await LocaleSettings.setLocale(AppLocale.fr);
  });

  for (final AppLocale langue in <AppLocale>[
    AppLocale.fr,
    AppLocale.en,
    AppLocale.ar,
  ]) {
    for (final MapEntry<String, Size> taille in _tailles.entries) {
      for (final double echelle in <double>[1, 2]) {
        testWidgets('Refuser : entier, 44 pt, jamais coupe '
            '(${langue.languageCode}, ${taille.key}, texte x$echelle)', (
          WidgetTester tester,
        ) async {
          masquerRubanDebug();
          unawaited(LocaleSettings.setLocale(langue));
          addTearDown(() => unawaited(LocaleSettings.setLocale(AppLocale.fr)));
          tester.view.physicalSize = taille.value;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            ProviderScope(
              overrides: <Override>[
                portSuiviDemandesProvider.overrideWithValue(_Port()),
                horsLigneProvider.overrideWith(
                  (Ref _) => Stream<bool>.value(false),
                ),
              ],
              child: TranslationProvider(
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.pour(
                    InterfaceMode.standard,
                    Brightness.light,
                  ),
                  locale: langue.flutterLocale,
                  supportedLocales: AppLocaleUtils.supportedLocales,
                  localizationsDelegates: GlobalMaterialLocalizations.delegates,
                  builder: (BuildContext contexte, Widget? app) => MediaQuery(
                    data: MediaQuery.of(contexte)
                        .copyWith(textScaler: TextScaler.linear(echelle)),
                    child: app!,
                  ),
                  home: const SuiviDemandesPage(),
                ),
              ),
            ),
          );
          for (int i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          const Key kRefuser = ValueKey<String>('demande-refuser-d1');
          const Key kAccepter = ValueKey<String>('demande-accepter-d1');
          expect(find.byKey(kRefuser), findsOneWidget);
          final Finder carte = find.byKey(
            const ValueKey<String>('demande-contre-proposition-d1'),
          );
          final Rect conteneur = tester.getRect(carte);
          for (final Key k in <Key>[kAccepter, kRefuser]) {
            final Rect r = tester.getRect(find.byKey(k));
            expect(r.height, greaterThanOrEqualTo(44), reason: '$k : hauteur');
            expect(
              r.left,
              greaterThanOrEqualTo(conteneur.left - 0.5),
              reason: '$k sort du conteneur (gauche)',
            );
            expect(
              r.right,
              lessThanOrEqualTo(conteneur.right + 0.5),
              reason: '$k sort du conteneur (droite)',
            );
            expect(
              motsCoupes(tester, find.byKey(k)),
              isEmpty,
              reason: '$k : libelle coupe',
            );
          }
          final Rect a = tester.getRect(find.byKey(kAccepter));
          final Rect b = tester.getRect(find.byKey(kRefuser));
          expect(a.overlaps(b), isFalse, reason: 'boutons superposes');
          expect(tester.takeException(), isNull);
          if (dossierCapture != null &&
              echelle == 1 &&
              langue == AppLocale.fr) {
            await tester.ensureVisible(find.byKey(kRefuser));
            await tester.pump();
            await capturerVue(tester, 'demande_refuser_${taille.key}');
          }
        });
      }
    }
  }
}
