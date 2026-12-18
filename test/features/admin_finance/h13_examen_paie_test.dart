// H13 « Paie juste, sans litige », PR 2 (directeur, 18/12/2026 : « Il faut
// eviter que le prof se plaigne qu'il a enseigne, mais qu'il n'a pas ete
// paye. Ou bien, il faut eviter aussi qu'il soit paye alors qu'il n'a pas bien
// enseigne ») : la contestation d'un enseignant et le signalement d'une
// seance dans la file « Seances a decider », la decision de la direction, et
// la lecture des examens rendus par le serveur.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/examens_paie_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_examens_paie.dart';
import 'package:rewayah_academy/core/capacites/port_reglages_paie.dart';
import 'package:rewayah_academy/core/capacites/port_revenus_enseignant.dart';
import 'package:rewayah_academy/core/capacites/reglages_paie_supabase.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/features/admin_finance/examen_paie_decision.dart';
import 'package:rewayah_academy/features/admin_finance/seances_paie_a_decider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../support/garde_interface.dart';
import '../../support/harnais.dart';
import '../comptable/paiements/support_paiements.dart';

Montant _usd(int mineur) => Montant(mineur, 'USD');

/// Une seance deja payee (190) que l'enseignant conteste : il dit avoir
/// enseigne plus longtemps ; la salle a mesure 12 minutes.
ExamenPaie _contestation({StatutExamenPaie statut = StatutExamenPaie.ouvert}) =>
    ExamenPaie(
      id: 'x1',
      nature: NatureExamenPaie.contestation,
      origine: OrigineExamenPaie.enseignant,
      enseignantId: 'p1',
      enseignant: 'Enseignant Demo',
      phrase: "J'ai enseigné toute la séance, la salle s'est coupée.",
      ouvertLe: DateTime.utc(2026, 12, 3, 9),
      ouvertPar: 'Enseignant Demo',
      statut: statut,
      devise: 'USD',
      montantActuel: _usd(190),
      minutesMesurees: 12,
      presences: <PassageSalle>[
        PassageSalle(entree: true, le: DateTime.utc(2026, 12, 2, 16, 2)),
        PassageSalle(entree: false, le: DateTime.utc(2026, 12, 2, 16, 14)),
      ],
    );

/// Une seance signalee par une famille : la paie de l'enseignant attend.
ExamenPaie _signalement() => ExamenPaie(
  id: 'x2',
  nature: NatureExamenPaie.signalement,
  origine: OrigineExamenPaie.famille,
  enseignantId: 'p2',
  enseignant: 'Enseignante Demo',
  phrase: 'La mère dit que la séance a duré dix minutes.',
  ouvertLe: DateTime.utc(2026, 12, 4, 9),
  ouvertPar: 'Direction Demo',
  statut: StatutExamenPaie.ouvert,
  devise: 'USD',
  montantActuel: _usd(250),
  minutesMesurees: 0,
);

SeancePaie _seance(String id, List<ExamenPaie> examens) => SeancePaie(
  seanceId: id,
  debut: DateTime.utc(2026, 12, 2, 16),
  etat: EtatSeancePaie.payee,
  devise: 'USD',
  classe: 'An-Nour',
  enseignant: 'Enseignant Demo',
  montant: _usd(190),
  payeeLe: DateTime.utc(2026, 12, 2, 18),
  montantMax: _usd(10000),
  examens: examens,
);

class _File implements PortReglagesPaie {
  _File(this.seances, {this.peutDecider = true});

  final List<SeancePaie> seances;
  final bool peutDecider;

  @override
  Future<SeancesPaieADecider> seancesADecider() async => SeancesPaieADecider(
    peutDecider: peutDecider,
    seances: List<SeancePaie>.of(seances),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<Never>.error(const CapaciteIndisponible('TEST'));
}

class _Examens implements PortExamensPaie {
  _Examens(this.file, {this.refus});

  final _File file;
  final RefusExamenPaie? refus;
  final List<({String id, int? mineur, String phrase})> decisions =
      <({String id, int? mineur, String phrase})>[];

