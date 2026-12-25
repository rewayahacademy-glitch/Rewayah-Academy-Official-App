// MOUSHAF-2312 : la feuille « Aller a » sur le vrai texte : elle s'ouvre sur la
// sourate lue, la recherche mene au verset, un texte illisible n'est pas « aucun
// resultat », et ouvrir ne pose jamais de marque-page.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/corpus_tanzil.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/coran/sommaire_sourates.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart';
import 'package:rewayah_academy/core/tc_coran/corpus_service_coran.dart';
import 'package:rewayah_academy/core/tc_coran/etat_lecture_coran.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/tc_coran/port_corpus_coran.dart';
import 'package:rewayah_academy/core/tc_coran/signets_mushaf.dart';
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/salle_enseignant/panneau_enseignant.dart';
import 'package:rewayah_academy/features/tc_mushaf/mushaf_page.dart';
import 'package:rewayah_academy/features/tc_mushaf/navigation_coran_feuille.dart';
import 'package:rewayah_academy/features/tc_mushaf/preferences_mushaf.dart';

import '../../capture/outil_capture.dart';
import '../../support/livres_du_site.dart';
import '../../support/mushaf_15l.dart';
import '../../teaching_core/c/faux/faux_corpus_coran.dart'
    show FauxNavigationCoran;

final ServiceCoran _service = ServiceCoranLivres(
  corpus: CorpusTanzil(chargeur: ChargeurLivres(depot: DepotLivresMemoire())),
  client: () => throw StateError('aucune requete en base'),
);
final PortCorpusCoran _corpus = CorpusDepuisServiceCoran(_service);

class _Navigation extends FauxNavigationCoran {
  bool enPanne = false;
  final List<String> demandes = <String>[];

  @override
  Future<List<ResultatRechercheCoran>> rechercheRapide(String requete) {
    demandes.add(requete);
    return enPanne
        ? Future<List<ResultatRechercheCoran>>.error(
            const EchecCorpusCoran('illisible'),
          )
        : _corpus.rechercher(requete);
  }
}

class _HorsLigne implements PortSignets {
  const _HorsLigne();

  @override
  Future<List<GesteSignet>?> echanger(List<GesteSignet> gestes) =>
      Future<List<GesteSignet>?>.error(StateError('hors ligne'));
}

late _Navigation _navigation;

Future<void> _monter(WidgetTester tester, {int page = 400}) async {
  fixerVueCapture(tester, const Size(390, 844), 1);
  _navigation = _Navigation();
  await tester.runAsync(() => _corpus.rechercher('قل هو الله أحد'));
  await tester.pumpWidget(
    hoteCapture(
      const MushafPage(),
      surcharges: <Override>[
        ...surchargesMadina15(page: page),
        serviceCoranProvider.overrideWithValue(_service),
        portNavigationCoranProvider.overrideWithValue(_navigation),
      ],
    ),
  );
  await stabiliser(tester);
}

Future<void> _ouvrir(WidgetTester tester) async {
  await tester.tap(find.byKey(MushafPage.menuKey));
  await stabiliser(tester);
}

Future<void> _taper(WidgetTester tester, String texte) async {
  await tester.enterText(find.byType(TextField), texte);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  // Une recherche approchante rend la main a l'ecran plusieurs fois : on
  // attend sa fin, jamais un nombre fixe de tours.
  await stabiliser(tester);
  for (int i = 0; i < 60 && find.byType(Skeleton).evaluate().isNotEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await stabiliser(tester);
  }
  expect(find.byType(Skeleton), findsNothing);
}

ProviderContainer _lecteurs(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MushafPage)));

