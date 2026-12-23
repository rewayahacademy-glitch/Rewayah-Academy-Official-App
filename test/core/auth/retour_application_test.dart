// Le retour dans l'application installee apres une connexion ouverte dans le
// navigateur (Google, lien du courriel) : l'adresse demandee, la page du site
// qui rouvre l'application, ce que le routeur en fait, et ce que la page de
// connexion montre pendant l'echange ou apres un echec.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/auth/retour_application.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/magasin/version_magasin.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/features/connexion/connexion_page.dart';
import 'package:rewayah_academy/features/connexion/recuperation_page.dart';

import '../../router/support_routeur.dart';
import '../../support/harnais.dart';

const String _o = VersionMagasin.origine;
const String _app = '$schemeApplication://retour';

void main() {
  setUp(() => VersionMagasin.poserPourEssai(active: true));
  tearDown(() {
    // Ferme le delai en cours, puis repart de rien.
    terminerRetourConnexion(ouverte: true);
    retourConnexion.value = EtatRetourConnexion.aucun;
    VersionMagasin.poserPourEssai();
  });

  test("l'adresse demandee est la page du site, dans la langue de l'ecran", () {
    expect(
      adresseRetourApplication('ar'),
      '$_o/retour-application.html?langue=ar',
    );
    // Une adresse valide : un tiret bas (le nom du paquet) la casserait.
    expect(Uri.parse('$_app?code=x').scheme, schemeApplication);
  });

  test('la page, Android, iPhone et le code portent les memes noms', () {
    final String page = File('web/retour-application.html').readAsStringSync();
    final String android = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    final String gradle = File('android/app/build.gradle.kts')
        .readAsStringSync();
    expect(page, contains("ADRESSE = '$schemeApplication'"));
    expect(page, contains("var suite = 'retour?'"));
    expect(android, contains('android:scheme="$schemeApplication"'));
    expect(android, contains('android:host="retour"'));
    expect(
      File('ios/Runner/Info.plist').readAsStringSync(),
      contains('<string>$schemeApplication</string>'),
    );
    final String paquet = RegExp("PAQUET = '([^']+)'")
        .firstMatch(page)!
        .group(1)!;
    expect(gradle, contains('applicationId = "$paquet"'));
  });

  group('un retour a echanger', () {
    bool retour(String a) => detecterRetourConnexion(Uri.parse(a));

    test('un code', () {
      expect(retour('$_app?code=X'), isTrue);
      expect(retourConnexion.value, EtatRetourConnexion.enCours);
      terminerRetourConnexion(ouverte: true);
      expect(retour('$_o/retour-application.html?langue=fr&code=X'), isTrue);
    });

    test("jamais une session deja faite, qu'un autre site enverrait", () {
      expect(
        retour('$_app?access_token=a&refresh_token=b&expires_in=1'),
        isFalse,
      );
      expect(retour('$_app#access_token=a&refresh_token=b'), isFalse);
      expect(retourConnexion.value, EtatRetourConnexion.aucun);
    });

    test('jamais un refus', () {
      expect(retour('$_app?error=access_denied'), isFalse);
      expect(retour('$_app?code='), isFalse);
    });

    test('sur le web, rien ne change', () {
      VersionMagasin.poserPourEssai(active: false);
      expect(retour('$_o/?code=X'), isTrue);
      expect(retourConnexion.value, EtatRetourConnexion.aucun);
    });
  });

  test('ou mene le retour', () {
    String? chemin(String a) => cheminDuRetourApplication(Uri.parse(a));
    const String connexion = '${Routes.connexion}?mode=connexion';
    expect(chemin('$_app?code=X'), connexion);
    expect(chemin('$_app/tuteur/compte?code=X'), connexion);
    expect(chemin('$_o/retour-application.html?code=X'), connexion);
    expect(chemin('$_app?error=access_denied'), connexion);
    expect(
      Uri.parse(
        chemin('$_app?error=access_denied&error_code=signup_disabled&x=1')!,
      ).queryParameters,
      <String, String>{
        'error': 'access_denied',
        'error_code': 'signup_disabled',
      },
    );
    expect(chemin('$_o/?code=X'), isNull);
    expect(chemin('/connexion'), isNull);
    VersionMagasin.poserPourEssai(active: false);
    expect(chemin('$_o/retour-application.html?code=X'), isNull);
  });

  // Le message est celui que le telephone envoie a l'application.
  group("l'application rouverte", () {
    Future<GoRouter> revenir(
      WidgetTester tester,
      SessionState session,
      String lien, {
      Size taille = const Size(390, 844),
    }) async {
      final GoRouter routeur = await monterRouteur(
        tester,
        Routes.connexion,
        source: FausseSourceSession(session),
        taille: taille,
      );
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/navigation',
        const JSONMethodCodec().encodeMethodCall(
          MethodCall('pushRouteInformation', <String, Object?>{
            'location': lien,
            'state': null,
          }),
        ),
        (_) {},
      );
      await stabiliser(tester);
      return routeur;
    }

    testWidgets('sans session encore : la connexion', (
      WidgetTester tester,
    ) async {
      final GoRouter r = await revenir(
        tester,
        const SessionState.deconnecte(),
        '$_app?code=X',
      );
      // Jamais le questionnaire, meme sur un telephone sans compte connu.
      expect(lieu(r), '${Routes.connexion}?mode=connexion');
      expect(find.byType(ConnexionPage), findsOneWidget);
    });

    testWidgets('la session ouverte : son espace', (WidgetTester tester) async {
      final GoRouter r = await revenir(
        tester,
        sessionActive(AppRole.guardian),
        '$_app?code=X',
        taille: const Size(1000, 3000),
      );
      expect(lieu(r), Routes.tuteurAccueil);
    });

    testWidgets('inscriptions fermees : la page le dit', (
      WidgetTester tester,
    ) async {
      await revenir(
        tester,
        const SessionState.deconnecte(),
        '$_app?error=access_denied&error_code=signup_disabled',
      );
      expect(find.text(t.connexion.inscriptionFermee), findsOneWidget);
    });

    testWidgets("lien expire : la recuperation d'acces", (
      WidgetTester tester,
    ) async {
      final GoRouter r = await revenir(
        tester,
        const SessionState.deconnecte(),
        '$_app?error=access_denied&error_code=otp_expired',
      );
      expect(lieu(r), cheminRecuperation(MotifRecuperation.expire));
    });
  });

  group('la page de connexion', () {
    Finder google() => find.byWidgetPredicate(
      (Widget w) =>
          w is ActionPrincipale && w.libelle == t.connexion.avecGoogle,
    );

    Future<void> monter(WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hote(
          const ConnexionPage(),
          surcharges: <Override>[
            serviceAuthProvider.overrideWithValue(FauxServiceAuth()),
            demoAuthActiveProvider.overrideWithValue(false),
          ],
        ),
      );
      await stabiliser(tester);
    }

    testWidgets("attend pendant l'echange, puis dit l'echec", (
      WidgetTester tester,
    ) async {
      await monter(tester);
      expect(tester.widget<ActionPrincipale>(google()).enCours, isFalse);

      detecterRetourConnexion(Uri.parse('$_app?code=X'));
      await stabiliser(tester);
      expect(tester.widget<ActionPrincipale>(google()).enCours, isTrue);

      terminerRetourConnexion(ouverte: false);
      await stabiliser(tester);
      expect(tester.widget<ActionPrincipale>(google()).enCours, isFalse);
      expect(find.text(t.connexion.retourNonAbouti), findsOneWidget);
      // Dit une fois : une page ouverte plus tard n'en porte plus la trace.
      expect(retourConnexion.value, EtatRetourConnexion.aucun);
    });

    testWidgets("un echec arrive avant l'ouverture de la page est dit", (
      WidgetTester tester,
    ) async {
      detecterRetourConnexion(Uri.parse('$_app?code=X'));
      terminerRetourConnexion(ouverte: false);
      await monter(tester);
      expect(find.text(t.connexion.retourNonAbouti), findsOneWidget);
    });

    testWidgets("sans reponse, l'attente finit", (WidgetTester tester) async {
      await monter(tester);
      detecterRetourConnexion(Uri.parse('$_app?code=X'));
      await tester.pump(const Duration(seconds: 21));
      await stabiliser(tester);
      expect(tester.widget<ActionPrincipale>(google()).enCours, isFalse);
      expect(find.text(t.connexion.retourNonAbouti), findsOneWidget);
    });
  });
}