  @override
  Future<SeancePaie> decider({
    required String examenId,
    required int? montantMineur,
    required String phrase,
  }) async {
    final RefusExamenPaie? r = refus;
    if (r != null) throw ExamenPaieRefuse(r);
    decisions.add((id: examenId, mineur: montantMineur, phrase: phrase));
    final SeancePaie s = file.seances.firstWhere(
      (SeancePaie x) => x.examens.any((ExamenPaie e) => e.id == examenId),
    );
    file.seances.remove(s);
    final ExamenPaie e = s.examens.first;
    return _seance(s.seanceId, <ExamenPaie>[
      ExamenPaie(
        id: e.id,
        nature: e.nature,
        origine: e.origine,
        enseignantId: e.enseignantId,
        enseignant: e.enseignant,
        phrase: e.phrase,
        ouvertLe: e.ouvertLe,
        ouvertPar: e.ouvertPar,
        statut: montantMineur == null
            ? StatutExamenPaie.maintenu
            : StatutExamenPaie.montantFixe,
        devise: 'USD',
        decision: DecisionExamenPaie(
          statut: montantMineur == null
              ? StatutExamenPaie.maintenu
              : StatutExamenPaie.montantFixe,
          phrase: phrase,
          le: DateTime.utc(2026, 12, 18, 9, 30),
          par: 'Direction Demo',
          avant: _usd(190),
          montant: montantMineur == null ? null : _usd(montantMineur),
        ),
      ),
    ]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<Never>.error(const CapaciteIndisponible('TEST'));
}

Future<void> _monter(WidgetTester tester, _File file, _Examens examens) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      const Scaffold(
        body: SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: BlocSeancesPaieADecider(),
        ),
      ),
      surcharges: <Override>[
        portReglagesPaieProvider.overrideWithValue(file),
        portExamensPaieProvider.overrideWithValue(examens),
        ...surchargesCommunes(montantsAffiches: true),
      ],
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(BlocSeancesPaieADecider.cleOuvrir));
  await tester.pumpAndSettle();
}

Future<void> _ecrire(WidgetTester tester, Key cle, String texte) async {
  await tester.enterText(
    find.descendant(of: find.byKey(cle), matching: find.byType(EditableText)),
    texte,
  );
  await tester.pump();
}

Future<void> _confirmer(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(VueDecisionExamenPaie.cleConfirmer));
  await tester.tap(find.byKey(VueDecisionExamenPaie.cleConfirmer));
  await tester.pumpAndSettle();
}

