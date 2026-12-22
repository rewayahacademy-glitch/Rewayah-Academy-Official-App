// Lot ouverture rapide : un ecran differe montre la zone vide pendant le
// chargement de son morceau, puis l'ecran ; la phrase du chargement prolonge
// apres 8 s ; un morceau deja charge se construit des la premiere image.
//
// Un echec ne se dit « hors ligne » que hors ligne ; en ligne, « Reessayer »
// puis « Recharger » ; un morceau d'une autre version (deploiement) : «
// Recharger » d'emblee ; le retour du reseau relance seul l'ecran.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/page_differee.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/version/bandeau_nouvelle_version.dart';
import 'package:rewayah_academy/core/version/nouvelle_version.dart';
import 'package:rewayah_academy/core/video/garde_fermeture.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';

import '../support/hote_theme.dart';

const Key _ecran = ValueKey<String>('ecran-differe');

Widget _page(
  String cle,
  Future<void> Function() charger, {
  VoidCallback? recharger,
  VoidCallback? mettreAJour,
  bool Function()? enSeance,
  bool seanceParDefaut = false,
  Stream<bool>? reseau,
  List<String?>? versions,
}) => hoteTheme(
  // Comme `app.dart` (MiseAJourSilencieuse) : la surveillance de la version
  // tourne des l'ouverture, et lit la version du demarrage.
  Consumer(
    builder: (BuildContext _, WidgetRef ref, Widget? enfant) {
      if (versions != null) ref.watch(nouvelleVersionProvider);
      return enfant!;
    },
    child: PageDifferee(
      cle: cle,
      charger: charger,
      construire: () => const SizedBox(key: _ecran),
      recharger: recharger ?? () {},
      mettreAJour: mettreAJour ?? () {},
      enSeance: seanceParDefaut ? null : (enSeance ?? () => false),
    ),
  ),
  defilant: false,
  surcharges: <Override>[
    if (reseau != null) horsLigneProvider.overrideWith((Ref _) => reseau),
    // CHARGEMENT : les versions servies, lues dans l'ordre (la premiere au
    // demarrage), la derniere ensuite.
    if (versions != null) ...<Override>[
      surveillanceVersionActiveProvider.overrideWithValue(true),
      lecteurVersionProvider.overrideWithValue(() async {
        final String? v = versions.first;
        if (versions.length > 1) versions.removeAt(0);
        return v;
      }),
    ],
  ],
);

/// Le refus de dart2js quand le fichier recu n'est pas le bon (deploiement).
const String _refusDart2js =
    'DeferredLoadException: Loading main.dart.js_38.part.js failed: '
    'Success callback invoked but parts main.dart.js_38.part.js not loaded.';

Finder _etat(NatureEtat nature) => find.byWidgetPredicate(
  (Widget w) => w is EtatSysteme && w.nature == nature,
);

