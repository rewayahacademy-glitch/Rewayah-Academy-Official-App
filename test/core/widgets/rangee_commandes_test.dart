// `RangeeCommandes` seule (TABLETTE-2, 24/12/2026) : les commandes d'une liste
// sur le moins de rangees possible, sur une tablette et sur un ordinateur.
//
//   * la place suffit : une seule rangee, la recherche prend ce qui reste ;
//   * elle manque : les filtres passent dessous, entiers ; rien ne deborde,
//     rien ne disparait ;
//   * rien n'est etire : la recherche s'arrete a la largeur d'un formulaire ;
//   * de droite a gauche, tout est en miroir ;
//   * un choix de vue qui s'en va ne fait pas perdre le texte tape.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/champ_recherche.dart';
import 'package:rewayah_academy/core/widgets/filter_pill.dart';
import 'package:rewayah_academy/core/widgets/rangee_commandes.dart';
import 'package:rewayah_academy/core/widgets/rangee_filtres.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/sens_et_echelle.dart';

const Key _vues = ValueKey<String>('vues');
const Key _recherche = ValueKey<String>('recherche');
const Key _imprimer = ValueKey<String>('imprimer');
const Key _mesVues = ValueKey<String>('mes-vues');

/// La largeur du choix de vue, puis celle d'une action.
const double _largeurVues = 190;
const double _largeurAction = 120;

/// Ce que la recherche demande.
const double _minRecherche = 260;

/// L'ecart entre deux commandes.
const double _ecart = AppSpacing.sm;

Widget _boite(Key cle, double largeur) =>
    SizedBox(key: cle, width: largeur, height: AppTouchTarget.standard);

RangeeFiltres _filtres(int nombre) => RangeeFiltres(
  filtres: <Widget>[
    for (int i = 0; i < nombre; i++)
      FilterPill(
        key: ValueKey<String>('filtre-$i'),
        libelle: <String>['Accès échus', 'Mes dossiers', 'Fuseau', 'Suivi'][i],
        retenue: false,
        onPress: () {},
      ),
  ],
);

Widget _hote(
  Widget rangee, {
  required double largeur,
  TextDirection sens = TextDirection.ltr,
  double echelle = 1,
}) => TranslationProvider(
  child: MaterialApp(
    theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
    builder: sensEtEchelle(direction: sens, echelle: echelle),
    home: Scaffold(
      body: Align(
        alignment: AlignmentDirectional.topStart,
        child: SizedBox(width: largeur, child: rangee),
      ),
    ),
  ),
);

Future<void> _monter(
  WidgetTester tester,
  double largeur, {
  int filtres = 2,
  double? minFiltres,
  bool vues = true,
  bool recherche = true,
  List<Widget> actions = const <Widget>[],
  TextDirection sens = TextDirection.ltr,
  double echelle = 1,
}) async {
  tester.view.physicalSize = const Size(1600, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _hote(
      RangeeCommandes(
        vues: vues ? _boite(_vues, _largeurVues) : null,
        recherche: recherche
            ? const SizedBox(key: _recherche, height: AppTouchTarget.enfant)
            : null,
        largeurMinRecherche: _minRecherche,
        filtres: filtres == 0 ? null : _filtres(filtres),
        largeurMinFiltres: minFiltres ?? 344,
        actions: actions,
      ),
      largeur: largeur,
      sens: sens,
      echelle: echelle,
    ),
  );
  await tester.pumpAndSettle();
}

Rect _place(WidgetTester tester, Key cle) => tester.getRect(find.byKey(cle));

Finder _puce(int i) => find.byKey(ValueKey<String>('filtre-$i'));

