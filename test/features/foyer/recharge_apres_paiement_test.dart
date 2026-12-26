// PAIEMENT-ECRANS (regle du directeur, 24/12/2026 : un mois paye n'est plus
// payable, d'ou qu'on revienne) : la liste des profils a
// payer se relit a chaque ouverture de Paiement et apres tout paiement, quelle
// que soit la sortie.
//
// Avant ce lot, la liste restait celle de la premiere ouverture : apres un
// paiement, le mois paye se reproposait, et la verification partait avec un
// montant que le serveur ne propose plus. Noms et montants inventes.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/finance/suivi_paiement.dart';
import 'package:rewayah_academy/core/fraicheur/relecture_page.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/foyer/invitation_conjoint.dart';

import '../../router/support_routeur.dart' show stabiliser;
import '../../support/demo/finance_demo.dart';
import 'support_serveur_paiement.dart';

const String _mariam = DonneesFinanceDemo.mariamId;
const String _ibrahim = DonneesFinanceDemo.ibrahimId;

/// Mariam doit 18,75 $ pour decembre ; decembre paye, janvier coute 47,25 $.
ServeurPaiement _serveur({bool formulaire = false}) =>
    ServeurPaiement(<ProfilServeur>[
      ProfilServeur(_mariam, 'Mariam', du: 1875, suivant: 4725),
      ProfilServeur(_ibrahim, 'Ibrahim', suivant: 5500),
    ], formulaire: formulaire);

final Finder _payer = find.byKey(RechargeFoyerPage.payerKey);
final Finder _suivre = find.byKey(RechargeFoyerPage.suivreKey);

bool _coche(WidgetTester tester, String id) =>
    tester.widget<Checkbox>(find.byKey(RechargeFoyerPage.caseDe(id))).value ??
    false;

/// Ouvre Paiement comme le Foyer le fait : une page empilee, Mariam cochee.
Future<void> _ouvrir(WidgetTester tester, Paiement app) async {
  unawaited(app.routeur.push(Routes.rechargePour(<String>[_mariam])));
  await stabiliser(tester);
}

