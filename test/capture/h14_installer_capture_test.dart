// H14-B (18/12/2026) : la page « Installer l'application » (`/installer`),
// telle que chaque appareil la voit. Captures R3 avec les vraies polices du
// depot : telephone 390 (premier ecran 844, et page entiere quand elle est
// plus longue), ordinateur 1440 x 900 et 1280 x 800. Appareil, navigateur
// et serveur simules. H14 (pilote, 18/12/2026) : sur ordinateur, le QR code
// du lien, au-dessus du lien en texte, qui reste (08, 09, 14 a 18).
//
// Saute sans CAPTURE_DIR : la CI ne l'execute jamais et n'ecrit rien.
// Usage : CAPTURE_DIR=docs/current/captures/E2E/h14-installer flutter test \
//   --no-pub test/capture/h14_installer_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/push/port_push.dart';
import 'package:rewayah_academy/core/push/reglages_push.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/features/installer/installer_page.dart';

import 'outil_capture.dart';

class _Installation implements InstallationApplication {
  const _Installation(this.lu, {this.mobile = true});

  final EtatInstallation lu;
  @override
  final bool mobile;

  @override
  Future<EtatInstallation> etat() async => lu;

  @override
  Future<bool> installer() async => false;
}

class _Navigateur implements NavigateurPush {
  const _Navigateur();

  @override
  Future<EtatAppareilPush> etat() async => EtatAppareilPush.inactif;

  @override
  Future<String?> adresse() async => null;

  @override
  Future<AbonnementNavigateur> activer(
    String clePublique, {
    bool renouveler = false,
  }) async => throw const ActivationRefusee(RefusActivation.echec);

  @override
  Future<String?> desactiver() async => null;

  @override
  Future<bool> besoinGeste() async => true;

  @override
  String get appareil => 'iPhone';
}

class _Serveur implements PortPush {
  const _Serveur();

  @override
  Future<ReglagesPushServeur> reglages({String? adresse}) async =>
      ReglagesPushServeur(
        autorise: true,
        cetAppareil: false,
        appareils: 0,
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
  }) async {}

  @override
  Future<void> desinscrire(String adresse) async {}

  @override
  Future<void> reglerCategorie(
    CategoriePush categorie, {
    required bool actif,
  }) async {}

  @override
  Future<bool> essai() async => false;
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

List<Override> _surcharges(_Installation installation, SessionState session) =>
    <Override>[
      installationProvider.overrideWithValue(installation),
      sessionProvider.overrideWith(() => _Session(session)),
      navigateurPushProvider.overrideWithValue(const _Navigateur()),
      portPushProvider.overrideWithValue(const _Serveur()),
      horsLigneProvider.overrideWith((Ref ref) => Stream<bool>.value(false)),
    ];

typedef _Cas = ({
  String nom,
  AppLocale langue,
  Size taille,
  double densite,
  _Installation installation,
  SessionState session,
});

