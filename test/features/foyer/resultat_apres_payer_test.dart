// PAIEMENT-ECRANS (24/12/2026) : apres « Payer », la confirmation arrive sans
// geste.
//
// Avant ce lot, la commande n'etait lue qu'une fois apres le formulaire : la
// page restait sur « Paiement en cours de confirmation » jusqu'a « Actualiser »,
// et demandait « Vous avez quitte le formulaire sans payer ? » a qui venait de
// payer. La vraie recharge, le vrai adaptateur et le vrai routeur ; noms et
// montants inventes.

import 'dart:async';

import 'package:flutter/foundation.dart' show Key;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/finance/formulaire_paiement.dart';
import 'package:rewayah_academy/core/finance/formulaire_stripe.dart';
import 'package:rewayah_academy/core/finance/suivi_paiement.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/core/widgets/lien_fleche.dart';
import 'package:rewayah_academy/features/foyer/invitation_conjoint.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../router/support_routeur.dart' show stabiliser;
import '../../support/demo/finance_demo.dart';
import 'support_serveur_paiement.dart';

const String _mariam = DonneesFinanceDemo.mariamId;

final Finder _actualiser = find.byKey(ResultatRechargePage.actualiserKey);
final Finder _reprendre = find.byKey(ResultatRechargePage.reprendreKey);

Finder _etat(EtatPaiement etat) =>
    find.byKey(ResultatRechargePage.etatKey(etat));

/// Le lien « Actualiser » montre l'attente (il ne se presse pas).
bool _attend(WidgetTester tester) =>
    tester.widget<LienFleche>(_actualiser).enCours;

/// Laisse passer [duree], les lectures comprises.
Future<void> _attendre(WidgetTester tester, Duration duree) async {
  await tester.pump(duree);
  await stabiliser(tester);
}

/// Toutes les attentes entre deux relectures, et de quoi les lire.
Future<void> _toutAttendre(WidgetTester tester) async {
  for (final Duration d in AppDelais.confirmationPaiement) {
    await _attendre(tester, d);
  }
}

/// Paie decembre de Mariam, jusqu'au formulaire de Stripe dans la page.
Future<(Paiement, ServeurPaiement)> _jusquAuFormulaire(
  WidgetTester tester,
) async {
  final ServeurPaiement serveur = ServeurPaiement(<ProfilServeur>[
    ProfilServeur(_mariam, 'Mariam', du: 1875, suivant: 4725),
  ], formulaire: true);
  final Paiement app = await monterPaiement(tester, serveur);
  app.routeur.go(Routes.tuteurFoyer);
  await stabiliser(tester);
  unawaited(app.routeur.push(Routes.rechargePour(<String>[_mariam])));
  await stabiliser(tester);
  await toucher(tester, find.byKey(RechargeFoyerPage.payerKey));
  expect(find.byType(FormulaireStripe), findsOneWidget);
  return (app, serveur);
}

/// Stripe a accepte le paiement dans le formulaire.
Future<void> _payerDansLeFormulaire(WidgetTester tester) async {
  tester.widget<FormulaireStripe>(find.byType(FormulaireStripe)).onTermine();
  await stabiliser(tester);
}

/// La question posee a qui a quitte le formulaire sans payer.
void _aucuneReprise() {
  expect(find.text(t.payUx.repriseTitre), findsNothing);
  expect(_reprendre, findsNothing);
}

