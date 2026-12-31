// Remplacements cote direction, sur ports fictifs.
//
// Ce que le test prouve :
// - l'adaptateur lit le bilan et les refus du serveur sans rien calculer ;
// - le planning dit l'etat de remplacement d'une seance et le bilan de la
// semaine par titulaire et par classe ;
// - le menu d'une seance prevue a venir ouvre la feuille ; une seance deja
// remplacee n'a pas de menu ;
// - R12 : un enseignant du genre de la classe part sans choix hors genre ; un
// enseignant de l'autre genre est dit avant le bouton, et part avec le choix
// explicite ;
// - un refus du serveur (occupe) se dit en phrase, la liste est relue ;
// - sans port, ni menu ni bilan ;
// - H18-BIS : une seance annulee faute d'eleve qui peut entrer garde sa ligne,
// avec la phrase du serveur, sans menu ;
// - un seul bouton plein dans la feuille ; 320 px et texte a 200 %.
// - H28 : pendant la seance, remplacee ou non, le menu ouvre la feuille ; elle
// le dit avant la liste, la designation le dit, et les refus propres (un
// enseignant est dans la salle, deja retenu) et l'absence de tout enseignant
// possible se disent en phrase.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_planning_direction.dart';
import 'package:rewayah_academy/core/admin/port_remplacements_direction.dart';
import 'package:rewayah_academy/core/admin/remplacements_direction_supabase.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/admin_planning/planning_libelles.dart';
import 'package:rewayah_academy/features/admin_planning/planning_page.dart';

