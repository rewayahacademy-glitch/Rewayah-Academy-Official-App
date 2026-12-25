// Le vrai lecteur, les vraies pages : on touche une ligne pour la suivre, on
// recite les mots caches, et rien ne s'en garde nulle part.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/lignes_page.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/mode_du_livre.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';
import 'package:rewayah_academy/features/livres_classe/page_peinte.dart';
import 'package:rewayah_academy/features/livres_classe/regard_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_ma_lecture.dart';
import '../../support/livres_du_site.dart';

const Size _telephone = Size(390, 844);
const Size _couche = Size(844, 390);
const Size _ordinateur = Size(1280, 800);

StockagePreferencesMemoire _appareil = StockagePreferencesMemoire();

/// Le compte de la personne : ce qu'il recoit se compte.
FauxMaLecture _compte = FauxMaLecture();

/// Ouvre [livre] a la page [page], comme si on l'y avait laisse.
Future<void> _ouvrir(
  WidgetTester tester,
  LivreClasse livre, {
  required int page,
  Size ecran = _telephone,
  ReglageLivre reglage = const ReglageLivre(lecture: true),
  bool calme = false,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  _appareil = StockagePreferencesMemoire();
  final VoletLivre volet = reglage.plan(livre).voletDe(page);
  final LectureDe lecture = LectureDe(
    mode: reglage.garde,
    places: placesDe(<PlaceLecture>[
      PlaceLecture(
        ressource: livre.ressourceId,
        le: DateTime.utc(2026, 12, 24),
        endroit: PlaceLivre(
          partie: volet.partie,
          pages: PlaceLivre.pagesDe(livre, volet),
          page: page,
          lieu: const LieuLivre(1),
        ).garde,
      ),
    ]),
  );
  await carnetSurAppareil(_appareil, lecture);
  _compte = FauxMaLecture(moi: lecture);
  fixerVueCapture(tester, ecran, 1);
  if (calme) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  await tester.pumpWidget(
    hoteCapture(
      LecteurLivrePage(livre: livre, onRetour: () {}),
      surcharges: <Override>[
        accesLivreClasseProvider.overrideWith(
          (Ref _, LivreClasse _) async => true,
        ),
        ...lecteurConnecte(appareil: _appareil, compte: _compte),
      ],
    ),
  );
  await tester.pumpAndSettle();
  // La page ouverte est retenue : la suite se compte a partir de la.
  await tester.pump(AppDelais.pageLue);
  await tester.pump(AppDelais.envoiDeLaPlace);
  await tester.pumpAndSettle();
}

/// La page [numero], telle qu'elle est a l'ecran.
Finder _peinte(int numero) => find.byWidgetPredicate(
  (Widget w) => w is PagePeinte && w.vue?.numero == numero,
);

VueDePage _vue(WidgetTester tester, int numero) =>
    tester.widget<PagePeinte>(_peinte(numero)).vue!;

/// Le regard du moment, celui de la page [numero].
RegardPage _regard(WidgetTester tester, int numero) =>
    _vue(tester, numero).regard;

/// Ou se touche [place], dans les unites de la page [numero].
Offset _surEcran(WidgetTester tester, int numero, Offset place) {
  final Rect r = tester.getRect(
    find.descendant(of: _peinte(numero), matching: find.byType(AspectRatio)),
  );
  return r.topLeft +
      place *
          (r.width / tester.widget<PagePeinte>(_peinte(numero)).livre.largeur);
}

Future<void> _toucher(
  WidgetTester tester,
  int numero,
  Offset Function(PageALire page) ou,
) async {
  await tester.tapAt(_surEcran(tester, numero, ou(_vue(tester, numero).aLire)));
  await tester.pumpAndSettle();
}

Future<void> _reciter(WidgetTester tester) async {
  await tester.tap(find.byKey(LecteurLivrePage.reciterKey));
  await tester.pumpAndSettle();
}

/// Ce que l'en-tete dit.
String _entete(WidgetTester tester) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.byKey(LecteurLivrePage.enteteKey),
        matching: find.byType(Text),
      ),
    )
    .map((Text x) => x.data ?? '')
    .join(' | ');

/// Ce qu'un lecteur d'ecran lit de la page [numero].
String _lu(WidgetTester tester, int numero) {
  final PagePeinte p = tester.widget<PagePeinte>(_peinte(numero));
  return tester
      .widgetList<Semantics>(
        find.descendant(of: _peinte(numero), matching: find.byType(Semantics)),
      )
      .map((Semantics s) => s.properties.label ?? '')
      .where((String x) => x.isNotEmpty)
      .join(' | ')
      .replaceAll(p.livre.texteDe(p.page, sans: p.vue!.aLire.recites), '');
}

