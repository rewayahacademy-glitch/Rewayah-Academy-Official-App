// L'ecran qui ouvre la page vivante d'un livre : « Ecouter ».
//
// Le vrai cadre ne tourne que dans un navigateur ou sur un telephone
// (application/essai.js, sur la branche claude/supports-vivants, joue la page).
// Ces essais prouvent ce que l'application fait autour, avec un cadre de
// memoire : l'attente et son retour, la place donnee des que la page est la, son
// retour, la page qui n'arrive pas, le livre pas ouvert.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/pages_vivantes/cadre_page_vivante.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/page_vivante.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_cadre_page_vivante.dart';

const Map<String, Size> _ecrans = <String, Size>{
  'petit telephone': Size(320, 568),
  'telephone': Size(390, 844),
  'telephone couche': Size(844, 390),
  'tablette': Size(820, 1180),
  'ordinateur': Size(1280, 800),
};

FutureOr<bool> Function() _serveur = () => true;
int _retours = 0;

Future<FauxCadrePageVivante> _ouvrir(
  WidgetTester tester, {
  Size taille = const Size(390, 844),
  EdgeInsets marges = EdgeInsets.zero,
  AgeLivre age = AgeLivre.enfants,
  ThemeMode theme = ThemeMode.light,
  Map<String, String> endroit = const <String, String>{'s': '112', 'v': '1'},
  LivreClasse livre = LivreClasse.coran,
  FauxCadrePageVivante? cadre,
  bool sansCadre = false,
}) async {
  final FauxCadrePageVivante faux = cadre ?? FauxCadrePageVivante();
  fixerVueCapture(tester, taille, 1, zoneSure: marges);
  await tester.pumpWidget(
    hoteCapture(
      PageVivanteLivre(
        livre: livre,
        age: age,
        endroit: endroit,
        onRetour: () => _retours++,
      ),
      themeMode: theme,
      surcharges: <Override>[
        cadrePageVivanteProvider.overrideWithValue(sansCadre ? null : faux),
        memoireLivresClasseProvider.overrideWithValue(
          MemoireLivresClasse(StockagePreferencesMemoire(), 'moi'),
        ),
        accesLivreClasseProvider.overrideWith(
          (Ref _, LivreClasse _) async => _serveur(),
        ),
      ],
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return faux;
}

double _hauteur(WidgetTester tester) =>
    tester.getSize(find.byKey(PageVivanteLivre.cadreKey)).height;

void main() {
  setUp(() {
    _serveur = () => true;
    _retours = 0;
  });

  for (final MapEntry<String, Size> e in _ecrans.entries) {
    testWidgets(
      '${e.key} : l attente a son retour, puis la page prend toute la '
      'place',
      (WidgetTester tester) async {
        final FauxCadrePageVivante cadre = await _ouvrir(
          tester,
          taille: e.value,
        );
        expect(find.byKey(PageVivanteLivre.attenteKey), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        // Elle se charge deja, sans rien couvrir.
        expect(cadre.pages, hasLength(1));
        expect(_hauteur(tester), 1);
        await tester.tap(find.byKey(PageVivanteLivre.retourKey));
        expect(_retours, 1);

        cadre.dire(MotPageVivante.arrivee);
        await tester.pump();
        expect(find.byKey(PageVivanteLivre.attenteKey), findsNothing);
        // La page a sa barre et son retour : l'ecran n'en montre pas d'autre.
        expect(find.byKey(PageVivanteLivre.retourKey), findsNothing);
        expect(tester.getSize(find.byKey(PageVivanteLivre.cadreKey)), e.value);
        // La meme page, pas une neuve.
        expect(cadre.pages, hasLength(1));
        cadre.dire(MotPageVivante.retour);
        expect(_retours, 2);
        expect(tester.takeException(), isNull);
        await tester.pump(AppDelais.requeteMax);
        expect(find.text(t.livresClasse.illisible), findsNothing);
      },
    );
  }

  testWidgets('elle s ouvre a la sourate et au verset, au ton de l age', (
    WidgetTester tester,
  ) async {
    for (final (AgeLivre age, ThemeMode theme, String attendu)
        in <(AgeLivre, ThemeMode, String)>[
          (AgeLivre.enfants, ThemeMode.light, 'ton=enfant&s=112&v=1'),
          (AgeLivre.adolescents, ThemeMode.light, 'ton=adolescent&s=112&v=1'),
          (AgeLivre.adultes, ThemeMode.dark, 'ton=adulte&sombre=1&s=112&v=1'),
        ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      final FauxCadrePageVivante cadre = await _ouvrir(
        tester,
        age: age,
        theme: theme,
      );
      expect(cadre.pages.single.path, '/supports/coran.html');
      expect(cadre.pages.single.query, attendu);
      expect(cadre.titre, contains("Juz 'Amma"));
    }
  });

  testWidgets('une lecon jouee s ouvre au geste du livre, avec les couleurs de '
      'l age, le jour comme la nuit', (WidgetTester tester) async {
    for (final (AgeLivre age, String ton) in <(AgeLivre, String)>[
      (AgeLivre.enfants, 'enfant'),
      (AgeLivre.adolescents, 'adolescent'),
      (AgeLivre.adultes, 'adulte'),
    ]) {
      final List<Color?> fonds = <Color?>[];
      for (final ThemeMode theme in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        final FauxCadrePageVivante cadre = await _ouvrir(
          tester,
          livre: LivreClasse.ablutions,
          age: age,
          theme: theme,
          endroit: const <String, String>{'moment': "Dans l'ordre"},
        );
        expect(cadre.pages.single.path, '/supports/ablutions.html');
        expect(cadre.pages.single.queryParameters, <String, String>{
          'ton': ton,
          'moment': "Dans l'ordre",
        });
        expect(cadre.titre, contains('Bilal'));
        expect(cadre.titre, contains('Les ablutions'));
        fonds.add(
          tester
              .widgetList<ColoredBox>(find.byType(ColoredBox))
              .map((ColoredBox b) => b.color)
              .firstOrNull,
        );
      }
      expect(fonds.first, fonds.last, reason: ton);
    }
  });

  testWidgets('la page s ouvre dans la langue de l application ; en francais, '
      'elle ne demande rien de plus', (WidgetTester tester) async {
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    for (final AppLocale langue in AppLocale.values) {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      await tester.pumpWidget(const SizedBox.shrink());
      final FauxCadrePageVivante cadre = await _ouvrir(tester);
      expect(
        cadre.pages.single.queryParameters['langue'],
        langue == AppLocale.fr ? isNull : langue.languageCode,
      );
    }
  });

  testWidgets('un theme qui change pendant l ecoute ne la recharge pas', (
    WidgetTester tester,
  ) async {
    final FauxCadrePageVivante cadre = await _ouvrir(tester);
    cadre.dire(MotPageVivante.arrivee);
    await tester.pump();
    await _ouvrir(tester, theme: ThemeMode.dark, cadre: cadre);
    await tester.pumpAndSettle();
    expect(cadre.pages, hasLength(1));
    expect(_hauteur(tester), 844);
  });

  testWidgets('elle n arrive pas : l ecran le dit, et « Reessayer » en ouvre '
      'une neuve', (WidgetTester tester) async {
    final FauxCadrePageVivante cadre = await _ouvrir(tester);
    await tester.pump(AppDelais.requeteMax);
    await tester.pump();
    expect(find.text(t.livresClasse.illisible), findsOneWidget);
    expect(find.byKey(PageVivanteLivre.cadreKey), findsNothing);
    await tester.tap(find.byKey(PageVivanteLivre.retourKey));
    expect(_retours, 1);
    await tester.tap(find.text(t.tc.bibliotheque.indisponible.action));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(cadre.pages, hasLength(2));
    cadre.dire(MotPageVivante.arrivee);
    await tester.pump();
    expect(_hauteur(tester), 844);

    // L'appareil dit lui-meme qu'elle ne s'ouvre pas : tout de suite.
    await tester.pumpWidget(const SizedBox.shrink());
    final FauxCadrePageVivante autre = await _ouvrir(tester);
    autre.manquer();
    await tester.pump();
    expect(find.text(t.livresClasse.illisible), findsOneWidget);
  });

  testWidgets('un livre pas ouvert ne s ecoute pas ; un appareil sans vue web '
      'le dit', (WidgetTester tester) async {
    _serveur = () => false;
    final FauxCadrePageVivante cadre = await _ouvrir(tester);
    expect(find.text(t.tc.bibliotheque.introuvable.message), findsOneWidget);
    expect(cadre.pages, isEmpty);
    expect(find.byKey(PageVivanteLivre.retourKey), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    _serveur = () => true;
    await _ouvrir(tester, sansCadre: true);
    expect(find.text(t.livresClasse.illisible), findsOneWidget);
    expect(find.byKey(PageVivanteLivre.retourKey), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('elle laisse libres l encoche et la barre du systeme', (
    WidgetTester tester,
  ) async {
    const EdgeInsets marges = EdgeInsets.only(top: 47, bottom: 34);
    final FauxCadrePageVivante cadre = await _ouvrir(tester, marges: marges);
    cadre.dire(MotPageVivante.arrivee);
    await tester.pump();
    final Rect place = tester.getRect(find.byKey(PageVivanteLivre.cadreKey));
    expect((place.top, place.bottom), (47, 844 - 34));
  });
}
