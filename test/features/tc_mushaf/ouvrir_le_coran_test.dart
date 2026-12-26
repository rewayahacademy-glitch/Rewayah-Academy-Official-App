// La carte du chemin ouvre le Coran a la page d'une sourate : elle y reste, et la
// derniere page lue est a un geste. Chez l'eleve, le Coran attend parfois deja
// derriere un autre onglet : y revenir, c'est l'ouvrir de nouveau. Une page lente
// a venir se garde quand elle est la, pas avant.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show Consumer, ProviderScope, WidgetRef;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart' show InterfaceMode;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/carnet_lecture.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/tc_coran/corpus_service_coran.dart';
import 'package:rewayah_academy/core/tc_coran/etat_lecture_coran.dart';
import 'package:rewayah_academy/core/tc_coran/layout_lignes_indisponible.dart';
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart'
    show PageCorpus, VersetCorpus;
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/cartes_eleve/ouvrir_coran.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';

import '../../capture/outil_capture.dart' show fixerVueCapture;
import '../../support/faux_ma_lecture.dart';
import '../../support/livres_du_site.dart';
import '../../teaching_core/c/faux/faux_corpus_coran.dart';
import '../../teaching_core/c/goldens/corpus_reference.dart';

final CorpusReference _corpus = CorpusReference.charger();

/// Le compte, et ce que la personne y a lu.
late FauxMaLecture _compte;

PlaceLecture _place(int page, Duration age) {
  final VersetCorpus premier = _corpus.page(page).versets.first;
  return PlaceLecture(
    ressource: ressourceCoran,
    le: DateTime.now().toUtc().subtract(age),
    sourate: premier.sourate,
    verset: premier.numero,
    page: page,
    zoom: 1,
  );
}

/// Elle a lu jusqu'a [page] sur un autre appareil.
void _ailleurs(int page, {Duration age = Duration.zero}) => _compte.moi =
    LectureDe(places: placesDe(<PlaceLecture>[_place(page, age)]));

int? get _gardee => _compte.moi.places[ressourceCoran]?.page;

/// Un corpus dont certaines pages se font attendre.
class _CorpusLent extends FauxCorpusCoran {
  _CorpusLent() : super(_corpus);

  @override
  Future<PageCorpus?> page(int numeroPage) async {
    await _lentes[numeroPage]?.future;
    return super.page(numeroPage);
  }
}

final Map<int, Completer<void>> _lentes = <int, Completer<void>>{};

/// L'accueil de l'eleve et le Coran, chacun dans son onglet, comme dans
/// l'application ; l'onglet quitte reste monte.
GoRouter _application(String adresse) => GoRouter(
  initialLocation: adresse,
  routes: <RouteBase>[
    StatefulShellRoute.indexedStack(
      builder:
          (BuildContext _, GoRouterState _, StatefulNavigationShell onglets) =>
              Column(
                children: <Widget>[
                  Expanded(child: onglets),
                  TextButton(
                    onPressed: () => onglets.goBranch(0),
                    child: const Text('accueil'),
                  ),
                ],
              ),
      branches: <StatefulShellBranch>[
        StatefulShellBranch(
          routes: <RouteBase>[
            GoRoute(
              path: '/',
              builder: (BuildContext _, GoRouterState _) => Consumer(
                builder: (BuildContext context, WidgetRef ref, Widget? _) =>
                    Column(
                      children: <Widget>[
                        TextButton(
                          onPressed: () => ouvrirCoranALaPage(context, ref, 5),
                          child: const Text('le chemin, page 5'),
                        ),
                        TextButton(
                          onPressed: () => context.go(Routes.eleveCoran),
                          child: const Text('reprendre'),
                        ),
                      ],
                    ),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: <RouteBase>[
            GoRoute(
              path: Routes.eleveCoran,
              builder: (BuildContext _, GoRouterState _) =>
                  const MushafPage(pourEleve: true),
            ),
          ],
        ),
      ],
    ),
  ],
);

Future<void> _lancer(
  WidgetTester tester, {
  String adresse = '/',
  StockagePreferencesMemoire? appareil,
}) async {
  fixerVueCapture(tester, const Size(390, 844), 1);
  final GoRouter routeur = _application(adresse);
  addTearDown(routeur.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...lecteurConnecte(
          compte: _compte,
          appareil: appareil ?? StockagePreferencesMemoire(),
        ),
        portCorpusCoranProvider.overrideWithValue(_CorpusLent()),
        portLayoutMushafProvider.overrideWithValue(
          const LayoutLignesIndisponible(),
        ),
      ],
      child: TranslationProvider(
        child: MaterialApp.router(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          routerConfig: routeur,
        ),
      ),
    ),
  );
  if (adresse == '/') {
    // L'accueil a lu le carnet, comme sa carte « Reprendre ».
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
        .listen(carnetLectureProvider, (_, _) {});
  }
  await _laisser(tester);
}

Future<void> _laisser(
  WidgetTester tester, [
  Duration temps = const Duration(milliseconds: 600),
]) async {
  await tester.pump(temps);
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Future<void> _toucher(WidgetTester tester, String quoi) async {
  await tester.tap(find.text(quoi));
  await _laisser(tester);
}

Future<void> _tourner(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('nav-suivant')));
  await _laisser(tester);
}