void main() {
  setUpAll(() async {
    servirLeTexteDuCoran();
    await chargerPolicesDuDepot();
  });

  group('une ligne a la fois', () {
    testWidgets('la ligne touchee, la suivante, la meme, ailleurs', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, LivreClasse.coran, page: 5);
      expect(_regard(tester, 5).suivie, isNull);

      await _toucher(tester, 5, (PageALire a) => a.lignes[2].center);
      expect(_regard(tester, 5).suivie, (page: 5, rang: 2));
      await _toucher(tester, 5, (PageALire a) => a.lignes[3].center);
      expect(_regard(tester, 5).suivie, (page: 5, rang: 3));
      await _toucher(tester, 5, (PageALire a) => a.lignes[3].center);
      expect(_regard(tester, 5).suivie, isNull);

      await _toucher(tester, 5, (PageALire a) => a.lignes[2].center);
      // Le titre de la page n'est pas une ligne.
      await _toucher(tester, 5, (PageALire a) => const Offset(500, 40));
      expect(_regard(tester, 5).suivie, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tourner la page, d un doigt pose sur une ligne, n allume '
        'rien ; la page d apres est claire', (WidgetTester tester) async {
      await _ouvrir(tester, LivreClasse.coran, page: 5);
      await _toucher(tester, 5, (PageALire a) => a.lignes[2].center);
      await tester.flingFrom(
        _surEcran(tester, 5, _vue(tester, 5).aLire.lignes[1].center),
        const Offset(300, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(_peinte(6), findsOneWidget);
      expect(_regard(tester, 6).suivie, isNull);
      await tester.tap(find.byKey(const ValueKey<String>('nav-precedent')));
      await tester.pumpAndSettle();
      expect(_regard(tester, 5).suivie, isNull);
    });

    testWidgets('une autre taille : la page revient claire', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, LivreClasse.coran, page: 5);
      await _toucher(tester, 5, (PageALire a) => a.lignes[2].center);
      await tester.tap(find.byKey(LecteurLivrePage.reglagesKey));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(BandeDuMode.agesKey),
          matching: find.text(t.livresClasse.tailles.adultes),
        ),
      );
      await tester.pumpAndSettle();
      for (final PagePeinte p in tester.widgetList<PagePeinte>(
        find.byType(PagePeinte),
      )) {
        expect(p.vue!.regard.suivie, isNull);
      }
    });

    testWidgets('rien ne se garde : ni sur l appareil, ni sur le compte', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, LivreClasse.coran, page: 5);
      final String? avant = await _appareil.lire('lecture.carnet.moi');
      final int envois = _compte.envois.length;
      await _toucher(tester, 5, (PageALire a) => a.lignes[2].center);
      await _reciter(tester);
      await _toucher(
        tester,
        5,
        (PageALire a) => a.passages.first.zones.first.center,
      );
      await _reciter(tester);
      await tester.pump(AppDelais.pageLue);
      await tester.pump(AppDelais.envoiDeLaPlace);
      await tester.pumpAndSettle();
      expect(await _appareil.lire('lecture.carnet.moi'), avant);
      expect(_compte.envois, hasLength(envois));
    });
  });

  group('reciter', () {
    testWidgets('les mots se cachent, un appui montre un verset, « Montrer » '
        'rend tout', (WidgetTester tester) async {
      await _ouvrir(tester, LivreClasse.coran, page: 5);
      expect(find.text(t.livresClasse.reciter), findsOneWidget);
      final List<PassageLu> versets = _vue(tester, 5).aLire.passages;

      await _reciter(tester);
      expect(find.text(t.livresClasse.montrer), findsOneWidget);
      expect(_entete(tester), contains(t.livresClasse.reciterVersets));
      // Un lecteur d'ecran ne lit pas ce qui est cache : il dit quel verset.
      for (final PassageLu v in versets) {
        expect(_lu(tester, 5), isNot(contains(v.texte)));
        expect(
          _lu(tester, 5),
          contains(t.livresClasse.versetCache(numero: v.verset!)),
        );
      }

      await _toucher(
        tester,
        5,
        (PageALire a) => a.passages[1].zones.last.center,
      );
      expect(_regard(tester, 5).montres, <RangDePage>{(page: 5, rang: 1)});
      expect(_lu(tester, 5), contains(versets[1].texte));
      expect(_lu(tester, 5), isNot(contains(versets[0].texte)));

      await _reciter(tester);
      expect(_regard(tester, 5).recite, isFalse);
      expect(find.text(t.livresClasse.reciter), findsOneWidget);
      expect(_entete(tester), isNot(contains(t.livresClasse.reciterVersets)));
      expect(tester.takeException(), isNull);
    });

    testWidgets('la page tournee est toute couverte, et revenir la recouvre', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, LivreClasse.coran, page: 5);
      await _reciter(tester);
      await _toucher(
        tester,
        5,
        (PageALire a) => a.passages.first.zones.first.center,
      );
      await tester.tap(find.byKey(const ValueKey<String>('nav-suivant')));
      await tester.pumpAndSettle();
      expect(_regard(tester, 6).recite, isTrue);
      expect(_regard(tester, 6).montres, isEmpty);
      await tester.tap(find.byKey(const ValueKey<String>('nav-precedent')));
      await tester.pumpAndSettle();
      expect(_regard(tester, 5).montres, isEmpty);
    });

    testWidgets('un livre dessine se recite parole par parole, sa lecture '
        'avec', (WidgetTester tester) async {
      await _ouvrir(tester, LivreClasse.priere, page: 9);
      await _reciter(tester);
      expect(_entete(tester), contains(t.livresClasse.reciterParoles));
      final PassageLu parole = _vue(tester, 9).aLire.passages.last;
      expect(parole.lecture, isNotEmpty);
      expect(_lu(tester, 9), contains(t.livresClasse.paroleCachee));
      await _toucher(
        tester,
        9,
        (PageALire a) => a.passages.last.zones.first.center,
      );
      expect(_lu(tester, 9), contains(parole.texte));
    });

    testWidgets('une page de lettres ne se recite pas : pas de bouton', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, LivreClasse.apprendre, page: 3);
      expect(find.byKey(LecteurLivrePage.reciterKey), findsNothing);
      expect(_vue(tester, 3).aLire.lignes, isNotEmpty);
    });
  });

  testWidgets('telephone couche : « Reciter » est en haut, et la page se '
      'touche', (WidgetTester tester) async {
    await _ouvrir(tester, LivreClasse.coran, page: 5, ecran: _couche);
    expect(
      find.descendant(
        of: find.byKey(LecteurLivrePage.enteteKey),
        matching: find.byKey(LecteurLivrePage.reciterKey),
      ),
      findsOneWidget,
    );
    await _reciter(tester);
    expect(_regard(tester, 5).recite, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ordinateur : deux pages, les touches haut et bas, et la voisine '
      's efface', (WidgetTester tester) async {
    await _ouvrir(tester, LivreClasse.coran, page: 5, ecran: _ordinateur);
    expect(_peinte(5), findsOneWidget);
    expect(_peinte(6), findsOneWidget);
    expect(_vue(tester, 5).voisine, 6);
    expect(_vue(tester, 6).voisine, 5);

    final int lignes = _vue(tester, 5).aLire.lignes.length;
    for (int i = 0; i < lignes; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(_regard(tester, 5).suivie, (page: 5, rang: i));
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(_regard(tester, 5).suivie, (page: 6, rang: 0));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(_regard(tester, 5).suivie, (page: 5, rang: lignes - 1));

    await _reciter(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(_regard(tester, 5).montres, <RangDePage>{(page: 5, rang: 0)});
    expect(tester.takeException(), isNull);
  });

  testWidgets('sans mouvement : la ligne s allume aussitot', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, LivreClasse.coran, page: 5, calme: true);
    await tester.tapAt(
      _surEcran(tester, 5, _vue(tester, 5).aLire.lignes[2].center),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
    expect(_regard(tester, 5).suivie, (page: 5, rang: 2));
  });

  testWidgets('en salle, la page ne repond pas au doigt', (
    WidgetTester tester,
  ) async {
    fixerVueCapture(tester, _telephone, 1);
    await tester.pumpWidget(
      hoteCapture(
        const PageLivreClasse(
          livre: LivreClasse.coran,
          reglage: ReglageLivre(),
          numero: 5,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PagePeinte), findsOneWidget);
    expect(tester.widget<PagePeinte>(find.byType(PagePeinte)).vue, isNull);
    expect(
      find.descendant(
        of: find.byType(PagePeinte),
        matching: find.byType(Pressable),
      ),
      findsNothing,
    );
  });
}
