// La direction rend un paiement d'elle-meme, depuis « Rembourser » (Finance >
// Paiements) : le paiement, la raison, ce que le contrat prevoit, puis le meme
// geste que dans « A valider ». Les ecrans et les adaptateurs sont les vrais ;
// le serveur est en memoire et part de vraies reponses de la base. Directeur,
// 24/12/2026 : « Ce qui est paye est remboursable : demande avec une raison,
// validee par la direction, visible par l'eleve, la famille et la direction. »
//
// Une base d'avant, sans raison : `remboursement_direction_test.dart`.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/personnes_modifiees.dart';
import 'package:rewayah_academy/core/capacites/port_demandes_remboursement.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/comptable/ligne_activite.dart'
    show dateComptable;
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/decision_remboursement.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/formulaire_remboursement.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/paiements_page.dart';
import 'package:rewayah_academy/features/admin_finance/paiements/remboursement_direction.dart';

import '../foyer/support_remboursement.dart' show objet, refusBase, simple;
import 'a_valider/support_remboursement_direction.dart';
import 'reserve_delegation/support_direction.dart';

final Finder _agir = find.byKey(ClesDecisionRemboursement.agir);
final Finder _phrase = find.byKey(ClesDecisionRemboursement.phrase);
final Finder _somme = find.byKey(ClesFormulaireRemboursement.somme);
final Finder _motif = find.byKey(ClesFormulaireRemboursement.motif);
final Finder _reference = find.byKey(ClesFormulaireRemboursement.reference);
final Finder _quitte = find.byKey(ClesFormulaireRemboursement.quitte);
final Finder _garde = find.byKey(ClesFormulaireRemboursement.garde);
final Finder _voir = find.byKey(FeuilleRemboursement.cleVoirDemande);

Finder _raison(RaisonRemboursement r) =>
    find.byKey(FeuilleRemboursement.cleRaison(r));

Finder _impossible(RaisonRemboursement r) =>
    find.byKey(FeuilleRemboursement.cleImpossible(r));

Finder _paiement(String id) => find.byKey(FeuilleRemboursement.clePaiement(id));

/// Un montant tel que l'ecran l'ecrit.
String _argent(int mineur) => simple(formaterMontant(Montant(mineur, 'USD')));

/// Tout ce que dit la feuille.
String _feuille(WidgetTester tester) =>
    luSous(tester, find.byType(FeuilleRemboursement));

/// Ce qui est ecrit dans le champ [champ].
String _ecrit(WidgetTester tester, Finder champ) => tester
    .widget<EditableText>(
      find.descendant(of: champ, matching: find.byType(EditableText)),
    )
    .controller
    .text;

/// Le serveur dont le seul paiement est dans le delai, par carte.
ServeurDirection _unPaiement({Map<String, dynamic>? prevision}) {
  final ServeurDirection s = ServeurDirection(
    demandes: <Map<String, dynamic>>[],
  )..paiements = <Object?>[paiementDansLeDelai()];
  if (prevision != null) s.prevision = prevision;
  return s;
}

/// Un seul paiement, note a la main.
ServeurDirection _aLaMain() =>
    ServeurDirection(demandes: <Map<String, dynamic>>[])
      ..paiements = <Object?>[paiementListe(parCarte: false)]
      ..prevision = previsionDirection(
        'direction',
        champs: <String, dynamic>{
          'moyen': 'autrement',
          'paye': somme(11000),
          'dejaRendu': somme(2000),
          'reste': somme(9000),
        },
      );

