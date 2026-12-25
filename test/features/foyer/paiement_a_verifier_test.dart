// Un paiement recu d'une autre somme que celle demandee ne se paie pas une
// seconde fois. Sur chaque ecran de la famille : la carte « a verifier », aucun
// geste de payer pour cet eleve, les autres inchanges ; et, contre la base
// d'aujourd'hui (cles absentes), tout comme avant.

import 'dart:async';

import 'package:flutter/foundation.dart' show Key;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_dette_famille.dart';
import 'package:rewayah_academy/core/capacites/port_recharge_foyer.dart';
import 'package:rewayah_academy/core/finance/dette_famille.dart';
import 'package:rewayah_academy/core/finance/explication_recharge.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/lien_fleche.dart';
import 'package:rewayah_academy/features/compte/carte_a_regler.dart';
import 'package:rewayah_academy/features/compte/paiements_page.dart';
import 'package:rewayah_academy/features/foyer/bandeau_a_verifier.dart';
import 'package:rewayah_academy/features/foyer/fiche/finances_page.dart';
import 'package:rewayah_academy/features/foyer/finances_foyer.dart';
import 'package:rewayah_academy/features/foyer/foyer_page.dart';
import 'package:rewayah_academy/features/foyer/invitation_conjoint.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../router/support_routeur.dart' show stabiliser;
import '../../support/demo/finance_demo.dart';
import 'support_serveur_paiement.dart';

const String _mariam = DonneesFinanceDemo.mariamId;
const String _ibrahim = DonneesFinanceDemo.ibrahimId;

class _Dette implements PortDetteFamille {
  const _Dette(this.json);

  final Map<String, Object?> json;

  @override
  Future<DetteFamille> lire() async => DetteFamille.depuisJson(json);
}

/// Mariam seule, dont les finances comptent encore le mois comme du.
class _Seule extends PaiementsFoyerFinanceDemo {
  const _Seule() : super(JeuFoyerFinance.aucunPaiement);

  @override
  Future<FinancesFoyer> finances() async {
    final FinancesFoyer f = DonneesFinanceDemo.finances(jeu);
    return FinancesFoyer(
      synthese: f.synthese,
      profils: <FinancesProfil>[
        f.profils.firstWhere((FinancesProfil p) => p.profilId == _mariam),
      ],
    );
  }
}

/// Mariam a un paiement a verifier ; Ibrahim doit son mois.
ServeurPaiement _serveur({bool aVerifier = true, int? recu = 4000}) =>
    ServeurPaiement(<ProfilServeur>[
      ProfilServeur(
        _mariam,
        'Mariam',
        du: aVerifier ? 0 : 5500,
        aVerifier: aVerifier ? aVerifierJson(recu: recu) : null,
      ),
      ProfilServeur(_ibrahim, 'Ibrahim', du: 5500),
    ]);

/// Les finances du serveur comptent encore le mois de chacun comme du.
const PaiementsFoyerFinanceDemo _dus = PaiementsFoyerFinanceDemo(
  JeuFoyerFinance.aucunPaiement,
);

