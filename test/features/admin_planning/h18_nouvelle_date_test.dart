// H18 (18/12/2026, « un cours manqué n'est jamais perdu ») : la nouvelle date
// d'une seance reportee, sur ports fictifs.
//
// Ce que le test prouve :
// - l'adaptateur lit la date proposee, l'echeance, la relance et le preavis ;
//   les reports de la famille (qui a fixe, quand) ; le refus « trop proche »
//   et son preavis ; une lecture absente (compte sans droit, base sans la
//   fonction) n'est pas un echec ;
// - le planning de la direction dit la date proposee a l'enseignant et jusqu'a
//   quand il peut la confirmer, puis la relance, sans jamais annoncer que
//   l'application la fixera (directeur, 25/12/2026) ; la feuille
//   s'ouvre avec la date proposee deja choisie, et la confirmer l'envoie ;
// - la cloche : la nouvelle date fixee, la direction relancee, et le tuteur
//   (hors de la salle) qui ne lit jamais « restez dans la salle ».
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_planning_direction.dart';
import 'package:rewayah_academy/core/admin/port_seances_reportees.dart';
import 'package:rewayah_academy/core/admin/seances_reportees_supabase.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/champ_date.dart';
import 'package:rewayah_academy/features/admin_planning/feuille_nouvelle_date.dart';
import 'package:rewayah_academy/features/admin_planning/planning_page.dart';
import 'package:rewayah_academy/features/admin_planning/section_seances_reportees.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

import '../../support/garde_interface.dart' show verifierUnSeulBoutonPlein;
import '../../support/listes_par_pages.dart' show pageDe;
import 'session_direction.dart';

final DateTime _aujourdhui = DateTime(2030, 1, 10, 9);
final DateTime _lundi = lundiDe(_aujourdhui);
final DateTime _proposee = DateTime(2030, 1, 16, 18);
final DateTime _echeance = DateTime(2030, 1, 11, 18);

SeanceReportee _reportee({
  DateTime? proposee,
  DateTime? echeance,
  DateTime? relanceLe,
}) => SeanceReportee(
  id: 'r-1',
  seanceId: 's-1',
  classe: 'Alif',
  debut: DateTime(2030, 1, 9, 18).toUtc(),
  fin: DateTime(2030, 1, 9, 19).toUtc(),
  fuseau: 'Europe/Paris',
  enseignant: 'Titulaire A',
  proposee: proposee?.toUtc(),
  echeance: echeance?.toUtc(),
  relanceLe: relanceLe?.toUtc(),
);

class _Planning implements PortPlanningDirection {
  @override
  Future<List<SeancePlanning>> semaine(DateTime lundi) async =>
      const <SeancePlanning>[];
}

class _Reportees implements PortSeancesReportees {
  _Reportees(this.seances);

  final List<SeanceReportee> seances;
  final List<DateTime> envois = <DateTime>[];

  @override
  Future<PageCurseur<SeanceReportee>> lister({String? curseur}) async =>
      pageDe<SeanceReportee>(seances, curseur: curseur, taille: 3);

  @override
  Future<String> fixer({
    required String reportId,
    required DateTime debut,
  }) async {
    envois.add(debut);
    return 's-nouvelle';
  }

  @override
  Future<List<SeanceReportee>> mesReports() async => const <SeanceReportee>[];

