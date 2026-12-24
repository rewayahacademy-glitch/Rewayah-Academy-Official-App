// `DataCollection` sur une tablette et sur un petit ordinateur (TABLETTE-2,
// 24/12/2026).
//
//   * une ligne de tablette n'est pas une ligne de telephone elargie : l'etat se
//     lit a cote du nom, a la meme place sur toutes les lignes ; une zone trop
//     etroite n'est pas posee ;
//   * au telephone, au texte agrandi et en Interface guidee, la ligne empilee ne
//     change pas ;
//   * une colonne garde la largeur qu'elle demande, et chaque mot de son titre
//     reste entier ; sans rien demander, rien ne change.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/data_collection.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/aucun_mot_coupe.dart';
import '../../support/sens_et_echelle.dart';

class _Classe {
  const _Classe(this.nom, this.horaire, {this.signal, this.enseignant});

  final String nom;
  final String horaire;
  final String? signal;
  final String? enseignant;
}

const List<_Classe> _classes = <_Classe>[
  _Classe(
    'Khadija',
    'Femmes · Lundi 17:00 · Heure de La Mecque : 19:00',
    signal: 'Sous le minimum',
    enseignant: 'Ismael Test',
  ),
  _Classe(
    'Fatima',
    'Filles · Vendredi 17:00 · Heure de La Mecque : 19:00',
    enseignant: 'Amine Test',
  ),
  _Classe(
    'Souleymane',
    'Hommes · Samedi 18:00 · Heure de La Mecque : 20:00',
    signal: 'Pleine',
    enseignant: 'Salma Essai',
  ),
];

Key _cle(_Classe c) => ValueKey<String>('ligne-${c.nom}');

Widget _pastille(String texte) => StatusPill(
  key: ValueKey<String>('pastille-$texte'),
  libelle: texte,
  ton: TonEtat.avertissement,
);

/// [part] : les parts de tablette du nom, du signal et de l'enseignant.
List<ColonneDonnees<_Classe>> _colonnes({(int, int, int)? part}) =>
    <ColonneDonnees<_Classe>>[
      ColonneDonnees<_Classe>(
        titre: 'Classe',
        role: RoleColonne.identifiante,
        flex: 3,
        partTablette: part?.$1,
        texte: (_Classe c) => c.nom,
      ),
      ColonneDonnees<_Classe>(
        titre: 'Horaire',
        flex: 3,
        texte: (_Classe c) => c.horaire,
      ),
      ColonneDonnees<_Classe>(
        titre: 'Signal',
        role: RoleColonne.aPart,
        flex: 2,
        partTablette: part?.$2,
        texte: (_Classe c) => c.signal ?? '',
        rendu: (BuildContext _, _Classe c) =>
            c.signal == null ? const SizedBox.shrink() : _pastille(c.signal!),
      ),
      ColonneDonnees<_Classe>(
        titre: 'Enseignant',
        flex: 2,
        partTablette: part?.$3,
        texte: (_Classe c) => c.enseignant ?? '',
        rendu: (BuildContext _, _Classe c) =>
            Text(c.enseignant ?? '', key: ValueKey<String>('de-${c.nom}')),
      ),
    ];

const (int, int, int) _parts = (13, 8, 7);