Future<Paiement> _ouvrir(
  WidgetTester tester,
  ServeurPaiement serveur,
  String adresse, {
  List<Override> surcharges = const <Override>[],
}) async {
  final Paiement p = await monterPaiement(
    tester,
    serveur,
    finances: _dus,
    surcharges: surcharges,
  );
  p.routeur.go(Routes.tuteurFoyer);
  await stabiliser(tester);
  if (adresse != Routes.tuteurFoyer) {
    unawaited(p.routeur.push(adresse));
    await stabiliser(tester);
  }
  return p;
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('la lecture', () {
    test('les sommes sont celles du serveur ; recu inconnu reste inconnu', () {
      final PaiementAVerifier p = PaiementAVerifier(
        reference: 'RWY-TEST-7',
        depuis: DateTime(2026, 12, 24),
        demande: const Montant(5500, 'USD'),
        recu: const Montant(4000, 'USD'),
      );
      expect(phraseAVerifier(p), contains('40'));
      expect(phraseAVerifier(p), contains('55'));
      final String inconnu = phraseAVerifier(
        PaiementAVerifier(
          reference: p.reference,
          depuis: p.depuis,
          demande: p.demande,
        ),
      );
      expect(inconnu, isNot(contains('40')));
      expect(inconnu.trim(), isNotEmpty);
    });

    test('un paiement a verifier n est jamais payable, meme si des montants '
        'sont proposes', () {
      final PaiementAVerifier p = PaiementAVerifier(
        reference: 'r',
        depuis: DateTime(2026),
        demande: const Montant(5500, 'USD'),
      );
      const List<Montant> montants = <Montant>[Montant(5500, 'USD')];
      expect(
        BeneficiaireRecharge(
          id: 'e',
          prenom: 'E',
          montantsProposes: montants,
          aVerifier: p,
        ).payable,
        isFalse,
      );
      expect(
        const BeneficiaireRecharge(
          id: 'e',
          prenom: 'E',
          montantsProposes: montants,
        ).payable,
        isTrue,
      );
    });

    test('les frais : lus meme quand `lignes` est vide, faux sans la cle', () {
      expect(
        DetteFamille.depuisJson(const <String, Object?>{
          'ouverte': false,
          'lignes': <Object?>[],
          'a_verifier': true,
        }).aVerifier,
        isTrue,
      );
      expect(
        DetteFamille.depuisJson(const <String, Object?>{
          'ouverte': false,
          'lignes': <Object?>[],
        }).aVerifier,
        isFalse,
      );
    });
  });

  group('la page de paiement', () {
    testWidgets('la carte remplace « Rien a payer », aucun choix pour cet '
        'enfant, l autre inchange', (WidgetTester tester) async {
      await _ouvrir(tester, _serveur(), Routes.tuteurFoyerRecharge);
      final Finder carte = find.byKey(RechargeFoyerPage.explicationDe(_mariam));
      expect(
        find.descendant(
          of: carte,
          matching: texte(t.adulte.recharge.resultat.aVerifierTitre),
        ),
        findsOneWidget,
      );
      expect(texte('RWY-TEST-7'), findsOneWidget);
      expect(find.byKey(RechargeFoyerPage.caseDe(_mariam)), findsNothing);
      expect(find.byKey(RechargeFoyerPage.caseDe(_ibrahim)), findsOneWidget);
    });

    testWidgets(
      'la somme que le serveur suggere encore ne se lit pas comme une '
      'somme a payer',
      (WidgetTester tester) async {
        final ServeurPaiement serveur = ServeurPaiement(<ProfilServeur>[
          ProfilServeur(
            _mariam,
            'Mariam',
            du: 1875,
            aVerifier: aVerifierJson(),
          ),
          ProfilServeur(_ibrahim, 'Ibrahim', du: 5500),
        ]);
        await _ouvrir(tester, serveur, Routes.tuteurFoyerRecharge);
        expect(find.textContaining('18,75'), findsNothing);
        expect(find.textContaining('55'), findsWidgets);
      },
    );

    testWidgets('des frais a verifier se disent meme sans aucune dette', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        _serveur(),
        Routes.tuteurFoyerRecharge,
        surcharges: <Override>[
          portDetteFamilleProvider.overrideWithValue(
            const _Dette(<String, Object?>{
              'ouverte': false,
              'lignes': <Object?>[],
              'a_verifier': true,
            }),
          ),
        ],
      );
      expect(find.byKey(BandeauFraisAVerifier.cle), findsOneWidget);
      expect(find.byKey(RechargeFoyerPage.detteFamilleKey), findsNothing);
    });

    testWidgets('la base d aujourd hui : aucune carte, Mariam se paie', (
      WidgetTester tester,
    ) async {
      await _ouvrir(
        tester,
        _serveur(aVerifier: false),
        Routes.tuteurFoyerRecharge,
      );
      expect(texte(t.adulte.recharge.resultat.aVerifierTitre), findsNothing);
      expect(find.byKey(BandeauFraisAVerifier.cle), findsNothing);
      expect(find.byKey(RechargeFoyerPage.caseDe(_mariam)), findsOneWidget);
      expect(find.byKey(RechargeFoyerPage.caseDe(_ibrahim)), findsOneWidget);
    });
  });

  group('les autres ecrans qui invitaient a payer', () {
    testWidgets('le foyer : la phrase sur l enfant, et « À payer ce mois » '
        'n est plus une somme', (WidgetTester tester) async {
      await _ouvrir(tester, _serveur(), Routes.tuteurFoyer);
      expect(find.byKey(BandeauAVerifier.cle(_mariam)), findsOneWidget);
      expect(find.byKey(BandeauAVerifier.cle(_ibrahim)), findsNothing);
      // La pastille de Mariam, puis la synthese du mois.
      expect(texte(t.adulte.recharge.aVerifier.pastille), findsNWidgets(2));
    });

    testWidgets('le foyer, base d aujourd hui : rien de nouveau', (
      WidgetTester tester,
    ) async {
      await _ouvrir(tester, _serveur(aVerifier: false), Routes.tuteurFoyer);
      expect(find.byKey(BandeauAVerifier.cle(_mariam)), findsNothing);
      expect(texte(t.adulte.recharge.aVerifier.pastille), findsNothing);
    });

    for (final String adresse in <String>[
      Routes.tuteurFoyer,
      Routes.tuteurCompte,
      Routes.compteTuteurSousPage('paiements'),
    ]) {
      testWidgets('seul eleve, a verifier : aucun bouton de payer sur '
          '$adresse', (WidgetTester tester) async {
        final ServeurPaiement serveur = ServeurPaiement(<ProfilServeur>[
          _serveur().profils.first,
        ]);
        final Paiement p = await monterPaiement(
          tester,
          serveur,
          finances: const _Seule(),
        );
        p.routeur.go(Routes.tuteurFoyer);
        await stabiliser(tester);
        if (adresse != Routes.tuteurFoyer) {
          unawaited(p.routeur.push(adresse));
          await stabiliser(tester);
        }
        expect(
          texte(t.adulte.recharge.resultat.aVerifierTitre).evaluate().length +
              texte(t.adulte.recharge.aVerifier.pastille).evaluate().length,
          greaterThan(0),
        );
        expect(find.textContaining(RegExp('^Payer')), findsNothing);
      });
    }

    // Le second parent recoit l'avis lui aussi, mais le serveur lui refuse la
    // liste (42501) : la page dit qui peut payer, jamais une panne.
    testWidgets('le second parent, depuis l avis : qui peut payer', (
      WidgetTester tester,
    ) async {
      final ServeurPaiement serveur = _serveur()
        ..panneLecture = const PostgrestException(
          message: 'recharge reservee au titulaire du foyer',
          code: '42501',
        );
      await _ouvrir(tester, serveur, Routes.tuteurFoyerRecharge);
      expect(texte(t.adulte.recharge.refusTitulairePhrase), findsOneWidget);
      expect(find.text(t.commun.reessayer), findsNothing);
      expect(find.textContaining(RegExp('^Payer')), findsNothing);
      expect(serveur.paiements, 0);
    });

    // Tant que la liste se lit, le bouton est a sa place et attend ; ensuite il
    // sert, ou laisse la place a la carte. Jamais un vide, jamais un second
    // paiement ouvert entre-temps.
    for (final (String ecran, String adresse, Key bouton)
        in <(String, String, Key)>[
          (
            'l enfant',
            Routes.ficheEleveSousPage(_mariam, 'finances'),
            FinancesElevePage.rechargerKey,
          ),
          ('le Foyer', Routes.tuteurFoyer, SyntheseSoldesFoyer.rechargerKey),
          (
            'le Compte',
            Routes.compteTuteurSousPage('paiements'),
            PaiementsComptePage.rechargerKey,
          ),
        ]) {
      testWidgets('« Payer » attend a vue d oeil : $ecran', (
        WidgetTester tester,
      ) async {
        final ServeurPaiement serveur = _serveur()..attente = Completer<void>();
        final Paiement p = await _ouvrir(tester, serveur, adresse);
        ActionPrincipale lu() =>
            tester.widget<ActionPrincipale>(find.byKey(bouton));
        expect(lu().enCours, isTrue);
        final Uri avant = p.lieu;
        await tester.ensureVisible(find.byKey(bouton));
        await tester.tap(find.byKey(bouton), warnIfMissed: false);
        await stabiliser(tester);
        expect(p.lieu, avant);
        if (ecran == 'le Foyer') {
          final LienFleche lien = tester.widget<LienFleche>(
            find.byKey(FoyerPage.rechargerPourKey(_mariam)),
          );
          expect(lien.enCours, isTrue);
        }
        serveur.attente!.complete();
        await stabiliser(tester);
        if (ecran == 'l enfant') {
          expect(find.byKey(bouton), findsNothing);
          expect(texte('RWY-TEST-7'), findsOneWidget);
        } else {
          // Ibrahim, lui, a de quoi payer.
          expect(lu().enCours, isFalse);
        }
      });
    }

    for (final bool aVerifier in <bool>[true, false]) {
      testWidgets('les finances de l enfant, a verifier: $aVerifier', (
        WidgetTester tester,
      ) async {
        await _ouvrir(
          tester,
          _serveur(aVerifier: aVerifier),
          Routes.ficheEleveSousPage(_mariam, 'finances'),
        );
        expect(
          find.byKey(FinancesElevePage.rechargerKey),
          aVerifier ? findsNothing : findsOneWidget,
        );
        expect(texte('RWY-TEST-7'), aVerifier ? findsOneWidget : findsNothing);
      });

      testWidgets('le Compte, a verifier: $aVerifier', (
        WidgetTester tester,
      ) async {
        await _ouvrir(
          tester,
          ServeurPaiement(<ProfilServeur>[
            _serveur(aVerifier: aVerifier).profils.first,
          ]),
          Routes.tuteurCompte,
        );
        expect(find.byKey(CarteAReglerCompte.cle), findsOneWidget);
        expect(
          find.byKey(BandeauAVerifier.cle(_mariam)),
          aVerifier ? findsOneWidget : findsNothing,
        );
      });

      testWidgets('Compte, Paiements, a verifier: $aVerifier', (
        WidgetTester tester,
      ) async {
        await _ouvrir(
          tester,
          _serveur(aVerifier: aVerifier),
          Routes.compteTuteurSousPage('paiements'),
        );
        expect(
          find.byKey(BandeauAVerifier.cle(_mariam)),
          aVerifier ? findsOneWidget : findsNothing,
        );
      });
    }
  });
}
