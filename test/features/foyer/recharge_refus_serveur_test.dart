// PAIEMENT-ECRANS (24/12/2026) : une coupure n'est pas un refus.
//
// Avant ce lot, tout echec de la verification se disait « La verification n'a
// pas abouti », et « Reessayer » renvoyait les memes choix, refuses sans fin.
// Un refus du serveur relit maintenant la liste et dit ce qui est vrai ; les
// choix refuses ne repartent que sur « Verifier a nouveau ». Noms et montants
// inventes.

import 'dart:async';
import 'dart:ui' show CheckedState;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/finance/formulaire_paiement.dart';
import 'package:rewayah_academy/core/fraicheur/veille_fraicheur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/features/foyer/invitation_conjoint.dart';

import '../../router/support_routeur.dart' show stabiliser;
import '../../support/demo/finance_demo.dart';
import 'support_serveur_paiement.dart';

const String _mariam = DonneesFinanceDemo.mariamId;
const String _ibrahim = DonneesFinanceDemo.ibrahimId;

/// Mariam doit 18,75 $ pour decembre, puis 47,25 $ pour janvier ; Ibrahim peut
/// payer janvier, 55 $.
ServeurPaiement _serveur() => ServeurPaiement(<ProfilServeur>[
  ProfilServeur(_mariam, 'Mariam', du: 1875, suivant: 4725),
  ProfilServeur(_ibrahim, 'Ibrahim', suivant: 5500),
]);

final Finder _payer = find.byKey(RechargeFoyerPage.payerKey);

Finder _case(String id) => find.byKey(RechargeFoyerPage.caseDe(id));

/// Le bouton « Payer » ne repond pas.
bool _payerEteint(WidgetTester tester) =>
    tester.widget<ActionPrincipale>(_payer).onPress == null;

/// Ouvre Paiement, [profils] deja coches.
Future<Paiement> _ouvrir(
  WidgetTester tester,
  ServeurPaiement serveur, [
  List<String> profils = const <String>[],
]) async {
  final Paiement app = await monterPaiement(tester, serveur);
  app.routeur.go(Routes.tuteurFoyer);
  await stabiliser(tester);
  unawaited(app.routeur.push(Routes.rechargePour(profils)));
  await stabiliser(tester);
  return app;
}

