// Pour qui un livre est montre : le petit signe de l'age, toujours visible en
// haut ; un appui ouvre le choix dessous, sans voile, et la page change juste
// derriere, au meme endroit (directeur, 24/12/2026 : « On doit savoir le mode
// activé… ça doit être visible en haut » ; « quand tu cliques entre les
// différents types d'affichage, rien ne change sur l'écran »).

import 'dart:async';
import 'dart:convert' show jsonDecode, utf8;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/ressource_livre.dart'
    show SourceWeb;
import 'package:rewayah_academy/core/livres_classe/catalogue_classe.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/livres_classe/livre_lu.dart';
import 'package:rewayah_academy/core/livres_classe/livres_classe_providers.dart';
import 'package:rewayah_academy/core/livres_classe/place_livre.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferencesMemoire;
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/features/livres_classe/acces_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/feuille_a_dire.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/mode_du_livre.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';
import 'package:rewayah_academy/features/livres_classe/signe_age.dart';

import '../../capture/outil_capture.dart';
import '../../support/aucun_mot_coupe.dart';
import '../../support/faux_ma_lecture.dart';
import '../../support/livres_du_site.dart';

const Size _telephone = Size(390, 844);
const List<Size> _ecrans = <Size>[
  Size(360, 640),
  _telephone,
  Size(768, 1024),
  Size(1024, 768),
  Size(1280, 800),
  Size(1440, 900),
];

late StockagePreferencesMemoire _appareil;

/// Un fichier du site, lu.
LivreLu _lire(String nom) => LivreLu.depuisJson(
  jsonDecode(
    utf8.decode(
      fichiersDuSite[(fichiersLivresClasse[nom]!.ressource!.source as SourceWeb)
          .chemin]!,
    ),
  ) as Map<String, Object?>,
);

MemoireLivresClasse get _memoire => MemoireLivresClasse(_appareil, 'moi');

Future<void> _ouvrir(
  WidgetTester tester,
  LivreClasse livre, {
  Size ecran = _telephone,
  double texte = 1,
  EdgeInsets zoneSure = EdgeInsets.zero,
  List<Override> surcharges = const <Override>[],
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  fixerVueCapture(tester, ecran, 1, zoneSure: zoneSure);
  await tester.pumpWidget(
    hoteCapture(
      Builder(
        builder: (BuildContext context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(texte)),
          child: LecteurLivrePage(livre: livre, onRetour: () {}),
        ),
      ),
      surcharges: <Override>[
        feuilleEnseignantPermiseProvider.overrideWithValue(false),
        memoireLivresClasseProvider.overrideWithValue(_memoire),
        accesLivreClasseProvider.overrideWith(
          (Ref _, LivreClasse _) async => true,
        ),
        ...lecteurConnecte(appareil: _appareil),
        ...surcharges,
      ],
    ),
  );
  await tester.pumpAndSettle();
}

/// La personne avait choisi [reglage], et s'etait arretee a [page].
Future<void> _arrete(
  LivreClasse livre,
  int page, {
  ReglageLivre reglage = const ReglageLivre(),
}) async {
  final VoletLivre volet = reglage.plan(livre).voletDe(page);
  await carnetSurAppareil(
    _appareil,
    LectureDe(
      mode: reglage.garde,
      places: placesDe(<PlaceLecture>[
        PlaceLecture(
          ressource: livre.ressourceId,
          le: DateTime.now().toUtc(),
          endroit: PlaceLivre(
            partie: volet.partie,
            pages: PlaceLivre.pagesDe(livre, volet),
            page: page,
            lieu: _lire(volet.fichier)
                .page(reglage.version(livre), page - volet.etat.premier + 1)
                .lieu,
          ).garde,
        ),
      ]),
    ),
  );
}

/// Ce que l'appareil garde de la place dans [livre].
Future<PlaceLivre> _retenue(LivreClasse livre) async {
  final Map<String, Object?> carnet = jsonDecode(
    (await _appareil.lire('lecture.carnet.moi'))!,
  ) as Map<String, Object?>;
  final Map<String, PlaceLecture> places = LectureDe.enPlaces(
    (carnet['moi']! as Map<String, Object?>)['places'],
  );
  return PlaceLivre.depuis(places[livre.ressourceId]!.endroit)!;
}

