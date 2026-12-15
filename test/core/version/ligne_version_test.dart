// Decision du directeur du 03/11/2026 : « Version 0.2.0 (423) », en anglais,
// lue dans `version.json`, jamais « 0.2.0+423 ».

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/version/ecran_mise_a_jour.dart';
import 'package:rewayah_academy/core/version/ligne_version.dart';
import 'package:rewayah_academy/core/version/nouvelle_version.dart';
import 'package:rewayah_academy/core/widgets/entete_compte.dart';
import 'package:rewayah_academy/core/widgets/page_compte.dart';

import '../../capture/outil_capture.dart';

/// Les versions servies, lues dans l'ordre (la premiere au demarrage).
List<Override> _surcharges(List<String?> versions, {bool horsLigne = false}) =>
    <Override>[
      surveillanceVersionActiveProvider.overrideWithValue(true),
      lecteurVersionProvider.overrideWithValue(() async {
        final String? v = versions.first;
        if (versions.length > 1) versions.removeAt(0);
        return v;
      }),
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(horsLigne)),
    ];

Widget _compte() => PageCompte(
  identite: const AsyncValue<IdentiteCompte?>.data(
    IdentiteCompte(nom: 'Maryam Benali', role: 'Enseignant'),
  ),
  onDeconnecter: () async {},
);

Future<void> _monter(
  WidgetTester tester,
  List<String?> versions, {
  bool horsLigne = false,
  Size taille = const Size(390, 1400),
}) async {
  fixerVueCapture(tester, taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      CoucheMiseAJour(
        recharger: () {},
        ecouterDepart: (void Function() _) => () {},
        poserMarque: () {},
        child: _compte(),
      ),
      surcharges: _surcharges(versions, horsLigne: horsLigne),
    ),
  );
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

String _legende(WidgetTester tester) {
  for (final String s in <String>[
    t.miseAJour.ligne.aJour,
    t.miseAJour.ligne.prete,
    t.miseAJour.ligne.illisible,
    t.miseAJour.ligne.horsLigne,
    t.miseAJour.ligne.recherche,
  ]) {
    if (find.text(s).evaluate().isNotEmpty) return s;
  }
  return '';
}

void main() {
  test('lisible : version et numero de construction', () async {
    final v = versionLisible(
      '{"app_name":"rewayah","version":"0.2.0","build_number":"423"}',
    );
    expect(v, isNotNull);
    for (final AppLocale l in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      await LocaleSettings.setLocale(l);
      // En arabe, les parametres sont isoles (U+2068 ... U+2069), invisibles.
      expect(
        libelleVersion(v!).replaceAll(RegExp('[\u2068\u2069]'), ''),
        'Version 0.2.0 (423)',
      );
    }
  });

  test('sans numero de construction : la version seule', () {
    LocaleSettings.setLocaleSync(AppLocale.fr);
    expect(
      libelleVersion(versionLisible('{"version":"0.2.0"}')!),
      'Version 0.2.0',
    );
  });

  test('illisible : aucune version inventee', () {
    expect(versionLisible('pas du json'), isNull);
    expect(versionLisible('{"build_number":"1"}'), isNull);
    expect(versionLisible('[]'), isNull);
  });

  // MISE-A-JOUR-SILENCIEUSE (directeur, 15/12/2026 : « La mise a jour doit
  // etre recherchee, peut-etre dans les reglages ») : la ligne « Version de
  // l'application » du Compte, l'etat lu sur le serveur, une action choisie.
  group('ligne « Version de l application »', () {
    setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    testWidgets(
      'meme version : « A jour », et « Rechercher une mise a jour »',
      (WidgetTester tester) async {
        await _monter(tester, <String?>['1.0.0+7#a']);
        expect(find.text(t.miseAJour.ligne.libelle), findsOneWidget);
        expect(_legende(tester), t.miseAJour.ligne.aJour);
        expect(find.text(t.miseAJour.ligne.rechercher), findsOneWidget);
        expect(find.text(t.miseAJour.ligne.mettre), findsNothing);
      },
    );

    testWidgets('« Rechercher » voit la nouvelle version ; « Mettre a jour '
        'maintenant » lance l ecran de mise a jour', (
      WidgetTester tester,
    ) async {
      final List<String?> versions = <String?>['1.0.0+7#a', '1.0.0+7#a'];
      await _monter(tester, versions);
      expect(_legende(tester), t.miseAJour.ligne.aJour);
      versions
        ..clear()
        ..add('1.0.0+8#b');
      await tester.tap(find.byKey(LigneMiseAJour.cleAction));
      for (int i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(_legende(tester), t.miseAJour.ligne.prete);
      expect(find.text(t.miseAJour.prete), findsNothing);
      await tester.tap(find.text(t.miseAJour.ligne.mettre));
      await tester.pump();
      expect(find.byKey(EcranMiseAJourPraxis.cle), findsOneWidget);
    });

    testWidgets('version illisible : jamais « A jour » a tort', (
      WidgetTester tester,
    ) async {
      await _monter(tester, <String?>[null]);
      expect(_legende(tester), t.miseAJour.ligne.illisible);
      expect(find.text(t.miseAJour.ligne.rechercher), findsOneWidget);
    });

    testWidgets('hors ligne : la phrase, aucune action', (
      WidgetTester tester,
    ) async {
      await _monter(tester, <String?>['1.0.0+7#a'], horsLigne: true);
      expect(_legende(tester), t.miseAJour.ligne.horsLigne);
      expect(find.byKey(LigneMiseAJour.cleAction), findsNothing);
    });
  });

  // Captures R3 (CAPTURE_DIR=docs/current/captures/E2E/MISE-A-JOUR-SILENCIEUSE)
  // : la ligne dans le Compte, « A jour » puis « nouvelle version prete »,
  // fr et ar, 390 et 1440.
  group('captures MISE-A-JOUR-SILENCIEUSE compte', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final Size taille in const <Size>[
        Size(390, 1100),
        Size(1440, 900),
      ]) {
        for (final bool prete in <bool>[false, true]) {
          final String nom =
              'compte_version_${prete ? 'prete' : 'a_jour'}_'
              '${langue.languageCode}_${taille.width.toInt()}';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            await _monter(
              tester,
              prete
                  ? <String?>['1.0.0+7#a', '1.0.0+8#b']
                  : <String?>['1.0.0+7#a'],
              taille: taille,
            );
            if (prete) {
              await tester.tap(find.byKey(LigneMiseAJour.cleAction));
              for (int i = 0; i < 4; i++) {
                await tester.pump(const Duration(milliseconds: 100));
              }
            }
            await tester.scrollUntilVisible(
              find.byKey(LigneMiseAJour.cle),
              200,
              scrollable: find.byType(Scrollable).first,
            );
            await stabiliser(tester);
            debugPrint('PNG ${await capturerVue(tester, nom)}');
          });
        }
      }
    }
  });
}