void main() {
  final d = t.remboursement.direction;
  final p = t.admin.finance.pai;
  final v = t.comptable.validation;

  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.en);
  });
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  Future<void> toucher(WidgetTester tester, Finder cible) async {
    await tester.ensureVisible(cible);
    await tester.pumpAndSettle();
    await tester.tap(cible);
    await tester.pumpAndSettle();
  }

  /// Monte la page, puis ouvre « Rembourser » depuis la ligne de l'eleve.
  Future<ServeurDirection> ouvrir(
    WidgetTester tester,
    ServeurDirection serveur, {
    Size fenetre = const Size(390, 3600),
    bool horsLigne = false,
    double echelle = 1,
    TextDirection sens = TextDirection.ltr,
    bool attendre = true,
  }) async {
    taille(tester, fenetre);
    await tester.pumpWidget(
      hoteDirection(
        const PaiementsBloc(),
        horsLigne: horsLigne,
        echelle: echelle,
        sens: sens,
        surcharges: serveur.surcharges(),
      ),
    );
    await tester.pumpAndSettle();
    await toucher(
      tester,
      find.byKey(PaiementsBloc.cleMenuEleve(eleveRembourse)),
    );
    await tester.tap(find.text(t.admin.finance.pai.rembourser).last);
    if (attendre) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }
    return serveur;
  }

  /// Le bouton plein, puis « Oui » dans la seconde confirmation.
  Future<void> rendre(WidgetTester tester, {bool aLaMain = false}) async {
    await toucher(tester, _agir);
    await toucher(tester, find.text(aLaMain ? d.boutons.noterOui : p.rembOui));
  }

  ProviderContainer portee(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(PaiementsBloc)),
    listen: false,
  );

  group('ce que la direction lit avant de choisir', () {
    testWidgets(
      'le paiement, puis chaque raison avec sa somme et ce que devient la '
      'classe ; aucun bouton avant la raison',
      (WidgetTester tester) async {
        await ouvrir(tester, _unPaiement());
        final String lu = _feuille(tester);
        expect(lu, contains(simple(d.rendre.question)));
        // Un seul paiement : rien a choisir, son detail suffit.
        expect(_paiement('166'), findsNothing);
        expect(lu, contains('RWY-4A0AA78A'));
        expect(lu, contains(_argent(5500)));

        final String annulation = luSous(
          tester,
          _raison(RaisonRemboursement.retractation),
        );
        expect(annulation, contains(simple(d.raisons.retractation)));
        expect(
          annulation,
          contains(simple(d.rendre.conseillee(montant: _argent(4654)))),
        );
        expect(annulation, contains(simple(d.classe.sort)));
        for (final RaisonRemboursement libre in <RaisonRemboursement>[
          RaisonRemboursement.autre,
          RaisonRemboursement.academieArrete,
        ]) {
          expect(
            luSous(tester, _raison(libre)),
            contains(simple(d.rendre.choisirClasse)),
          );
        }
        // L'academie arrete : aucune somme conseillee, la direction choisit.
        final String arrete = luSous(
          tester,
          _raison(RaisonRemboursement.academieArrete),
        );
        expect(arrete, contains(simple(d.calcul.aSaisir)));
        expect(arrete, isNot(contains('\$')));
        // Aucune somme « juste » : chaque raison a la sienne.
        expect(lu, isNot(contains(simple(p.rembPropose))));

        expect(_agir, findsNothing);
        expect(phraseDuPied(tester), simple(d.manque.raison));
        expect(find.text(p.annuler), findsOneWidget);
      },
    );

    testWidgets('une raison qui ne vaut pas dit pourquoi, sans carte', (
      WidgetTester tester,
    ) async {
      await ouvrir(tester, _unPaiement());
      final c = t.remboursement.demande.causes;
      final Map<RaisonRemboursement, String> causes =
          <RaisonRemboursement, String>{
            RaisonRemboursement.pasCommence: c.coursCommences,
            RaisonRemboursement.enDouble: c.unSeulPaiement,
            RaisonRemboursement.mauvaiseSomme: c.sommeConforme,
            RaisonRemboursement.arret: c.moisCommence(date: '31 décembre 2026'),
          };
      for (final MapEntry<RaisonRemboursement, String> e in causes.entries) {
        expect(_raison(e.key), findsNothing, reason: e.key.code);
        expect(
          luSous(tester, _impossible(e.key)),
          contains(simple(e.value)),
          reason: e.key.code,
        );
      }
      // La phrase d'aide s'adresse a la famille : la direction ne s'ecrit pas.
      expect(
        _feuille(tester),
        isNot(contains(simple(t.remboursement.demande.ailleurs.aide))),
      );
    });

    testWidgets(
      'hors delai, aucune somme n’est prevue : la direction choisit',
      (WidgetTester tester) async {
        final ServeurDirection serveur =
            ServeurDirection(demandes: <Map<String, dynamic>>[])
              ..paiements = <Object?>[paiementListe()]
              ..prevision = previsionDirection(
                'direction_demandee',
                champs: <String, dynamic>{'demande': null},
              );
        await ouvrir(tester, serveur);
        expect(
          luSous(tester, _raison(RaisonRemboursement.autre)),
          contains(simple(d.calcul.libre)),
        );
        // Il reste une somme a rendre : « Rien a rendre » serait faux.
        expect(_feuille(tester), isNot(contains('Rien à rendre')));
        await toucher(tester, _raison(RaisonRemboursement.autre));
        expect(_ecrit(tester, _somme), isEmpty);
      },
    );
  });

  group('chaque raison part avec ce que la direction a decide', () {
    testWidgets(
      'annulation : la somme conseillee est ecrite, le bouton la dit, '
      'l’eleve quitte sa classe',
      (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(tester, _unPaiement());
        int signaux = 0;
        final ProviderSubscription<int> ecoute = portee(
          tester,
        ).listen<int>(personnesModifieesProvider, (int? _, int _) => signaux++);
        addTearDown(ecoute.close);

        await toucher(tester, _raison(RaisonRemboursement.retractation));
        expect(_feuille(tester), contains(simple(d.calcul.suivi)));
        expect(_ecrit(tester, _somme), '46,54');
        expect(_quitte, findsNothing);
        expect(_motif, findsNothing);
        expect(
          libelleDuPied(tester),
          simple(p.rembConfirmer(montant: _argent(4654))),
        );

        await toucher(tester, _agir);
        // La seconde confirmation redit la somme et ce qui suivra.
        expect(
          find.text(
            p.rembQuestion(
              montant: formaterMontant(const Montant(4654, 'USD')),
              prenom: 'Nour',
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.text('${d.consequence.sort} ${p.rembSansRetour}'),
          findsOneWidget,
        );
        expect(serveur.recus('remboursement_rendre'), isEmpty);
        await toucher(tester, find.text(p.rembOui));

        final Map<String, dynamic> recu = serveur
            .recus('remboursement_rendre')
            .single;
        expect(recu.remove('p_cle'), isA<String>());
        expect(recu, <String, dynamic>{
          'p_paiement': 166,
          'p_montant': 4654,
          'p_raison': 'retractation',
          'p_mot': null,
          'p_reste_en_classe': null,
          'p_reference': null,
        });
        expect(serveur.envois, <String>['envoi-1']);
        expect(serveur.recus('remboursement_confirmer'), isEmpty);
        expect(signaux, 1);

        // La feuille dit ou en est l'argent, avec les mots de « A valider ».
        final String lu = luSous(tester, find.byType(DemandeDecidee));
        expect(lu, contains(simple(d.etapes.envoyee)));
        expect(lu, isNot(contains(simple(d.etapes.remboursee))));
        expect(_agir, findsNothing);
        // Plus rien a choisir : le pied n'invite plus a choisir une raison.
        expect(_phrase, findsNothing);
        await toucher(tester, find.text(v.fermer));
        expect(find.byType(FeuilleRemboursement), findsNothing);
        // La liste derriere s'est relue.
        expect(
          serveur.recus('remboursement_eleves_remboursables').length,
          greaterThan(1),
        );
      },
    );

    for (final ({String raison, RaisonRemboursement r, String cas}) x
        in <({String raison, RaisonRemboursement r, String cas})>[
          (
            raison: 'pas_commence',
            r: RaisonRemboursement.pasCommence,
            cas: 'double',
          ),
          (raison: 'double', r: RaisonRemboursement.enDouble, cas: 'double'),
          (raison: 'arret', r: RaisonRemboursement.arret, cas: 'arret'),
          (
            raison: 'mauvaise_somme',
            r: RaisonRemboursement.mauvaiseSomme,
            cas: 'mauvaise_somme',
          ),
        ]) {
      testWidgets('${x.raison} : la somme du serveur, sans choix de classe', (
        WidgetTester tester,
      ) async {
        final Map<String, dynamic> prevision = previsionDirection(x.cas);
        final ServeurDirection serveur = await ouvrir(
          tester,
          _unPaiement(prevision: prevision),
        );
        final int attendu = x.raison == 'mauvaise_somme' ? 1650 : 5500;
        final String carte = luSous(tester, _raison(x.r));
        expect(
          carte,
          contains(simple(d.rendre.conseillee(montant: _argent(attendu)))),
        );
        expect(
          carte,
          contains(switch (x.r) {
            RaisonRemboursement.pasCommence => simple(d.classe.sort),
            RaisonRemboursement.arret => '31 décembre 2026',
            _ => simple(t.remboursement.demande.classe.reste),
          }),
        );
        await toucher(tester, _raison(x.r));
        expect(_quitte, findsNothing);
        await rendre(tester);
        final Map<String, dynamic> recu = serveur
            .recus('remboursement_rendre')
            .single;
        expect(recu['p_raison'], x.raison);
        expect(recu['p_montant'], attendu);
        expect(recu['p_reste_en_classe'], isNull);
        expect(recu['p_mot'], isNull);
      });
    }

    testWidgets(
      'l’academie arrete : les faits, puis la somme que la direction ecrit ; '
      'aucune n’est conseillee',
      (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(tester, _unPaiement());
        await toucher(tester, _raison(RaisonRemboursement.academieArrete));
        final String lu = _feuille(tester);
        expect(lu, contains('${d.faits.suivies}\n2'));
        expect(lu, contains('${d.faits.manquees}\n0'));
        expect(lu, contains('${d.faits.restantes}\n1'));
        // Aucun mois a venir n'est paye : la ligne serait un zero.
        expect(lu, isNot(contains(simple(d.faits.aVenir))));
        expect(_ecrit(tester, _somme), isEmpty);
        expect(_motif, findsNothing);
        expect(libelleDuPied(tester), simple(p.rembourser));
        // Les faits, la somme, puis la classe.
        expect(
          tester.getTopLeft(find.text(d.faits.suivies)).dy,
          lessThan(tester.getTopLeft(_somme).dy),
        );
        expect(
          tester.getTopLeft(_somme).dy,
          lessThan(tester.getTopLeft(_quitte).dy),
        );

        await toucher(tester, _agir);
        expect(serveur.recus('remboursement_rendre'), isEmpty);
        expect(_feuille(tester), contains(simple(d.manque.somme)));
        expect(_feuille(tester), contains(simple(d.manque.classe)));

        await tester.enterText(_somme, '60');
        await toucher(tester, _garde);
        await toucher(tester, _agir);
        expect(
          _feuille(tester),
          contains(simple(d.manque.tropHaut(montant: _argent(5500)))),
        );
        await tester.enterText(_somme, '30');
        await tester.pumpAndSettle();
        // Ce que l'academie prend a sa charge se dit sans chiffre : le serveur
        // l'arretera.
        expect(_feuille(tester), contains(simple(d.choix.offertSomme)));
        expect(_motif, findsNothing);
        expect(
          libelleDuPied(tester),
          simple(p.rembConfirmer(montant: _argent(3000))),
        );
        await rendre(tester);
        final Map<String, dynamic> recu = serveur
            .recus('remboursement_rendre')
            .single;
        expect(recu['p_raison'], 'academie_arrete');
        expect(recu['p_montant'], 3000);
        expect(recu['p_reste_en_classe'], isTrue);
        expect(recu['p_mot'], isNull);
      },
    );

    testWidgets(
      'un mois a venir deja paye et un credit de parrainage : dits a part, '
      'jamais ajoutes a la somme',
      (WidgetTester tester) async {
        final ServeurDirection serveur =
            ServeurDirection(demandes: <Map<String, dynamic>>[])
              ..paiements = <Object?>[
                paiementListe(
                  champs: <String, dynamic>{'paye_mineur': 3500},
                  detail: <String, dynamic>{
                    'paiement_id': '388',
                    'reste_mineur': 3500,
                  },
                ),
              ]
              ..prevision = previsionDirection('direction_mois_a_venir');
        await ouvrir(tester, serveur);
        final String credit = simple(d.credit(montant: _argent(2000)));
        await toucher(tester, _raison(RaisonRemboursement.academieArrete));
        String lu = _feuille(tester);
        expect(lu, contains('${d.faits.aVenir}\n${_argent(3500)}'));
        expect(credit.allMatches(lu), hasLength(1));
        await tester.enterText(_somme, '35');
        await toucher(tester, _garde);
        expect(_feuille(tester), contains(simple(d.choix.aVenirDAbord)));

        // Une raison du contrat : sa somme, et le meme credit.
        await toucher(tester, _raison(RaisonRemboursement.pasCommence));
        lu = _feuille(tester);
        expect(credit.allMatches(lu), hasLength(1));
        expect(lu, isNot(contains(simple(d.faits.suivies))));
        expect(_ecrit(tester, _somme), '35');
      },
    );

    testWidgets('autre raison : elle s’ecrit, meme a la somme conseillee', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = await ouvrir(tester, _unPaiement());
      await toucher(tester, _raison(RaisonRemboursement.autre));
      expect(_motif, findsOneWidget);
      await toucher(tester, _quitte);
      await toucher(tester, _agir);
      expect(serveur.recus('remboursement_rendre'), isEmpty);
      expect(_feuille(tester), contains(simple(d.manque.mot)));

      await tester.enterText(_motif, 'Un horaire impossible à tenir.');
      await tester.pumpAndSettle();
      expect(_feuille(tester), isNot(contains(simple(d.manque.mot))));
      await rendre(tester);
      final Map<String, dynamic> recu = serveur
          .recus('remboursement_rendre')
          .single;
      expect(recu['p_mot'], 'Un horaire impossible à tenir.');
      expect(recu['p_reste_en_classe'], isFalse);
      expect(recu['p_raison'], 'autre');
    });

    testWidgets(
      'plus que la somme conseillee : la direction dit pourquoi ; plus '
      'que le reste : impossible',
      (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(tester, _unPaiement());
        await toucher(tester, _raison(RaisonRemboursement.retractation));
        await tester.enterText(_somme, '60');
        await tester.pumpAndSettle();
        await toucher(tester, _agir);
        expect(
          _feuille(tester),
          contains(simple(d.manque.tropHaut(montant: _argent(5500)))),
        );
        await tester.enterText(_somme, '50');
        await tester.pumpAndSettle();
        await toucher(tester, _agir);
        expect(_feuille(tester), contains(simple(d.manque.motif)));
        await tester.enterText(_motif, 'Un geste.');
        await tester.pumpAndSettle();
        expect(
          libelleDuPied(tester),
          simple(p.rembConfirmer(montant: _argent(5000))),
        );
        await rendre(tester);
        final Map<String, dynamic> recu = serveur
            .recus('remboursement_rendre')
            .single;
        expect(recu['p_montant'], 5000);
        expect(recu['p_mot'], 'Un geste.');
      },
    );

    testWidgets(
      'un paiement note a la main se rend a la main : sa reference est '
      'exigee, rien ne s’envoie',
      (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(tester, _aLaMain());
        final String lu = _feuille(tester);
        expect(lu, contains(simple(p.rembDejaRendu)));
        expect(lu, contains(simple(d.reste)));
        await toucher(tester, _raison(RaisonRemboursement.retractation));
        expect(
          libelleDuPied(tester),
          simple(d.boutons.noter(montant: _argent(4654))),
        );
        await toucher(tester, _agir);
        expect(_feuille(tester), contains(simple(d.manque.reference)));
        expect(serveur.recus('remboursement_rendre'), isEmpty);
        await tester.enterText(_reference, 'VIR-2044');
        await tester.pumpAndSettle();
        await rendre(tester, aLaMain: true);
        final Map<String, dynamic> recu = serveur
            .recus('remboursement_rendre')
            .single;
        expect(recu['p_paiement'], 322);
        expect(recu['p_reference'], 'VIR-2044');
        expect(serveur.envois, isEmpty);
        expect(
          luSous(tester, find.byType(DemandeDecidee)),
          contains(simple(d.etapes.remboursee)),
        );
      },
    );
  });

  group('plusieurs paiements', () {
    ServeurDirection deux() =>
        ServeurDirection(demandes: <Map<String, dynamic>>[])
          ..paiements = <Object?>[
            paiementDansLeDelai(),
            paiementListe(parCarte: false),
          ]
          ..previsions['322'] = _aLaMain().prevision;

    testWidgets(
      'le plus recent est choisi ; un autre paiement repart de zero',
      (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(tester, deux());
        expect(_paiement('166'), findsOneWidget);
        // Avec son annee, comme dans « À valider » et chez la famille.
        expect(
          luSous(tester, _paiement('322')),
          allOf(
            contains('Paiement du 14 novembre 2026'),
            contains(
              simple(
                d.rendre.reste(paye: _argent(11000), reste: _argent(9000)),
              ),
            ),
          ),
        );
        expect(serveur.recus('remboursement_prevoir'), <Map<String, dynamic>>[
          <String, dynamic>{'p_paiement': 166},
        ]);
        await toucher(tester, _raison(RaisonRemboursement.autre));
        await toucher(tester, _garde);
        await tester.enterText(_somme, '12');
        await tester.enterText(_motif, 'Des mots pour ce paiement-là.');
        await tester.pumpAndSettle();

        await toucher(tester, _paiement('322'));
        expect(serveur.recus('remboursement_prevoir').last, <String, dynamic>{
          'p_paiement': 322,
        });
        // Ni raison, ni somme, ni mots : la direction choisit pour celui-ci.
        expect(_agir, findsNothing);
        expect(_somme, findsNothing);
        await toucher(tester, _raison(RaisonRemboursement.autre));
        expect(_ecrit(tester, _somme), '46,54');
        expect(_ecrit(tester, _motif), isEmpty);
        await tester.enterText(_motif, 'Pour celui-ci.');
        await tester.enterText(_reference, 'VIR-1');
        await tester.pumpAndSettle();
        await toucher(tester, _agir);
        expect(
          serveur.recus('remboursement_rendre'),
          isEmpty,
          reason: 'le choix de classe d’avant ne vaut plus',
        );
        await toucher(tester, _quitte);
        await rendre(tester, aLaMain: true);
        final Map<String, dynamic> recu = serveur
            .recus('remboursement_rendre')
            .single;
        expect(recu['p_paiement'], 322);
        expect(recu['p_montant'], 4654);
        expect(recu['p_mot'], 'Pour celui-ci.');
        expect(recu['p_reste_en_classe'], isFalse);
      },
    );

    testWidgets('trois paiements se montrent, les plus anciens sur demande', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur =
          ServeurDirection(demandes: <Map<String, dynamic>>[])
            ..paiements = <Object?>[
              for (int i = 0; i < 6; i++)
                paiementListe(
                  champs: <String, dynamic>{
                    'paye_le': DateTime.utc(2026, 11 - i, 14).toIso8601String(),
                  },
                  detail: <String, dynamic>{'paiement_id': '${200 - i}'},
                ),
            ];
      await ouvrir(tester, serveur);
      expect(_paiement('200'), findsOneWidget);
      expect(_paiement('198'), findsOneWidget);
      expect(_paiement('197'), findsNothing);
      await toucher(tester, find.byKey(FeuilleRemboursement.clePlusAnciens));
      expect(_paiement('195'), findsOneWidget);
      expect(find.byKey(FeuilleRemboursement.clePlusAnciens), findsNothing);
      await toucher(tester, _paiement('195'));
      expect(serveur.recus('remboursement_prevoir').last, <String, dynamic>{
        'p_paiement': 195,
      });
    });

    testWidgets('un paiement entierement rendu n’est pas propose', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur =
          ServeurDirection(demandes: <Map<String, dynamic>>[])
            ..paiements = <Object?>[
              paiementListe(detail: <String, dynamic>{'reste_mineur': 0}),
              paiementDansLeDelai(),
            ];
      await ouvrir(tester, serveur);
      expect(_paiement('168'), findsNothing);
      expect(serveur.recus('remboursement_prevoir').single, <String, dynamic>{
        'p_paiement': 166,
      });
    });

    // Il ne reste rien, et le serveur dit pourquoi : « Aucun paiement a
    // rembourser » serait faux.
    group('rien a rendre sur aucun paiement', () {
      ServeurDirection sansReste(Map<String, dynamic> prevision) =>
          ServeurDirection(demandes: <Map<String, dynamic>>[])
            ..paiements = <Object?>[
              paiementListe(
                detail: <String, dynamic>{
                  'deja_rendu_mineur': 5500,
                  'reste_mineur': 0,
                },
              ),
            ]
            ..prevision = prevision;

      Future<String> lire(WidgetTester tester, ServeurDirection serveur) async {
        await ouvrir(tester, serveur);
        final String lu = _feuille(tester);
        expect(lu, contains('RWY-4A0AA78A'));
        expect(lu, isNot(contains(simple(p.rembAucun))));
        expect(find.byKey(FeuilleRemboursement.cleVide), findsNothing);
        expect(_agir, findsNothing);
        expect(find.byKey(FeuilleRemboursement.cleConfirmer), findsNothing);
        expect(find.text(p.fermer), findsOneWidget);
        return lu;
      }

      testWidgets('conteste : la banque retient l’argent, personne ne l’a '
          'rendu', (WidgetTester tester) async {
        final String lu = await lire(
          tester,
          sansReste(previsionDirection('direction_contestee')),
        );
        expect(lu, contains(simple(t.remboursement.demande.causes.contestee)));
        expect(lu, isNot(contains(simple(p.rembDejaRendu))));
      });

      testWidgets('conteste, et la suite ne se lit pas : « Deja rendu » ne se '
          'dit pas non plus', (WidgetTester tester) async {
        final String lu = await lire(
          tester,
          sansReste(previsionDirection('direction_contestee'))
            ..echecPrevision = Exception('coupe'),
        );
        expect(lu, contains(simple(t.remboursement.erreur)));
        expect(lu, isNot(contains(simple(p.rembDejaRendu))));
      });

      testWidgets('deja rendu : dit, avec la somme', (
        WidgetTester tester,
      ) async {
        final Map<String, dynamic> prevision = previsionDirection(
          'direction',
          champs: <String, dynamic>{
            'paye': somme(5500),
            'dejaRendu': somme(5500),
            'reste': somme(0),
          },
        );
        for (final Object? x in prevision['raisons'] as List<Object?>) {
          objet(x)
            ..['possible'] = false
            ..['cause'] = 'deja_rendu'
            ..['montant'] = somme(0);
        }
        final String lu = await lire(tester, sansReste(prevision));
        expect(lu, contains(simple(t.remboursement.demande.causes.dejaRendu)));
        expect(lu, contains('${simple(p.rembDejaRendu)}\n${_argent(5500)}'));
      });
    });
  });

  group('une demande attend deja', () {
    Map<String, dynamic> demande() => demandeDirection(
      annulation,
      champs: <String, dynamic>{'objetId': eleveRembourse},
    );

    ServeurDirection avecDemande() {
      final Map<String, dynamic> ouverte = demande();
      return ServeurDirection(demandes: <Map<String, dynamic>>[ouverte])
        ..paiements = <Object?>[paiementDansLeDelai()]
        ..prevision = previsionDirection(
          'direction',
          champs: <String, dynamic>{'demande': ouverte},
        );
    }

    testWidgets('elle se decide dans sa feuille, pas une seconde fois ici', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = await ouvrir(tester, avecDemande());
      expect(_feuille(tester), contains(simple(d.rendre.demandeOuverte)));
      expect(_raison(RaisonRemboursement.retractation), findsNothing);
      expect(_agir, findsNothing);
      await toucher(tester, _voir);
      // Une seule feuille : celle de la demande.
      expect(find.byType(FeuilleRemboursement), findsNothing);
      expect(find.byType(DemandeDecidee), findsOneWidget);
      expect(serveur.recus('remboursement_rendre'), isEmpty);
      await rendre(tester);
      expect(serveur.decisions.single['p_demande'], demande()['id']);
      expect(serveur.decisions.single['p_decision'], 'accepter');
    });

    testWidgets(
      'decidee entre-temps : dit, et ce qui reste a rendre se relit',
      (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(tester, avecDemande());
        serveur
          ..demandes = <Map<String, dynamic>>[]
          ..prevision = previsionDirection('direction');
        await toucher(tester, _voir);
        expect(find.byType(FeuilleRemboursement), findsOneWidget);
        expect(phraseDuPied(tester), simple(d.rendre.demandeDecidee));
        expect(_raison(RaisonRemboursement.retractation), findsOneWidget);
        await toucher(tester, _raison(RaisonRemboursement.retractation));
        expect(_phrase, findsNothing);
      },
    );

    testWidgets('illisible : dit, avec le meme bouton pour reessayer', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = await ouvrir(tester, avecDemande());
      serveur.echecListe = Exception('coupe');
      await toucher(tester, _voir);
      expect(find.text(d.rendre.demandeIllisible), findsOneWidget);
      serveur.echecListe = null;
      await toucher(tester, _voir);
      expect(find.byType(DemandeDecidee), findsOneWidget);
    });

    testWidgets('arrivee pendant que la direction remplit : rien ne part, la '
        'demande s’ouvre', (WidgetTester tester) async {
      final ServeurDirection serveur = await ouvrir(tester, _unPaiement());
      await toucher(tester, _raison(RaisonRemboursement.retractation));
      final ServeurDirection apres = avecDemande();
      serveur
        ..echecDecision = refusBase('RB010', 'une-demande')
        ..demandes = apres.demandes
        ..prevision = apres.prevision;
      await rendre(tester);
      expect(serveur.envois, isEmpty);
      expect(_feuille(tester), contains(simple(d.rendre.demandeOuverte)));
      await toucher(tester, _voir);
      expect(find.byType(DemandeDecidee), findsOneWidget);
    });
  });

  group('attente, coupure, refus', () {
    testWidgets('l’attente se voit, un double appui ne part qu’une fois', (
      WidgetTester tester,
    ) async {
      final Completer<void> attente = Completer<void>();
      final ServeurDirection serveur = await ouvrir(
        tester,
        _unPaiement()..attente = attente,
      );
      await toucher(tester, _raison(RaisonRemboursement.retractation));
      // Deux appuis de suite : une seule question.
      await tester.tap(_agir);
      await tester.tap(_agir, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text(p.rembOui), findsOneWidget);
      await tester.tap(find.text(p.rembOui));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.widget<ActionPrincipale>(_agir).enCours, isTrue);
      await tester.tap(_agir, warnIfMissed: false);
      await tester.pump();
      expect(serveur.recus('remboursement_rendre'), hasLength(1));
      attente.complete();
      await tester.pumpAndSettle();
      expect(serveur.recus('remboursement_rendre'), hasLength(1));
      expect(serveur.envois, hasLength(1));
    });

    testWidgets('sans reponse : « Verifier » rejoue la meme cle et la meme '
        'decision, une seule demande', (WidgetTester tester) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        _unPaiement()..reponsePerdue = true,
      );
      await toucher(tester, _raison(RaisonRemboursement.autre));
      await toucher(tester, _garde);
      await tester.enterText(_motif, 'Un geste.');
      await tester.pumpAndSettle();
      await rendre(tester);
      expect(phraseDuPied(tester), simple(d.manque.inconnu));
      expect(
        libelleDuPied(tester),
        simple(t.remboursement.demande.boutons.verifier),
      );
      // Rien ne change tant que l'issue est inconnue.
      await tester.tap(
        _raison(RaisonRemboursement.retractation),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      await toucher(tester, _agir);
      final List<Map<String, dynamic>> recus = serveur.recus(
        'remboursement_rendre',
      );
      expect(recus, hasLength(2));
      expect(recus.last, recus.first);
      expect(serveur.demandes, hasLength(1));
      expect(serveur.envois, <String>['envoi-1']);
      expect(
        luSous(tester, find.byType(DemandeDecidee)),
        contains(simple(d.etapes.envoyee)),
      );
    });

    testWidgets('l’envoi refuse par la banque se dit et se relance', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        _unPaiement()
          ..suites = <EnvoiServeur>[EnvoiServeur.refuse, EnvoiServeur.envoye],
      );
      await toucher(tester, _raison(RaisonRemboursement.retractation));
      await rendre(tester);
      expect(
        luSous(tester, find.byType(DemandeDecidee)),
        contains(simple(d.etapes.echec)),
      );
      expect(libelleDuPied(tester), simple(d.boutons.relancer));
      await toucher(tester, _agir);
      expect(serveur.decisions.single['p_decision'], 'accepter');
      expect(serveur.envois, <String>['envoi-1', 'envoi-2']);
      expect(
        luSous(tester, find.byType(DemandeDecidee)),
        contains(simple(d.etapes.envoyee)),
      );
    });

    for (final ({String code, String? detail, String phrase}) x
        in <({String code, String? detail, String phrase})>[
          (code: 'RB004', detail: null, phrase: d.manque.enCours),
          (code: 'RB011', detail: 'classe', phrase: d.manque.sortie),
          (code: 'RB012', detail: null, phrase: d.manque.classeContraire),
          (code: '42501', detail: null, phrase: d.manque.acces),
          (code: 'P0002', detail: null, phrase: d.manque.paiementIntrouvable),
          (code: 'XX000', detail: null, phrase: d.manque.panne),
        ]) {
      testWidgets('refus ${x.code} : sa phrase, et rien ne s’envoie', (
        WidgetTester tester,
      ) async {
        final ServeurDirection serveur = await ouvrir(
          tester,
          _unPaiement()..echecDecision = refusBase(x.code, x.detail),
        );
        await toucher(tester, _raison(RaisonRemboursement.retractation));
        await rendre(tester);
        expect(phraseDuPied(tester), simple(x.phrase));
        expect(serveur.envois, isEmpty);
        expect(find.byType(DemandeDecidee), findsNothing);
      });
    }

    testWidgets(
      'refus RB002 : la raison ne vaut plus, elle quitte les cartes',
      (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(tester, _unPaiement());
        await toucher(tester, _raison(RaisonRemboursement.retractation));
        serveur
          ..echecDecision = refusBase('RB002', 'delai_passe')
          ..prevision = previsionDirection(
            'direction_demandee',
            champs: <String, dynamic>{'demande': null},
          );
        await rendre(tester);
        expect(phraseDuPied(tester), simple(d.manque.raisonNonApplicable));
        expect(_raison(RaisonRemboursement.retractation), findsNothing);
        expect(_impossible(RaisonRemboursement.retractation), findsOneWidget);
        expect(_agir, findsNothing);
        serveur.echecDecision = null;
        await toucher(tester, _raison(RaisonRemboursement.academieArrete));
        expect(_phrase, findsNothing);
        expect(_agir, findsOneWidget);
      },
    );

    testWidgets('refus RB007 : ce qui reste a baisse, la nouvelle somme se lit '
        'avant de repartir', (WidgetTester tester) async {
      final ServeurDirection serveur = await ouvrir(tester, _unPaiement());
      await toucher(tester, _raison(RaisonRemboursement.retractation));
      serveur
        ..echecDecision = refusBase('RB007', '3000')
        ..prevision = previsionDirection(
          'direction',
          champs: <String, dynamic>{
            'dejaRendu': somme(2500),
            'reste': somme(3000),
          },
          raisons: <String, Map<String, dynamic>>{
            'retractation': <String, dynamic>{'montant': somme(2154)},
          },
        );
      await rendre(tester);
      expect(phraseDuPied(tester), simple(d.manque.sommeChangee));
      expect(_ecrit(tester, _somme), '21,54');
      expect(
        libelleDuPied(tester),
        simple(p.rembConfirmer(montant: _argent(2154))),
      );
      serveur.echecDecision = null;
      await rendre(tester);
      expect(serveur.recus('remboursement_rendre').last['p_montant'], 2154);
    });

    group('un remboursement vient d’etre accorde sur ce paiement', () {
      const RaisonRemboursement arrete = RaisonRemboursement.academieArrete;
      const RaisonRemboursement annule = RaisonRemboursement.retractation;
      final Finder classeSeule = find.byKey(
        ClesDecisionRemboursement.classeSeule,
      );

      /// Ecrit la somme et le choix de la classe, quand la raison les demande.
      Future<void> remplir(
        WidgetTester tester,
        RaisonRemboursement raison, {
        String? ecrite,
        bool? reste,
      }) async {
        await toucher(tester, _raison(raison));
        if (ecrite != null) await tester.enterText(_somme, ecrite);
        if (reste != null) await toucher(tester, reste ? _garde : _quitte);
      }

      // (ce qui differe, l'autre remboursement, la decision refusee, ce que dit
      // la classe)
      for (final ({
            String cas,
            RaisonRemboursement deja,
            int montant,
            bool? reste,
            RaisonRemboursement raison,
            String? ecrite,
            bool? choix,
            bool seule,
          })
          x
          in <
            ({
              String cas,
              RaisonRemboursement deja,
              int montant,
              bool? reste,
              RaisonRemboursement raison,
              String? ecrite,
              bool? choix,
              bool seule,
            })
          >[
            (
              cas: 'une autre somme',
              deja: arrete,
              montant: 2000,
              reste: true,
              raison: arrete,
              ecrite: '40',
              choix: true,
              seule: false,
            ),
            (
              cas: 'la meme somme pour une autre raison',
              deja: arrete,
              montant: 4654,
              reste: false,
              raison: annule,
              ecrite: null,
              choix: null,
              seule: false,
            ),
            (
              cas: 'la meme somme, l’eleve quitte sa classe',
              deja: arrete,
              montant: 2000,
              reste: true,
              raison: arrete,
              ecrite: '20',
              choix: false,
              seule: true,
            ),
          ]) {
        testWidgets('${x.cas} : refuse, et la feuille montre celui qui est '
            'accorde', (WidgetTester tester) async {
          final ServeurDirection serveur = await ouvrir(tester, _unPaiement());
          await remplir(tester, x.raison, ecrite: x.ecrite, reste: x.choix);
          serveur.accorder(x.deja, x.montant, reste: x.reste);
          final int lectures = serveur
              .recus('finance_validations_lister')
              .length;
          await rendre(tester);

          expect(phraseDuPied(tester), simple(d.manque.dejaAccorde));
          final String lu = luSous(tester, find.byType(DemandeDecidee));
          expect(lu, contains(_argent(x.montant)));
          expect(lu, contains(simple(libelleRaisonDirection(x.deja))));
          expect(lu, contains(simple(d.etapes.envoyee)));
          expect(lu, contains('Direction ES'));
          expect(
            lu,
            contains(
              x.reste!
                  ? simple(d.consequence.garde)
                  : simple(
                      t.remboursement.classeQuittee(
                        date: dateComptable(DateTime.utc(2026, 12, 24, 12)),
                      ),
                    ),
            ),
          );
          expect(classeSeule, x.seule ? findsOneWidget : findsNothing);
          // Rien ne se renvoie d'ici : ni la somme refusee, ni l'autre.
          expect(_agir, findsNothing);
          expect(_somme, findsNothing);
          expect(find.text(v.fermer), findsOneWidget);
          expect(serveur.recus('remboursement_rendre'), hasLength(1));
          expect(serveur.envois, isEmpty);
          expect(
            serveur.recus('finance_validations_lister').length,
            greaterThan(lectures),
          );

          // Rouverte, la feuille lit le paiement tel qu'il est maintenant.
          serveur.prevision = previsionDirection(
            'direction',
            champs: <String, dynamic>{'reste': somme(5500 - x.montant)},
          );
          await toucher(tester, find.text(v.fermer));
          await toucher(
            tester,
            find.byKey(PaiementsBloc.cleMenuEleve(eleveRembourse)),
          );
          await toucher(tester, find.text(p.rembourser).last);
          expect(
            _feuille(tester),
            contains('${simple(d.reste)}\n${_argent(5500 - x.montant)}'),
          );
        });
      }

      testWidgets('pas encore envoye : « Envoyer » envoie celui-la, une seule '
          'fois', (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(tester, _unPaiement());
        await remplir(tester, arrete, ecrite: '40', reste: true);
        serveur.accorder(arrete, 2000, reste: true, parti: false);
        await rendre(tester);
        expect(phraseDuPied(tester), simple(d.manque.dejaAccorde));
        expect(serveur.envois, isEmpty);
        expect(libelleDuPied(tester), simple(d.boutons.envoyer));
        await toucher(tester, _agir);
        expect(serveur.envois, <String>['envoi-1']);
        expect(serveur.recus('remboursement_rendre'), hasLength(1));
        expect(_phrase, findsNothing);
        expect(
          luSous(tester, find.byType(DemandeDecidee)),
          contains(simple(d.etapes.envoyee)),
        );
      });

      testWidgets('meme somme, meme raison, meme classe : c’est le geste deja '
          'fait, sans refus ni second envoi', (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(tester, _unPaiement());
        await remplir(tester, arrete, ecrite: '20', reste: false);
        serveur.accorder(arrete, 2000, reste: false);
        await rendre(tester);
        expect(_phrase, findsNothing);
        expect(classeSeule, findsNothing);
        final String lu = luSous(tester, find.byType(DemandeDecidee));
        expect(lu, contains(simple(d.etapes.envoyee)));
        expect(lu, contains(_argent(2000)));
        expect(_agir, findsNothing);
        expect(serveur.envois, isEmpty);
      });

      testWidgets('il ne se lit pas : le paiement est relu, et tout se choisit '
          'de nouveau', (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(tester, _unPaiement());
        await remplir(tester, arrete, ecrite: '40', reste: false);
        serveur
          ..accorder(arrete, 2000, reste: true)
          ..echecListe = Exception('coupe')
          ..prevision = previsionDirection(
            'direction',
            champs: <String, dynamic>{'reste': somme(3500)},
          );
        await rendre(tester);
        expect(phraseDuPied(tester), simple(d.manque.dejaAccorde));
        expect(
          _feuille(tester),
          contains('${simple(d.reste)}\n${_argent(3500)}'),
        );
        // Un appui ne suffit plus : ni raison, ni somme, ni classe.
        expect(_agir, findsNothing);
        expect(_somme, findsNothing);
        await toucher(tester, _raison(arrete));
        expect(_ecrit(tester, _somme), isEmpty);
        await toucher(tester, _agir);
        expect(_feuille(tester), contains(simple(d.manque.somme)));
        await tester.enterText(_somme, '15');
        await toucher(tester, _agir);
        expect(_feuille(tester), contains(simple(d.manque.classe)));
        expect(serveur.recus('remboursement_rendre'), hasLength(1));
        expect(serveur.envois, isEmpty);
      });

      testWidgets('feuille deja fermee : le refus se dit en haut de l’ecran', (
        WidgetTester tester,
      ) async {
        final Completer<void> attente = Completer<void>();
        final ServeurDirection serveur = await ouvrir(tester, _unPaiement());
        await remplir(tester, annule);
        serveur
          ..accorder(arrete, 2000, reste: true)
          ..attente = attente;
        await tester.tap(_agir);
        await tester.pumpAndSettle();
        await tester.tap(find.text(p.rembOui));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        final ProviderContainer c = portee(tester);
        Navigator.of(tester.element(find.byType(FeuilleRemboursement))).pop();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        serveur.echecListe = Exception('coupe');
        attente.complete();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        expect(
          simple(c.read(avisEphemereProvider)!),
          simple(d.manque.dejaAccorde),
        );
        expect(serveur.envois, isEmpty);
        await tester.pump(const Duration(seconds: 10));
        await tester.pumpAndSettle();
      });

      /// Ni le remboursement accorde ni le paiement ne se relisent.
      void illisible(ServeurDirection serveur) => serveur
        ..echecDecision = refusBase('RB013', demandeDeLaDirection)
        ..echecListe = Exception('coupe')
        ..echecPrevision = Exception('coupe')
        ..paiements = <Object?>[
          paiementListe(
            detail: <String, dynamic>{
              'paiement_id': '166',
              'en_cours_mineur': 3000,
              'reste_mineur': 2500,
            },
          ),
        ]
        ..prevision = previsionDirection(
          'direction',
          champs: <String, dynamic>{'reste': somme(2500)},
          raisons: <String, Map<String, dynamic>>{
            'retractation': <String, dynamic>{'montant': somme(1654)},
          },
        );

      testWidgets('rien ne se relit : aucun geste, aucun ancien chiffre, puis '
          '« Reessayer » les rend', (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(tester, _unPaiement());
        await remplir(tester, arrete, ecrite: '40', reste: false);
        illisible(serveur);
        await rendre(tester);
        expect(find.text(d.manque.dejaAccorde), findsOneWidget);
        expect(find.text(t.remboursement.erreur), findsOneWidget);
        expect(_agir, findsNothing);
        expect(_somme, findsNothing);
        expect(_raison(arrete), findsNothing);
        expect(_feuille(tester), isNot(contains(simple(d.reste))));

        serveur
          ..echecPrevision = null
          ..echecDecision = null;
        await toucher(
          tester,
          find.descendant(
            of: find.byType(FeuilleRemboursement),
            matching: find.text(t.commun.reessayer),
          ),
        );
        expect(
          _feuille(tester),
          contains('${simple(d.reste)}\n${_argent(2500)}'),
        );
        expect(_agir, findsNothing);
        await toucher(tester, _raison(arrete));
        expect(_ecrit(tester, _somme), isEmpty);
        await tester.enterText(_somme, '40');
        await toucher(tester, _quitte);
        await toucher(tester, _agir);
        expect(
          _feuille(tester),
          contains(simple(d.manque.tropHaut(montant: _argent(2500)))),
        );
        expect(serveur.envois, isEmpty);
      });
    });

    testWidgets(
      'conteste entre-temps : la feuille garde ce paiement et le dit, sans '
      'compter cet argent comme rendu',
      (WidgetTester tester) async {
        final ServeurDirection serveur = await ouvrir(tester, _unPaiement());
        await toucher(tester, _raison(RaisonRemboursement.retractation));
        serveur
          ..echecDecision = refusBase('RB007', '0')
          ..paiements = <Object?>[
            paiementListe(
              detail: <String, dynamic>{
                'paiement_id': '166',
                'deja_rendu_mineur': 5500,
                'reste_mineur': 0,
              },
            ),
          ]
          ..prevision = previsionDirection('direction_contestee');
        await rendre(tester);
        final String lu = _feuille(tester);
        expect(lu, contains('RWY-4A0AA78A'));
        expect(lu, contains(simple(t.remboursement.demande.causes.contestee)));
        expect(lu, isNot(contains(simple(p.rembDejaRendu))));
        expect(_agir, findsNothing);
        expect(serveur.envois, isEmpty);
      },
    );

    testWidgets('le prestataire ne repond pas : l’envoi est a verifier, jamais '
        'refuse', (WidgetTester tester) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        _unPaiement()
          ..suites = <EnvoiServeur>[
            EnvoiServeur.incertain,
            EnvoiServeur.rembourse,
          ],
      );
      await toucher(tester, _raison(RaisonRemboursement.retractation));
      await rendre(tester);
      final String lu = luSous(tester, find.byType(DemandeDecidee));
      expect(lu, contains(simple(d.etapes.incertain)));
      expect(lu, isNot(contains(simple(d.etapes.echec))));
      expect(libelleDuPied(tester), simple(d.boutons.verifierEnvoi));
      await toucher(tester, _agir);
      // Le meme envoi, sans nouvelle decision.
      expect(serveur.recus('remboursement_rendre'), hasLength(1));
      expect(serveur.decisions, isEmpty);
      expect(serveur.envois, <String>['envoi-1', 'envoi-1']);
      expect(
        luSous(tester, find.byType(DemandeDecidee)),
        contains(simple(d.etapes.remboursee)),
      );
    });

    testWidgets('fermee, puis sans reponse : la phrase ne renvoie pas a un '
        'bouton disparu', (WidgetTester tester) async {
      final Completer<void> attente = Completer<void>();
      final ServeurDirection serveur = await ouvrir(
        tester,
        _unPaiement()..attente = attente,
      );
      await toucher(tester, _raison(RaisonRemboursement.retractation));
      await tester.tap(_agir);
      await tester.pumpAndSettle();
      await tester.tap(find.text(p.rembOui));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final ProviderContainer c = portee(tester);
      Navigator.of(tester.element(find.byType(FeuilleRemboursement))).pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      serveur.echecDecision = Exception('coupe');
      attente.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(c.read(avisEphemereProvider), d.manque.inconnuFerme);
      expect(serveur.recus('remboursement_rendre'), hasLength(1));
      expect(serveur.envois, isEmpty);
      await tester.pumpAndSettle();
    });

    testWidgets('fermee pendant l’envoi : l’issue se dit en haut de l’ecran', (
      WidgetTester tester,
    ) async {
      final Completer<void> attente = Completer<void>();
      final ServeurDirection serveur = await ouvrir(
        tester,
        _unPaiement()..attente = attente,
      );
      await toucher(tester, _raison(RaisonRemboursement.retractation));
      await tester.tap(_agir);
      await tester.pumpAndSettle();
      await tester.tap(find.text(p.rembOui));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final ProviderContainer c = portee(tester);
      Navigator.of(tester.element(find.byType(FeuilleRemboursement))).pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      attente.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(serveur.envois, hasLength(1));
      expect(
        simple(c.read(avisEphemereProvider)!),
        contains(simple(d.etapes.envoyee)),
      );
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    });
  });

  group('ce qui ne se lit pas', () {
    testWidgets('chargement : des lignes grises, aucun chiffre', (
      WidgetTester tester,
    ) async {
      final Completer<void> attente = Completer<void>();
      await ouvrir(
        tester,
        _unPaiement()..attenteLecture = attente,
        attendre: false,
      );
      expect(
        find.descendant(
          of: find.byType(FeuilleRemboursement),
          matching: find.byType(Skeleton),
        ),
        findsWidgets,
      );
      expect(_agir, findsNothing);
      attente.complete();
      await tester.pumpAndSettle();
      expect(_raison(RaisonRemboursement.retractation), findsOneWidget);
    });

    testWidgets('les paiements illisibles : dit sans parler de refus, puis '
        'relus', (WidgetTester tester) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        _unPaiement()..echecPaiements = Exception('coupe'),
      );
      expect(find.text(t.remboursement.erreur), findsOneWidget);
      expect(find.text(p.rembRefuseTitre), findsNothing);
      serveur.echecPaiements = null;
      await toucher(tester, find.text(t.commun.reessayer));
      expect(_raison(RaisonRemboursement.retractation), findsOneWidget);
    });

    testWidgets('ce que prevoit le contrat, illisible : le paiement reste, et '
        '« Reessayer » relit', (WidgetTester tester) async {
      final ServeurDirection serveur = await ouvrir(
        tester,
        _unPaiement()..echecPrevision = Exception('coupe'),
      );
      expect(_feuille(tester), contains('RWY-4A0AA78A'));
      expect(find.text(t.remboursement.erreur), findsOneWidget);
      expect(_agir, findsNothing);
      serveur.echecPrevision = null;
      await toucher(tester, find.text(t.commun.reessayer));
      expect(_raison(RaisonRemboursement.retractation), findsOneWidget);
    });

    testWidgets('aucun paiement : l’etat vide', (WidgetTester tester) async {
      await ouvrir(tester, _unPaiement()..paiements = <Object?>[]);
      expect(find.byKey(FeuilleRemboursement.cleVide), findsOneWidget);
      expect(find.text(p.fermer), findsOneWidget);
    });

    testWidgets('hors ligne : rien ne se rend, et c’est dit', (
      WidgetTester tester,
    ) async {
      await ouvrir(tester, _unPaiement(), horsLigne: true);
      expect(_agir, findsNothing);
      expect(phraseDuPied(tester), simple(v.horsLigne));
      await toucher(tester, _raison(RaisonRemboursement.retractation));
      expect(_agir, findsNothing);
    });
  });

  testWidgets(
    'une base d’avant : ni raison ni choix de classe, l’ancien geste',
    (WidgetTester tester) async {
      // Cette base ne nomme pas le paiement : `paiement_id` lui est inconnu.
      final Map<String, dynamic> avant = paiementDansLeDelai();
      objet(avant['detail']).remove('paiement_id');
      final ServeurDirection serveur = await ouvrir(
        tester,
        ServeurDirection()
          ..baseDAvant = true
          ..paiementsDAvant = <Object?>[avant],
      );
      expect(serveur.recus('remboursement_prevoir'), isEmpty);
      expect(_feuille(tester), contains(simple(p.rembPropose)));
      expect(_feuille(tester), isNot(contains(simple(d.rendre.question))));
      await toucher(tester, find.byKey(FeuilleRemboursement.cleConfirmer));
      await toucher(tester, find.text(p.rembOui));
      expect(serveur.recus('remboursement_confirmer'), hasLength(1));
      expect(serveur.envois, <String>['r-avant']);
      expect(find.byKey(FeuilleRemboursement.cleEnvoye), findsOneWidget);
    },
  );

  testWidgets('telephone : une fois rendu, la demande se lit depuis le titre', (
    WidgetTester tester,
  ) async {
    await ouvrir(tester, _unPaiement(), fenetre: telephone);
    final Finder corps = find.byType(FeuilleRemboursement);
    expect(descenteDe(tester, corps), 0);
    await toucher(tester, _raison(RaisonRemboursement.retractation));
    expect(descenteDe(tester, corps), greaterThan(0));
    await toucher(tester, _agir);
    await toucher(tester, find.text(p.rembOui));
    expect(find.byType(DemandeDecidee), findsOneWidget);
    expect(descenteDe(tester, corps), 0);
  });

  testWidgets('telephone, clavier ouvert : le champ et le bouton restent '
      'au-dessus du clavier', (WidgetTester tester) async {
    await ouvrir(tester, _unPaiement(), fenetre: telephone);
    await toucher(tester, _raison(RaisonRemboursement.autre));
    await toucher(tester, _quitte);
    await tester.ensureVisible(_motif);
    await tester.pumpAndSettle();
    await tester.tap(_motif);
    tester.view.viewInsets = const FakeViewPadding(bottom: clavierTelephone);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final double bas = telephone.height - clavierTelephone;
    expect(tester.getBottomLeft(_agir).dy, lessThanOrEqualTo(bas));
    expect(tester.getTopLeft(_motif).dy, greaterThan(0));
    expect(tester.getTopLeft(_motif).dy, lessThan(tester.getTopLeft(_agir).dy));
  });

  for (final AppLocale langue in AppLocale.values) {
    testWidgets('320 px, texte x2, ${langue.languageCode} : rien ne deborde', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      addTearDown(
        () => tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr)),
      );
      await ouvrir(
        tester,
        _aLaMain(),
        fenetre: const Size(320, 640),
        echelle: 2,
        sens: langue == AppLocale.ar ? TextDirection.rtl : TextDirection.ltr,
      );
      expect(tester.takeException(), isNull);
      await toucher(tester, _raison(RaisonRemboursement.autre));
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(_reference);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(_impossible(RaisonRemboursement.arret));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('320 px, texte x2, ${langue.languageCode} : un remboursement '
        'deja accorde se lit en entier', (WidgetTester tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      addTearDown(
        () => tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr)),
      );
      const RaisonRemboursement arrete = RaisonRemboursement.academieArrete;
      final ServeurDirection serveur = await ouvrir(
        tester,
        _unPaiement(),
        fenetre: const Size(320, 640),
        echelle: 2,
        sens: langue == AppLocale.ar ? TextDirection.rtl : TextDirection.ltr,
      );
      // Une carte est plus haute que la fenetre : son centre n'y est pas.
      for (final Finder carte in <Finder>[_raison(arrete), _quitte]) {
        await tester.ensureVisible(carte);
        await tester.pumpAndSettle();
        await tester.tapAt(tester.getTopLeft(carte) + const Offset(24, 24));
        await tester.pumpAndSettle();
      }
      await tester.enterText(_somme, '20');
      await tester.pumpAndSettle();
      serveur.accorder(arrete, 2000, reste: true);
      await toucher(tester, _agir);
      await toucher(tester, find.text(t.admin.finance.pai.rembOui));
      // La phrase du refus agrandit le pied d'un coup : la feuille commune se
      // mesure pendant une image, puis defile d'un bloc.
      final Object? uneImage = tester.takeException();
      expect('${uneImage ?? 'overflowed'}', contains('overflowed'));
      for (final Finder x in <Finder>[
        find.byKey(ClesDecisionRemboursement.etape),
        find.byKey(ClesDecisionRemboursement.classeSeule),
        _phrase,
        find.text(t.comptable.validation.fermer),
      ]) {
        await tester.ensureVisible(x);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.getTopLeft(x).dy, inInclusiveRange(0, 640));
      }
    });
  }
}