void main() {
  setUpAll(chargerPolicesDuDepot);

  testWidgets('la place suffit : une seule rangee, centree, fermee au bord', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      1088,
      actions: <Widget>[
        _boite(_imprimer, _largeurAction),
        _boite(_mesVues, _largeurAction),
      ],
    );
    final List<Rect> rangee = <Rect>[
      _place(tester, _vues),
      _place(tester, _recherche),
      tester.getRect(_puce(0)),
      tester.getRect(_puce(1)),
      _place(tester, _imprimer),
      _place(tester, _mesVues),
    ];
    for (int i = 1; i < rangee.length; i++) {
      expect(rangee[i].center.dy, rangee.first.center.dy);
      expect(
        rangee[i].left - rangee[i - 1].right,
        moreOrLessEquals(_ecart, epsilon: 0.01),
      );
    }
    expect(rangee.first.left, 0);
    expect(rangee.last.right, moreOrLessEquals(1088, epsilon: 0.01));
    expect(rangee[1].width, greaterThan(_minRecherche));
    expect(tester.takeException(), isNull);
  });

  testWidgets('elle manque : les filtres passent dessous, entiers', (
    WidgetTester tester,
  ) async {
    await _monter(tester, 640);
    final Rect recherche = _place(tester, _recherche);
    expect(_place(tester, _vues).center.dy, recherche.center.dy);
    // La recherche ferme sa rangee au bord de la liste.
    expect(recherche.right, 640);
    expect(tester.getRect(_puce(0)).left, 0);
    expect(tester.getRect(_puce(0)).top, recherche.bottom + AppSpacing.md);
    expect(tester.getRect(_puce(1)).right, lessThan(640));
    expect(find.text(t.commun.filtres.plus).hitTestable(), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('les filtres suivent la recherche des qu\'ils ont la largeur que '
      'la page leur demande', (WidgetTester tester) async {
    // La recherche a son minimum, il reste 330 points : moins que les 344 par
    // defaut, assez pour une page dont les filtres sont plus courts.
    const double largeur = _largeurVues + _ecart + _minRecherche + _ecart + 330;
    await _monter(tester, largeur);
    expect(
      tester.getRect(_puce(0)).top,
      greaterThan(_place(tester, _recherche).bottom),
    );
    await _monter(tester, largeur, minFiltres: 320);
    expect(
      tester.getRect(_puce(0)).center.dy,
      _place(tester, _recherche).center.dy,
    );
    expect(tester.getRect(_puce(1)).right, lessThanOrEqualTo(largeur));
  });

  testWidgets('rien n\'est etire : la recherche s\'arrete a la largeur d\'un '
      'formulaire', (WidgetTester tester) async {
    await _monter(tester, 1400, filtres: 0);
    expect(_place(tester, _recherche).width, AppPage.largeurFormulaire);
    expect(_place(tester, _vues).width, _largeurVues);
  });

  testWidgets('sans recherche : les filtres au debut, les actions au bord de '
      'fin', (WidgetTester tester) async {
    await _monter(
      tester,
      1088,
      vues: false,
      recherche: false,
      actions: <Widget>[_boite(_imprimer, _largeurAction)],
    );
    expect(tester.getRect(_puce(0)).left, 0);
    expect(_place(tester, _imprimer).right, 1088);
    expect(
      _place(tester, _imprimer).center.dy,
      tester.getRect(_puce(0)).center.dy,
    );
  });

  testWidgets('une action sans objet ne prend aucune place', (
    WidgetTester tester,
  ) async {
    await _monter(tester, 1088, filtres: 0);
    final Rect sans = _place(tester, _recherche);
    await _monter(
      tester,
      1088,
      filtres: 0,
      actions: const <Widget>[SizedBox.shrink()],
    );
    expect(_place(tester, _recherche), sans);
  });

  for (final double largeur in <double>[640, 1088]) {
    testWidgets('de droite a gauche : le miroir, ${largeur.toInt()}', (
      WidgetTester tester,
    ) async {
      final List<Widget> actions = <Widget>[_boite(_imprimer, _largeurAction)];
      List<Rect> places() => <Rect>[
        _place(tester, _vues),
        _place(tester, _recherche),
        tester.getRect(find.byType(RangeeFiltres)),
        _place(tester, _imprimer),
      ];
      await _monter(tester, largeur, actions: actions);
      final List<Rect> gauche = places();
      await _monter(tester, largeur, actions: actions, sens: TextDirection.rtl);
      final List<Rect> droite = places();
      // En arabe, la boite est posee contre le bord droit de la vue.
      for (int i = 0; i < gauche.length; i++) {
        expect(droite[i].top, gauche[i].top);
        expect(1600 - droite[i].right, moreOrLessEquals(gauche[i].left));
        expect(1600 - droite[i].left, moreOrLessEquals(gauche[i].right));
      }
    });
  }

  for (final double largeur in <double>[640, 896, 1088]) {
    testWidgets('texte x2 : tout reste entier, ${largeur.toInt()}', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        largeur,
        filtres: 4,
        echelle: 2,
        actions: <Widget>[_boite(_imprimer, 2 * _largeurAction)],
      );
      expect(tester.takeException(), isNull);
      final Rect cadre = tester.getRect(find.byType(RangeeCommandes));
      for (final Key cle in <Key>[_vues, _recherche, _imprimer]) {
        final Rect place = _place(tester, cle);
        expect(place.right, lessThanOrEqualTo(largeur));
        expect(place.bottom, lessThanOrEqualTo(cadre.bottom));
      }
      // Une puce au moins se voit ; ce qui manque est sous « Plus ».
      expect(tester.getRect(_puce(0)).right, lessThanOrEqualTo(largeur));
    });
  }

  testWidgets('le choix de vue s\'en va : le texte tape reste', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget rangee({required bool vues}) => _hote(
      RangeeCommandes(
        vues: vues ? _boite(_vues, _largeurVues) : null,
        recherche: const TextField(),
        largeurMinRecherche: _minRecherche,
        filtres: _filtres(2),
      ),
      largeur: 896,
    );
    await tester.pumpWidget(rangee(vues: true));
    await tester.enterText(find.byType(TextField), 'Khadija');
    await tester.pumpWidget(rangee(vues: false));
    expect(find.text('Khadija'), findsOneWidget);
  });

  group('ChampRecherche.largeurMinimale', () {
    const String libelle = 'Rechercher une demande';
    const String aide = 'Nom, e-mail, matricule ou référence';

    Future<Size> champ(
      WidgetTester tester,
      double Function(double minimum) largeur, {
      double echelle = 1,
    }) async {
      tester.view.physicalSize = const Size(1600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final TextEditingController saisie = TextEditingController();
      addTearDown(saisie.dispose);
      await tester.pumpWidget(
        _hote(
          Builder(
            builder: (BuildContext context) => Align(
              alignment: AlignmentDirectional.topStart,
              child: SizedBox(
                width: largeur(
                  ChampRecherche.largeurMinimale(context, libelle, aide: aide),
                ),
                child: ChampRecherche(
                  controleur: saisie,
                  libelle: libelle,
                  aide: aide,
                ),
              ),
            ),
          ),
          largeur: 1200,
          echelle: echelle,
        ),
      );
      return tester.getSize(find.byType(ChampRecherche));
    }

    for (final double echelle in <double>[1, 1.3]) {
      testWidgets('a cette largeur, le champ garde une seule ligne, texte '
          'x$echelle', (WidgetTester tester) async {
        final Size juste = await champ(
          tester,
          (double minimum) => minimum,
          echelle: echelle,
        );
        final Size large = await champ(
          tester,
          (double minimum) => minimum + 200,
          echelle: echelle,
        );
        expect(juste.height, large.height);
        final Size etroit = await champ(
          tester,
          (double minimum) => minimum - 40,
          echelle: echelle,
        );
        expect(etroit.height, greaterThan(large.height));
      });
    }
  });
}
