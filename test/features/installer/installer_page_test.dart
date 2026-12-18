// H14-B (directeur, 18/12/2026 : « ajouter un lien de téléchargement de l'app
// là où c'est visible ») : la page `/installer`. Elle s'adapte a l'appareil,
// s'ouvre sans connexion, et n'installe ni n'abonne rien sans le geste de la
// personne. Chaque etat : ce qu'il dit, son seul bouton plein, son geste.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/push/port_push.dart';
import 'package:rewayah_academy/core/push/reglages_push.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/redirection.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/features/installer/installer_page.dart';

import '../../support/garde_interface.dart';
import '../../support/harnais.dart';

class _Installation implements InstallationApplication {
  _Installation(this.lu, {this.mobile = true, this.accepte = true});

  EtatInstallation lu;
  @override
  final bool mobile;
  final bool accepte;
  int demandes = 0;

  @override
  Future<EtatInstallation> etat() async => lu;

  @override
  Future<bool> installer() async {
    demandes++;
    // Comme le navigateur : l'annonce est consommee par la demande.
    lu = accepte ? EtatInstallation.installee : EtatInstallation.autre;
    return accepte;
  }
}

class _Navigateur implements NavigateurPush {
  _Navigateur(this.lu);

  EtatAppareilPush lu;
  int activations = 0;

  @override
  Future<EtatAppareilPush> etat() async => lu;

  @override
  Future<String?> adresse() async =>
      lu == EtatAppareilPush.actif ? 'https://push.test/moi' : null;

  @override
  Future<AbonnementNavigateur> activer(
    String clePublique, {
    bool renouveler = false,
  }) async {
    activations++;
    lu = EtatAppareilPush.actif;
    return const AbonnementNavigateur(
      endpoint: 'https://push.test/moi',
      p256dh: 'p',
      auth: 'a',
    );
  }

  @override
  Future<String?> desactiver() async => null;

  @override
  Future<bool> besoinGeste() async => true;

  @override
  String get appareil => 'iPhone';
}

class _Serveur implements PortPush {
  _Serveur({this.autorise = true});

  final bool autorise;
  bool inscrit = false;

  @override
  Future<ReglagesPushServeur> reglages({String? adresse}) async =>
      ReglagesPushServeur(
        autorise: autorise,
        cetAppareil: inscrit,
        appareils: inscrit ? 1 : 0,
        categories: <CategoriePush, bool>{
          for (final CategoriePush c in CategoriePush.values) c: true,
        },
      );

  @override
  Future<String> clePublique() async => 'CLE';

  @override
  Future<void> inscrire(
    AbonnementNavigateur abonnement, {
    String? appareil,
  }) async => inscrit = true;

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

class _Session extends SessionControleur {
  _Session(this._etat);
  final SessionState _etat;