Future<void> _monter(
  WidgetTester tester,
  List<ColonneDonnees<_Classe>> colonnes, {
  required double largeur,
  double echelle = 1,
  InterfaceMode mode = InterfaceMode.standard,
  TextDirection? sens,
  bool menu = false,
  List<_Classe> lignes = _classes,
}) async {
  tester.view.physicalSize = Size(largeur, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    TranslationProvider(
      child: MaterialApp(
        theme: AppTheme.pour(mode, Brightness.light),
        builder: sensEtEchelle(direction: sens, echelle: echelle),
        home: Scaffold(
          body: DataCollection<_Classe>(
            colonnes: colonnes,
            lignes: lignes,
            cle: _cle,
            tete: const SizedBox.shrink(),
            densiteTelephone: true,
            onSelectionner: (_) {},
            actionsLigne: menu
                ? (BuildContext _, _Classe c) => MenuActions(
                    objet: c.nom,
                    actions: <EntreeAction>[
                      EntreeAction(
                        libelle: 'Exporter',
                        icone: AppIcons.telecharger,
                        onChoix: () {},
                      ),
                    ],
                  )
                : null,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Rect _nom(WidgetTester tester, String nom) => tester.getRect(find.text(nom));

Rect _signal(WidgetTester tester, String texte) =>
    tester.getRect(find.byKey(ValueKey<String>('pastille-$texte')));

Rect _ligne(WidgetTester tester, _Classe c) =>
    tester.getRect(find.byKey(_cle(c)));

/// La place de tout ce qui se lit dans les lignes, pour comparer deux rendus.
List<Rect> _places(WidgetTester tester) => <Rect>[
  for (final Element e in find.byType(RichText).evaluate())
    tester.getRect(find.byElementPredicate((Element x) => identical(x, e))),
];

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('Une ligne de tablette', () {
    for (final double largeur in <double>[768, 1024, 1199]) {
      testWidgets('${largeur.toInt()} : l\'etat a cote du nom, au meme endroit '
          'd\'une ligne a l\'autre', (WidgetTester tester) async {
        await _monter(tester, _colonnes(part: _parts), largeur: largeur);
        final Rect signal = _signal(tester, 'Sous le minimum');
        expect(signal.left, greaterThan(_nom(tester, 'Khadija').right));
        expect(_signal(tester, 'Pleine').left, signal.left);
        // Sur la hauteur de la ligne, pas sous le nom.
        expect(
          signal.center.dy,
          moreOrLessEquals(_ligne(tester, _classes.first).center.dy),
        );
        // La classe sans signal garde la place vide : les enseignants aussi se
        // lisent en colonne.
        final double enseignant = tester
            .getRect(find.byKey(const ValueKey<String>('de-Khadija')))
            .left;
        for (final String nom in <String>['Fatima', 'Souleymane']) {
          expect(
            tester.getRect(find.byKey(ValueKey<String>('de-$nom'))).left,
            enseignant,
          );
        }
        // Deux lignes de texte, la meme hauteur partout.
        for (final _Classe c in _classes) {
          expect(_ligne(tester, c).height, _ligne(tester, _classes[1]).height);
        }
        expect(motsCoupes(tester, find.byType(Text)), isEmpty);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('de droite a gauche : le miroir', (WidgetTester tester) async {
      await _monter(tester, _colonnes(part: _parts), largeur: 1024);
      final Rect gauche = _signal(tester, 'Sous le minimum');
      await _monter(
        tester,
        _colonnes(part: _parts),
        largeur: 1024,
        sens: TextDirection.rtl,
      );
      final Rect droite = _signal(tester, 'Sous le minimum');
      expect(1024 - droite.right, moreOrLessEquals(gauche.left, epsilon: 1));
      expect(droite.right, lessThan(_nom(tester, 'Khadija').left));
    });

    testWidgets('une zone trop etroite pour une pastille : l\'etat reste sous '
        'le nom, l\'enseignant garde sa zone', (WidgetTester tester) async {
      await _monter(tester, _colonnes(part: (16, 7, 6)), largeur: 620);
      final Rect signal = _signal(tester, 'Sous le minimum');
      expect(signal.top, greaterThanOrEqualTo(_nom(tester, 'Khadija').bottom));
      expect(signal.left, _nom(tester, 'Khadija').left);
      expect(
        tester.getRect(find.byKey(const ValueKey<String>('de-Khadija'))).left,
        greaterThan(signal.right),
      );
    });
  });

  group('La ligne empilee ne change pas', () {
    Future<void> comparer(
      WidgetTester tester, {
      required double largeur,
      double echelle = 1,
      InterfaceMode mode = InterfaceMode.standard,
    }) async {
      await _monter(
        tester,
        _colonnes(),
        largeur: largeur,
        echelle: echelle,
        mode: mode,
      );
      final List<Rect> avant = _places(tester);
      await _monter(
        tester,
        _colonnes(part: _parts),
        largeur: largeur,
        echelle: echelle,
        mode: mode,
      );
      expect(_places(tester), avant);
      expect(tester.takeException(), isNull);
    }

    testWidgets('au telephone', (WidgetTester tester) async {
      await comparer(tester, largeur: 390);
    });

    testWidgets('au texte agrandi, sur une tablette', (
      WidgetTester tester,
    ) async {
      await comparer(tester, largeur: 1024, echelle: 1.5);
    });

    testWidgets('en Interface guidee, sur une tablette', (
      WidgetTester tester,
    ) async {
      await comparer(tester, largeur: 1024, mode: InterfaceMode.enfant);
    });
  });

  group('Une colonne garde sa largeur', () {
    /// Un tableau de quatre colonnes : le nom, un mot, une date, une pastille.
    List<ColonneDonnees<_Classe>> table({
      bool tenues = true,
    }) => <ColonneDonnees<_Classe>>[
      ColonneDonnees<_Classe>(
        titre: 'Classe',
        role: RoleColonne.identifiante,
        flex: 700,
        largeurMin: tenues ? 200 : null,
        texte: (_Classe c) => c.nom,
      ),
      ColonneDonnees<_Classe>(
        titre: 'Students',
        flex: 40,
        texte: (_Classe _) => '4',
      ),
      ColonneDonnees<_Classe>(
        titre: 'Date',
        flex: 80,
        largeurMin: tenues ? 98 : null,
        texte: (_Classe _) => '12 sept. 2026',
      ),
      ColonneDonnees<_Classe>(
        titre: 'Signal',
        flex: 120,
        largeurMin: tenues ? 158 : null,
        texte: (_Classe c) => c.signal ?? '',
        rendu: (BuildContext _, _Classe c) =>
            c.signal == null ? const SizedBox.shrink() : _pastille(c.signal!),
      ),
    ];

    double largeurDe(WidgetTester tester, String titre, String suivant) =>
        tester.getRect(find.text(suivant)).left -
        tester.getRect(find.text(titre)).left;

    for (final double largeur in <double>[1200, 1280, 1440]) {
      testWidgets(
        '${largeur.toInt()} : la date et la pastille tiennent, le nom '
        'prend le reste',
        (WidgetTester tester) async {
          await _monter(tester, table(), largeur: largeur, menu: true);
          expect(
            largeurDe(tester, 'Date', 'Signal'),
            greaterThanOrEqualTo(98 - 0.5),
          );
          expect(
            tester.getSize(find.text('12 sept. 2026').first).height,
            lessThan(24),
            reason: 'la date tient sur une ligne',
          );
          expect(motsCoupes(tester, find.byType(Text)), isEmpty);
          // Le contenu s'arrete avant la cible du menu.
          final Rect menu = tester.getRect(find.byType(MenuActions).first);
          expect(
            _signal(tester, 'Sous le minimum').right,
            lessThanOrEqualTo(menu.left + 0.5),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('le mot du titre reste entier, meme sans largeur demandee', (
      WidgetTester tester,
    ) async {
      await _monter(tester, table(), largeur: 1200);
      expect(motsCoupes(tester, find.text('Students')), isEmpty);
      expect(tester.getSize(find.text('Students')).height, lessThan(24));
    });

    testWidgets('aucune colonne ne demande rien : les parts, comme avant', (
      WidgetTester tester,
    ) async {
      await _monter(tester, table(tenues: false), largeur: 1440);
      final double nom = largeurDe(tester, 'Classe', 'Students');
      final double effectif = largeurDe(tester, 'Students', 'Date');
      expect(nom / effectif, moreOrLessEquals(700 / 40, epsilon: 0.01));
    });

    testWidgets('plus de demandes que de place : chacune cede, rien ne '
        'deborde', (WidgetTester tester) async {
      await _monter(tester, <ColonneDonnees<_Classe>>[
        for (int i = 0; i < 8; i++)
          ColonneDonnees<_Classe>(
            titre: 'Colonne $i',
            role: i == 0 ? RoleColonne.identifiante : RoleColonne.secondaire,
            largeurMin: 300,
            texte: (_Classe c) => c.nom,
          ),
      ], largeur: 1200);
      expect(
        largeurDe(tester, 'Colonne 0', 'Colonne 1'),
        moreOrLessEquals(largeurDe(tester, 'Colonne 6', 'Colonne 7')),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('texte x1,3 : la largeur demandee suit le texte', (
      WidgetTester tester,
    ) async {
      await _monter(tester, table(), largeur: 1440, echelle: 1.3);
      expect(
        largeurDe(tester, 'Date', 'Signal'),
        greaterThanOrEqualTo(98 * 1.3 - 0.5),
      );
      expect(motsCoupes(tester, find.byType(Text)), isEmpty);
    });
  });
}
