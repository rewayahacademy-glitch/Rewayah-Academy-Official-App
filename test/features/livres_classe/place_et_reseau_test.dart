// La place lue, quand le reseau manque ou traine pendant qu'on change de taille
// (relecture du 25/12/2026) : on retrouve toujours la meme ligne, et la page
// d'une taille qui n'est pas arrivee ne se garde jamais.

import 'dart:async';
import 'dart:convert' show jsonDecode, utf8;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres/chargeur_livres.dart'
    show EchecLivre, MotifEchecLivre;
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
import 'package:rewayah_academy/features/livres_classe/feuilles_livre_classe.dart';
import 'package:rewayah_academy/features/livres_classe/lecteur_livre_page.dart';
import 'package:rewayah_academy/features/livres_classe/memoire_livres_classe.dart';
import 'package:rewayah_academy/features/livres_classe/mode_du_livre.dart';
import 'package:rewayah_academy/features/livres_classe/page_livre_classe.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_ma_lecture.dart';
import '../../support/livres_du_site.dart';

const List<Size> _ecrans = <Size>[Size(390, 844), Size(1024, 768)];

const ReglageLivre _enfants = ReglageLivre();
const ReglageLivre _ados = ReglageLivre(age: AgeLivre.adolescents);
const ReglageLivre _adultes = ReglageLivre(age: AgeLivre.adultes);

/// L'appareil, garde d'une ouverture a l'autre.
late StockagePreferencesMemoire _appareil;

/// Les fichiers que le reseau ne donne pas.
final Set<String> _coupes = <String>{};

/// Ceux qui arrivent quand on le dit.
final Map<String, Completer<void>> _lents = <String, Completer<void>>{};

/// Ceux que l'application a demandes, dans l'ordre.
final List<String> _demandes = <String>[];

/// Ce que repond le serveur : a-t-on le droit d'ouvrir le livre ?
Future<bool> Function() _acces = () async => true;

final Map<String, LivreLu> _lus = <String, LivreLu>{};

/// Un fichier du site, lu.
LivreLu _lire(String nom) => _lus[nom] ??= LivreLu.depuisJson(
  jsonDecode(
    utf8.decode(
      fichiersDuSite[(fichiersLivresClasse[nom]!.ressource!.source as SourceWeb)
          .chemin]!,
    ),
  ) as Map<String, Object?>,
);

/// Ce que le carnet du compte garde de la place dans [livre].
Future<PlaceLivre?> _place(LivreClasse livre) async {
  final Map<String, Object?> carnet = jsonDecode(
    (await _appareil.lire('lecture.carnet.moi'))!,
  ) as Map<String, Object?>;
  return PlaceLivre.depuis(
    LectureDe.enPlaces(
      (carnet['moi']! as Map<String, Object?>)['places'],
    )[livre.ressourceId]?.endroit,
  );
}

/// Le compte a choisi [mode], et s'est arrete a [place].
Future<void> _garder(LivreClasse livre, ReglageLivre mode, PlaceLivre place) =>
    carnetSurAppareil(
      _appareil,
      LectureDe(
        mode: mode.garde,
        places: placesDe(<PlaceLecture>[
          PlaceLecture(
            ressource: livre.ressourceId,
            le: DateTime.now().toUtc(),
            endroit: place.garde,
          ),
        ]),
      ),
    );

/// La page de [reglage] ou se lit ce que montre la page [page] de [depuis].
int _memeEndroit(
  LivreClasse livre,
  int page,
  ReglageLivre depuis,
  ReglageLivre reglage,
) {
  final VoletLivre avant = depuis.plan(livre).voletDe(page);
  final VoletLivre apres = reglage
      .plan(livre)
      .volets
      .firstWhere((VoletLivre v) => v.partie == avant.partie);
  final LieuLivre lieu = _lire(avant.fichier)
      .page('', page - avant.etat.premier + 1)
      .lieu;
  return apres.etat.premier + _lire(apres.fichier).pageDe(lieu, '') - 1;
}

