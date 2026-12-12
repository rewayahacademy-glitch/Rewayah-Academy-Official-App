// ABSENCE-PERIODE (11/12/2026) : l'absence annoncee avec une date de depart et
// une date de retour (guide de l'enseignant, partie 6, ligne A3), sur ports
// fictifs.
//
// Ce que le test prouve :
// - la lecture du serveur (periodes, regle, non-retours) ; une ligne illisible
//   est ecartee ; chaque refus est traduit, jamais le texte SQL ;
// - « Mes absences » : la regle du guide, le formulaire (deux dates au
//   calendrier), « Annoncer mon absence » envoie les deux jours, la liste se
//   relit ; sans dates, la page le dit ; un refus est dit en mots ; un seul
//   bouton plein ; une lecture en echec dit « Reessayer » ;
// - la feuille d'une absence a venir : « Avancer mon retour » envoie la
//   nouvelle date, « Annuler cette absence » annule ;
// - la direction : la section « Absences annoncées », la Classe a confier ;
//   rien sans absence ;
// - les notifications de la direction : annonce, retour avance, annulation,
//   non-retour (la meme alerte que A2, motif « non_retour »).
//
// Ce qu'il ne prouve pas : le serveur (scenario
// supabase/tests/scenarios_absence_periode.sql), un telephone, la production.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/port_absences_periode.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/champ_date.dart';
import 'package:rewayah_academy/features/absences_periode/absences_periode_page.dart';
import 'package:rewayah_academy/features/admin_planning/section_absences_annoncees.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

import '../../capture/outil_capture.dart';
import '../../support/garde_interface.dart' show verifierUnSeulBoutonPlein;

final DateTime _aujourdhui = DateTime(2030, 1, 10);

AbsencePeriode _periode({
  String id = 'a-1',
  EtatAbsencePeriode etat = EtatAbsencePeriode.aVenir,
  List<ClasseNonReprise> nonRepris = const <ClasseNonReprise>[],
  String enseignant = '',
}) => AbsencePeriode(
  id: id,
  depart: DateTime(2030, 1, 14),
  retour: DateTime(2030, 1, 20),
  retourInitial: DateTime(2030, 1, 20),
  etat: etat,
  ecourtee: false,
  seances: 6,
  seancesDeclarees: 2,
  seancesRemplacees: 1,
  enseignant: enseignant,
  nonRepris: nonRepris,
);

class _Port implements PortAbsencesPeriode {
  _Port({this.absences, this.refus, this.echec = false});

  List<AbsencePeriode>? absences;
  final AbsenceRefusee? refus;
  final bool echec;
  int lectures = 0;
  final List<({DateTime depart, DateTime retour})> annonces =
      <({DateTime depart, DateTime retour})>[];
  final List<({String id, DateTime retour})> ecourtements =
      <({String id, DateTime retour})>[];
  final List<String> annulations = <String>[];

  @override
  Future<MesAbsencesPeriode> lire() async {
    lectures++;
    if (echec) throw StateError('lecture');
    return MesAbsencesPeriode(
      aujourdhui: _aujourdhui,
      preavisJours: 1,
      dureeMaxJours: 30,
      anticipationMaxJours: 180,
      ouvertureHeures: 48,
      absences: absences ?? <AbsencePeriode>[_periode()],
    );
  }

  @override
  Future<void> declarer({
    required DateTime depart,
    required DateTime retour,
    required String cle,
  }) async {
    annonces.add((depart: depart, retour: retour));
    if (refus case final AbsenceRefusee r) throw r;
  }

  @override
  Future<void> ecourter({required String id, required DateTime retour}) async {
    ecourtements.add((id: id, retour: retour));
    if (refus case final AbsenceRefusee r) throw r;
  }

  @override
  Future<void> annuler(String id) async {
    annulations.add(id);
    if (refus case final AbsenceRefusee r) throw r;
  }
}

class _Direction implements PortAbsencesDirection {
  _Direction(this.absences);

  final List<AbsencePeriode> absences;

  @override
  Future<List<AbsencePeriode>> lister() async => absences;
}

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _monter(
  WidgetTester tester, {
  required Widget page,
  List<Override> overrides = const <Override>[],
  Size taille = const Size(1440, 2000),
  double echelle = 1,
  Brightness luminosite = Brightness.light,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
        ...overrides,
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, luminosite),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: AppLocaleUtils.supportedLocales,
          locale: LocaleSettings.currentLocale.flutterLocale,
          builder: (BuildContext context, Widget? enfant) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(echelle)),
            child: enfant!,
          ),
          home: page,
        ),
      ),
    ),
  );
  await _laisser(tester);
}

