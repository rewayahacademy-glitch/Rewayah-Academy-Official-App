// L'avis « remboursement fait » ouvre les paiements de la famille, plus la
// recharge (migration 20261219900000_h19d_avis_verite.sql). Sur le VRAI routeur
// : la cloche avec l'avis, puis la page ou le toucher mene, pour le tuteur
// (`/tuteur/compte/paiements`) et pour l'eleve adulte
// (`/eleve/finances/mouvements`). 412 et 1280 de large, francais, vraies
// polices. Donnees fictives seulement (aucun nom reel).
//
// Saute sans CAPTURE_DIR.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_mes_finances.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/finance/finances_profil.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/finance/mouvements_profil.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/notifications/cloche/annonces_cloche.dart';
import 'package:rewayah_academy/features/notifications/cloche/contenu_cloche.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';
import 'package:rewayah_academy/features/notifications/notifications_page.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../../router/support_routeur.dart' show lieu, stabiliser;
import '../../support/demo/finance_demo.dart';
import '../accueil_adulte/support_accueil_adulte_route.dart';
import 'support_cloche.dart';

/// Le remboursement fait : 65 USD, envoye a la banque la veille de l'avis.
final RemboursementPaiement _rembourse = RemboursementPaiement(
  etat: EtatRemboursement.envoye,
  montant: const Montant(6500, 'USD'),
  demandeLe: instantCloche.subtract(const Duration(days: 1, hours: 2)),
  envoyeLe: instantCloche.subtract(const Duration(minutes: 30)),
);

/// L'avis « remboursement fait » (phrase de la famille), et une seance
/// terminee plus ancienne, sans destination.
List<NotificationTuteur> _notifs(String destination) => <NotificationTuteur>[
  NotificationTuteur(
    id: 'h19d-rembourse',
    titre: contenuNotificationPour(
      'remboursement_effectue',
      const <String, dynamic>{},
    ).titre,
    date: instantCloche.subtract(const Duration(minutes: 25)),
    destination: destination,
    lue: false,
    evenement: 'remboursement_effectue',
  ),
  NotificationTuteur(
    id: 'h19d-seance',
    titre: 'Séance terminée : 3 présents sur 3',
    date: instantCloche.subtract(const Duration(days: 2)),
  ),
];

/// Les paiements du foyer : la demonstration, sauf l'historique, ou le
/// paiement de novembre porte son remboursement.
class _PaiementsRembourses implements PortPaiementsFoyer {
  const _PaiementsRembourses();

  static const PaiementsFoyerFinanceDemo _demo = PaiementsFoyerFinanceDemo(
    JeuFoyerFinance.tousFinances,
  );

  @override
  Future<PageCurseur<PaiementFoyer>> historique({String? curseur}) async =>
      PageCurseur<PaiementFoyer>.enMemoire(_paiements, curseur: curseur);

  static final List<PaiementFoyer> _paiements = <PaiementFoyer>[
    PaiementFoyer(
      id: 'h19d-p-novembre',
      montantMineur: 6500,
      devise: 'USD',
      statutServeur: 'confirme',
      date: DateTime.utc(2026, 11, 2, 14, 5),
      justificatifDisponible: true,
      remboursement: _rembourse,
    ),
    PaiementFoyer(
      id: 'h19d-p-octobre',
      montantMineur: 5500,
      devise: 'USD',
      statutServeur: 'confirme',
      date: DateTime.utc(2026, 10, 1, 9),
      justificatifDisponible: true,
    ),
    PaiementFoyer(
      id: 'h19d-p-septembre',
      montantMineur: 5500,
      devise: 'USD',
      statutServeur: 'confirme',
      date: DateTime.utc(2026, 9, 1, 9),
      justificatifDisponible: true,
    ),
  ];

  @override
  Future<PageCurseur<MouvementProfil>> mouvements(
    String profilId, {
    String? curseur,
  }) => _demo.mouvements(profilId, curseur: curseur);

  @override
  Future<List<MouvementFoyer>> derniersMouvements({int limite = 3}) =>
      _demo.derniersMouvements(limite: limite);

