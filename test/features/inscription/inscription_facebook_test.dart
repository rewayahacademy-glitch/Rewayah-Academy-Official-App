// INSCRIPTION-FACEBOOK (directeur, 04/12/2026 ; RETOURS-TERRAIN-INSCRIPTIONS
// R49 b) : les familles qui remplissent le questionnaire dans le navigateur
// integre de Facebook ou d'Instagram perdaient leurs reponses en touchant le
// lien du courriel (il s'ouvre dans un autre navigateur). Ici :
// - le reperage du navigateur integre par l'agent utilisateur ;
// - l'ecran d'acces qui dit de rester sur la page et met le code en premier ;
// - l'ecran « Que venez-vous faire ? » qui dit ou sont les reponses et ramene
//   aux questions en une etape ;
// - les captures R3 a 412, 1280 et 1440 (CAPTURE_DIR).
//
//   CAPTURE_DIR=docs/current/captures/E2E/inscription-facebook \
//     flutter test --no-pub test/features/inscription/inscription_facebook_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/auth/navigateur_integre.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart';
import 'package:rewayah_academy/core/candidature/port_inscription_candidat.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/service_dossier.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart'
    show sourceSessionProvider;
import 'package:rewayah_academy/features/connexion/saisie_code_courriel.dart';
import 'package:rewayah_academy/features/inscription/etapes/usage_etape.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/acces_questionnaire.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/memoire_appareil.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/onboarding_donnees.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/questionnaire_inscription.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/questionnaire_page.dart';

import '../../capture/outil_capture.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';

/// Un adulte debutant, tout repondu.
const QuestionnaireInscription _moiComplet = QuestionnaireInscription(
  commence: true,
  apprendre: true,
  pourQui: PourQui.moi,
  apprenants: <ApprenantQuestionnaire>[
    ApprenantQuestionnaire(
      prenom: 'Amina',
      genre: Genre.femme,
      niveau: NiveauDeclare.debutLettres,
      objectif: ObjectifOnboarding.lire,
      titulaire: true,
    ),
  ],
  langue: 'francais',
  fuseau: 'Europe/Paris',
);

/// Des agents utilisateurs releves sur de vrais appareils.
const String _facebookIos =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 '
    '[FBAN/FBIOS;FBAV/470.0.0.40.97;FBBV/612345678;FBDV/iPhone14,5;'
    'FBMD/iPhone;FBSN/iOS;FBSV/17.5;FBSS/3;FBID/phone;FBLC/fr_FR;FBOP/5]';
const String _facebookAndroid =
    'Mozilla/5.0 (Linux; Android 14; SM-A546B Build/UP1A.231005.007; wv) '
    'AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 '
    'Chrome/131.0.6778.39 Mobile Safari/537.36 '
    '[FB_IAB/FB4A;FBAV/489.0.0.66.81;]';
const String _instagram =
    'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Version/4.0 Chrome/131.0.0.0 Mobile Safari/537.36 '
    'Instagram 356.0.0.41.101 Android';
const String _chrome =
    'Mozilla/5.0 (Linux; Android 14; SM-A546B) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';
const String _safari =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 '
    'Safari/604.1';

