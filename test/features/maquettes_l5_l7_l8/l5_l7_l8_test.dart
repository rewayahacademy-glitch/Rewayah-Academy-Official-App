// L5, L7 et L8 : ce que les maquettes changent, prouve sur le vrai routeur.
// Classe : « Ou en est » et les deux groupes de rubriques. Historique : table
// au bureau, lignes au telephone, memes cles. Compte : « Finances de la famille
// » en tete quand la source existe, absente sinon, et deux colonnes au bureau.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_dette_famille.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/capacites/port_politique_famille.dart';
import 'package:rewayah_academy/core/capacites/port_politiques_commerciales.dart';
import 'package:rewayah_academy/core/capacites/port_recharge_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/dette_famille.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/suivi/ma_progression.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/page_compte.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/compte/carte_a_regler.dart';
import 'package:rewayah_academy/features/suivi_foyer/composants_historique.dart';

import '../../fixtures/tuteur/faux_observation.dart';
import '../../router/support_routeur.dart' show stabiliser;
import '../../support/demo/finance_demo.dart';
import '../classe_tuteur/support_classe.dart';
import '../compte/support_compte.dart';
import '../foyer/support_serveur_paiement.dart'
    show FinancesAccesOffert, ListeAPayer;
import '../historique/support_historique.dart' hide classeA;

class _Dette implements PortDetteFamille {
  const _Dette();
  @override
  Future<DetteFamille> lire() async =>
      DetteFamille.depuisJson(const <String, Object?>{
        'ouverte': true,
        'total_mineur': 1500,
        'lignes': <Object?>[
          <String, Object?>{
            'id': 'd1',
            'montant_mineur': 1500,
            'devise': 'USD',
            'motif': 'frais_contestation_perdue',
            'cree_le': '2026-09-24T10:00:00Z',
          },
        ],
      });
}

class _Progression implements PortMaProgression {
  const _Progression();
  @override
  Future<MaProgression?> pourEleve(String eleveId) async =>
      MaProgression.depuisJson(<String, Object?>{
        'eleve_voit_dates': true,
        'etape': <String, Object?>{
          'code': 'BASES-2',
          'nom': 'Lire avec les voyelles',
          'ordre': 2,
          'niveau': 'Les bases',
          'objectifs': <Object?>['Lire des syllabes simples'],
        },
        'etapes_du_cycle': <Object?>[],
        'sourates': <String, Object?>{
          'sourates_validees': 3,
          'sourates_total': 17,
        },
        'reglage': null,
      });
}

Future<void> _monterClasse(
  WidgetTester tester, {
  required Size taille,
  List<Override> autres = const <Override>[],
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late GoRouter routeur;
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesClasse(portClasses: classesAvecParcours()),
        ...autres,
      ],
      child: TranslationProvider(
        child: Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            routeur = ref.read(routeurProvider);
            return MaterialApp.router(
              theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
              routerConfig: routeur,
            );
          },
        ),
      ),
    ),
  );
  await stabiliser(tester);
  routeur.go(Routes.classePour(classeA, eleveId: eleveA1));
  await stabiliser(tester);
}

