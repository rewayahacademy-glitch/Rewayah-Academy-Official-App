// H16-TER (19/12/2026) : la somme qui manquait a la tresorerie libre pour
// rembourser une famille, dans « Seances a decider », et son seul geste,
// « J'ai remis la somme », qui ecrit l'apport dans la tresorerie libre (le
// serveur) ; l'avis de la direction (cloche et push).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_reglages_paie.dart';
import 'package:rewayah_academy/core/capacites/reglages_paie_supabase.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/admin_finance/seances_paie_a_decider.dart';
import 'package:rewayah_academy/features/admin_finance/somme_a_remettre.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../support/garde_interface.dart';
import '../../support/harnais.dart';
import '../comptable/paiements/support_paiements.dart';

Montant _usd(int mineur) => Montant(mineur, 'USD');

/// Un remboursement de 12 $ : il manquait 7 $ a la tresorerie libre.
SommeARemettre _manque({String? famille = 'Famille-Un'}) => SommeARemettre(
  id: 41,
  remboursement: _usd(1200),
  manque: _usd(700),
  le: DateTime.utc(2026, 12, 19, 9, 15),
  famille: famille,
);

/// Une seconde somme, plus recente, sans famille connue.
SommeARemettre _manqueSansFamille() => SommeARemettre(
  id: 42,
  remboursement: _usd(300),
  manque: _usd(300),
  le: DateTime.utc(2026, 12, 19, 10),
);

/// La meme somme, telle que le serveur la rend apres le geste ; `deja` quand
/// elle etait deja remise avant cet appui.
SommeARemettre _remise(SommeARemettre m, {bool deja = false}) => SommeARemettre(
  id: m.id,
  remboursement: m.remboursement,
  manque: m.manque,
  le: m.le,
  famille: m.famille,
  remise: true,
  remisePar: 'Direction Demo',
  remiseLe: DateTime.utc(2026, 12, 19, 11, 30),
  deja: deja,
);

/// Une seance dont la paie attend : la liste garde ses seances.
SeancePaie _seance() => SeancePaie(
  seanceId: 's1',
  debut: DateTime.utc(2026, 12, 16, 16),
  etat: EtatSeancePaie.enFile,
  devise: 'USD',
  classe: 'An-Nour',
  enseignant: 'Enseignante Demo',
  cause: CauseSeancePaie.dureeNonMesuree,
  geste: GesteSeancePaie.reprendre,
);

class _Port implements PortReglagesPaie {
  _Port({
    this.peutDecider = true,
    List<SommeARemettre>? manques,
    List<SeancePaie>? seances,
  }) : manques = manques ?? <SommeARemettre>[_manque()],
       seances = seances ?? <SeancePaie>[];

  final bool peutDecider;
  final List<SommeARemettre> manques;
  final List<SeancePaie> seances;

  /// Les gestes recus : la ligne et la cle.
  final List<({int ligne, String cle})> gestes = <({int ligne, String cle})>[];

  /// Ce que le serveur fait du prochain geste : une erreur, ou attendre.
  final List<Exception> erreurs = <Exception>[];
  Completer<void>? attente;

  /// Vrai quand une autre personne de la direction a deja remis la somme :
  /// le serveur repond « deja », sans rien ecrire.
  bool deja = false;

  @override
  Future<SeancesPaieADecider> seancesADecider() async => SeancesPaieADecider(
    peutDecider: peutDecider,
    seances: List<SeancePaie>.of(seances),
    manques: List<SommeARemettre>.of(manques),
  );

  @override
  Future<SommeARemettre> remettreSomme({
    required int ligne,
    required String cle,
  }) async {
    gestes.add((ligne: ligne, cle: cle));
    if (attente case final Completer<void> c) await c.future;
    if (erreurs.isNotEmpty) throw erreurs.removeAt(0);
    final SommeARemettre m = manques.firstWhere(
      (SommeARemettre x) => x.id == ligne,
    );
    manques.remove(m);
    return _remise(m, deja: deja);
  }

  @override
  Future<SeancePaie> reprendreSeance(String seanceId) =>
      throw UnimplementedError();

  @override
  Future<SeancePaie> fixerMontantSeance({
    required String seanceId,
    required int montantMineur,
    required String motif,
  }) => throw UnimplementedError();

  @override
  Future<SeancePaie> retenirDureeSeance(String seanceId) =>
      throw UnimplementedError();

  @override
  Future<ReglagesPaie> lire() =>
      Future<ReglagesPaie>.error(const CapaciteIndisponible('REGLAGES-PAIE'));

