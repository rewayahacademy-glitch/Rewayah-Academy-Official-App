// H14 (18/12/2026, pilote : « redemander au bon moment, avec la phrase qui
// dit pourquoi » ; « une ligne du Compte, Notifications sur ce telephone,
// avec Activer qui montre son attente »).
//
// Ce que le test prouve :
//   - chaque moment (equipe, premiere classe, classe d'un enfant, classe de
//     l'eleve adulte, candidature) pose sa question une fois par appareil,
//     jamais en boucle ; le plus concret donne la phrase ; une seule reponse
//     vaut pour tous les moments en attente ;
//   - iPhone hors de l'ecran d'accueil : « Installer l'application » mene a
//     /installer, sans lire la cle ; un navigateur qui bloque : comment rouvrir
//     (Reglages du systeme sur iPhone), « Compris » seul ;
//   - un navigateur sans push ne coute aucune lecture du serveur ; un serveur
//     d'avant H14 (sans `moments`) ne pose que la premiere connexion ;
//   - la deconnexion d'un appareil abonne efface les reponses : la personne
//     suivante est invitee ;
//   - la fenetre se tait sur la salle et sur /installer ;
//   - la ligne du Compte : « Activer » (l'anneau d'attente, puis l'avis en haut
//     et « Activees »), « Installer », « Les rouvrir », rien pour un compte ou
//     un navigateur sans push.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/push/bandeau_invitation_push.dart';
import 'package:rewayah_academy/core/push/invitation_push.dart';
import 'package:rewayah_academy/core/push/port_push.dart';
import 'package:rewayah_academy/core/push/push_supabase.dart';
import 'package:rewayah_academy/core/push/reglages_push.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/version/ligne_version.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart'
    show AttenteVivante;
import 'package:rewayah_academy/features/compte/compte_page.dart';
import 'package:rewayah_academy/features/compte/lignes_compte.dart';
import 'package:rewayah_academy/features/inscription/questionnaire/memoire_appareil.dart';

import '../../capture/outil_capture.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';

class FauxNavigateur implements NavigateurPush {
  FauxNavigateur(this.etatActuel, {this.refus, this.nom = 'Android'});

  EtatAppareilPush etatActuel;
  RefusActivation? refus;
  String nom;
  final List<String> journal = <String>[];

  @override
  Future<EtatAppareilPush> etat() async => etatActuel;

  @override
  Future<String?> adresse() async =>
      etatActuel == EtatAppareilPush.actif ? 'https://push.test/moi' : null;

  @override
  Future<AbonnementNavigateur> activer(
    String clePublique, {
    bool renouveler = false,
  }) async {
    journal.add(renouveler ? 'renouveler' : 'activer');
    final RefusActivation? r = refus;
    if (r != null) throw ActivationRefusee(r);
    etatActuel = EtatAppareilPush.actif;
    return const AbonnementNavigateur(
      endpoint: 'https://push.test/moi',
      p256dh: 'cle',
      auth: 'secret',
    );
  }

  @override
  Future<String?> desactiver() async {
    journal.add('desactiver');
    final bool avait = etatActuel == EtatAppareilPush.actif;
    etatActuel = EtatAppareilPush.inactif;
    return avait ? 'https://push.test/moi' : null;
  }

  @override
  String get appareil => nom;
}

class FauxServeur implements PortPush {
  FauxServeur({
    this.autorise = true,
    this.moments = const <MomentPush>{},
    this.echec = false,
  });

  bool autorise;
  Set<MomentPush> moments;
  bool echec;
  bool inscrit = false;
  String? perduLe;
  int lectures = 0;
  int clesLues = 0;
  Completer<void>? attenteInscription;

