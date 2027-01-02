// Remplacements cote direction, sur ports fictifs.
//
// Ce que le test prouve :
// - l'adaptateur lit le bilan et les refus du serveur sans rien calculer ;
// - le planning dit l'etat de remplacement d'une seance et le bilan de la
// semaine par titulaire et par classe ;
// - le menu d'une seance prevue a venir, ou qui se tient, et une ligne du
// bilan ouvrent la feuille « Remplacer l'enseignant » ; une seance deja
// remplacee n'a pas de menu (la feuille : `../cours_direct/`) ;
// - sans port, ni menu ni bilan ;
// - H18-BIS : une seance annulee faute d'eleve qui peut entrer garde sa ligne,
// avec la phrase du serveur, sans menu.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_planning_direction.dart';
import 'package:rewayah_academy/core/admin/port_remplacements_direction.dart';
import 'package:rewayah_academy/core/admin/remplacements_direction_supabase.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/admin_planning/planning_libelles.dart';
import 'package:rewayah_academy/features/admin_planning/planning_page.dart';
import 'package:rewayah_academy/features/cours_direct/feuille_remplacer.dart';

import 'session_direction.dart';

final DateTime _lundi = lundiDe(DateTime.now().add(const Duration(days: 14)));
final DateTime _debut = DateTime(_lundi.year, _lundi.month, _lundi.day + 1, 18);

List<SeancePlanning> _seances() => <SeancePlanning>[
  SeancePlanning(
    id: 's-1',
    classe: 'Alif',
    debut: _debut,
    dureeMinutes: 45,
    statut: StatutSeance.planifiee,
    enseignant: 'Titulaire A',
  ),
  SeancePlanning(
    id: 's-2',
    classe: 'Ba',
    debut: _debut.add(const Duration(hours: 1)),
    dureeMinutes: 45,
    statut: StatutSeance.planifiee,
    enseignant: 'Titulaire A',
  ),
];

class _Planning implements PortPlanningDirection {
  @override
  Future<List<SeancePlanning>> semaine(DateTime lundi) async => _seances();
}

/// Une seance commencee il y a dix minutes, deja remplacee (le remplacant
/// retenu a pu la laisser).
SeancePlanning _seanceEnCours() => SeancePlanning(
  id: 's-4',
  classe: 'Jim',
  debut: DateTime.now().subtract(const Duration(minutes: 10)),
  dureeMinutes: 45,
  statut: StatutSeance.enCours,
  enseignant: 'Titulaire A',
);

class _PlanningEnCours implements PortPlanningDirection {
  @override
  Future<List<SeancePlanning>> semaine(DateTime lundi) async =>
      <SeancePlanning>[_seanceEnCours()];
}

class _RemplacementsEnCours extends _Remplacements {
  @override
  Future<BilanRemplacements> periode(DateTime debut, DateTime fin) async =>
      const BilanRemplacements(
        parTitulaire: <RemplacementsTitulaire>[],
        seances: <String, RemplacementSeanceDirection>{
          's-4': RemplacementSeanceDirection(
            seanceId: 's-4',
            etat: EtatRemplacementSeance.remplacee,
            remplacant: 'Parti P',
          ),
        },
      );
}

/// Une seance annulee a T + 30 parce qu'aucun eleve ne pouvait entrer.
class _PlanningSansEleve implements PortPlanningDirection {
  @override
  Future<List<SeancePlanning>> semaine(DateTime lundi) async =>
      <SeancePlanning>[
        SeancePlanning(
          id: 's-3',
          classe: 'Ta',
          debut: _debut,
          dureeMinutes: 45,
          statut: StatutSeance.annulee,
          enseignant: 'Titulaire A',
        ),
      ];
}

class _RemplacementsSansEleve extends _Remplacements {
  @override
  Future<BilanRemplacements> periode(DateTime debut, DateTime fin) async =>
      const BilanRemplacements(
        parTitulaire: <RemplacementsTitulaire>[],
        seances: <String, RemplacementSeanceDirection>{
          's-3': RemplacementSeanceDirection(
            seanceId: 's-3',
            etat: EtatRemplacementSeance.sansEleveAccesSuspendu,
          ),
        },
      );
}

class _Remplacements implements PortRemplacementsDirection {
  @override
  Future<BilanRemplacements> periode(DateTime debut, DateTime fin) async =>
      const BilanRemplacements(
        parTitulaire: <RemplacementsTitulaire>[
          RemplacementsTitulaire(
            titulaireId: 't-1',
            titulaire: 'Titulaire A',
            groupeId: 'g-1',
            classe: 'Alif',
            seances: 3,
            remplacees: 2,
            sansRemplacant: 1,
          ),
        ],
        seances: <String, RemplacementSeanceDirection>{
          's-1': RemplacementSeanceDirection(
            seanceId: 's-1',
            etat: EtatRemplacementSeance.absenceDeclaree,
          ),
          's-2': RemplacementSeanceDirection(
            seanceId: 's-2',
            etat: EtatRemplacementSeance.remplacee,
            remplacant: 'Autre E',
            horsGenre: true,
          ),
        },
      );

