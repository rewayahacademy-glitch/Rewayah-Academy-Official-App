// Une seule page de fin de seance, avec ou sans eleve present (directeur,
// 26/12/2026) : personne n'est reste, un present en partie, « il etait bien la
// », l'ancien cahier l'avait deja close, la seance n'a pas eu lieu, l'ancienne
// adresse.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/point_seance/phrase_point_envoye.dart';
import 'package:rewayah_academy/core/point_seance/point_seance_supabase.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/point_seance/cartes_cahier.dart';
import 'package:rewayah_academy/features/point_seance/feuille_bien_la.dart';
import 'package:rewayah_academy/features/point_seance/point_seance_page.dart';

import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import 'faux_point_seance.dart';
import 'gestes_cahier.dart';

Future<GoRouter> _ouvrir(
  WidgetTester tester,
  FauxPointSeance port, {
  String? adresse,
  Size taille = const Size(390, 1600),
}) async {
  final GoRouter routeur = await monterRouteur(
    tester,
    adresse ?? Routes.pointSeancePour('s1'),
    source: FausseSourceSession(sessionActive(AppRole.teacher)),
    taille: taille,
    surcharges: [
      portPointSeanceProvider.overrideWithValue(port),
      horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
    ],
  );
  await stabiliser(tester);
  return routeur;
}

Finder _cle(String cle) => find.byKey(ValueKey<String>(cle));

Future<void> _bienLa(WidgetTester tester, {String? motif}) async {
  await toucherVisible(tester, _cle('point-hors-e4'));
  await tester.pumpAndSettle();
  if (motif != null) await toucherVisible(tester, find.text(motif));
  await toucherVisible(tester, find.byKey(FeuilleBienLa.cleConfirmer));
  await tester.pumpAndSettle();
}