final Finder _bouton = find.byKey(LecteurLivrePage.reglagesKey);
final Finder _bande = find.byKey(LecteurLivrePage.modeKey);

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// L'age [a], dans le choix ouvert.
Finder _age(AgeLivre a) => find.descendant(
  of: find.byKey(BandeDuMode.agesKey),
  matching: find.text(switch (a) {
    AgeLivre.enfants => t.livresClasse.tailles.enfants,
    AgeLivre.adolescents => t.livresClasse.tailles.adolescents,
    AgeLivre.adultes => t.livresClasse.tailles.adultes,
  }),
);

PageLivreClasse _page(WidgetTester tester) => tester
    .widgetList<PageLivreClasse>(find.byType(PageLivreClasse).hitTestable())
    .reduce(
      (PageLivreClasse a, PageLivreClasse b) => a.numero < b.numero ? a : b,
    );

SigneDeLAge _signe(WidgetTester tester) => tester.widget<SigneDeLAge>(
  find.descendant(of: _bouton, matching: find.byType(SigneDeLAge)),
);

void main() {
  setUpAll(() async {
    servirLeTexteDuCoran();
    await chargerPolicesDuDepot();
  });
  setUp(() => _appareil = StockagePreferencesMemoire());

  for (final Size ecran in _ecrans) {
    testWidgets('en haut, le signe et le nom de l age ; un appui, et la page '
        'change au meme endroit, sans voile (${ecran.width.toInt()})', (
      WidgetTester tester,
    ) async {
      for (final LivreClasse livre in <LivreClasse>[
        LivreClasse.priere,
        LivreClasse.coran,
      ]) {
        await _arrete(livre, 9);
        await _ouvrir(tester, livre, ecran: ecran);
        final int ici = _page(tester).numero;
        expect(_signe(tester).age, AgeLivre.enfants);
        expect(
          find.descendant(
            of: _bouton,
            matching: find.text(t.livresClasse.tailles.enfants),
          ),
          findsOneWidget,
        );
        final Rect avant = tester.getRect(_bouton);

        await _toucher(tester, _bouton);
        expect(find.byKey(BandeDuMode.agesKey).hitTestable(), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);
        expect(tester.getRect(_bouton), avant, reason: 'le bouton a bouge');
        // Le choix ne couvre pas la page : elle est entiere, juste dessous.
        final Rect page = tester.getRect(
          find.byType(PageLivreClasse).hitTestable().first,
        );
        expect(page.top, greaterThanOrEqualTo(tester.getRect(_bande).bottom));
        expect(page.bottom, lessThanOrEqualTo(ecran.height));
        expect(
          page.height,
          greaterThan(ecran.height * 0.4),
          reason: 'la page est trop petite pour qu on la voie changer',
        );

        await _toucher(tester, _age(AgeLivre.adultes));
        expect(_page(tester).reglage.age, AgeLivre.adultes);
        expect(_signe(tester).age, AgeLivre.adultes);
        expect(_bande, findsOneWidget, reason: 'on compare d un age a l autre');
        if (livre.dessine) expect(_page(tester).numero, ici);

        await _toucher(tester, _age(AgeLivre.adolescents));
        await _toucher(tester, _age(AgeLivre.enfants));
        expect(_page(tester).numero, ici, reason: 'on revient a sa page');

        await _toucher(tester, _bouton);
        expect(_bande, findsNothing);
        expect(tester.takeException(), isNull);
      }
    });
  }

  // Relu le 25/12/2026 : couche, en tres grand texte, la page defilait dans un
  // cadre qui defilait aussi (regle du 01/11/2026 : une seule barre, celle de la
  // page).
  for (final Size ecran in const <Size>[
    Size(568, 320),
    Size(640, 360),
    Size(844, 390),
  ]) {
    testWidgets('telephone couche (${ecran.width.toInt()}) : un seul '
        'defilement, choix ouvert ou non ; toute la page se lit', (
      WidgetTester tester,
    ) async {
      List<ScrollPosition> defilements() => <ScrollPosition>[
        for (final ScrollableState d in tester.stateList<ScrollableState>(
          find.byType(Scrollable).hitTestable(),
        ))
          if (axisDirectionToAxis(d.axisDirection) == Axis.vertical &&
              d.position.maxScrollExtent > 0)
            d.position,
      ];
      // La page en face de soi ; plus haute que l'ecran, son milieu n'y est pas.
      final Finder enFace = find.byWidgetPredicate(
        (Widget w) => w is PageLivreClasse && w.numero == 9,
        description: 'la page 9',
      );
      Future<void> toutLire(String quoi, {Finder? page}) async {
        final List<ScrollPosition> d = defilements();
        expect(d, hasLength(1), reason: quoi);
        d.single.jumpTo(d.single.maxScrollExtent);
        await tester.pump();
        final Rect r = tester.getRect(page ?? enFace);
        expect(r.bottom, lessThanOrEqualTo(ecran.height + 0.5), reason: quoi);
        expect(r.width, greaterThan(ecran.width * 0.8), reason: quoi);
        expect(defilements(), hasLength(1), reason: '$quoi, en bas');
        d.single.jumpTo(0);
        await tester.pump();
      }

      for (final LivreClasse livre in <LivreClasse>[
        LivreClasse.coran,
        LivreClasse.priere,
      ]) {
        for (final double texte in <double>[1, 1.3, 2]) {
          final String quoi = '${livre.name}, texte x $texte';
          await _arrete(livre, 9);
          await _ouvrir(tester, livre, ecran: ecran, texte: texte);
          await toutLire(quoi);
          await _toucher(tester, _bouton);
          await toutLire('$quoi, choix ouvert');
          await _toucher(tester, _bouton);
          expect(_bande, findsNothing);
          await toutLire('$quoi, choix referme');
        }
      }
      // La toute premiere fois, un livre dessine demande les siens au-dessus.
      _appareil = StockagePreferencesMemoire();
      await _ouvrir(tester, LivreClasse.priere, ecran: ecran, texte: 2);
      expect(find.byKey(LecteurLivrePage.choixDessinsKey), findsOneWidget);
      await toutLire(
        'la premiere fois',
        page: find.byWidgetPredicate(
          (Widget w) => w is PageLivreClasse && w.numero == 1,
          description: 'la page 1',
        ),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('au telephone, changer d age ne ramene pas a la premiere page', (
    WidgetTester tester,
  ) async {
    // On ouvre a la page 1, puis on lit jusqu'a la 9.
    await carnetSurAppareil(
      _appareil,
      LectureDe(mode: const ReglageLivre().garde),
    );
    await _ouvrir(tester, LivreClasse.priere);
    final Finder suivante = find.byKey(const ValueKey<String>('nav-suivant'));
    for (int p = 2; p <= 9; p++) {
      await _toucher(tester, suivante);
    }
    await _toucher(tester, _bouton);
    for (final AgeLivre a in <AgeLivre>[AgeLivre.adultes, AgeLivre.enfants]) {
      await _toucher(tester, _age(a));
      expect(_page(tester).numero, 9);
      expect(_page(tester).reglage.age, a);
    }
    // On continue de la, et le choix se referme.
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(_page(tester).numero, 10);
    expect(_bande, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('essayer une taille ne change pas la place retenue ; une page '
      'tournee s y garde', (WidgetTester tester) async {
    await _arrete(LivreClasse.coran, 9);
    final String avant = (await _retenue(LivreClasse.coran)).garde;
    await _ouvrir(tester, LivreClasse.coran);
    await _toucher(tester, _bouton);
    await _toucher(tester, _age(AgeLivre.adultes));
    final int adulte = _page(tester).numero;
    await tester.pump(AppDelais.pageLue * 2);
    await tester.pumpAndSettle();
    expect((await _retenue(LivreClasse.coran)).garde, avant);

    await _toucher(tester, find.byKey(const ValueKey<String>('nav-suivant')));
    await tester.pump(AppDelais.pageLue * 2);
    await tester.pumpAndSettle();
    final PlaceLivre retenue = await _retenue(LivreClasse.coran);
    expect(retenue.page, adulte + 1);
    expect(retenue.pages, startsWith('coran-adultes@'));
  });

  testWidgets('la page d avant reste tant que la nouvelle n est pas lue ; de '
      'deux choix rapproches, le dernier reste', (WidgetTester tester) async {
    final Map<String, Completer<LivreLu>> enRoute =
        <String, Completer<LivreLu>>{
          for (final String f in <String>[
            'priere-adultes-h',
            'priere-adolescents-h',
          ])
            f: Completer<LivreLu>(),
        };
    final Map<String, LivreLu> lus = <String, LivreLu>{
      for (final String f in enRoute.keys) f: _lire(f),
    };
    await _arrete(LivreClasse.priere, 9);
    await _ouvrir(
      tester,
      LivreClasse.priere,
      surcharges: <Override>[
        for (final String f in enRoute.keys)
          livreLuProvider(f).overrideWith((Ref _) => enRoute[f]!.future),
      ],
    );
    await _toucher(tester, _bouton);
    await tester.tap(_age(AgeLivre.adultes));
    await tester.pump();
    await tester.tap(_age(AgeLivre.adolescents));
    await tester.pump();
    // Le choix se voit tout de suite, et la page ne clignote pas.
    expect(_signe(tester).age, AgeLivre.adolescents);
    expect(_page(tester).reglage.age, AgeLivre.enfants);
    expect(find.byKey(PageLivreClasse.contenuKey), findsWidgets);
    expect(find.byKey(PageLivreClasse.chargementKey), findsNothing);

    enRoute['priere-adultes-h']!.complete(lus['priere-adultes-h']);
    await tester.pumpAndSettle();
    expect(_page(tester).reglage.age, AgeLivre.enfants);
    enRoute['priere-adolescents-h']!.complete(lus['priere-adolescents-h']);
    await tester.pumpAndSettle();
    expect(_page(tester).reglage.age, AgeLivre.adolescents);
    expect(_page(tester).numero, 9);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un livre dessine : une fille, la lecture et le sens, d un appui '
      'chacun', (WidgetTester tester) async {
    await _arrete(LivreClasse.priere, 9);
    await _ouvrir(tester, LivreClasse.priere);
    await _toucher(tester, _bouton);
    await _toucher(tester, find.bySemanticsLabel(t.livresClasse.fille));
    expect(_page(tester).reglage.femme, isTrue);
    expect(_signe(tester).femme, isTrue);
    await _toucher(tester, find.byKey(BandeDuMode.lectureKey));
    expect(_page(tester).reglage.lecture, isTrue);
    expect(_page(tester).numero, 9);
    await _toucher(tester, find.byKey(BandeDuMode.lectureKey));
    expect(_page(tester).reglage.lecture, isFalse);
    // Un livre que l'on lit n'a que ses tailles.
    await _arrete(LivreClasse.coran, 9);
    await _ouvrir(tester, LivreClasse.coran);
    await _toucher(tester, _bouton);
    expect(find.byKey(BandeDuMode.agesKey), findsOneWidget);
    expect(find.byKey(BandeDuMode.dessinsKey), findsNothing);
    expect(find.byKey(BandeDuMode.lectureKey), findsNothing);
  });

  testWidgets(
    'la premiere fois, un garcon qui touche « Un garcon » a repondu',
    (WidgetTester tester) async {
      await _ouvrir(tester, LivreClasse.ablutions);
      expect(find.byKey(LecteurLivrePage.choixDessinsKey), findsOneWidget);
      await _toucher(tester, find.text(t.livresClasse.garcon));
      expect(find.byKey(LecteurLivrePage.choixDessinsKey), findsNothing);
      expect(_page(tester).reglage.femme, isFalse);
      await _ouvrir(tester, LivreClasse.priere);
      expect(find.byKey(LecteurLivrePage.choixDessinsKey), findsNothing);
    },
  );

  testWidgets('le lecteur d ecran dit le mode, et si le choix est ouvert', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await _arrete(LivreClasse.priere, 9);
    await _ouvrir(tester, LivreClasse.priere);
    final String nom = t.livresClasse.modeActuel(
      quoi: t.livresClasse.tailleEtDessins,
      choix: t.livresClasse.ageEtPersonne(
        age: t.livresClasse.tailles.enfants,
        personne: t.livresClasse.garcon,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel(nom)),
      isSemantics(isButton: true, hasExpandedState: true, isExpanded: false),
    );
    await _toucher(tester, _bouton);
    expect(
      tester.getSemantics(find.bySemanticsLabel(nom)),
      isSemantics(isButton: true, hasExpandedState: true, isExpanded: true),
    );
    handle.dispose();
  });

  testWidgets('en tres grand texte et en arabe, le signe reste et rien ne '
      'deborde', (WidgetTester tester) async {
    await _arrete(LivreClasse.invocations, 6);
    await _ouvrir(tester, LivreClasse.invocations, texte: 2);
    expect(_signe(tester).age, AgeLivre.enfants);
    expect(
      find.descendant(
        of: _bouton,
        matching: find.text(t.livresClasse.tailles.enfants),
      ),
      findsNothing,
    );
    await _toucher(tester, _bouton);
    expect(tester.takeException(), isNull);

    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
    addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
    for (final Size ecran in _ecrans) {
      await _ouvrir(tester, LivreClasse.invocations, ecran: ecran);
      await _toucher(tester, _bouton);
      await _toucher(tester, _age(AgeLivre.adolescents));
      expect(tester.takeException(), isNull, reason: '$ecran');
    }
  });

  // Relu le 25/12/2026 : a 360 et 130 %, le nom de l'age coupait le titre au
  // milieu des mots ; a 320 et 200 %, le choix ouvert debordait et ne laissait
  // rien de la page.
  for (final AppLocale langue in AppLocale.values) {
    testWidgets('petit telephone, texte agrandi (${langue.languageCode}) : le '
        'titre garde ses mots, rien ne deborde, la page reste assez grande '
        'pour se voir', (WidgetTester tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      for (final Size ecran in const <Size>[Size(320, 568), Size(360, 640)]) {
        for (final double texte in <double>[1, 1.3, 2]) {
          for (final LivreClasse livre in LivreClasse.values) {
            final String raison = '$ecran, $texte, ${livre.name}';
            await carnetSurAppareil(
              _appareil,
              LectureDe(
                mode: const ReglageLivre(age: AgeLivre.adolescents).garde,
              ),
            );
            await _ouvrir(
              tester,
              livre,
              ecran: ecran,
              texte: texte,
              zoneSure: const EdgeInsets.only(top: 24, bottom: 48),
            );
            final Finder page = find.byType(PageLivreClasse).hitTestable();
            final Rect fermee = tester.getRect(page);
            await _toucher(tester, _bouton);
            for (final Key k in <Key>[
              LecteurLivrePage.enteteKey,
              LecteurLivrePage.modeKey,
            ]) {
              expect(
                motsCoupes(tester, find.byKey(k), traitDUnionPermis: true),
                isEmpty,
                reason: raison,
              );
            }
            expect(
              tester
                  .getSize(
                    find.byType(PageLivreClasse, skipOffstage: false).first,
                  )
                  .height,
              greaterThan(200),
              reason: raison,
            );
            // La page peut commencer plus bas : on y descend.
            await tester.drag(
              find.byType(CustomScrollView),
              const Offset(0, -900),
            );
            await tester.pumpAndSettle();
            expect(page, findsOneWidget, reason: raison);
            await tester.drag(
              find.byType(CustomScrollView),
              const Offset(0, 900),
            );
            await tester.pumpAndSettle();
            await _toucher(tester, _bouton);
            expect(tester.getRect(page), fermee, reason: raison);
            expect(tester.takeException(), isNull, reason: raison);
          }
        }
      }
    });
  }

  group('« A dire » : un signe ecrit seul se pose sur une lettre', () {
    test('l allongement sur un alif, un tanwin sur un ba', () {
      expect(
        signesSurUneLettre('\u0653\u00A0: on tient plus longtemps'),
        '\u0627\u0653\u00A0: on tient plus longtemps',
      );
      expect(
        signesSurUneLettre('le signe \u0653 le dit toujours'),
        'le signe \u0627\u0653 le dit toujours',
      );
      expect(
        signesSurUneLettre('(\u08F0 \u08F1 \u08F2)'),
        '(\u0628\u08F0 \u0628\u08F1 \u0628\u08F2)',
      );
    });

    test('un mot garde ses signes, un par un', () {
      for (final String mot in <String>[
        'جَآءَ',
        'ٱلرَّحۡمَٰنِ',
        'عَذَابࣰا',
        'مِنۢ بَعۡدِ',
        'سَوَآءٌ عَلَيۡهِمۡ',
        'ـَ',
      ]) {
        expect(signesSurUneLettre('« $mot »'), '« $mot »');
      }
    });
  });
}
