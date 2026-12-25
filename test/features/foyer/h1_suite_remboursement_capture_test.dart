// H1-SUITE R2 : la phrase du remboursement sous la ligne de son paiement, dans
// les mouvements d'un profil du foyer, sur le VRAI routeur
// (`/tuteur/foyer/:eleveId/mouvements`). Les trois marches : demande par la
// direction, envoye a la banque (avec le delai de la banque), parti en echec.
// 390, 1280 et 1440 de large, francais et arabe, vraies polices. Donnees
// fictives seulement (aucun nom reel).
//
// Saute sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/finance/mouvements_profil.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/foyer/remboursement_paiement.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../router/support_routeur.dart';
import '../../support/demo/finance_demo.dart';
import '../../support/harnais.dart';

const String _id = 'h1s-eleve-1';

/// Les mouvements d'un profil : trois recharges, chacune a une marche de son
/// remboursement, et la mensualite de decembre.
final List<MouvementProfil> _mouvements = <MouvementProfil>[
  MouvementProfil(
    id: 'h1s-m-demande',
    date: DateTime.utc(2026, 12, 2, 14, 5),
    nature: NatureMouvement.recharge,
    montant: const Montant(6500, 'USD'),
    remboursement: RemboursementPaiement(
      etat: EtatRemboursement.demande,
      montant: const Montant(6500, 'USD'),
      demandeLe: DateTime.utc(2026, 12, 16, 15),
    ),
  ),
  MouvementProfil(
    id: 'h1s-m-mensualite',
    date: DateTime.utc(2026, 12, 1, 6),
    nature: NatureMouvement.debitPeriode,
    montant: const Montant(-5500, 'USD'),
    periode: DateTime(2026, 12),
  ),
  MouvementProfil(
    id: 'h1s-m-envoye',
    date: DateTime.utc(2026, 11, 3, 10, 30),
    nature: NatureMouvement.recharge,
    montant: const Montant(5500, 'USD'),
    remboursement: RemboursementPaiement(
      etat: EtatRemboursement.envoye,
      montant: const Montant(5500, 'USD'),
      demandeLe: DateTime.utc(2026, 12, 10, 9),
      envoyeLe: DateTime.utc(2026, 12, 11, 9, 2),
    ),
  ),
  MouvementProfil(
    id: 'h1s-m-echec',
    date: DateTime.utc(2026, 10, 5, 16, 45),
    nature: NatureMouvement.recharge,
    montant: const Montant(5500, 'USD'),
    remboursement: RemboursementPaiement(
      etat: EtatRemboursement.echec,
      montant: const Montant(5500, 'USD'),
      demandeLe: DateTime.utc(2026, 12, 12, 8),
      echecLe: DateTime.utc(2026, 12, 12, 8, 1),
    ),
  ),
];

/// Le port des paiements du foyer : la demonstration, sauf les mouvements du
/// profil, qui portent les trois marches du remboursement.
class _PaiementsAvecRemboursements implements PortPaiementsFoyer {
  const _PaiementsAvecRemboursements();

  static const PaiementsFoyerFinanceDemo _demo = PaiementsFoyerFinanceDemo(
    JeuFoyerFinance.tousFinances,
  );

  @override
  Future<PageCurseur<MouvementProfil>> mouvements(
    String profilId, {
    String? curseur,
  }) async =>
      PageCurseur<MouvementProfil>.enMemoire(_mouvements, curseur: curseur);

  @override
  Future<List<MouvementFoyer>> derniersMouvements({int limite = 3}) =>
      _demo.derniersMouvements(limite: limite);

  @override
  Future<PaiementFoyer?> detail(String id) => _demo.detail(id);

  @override
  Future<FinancesFoyer> finances() => _demo.finances();

  @override
  Future<PageCurseur<PaiementFoyer>> historique({String? curseur}) =>
      _demo.historique(curseur: curseur);

  @override
  Future<SoldesFoyer> soldes() => _demo.soldes();
}

FauxServiceAppairage _foyer() =>
    FauxServiceAppairage()
      ..elevesRendus = <EleveDuFoyer>[
        const EleveDuFoyer(
          id: _id,
          prenom: 'Élève A1',
          identifiantImmuable: 'STUD-H1S-000001',
          mode: InterfaceMode.standard,
          camera: CameraPolicy.allowed,
        ),
      ];

void main() {
  group('Capture H1-SUITE R2', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final Size taille in const <Size>[
        Size(390, 1100),
        Size(1280, 900),
        Size(1440, 900),
      ]) {
        final int largeur = taille.width.toInt();
        testWidgets('mouvements du profil, ${langue.languageCode}, $largeur', (
          WidgetTester tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
          tester.view.physicalSize = taille;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          late GoRouter routeur;
          await tester.pumpWidget(
            ProviderScope(
              overrides: <Override>[
                ...surchargesRouteur(
                  FausseSourceSession(sessionActive(AppRole.guardian)),
                  appairage: _foyer(),
                ),
                horsLigneProvider.overrideWith(
                  (Ref _) => Stream<bool>.value(false),
                ),
                portPaiementsFoyerProvider.overrideWithValue(
                  const _PaiementsAvecRemboursements(),
                ),
              ],
              child: TranslationProvider(
                child: Consumer(
                  builder: (BuildContext contexte, WidgetRef ref, Widget? _) {
                    routeur = ref.read(routeurProvider);
                    return MaterialApp.router(
                      theme: AppTheme.pour(
                        InterfaceMode.standard,
                        Brightness.light,
                      ),
                      locale: TranslationProvider.of(contexte).flutterLocale,
                      supportedLocales: AppLocaleUtils.supportedLocales,
                      localizationsDelegates:
                          GlobalMaterialLocalizations.delegates,
                      debugShowCheckedModeBanner: false,
                      routerConfig: routeur,
                    );
                  },
                ),
              ),
            ),
          );
          await stabiliser(tester);
          routeur.go(Routes.ficheEleveSousPage(_id, 'mouvements'));
          await stabiliser(tester);
          // Les trois marches sont la, sous leur paiement.
          for (final String id in <String>[
            'h1s-m-demande',
            'h1s-m-envoye',
            'h1s-m-echec',
          ]) {
            expect(find.byKey(PhraseRemboursement.cle(id)), findsOneWidget);
          }
          debugPrint(
            'PNG ${await capturerVue(tester, 'r2_mouvements_${langue.languageCode}_$largeur')}',
          );
        });
      }
    }
  });
}