void main() {
  testWidgets('zone vide pendant le chargement, puis l ecran', (
    WidgetTester tester,
  ) async {
    final Completer<void> chargement = Completer<void>();
    await tester.pumpWidget(_page('essai-a', () => chargement.future));
    expect(find.byKey(_ecran), findsNothing);
    expect(find.byType(EtatSysteme), findsNothing);
    chargement.complete();
    await tester.pump();
    expect(find.byKey(_ecran), findsOneWidget);
    expect(PageDifferee.estCharge('essai-a'), isTrue);
  });

  testWidgets('deja charge : l ecran des la premiere image', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_page('essai-b', () async {}));
    await tester.pump();
    var appels = 0;
    await tester.pumpWidget(
      _page('essai-b', () async {
        appels++;
      }),
    );
    expect(find.byKey(_ecran), findsOneWidget);
    expect(appels, 0);
  });

  testWidgets('en ligne, un echec ne dit jamais hors ligne : Reessayer '
      'relance', (WidgetTester tester) async {
    var appels = 0;
    await tester.pumpWidget(
      _page('essai-c', () async {
        appels++;
        if (appels == 1) {
          throw StateError('reseau coupe');
        }
      }),
    );
    await tester.pump();
    expect(_etat(NatureEtat.horsLigne), findsNothing);
    expect(find.text(t.commun.etats.recharge1.ouvertureTitre), findsOneWidget);
    await tester.tap(find.text(t.commun.etats.actions.reessayer));
    await tester.pump();
    await tester.pump();
    expect(appels, 2);
    expect(find.byKey(_ecran), findsOneWidget);
  });

  testWidgets('en ligne, un second echec : Recharger, qui recharge la page', (
    WidgetTester tester,
  ) async {
    var rechargements = 0;
    await tester.pumpWidget(
      _page(
        'essai-e',
        () async => throw StateError('interrompu'),
        recharger: () => rechargements++,
      ),
    );
    await tester.pump();
    await tester.tap(find.text(t.commun.etats.actions.reessayer));
    await tester.pump();
    await tester.pump();
    expect(find.text(t.commun.etats.recharge1.repetePhrase), findsOneWidget);
    await tester.tap(find.text(t.miseAJour.recharger));
    expect(rechargements, 1);
  });

  // Apres un deploiement, l'ecran d'une version retiree met la page a jour
  // seule, a la meme adresse ; plus de grand bouton.
  testWidgets('apres un deploiement, hors seance : la mise a jour part '
      'seule, une fois, sans bouton ni avis', (WidgetTester tester) async {
    var rechargements = 0;
    var misesAJour = 0;
    var appels = 0;
    await tester.pumpWidget(
      _page(
        'essai-f',
        () async {
          appels++;
          // Apres la lecture de la version du demarrage.
          await Future<void>.delayed(Duration.zero);
          throw Exception(_refusDart2js);
        },
        recharger: () => rechargements++,
        mettreAJour: () => misesAJour++,
        versions: <String?>['0.2.0+1#"a"', '0.2.0+1#"b"'],
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(misesAJour, 1);
    expect(rechargements, 0);
    expect(_etat(NatureEtat.horsLigne), findsNothing);
    expect(find.byType(EtatSysteme), findsNothing);
    expect(find.text(t.miseAJour.prete), findsNothing);
    expect(find.text(t.miseAJour.recharger), findsNothing);
    expect(appels, 1, reason: 'Reessayer rejouerait le meme refus');
  });

  testWidgets('apres un deploiement, en seance : rien ne se recharge, une '
      'ligne en haut le dit ; la mise a jour part a la fin de la seance', (
    WidgetTester tester,
  ) async {
    final StreamController<bool> appel = StreamController<bool>();
    addTearDown(() async {
      GardeFermeture.remettre();
      await appel.close();
    });
    GardeFermeture.suivre(appel.stream, initial: true);
    var misesAJour = 0;
    await tester.pumpWidget(
      _page(
        'essai-f3',
        () async {
          await Future<void>.delayed(Duration.zero);
          throw Exception(_refusDart2js);
        },
        mettreAJour: () => misesAJour++,
        enSeance: () => GardeFermeture.armee,
        versions: <String?>['0.2.0+1#"a"', '0.2.0+1#"b"'],
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final ProviderContainer conteneur = ProviderScope.containerOf(
      tester.element(find.byType(PageDifferee)),
    );
    // L'echo, en haut (avis court).
    expect(conteneur.read(avisEphemereProvider), t.miseAJour.apresSeance);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(misesAJour, 0, reason: 'la seance reste intacte');
    expect(find.text(t.miseAJour.recharger), findsNothing);
    // L'appel finit : la page se met a jour seule.
    appel.add(false);
    await tester.pump();
    await tester.pump();
    expect(misesAJour, 1);
  });

  testWidgets('la salle qui ne se charge pas (nouvelle version) se recharge : '
      'aucun appel ni cahier ouverts, l\'adresse ne retient rien', (
    WidgetTester tester,
  ) async {
    expect(seanceEnCoursAilleurs(), isFalse);
    var misesAJour = 0;
    await tester.pumpWidget(
      _page(
        'essai-salle',
        () async {
          await Future<void>.delayed(Duration.zero);
          throw Exception(_refusDart2js);
        },
        mettreAJour: () => misesAJour++,
        seanceParDefaut: true,
        versions: <String?>['0.2.0+1#"a"', '0.2.0+1#"b"'],
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(misesAJour, 1, reason: 'jamais un ecran vide devant la salle');
  });

  testWidgets('« not loaded » sans nouvelle version servie : jamais '
      '« nouvelle version », un echec ordinaire avec Recharger', (
    WidgetTester tester,
  ) async {
    // CHARGEMENT : « Nouvelle mise a jour » seulement si une nouvelle version
    // est reellement detectee.
    var rechargements = 0;
    await tester.pumpWidget(
      _page(
        'essai-f2',
        () async {
          await Future<void>.delayed(Duration.zero);
          throw Exception(_refusDart2js);
        },
        recharger: () => rechargements++,
        versions: <String?>['0.2.0+1#"a"'],
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text(t.miseAJour.prete), findsNothing);
    expect(_etat(NatureEtat.horsLigne), findsNothing);
    await tester.tap(find.text(t.miseAJour.recharger));
    expect(rechargements, 1);
  });

  testWidgets('hors ligne : hors ligne, puis l ecran revient seul au retour '
      'du reseau', (WidgetTester tester) async {
    final StreamController<bool> reseau = StreamController<bool>();
    addTearDown(reseau.close);
    var appels = 0;
    await tester.pumpWidget(
      _page('essai-g', () async {
        appels++;
        if (appels == 1) {
          throw StateError('reseau coupe');
        }
      }, reseau: reseau.stream),
    );
    reseau.add(true);
    await tester.pump();
    await tester.pump();
    expect(_etat(NatureEtat.horsLigne), findsOneWidget);
    reseau.add(false);
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(appels, 2);
    expect(find.byKey(_ecran), findsOneWidget);
  });

  group('classerEchecMorceau', () {
    test('hors ligne prime', () {
      expect(
        classerEchecMorceau(
          Exception(_refusDart2js),
          horsLigne: true,
          echecsEnLigne: 0,
        ),
        EchecMorceau.horsLigne,
      );
    });
    test('« not loaded » : une autre version', () {
      expect(
        classerEchecMorceau(
          Exception(_refusDart2js),
          horsLigne: false,
          echecsEnLigne: 1,
        ),
        EchecMorceau.versionChangee,
      );
    });
    test('en ligne : ouverture, puis repete', () {
      final Object coupure = StateError('js-failure-wrapper');
      expect(
        classerEchecMorceau(coupure, horsLigne: false, echecsEnLigne: 1),
        EchecMorceau.ouverture,
      );
      expect(
        classerEchecMorceau(coupure, horsLigne: false, echecsEnLigne: 2),
        EchecMorceau.repete,
      );
    });
  });

  testWidgets('chargement long : la phrase du chargement prolonge', (
    WidgetTester tester,
  ) async {
    final Completer<void> chargement = Completer<void>();
    await tester.pumpWidget(_page('essai-d', () => chargement.future));
    await tester.pump(AppDelais.chargementProlonge);
    await tester.pump();
    expect(_etat(NatureEtat.chargementProlonge), findsOneWidget);
    chargement.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(_ecran), findsOneWidget);
  });

  // Apres l'ouverture, au repos, chaque morceau differe se charge une fois,
  // jamais pendant une seance.
  group('prechargement des morceaux', () {
    setUp(PrechargementMorceaux.oublier);

    Widget hote({
      required List<MorceauDiffere> morceaux,
      bool Function()? enSeance,
      Listenable? ecoute,
    }) => hoteTheme(
      PrechargementMorceaux(
        morceaux: morceaux,
        actif: true,
        attente: const Duration(seconds: 2),
        enSeance: enSeance ?? () => false,
        ecoute: ecoute,
        child: const SizedBox(key: _ecran),
      ),
      defilant: false,
    );

    testWidgets('une fois apres l ouverture, chaque morceau une fois, et '
        'jamais pendant la premiere image', (WidgetTester tester) async {
      final Map<String, int> charges = <String, int>{};
      List<MorceauDiffere> morceaux() => <MorceauDiffere>[
        for (final String c in <String>['p-a', 'p-b', 'p-c'])
          (c, () async => charges[c] = (charges[c] ?? 0) + 1),
      ];
      await tester.pumpWidget(hote(morceaux: morceaux()));
      await tester.pump();
      expect(charges, isEmpty, reason: 'rien pendant l ouverture');
      await tester.pump(const Duration(seconds: 2));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(charges, <String, int>{'p-a': 1, 'p-b': 1, 'p-c': 1});
      expect(PageDifferee.estCharge('p-b'), isTrue);
      // Remonte (nouvel ecran racine) : jamais une seconde fois.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(hote(morceaux: morceaux()));
      await tester.pump(const Duration(seconds: 3));
      expect(charges, <String, int>{'p-a': 1, 'p-b': 1, 'p-c': 1});
    });

    testWidgets('sans session, rien ; connectee, la personne recoit les '
        'morceaux de son espace, puis ceux du suivant', (
      WidgetTester tester,
    ) async {
      final List<String> charges = <String>[];
      List<MorceauDiffere> morceaux(List<String> cles) => <MorceauDiffere>[
        for (final String c in cles) (c, () async => charges.add(c)),
      ];
      Future<void> attendre() async {
        await tester.pump(const Duration(seconds: 2));
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      await tester.pumpWidget(hote(morceaux: morceaux(<String>[])));
      await attendre();
      expect(charges, isEmpty);
      await tester.pumpWidget(hote(morceaux: morceaux(<String>['r-a'])));
      await tester.pump(const Duration(milliseconds: 50));
      expect(charges, isEmpty, reason: 'le nouvel accueil passe avant');
      await attendre();
      expect(charges, <String>['r-a']);
      await tester.pumpWidget(hote(morceaux: morceaux(<String>['r-a', 'r-b'])));
      await attendre();
      expect(charges, <String>['r-a', 'r-b']);
    });

    testWidgets('un ecran qui s anime sans fin n empeche rien', (
      WidgetTester tester,
    ) async {
      final AnimationController sansFin = AnimationController(
        vsync: tester,
        duration: const Duration(seconds: 1),
      )..repeat();
      addTearDown(sansFin.dispose);
      final List<String> charges = <String>[];
      await tester.pumpWidget(
        hote(
          morceaux: <MorceauDiffere>[('a-a', () async => charges.add('a-a'))],
        ),
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(charges, <String>['a-a']);
      sansFin.stop();
    });

    test('chaque role recoit ses morceaux, la direction tous', () {
      final Set<String> tous = <String>{
        for (final MorceauDiffere m in morceauxDifferesApplication) m.$1,
      };
      expect(tous.length, morceauxDifferesApplication.length);
      expect(tous, containsAll(clesDesMorceauxParRole.toSet()));
      expect(morceauxAPrecharger(null), isEmpty);
      expect(
        morceauxAPrecharger(AppRole.admin),
        hasLength(morceauxDifferesApplication.length),
      );
      for (final AppRole r in <AppRole>[AppRole.guardian, AppRole.student]) {
        final List<String> siens = <String>[
          for (final MorceauDiffere m in morceauxAPrecharger(r)) m.$1,
        ];
        expect(siens.first, 'd_salle_page', reason: r.name);
        expect(siens.length, lessThan(tous.length ~/ 4), reason: r.name);
      }
    });

    testWidgets('en seance : rien ; a la fin de la seance, il reprend', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<bool> seance = ValueNotifier<bool>(true);
      addTearDown(seance.dispose);
      final List<String> charges = <String>[];
      await tester.pumpWidget(
        hote(
          morceaux: <MorceauDiffere>[
            for (final String c in <String>['s-a', 's-b'])
              (c, () async => charges.add(c)),
          ],
          enSeance: () => seance.value,
          ecoute: seance,
        ),
      );
      await tester.pump(const Duration(seconds: 5));
      expect(charges, isEmpty);
      seance.value = false;
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(charges, <String>['s-a', 's-b']);
    });

    testWidgets('un echec ne se dit pas, et n arrete pas les autres', (
      WidgetTester tester,
    ) async {
      final List<String> charges = <String>[];
      await tester.pumpWidget(
        hote(
          morceaux: <MorceauDiffere>[
            ('e-a', () async => throw Exception(_refusDart2js)),
            ('e-b', () async => charges.add('e-b')),
          ],
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(charges, <String>['e-b']);
      expect(PageDifferee.estCharge('e-a'), isFalse);
      expect(find.byType(EtatSysteme), findsNothing);
      expect(find.byKey(_ecran), findsOneWidget);
    });
  });
}
