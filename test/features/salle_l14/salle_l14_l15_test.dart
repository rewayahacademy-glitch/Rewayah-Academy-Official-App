// La barre dynamique (departs « −1 », reseau qui remonte lentement), le bouton
// Micro ouvert (barres de la voix, anneau), la languette de la vignette, la
// scene couchee apres la fin. Un test par point ; un test vert n'est pas une
// preuve (rien n'est rejoue sur un vrai LiveKit).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/languette_bord.dart';
import 'package:rewayah_academy/features/salle_seance/dock_seance.dart';
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/pilote_dynamique.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';

import '../../capture/outil_capture.dart';
import '../../support/fin_1d.dart';
import '../../support/harnais.dart';
import '../../support/scene_salle.dart';

ParticipantSalle _p(
  String id, {
  String role = 'student',
  bool local = false,
  String nom = '',
}) => ParticipantSalle(
  identite: id,
  nom: nom,
  role: role,
  estLocal: local,
  micro: false,
  camera: false,
  parle: false,
  qualite: QualiteLien.bonne,
);

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  group('L14 : departs dans la barre', () {
    final ParticipantSalle moi = _p('t1', role: 'teacher', local: true);

    test('un depart est dit apres 8 s d absence, une fois, avec le prenom', () {
      final SuiviArrivees suivi = SuiviArrivees()
        ..observer(<ParticipantSalle>[moi, _p('e1', nom: 'Yasmine'), _p('e2')]);
      const Duration t0 = Duration(seconds: 10);
      expect(
        suivi.observer(<ParticipantSalle>[moi, _p('e2')], ecoule: t0),
        isEmpty,
      );
      expect(suivi.presents, 1);
      expect(suivi.departs(t0 + const Duration(seconds: 7)), isEmpty);
      final List<ParticipantSalle> partis = suivi.departs(
        t0 + SuiviArrivees.attenteDepart,
      );
      expect(partis.map((ParticipantSalle p) => p.nom), <String>['Yasmine']);
      expect(
        suivi.departs(t0 + const Duration(seconds: 30)),
        isEmpty,
        reason: 'annonce une seule fois',
      );
      // Revenue bien apres : c'est une arrivee.
      expect(
        suivi
            .observer(<ParticipantSalle>[
              moi,
              _p('e1', nom: 'Yasmine'),
              _p('e2'),
            ], ecoule: const Duration(seconds: 60))
            .map((ParticipantSalle p) => p.identite),
        <String>['e1'],
      );
    });

    test('revenue avant 8 s : ni depart ni arrivee (coupure de reseau)', () {
      final SuiviArrivees suivi = SuiviArrivees()
        ..observer(<ParticipantSalle>[moi, _p('e1')]);
      suivi.observer(<ParticipantSalle>[
        moi,
      ], ecoule: const Duration(seconds: 10));
      expect(
        suivi.observer(<ParticipantSalle>[
          moi,
          _p('e1'),
        ], ecoule: const Duration(seconds: 14)),
        isEmpty,
        reason: 'pas une arrivee',
      );
      expect(suivi.departs(const Duration(seconds: 30)), isEmpty);
    });

    test('« −1 » avec le prenom, puis « −2 » sans ; combien restent', () {
      final PiloteDynamique p = PiloteDynamique();
      annoncerDeparts(p, <String>['Yasmine'], presents: 3);
      expect(p.alerte?.compte, -1);
      expect(
        p.alerte?.titre,
        // Partie ou coupee, la visio ne le dit pas : jamais « a quitte ».
        t.salle.dynamique.horsLignePrenom(prenom: 'Yasmine'),
      );
      expect(p.alerte?.detail, t.salle.dynamique.presents(n: 3));
      annoncerDeparts(p, <String>['Aicha'], presents: 2);
      expect(p.alerte?.compte, -2);
      expect(p.alerte?.titre, t.salle.dynamique.horsLigne(n: 2));
      p.dispose();
    });

    testWidgets('dans la salle de l enseignant : « −1 » apres 8 s, sans son', (
      WidgetTester tester,
    ) async {
      final FauxMoteurSalle moteur = await monterScene(
        tester,
        role: 'teacher',
        taille: const Size(1280, 800),
        moderer: true,
      );
      await tester.pump(AppMouvement.calmeEntree);
      moteur.publier(
        classeScene('teacher')
            .where((ParticipantSalle x) => x.identite != 'e2')
            .toList(),
      );
      await tester.pump(const Duration(seconds: 5));
      expect(find.byKey(DynamiqueChrono.cleCompte), findsNothing);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(find.byKey(DynamiqueChrono.cleCompte), findsOneWidget);
      expect(find.text('\u2212'), findsOneWidget, reason: 'signe moins');
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    });
  });

  for (final Size taille in const <Size>[
    Size(844, 390),
    Size(1024, 768),
    Size(1280, 720),
    Size(1280, 800),
    Size(1366, 768),
    Size(1440, 900),
  ]) {
    testWidgets('L14 : une arrivee puis un depart ne debordent pas et ne '
        'changent pas la taille de la barre '
        '(${taille.width.toInt()}x${taille.height.toInt()})', (
      WidgetTester tester,
    ) async {
      final SalleFin salle = await monterFin(
        tester,
        personne: enseignantFin,
        maintenant: finDemo.subtract(const Duration(minutes: 30)),
        taille: taille,
        seul: false,
      );
      final Finder barre = find.byType(DynamiqueChrono);
      final Size avant = tester.getSize(barre.first);
      await tester.pump(AppMouvement.calmeEntree);
      salle.moteur.publier(<ParticipantSalle>[
        _p('t1', role: 'teacher', local: true),
        _p('e1'),
        _p('e9', nom: 'Zaynab'),
      ]);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(DynamiqueChrono.cleCompte), findsOneWidget);
      if (taille.width >= 1024) {
        expect(
          tester.getSize(barre.first),
          avant,
          reason: 'sur ordinateur, l alerte s ecrit a la place du temps',
        );
      }
      await tester.pump(const Duration(seconds: 6));
      salle.moteur.publier(<ParticipantSalle>[
        _p('t1', role: 'teacher', local: true),
        _p('e1'),
      ]);
      await tester.pump(const Duration(seconds: 9));
      await tester.pump();
      expect(find.byKey(DynamiqueChrono.cleCompte), findsOneWidget);
      expect(find.text('\u2212'), findsOneWidget, reason: 'signe moins');
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('L14 : au telephone, une alerte deplie la barre sur toute la '
      'largeur (meme marge des deux cotes)', (WidgetTester tester) async {
    final SalleFin salle = await monterFin(
      tester,
      personne: enseignantFin,
      maintenant: finDemo.subtract(const Duration(minutes: 30)),
      seul: false,
    );
    await tester.pump(AppMouvement.calmeEntree);
    salle.moteur.publier(<ParticipantSalle>[
      _p('t1', role: 'teacher', local: true),
      _p('e1'),
      _p('e9', nom: 'Zaynab'),
    ]);
    // SALLE-UN-SEUL-CORPS (11/12/2026) : une arrivee reste 2 s.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    final Rect r = tester.getRect(find.byKey(DynamiqueChrono.cleSurLaLargeur));
    expect(r.left, closeTo(390 - r.right, 1), reason: 'marges egales');
    expect(r.width, greaterThan(300));
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 1));
  });

  group('L15 : le bouton Micro ouvert se voit d un coup', () {
    testWidgets('micro ouvert : pastille des barres ; coupe : rien', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'student', microMoi: true);
      expect(find.byKey(TemoinBoutonMicro.clePastille), findsOneWidget);
      final Size bouton = tester.getSize(
        find.byKey(const ValueKey<String>('bouton-micro')),
      );
      final Size avecTemoin = tester.getSize(
        find.ancestor(
          of: find.byKey(const ValueKey<String>('bouton-micro')),
          matching: find.byType(TemoinBoutonMicro),
        ),
      );
      expect(avecTemoin, bouton, reason: 'rien ne change de taille');
    });

    testWidgets('micro coupe : pas de pastille', (WidgetTester tester) async {
      await monterScene(tester, role: 'student');
      expect(find.byKey(TemoinBoutonMicro.clePastille), findsNothing);
    });
  });

  group('Defauts du parcours 1', () {
    testWidgets('5 : la barre du chrono se deplie au toucher', (
      WidgetTester tester,
    ) async {
      await monterFin(
        tester,
        personne: enseignantFin,
        maintenant: finDemo.subtract(const Duration(minutes: 12)),
        seul: false,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(DynamiqueChrono.cleDepliee), findsNothing);
      await tester.tap(find.byKey(DynamiqueChrono.cleDeplier).first);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(DynamiqueChrono.cleDepliee), findsOneWidget);
    });

    testWidgets('18 : languette de 32 a l oeil, cible de 48', (
      WidgetTester tester,
    ) async {
      expect(LanguetteBord.largeurVisible, 32);
      expect(LanguetteBord.cible, 48);
    });

    testWidgets('hors liste : 844x390, enfant, apres la fin, la pastille '
        '« Quitter » ne recouvre plus la tuile', (WidgetTester tester) async {
      await monterFin(
        tester,
        personne: enfantFin,
        maintenant: finDemo.add(const Duration(minutes: 5, seconds: 10)),
        taille: const Size(844, 390),
        seul: false,
      );
      await tester.pump(const Duration(seconds: 1));
      final Finder quitter = find.byType(BoutonAppel);
      expect(quitter, findsWidgets);
      final Rect bouton = tester.getRect(quitter.last);
      final Rect zone = tester.getRect(
        find.byKey(TelephonePleinEcran.cleSceneSansPage),
      );
      expect(
        zone.bottom,
        lessThanOrEqualTo(bouton.top),
        reason: 'les visages s arretent au-dessus de la barre',
      );
    });
  });
}
