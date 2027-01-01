// « Ses eleves » : un fait au plus par eleve, la presence pendant le cours,
// jamais un fait suppose.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart'
    show GenreClasse;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/eleves_a_savoir.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/fiche_groupe/preparation_seance.dart'
    show PreparationSeance;
import 'package:rewayah_academy/features/journee/ses_eleves.dart';

final DateTime _maintenant = DateTime(2026, 12, 23, 12);

class _Lecture implements LectureElevesASavoir {
  const _Lecture(this.reponse);

  final FutureOr<ElevesASavoir> Function() reponse;

  @override
  Future<ElevesASavoir> lire(String seanceId) async => reponse();

  @override
  Future<bool> jeSuisEnSalle(String seanceId) async => false;
}

EleveASavoir _e(String prenom, [FaitEleve? fait]) =>
    EleveASavoir(id: 'id-$prenom', prenom: prenom, fait: fait);

final List<EleveASavoir> _trois = <EleveASavoir>[
  _e('Bilal', FaitEleve.absentDerniere),
  _e('Hatim', FaitEleve.aRenforcer),
  _e('Yanis', FaitEleve.nouveau),
];

PresenceParticipant _p(String prenom, EtatPresence etat, {DateTime? entre}) =>
    PresenceParticipant(
      profilId: 'id-$prenom',
      role: 'student',
      prenom: prenom,
      identifiantImmuable: prenom,
      etat: etat,
      consolide: false,
      entreLe: entre,
    );