Future<GoRouter> _monterAcces(
  WidgetTester tester, {
  required bool integre,
  Size taille = const Size(412, 915),
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  ecrireMemoireAppareil(clefQuestionnaire, _moiComplet.versTexte());
  addTearDown(() => effacerMemoireAppareil(clefQuestionnaire));
  late GoRouter routeur;
  await tester.pumpWidget(
    hoteRoutant(
      depart: '${Routes.commencer}?etape=$codeEtapeAcces',
      surcharges: <Override>[
        sourceSessionProvider.overrideWithValue(FausseSourceSession()),
        serviceAuthProvider.overrideWithValue(FauxServiceAuth()),
        navigateurIntegreProvider.overrideWithValue(integre),
      ],
      routes: <RouteBase>[
        GoRoute(
          path: Routes.commencer,
          builder: (BuildContext contexte, GoRouterState etat) {
            routeur = GoRouter.of(contexte);
            return QuestionnairePage(code: etat.uri.queryParameters['etape']);
          },
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return routeur;
}

Future<GoRouter> _monterPortes(
  WidgetTester tester, {
  Size taille = const Size(412, 915),
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  effacerMemoireAppareil(clefQuestionnaire);
  addTearDown(() => effacerMemoireAppareil(clefQuestionnaire));
  late GoRouter routeur;
  await tester.pumpWidget(
    hoteRoutant(
      depart: Routes.inscriptionUsage,
      surcharges: <Override>[
        sourceSessionProvider.overrideWithValue(FausseSourceSession()),
        serviceAuthProvider.overrideWithValue(FauxServiceAuth()),
        serviceDossierProvider.overrideWithValue(FauxServiceDossier()),
        portInscriptionCandidatProvider.overrideWithValue(null),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
      ],
      routes: <RouteBase>[
        GoRoute(
          path: Routes.inscriptionUsage,
          builder: (BuildContext contexte, GoRouterState _) {
            routeur = GoRouter.of(contexte);
            return const UsageEtape();
          },
        ),
        GoRoute(
          path: Routes.commencer,
          builder: (BuildContext contexte, GoRouterState etat) {
            routeur = GoRouter.of(contexte);
            return Scaffold(body: Text('COMMENCER ${etat.uri.query}'));
          },
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return routeur;
}

Future<void> _envoyer(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('questionnaire-acces-courriel')),
    'famille@exemple.com',
  );
  await tester.pump();
  final Finder envoyer = find.byKey(
    const ValueKey<String>('questionnaire-acces-envoyer'),
  );
  await tester.ensureVisible(envoyer);
  await tester.pumpAndSettle();
  await tester.tap(envoyer);
  await tester.pumpAndSettle();
}

void main() {
  group('reperage du navigateur integre', () {
    test('Facebook (iOS, Android), Instagram : oui', () {
      expect(estNavigateurIntegre(_facebookIos), isTrue);
      expect(estNavigateurIntegre(_facebookAndroid), isTrue);
      expect(estNavigateurIntegre(_instagram), isTrue);
      expect(
        estNavigateurIntegre('Mozilla/5.0 [FBAN/MessengerForiOS;]'),
        isTrue,
      );
    });

    test('Chrome, Safari, rien : non', () {
      expect(estNavigateurIntegre(_chrome), isFalse);
      expect(estNavigateurIntegre(_safari), isFalse);
      expect(estNavigateurIntegre(null), isFalse);
      expect(estNavigateurIntegre(''), isFalse);
    });

    test('hors du web, jamais integre', () {
      final ProviderContainer c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(navigateurIntegreProvider), isFalse);
    });
  });

  group('acces du questionnaire dans Facebook ou Instagram', () {
    testWidgets('avant l envoi : « Restez sur cette page », pas de Google', (
      WidgetTester tester,
    ) async {
      await _monterAcces(tester, integre: true);
      expect(
        find.byKey(EcranAccesQuestionnaire.cleIntegreAvant),
        findsOneWidget,
      );
      expect(find.text(t.onboarding.integre.avantPhrase), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('questionnaire-acces-google')),
        findsNothing,
      );
      expect(find.text(t.onboarding.acces.indice), findsNothing);
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('apres l envoi : la regle, puis le code, avant tout le reste', (
      WidgetTester tester,
    ) async {
      await _monterAcces(tester, integre: true);
      await _envoyer(tester);
      expect(
        find.byKey(EcranAccesQuestionnaire.cleIntegreApres),
        findsOneWidget,
      );
      expect(find.byKey(SaisieCodeCourriel.cleChamp), findsOneWidget);
      // Le champ du code est au-dessus de « Nous avons ecrit a ... ».
      final double yCode = tester
          .getTopLeft(find.byKey(SaisieCodeCourriel.cleChamp))
          .dy;
      final double yEcrit = tester
          .getTopLeft(
            find.byKey(const ValueKey<String>('questionnaire-acces-envoye')),
          )
          .dy;
      expect(yCode, lessThan(yEcrit));
      expect(find.text(t.onboarding.envoye.ailleurs), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ailleurs : rien ne change, Google reste', (
      WidgetTester tester,
    ) async {
      await _monterAcces(tester, integre: false);
      expect(find.byKey(EcranAccesQuestionnaire.cleIntegreAvant), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('questionnaire-acces-google')),
        findsOneWidget,
      );
      expect(find.text(t.onboarding.acces.indice), findsOneWidget);
      await _envoyer(tester);
      expect(find.byKey(EcranAccesQuestionnaire.cleIntegreApres), findsNothing);
      expect(find.text(t.onboarding.envoye.ailleurs), findsOneWidget);
    });

    for (final Size taille in <Size>[
      const Size(320, 640),
      const Size(1280, 800),
      const Size(1440, 900),
    ]) {
      testWidgets('a ${taille.width.toInt()} : rien ne deborde', (
        WidgetTester tester,
      ) async {
        await _monterAcces(tester, integre: true, taille: taille);
        expect(tester.takeException(), isNull);
        await _envoyer(tester);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('« Que venez-vous faire ? » sans les reponses', () {
    testWidgets('le bandeau le dit, et ramene aux questions en une etape', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await _monterPortes(tester);
      expect(find.byKey(UsageEtape.cleReponsesAilleurs), findsOneWidget);
      expect(find.text(t.inscription.porte.ailleursPhrase), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      final ProviderContainer c = ProviderScope.containerOf(
        tester.element(find.byType(UsageEtape)),
      );
      final Finder lien = find.byKey(UsageEtape.cleReprendre);
      await tester.ensureVisible(lien);
      await tester.pumpAndSettle();
      await tester.tap(lien);
      await tester.pumpAndSettle();
      expect(routeur.state.uri.path, Routes.commencer);
      final QuestionnaireInscription q = c.read(
        questionnaireInscriptionProvider,
      );
      expect(q.commence, isTrue);
      expect(q.apprendre, isTrue);
      // L'accueil et la garde sont passes : la premiere question est « Qui
      // va suivre les cours ? ».
      expect(q.premiereManquante?.sorte, SorteEtape.pourQui);
    });

    for (final Size taille in <Size>[
      const Size(320, 640),
      const Size(1280, 800),
      const Size(1440, 900),
    ]) {
      testWidgets('a ${taille.width.toInt()} : rien ne deborde', (
        WidgetTester tester,
      ) async {
        await _monterPortes(tester, taille: taille);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('captures R3', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
    });
    for (final (String nom, Size taille) in <(String, Size)>[
      ('412', const Size(412, 915)),
      ('1280', const Size(1280, 800)),
      ('1440', const Size(1440, 900)),
    ]) {
      testWidgets('acces integre avant, $nom', (WidgetTester tester) async {
        masquerRubanDebug();
        await _monterAcces(tester, integre: true, taille: taille);
        await capturerVue(tester, '$nom-acces-facebook-avant');
      });
      testWidgets('acces integre apres, $nom', (WidgetTester tester) async {
        masquerRubanDebug();
        await _monterAcces(tester, integre: true, taille: taille);
        await _envoyer(tester);
        await capturerVue(tester, '$nom-acces-facebook-apres');
      });
      testWidgets('portes sans reponses, $nom', (WidgetTester tester) async {
        masquerRubanDebug();
        await _monterPortes(tester, taille: taille);
        await capturerVue(tester, '$nom-que-venez-vous-faire');
      });
    }
  });
}
