// Le cahier, une carte par eleve (directeur, 25/12/2026, maquette validee) :
// deja rempli d'apres la seance, un toucher par eleve suffit ; ce qui part est ce
// que l'enseignant a vu.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart'
    show pageDuVersetProvider;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart'
    show BandeauAvisEphemere, avisEphemereProvider;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';
import 'package:rewayah_academy/core/passage/passage.dart';
import 'package:rewayah_academy/core/passage/suite_reperes.dart';
import 'package:rewayah_academy/core/point_seance/coffre_cahiers.dart';
import 'package:rewayah_academy/core/point_seance/passage_cahier.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_coran/moteur_mushaf.dart'
    show pageMushafProvider;
import 'package:rewayah_academy/core/tc_coran/page_mushaf_vm.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/features/passage/passage_coran.dart';
import 'package:rewayah_academy/features/passage/passage_livre.dart';
import 'package:rewayah_academy/features/passage/surface_passage.dart';
import 'package:rewayah_academy/features/point_seance/cartes_cahier.dart';
import 'package:rewayah_academy/features/point_seance/point_seance_page.dart';

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import '../../support/mushaf_15l.dart';
import 'faux_point_seance.dart';
import 'gestes_cahier.dart';

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

Map<String, Object?> _brut(int debut, int? fin, {bool revision = false}) =>
    <String, Object?>{
      'support': supportCoran,
      'debut': <String, Object?>{'ou': '2', 'rang': debut},
      if (fin != null) 'fin': <String, Object?>{'ou': '2', 'rang': fin},
      if (revision) 'revision': true,
    };

PassageCahier _passage(int debut, int fin, {bool revision = false}) =>
    PassageCahier(
      Passage(
        support: supportCoran,
        debut: Borne(debut, ou: '2'),
        fin: Borne(fin, ou: '2'),
      ),
      revision: revision,
    );

/// Le cahier que le serveur rend : chacun s'est arrete a 2:16, la page 4 etait
/// montree ; Dalia, arrivee tard, peut etre ajoutee.
Map<String, Object?> cahierBrut({bool envoye = false}) {
  final Map<String, Object?> brut = pointAFaireBrut(envoye: envoye, page: 4);
  return <String, Object?>{
    ...brut,
    'eleves': <Object?>[
      for (final Object? e in brut['eleves']! as List<Object?>)
        <String, Object?>{
          ...e! as Map<String, Object?>,
          'passages': <Object?>[if (envoye) _brut(17, 24)],
          'remarques': <Object?>[
            if (envoye && (e as Map<String, Object?>)['student_id'] == 'e2')
              'lecture',
          ],
          'dernier': _brut(6, 16),
          'propose': envoye ? null : _brut(17, 24),
        },
    ],
    'a_ajouter': <Object?>[
      <String, Object?>{
        'student_id': 'e4',
        'prenom': 'Dalia',
        'dernier': _brut(6, 10),
        'propose': _brut(11, 24),
      },
    ],
    'hors_point': <Object?>[
      <String, Object?>{
        'student_id': 'e4',
        'prenom': 'Dalia',
        'presence': 'partielle',
      },
      <String, Object?>{
        'student_id': 'e5',
        'prenom': 'Eyüp',
        'presence': 'absente',
      },
    ],
  };
}

Future<GoRouter> _ouvrir(
  WidgetTester tester,
  FauxPointSeance port, {
  CoffreCahiers? coffre,
  Size taille = const Size(390, 2400),
  double echelle = 1,
  TextDirection? direction,
  ThemeMode theme = ThemeMode.light,
  bool avis = false,
  List<Override> surcharges = const <Override>[],
}) async {
  final GoRouter routeur = await monterRouteur(
    tester,
    Routes.pointSeancePour('s1'),
    avis: avis,
    source: FausseSourceSession(sessionActive(AppRole.teacher)),
    taille: taille,
    echelle: echelle,
    direction: direction,
    themeMode: theme,
    surcharges: <Override>[
      portPointSeanceProvider.overrideWithValue(port),
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
      ...surchargesMadina15(page: 4),
      // 2:17 a 2:24 : la page 4.
      pageDuVersetProvider.overrideWith((Ref _, _) async => 4),
      if (coffre != null) coffreCahiersProvider.overrideWithValue(coffre),
      ...surcharges,
    ],
  );
  await stabiliser(tester);
  return routeur;
}

