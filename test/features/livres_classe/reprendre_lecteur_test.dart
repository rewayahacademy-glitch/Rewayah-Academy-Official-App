// Un livre s'ouvre pour la personne qui lit : a sa place, dans la taille de son
// age, avec les dessins d'un garcon ou d'une fille, sans rien lui redemander
// (pilote, 24/12/2026 : « jamais redemander ce que le profil sait »). « Aller a »
// garde la page quittee a un geste, et une place qu'on n'a pas pu lire ne
// s'efface jamais.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show Consumer, ProviderScope, Ref, WidgetRef;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/foyer/selection_eleve.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart'
    show pagesDAvant;
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart'
    show LieuLivre;
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';
import 'package:rewayah_academy/features/livres_classe/feuilles_livre_classe.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/libelles_livre_classe.dart'
    show endroitEnMots, pageEnMots;
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_ma_lecture.dart';
import '../../support/livres_du_site.dart';

late StockagePreferencesMemoire _appareil;

/// Le livre est ouvert, ou l'on est revenu a la Bibliotheque.
final ValueNotifier<bool> _livreOuvert = ValueNotifier<bool>(true);

PlaceLecture _arrete(LivreClasse livre, int page) {
  final VoletLivre volet = const ReglageLivre().plan(livre).voletDe(page);
  return PlaceLecture(
    ressource: livre.ressourceId,
    le: DateTime.now().toUtc().subtract(const Duration(hours: 1)),
    endroit: PlaceLivre(
      partie: volet.partie,
      pages: PlaceLivre.pagesDe(livre, volet),
      page: page,
      lieu: const LieuLivre(1),
    ).garde,
  );
}

Future<void> _ouvrir(
  WidgetTester tester,
  LivreClasse livre,
  FauxMaLecture compte, {
  bool attendre = true,
  String? avec,
}) async {
  fixerVueCapture(tester, const Size(390, 844), 1);
  _livreOuvert.value = avec == null;
  await tester.pumpWidget(
    hoteCapture(
      ValueListenableBuilder<bool>(
        valueListenable: _livreOuvert,
        builder: (BuildContext _, bool ouvert, Widget? _) => ouvert
            ? LecteurLivrePage(livre: livre, onRetour: () {})
            : const SizedBox.shrink(),
      ),
      surcharges: <Override>[
        feuilleEnseignantPermiseProvider.overrideWithValue(false),
        accesLivreClasseProvider.overrideWith(
          (Ref _, LivreClasse _) async => true,
        ),
        ...lecteurConnecte(compte: compte, appareil: _appareil),
      ],
    ),
  );
  if (avec != null) {
    // L'enfant est choisi sur l'accueil, avant d'ouvrir le livre.
    ProviderScope.containerOf(tester.element(find.byType(SizedBox).first))
        .read(selectionEleveProvider.notifier)
        .choisir(avec);
    _livreOuvert.value = true;
  }
  if (attendre) await tester.pumpAndSettle();
}

PageLivreClasse _page(WidgetTester tester) => tester
    .widgetList<PageLivreClasse>(find.byType(PageLivreClasse).hitTestable())
    .single;

Future<void> _suivante(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('nav-suivant')));
  await tester.pumpAndSettle();
}

/// La page de [livre] que [compte] garde.
int? _gardee(FauxMaLecture compte, LivreClasse livre) =>
    PlaceLivre.depuis(compte.moi.places[livre.ressourceId]?.endroit)?.page;

/// Ce que la carte dit de chaque place : sa page, et l'endroit en mots.
Future<List<(String?, String?)>> _cartes(
  WidgetTester tester,
  FauxMaLecture compte,
  List<PlaceLecture> places,
) async {
  List<(String?, String?)> dits = const <(String?, String?)>[];
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    hoteCapture(
      Consumer(
        builder: (BuildContext _, WidgetRef ref, Widget? _) {
          dits = <(String?, String?)>[
            for (final PlaceLecture p in places)
              (pageEnMots(ref, p), endroitEnMots(ref, p)),
          ];
          return const SizedBox.shrink();
        },
      ),
      surcharges: lecteurConnecte(compte: compte, appareil: _appareil),
    ),
  );
  await tester.pumpAndSettle();
  return dits;
}