  @override
  Future<List<RemplacantPossible>> possiblesReaffectation(
    String groupeId,
  ) async {
    return const <RemplacantPossible>[
      RemplacantPossible(
        id: 'e-repreneur',
        nom: 'Repreneur C',
        identifiant: 'ENS-RC-1',
        genreCompatible: true,
      ),
    ];
  }
}

Future<void> _monter(
  WidgetTester tester, {
  PortRemplacementsDirection? port,
  PortPlanningDirection? planning,
  Size taille = const Size(1440, 3000),
  double echelle = 1,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        portPlanningDirectionProvider.overrideWithValue(
          planning ?? _Planning(),
        ),
        portRemplacementsDirectionProvider.overrideWithValue(port),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        sessionProvider.overrideWith(SessionPlanning.new),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (BuildContext context, Widget? enfant) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(echelle)),
            child: enfant!,
          ),
          home: PlanningPage(semaineInitiale: _lundi),
        ),
      ),
    ),
  );
  await _laisser(tester);
}

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _ouvrirFeuille(
  WidgetTester tester, {
  String classe = 'Alif',
}) async {
  final Finder menu = find.bySemanticsLabel(
    t.commun.listes.actionsDe(objet: classe),
  );
  await tester.ensureVisible(menu.first);
  await tester.tap(menu.first);
  await _laisser(tester);
  await tester.tap(find.text(t.coursDirect.remplacer).last);
  await _laisser(tester);
}

Future<void> _ouvrirReaffectation(WidgetTester tester) async {
  final Finder ligne = find.text(
    t.admin.planning.remplacement.bilanLigne(
      titulaire: 'Titulaire A',
      classe: 'Alif',
    ),
  );
  await tester.ensureVisible(ligne);
  await tester.tap(ligne);
  await _laisser(tester);
}

