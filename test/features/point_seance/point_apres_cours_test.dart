// Apres le cours, le gros bouton de l'enseignant ouvre le point de fin de
// seance, dont depend le versement du mois ; le cahier reste pour les seances
// que la regle ne concerne pas.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/point_seance/phrase_point_envoye.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/cahier/cahier_page.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart';
import 'package:rewayah_academy/features/point_seance/point_seance_page.dart';

import '../../router/support_routeur.dart';
import '../../support/demo/enseignant_demo.dart';
import '../../support/harnais.dart';
import 'faux_point_seance.dart';
import 'gestes_cahier.dart';

final DateTime _debut = DateTime(2026, 12, 14, 17);
final DateTime _apres = DateTime(2026, 12, 14, 19);

/// La regle commence le 11 decembre ; la seance s1 est du 14.
EtatsPoints _etats(Map<String, EtatPoint> seances, {DateTime? debut}) =>
    EtatsPoints(debut: debut ?? DateTime(2026, 12, 11), seances: seances);

FauxServiceEnseignant _service({bool cahier = false}) => FauxServiceEnseignant()
  ..groupesRendus = DonneesEnseignantDemo.groupes()
  ..seancesRendues = <SeanceEnseignant>[
    seanceDeTest(
      debut: _debut,
      duree: const Duration(hours: 1),
      statut: StatutSeance.terminee,
      cahierDepose: cahier,
      nbParticipants: 3,
      groupeId: 'g1',
      groupeLibelle: 'An-Nour',
    ),
  ];

Future<GoRouter> _accueil(
  WidgetTester tester,
  FauxPointSeance port,
  FauxServiceEnseignant service,
) async {
  final GoRouter routeur = await monterRouteur(
    tester,
    Routes.enseignantJournee,
    source: FausseSourceSession(sessionActive(AppRole.teacher)),
    taille: const Size(390, 2400),
    enseignant: service,
    surcharges: <Override>[
      portPointSeanceProvider.overrideWithValue(port),
      maintenantJourneeProvider.overrideWithValue(() => _apres),
    ],
  );
  await stabiliser(tester);
  return routeur;
}

