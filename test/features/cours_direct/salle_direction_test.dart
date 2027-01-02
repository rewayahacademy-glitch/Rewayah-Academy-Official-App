// La direction dans la salle d'un cours, sur moteur et ports fictifs.
//
// Ce que le test prouve :
// - elle entre d'un geste, sans essai du micro, meme sans micro ;
// - la barre dit qui tient le cours et offre « Remplacer l'enseignant » ; « Je
//   donne ce cours » quand personne ne le tient, et la salle se rouvre a la
//   place de l'enseignant ;
// - elle rend le cours : sa visite se redemande, puis la salle se rouvre ;
// - elle coupe un micro et fait sortir, sans faire reciter ni appeler ;
// - elle sort sans question, sauf si les eleves restent seuls ;
// - l'enseignant remplace lit qui tient le cours, et que sa classe reste la
//   sienne ;
// - 320 px et texte a 200 %.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/cours_direct/cours_direct.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/video/gestes_salle.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/menu_actions.dart';
import 'package:rewayah_academy/features/cours_direct/textes_cours.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/harnais.dart';
import 'faux_cours.dart';
import 'monde_salle.dart';

void _essai(String nom, Future<void> Function(WidgetTester tester) corps) =>
    testWidgets(nom, (WidgetTester tester) async {
      await corps(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      for (int i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      }
    });

/// « Sortir », ou « Quitter et ecrire le point » une fois le cours fini.
Finder _confirmer() => find.byWidgetPredicate(
  (Widget w) =>
      w is Text &&
      (w.data == t.salle.seance.sortir ||
          w.data == t.salle.seance.quitterCahier),
);

void main() {
  // Les vraies polices : celle des tests est bien plus large.
  setUpAll(chargerPolicesDuDepot);
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  final d = t.coursDirect;

  _essai('un seul geste, sans micro : elle est dans la salle', (
    WidgetTester tester,
  ) async {
    final MondeSalle m = await monterSalleDirection(tester);
    expect(find.text(t.avantSalle.titre), findsNothing);
    expect(find.text(t.salle.refusMateriel), findsNothing);
    expect(m.moteur.entrees, hasLength(1));
    expect(cle('barre-direction'), findsOneWidget);
    expect(find.text(veriteDuCours(coursFictif())), findsOneWidget);
    expect(cle('barre-direction-remplacer'), findsOneWidget);
    expect(cle('barre-direction-donner'), findsNothing);
    expect(m.port.gestes, isEmpty);
  });

  _essai('personne ne tient le cours : « Je donne ce cours »', (
    WidgetTester tester,
  ) async {
    final MondeSalle m = await monterSalleDirection(
      tester,
      cours: coursSansEnseignant(),
    );
    await appuyer(tester, cle('barre-direction-donner'));
    expect(m.port.gestes.single['geste'], 'donner');
    // La salle se rouvre, a la place de l'enseignant ; aucune visite de plus.
    expect(m.moteur.entrees, hasLength(2));
    expect(m.visite.roles, isEmpty);
  });

  _essai('un refus se dit dans la barre, la salle ne bouge pas', (
    WidgetTester tester,
  ) async {
    final MondeSalle m = await monterSalleDirection(
      tester,
      cours: coursSansEnseignant(),
    );
    m.port.refus = RefusCours.tenu;
    await appuyer(tester, cle('barre-direction-donner'));
    expect(find.text(d.refus.tenu), findsOneWidget);
    expect(m.moteur.entrees, hasLength(1));
  });

  _essai('elle rend le cours : elle redevient visiteuse', (
    WidgetTester tester,
  ) async {
    final MondeSalle m = await monterSalleDirection(
      tester,
      jeton: 'teacher',
      cours: coursFictif(
        tenuPar: const (id: 'moi', nom: 'Direction'),
        role: RoleDuCours.direction,
        parMoi: true,
      ),
    );
    await appuyer(tester, cle('barre-direction-rendre'));
    await appuyer(tester, find.text(d.rendre(nom: 'Idris A.')).last);
    expect(m.port.gestes.single['enseignant'], 'e-a');
    expect(m.visite.roles, hasLength(1));
    expect(m.moteur.entrees, hasLength(2));
  });

  _essai('elle coupe un micro, sans faire reciter ni appeler', (
    WidgetTester tester,
  ) async {
    final MondeSalle m = await monterSalleDirection(tester);
    await appuyer(
      tester,
      find
          .byWidgetPredicate(
            (Widget w) =>
                w is MenuActions &&
                w.libelle == t.salle.gestes.menu(prenom: 'Salim B.'),
          )
          .first,
    );
    expect(
      find.text(t.salle.gestes.faireReciter(prenom: 'Salim B.')),
      findsNothing,
    );
    expect(find.text(t.salle.gestes.appeler(prenom: 'Salim B.')), findsNothing);
    await appuyer(
      tester,
      find.text(t.salle.gestes.couperMicro(dePrenom: deDevant('Salim B.'))),
    );
    expect(m.gestes.faits.single, ('l-1', GesteSalle.couperMicro));
  });

  _essai('elle sort sans question quand le cours est tenu', (
    WidgetTester tester,
  ) async {
    await monterSalleDirection(tester);
    await appuyer(tester, find.text(t.salle.quitter).first);
    expect(find.text(d.seulsQuestion), findsNothing);
    expect(find.text('origine'), findsOneWidget);
  });

  _essai('les eleves resteraient seuls : la question se pose', (
    WidgetTester tester,
  ) async {
    await monterSalleDirection(tester, cours: coursSansEnseignant());
    await appuyer(tester, find.text(t.salle.quitter).first);
    expect(find.text(d.seulsConsequence), findsOneWidget);
    expect(find.text('origine'), findsNothing);
  });

  _essai('l enseignant remplace lit qui tient le cours', (
    WidgetTester tester,
  ) async {
    final MondeSalle m = await monterSalleDirection(
      tester,
      role: AppRole.teacher,
      video: FauxServiceVideo(
        motifARefuser: MotifRefusSalle.acces,
        detailARefuser: DetailRefusSalle.depuis(const <String, Object?>{
          'motif': 'confiee_direction',
          'tenu_par': 'Bilal',
          'titulaire': true,
        }),
      ),
    );
    expect(m.moteur.entrees, isEmpty);
    expect(find.text(d.salle.confiee(nom: 'Bilal')), findsOneWidget);
    expect(find.text(d.salle.resteLaVotre), findsOneWidget);
    expect(cle('barre-direction'), findsNothing);
  });

  _essai('elle a donne le cours : sa sortie garde son accueil et ses mots', (
    WidgetTester tester,
  ) async {
    await monterSalleDirection(tester, jeton: 'teacher');
    await appuyer(tester, find.byTooltip(t.salle.quitter).last);
    await appuyer(tester, _confirmer());
    expect(cle('fin-seance-enseignant'), findsOneWidget);
    expect(find.textContaining('paie'), findsNothing);
    expect(find.text(t.salle.fin.enseignant.phraseAvantLaFin), findsNothing);
    expect(find.text(t.salle.fin.enseignant.revenirJournee), findsNothing);
    expect(
      find.text(d.salle.finAvant).evaluate().length +
          find.text(d.salle.finPoint).evaluate().length,
      1,
    );
    expect(find.text(t.salle.retourAccueil), findsOneWidget);
  });

  test('l avis de fin du cours donne ouvre son point, rien d autre', () {
    const String id = 'cd0d0000-0000-4000-8000-000000000001';
    const Map<String, String> p = <String, String>{'session_id': id};
    expect(
      destinationPointDirection('/admin', p, 'seance_terminee'),
      Routes.pointSeancePour(id),
    );
    expect(
      destinationPointDirection(Routes.enseignantJournee, p, 'seance_terminee'),
      Routes.enseignantJournee,
    );
    expect(destinationPointDirection('/admin', p, 'autre'), '/admin');
  });

  _essai('remplace pendant le cours : sorti, il lit la meme verite', (
    WidgetTester tester,
  ) async {
    final MondeSalle m = await monterSalleDirection(
      tester,
      role: AppRole.teacher,
      jeton: 'teacher',
    );
    m.video
      ..motifARefuser = MotifRefusSalle.acces
      ..detailARefuser = DetailRefusSalle.depuis(const <String, Object?>{
        'motif': 'confiee_direction',
        'tenu_par': 'Bilal',
        'titulaire': true,
      });
    m.moteur.poser(EtatSalle.retire);
    await laisser(tester);
    expect(find.text(t.salle.retire), findsNothing);
    expect(find.text(d.salle.confiee(nom: 'Bilal')), findsOneWidget);
    expect(find.text(d.salle.resteLaVotre), findsOneWidget);
  });

  _essai('un remplacant entre sans nom chez l eleve : ses seances se relisent, '
      'une fois', (WidgetTester tester) async {
    int lectures = 0;
    final MondeSalle m = await monterSalleDirection(
      tester,
      role: AppRole.student,
      jeton: 'student',
      enseignant: false,
      surcharges: <Override>[
        seancesProvider.overrideWith((Ref _) async {
          lectures += 1;
          return const <Seance>[];
        }),
      ],
    );
    ProviderScope.containerOf(tester.element(find.byType(SallePage)))
        .listen(seancesProvider, (_, _) {});
    await laisser(tester);
    final int avant = lectures;
    for (int i = 0; i < 2; i++) {
      m.moteur.publier(<ParticipantSalle>[
        personneDeLaSalle('moi', '', 'student', local: true),
        personneDeLaSalle('e-z', '', 'teacher'),
      ]);
      await laisser(tester);
    }
    expect(lectures, avant + 1);
  });

  for (final (Size taille, double echelle) in <(Size, double)>[
    (const Size(390, 844), 1),
    (const Size(320, 640), 1),
    (const Size(320, 640), 2),
  ]) {
    _essai('${taille.width.toInt()} px, texte x$echelle : rien ne deborde', (
      WidgetTester tester,
    ) async {
      await monterSalleDirection(
        tester,
        taille: taille,
        echelle: echelle,
        cours: coursSansEnseignant(),
      );
      expect(tester.takeException(), isNull);
      expect(cle('barre-direction-donner'), findsOneWidget);
    });
  }
}
