// H13 « Paie juste, sans litige », PR 2 (directeur, 18/12/2026 : « il faut
// eviter aussi qu'il soit paye alors qu'il n'a pas bien enseigne ») : dans le
// releve d'un enseignant, la direction retient la paie d'une seance signalee
// (par une famille, un eleve ou elle-meme), sa paie seule attend ; et les
// trois notifications de l'examen (cloche et push, jamais de courriel).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_examens_paie.dart';
import 'package:rewayah_academy/core/comptable/modeles_comptable.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/dates_appareil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/comptable/paiements/retenue_seance_paie.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

import '../../../support/garde_interface.dart';
import '../../../support/harnais.dart';
import 'support_paiements.dart';

LigneCalcul _ligne(ExamenLigneReleve examen) => LigneCalcul(
  id: 's1',
  libelle: 'An-Nour',
  montant: const Montant(190, 'USD'),
  source: 'Séance',
  date: DateTime.utc(2026, 12, 2, 16),
  examen: examen,
);

class _Examens implements PortExamensPaie {
  _Examens({this.refus});

  final RefusExamenPaie? refus;
  final List<
    ({String seance, String enseignant, OrigineExamenPaie origine, String note})
  >
  retenues =
      <
        ({
          String seance,
          String enseignant,
          OrigineExamenPaie origine,
          String note,
        })
      >[];

  @override
  Future<void> retenirCours({
    required String seanceId,
    required String enseignantId,
    required OrigineExamenPaie origine,
    required String note,
  }) async {
    final RefusExamenPaie? r = refus;
    if (r != null) throw ExamenPaieRefuse(r);
    retenues.add((
      seance: seanceId,
      enseignant: enseignantId,
      origine: origine,
      note: note,
    ));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<Never>.error(const CapaciteIndisponible('TEST'));
}

Future<void> _monter(
  WidgetTester tester,
  LigneCalcul ligne, {
  _Examens? examens,
}) async {
  tester.view.physicalSize = const Size(390, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ExamenLigneReleveVue(ligne: ligne, enseignantId: 'p1'),
        ),
      ),
      surcharges: <Override>[
        portExamensPaieProvider.overrideWithValue(examens ?? _Examens()),
        ...surchargesCommunes(montantsAffiches: true),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _confirmer(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(FeuilleRetenueSeancePaie.cleConfirmer));
  await tester.tap(find.byKey(FeuilleRetenueSeancePaie.cleConfirmer));
  await tester.pumpAndSettle();
}

Future<void> _ecrireNote(WidgetTester tester, String texte) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(FeuilleRetenueSeancePaie.cleNote),
      matching: find.byType(EditableText),
    ),
    texte,
  );
  await tester.pump();
}

