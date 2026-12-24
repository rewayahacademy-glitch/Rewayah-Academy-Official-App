// Un livre s'ouvre pour la personne qui lit : a sa place, dans la taille de son
// age, avec les dessins d'un garcon ou d'une fille, sans rien lui redemander
// (pilote, 24/12/2026 : « jamais redemander ce que le profil sait »). « Aller a »
// garde la page quittee a un geste, et une place qu'on n'a pas pu lire ne
// s'efface jamais.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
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
}) async {
  fixerVueCapture(tester, const Size(390, 844), 1);
  _livreOuvert.value = true;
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

  testWidgets('le compte ne repond pas : le livre s ouvre quand meme, et sa '
      'premiere page n efface pas la place qu on n a pas pu lire', (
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

    // Il repond enfin : rien n'a ete ecrit par-dessus.
    compte.attente!.complete();
    compte.attente = null;
    await tester.pumpAndSettle();
    await tester.pump(AppDelais.envoiDeLaPlace);
    await tester.pumpAndSettle();
    expect(_gardee(compte, LivreClasse.priere), 9);
    expect(
      _page(tester).numero,
      1,
      reason:
          'la page ne saute pas sous les '
          'yeux',
    );

    // Une page tournee est lue : c'est elle, maintenant.
    await _suivante(tester);
    await tester.pump(AppDelais.pageLue);
    await tester.pump(AppDelais.envoiDeLaPlace);
    await tester.pumpAndSettle();
    expect(_gardee(compte, LivreClasse.priere), 2);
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

    await allerA();
    expect(revenir, findsOneWidget);
    expect(find.text(t.reprendre.revenir), findsOneWidget);
    await tester.tap(revenir);
    await tester.pumpAndSettle();
    expect(_page(tester).numero, 9);

    await allerA();
    await tester.tap(revenir);
    await tester.pumpAndSettle();
    expect(_page(tester).numero, choisie);
    expect(tester.takeException(), isNull);
  });
}