void main() {
  testWidgets('le montant a change depuis l ouverture : la liste est relue, le '
      'nouveau montant se dit, l ancien ne repart jamais', (
    WidgetTester tester,
  ) async {
    final ServeurPaiement serveur = _serveur();
    await _ouvrir(tester, serveur);
    // L'autre parent paie decembre pendant que la page est ouverte.
    serveur.regler(<String>[_mariam]);
    await toucher(tester, _case(_mariam));

    expect(serveur.lectures, 2);
    expect(serveur.verifications, <List<(String, int)>>[
      <(String, int)>[(_mariam, 1875)],
      <(String, int)>[(_mariam, 4725)],
    ]);
    expect(find.text(t.adulte.recharge.verificationEchecTitre), findsNothing);
    expect(texte('18,75'), findsNothing);
    expect(texte('janvier'), findsWidgets);
    // Ce qui a change se dit, a cote du total a jour.
    expect(find.text(t.adulte.recharge.montantChangeTitre), findsOneWidget);
    expect(find.text(t.adulte.recharge.montantChangeAJour), findsOneWidget);
    expect(_payerEteint(tester), isFalse);
    expect(texte('47,25'), findsWidgets);

    // Un nouveau choix : l'avis a ete lu, il ne reste pas.
    await toucher(tester, _case(_ibrahim));
    expect(find.text(t.adulte.recharge.montantChangeTitre), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('le serveur refuse ce qu il vient de proposer : c est dit, et '
      'seul « Verifier a nouveau » renvoie les memes choix, une fois', (
    WidgetTester tester,
  ) async {
    final ServeurPaiement serveur = _serveur()..refuseTout = true;
    await _ouvrir(tester, serveur);
    await toucher(tester, _case(_mariam));

    expect(serveur.lectures, 2);
    expect(serveur.verifications, hasLength(1));
    expect(find.text(t.adulte.recharge.verificationEchecTitre), findsNothing);
    expect(find.text(t.adulte.recharge.refusTitre), findsOneWidget);
    expect(find.text(t.adulte.recharge.refusPhrase), findsOneWidget);
    expect(find.text(t.commun.etats.actions.reessayer), findsNothing);
    expect(_payerEteint(tester), isTrue);

    // Decocher puis recocher le meme profil : le meme choix, toujours refuse.
    await toucher(tester, _case(_mariam));
    expect(find.text(t.adulte.recharge.refusTitre), findsNothing);
    await toucher(tester, _case(_mariam));
    expect(serveur.verifications, hasLength(1));
    expect(find.text(t.adulte.recharge.refusTitre), findsOneWidget);

    // « Verifier a nouveau » relit la liste et renvoie les choix une fois ;
    // encore refuses, la page s'arrete la.
    await toucher(tester, find.text(t.adulte.recharge.montantChangeAction));
    expect(serveur.verifications, hasLength(2));
    expect(find.text(t.adulte.recharge.refusTitre), findsOneWidget);

    // Un autre choix part, lui.
    serveur.refuseTout = false;
    await toucher(tester, _case(_mariam));
    await toucher(tester, _case(_ibrahim));
    expect(serveur.verifications.last, <(String, int)>[(_ibrahim, 5500)]);
    expect(find.text(t.adulte.recharge.refusTitre), findsNothing);
    expect(_payerEteint(tester), isFalse);
  });

  testWidgets(
    'refus passager : « Verifier a nouveau » debloque le meme choix',
    (WidgetTester tester) async {
      final ServeurPaiement serveur = _serveur()..refuseTout = true;
      await _ouvrir(tester, serveur, <String>[_mariam]);
      expect(find.text(t.adulte.recharge.refusTitre), findsOneWidget);
      serveur.refuseTout = false;
      await toucher(tester, find.text(t.adulte.recharge.montantChangeAction));
      expect(find.text(t.adulte.recharge.refusTitre), findsNothing);
      expect(texte('18,75'), findsWidgets);
      expect(_payerEteint(tester), isFalse);
    },
  );

  testWidgets('la liste se relit en arriere-plan et le total change : la page '
      'le dit ; le meme total ne dit rien', (WidgetTester tester) async {
    final ServeurPaiement serveur = _serveur();
    final Paiement app = await _ouvrir(tester, serveur, <String>[_mariam]);
    expect(texte('18,75'), findsWidgets);
    void relireSeule() =>
        app.conteneur.read(Provider<void>(invaliderLecturesDuGeste));

    relireSeule();
    await stabiliser(tester);
    expect(serveur.verifications, hasLength(2));
    expect(find.text(t.adulte.recharge.montantChangeTitre), findsNothing);

    serveur.regler(<String>[_mariam]);
    relireSeule();
    await stabiliser(tester);
    expect(texte('47,25'), findsWidgets);
    expect(find.text(t.adulte.recharge.montantChangeTitre), findsOneWidget);
    expect(find.text(t.adulte.recharge.montantChangeAJour), findsOneWidget);
    expect(_payerEteint(tester), isFalse);

    // Refuse a « Payer », puis « Verifier a nouveau » : le meme total, donc plus
    // d'avis.
    serveur.pannePaiement = const PaiementRefuse(
      CausePaiementRefuse.recapitulatif,
    );
    await toucher(tester, _payer);
    serveur.pannePaiement = null;
    await toucher(tester, find.text(t.adulte.recharge.montantChangeAction));
    expect(texte('47,25'), findsWidgets);
    expect(find.text(t.adulte.recharge.montantChangeTitre), findsNothing);
  });

  for (final (CausePaiementRefuse cause, String titre, String phrase)
      in <(CausePaiementRefuse, String, String)>[
        (
          CausePaiementRefuse.session,
          t.adulte.recharge.refusSessionTitre,
          t.adulte.recharge.refusSessionPhrase,
        ),
        (
          CausePaiementRefuse.titulaire,
          t.adulte.recharge.refusTitulaireTitre,
          t.adulte.recharge.refusTitulairePhrase,
        ),
        (
          CausePaiementRefuse.recapitulatif,
          t.adulte.recharge.refusTitre,
          t.adulte.recharge.refusPhrase,
        ),
      ]) {
    testWidgets('« Payer » refuse (${cause.name}) : sa phrase, jamais celle '
        'd une coupure', (WidgetTester tester) async {
      final ServeurPaiement serveur = _serveur()
        ..pannePaiement = PaiementRefuse(cause);
      await _ouvrir(tester, serveur, <String>[_mariam]);
      await toucher(tester, _payer);
      expect(find.text(titre), findsOneWidget);
      expect(find.text(phrase), findsOneWidget);
      expect(find.text(t.adulte.recharge.paiementEchecTitre), findsNothing);
      if (cause != CausePaiementRefuse.recapitulatif) return;
      // Un recapitulatif perime se refait, et se paie.
      serveur.pannePaiement = null;
      await toucher(tester, find.text(t.adulte.recharge.montantChangeAction));
      expect(find.text(titre), findsNothing);
      expect(_payerEteint(tester), isFalse);
    });
  }

  testWidgets('un profil sur deux n a plus rien a payer : le total des autres '
      'reste payable, sa ligne le dit, sans case', (WidgetTester tester) async {
    final ServeurPaiement serveur = _serveur();
    await _ouvrir(tester, serveur, <String>[_ibrahim]);
    serveur.regler(<String>[_mariam]);
    serveur.profils.first.suivant = 0;
    await toucher(tester, _case(_mariam));

    expect(serveur.verifications.last, <(String, int)>[(_ibrahim, 5500)]);
    expect(find.text(t.adulte.recharge.montantChangeAJour), findsOneWidget);
    expect(_payerEteint(tester), isFalse);
    expect(_case(_mariam), findsNothing);
    // La place de la case reste, pour que les photos s'alignent, sans que le
    // lecteur d'ecran annonce une case.
    expect(
      find.semantics.byPredicate(
        (SemanticsNode n) => n.flagsCollection.isChecked != CheckedState.none,
      ),
      findsOne,
    );
    expect(
      find.descendant(
        of: find.byKey(RechargeFoyerPage.profilDe(_mariam)),
        matching: find.text(t.adulte.recharge.explication.synthese.rienAPayer),
      ),
      findsOneWidget,
    );
    expect(find.text(t.adulte.recharge.raisonMontant), findsNothing);
  });

  testWidgets('une vraie coupure : « La verification n a pas abouti », et '
      'Reessayer renvoie les choix gardes', (WidgetTester tester) async {
    final ServeurPaiement serveur = _serveur();
    await _ouvrir(tester, serveur);
    serveur.panneVerification = TimeoutException('coupure');
    await toucher(tester, _case(_mariam));

    expect(serveur.lectures, 1);
    expect(find.text(t.adulte.recharge.verificationEchecTitre), findsOneWidget);
    expect(find.text(t.adulte.recharge.refusTitre), findsNothing);
    serveur.panneVerification = null;
    await toucher(tester, find.text(t.commun.etats.actions.reessayer));
    expect(serveur.verifications, <List<(String, int)>>[
      <(String, int)>[(_mariam, 1875)],
      <(String, int)>[(_mariam, 1875)],
    ]);
    expect(find.text(t.adulte.recharge.verificationEchecTitre), findsNothing);
    expect(find.text(t.adulte.recharge.montantChangeTitre), findsNothing);
    expect(_payerEteint(tester), isFalse);
  });

  testWidgets('personne n a rien a payer (acces offert, mois deja payes) : la '
      'raison de chacun, ni total, ni « Payer »', (WidgetTester tester) async {
    final ServeurPaiement serveur = ServeurPaiement(<ProfilServeur>[
      ProfilServeur(_mariam, 'Mariam', accesOffertJusquA: '2027-03-31'),
      ProfilServeur(_ibrahim, 'Ibrahim'),
    ]);
    await _ouvrir(tester, serveur, <String>[_mariam]);

    expect(
      find.text(
        t.adulte.recharge.explication.synthese.limiteAccesOffert(mois: 'mars'),
      ),
      findsOneWidget,
    );
    // Une seule phrase par profil : la raison connue, sinon « rien a payer ».
    expect(
      find.text(t.adulte.recharge.explication.synthese.rienAPayer),
      findsOneWidget,
    );
    expect(find.byType(Checkbox), findsNothing);
    expect(_payer, findsNothing);
    expect(find.byKey(RechargeFoyerPage.totalKey), findsNothing);
    expect(find.byKey(RechargeFoyerPage.moyenKey), findsNothing);
    expect(find.text(t.adulte.recharge.raisonAucun), findsNothing);
    expect(find.text(t.adulte.recharge.raisonMontant), findsNothing);
    expect(serveur.verifications, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