  @override
  SessionState build() => _etat;
}

const SessionState _connecte = SessionState(
  resolue: true,
  profileId: 'p1',
  householdId: 'h1',
  role: AppRole.guardian,
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
);

Future<void> _monter(
  WidgetTester tester,
  _Installation installation, {
  SessionState session = const SessionState.deconnecte(),
  _Navigateur? navigateur,
  _Serveur? serveur,
  Size taille = const Size(390, 844),
  double echelle = 1,
  TextDirection? direction,
}) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteRoutant(
      depart: Routes.installer,
      avis: true,
      echelle: echelle,
      direction: direction,
      routes: <RouteBase>[
        GoRoute(
          path: Routes.installer,
          builder: (BuildContext _, GoRouterState _) => const InstallerPage(),
        ),
        GoRoute(
          path: Routes.connexion,
          builder: (BuildContext _, GoRouterState _) =>
              const Scaffold(body: Text('page-connexion')),
        ),
        GoRoute(
          path: Routes.racine,
          builder: (BuildContext _, GoRouterState _) =>
              const Scaffold(body: Text('page-racine')),
        ),
      ],
      surcharges: <Override>[
        installationProvider.overrideWithValue(installation),
        sessionProvider.overrideWith(() => _Session(session)),
        navigateurPushProvider.overrideWithValue(
          navigateur ?? _Navigateur(EtatAppareilPush.inactif),
        ),
        portPushProvider.overrideWithValue(serveur ?? _Serveur()),
        horsLigneProvider.overrideWith((Ref ref) => Stream<bool>.value(false)),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _toucher(WidgetTester tester, Key cle) async {
  await tester.ensureVisible(find.byKey(cle));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(cle));
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('l adresse', () {
    test('celle des courriels, en production comme hors du web', () {
      expect(
        lienInstaller(base: Uri.parse('https://app.rewayahacademy.com/')),
        'https://app.rewayahacademy.com/#/installer',
      );
      expect(
        lienInstaller(base: Uri.parse('file:///tmp/test')),
        'https://app.rewayahacademy.com/#/installer',
      );
      expect(Routes.installer, '/installer');
    });

    test('ouverte sans connexion et dans tous les etats de session', () {
      final DateTime maintenant = DateTime.utc(2026, 12, 18, 10);
      expect(
        deciderRedirection(
          session: const SessionState.deconnecte(),
          cheminDemande: Routes.installer,
          maintenant: maintenant,
        ),
        isNull,
      );
      for (final AppRole role in AppRole.values) {
        for (final AccountStatus statut in AccountStatus.values) {
          expect(
            deciderRedirection(
              session: SessionState(
                resolue: true,
                profileId: 'p1',
                householdId: 'h1',
                role: role,
                accountStatus: statut,
                lectureProfil: LectureProfil.presente,
              ),
              cheminDemande: Routes.installer,
              maintenant: maintenant,
            ),
            isNull,
            reason: '${role.name} ${statut.name}',
          );
        }
      }
    });
  });

  group('Chrome ou Edge : l installation en un geste', () {
    testWidgets('le bouton ouvre la demande, la page dit c est fait', (
      WidgetTester tester,
    ) async {
      final _Installation installation = _Installation(
        EtatInstallation.proposable,
      );
      await _monter(tester, installation);
      expect(find.text(t.installer.intro), findsOneWidget);
      expect(find.text(t.installer.proposable), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      // Regarder n'installe rien.
      expect(installation.demandes, 0);
      await _toucher(tester, InstallerPage.cleInstaller);
      await tester.pumpAndSettle();
      expect(installation.demandes, 1);
      // La verite sur la page, l'echo en haut.
      expect(find.text(t.installer.installee), findsNWidgets(2));
    });

    testWidgets('refusee : l echo dit comment reprendre, le menu suit', (
      WidgetTester tester,
    ) async {
      final _Installation installation = _Installation(
        EtatInstallation.proposable,
        accepte: false,
      );
      await _monter(tester, installation);
      await _toucher(tester, InstallerPage.cleInstaller);
      await tester.pumpAndSettle();
      attendreAvisEchec(tester, t.installer.refusee);
      expect(find.text(t.installer.menu.etape1), findsOneWidget);
      expect(find.byKey(InstallerPage.cleInstaller), findsNothing);
    });
  });

  testWidgets('iPhone dans Safari : les quatre gestes, sans bouton', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _Installation(EtatInstallation.iosSafari));
    for (final String etape in <String>[
      t.installer.ios.etape1,
      t.installer.ios.etape2,
      t.installer.ios.etape3,
      t.installer.ios.etape4,
    ]) {
      expect(find.text(etape), findsOneWidget, reason: etape);
    }
    expect(find.text(t.installer.ios.introuvable), findsOneWidget);
    verifierUnSeulBoutonPlein(tester, maximum: 0);
  });

  testWidgets('iPhone hors de Safari : ouvrir dans Safari, copier le lien', (
    WidgetTester tester,
  ) async {
    final List<String?> copies = <String?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall appel) async {
        if (appel.method == 'Clipboard.setData') {
          copies.add(
            (appel.arguments as Map<Object?, Object?>)['text'] as String?,
          );
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _monter(tester, _Installation(EtatInstallation.iosAutre));
    expect(find.text(t.installer.iosAutre.phrase), findsOneWidget);
    verifierUnSeulBoutonPlein(tester);
    await _toucher(tester, InstallerPage.cleCopier);
    await tester.pumpAndSettle();
    expect(copies, <String>['https://app.rewayahacademy.com/#/installer']);
    expect(find.text(t.installer.iosAutre.copie), findsOneWidget);
  });

  testWidgets('un autre navigateur au telephone : son menu', (
    WidgetTester tester,
  ) async {
    await _monter(tester, _Installation(EtatInstallation.autre));
    expect(find.text(t.installer.menu.etape2), findsOneWidget);
    expect(find.text(t.installer.menu.integre), findsOneWidget);
    expect(find.text(t.installer.menu.ordinateur), findsNothing);
  });

  // H14 (pilote, 18/12/2026 : « Sur ordinateur, /installer montre un code QR
  // du lien d'installation, au-dessus du lien en texte, qui reste ») : sur
  // iPhone, l'appareil photo ouvre le lien dans Safari.
  group('a l ordinateur : le telephone d abord, par le QR code', () {
    const String lien = 'https://app.rewayahacademy.com/#/installer';

    testWidgets('un autre navigateur : le QR code au-dessus du lien, qui '
        'reste ; rien de necessaire a l ordinateur', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Installation(EtatInstallation.autre, mobile: false),
        taille: const Size(1440, 900),
      );
      expect(find.text(t.installer.intro), findsOneWidget);
      expect(find.text(t.installer.qr.phrase), findsOneWidget);
      final Finder qr = find.byKey(InstallerPage.cleQr);
      expect(qr, findsOneWidget);
      expect(tester.getSize(qr), const Size.square(200));
      expect(find.text(lien), findsOneWidget);
      expect(find.text(t.installer.menu.telephone), findsOneWidget);
      expect(
        tester.getBottomLeft(qr).dy,
        lessThan(tester.getTopLeft(find.text(lien)).dy),
      );
      expect(
        tester.getTopLeft(find.text(t.installer.qr.phrase)).dy,
        lessThan(tester.getTopLeft(qr).dy),
      );
      // Le lecteur d'ecran lit ce qu'est le carre, jamais ses modules.
      expect(find.bySemanticsLabel(t.installer.qr.libelle), findsOneWidget);
      expect(find.text(t.installer.menu.ordinateur), findsOneWidget);
      expect(find.text(t.installer.menu.etape1), findsNothing);
      verifierUnSeulBoutonPlein(tester, maximum: 0);
    });

    testWidgets('Chrome ou Edge : le telephone d abord, puis « Installer sur '
        'cet ordinateur », seul bouton plein, en bas', (
      WidgetTester tester,
    ) async {
      final _Installation installation = _Installation(
        EtatInstallation.proposable,
        mobile: false,
      );
      await _monter(tester, installation, taille: const Size(1280, 800));
      final Finder qr = find.byKey(InstallerPage.cleQr);
      expect(qr, findsOneWidget);
      expect(find.text(lien), findsOneWidget);
      expect(find.text(t.installer.proposableOrdinateur), findsOneWidget);
      expect(find.text(t.installer.proposable), findsNothing);
      expect(find.text(t.installer.installerOrdinateur), findsOneWidget);
      expect(
        tester.getBottomLeft(find.text(lien)).dy,
        lessThan(tester.getTopLeft(find.byKey(InstallerPage.cleInstaller)).dy),
      );
      verifierUnSeulBoutonPlein(tester);
      expect(installation.demandes, 0);
      await _toucher(tester, InstallerPage.cleInstaller);
      await tester.pumpAndSettle();
      expect(installation.demandes, 1);
      // La verite sur la page (« cet ordinateur », jamais « l'ecran
      // d'accueil »), l'echo en haut ; le QR code reste pour le telephone.
      expect(find.text(t.installer.installeeOrdinateur), findsNWidgets(2));
      expect(find.text(t.installer.installee), findsNothing);
      expect(qr, findsOneWidget);
    });

    testWidgets('dans l application de l ordinateur : « cet ordinateur », le '
        'QR code du telephone reste', (WidgetTester tester) async {
      await _monter(
        tester,
        _Installation(EtatInstallation.ouverte, mobile: false),
        taille: const Size(1440, 900),
      );
      expect(find.text(t.installer.ouverteOrdinateur), findsOneWidget);
      expect(find.text(t.installer.ouverte), findsNothing);
      expect(find.byKey(InstallerPage.cleQr), findsOneWidget);
      expect(find.text(t.installer.notifications.connexion), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('hors du web : ni QR code ni lien', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Installation(EtatInstallation.sansObjet, mobile: false),
        taille: const Size(1440, 900),
      );
      expect(find.byKey(InstallerPage.cleQr), findsNothing);
      expect(find.text(t.installer.ouverte), findsOneWidget);
    });

    testWidgets('au telephone, jamais de QR code', (WidgetTester tester) async {
      for (final EtatInstallation e in EtatInstallation.values) {
        await _monter(tester, _Installation(e));
        expect(find.byKey(InstallerPage.cleQr), findsNothing, reason: e.name);
      }
    });

    testWidgets('en arabe : le lien et le QR code se lisent de gauche a '
        'droite, la page de droite a gauche', (WidgetTester tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      await _monter(
        tester,
        _Installation(EtatInstallation.autre, mobile: false),
        taille: const Size(1440, 900),
        direction: TextDirection.rtl,
      );
      expect(find.text(t.installer.qr.phrase), findsOneWidget);
      expect(find.byKey(InstallerPage.cleQr), findsOneWidget);
      final Finder texteLien = find.text(lien);
      expect(texteLien, findsOneWidget);
      expect(Directionality.of(tester.element(texteLien)), TextDirection.ltr);
      expect(
        Directionality.of(tester.element(find.byKey(InstallerPage.cleQr))),
        TextDirection.rtl,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('dans l application installee', () {
    testWidgets('sans connexion : se connecter, rien n est lu', (
      WidgetTester tester,
    ) async {
      final _Navigateur navigateur = _Navigateur(EtatAppareilPush.inactif);
      await _monter(
        tester,
        _Installation(EtatInstallation.ouverte),
        navigateur: navigateur,
      );
      expect(find.text(t.installer.ouverte), findsOneWidget);
      expect(find.text(t.installer.intro), findsNothing);
      expect(find.text(t.installer.notifications.connexion), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      await _toucher(tester, InstallerPage.cleConnexion);
      await tester.pumpAndSettle();
      expect(find.text('page-connexion'), findsOneWidget);
      expect(navigateur.activations, 0);
    });

    testWidgets('connecte : recevoir les notifications, au geste seulement', (
      WidgetTester tester,
    ) async {
      final _Navigateur navigateur = _Navigateur(EtatAppareilPush.inactif);
      final _Serveur serveur = _Serveur();
      await _monter(
        tester,
        _Installation(EtatInstallation.ouverte),
        session: _connecte,
        navigateur: navigateur,
        serveur: serveur,
      );
      // Regarder n'abonne rien.
      expect(navigateur.activations, 0);
      expect(find.text(t.push1.reglages.appareilInactif), findsOneWidget);
      verifierUnSeulBoutonPlein(tester);
      await _toucher(tester, InstallerPage.cleNotifications);
      await tester.pumpAndSettle();
      expect(navigateur.activations, 1);
      expect(serveur.inscrit, isTrue);
      // La verite sur la page ; l'echo en haut.
      expect(find.text(t.push1.reglages.appareilActif), findsOneWidget);
      expect(find.text(t.push1.reglages.active), findsOneWidget);
      expect(find.byKey(InstallerPage.cleNotifications), findsNothing);
      await _toucher(tester, InstallerPage.cleEspace);
      await tester.pumpAndSettle();
      expect(find.text('page-racine'), findsOneWidget);
    });

    testWidgets('compte sans notification : seulement aller a son espace', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _Installation(EtatInstallation.ouverte),
        session: _connecte,
        serveur: _Serveur(autorise: false),
      );
      expect(find.byKey(InstallerPage.cleNotifications), findsNothing);
      expect(find.byKey(InstallerPage.cleEspace), findsOneWidget);
    });
  });

  testWidgets('texte double, 320 : tout se lit, rien ne deborde', (
    WidgetTester tester,
  ) async {
    for (final EtatInstallation e in <EtatInstallation>[
      EtatInstallation.proposable,
      EtatInstallation.iosSafari,
      EtatInstallation.iosAutre,
      EtatInstallation.autre,
      EtatInstallation.ouverte,
    ]) {
      await _monter(
        tester,
        _Installation(e),
        taille: const Size(320, 640),
        echelle: 2,
      );
      expect(tester.takeException(), isNull, reason: e.name);
    }
  });

  test('ar et en : chaque texte de la page est traduit', () async {
    for (final AppLocale langue in <AppLocale>[AppLocale.en, AppLocale.ar]) {
      await LocaleSettings.setLocale(langue);
      expect(t.installer.titre, isNot(contains('Installer')));
      expect(t.installer.ios.etape1, isNotEmpty);
    }
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
}