void main() {
  group('L5 classe : Ou en est, rubriques en deux groupes', () {
    for (final Size taille in const <Size>[Size(390, 844), Size(1280, 800)]) {
      testWidgets('${taille.width.toInt()} : « Ou en est » quand la source '
          'existe, les deux groupes de rubriques', (WidgetTester tester) async {
        await _monterClasse(
          tester,
          taille: taille,
          autres: <Override>[
            portMaProgressionProvider.overrideWithValue(const _Progression()),
          ],
        );
        expect(
          find.text(t.suiviPedagogique.titre(prenom: 'Élève A1')),
          findsOneWidget,
        );
        expect(find.text(t.classe.groupeSuivre), findsOneWidget);
        for (final String libelle in <String>[
          t.classe.planning,
          t.classe.travail,
          t.classe.progression,
          t.classe.ressources,
        ]) {
          expect(find.text(libelle), findsOneWidget);
        }
      });
    }

    testWidgets('sans source : pas de « Ou en est », les rubriques restent', (
      WidgetTester tester,
    ) async {
      await _monterClasse(tester, taille: const Size(390, 844));
      expect(
        find.text(t.suiviPedagogique.titre(prenom: 'Élève A1')),
        findsNothing,
      );
      expect(find.text(t.classe.groupeSuivre), findsOneWidget);
    });
  });

  group('L7 observations : table au bureau, lignes au telephone', () {
    const Key ligne = ValueKey<String>(
      'observation-s-presente-foyer-a-eleve-1',
    );

    testWidgets('1280 : une table avec son en-tete, memes lignes', (
      WidgetTester tester,
    ) async {
      await monterHistorique(
        tester,
        depart: Routes.tuteurSuiviObservations,
        taille: const Size(1280, 800),
        observations: FauxHistoriqueObservations(lignes: visitesFoyerA()),
      );
      expect(find.byKey(ListeHistorique.tableKey), findsOneWidget);
      for (final String libelle in <String>[
        t.historique.table.date,
        t.historique.table.classe,
        t.historique.table.statut,
      ]) {
        expect(
          find.descendant(
            of: find.byType(EnteteTableHistorique),
            matching: find.text(libelle),
          ),
          findsOneWidget,
        );
      }
      expect(find.byKey(ligne), findsOneWidget);
      expect(
        tester.getSize(find.byKey(ListeHistorique.tableKey)).width,
        lessThanOrEqualTo(800),
      );
    });

    testWidgets('390 : les lignes de telephone, aucune table', (
      WidgetTester tester,
    ) async {
      await monterHistorique(
        tester,
        depart: Routes.tuteurSuiviObservations,
        observations: FauxHistoriqueObservations(lignes: visitesFoyerA()),
      );
      expect(find.byKey(ListeHistorique.tableKey), findsNothing);
      expect(find.byType(EnteteTableHistorique), findsNothing);
      expect(find.byKey(ligne), findsOneWidget);
    });
  });

  group('L8 compte : ce qu il faut regler, en tete', () {
    testWidgets('la source des finances existe : la carte, la dette, '
        'le profil a regulariser et « Recharger »', (
      WidgetTester tester,
    ) async {
      await monterCompte(
        tester,
        taille: const Size(1280, 900),
        surcharges: <Override>[
          portPaiementsFoyerProvider.overrideWithValue(
            const PaiementsFoyerFinanceDemo(JeuFoyerFinance.unARegulariser),
          ),
          portPolitiquesCommercialesProvider.overrideWithValue(
            const PolitiquesCommercialesDemo(),
          ),
          portPolitiqueFamilleProvider.overrideWithValue(
            const PolitiqueFamilleDemo(),
          ),
          portDetteFamilleProvider.overrideWithValue(const _Dette()),
        ],
      );
      expect(find.byKey(CarteAReglerCompte.cle), findsOneWidget);
      expect(find.byKey(CarteAReglerCompte.detteKey), findsOneWidget);
      expect(find.byKey(CarteAReglerCompte.rechargerKey), findsOneWidget);
      expect(find.text(t.compte.aRegler.titre), findsOneWidget);
      // Deux colonnes : la carte et « Preferences » ne sont pas l'une sous
      // l'autre.
      final double xCarte = tester
          .getTopLeft(find.byKey(CarteAReglerCompte.cle))
          .dx;
      final double xSection = tester
          .getTopLeft(
            find.byKey(PageCompte.cleSection(SectionCompte.compteSecurite)),
          )
          .dx;
      expect(xSection, greaterThan(xCarte + 300));
    });

    testWidgets('sans source (production) : aucune carte, jamais un montant '
        'invente', (WidgetTester tester) async {
      await monterCompte(tester);
      expect(find.byKey(CarteAReglerCompte.cle), findsNothing);
      expect(find.text(t.compte.aRegler.titre), findsNothing);
    });

    // R4 du directeur (24/12/2026) : un acces ferme sans facture n'est pas
    // toujours a payer, il peut etre offert. La liste des profils a payer le
    // dit, la carte l'attend.
    group('acces expire sans facture', () {
      final FinancesProfil eleve = DonneesFinanceDemo.profils(
        JeuFoyerFinance.unProfil,
      ).single;
      final Finder payer = find.byKey(CarteAReglerCompte.rechargerKey);
      final Finder rien = find.text(t.compte.aRegler.rien);
      Future<void> monter(WidgetTester tester, ListeAPayer liste) =>
          monterCompte(
            tester,
            surcharges: <Override>[
              portPaiementsFoyerProvider.overrideWithValue(
                const FinancesAccesOffert(facture: false),
              ),
              portPolitiquesCommercialesProvider.overrideWithValue(
                const PolitiquesCommercialesDemo(),
              ),
              portPolitiqueFamilleProvider.overrideWithValue(
                const PolitiqueFamilleDemo(),
              ),
              portRechargeFoyerProvider.overrideWithValue(liste),
            ],
          );

      testWidgets('rien de propose (acces offert) : aucun paiement a regler, '
          'aucun « Payer »', (WidgetTester tester) async {
        await monter(
          tester,
          ListeAPayer.propose(eleve.profilId, const <Montant>[]),
        );
        expect(rien, findsOneWidget);
        expect(payer, findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('la liste tarde : ni « Payer » ni « rien a regler » avant '
          'la reponse', (WidgetTester tester) async {
        final Completer<List<BeneficiaireRecharge>> attente =
            Completer<List<BeneficiaireRecharge>>();
        await monter(tester, ListeAPayer(() => attente.future));
        expect(rien, findsNothing);
        expect(payer, findsNothing);
        expect(
          find.descendant(
            of: find.byKey(CarteAReglerCompte.cle),
            matching: find.byType(Skeleton),
          ),
          findsWidgets,
        );
        attente.complete(<BeneficiaireRecharge>[
          BeneficiaireRecharge(
            id: eleve.profilId,
            prenom: eleve.prenom,
            montantsProposes: <Montant>[eleve.mensualite],
          ),
        ]);
        await stabiliser(tester);
        expect(rien, findsNothing);
        expect(payer, findsOneWidget);
      });
    });

    testWidgets('390 : une seule colonne, la carte avant « Mon espace »', (
      WidgetTester tester,
    ) async {
      await monterCompte(
        tester,
        surcharges: <Override>[
          portPaiementsFoyerProvider.overrideWithValue(
            const PaiementsFoyerFinanceDemo(JeuFoyerFinance.unARegulariser),
          ),
          portPolitiquesCommercialesProvider.overrideWithValue(
            const PolitiquesCommercialesDemo(),
          ),
          portPolitiqueFamilleProvider.overrideWithValue(
            const PolitiqueFamilleDemo(),
          ),
        ],
      );
      final double yCarte = tester
          .getTopLeft(find.byKey(CarteAReglerCompte.cle))
          .dy;
      final double yEspace = tester
          .getTopLeft(
            find.byKey(PageCompte.cleSection(SectionCompte.monEspace)),
          )
          .dy;
      expect(yCarte, lessThan(yEspace));
    });
  });
}
