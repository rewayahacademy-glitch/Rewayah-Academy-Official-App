// L'absence annoncee d'un eleve (directeur, 01/01/2027) : la direction la note,
// la change, l'annule ; le planning et l'enseignant la lisent ; une seance
// notee a tort « enseignant absent » se corrige.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show Consumer, WidgetRef;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_planning_direction.dart';
import 'package:rewayah_academy/core/admin/port_remplacements_direction.dart';
import 'package:rewayah_academy/core/admin/remplacements_direction_supabase.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/gestion_eleves/absences_eleve.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';
import 'package:rewayah_academy/features/absences_eleve/correction_seance.dart';
import 'package:rewayah_academy/features/absences_eleve/feuille_absence_eleve.dart';
import 'package:rewayah_academy/features/absences_eleve/section_absences_eleve.dart';
import 'package:rewayah_academy/features/admin_planning/planning_page.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

import '../../support/banc_absences_eleve.dart';
import '../../support/faux_absences_eleve.dart';

Widget _dossier() => const Scaffold(
  body: SingleChildScrollView(child: SectionAbsencesEleve(eleveId: 'id-Amine')),
);

AbsencesLues _un([List<AbsenceEleve> a = const <AbsenceEleve>[]]) =>
    AbsencesLues(eleves: <EleveEtAbsences>[eleveEssai('Amine', absences: a)]);