const Duration _longtemps = Duration(seconds: 12);

int _montree(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(MushafPage, skipOffstage: false)),
).read(lectureCoranProvider).page;

Finder _revenir(int page) =>
    find.text(t.salle.coranEleve.revenirPage(page: page)).hitTestable();

void main() {
  servirLeTexteDuCoran();
  setUp(() {
    _compte = FauxMaLecture();
    _lentes.clear();
  });

  testWidgets('le Coran s ouvre a la page demandee et y reste ; la derniere '
      'page lue est a un geste, et rien ne s ecrit', (
    WidgetTester tester,
  ) async {
    _ailleurs(3, age: const Duration(days: 1));
    await _lancer(tester);
    await _toucher(tester, 'le chemin, page 5');
    expect(_montree(tester), 5);
    expect(_revenir(3), findsOneWidget);
    await _laisser(tester, _longtemps);
    await _toucher(tester, 'accueil');
    await _laisser(tester, _longtemps);
    expect(_montree(tester), 5);
    expect(_compte.envois, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('choisir dans « Aller a » la page ou l on est deja, c est dire '
      'qu on en est la', (WidgetTester tester) async {
    _ailleurs(5, age: const Duration(hours: 1));
    final Completer<void> attente = _compte.attente = Completer<void>();
    await _lancer(tester);
    await _toucher(tester, 'reprendre');
    await _tourner(tester);
    attente.complete();
    await _laisser(tester, _longtemps);
    expect((_montree(tester), _gardee), (2, 5));
    await tester.tap(find.byTooltip(t.tc.coran.navigation.ouvrir));
    await _laisser(tester);
    await tester.tap(find.textContaining(_corpus.sourates[1].nom).last);
    await _laisser(tester, _longtemps);
    expect((_montree(tester), _gardee), (2, 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('la taille du texte voyage avec la place, meme quand le compte '
      'repond tard', (WidgetTester tester) async {
    final PlaceLecture place = _place(3, const Duration(days: 1));
    _compte.moi = LectureDe(
      places: placesDe(<PlaceLecture>[
        PlaceLecture(
          ressource: ressourceCoran,
          le: place.le,
          sourate: place.sourate,
          verset: place.verset,
          page: 3,
          zoom: 1.4,
        ),
      ]),
    );
    final Completer<void> attente = _compte.attente = Completer<void>();
    await _lancer(tester);
    await _toucher(tester, 'reprendre');
    attente.complete();
    await _laisser(tester);
    expect(_montree(tester), 3);
    expect(
      ProviderScope.containerOf(tester.element(find.byType(MushafPage)))
          .read(lectureCoranProvider)
          .zoomLocal,
      1.4,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('la page tournee a partir de la se garde', (
    WidgetTester tester,
  ) async {
    _ailleurs(3, age: const Duration(days: 1));
    await _lancer(tester);
    await _toucher(tester, 'le chemin, page 5');
    await _tourner(tester);
    await _laisser(tester, _longtemps);
    expect(_gardee, 6);
    expect(tester.takeException(), isNull);
  });

  testWidgets('le compte repond tard : la page demandee reste, la derniere lue '
      'se propose', (WidgetTester tester) async {
    _ailleurs(3, age: const Duration(days: 1));
    final Completer<void> attente = _compte.attente = Completer<void>();
    await _lancer(tester);
    await _toucher(tester, 'le chemin, page 5');
    await _laisser(tester, const Duration(seconds: 3));
    expect(_revenir(3), findsNothing);
    _compte.attente = null;
    attente.complete();
    await _laisser(tester);
    expect(_montree(tester), 5);
    expect(_revenir(3), findsOneWidget);
    await _laisser(tester, _longtemps);
    expect(_compte.envois, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('le Coran attendait derriere l accueil : la page demandee reste, '
      'celle ou l on en etait est a un geste', (WidgetTester tester) async {
    _ailleurs(3, age: const Duration(days: 1));
    await _lancer(tester);
    await _toucher(tester, 'reprendre');
    expect(_montree(tester), 3);
    expect(_revenir(1), findsOneWidget);
    await _tourner(tester);
    await _toucher(tester, 'accueil');
    expect(_gardee, 4, reason: 'la page tournee se garde en partant');

    await _toucher(tester, 'le chemin, page 5');
    expect(_montree(tester), 5);
    expect(_revenir(4), findsOneWidget);
    final int envois = _compte.envois.length;
    await _laisser(tester, _longtemps);
    expect(_montree(tester), 5);
    expect(_compte.envois, hasLength(envois));

    // Et la suivante, sans page demandee, va ou l'on en est.
    await _toucher(tester, 'accueil');
    _ailleurs(6);
    await _toucher(tester, 'reprendre');
    expect(_montree(tester), 6);
    expect(_revenir(5), findsOneWidget);
    await _laisser(tester, _longtemps);
    expect(_gardee, 6);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'elle a lu plus loin sur la tablette pendant qu il attendait : la '
    'page demandee reste, celle de la tablette est a un geste',
    (WidgetTester tester) async {
      _ailleurs(3, age: const Duration(days: 1));
      await _lancer(tester);
      await _toucher(tester, 'reprendre');
      await _toucher(tester, 'accueil');
      _ailleurs(6);
      await _toucher(tester, 'le chemin, page 5');
      expect(_montree(tester), 5);
      expect(_revenir(6), findsOneWidget);
      await tester.tap(_revenir(6));
      await _laisser(tester, _longtemps);
      expect(_montree(tester), 6);
      expect(_gardee, 6);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'l application s ouvre sur le Coran : la page que l appareil garde, '
    'sans attendre le compte',
    (WidgetTester tester) async {
      final PlaceLecture place = _place(3, const Duration(days: 1));
      _compte.moi = LectureDe(places: placesDe(<PlaceLecture>[place]));
      final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
      await carnetSurAppareil(
        appareil,
        LectureDe(places: placesDe(<PlaceLecture>[place])),
      );
      final Completer<void> attente = _compte.attente = Completer<void>();
      await _lancer(tester, adresse: Routes.eleveCoran, appareil: appareil);
      expect(_montree(tester), 3);
      attente.complete();
      await _laisser(tester);
      // Il dit la meme : rien ne bouge, et le debut reste a un geste.
      expect(_montree(tester), 3);
      expect(_revenir(1), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('l application s ouvre sur le Coran, puis le compte dit que la '
      'tablette est allee plus loin : personne n a tourne de page, on y va', (
    WidgetTester tester,
  ) async {
    _ailleurs(5, age: const Duration(hours: 1));
    final StockagePreferencesMemoire appareil = StockagePreferencesMemoire();
    await carnetSurAppareil(
      appareil,
      LectureDe(
        places: placesDe(<PlaceLecture>[_place(3, const Duration(days: 1))]),
      ),
    );
    final Completer<void> attente = _compte.attente = Completer<void>();
    await _lancer(tester, adresse: Routes.eleveCoran, appareil: appareil);
    expect(_montree(tester), 3);
    attente.complete();
    await _laisser(tester);
    expect(_montree(tester), 5);
    expect(_revenir(3), findsOneWidget);
    await _laisser(tester, _longtemps);
    expect(_compte.envois, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'la page tournee se fait attendre : elle se garde une fois la, et '
    'une autre jamais',
    (WidgetTester tester) async {
      _ailleurs(3, age: const Duration(days: 1));
      // La 5 est preparee d'avance : c'est la 6 qui se fait attendre.
      _lentes[6] = Completer<void>();
      await _lancer(tester);
      await _toucher(tester, 'reprendre');
      await _tourner(tester);
      await _tourner(tester);
      await _tourner(tester);
      expect(_montree(tester), 6);
      await _laisser(tester, _longtemps);
      expect(_gardee, 3, reason: 'on ne l a pas encore vue');
      _lentes[6]!.complete();
      await _laisser(tester);
      expect(_gardee, 3, reason: 'elle vient d arriver');
      await _laisser(tester, _longtemps);
      expect(_gardee, 6);
      expect(tester.takeException(), isNull);
    },
  );
}