void main() {
  // Un seul mot pour les deux depuis le 25/12/2026 (« point de fin de seance »)
  // : c'est la page ouverte qui dit lequel.
  final Finder ecrire = find.text(t.pointSeance.ecrire);
  Future<void> ouvreLePoint(WidgetTester tester, {required bool point}) async {
    final Finder bouton = point
        ? ecrire
        : find.text(t.enseignant.journee.remplirCahier);
    expect(bouton, findsOneWidget);
    await tester.tap(bouton);
    await stabiliser(tester);
    expect(find.byType(PointSeancePage), point ? findsOneWidget : findsNothing);
    expect(find.byType(CahierPage), point ? findsNothing : findsOneWidget);
  }

  testWidgets('point attendu : le bouton le dit et ouvre le point, puis '
      'l accueil ne le reclame plus', (WidgetTester tester) async {
    final FauxPointSeance port = FauxPointSeance(
      point: pointAFaireBrut(),
      etatsRendus: _etats(<String, EtatPoint>{'s1': EtatPoint.aEcrire}),
    );
    final FauxServiceEnseignant service = _service();
    final GoRouter routeur = await _accueil(tester, port, service);
    await ouvreLePoint(tester, point: true);

    // Le point part : le serveur le compte comme cahier. L'enseignant ne
    // touche pas « Retour » : la page se ferme seule.
    port.etatsRendus = _etats(<String, EtatPoint>{'s1': EtatPoint.envoye});
    service.seancesRendues = _service(cahier: true).seancesRendues;
    await repondre(tester, 'e1', ReponsePoint.acquis);
    await envoyerLeCahier(tester);
    await stabiliser(tester);
    expect(find.byType(PointSeancePage), findsNothing);
    expect(
      routeur.routeInformationProvider.value.uri.path,
      Routes.enseignantJournee,
    );
    expect(ecrire, findsNothing);
    expect(
      find.byKey(const ValueKey<String>('journee-voir-point')),
      findsOneWidget,
    );
    // La seance porte l'envoi et son heure, sur la carte et dans « Ma journee »
    // ; le lien de la journee rouvre le point.
    final String phrase = phrasePointEnvoye(
      DateTime.utc(2026, 11, 12, 18, 5),
      maintenant: _apres,
    );
    expect(
      tester
          .widget<Text>(
            find.byKey(const ValueKey<String>('journee-point-envoye')),
          )
          .data,
      phrase,
    );
    final Finder lien = find.byKey(
      const ValueKey<String>('ma-journee-point-s1'),
    );
    expect(lien, findsOneWidget);
    await tester.ensureVisible(lien);
    await tester.tap(lien);
    await stabiliser(tester);
    expect(find.byType(PointSeancePage), findsOneWidget);
  });

  for (final bool recu in <bool>[true, false]) {
    testWidgets(
      recu
          ? 'envoi confirme, relecture ratee : la seance quitte « A terminer »'
          : 'envoi non confirme : elle y reste',
      (WidgetTester tester) async {
        final FauxPointSeance port = FauxPointSeance(
          point: pointAFaireBrut(),
          aFaireRendus: <PointAFaire>[
            PointAFaire(
              seanceId: 's1',
              classe: 'An-Nour',
              debut: _debut,
              groupeId: 'g1',
            ),
          ],
          etatsRendus: _etats(<String, EtatPoint>{'s1': EtatPoint.aEcrire}),
        );
        await _accueil(tester, port, _service());
        final Finder ligne = find.byKey(
          const ValueKey<String>('a-terminer-point-s1'),
        );
        expect(ligne, findsOneWidget);
        await tester.tap(ligne);
        await stabiliser(tester);
        await repondre(tester, 'e1', ReponsePoint.acquis);
        port.erreurListe = true;
        if (!recu) port.refus = RefusPoint.reseau;
        await envoyerLeCahier(tester);
        await stabiliser(tester);
        expect(find.byType(JourneePage), findsOneWidget);
        expect(ligne, recu ? findsNothing : findsOneWidget);
        expect(ecrire, recu ? findsNothing : findsWidgets);
      },
    );
  }

  testWidgets('etats illisibles : le bouton mene au point, jamais au cahier', (
    WidgetTester tester,
  ) async {
    await _accueil(tester, FauxPointSeance(erreurListe: true), _service());
    await ouvreLePoint(tester, point: true);
  });

  testWidgets('seance d avant la regle : le cahier', (
    WidgetTester tester,
  ) async {
    await _accueil(
      tester,
      FauxPointSeance(
        etatsRendus: _etats(
          const <String, EtatPoint>{},
          debut: DateTime(2026, 12, 15),
        ),
      ),
      _service(),
    );
    await ouvreLePoint(tester, point: false);
  });

  testWidgets('personne present : pas de point, le cahier reste du', (
    WidgetTester tester,
  ) async {
    await _accueil(
      tester,
      FauxPointSeance(
        etatsRendus: _etats(<String, EtatPoint>{'s1': EtatPoint.sansPresent}),
      ),
      _service(),
    );
    await ouvreLePoint(tester, point: false);
  });

  testWidgets('la Classe porte « Point envoyé » et son heure, et ouvre le '
      'point', (WidgetTester tester) async {
    final String groupe = DonneesEnseignantDemo.groupes().first.id;
    final FauxPointSeance port = FauxPointSeance(
      point: pointAFaireBrut(envoye: true),
      etatsRendus: _etats(<String, EtatPoint>{'s1': EtatPoint.envoye}),
    );
    final GoRouter routeur = await _accueil(
      tester,
      port,
      FauxServiceEnseignant()
        ..groupesRendus = DonneesEnseignantDemo.groupes()
        ..seancesRendues = <SeanceEnseignant>[
          seanceDeTest(
            debut: _debut,
            duree: const Duration(hours: 1),
            statut: StatutSeance.terminee,
            cahierDepose: true,
            nbParticipants: 3,
            groupeId: groupe,
            groupeLibelle: 'An-Nour',
          ),
        ],
    );
    routeur.go(Routes.groupePour(groupe));
    await stabiliser(tester);
    final Finder phrase = find.text(
      phrasePointEnvoye(
        DateTime.utc(2026, 11, 12, 18, 5),
        maintenant: DateTime.now(),
      ),
    );
    expect(phrase, findsOneWidget);
    await tester.ensureVisible(phrase);
    await tester.tap(phrase);
    await stabiliser(tester);
    expect(find.byType(PointSeancePage), findsOneWidget);
  });
}
