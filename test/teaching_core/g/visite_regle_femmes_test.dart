// VISITE-REGLE-FEMMES (02/01/2027) : un homme de la direction regarde un cours
// sans etre vu ; le cours passe a une enseignante. Le serveur le fait sortir, et
// la page dit pourquoi, en une phrase vraie, sans accusation.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_observation/guardian_session_visit.dart';
import 'package:rewayah_academy/core/tc_observation/libelles_observation.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/tc_observation_ui/routes_tc_g.dart';

import '../e/faux/faux_classe.dart';
import 'faux/faux_observation.dart';
import 'support/hote_tc_g.dart';

/// Le serveur accorde une place invisible, puis la refuse avec [refus].
class _Video extends FauxServiceVideoClasse {
  _Video(String role) : super(acces0: accesDe(role));

  EchecSalle? refus;

  @override
  Future<AccesSalle> acces(String seanceId, {String? eleveId}) {
    if (refus case final EchecSalle e) {
      demandes.add(seanceId);
      return Future<AccesSalle>.error(e);
    }
    return super.acces(seanceId, eleveId: eleveId);
  }
}

EchecSalle _horsRegle() => EchecSalle(
  MotifRefusSalle.acces,
  detail: DetailRefusSalle.depuis(const <String, Object?>{
    'motif': 'visite_terminee',
  }),
);

Future<(_Video, FauxMoteurClasse, FauxPortVisite)> _monter(
  WidgetTester tester, {
  AppRole role = AppRole.admin,
  EchecSalle? refusDEntree,
}) async {
  final _Video video = _Video(
    role == AppRole.admin ? 'admin_masked' : 'guardian_observer',
  )..refus = refusDEntree;
  final FauxMoteurClasse moteur = FauxMoteurClasse();
  final FauxPortVisite visites = FauxPortVisite();
  await tester.pumpWidget(
    hoteRoutantTcG(
      depart: RoutesTcG.versObservation('s1'),
      routes: routesTcG(),
      surcharges: surchargesTcG(
        role: role,
        video: video,
        moteur: moteur,
        visites: visites,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.text(
      role == AppRole.admin
          ? t.tc.observation.entree.entrer
          : t.tc.observation.explication.observer,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  return (video, moteur, visites);
}

Future<void> _laisser(WidgetTester tester) async {
  await tester.pump();
  // Le moteur de visite arrete ses ecoutes (hors du temps simule) avant de
  // refermer l'intervalle.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  for (int i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  final Finder titre = find.text(t.coursDirect.salle.visiteTitre);
  final Finder detail = find.text(t.coursDirect.salle.visiteDetail);

  testWidgets('sorti pendant la visite : il lit pourquoi, et sa visite se '
      'clot', (WidgetTester tester) async {
    final (_Video video, FauxMoteurClasse moteur, FauxPortVisite visites) =
        await _monter(tester);
    expect(titre, findsNothing);
    video.refus = _horsRegle();
    moteur.poser(EtatSalle.retire);
    await _laisser(tester);
    expect(titre, findsOneWidget);
    expect(detail, findsOneWidget);
    expect(visites.sorties, <String>['s1']);
  });

  testWidgets('le cours change de main pendant qu il entre : la meme phrase', (
    WidgetTester tester,
  ) async {
    final (_, _, FauxPortVisite visites) = await _monter(
      tester,
      refusDEntree: _horsRegle(),
    );
    await _laisser(tester);
    expect(titre, findsOneWidget);
    expect(visites.sorties, <String>['s1']);
  });

  testWidgets('sorti pour une autre raison : la fin ordinaire, jamais cette '
      'phrase', (WidgetTester tester) async {
    final (_Video video, FauxMoteurClasse moteur, _) = await _monter(tester);
    video.refus = const EchecSalle(MotifRefusSalle.reseau);
    moteur.poser(EtatSalle.retire);
    await _laisser(tester);
    expect(titre, findsNothing);
    expect(
      find.text(libelleFinVisite(FinDeVisite.deconnexion)),
      findsOneWidget,
    );
  });

  testWidgets('le parent qui regarde n est pas concerne', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (_Video video, FauxMoteurClasse moteur, FauxPortVisite visites) =
        await _monter(tester, role: AppRole.guardian);
    expect(moteur.entrees, isNotEmpty);
    final int demandes = video.demandes.length;
    moteur.poser(EtatSalle.retire);
    await _laisser(tester);
    expect(video.demandes, hasLength(demandes));
    expect(titre, findsNothing);
    expect(visites.sorties, isEmpty);
  });

  test('la phrase existe dans les trois langues, sans accuser personne', () {
    for (final String langue in <String>['fr', 'en', 'ar']) {
      final Map<String, dynamic> textes = jsonDecode(
        File('assets/i18n/$langue.i18n.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final String lu =
          ((textes['coursDirect'] as Map<String, dynamic>)['salle']
                  as Map<String, dynamic>)['visiteDetail']
              as String;
      expect(lu, isNotEmpty);
      expect(
        lu,
        isNot(matches(RegExp('interdit|refus|not allowed|denied|ممنوع'))),
      );
    }
  });
}