/// Un texte, sans ses marques de sens d'ecriture.
Finder _dit(String phrase) => find.byWidgetPredicate(
  (Widget w) =>
      w is Text &&
      (w.data ?? '').replaceAll(RegExp('[\u2066-\u2069]'), '').contains(phrase),
);

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await laisserAbsences(tester);
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('dossier : rien de note, puis « Noter une absence » envoie les '
      'jours et le motif, une seule fois', (WidgetTester tester) async {
    final FauxAbsencesEleve port = FauxAbsencesEleve(_un());
    await monterAbsences(tester, _dossier(), port: port);
    expect(find.text('Aucune absence annoncée.'), findsOneWidget);
    await _toucher(tester, find.byKey(SectionAbsencesEleve.cleNoter));
    await tester.enterText(
      find.byKey(FeuilleAbsenceEleve.cleMotif),
      'En voyage',
    );
    await _toucher(tester, find.byKey(FeuilleAbsenceEleve.cleEnregistrer));
    expect(port.gestes, <String>['noter id-Amine 8/1 8/1 "En voyage"']);
    expect(find.byType(FeuilleAbsenceEleve), findsNothing);
  });

  testWidgets('dossier : une absence se lit, se modifie et s annule ; un refus '
      'se dit sur place et garde la meme cle', (WidgetTester tester) async {
    final FauxAbsencesEleve port = FauxAbsencesEleve(
      _un(<AbsenceEleve>[absenceEssai(motif: 'En voyage')]),
      refus: 'periode_trop_longue',
    );
    await monterAbsences(tester, _dossier(), port: port);
    expect(find.text('Du 8 janvier 2027 au 10 janvier 2027'), findsOneWidget);
    expect(find.textContaining('1 séance concernée'), findsOneWidget);
    await _toucher(tester, find.byKey(SectionAbsencesEleve.cleModifier('a1')));
    await _toucher(tester, find.byKey(FeuilleAbsenceEleve.cleEnregistrer));
    expect(find.text('Une absence dure au plus 30 jours.'), findsOneWidget);
    port.refus = null;
    await _toucher(tester, find.byKey(FeuilleAbsenceEleve.cleEnregistrer));
    expect(port.cles.toSet(), hasLength(1));
    expect(port.gestes.last, 'modifier a1 8/1 10/1 "En voyage"');
    await _toucher(tester, find.byKey(SectionAbsencesEleve.cleModifier('a1')));
    await _toucher(tester, find.byKey(FeuilleAbsenceEleve.cleAnnuler));
    expect(port.gestes.last, 'annuler a1');
  });

  testWidgets(
    'annulee apres un cours deja passe « Pas de cours » : la direction '
    'lit qu il le reste',
    (WidgetTester tester) async {
      final FauxAbsencesEleve port = FauxAbsencesEleve(
        _un(<AbsenceEleve>[absenceEssai()]),
      )..resteSansCours = DateTime(2027, 1, 8, 18);
      String? avis;
      await monterAbsences(
        tester,
        Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            avis = ref.watch(avisEphemereProvider) ?? avis;
            return _dossier();
          },
        ),
        port: port,
      );
      await _toucher(
        tester,
        find.byKey(SectionAbsencesEleve.cleModifier('a1')),
      );
      await _toucher(tester, find.byKey(FeuilleAbsenceEleve.cleAnnuler));
      expect(avis, contains('Le cours du 8 janvier 2027 reste noté'));
    },
  );

  testWidgets('sans le droit de gerer les seances : on lit, on ne note pas', (
    WidgetTester tester,
  ) async {
    await monterAbsences(
      tester,
      _dossier(),
      port: FauxAbsencesEleve(_un(<AbsenceEleve>[absenceEssai()])),
      gere: false,
    );
    expect(find.text('Du 8 janvier 2027 au 10 janvier 2027'), findsOneWidget);
    expect(find.byKey(SectionAbsencesEleve.cleNoter), findsNothing);
    expect(find.text('Modifier'), findsNothing);
  });

  group('planning', () {
    final DateTime lundi = lundiDe(DateTime.now().add(const Duration(days: 7)));
    SeancePlanning s(String id, String classe, StatutSeance statut) =>
        SeancePlanning(
          id: id,
          classe: classe,
          debut: DateTime(lundi.year, lundi.month, lundi.day + 1, 18),
          dureeMinutes: 45,
          statut: statut,
          enseignant: 'Titulaire A',
        );
    List<Override> plus() => <Override>[
      portPlanningDirectionProvider.overrideWithValue(
        PlanningEssai(<SeancePlanning>[
          s('s1', 'Alif', StatutSeance.planifiee),
          s('s2', 'Ba', StatutSeance.annulee),
          s('s3', 'Ta', StatutSeance.enseignantAbsent),
          s('s4', 'Jim', StatutSeance.planifiee),
        ]),
      ),
      portRemplacementsDirectionProvider.overrideWithValue(
        RemplacementsEssai(const <RemplacementSeanceDirection>[
          RemplacementSeanceDirection(
            seanceId: 's1',
            etat: EtatRemplacementSeance.absencesAnnoncees,
            absents: 1,
          ),
          RemplacementSeanceDirection(
            seanceId: 's2',
            etat: EtatRemplacementSeance.sansEleveAbsence,
          ),
          RemplacementSeanceDirection(
            seanceId: 's4',
            etat: EtatRemplacementSeance.elevesAbsents,
            absents: 2,
          ),
        ]),
      ),
    ];

    testWidgets('la verite sur chaque seance, et aucun remplacant propose '
        'quand il n y a pas de cours', (WidgetTester tester) async {
      await monterAbsences(
        tester,
        PlanningPage(semaineInitiale: lundi),
        port: FauxAbsencesEleve(_un()),
        taille: const Size(1440, 3000),
        plus: plus(),
      );
      expect(
        find.textContaining('Pas de cours\u00a0: élève absent, prévenu.'),
        findsNWidgets(2),
      );
      expect(
        find.textContaining(
          "Paie non calculée\u00a0: le cours n'a pas eu lieu.",
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          '2 élèves absents, prévenus\u00a0: le cours a lieu',
        ),
        findsOneWidget,
      );
      await _toucher(
        tester,
        find.bySemanticsLabel(t.commun.listes.actionsDe(objet: 'Alif')).first,
      );
      expect(
        find.text(
          t.admin.planning.remplacement.action(deClasse: deDevant('Alif')),
        ),
        findsNothing,
      );
      expect(
        find.text(t.absenceEleve.action(deClasse: deDevant('Alif'))),
        findsOneWidget,
      );
    });

    testWidgets('deux eleves : on choisit lequel a prevenu', (
      WidgetTester tester,
    ) async {
      final FauxAbsencesEleve port = FauxAbsencesEleve(
        AbsencesLues(
          eleves: <EleveEtAbsences>[eleveEssai('Amine'), eleveEssai('Bilal')],
        ),
      );
      await monterAbsences(
        tester,
        PlanningPage(semaineInitiale: lundi),
        port: port,
        taille: const Size(1440, 3000),
        plus: plus(),
      );
      await _toucher(
        tester,
        find.bySemanticsLabel(t.commun.listes.actionsDe(objet: 'Jim')).first,
      );
      await _toucher(
        tester,
        find.text(t.absenceEleve.action(deClasse: deDevant('Jim'))),
      );
      expect(find.byKey(FeuilleAbsenceEleve.cleEnregistrer), findsNothing);
      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('absence-eleve-choix-id-Bilal')),
      );
      await _toucher(tester, find.byKey(FeuilleAbsenceEleve.cleEnregistrer));
      expect(port.gestes, <String>['noter id-Bilal 8/1 8/1 ""']);
    });

    testWidgets('« enseignant absent » a tort se corrige, avec son motif', (
      WidgetTester tester,
    ) async {
      final FauxAbsencesEleve port = FauxAbsencesEleve(
        AbsencesLues(
          eleves: <EleveEtAbsences>[eleveEssai('Amine')],
          reportAnnonce: true,
        ),
      );
      await monterAbsences(
        tester,
        PlanningPage(semaineInitiale: lundi),
        port: port,
        taille: const Size(1440, 3000),
        plus: plus(),
      );
      await _toucher(
        tester,
        find.bySemanticsLabel(t.commun.listes.actionsDe(objet: 'Ta')).first,
      );
      await _toucher(
        tester,
        find.text(t.absenceEleve.corriger.action(deClasse: deDevant('Ta'))),
      );
      // Un seul eleve : la feuille le nomme, et dit ce que la famille a recu.
      expect(_dit('Amine avait prévenu'), findsOneWidget);
      expect(find.text(t.absenceEleve.corriger.reportAnnonce), findsOneWidget);
      await _toucher(tester, find.text('Corriger la séance'));
      expect(port.gestes, <String>['corriger s3 "La famille avait prévenu."']);
    });

    testWidgets('plusieurs eleves dont un sans absence notee : rien ne se '
        'corrige, la feuille nomme qui manque', (WidgetTester tester) async {
      final FauxAbsencesEleve port = FauxAbsencesEleve(
        AbsencesLues(
          eleves: <EleveEtAbsences>[
            eleveEssai('Amine', absences: <AbsenceEleve>[absenceEssai()]),
            eleveEssai('Bilal'),
          ],
        ),
      );
      await monterAbsences(
        tester,
        PlanningPage(semaineInitiale: lundi),
        port: port,
        taille: const Size(1440, 3000),
        plus: plus(),
      );
      await _toucher(
        tester,
        find.bySemanticsLabel(t.commun.listes.actionsDe(objet: 'Ta')).first,
      );
      await _toucher(
        tester,
        find.text(t.absenceEleve.corriger.action(deClasse: deDevant('Ta'))),
      );
      expect(
        _dit(t.absenceEleve.corriger.manque(prenoms: 'Bilal')),
        findsOneWidget,
      );
      expect(find.text('Corriger la séance'), findsNothing);
      await _toucher(tester, find.byKey(FeuilleCorrectionSeance.cleNoter));
      expect(find.byType(FeuilleAbsenceEleve), findsOneWidget);
      expect(port.gestes, isEmpty);
    });
  });

  test('la reponse du serveur : les etats du planning et le motif annule', () {
    final BilanRemplacements b = bilanDepuisJson(const <String, dynamic>{
      'seances': <Object>[
        <String, dynamic>{
          'seance_id': 'a',
          'etat': 'sans_eleve',
          'motif': 'absence_annoncee',
        },
        <String, dynamic>{
          'seance_id': 'b',
          'etat': 'eleves_absents',
          'tous': true,
          'absents': 1,
        },
        <String, dynamic>{
          'seance_id': 'c',
          'etat': 'eleves_absents',
          'tous': false,
          'absents': 2,
        },
      ],
    });
    expect(b.seances['a']!.etat, EtatRemplacementSeance.sansEleveAbsence);
    expect(b.seances['b']!.etat, EtatRemplacementSeance.absencesAnnoncees);
    expect(b.seances['c']!.etat, EtatRemplacementSeance.elevesAbsents);
    expect(b.seances['c']!.absents, 2);
    final MotifAnnulation m = MotifAnnulation.depuis(code: 'absence_annoncee')!;
    expect(
      m.phrase(pour: LecteurMotif.enseignant),
      'Pas de cours\u00a0: élève absent, prévenu.',
    );
    expect(m.phrase(pour: LecteurMotif.enfant), contains('ton absence'));
  });

  test('l avis a l enseignante : les quatre phrases, jamais le motif', () {
    String titre(String geste, {bool sansCours = false, bool complet = true}) =>
        contenuNotificationPour('eleve_absent_annonce', <String, dynamic>{
          'geste': geste,
          'sans_cours': sansCours,
          'motif': 'malade',
          if (complet) ...<String, dynamic>{
            'eleve': 'Amine',
            'classe': 'Alif',
            'debut_local': '2027-01-08T18:00:00',
          },
        }).titre;
    final List<String> phrases = <String>[
      titre('absent'),
      titre('absent', sansCours: true),
      titre('present'),
      titre('corrigee'),
      for (final String g in <String>['absent', 'present', 'corrigee'])
        titre(g, complet: false),
    ];
    expect(phrases.toSet(), hasLength(7));
    for (final String p in phrases) {
      expect(p, isNot(contains('malade')));
      expect(p, isNot(contains('{')));
    }
    expect(titre('absent'), contains('Amine'));
    expect(titre('absent', sansCours: true), contains('Pas de cours'));
  });
}