void main() {
  final r = t.adulte.recharge.resultat;

  testWidgets('formulaire termine, commande en attente puis creditee : '
      '« Paiement confirme » arrive sans geste, « Reprendre » jamais', (
    WidgetTester tester,
  ) async {
    final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    await _payerDansLeFormulaire(tester);

    // L'attente se voit, et la phrase est vraie : rien a faire.
    expect(_etat(EtatPaiement.attenteConfirmation), findsOneWidget);
    expect(find.text(r.attenteBandeauTitre), findsOneWidget);
    expect(find.text(r.envoyePhrase), findsOneWidget);
    expect(_attend(tester), isTrue);
    _aucuneReprise();

    // Une relecture, encore en attente : la page ne bouge pas.
    await _attendre(tester, AppDelais.confirmationPaiement.first);
    expect(serveur.suivis, 2);
    expect(find.text(r.envoyePhrase), findsOneWidget);
    _aucuneReprise();

    serveur.crediter();
    await _attendre(tester, AppDelais.confirmationPaiement[1]);
    expect(_etat(EtatPaiement.termine), findsOneWidget);
    expect(find.text(r.confirmeTitre), findsOneWidget);
    expect(_actualiser, findsNothing);
    _aucuneReprise();

    // Confirme : plus aucune lecture.
    final int lues = serveur.suivis;
    await _toutAttendre(tester);
    expect(serveur.suivis, lues);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la confirmation ne vient pas : les relectures s arretent, la '
      'page le dit et « Actualiser » se presse ; jamais la question', (
    WidgetTester tester,
  ) async {
    final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    await _payerDansLeFormulaire(tester);
    await _toutAttendre(tester);
    final int lues = serveur.suivis;
    expect(lues, 1 + AppDelais.confirmationPaiement.length);

    expect(find.text(r.attenteBandeauTitre), findsOneWidget);
    expect(find.text(r.attenteBandeauPhrase), findsOneWidget);
    expect(find.text(r.envoyePhrase), findsNothing);
    expect(_attend(tester), isFalse);
    _aucuneReprise();
    await _attendre(tester, const Duration(minutes: 5));
    expect(serveur.suivis, lues);

    serveur.crediter();
    await toucher(tester, _actualiser);
    expect(serveur.suivis, lues + 1);
    expect(_etat(EtatPaiement.termine), findsOneWidget);
  });

  testWidgets('une lecture coupee pendant l attente : l etat lu reste, aucune '
      'alarme, la suivante confirme', (WidgetTester tester) async {
    final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    await _payerDansLeFormulaire(tester);
    serveur.panneSuivi = TimeoutException('coupure');
    await _attendre(tester, AppDelais.confirmationPaiement.first);
    expect(serveur.suivis, 2);
    expect(find.text(r.lectureEchecTitre), findsNothing);
    expect(_etat(EtatPaiement.attenteConfirmation), findsOneWidget);
    expect(find.text(r.envoyePhrase), findsOneWidget);

    serveur
      ..panneSuivi = null
      ..crediter();
    await _attendre(tester, AppDelais.confirmationPaiement[1]);
    expect(_etat(EtatPaiement.termine), findsOneWidget);
  });

  testWidgets('la premiere lecture est coupee : la page attend et relit, sans '
      'annoncer un echec a qui vient de payer', (WidgetTester tester) async {
    final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    serveur.panneSuivi = TimeoutException('coupure');
    await _payerDansLeFormulaire(tester);
    expect(find.text(r.lectureEchecTitre), findsNothing);
    expect(find.text(r.attenteBandeauTitre), findsOneWidget);
    expect(find.text(r.envoyePhrase), findsOneWidget);
    serveur
      ..panneSuivi = null
      ..crediter();
    await _attendre(tester, AppDelais.confirmationPaiement.first);
    expect(_etat(EtatPaiement.termine), findsOneWidget);
  });

  testWidgets('toutes les lectures sont coupees : a la fin, l echec est dit et '
      'Reessayer relit', (WidgetTester tester) async {
    final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    serveur.panneSuivi = TimeoutException('coupure');
    await _payerDansLeFormulaire(tester);
    await _toutAttendre(tester);
    expect(find.text(r.lectureEchecTitre), findsOneWidget);
    serveur
      ..panneSuivi = null
      ..crediter();
    await toucher(tester, find.text(t.commun.etats.actions.reessayer));
    expect(_etat(EtatPaiement.termine), findsOneWidget);
  });

  testWidgets('reseau perdu pendant l attente : aucune lecture ; revenu, la '
      'page se remet a relire', (WidgetTester tester) async {
    final (Paiement app, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    await _payerDansLeFormulaire(tester);
    app.reseau.add(true);
    await stabiliser(tester);
    final int lues = serveur.suivis;
    await _toutAttendre(tester);
    expect(serveur.suivis, lues);
    expect(find.text(r.horsLigne), findsOneWidget);
    _aucuneReprise();

    serveur.crediter();
    app.reseau.add(false);
    await stabiliser(tester);
    expect(find.text(r.envoyePhrase), findsOneWidget);
    await _attendre(tester, AppDelais.confirmationPaiement.first);
    expect(serveur.suivis, lues + 1);
    expect(_etat(EtatPaiement.termine), findsOneWidget);
  });

  testWidgets('page quittee pendant l attente : plus aucune lecture ; '
      'rouverte, elle attend encore, sans la question', (
    WidgetTester tester,
  ) async {
    final (Paiement app, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    await _payerDansLeFormulaire(tester);
    final String resultat = app.lieu.toString();
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    final int lues = serveur.suivis;
    await _toutAttendre(tester);
    expect(serveur.suivis, lues);

    app.routeur.go(resultat);
    await stabiliser(tester);
    expect(find.text(r.envoyePhrase), findsOneWidget);
    _aucuneReprise();
    serveur.crediter();
    await _attendre(tester, AppDelais.confirmationPaiement.first);
    expect(_etat(EtatPaiement.termine), findsOneWidget);
  });

  testWidgets(
    'une lecture qui ne repond pas ne bloque rien : elle compte comme '
    'manquee, la suivante confirme',
    (WidgetTester tester) async {
      final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
        tester,
      );
      serveur.attenteSuivi = Completer<void>();
      await _payerDansLeFormulaire(tester);
      expect(serveur.suivis, 1);
      serveur
        ..attenteSuivi = null
        ..crediter();
      await _attendre(tester, AppDelais.lectureConfirmationMax);
      await _attendre(tester, AppDelais.confirmationPaiement.first);
      expect(serveur.suivis, 2);
      expect(_etat(EtatPaiement.termine), findsOneWidget);
    },
  );

  testWidgets('paye, mais la commande est deja perimee : jamais « rien n a ete '
      'paye » ni « Payer de nouveau »', (WidgetTester tester) async {
    final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    void rienDeFaux() {
      expect(find.text(r.perimePhrase), findsNothing);
      expect(find.byKey(ResultatRechargePage.recommencerKey), findsNothing);
      _aucuneReprise();
    }

    serveur.etat = 'stale';
    await _payerDansLeFormulaire(tester);
    expect(find.text(r.envoyePhrase), findsOneWidget);
    rienDeFaux();

    // Stripe dit le paiement envoye, que la base ne sait pas encore.
    serveur.chezStripe = 'complete';
    await _attendre(tester, AppDelais.confirmationPaiement.first);
    expect(_etat(EtatPaiement.attenteConfirmation), findsOneWidget);
    rienDeFaux();

    serveur.chezStripe = 'payee';
    await _attendre(tester, AppDelais.confirmationPaiement[1]);
    expect(_etat(EtatPaiement.termine), findsOneWidget);
  });

  testWidgets('paye, et le serveur dit toujours perimee : la page finit par '
      'dire qu elle ne sait pas, jamais que rien n est paye', (
    WidgetTester tester,
  ) async {
    final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    serveur.etat = 'stale';
    await _payerDansLeFormulaire(tester);
    await _toutAttendre(tester);
    expect(find.text(r.lectureEchecTitre), findsOneWidget);
    expect(find.text(r.perimePhrase), findsNothing);
    expect(find.byKey(ResultatRechargePage.recommencerKey), findsNothing);
    _aucuneReprise();
  });

  testWidgets('paye, commande perimee, et la fonction de paiement ne repond '
      'pas (503, 404) : les relectures continuent, puis la page dit qu elle ne '
      'sait pas ; jamais « indisponible »', (WidgetTester tester) async {
    final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    serveur
      ..etat = 'stale'
      ..chezStripe = const CapaciteIndisponible('fonction');
    await _payerDansLeFormulaire(tester);
    expect(find.text(r.envoyePhrase), findsOneWidget);
    await _toutAttendre(tester);
    expect(serveur.suivis, 1 + AppDelais.confirmationPaiement.length);
    expect(find.text(r.lectureEchecTitre), findsOneWidget);
    expect(find.byType(EtatSysteme), findsOneWidget);
    expect(find.text(r.perimePhrase), findsNothing);

    serveur.chezStripe = 'payee';
    await toucher(tester, find.text(t.commun.etats.actions.reessayer));
    expect(_etat(EtatPaiement.termine), findsOneWidget);
  });

  testWidgets('Stripe a encaisse un autre montant : « ne payez pas une seconde '
      'fois », la direction verifie, aucun bouton ne repaie', (
    WidgetTester tester,
  ) async {
    final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    serveur
      ..etat = 'failed'
      ..motif = 'montant_incoherent';
    await _payerDansLeFormulaire(tester);
    expect(_etat(EtatPaiement.aVerifier), findsOneWidget);
    expect(find.text(r.aVerifierTitre), findsOneWidget);
    expect(find.text(r.aVerifierPhrase), findsOneWidget);
    expect(
      find.text(t.adulte.recharge.source.motifs.montantIncoherent),
      findsOneWidget,
    );
    expect(find.text(r.echecPhrase), findsNothing);
    for (final Key geste in <Key>[
      ResultatRechargePage.reessayerKey,
      ResultatRechargePage.changerMoyenKey,
      ResultatRechargePage.recommencerKey,
    ]) {
      expect(find.byKey(geste), findsNothing);
    }
    expect(find.byKey(ResultatRechargePage.revenirKey), findsOneWidget);
    _aucuneReprise();
  });

  testWidgets('page rechargee, la lecture n existe pas sur ce serveur : une '
      'lecture manquee, jamais « aucun paiement »', (
    WidgetTester tester,
  ) async {
    final (Paiement app, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    final String resultat = app.lieu.toString();
    await toucher(tester, find.byKey(ResultatRechargePage.sansPayerKey));
    serveur.panneSuivi = const PostgrestException(
      message: 'fonction absente',
      code: 'PGRST202',
    );
    app.routeur.go(resultat);
    await stabiliser(tester);
    expect(find.text(r.lectureEchecTitre), findsOneWidget);
    expect(find.text(r.lectureEchecPhrase), findsOneWidget);
  });

  testWidgets(
    'la reponse de Stripe manque : la page relit sans affirmer que le '
    'paiement est parti, ni que rien n est paye',
    (WidgetTester tester) async {
      final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
        tester,
      );
      tester
          .widget<FormulaireStripe>(find.byType(FormulaireStripe))
          .onIncertain();
      await stabiliser(tester);
      expect(find.byType(FormulaireStripe), findsNothing);
      expect(find.text(r.attenteBandeauTitre), findsOneWidget);
      expect(find.text(r.attenteBandeauPhrase), findsOneWidget);
      expect(find.text(r.envoyePhrase), findsNothing);
      _aucuneReprise();

      // Rien n'est arrive chez Stripe : la reprise se propose, une fois le guet
      // fini.
      await _toutAttendre(tester);
      expect(_reprendre, findsOneWidget);

      serveur.crediter();
      await toucher(tester, _actualiser);
      expect(_etat(EtatPaiement.termine), findsOneWidget);
    },
  );

  testWidgets('la page quittee pendant le guet ne laisse aucune minuterie', (
    WidgetTester tester,
  ) async {
    final (Paiement app, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    await _payerDansLeFormulaire(tester);
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    expect(find.byType(ResultatRechargePage), findsNothing);
    final int lues = serveur.suivis;
    await _attendre(
      tester,
      AppDelais.guetConfirmationMax + const Duration(seconds: 1),
    );
    expect(serveur.suivis, lues);
    expect(tester.takeException(), isNull);
  });

  testWidgets('aucune lecture ne repond : le guet entier s arrete a sa borne, '
      'et la page rend la main', (WidgetTester tester) async {
    final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    serveur.attenteSuivi = Completer<void>();
    await _payerDansLeFormulaire(tester);
    const Duration seconde = Duration(seconds: 1);
    for (
      Duration d = seconde;
      d < AppDelais.guetConfirmationMax;
      d += seconde
    ) {
      await tester.pump(seconde);
      expect(find.text(r.lectureEchecTitre), findsNothing, reason: '$d');
    }
    await tester.pump(seconde);
    await tester.pump(seconde);
    expect(find.text(r.lectureEchecTitre), findsOneWidget);
    final int lues = serveur.suivis;
    await _attendre(tester, const Duration(minutes: 2));
    expect(serveur.suivis, lues);
    expect(find.text(r.lectureEchecTitre), findsOneWidget);

    serveur
      ..attenteSuivi = null
      ..crediter();
    await toucher(tester, find.text(t.commun.etats.actions.reessayer));
    expect(_etat(EtatPaiement.termine), findsOneWidget);
  });

  testWidgets('commande perimee, page rechargee, Stripe ne repond pas : la '
      'page dit qu elle ne sait pas', (WidgetTester tester) async {
    final (Paiement app, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    final String resultat = app.lieu.toString();
    await toucher(tester, find.byKey(ResultatRechargePage.sansPayerKey));
    serveur
      ..etat = 'stale'
      ..chezStripe = Exception('stripe ne repond pas');
    app.routeur.go(resultat);
    await stabiliser(tester);
    expect(find.text(r.lectureEchecTitre), findsOneWidget);
    expect(find.text(r.perimePhrase), findsNothing);

    // Stripe repond : rien n'a ete paye, et cela peut se dire.
    serveur.chezStripe = 'expired';
    await toucher(tester, find.text(t.commun.etats.actions.reessayer));
    expect(_etat(EtatPaiement.perime), findsOneWidget);
  });

  testWidgets('formulaire quitte sans payer : la question et « Reprendre », '
      'aucune relecture automatique', (WidgetTester tester) async {
    final (Paiement app, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    final String resultat = app.lieu.toString();
    await toucher(tester, find.byKey(ResultatRechargePage.sansPayerKey));
    app.routeur.go(resultat);
    await stabiliser(tester);
    // Jamais « en cours de confirmation » : rien n'est parti.
    expect(find.text(t.payUx.quitteTitre), findsOneWidget);
    expect(find.text(r.attenteTitre), findsNothing);
    expect(_reprendre, findsOneWidget);
    expect(find.text(r.envoyePhrase), findsNothing);
    final int lues = serveur.suivis;
    await _toutAttendre(tester);
    expect(serveur.suivis, lues);

    // Repris puis paye : la question ne revient plus.
    await toucher(tester, _reprendre);
    await _payerDansLeFormulaire(tester);
    expect(find.text(r.envoyePhrase), findsOneWidget);
    _aucuneReprise();
  });

  testWidgets('le formulaire dit combien, pour qui et quel mois', (
    WidgetTester tester,
  ) async {
    await _jusquAuFormulaire(tester);
    final ResumePaiement resume = tester
        .widget<FormulaireStripe>(find.byType(FormulaireStripe))
        .resume!;
    expect(resume.total, contains('18,75'));
    expect(resume.lignes.single.qui, 'Mariam');
    expect(resume.lignes.single.mois, isNotEmpty);
  });

  // Directeur, 31/12/2026 : « impossible de la fermer [...] meme en cliquant sur
  // tous les liens de la navbar ». Un onglet quitte reste vivant.
  testWidgets('un autre onglet touche : la page de la carte se ferme', (
    WidgetTester tester,
  ) async {
    final (Paiement app, ServeurPaiement _) = await _jusquAuFormulaire(tester);
    final String resultat = app.lieu.toString();
    app.routeur.go(Routes.tuteurAccueil);
    await stabiliser(tester);
    expect(find.byType(FormulaireStripe, skipOffstage: false), findsNothing);
    // Revenu sur le paiement : rien n'est parti, et on reprend.
    app.routeur.go(resultat);
    await stabiliser(tester);
    expect(find.text(t.payUx.quitteTitre), findsOneWidget);
    expect(_reprendre, findsOneWidget);
  });

  FormulaireStripe formulaire(WidgetTester tester) =>
      tester.widget<FormulaireStripe>(find.byType(FormulaireStripe));

  testWidgets('doute, reprise, puis paiement reussi : la page guette de '
      'nouveau, et ne propose plus de reprendre', (WidgetTester tester) async {
    final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    formulaire(tester).onIncertain();
    await stabiliser(tester);
    await _toutAttendre(tester);
    // « Payer » a ete presse : la question « sans payer » serait fausse.
    expect(find.text(t.payUx.repriseIncertaineTitre), findsOneWidget);
    expect(find.text(t.payUx.repriseTitre), findsNothing);
    await toucher(tester, _reprendre);
    await _payerDansLeFormulaire(tester);
    expect(find.text(r.envoyePhrase), findsOneWidget);
    _aucuneReprise();
    final int lues = serveur.suivis;
    await _toutAttendre(tester);
    expect(serveur.suivis, lues + AppDelais.confirmationPaiement.length);
    expect(find.text(r.attenteBandeauTitre), findsOneWidget);
    _aucuneReprise();
  });

  testWidgets('doute, reprise, puis paiement reussi sans formulaire neuf entre '
      'les deux : le doute d avant ne reste pas', (WidgetTester tester) async {
    final (Paiement _, ServeurPaiement _) = await _jusquAuFormulaire(tester);
    formulaire(tester)
      ..onEnvoi(EtatEnvoi.enRoute)
      ..onTermine();
    await stabiliser(tester);
    expect(find.text(r.envoyePhrase), findsOneWidget);
    await _toutAttendre(tester);
    _aucuneReprise();
  });

  testWidgets('reseau perdu pendant la confirmation : au retour, l etat se '
      'relit, le formulaire ne revient pas, jamais « Reessayer »', (
    WidgetTester tester,
  ) async {
    final (Paiement app, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    formulaire(tester).onEnvoi(EtatEnvoi.enRoute);
    app.reseau.add(true);
    await stabiliser(tester);
    expect(find.byType(FormulaireStripe), findsNothing);
    _aucuneReprise();
    app.reseau.add(false);
    await stabiliser(tester);
    expect(find.byType(FormulaireStripe), findsNothing);
    expect(find.text(r.attenteBandeauTitre), findsOneWidget);
    expect(find.text(r.attenteBandeauPhrase), findsOneWidget);
    expect(find.text(r.formulaireEchecTitre), findsNothing);
    _aucuneReprise();
    serveur.crediter();
    await _attendre(tester, AppDelais.confirmationPaiement.first);
    expect(_etat(EtatPaiement.termine), findsOneWidget);
  });

  testWidgets('page quittee pendant la confirmation : le doute reste, une '
      'reponse tardive ne l efface pas', (WidgetTester tester) async {
    final (Paiement app, ServeurPaiement _) = await _jusquAuFormulaire(tester);
    final String resultat = app.lieu.toString();
    final FormulaireStripe ouvert = formulaire(tester)
      ..onEnvoi(EtatEnvoi.enRoute);
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    ouvert.onEnvoi(EtatEnvoi.sansPaiement);
    app.routeur.go(resultat);
    await stabiliser(tester);
    expect(find.byType(FormulaireStripe), findsNothing);
    expect(find.text(r.attenteBandeauPhrase), findsOneWidget);
    _aucuneReprise();
  });

  testWidgets('carte refusee, puis formulaire quitte : la question revient, '
      'aucun guet', (WidgetTester tester) async {
    final (Paiement app, ServeurPaiement _) = await _jusquAuFormulaire(tester);
    final String resultat = app.lieu.toString();
    formulaire(tester)
      ..onEnvoi(EtatEnvoi.enRoute)
      ..onEnvoi(EtatEnvoi.sansPaiement);
    await toucher(tester, find.byKey(ResultatRechargePage.sansPayerKey));
    app.routeur.go(resultat);
    await stabiliser(tester);
    expect(find.text(t.payUx.repriseTitre), findsOneWidget);
    expect(_reprendre, findsOneWidget);
  });

  testWidgets('paye, et la lecture n existe pas sur ce serveur : les '
      'relectures continuent, puis confirment', (WidgetTester tester) async {
    final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    serveur.panneSuivi = const PostgrestException(
      message: 'fonction absente',
      code: 'PGRST202',
    );
    await _payerDansLeFormulaire(tester);
    expect(find.text(r.envoyePhrase), findsOneWidget);
    await _attendre(tester, AppDelais.confirmationPaiement.first);
    expect(serveur.suivis, 2);
    serveur
      ..panneSuivi = null
      ..crediter();
    await _attendre(tester, AppDelais.confirmationPaiement[1]);
    expect(_etat(EtatPaiement.termine), findsOneWidget);
  });

  testWidgets('doute, puis commande perimee et verifiee chez Stripe : rien '
      'n est paye, et la famille peut payer de nouveau', (
    WidgetTester tester,
  ) async {
    final (Paiement app, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    final String resultat = app.lieu.toString();
    formulaire(tester).onEnvoi(EtatEnvoi.enRoute);
    await stabiliser(tester);
    // « Sans payer » serait faux pendant la confirmation.
    expect(find.byKey(ResultatRechargePage.sansPayerKey), findsNothing);
    // Une erreur qui ne prouve rien : la sortie revient, le doute reste.
    formulaire(tester).onEnvoi(EtatEnvoi.enDoute);
    await stabiliser(tester);
    expect(find.byKey(ResultatRechargePage.sansPayerKey), findsOneWidget);
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    serveur
      ..etat = 'stale'
      ..chezStripe = Exception('stripe ne repond pas');
    app.routeur.go(resultat);
    await stabiliser(tester);
    await _toutAttendre(tester);
    // Pas verifiee : on ne sait pas, et la page a une sortie.
    expect(find.text(r.lectureEchecTitre), findsOneWidget);
    expect(find.text(r.perimePhrase), findsNothing);
    expect(find.byKey(ResultatRechargePage.revenirKey), findsOneWidget);

    serveur.chezStripe = 'expired';
    await toucher(tester, find.text(t.commun.etats.actions.reessayer));
    expect(_etat(EtatPaiement.perime), findsOneWidget);
    expect(find.byKey(ResultatRechargePage.recommencerKey), findsOneWidget);
  });

  testWidgets('etat illisible : le retour aux soldes quitte la page', (
    WidgetTester tester,
  ) async {
    final (Paiement _, ServeurPaiement serveur) = await _jusquAuFormulaire(
      tester,
    );
    serveur.etat = 'stale';
    await _payerDansLeFormulaire(tester);
    await _toutAttendre(tester);
    expect(find.text(r.lectureEchecTitre), findsOneWidget);
    await toucher(tester, find.byKey(ResultatRechargePage.revenirKey));
    expect(find.byType(ResultatRechargePage), findsNothing);
  });

  testWidgets(
    'reprise reussie, page quittee entre-temps : le doute d avant est '
    'efface',
    (WidgetTester tester) async {
      final (Paiement app, ServeurPaiement serveur) = await _jusquAuFormulaire(
        tester,
      );
      final ProviderContainer boite = ProviderScope.containerOf(
        tester.element(find.byType(ResultatRechargePage)),
      );
      formulaire(tester).onIncertain();
      await stabiliser(tester);
      await _toutAttendre(tester);
      final Completer<void> reponse = serveur.attentePaiement =
          Completer<void>();
      await toucher(tester, _reprendre);
      app.routeur.go(Routes.tuteurFoyer);
      await stabiliser(tester);
      expect(boite.read(paiementsEnvoyesProvider), isNotEmpty);
      reponse.complete();
      await stabiliser(tester);
      expect(boite.read(paiementsEnvoyesProvider), isEmpty);
    },
  );
}
