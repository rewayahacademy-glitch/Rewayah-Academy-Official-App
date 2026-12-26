// REMBOURSEMENT (directeur, 24/12/2026) : l'avis d'un remboursement. La
// direction lit qu'on lui en demande un, et l'ouvre dans « A valider » ; celui
// qui a paye lit la decision, avec la somme ou le motif. L'ouvrir ne decide
// rien.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/app.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/capacites/port_demandes_remboursement.dart';
import 'package:rewayah_academy/core/capacites/port_notifications.dart';
import 'package:rewayah_academy/core/capacites/port_paiements_foyer.dart';
import 'package:rewayah_academy/core/finance/format_montant.dart';
import 'package:rewayah_academy/core/finance/montant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/admin_finance/a_valider/a_valider_page.dart';
import 'package:rewayah_academy/features/notifications/cloche/annonces_cloche.dart';
import 'package:rewayah_academy/features/notifications/cloche/contenu_cloche.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';
import 'package:rewayah_academy/features/notifications/notifications_page.dart';

import '../../router/support_routeur.dart' show lieu;
import '../../support/monter_admin_demo.dart' show monterAdminDemo;
import '../admin_finance/a_valider/support_remboursement_direction.dart';
import '../foyer/support_remboursement.dart';
import 'support_cloche.dart';

const String _demande = '0b7c4a7e-1f2a-4c3d-9e8f-123456789abc';

/// Ce que le serveur pose sur l'avis de celui qui a paye.
const Map<String, dynamic> _acceptee = <String, dynamic>{
  'portee': 'foyer',
  'etat': 'acceptee',
  'demande_id': _demande,
  'source_id': 'x',
  'raison': 'retractation',
  'montant_mineur': 4231,
  'devise': 'USD',
};

const Map<String, dynamic> _refusee = <String, dynamic>{
  'portee': 'foyer',
  'etat': 'refusee',
  'demande_id': _demande,
  'source_id': 'x',
  'raison': 'autre',
  'devise': 'USD',
  'motif': 'Le mois a commencé.',
};

/// Ce qu'il pose sur celui de la direction.
const Map<String, dynamic> _pourLaDirection = <String, dynamic>{
  'demande_id': _demande,
  'raison': 'autre',
  'dans_delai': false,
};

/// [geste] : ce que le serveur dit attendre de la personne.
NotificationTuteur _lire(
  Map<String, dynamic> params, {
  String evenement = 'remboursement_demande',
  String destination = Routes.adminFinancePaiements,
  bool geste = false,
}) => notificationDepuis(<String, dynamic>{
  'id': 'r1',
  'evenement': evenement,
  'params': params,
  'destination': destination,
  'cree_le': '2026-11-21T19:00:00Z',
  'lu_le': null,
  'geste_requis': geste,
}, titrePour: contenuNotificationPour);

final String _chezLeTuteur = Routes.compteTuteurSousPage('paiements');