Future<void> _choisirJour(WidgetTester tester, String cle, String jour) async {
  final Finder champ = find.descendant(
    of: find.byKey(ValueKey<String>(cle)),
    matching: find.byType(ChampDate),
  );
  await tester.ensureVisible(champ);
  await tester.tap(champ);
  await _laisser(tester);
  await tester.tap(find.text(jour).last);
  await _laisser(tester);
  await tester.tap(find.text('OK').last);
  await _laisser(tester);
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.tap(cible);
  await _laisser(tester);
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('lecture du serveur', () {
    test('lit les periodes et la regle, ecarte une ligne illisible', () {
      final MesAbsencesPeriode? m = mesAbsencesPeriodeDepuisJson(
        <String, dynamic>{
          'aujourdhui': '2030-01-10',
          'preavisJours': 1,
          'dureeMaxJours': 30,
          'anticipationMaxJours': 180,
          'ouvertureHeures': 48,
          'absences': <dynamic>[
            <String, dynamic>{
              'id': 'a',
              'depart': '2030-01-14',
              'retour': '2030-01-18',
              'retourInitial': '2030-01-20',
              'etat': 'a_venir',
              'ecourtee': true,
              'seances': 4,
              'seancesDeclarees': 1,
              'seancesRemplacees': 0,
            },
            <String, dynamic>{'id': 'b', 'depart': 'pas une date'},
            'pas une ligne',
          ],
        },
      );
      expect(m, isNotNull);
      expect(m!.premierDepart, DateTime(2030, 1, 11));
      expect(m.absences, hasLength(1));
      final AbsencePeriode a = m.absences.single;
      expect(a.retourInitial, DateTime(2030, 1, 20));
      expect(a.ecourtee, isTrue);
      expect(a.annulable, isTrue);
      expect(mesAbsencesPeriodeDepuisJson(null), isNull);
    });

    test('la direction : le nom et les Classes non reprises', () {
      final AbsencePeriode? a = absencePeriodeDepuisJson(<String, dynamic>{
        'id': 'a',
        'depart': '2030-01-14',
        'retour': '2030-01-18',
        'etat': 'terminee',
        'enseignant': ' Enseignant A ',
        'nonRetour': <dynamic>[
          <String, dynamic>{'groupeId': 'g', 'classe': 'An-Nour'},
          <String, dynamic>{'classe': 'sans identifiant'},
        ],
      });
      expect(a!.enseignant, 'Enseignant A');
      expect(a.nonRepris.single.classe, 'An-Nour');
      expect(a.annulable, isFalse);
      expect(a.ecourtable, isFalse);
    });

    test('traduit chaque refus, jamais le texte SQL', () {
      expect(
        motifAbsenceRefusee('AbsencePreavis'),
        MotifAbsenceRefusee.preavis,
      );
      expect(
        motifAbsenceRefusee('AbsenceChevauchement'),
        MotifAbsenceRefusee.chevauchement,
      );
      expect(
        motifAbsenceRefusee('AbsenceCommencee'),
        MotifAbsenceRefusee.commencee,
      );
      expect(
        motifAbsenceRefusee('permission denied', code: '42501'),
        MotifAbsenceRefusee.nonAutorisee,
      );
      expect(motifAbsenceRefusee('autre'), MotifAbsenceRefusee.inconnu);
    });
  });

  group('Mes absences', () {
    testWidgets('la regle du guide, le formulaire et la liste', (
      WidgetTester tester,
    ) async {
      final _Port port = _Port();
      await _monter(
        tester,
        page: const AbsencesPeriodePage(),
        overrides: <Override>[
          portAbsencesPeriodeProvider.overrideWithValue(port),
        ],
      );
      final a = t.absencePeriode.enseignant;
      expect(find.text(a.intro), findsOneWidget);
      expect(find.text(a.perte), findsOneWidget);
      expect(find.text(a.annoncer), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('absence-a-1')), findsOneWidget);
      expect(find.text(t.absencePeriode.etats.aVenir), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sans dates, la page le dit ; avec, les deux jours partent', (
      WidgetTester tester,
    ) async {
      final _Port port = _Port();
      await _monter(
        tester,
        page: const AbsencesPeriodePage(),
        overrides: <Override>[
          portAbsencesPeriodeProvider.overrideWithValue(port),
        ],
      );
      final a = t.absencePeriode.enseignant;
      await _toucher(tester, find.text(a.annoncer));
      expect(find.text(a.choisirDates), findsOneWidget);
      expect(port.annonces, isEmpty);

      await _choisirJour(tester, 'absence-depart', '20');
      await _choisirJour(tester, 'absence-retour', '25');
      final int avant = port.lectures;
      await _toucher(tester, find.text(a.annoncer));
      expect(port.annonces.single.depart, DateTime(2030, 1, 20));
      expect(port.annonces.single.retour, DateTime(2030, 1, 25));
      expect(find.text(a.annoncee), findsOneWidget);
      expect(port.lectures, greaterThan(avant));
    });

    testWidgets('un refus du serveur est dit en mots', (
      WidgetTester tester,
    ) async {
      final _Port port = _Port(
        refus: const AbsenceRefusee(MotifAbsenceRefusee.chevauchement),
      );
      await _monter(
        tester,
        page: const AbsencesPeriodePage(),
        overrides: <Override>[
          portAbsencesPeriodeProvider.overrideWithValue(port),
        ],
      );
      await _choisirJour(tester, 'absence-depart', '20');
      await _choisirJour(tester, 'absence-retour', '25');
      await _toucher(tester, find.text(t.absencePeriode.enseignant.annoncer));
      expect(find.text(t.absencePeriode.refus.chevauchement), findsOneWidget);
      expect(find.text(t.absencePeriode.enseignant.annoncee), findsNothing);
    });

    testWidgets('une lecture en echec dit « Reessayer »', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        page: const AbsencesPeriodePage(),
        overrides: <Override>[
          portAbsencesPeriodeProvider.overrideWithValue(_Port(echec: true)),
        ],
      );
      expect(
        find.byKey(const ValueKey<String>('absences-erreur')),
        findsOneWidget,
      );
    });

    testWidgets('la feuille : avancer le retour, puis annuler', (
      WidgetTester tester,
    ) async {
      final _Port port = _Port();
      await _monter(
        tester,
        page: const AbsencesPeriodePage(),
        overrides: <Override>[
          portAbsencesPeriodeProvider.overrideWithValue(port),
        ],
      );
      final f = t.absencePeriode.feuille;
      await _toucher(tester, find.byKey(const ValueKey<String>('absence-a-1')));
      expect(find.text(f.dejaConfiees), findsOneWidget);
      expect(find.text(f.annuler), findsOneWidget);
      expect(find.text(f.avancer), findsOneWidget);
      await tester.tap(find.byType(ChampDate).last);
      await _laisser(tester);
      await tester.tap(find.text('17').last);
      await _laisser(tester);
      await tester.tap(find.text('OK').last);
      await _laisser(tester);
      await _toucher(tester, find.text(f.avancer));
      expect(port.ecourtements.single.id, 'a-1');
      expect(port.ecourtements.single.retour, DateTime(2030, 1, 17));

      await _toucher(tester, find.byKey(const ValueKey<String>('absence-a-1')));
      await _toucher(tester, find.text(f.annuler));
      expect(port.annulations, <String>['a-1']);
    });

    testWidgets('320 px, texte a 200 % : rien ne deborde', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        page: const AbsencesPeriodePage(),
        taille: const Size(320, 2400),
        echelle: 2,
        overrides: <Override>[
          portAbsencesPeriodeProvider.overrideWithValue(_Port()),
        ],
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('direction', () {
    Widget section() => const Scaffold(
      body: SingleChildScrollView(child: SectionAbsencesAnnoncees()),
    );

    testWidgets('la Classe a confier, le nom de l enseignant', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        page: section(),
        overrides: <Override>[
          portAbsencesDirectionProvider.overrideWithValue(
            _Direction(<AbsencePeriode>[
              _periode(
                id: 'n',
                etat: EtatAbsencePeriode.terminee,
                enseignant: 'Enseignant A',
                nonRepris: const <ClasseNonReprise>[
                  ClasseNonReprise(groupeId: 'g', classe: 'An-Nour'),
                ],
              ),
              _periode(enseignant: 'Enseignant B'),
            ]),
          ),
        ],
      );
      final d = t.absencePeriode.direction;
      expect(find.text(d.section), findsOneWidget);
      expect(find.text('Enseignant A'), findsOneWidget);
      expect(find.text(d.nonRevenu), findsOneWidget);
      expect(
        find.textContaining(d.aConfierNom(classe: 'An-Nour')),
        findsOneWidget,
      );
    });

    testWidgets('rien sans absence', (WidgetTester tester) async {
      await _monter(
        tester,
        page: section(),
        overrides: <Override>[
          portAbsencesDirectionProvider.overrideWithValue(
            _Direction(const <AbsencePeriode>[]),
          ),
        ],
      );
      expect(find.text(t.absencePeriode.direction.section), findsNothing);
    });
  });

  group('notifications de la direction', () {
    String titre(String evenement, Map<String, dynamic> params) =>
        contenuNotificationPour(evenement, params).titre;

    test('annonce, retour avance, annulation : nommes et dates', () {
      final n = t.absencePeriode.notifications;
      expect(
        titre('absence_periode', <String, dynamic>{
          'geste': 'declaree',
          'enseignant': 'Enseignant A',
          'depart': '2030-01-14',
          'retour': '2030-01-20',
        }),
        'Enseignant A annonce une absence du 14 janvier 2030 au '
        '20 janvier 2030.',
      );
      expect(
        titre('absence_periode', <String, dynamic>{
          'geste': 'ecourtee',
          'enseignant': 'Enseignant A',
          'depart': '2030-01-14',
          'retour': '2030-01-17',
        }),
        'Enseignant A avance son retour au 17 janvier 2030.',
      );
      expect(
        titre('absence_periode', <String, dynamic>{'geste': 'annulee'}),
        n.annulee,
      );
    });

    test('non-retour : la meme alerte que A2, avec son motif', () {
      expect(
        titre('assiduite_classe_a_retirer', <String, dynamic>{
          'motif': 'non_retour',
          'enseignant': 'Enseignant A',
          'classe': 'An-Nour',
        }),
        "Enseignant A n'est pas revenu à la date annoncée\u00a0: la "
        'Classe An-Nour est à confier à un autre enseignant.',
      );
      expect(
        titre('assiduite_classe_a_retirer', <String, dynamic>{
          'enseignant': 'Enseignant A',
          'classe': 'An-Nour',
        }),
        t.guidePrime.notifications.classeARetirerNom(
          enseignant: 'Enseignant A',
          classe: 'An-Nour',
        ),
      );
    });

    test('en arabe, les noms sont isoles (U+2068, U+2069)', () async {
      await LocaleSettings.setLocale(AppLocale.ar);
      final String s = titre('absence_periode', <String, dynamic>{
        'geste': 'declaree',
        'enseignant': 'Enseignant A',
        'depart': '2030-01-14',
        'retour': '2030-01-20',
      });
      expect(s, contains('\u2068Enseignant A\u2069'));
    });
  });

  group('Captures ABSENCE-PERIODE', skip: sautSansCapture, () {
    // COHERENCE-VISUELLE (11/12/2026) : les vraies polices ; sans elles, le
    // texte etait rendu en blocs pleins (police de test).
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final AppLocale langue in <AppLocale>[
      AppLocale.fr,
      AppLocale.ar,
      AppLocale.en,
    ]) {
      for (final (Size taille, Brightness lum, String suffixe) cas
          in <(Size, Brightness, String)>[
            (const Size(390, 1500), Brightness.light, 'clair'),
            (const Size(1440, 1100), Brightness.dark, 'sombre'),
          ]) {
        final String base =
            '${langue.languageCode}_'
            '${cas.$1.width.toInt()}_${cas.$3}';
        testWidgets('enseignant_$base', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _monter(
            tester,
            page: const AbsencesPeriodePage(),
            taille: cas.$1,
            luminosite: cas.$2,
            overrides: <Override>[
              portAbsencesPeriodeProvider.overrideWithValue(
                _Port(
                  absences: <AbsencePeriode>[
                    _periode(),
                    _periode(id: 'a-2', etat: EtatAbsencePeriode.enCours),
                  ],
                ),
              ),
            ],
          );
          expect(tester.takeException(), isNull);
          debugPrint(
            'PNG ${await capturerVue(tester, 'absence_periode_enseignant_$base')}',
          );
        });
        testWidgets('direction_$base', (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _monter(
            tester,
            page: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: SectionAbsencesAnnoncees(),
              ),
            ),
            taille: cas.$1,
            luminosite: cas.$2,
            overrides: <Override>[
              portAbsencesDirectionProvider.overrideWithValue(
                _Direction(<AbsencePeriode>[
                  _periode(
                    id: 'n',
                    etat: EtatAbsencePeriode.terminee,
                    enseignant: 'Enseignant A',
                    nonRepris: const <ClasseNonReprise>[
                      ClasseNonReprise(groupeId: 'g', classe: 'An-Nour'),
                    ],
                  ),
                  _periode(
                    id: 'b',
                    etat: EtatAbsencePeriode.enCours,
                    enseignant: 'Enseignant B',
                  ),
                ]),
              ),
            ],
          );
          expect(tester.takeException(), isNull);
          debugPrint(
            'PNG ${await capturerVue(tester, 'absence_periode_direction_$base')}',
          );
        });
      }
    }
  });
}
