// Ou en est un remboursement, partout ou le paiement se montre. Directeur,
// 24/12/2026 : « visible par l'eleve, la famille et la direction ».
//
//  1. Chaque etape a sa phrase vraie, sur de vraies reponses de la base ; une
//     date que le serveur n'a pas ne s'invente pas.
//  2. La meme phrase sous le paiement dans les mouvements d'un eleve, dans ses
//     finances, dans les dernieres transactions du foyer et chez l'eleve
//     adulte ; « Voir le paiement » ouvre son detail.
//  3. Ce que l'academie offre se lit au journal en mots simples.
//  4. La base d'avant : le journal reste comme avant.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/demandes_remboursement_supabase.dart';
import 'package:rewayah_academy/core/capacites/rpc_finance_supabase.dart';
import 'package:rewayah_academy/core/finance/mouvements_profil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/features/foyer/fiche/finances_page.dart';
import 'package:rewayah_academy/features/foyer/fiche/mouvements_page.dart';
import 'package:rewayah_academy/features/foyer/remboursement_paiement.dart';

import 'support_remboursement.dart';

/// La phrase d'une demande de la base, le 24 decembre 2026 a Paris.
String? _phrase(Map<String, dynamic> demande, {bool avecMotif = true}) {
  poserMonHorlogePourTest(horlogeParis);
  final String? dite = phraseDemande(
    demandeRemboursementJson(demande),
    avecMotif: avecMotif,
  );
  return dite == null ? null : simple(dite);
}

/// Le libelle de chaque ecriture du compte [cle].
List<String> _journal(String cle) => <String>[
  for (final MouvementProfil m in mouvementsJson(
    objet(objet(reponsesServeur()['comptes'])[cle])['mouvements'],
  ))
    libelleMouvement(m),
];