  @override
  Future<ReglagesPushServeur> reglages({String? adresse}) async {
    lectures++;
    if (echec) throw StateError('lecture');
    return ReglagesPushServeur(
      autorise: autorise,
      cetAppareil: inscrit && adresse != null,
      appareils: inscrit ? 1 : 0,
      categories: <CategoriePush, bool>{
        for (final CategoriePush c in CategoriePush.values) c: true,
      },
      moments: moments,
      perduLe: inscrit ? null : perduLe,
    );
  }

  @override
  Future<String> clePublique() async {
    clesLues++;
    return 'CLE';
  }

  @override
  Future<void> inscrire(
    AbonnementNavigateur abonnement, {
    String? appareil,
  }) async {
    await attenteInscription?.future;
    inscrit = true;
  }

  @override
  Future<void> desinscrire(String adresse) async => inscrit = false;

  @override
  Future<void> reglerCategorie(
    CategoriePush categorie, {
    required bool actif,
  }) async {}

  @override
  Future<bool> essai() async => inscrit;
}

class FausseInstallation implements InstallationApplication {
  const FausseInstallation({this.mobile = true});

  @override
  final bool mobile;

  @override
  Future<EtatInstallation> etat() async => EtatInstallation.iosSafari;

  @override
  Future<bool> installer() async => false;
}