void main() {
  final r = t.paieExamen.direction;

  group('la file', () {
    testWidgets('une contestation : qui, sa phrase, la paie, la presence '
        'mesuree, chaque entree et sortie, et « Examiner »', (
      WidgetTester tester,
    ) async {
      final _File file = _File(<SeancePaie>[
        _seance('s1', <ExamenPaie>[_contestation()]),
      ]);
      await _monter(tester, file, _Examens(file));
      expect(find.text(ouvertureExamenPaie(_contestation())), findsOneWidget);
      expect(
        ouvertureExamenPaie(_contestation()),
        startsWith('Enseignant Demo conteste la paie de cette séance'),
      );
      expect(
        find.textContaining("J'ai enseigné toute la séance"),
        findsOneWidget,
      );
      expect(
        find.text(
          r.montantActuel(
            enseignant: 'Enseignant Demo',
            montant: formaterMontant(_usd(190)),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text(r.minutes(enseignant: 'Enseignant Demo', minutes: 12)),
        findsOneWidget,
      );
      final Text passages = tester.widget<Text>(
        find.byKey(const ValueKey<String>('seance-paie-passages-x1')),
      );
      expect(
        passages.data,
        contains(
          r.entree(heure: heureChezMoi(DateTime.utc(2026, 12, 2, 16, 2))),
        ),
      );
      expect(
        passages.data,
        contains(
          r.sortie(heure: heureChezMoi(DateTime.utc(2026, 12, 2, 16, 14))),
        ),
      );
      expect(find.byKey(ExamensSeancePaie.cleExaminer('x1')), findsOneWidget);
      expect(find.text(r.examinerContestation), findsOneWidget);
      verifierUnSeulBoutonPlein(tester, maximum: 0);
    });

    testWidgets('la comptabilite lit l examen, sans geste', (
      WidgetTester tester,
    ) async {
      final _File file = _File(<SeancePaie>[
        _seance('s1', <ExamenPaie>[_contestation()]),
      ], peutDecider: false);
      await _monter(tester, file, _Examens(file));
      expect(find.text(ouvertureExamenPaie(_contestation())), findsOneWidget);
      expect(find.byKey(ExamensSeancePaie.cleExaminer('x1')), findsNothing);
    });

    testWidgets('un signalement : la famille, qui l a note, la note de la '
        'direction, « Examiner le signalement »', (WidgetTester tester) async {
      final _File file = _File(<SeancePaie>[
        _seance('s2', <ExamenPaie>[_signalement()]),
      ]);
      await _monter(tester, file, _Examens(file));
      expect(
        ouvertureExamenPaie(_signalement()),
        startsWith('Séance signalée par une famille, notée par Direction Demo'),
      );
      expect(find.textContaining('La mère dit'), findsOneWidget);
      expect(
        find.text(r.sansMinutes(enseignant: 'Enseignante Demo')),
        findsOneWidget,
      );
      expect(find.text(r.examinerSignalement), findsOneWidget);
    });
  });

  group('la decision', () {
    testWidgets('une phrase est exigee ; sans montant, le verbe garde le '
        'montant ; puis la decision s ecrit sur la seance', (
      WidgetTester tester,
    ) async {
      final _File file = _File(<SeancePaie>[
        _seance('s1', <ExamenPaie>[_contestation()]),
      ]);
      final _Examens port = _Examens(file);
      await _monter(tester, file, port);
      await tester.tap(find.byKey(ExamensSeancePaie.cleExaminer('x1')));
      await tester.pumpAndSettle();
      verifierUnSeulBoutonPlein(tester);
      expect(find.text(r.maintenir), findsOneWidget);
      await _confirmer(tester);
      expect(find.byKey(VueDecisionExamenPaie.cleErreurPhrase), findsOneWidget);
      expect(port.decisions, isEmpty);
      await _ecrire(
        tester,
        VueDecisionExamenPaie.clePhrase,
        'La salle a mesuré 12 minutes de présence.',
      );
      await _confirmer(tester);
      expect(port.decisions, hasLength(1));
      expect(port.decisions.single.id, 'x1');
      expect(port.decisions.single.mineur, isNull);
      // De retour a la liste, la decision reste ecrite sur la seance.
      expect(find.byKey(VueDecisionExamenPaie.cleConfirmer), findsNothing);
      final ExamenPaie decide = ExamenPaie(
        id: 'x1',
        nature: NatureExamenPaie.contestation,
        origine: OrigineExamenPaie.enseignant,
        enseignantId: 'p1',
        phrase: 'x',
        ouvertLe: DateTime.utc(2026, 12, 3, 9),
        statut: StatutExamenPaie.maintenu,
        decision: DecisionExamenPaie(
          statut: StatutExamenPaie.maintenu,
          phrase: 'La salle a mesuré 12 minutes de présence.',
          le: DateTime.utc(2026, 12, 18, 9, 30),
          par: 'Direction Demo',
        ),
      );
      expect(find.byKey(ExamensSeancePaie.cleVerite('x1')), findsOneWidget);
      expect(
        find.textContaining(veriteExamenPaie(decide)!.substring(0, 30)),
        findsOneWidget,
      );
      expect(find.byKey(ExamensSeancePaie.cleExaminer('x1')), findsNothing);
    });

    testWidgets('0 est un montant : le verbe dit le montant fixe ; au-dessus '
        'du plafond, rien ne part', (WidgetTester tester) async {
      final _File file = _File(<SeancePaie>[
        _seance('s2', <ExamenPaie>[_signalement()]),
      ]);
      final _Examens port = _Examens(file);
      await _monter(tester, file, port);
      await tester.tap(find.byKey(ExamensSeancePaie.cleExaminer('x2')));
      await tester.pumpAndSettle();
      expect(find.text(r.lever), findsOneWidget);
      await _ecrire(tester, VueDecisionExamenPaie.cleMontant, '200');
      expect(
        find.text(r.fixer(montant: formaterMontant(_usd(20000)))),
        findsOneWidget,
      );
      await _ecrire(
        tester,
        VueDecisionExamenPaie.clePhrase,
        'La séance n’a pas eu lieu.',
      );
      await _confirmer(tester);
      expect(port.decisions, isEmpty);
      expect(
        find.text(
          t.admin.finance.seancesPaie.erreurPlafond(
            max: formaterMontant(_usd(10000)),
          ),
        ),
        findsOneWidget,
      );
      await _ecrire(tester, VueDecisionExamenPaie.cleMontant, '0');
      expect(
        find.text(r.fixer(montant: formaterMontant(_usd(0)))),
        findsOneWidget,
      );
      await _confirmer(tester);
      expect(port.decisions.single.mineur, 0);
    });

    testWidgets('un refus du serveur se dit, la saisie reste', (
      WidgetTester tester,
    ) async {
      final _File file = _File(<SeancePaie>[
        _seance('s1', <ExamenPaie>[_contestation()]),
      ]);
      await _monter(
        tester,
        file,
        _Examens(file, refus: RefusExamenPaie.calculImpossible),
      );
      await tester.tap(find.byKey(ExamensSeancePaie.cleExaminer('x1')));
      await tester.pumpAndSettle();
      await _ecrire(
        tester,
        VueDecisionExamenPaie.clePhrase,
        'Montant gardé après relecture.',
      );
      await _confirmer(tester);
      expect(find.text(r.erreurCalcul), findsOneWidget);
      expect(find.text('Montant gardé après relecture.'), findsOneWidget);
    });
  });

  group('la lecture du serveur', () {
    test('les examens de la file, la ligne du releve, la seance de '
        'l enseignant', () {
      final List<ExamenPaie> examens = ExamensPaieSupabase.decoderExamens(
        <Object?>[
          <String, Object?>{
            'id': 'x1',
            'nature': 'contestation',
            'origine': 'enseignant',
            'enseignant': <String, Object?>{'id': 'p1', 'nom': 'Enseignant A'},
            'phrase': 'Une phrase de dix caracteres.',
            'ouvertLe': '2026-12-03T09:00:00+00:00',
            'ouvertPar': 'Enseignant A',
            'statut': 'montant_fixe',
            'devise': 'USD',
            'montantActuel': null,
            'minutesMesurees': 12,
            'presences': <Object?>[
              <String, Object?>{
                'type': 'joined',
                'le': '2026-12-02T16:02:00+00:00',
              },
              <String, Object?>{
                'type': 'left',
                'le': '2026-12-02T16:14:00+00:00',
              },
            ],
            'decision': <String, Object?>{
              'statut': 'montant_fixe',
              'phrase': 'Fixe apres relecture.',
              'le': '2026-12-18T09:30:00+00:00',
              'par': 'Direction A',
              'avant': <String, Object?>{'mineur': 190, 'devise': 'USD'},
              'montant': <String, Object?>{'mineur': 0, 'devise': 'USD'},
            },
          },
        ],
      );
      final ExamenPaie e = examens.single;
      expect(e.nature, NatureExamenPaie.contestation);
      expect(e.statut, StatutExamenPaie.montantFixe);
      expect(e.enseignant, 'Enseignant A');
      expect(e.minutesMesurees, 12);
      expect(e.presences.map((PassageSalle p) => p.entree), <bool>[
        true,
        false,
      ]);
      expect(e.decision!.montant!.mineur, 0);
      expect(e.decision!.par, 'Direction A');

      final ExamenLigneReleve? releve = ExamensPaieSupabase.decoderReleve(
        <String, Object?>{
          'peutRetenir': false,
          'signalement': <String, Object?>{
            'statut': 'ouvert',
            'origine': 'eleve',
            'ouvertLe': '2026-12-04T09:00:00+00:00',
            'ouvertPar': 'Direction A',
            'decision': null,
          },
          'contestation': null,
        },
      );
      expect(releve!.peutRetenir, isFalse);
      expect(releve.signalement!.origine, OrigineExamenPaie.eleve);
      expect(releve.contestation, isNull);

      final ExamenSeanceEnseignant? ens = ExamensPaieSupabase.decoderEnseignant(
        <String, Object?>{
          'peutContester': true,
          'contesterJusquAu': '2027-01-30',
          'contestation': null,
          'signalement': null,
        },
      );
      expect(ens!.peutContester, isTrue);
      expect(ens.contesterJusquAu, DateTime(2027, 1, 30));
      // Un serveur d'avant le lot : rien.
      expect(ExamensPaieSupabase.decoderEnseignant(null), isNull);
      expect(ExamensPaieSupabase.decoderExamens(null), isEmpty);
    });

    test('la seance de la file lit ses examens', () {
      final SeancePaie s = ReglagesPaieSupabase.decoderSeance(<String, Object?>{
        'seanceId': 's1',
        'debut': '2026-12-02T16:00:00+00:00',
        'etat': 'payee',
        'devise': 'USD',
        'enseignantMinutes': 12,
        'elevesPresents': 1,
        'elevesInscrits': 1,
        'examens': <Object?>[
          <String, Object?>{
            'id': 'x1',
            'nature': 'signalement',
            'origine': 'famille',
            'enseignant': <String, Object?>{'id': 'p1', 'nom': null},
            'phrase': 'Une note de la direction.',
            'ouvertLe': '2026-12-03T09:00:00+00:00',
            'statut': 'ouvert',
            'presences': <Object?>[],
          },
        ],
      });
      expect(s.examens.single.origine, OrigineExamenPaie.famille);
      expect(s.examenOuvert, isTrue);
    });

    test('chaque refus du serveur a sa cause', () {
      final Map<String, RefusExamenPaie> attendus = <String, RefusExamenPaie>{
        'phrase_requise : x': RefusExamenPaie.phrase,
        'cours_introuvable : x': RefusExamenPaie.coursIntrouvable,
        'deja_contestee : x': RefusExamenPaie.dejaContestee,
        'cours_en_file : x': RefusExamenPaie.coursEnFile,
        'contestation_close : x': RefusExamenPaie.contestationClose,
        'mois_deja_verse : x': RefusExamenPaie.moisDejaVerse,
        'deja_signale : x': RefusExamenPaie.dejaSignale,
        'examen_deja_decide : x': RefusExamenPaie.dejaDecide,
        'examen_introuvable': RefusExamenPaie.dejaDecide,
        'politique_absente': RefusExamenPaie.calculImpossible,
        'taux_change_absent : x': RefusExamenPaie.calculImpossible,
        'montant_invalide': RefusExamenPaie.montant,
      };
      attendus.forEach((String message, RefusExamenPaie raison) {
        expect(ExamensPaieSupabase.refusDe(message), raison, reason: message);
      });
    });

    test(
      'un refus de valeur devient un refus, un refus de droit remonte',
      () async {
        final ExamensPaieSupabase valeur = ExamensPaieSupabase.avecAppel(
          (String fonction, Map<String, dynamic>? params) async =>
              throw const PostgrestException(
                message: 'deja_contestee : ce cours est deja conteste',
                code: '22023',
              ),
        );
        await expectLater(
          valeur.contester(seanceId: 's1', phrase: 'Une phrase assez longue.'),
          throwsA(
            isA<ExamenPaieRefuse>().having(
              (ExamenPaieRefuse e) => e.raison,
              'raison',
              RefusExamenPaie.dejaContestee,
            ),
          ),
        );
        final ExamensPaieSupabase droit = ExamensPaieSupabase.avecAppel(
          (String fonction, Map<String, dynamic>? params) async =>
              throw const PostgrestException(message: 'aal2', code: '42501'),
        );
        await expectLater(
          droit.decider(examenId: 'x1', montantMineur: null, phrase: 'Gardé.'),
          throwsA(isA<PostgrestException>()),
        );
      },
    );

    test('le montant d une decision : vide garde, 0 est lu, le reste comme '
        'un montant', () {
      expect(montantDecisionExamen('', 'USD'), (mineur: null, lisible: true));
      expect(montantDecisionExamen('0', 'USD'), (mineur: 0, lisible: true));
      expect(montantDecisionExamen('0,00', 'USD'), (mineur: 0, lisible: true));
      expect(montantDecisionExamen('7,50', 'USD'), (
        mineur: 750,
        lisible: true,
      ));
      expect(montantDecisionExamen('abc', 'USD').lisible, isFalse);
    });
  });

  test('« Mes revenus » sait dire une seance signalee', () {
    expect(AttenteVersement.values, contains(AttenteVersement.signalee));
  });
}