  @override
  Future<PaiementFoyer?> detail(String id) => _demo.detail(id);

  @override
  Future<FinancesFoyer> finances() => _demo.finances();

  @override
  Future<SoldesFoyer> soldes() => _demo.soldes();
}

/// Les mouvements de l'eleve adulte : la recharge remboursee, la mensualite.
final List<MouvementProfil> _mouvementsAdulte = <MouvementProfil>[
  MouvementProfil(
    id: 'h19d-m-recharge',
    date: DateTime.utc(2026, 11, 2, 14, 5),
    nature: NatureMouvement.recharge,
    montant: const Montant(6500, 'USD'),
    remboursement: _rembourse,
  ),
  MouvementProfil(
    id: 'h19d-m-mensualite',
    date: DateTime.utc(2026, 11, 1, 6),
    nature: NatureMouvement.debitPeriode,
    montant: const Montant(-6500, 'USD'),
    periode: DateTime(2026, 11),
  ),
];

/// Touche l'avis dans la cloche ouverte.
Future<void> _toucherLAvis(WidgetTester tester) async {
  final Finder avis = find.descendant(
    of: find.byType(ContenuCloche),
    matching: find.text(t.notifications.evenements.remboursementEffectue),
  );
  expect(avis, findsOneWidget);
  await tester.tap(avis);
  await pas(tester, fois: 20);
}

void main() {
  group('Captures H19-D, avis « remboursement fait »', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

    for (final Size taille in const <Size>[Size(412, 915), Size(1280, 800)]) {
      final int largeur = taille.width.toInt();

      testWidgets('tuteur : la cloche, puis ses paiements, $largeur', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr));
        final GoRouter routeur = await monterCloche(
          tester,
          port: FauxNotifsCloche(
            _notifs(Routes.compteTuteurSousPage('paiements')),
          ),
          source: FausseSourceAnnonces(<AnnonceCloche>[]),
          taille: taille,
          autres: <Override>[
            portPaiementsFoyerProvider.overrideWithValue(
              const _PaiementsRembourses(),
            ),
          ],
        );
        await ouvrirLaCloche(tester);
        await pas(tester);
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturerVue(tester, 'h19d_tuteur_cloche_$largeur')}',
        );

        await _toucherLAvis(tester);
        expect(lieu(routeur), Routes.compteTuteurSousPage('paiements'));
        expect(
          find.byKey(const ValueKey<String>('paiement-h19d-p-novembre')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturerVue(tester, 'h19d_tuteur_paiements_$largeur')}',
        );
      });

      testWidgets('eleve adulte : la cloche, puis ses mouvements, $largeur', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr));
        final GoRouter routeur = await monterAccueilAdulteReel(
          tester,
          taille: taille,
          role: AppRole.student,
          depart: Routes.eleve,
          surcharges: <Override>[
            ...surchargesAccueilAdulte(accueil: Valeur(accueilDemo())),
            portNotificationsProvider.overrideWithValue(
              FauxNotifsCloche(_notifs(Routes.eleveFinancesMouvements)),
            ),
            sourceAnnoncesClocheProvider.overrideWithValue(
              FausseSourceAnnonces(<AnnonceCloche>[]),
            ),
            horlogeNotificationsProvider.overrideWithValue(() => instantCloche),
            mesMouvementsProvider.overrideWith(
              (Ref _, String? curseur) async =>
                  PageCurseur<MouvementProfil>.enMemoire(
                    _mouvementsAdulte,
                    curseur: curseur,
                  ),
            ),
          ],
        );
        await ouvrirLaCloche(tester);
        await pas(tester);
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturerVue(tester, 'h19d_eleve_adulte_cloche_$largeur')}',
        );

        await _toucherLAvis(tester);
        await stabiliser(tester);
        expect(lieu(routeur), Routes.eleveFinancesMouvements);
        expect(find.text(t.ficheEleve.mouvements.titre), findsWidgets);
        expect(tester.takeException(), isNull);
        debugPrint(
          'PNG ${await capturerVue(tester, 'h19d_eleve_adulte_mouvements_$largeur')}',
        );
      });
    }
  });
}