void main() {
  for (final Size taille in const <Size>[
    Size(390, 1600),
    Size(820, 1180),
    Size(1180, 820),
  ]) {
    testWidgets('personne n est reste (${taille.width.toInt()}) : la page le '
        'dit et part en un toucher, avec une note', (
      WidgetTester tester,
    ) async {
      final FauxPointSeance port = FauxPointSeance(point: pointSansPresent());
      await _ouvrir(tester, port, taille: taille);
      expect(find.text(t.pointSeance.personne), findsOneWidget);
      expect(find.text(t.pointSeance.personneAide), findsOneWidget);
      expect(find.text(t.pointSeance.paieSeance), findsOneWidget);
      // Absent, et non « la lecon de la classe l'attend » : il n'y en a pas.
      expect(find.text(t.pointSeance.absent), findsNWidgets(2));
      expect(find.text(t.cahierEleve.absentRecoit), findsNothing);
      await tester.enterText(_cle('point-seance-note'), 'Personne ce soir');
      await toucherVisible(tester, find.byKey(CartesCahier.cleEnvoyer));
      await stabiliser(tester);
      expect(port.envois.single, isEmpty);
      expect(port.notes.single, 'Personne ce soir');
      expect(port.essais.single.correction, isFalse);
      expect(find.byType(PointSeancePage), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('un seul eleve, present en partie : sa carte s ajoute et part', (
    WidgetTester tester,
  ) async {
    final FauxPointSeance port = FauxPointSeance(
      point: pointSansPresent(partiel: true),
    );
    await _ouvrir(tester, port);
    expect(find.text(t.pointSeance.enPartie), findsOneWidget);
    await toucherVisible(tester, _cle('cahier-ajouter-e4'));
    await tester.pumpAndSettle();
    expect(find.byKey(CartesCahier.cleCarte('e4')), findsOneWidget);
    await toucherVisible(tester, find.byKey(CartesCahier.cleEnvoyer));
    await stabiliser(tester);
    expect(port.envois.single, <String, ReponsePoint>{
      'e4': ReponsePoint.aSuivi,
    });
  });

  testWidgets('« il etait bien la » : un motif, le serveur, puis sa carte', (
    WidgetTester tester,
  ) async {
    final FauxPointSeance port = FauxPointSeance(point: pointSansPresent());
    await _ouvrir(tester, port);
    expect(find.text(t.pointSeance.bienLa.invitation), findsOneWidget);
    // Sans motif, le bouton dit ce qui manque et rien ne part.
    await _bienLa(tester);
    expect(find.text(t.formulaire.motif.manque), findsOneWidget);
    expect(port.presences, isEmpty);
    await toucherVisible(
      tester,
      find.text(t.motifs.presenceCorrigee.nonDetectee),
    );
    await toucherVisible(tester, find.byKey(FeuilleBienLa.cleConfirmer));
    await tester.pumpAndSettle();
    expect(port.presences, <(String, String)>[
      ('e4', t.motifs.presenceCorrigee.nonDetectee),
    ]);
    expect(find.byType(FeuilleBienLa), findsNothing);
    expect(find.byKey(CartesCahier.cleCarte('e4')), findsOneWidget);
    expect(port.envois, isEmpty, reason: 'corriger n envoie pas le point');
  });

  testWidgets('la direction a deja decide : dit dans la feuille, rien ne '
      'change', (WidgetTester tester) async {
    final FauxPointSeance port = FauxPointSeance(point: pointSansPresent())
      ..refusPresence = RefusPoint.presenceDecidee;
    await _ouvrir(tester, port);
    await _bienLa(tester, motif: t.motifs.presenceCorrigee.reseau);
    expect(
      find.text(t.pointSeance.bienLa.dejaDecide(prenom: 'Dalia')),
      findsOneWidget,
    );
    expect(find.byType(FeuilleBienLa), findsOneWidget);
  });

  testWidgets(
    '« il etait bien la », reponse perdue : la page se relit, sa carte '
    'est la',
    (WidgetTester tester) async {
      final FauxPointSeance port = FauxPointSeance(point: pointSansPresent())
        ..presencePerdue = true;
      await _ouvrir(tester, port);
      await _bienLa(tester, motif: t.motifs.presenceCorrigee.reseau);
      expect(find.text(t.pointSeance.bienLa.sansReponse), findsOneWidget);
      expect(find.text(t.pointSeance.bienLa.echec), findsNothing);
      Navigator.of(tester.element(find.byType(FeuilleBienLa))).pop();
      await tester.pumpAndSettle();
      expect(find.byKey(CartesCahier.cleCarte('e4')), findsOneWidget);
      expect(find.text(t.pointSeance.personne), findsNothing);
    },
  );

  testWidgets('la page date d avant une correction : jamais « une reponse pour '
      '. », elle se relit', (WidgetTester tester) async {
    final FauxPointSeance port = FauxPointSeance(point: pointSansPresent());
    await _ouvrir(tester, port);
    // La direction corrige : Dalia est l'eleve a ecouter.
    port
      ..refus = RefusPoint.eleveTireSansReponse
      ..point = <String, Object?>{
        ...pointSansPresent(),
        'eleve_tire': 'e4',
        'eleves': <Object?>[
          <String, Object?>{
            'student_id': 'e4',
            'prenom': 'Dalia',
            'tire': true,
          },
        ],
        'hors_point': const <Object?>[],
      };
    await toucherVisible(tester, find.byKey(CartesCahier.cleEnvoyer));
    await stabiliser(tester);
    expect(find.text(t.cahierEleve.manqueReponse(prenom: '')), findsNothing);
    expect(find.text(t.pointSeance.refusPresents), findsOneWidget);
    expect(find.byKey(CartesCahier.cleCarte('e4')), findsOneWidget);
    expect(port.envois, isEmpty);
  });

  testWidgets(
    'd autres cartes confirmees, puis « il etait bien la » : sa carte '
    's ouvre, rien ne part a sa place',
    (WidgetTester tester) async {
      final FauxPointSeance port = FauxPointSeance(point: pointAFaireBrut());
      await _ouvrir(tester, port);
      await repondre(tester, 'e1', ReponsePoint.acquis);
      await relireLeCahier(tester);
      expect(find.byKey(CartesCahier.cleEnvoyer), findsOneWidget);
      await _bienLa(tester, motif: t.motifs.presenceCorrigee.retard);
      await stabiliser(tester);
      expect(find.byKey(CartesCahier.cleCarte('e4')), findsOneWidget);
      expect(find.byKey(CartesCahier.cleEnvoyer), findsNothing);
      await relireLeCahier(tester);
      await toucherVisible(tester, find.byKey(CartesCahier.cleEnvoyer));
      await stabiliser(tester);
      expect(port.envois.single['e4'], ReponsePoint.aSuivi);
    },
  );

  testWidgets('refuse car deja close : jamais « le delai est passe »', (
    WidgetTester tester,
  ) async {
    final FauxPointSeance port = FauxPointSeance(point: pointSansPresent());
    await _ouvrir(tester, port);
    await tester.enterText(_cle('point-seance-note'), 'Personne ce soir');
    port
      ..refus = RefusPoint.dejaClose
      ..point = pointSansPresent(closeLe: '2026-11-12T18:05:00Z');
    await toucherVisible(tester, find.byKey(CartesCahier.cleEnvoyer));
    await stabiliser(tester);
    expect(_cle('point-seance-clos'), findsOneWidget);
    expect(find.text(t.pointSeance.clos), findsOneWidget, reason: 'une fois');
    expect(find.byKey(CartesCahier.cleDeCote), findsOneWidget);
    expect(find.text(t.pointSeance.refusDelai), findsNothing);
  });

  testWidgets('une absence excusee par la direction ne se touche pas', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, FauxPointSeance(point: pointSansPresent()));
    await toucherVisible(tester, _cle('point-hors-e5'));
    await tester.pumpAndSettle();
    expect(find.byType(FeuilleBienLa), findsNothing);
  });

  testWidgets('avec des presents, l absent se corrige depuis la relecture', (
    WidgetTester tester,
  ) async {
    final FauxPointSeance port = FauxPointSeance(
      point: pointAFaireBrut(envoye: true),
    );
    await _ouvrir(tester, port);
    await _bienLa(tester, motif: t.motifs.presenceCorrigee.retard);
    expect(port.presences.single.$1, 'e4');
  });

  testWidgets('close par l ancien cahier : la page le dit, rien ne s envoie', (
    WidgetTester tester,
  ) async {
    await _ouvrir(
      tester,
      FauxPointSeance(point: pointSansPresent(closeLe: '2026-11-12T18:05:00Z')),
    );
    expect(_cle('point-seance-clos'), findsOneWidget);
    expect(
      find.text(
        phrasePointEnvoye(
          DateTime.utc(2026, 11, 12, 18, 5),
          maintenant: DateTime.now(),
        ),
      ),
      findsOneWidget,
    );
    expect(find.text(t.pointSeance.clos), findsOneWidget);
    expect(find.byKey(CartesCahier.cleEnvoyer), findsNothing);
    expect(find.text(t.pointSeance.bienLa.invitation), findsNothing);
  });

  testWidgets('close avec des presents : l ancien cahier se relit, aucune '
      'reponse inventee', (WidgetTester tester) async {
    await _ouvrir(
      tester,
      FauxPointSeance(
        point: <String, Object?>{
          ...pointAFaireBrut(),
          'peut_envoyer': false,
          'close_le': '2026-11-12T18:05:00Z',
          'ancien': <String, Object?>{
            'version': 1,
            'position_reprise': 'Page 3 du Coran',
            'page_reprise': 3,
            'eleves': <Object?>[
              <String, Object?>{'student_id': 'e1', 'confirme': true},
              <String, Object?>{
                'student_id': 'e2',
                'confirme': true,
                'point_phonetique': 'sin_sad',
                'travail_maison': 'Relire la page 3',
                'performance': 'inconnue',
              },
            ],
          },
        },
      ),
    );
    expect(_cle('point-seance-clos'), findsOneWidget);
    expect(find.text('Page 3 du Coran'), findsOneWidget);
    expect(find.textContaining('Relire la page 3'), findsOneWidget);
    expect(find.textContaining('س'), findsOneWidget);
    expect(find.textContaining('sin_sad'), findsNothing);
    expect(find.textContaining(t.pointSeance.aSuivi), findsNothing);
    expect(find.text(t.cahierEleve.sansPassage), findsNothing);
    expect(find.byKey(CartesCahier.cleEnvoyer), findsNothing);
  });

  testWidgets('une seance finie qui n a pas eu lieu ne dit pas « pas '
      'terminee »', (WidgetTester tester) async {
    await _ouvrir(
      tester,
      FauxPointSeance(
        point: <String, Object?>{
          ...pointSansPresent(),
          'tenue': false,
          'peut_envoyer': false,
        },
      ),
    );
    expect(find.text(t.pointSeance.pasLieuTitre), findsOneWidget);
    expect(find.text(t.pointSeance.nonTenueTitre), findsNothing);
  });

  testWidgets('l ancienne adresse mene au point, retour compris', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await _ouvrir(
      tester,
      FauxPointSeance(point: pointSansPresent()),
      adresse:
          '${Routes.enseignantSeance}/s1/cahier'
          '?retour=${Routes.enseignantClasses}',
    );
    expect(find.byType(PointSeancePage), findsOneWidget);
    final Uri ici = routeur.routeInformationProvider.value.uri;
    expect(ici.path, Routes.pointSeancePour('s1'));
    expect(ici.queryParameters['retour'], Routes.enseignantClasses);
  });

  test('les refus du serveur', () {
    RefusPoint r(String message, [String code = '22023']) =>
        PointSeanceSupabase.refusDepuis(code, message);
    expect(r('point_seance_deja_close'), RefusPoint.dejaClose);
    expect(r('presence_deja_decidee'), RefusPoint.presenceDecidee);
    expect(r('ExceptionNonAutorisee', '42501'), RefusPoint.refuse);
    // Le serveur n'a pas encore la fonction : on reessaie, rien n'est refuse.
    expect(r('introuvable', 'PGRST202'), RefusPoint.reseau);
  });
}