String? _avis(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
        .read(avisEphemereProvider);

/// Pose le passage de la carte ouverte, comme le doigt sur la page.
Future<void> _poser(WidgetTester tester, int debut, int fin, {int rang = 0}) {
  tester
      .widgetList<PassageCoran>(find.byType(PassageCoran))
      .elementAt(rang)
      .onPassage!(_passage(debut, fin).passage);
  return tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(chargerPoliceMadina15);
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('deja rempli : une reponse pour l eleve tire, un toucher par '
      'eleve, puis envoyer', (WidgetTester tester) async {
    final FauxPointSeance port = FauxPointSeance(point: cahierBrut());
    await _ouvrir(tester, port);
    // La premiere carte dit ou elle s'etait arretee, et propose la suite.
    expect(find.byKey(CartesCahier.cleCarte('e1')), findsOneWidget);
    expect(_cle('cahier-derniere-fois'), findsOneWidget);
    expect(
      tester.widget<PassageCoran>(find.byType(PassageCoran)).passage,
      _passage(17, 24).passage,
    );
    await repondre(tester, 'e1', ReponsePoint.acquis);
    expect(
      find.text(t.cahierEleve.confirmerPuis(prenom: 'Bilal')),
      findsOneWidget,
    );
    await toucherVisible(tester, find.byKey(CartesCahier.cleConfirmer));
    expect(find.byKey(CartesCahier.cleCarte('e2')), findsOneWidget);
    await toucherVisible(tester, find.byKey(CartesCahier.cleConfirmer));
    expect(find.text(t.cahierEleve.confirmerRelire), findsOneWidget);
    await toucherVisible(tester, find.byKey(CartesCahier.cleConfirmer));
    // La relecture dit tout, l'absent et la presente en partie compris.
    expect(_cle('cahier-ligne-e3'), findsOneWidget);
    expect(find.text(t.cahierEleve.absentRecoit), findsOneWidget);
    expect(find.text(t.cahierEleve.enPartieRecoit), findsOneWidget);
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    expect(port.passagesRecus, <String, List<PassageCahier>>{
      for (final String e in <String>['e1', 'e2', 'e3'])
        e: <PassageCahier>[_passage(17, 24)],
    });
    // Les passages disent la page : l'application n'en envoie pas.
    expect(port.pages.single, isNull);
    expect(find.byType(PointSeancePage), findsNothing);
  });

  testWidgets(
    '« Meme passage pour toute la classe » : le passage, sa revision, '
    'jamais la reponse ; une carte confirmee garde le sien',
    (WidgetTester tester) async {
      final FauxPointSeance port = FauxPointSeance(point: cahierBrut());
      await _ouvrir(tester, port);
      await ouvrirCarte(tester, 'e2');
      await _poser(tester, 17, 20);
      await toucherVisible(tester, find.byKey(CartesCahier.cleConfirmer));
      await ouvrirCarte(tester, 'e1');
      await repondre(tester, 'e1', ReponsePoint.aRenforcer);
      await toucherVisible(tester, _cle('cahier-ajouter-passage'));
      await tester.pumpAndSettle();
      await tester.tap(_cle('cahier-revision'));
      await tester.pumpAndSettle();
      await tester.tap(_cle('cahier-document-coran'));
      await tester.pumpAndSettle();
      await _poser(tester, 6, 10, rang: 1);
      await toucherVisible(tester, find.byKey(CartesCahier.clePourTous));
      expect(
        _avis(tester),
        '${t.cahierEleve.pourTousFait} '
        '${t.cahierEleve.garde(prenom: 'Bilal')}',
      );
      await envoyerLeCahier(tester);
      await stabiliser(tester);
      final List<PassageCahier> copie = <PassageCahier>[
        _passage(17, 24),
        _passage(6, 10, revision: true),
      ];
      expect(port.passagesRecus, <String, List<PassageCahier>>{
        'e1': copie,
        'e2': <PassageCahier>[_passage(17, 20)],
        'e3': copie,
      });
      expect(port.envois.single['e3'], ReponsePoint.aSuivi);
    },
  );

  testWidgets(
    'la lecon etait dans un livre : on change de document, la page du '
    'livre s ouvre',
    (WidgetTester tester) async {
      final FauxPointSeance port = FauxPointSeance(point: cahierBrut());
      await _ouvrir(tester, port);
      await toucherVisible(tester, _cle('cahier-changer-document'));
      await tester.pumpAndSettle();
      await tester.tap(
        _cle('cahier-document-${LivreClasse.apprendre.ressourceId}'),
      );
      await stabiliser(tester);
      final Passage livre = tester
          .widget<PassageLivre>(find.byType(PassageLivre))
          .passage;
      expect(livre.support, LivreClasse.apprendre.ressourceId);
      expect(livre.edition, editionDuJour(LivreClasse.apprendre));
      expect(livre.debut, const Borne(1, ou: 'L1'));
      expect(livre.complet, isFalse);
    },
  );

  testWidgets(
    'la lecon est dans un livre, la page du Coran pas encore lue : un '
    'toucher sur « Le Coran » ferme la feuille et ouvre la page de la classe',
    (WidgetTester tester) async {
      final Map<String, Object?> brut = cahierBrut();
      for (final Object? e in brut['eleves']! as List<Object?>) {
        (e! as Map<String, Object?>)['propose'] = <String, Object?>{
          'support': LivreClasse.apprendre.ressourceId,
          'debut': <String, Object?>{'ou': 'L1', 'rang': 1},
        };
      }
      await _ouvrir(
        tester,
        FauxPointSeance(point: brut),
        surcharges: <Override>[
          pageMushafProvider.overrideWith(
            (Ref _, _) => Completer<PageMushafVM>().future,
          ),
        ],
      );
      expect(find.byType(PassageLivre), findsOneWidget);
      await toucherVisible(tester, _cle('cahier-changer-document'));
      await stabiliser(tester);
      await tester.tap(_cle('cahier-document-coran'));
      // Un second toucher, dans l'elan, ne ferme rien de plus.
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(_cle('cahier-document-coran'), warnIfMissed: false);
      await stabiliser(tester);
      expect(_cle('cahier-document-coran'), findsNothing);
      expect(find.byType(PointSeancePage), findsOneWidget);
      expect(
        tester.widget<PassageCoran>(find.byType(PassageCoran)).passage,
        const Passage(
          support: supportCoran,
          debut: Borne(17, ou: '2'),
        ),
      );
    },
  );

  testWidgets(
    'un double appui sur un document ne touche pas la carte dessous',
    (WidgetTester tester) async {
      for (final int ms in <int>[60, 120, 200]) {
        final FauxPointSeance port = FauxPointSeance(point: cahierBrut());
        await _ouvrir(tester, port, taille: const Size(390, 844));
        await ouvrirCarte(tester, 'e2');
        final Finder document = _cle('cahier-document-coran');
        final Finder reponse = find.descendant(
          of: _cle('point-seance-choix-e2'),
          matching: find.text(t.pointSeance.aRenforcer),
        );
        await toucherVisible(tester, _cle('cahier-changer-document'));
        await tester.pumpAndSettle();
        // La reponse passe sous la ligne du document.
        final ScrollPosition page = Scrollable.of(
          tester.element(find.byType(CartesCahier)),
        ).position;
        final Offset la = tester.getCenter(document);
        page.jumpTo(page.pixels + tester.getCenter(reponse).dy - la.dy);
        await tester.pump();
        final Offset doigt = Offset(tester.getCenter(reponse).dx, la.dy);
        expect(tester.getCenter(reponse).dy, closeTo(la.dy, 1));
        await tester.tapAt(doigt);
        await tester.pump(Duration(milliseconds: ms));
        await tester.tapAt(doigt);
        await tester.pumpAndSettle();
        expect(document, findsNothing);
        expect(_cle('cahier-remarque-lecture'), findsNothing, reason: '$ms ms');
        // Un appui voulu, ensuite, compte.
        await tester.pump(AppDelais.secondAppui);
        await toucherVisible(tester, reponse);
        expect(_cle('cahier-remarque-lecture'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      }
    },
  );

  testWidgets('« A renforcer » : quoi, lu par la famille ; revenu a « A suivi '
      '», plus rien', (WidgetTester tester) async {
    final FauxPointSeance port = FauxPointSeance(point: cahierBrut());
    await _ouvrir(tester, port);
    await repondre(tester, 'e1', ReponsePoint.aRenforcer);
    await toucherVisible(tester, _cle('cahier-remarque-prononciation'));
    await repondre(tester, 'e2', ReponsePoint.aRenforcer);
    await toucherVisible(tester, _cle('cahier-remarque-lecture'));
    await repondre(tester, 'e2', ReponsePoint.aSuivi);
    expect(_cle('cahier-remarque-lecture'), findsNothing);
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    expect(port.remarquesRecues['e1'], <RemarquePoint>{
      RemarquePoint.prononciation,
    });
    expect(port.remarquesRecues['e2'], isEmpty);
  });

  testWidgets('arrivee tard : un toucher ajoute sa carte, sans quoi rien ne '
      'part pour elle', (WidgetTester tester) async {
    final FauxPointSeance port = FauxPointSeance(point: cahierBrut());
    await _ouvrir(tester, port);
    await repondre(tester, 'e1', ReponsePoint.acquis);
    await toucherVisible(tester, _cle('cahier-ajouter-e4'));
    expect(find.byKey(CartesCahier.cleCarte('e4')), findsOneWidget);
    expect(_cle('cahier-ajouter-e4'), findsNothing);
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    expect(port.passagesRecus['e4'], <PassageCahier>[_passage(11, 24)]);
    expect(port.envois.single['e4'], ReponsePoint.aSuivi);
  });

  testWidgets('application tuee au milieu : on reprend a la meme carte, avec '
      'ses passages', (WidgetTester tester) async {
    final CoffreCahiersMemoire coffre = CoffreCahiersMemoire();
    final FauxPointSeance port = FauxPointSeance(point: cahierBrut());
    await _ouvrir(tester, port, coffre: coffre);
    await repondre(tester, 'e1', ReponsePoint.acquis);
    await toucherVisible(tester, find.byKey(CartesCahier.cleConfirmer));
    await _poser(tester, 17, 22);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await _ouvrir(tester, port, coffre: coffre);
    expect(find.byKey(CartesCahier.cleCarte('e2')), findsOneWidget);
    expect(
      tester.widget<PassageCoran>(find.byType(PassageCoran)).passage,
      _passage(17, 22).passage,
    );
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    expect(port.passagesRecus['e2'], <PassageCahier>[_passage(17, 22)]);
  });

  testWidgets('un passage sans fin ne se confirme pas : on dit ce qui manque ; '
      'retire, la carte avance', (WidgetTester tester) async {
    final Map<String, Object?> brut = cahierBrut();
    ((brut['eleves']! as List<Object?>).first!
        as Map<String, Object?>)['propose'] = _brut(
      17,
      null,
    );
    final FauxPointSeance port = FauxPointSeance(point: brut);
    await _ouvrir(tester, port);
    await repondre(tester, 'e1', ReponsePoint.acquis);
    await toucherVisible(tester, find.byKey(CartesCahier.cleConfirmer));
    expect(find.byKey(CartesCahier.cleCarte('e1')), findsOneWidget);
    expect(_avis(tester), t.cahierEleve.manqueFin(prenom: 'Aïcha'));
    // Par les prenoms, on peut aller relire : cela se lit, et rien ne part.
    await ouvrirCarte(tester, 'e2');
    await toucherVisible(tester, find.byKey(CartesCahier.cleConfirmer));
    await toucherVisible(tester, find.byKey(CartesCahier.cleConfirmer));
    expect(find.byKey(CartesCahier.cleCarte('e1')), findsOneWidget);
    await toucherVisible(tester, _cle('cahier-retirer-seul'));
    await toucherVisible(tester, find.byKey(CartesCahier.cleConfirmer));
    expect(find.textContaining(t.cahierEleve.sansPassage), findsOneWidget);
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    expect(port.passagesRecus['e1'], isEmpty);
  });

  testWidgets('« Meme passage » ne touche pas une carte deja changee, le dit, '
      'et s annule', (WidgetTester tester) async {
    final FauxPointSeance port = FauxPointSeance(point: cahierBrut());
    await _ouvrir(tester, port);
    await ouvrirCarte(tester, 'e2');
    // Change, pas encore confirme.
    await _poser(tester, 17, 19);
    await ouvrirCarte(tester, 'e1');
    await repondre(tester, 'e1', ReponsePoint.acquis);
    await _poser(tester, 18, 21);
    await toucherVisible(tester, find.byKey(CartesCahier.clePourTous));
    expect(
      _avis(tester),
      '${t.cahierEleve.pourTousFait} ${t.cahierEleve.garde(prenom: 'Bilal')}',
    );
    // Il reste a confirmer la sienne.
    expect(find.byKey(CartesCahier.cleCarte('e2')), findsOneWidget);
    expect(
      tester.widget<PassageCoran>(find.byType(PassageCoran)).passage,
      _passage(17, 19).passage,
    );
    ProviderScope.containerOf(tester.element(find.byType(CartesCahier)))
        .read(avisEphemereProvider.notifier)
        .onAnnuler!();
    await tester.pumpAndSettle();
    expect(find.byKey(CartesCahier.cleCarte('e1')), findsOneWidget);
    await ouvrirCarte(tester, 'e3');
    await tester.pumpAndSettle();
    expect(
      tester.widget<PassageCoran>(find.byType(PassageCoran)).passage,
      _passage(17, 24).passage,
    );
  });

  group('« Meme passage » : une carte remplie, puis touchee, est a '
      'l enseignant', () {
    final Map<String, Future<void> Function(WidgetTester)> gestes =
        <String, Future<void> Function(WidgetTester)>{
          'confirmee': (WidgetTester tester) async {
            await ouvrirCarte(tester, 'e2');
            await toucherVisible(tester, find.byKey(CartesCahier.cleConfirmer));
          },
          'repondue': (WidgetTester tester) =>
              repondre(tester, 'e2', ReponsePoint.aRenforcer),
          'remarquee': (WidgetTester tester) async {
            await toucherVisible(tester, _cle('cahier-remarque-lecture'));
          },
        };
    for (final MapEntry<String, Future<void> Function(WidgetTester)> g
        in gestes.entries) {
      testWidgets('${g.key} : le second passage de la classe la laisse', (
        WidgetTester tester,
      ) async {
        final Map<String, Object?> brut = cahierBrut();
        if (g.key == 'remarquee') {
          // Deja « A renforcer » : le seul geste est la remarque.
          ((brut['eleves']! as List<Object?>)[1]!
                  as Map<String, Object?>)['reponse'] =
              'a_renforcer';
        }
        final FauxPointSeance port = FauxPointSeance(point: brut);
        await _ouvrir(tester, port);
        await repondre(tester, 'e1', ReponsePoint.acquis);
        await _poser(tester, 17, 20);
        await toucherVisible(tester, find.byKey(CartesCahier.clePourTous));
        await ouvrirCarte(tester, 'e2');
        await g.value(tester);
        await ouvrirCarte(tester, 'e1');
        await _poser(tester, 17, 22);
        await toucherVisible(tester, find.byKey(CartesCahier.clePourTous));
        expect(
          _avis(tester),
          '${t.cahierEleve.pourTousFait} '
          '${t.cahierEleve.garde(prenom: 'Bilal')}',
        );
        await envoyerLeCahier(tester);
        await stabiliser(tester);
        expect(port.passagesRecus, <String, List<PassageCahier>>{
          'e1': <PassageCahier>[_passage(17, 22)],
          'e2': <PassageCahier>[_passage(17, 20)],
          'e3': <PassageCahier>[_passage(17, 22)],
        });
      });
    }
  });

  testWidgets('« Annuler » touche dans l avis : ce qui a ete choisi apres '
      'reste, le reste revient', (WidgetTester tester) async {
    final FauxPointSeance port = FauxPointSeance(point: cahierBrut());
    await _ouvrir(tester, port, avis: true);
    await repondre(tester, 'e1', ReponsePoint.acquis);
    await _poser(tester, 17, 20);
    await toucherVisible(tester, find.byKey(CartesCahier.clePourTous));
    await ouvrirCarte(tester, 'e2');
    await _poser(tester, 18, 19);
    final Finder annuler = find.byKey(BandeauAvisEphemere.cleAnnuler);
    expect(annuler.hitTestable(), findsOneWidget);
    await tester.tap(annuler);
    await tester.pumpAndSettle();
    // La carte d'ou le passage est parti se rouvre, avec le sien.
    expect(find.byKey(CartesCahier.cleCarte('e1')), findsOneWidget);
    expect(annuler, findsNothing);
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    expect(port.passagesRecus, <String, List<PassageCahier>>{
      'e1': <PassageCahier>[_passage(17, 20)],
      'e2': <PassageCahier>[_passage(18, 19)],
      'e3': <PassageCahier>[_passage(17, 24)],
    });
  });

  testWidgets('un changement de passage s annule, un par un', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, FauxPointSeance(point: cahierBrut()));
    expect(_cle('cahier-annuler-passage'), findsNothing);
    await _poser(tester, 17, 22);
    await _poser(tester, 18, 22);
    await toucherVisible(tester, _cle('cahier-annuler-passage'));
    expect(
      tester.widget<PassageCoran>(find.byType(PassageCoran)).passage,
      _passage(17, 22).passage,
    );
    await toucherVisible(tester, _cle('cahier-annuler-passage'));
    expect(
      tester.widget<PassageCoran>(find.byType(PassageCoran)).passage,
      _passage(17, 24).passage,
    );
    expect(_cle('cahier-annuler-passage'), findsNothing);
  });

  group('dans de vraies hauteurs', () {
    for (final Size taille in const <Size>[
      Size(390, 844),
      Size(320, 568),
      Size(1280, 720),
      Size(1440, 900),
    ]) {
      testWidgets('$taille : « Confirmer » est a portee, et on arrive en haut '
          'de la carte suivante', (WidgetTester tester) async {
        await _ouvrir(
          tester,
          FauxPointSeance(point: cahierBrut()),
          taille: taille,
        );
        final Finder page = find.byType(Scrollable).hitTestable().first;
        final ScrollableState defilement = Scrollable.of(
          tester.element(find.byType(CartesCahier)),
        );
        expect(page, findsOneWidget);
        // Sans reponse, le bouton le dit et mene aux reponses.
        final Finder manque = _cle('point-seance-manque-tire');
        expect(manque.hitTestable(), findsOneWidget);
        await tester.tap(manque);
        await tester.pumpAndSettle();
        expect(_cle('point-seance-choix-e1').hitTestable(), findsOneWidget);
        await tester.tap(find.text(t.pointSeance.acquis).hitTestable());
        await tester.pump();
        for (final String suivante in <String>['e2', 'e3', '']) {
          defilement.position.jumpTo(defilement.position.maxScrollExtent);
          await tester.pump();
          final Finder confirmer = find.byKey(CartesCahier.cleConfirmer);
          expect(confirmer.hitTestable(), findsOneWidget);
          await tester.tap(confirmer);
          await tester.pumpAndSettle();
          final Finder carte = suivante.isEmpty
              ? _cle('cahier-relecture')
              : find.byKey(CartesCahier.cleCarte(suivante));
          expect(carte, findsOneWidget);
          expect(
            tester.getTopLeft(carte).dy,
            inInclusiveRange(0, taille.height / 2),
            reason: 'le haut de $suivante',
          );
          if (suivante.isNotEmpty) {
            expect(
              find
                  .descendant(
                    of: carte,
                    matching: find.text(prenomsDuPoint[suivante]!),
                  )
                  .hitTestable(),
              findsOneWidget,
            );
            expect(confirmer.hitTestable(), findsOneWidget);
          }
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  // Dans la liste des gestes, tenir le rond juste au-dessus du bouton colle fait
  // avancer la page ; plus haut, rien ne bouge.
  for (final Size taille in const <Size>[Size(390, 844), Size(320, 568)]) {
    testWidgets('$taille : le rond tenu au-dessus du bouton fait avancer la '
        'liste', (WidgetTester tester) async {
      final Map<String, Object?> brut = cahierBrut();
      for (final Object? e in brut['eleves']! as List<Object?>) {
        (e! as Map<String, Object?>)['propose'] = <String, Object?>{
          'support': LivreClasse.priere.ressourceId,
          'edition': editionDuJour(LivreClasse.priere),
          'debut': <String, Object?>{'ou': 'debout', 'rang': 1},
          'fin': <String, Object?>{'ou': 'takbir', 'rang': 1},
        };
      }
      await _ouvrir(tester, FauxPointSeance(point: brut), taille: taille);
      await repondre(tester, 'e1', ReponsePoint.acquis);
      final ScrollPosition page = Scrollable.of(
        tester.element(find.byType(SurfaceDuPassage)),
        axis: Axis.vertical,
      ).position;
      final Finder rond = find.byKey(SurfaceDuPassage.cleRond(Bout.fin));
      for (final (double auDessus, bool avance) in const <(double, bool)>[
        (30, true),
        (110, false),
      ]) {
        page.jumpTo(
          page.pixels + tester.getCenter(rond).dy - taille.height * 0.4,
        );
        await tester.pumpAndSettle();
        final double haut = tester
            .getRect(find.byKey(CartesCahier.cleConfirmer))
            .top;
        final Offset depart =
            tester.getRect(rond).topCenter + const Offset(0, 16);
        final double avant = page.pixels;
        final TestGesture doigt = await tester.startGesture(depart);
        for (int i = 1; i <= 12; i++) {
          await doigt.moveTo(
            Offset(
              depart.dx,
              depart.dy + (haut - auDessus - depart.dy) * i / 12,
            ),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
        for (int i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 34));
        }
        expect(
          page.pixels - avant,
          avance ? greaterThan(200) : 0,
          reason: '$auDessus',
        );
        await doigt.up();
        await tester.pumpAndSettle();
        await toucherVisible(tester, _cle('cahier-annuler-passage'));
        await tester.pumpAndSettle();
      }
    });
  }

  group('la carte suit le doigt', () {
    for (final TextDirection sens in TextDirection.values) {
      final double versLaSuite = sens == TextDirection.ltr ? -1 : 1;
      testWidgets('$sens : elle suit, revient avant un tiers, change apres, '
          'ou d un lancer', (WidgetTester tester) async {
        if (sens == TextDirection.rtl) {
          await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
        }
        await _ouvrir(
          tester,
          FauxPointSeance(point: cahierBrut()),
          taille: const Size(390, 844),
          direction: sens,
        );
        final Finder e1 = find.byKey(CartesCahier.cleCarte('e1'));
        final Finder e2 = find.byKey(CartesCahier.cleCarte('e2'));
        final Finder nom = find.descendant(
          of: e1,
          matching: find.text('Aïcha'),
        );
        final double repos = tester.getTopLeft(nom).dx;
        Future<void> glisser(double pas, {int fois = 6}) async {
          final TestGesture doigt = await tester.startGesture(
            tester.getCenter(nom),
          );
          for (int i = 0; i < fois; i++) {
            await doigt.moveBy(Offset(versLaSuite * pas, 0));
            await tester.pump(const Duration(milliseconds: 100));
          }
          // Le doigt s'arrete avant de se lever : aucun lancer.
          await tester.pump(const Duration(milliseconds: 300));
          if (fois == 6) {
            expect(
              (tester.getTopLeft(nom).dx - repos) * versLaSuite,
              greaterThan(pas * 3),
              reason: 'elle suit le doigt',
            );
            expect(e2, findsOneWidget, reason: 'la voisine se voit');
          }
          await doigt.up();
          await tester.pumpAndSettle();
        }

        await glisser(16);
        expect(e1, findsOneWidget);
        expect(e2, findsNothing);
        expect(tester.getTopLeft(nom).dx, repos);
        await glisser(40);
        expect(e1, findsNothing);
        expect(e2, findsOneWidget);
        // Un lancer normal revient a la premiere.
        await tester.fling(
          find.descendant(of: e2, matching: find.text('Bilal')),
          Offset(-versLaSuite * 80, 0),
          500,
        );
        await tester.pumpAndSettle();
        expect(e1, findsOneWidget);
        // Au bout, elle resiste et revient.
        await tester.fling(nom, Offset(-versLaSuite * 80, 0), 500);
        await tester.pumpAndSettle();
        expect(e1, findsOneWidget);
        expect(tester.getTopLeft(nom).dx, repos);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('jamais pendant un defilement, ni depuis un rond', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        FauxPointSeance(point: cahierBrut()),
        taille: const Size(390, 844),
      );
      final Finder e1 = find.byKey(CartesCahier.cleCarte('e1'));
      final double repos = tester.getTopLeft(e1).dx;
      await tester.dragFrom(const Offset(195, 500), const Offset(60, -200));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(e1).dx, repos);
      final Finder rond = find.byKey(SurfaceDuPassage.cleRond(Bout.debut));
      await tester.ensureVisible(rond);
      await tester.pumpAndSettle();
      final TestGesture doigt = await tester.startGesture(
        tester.getRect(rond).topCenter + const Offset(0, 16),
      );
      for (int i = 0; i < 8; i++) {
        await doigt.moveBy(const Offset(-30, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.getTopLeft(e1).dx, repos);
      await doigt.up();
      await tester.pumpAndSettle();
      expect(e1, findsOneWidget);
    });
  });

  testWidgets('deja envoye : la relecture ; un passage change propose la '
      'correction', (WidgetTester tester) async {
    final FauxPointSeance port = FauxPointSeance(
      point: cahierBrut(envoye: true),
    );
    await _ouvrir(tester, port);
    expect(_cle('cahier-ligne-e1'), findsOneWidget);
    expect(
      find.textContaining(t.cahierEleve.aRenforcerQuoi(quoi: 'lecture')),
      findsOneWidget,
    );
    expect(find.byKey(CartesCahier.cleEnvoyer), findsNothing);
    await ouvrirCarte(tester, 'e3');
    await _poser(tester, 17, 20);
    await relireLeCahier(tester);
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    expect(port.passagesRecus['e3'], <PassageCahier>[_passage(17, 20)]);
    expect(_avis(tester), t.pointSeance.corrige);
  });

  for (final Size taille in const <Size>[Size(320, 2600), Size(1440, 1600)]) {
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final double echelle in <double>[1, 2]) {
        testWidgets('rien ne deborde : ${taille.width.toInt()} '
            '${langue.languageCode} x$echelle', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _ouvrir(
            tester,
            FauxPointSeance(point: cahierBrut()),
            taille: taille,
            echelle: echelle,
            direction: langue == AppLocale.ar ? TextDirection.rtl : null,
          );
          await repondre(tester, 'e1', ReponsePoint.aRenforcer);
          expect(tester.takeException(), isNull);
          await relireLeCahier(tester);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  // CAPTURE_DIR=docs/current/captures/E2E/CAHIER-CARTES flutter test \
  //   test/features/point_seance/cartes_cahier_test.dart
  group('CAHIER-CARTES captures', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    // De vraies hauteurs d'ecran : a l'ouverture, en bas, sous le doigt, la
    // suivante, puis la relecture.
    for (final Size taille in const <Size>[
      Size(320, 568),
      Size(390, 844),
      Size(1280, 720),
      Size(1440, 900),
    ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String nom = '${taille.width.toInt()}-${langue.languageCode}';
        testWidgets(nom, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _ouvrir(
            tester,
            FauxPointSeance(point: cahierBrut()),
            taille: taille,
            direction: langue == AppLocale.ar ? TextDirection.rtl : null,
          );
          await repondre(tester, 'e1', ReponsePoint.aRenforcer);
          final ScrollPosition page = Scrollable.of(
            tester.element(find.byType(CartesCahier)),
          ).position;
          Future<void> prendre(String quoi) async {
            await stabiliser(tester);
            await capturerVue(tester, 'carte-$quoi-$nom', finesse: 2);
          }

          page.jumpTo(0);
          await prendre('1-ouverte');
          page.jumpTo(page.maxScrollExtent);
          await prendre('2-bas');
          page.jumpTo(0);
          await tester.pump();
          final TestGesture doigt = await tester.startGesture(
            tester.getCenter(find.text('Aïcha').last),
          );
          for (int i = 0; i < 8; i++) {
            await doigt.moveBy(
              Offset(taille.width / (langue == AppLocale.ar ? 20 : -20), 0),
            );
            await tester.pump(const Duration(milliseconds: 50));
          }
          await prendre('3-glisse');
          await doigt.up();
          await tester.pumpAndSettle();
          await prendre('4-suivante');
          await relireLeCahier(tester);
          await prendre('5-relire');
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
