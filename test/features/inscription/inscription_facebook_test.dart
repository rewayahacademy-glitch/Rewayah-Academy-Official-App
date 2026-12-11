// INSCRIPTION-FACEBOOK (directeur, 04/12/2026 ; RETOURS-TERRAIN-INSCRIPTIONS
// R49 b) : les familles qui remplissent le questionnaire dans le navigateur
// integre de Facebook ou d'Instagram perdaient leurs reponses en touchant le
// lien du courriel (il s'ouvre dans un autre navigateur). Ici :
// - le reperage du navigateur integre par l'agent utilisateur ;
// - l'ecran d'acces qui dit de rester sur la page et met le code en premier ;
// - l'ecran qui suit « Apprendre » dit ou sont les reponses et ramene aux
//   questions en une etape ; jamais les deux portes (candidat, comptable) ;
// - l'envoi garde une heure sur l'appareil (onglet recharge) ;
// - /connexion dans le navigateur d'une application : ni Google ni « lien » ;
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
import 'package:rewayah_academy/core/recrutement/port_invitations_enseignant.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart'
    show demoAuthActiveProvider, sourceSessionProvider;
import 'package:rewayah_academy/features/connexion/connexion_page.dart';
import 'package:rewayah_academy/features/connexion/saisie_code_courriel.dart';
import 'package:rewayah_academy/features/inscription/brouillon_persistant.dart';
import 'package:rewayah_academy/features/inscription/etapes/usage_etape.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/acces_questionnaire.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/envoi_garde.dart';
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
  bool persistance = false,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  ecrireMemoireAppareil(clefQuestionnaire, _moiComplet.versTexte());
  addTearDown(() => effacerMemoireAppareil(clefQuestionnaire));
  addTearDown(oublierEnvoiQuestionnaire);
  late GoRouter routeur;
  await tester.pumpWidget(
    hoteRoutant(
      depart: '${Routes.commencer}?etape=$codeEtapeAcces',
      surcharges: <Override>[
        sourceSessionProvider.overrideWithValue(FausseSourceSession()),
        serviceAuthProvider.overrideWithValue(FauxServiceAuth()),
        navigateurIntegreProvider.overrideWithValue(integre),
        persistanceBrouillonProvider.overrideWithValue(persistance),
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
  String? codeInvitation,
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
        if (codeInvitation != null)
          codeInvitationRetenuProvider.overrideWith(
            () => _CodeRetenu(codeInvitation),
          ),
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

class _CodeRetenu extends CodeInvitationRetenu {
  _CodeRetenu(this.code);
  final String code;
  @override
  String? build() => code;
}

Future<void> _taper(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

/// « Apprendre », puis « Continuer » : l'ecran « pour moi / mon enfant ».
Future<void> _apprendre(WidgetTester tester) async {
  await _taper(tester, find.text(t.inscription.porte.apprendreTitre));
  await _taper(tester, find.text(t.commun.continuer));
}

Future<void> _envoyer(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('questionnaire-acces-courriel')),
    'famille@exemple.com',
  );
  await tester.pump();
  await _taper(
    tester,
    find.byKey(const ValueKey<String>('questionnaire-acces-envoyer')),
  );
}

Future<void> _monterConnexion(
  WidgetTester tester, {
  required bool integre,
  Size taille = const Size(412, 915),
  ModeConnexion mode = ModeConnexion.connexion,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      ConnexionPage(mode: mode),
      surcharges: <Override>[
        serviceAuthProvider.overrideWithValue(FauxServiceAuth()),
        demoAuthActiveProvider.overrideWithValue(false),
        environnementConnexionProvider.overrideWithValue('production'),
        navigateurIntegreProvider.overrideWithValue(integre),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _envoyerConnexion(WidgetTester tester, String libelle) async {
  await tester.enterText(
    find.byKey(const ValueKey<String>('connexion-courriel')),
    'famille@exemple.com',
  );
  await tester.pump();
  await _taper(tester, find.text(libelle));
}

const List<Size> _tailles = <Size>[
  Size(320, 640),
  Size(1280, 800),
  Size(1440, 900),
];

void main() {
  group('reperage du navigateur integre', () {
    test('Facebook (iOS, Android), Messenger, Instagram, Threads, TikTok : '
        'oui', () {
      expect(estNavigateurIntegre(_facebookIos), isTrue);
      expect(estNavigateurIntegre(_facebookAndroid), isTrue);
      expect(estNavigateurIntegre(_instagram), isTrue);
      expect(
        estNavigateurIntegre('Mozilla/5.0 [FBAN/MessengerForiOS;]'),
        isTrue,
      );
      expect(
        estNavigateurIntegre(
          'Mozilla/5.0 (iPhone) AppleWebKit Mobile/15E148 Barcelona 289.0',
        ),
        isTrue,
      );
      expect(
        estNavigateurIntegre(
          'Mozilla/5.0 (Linux; Android 14) Chrome/120 Mobile Safari/537.36 '
          'trill_350000 BytedanceWebview/d8a21c6',
        ),
        isTrue,
      );
      expect(
        estNavigateurIntegre('Mozilla/5.0 (iPhone) musical_ly_35.0.0'),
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

  group('acces du questionnaire dans le navigateur d une application', () {
    testWidgets('avant l envoi : « Restez sur cette page », tout parle du '
        'code, pas de Google', (WidgetTester tester) async {
      await _monterAcces(tester, integre: true);
      expect(
        find.byKey(EcranAccesQuestionnaire.cleIntegreAvant),
        findsOneWidget,
      );
      expect(find.text(t.connexion.integre.avantPhrase), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('questionnaire-acces-google')),
        findsNothing,
      );
      expect(find.text(t.onboarding.acces.indice), findsNothing);
      expect(find.text(t.connexion.integre.recevoirCode), findsOneWidget);
      expect(find.text(t.connexion.envoyerLien), findsNothing);
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('apres l envoi : la regle, puis le code, avant tout le '
        'reste ; aucun mot du lien', (WidgetTester tester) async {
      await _monterAcces(tester, integre: true);
      await _envoyer(tester);
      expect(
        find.byKey(EcranAccesQuestionnaire.cleIntegreApres),
        findsOneWidget,
      );
      expect(find.byKey(SaisieCodeCourriel.cleChamp), findsOneWidget);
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
      expect(find.text(t.connexion.code.titreSeul), findsOneWidget);
      expect(find.text(t.connexion.code.titre), findsNothing);
      expect(find.text(t.connexion.code.aide), findsNothing);
      expect(find.text(t.connexion.integre.renvoyerCode), findsOneWidget);
      expect(find.text(t.connexion.renvoyer), findsNothing);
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
      expect(find.text(t.connexion.envoyerLien), findsOneWidget);
      await _envoyer(tester);
      expect(find.byKey(EcranAccesQuestionnaire.cleIntegreApres), findsNothing);
      expect(find.text(t.onboarding.envoye.ailleurs), findsOneWidget);
      expect(find.text(t.connexion.code.titre), findsOneWidget);
      expect(find.text(t.connexion.renvoyer), findsOneWidget);
    });

    testWidgets('onglet recharge : l envoi garde rouvre le champ du code', (
      WidgetTester tester,
    ) async {
      await _monterAcces(tester, integre: true, persistance: true);
      await _envoyer(tester);
      expect(envoiQuestionnaireRetenu(), 'famille@exemple.com');
      // L'onglet est ferme puis rouvert : un nouvel arbre, un nouveau
      // conteneur, seule la memoire de l'appareil reste.
      await tester.pumpWidget(const SizedBox.shrink());
      await _monterAcces(tester, integre: true, persistance: true);
      expect(find.byKey(SaisieCodeCourriel.cleChamp), findsOneWidget);
      expect(
        find.text(t.onboarding.envoye.ecrit(courriel: 'famille@exemple.com')),
        findsOneWidget,
      );
    });

    test('l envoi garde s oublie apres une heure', () {
      final DateTime t0 = DateTime.utc(2026, 12, 4, 20);
      retenirEnvoiQuestionnaire('a@b.co', maintenant: t0);
      expect(
        envoiQuestionnaireRetenu(
          maintenant: t0.add(const Duration(minutes: 59)),
        ),
        'a@b.co',
      );
      expect(
        envoiQuestionnaireRetenu(
          maintenant: t0.add(const Duration(minutes: 61)),
        ),
        isNull,
      );
      expect(envoiQuestionnaireRetenu(maintenant: t0), isNull);
    });

    for (final Size taille in _tailles) {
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

  group('/connexion dans le navigateur d une application', () {
    testWidgets('ni Google ni lien ; « Restez sur cette page »', (
      WidgetTester tester,
    ) async {
      await _monterConnexion(tester, integre: true);
      expect(find.byKey(ConnexionPage.cleIntegreAvant), findsOneWidget);
      expect(find.text(t.connexion.avecGoogle), findsNothing);
      expect(find.text(t.connexion.integre.recevoirCode), findsOneWidget);
      // L'entree de l'eleve reste, a la place de Google.
      expect(
        find.byKey(const ValueKey<String>('connexion-appareil-eleve')),
        findsOneWidget,
      );
      await _envoyerConnexion(tester, t.connexion.integre.recevoirCode);
      expect(find.byKey(ConnexionPage.cleIntegreApres), findsOneWidget);
      expect(find.text(t.connexion.integre.codeEnvoye), findsOneWidget);
      expect(find.text(t.connexion.code.titreSeul), findsOneWidget);
      expect(find.text(t.connexion.integre.renvoyerCode), findsOneWidget);
      expect(find.text(t.connexion.lienEnvoye), findsNothing);
      // La regle, puis le code, avant « Renvoyer le code ».
      final double yCode = tester
          .getTopLeft(find.byKey(SaisieCodeCourriel.cleChamp))
          .dy;
      final double yRenvoyer = tester
          .getTopLeft(find.byKey(const ValueKey<String>('connexion-renvoyer')))
          .dy;
      expect(yCode, lessThan(yRenvoyer));
    });

    testWidgets('ailleurs : Google et le lien restent', (
      WidgetTester tester,
    ) async {
      await _monterConnexion(tester, integre: false);
      expect(find.byKey(ConnexionPage.cleIntegreAvant), findsNothing);
      expect(find.text(t.connexion.avecGoogle), findsOneWidget);
      await _envoyerConnexion(tester, t.connexion.envoyerLien);
      expect(find.byKey(ConnexionPage.cleIntegreApres), findsNothing);
      expect(find.text(t.connexion.code.titre), findsOneWidget);
    });

    for (final Size taille in _tailles) {
      testWidgets('a ${taille.width.toInt()} : rien ne deborde', (
        WidgetTester tester,
      ) async {
        await _monterConnexion(tester, integre: true, taille: taille);
        expect(tester.takeException(), isNull);
        await _envoyerConnexion(tester, t.connexion.integre.recevoirCode);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('reponses restees dans un autre navigateur', () {
    testWidgets('les deux portes ne montrent jamais le bandeau (candidat, '
        'comptable, associe y passent)', (WidgetTester tester) async {
      await _monterPortes(tester);
      expect(find.byKey(UsageEtape.portesKey), findsOneWidget);
      expect(find.byKey(UsageEtape.cleReponsesAilleurs), findsNothing);
    });

    testWidgets('le candidat qui choisit Enseigner ne le voit pas', (
      WidgetTester tester,
    ) async {
      await _monterPortes(tester);
      await _taper(tester, find.text(t.inscription.porte.enseignerTitre));
      await _taper(tester, find.text(t.commun.continuer));
      expect(find.byKey(UsageEtape.cleReponsesAilleurs), findsNothing);
    });

    testWidgets('avec un code d invitation retenu, jamais', (
      WidgetTester tester,
    ) async {
      await _monterPortes(tester, codeInvitation: 'ABC123');
      await _apprendre(tester);
      expect(find.byKey(UsageEtape.cleReponsesAilleurs), findsNothing);
    });

    testWidgets('apres « Apprendre », le bandeau le dit et ramene aux '
        'questions en une etape', (WidgetTester tester) async {
      final GoRouter routeur = await _monterPortes(tester);
      await _apprendre(tester);
      expect(find.byKey(UsageEtape.cleReponsesAilleurs), findsOneWidget);
      expect(find.text(t.inscription.porte.ailleursPhrase), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      final ProviderContainer c = ProviderScope.containerOf(
        tester.element(find.byType(UsageEtape)),
      );
      await _taper(tester, find.byKey(UsageEtape.cleReprendre));
      expect(routeur.state.uri.path, Routes.commencer);
      final QuestionnaireInscription q = c.read(
        questionnaireInscriptionProvider,
      );
      expect(q.commence, isTrue);
      expect(q.apprendre, isTrue);
      expect(q.premiereManquante?.sorte, SorteEtape.pourQui);
    });

    for (final Size taille in _tailles) {
      testWidgets('a ${taille.width.toInt()} : rien ne deborde', (
        WidgetTester tester,
      ) async {
        await _monterPortes(tester, taille: taille);
        await _apprendre(tester);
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
      testWidgets('connexion integre avant, $nom', (WidgetTester tester) async {
        masquerRubanDebug();
        await _monterConnexion(tester, integre: true, taille: taille);
        await capturerVue(tester, '$nom-connexion-facebook-avant');
      });
      testWidgets('connexion integre apres, $nom', (WidgetTester tester) async {
        masquerRubanDebug();
        await _monterConnexion(tester, integre: true, taille: taille);
        await _envoyerConnexion(tester, t.connexion.integre.recevoirCode);
        await capturerVue(tester, '$nom-connexion-facebook-apres');
      });
      testWidgets('apprendre sans reponses, $nom', (WidgetTester tester) async {
        masquerRubanDebug();
        await _monterPortes(tester, taille: taille);
        await _apprendre(tester);
        await capturerVue(tester, '$nom-apprendre-sans-reponses');
      });
    }
  });
}