void main() {
  setUpAll(() async {
    await LocaleSettings.setLocale(AppLocale.ar);
    await LocaleSettings.setLocale(AppLocale.en);
  });
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('celui qui a paye lit la decision', () {
    test('acceptee : la somme que le serveur a decidee, dans sa langue', () {
      for (final (AppLocale langue, String attendu) in <(AppLocale, String)>[
        (AppLocale.fr, r'Remboursement de 42,31 $ accepté.'),
        (AppLocale.ar, r'وافقت الإدارة على استرداد 42,31 $.'),
        (AppLocale.en, r'Refund of 42,31 $ approved.'),
      ]) {
        LocaleSettings.setLocaleSync(langue);
        final NotificationTuteur n = _lire(
          _acceptee,
          destination: _chezLeTuteur,
        );
        expect(simple(n.titre), attendu);
        expect(n.texte, isNull);
        expect(n.destination, _chezLeTuteur);
        expect(n.type, TypeNotification.accesFinance);
      }
    });

    test('refusee par la banque : la phrase de la page du paiement', () {
      for (final AppLocale langue in <AppLocale>[
        AppLocale.fr,
        AppLocale.ar,
        AppLocale.en,
      ]) {
        LocaleSettings.setLocaleSync(langue);
        final NotificationTuteur n = _lire(<String, dynamic>{
          'portee': 'foyer',
          'etat': 'echec',
          'source_id': 'refus:7',
          'montant_mineur': 4231,
          'devise': 'USD',
        }, destination: _chezLeTuteur);
        expect(
          n.titre,
          t.ficheEleve.mouvements.suiviRemboursement.echec(
            montant: formaterMontant(const Montant(4231, 'USD')),
          ),
        );
        expect(n.destination, _chezLeTuteur);
      }
    });

    test('sans somme lisible, la decision seule', () {
      for (final Map<String, dynamic> sans in <Map<String, dynamic>>[
        <String, dynamic>{..._acceptee}..remove('montant_mineur'),
        <String, dynamic>{..._acceptee}..remove('devise'),
        <String, dynamic>{..._acceptee, 'montant_mineur': 0},
        <String, dynamic>{..._acceptee, 'montant_mineur': '4231'},
      ]) {
        expect(_lire(sans).titre, 'Remboursement accepté.', reason: '$sans');
      }
    });

    test('refusee : le motif ecrit par la direction', () {
      final NotificationTuteur n = _lire(_refusee, destination: _chezLeTuteur);
      expect(simple(n.titre), 'Remboursement refusé : Le mois a commencé.');
      expect(
        simple(
          _lire(<String, dynamic>{..._refusee, 'motif': 'Payé.\n\nSuivi.'})
              .titre,
        ),
        'Remboursement refusé : Payé. Suivi.',
      );
      expect(
        _lire(<String, dynamic>{..._refusee, 'motif': '  '}).titre,
        'Remboursement refusé.',
      );
    });

    // La direction rend aussi d'elle-meme : l'avis part a une personne qui n'a
    // rien demande.
    test('jamais « votre demande »', () {
      for (final (AppLocale langue, String mot) in <(AppLocale, String)>[
        (AppLocale.fr, 'demande'),
        (AppLocale.ar, 'طلبك'),
        (AppLocale.en, 'your request'),
      ]) {
        LocaleSettings.setLocaleSync(langue);
        expect(
          _lire(_acceptee).titre.toLowerCase(),
          isNot(contains(mot)),
          reason: langue.name,
        );
      }
    });

    test('une etape inconnue ne devient ni un accord ni un refus', () {
      expect(
        _lire(<String, dynamic>{..._acceptee, 'etat': 'autre_chose'}).titre,
        t.notifications.evenements.inconnu,
      );
    });
  });

  test('un mois rembourse n est pas un paiement oublie', () {
    for (final (AppLocale langue, String attendu) in <(AppLocale, String)>[
      (AppLocale.fr, "Votre mois est remboursé : l'accès est suspendu."),
      (AppLocale.ar, 'أُعيد إليك مبلغ الشهر، فتوقف الدخول إلى الحصص.'),
      (AppLocale.en, 'Your month was refunded: access is suspended.'),
    ]) {
      LocaleSettings.setLocaleSync(langue);
      final NotificationTuteur n = _lire(
        <String, dynamic>{'portee': 'foyer', 'cause': 'remboursement'},
        evenement: 'acces_suspendu_paiement',
        destination: Routes.tuteurFoyerRecharge,
      );
      expect(simple(n.titre), attendu);
    }
  });

  group('la direction lit la demande', () {
    test('et l ouvre dans « A valider »', () {
      final NotificationTuteur n = _lire(_pourLaDirection);
      expect(n.titre, t.push1.evenements.remboursementDemande);
      expect(n.texte, isNull);
      expect(n.destination, Routes.adminFinanceAValider);
    });

    // La direction vient de rembourser elle-meme : l'envoi suit seul.
    test("un avis d'avant, sans demande, ouvre toujours les paiements, et "
        'n attend aucun geste', () {
      for (final String page in <String>[
        Routes.adminFinancePaiements,
        Routes.comptablePaiementsFamilles,
      ]) {
        final NotificationTuteur n = _lire(const <String, dynamic>{
          'remboursement_id': 'x',
          'commande_id': 'y',
        }, destination: page);
        expect(n.titre, t.push1.evenements.remboursementDemande);
        expect(n.destination, page);
        expect(LigneNotification.indicateurLigne(n), isNull);
        expect(
          LigneNotification.phraseSemantique(n),
          isNot(contains(t.push1.gestes.traiterDemande)),
        );
      }
    });

    test('« Traiter la demande » attend que le serveur le dise', () {
      expect(LigneNotification.indicateurLigne(_lire(_pourLaDirection)), null);
      final NotificationTuteur n = _lire(_pourLaDirection, geste: true);
      expect(LigneNotification.indicateurLigne(n), isNotNull);
      expect(
        LigneNotification.phraseSemantique(n),
        contains(t.push1.gestes.traiterDemande),
      );
      expect(n.destination, Routes.adminFinanceAValider);
    });

    test('un envoi refuse par la banque garde sa page', () {
      expect(
        _lire(const <String, dynamic>{
          'commande_id': 'y',
          'demande_id': _demande,
        }, evenement: 'remboursement_echec').destination,
        Routes.adminFinancePaiements,
      );
    });
  });

  group('ouvrir l avis ne decide rien', () {
    testWidgets('chez celui qui a paye : il mene au paiement', (
      WidgetTester tester,
    ) async {
      final ServeurRemboursement serveur = ServeurRemboursement();
      final FauxNotifsCloche port = FauxNotifsCloche(<NotificationTuteur>[
        _lire(_refusee, destination: _chezLeTuteur),
      ]);
      final GoRouter routeur = await monterCloche(
        tester,
        port: port,
        source: FausseSourceAnnonces(<AnnonceCloche>[]),
        autres: <Override>[
          portPaiementsFoyerProvider.overrideWithValue(serveur.foyer),
          portDemandesRemboursementProvider.overrideWithValue(serveur.port),
        ],
      );
      await ouvrirLaCloche(tester);
      await tester.tap(find.byKey(ContenuCloche.cleLigne('n-r1')));
      await pas(tester);

      expect(lieu(routeur), _chezLeTuteur);
      expect(port.lues, <String>['r1']);
      expect(serveur.recus('remboursement_demander'), isEmpty);
    });

    testWidgets('chez la direction : il mene a la demande', (
      WidgetTester tester,
    ) async {
      final ServeurDirection serveur = ServeurDirection();
      final FauxNotifsCloche port = FauxNotifsCloche(<NotificationTuteur>[
        _lire(_pourLaDirection),
      ]);
      await monterAdminDemo(
        tester,
        route: Routes.adminFinancePaiements,
        plus: <Override>[
          ...serveur.surcharges(),
          portNotificationsProvider.overrideWithValue(port),
          sourceAnnoncesClocheProvider.overrideWithValue(
            FausseSourceAnnonces(<AnnonceCloche>[]),
          ),
          horlogeNotificationsProvider.overrideWithValue(() => instantCloche),
        ],
      );
      await ouvrirLaCloche(tester);
      await tester.tap(find.byKey(ContenuCloche.cleLigne('n-r1')));
      await pas(tester);

      expect(
        lieu(
          ProviderScope.containerOf(tester.element(find.byType(RewayahApp)))
              .read(routeurProvider),
        ),
        Routes.adminFinanceAValider,
      );
      expect(
        find.byKey(
          AValiderBloc.cleDemande(serveur.demandes.first['id'] as String),
        ),
        findsOneWidget,
      );
      expect(port.lues, <String>['r1']);
      expect(serveur.decisions, isEmpty);
      expect(serveur.envois, isEmpty);
    });
  });
}