Future<void> _monter(
  WidgetTester tester, {
  FutureOr<ElevesASavoir> Function()? reponse,
  List<PresenceParticipant>? presences,
  List<MembreSeance> roster = const <MembreSeance>[],
  bool enCours = false,
  bool retard = false,
  bool remplacement = false,
  GenreClasse? genre,
  PreparationSeance? preparation,
  double largeur = 390,
  double echelle = 1,
}) async {
  tester.view.physicalSize = Size(largeur, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (reponse != null)
          lectureElevesASavoirProvider.overrideWithValue(_Lecture(reponse)),
        rosterSeanceProvider.overrideWith((Ref _, String _) async => roster),
        presenceSeanceProvider.overrideWith(
          (Ref _, String _) =>
              Stream<List<PresenceParticipant>?>.value(presences),
        ),
        photoPersonneProvider.overrideWith((Ref _, String _) async => null),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          home: Scaffold(
            body: MediaQuery.withClampedTextScaling(
              minScaleFactor: echelle,
              maxScaleFactor: echelle,
              child: SingleChildScrollView(
                child: SesEleves(
                  cours: SeanceEnseignant(
                    id: 's1',
                    debut: _maintenant,
                    fin: _maintenant.add(const Duration(minutes: 90)),
                    statut: StatutSeance.planifiee,
                    nbParticipants: 3,
                    cahierDepose: false,
                    groupeId: 'g1',
                    groupeGenre: genre,
                  ),
                  enCours: enCours,
                  retard: retard,
                  remplacement: remplacement,
                  preparation: preparation,
                  maintenant: _maintenant,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  for (int i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

String _sansMarques(String s) => s.replaceAll(RegExp('[\u2066-\u2069]'), '');

void main() {
  setUpAll(() async {
    for (final AppLocale l in AppLocale.values) {
      await LocaleSettings.setLocale(l);
    }
  });
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  testWidgets('six eleves, le sixieme en retard : pendant le cours il passe '
      'devant et ne se replie jamais', (WidgetTester tester) async {
    final List<EleveASavoir> six = <EleveASavoir>[
      for (final String p in <String>['A', 'B', 'C', 'D', 'E', 'Zayd']) _e(p),
    ];
    await _monter(
      tester,
      reponse: () => ElevesASavoir(eleves: six),
      enCours: true,
      presences: <PresenceParticipant>[
        for (final EleveASavoir e in six)
          _p(
            e.prenom,
            e.prenom == 'Zayd' ? EtatPresence.enAttente : EtatPresence.presente,
          ),
      ],
    );
    expect(find.text('Zayd'), findsOneWidget);
    expect(find.text(t.presence.enAttente), findsOneWidget);
    // Celui qui se replie est en salle.
    expect(find.text('E'), findsNothing);
    expect(
      find.text(t.enseignant.journee.sesEleves.suite(n: 1)),
      findsOneWidget,
    );
  });

  testWidgets('une classe de femmes, en arabe : le verbe au feminin', (
    WidgetTester tester,
  ) async {
    LocaleSettings.setLocaleSync(AppLocale.ar);
    expect(
      _sansMarques(phraseVousAttendent(<String>['Aya'], elles: true)),
      endsWith('Aya تنتظرك.'),
    );
    expect(
      _sansMarques(phraseVousAttendent(<String>['Aya', 'Lina'], elles: true)),
      endsWith('تنتظرانك.'),
    );
    expect(
      _sansMarques(
        phraseVousAttendent(<String>['A', 'B', 'C', 'D'], elles: true),
      ),
      endsWith('4 طالبات ينتظرنك.'),
    );
  });
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  test('lit la reponse du serveur ; un code inconnu ne dit rien', () {
    final ElevesASavoir lu = ElevesASavoir.depuisJson(const <String, dynamic>{
      'remplacement': false,
      'reprise': <String, dynamic>{
        'page': 42,
        'vue_le': '2026-12-21T10:00:00Z',
        'sourate': 'Al-Baqara',
        'sourate_ar': 'البقرة',
      },
      'eleves': <Object?>[
        <String, dynamic>{'eleve_id': 'a', 'prenom': 'A', 'fait': 'nouveau'},
        <String, dynamic>{'eleve_id': 'b', 'prenom': 'B', 'fait': 'autre'},
      ],
    });
    expect(lu.reprise!.page, 42);
    expect(lu.eleves.map((EleveASavoir e) => e.fait), <FaitEleve?>[
      FaitEleve.nouveau,
      null,
    ]);
  });

  testWidgets('avant le cours : la page, puis un fait par eleve', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      reponse: () => ElevesASavoir(
        eleves: _trois,
        reprise: RepriseClasse(
          page: 42,
          vueLe: DateTime(2026, 12, 21, 10),
          sourate: 'Al-Baqara',
        ),
      ),
      preparation: const PreparationSeance(pageReprise: 42),
    );
    for (final String texte in <String>[
      'On reprend',
      'Page 42, Al-Baqara',
      'Vu lundi',
      'Absent la dernière fois',
      'À renforcer',
      'Nouveau dans la classe',
    ]) {
      expect(find.text(texte), findsOneWidget, reason: texte);
    }
  });

  testWidgets('tous ont prevenu : pas de cours, personne n attend, meme passe '
      'l heure ; le remplacant le lit aussi', (WidgetTester tester) async {
    for (final bool remplacement in <bool>[false, true]) {
      await _monter(
        tester,
        reponse: () => ElevesASavoir(
          eleves: <EleveASavoir>[_e('Amina', FaitEleve.absentPrevenu)],
          pasDeCours: true,
          remplacement: remplacement,
          reprise: const RepriseClasse(page: 42),
        ),
        enCours: true,
        retard: true,
        remplacement: remplacement,
        genre: GenreClasse.femmes,
        presences: <PresenceParticipant>[_p('Amina', EtatPresence.enAttente)],
      );
      expect(
        find.textContaining('Pas de cours\u00a0: élève absente, prévenue.'),
        findsOneWidget,
      );
      expect(find.text('Absente, prévenue'), findsOneWidget);
      expect(find.textContaining(t.absenceEleve.viendra), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('journee-vous-attendent')),
        findsNothing,
      );
      expect(find.text('On reprend'), findsNothing);
      expect(
        find.text(t.enseignant.journee.sesEleves.pasArrivee),
        findsNothing,
      );
    }
  });

  testWidgets('un eleve sur deux a prevenu : le cours a lieu', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      reponse: () => ElevesASavoir(
        eleves: <EleveASavoir>[
          _e('Bilal', FaitEleve.absentPrevenu),
          _e('Hatim'),
        ],
      ),
    );
    expect(find.text('Absent, prévenu'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('journee-pas-de-cours')),
      findsNothing,
    );
  });

  testWidgets('la page de l appareil prime : le jour d une autre page ne '
      's ecrit pas', (WidgetTester tester) async {
    await _monter(
      tester,
      reponse: () => ElevesASavoir(
        eleves: _trois,
        reprise: RepriseClasse(
          page: 42,
          vueLe: DateTime(2026, 12, 21),
          sourate: 'Al-Baqara',
        ),
      ),
      preparation: const PreparationSeance(pageReprise: 50),
    );
    expect(find.text('Page 50'), findsOneWidget);
    expect(find.textContaining('Vu '), findsNothing);
  });

  testWidgets('une classe de femmes : au feminin', (WidgetTester tester) async {
    await _monter(
      tester,
      genre: GenreClasse.femmes,
      reponse: () => ElevesASavoir(eleves: _trois),
    );
    expect(find.text('Absente la dernière fois'), findsOneWidget);
    expect(find.text('Nouvelle dans la classe'), findsOneWidget);
  });

  testWidgets('sept eleves : cinq, puis « Lire la suite » deplie sur place', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      reponse: () => ElevesASavoir(
        eleves: <EleveASavoir>[for (int i = 1; i <= 7; i++) _e('E$i')],
      ),
    );
    expect(find.text('E5'), findsOneWidget);
    expect(find.text('E6'), findsNothing);
    expect(find.text('Lire la suite\u00a0: 2 autres élèves'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('journee-eleves-suite')),
    );
    await tester.pump();
    expect(find.text('E7'), findsOneWidget);
  });

  testWidgets('en retard : qui attend, qui n est pas arrive ; inconnu ne dit '
      'rien', (WidgetTester tester) async {
    await _monter(
      tester,
      enCours: true,
      retard: true,
      reponse: () =>
          ElevesASavoir(eleves: <EleveASavoir>[..._trois, _e('Zayd')]),
      presences: <PresenceParticipant>[
        _p('Bilal', EtatPresence.presente, entre: _maintenant),
        _p('Hatim', EtatPresence.presente, entre: _maintenant),
        _p('Yanis', EtatPresence.enAttente),
        _p('Zayd', EtatPresence.sortie, entre: _maintenant),
      ],
    );
    expect(
      _sansMarques(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('journee-vous-attendent')),
            )
            .data!,
      ),
      'Votre cours a commencé. Bilal et Hatim vous attendent.',
    );
    expect(find.text('En salle'), findsNWidgets(2));
    expect(find.text('Pas encore arrivé'), findsOneWidget);
    // Pendant le cours, plus aucun fait d'avant.
    expect(find.text('À renforcer'), findsNothing);
  });

  testWidgets('presence illisible : ni « En salle » ni « Pas encore arrive »', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      enCours: true,
      retard: true,
      reponse: () => ElevesASavoir(eleves: _trois),
    );
    expect(find.text('Votre cours a commencé.'), findsOneWidget);
    expect(find.text('En salle'), findsNothing);
    expect(find.text('Pas encore arrivé'), findsNothing);
  });

  testWidgets('un remplacant : les prenoms seulement', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      remplacement: true,
      reponse: () => ElevesASavoir(
        remplacement: true,
        eleves: <EleveASavoir>[_e('Bilal'), _e('Hatim'), _e('Yanis')],
      ),
    );
    expect(
      find.byKey(const ValueKey<String>('journee-eleves-pile')),
      findsOneWidget,
    );
    expect(find.textContaining('dernière fois'), findsNothing);
  });

  testWidgets('les faits ne se lisent pas : les prenoms seuls', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      reponse: () => throw StateError('fonction absente'),
      roster: const <MembreSeance>[
        MembreSeance(studentId: 'b', identifiantImmuable: 'X', prenom: 'Bilal'),
      ],
    );
    expect(find.text('Bilal'), findsOneWidget);
    expect(find.textContaining('fois'), findsNothing);
  });

  testWidgets('rien ne se lit : le nombre d eleves, comme avant', (
    WidgetTester tester,
  ) async {
    await _monter(tester);
    expect(find.text(t.enseignant.journee.effectif(nombre: 3)), findsOneWidget);
  });

  for (final AppLocale langue in <AppLocale>[
    AppLocale.fr,
    AppLocale.ar,
    AppLocale.en,
  ]) {
    testWidgets('320 px, texte x2, ${langue.languageCode} : rien ne deborde', (
      WidgetTester tester,
    ) async {
      LocaleSettings.setLocaleSync(langue);
      await _monter(
        tester,
        largeur: 320,
        echelle: 2,
        enCours: true,
        reponse: () => ElevesASavoir(eleves: _trois),
        presences: <PresenceParticipant>[
          _p('Bilal', EtatPresence.presente, entre: _maintenant),
          _p('Hatim', EtatPresence.enAttente),
        ],
      );
      expect(tester.takeException(), isNull);
    });
  }
}