ProviderContainer _conteneur(FauxNavigateur nav, FauxServeur serveur) {
  final ProviderContainer c = ProviderContainer(
    overrides: <Override>[
      navigateurPushProvider.overrideWithValue(nav),
      portPushProvider.overrideWithValue(serveur),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

Future<EtatInvitationPush> _verifier(
  FauxNavigateur nav,
  FauxServeur serveur,
) async {
  final ProviderContainer c = _conteneur(nav, serveur);
  await c.read(invitationPushProvider.notifier).verifier();
  return c.read(invitationPushProvider);
}

/// La fenetre telle que `app.dart` la pose : dans la couche des avis, au
/// dessus du routeur.
Widget _application(
  GoRouter routeur,
  List<Override> surcharges, {
  bool capture = false,
}) => ProviderScope(
  overrides: surcharges,
  child: TranslationProvider(
    child: RepaintBoundary(
      key: capture ? cadreCapture : null,
      child: Builder(
        builder: (BuildContext contexte) => MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          locale: TranslationProvider.of(contexte).flutterLocale,
          supportedLocales: AppLocaleUtils.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: routeur,
          builder: (BuildContext _, Widget? enfant) => Overlay.wrap(
            child: CoucheAvis(
              avis: <Widget>[
                const BandeauAvisEphemere(),
                BandeauInvitationPush(routeur: routeur),
              ],
              child: enfant ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    ),
  ),
);

GoRouter _routeur({String depart = '/'}) => GoRouter(
  initialLocation: depart,
  routes: <RouteBase>[
    GoRoute(
      path: '/',
      builder: (BuildContext _, GoRouterState _) =>
          const Scaffold(body: Center(child: Text('accueil'))),
    ),
    GoRoute(
      path: Routes.installer,
      builder: (BuildContext _, GoRouterState _) =>
          const Scaffold(body: Center(child: Text('page installer'))),
    ),
    GoRoute(
      path: Routes.salle,
      builder: (BuildContext _, GoRouterState _) =>
          const Scaffold(body: Center(child: Text('salle'))),
    ),
  ],
);

Future<ProviderContainer> _monterFenetre(
  WidgetTester tester,
  GoRouter routeur,
  FauxNavigateur nav,
  FauxServeur serveur, {
  Size taille = const Size(390, 844),
  bool capture = false,
  double? densite,
}) async {
  // La taille est logique : a la densite 2 d'une capture, l'image a deux
  // fois plus de pixels, la mise en page reste celle de [taille].
  final double d = densite ?? (capture ? 2 : 1);
  tester.view
    ..physicalSize = taille * d
    ..devicePixelRatio = d;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _application(routeur, <Override>[
      navigateurPushProvider.overrideWithValue(nav),
      portPushProvider.overrideWithValue(serveur),
    ], capture: capture),
  );
  final ProviderContainer c = ProviderScope.containerOf(
    tester.element(find.byType(BandeauInvitationPush)),
  );
  await tester.runAsync(c.read(invitationPushProvider.notifier).verifier);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  return c;
}

void main() {
  setUp(oublierInvitationsPush);
  setUp(() => effacerMemoireAppareil(cleMemoirePerte));

  group('PUSH-PERDU : un appareil retire par le service de push', () {
    setUp(() => ecrireMemoireAppareil(cleMemoireInvitationPush, 'activer'));

    test('autorisation toujours donnee : il se reabonne seul, sans rien '
        'demander', () async {
      final FauxNavigateur nav = FauxNavigateur(EtatAppareilPush.inactif);
      final FauxServeur serveur = FauxServeur()..perduLe = '2027-01-01';
      final EtatInvitationPush e = await _verifier(nav, serveur);
      expect(nav.journal, <String>['renouveler']);
      expect(serveur.inscrit, isTrue);
      expect(e.visible, isFalse);
    });

    test('autorisation perdue : la question se repose, une fois par '
        'perte', () async {
      final FauxNavigateur nav = FauxNavigateur(
        EtatAppareilPush.inactif,
        refus: RefusActivation.ignore,
      );
      final FauxServeur serveur = FauxServeur()..perduLe = '2027-01-01';
      final ProviderContainer c = _conteneur(nav, serveur);
      final InvitationPush i = c.read(invitationPushProvider.notifier);
      await i.verifier();
      expect(c.read(invitationPushProvider).visible, isTrue);
      i.plusTard();
      expect((await _verifier(nav, serveur)).visible, isFalse);
      serveur.perduLe = '2027-02-01';
      expect((await _verifier(nav, serveur)).visible, isTrue);
    });

    test('coupe par la personne sur cet appareil : jamais reabonne '
        'seul', () async {
      final FauxNavigateur nav = FauxNavigateur(EtatAppareilPush.actif);
      final FauxServeur serveur = FauxServeur();
      await desactiverPush(nav, serveur);
      serveur.perduLe = '2027-01-01';
      nav.journal.clear();
      expect((await _verifier(nav, serveur)).visible, isFalse);
      expect(nav.journal, isEmpty);
    });
  });

  tearDown(() async => LocaleSettings.setLocale(AppLocale.fr));

  group('H14 : les moments de la demande', () {
    test('un serveur d\'avant H14 (sans moments) ne pose que la premiere '
        'connexion', () async {
      final EtatInvitationPush e = await _verifier(
        FauxNavigateur(EtatAppareilPush.inactif),
        FauxServeur(),
      );
      expect(e.visible, isTrue);
      expect(e.moment, MomentPush.premiereConnexion);
      expect(e.forme, FormeInvitationPush.activer);
      expect(e.cle, 'CLE');
    });

    test('la demande d\'avant H14 deja faite (« faite ») : la classe d\'un '
        'enfant pose sa question, une fois', () async {
      ecrireMemoireAppareil(cleMemoireInvitationPush, 'faite');
      final FauxServeur serveur = FauxServeur(
        moments: <MomentPush>{MomentPush.classeEnfant},
      );
      final ProviderContainer c = _conteneur(
        FauxNavigateur(EtatAppareilPush.inactif),
        serveur,
      );
      final InvitationPush i = c.read(invitationPushProvider.notifier);
      await i.verifier();
      expect(c.read(invitationPushProvider).visible, isTrue);
      expect(c.read(invitationPushProvider).moment, MomentPush.classeEnfant);
      i.plusTard();
      expect(
        lireMemoireAppareil(cleMemoireMoment(MomentPush.classeEnfant)),
        'activer',
      );
      // Jamais en boucle : la meme situation ne redemande plus.
      final EtatInvitationPush apres = await _verifier(
        FauxNavigateur(EtatAppareilPush.inactif),
        serveur,
      );
      expect(apres.visible, isFalse);
    });

    test('le plus concret donne la phrase, une reponse vaut pour tous ; un '
        'moment nouveau, plus tard, pose la sienne', () async {
      final FauxServeur serveur = FauxServeur(
        moments: <MomentPush>{MomentPush.equipe},
      );
      final ProviderContainer c = _conteneur(
        FauxNavigateur(EtatAppareilPush.inactif),
        serveur,
      );
      final InvitationPush i = c.read(invitationPushProvider.notifier);
      await i.verifier();
      expect(c.read(invitationPushProvider).moment, MomentPush.equipe);
      i.plusTard();
      for (final MomentPush m in <MomentPush>[
        MomentPush.premiereConnexion,
        MomentPush.equipe,
      ]) {
        expect(lireMemoireAppareil(cleMemoireMoment(m)), 'activer');
      }
      // La premiere classe arrive : une question, la sienne.
      serveur.moments = <MomentPush>{
        MomentPush.equipe,
        MomentPush.premiereClasse,
      };
      final EtatInvitationPush e = await _verifier(
        FauxNavigateur(EtatAppareilPush.inactif),
        serveur,
      );
      expect(e.visible, isTrue);
      expect(e.moment, MomentPush.premiereClasse);
    });

    test('le candidat : la phrase de sa candidature', () async {
      final EtatInvitationPush e = await _verifier(
        FauxNavigateur(EtatAppareilPush.inactif),
        FauxServeur(moments: <MomentPush>{MomentPush.candidature}),
      );
      expect(e.moment, MomentPush.candidature);
    });

    test('iPhone hors de l\'ecran d\'accueil : installer d\'abord, sans lire '
        'la cle ; une fois installee, la demande vient', () async {
      final FauxServeur serveur = FauxServeur(
        moments: <MomentPush>{MomentPush.classe},
      );
      final ProviderContainer c = _conteneur(
        FauxNavigateur(EtatAppareilPush.iosEcranAccueil, nom: 'iPhone'),
        serveur,
      );
      final InvitationPush i = c.read(invitationPushProvider.notifier);
      await i.verifier();
      final EtatInvitationPush e = c.read(invitationPushProvider);
      expect(e.forme, FormeInvitationPush.installer);
      expect(e.cle, isNull);
      expect(serveur.clesLues, 0);
      i.plusTard();
      expect(
        (await _verifier(
          FauxNavigateur(EtatAppareilPush.iosEcranAccueil, nom: 'iPhone'),
          serveur,
        )).visible,
        isFalse,
      );
      // L'application ajoutee a l'ecran d'accueil : « Activer » vient.
      final EtatInvitationPush installee = await _verifier(
        FauxNavigateur(EtatAppareilPush.inactif, nom: 'iPhone'),
        serveur,
      );
      expect(installee.visible, isTrue);
      expect(installee.forme, FormeInvitationPush.activer);
    });

    test('un navigateur qui bloque : comment rouvrir, par les Reglages du '
        'systeme sur iPhone ; « Compris » est retenu', () async {
      final EtatInvitationPush android = await _verifier(
        FauxNavigateur(EtatAppareilPush.refuse),
        FauxServeur(),
      );
      expect(android.forme, FormeInvitationPush.bloquee);
      expect(android.ios, isFalse);
      oublierInvitationsPush();
      final FauxServeur serveur = FauxServeur();
      final ProviderContainer c = _conteneur(
        FauxNavigateur(EtatAppareilPush.refuse, nom: 'iPhone'),
        serveur,
      );
      final InvitationPush i = c.read(invitationPushProvider.notifier);
      await i.verifier();
      expect(c.read(invitationPushProvider).ios, isTrue);
      expect(serveur.clesLues, 0);
      i.plusTard();
      expect(
        (await _verifier(
          FauxNavigateur(EtatAppareilPush.refuse, nom: 'iPhone'),
          serveur,
        )).visible,
        isFalse,
      );
    });

    test('un navigateur sans push ne lit rien sur le serveur', () async {
      final FauxServeur serveur = FauxServeur(
        moments: <MomentPush>{MomentPush.classe},
      );
      final EtatInvitationPush e = await _verifier(
        FauxNavigateur(EtatAppareilPush.nonPrisEnCharge),
        serveur,
      );
      expect(e.visible, isFalse);
      expect(serveur.lectures, 0);
    });

    test('au retour dans l\'application, pas de relecture avant dix '
        'minutes', () async {
      final FauxServeur serveur = FauxServeur();
      final ProviderContainer c = _conteneur(
        FauxNavigateur(EtatAppareilPush.inactif),
        serveur,
      );
      final InvitationPush i = c.read(invitationPushProvider.notifier);
      await i.verifier();
      i.plusTard();
      expect(serveur.lectures, 1);
      await i.reverifier();
      expect(serveur.lectures, 1);
    });

    test('la deconnexion d\'un appareil abonne efface les reponses : la '
        'personne suivante est invitee', () async {
      ecrireMemoireAppareil(cleMemoireInvitationPush, 'activer');
      ecrireMemoireAppareil(cleMemoireMoment(MomentPush.equipe), 'activer');
      // Sans abonnement : rien n'est efface.
      await desactiverPushSiPossible(
        FauxNavigateur(EtatAppareilPush.inactif),
        FauxServeur(),
      );
      expect(lireMemoireAppareil(cleMemoireInvitationPush), 'activer');
      await desactiverPushSiPossible(
        FauxNavigateur(EtatAppareilPush.actif),
        FauxServeur()..inscrit = true,
      );
      expect(lireMemoireAppareil(cleMemoireInvitationPush), isNull);
      expect(lireMemoireAppareil(cleMemoireMoment(MomentPush.equipe)), isNull);
    });

    test('la reponse du serveur : moments et candidat ; un code inconnu est '
        'ignore', () {
      final ReglagesPushServeur r = reglagesPushJson(<String, Object?>{
        'autorise': true,
        'candidat': true,
        'cetAppareil': false,
        'appareils': 0,
        'categories': <Object?>[
          <String, Object?>{'code': 'admissions', 'actif': true},
        ],
        'moments': <Object?>['candidature', 'demain', 3],
      });
      expect(r.candidat, isTrue);
      expect(r.moments, <MomentPush>{MomentPush.candidature});
      expect(r.categories.keys, <CategoriePush>[CategoriePush.admissions]);
      final ReglagesPushServeur ancien = reglagesPushJson(<String, Object?>{
        'autorise': true,
      });
      expect(ancien.moments, isEmpty);
      expect(ancien.candidat, isFalse);
    });
  });

  group('H14 : la fenetre', () {
    testWidgets('la classe d\'un enfant : sa phrase, un seul bouton plein ; '
        '« Activer » demande au systeme', (WidgetTester tester) async {
      ecrireMemoireAppareil(cleMemoireInvitationPush, 'faite');
      final FauxNavigateur nav = FauxNavigateur(EtatAppareilPush.inactif);
      final FauxServeur serveur = FauxServeur(
        moments: <MomentPush>{MomentPush.classeEnfant},
      );
      await _monterFenetre(tester, _routeur(), nav, serveur);
      expect(find.text(t.push1.invitation.moments.classeEnfant), findsOne);
      verifierUnSeulBoutonPlein(tester);
      await tester.tap(find.byKey(BandeauInvitationPush.cleActiver));
      await tester.runAsync(() async {});
      await tester.pump();
      expect(nav.journal, <String>['activer']);
      expect(serveur.inscrit, isTrue);
      expect(find.text(t.push1.invitation.moments.classeEnfant), findsNothing);
    });

    testWidgets('iPhone hors de l\'ecran d\'accueil : « Installer '
        'l\'application » mene a /installer', (WidgetTester tester) async {
      final GoRouter routeur = _routeur();
      await _monterFenetre(
        tester,
        routeur,
        FauxNavigateur(EtatAppareilPush.iosEcranAccueil, nom: 'iPhone'),
        FauxServeur(),
      );
      expect(find.text(t.push1.invitation.installer.phrase), findsOne);
      expect(find.text(t.push1.invitation.installer.bouton), findsOne);
      await tester.tap(find.byKey(BandeauInvitationPush.cleActiver));
      await tester.pumpAndSettle();
      expect(find.text('page installer'), findsOne);
      expect(find.text(t.push1.invitation.installer.phrase), findsNothing);
    });

    testWidgets('bloquee : comment rouvrir, « Compris » seul', (
      WidgetTester tester,
    ) async {
      await _monterFenetre(
        tester,
        _routeur(),
        FauxNavigateur(EtatAppareilPush.refuse, nom: 'iPhone'),
        FauxServeur(),
      );
      expect(find.text(t.push1.invitation.bloquee.phraseIos), findsOne);
      expect(find.byKey(BandeauInvitationPush.clePlusTard), findsNothing);
      await tester.tap(find.text(t.push1.invitation.bloquee.compris));
      await tester.pump();
      expect(find.text(t.push1.invitation.bloquee.phraseIos), findsNothing);
    });

    testWidgets('muette sur la salle et sur /installer', (
      WidgetTester tester,
    ) async {
      for (final String depart in <String>[Routes.salle, Routes.installer]) {
        oublierInvitationsPush();
        await _monterFenetre(
          tester,
          _routeur(depart: depart),
          FauxNavigateur(EtatAppareilPush.inactif),
          FauxServeur(),
        );
        expect(find.byKey(BandeauInvitationPush.cleActiver), findsNothing);
      }
    });
  });

  group('H14 : la ligne du Compte', () {
    List<Override> surcharges(
      FauxNavigateur nav,
      FauxServeur serveur, {
      bool mobile = true,
    }) => <Override>[
      sourceSessionProvider.overrideWithValue(
        FausseSourceSession(
          const SessionState(
            resolue: true,
            role: AppRole.student,
            profileId: 'p1',
            accountStatus: AccountStatus.active,
          ),
        ),
      ),
      versionAppliProvider.overrideWith(
        (Ref _) async => (version: '0.2.0', build: '423'),
      ),
      navigateurPushProvider.overrideWithValue(nav),
      portPushProvider.overrideWithValue(serveur),
      installationProvider.overrideWithValue(
        FausseInstallation(mobile: mobile),
      ),
      horsLigneProvider.overrideWith((Ref ref) => Stream<bool>.value(false)),
    ];

    Future<void> monter(
      WidgetTester tester,
      FauxNavigateur nav,
      FauxServeur serveur, {
      Size taille = const Size(390, 2400),
      bool mobile = true,
      TextDirection? direction,
    }) async {
      tester.view
        ..physicalSize = taille
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        hoteRoutant(
          depart: '/',
          avis: true,
          direction: direction,
          surcharges: surcharges(nav, serveur, mobile: mobile),
          routes: <RouteBase>[
            GoRoute(
              path: '/',
              builder: (BuildContext _, GoRouterState _) => const ComptePage(),
            ),
            GoRoute(
              path: Routes.installer,
              builder: (BuildContext _, GoRouterState _) =>
                  const Scaffold(body: Text('page installer')),
            ),
          ],
        ),
      );
      await tester.runAsync(() async {});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Finder valeur(String v) => find.descendant(
      of: find.byKey(cleLigneAppareilPush),
      matching: find.text(v),
    );

    testWidgets('« Activer » : l\'anneau d\'attente, puis l\'avis en haut et '
        '« Activees »', (WidgetTester tester) async {
      final FauxNavigateur nav = FauxNavigateur(EtatAppareilPush.inactif);
      final FauxServeur serveur = FauxServeur()
        ..attenteInscription = Completer<void>();
      await monter(tester, nav, serveur);
      expect(find.text(t.push1.ligne.telephone), findsOne);
      expect(valeur(t.push1.ligne.activer), findsOne);
      await tester.tap(find.byKey(cleLigneAppareilPush));
      await tester.pump();
      expect(nav.journal, <String>['activer']);
      expect(
        find.descendant(
          of: find.byKey(cleLigneAppareilPush),
          matching: find.byType(AttenteVivante),
        ),
        findsOne,
      );
      serveur.attenteInscription!.complete();
      await tester.runAsync(() async {});
      await tester.pump();
      await tester.runAsync(() async {});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.descendant(
          of: find.byType(AvisFlottant),
          matching: find.text(t.push1.reglages.active),
        ),
        findsOne,
      );
      expect(valeur(t.push1.ligne.activees), findsOne);
    });

    testWidgets('sans doublon : seule la ligne de l appareil parle de '
        'l appareil', (WidgetTester tester) async {
      for (final AppLocale langue in AppLocale.values) {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        final String detail =
            t.compte.tuteur.pagePreferences.notificationsDetail;
        expect(
          detail.toLowerCase(),
          isNot(
            anyOf(contains('appareil'), contains('device'), contains('الجهاز')),
          ),
          reason: langue.languageCode,
        );
      }
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr));
      await monter(
        tester,
        FauxNavigateur(EtatAppareilPush.inactif),
        FauxServeur(),
      );
      expect(
        find.text(t.compte.tuteur.pagePreferences.notificationsDetail),
        findsOne,
      );
      expect(find.text(t.push1.ligne.telephone), findsOne);
    });

    testWidgets('iPhone hors de l\'ecran d\'accueil : « Installer » mene a '
        '/installer', (WidgetTester tester) async {
      await monter(
        tester,
        FauxNavigateur(EtatAppareilPush.iosEcranAccueil, nom: 'iPhone'),
        FauxServeur(),
      );
      expect(valeur(t.push1.ligne.installer), findsOne);
      await tester.tap(find.byKey(cleLigneAppareilPush));
      await tester.pumpAndSettle();
      expect(find.text('page installer'), findsOne);
    });

    testWidgets('bloquee : « Les rouvrir » ouvre la feuille qui dit '
        'comment', (WidgetTester tester) async {
      await monter(
        tester,
        FauxNavigateur(EtatAppareilPush.refuse),
        FauxServeur(),
      );
      expect(valeur(t.push1.ligne.rouvrir), findsOne);
      await tester.tap(find.byKey(cleLigneAppareilPush));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(t.push1.reglages.refuse), findsOne);
    });

    testWidgets('sur ordinateur : « Notifications sur cet ordinateur »', (
      WidgetTester tester,
    ) async {
      await monter(
        tester,
        FauxNavigateur(EtatAppareilPush.inactif),
        FauxServeur(),
        taille: const Size(1440, 1600),
        mobile: false,
      );
      expect(find.text(t.push1.ligne.ordinateur), findsOne);
    });

    testWidgets('rien pour un compte sans push ni un navigateur sans push', (
      WidgetTester tester,
    ) async {
      for (final (FauxNavigateur nav, FauxServeur serveur)
          in <(FauxNavigateur, FauxServeur)>[
            (
              FauxNavigateur(EtatAppareilPush.inactif),
              FauxServeur(autorise: false),
            ),
            (FauxNavigateur(EtatAppareilPush.nonPrisEnCharge), FauxServeur()),
          ]) {
        await monter(tester, nav, serveur);
        expect(find.byKey(cleLigneAppareilPush), findsNothing);
      }
    });

    group('captures R3', skip: sautSansCapture, () {
      setUpAll(chargerPolicesDuDepot);
      setUp(masquerRubanDebug);
      for (final (String nom, Size taille, bool mobile, AppLocale langue)
          in <(String, Size, bool, AppLocale)>[
            (
              '10-compte-390-telephone',
              const Size(390, 1400),
              true,
              AppLocale.fr,
            ),
            (
              '11-compte-1280-ordinateur',
              const Size(1280, 1100),
              false,
              AppLocale.fr,
            ),
            (
              '12-compte-1440-ordinateur',
              const Size(1440, 1100),
              false,
              AppLocale.fr,
            ),
            (
              '13-compte-390-telephone-ar',
              const Size(390, 1400),
              true,
              AppLocale.ar,
            ),
            (
              '14-compte-1440-ordinateur-ar',
              const Size(1440, 1100),
              false,
              AppLocale.ar,
            ),
          ]) {
        testWidgets(nom, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await monter(
            tester,
            FauxNavigateur(EtatAppareilPush.inactif),
            FauxServeur(),
            taille: taille,
            mobile: mobile,
            direction: langue == AppLocale.ar ? TextDirection.rtl : null,
          );
          await tester.ensureVisible(find.byKey(cleLigneAppareilPush));
          await stabiliser(tester);
          debugPrint('PNG ${await capturerVue(tester, nom)}');
        });
      }
    });
  });

  group('captures R3 de la fenetre', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    const Size telephone = Size(390, 844);
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      final String code = langue.languageCode;
      for (final (
            String nom,
            FauxNavigateur Function() nav,
            Set<MomentPush> m,
            Size taille,
          )
          in <(String, FauxNavigateur Function(), Set<MomentPush>, Size)>[
            (
              '01-$code-390-classe-enfant',
              () => FauxNavigateur(EtatAppareilPush.inactif),
              <MomentPush>{MomentPush.classeEnfant},
              telephone,
            ),
            (
              '02-$code-390-equipe',
              () => FauxNavigateur(EtatAppareilPush.inactif),
              <MomentPush>{MomentPush.equipe},
              telephone,
            ),
            (
              '03-$code-390-candidature',
              () => FauxNavigateur(EtatAppareilPush.inactif),
              <MomentPush>{MomentPush.candidature},
              telephone,
            ),
            (
              '04-$code-390-iphone-installer',
              () => FauxNavigateur(
                EtatAppareilPush.iosEcranAccueil,
                nom: 'iPhone',
              ),
              <MomentPush>{MomentPush.classe},
              telephone,
            ),
            (
              '05-$code-390-bloquee-iphone',
              () => FauxNavigateur(EtatAppareilPush.refuse, nom: 'iPhone'),
              <MomentPush>{},
              telephone,
            ),
            (
              '06-$code-390-bloquee-navigateur',
              () => FauxNavigateur(EtatAppareilPush.refuse),
              <MomentPush>{},
              telephone,
            ),
            // Sur ordinateur, la meme fenetre.
            (
              '07-$code-1280-classe-enfant',
              () => FauxNavigateur(EtatAppareilPush.inactif),
              <MomentPush>{MomentPush.classeEnfant},
              const Size(1280, 800),
            ),
            (
              '08-$code-1440-equipe',
              () => FauxNavigateur(EtatAppareilPush.inactif),
              <MomentPush>{MomentPush.equipe},
              const Size(1440, 900),
            ),
          ]) {
        testWidgets(nom, (WidgetTester tester) async {
          oublierInvitationsPush();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await _monterFenetre(
            tester,
            _routeur(),
            nav(),
            FauxServeur(moments: m),
            taille: taille,
            capture: true,
            densite: taille.width > telephone.width ? 1 : 2,
          );
          await stabiliser(tester);
          debugPrint('PNG ${await capturer(tester, nom)}');
        });
      }
    }
  });
}