void main() {
  final r = t.paieExamen.releve;

  group('le releve', () {
    testWidgets('rien sans examen ni droit de retenir', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _ligne(const ExamenLigneReleve()));
      expect(find.byKey(ExamenLigneReleveVue.cleEtat('s1')), findsNothing);
      expect(find.byKey(ExamenLigneReleveVue.cleRetenir('s1')), findsNothing);
    });

    testWidgets('retenir : qui signale se choisit toujours, la note est '
        'obligatoire, puis le geste part au serveur', (
      WidgetTester tester,
    ) async {
      final _Examens examens = _Examens();
      await _monter(
        tester,
        _ligne(const ExamenLigneReleve(peutRetenir: true)),
        examens: examens,
      );
      expect(find.text(r.retenir), findsOneWidget);
      await tester.tap(find.byKey(ExamenLigneReleveVue.cleRetenir('s1')));
      await tester.pumpAndSettle();
      verifierUnSeulBoutonPlein(tester);

      // Rien de choisi, rien d'ecrit : deux phrases, aucun envoi.
      await _confirmer(tester);
      expect(
        find.byKey(FeuilleRetenueSeancePaie.cleErreurOrigine),
        findsOneWidget,
      );
      expect(
        find.byKey(FeuilleRetenueSeancePaie.cleErreurNote),
        findsOneWidget,
      );
      expect(examens.retenues, isEmpty);

      await tester.ensureVisible(find.text(r.origineFamille));
      await tester.tap(find.text(r.origineFamille));
      await tester.pump();
      await _ecrireNote(
        tester,
        'La mère dit que la séance a duré dix minutes.',
      );
      await _confirmer(tester);
      expect(examens.retenues, hasLength(1));
      final retenue = examens.retenues.single;
      expect(retenue.seance, 's1');
      expect(retenue.enseignant, 'p1');
      expect(retenue.origine, OrigineExamenPaie.famille);
      expect(retenue.note, 'La mère dit que la séance a duré dix minutes.');
      expect(find.byKey(FeuilleRetenueSeancePaie.cleConfirmer), findsNothing);
    });

    testWidgets('un mois deja verse : la phrase dit pourquoi et quoi faire', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _ligne(const ExamenLigneReleve(peutRetenir: true)),
        examens: _Examens(refus: RefusExamenPaie.moisDejaVerse),
      );
      await tester.tap(find.byKey(ExamenLigneReleveVue.cleRetenir('s1')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(r.origineDirection));
      await tester.tap(find.text(r.origineDirection));
      await tester.pump();
      await _ecrireNote(tester, 'La séance a fini vingt minutes plus tôt.');
      await _confirmer(tester);
      expect(find.text(r.erreurMoisVerse), findsOneWidget);
      expect(
        find.text('La séance a fini vingt minutes plus tôt.'),
        findsOneWidget,
      );
    });

    testWidgets('une seance retenue dit qui l a signalee et quand ; '
        'plus de lien pour retenir', (WidgetTester tester) async {
      final DateTime le = DateTime.utc(2026, 12, 4, 9);
      await _monter(
        tester,
        _ligne(
          ExamenLigneReleve(
            signalement: SuiviExamenPaie(
              statut: StatutExamenPaie.ouvert,
              ouvertLe: le,
              origine: OrigineExamenPaie.famille,
              ouvertPar: 'Direction Demo',
            ),
          ),
        ),
      );
      expect(
        find.text(
          r.retenueFamille(par: 'Direction Demo', date: dateHeureDuGeste(le)),
        ),
        findsOneWidget,
      );
      expect(find.byKey(ExamenLigneReleveVue.cleRetenir('s1')), findsNothing);
    });
  });

  group('les notifications de l examen', () {
    final n = t.paieExamen.notifications;

    test('la direction : qui conteste et quelle classe, jamais la phrase', () {
      final NotificationContenu c = contenuNotificationPour(
        'paie_contestation_deposee',
        const <String, dynamic>{
          'enseignant': 'Enseignant Demo',
          'classe': 'An-Nour',
          'phrase': 'ne doit jamais sortir',
        },
      );
      expect(
        <String?>[c.titre, c.texte].join(' '),
        contains(
          n.contestation(enseignant: 'Enseignant Demo', classe: 'An-Nour'),
        ),
      );
      expect(
        <String?>[c.titre, c.texte].join(' '),
        isNot(contains('ne doit jamais sortir')),
      );
      final NotificationContenu sansNom = contenuNotificationPour(
        'paie_contestation_deposee',
        const <String, dynamic>{},
      );
      expect(
        <String?>[sansNom.titre, sansNom.texte].join(' '),
        contains(n.contestationSansNom),
      );
    });

    test('l enseignant : la seance retenue, puis la decision', () {
      String tout(NotificationContenu c) =>
          <String?>[c.titre, c.texte].join(' ');
      expect(
        tout(
          contenuNotificationPour('paie_cours_retenu', const <String, dynamic>{
            'classe': 'An-Nour',
            'portee': 'soi',
          }),
        ),
        contains(n.retenue(classe: 'An-Nour')),
      );
      expect(
        tout(
          contenuNotificationPour(
            'paie_cours_retenu',
            const <String, dynamic>{},
          ),
        ),
        contains(n.retenueSansClasse),
      );
      expect(
        tout(
          contenuNotificationPour('paie_examen_decide', const <String, dynamic>{
            'classe': 'An-Nour',
            'portee': 'soi',
          }),
        ),
        contains(n.decide(classe: 'An-Nour')),
      );
    });

    test('les trois evenements sont connus et menent a leur page', () {
      expect(
        evenementsNotificationConnus,
        containsAll(<String>[
          'paie_contestation_deposee',
          'paie_cours_retenu',
          'paie_examen_decide',
        ]),
      );
      expect(destinationNotificationAutorisee('/admin/finance/paie'), isTrue);
      expect(destinationNotificationAutorisee('/enseignant/revenus'), isTrue);
    });
  });
}
