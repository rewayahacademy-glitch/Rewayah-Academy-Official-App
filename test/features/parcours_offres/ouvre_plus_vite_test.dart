// VT-DEMANDE-RANG (03/12/2026) : la carte d'une place qui porte deja des
// demandes vivantes dit « Ce creneau ouvre plus vite », jamais un nombre de
// familles (R11). Le serveur le dit (`ouvre_plus_vite`, un booleen) ; la carte
// ne calcule rien. Directeur, 01/12/2026 : « est-ce que le creneau signale que
// "ce creneau ouvre plus vite" pour inciter a completer ? »

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart'
    show LangueCours;
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/offres/vitrine.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/parcours_offres/vitrine_carte.dart';

import '../../support/tarifs_faux.dart';

Map<String, dynamic> _json({Object? ouvre, bool dernieres = false}) =>
    <String, dynamic>{
      'carte': 'c1',
      'sorte': 'cellule',
      'etat': 'place',
      'langue': 'francais',
      'cote': 'filles',
      'nb_enseignants': 6,
      'dernieres_places': dernieres,
      'ouvre_plus_vite': ?ouvre,
      'creneaux': <Object?>[
        for (final int j in <int>[2, 4, 6])
          <String, Object?>{'jour': j, 'heure': 19, 'minute': 0, 'duree': 60},
      ],
    };

Widget _hote(
  Widget enfant, {
  Brightness luminosite = Brightness.light,
  TextDirection direction = TextDirection.ltr,
  double echelle = 1,
}) => ProviderScope(
  overrides: <Override>[
    languesCoursProvider.overrideWith(
      (_) => Future<List<LangueCours>>.value(const <LangueCours>[]),
    ),
    surchargeTarifs(),
  ],
  child: TranslationProvider(
    child: MaterialApp(
      theme: AppTheme.pour(InterfaceMode.standard, luminosite),
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(320, 900),
          textScaler: TextScaler.linear(echelle),
        ),
        child: Directionality(
          textDirection: direction,
          child: Scaffold(body: SingleChildScrollView(child: enfant)),
        ),
      ),
    ),
  ),
);

void main() {
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('Lecture du serveur', () {
    test('vrai seulement pour le booleen vrai', () {
      expect(CarteVitrine.depuisJson(_json(ouvre: true)).ouvrePlusVite, isTrue);
      expect(
        CarteVitrine.depuisJson(_json(ouvre: false)).ouvrePlusVite,
        isFalse,
      );
      expect(CarteVitrine.depuisJson(_json()).ouvrePlusVite, isFalse);
      // Un nombre (de familles) n'est jamais lu comme un badge.
      expect(CarteVitrine.depuisJson(_json(ouvre: 3)).ouvrePlusVite, isFalse);
      expect(
        CarteVitrine.depuisJson(_json(ouvre: 'oui')).ouvrePlusVite,
        isFalse,
      );
    });

    test('la cle est dans la liste blanche', () {
      expect(ClesVitrine.carte, contains('ouvre_plus_vite'));
    });
  });

  group('La carte', () {
    for (final bool ouvre in <bool>[true, false]) {
      testWidgets('ouvre_plus_vite = $ouvre', (WidgetTester tester) async {
        await tester.pumpWidget(
          _hote(
            CarteVitrineVue(
              carte: CarteVitrine.depuisJson(_json(ouvre: ouvre)),
              choisie: false,
              onChoisir: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(t.vtDemandeRang.ouvrePlusVite),
          ouvre ? findsOneWidget : findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('carte-ouvre-plus-vite-c1')),
          ouvre ? findsOneWidget : findsNothing,
        );
        // L'etat de la carte reste dit, a cote (meme ligne que la maquette).
        expect(find.text(t.vitrine.placeDisponible), findsOneWidget);
        // Jamais un chiffre dans le badge.
        expect(t.vtDemandeRang.ouvrePlusVite, isNot(matches(RegExp(r'\d'))));
      });
    }

    for (final (Brightness, TextDirection, double) v
        in <(Brightness, TextDirection, double)>[
          (Brightness.light, TextDirection.ltr, 1),
          (Brightness.dark, TextDirection.rtl, 1),
          (Brightness.light, TextDirection.ltr, 2),
          (Brightness.dark, TextDirection.rtl, 2),
        ]) {
      testWidgets(
        'a 320 points, ${v.$1.name}, ${v.$2.name}, texte x${v.$3} : rien ne deborde, '
        'avec « Dernieres places » et « Choisie »',
        (WidgetTester tester) async {
          if (v.$2 == TextDirection.rtl) {
            await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
          }
          tester.view.physicalSize = const Size(320, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            _hote(
              CarteVitrineVue(
                carte: CarteVitrine.depuisJson(
                  _json(ouvre: true, dernieres: true),
                ),
                choisie: true,
                onChoisir: () {},
              ),
              luminosite: v.$1,
              direction: v.$2,
              echelle: v.$3,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text(t.vtDemandeRang.ouvrePlusVite), findsOneWidget);
          expect(find.text(t.cy.vitrine.dernieresPlaces), findsOneWidget);
          // Le badge ne recouvre pas l'etat de la carte.
          final Rect badge = tester.getRect(
            find.byKey(const ValueKey<String>('carte-ouvre-plus-vite-c1')),
          );
          final Rect etat = tester.getRect(
            find.byKey(const ValueKey<String>('carte-etat-c1')),
          );
          expect(badge.overlaps(etat), isFalse);
        },
      );
    }
  });
}
