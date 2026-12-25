// Un vrai cas long : six eleves aux prenoms longs, une lecon sur deux pages, une
// revision en plus, une lecon dans un de nos livres.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart'
    show pageDuVersetProvider;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/passage/suite_reperes.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/selecteur_profils.dart';
import 'package:rewayah_academy/features/passage/passage_coran.dart';
import 'package:rewayah_academy/features/passage/passage_livre.dart';
import 'package:rewayah_academy/features/passage/surface_passage.dart';
import 'package:rewayah_academy/features/point_seance/cartes_cahier.dart';

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import '../../support/livres_du_site.dart';
import '../../support/mushaf_15l.dart';
import 'faux_point_seance.dart';
import 'gestes_cahier.dart';

const List<String> _prenoms = <String>[
  'Abderrahmane',
  'Marie-Khadija',
  'Mouhamadou',
  'Oum-Kalthoum',
  'Salahaddine',
  'Yasmine',
];

Map<String, Object?> _coran(int debut, int fin, {bool revision = false}) =>
    <String, Object?>{
      'support': supportCoran,
      'debut': <String, Object?>{'ou': '2', 'rang': debut},
      'fin': <String, Object?>{'ou': '2', 'rang': fin},
      if (revision) 'revision': true,
    };

Map<String, Object?> _livre(int debut, int fin) => <String, Object?>{
  'support': LivreClasse.apprendre.ressourceId,
  'edition': editionDuJour(LivreClasse.apprendre),
  'debut': <String, Object?>{'ou': 'L12', 'rang': debut},
  'fin': <String, Object?>{'ou': 'L12', 'rang': fin},
};

Map<String, Object?> _brut() {
  final Map<String, Object?> brut = pointAFaireBrut(page: 4);
  final Map<String, Object?> modele =
      (brut['eleves']! as List<Object?>).first! as Map<String, Object?>;
  return <String, Object?>{
    ...brut,
    'eleves': <Object?>[
      for (final (int i, String prenom) in _prenoms.indexed)
        <String, Object?>{
          ...modele,
          'student_id': 'e${i + 1}',
          'prenom': prenom,
          'tire': i == 0,
          'reponse': i == 0 ? null : 'a_suivi',
          'passages': <Object?>[
            if (i == 0) ...<Object?>[
              _coran(17, 27),
              _coran(6, 10, revision: true),
            ],
          ],
          'dernier': i == 1 ? _livre(1, 2) : _coran(6, 16),
          'propose': i == 1 ? _livre(3, 8) : _coran(17, 24),
        },
    ],
  };
}

Future<void> _ouvrir(
  WidgetTester tester,
  Size taille, {
  AppLocale langue = AppLocale.fr,
  double echelle = 1,
}) async {
  await tester.runAsync(() => LocaleSettings.setLocale(langue));
  await monterRouteur(
    tester,
    Routes.pointSeancePour('s1'),
    source: FausseSourceSession(sessionActive(AppRole.teacher)),
    taille: taille,
    echelle: echelle,
    direction: langue == AppLocale.ar ? TextDirection.rtl : null,
    surcharges: <Override>[
      portPointSeanceProvider.overrideWithValue(
        FauxPointSeance(point: _brut()),
      ),
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
      ...surchargesMadina15(page: 4),
      pageDuVersetProvider.overrideWith(
        (Ref _, ({int sourate, int verset}) v) async => v.verset <= 16
            ? 3
            : v.verset <= 24
            ? 4
            : 5,
      ),
    ],
  );
  await stabiliser(tester);
}

Future<void> _carteDe(WidgetTester tester, int rang) => toucherVisible(
  tester,
  find.descendant(
    of: find.byType(SelecteurProfils),
    matching: find.text(_prenoms[rang]),
  ),
);

void main() {
  setUpAll(() async {
    await chargerPoliceMadina15();
    servirLesLivresParDefaut();
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  for (final (Size taille, double echelle) in const <(Size, double)>[
    (Size(320, 4200), 2),
    (Size(390, 3000), 1),
    (Size(1440, 900), 1),
  ]) {
    testWidgets('${taille.width.toInt()}, texte x${echelle.toInt()} : six '
        'eleves, deux passages, un livre', (WidgetTester tester) async {
      await _ouvrir(tester, taille, echelle: echelle);
      expect(find.byType(PassageCoran), findsNWidgets(2));
      await repondre(tester, 'e1', ReponsePoint.aRenforcer);
      await _carteDe(tester, 1);
      await stabiliser(tester);
      expect(find.byType(PassageLivre), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('ordinateur, 1440 sur 900 : la page, la reponse et le bouton '
      'tiennent dans un ecran', (WidgetTester tester) async {
    await _ouvrir(tester, const Size(1440, 900));
    await _carteDe(tester, 2);
    await repondre(tester, 'e3', ReponsePoint.aSuivi);
    await stabiliser(tester);
    final Rect page = tester.getRect(find.byType(PassageCoran));
    final Rect bouton = tester.getRect(find.byKey(CartesCahier.cleConfirmer));
    expect(bouton.bottom, lessThan(900));
    expect(page.height, lessThan(760));
    // A cote de la page du Coran, sous ses commandes : il ne la couvre pas.
    expect(
      bouton.right,
      lessThan(tester.getRect(find.byType(SurfaceDuPassage)).left),
    );
  });

  group('captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final Size taille in const <Size>[
      Size(320, 568),
      Size(390, 844),
      Size(1440, 900),
    ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String nom = '${taille.width.toInt()}-${langue.languageCode}';
        testWidgets(nom, (WidgetTester tester) async {
          await _ouvrir(tester, taille, langue: langue);
          await repondre(tester, 'e1', ReponsePoint.aRenforcer);
          await stabiliser(tester);
          await capturerVue(tester, 'long-coran-$nom', finesse: 2);
          await _carteDe(tester, 1);
          await stabiliser(tester);
          await capturerVue(tester, 'long-livre-$nom', finesse: 2);
          await relireLeCahier(tester);
          await stabiliser(tester);
          await capturerVue(tester, 'long-relire-$nom', finesse: 2);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