void main() {
  servirLeTexteDuCoran();
  setUp(() => _appareil = StockagePreferencesMemoire());

  group('ce que le profil sait ne se demande pas', () {
    for (final AgeLivre age in AgeLivre.values) {
      for (final bool femme in <bool>[true, false]) {
        testWidgets('${age.name}, ${femme ? 'fille' : 'garcon'}', (
          WidgetTester tester,
        ) async {
          await _ouvrir(
            tester,
            LivreClasse.priere,
            FauxMaLecture(
              moi: LectureDe(age: age.name, femme: femme),
            ),
          );
          expect(find.byKey(LecteurLivrePage.choixDessinsKey), findsNothing);
          expect(_page(tester).reglage.age, age);
          expect(_page(tester).reglage.femme, femme);
          // La lecture et le sens sous l'arabe : pour un adulte seulement.
          expect(_page(tester).reglage.lecture, age == AgeLivre.adultes);
        });
      }
    }

    testWidgets(
      'il ne dit pas garcon ou fille : le livre le demande, une fois',
      (WidgetTester tester) async {
        final FauxMaLecture compte = FauxMaLecture(
          moi: LectureDe(age: AgeLivre.enfants.name),
        );
        await _ouvrir(tester, LivreClasse.priere, compte);
        expect(find.byKey(LecteurLivrePage.choixDessinsKey), findsOneWidget);
        await tester.tap(find.text(t.livresClasse.fille).last);
        await tester.pumpAndSettle();
        expect(find.byKey(LecteurLivrePage.choixDessinsKey), findsNothing);
        expect(_page(tester).reglage.femme, isTrue);
        expect(ReglageLivre.depuis(compte.moi.mode)!.femme, isTrue);

        // Sur un autre appareil, il ne le redemande pas.
        await tester.pumpWidget(const SizedBox.shrink());
        _appareil = StockagePreferencesMemoire();
        await _ouvrir(tester, LivreClasse.priere, compte);
        expect(find.byKey(LecteurLivrePage.choixDessinsKey), findsNothing);
        expect(_page(tester).reglage.femme, isTrue);
      },
    );

    testWidgets('il le dit tard, une page est deja tournee : le livre ne le '
        'demande plus, les dessins sont les siens, la page reste', (
      WidgetTester tester,
    ) async {
      final Completer<void> reponse = Completer<void>();
      final FauxMaLecture compte = FauxMaLecture(
        moi: LectureDe(age: AgeLivre.enfants.name, femme: true),
      )..attente = reponse;
      await _ouvrir(tester, LivreClasse.priere, compte, attendre: false);
      await tester.pump(AppDelais.placeDuCompte);
      await tester.pumpAndSettle();
      expect(find.byKey(LecteurLivrePage.choixDessinsKey), findsOneWidget);
      await _suivante(tester);

      reponse.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(LecteurLivrePage.choixDessinsKey), findsNothing);
      expect(_page(tester).reglage.femme, isTrue);
      expect(_page(tester).numero, 2);
      await tester.pump(const Duration(seconds: 12));
      expect(compte.moi.mode, isNull, reason: 'elle n a rien choisi');
      expect(tester.takeException(), isNull);
    });

    testWidgets('elle a choisi avant qu il le dise : son choix reste', (
      WidgetTester tester,
    ) async {
      final Completer<void> reponse = Completer<void>();
      final FauxMaLecture compte = FauxMaLecture(
        moi: LectureDe(age: AgeLivre.enfants.name, femme: true),
      )..attente = reponse;
      await _ouvrir(tester, LivreClasse.priere, compte, attendre: false);
      await tester.pump(AppDelais.placeDuCompte);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.livresClasse.garcon).last);
      await tester.pumpAndSettle();
      await _suivante(tester);
      reponse.complete();
      await tester.pumpAndSettle();
      expect(_page(tester).reglage.femme, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ce que la personne a choisi passe avant son profil', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        LivreClasse.priere,
        FauxMaLecture(
          moi: LectureDe(
            age: AgeLivre.enfants.name,
            femme: false,
            mode: const ReglageLivre(age: AgeLivre.adultes).garde,
          ),
        ),
      );
      expect(_page(tester).reglage.age, AgeLivre.adultes);
    });
  });

  testWidgets('la page suivie sur un autre appareil se retrouve ici', (
    WidgetTester tester,
  ) async {
    final FauxMaLecture compte = FauxMaLecture();
    await _ouvrir(tester, LivreClasse.priere, compte);
    await _suivante(tester);
    await _suivante(tester);
    await tester.pump(AppDelais.pageLue);
    // Le livre se ferme : la place part sans attendre.
    _livreOuvert.value = false;
    await tester.pump();
    await tester.pump();
    expect(_gardee(compte, LivreClasse.priere), 3);

    await tester.pumpWidget(const SizedBox.shrink());
    _appareil = StockagePreferencesMemoire();
    await _ouvrir(tester, LivreClasse.priere, compte);
    expect(_page(tester).numero, 3);
  });

  testWidgets('l application passe derriere : la place part sans attendre', (
    WidgetTester tester,
  ) async {
    final FauxMaLecture compte = FauxMaLecture();
    await _ouvrir(tester, LivreClasse.priere, compte);
    await _suivante(tester);
    await tester.pump(AppDelais.pageLue);
    expect(_gardee(compte, LivreClasse.priere), isNull);
    for (final AppLifecycleState etat in <AppLifecycleState>[
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(etat);
    }
    await tester.pump();
    expect(_gardee(compte, LivreClasse.priere), 2);
    for (final AppLifecycleState etat in <AppLifecycleState>[
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(etat);
    }
    await tester.pumpAndSettle();
  });

  testWidgets('le compte ne repond pas : le livre s ouvre quand meme, sa '
      'premiere page n efface pas la place, et sa reponse y mene', (
    WidgetTester tester,
  ) async {
    final FauxMaLecture compte = FauxMaLecture(
      moi: LectureDe(
        places: placesDe(<PlaceLecture>[_arrete(LivreClasse.priere, 9)]),
      ),
    )..attente = Completer<void>();
    await _ouvrir(tester, LivreClasse.priere, compte, attendre: false);
    await tester.pump(AppDelais.placeDuCompte);
    await tester.pumpAndSettle();
    expect(_page(tester).numero, 1);
    await tester.pump(AppDelais.pageLue * 3);

    // Il repond enfin : rien n'a ete ecrit par-dessus, et rien n'est tourne.
    compte.attente!.complete();
    compte.attente = null;
    await tester.pumpAndSettle();
    await tester.pump(AppDelais.envoiDeLaPlace);
    await tester.pumpAndSettle();
    expect(_gardee(compte, LivreClasse.priere), 9);
    expect(_page(tester).numero, 9);

    // Une page tournee est lue : c'est elle, maintenant.
    await _suivante(tester);
    await tester.pump(AppDelais.pageLue);
    await tester.pump(AppDelais.envoiDeLaPlace);
    await tester.pumpAndSettle();
    expect(_gardee(compte, LivreClasse.priere), 10);
  });

  testWidgets('une page qu on ne fait que passer ne se garde pas', (
    WidgetTester tester,
  ) async {
    final FauxMaLecture compte = FauxMaLecture();
    await _ouvrir(tester, LivreClasse.priere, compte);
    for (int i = 0; i < 3; i++) {
      await _suivante(tester);
    }
    await tester.pump(AppDelais.pageLue);
    await tester.pump(AppDelais.envoiDeLaPlace);
    await tester.pumpAndSettle();
    expect(compte.envois, hasLength(1));
    expect(_gardee(compte, LivreClasse.priere), 4);
  });

  testWidgets('tourner une page et fermer aussitot : c est la qu on s arrete', (
    WidgetTester tester,
  ) async {
    final FauxMaLecture compte = FauxMaLecture(
      moi: LectureDe(
        mode: const ReglageLivre().garde,
        places: placesDe(<PlaceLecture>[_arrete(LivreClasse.priere, 9)]),
      ),
    );
    await _ouvrir(tester, LivreClasse.priere, compte);
    await tester.pump(AppDelais.pageLue * 2);
    await tester.tap(find.byKey(const ValueKey<String>('nav-suivant')));
    await tester.pump(AppDelais.pageLue ~/ 2);
    _livreOuvert.value = false;
    await tester.pumpAndSettle();
    // Elle est partie sans attendre.
    expect(_gardee(compte, LivreClasse.priere), 10);
    await _ouvrir(tester, LivreClasse.priere, compte);
    expect(_page(tester).numero, 10);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tourner vers une autre partie du livre et fermer aussitot : la '
      'page tournee est gardee', (WidgetTester tester) async {
    final PlanLivre plan = const ReglageLivre().plan(LivreClasse.apprendre);
    final VoletLivre avant = plan.ouverts.first,
        apres = plan.ouverts.elementAt(1);
    final FauxMaLecture compte = FauxMaLecture(
      moi: LectureDe(
        mode: const ReglageLivre().garde,
        places: placesDe(<PlaceLecture>[
          _arrete(LivreClasse.apprendre, avant.etat.dernier),
        ]),
      ),
    );
    await _ouvrir(tester, LivreClasse.apprendre, compte);
    expect(_page(tester).numero, avant.etat.dernier);
    await tester.pump(AppDelais.pageLue * 2);
    await tester.tap(find.byKey(const ValueKey<String>('nav-suivant')));
    await tester.pump(AppDelais.pageLue ~/ 2);
    _livreOuvert.value = false;
    await tester.pumpAndSettle();
    expect(_gardee(compte, LivreClasse.apprendre), apres.etat.premier);
  });

  testWidgets('la meme chose avec son enfant : c est lui qui s y arrete', (
    WidgetTester tester,
  ) async {
    final FauxMaLecture compte = FauxMaLecture(
      moi: LectureDe(
        places: placesDe(<PlaceLecture>[_arrete(LivreClasse.priere, 3)]),
      ),
      enfants: <LectureDe>[
        LectureDe(
          id: 'aicha',
          prenom: 'Aïcha',
          age: AgeLivre.enfants.name,
          femme: true,
          places: placesDe(<PlaceLecture>[_arrete(LivreClasse.priere, 9)]),
        ),
      ],
    );
    await _ouvrir(tester, LivreClasse.priere, compte, avec: 'aicha');
    expect(_page(tester).numero, 9);
    await tester.pump(AppDelais.pageLue * 2);
    await tester.tap(find.byKey(const ValueKey<String>('nav-suivant')));
    await tester.pump(AppDelais.pageLue ~/ 2);
    _livreOuvert.value = false;
    await tester.pumpAndSettle();
    final PlaceLecture sienne =
        compte.enfants['aicha']!.places[LivreClasse.priere.ressourceId]!;
    expect(PlaceLivre.depuis(sienne.endroit)!.page, 10);
    expect(sienne.avecUnParent, isTrue);
    expect(_gardee(compte, LivreClasse.priere), 3);
  });

  testWidgets('fermer une page deja gardee n ecrit rien : une lecture plus '
      'recente, ailleurs, reste la derniere', (WidgetTester tester) async {
    final FauxMaLecture compte = FauxMaLecture(
      moi: LectureDe(
        mode: const ReglageLivre().garde,
        places: placesDe(<PlaceLecture>[_arrete(LivreClasse.priere, 9)]),
      ),
    );
    await _ouvrir(tester, LivreClasse.priere, compte);
    await tester.pump(AppDelais.pageLue * 2);
    await tester.pump(AppDelais.envoiDeLaPlace);
    await tester.pumpAndSettle();
    expect(_gardee(compte, LivreClasse.priere), 9);
    // Le livre reste ouvert ici ; la meme personne va plus loin sur sa tablette.
    compte.moi = compte.moi.avec(
      places: placesDe(<PlaceLecture>[
        _arrete(LivreClasse.priere, 20).avec(le: DateTime.now().toUtc()),
      ]),
    );
    _livreOuvert.value = false;
    await tester.pumpAndSettle();
    expect(_gardee(compte, LivreClasse.priere), 20);
  });

  testWidgets('tourner une page et passer a une autre application aussitot : '
      'elle est gardee aussi', (WidgetTester tester) async {
    final FauxMaLecture compte = FauxMaLecture();
    await _ouvrir(tester, LivreClasse.priere, compte);
    await tester.pump(AppDelais.pageLue * 2);
    await tester.tap(find.byKey(const ValueKey<String>('nav-suivant')));
    await tester.pump(AppDelais.pageLue ~/ 2);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    addTearDown(
      () => tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    await tester.pump();
    expect(_gardee(compte, LivreClasse.priere), 2);
  });

  testWidgets('« Aller a » garde la page quittee a un geste, dans les deux '
      'sens', (WidgetTester tester) async {
    final FauxMaLecture compte = FauxMaLecture(
      moi: LectureDe(
        mode: const ReglageLivre().garde,
        places: placesDe(<PlaceLecture>[_arrete(LivreClasse.priere, 9)]),
      ),
    );
    await _ouvrir(tester, LivreClasse.priere, compte);
    expect(_page(tester).numero, 9);

    Future<void> allerA() async {
      await tester.tap(find.byKey(LecteurLivrePage.allerAKey));
      await tester.pumpAndSettle();
    }

    final Finder revenir = find.byKey(FeuilleAllerALivre.revenirKey);
    await allerA();
    expect(revenir, findsNothing, reason: 'rien n a encore ete quitte');
    await tester.tap(
      find
          .byWidgetPredicate(
            (Widget w) => switch (w.key) {
              ValueKey<String>(:final String value) =>
                value.startsWith('livre-classe-entree-') &&
                    w.key != FeuilleAllerALivre.cleEntree(9),
              _ => false,
            },
          )
          .hitTestable()
          .first,
    );
    await tester.pumpAndSettle();
    final int choisie = _page(tester).numero;
    expect(choisie, isNot(9));
    Future<int?> gardee() async {
      await tester.pump(AppDelais.pageLue);
      await tester.pump(AppDelais.envoiDeLaPlace);
      await tester.pumpAndSettle();
      return _gardee(compte, LivreClasse.priere);
    }

    expect(await gardee(), choisie);

    await allerA();
    expect(revenir, findsOneWidget);
    expect(find.text(t.reprendre.revenir), findsOneWidget);
    await tester.tap(revenir);
    await tester.pumpAndSettle();
    expect(_page(tester).numero, 9);
    expect(await gardee(), 9);

    await allerA();
    await tester.tap(revenir);
    await tester.pumpAndSettle();
    expect(_page(tester).numero, choisie);
    expect(tester.takeException(), isNull);
  });

  testWidgets('choisir dans « Aller a » la page ou l on est deja, c est dire '
      'qu on en est la', (WidgetTester tester) async {
    final Completer<void> reponse = Completer<void>();
    final FauxMaLecture compte = FauxMaLecture(
      moi: LectureDe(
        mode: const ReglageLivre().garde,
        places: placesDe(<PlaceLecture>[_arrete(LivreClasse.priere, 9)]),
      ),
    )..attente = reponse;
    await _ouvrir(tester, LivreClasse.priere, compte, attendre: false);
    await tester.pump(AppDelais.placeDuCompte);
    await tester.pumpAndSettle();
    Future<void> choisir(Finder entree) async {
      await tester.tap(find.byKey(LecteurLivrePage.allerAKey));
      await tester.pumpAndSettle();
      await tester.tap(entree.hitTestable());
      await tester.pumpAndSettle();
    }

    Future<void> lire() async {
      await tester.pump(AppDelais.pageLue);
      await tester.pump(AppDelais.envoiDeLaPlace);
      await tester.pumpAndSettle();
    }

    // Une page choisie avant la reponse : la place du compte reste.
    await choisir(
      find
          .byWidgetPredicate(
            (Widget w) => switch (w.key) {
              ValueKey<String>(:final String value) =>
                value.startsWith('livre-classe-entree-') &&
                    w.key != FeuilleAllerALivre.cleEntree(1) &&
                    w.key != FeuilleAllerALivre.cleEntree(9),
              _ => false,
            },
          )
          .first,
    );
    final int ici = _page(tester).numero;
    reponse.complete();
    await tester.pumpAndSettle();
    await lire();
    expect(_page(tester).numero, ici);
    expect(_gardee(compte, LivreClasse.priere), 9);
    // Choisie de nouveau, elle est la sienne.
    await choisir(find.byKey(FeuilleAllerALivre.cleEntree(ici)));
    await lire();
    expect(_page(tester).numero, ici);
    expect(_gardee(compte, LivreClasse.priere), ici);
    expect(tester.takeException(), isNull);
  });

  // Un livre dessine dont le plan a change : les vraies tables, le jour ou un
  // livre en a une (les regles, sur une table inventee, sont dans
  // `place_livre_test.dart`).
  for (final (
        PartieLivre partie,
        int n,
        ({Set<String> empreintes, List<int> pages}) avant,
      )
      in <(PartieLivre, int, ({Set<String> empreintes, List<int> pages}))>[
        for (final MapEntry<
              PartieLivre,
              List<({Set<String> empreintes, List<int> pages})>
            >
            e
            in pagesDAvant.entries)
          for (final (int i, ({Set<String> empreintes, List<int> pages}) x)
              in e.value.indexed)
            (e.key, i + 1, x),
      ]) {
    final LivreClasse livre = LivreClasse.values.singleWhere(
      (LivreClasse l) => l.parties.contains(partie),
    );
    final int derniere = avant.pages.length;
    for (final (String quand, String? empreinte, int page)
        in <(String, String?, int)>[
          ('hier', avant.empreintes.first, derniere ~/ 2),
          ('hier, tout a la fin', avant.empreintes.last, derniere),
          if (n == 1) ('avant les empreintes', null, derniere ~/ 3),
        ]) {
      testWidgets(
        '${livre.name}, edition $n, arrete $quand page $page : il se rouvre a la '
        'meme page, a son nouveau numero',
        (WidgetTester tester) async {
          final int ici = avant.pages[page - 1];
          final PlaceLecture garde = PlaceLecture(
            ressource: livre.ressourceId,
            le: DateTime.now().toUtc().subtract(const Duration(hours: 1)),
            endroit: PlaceLivre(
              partie: partie,
              pages: <String>['${partie.name}-enfants-h', ?empreinte].join('@'),
              page: page,
              // Son moment d'avant n'a plus le meme rang : seule la page compte.
              lieu: const LieuLivre(2),
            ).garde,
          );
          final FauxMaLecture compte = FauxMaLecture(
            moi: LectureDe(
              mode: const ReglageLivre().garde,
              places: placesDe(<PlaceLecture>[garde]),
            ),
          );
          await _ouvrir(tester, livre, compte);
          expect(_page(tester).numero, ici);

          // Ce que dit la carte : la page d'aujourd'hui, et le meme endroit que
          // pour une place d'aujourd'hui.
          final List<(String?, String?)> dits = await _cartes(
            tester,
            compte,
            <PlaceLecture>[garde, _arrete(livre, ici)],
          );
          expect(
            dits.first.$1,
            t.commun.formats.pageSur(
              page: ici,
              total: const ReglageLivre().plan(livre).dernier,
            ),
          );
          expect(dits.first.$2, isNotEmpty);
          expect(dits.first, dits.last);
        },
      );
    }

    testWidgets(
      '${livre.name}, edition $n : relue, la place se garde dans l edition '
      'd aujourd hui',
      (WidgetTester tester) async {
        final FauxMaLecture compte = FauxMaLecture(
          moi: LectureDe(
            mode: const ReglageLivre().garde,
            places: placesDe(<PlaceLecture>[
              PlaceLecture(
                ressource: livre.ressourceId,
                le: DateTime.now().toUtc().subtract(const Duration(hours: 1)),
                endroit:
                    '${partie.name}|${partie.name}-enfants-h@'
                    '${avant.empreintes.first}|2|1|0|0',
              ),
            ]),
          ),
        );
        await _ouvrir(tester, livre, compte);
        await _suivante(tester);
        await tester.pump(AppDelais.pageLue);
        await tester.pump(AppDelais.envoiDeLaPlace);
        await tester.pumpAndSettle();
        final PlaceLivre neuve = PlaceLivre.depuis(
          compte.moi.places[livre.ressourceId]!.endroit,
        )!;
        expect(neuve.page, avant.pages[1] + 1);
        expect(neuve.numero(livre)?.page, avant.pages[1] + 1);
        expect(neuve.pages, isNot(contains(avant.empreintes.first)));
      },
    );
  }
}