void main() {
  testWidgets('decembre paye, puis Paiement rouvert : la liste est relue, '
      'janvier est propose, l ancien montant ne part plus', (
    WidgetTester tester,
  ) async {
    final ServeurPaiement serveur = _serveur();
    final Paiement app = await monterPaiement(tester, serveur);
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    await _ouvrir(tester, app);
    expect(texte('18,75'), findsWidgets);
    await toucher(tester, _payer);
    expect(app.lieu.queryParameters['commande'], 'c1');
    serveur.crediter();
    await toucher(tester, find.byKey(ResultatRechargePage.actualiserKey));
    expect(
      find.byKey(ResultatRechargePage.etatKey(EtatPaiement.termine)),
      findsOneWidget,
    );
    await toucher(tester, find.byKey(ResultatRechargePage.revenirKey));
    final int avant = serveur.verifications.length;

    await _ouvrir(tester, app);
    expect(texte('18,75'), findsNothing);
    expect(texte('janvier'), findsWidgets);
    expect(find.text(t.adulte.recharge.verificationEchecTitre), findsNothing);
    expect(texte('47,25'), findsWidgets);
    expect(serveur.verifications.skip(avant), <List<(String, int)>>[
      <(String, int)>[(_mariam, 4725)],
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('une part du mois est deja versee : le detail la dit, et la '
      'somme payee est celle du total', (WidgetTester tester) async {
    final ServeurPaiement serveur = ServeurPaiement(<ProfilServeur>[
      ProfilServeur(_mariam, 'Mariam', suivant: 5500, verse: 1000),
      ProfilServeur(_ibrahim, 'Ibrahim', suivant: 5500),
    ]);
    final Paiement app = await monterPaiement(tester, serveur);
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    await _ouvrir(tester, app);
    await toucher(tester, find.byKey(RechargeFoyerPage.detailLienDe(_mariam)));
    final Finder detail = find.byKey(RechargeFoyerPage.detailDe(_mariam));
    for (final String mot in <String>[
      t.adulte.recharge.explication.ligne.solde,
      '55',
      '10',
      '45',
    ]) {
      expect(
        find.descendant(of: detail, matching: texte(mot)),
        findsOneWidget,
        reason: mot,
      );
    }
    expect(serveur.verifications.last, <(String, int)>[(_mariam, 4500)]);
  });

  testWidgets('decembre paye par un autre parent : rouvrir Paiement relit la '
      'liste, sans autre geste', (WidgetTester tester) async {
    final ServeurPaiement serveur = _serveur();
    final Paiement app = await monterPaiement(tester, serveur);
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    await _ouvrir(tester, app);
    app.routeur.pop();
    await stabiliser(tester);
    // Le Foyer lit la liste lui aussi : seule compte la relecture d'ouverture.
    final int lues = serveur.lectures;
    serveur.regler(<String>[_mariam]);

    await _ouvrir(tester, app);
    expect(serveur.lectures, lues + 1);
    expect(texte('18,75'), findsNothing);
    expect(texte('janvier'), findsWidgets);
    expect(serveur.verifications.last, <(String, int)>[(_mariam, 4725)]);
    expect(find.text(t.adulte.recharge.verificationEchecTitre), findsNothing);
  });

  testWidgets('la liste se relit : ni l ancien montant a l ecran, ni l ancien '
      'choix envoye pendant l attente', (WidgetTester tester) async {
    final ServeurPaiement serveur = _serveur();
    final Paiement app = await monterPaiement(tester, serveur);
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    await _ouvrir(tester, app);
    app.routeur.pop();
    await stabiliser(tester);
    final int avant = serveur.verifications.length;
    final int lues = serveur.lectures;
    serveur
      ..regler(<String>[_mariam])
      ..attente = Completer<void>();

    await _ouvrir(tester, app);
    expect(serveur.lectures, lues + 1);
    expect(texte('18,75'), findsNothing);
    expect(_payer, findsNothing);
    expect(serveur.verifications, hasLength(avant));

    serveur.attente!.complete();
    await stabiliser(tester);
    expect(texte('janvier'), findsWidgets);
    expect(serveur.verifications.last, <(String, int)>[(_mariam, 4725)]);
  });

  testWidgets('la relecture echoue : l echec est dit, jamais l ancien montant, '
      'et Reessayer relit', (WidgetTester tester) async {
    final ServeurPaiement serveur = _serveur();
    final Paiement app = await monterPaiement(tester, serveur);
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    await _ouvrir(tester, app);
    app.routeur.pop();
    await stabiliser(tester);
    final int avant = serveur.verifications.length;
    serveur
      ..regler(<String>[_mariam])
      ..panneLecture = StateError('panne');

    await _ouvrir(tester, app);
    expect(texte('18,75'), findsNothing);
    expect(_payer, findsNothing);
    expect(serveur.verifications, hasLength(avant));
    serveur.panneLecture = null;
    await toucher(tester, find.text(t.commun.etats.actions.reessayer).first);
    expect(texte('janvier'), findsWidgets);
    expect(serveur.verifications.last, <(String, int)>[(_mariam, 4725)]);
  });

  testWidgets('hors ligne a l ouverture : la liste d avant se lit, rien ne se '
      'paie ; le reseau revenu, elle est relue avant toute verification', (
    WidgetTester tester,
  ) async {
    final ServeurPaiement serveur = _serveur();
    final Paiement app = await monterPaiement(tester, serveur);
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    await _ouvrir(tester, app);
    app.routeur.pop();
    await stabiliser(tester);
    app.reseau.add(true);
    await stabiliser(tester);
    final int avant = serveur.verifications.length;
    final int lectures = serveur.lectures;
    serveur.regler(<String>[_mariam]);

    await _ouvrir(tester, app);
    expect(find.byKey(RechargeFoyerPage.profilsKey), findsOneWidget);
    expect(serveur.lectures, lectures);
    expect(serveur.verifications, hasLength(avant));
    expect(find.text(t.adulte.recharge.horsLignePayer), findsOneWidget);

    app.reseau.add(false);
    await stabiliser(tester);
    expect(serveur.lectures, lectures + 1);
    expect(serveur.verifications.skip(avant), <List<(String, int)>>[
      <(String, int)>[(_mariam, 4725)],
    ]);
    expect(texte('18,75'), findsNothing);
    expect(texte('janvier'), findsWidgets);
  });

  testWidgets('paye, puis sorti sans « Retour aux soldes » : les finances sont '
      'relues quand meme', (WidgetTester tester) async {
    final ServeurPaiement serveur = _serveur();
    final FinancesComptees finances = FinancesComptees();
    final Paiement app = await monterPaiement(
      tester,
      serveur,
      finances: finances,
    );
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    await _ouvrir(tester, app);
    await toucher(tester, _payer);
    final int avant = finances.lectures;
    serveur.crediter();
    await toucher(tester, find.byKey(ResultatRechargePage.actualiserKey));
    // La barre du bas : aucun « Retour aux soldes » touche.
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    expect(finances.lectures, greaterThan(avant));
  });

  testWidgets('retour du navigateur sur un paiement parti, pas encore '
      'confirme : « Suivre le paiement », jamais un second « Payer »', (
    WidgetTester tester,
  ) async {
    final ServeurPaiement serveur = _serveur();
    final Paiement app = await monterPaiement(tester, serveur);
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    await _ouvrir(tester, app);
    await toucher(tester, _payer);
    final int avant = serveur.verifications.length;

    app.routeur.go(Routes.rechargePour(<String>[_mariam]));
    await stabiliser(tester);
    expect(_payer, findsNothing);
    expect(_suivre, findsOneWidget);
    expect(serveur.verifications, hasLength(avant));
    await toucher(tester, _suivre);
    expect(app.lieu.queryParameters['commande'], 'c1');
    expect(serveur.paiements, 1);
  });

  testWidgets('retour du navigateur sur un paiement confirme : la page est '
      'relue, rien n est recoche tout seul', (WidgetTester tester) async {
    final ServeurPaiement serveur = _serveur();
    final Paiement app = await monterPaiement(tester, serveur);
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    await _ouvrir(tester, app);
    await toucher(tester, _payer);
    final int avant = serveur.verifications.length;
    serveur.crediter();
    await toucher(tester, find.byKey(ResultatRechargePage.actualiserKey));

    app.routeur.go(Routes.rechargePour(<String>[_mariam]));
    await stabiliser(tester);
    expect(_suivre, findsNothing);
    expect(texte('18,75'), findsNothing);
    expect(_coche(tester, _mariam), isFalse);
    expect(find.text(t.adulte.recharge.raisonAucun), findsOneWidget);
    expect(serveur.verifications, hasLength(avant));
    // La famille choisit elle-meme de payer janvier.
    await toucher(tester, find.byKey(RechargeFoyerPage.caseDe(_mariam)));
    expect(serveur.verifications.last, <(String, int)>[(_mariam, 4725)]);
  });

  testWidgets('Paiement reste ouvert sur un autre appareil : au retour dans '
      'l application, la liste se relit', (WidgetTester tester) async {
    final ServeurPaiement serveur = _serveur();
    final Paiement app = await monterPaiement(tester, serveur);
    app.routeur.go(Routes.tuteurFoyer);
    await stabiliser(tester);
    await _ouvrir(tester, app);
    expect(texte('18,75'), findsWidgets);
    serveur.regler(<String>[_mariam]);

    app.conteneur.read(relectureGeneraleProvider)();
    await stabiliser(tester);
    expect(texte('18,75'), findsNothing);
    expect(texte('janvier'), findsWidgets);
    expect(serveur.verifications.last, <(String, int)>[(_mariam, 4725)]);
  });
}