void main() {
  servirLeTexteDuCoran();
  setUpAll(chargerPolicesDuDepot);
  // L'index des sons est garde d'un test a l'autre : construit ici, il n'est
  // pas accroche a l'horloge simulee du premier test qui cherche.
  setUpAll(() => _corpus.rechercher('mohamed'));
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('la table s ouvre sur la sourate lue, marquee', (
    WidgetTester tester,
  ) async {
    await _monter(tester);
    await _ouvrir(tester);
    // Page 400 : Al-Ankabout (29), a l'ecran sans defiler ; Al-Fatiha est plus
    // haut.
    expect(find.byKey(SommaireSourates.cleLigne(29)).hitTestable(), findsOne);
    expect(
      find.text(t.tc.coran.sommaire.ici(page: '400')).hitTestable(),
      findsOne,
    );
    expect(
      find.byKey(SommaireSourates.cleLigne(1)).hitTestable(),
      findsNothing,
    );
    // Les onglets restent sous la main.
    expect(
      find.byKey(FeuilleNavigationCoran.ongletsKey).hitTestable(),
      findsOne,
    );
    // Regarder n'ecrit rien.
    expect(
      _lecteurs(tester).read(preferencesMushafProvider).marquePages,
      isEmpty,
    );
  });

  testWidgets('la croix ferme la feuille', (WidgetTester tester) async {
    await _monter(tester);
    await _ouvrir(tester);
    await tester.tap(find.byKey(AppBottomSheet.cleFermer));
    await stabiliser(tester);
    expect(find.byType(FeuilleNavigationCoran), findsNothing);
    expect(_lecteurs(tester).read(lectureCoranProvider).page, 400);
  });

  testWidgets('chercher un verset, le toucher : sa page, le verset surligne un '
      'instant', (WidgetTester tester) async {
    await _monter(tester);
    await _ouvrir(tester);
    await _taper(tester, 'الله الصمد');
    expect(find.text('Al-Ikhlâs · \u2068112:2\u2069'), findsOne);
    await tester.tap(find.byKey(FeuilleNavigationCoran.cleResultat('112:2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(_lecteurs(tester).read(lectureCoranProvider).page, 604);
    expect(_lecteurs(tester).read(versetChoisiMushafProvider), '112:2');
    await tester.pump(const Duration(seconds: 5));
    expect(_lecteurs(tester).read(versetChoisiMushafProvider), isNull);
  });

  testWidgets('la recherche attend la fin de la frappe', (
    WidgetTester tester,
  ) async {
    await _monter(tester);
    await _ouvrir(tester);
    for (final String debut in <String>['ا', 'ال', 'الص', 'الصلا']) {
      await tester.enterText(find.byType(TextField), debut);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await _taper(tester, 'الصلاة');
    expect(_navigation.demandes, <String>['الصلاة']);
  });

  testWidgets('beaucoup de versets : le nombre, vingt d abord, puis la suite', (
    WidgetTester tester,
  ) async {
    await _monter(tester);
    await _ouvrir(tester);
    await _taper(tester, 'الصلاة');
    expect(find.byKey(FeuilleNavigationCoran.nombreKey), findsOne);
    final Finder suite = find.byKey(FeuilleNavigationCoran.suiteKey);
    final Finder resultats = find.byWidgetPredicate(
      (Widget w) => switch (w.key) {
        ValueKey<String>(:final String value) => value.startsWith(
          'mushaf-resultat-',
        ),
        _ => false,
      },
    );
    expect(resultats, findsNWidgets(20));
    await tester.ensureVisible(suite);
    await stabiliser(tester);
    await tester.tap(suite);
    await stabiliser(tester);
    expect(resultats, findsNWidgets(40));
  });

  testWidgets('un texte illisible se dit, et se reessaie', (
    WidgetTester tester,
  ) async {
    await _monter(tester);
    await _ouvrir(tester);
    _navigation.enPanne = true;
    await _taper(tester, 'الصلاة');
    expect(find.text(t.tc.coran.navigation.echec), findsOne);
    expect(find.text(t.tc.coran.navigation.aucunResultat), findsNothing);
    _navigation.enPanne = false;
    await tester.tap(find.text(t.commun.reessayer));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await stabiliser(tester);
    expect(find.byKey(FeuilleNavigationCoran.nombreKey), findsOne);
  });

  testWidgets('aucun verset ne contient le mot : la feuille le dit avant de '
      'montrer les plus proches', (WidgetTester tester) async {
    await _monter(tester);
    await _ouvrir(tester);
    await _taper(tester, 'مدرسة');
    expect(find.text(t.tc.coran.navigation.prochesMot), findsOne);
    expect(find.text(t.tc.coran.navigation.versetsTrouves(n: 3)), findsNothing);
  });

  testWidgets('un seul verset proche : son groupe porte son nom', (
    WidgetTester tester,
  ) async {
    await _monter(tester);
    await _ouvrir(tester);
    await _taper(tester, 'سلمان');
    expect(find.text(t.tc.coran.navigation.prochesMot), findsOne);
    expect(find.byKey(FeuilleNavigationCoran.nombreKey), findsNothing);
  });

  testWidgets('en lettres latines, seulement des proches : aucun verset ne '
      'contient ce mot', (WidgetTester tester) async {
    await _monter(tester);
    await _ouvrir(tester);
    await _taper(tester, 'mohamed');
    expect(find.text(t.tc.coran.navigation.prochesMot), findsOne);
    expect(find.text(t.tc.coran.navigation.versetTrouve), findsNothing);
  });

  testWidgets(
    'une autre saisie : les resultats de la precedente ne restent pas '
    'touchables',
    (WidgetTester tester) async {
      await _monter(tester);
      await _ouvrir(tester);
      await _taper(tester, 'الله الصمد');
      final Finder ancien = find.byKey(
        FeuilleNavigationCoran.cleResultat('112:2'),
      );
      expect(ancien, findsOne);
      await tester.enterText(find.byType(TextField), 'قل أعوذ برب الناس');
      await tester.pump();
      expect(ancien, findsNothing);
      expect(find.byType(Skeleton), findsOne);
      await _taper(tester, 'قل أعوذ برب الناس');
      expect(find.byKey(FeuilleNavigationCoran.cleResultat('114:1')), findsOne);
    },
  );

  testWidgets('trouves d abord, puis « Versets proches »', (
    WidgetTester tester,
  ) async {
    await _monter(tester);
    await _ouvrir(tester);
    await _taper(tester, 'qoul houwa allah');
    final Finder groupe = find.text(t.tc.coran.navigation.versetsProches);
    expect(groupe, findsOne);
    expect(find.text(t.tc.coran.navigation.versetTrouve), findsOne);
    double haut(String lieu) => tester
        .getTopLeft(find.byKey(FeuilleNavigationCoran.cleResultat(lieu)))
        .dy;
    expect(haut('112:1'), lessThan(tester.getTopLeft(groupe).dy));
    expect(haut('3:154'), greaterThan(tester.getTopLeft(groupe).dy));
  });

  testWidgets('« sourate 200 » : le Coran en compte 114', (
    WidgetTester tester,
  ) async {
    await _monter(tester);
    await _ouvrir(tester);
    await _taper(tester, 'sourate 200');
    expect(find.text(t.tc.coran.navigation.sourateHorsBornes), findsOne);
  });

  testWidgets('hors ligne : rien sous une liste vide ; un signet pas encore '
      'envoye le dit', (WidgetTester tester) async {
    fixerVueCapture(tester, const Size(390, 844), 1);
    await tester.pumpWidget(
      hoteCapture(
        const MushafPage(),
        surcharges: <Override>[
          ...surchargesMadina15(page: 400),
          serviceCoranProvider.overrideWithValue(_service),
          portNavigationCoranProvider.overrideWithValue(_Navigation()),
          portSignetsProvider.overrideWithValue(const _HorsLigne()),
        ],
      ),
    );
    await stabiliser(tester);
    await _ouvrir(tester);
    await tester.tap(find.text(t.tc.coran.navigation.onglets.marquePages));
    await stabiliser(tester);
    expect(find.text(t.tc.coran.marquePages.vide), findsOne);
    expect(find.text(t.tc.coran.marquePages.surAppareil), findsNothing);
    expect(find.text(t.tc.coran.marquePages.dansLeCompte), findsNothing);
    _lecteurs(tester)
        .read(preferencesMushafProvider.notifier)
        .basculer(const MarquePageMushaf(page: 400));
    await stabiliser(tester);
    expect(find.text(t.tc.coran.marquePages.surAppareil), findsOne);
  });

  testWidgets('la salle : une page illisible : rien n est choisi, et un avis '
      'le dit', (WidgetTester tester) async {
    fixerVueCapture(tester, const Size(390, 844), 1);
    bool rendu = false;
    ({int sourate, int verset})? choix;
    late ProviderContainer lecteurs;
    await tester.pumpWidget(
      hoteCapture(
        Scaffold(
          body: Builder(
            builder: (BuildContext c) {
              lecteurs = ProviderScope.containerOf(c);
              return TextButton(
                onPressed: () async {
                  choix = await choisirVersetCoran(c, pageEnCours: 400);
                  rendu = true;
                },
                child: const Text('Ouvrir'),
              );
            },
          ),
        ),
        surcharges: <Override>[
          serviceCoranProvider.overrideWithValue(_service),
          portNavigationCoranProvider.overrideWithValue(_Navigation()),
          pageCoranProvider.overrideWith(
            (Ref _, int n) => Future<PageCoran?>.error(StateError('illisible')),
          ),
        ],
      ),
    );
    await tester.tap(find.text('Ouvrir'));
    await stabiliser(tester);
    await _taper(tester, 'page 50');
    await tester.tap(find.byKey(FeuilleNavigationCoran.cleResultat('page 50')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    // Riverpod relance d'abord une lecture en echec.
    for (int i = 0; i < 200 && !rendu; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(rendu, isTrue);
    expect(choix, isNull);
    expect(
      lecteurs.read(avisEphemereProvider),
      t.tc.coran.navigation.endroitIllisible,
    );
  });

  testWidgets('« 18 » : la sourate et la page, deux lignes distinctes', (
    WidgetTester tester,
  ) async {
    await _monter(tester);
    await _ouvrir(tester);
    await _taper(tester, '18');
    for (final String lieu in const <String>['18', 'page 18']) {
      expect(find.byKey(FeuilleNavigationCoran.cleResultat(lieu)), findsOne);
    }
    expect(find.text('18. Al-Kahf'), findsOne);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(FeuilleNavigationCoran.cleResultat('page 18')));
    await stabiliser(tester);
    expect(_lecteurs(tester).read(lectureCoranProvider).page, 18);
  });

  testWidgets('la salle : une page choisie rend son premier verset', (
    WidgetTester tester,
  ) async {
    fixerVueCapture(tester, const Size(390, 844), 1);
    ({int sourate, int verset})? choix;
    await tester.pumpWidget(
      hoteCapture(
        Scaffold(
          body: Builder(
            builder: (BuildContext c) => TextButton(
              onPressed: () async =>
                  choix = await choisirVersetCoran(c, pageEnCours: 400),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
        surcharges: <Override>[
          serviceCoranProvider.overrideWithValue(_service),
          portNavigationCoranProvider.overrideWithValue(_Navigation()),
        ],
      ),
    );
    await tester.tap(find.text('Ouvrir'));
    await stabiliser(tester);
    await _taper(tester, 'page 50');
    await tester.tap(find.byKey(FeuilleNavigationCoran.cleResultat('page 50')));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await stabiliser(tester);
    expect(choix, (sourate: 3, verset: 1));
  });
}