  @override
  Future<void> fixerMinimumRemplacement({
    required int montantMineur,
    required DateTime mois,
  }) => Future<void>.error(const CapaciteIndisponible('REGLAGES-PAIE'));

  @override
  Future<ReglagesPointSeance> lirePointSeance() =>
      Future<ReglagesPointSeance>.error(
        const CapaciteIndisponible('REGLAGES-PAIE'),
      );

  @override
  Future<ReglagesPointSeance> fixerPointSeance(ReglagesPointSeance r) =>
      Future<ReglagesPointSeance>.error(
        const CapaciteIndisponible('REGLAGES-PAIE'),
      );
}

Future<void> _monter(WidgetTester tester, _Port port) async {
  tester.view.physicalSize = const Size(390, 1600);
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
        portReglagesPaieProvider.overrideWithValue(port),
        ...surchargesCommunes(montantsAffiches: true),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _ouvrir(WidgetTester tester) async {
  await tester.tap(find.byKey(BlocSeancesPaieADecider.cleOuvrir));
  await tester.pumpAndSettle();
}

Future<void> _ouvrirGeste(WidgetTester tester, int id) async {
  await tester.tap(find.byKey(LigneSommeARemettre.cleGeste(id)));
  await tester.pumpAndSettle();
}

void main() {
  final r = t.admin.finance.seancesPaie;
  final m = r.manque;

  group('le bloc', () {
    testWidgets('une somme a remettre, sans seance : le bloc le dit', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _Port());
      expect(find.byKey(BlocSeancesPaieADecider.cle), findsOneWidget);
      expect(find.text(m.resume(n: 1)), findsOneWidget);
      expect(find.text(r.resume(n: 0)), findsNothing);
      expect(find.text(m.voir), findsOneWidget);
      verifierUnSeulBoutonPlein(tester, maximum: 0);
    });

    testWidgets('des sommes et des seances : les deux nombres, puis decider', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Port(
          manques: <SommeARemettre>[_manque(), _manqueSansFamille()],
          seances: <SeancePaie>[_seance()],
        ),
      );
      expect(find.text(m.resume(n: 2)), findsOneWidget);
      expect(find.text(r.resume(n: 1)), findsOneWidget);
      expect(find.text(r.decider), findsOneWidget);
    });

    testWidgets('rien n attend : le bloc n est pas rendu', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _Port(manques: <SommeARemettre>[]));
      expect(find.byKey(BlocSeancesPaieADecider.cle), findsNothing);
    });
  });

  group('la liste', () {
    testWidgets('la ligne dit le remboursement, la famille, le jour, ce qui '
        'manquait ; « J ai remis la somme » ; elle passe avant les seances', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Port(
          manques: <SommeARemettre>[_manque(), _manqueSansFamille()],
          seances: <SeancePaie>[_seance()],
        ),
      );
      await _ouvrir(tester);
      expect(find.text(m.intro), findsOneWidget);
      expect(find.text(r.intro), findsOneWidget);
      expect(
        find.text(m.titre(manque: formaterMontant(_usd(700)))),
        findsOneWidget,
      );
      expect(find.text(phraseSommeARemettre(_manque())), findsOneWidget);
      expect(phraseSommeARemettre(_manque()), contains('Famille-Un'));
      expect(
        phraseSommeARemettre(_manque()),
        contains(formaterMontant(_usd(1200))),
      );
      expect(
        phraseSommeARemettre(_manqueSansFamille()),
        '${m.phraseSansFamille(remboursement: formaterMontant(_usd(300)), date: quandSeancePaie(DateTime.utc(2026, 12, 19, 10)), manque: formaterMontant(_usd(300)))} '
        '${m.aRemettre}',
      );
      expect(find.byKey(LigneSommeARemettre.cleGeste(41)), findsOneWidget);
      expect(find.byKey(LigneSommeARemettre.cleGeste(42)), findsOneWidget);
      expect(find.text(m.geste), findsNWidgets(2));
      // Les sommes d'abord, de la plus ancienne a la plus recente, puis les
      // seances.
      final double y41 = tester
          .getTopLeft(find.byKey(LigneSommeARemettre.cle(41)))
          .dy;
      final double y42 = tester
          .getTopLeft(find.byKey(LigneSommeARemettre.cle(42)))
          .dy;
      final double ySeance = tester
          .getTopLeft(find.byKey(FeuilleSeancesPaie.cleLigne('s1')))
          .dy;
      expect(y41, lessThan(y42));
      expect(y42, lessThan(ySeance));
      verifierUnSeulBoutonPlein(tester, maximum: 0);
    });

    testWidgets('la comptabilite lit la ligne, sans geste', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _Port(peutDecider: false));
      await _ouvrir(tester);
      expect(find.text(m.introLecture), findsOneWidget);
      expect(find.text(phraseSommeARemettre(_manque())), findsOneWidget);
      expect(find.byKey(LigneSommeARemettre.cleGeste(41)), findsNothing);
      expect(find.text(m.geste), findsNothing);
    });
  });

  group('« J ai remis la somme »', () {
    testWidgets('la decision dit ce que fait le geste ; un seul bouton plein, '
        'qui attend le serveur ; puis la verite s ecrit sur la ligne', (
      WidgetTester tester,
    ) async {
      final _Port port = _Port()..attente = Completer<void>();
      await _monter(tester, port);
      await _ouvrir(tester);
      await _ouvrirGeste(tester, 41);
      final String sept = formaterMontant(_usd(700));
      expect(find.text(m.detail(manque: sept)), findsOneWidget);
      expect(find.text(m.confirmer(manque: sept)), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);

      await tester.tap(find.byKey(DecisionSommeARemettre.cleConfirmer));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // L'attente se voit ; aucun succes avant la reponse du serveur.
      expect(find.text(r.attente), findsOneWidget);
      expect(find.byKey(LigneSommeARemettre.cleVerite(41)), findsNothing);
      expect(port.gestes, hasLength(1));
      expect(port.gestes.single.ligne, 41);

      port.attente!.complete();
      await tester.pumpAndSettle();
      // Revenue a la liste : la verite ecrite par le serveur (qui, quand).
      final Text verite = tester.widget<Text>(
        find.byKey(LigneSommeARemettre.cleVerite(41)),
      );
      expect(
        verite.data,
        m.remise(
          manque: sept,
          par: 'Direction Demo',
          date: quandSeancePaie(DateTime.utc(2026, 12, 19, 11, 30)),
        ),
      );
      expect(find.byKey(LigneSommeARemettre.cleGeste(41)), findsNothing);
      expect(find.byKey(DecisionSommeARemettre.cleConfirmer), findsNothing);
      // La ligne ne dit plus « a remettre » : son titre et sa phrase changent.
      expect(find.text(m.titreRemise(manque: sept)), findsOneWidget);
      expect(find.text(m.titre(manque: sept)), findsNothing);
      expect(
        find.text(phraseSommeARemettre(_remise(_manque()))),
        findsOneWidget,
      );
      expect(
        phraseSommeARemettre(_remise(_manque())),
        isNot(contains(m.aRemettre)),
      );
    });

    testWidgets('un echec se dit sans parler de la connexion ; le nouvel '
        'essai reprend la meme cle', (WidgetTester tester) async {
      final _Port port = _Port()
        ..erreurs.add(const PostgrestException(message: 'coupure'));
      await _monter(tester, port);
      await _ouvrir(tester);
      await _ouvrirGeste(tester, 41);
      await tester.tap(find.byKey(DecisionSommeARemettre.cleConfirmer));
      await tester.pumpAndSettle();
      expect(find.text(m.erreurEnvoi), findsOneWidget);
      expect(m.erreurEnvoi, isNot(contains('connexion')));
      expect(find.byKey(DecisionSommeARemettre.cleConfirmer), findsOneWidget);

      await tester.tap(find.byKey(DecisionSommeARemettre.cleConfirmer));
      await tester.pumpAndSettle();
      expect(port.gestes, hasLength(2));
      expect(port.gestes.first.cle, port.gestes.last.cle);
      expect(port.gestes.first.cle, isNotEmpty);
      expect(find.byKey(LigneSommeARemettre.cleVerite(41)), findsOneWidget);
    });

    testWidgets('deja remise par une autre personne : aucune reussite, la '
        'phrase le dit, la verite du serveur (qui, quand), plus de bouton', (
      WidgetTester tester,
    ) async {
      final _Port port = _Port()..deja = true;
      await _monter(tester, port);
      await _ouvrir(tester);
      await _ouvrirGeste(tester, 41);
      await tester.tap(find.byKey(DecisionSommeARemettre.cleConfirmer));
      await tester.pumpAndSettle();
      expect(port.gestes, hasLength(1));
      // La feuille reste ouverte : la personne lit ce qui s'est passe.
      expect(find.byKey(DecisionSommeARemettre.cleRetour), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(DecisionSommeARemettre.cleDeja)).data,
        m.deja,
      );
      final Text verite = tester.widget<Text>(
        find.byKey(LigneSommeARemettre.cleVerite(41)),
      );
      expect(verite.data, contains('Direction Demo'));
      expect(find.byKey(DecisionSommeARemettre.cleConfirmer), findsNothing);
      expect(find.byKey(DecisionSommeARemettre.cleErreur), findsNothing);
      expect(find.text(r.attente), findsNothing);
    });

    testWidgets('sans la capacite : la phrase dit qui decide', (
      WidgetTester tester,
    ) async {
      final _Port port = _Port()
        ..erreurs.add(
          const PostgrestException(
            message: 'decision_tresorerie_refusee',
            code: '42501',
          ),
        );
      await _monter(tester, port);
      await _ouvrir(tester);
      await _ouvrirGeste(tester, 41);
      await tester.tap(find.byKey(DecisionSommeARemettre.cleConfirmer));
      await tester.pumpAndSettle();
      expect(find.text(m.erreurDroit), findsOneWidget);
      expect(find.byKey(LigneSommeARemettre.cleVerite(41)), findsNothing);
    });

    testWidgets('une ligne deja fermee ailleurs : la phrase le dit', (
      WidgetTester tester,
    ) async {
      final _Port port = _Port()
        ..erreurs.add(const SeancePaieRefusee(RefusSeancePaie.dejaReglee));
      await _monter(tester, port);
      await _ouvrir(tester);
      await _ouvrirGeste(tester, 41);
      await tester.tap(find.byKey(DecisionSommeARemettre.cleConfirmer));
      await tester.pumpAndSettle();
      expect(find.text(m.erreurIntrouvable), findsOneWidget);
    });
  });

  group('l avis de la direction', () {
    test('connu, dans l acces a la finance, sa page atteignable ; ni nom ni '
        'montant ; dans chaque langue', () async {
      expect(evenementsNotificationConnus, contains('somme_a_remettre'));
      expect(destinationNotificationAutorisee('/admin/finance/paie'), isTrue);
      for (final AppLocale langue in <AppLocale>[
        AppLocale.fr,
        AppLocale.en,
        AppLocale.ar,
      ]) {
        await LocaleSettings.setLocale(langue);
        final String titre = contenuNotificationPour(
          'somme_a_remettre',
          <String, dynamic>{
            'portee': 'direction',
            'ligne': 41,
            'source_id': 'somme_a_remettre:41',
          },
        ).titre;
        expect(titre, t.admin.finance.seancesPaie.manque.notification);
        expect(titre, isNotEmpty);
        expect(titre, isNot(contains('41')));
        expect(titre, isNot(contains(r'$')));
      }
      await LocaleSettings.setLocale(AppLocale.fr);
    });
  });

  group('le serveur', () {
    test('la liste rend les sommes ; un serveur d avant le lot n en rend '
        'aucune', () {
      final SeancesPaieADecider
      file = ReglagesPaieSupabase.decoderFile(<String, dynamic>{
        'peutDecider': true,
        'seances': <Object?>[],
        'manques': <Object?>[
          <String, dynamic>{
            'id': 41,
            'remboursementId': '4',
            'remboursement': <String, dynamic>{'mineur': 1200, 'devise': 'USD'},
            'manque': <String, dynamic>{'mineur': 700, 'devise': 'USD'},
            'famille': 'Famille-Un',
            'le': '2026-12-19T09:15:00+00:00',
            'etat': 'a_remettre',
            'remisePar': null,
            'remiseLe': null,
            'traiteMotif': null,
          },
          <String, dynamic>{
            'id': 42,
            'remboursementId': '6',
            'remboursement': <String, dynamic>{'mineur': 300, 'devise': 'EUR'},
            'manque': <String, dynamic>{'mineur': 330, 'devise': 'USD'},
            'famille': null,
            'le': '2026-12-19T10:00:00+00:00',
            'etat': 'remise',
            'remisePar': 'Direction Demo',
            'remiseLe': '2026-12-19T11:30:00+00:00',
            'traiteMotif': 'Somme remise par Direction Demo le 19/12/2026.',
          },
        ],
      });
      expect(file.manques, hasLength(2));
      expect(file.manques.first.id, 41);
      expect(file.manques.first.manque, _usd(700));
      expect(file.manques.first.remboursement, _usd(1200));
      expect(file.manques.first.famille, 'Famille-Un');
      expect(file.manques.first.remise, isFalse);
      expect(file.manques.last.famille, isNull);
      expect(file.manques.last.remboursement, const Montant(300, 'EUR'));
      expect(file.manques.last.remise, isTrue);
      expect(file.manques.last.remisePar, 'Direction Demo');
      expect(
        file.manques.last.remiseLe?.isAtSameMomentAs(
          DateTime.utc(2026, 12, 19, 11, 30),
        ),
        isTrue,
      );
      expect(file.vide, isFalse);

      final SeancesPaieADecider avant = ReglagesPaieSupabase.decoderFile(
        <String, dynamic>{'peutDecider': false, 'seances': <Object?>[]},
      );
      expect(avant.manques, isEmpty);
      expect(avant.vide, isTrue);
    });

    test('le geste envoie la ligne et la cle ; un refus de valeur devient '
        'SeancePaieRefusee ; un refus de droit remonte tel quel', () async {
      final List<(String, Map<String, dynamic>?)> appels =
          <(String, Map<String, dynamic>?)>[];
      final ReglagesPaieSupabase a = ReglagesPaieSupabase.avecAppel((
        String f,
        Map<String, dynamic>? p,
      ) async {
        appels.add((f, p));
        return <String, dynamic>{
          'id': 41,
          'remboursement': <String, dynamic>{'mineur': 1200, 'devise': 'USD'},
          'manque': <String, dynamic>{'mineur': 700, 'devise': 'USD'},
          'famille': 'Famille-Un',
          'le': '2026-12-19T09:15:00+00:00',
          'etat': 'remise',
          'remisePar': 'Direction Demo',
          'remiseLe': '2026-12-19T11:30:00+00:00',
        };
      });
      final SommeARemettre ecrite = await a.remettreSomme(
        ligne: 41,
        cle: 'b16c0000-0000-4000-8000-000000000001',
      );
      expect(appels.single.$1, 'paie_remboursement_somme_remise');
      expect(appels.single.$2, <String, dynamic>{
        'p_ligne': 41,
        'p_cle_idempotence': 'b16c0000-0000-4000-8000-000000000001',
      });
      expect(ecrite.remise, isTrue);
      expect(ecrite.deja, isFalse);
      expect(ecrite.seancesPayees, 0);

      // Le geste rejoue, ou arrive apres une autre personne : « deja », et le
      // nombre de paies que l'apport a permis d'ecrire au premier geste.
      final SommeARemettre deja = ReglagesPaieSupabase.decoderManque(
        <String, dynamic>{
          'id': 41,
          'remboursement': <String, dynamic>{'mineur': 1200, 'devise': 'USD'},
          'manque': <String, dynamic>{'mineur': 700, 'devise': 'USD'},
          'le': '2026-12-19T09:15:00+00:00',
          'etat': 'remise',
          'remisePar': 'Direction Demo',
          'remiseLe': '2026-12-19T11:30:00+00:00',
          'deja': true,
        },
      );
      expect(deja.deja, isTrue);
      expect(deja.remisePar, 'Direction Demo');
      final SommeARemettre payees = ReglagesPaieSupabase.decoderManque(
        <String, dynamic>{
          'id': 41,
          'remboursement': <String, dynamic>{'mineur': 1200, 'devise': 'USD'},
          'manque': <String, dynamic>{'mineur': 700, 'devise': 'USD'},
          'le': '2026-12-19T09:15:00+00:00',
          'etat': 'remise',
          'remisePar': 'Direction Demo',
          'remiseLe': '2026-12-19T11:30:00+00:00',
          'deja': false,
          'seancesPayees': 2,
        },
      );
      expect(payees.deja, isFalse);
      expect(payees.seancesPayees, 2);

      final ReglagesPaieSupabase introuvable = ReglagesPaieSupabase.avecAppel(
        (
          String f,
          Map<String, dynamic>? p,
        ) async => throw const PostgrestException(
          message:
              'manque_introuvable : cette ligne n est pas une somme a remettre',
          code: '22023',
        ),
      );
      await expectLater(
        introuvable.remettreSomme(ligne: 1, cle: 'c'),
        throwsA(
          isA<SeancePaieRefusee>().having(
            (SeancePaieRefusee e) => e.raison,
            'raison',
            RefusSeancePaie.dejaReglee,
          ),
        ),
      );

      final ReglagesPaieSupabase refuse = ReglagesPaieSupabase.avecAppel(
        (String f, Map<String, dynamic>? p) async =>
            throw const PostgrestException(
              message: 'decision_tresorerie_refusee',
              code: '42501',
            ),
      );
      await expectLater(
        refuse.remettreSomme(ligne: 1, cle: 'c'),
        throwsA(
          isA<PostgrestException>().having(
            (PostgrestException e) => e.code,
            'code',
            '42501',
          ),
        ),
      );
    });
  });
}
