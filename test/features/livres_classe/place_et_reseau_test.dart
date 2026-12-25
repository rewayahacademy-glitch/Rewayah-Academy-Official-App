// La place lue, quand le reseau manque ou traine pendant qu'on change de taille
// (relecture du 25/12/2026) : on retrouve toujours la meme ligne, et la page
// d'une taille qui n'est pas arrivee ne se garde jamais.

import 'dart:async';
import 'dart:convert' show jsonDecode, utf8;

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
        ...lecteurConnecte(appareil: _appareil),
        accesLivreClasseProvider.overrideWith(
          (Ref _, LivreClasse _) async => true,
        ),
        livreLuProvider.overrideWith((Ref _, String nom) async {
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
  });

  for (final Size ecran in _ecrans) {
    final String ou = '${ecran.width.toInt()}';
    // La page 60 des enfants : Al-Buruj, la fin.
    const int lue = 60;
    final int adulte = _memeEndroit(LivreClasse.coran, lue, _enfants, _adultes);
    final int ado = _memeEndroit(LivreClasse.coran, lue, _enfants, _ados);

    testWidgets('$ou : une taille qui n arrive pas ne se garde pas ; '
        '« Reessayer » rend la meme ligne', (WidgetTester tester) async {
      await _lisait(LivreClasse.coran, lue);
      await _ouvrir(tester, LivreClasse.coran, ecran: ecran);
      _coupes.add('coran-adolescents');
      await _ouvrirLeChoix(tester);
      await _choisir(tester, AgeLivre.adultes);
      await _attendre(tester);
      expect(_pages(tester), contains(adulte));
      final String gardee = (await _place(LivreClasse.coran))!.garde;
      expect(gardee, startsWith('coran|coran-adultes@'));

      await _choisir(tester, AgeLivre.adolescents);
      await _attendre(tester);
      expect(_reessayer, findsOneWidget);
      // Rien de faux ne se dit : pas de « page 1 » qu'on n'a pas ouverte.
      expect(find.textContaining('113'), findsNothing);
      expect(
        (await _place(LivreClasse.coran))!.garde,
        gardee,
        reason: 'la page d une taille pas arrivee s est gardee',
      );

      // Le reseau revient : la meme ligne, et c'est elle qui se garde.
      _coupes.clear();
      await tester.tap(_reessayer);
      await _attendre(tester);
      expect(_pages(tester), contains(ado));
      final PlaceLivre apres = (await _place(LivreClasse.coran))!;
      expect(apres.page, ado);
      expect(apres.pages, startsWith('coran-adolescents@'));
      await _choisir(tester, AgeLivre.enfants);
      await _attendre(tester);
      expect(_pages(tester), contains(lue));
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
      expect((await _place(LivreClasse.coran))!.page, ado);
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
      expect((await _place(LivreClasse.coran))!.page, adulte);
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
      expect((await _place(livre))!.page, voulue);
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
  }
}