void main() {
  group('chaque etape a sa phrase vraie', () {
    final Map<String, dynamic> retractation = <String, dynamic>{
      ...objets(
        objet(objet(reponsesServeur()['comptes'])['sortie'])['demandes'],
      ).first,
      'etat': 'demandee',
      'decideLe': null,
      'rembourseLe': null,
    };

    test('demandee : la somme prevue quand elle est connue, et qui decide', () {
      expect(
        _phrase(retractation),
        'Remboursement de 46,54 \$ demandé le 24 décembre 2026. La direction '
        'lit votre demande et décide.',
      );
      expect(
        _phrase(<String, dynamic>{...retractation, 'montant': null}),
        'Remboursement demandé le 24 décembre 2026. La direction lit votre '
        'demande et décide.',
      );
    });

    test('acceptee : l argent n est pas dit parti', () {
      final Map<String, dynamic> acceptee = <String, dynamic>{
        ...retractation,
        'etat': 'acceptee',
        'decideLe': '2026-12-26T09:00:00Z',
      };
      expect(
        _phrase(acceptee),
        'Demande acceptée le 26 décembre 2026 : 46,54 \$ vous seront rendus '
        'sur le moyen de paiement utilisé.',
      );
      // La direction rend d'elle-meme : la famille n'a rien demande.
      expect(
        _phrase(<String, dynamic>{...acceptee, 'classe': null}),
        'Remboursement de 46,54 \$ demandé par la direction le 26 décembre '
        '2026.',
      );
    });

    test('envoyee, remboursee, echec : une date absente ne s invente pas', () {
      final Map<String, dynamic> envoyee = <String, dynamic>{
        ...retractation,
        'etat': 'envoyee',
        'envoyeLe': '2026-12-26T09:00:00Z',
      };
      expect(
        _phrase(envoyee),
        contains('envoyé à votre banque le 26 décembre'),
      );
      expect(
        _phrase(<String, dynamic>{...envoyee, 'envoyeLe': null}),
        startsWith('Remboursement de 46,54 \$ envoyé à votre banque. Il'),
      );
      final Map<String, dynamic> rendue = <String, dynamic>{
        ...retractation,
        'etat': 'remboursee',
        'rembourseLe': '2026-12-27T09:00:00Z',
      };
      expect(
        _phrase(rendue),
        startsWith('Remboursement de 46,54 \$ effectué le 27 décembre 2026.'),
      );
      expect(_phrase(rendue), contains('5 à 10 jours ouvrés'));
      expect(
        _phrase(<String, dynamic>{...rendue, 'rembourseLe': null}),
        startsWith('Remboursement de 46,54 \$ effectué. Il'),
      );
      // Rendu a la main : la banque de la carte n'y est pour rien.
      expect(
        _phrase(<String, dynamic>{...rendue, 'moyen': 'autrement'}),
        'Remboursement de 46,54 \$ effectué le 27 décembre 2026.',
      );
      expect(
        _phrase(<String, dynamic>{...retractation, 'etat': 'echec'}),
        'Le remboursement de 46,54 \$ n\'a pas abouti ; l\'académie s\'en '
        'occupe.',
      );
    });

    test('refusee : le motif suit ; long, il se coupe entre deux mots', () {
      final Map<String, dynamic> refusee = <String, dynamic>{
        ...retractation,
        'etat': 'refusee',
        'decideLe': '2026-12-26T09:00:00Z',
        'motif': 'Le mois a commencé.',
      };
      expect(
        _phrase(refusee),
        'Demande de remboursement refusée le 26 décembre 2026. Le mois a '
        'commencé.',
      );
      expect(
        _phrase(refusee, avecMotif: false),
        'Demande de remboursement refusée le 26 décembre 2026.',
      );
      final String longue = _phrase(<String, dynamic>{
        ...refusee,
        'motif': 'Une phrase de la direction. ' * 20,
      })!;
      expect(longue, endsWith('…'));
      expect(longue.length, lessThan(170));
    });

    test('retiree : rien a dire', () {
      expect(
        _phrase(<String, dynamic>{...retractation, 'etat': 'retiree'}),
        isNull,
      );
    });
  });

  group('la meme phrase partout ou le paiement se montre', () {
    const String phrase =
        'Remboursement de 46,54 \$ effectué le 24 décembre 2026.';

    testWidgets('mouvements d un eleve, au telephone : la phrase, puis '
        '« Voir le paiement »', (WidgetTester tester) async {
      await ouvrirCompte(
        tester,
        ServeurRemboursement.compte('sortie'),
        Routes.ficheEleveSousPage(eleveDuCompte, 'mouvements'),
      );
      const String id = '341';
      expect(
        simple(texteDe(tester, ClesRemboursement.phrase(id))),
        startsWith(phrase),
      );
      // Le paiement porte deja son remboursement : une seule phrase.
      expect(find.byKey(PhraseRemboursement.cle(id)), findsNothing);

      final Finder voir = find.byKey(ClesRemboursement.voirPaiement(id));
      await tester.ensureVisible(voir);
      await tester.tap(voir);
      await tester.pumpAndSettle();
      expect(find.text('Paiement du 24 décembre 2026'), findsOneWidget);
      expect(find.byKey(ClesRemboursement.bloc), findsOneWidget);
    });

    testWidgets('mouvements d un eleve, au bureau : la phrase sous la ligne, '
        'le paiement dans sa colonne', (WidgetTester tester) async {
      await ouvrirCompte(
        tester,
        ServeurRemboursement.compte('sortie'),
        Routes.ficheEleveSousPage(eleveDuCompte, 'mouvements'),
        taille: const Size(1440, 900),
      );
      expect(
        simple(texteDe(tester, ClesRemboursement.phrase('341'))),
        startsWith(phrase),
      );
      // Sans recu a montrer, la colonne porte le paiement.
      expect(find.text(t.remboursement.colonne), findsOneWidget);
      expect(find.text(t.ficheEleve.mouvements.colonne.recu), findsNothing);
      // Un seul paiement : un seul lien.
      expect(find.text(t.remboursement.voirPaiement), findsOneWidget);
    });

    testWidgets('finances d un eleve, au bureau : la phrase sous le paiement', (
      WidgetTester tester,
    ) async {
      final ServeurRemboursement serveur = ServeurRemboursement.compte(
        'sortie',
      );
      // Le paiement est parmi les derniers mouvements.
      serveur.mouvements = serveur.mouvements.reversed.toList();
      await ouvrirCompte(
        tester,
        serveur,
        Routes.ficheEleveSousPage(eleveDuCompte, 'finances'),
        taille: const Size(1440, 900),
      );
      expect(
        find.descendant(
          of: find.byKey(FinancesElevePage.historiqueKey),
          matching: find.byKey(ClesRemboursement.phrase('341')),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'dernieres transactions du foyer : la phrase sous le paiement',
      (WidgetTester tester) async {
        final ServeurRemboursement serveur = ServeurRemboursement.compte(
          'sortie',
        );
        serveur.mouvements = serveur.mouvements.reversed.toList();
        await ouvrirCompte(
          tester,
          serveur,
          Routes.tuteurFoyer,
          taille: const Size(1440, 1800),
        );
        expect(
          simple(texteDe(tester, ClesRemboursement.phrase('341'))),
          startsWith(phrase),
        );
      },
    );

    testWidgets('eleve adulte : la phrase, et de quoi demander', (
      WidgetTester tester,
    ) async {
      final ServeurRemboursement serveur = ServeurRemboursement.compte(
        'sortie',
      );
      await ouvrirCompte(
        tester,
        serveur,
        Routes.eleveFinancesMouvements,
        adulte: true,
      );
      expect(
        simple(texteDe(tester, ClesRemboursement.phrase('341'))),
        startsWith(phrase),
      );
      final Finder voir = find.byKey(ClesRemboursement.voirPaiement('341'));
      await tester.ensureVisible(voir);
      await tester.tap(voir);
      await tester.pumpAndSettle();
      expect(find.byKey(ClesRemboursement.demander), findsOneWidget);
    });
  });

  group('ce que l academie offre se lit au journal', () {
    test('une part offerte, en mots simples', () {
      expect(_journal('geste'), <String>[
        'Offert par l\'académie',
        'Remboursement',
        'Débit de séance',
        'Recharge',
      ]);
    });

    test('la banque refuse : la part offerte s annule, et cela se dit', () {
      expect(_journal('geste_refuse').first, 'Part offerte annulée');
    });

    test('un avoir ordinaire garde son nom', () {
      expect(_journal('sortie'), contains('Avoir'));
      expect(_journal('sortie'), isNot(contains('Offert par l\'académie')));
    });
  });

  group('la base d avant : tout reste comme avant, sans erreur', () {
    for (final (String ou, String route, bool adulte)
        in <(String, String, bool)>[
          (
            'mouvements d un eleve',
            Routes.ficheEleveSousPage(eleveDuCompte, 'mouvements'),
            false,
          ),
          (
            'finances d un eleve',
            Routes.ficheEleveSousPage(eleveDuCompte, 'finances'),
            false,
          ),
          ('le foyer', Routes.tuteurFoyer, false),
          ('l eleve adulte', Routes.eleveFinancesMouvements, true),
        ]) {
      testWidgets(ou, (WidgetTester tester) async {
        final ServeurRemboursement serveur = ServeurRemboursement.compte(
          'sortie',
        )..fonctionsAbsentes = true;
        // Le paiement est parmi les derniers mouvements.
        serveur.mouvements = serveur.mouvements.reversed.toList();
        await ouvrirCompte(
          tester,
          serveur,
          route,
          adulte: adulte,
          taille: const Size(1440, 1800),
        );
        expect(serveur.recus('mes_demandes_remboursement'), isNotEmpty);
        // La phrase que le paiement portait deja, et la colonne d'avant.
        final Finder avant = find.byKey(PhraseRemboursement.cle('341'));
        expect(avant, findsOneWidget);
        expect(
          simple(texteDe(tester, PhraseRemboursement.cle('341'))),
          startsWith('Remboursement de 46,54 \$ envoyé à votre banque le 24'),
        );
        expect(find.text(t.remboursement.colonne), findsNothing);
        expect(find.byKey(ClesRemboursement.phrase('341')), findsNothing);
        expect(find.text(t.remboursement.voirPaiement), findsNothing);
        expect(find.byKey(ClesRemboursement.relireSuivi), findsNothing);
        // Rien n'est demande a sa place.
        expect(serveur.recus('remboursement_demander'), isEmpty);
        expect(tester.takeException(), isNull);
      });
    }

    // L'application ne sait pas encore quelle base lui repondra : la phrase est
    // vraie dans les deux cas, et « Reessayer » relit.
    for (final (String ou, String route, bool adulte)
        in <(String, String, bool)>[
          (
            'mouvements d un eleve',
            Routes.ficheEleveSousPage(eleveDuCompte, 'mouvements'),
            false,
          ),
          ('l eleve adulte', Routes.eleveFinancesMouvements, true),
        ]) {
      testWidgets('$ou : une lecture coupee se dit, puis disparait', (
        WidgetTester tester,
      ) async {
        final ServeurRemboursement serveur = ServeurRemboursement.compte(
          'sortie',
        )..echecDemandes = TimeoutException('sans reponse');
        await ouvrirCompte(tester, serveur, route, adulte: adulte);
        expect(find.text(t.remboursement.erreurSuivi), findsOneWidget);
        expect(find.text(t.remboursement.voirPaiement), findsNothing);
        serveur.fonctionsAbsentes = true;
        await tester.ensureVisible(find.byKey(ClesRemboursement.relireSuivi));
        await tester.tap(find.byKey(ClesRemboursement.relireSuivi));
        await tester.pumpAndSettle();
        expect(serveur.recus('mes_demandes_remboursement'), hasLength(2));
        expect(find.byKey(ClesRemboursement.relireSuivi), findsNothing);
        expect(find.text(t.remboursement.erreurSuivi), findsNothing);
        expect(find.text(t.remboursement.voirPaiement), findsNothing);
        expect(find.byKey(PhraseRemboursement.cle('341')), findsOneWidget);
      });
    }

    test('la phrase d une lecture coupee ne parle pas de '
        'remboursement', () async {
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      for (final (AppLocale langue, String mot) in <(AppLocale, String)>[
        (AppLocale.fr, 'rembours'),
        (AppLocale.ar, 'استرداد'),
        (AppLocale.en, 'refund'),
      ]) {
        await LocaleSettings.setLocale(langue);
        expect(
          t.remboursement.erreurSuivi.toLowerCase(),
          isNot(contains(mot)),
          reason: langue.languageCode,
        );
      }
    });
  });
}