void main() {
  group('Capture H14-B : installer l application', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    const Size telephone = Size(390, 844);
    const Size telephoneEntier = Size(390, 1500);
    const Size ordinateur = Size(1440, 900);
    const Size ordinateur1280 = Size(1280, 800);
    const SessionState dehors = SessionState.deconnecte();
    final List<_Cas> cas = <_Cas>[
      (
        nom: '01_fr_390_android_installer',
        langue: AppLocale.fr,
        taille: telephone,
        densite: 2,
        installation: const _Installation(EtatInstallation.proposable),
        session: dehors,
      ),
      (
        nom: '02_fr_390_iphone_safari',
        langue: AppLocale.fr,
        taille: telephone,
        densite: 2,
        installation: const _Installation(EtatInstallation.iosSafari),
        session: dehors,
      ),
      (
        nom: '03_fr_390_iphone_safari_page_entiere',
        langue: AppLocale.fr,
        taille: telephoneEntier,
        densite: 2,
        installation: const _Installation(EtatInstallation.iosSafari),
        session: dehors,
      ),
      (
        nom: '04_ar_390_iphone_safari_page_entiere',
        langue: AppLocale.ar,
        taille: telephoneEntier,
        densite: 2,
        installation: const _Installation(EtatInstallation.iosSafari),
        session: dehors,
      ),
      (
        nom: '05_fr_390_iphone_autre_navigateur',
        langue: AppLocale.fr,
        taille: telephone,
        densite: 2,
        installation: const _Installation(EtatInstallation.iosAutre),
        session: dehors,
      ),
      (
        nom: '06_fr_390_iphone_autre_navigateur_page_entiere',
        langue: AppLocale.fr,
        taille: telephoneEntier,
        densite: 2,
        installation: const _Installation(EtatInstallation.iosAutre),
        session: dehors,
      ),
      (
        nom: '07_fr_390_android_menu_du_navigateur',
        langue: AppLocale.fr,
        taille: telephoneEntier,
        densite: 2,
        installation: const _Installation(EtatInstallation.autre),
        session: dehors,
      ),
      (
        nom: '08_fr_1440_ordinateur',
        langue: AppLocale.fr,
        taille: ordinateur,
        densite: 1,
        installation: const _Installation(
          EtatInstallation.autre,
          mobile: false,
        ),
        session: dehors,
      ),
      (
        nom: '09_fr_1440_ordinateur_chrome_installer',
        langue: AppLocale.fr,
        taille: ordinateur,
        densite: 1,
        installation: const _Installation(
          EtatInstallation.proposable,
          mobile: false,
        ),
        session: dehors,
      ),
      (
        nom: '10_fr_390_application_ouverte_sans_connexion',
        langue: AppLocale.fr,
        taille: telephone,
        densite: 2,
        installation: const _Installation(EtatInstallation.ouverte),
        session: dehors,
      ),
      (
        nom: '11_fr_390_application_ouverte_connecte',
        langue: AppLocale.fr,
        taille: telephone,
        densite: 2,
        installation: const _Installation(EtatInstallation.ouverte),
        session: _connecte,
      ),
      (
        nom: '12_ar_390_application_ouverte_connecte',
        langue: AppLocale.ar,
        taille: telephone,
        densite: 2,
        installation: const _Installation(EtatInstallation.ouverte),
        session: _connecte,
      ),
      (
        nom: '13_en_390_iphone_safari',
        langue: AppLocale.en,
        taille: telephone,
        densite: 2,
        installation: const _Installation(EtatInstallation.iosSafari),
        session: dehors,
      ),
      (
        nom: '14_ar_1440_ordinateur',
        langue: AppLocale.ar,
        taille: ordinateur,
        densite: 1,
        installation: const _Installation(
          EtatInstallation.autre,
          mobile: false,
        ),
        session: dehors,
      ),
      (
        nom: '15_fr_1280_ordinateur_chrome_installer',
        langue: AppLocale.fr,
        taille: ordinateur1280,
        densite: 1,
        installation: const _Installation(
          EtatInstallation.proposable,
          mobile: false,
        ),
        session: dehors,
      ),
      (
        nom: '16_ar_1280_ordinateur_chrome_installer',
        langue: AppLocale.ar,
        taille: ordinateur1280,
        densite: 1,
        installation: const _Installation(
          EtatInstallation.proposable,
          mobile: false,
        ),
        session: dehors,
      ),
      (
        nom: '17_fr_1280_ordinateur',
        langue: AppLocale.fr,
        taille: ordinateur1280,
        densite: 1,
        installation: const _Installation(
          EtatInstallation.autre,
          mobile: false,
        ),
        session: dehors,
      ),
      (
        nom: '18_fr_1440_ordinateur_application_ouverte_connecte',
        langue: AppLocale.fr,
        taille: ordinateur,
        densite: 1,
        installation: const _Installation(
          EtatInstallation.ouverte,
          mobile: false,
        ),
        session: _connecte,
      ),
    ];
    for (final _Cas c in cas) {
      testWidgets(c.nom, (WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(c.langue));
        fixerVueCapture(tester, c.taille, c.densite);
        await tester.pumpWidget(
          hoteCapture(
            const InstallerPage(),
            surcharges: _surcharges(c.installation, c.session),
          ),
        );
        await stabiliser(tester);
        expect(find.text(t.installer.titre), findsWidgets);
        debugPrint('PNG ${await capturer(tester, c.nom)}');
      });
    }
  });
}
