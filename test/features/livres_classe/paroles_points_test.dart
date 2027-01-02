// Ce que disent Khadija et Bilal se lit sur chaque ecran, dans chaque langue,
// meme agrandi. Relu le 24/12/2026 sur cinquante ecrans : des mots coupes en
// deux (« en/voles »), et une phrase sur huit lignes, a cote d'eux, alors que le
// haut de l'ecran etait vide.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/jeu_points_donnees.g.dart';
import 'package:rewayah_academy/core/livres_classe/lettres_du_jeu.dart';
import 'package:rewayah_academy/core/livres_classe/partie_points.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/features/livres_classe/histoire_points.dart';
import 'package:rewayah_academy/features/livres_classe/personnages_points.dart';
import 'package:rewayah_academy/features/livres_classe/plan_points.dart';

import '../../capture/outil_capture.dart';

/// Des ecrans de tous les jours, et les plus difficiles : une fenetre presque
/// carree, une autre large et basse, une petite tablette.
const List<(double, double, double)> _ecrans = <(double, double, double)>[
  (320, 460, 0),
  (360, 616, 0),
  (390, 763, 34),
  (640, 360, 0),
  (844, 369, 21),
  (600, 936, 24),
  (600, 1024, 0),
  (673, 769, 48),
  (712, 712, 0),
  (744, 1089, 20),
  (768, 1004, 0),
  (800, 1256, 0),
  (820, 1136, 20),
  (900, 700, 0),
  (960, 576, 24),
  (1000, 980, 0),
  (1024, 744, 0),
  (1180, 776, 20),
  (1280, 620, 0),
  (1366, 635, 0),
  (1280, 800, 0),
  (1440, 900, 0),
  (1920, 960, 0),
];

/// Quand une phrase se dit : la consigne est la, une lettre est seule devant, ou
/// c'est le phare de la fin.
enum _Quand { recit, lettreSeule, reponse, phare }

/// Tout ce qu'ils disent ; `true` : la phrase attend un toucher.
List<(_Quand, String, bool)> _phrases() {
  final Traductions$livresClasse$jeuPoints$fr j = t.livresClasse.jeuPoints;
  final String nom = j.lettres.values.reduce(
    (String a, String b) => a.length >= b.length ? a : b,
  );
  return <(_Quand, String, bool)>[
    (_Quand.recit, j.atchoum, false),
    for (final String s in <String>[
      j.enfant.voir,
      j.adolescent.voir,
      j.adulte.voir,
      j.adolescent.finAucune,
      j.adolescent.finUne,
      j.adolescent.finDeux,
      '${j.adolescent.fin} ${j.adolescent.finTout}',
      j.adulte.finAucune,
      j.adulte.finUne,
      j.adulte.finDeux,
      '${j.adulte.fin} ${j.adulte.finTout}',
    ])
      (_Quand.recit, s, false),
    for (final String s in <String>[
      j.enfant.envoles,
      j.enfant.pareilles,
      j.enfant.perdues,
      j.enfant.remettre,
      j.enfant.encore,
      j.adolescent.enlever,
      j.adolescent.pareilles,
      j.adolescent.perdues,
      j.adolescent.remettre,
      j.adulte.enlever,
      j.adulte.pareilles,
      j.adulte.perdues,
    ])
      (_Quand.recit, s, true),
    (_Quand.lettreSeule, j.sansPoint(nom: nom), true),
    (_Quand.lettreSeule, j.cest(bravo: j.enfant.exactement, nom: nom), false),
    for (final String s in <String>[
      j.enfant.bravo,
      j.enfant.exactement,
      j.enfant.oeil,
      j.enfant.place,
      j.enfant.sansPoint,
      j.enfant.autre,
      j.adolescent.place,
      j.adolescent.sansPoint,
      j.adolescent.autre,
      j.adulte.place,
      j.adulte.sansPoint,
      j.adulte.autre,
    ])
      (_Quand.reponse, s, false),
    for (final String s in <String>[
      j.enfant.finAucune,
      j.enfant.finUne,
      j.enfant.finDeux,
      '${j.enfant.fin} ${j.enfant.finTout}',
    ])
      (_Quand.phare, s, false),
  ];
}

final RegExp _lettre = RegExp(r'[\p{L}\p{M}\p{N}]', unicode: true);