import '../../support/garde_interface.dart' show verifierUnSeulBoutonPlein;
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
  _RemplacementsEnCours({super.refus, this.aucun = false});

  final bool aucun;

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

  @override
  Future<List<RemplacantPossible>> possibles(String seanceId) async {
    if (!aucun) return super.possibles(seanceId);
    lecturesPossibles++;
    return const <RemplacantPossible>[];
  }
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
  _Remplacements({this.refus, this.refusReaffectation});

  final ResultatDesignation? refus;
  final ResultatReaffectation? refusReaffectation;
  final List<({String groupe, String enseignant})> reaffectations =
      <({String groupe, String enseignant})>[];
  int lecturesReaffectation = 0;
  final List<({String seance, String remplacant, bool horsGenre})> envois =
      <({String seance, String remplacant, bool horsGenre})>[];
  int lecturesPossibles = 0;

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
  Future<List<RemplacantPossible>> possibles(String seanceId) async {
    lecturesPossibles++;
    return const <RemplacantPossible>[
      RemplacantPossible(
        id: 'e-libre',
        nom: 'Libre B',
        identifiant: 'ENS-LB-1',
        genreCompatible: true,
      ),
      RemplacantPossible(
        id: 'e-autre',
        nom: 'Autre E',
        identifiant: 'ENS-AE-1',
        genreCompatible: false,
      ),
    ];
  }

  @override
  Future<ResultatDesignation> designer({
    required String seanceId,
    required String remplacantId,
    required bool horsGenre,
  }) async {
    envois.add((
      seance: seanceId,
      remplacant: remplacantId,
      horsGenre: horsGenre,
    ));
    return refus ?? ResultatDesignation.designe;
  }

  @override
  Future<List<RemplacantPossible>> possiblesReaffectation(
    String groupeId,
  ) async {
    lecturesReaffectation++;
    return const <RemplacantPossible>[
      RemplacantPossible(
        id: 'e-repreneur',
        nom: 'Repreneur C',
        identifiant: 'ENS-RC-1',
        genreCompatible: true,
      ),
    ];
  }

  @override
  Future<ResultatReaffectation> reaffecter({
    required String groupeId,
    required String enseignantId,
  }) async {
    reaffectations.add((groupe: groupeId, enseignant: enseignantId));
    return refusReaffectation ?? ResultatReaffectation.reaffecte;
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
  await tester.tap(
    find.text(t.admin.planning.remplacement.action(deClasse: deDevant(classe))),
  );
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

Future<void> _choisir(WidgetTester tester, String nom) async {
  final Finder carte = find.text(nom).last;
  await tester.ensureVisible(carte);
  await tester.tap(carte);
  await _laisser(tester);
}

Future<void> _confirmer(WidgetTester tester, String libelle) async {
  final Finder bouton = find.text(libelle).last;
  await tester.ensureVisible(bouton);
  await tester.tap(bouton);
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

    test('traduit les refus du serveur, jamais un autre message', () {
      expect(
        resultatDesignationDepuisErreur('RemplacantOccupe'),
        ResultatDesignation.occupe,
      );
      expect(
        resultatDesignationDepuisErreur('RemplacementDejaPris'),
        ResultatDesignation.dejaPris,
      );
      // Sans eleve, aucune designation.
      expect(
        resultatDesignationDepuisErreur('RemplacementSansEleve'),
        ResultatDesignation.sansEleve,
      );
      expect(
        resultatDesignationDepuisErreur('SeanceTenue'),
        ResultatDesignation.seanceTenue,
      );
      expect(
        resultatDesignationDepuisErreur('RemplacantDejaRetenu'),
        ResultatDesignation.dejaRetenu,
      );
      expect(resultatDesignationDepuisErreur('autre chose'), isNull);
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

  testWidgets('R12 : un enseignant du genre de la classe, sans choix hors '
      'genre', (WidgetTester tester) async {
    final _Remplacements port = _Remplacements();
    await _monter(tester, port: port);
    await _ouvrirFeuille(tester);
    expect(
      find.byKey(const ValueKey<String>('feuille-remplacant')),
      findsOneWidget,
    );
    verifierUnSeulBoutonPlein(tester);
    await _choisir(tester, 'Libre B');
    expect(
      find.byKey(const ValueKey<String>('remplacant-hors-genre')),
      findsNothing,
    );
    await _confirmer(tester, r.confirmer);
    expect(port.envois.single.remplacant, 'e-libre');
    expect(port.envois.single.horsGenre, isFalse);
    expect(find.text(r.designe(nom: 'Libre B')), findsOneWidget);
  });

  testWidgets('R12 : l\'autre genre est dit avant le bouton et part avec le '
      'choix explicite', (WidgetTester tester) async {
    final _Remplacements port = _Remplacements();
    await _monter(tester, port: port);
    await _ouvrirFeuille(tester);
    await _choisir(tester, 'Autre E');
    expect(
      find.byKey(const ValueKey<String>('remplacant-hors-genre')),
      findsOneWidget,
    );
    await _confirmer(tester, r.confirmerHorsGenre);
    expect(port.envois.single.horsGenre, isTrue);
  });

  testWidgets('un refus du serveur se dit en phrase, la liste est relue', (
    WidgetTester tester,
  ) async {
    final _Remplacements port = _Remplacements(
      refus: ResultatDesignation.occupe,
    );
    await _monter(tester, port: port);
    await _ouvrirFeuille(tester);
    final int avant = port.lecturesPossibles;
    await _choisir(tester, 'Libre B');
    await _confirmer(tester, r.confirmer);
    expect(find.text(r.refusOccupe), findsOneWidget);
    expect(port.lecturesPossibles, greaterThan(avant));
  });

  testWidgets('H27 : sans eleve, le refus se dit et la liste n est pas relue', (
    WidgetTester tester,
  ) async {
    final _Remplacements port = _Remplacements(
      refus: ResultatDesignation.sansEleve,
    );
    await _monter(tester, port: port);
    await _ouvrirFeuille(tester);
    final int avant = port.lecturesPossibles;
    await _choisir(tester, 'Libre B');
    await _confirmer(tester, r.confirmer);
    expect(find.text(r.refusSansEleve), findsOneWidget);
    expect(port.lecturesPossibles, avant);
    expect(tester.takeException(), isNull);
  });

  group('H28 : pendant la seance', () {
    testWidgets('la seance commencee, deja remplacee, a son menu ; la feuille '
        'le dit avant la liste, et la designation le dit', (
      WidgetTester tester,
    ) async {
      final _RemplacementsEnCours port = _RemplacementsEnCours();
      await _monter(tester, port: port, planning: _PlanningEnCours());
      await _ouvrirFeuille(tester, classe: 'Jim');
      expect(find.text(r.contexteEnCours), findsOneWidget);
      expect(find.text(r.contexte), findsNothing);
      verifierUnSeulBoutonPlein(tester);
      await _choisir(tester, 'Libre B');
      await _confirmer(tester, r.confirmer);
      expect(port.envois.single.seance, 's-4');
      expect(find.text(r.designeEnCours(nom: 'Libre B')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('un enseignant est dans la salle : le refus se dit, la liste '
        'n est pas relue', (WidgetTester tester) async {
      final _RemplacementsEnCours port = _RemplacementsEnCours(
        refus: ResultatDesignation.seanceTenue,
      );
      await _monter(tester, port: port, planning: _PlanningEnCours());
      await _ouvrirFeuille(tester, classe: 'Jim');
      final int avant = port.lecturesPossibles;
      await _choisir(tester, 'Libre B');
      await _confirmer(tester, r.confirmer);
      expect(find.text(r.refusTenue), findsOneWidget);
      expect(port.lecturesPossibles, avant);
    });

    testWidgets('un enseignant deja retenu pour la seance : le refus se dit, '
        'la liste est relue', (WidgetTester tester) async {
      final _RemplacementsEnCours port = _RemplacementsEnCours(
        refus: ResultatDesignation.dejaRetenu,
      );
      await _monter(tester, port: port, planning: _PlanningEnCours());
      await _ouvrirFeuille(tester, classe: 'Jim');
      final int avant = port.lecturesPossibles;
      await _choisir(tester, 'Libre B');
      await _confirmer(tester, r.confirmer);
      expect(find.text(r.refusDejaRetenu), findsOneWidget);
      expect(port.lecturesPossibles, greaterThan(avant));
    });

    testWidgets('personne ne peut reprendre la seance : la phrase le dit, '
        'sans bouton', (WidgetTester tester) async {
      await _monter(
        tester,
        port: _RemplacementsEnCours(aucun: true),
        planning: _PlanningEnCours(),
      );
      await _ouvrirFeuille(tester, classe: 'Jim');
      expect(find.text(r.aucunEnCours), findsOneWidget);
      expect(find.text(r.aucun), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('remplacant-confirmer')),
        findsNothing,
      );
    });

    testWidgets('320 px, texte a 200 % : la feuille pendant la seance '
        's\'ouvre sans debordement', (WidgetTester tester) async {
      await _monter(
        tester,
        port: _RemplacementsEnCours(),
        planning: _PlanningEnCours(),
        taille: const Size(320, 2400),
        echelle: 2,
      );
      await _ouvrirFeuille(tester, classe: 'Jim');
      expect(find.text(r.contexteEnCours), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('320 px, texte a 200 % : la feuille s\'ouvre sans debordement', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      port: _Remplacements(),
      taille: const Size(320, 2400),
      echelle: 2,
    );
    await _ouvrirFeuille(tester);
    expect(
      find.byKey(const ValueKey<String>('feuille-remplacant')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  group('REAFFECTER-CLASSE : la direction retire la classe', () {
    test('traduit les refus du serveur, jamais un autre message', () {
      expect(
        resultatReaffectationDepuisErreur('EnseignantOccupe'),
        ResultatReaffectation.occupe,
      );
      expect(
        resultatReaffectationDepuisErreur('EnseignantIncompatible'),
        ResultatReaffectation.incompatible,
      );
      expect(
        resultatReaffectationDepuisErreur('ClasseIndisponible'),
        ResultatReaffectation.classeIndisponible,
      );
      expect(resultatReaffectationDepuisErreur('autre chose'), isNull);
    });

    testWidgets('la ligne du bilan ouvre la feuille ; la consequence est '
        'dite avant le choix ; la classe part au repreneur', (
      WidgetTester tester,
    ) async {
      final _Remplacements port = _Remplacements();
      await _monter(tester, port: port);
      await _ouvrirReaffectation(tester);
      expect(
        find.byKey(const ValueKey<String>('feuille-reaffectation')),
        findsOneWidget,
      );
      expect(
        find.text(r.reaffecter.consequence(titulaire: 'Titulaire A')),
        findsOneWidget,
      );
      verifierUnSeulBoutonPlein(tester);
      await _choisir(tester, 'Repreneur C');
      await _confirmer(tester, r.reaffecter.confirmer);
      expect(port.reaffectations.single.groupe, 'g-1');
      expect(port.reaffectations.single.enseignant, 'e-repreneur');
      expect(find.text(r.reaffecter.fait(nom: 'Repreneur C')), findsOneWidget);
    });

    testWidgets('un refus du serveur se dit en phrase, la liste est relue', (
      WidgetTester tester,
    ) async {
      final _Remplacements port = _Remplacements(
        refusReaffectation: ResultatReaffectation.occupe,
      );
      await _monter(tester, port: port);
      await _ouvrirReaffectation(tester);
      final int avant = port.lecturesReaffectation;
      await _choisir(tester, 'Repreneur C');
      await _confirmer(tester, r.reaffecter.confirmer);
      expect(find.text(r.reaffecter.refusOccupe), findsOneWidget);
      expect(port.lecturesReaffectation, greaterThan(avant));
    });

    testWidgets('320 px, texte a 200 % : la feuille s\'ouvre sans '
        'debordement', (WidgetTester tester) async {
      await _monter(
        tester,
        port: _Remplacements(),
        taille: const Size(320, 2400),
        echelle: 2,
      );
      await _ouvrirReaffectation(tester);
      expect(
        find.byKey(const ValueKey<String>('feuille-reaffectation')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