void main() {
  test(
    'une seance que personne n a donnee est « Reportee » ; sans eleve, « non '
    'tenue » ; jamais « Enseignant absent »',
    () {
      LocaleSettings.setLocaleSync(AppLocale.fr);
      RemplacementSeanceDirection r(EtatRemplacementSeance e) =>
          RemplacementSeanceDirection(seanceId: 's', etat: e);
      expect(libelleStatutPlanning(StatutSeance.enseignantAbsent), 'Reportée');
      expect(
        libelleStatutPlanning(
          StatutSeance.enseignantAbsent,
          r(EtatRemplacementSeance.absenceDeclaree),
        ),
        'Reportée',
      );
      for (final EtatRemplacementSeance e in <EtatRemplacementSeance>[
        EtatRemplacementSeance.sansEleveAccesSuspendu,
        EtatRemplacementSeance.sansEleveAucun,
      ]) {
        expect(
          libelleStatutPlanning(StatutSeance.enseignantAbsent, r(e)),
          t.snt.regles.nonTenue,
        );
      }
    },
  );

  final r = t.admin.planning.remplacement;

  group('adaptateur', () {
    test('lit le bilan rendu par le serveur', () {
      final BilanRemplacements b = bilanDepuisJson(<String, dynamic>{
        'par_enseignant': <dynamic>[
          <String, dynamic>{
            'titulaire_id': 't',
            'titulaire': 'Titulaire A',
            'groupe_id': 'g',
            'classe': 'Alif',
            'numero_dans_famille': 2,
            'seances': 3,
            'remplacees': 2,
            'sans_remplacant': 1,
          },
        ],
        'seances': <dynamic>[
          <String, dynamic>{
            'seance_id': 's',
            'etat': 'remplacee',
            'remplacant': 'Autre E',
            'hors_genre': true,
          },
          <String, dynamic>{'seance_id': 'x', 'etat': 'inconnu'},
          // L'annulation faute d'eleve, avec son motif.
          <String, dynamic>{
            'seance_id': 'a',
            'etat': 'sans_eleve',
            'motif': 'acces_suspendu',
          },
          <String, dynamic>{
            'seance_id': 'v',
            'etat': 'sans_eleve',
            'motif': 'aucun_eleve',
          },
          <String, dynamic>{
            'seance_id': 'y',
            'etat': 'sans_eleve',
            'motif': 'inconnu',
          },
        ],
      });
      expect(b.parTitulaire.single.numeroDansFamille, 2);
      expect(b.parTitulaire.single.sansRemplacant, 1);
      expect(b.seances.keys, <String>['s', 'a', 'v']);
      expect(
        b.seances['a']!.etat,
        EtatRemplacementSeance.sansEleveAccesSuspendu,
      );
      expect(b.seances['v']!.etat, EtatRemplacementSeance.sansEleveAucun);
      expect(b.seances['s']!.horsGenre, isTrue);
      expect(bilanDepuisJson(null).parTitulaire, isEmpty);
    });

    test('H28 : une seance se tient entre son debut et sa fin, ou des que la '
        'salle est ouverte', () {
      final DateTime debut = DateTime(2026, 12, 19, 18);
      SeancePlanning s(StatutSeance statut) => SeancePlanning(
        id: 's',
        classe: 'Alif',
        debut: debut,
        dureeMinutes: 45,
        statut: statut,
      );
      final DateTime avant = debut.subtract(const Duration(minutes: 1));
      final DateTime pendant = debut.add(const Duration(minutes: 10));
      final DateTime apres = debut.add(const Duration(minutes: 45));
      expect(s(StatutSeance.planifiee).enCoursA(avant), isFalse);
      expect(s(StatutSeance.planifiee).enCoursA(debut), isTrue);
      expect(s(StatutSeance.planifiee).enCoursA(pendant), isTrue);
      expect(s(StatutSeance.planifiee).enCoursA(apres), isFalse);
      expect(s(StatutSeance.enCours).enCoursA(avant), isTrue);
      expect(s(StatutSeance.preflight).enCoursA(avant), isTrue);
      expect(s(StatutSeance.annulee).enCoursA(pendant), isFalse);
      expect(s(StatutSeance.terminee).enCoursA(pendant), isFalse);
    });
  });

  testWidgets('le planning dit le remplacement et le bilan de la semaine', (
    WidgetTester tester,
  ) async {
    await _monter(tester, port: _Remplacements());
    expect(find.textContaining(r.absenceSansRemplacant), findsOneWidget);
    expect(
      find.textContaining(r.remplaceParHorsGenre(nom: 'Autre E')),
      findsOneWidget,
    );
    expect(
      find.text(r.bilanLigne(titulaire: 'Titulaire A', classe: 'Alif')),
      findsOneWidget,
    );
    expect(
      find.text(r.bilanDetail(seances: '3', remplacees: '2', sans: '1')),
      findsOneWidget,
    );
    // La seance deja remplacee n'a pas de menu.
    expect(
      find.bySemanticsLabel(t.commun.listes.actionsDe(objet: 'Ba')),
      findsNothing,
    );
  });

  testWidgets('H18-BIS : la seance annulee faute d\'eleve garde sa ligne et '
      'sa phrase, sans menu', (WidgetTester tester) async {
    await _monter(
      tester,
      port: _RemplacementsSansEleve(),
      planning: _PlanningSansEleve(),
    );
    expect(find.textContaining(r.sansEleveAccesSuspendu), findsOneWidget);
    expect(find.textContaining(r.absenceSansRemplacant), findsNothing);
    expect(find.text(t.etat.seanceAnnulee), findsWidgets);
    expect(
      find.bySemanticsLabel(t.commun.listes.actionsDe(objet: 'Ta')),
      findsNothing,
    );
  });

  testWidgets('sans port, ni menu ni bilan', (WidgetTester tester) async {
    await _monter(tester);
    expect(
      find.byKey(const ValueKey<String>('planning-remplacements')),
      findsNothing,
    );
    expect(
      find.bySemanticsLabel(t.commun.listes.actionsDe(objet: 'Alif')),
      findsNothing,
    );
  });

  testWidgets(
    'une seance a venir, non remplacee, et une ligne du bilan ouvrent '
    'la seule feuille « Remplacer l\'enseignant »',
    (WidgetTester tester) async {
      await _monter(tester, port: _Remplacements());
      await _ouvrirFeuille(tester);
      FeuilleRemplacer feuille = tester.widget(find.byType(FeuilleRemplacer));
      expect(feuille.seanceId, 's-1');
      Navigator.of(tester.element(find.byType(FeuilleRemplacer))).pop();
      await _laisser(tester);
      await _ouvrirReaffectation(tester);
      feuille = tester.widget(find.byType(FeuilleRemplacer));
      expect(feuille.seanceId, isNull);
      expect(feuille.classeId, 'g-1');
      expect(
        find.text(
          t.coursDirect.feuille.prochainsDetail(titulaire: 'Titulaire A'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('pendant la seance, deja remplacee, le menu garde le geste', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: _RemplacementsEnCours(),
      planning: _PlanningEnCours(),
    );
    await _ouvrirFeuille(tester, classe: 'Jim');
    expect(find.byType(FeuilleRemplacer), findsOneWidget);
  });
}