/// Ouvre [livre] ; [ouvert] le ferme et le rouvre dans la meme application.
Future<void> _ouvrir(
  WidgetTester tester,
  LivreClasse livre, {
  required Size ecran,
  double texte = 1,
  ValueNotifier<bool>? ouvert,
  FauxMaLecture? compte,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  fixerVueCapture(tester, ecran, 1);
  await tester.pumpWidget(
    hoteCapture(
      ouvert == null
          ? LecteurLivrePage(livre: livre, onRetour: () {})
          : ValueListenableBuilder<bool>(
              valueListenable: ouvert,
              builder: (BuildContext _, bool la, Widget? _) => la
                  ? LecteurLivrePage(livre: livre, onRetour: () {})
                  : const SizedBox.shrink(),
            ),
      echelleTexte: texte,
      surcharges: <Override>[
        feuilleEnseignantPermiseProvider.overrideWithValue(false),
        memoireLivresClasseProvider.overrideWithValue(
          MemoireLivresClasse(_appareil, 'moi'),
        ),
        ...lecteurConnecte(compte: compte, appareil: _appareil),
        accesLivreClasseProvider.overrideWith(
          (Ref _, LivreClasse _) => _acces(),
        ),
        livreLuProvider.overrideWith((Ref _, String nom) async {
          _demandes.add(nom);
          await _lents[nom]?.future;
          if (_coupes.contains(nom)) {
            throw const EchecLivre(MotifEchecLivre.reseau, 'coupe');
          }
          return _lire(nom);
        }),
      ],
    ),
  );
  await _attendre(tester);
}

/// Le temps qu'une page se garde, largement ; une attente qui tourne n'arrete
/// pas l'essai.
Future<void> _attendre(WidgetTester tester) async {
  for (int i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// La personne lisait [page] de [livre], dans [reglage].
Future<void> _lisait(
  LivreClasse livre,
  int page, {
  ReglageLivre reglage = _enfants,
  ReglageLivre? choisi,
}) async {
  final VoletLivre volet = reglage.plan(livre).voletDe(page);
  await _garder(
    livre,
    choisi ?? reglage,
    PlaceLivre(
      partie: volet.partie,
      pages: PlaceLivre.pagesDe(livre, volet),
      page: page,
      lieu: _lire(volet.fichier).page('', page - volet.etat.premier + 1).lieu,
    ),
  );
}

Future<void> _ouvrirLeChoix(WidgetTester tester) async {
  await tester.tap(find.byKey(LecteurLivrePage.reglagesKey));
  await _attendre(tester);
}

/// Touche l'age [a], dans le choix ouvert.
Future<void> _choisir(WidgetTester tester, AgeLivre a) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(BandeDuMode.agesKey),
      matching: find.text(switch (a) {
        AgeLivre.enfants => t.livresClasse.tailles.enfants,
        AgeLivre.adolescents => t.livresClasse.tailles.adolescents,
        AgeLivre.adultes => t.livresClasse.tailles.adultes,
      }),
    ),
  );
  await tester.pump();
}

/// Les numeros des pages montrees ; aucune tant que l'endroit se cherche.
List<int> _pages(WidgetTester tester) => <int>[
  for (final PageLivreClasse p in tester.widgetList<PageLivreClasse>(
    find.byType(PageLivreClasse).hitTestable(),
  ))
    p.numero,
];

/// Les numeros des pages en face de soi, meme plus hautes que l'ecran.
List<int> _enFace(WidgetTester tester) {
  final double large =
      tester.view.physicalSize.width / tester.view.devicePixelRatio;
  return <int>[
    for (final Element e in find.byType(PageLivreClasse).evaluate())
      if ((e.renderObject! as RenderBox)
              .localToGlobal(e.size!.center(Offset.zero))
              .dx
          case final double x when x > 0 && x < large)
        (e.widget as PageLivreClasse).numero,
  ]..sort();
}

final Finder _reessayer = find
    .byKey(const ValueKey<String>('page-livre-reessayer'))
    .hitTestable();