  @override
  Future<List<ReportFamille>> reportsFamille() async => const <ReportFamille>[];
}

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _monter(
  WidgetTester tester,
  PortSeancesReportees port, {
  Size taille = const Size(1440, 3000),
  double echelle = 1,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        portPlanningDirectionProvider.overrideWithValue(_Planning()),
        portSeancesReporteesProvider.overrideWithValue(port),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        sessionProvider.overrideWith(SessionPlanning.new),
        horlogeFormulairesProvider.overrideWithValue(() => _aujourdhui),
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

void main() {
  final h = t.h18;

  group('adaptateur', () {
    test('lit la date proposee, l echeance, la relance et le preavis', () {
      final SeanceReportee s = seancesReporteesDepuisJson(<dynamic>[
        <String, dynamic>{
          'id': 'r',
          'session_id': 's',
          'classe': 'Alif',
          'debut': '2030-01-09T17:00:00+00:00',
          'fin': '2030-01-09T18:00:00+00:00',
          'fuseau': 'Europe/Paris',
          'proposee': '2030-01-16T17:00:00+00:00',
          'echeance': '2030-01-11T17:00:00+00:00',
          'relance_le': null,
          'preavis_heures': 24,
        },
      ]).single;
      expect(s.proposee, DateTime.utc(2030, 1, 16, 17));
      expect(s.echeance, DateTime.utc(2030, 1, 11, 17));
      expect(s.relanceLe, isNull);
      expect(s.preavisHeures, 24);
      expect(s.enseignant, isEmpty);
    });

    test('lit les reports de la famille : qui a fixe, quand', () {
      final List<ReportFamille> l = reportsFamilleDepuisJson(<dynamic>[
        <String, dynamic>{
          'id': 'a',
          'classe': 'Alif',
          'debut': '2030-01-09T17:00:00+00:00',
          'nouvelle_debut': null,
          'fixee_le': null,
          'fixee_par': null,
          'eleves': <String>['e1'],
        },
        <String, dynamic>{
          'id': 'b',
          'classe': 'Alif',
          'debut': '2030-01-09T17:00:00+00:00',
          'nouvelle_debut': '2030-01-16T17:00:00+00:00',
          'fixee_le': '2030-01-11T17:00:00+00:00',
          'fixee_par': 'application',
          'eleves': <String>['e1', 'e2'],
        },
        <String, dynamic>{'id': 'x', 'debut': 'pas une date'},
      ]);
      expect(l, hasLength(2));
      expect(l.first.fixee, isFalse);
      expect(l.first.fixeePar, isNull);
      expect(l.last.fixee, isTrue);
      expect(l.last.fixeePar, AuteurNouvelleDate.application);
      expect(l.last.eleves, <String>['e1', 'e2']);
      expect(reportsFamilleDepuisJson(null), isEmpty);
    });

    test('le refus trop proche porte le preavis du serveur', () {
      final NouvelleDateRefusee r = refusNouvelleDate(
        code: '22023',
        message: 'NouvelleDateTropProche',
        detail: '{"heures": 24}',
      );
      expect(r.motif, MotifNouvelleDateRefusee.tropProche);
      expect(r.heures, 24);
      expect(
        phraseRefusNouvelleDate(r, enseignant: true),
        h.enseignant.refusTropProche(heures: 24),
      );
      expect(
        refusNouvelleDate(
          code: '22023',
          message: 'NouvelleDateTropProche',
        ).heures,
        isNull,
      );
      expect(
        phraseRefusNouvelleDate(
          const NouvelleDateRefusee(MotifNouvelleDateRefusee.tropProche),
          enseignant: true,
        ),
        h.enseignant.refusTropProcheSansHeures,
      );
      // L'enseignant qui n'enseigne plus la classe ne lit pas « compte de la
      // direction ».
      expect(
        phraseRefusNouvelleDate(
          const NouvelleDateRefusee(MotifNouvelleDateRefusee.nonAutorisee),
          enseignant: true,
        ),
        h.enseignant.refusNonAutorise,
      );
      expect(
        phraseRefusNouvelleDate(
          const NouvelleDateRefusee(MotifNouvelleDateRefusee.nonAutorisee),
        ),
        t.snt.planning.refusNonAutorisee,
      );
    });

    test(
      'une lecture sans droit ou pas encore installee n est pas un echec',
      () {
        expect(lectureSansCapacite('42501'), isTrue);
        expect(lectureSansCapacite('PGRST202'), isTrue);
        expect(lectureSansCapacite('42883'), isTrue);
        expect(lectureSansCapacite('XX000'), isFalse);
        expect(lectureSansCapacite(null), isFalse);
      },
    );
  });

  group('planning', () {
    test('la ligne dit la date proposee, puis la relance', () {
      expect(phraseProposition(_reportee()), isNull);
      expect(
        phraseProposition(_reportee(proposee: _proposee, echeance: _echeance)),
        h.planning.proposee(
          quand: quandSeanceReportee(_proposee),
          echeance: quandSeanceReportee(_echeance),
        ),
      );
      expect(
        phraseProposition(_reportee(proposee: _proposee)),
        h.planning.proposeeSansEcheance(quand: quandSeanceReportee(_proposee)),
      );
      expect(
        phraseProposition(_reportee(relanceLe: _echeance)),
        h.planning.relance,
      );
      // Relancee, avec une date encore proposee : les deux se lisent.
      final String deux = phraseProposition(
        _reportee(
          proposee: _proposee,
          echeance: _echeance,
          relanceLe: _echeance,
        ),
      )!;
      expect(deux, startsWith(h.planning.relance));
      expect(
        deux,
        endsWith(
          h.planning.proposeeSansEcheance(
            quand: quandSeanceReportee(_proposee),
          ),
        ),
      );
    });

    testWidgets(
      'la feuille s ouvre avec la date proposee, qui part telle quelle',
      (WidgetTester tester) async {
        final _Reportees port = _Reportees(<SeanceReportee>[
          _reportee(proposee: _proposee, echeance: _echeance),
        ]);
        await _monter(tester, port);
        expect(
          find.textContaining(
            h.planning.proposee(
              quand: quandSeanceReportee(_proposee),
              echeance: quandSeanceReportee(_echeance),
            ),
          ),
          findsOneWidget,
        );
        final Finder ligne = find.text(t.snt.planning.ligne(classe: 'Alif'));
        await tester.ensureVisible(ligne);
        await tester.tap(ligne);
        await _laisser(tester);
        verifierUnSeulBoutonPlein(tester);
        final Finder bouton = find.text(t.snt.planning.confirmer).last;
        await tester.ensureVisible(bouton);
        await tester.tap(bouton);
        await _laisser(tester);
        expect(port.envois, hasLength(1));
        expect(port.envois.single.isAtSameMomentAs(_proposee), isTrue);
        expect(
          find.text(
            t.snt.planning.fixee(quand: quandSeanceReportee(_proposee)),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('320 px, texte a 200 % : la relance se lit', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Reportees(<SeanceReportee>[_reportee(relanceLe: _echeance)]),
        taille: const Size(320, 3000),
        echelle: 2,
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining(h.planning.relance), findsOneWidget);
    });
  });

  group('cloche', () {
    tearDown(() async => LocaleSettings.setLocale(AppLocale.fr));

    test('la nouvelle date fixee, avec ou sans son heure', () {
      expect(
        contenuNotificationPour(
          'seance_reportee_fixee',
          const <String, dynamic>{'portee': 'foyer'},
        ).titre,
        h.notifications.fixee,
      );
      final String avecHeure = contenuNotificationPour(
        'seance_reportee_fixee',
        const <String, dynamic>{
          'portee': 'foyer',
          'debut_local': '2030-01-16T18:00:00',
        },
      ).titre;
      expect(avecHeure, isNot(h.notifications.fixee));
      expect(avecHeure, contains('18:00'));
      expect(avecHeure.toLowerCase(), isNot(contains('rattrap')));
    });

    test('la direction relancee, avec le nom de la classe', () {
      expect(
        contenuNotificationPour(
          'seance_reportee_sans_date',
          const <String, dynamic>{'portee': 'direction', 'classe': 'Alif'},
        ).titre,
        h.notifications.sansDateClasse(classe: 'Alif'),
      );
      expect(
        contenuNotificationPour(
          'seance_reportee_sans_date',
          const <String, dynamic>{'portee': 'direction'},
        ).titre,
        h.notifications.sansDate,
      );
    });

    test('l enseignant relance lit son geste, pas celui de la direction', () {
      expect(
        contenuNotificationPour(
          'seance_reportee_sans_date',
          const <String, dynamic>{'portee': 'classe', 'classe': 'Alif'},
        ).titre,
        h.notifications.sansDateEnseignantClasse(classe: 'Alif'),
      );
      expect(
        contenuNotificationPour(
          'seance_reportee_sans_date',
          const <String, dynamic>{'portee': 'classe'},
        ).titre,
        h.notifications.sansDateEnseignant,
      );
    });

    test('aucune langue ne dit que l application fixera la date', () async {
      for (final (AppLocale langue, String mot) in <(AppLocale, String)>[
        (AppLocale.fr, "l'application"),
        (AppLocale.en, 'the app '),
        (AppLocale.ar, 'التطبيق'),
      ]) {
        await LocaleSettings.setLocale(langue);
        final h18 = t.h18;
        for (final String phrase in <String>[
          h18.enseignant.echeance(quand: '-'),
          h18.enseignant.relance,
          h18.planning.proposee(quand: '-', echeance: '-'),
          h18.planning.relance,
          h18.notifications.sansDate,
          h18.notifications.sansDateEnseignant,
        ]) {
          expect(phrase, isNot(contains(mot)), reason: '$langue');
        }
      }
    });

    test('un cours individuel aussi se reporte : jamais « classe »', () async {
      for (final (AppLocale langue, RegExp mot) in <(AppLocale, RegExp)>[
        (AppLocale.fr, RegExp('classe', caseSensitive: false)),
        (AppLocale.en, RegExp(r'\bclass\b', caseSensitive: false)),
        (AppLocale.ar, RegExp('فصل')),
      ]) {
        await LocaleSettings.setLocale(langue);
        final h18 = t.h18;
        for (final String phrase in <String>[
          h18.enseignant.echeance(quand: '-'),
          h18.planning.proposee(quand: '-', echeance: '-'),
          h18.planning.relance,
          h18.famille.fixee(quand: '-', nouvelle: '-', qui: '-', le: '-'),
          h18.notifications.sansDateClasse(classe: '-'),
          h18.notifications.sansDateEnseignantClasse(classe: '-'),
          t.notifications.evenements.titulaireEnRetardDirection,
        ]) {
          expect(phrase, isNot(matches(mot)), reason: '$langue');
        }
      }
    });

    test(
      'le tuteur, hors de la salle, ne lit jamais « restez dans la salle »',
      () {
        final evenements = t.notifications.evenements;
        expect(
          contenuNotificationPour(
            'titulaire_en_retard',
            const <String, dynamic>{'portee': 'foyer'},
          ).titre,
          h.notifications.titulaireEnRetardFoyer,
        );
        expect(
          contenuNotificationPour('remplacant_arrive', const <String, dynamic>{
            'portee': 'foyer',
          }).titre,
          h.notifications.remplacantArriveFoyer,
        );
        // L'eleve, dans la salle, et la direction gardent leur phrase.
        expect(
          contenuNotificationPour(
            'titulaire_en_retard',
            const <String, dynamic>{'portee': 'soi'},
          ).titre,
          evenements.titulaireEnRetard,
        );
        expect(
          contenuNotificationPour('remplacant_arrive', const <String, dynamic>{
            'portee': 'soi',
          }).titre,
          evenements.remplacantArrive,
        );
        expect(
          contenuNotificationPour(
            'titulaire_en_retard',
            const <String, dynamic>{'portee': 'direction'},
          ).titre,
          evenements.titulaireEnRetardDirection,
        );
        for (final String phrase in <String>[
          h.notifications.titulaireEnRetardFoyer,
          h.notifications.remplacantArriveFoyer,
        ]) {
          expect(phrase.toLowerCase(), isNot(contains('restez')));
        }
      },
    );
  });
}
