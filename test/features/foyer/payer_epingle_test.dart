// PAYER DES LE PLACEMENT (01/01/2027) : au telephone, la famille arrive sur
// « Paiement » avec l'eleve deja choisi ; « Payer 40 $ » se voit sans defiler,
// au-dessus de la barre du bas, et l'eleve choisi est en tete. L'avis unique dit
// la classe, les heures et la somme, et ouvre la page sur l'eleve. Noms et
// montants inventes, Stripe imite.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/notifications_supabase.dart';
import 'package:rewayah_academy/core/finance/formulaire_stripe.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/features/foyer/invitation_conjoint.dart';
import 'package:rewayah_academy/features/notifications/contenu_notification.dart';

import '../../capture/outil_capture.dart' hide stabiliser;
import '../../router/support_routeur.dart' show stabiliser;
import '../../support/demo/finance_demo.dart';
import '../../support/garde_interface.dart';
import 'support_serveur_paiement.dart';

const String _mariam = DonneesFinanceDemo.mariamId;
const String _yusuf = 'eleve-frere';

Future<ServeurPaiement> _ouvrir(
  WidgetTester tester, {
  Size taille = const Size(390, 844),
  TextDirection direction = TextDirection.ltr,
  List<String> choisis = const <String>[_yusuf],
}) async {
  final ServeurPaiement serveur = ServeurPaiement(<ProfilServeur>[
    ProfilServeur(_mariam, 'Mariam', suivant: 5500),
    ProfilServeur(_yusuf, 'Yusuf', du: 4000),
  ], formulaire: true);
  final Paiement app = await monterPaiement(
    tester,
    serveur,
    taille: taille,
    direction: direction,
  );
  app.routeur.go(Routes.tuteurAccueil);
  await stabiliser(tester);
  unawaited(
    app.routeur.push(
      choisis.isEmpty
          ? Routes.tuteurFoyerRecharge
          : Routes.rechargePour(choisis),
    ),
  );
  await stabiliser(tester);
  return serveur;
}

void main() {
  final Finder payer = find.byKey(RechargeFoyerPage.payerKey);

  testWidgets(
    'au telephone, « Payer » se voit sans defiler et mene a la carte',
    (WidgetTester tester) async {
      await _ouvrir(tester);
      expect(payer, findsOneWidget);
      expect(
        tester.getRect(payer).bottom,
        lessThan(tester.getRect(find.byKey(NavShell.barreBasseKey)).top),
      );
      expect(
        tester.getTopLeft(find.text('Yusuf').first).dy,
        lessThan(tester.getTopLeft(find.text('Mariam').first).dy),
        reason: 'l eleve choisi en tete, celui qui ne doit rien apres',
      );
      verifierUnSeulBoutonPlein(tester);
      await tester.tap(payer);
      await stabiliser(tester);
      expect(find.byType(FormulaireStripe), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('sans eleve choisi, ou plus large : le bouton reste a sa place', (
    WidgetTester tester,
  ) async {
    await _ouvrir(tester, choisis: const <String>[]);
    expect(tester.getRect(payer).bottom, greaterThan(844));
    await tester.pumpWidget(const SizedBox());
    await _ouvrir(tester, taille: const Size(1280, 800));
    expect(payer, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('l avis unique', () {
    const String eleve = 'e0000001-0000-4000-8000-000000000002';
    const Map<String, dynamic> params = <String, dynamic>{
      'premier': true,
      'eleve_id': eleve,
      'eleve_prenom': 'Yusuf',
      'creneau': <String, dynamic>{
        'jours': <int>[1],
        'heures_locales': <int>[18],
        'minutes_locales': <int>[30],
      },
      'montant_mineur': 4000,
      'devise': 'USD',
      'limite_local': '2027-01-04T14:00:00',
    };

    test('dit l eleve, l heure, la somme et la date limite', () {
      final String lu = contenuNotificationPour(
        'paiement_relance',
        params,
      ).titre.replaceAll(RegExp('[\u00a0\u202f]'), ' ');
      for (final String mot in <String>['Yusuf', '18:30', r'40 $', '14:00']) {
        expect(lu, contains(mot));
      }
      expect(
        contenuNotificationPour('paiement_relance', <String, dynamic>{
          ...params,
          'format': 'individuel',
        }).titre,
        contains('cours individuel'),
      );
      expect(
        contenuNotificationPour('paiement_relance', const <String, dynamic>{
          'premier': true,
        }).titre,
        t.notifications.evenements.paiementPremier,
        reason: 'un avis d avant garde sa phrase',
      );
    });

    test('ouvre le paiement de cet eleve', () {
      String? vers(Map<String, dynamic> p, [String e = 'paiement_relance']) =>
          destinationPremierPaiement(Routes.tuteurFoyerRecharge, p, e);
      expect(vers(params), Routes.rechargePour(const <String>[eleve]));
      expect(vers(const <String, dynamic>{}), Routes.tuteurFoyerRecharge);
      expect(
        vers(const <String, dynamic>{'premier': true, 'eleve_id': '../x'}),
        Routes.tuteurFoyerRecharge,
      );
    });
  });

  group('captures', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await LocaleSettings.setLocale(AppLocale.ar);
      await LocaleSettings.setLocale(AppLocale.fr);
    });
    setUp(masquerRubanDebug);
    for (final Size taille in const <Size>[Size(390, 844), Size(1280, 800)]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String nom =
            '1-page-de-paiement-${langue.languageCode}-'
            '${taille.width.toInt()}';
        testWidgets(nom, (WidgetTester tester) async {
          LocaleSettings.setLocaleSync(langue);
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await _ouvrir(
            tester,
            taille: taille,
            direction: langue == AppLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
          );
          await capturerVue(tester, nom);
        });
      }
    }
  });
}