void main() {
  setUpAll(() async {
    servirLeTexteDuCoran();
    await chargerPolicesDuDepot();
  });
  setUp(() {
    _appareil = StockagePreferencesMemoire();
    _coupes.clear();
    _lents.clear();
    _demandes.clear();
    _acces = () async => true;
  });

  for (final Size ecran in _ecrans) {
    final String ou = '${ecran.width.toInt()}';
    // La page 60 des enfants : Al-Buruj, la fin.
    const int lue = 60;
    final int adulte = _memeEndroit(LivreClasse.coran, lue, _enfants, _adultes);
    final int ado = _memeEndroit(LivreClasse.coran, lue, _enfants, _ados);

    testWidgets('$ou : une taille choisie, arrivee ou non, ne change pas la '
        'place ; « Reessayer » rend la meme ligne', (
      WidgetTester tester,
    ) async {
      await _lisait(LivreClasse.coran, lue);
      final String gardee = (await _place(LivreClasse.coran))!.garde;
      await _ouvrir(tester, LivreClasse.coran, ecran: ecran);
      _coupes.add('coran-adolescents');
      await _ouvrirLeChoix(tester);
      await _choisir(tester, AgeLivre.adultes);
      await _attendre(tester);
      expect(_pages(tester), contains(adulte));

      await _choisir(tester, AgeLivre.adolescents);
      await _attendre(tester);
      expect(_reessayer, findsOneWidget);
      // Rien de faux ne se dit : pas de « page 1 » qu'on n'a pas ouverte.
      expect(find.textContaining('113'), findsNothing);
      expect((await _place(LivreClasse.coran))!.garde, gardee);

      // Le reseau revient : la meme ligne.
      _coupes.clear();
      await tester.tap(_reessayer);
      await _attendre(tester);
      expect(_pages(tester), contains(ado));
      await _choisir(tester, AgeLivre.enfants);
      await _attendre(tester);
      expect(_pages(tester), contains(lue));
      expect((await _place(LivreClasse.coran))!.garde, gardee);
      expect(tester.takeException(), isNull);
    });

    for (final (ReglageLivre mode, int page) in <(ReglageLivre, int)>[
      (_adultes, adulte),
      (_enfants, lue),
    ]) {
      for (final ReglageLivre compteDans in <ReglageLivre>[
        _enfants,
        _adultes,
      ]) {
        testWidgets('$ou : le compte repond tard, place comptee en '
            '${compteDans.age.name}, livre montre en ${mode.age.name} : on va a '
            'sa ligne, et rien ne s ecrit', (WidgetTester tester) async {
          final int numero = compteDans == _enfants ? lue : adulte;
          final VoletLivre volet = compteDans
              .plan(LivreClasse.coran)
              .voletDe(numero);
          final Completer<void> reponse = Completer<void>();
          final FauxMaLecture compte = FauxMaLecture(
            moi: LectureDe(
              mode: mode.garde,
              places: placesDe(<PlaceLecture>[
                PlaceLecture(
                  ressource: LivreClasse.coran.ressourceId,
                  le: DateTime.now().toUtc(),
                  endroit: PlaceLivre(
                    partie: volet.partie,
                    pages: PlaceLivre.pagesDe(LivreClasse.coran, volet),
                    page: numero,
                    lieu:
                        _lire(
                              _enfants
                                  .plan(LivreClasse.coran)
                                  .voletDe(lue)
                                  .fichier,
                            )
                            .page(
                              '',
                              lue -
                                  _enfants
                                      .plan(LivreClasse.coran)
                                      .voletDe(lue)
                                      .etat
                                      .premier +
                                  1,
                            )
                            .lieu,
                  ).garde,
                ),
              ]),
            ),
          )..attente = reponse;
          final ValueNotifier<bool> ouvert = ValueNotifier<bool>(true);
          addTearDown(ouvert.dispose);
          await _ouvrir(
            tester,
            LivreClasse.coran,
            ecran: ecran,
            ouvert: ouvert,
            compte: compte,
          );
          expect(_pages(tester), contains(1));
          reponse.complete();
          await _attendre(tester);
          expect(_pages(tester), contains(page));
          await _attendre(tester);
          ouvert.value = false;
          await _attendre(tester);
          expect(compte.envois, isEmpty);
          expect(tester.takeException(), isNull);
        });
      }
    }

    // Le serveur tarde a dire qu'on a le droit d'ouvrir le livre, ou son fichier
    // tarde a venir ; le compte repond avant que le livre soit pret, ou apres.
    for (final bool droit in <bool>[true, false]) {
      for (final bool tot in <bool>[true, false]) {
        testWidgets(
          '$ou : ${droit ? 'le droit' : 'le fichier'} tarde, le compte '
          'repond ${tot ? 'tot' : 'ensuite'} ; la page lue ailleurs se propose '
          'une fois qu on voit le livre',
          (WidgetTester tester) async {
            const LivreClasse livre = LivreClasse.coran;
            PlaceLecture page(int numero, Duration age) {
              final VoletLivre volet = _enfants.plan(livre).voletDe(numero);
              return PlaceLecture(
                ressource: livre.ressourceId,
                le: DateTime.now().toUtc().subtract(age),
                endroit: PlaceLivre(
                  partie: volet.partie,
                  pages: PlaceLivre.pagesDe(livre, volet),
                  page: numero,
                  lieu: _lire(volet.fichier)
                      .page('', numero - volet.etat.premier + 1)
                      .lieu,
                ).garde,
              );
            }

            // La page 60 se lisait ici, sans reseau ; la 20, sur la tablette. Le
            // livre se montre dans une autre taille : il faut son fichier pour s'y
            // retrouver.
            await carnetSurAppareil(
              _appareil,
              LectureDe(
                mode: _adultes.garde,
                places: placesDe(<PlaceLecture>[
                  page(lue, const Duration(minutes: 5)).avec(aEnvoyer: true),
                ]),
              ),
            );
            final Completer<void> reponse = Completer<void>();
            final FauxMaLecture compte = FauxMaLecture(
              moi: LectureDe(
                mode: _adultes.garde,
                places: placesDe(<PlaceLecture>[
                  page(20, const Duration(hours: 1)),
                ]),
              ),
            )..attente = tot ? null : reponse;
            final Completer<bool> arrive = Completer<bool>();
            droit
                ? _acces = () => arrive.future
                : _lents['coran-adultes'] = arrive;
            await _ouvrir(tester, livre, ecran: ecran, compte: compte);
            if (!tot) reponse.complete();
            for (int i = 0; i < 4; i++) {
              await _attendre(tester);
            }
            expect(_pages(tester), isEmpty);

            arrive.complete(true);
            final Finder revenir = find
                .text(
                  t.salle.coranEleve.revenirPage(
                    page: _memeEndroit(livre, 20, _enfants, _adultes),
                  ),
                )
                .hitTestable();
            await _attendre(tester);
            expect(_pages(tester), contains(adulte));
            expect(revenir, findsOneWidget);
            await _attendre(tester);
            await _attendre(tester);
            expect(revenir, findsNothing, reason: 'elle s efface seule');
            expect(compte.envois, isEmpty);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('$ou : changer de taille ne retient pas la languette : elle '
        's efface six secondes apres s etre montree', (
      WidgetTester tester,
    ) async {
      const LivreClasse livre = LivreClasse.coran;
      final VoletLivre volet = _enfants.plan(livre).voletDe(lue);
      final Completer<void> reponse = Completer<void>();
      final FauxMaLecture compte = FauxMaLecture(
        moi: LectureDe(
          mode: _enfants.garde,
          places: placesDe(<PlaceLecture>[
            PlaceLecture(
              ressource: livre.ressourceId,
              le: DateTime.now().toUtc(),
              endroit: PlaceLivre(
                partie: volet.partie,
                pages: PlaceLivre.pagesDe(livre, volet),
                page: lue,
                lieu: _lire(volet.fichier)
                    .page('', lue - volet.etat.premier + 1)
                    .lieu,
              ).garde,
            ),
          ]),
        ),
      )..attente = reponse;
      await _ouvrir(tester, livre, ecran: ecran, compte: compte);
      expect(_pages(tester), contains(1));
      reponse.complete();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      final Finder revenir = find.text(t.salle.coranEleve.revenirPage(page: 1));
      expect(revenir, findsOneWidget);
      await _ouvrirLeChoix(tester);
      await _choisir(tester, AgeLivre.adultes);
      await _attendre(tester);
      expect(_pages(tester), contains(adulte));
      expect(revenir, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$ou : une taille qui n arrive pas se dit dans une feuille, '
        'pas sur tout l ecran, meme en tres grand texte', (
      WidgetTester tester,
    ) async {
      _coupes.add('coran-enfants');
      await _lisait(LivreClasse.coran, lue, choisi: _enfants, reglage: _ados);
      for (final double texte in <double>[1, 2]) {
        await _ouvrir(tester, LivreClasse.coran, ecran: ecran, texte: texte);
        final Size feuille = tester.getSize(
          find.byKey(PageLivreClasse.erreurKey),
        );
        expect(
          feuille.width / feuille.height,
          closeTo(1000 / 1700, 0.02),
          reason: '$texte',
        );
        expect(tester.takeException(), isNull, reason: '$texte');
      }
    });

    testWidgets('$ou : une taille qui n arrive pas, puis le livre se rouvre '
        'avec le reseau : la meme ligne', (WidgetTester tester) async {
      await _lisait(LivreClasse.coran, lue);
      await _ouvrir(tester, LivreClasse.coran, ecran: ecran);
      _coupes.add('coran-adolescents');
      await _ouvrirLeChoix(tester);
      await _choisir(tester, AgeLivre.adultes);
      await _attendre(tester);
      await _choisir(tester, AgeLivre.adolescents);
      await _attendre(tester);
      _coupes.clear();
      await _ouvrir(tester, LivreClasse.coran, ecran: ecran);
      expect(_pages(tester), contains(ado));
      expect(tester.takeException(), isNull);
    });

    testWidgets('$ou : une taille qui n arrive pas, puis on revient a la '
        'sienne : la meme page', (WidgetTester tester) async {
      await _lisait(LivreClasse.coran, lue);
      await _ouvrir(tester, LivreClasse.coran, ecran: ecran);
      _coupes.add('coran-adolescents');
      await _ouvrirLeChoix(tester);
      await _choisir(tester, AgeLivre.adolescents);
      await _attendre(tester);
      await _choisir(tester, AgeLivre.enfants);
      await _attendre(tester);
      expect(_pages(tester), contains(lue));
      expect((await _place(LivreClasse.coran))!.page, lue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$ou : le livre s ouvre dans une taille qui n arrive pas : la '
        'place reste, « Reessayer » la rend, et sa taille aussi', (
      WidgetTester tester,
    ) async {
      // Il lisait en « 6 a 13 ans », et a choisi depuis « 14 a 17 ans ».
      await _lisait(LivreClasse.coran, lue, choisi: _ados);
      final String gardee = (await _place(LivreClasse.coran))!.garde;
      _coupes.add('coran-adolescents');
      await _ouvrir(tester, LivreClasse.coran, ecran: ecran);
      expect(_reessayer, findsOneWidget);
      expect((await _place(LivreClasse.coran))!.garde, gardee);

      // Sa taille d'avant : sa page.
      await _ouvrirLeChoix(tester);
      await _choisir(tester, AgeLivre.enfants);
      await _attendre(tester);
      expect(_pages(tester), contains(lue));
      expect((await _place(LivreClasse.coran))!.page, lue);

      // Et de nouveau, avec « Reessayer ».
      await _lisait(LivreClasse.coran, lue, choisi: _ados);
      await _ouvrir(tester, LivreClasse.coran, ecran: ecran);
      _coupes.clear();
      await tester.tap(_reessayer);
      await _attendre(tester);
      expect(_pages(tester), contains(ado));
      expect((await _place(LivreClasse.coran))!.garde, gardee);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$ou : ouvert dans une autre taille, puis dans la sienne : sa '
        'page, pas la premiere de la grande page', (WidgetTester tester) async {
      // Une page d'enfant qui ne commence pas la page d'adulte qui la montre.
      final int milieu = <int>[
        for (int p = 2; p <= _enfants.plan(LivreClasse.coran).dernier; p++)
          if (_memeEndroit(LivreClasse.coran, p, _enfants, _adultes) ==
              _memeEndroit(LivreClasse.coran, p - 1, _enfants, _adultes))
            p,
      ].first;
      await _lisait(LivreClasse.coran, milieu, choisi: _adultes);
      await _ouvrir(tester, LivreClasse.coran, ecran: ecran);
      expect(
        _pages(tester),
        contains(_memeEndroit(LivreClasse.coran, milieu, _enfants, _adultes)),
      );
      await _ouvrirLeChoix(tester);
      await _choisir(tester, AgeLivre.enfants);
      await _attendre(tester);
      expect((await _place(LivreClasse.coran))!.page, milieu);
      expect(_pages(tester), contains(milieu));
      expect(tester.takeException(), isNull);
    });

    testWidgets('$ou : sans reseau a l ouverture, une autre taille deja sur '
        'l appareil s ouvre a la meme ligne', (WidgetTester tester) async {
      await _lisait(LivreClasse.coran, lue);
      _coupes.add('coran-enfants');
      await _ouvrir(tester, LivreClasse.coran, ecran: ecran);
      expect(_reessayer, findsWidgets);
      await _ouvrirLeChoix(tester);
      await _choisir(tester, AgeLivre.adultes);
      await _attendre(tester);
      expect(_pages(tester), contains(adulte));
      expect((await _place(LivreClasse.coran))!.page, lue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$ou : quand rien n arrive, une page choisie dans « Aller a » '
        'est la bonne, la premiere aussi', (WidgetTester tester) async {
      await _lisait(LivreClasse.coran, lue, choisi: _ados);
      _coupes.add('coran-adolescents');
      await _ouvrir(tester, LivreClasse.coran, ecran: ecran);
      await tester.tap(find.byKey(LecteurLivrePage.allerAKey));
      await _attendre(tester);
      tester
          .widget<FeuilleAllerALivre>(find.byType(FeuilleAllerALivre))
          .onChoisir(1);
      Navigator.of(tester.element(find.byType(FeuilleAllerALivre))).pop();
      await _attendre(tester);
      _coupes.clear();
      await tester.tap(_reessayer.first);
      await _attendre(tester);
      expect(_pages(tester), contains(1));
      expect(find.byKey(PageLivreClasse.contenuKey), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$ou : un livre dessine, remis en page depuis et pas arrive : '
        'd autres dessins, puis la meme place', (WidgetTester tester) async {
      const LivreClasse livre = LivreClasse.priere;
      const LieuLivre ici = LieuLivre(4);
      final VoletLivre volet = _enfants.plan(livre).volets.first;
      final int voulue = _lire(volet.fichier).pageDe(ici, '');
      expect(voulue, greaterThan(2));
      await _garder(
        livre,
        _enfants,
        const PlaceLivre(
          partie: PartieLivre.priere,
          pages: 'priere-enfants-h@00000000',
          page: 2,
          lieu: ici,
        ),
      );
      _coupes.add('priere-enfants-h');
      await _ouvrir(tester, livre, ecran: ecran);
      expect(_reessayer, findsOneWidget);
      await _ouvrirLeChoix(tester);
      await tester.tap(find.bySemanticsLabel(t.livresClasse.fille));
      await _attendre(tester);
      expect(_pages(tester), contains(voulue));
      expect((await _place(livre))!.page, 2);
      // La page suivante se garde dans l'edition d'aujourd'hui.
      await tester.tap(find.bySemanticsLabel(t.eleve.coran.pageSuivante).first);
      await _attendre(tester);
      final PlaceLivre apres = (await _place(livre))!;
      expect(apres.page, greaterThan(voulue));
      expect(apres.pages, isNot(contains('00000000')));
      expect(tester.takeException(), isNull);
    });

    testWidgets('$ou : un livre pas arrive se redemande quand on le rouvre, '
        'sans toucher « Reessayer »', (WidgetTester tester) async {
      await _lisait(LivreClasse.coran, lue);
      _coupes.add('coran-enfants');
      final ValueNotifier<bool> ouvert = ValueNotifier<bool>(true);
      addTearDown(ouvert.dispose);
      await _ouvrir(tester, LivreClasse.coran, ecran: ecran, ouvert: ouvert);
      expect(_reessayer, findsWidgets);
      ouvert.value = false;
      await _attendre(tester);
      _coupes.clear();
      ouvert.value = true;
      await _attendre(tester);
      expect(_reessayer, findsNothing);
      expect(_pages(tester), contains(lue));
      expect(tester.takeException(), isNull);
    });

    for (final (String quoi, bool ancienLent) in <(String, bool)>[
      ('', false),
      (', la partie choisie encore en route', true),
    ]) {
      testWidgets('$ou : une partie choisie pendant qu une taille arrive : la '
          'bonne lecon$quoi', (WidgetTester tester) async {
        const LivreClasse livre = LivreClasse.apprendre;
        await _lisait(livre, 5);
        final PlanLivre plan = _enfants.plan(livre);
        final VoletLivre la = plan.volets.firstWhere(
          (VoletLivre v) => v.partie == PartieLivre.sourates,
        );
        // Une page du milieu d'une autre partie.
        final int choisie = (la.etat.premier + la.etat.dernier) ~/ 2;
        final int voulue = _memeEndroit(livre, choisie, _enfants, _adultes);
        for (final VoletLivre v in _adultes.plan(livre).ouverts) {
          _lents[v.fichier] = Completer<void>();
        }
        if (ancienLent) _lents[la.fichier] = Completer<void>();
        await _ouvrir(tester, livre, ecran: ecran);
        await _ouvrirLeChoix(tester);
        await _choisir(tester, AgeLivre.adultes);

        await tester.tap(find.byKey(LecteurLivrePage.allerAKey));
        await _attendre(tester);
        tester
            .widget<FeuilleAllerALivre>(find.byType(FeuilleAllerALivre))
            .onChoisir(choisie);
        Navigator.of(tester.element(find.byType(FeuilleAllerALivre))).pop();
        await _attendre(tester);
        for (final Completer<void> c in _lents.values) {
          c.complete();
          await _attendre(tester);
        }
        expect(_pages(tester), contains(voulue));
        expect((await _place(livre))!.page, voulue);
        await _ouvrir(tester, livre, ecran: ecran);
        expect(_pages(tester), contains(voulue));
        expect(tester.takeException(), isNull);
      });
    }

    // Relu le 25/12/2026, a 2 h : la feuille rendait un numero de l'ancienne
    // taille, lu dans la nouvelle.
    testWidgets('$ou : « Aller a » ouverte pendant qu une taille arrive : la '
        'lecon touchee, pas son numero d avant', (WidgetTester tester) async {
      const LivreClasse livre = LivreClasse.apprendre;
      await _lisait(livre, 5);
      _lents['lettres-adultes'] = Completer<void>();
      await _ouvrir(tester, livre, ecran: ecran);
      await _ouvrirLeChoix(tester);
      await _choisir(tester, AgeLivre.adultes);
      await tester.tap(find.byKey(LecteurLivrePage.allerAKey));
      await _attendre(tester);
      // Une lecon dont la page n'est pas la meme pour un enfant et un adulte.
      final int choisie = <int>[
        for (final ChapitreLivre c in _lire(
          'lettres-enfants',
        ).chapitres('').skip(6))
          if (_memeEndroit(livre, c.page, _enfants, _adultes) != c.page) c.page,
      ].first;
      final int voulue = _memeEndroit(livre, choisie, _enfants, _adultes);
      _lents['lettres-adultes']!.complete();
      await _attendre(tester);
      final Finder ligne = find.byKey(FeuilleAllerALivre.cleEntree(choisie));
      await tester.ensureVisible(ligne);
      await tester.pump();
      await tester.tap(ligne);
      await _attendre(tester);
      expect(_pages(tester), contains(voulue));
      expect((await _place(livre))!.page, voulue);
      await _ouvrir(tester, livre, ecran: ecran);
      expect(_pages(tester), contains(voulue));
      expect(tester.takeException(), isNull);
    });

    for (final (String quoi, bool arrive) in <(String, bool)>[
      ('la sienne n arrive jamais', false),
      ('la sienne arrive enfin', true),
    ]) {
      testWidgets('$ou : une page tournee pendant qu une taille arrive, $quoi : '
          'jamais la page 1', (WidgetTester tester) async {
        await _lisait(LivreClasse.coran, lue);
        final String gardee = (await _place(LivreClasse.coran))!.garde;
        if (arrive) {
          _lents['coran-enfants'] = Completer<void>();
        } else {
          _coupes.add('coran-enfants');
        }
        _lents['coran-adultes'] = Completer<void>();
        await _ouvrir(tester, LivreClasse.coran, ecran: ecran);
        await _ouvrirLeChoix(tester);
        await _choisir(tester, AgeLivre.adultes);
        await tester.tap(
          find.bySemanticsLabel(t.eleve.coran.pageSuivante).first,
        );
        await tester.pump(const Duration(milliseconds: 400));
        _lents['coran-enfants']?.complete();
        await tester.pump();
        _lents['coran-adultes']!.complete();
        await _attendre(tester);
        final List<int> montrees = _pages(tester);
        final int suivante = _memeEndroit(
          LivreClasse.coran,
          // Une page seule, ou la premiere des deux qui suivent.
          ecran.width < 600 ? lue + 1 : lue + 1,
          _enfants,
          _adultes,
        );
        expect(montrees, isNot(contains(1)));
        final PlaceLivre apres = (await _place(LivreClasse.coran))!;
        if (arrive) {
          expect(montrees, contains(suivante));
          expect(apres.page, suivante);
        } else {
          // Sa ligne ne se saura pas : tout pres, et rien de faux ne se garde.
          expect(
            montrees.any((int p) => (p - suivante).abs() <= 1),
            isTrue,
            reason: '$montrees, pres de $suivante',
          );
          expect(apres.garde, gardee);
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('$ou : une page tournee, puis aussitot une taille qui n arrive '
        'pas : c est la page tournee qui se garde', (
      WidgetTester tester,
    ) async {
      await _lisait(LivreClasse.coran, lue);
      await _ouvrir(tester, LivreClasse.coran, ecran: ecran);
      _coupes.add('coran-adolescents');
      await tester.tap(find.bySemanticsLabel(t.eleve.coran.pageSuivante).first);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(LecteurLivrePage.reglagesKey));
      await tester.pump(const Duration(milliseconds: 100));
      await _choisir(tester, AgeLivre.adolescents);
      await _attendre(tester);
      expect(_reessayer, findsWidgets);
      final PlaceLivre gardee = (await _place(LivreClasse.coran))!;
      expect(gardee.page, lue + 1);
      expect(gardee.pages, startsWith('coran-enfants@'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('$ou : sans reseau, une page tournee puis une autre taille ; '
        '« Reessayer » rend la ligne exacte', (WidgetTester tester) async {
      await _lisait(LivreClasse.coran, lue);
      _coupes.addAll(<String>['coran-enfants', 'coran-adultes']);
      await _ouvrir(tester, LivreClasse.coran, ecran: ecran);
      await tester.tap(find.bySemanticsLabel(t.eleve.coran.pageSuivante).first);
      await _attendre(tester);
      await _ouvrirLeChoix(tester);
      await _choisir(tester, AgeLivre.adultes);
      await _attendre(tester);
      expect(_reessayer, findsOneWidget);
      // Le reseau revient : la page d'ou l'on vient aussi, elle dit la ligne.
      _coupes.clear();
      await tester.tap(_reessayer);
      await _attendre(tester);
      final int suivante = _memeEndroit(
        LivreClasse.coran,
        lue + 1,
        _enfants,
        _adultes,
      );
      expect(_pages(tester), contains(suivante));
      expect((await _place(LivreClasse.coran))!.page, suivante);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$ou : un livre refuse ne se telecharge pas', (
      WidgetTester tester,
    ) async {
      final Completer<bool> reponse = Completer<bool>();
      _acces = () => reponse.future;
      await _lisait(LivreClasse.coran, lue);
      await _ouvrir(tester, LivreClasse.coran, ecran: ecran);
      expect(_demandes, isEmpty, reason: 'le serveur n a pas encore repondu');
      reponse.complete(false);
      await _attendre(tester);
      expect(find.text(t.tc.bibliotheque.introuvable.message), findsOneWidget);
      expect(_demandes, isEmpty);
    });
  }

  // Les memes suites que `endroit_du_lecteur_test.dart`, moins nombreuses, avec
  // de vrais gestes : le doigt, les fleches, le choix de la taille, une feuille
  // « Aller a » qui reste ouverte pendant que le reseau repond, le livre quitte
  // aussitot une page tournee, et rouvert. La verite est tenue a cote : elle ne se relit
  // jamais dans ce que l'application a garde.
  for (final (String forme, Size ecran) in <(String, Size)>[
    ('telephone', const Size(390, 844)),
    ('telephone couche', const Size(844, 390)),
    ('tablette', const Size(1024, 768)),
  ]) {
    for (final LivreClasse livre in <LivreClasse>[
      LivreClasse.coran,
      LivreClasse.apprendre,
    ]) {
      testWidgets('au hasard, ${livre.name}, $forme : toujours la meme ligne', (
        WidgetTester tester,
      ) async {
        int montrees = 0, rouverts = 0, choisies = 0, sautees = 0, proches = 0;
        for (int graine = 0; graine < 10; graine++) {
          final math.Random hasard = math.Random(graine);
          _appareil = StockagePreferencesMemoire();
          _coupes.clear();
          _lents.clear();
          final List<String> suite = <String>[];
          String dit(String quoi) =>
              '$quoi, graine $graine\n${suite.join('\n')}';
          const List<ReglageLivre> tailles = <ReglageLivre>[
            _enfants,
            _ados,
            _adultes,
          ];
          // Chaque fichier vient tout de suite, plus tard, ou jamais.
          for (final ReglageLivre r in tailles) {
            for (final VoletLivre v in r.plan(livre).ouverts) {
              switch (hasard.nextInt(4)) {
                case 0:
                  _coupes.add(v.fichier);
                case 1 || 2:
                  _lents[v.fichier] = Completer<void>();
              }
            }
          }
          ReglageLivre dans = tailles[hasard.nextInt(3)];
          PlanLivre plan = dans.plan(livre);
          int vraie = plan.numero(hasard.nextInt(plan.pages));
          await _lisait(livre, vraie, reglage: dans, choisi: _enfants);
          suite.add(
            'lisait $vraie (${dans.garde}), coupes $_coupes, '
            'lents ${_lents.keys}',
          );
          final ValueNotifier<bool> ouvert = ValueNotifier<bool>(true);
          await _ouvrir(tester, livre, ecran: ecran, ouvert: ouvert);

          // Vrai quand sa ligne est gardee avec elle : une place rouverte.
          bool ligneGardee = true;
          // La derniere verite dont la page a ete lue : la fermeture la garde.
          (int, ReglageLivre) lue = (vraie, dans);

          int attendue(ReglageLivre r) =>
              r.age == dans.age ? vraie : _memeEndroit(livre, vraie, dans, r);
          // Peut-on savoir a coup sur ou l'on est, dans [r] ?
          bool seSait(ReglageLivre r) {
            final VoletLivre v = dans.plan(livre).voletDe(vraie);
            return ligneGardee ||
                r.age == dans.age ||
                vraie == v.etat.premier ||
                (!_coupes.contains(v.fichier) &&
                    (_lents[v.fichier]?.isCompleted ?? true));
          }

          ReglageLivre montre() => tester
              .widgetList<PageLivreClasse>(find.byType(PageLivreClasse))
              .first
              .reglage;
          void verifier() {
            expect(tester.takeException(), isNull, reason: dit('exception'));
            final List<int> pages = _enFace(tester);
            if (pages.isEmpty) return;
            montrees++;
            final ReglageLivre r = montre();
            if (seSait(r)) {
              expect(pages, contains(attendue(r)), reason: dit('la page'));
              if (find
                  .byKey(PageLivreClasse.contenuKey)
                  .evaluate()
                  .isNotEmpty) {
                lue = (vraie, dans);
              }
              return;
            }
            // Sa ligne ne peut pas se lire : une page proche, et la verite n'a
            // pas change.
            proches++;
            final VoletLivre v = r.plan(livre).voletDe(attendue(r));
            final int ecart = pages
                .map((int p) => (p - attendue(r)).abs())
                .reduce(math.min);
            expect(
              ecart,
              lessThanOrEqualTo(math.max(2, v.etat.pages ~/ 5)),
              reason: dit('page $pages, attendue ${attendue(r)}'),
            );
          }

          Future<void> fermerEtRouvrir() async {
            (vraie, dans) = lue;
            ligneGardee = true;
            ouvert.value = false;
            await tester.pump();
            await tester.pump();
            ouvert.value = true;
            rouverts++;
          }

          verifier();
          for (int pas = 0; pas < 12; pas++) {
            final List<int> pages = _enFace(tester);
            switch (hasard.nextInt(7)) {
              case 0 || 1
                  when _lents.values.any((Completer<void> c) => !c.isCompleted):
                final List<String> route = <String>[
                  for (final MapEntry<String, Completer<void>> e
                      in _lents.entries)
                    if (!e.value.isCompleted) e.key,
                ];
                final String nom = route[hasard.nextInt(route.length)];
                if (hasard.nextInt(4) == 0) _coupes.add(nom);
                suite.add(
                  '$nom ${_coupes.contains(nom) ? 'manque' : 'arrive'}',
                );
                _lents[nom]!.complete();
              case 2 || 3 when pages.isNotEmpty:
                final ReglageLivre r = montre();
                final int? suivante = hasard.nextInt(3) > 0
                    ? r.plan(livre).apres(pages.last)
                    : r.plan(livre).avant(pages.first);
                if (suivante == null) continue;
                suite.add('tourner vers $suivante');
                final bool avance = suivante > pages.last;
                if (ecran.height < 500) {
                  // Le haut de la page, sous l'en-tete ; un livre arabe avance
                  // vers la droite.
                  await tester.dragFrom(
                    Offset(ecran.width / 2, ecran.height - 60),
                    Offset(avance ? 500 : -500, 0),
                  );
                } else {
                  await tester.tap(
                    find
                        .bySemanticsLabel(
                          avance
                              ? t.eleve.coran.pageSuivante
                              : t.eleve.coran.pagePrecedente,
                        )
                        .hitTestable()
                        .first,
                  );
                }
                vraie = suivante;
                dans = r;
                ligneGardee = false;
                if (ecran.height > 500 && hasard.nextInt(4) == 0) {
                  // Quitter aussitot : la page qu'on vient de tourner est celle
                  // ou l'on s'arrete, si elle est la.
                  await tester.pump();
                  await tester.pump(AppDelais.pageLue ~/ 4);
                  final String nom = r.plan(livre).voletDe(vraie).fichier;
                  if (!_coupes.contains(nom) &&
                      (_lents[nom]?.isCompleted ?? true)) {
                    lue = (vraie, dans);
                  }
                  suite.add('quitter aussitot, rouvrir');
                  await fermerEtRouvrir();
                }
              case 4 || 5:
                if (find.byKey(BandeDuMode.agesKey).evaluate().isEmpty) {
                  await _ouvrirLeChoix(tester);
                }
                final AgeLivre a = AgeLivre.values[hasard.nextInt(3)];
                suite.add('choisir ${a.name}');
                await tester.ensureVisible(find.byKey(BandeDuMode.agesKey));
                await tester.pump();
                await _choisir(tester, a);
                choisies++;
              case 6 when hasard.nextBool():
                suite.add('fermer, rouvrir');
                await fermerEtRouvrir();
              default:
                // « Aller a », pendant que le reseau repond.
                if (pages.isEmpty) continue;
                final ReglageLivre r = montre();
                await tester.tap(find.byKey(LecteurLivrePage.allerAKey));
                await _attendre(tester);
                for (final Completer<void> c in _lents.values) {
                  if (!c.isCompleted && hasard.nextBool()) c.complete();
                }
                await _attendre(tester);
                plan = r.plan(livre);
                final int choisie = plan.numero(hasard.nextInt(plan.pages));
                suite.add('aller a $choisie (${r.garde})');
                final FeuilleAllerALivre feuille = tester
                    .widget<FeuilleAllerALivre>(
                      find.byType(FeuilleAllerALivre),
                    );
                expect(feuille.reglage, r, reason: dit('la feuille'));
                feuille.onChoisir(choisie);
                Navigator.of(tester.element(find.byType(FeuilleAllerALivre)))
                    .pop();
                vraie = choisie;
                dans = r;
                ligneGardee = false;
                sautees++;
            }
            await _attendre(tester);
            verifier();
          }
          // Tout arrive : la ligne est la, et c'est elle qui se garde.
          _coupes.clear();
          for (final Completer<void> c in _lents.values) {
            if (!c.isCompleted) c.complete();
          }
          await _attendre(tester);
          if (_reessayer.evaluate().isNotEmpty) {
            await tester.tap(_reessayer.first);
            await _attendre(tester);
          }
          suite.add('tout arrive');
          verifier();
          expect(_enFace(tester), isNotEmpty, reason: dit('rien ne se montre'));
          await tester.pumpWidget(const SizedBox.shrink());
          ouvert.dispose();
        }
        expect(montrees, greaterThan(80));
        expect(choisies, greaterThan(15));
        expect(rouverts, greaterThan(3));
        expect(sautees, greaterThan(3));
        expect(proches, lessThan(montrees ~/ 4));
      });
    }
  }
}