/// Les morceaux de mots au bout des lignes, dans le texte tel qu'il s'ecrit.
List<String> _motsCoupes(TexteQuiTient x, TextDirection sens) {
  final TextPainter p = TextPainter(
    text: TextSpan(text: x.texte, style: x.style),
    textDirection: sens,
    textScaler: TextScaler.noScaling,
  )..layout(maxWidth: x.largeur);
  final List<String> coupes = <String>[];
  expect(p.computeLineMetrics(), hasLength(x.lignes), reason: x.texte);
  for (int ici = 0; ici < x.texte.length;) {
    final int fin = math.max(
      p.getLineBoundary(TextPosition(offset: ici)).end,
      ici + 1,
    );
    if (fin < x.texte.length &&
        _lettre.hasMatch(x.texte[fin - 1]) &&
        _lettre.hasMatch(x.texte[fin])) {
      coupes.add('${x.texte.substring(ici, fin)}/${x.texte.substring(fin)}');
    }
    ici = fin;
  }
  p.dispose();
  return coupes;
}

/// Une phrase, ou elle se lit, et comment elle s'ecrit.
typedef _Ecrite = ({
  _Quand quand,
  String phrase,
  PlaceParole place,
  TexteQuiTient texte,
});

void main() {
  setUpAll(chargerPolicesDuDepot);

  /// Toutes les phrases, sur un ecran, avec un texte agrandi [echelle] fois.
  Future<List<_Ecrite>> ecrire(
    WidgetTester tester,
    PlanPoints plan,
    double echelle, {
    required void Function(TextDirection sens) sensLu,
  }) async {
    fixerVueCapture(tester, plan.taille, 1);
    late List<_Ecrite> ecrites;
    await tester.pumpWidget(
      hoteCapture(
        Builder(
          builder: (BuildContext context) {
            sensLu(Directionality.of(context));
            ecrites = <_Ecrite>[
              for (final (_Quand quand, String phrase, bool touche)
                  in _phrases())
                () {
                  final RepliquePoints r = RepliquePoints(
                    QuiPoints.bilal,
                    phrase,
                    pose: DessinJeu.bilalCalme,
                    touche: touche,
                  );
                  final PlaceParole place = PlaceParole(
                    context,
                    plan,
                    r,
                    paire: AppPaletteJeu.mer.bilal,
                    consigne: quand == _Quand.reponse,
                    phare: quand == _Quand.phare,
                    seule: quand == _Quand.lettreSeule,
                  );
                  return (
                    quand: quand,
                    phrase: phrase,
                    place: place,
                    texte: BullePoints.tenir(
                      context,
                      replique: r,
                      boite: place.boite.size,
                      corps: place.corps,
                      paire: AppPaletteJeu.mer.bilal,
                      pointe: place.pointe,
                    ),
                  );
                }(),
            ];
            return const SizedBox.expand();
          },
        ),
        echelleTexte: echelle,
      ),
    );
    return ecrites;
  }

  for (final AppLocale langue in <AppLocale>[
    AppLocale.fr,
    AppLocale.en,
    AppLocale.ar,
  ]) {
    testWidgets('chaque phrase se lit, sur chaque ecran : ${langue.name}', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      for (final (double l, double h, double bas) in _ecrans) {
        final Map<String, double> normale = <String, double>{};
        for (final double echelle in <double>[1, 1.3, 2]) {
          final PlanPoints plan = PlanPoints(
            Size(l, h),
            formes: PartiePoints(lettresDeLaLecon('L1')).formes,
            bas: bas,
            texte: echelle,
          );
          late TextDirection sens;
          final List<_Ecrite> ecrites = await ecrire(
            tester,
            plan,
            echelle,
            sensLu: (TextDirection s) => sens = s,
          );
          for (final _Ecrite e in ecrites) {
            final String quoi =
                '${l.toInt()} x ${h.toInt()}, texte x $echelle : ${e.phrase}';
            expect(_motsCoupes(e.texte, sens), isEmpty, reason: quoi);
            // La bulle et sa marge dans leur boite.
            expect(
              e.texte.hauteur + 20,
              lessThanOrEqualTo(e.place.boite.height + 0.5),
              reason: quoi,
            );
            expect(
              e.texte.lignes,
              // Agrandi, cinq : au-dela, on lit une colonne de mots.
              lessThanOrEqualTo(echelle > 1 ? 5 : 4),
              reason: quoi,
            );
            final double taille = e.texte.style.fontSize!;
            expect(
              taille,
              greaterThanOrEqualTo(l < 360 || h < 368 ? 13 : 15),
              reason: quoi,
            );
            if (plan.forme == FormePoints.large) {
              // Pres de lui ou en haut, deux lignes ; trois au plus dans une
              // fenetre presque carree, ou agrandi ; quatre, les deux a la
              // fois. Une reponse laisse la consigne en place tant qu'elle se
              // lit a cote.
              if (e.quand != _Quand.phare && e.quand != _Quand.reponse) {
                expect(
                  e.texte.lignes,
                  lessThanOrEqualTo(
                    echelle == 1
                        ? (l >= 960 ? 2 : 3)
                        : h > l * 0.9
                        ? 4
                        : 3,
                  ),
                  reason: quoi,
                );
              }
              if (e.quand == _Quand.reponse && echelle == 1 && l >= 1000) {
                expect(e.place.laisseLaConsigne, isTrue, reason: quoi);
              }
              expect(
                taille,
                greaterThanOrEqualTo(e.place.laisseLaConsigne ? 20 : 19),
                reason: quoi,
              );
            }
            // Agrandi, il grandit vraiment, sur une tablette et un ordinateur :
            // la moitie des phrases n'y gagnait rien (relu le 25/12/2026).
            if (echelle == 1) normale[e.phrase] = taille;
            if (echelle > 1 && !plan.surTelephone) {
              final double avant = normale[e.phrase]!;
              expect(
                taille,
                // Une reponse, ou « Exactement ! hamza ! », est deja aussi large que sa colonne ;
                // une fenetre basse, ou un tres grand ecran, ecrit deja gros
                // d'un seul trait.
                e.quand == _Quand.reponse ||
                        e.quand == _Quand.lettreSeule ||
                        h < 700 ||
                        avant > 36
                    ? greaterThan(avant - 1)
                    : greaterThan(avant * 1.05),
                reason: quoi,
              );
            }
          }
        }
      }
      expect(tester.takeException(), isNull);
    });
  }

  // Un mot trop long pour sa place se coupait, et ses morceaux paraissaient
  // tenir : c'est la phrase entiere qui se resserre.
  testWidgets('dans une place etroite, la phrase se resserre, aucun mot ne se '
      'coupe', (WidgetTester tester) async {
    int etroites = 0;
    await tester.pumpWidget(
      hoteCapture(
        Builder(
          builder: (BuildContext context) {
            for (final (_, String phrase, _) in _phrases()) {
              for (double largeur = 70; largeur <= 190; largeur += 8) {
                TexteQuiTient dans(double corps) => TexteQuiTient(
                  context,
                  texte: phrase,
                  corps: corps,
                  largeur: largeur,
                  hauteur: 900,
                  paire: AppPaletteJeu.mer.bilal,
                );
                final TexteQuiTient x = dans(25);
                // A la plus petite taille, le mot le plus long tient-il ?
                if (_motsCoupes(dans(12), TextDirection.ltr).isNotEmpty) {
                  continue;
                }
                expect(
                  _motsCoupes(x, TextDirection.ltr),
                  isEmpty,
                  reason: '$phrase, dans $largeur points',
                );
                if (x.style.fontSize! < 25) etroites++;
              }
            }
            return const SizedBox.expand();
          },
        ),
      ),
    );
    expect(etroites, greaterThan(40));
  });

  testWidgets('sur un grand ecran, un mot lance reste pres de lui ; une phrase '
      'se lit en haut, d un trait', (WidgetTester tester) async {
    for (final (double l, double h, double bas) in _ecrans) {
      final PlanPoints plan = PlanPoints(
        Size(l, h),
        formes: PartiePoints(lettresDeLaLecon('L1')).formes,
        bas: bas,
      );
      if (plan.forme != FormePoints.large) continue;
      final List<_Ecrite> ecrites = await ecrire(
        tester,
        plan,
        1,
        sensLu: (TextDirection _) {},
      );
      _Ecrite de(String phrase) =>
          ecrites.firstWhere((_Ecrite e) => e.phrase == phrase);
      final Traductions$livresClasse$jeuPoints$fr j = t.livresClasse.jeuPoints;
      final String quoi = '$l x $h';
      for (final String mot in <String>[
        j.atchoum,
        j.enfant.bravo,
        j.enfant.oeil,
      ]) {
        expect(
          de(mot).place.boite.bottom,
          lessThanOrEqualTo(plan.bilal.top),
          reason: quoi,
        );
        expect(de(mot).place.boite, plan.bulleBilal, reason: quoi);
      }
      for (final String phrase in <String>[
        j.enfant.encore,
        j.adulte.enlever,
        j.adolescent.perdues,
      ]) {
        expect(de(phrase).place.boite.top, plan.texte.top, reason: quoi);
        expect(de(phrase).place.laisseLaConsigne, isFalse, reason: quoi);
      }
      // Le phare va jusqu'en haut : la phrase de la fin reste a cote.
      expect(
        de(j.enfant.finDeux).place.boite.left,
        greaterThan(plan.phare.left + plan.phare.width * 377 / 414),
        reason: quoi,
      );
    }
  });
}
