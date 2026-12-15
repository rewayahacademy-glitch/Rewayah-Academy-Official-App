// L1-10 : l'ecran de seconde etape du controleur, aux cinq etats (chargement,
// contenu en enrolement et en verification, vide, erreur, hors ligne), en
// francais et en arabe (RTL), a 390 et a 1440, clair et sombre.
// MFA-ADMIN (15/12/2026) : la meme page, avec les mots de la direction, pour
// un compte qui porte la capacite `peutActiverDoubleVerification`.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/features/mfa_controleur/flux_mfa.dart';
import 'package:rewayah_academy/features/mfa_controleur/mfa_controleur_page.dart';
import 'package:rewayah_academy/features/mfa_controleur/port_appareil.dart';
import 'package:rewayah_academy/features/mfa_controleur/port_mfa.dart';

import '../../capture/outil_capture.dart';
import '../../support/aucun_mot_coupe.dart';
import '../../support/harnais.dart';

class _PortFaux implements PortMfa {
  _PortFaux({this.situationRendue = const MfaAEnroler()});

  SituationMfa situationRendue;
  Object? erreurSituation;
  Object? erreurVerification;
  Completer<SituationMfa>? attente;
  int enrolements = 0;
  final List<({String facteurId, String code})> verifications =
      <({String facteurId, String code})>[];

  @override
  Future<SituationMfa> situation() {
    final Object? e = erreurSituation;
    if (e != null) {
      // ignore: only_throw_errors
      throw e;
    }
    return attente?.future ?? Future<SituationMfa>.value(situationRendue);
  }

  @override
  Future<EnrolementTotp> enroler() async {
    enrolements++;
    return const EnrolementTotp(
      facteurId: 'f-nouveau',
      uri: 'otpauth://totp/Rewayah:c@test?secret=JBSWY3DPEHPK3PXP&issuer=Rewayah',
      secret: 'JBSWY3DPEHPK3PXP',
    );
  }

  @override
  Future<void> verifier({
    required String facteurId,
    required String code,
  }) async {
    verifications.add((facteurId: facteurId, code: code));
    final Object? e = erreurVerification;
    if (e != null) {
      // ignore: only_throw_errors
      throw e;
    }
  }
}

/// MFA-APPAREIL : le faux port de l'appareil memorise.
class _AppareilFaux implements PortAppareil {
  _AppareilFaux({this.issue = RepriseAppareil.aucune});

  RepriseAppareil issue;
  int reprises = 0;
  int memorisations = 0;
  int refus = 0;

  @override
  Future<RepriseAppareil> reprendre() async {
    reprises++;
    return issue;
  }

  @override
  Future<void> memoriser() async => memorisations++;

  @override
  Future<void> nePasMemoriser() async => refus++;

  @override
  Future<DateTime?> jusquau() async => null;

  @override
  Future<void> oublier() async {}
}

/// Le controleur en aal1 (donnees fictives) : la session par defaut.
const SessionState _controleur = SessionState(
  resolue: true,
  profileId: 'controleur-essai',
  role: AppRole.controller,
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
  mfaRequise: true,
);

Future<void> _monter(
  WidgetTester tester,
  _PortFaux port, {
  FauxServiceAuth? auth,
  Size taille = const Size(390, 844),
  bool ar = false,
  bool sombre = false,
  SessionState? session,
  _AppareilFaux? appareil,
}) async {
  await tester.runAsync(
    () => LocaleSettings.setLocale(ar ? AppLocale.ar : AppLocale.fr),
  );
  addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hoteRoutant(
      depart: Routes.mfaControleur,
      direction: ar ? TextDirection.rtl : null,
      themeMode: sombre ? ThemeMode.dark : ThemeMode.light,
      surcharges: <Override>[
        portMfaProvider.overrideWithValue(port),
        portAppareilProvider.overrideWithValue(appareil ?? _AppareilFaux()),
        serviceAuthProvider.overrideWithValue(auth ?? FauxServiceAuth()),
        baseLocaleEnMemoire(),
        sourceSessionProvider.overrideWithValue(
          FausseSourceSession(session ?? _controleur),
        ),
      ],
      routes: <RouteBase>[
        GoRoute(
          path: Routes.mfaControleur,
          builder: (BuildContext _, GoRouterState _) =>
              const MfaControleurPage(),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void _proprete(WidgetTester tester) {
  expect(tester.takeException(), isNull, reason: 'exception de mise en page');
  expect(
    motsCoupes(tester, find.byType(Scaffold)),
    isEmpty,
    reason: 'un mot coupe ou tronque',
  );
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final (String nom, bool ar, Size taille, bool sombre)
      in <(String, bool, Size, bool)>[
        ('fr 390 clair', false, const Size(390, 844), false),
        ('fr 1440 clair', false, const Size(1440, 900), false),
        ('ar 390 sombre', true, const Size(390, 844), true),
        ('ar 1440 clair', true, const Size(1440, 900), false),
      ]) {
    group(nom, () {
      testWidgets('enrolement : QR, cle, code a six chiffres', (
        WidgetTester tester,
      ) async {
        final _PortFaux port = _PortFaux();
        await _monter(tester, port, taille: taille, ar: ar, sombre: sombre);
        final m = t.controleur.mfa;
        expect(find.text(m.titreEnrolement), findsOneWidget);
        expect(find.text(m.champCode), findsOneWidget);
        expect(find.byType(QrImageView), findsOneWidget);
        expect(find.text('JBSWY3DPEHPK3PXP'), findsOneWidget);
        expect(find.text(m.activer), findsOneWidget);
        expect(port.enrolements, 1);
        _proprete(tester);
      });

      testWidgets('verification : facteur deja enrole, aucun QR', (
        WidgetTester tester,
      ) async {
        final _PortFaux port = _PortFaux(
          situationRendue: const MfaAVerifier('f-1'),
        );
        await _monter(tester, port, taille: taille, ar: ar, sombre: sombre);
        final m = t.controleur.mfa;
        expect(find.text(m.titreVerification), findsOneWidget);
        expect(find.text(m.titreEnrolement), findsNothing);
        expect(find.byType(QrImageView), findsNothing);
        expect(find.text(m.confirmer), findsOneWidget);
        expect(port.enrolements, 0);
        _proprete(tester);
      });

      testWidgets('vide : pas d application, aide et retour', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          _PortFaux(),
          taille: taille,
          ar: ar,
          sombre: sombre,
        );
        final m = t.controleur.mfa;
        await tester.ensureVisible(
          find.byKey(MfaControleurPage.sansApplicationKey),
        );
        await tester.tap(find.byKey(MfaControleurPage.sansApplicationKey));
        await tester.pumpAndSettle();
        expect(find.text(m.videTitre), findsOneWidget);
        expect(find.text(m.videPhrase), findsOneWidget);
        expect(find.text(m.videRetour), findsOneWidget);
        _proprete(tester);
      });

      testWidgets('erreur : phrase humaine, reessayer relit', (
        WidgetTester tester,
      ) async {
        final _PortFaux port = _PortFaux()..erreurSituation = StateError('x');
        await _monter(tester, port, taille: taille, ar: ar, sombre: sombre);
        final e = t.commun.etats;
        expect(find.text(e.echecServeur.titre), findsOneWidget);
        port.erreurSituation = null;
        await tester.tap(find.text(e.actions.reessayer));
        await tester.pumpAndSettle();
        expect(find.text(t.controleur.mfa.titreEnrolement), findsOneWidget);
        _proprete(tester);
      });

      testWidgets('hors ligne : dit hors ligne, jamais une erreur', (
        WidgetTester tester,
      ) async {
        final _PortFaux port = _PortFaux()
          ..erreurSituation = const MfaHorsLigne();
        await _monter(tester, port, taille: taille, ar: ar, sombre: sombre);
        expect(find.text(t.commun.etats.horsLigne.titre), findsWidgets);
        expect(find.text(t.commun.etats.echecServeur.titre), findsNothing);
        _proprete(tester);
      });
    });
  }

  testWidgets('chargement : squelette tant que le serveur n a pas repondu', (
    WidgetTester tester,
  ) async {
    final Completer<SituationMfa> attente = Completer<SituationMfa>();
    final _PortFaux port = _PortFaux()..attente = attente;
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr));
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      hoteRoutant(
        depart: Routes.mfaControleur,
        surcharges: <Override>[
          portMfaProvider.overrideWithValue(port),
          portAppareilProvider.overrideWithValue(_AppareilFaux()),
          serviceAuthProvider.overrideWithValue(FauxServiceAuth()),
          baseLocaleEnMemoire(),
          sourceSessionProvider.overrideWithValue(
            FausseSourceSession(_controleur),
          ),
        ],
        routes: <RouteBase>[
          GoRoute(
            path: Routes.mfaControleur,
            builder: (BuildContext _, GoRouterState _) =>
                const MfaControleurPage(),
          ),
        ],
      ),
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('mfa-chargement')),
      findsOneWidget,
    );
    expect(find.text(t.controleur.mfa.titreEnrolement), findsNothing);
    attente.complete(const MfaAVerifier('f-1'));
    await tester.pumpAndSettle();
    expect(find.text(t.controleur.mfa.titreVerification), findsOneWidget);
  });

  group('saisie du code', () {
    testWidgets('moins de six chiffres : refus local, aucun appel serveur', (
      WidgetTester tester,
    ) async {
      final _PortFaux port = _PortFaux(
        situationRendue: const MfaAVerifier('f-1'),
      );
      await _monter(tester, port);
      await tester.enterText(
        find.byKey(MfaControleurPage.champCodeKey),
        '12a34',
      );
      await tester.tap(find.byKey(MfaControleurPage.boutonKey));
      await tester.pumpAndSettle();
      expect(find.text(t.controleur.mfa.codeIncomplet), findsOneWidget);
      expect(port.verifications, isEmpty);
    });

    testWidgets('six chiffres : envoyes au facteur enrole', (
      WidgetTester tester,
    ) async {
      final _PortFaux port = _PortFaux(
        situationRendue: const MfaAVerifier('f-1'),
      );
      await _monter(tester, port);
      await tester.enterText(
        find.byKey(MfaControleurPage.champCodeKey),
        '123456',
      );
      await tester.tap(find.byKey(MfaControleurPage.boutonKey));
      await tester.pumpAndSettle();
      expect(port.verifications, <({String facteurId, String code})>[
        (facteurId: 'f-1', code: '123456'),
      ]);
    });

    testWidgets('enrolement : le code verifie le facteur tout juste cree', (
      WidgetTester tester,
    ) async {
      final _PortFaux port = _PortFaux();
      await _monter(tester, port);
      await tester.enterText(
        find.byKey(MfaControleurPage.champCodeKey),
        '654321',
      );
      await tester.ensureVisible(find.byKey(MfaControleurPage.boutonKey));
      await tester.tap(find.byKey(MfaControleurPage.boutonKey));
      await tester.pumpAndSettle();
      expect(port.verifications.single.facteurId, 'f-nouveau');
    });

    testWidgets('code refuse par le serveur : phrase sur le champ', (
      WidgetTester tester,
    ) async {
      final _PortFaux port = _PortFaux(
        situationRendue: const MfaAVerifier('f-1'),
      )..erreurVerification = const MfaCodeRefuse();
      await _monter(tester, port);
      await tester.enterText(
        find.byKey(MfaControleurPage.champCodeKey),
        '000000',
      );
      await tester.tap(find.byKey(MfaControleurPage.boutonKey));
      await tester.pumpAndSettle();
      expect(find.text(t.controleur.mfa.codeRefuse), findsOneWidget);
    });

    testWidgets('reseau muet a la verification : dit hors ligne', (
      WidgetTester tester,
    ) async {
      final _PortFaux port = _PortFaux(
        situationRendue: const MfaAVerifier('f-1'),
      )..erreurVerification = const MfaHorsLigne();
      await _monter(tester, port);
      await tester.enterText(
        find.byKey(MfaControleurPage.champCodeKey),
        '111111',
      );
      await tester.tap(find.byKey(MfaControleurPage.boutonKey));
      await tester.pumpAndSettle();
      expect(find.text(t.commun.etats.horsLigne.phrase), findsOneWidget);
    });

    testWidgets('se deconnecter reste possible', (WidgetTester tester) async {
      final FauxServiceAuth auth = FauxServiceAuth();
      await _monter(
        tester,
        _PortFaux(situationRendue: const MfaAVerifier('f-1')),
        auth: auth,
      );
      await tester.ensureVisible(find.text(t.controleur.mfa.seDeconnecter));
      await tester.tap(find.text(t.controleur.mfa.seDeconnecter));
      await tester.pumpAndSettle();
      expect(auth.deconnexions, 1);
    });
  });

  // MFA-ADMIN : la direction en aal1 (donnees fictives).
  const SessionState direction = SessionState(
    resolue: true,
    profileId: 'direction-essai',
    role: AppRole.admin,
    accountStatus: AccountStatus.active,
    lectureProfil: LectureProfil.presente,
    mfaRequise: true,
  );

  group('direction (MFA-ADMIN)', () {
    testWidgets(
      'enrolement : les mots de la direction, jamais « controleur »',
      (WidgetTester tester) async {
        await _monter(tester, _PortFaux(), session: direction);
        final m = t.controleur.mfa;
        expect(find.text(m.direction.titreEnrolement), findsOneWidget);
        expect(find.text(m.direction.introEnrolement), findsOneWidget);
        expect(find.text(m.titreEnrolement), findsNothing);
        expect(find.byType(QrImageView), findsOneWidget);
        expect(find.text(m.seDeconnecter), findsOneWidget);
        _proprete(tester);
      },
    );

    testWidgets('verification : le code de cette connexion', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _PortFaux(situationRendue: const MfaAVerifier('f-1')),
        session: direction,
      );
      final m = t.controleur.mfa;
      expect(find.text(m.titreVerification), findsOneWidget);
      expect(find.text(m.confirmer), findsOneWidget);
      expect(find.text(m.seDeconnecter), findsOneWidget);
      _proprete(tester);
    });

    testWidgets('vide : la phrase de la direction', (
      WidgetTester tester,
    ) async {
      await _monter(tester, _PortFaux(), session: direction);
      await tester.ensureVisible(
        find.byKey(MfaControleurPage.sansApplicationKey),
      );
      await tester.tap(find.byKey(MfaControleurPage.sansApplicationKey));
      await tester.pumpAndSettle();
      expect(find.text(t.compte.doubleVerification.videPhrase), findsOneWidget);
      expect(find.text(t.controleur.mfa.videPhrase), findsNothing);
      expect(find.text(t.controleur.mfa.seDeconnecter), findsOneWidget);
    });

    testWidgets('se deconnecter : personne n est enferme', (
      WidgetTester tester,
    ) async {
      final FauxServiceAuth auth = FauxServiceAuth();
      await _monter(
        tester,
        _PortFaux(situationRendue: const MfaAVerifier('f-1')),
        auth: auth,
        session: direction,
      );
      await tester.ensureVisible(find.text(t.controleur.mfa.seDeconnecter));
      await tester.tap(find.text(t.controleur.mfa.seDeconnecter));
      await tester.pumpAndSettle();
      expect(auth.deconnexions, 1);
    });
  });

  // MFA-APPAREIL (directeur, 15/12/2026) : « se souvenir de cet appareil ».
  group('appareil memorise (MFA-APPAREIL)', () {
    final m = t.controleur.mfa;

    testWidgets('controleur : ni case, ni reprise', (
      WidgetTester tester,
    ) async {
      final _AppareilFaux appareil = _AppareilFaux(
        issue: RepriseAppareil.reprise,
      );
      await _monter(
        tester,
        _PortFaux(situationRendue: const MfaAVerifier('f-1')),
        appareil: appareil,
      );
      expect(find.byKey(FluxMfa.caseAppareilKey), findsNothing);
      expect(find.text(m.titreVerification), findsOneWidget);
      expect(appareil.reprises, 0);
    });

    testWidgets('direction : la case, vide par defaut', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _PortFaux(situationRendue: const MfaAVerifier('f-1')),
        session: direction,
      );
      expect(find.byKey(FluxMfa.caseAppareilKey), findsOneWidget);
      expect(find.text(m.appareil.caseLibelle), findsOneWidget);
      expect(find.text(m.appareil.casePhrase), findsOneWidget);
      expect(find.byKey(FluxMfa.avisAppareilKey), findsNothing);
      _proprete(tester);
    });

    testWidgets('case cochee puis code juste : appareil memorise', (
      WidgetTester tester,
    ) async {
      final _AppareilFaux appareil = _AppareilFaux();
      final _PortFaux port = _PortFaux(
        situationRendue: const MfaAVerifier('f-1'),
      );
      await _monter(tester, port, session: direction, appareil: appareil);
      await tester.ensureVisible(find.byKey(FluxMfa.caseAppareilKey));
      await tester.tap(find.byKey(FluxMfa.caseAppareilKey));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(MfaControleurPage.champCodeKey),
        '123456',
      );
      await tester.ensureVisible(find.byKey(MfaControleurPage.boutonKey));
      await tester.tap(find.byKey(MfaControleurPage.boutonKey));
      await tester.pumpAndSettle();
      expect(port.verifications, hasLength(1));
      expect(appareil.memorisations, 1);
      expect(appareil.refus, 0);
    });

    testWidgets('case vide puis code juste : rien n est memorise', (
      WidgetTester tester,
    ) async {
      final _AppareilFaux appareil = _AppareilFaux();
      await _monter(
        tester,
        _PortFaux(situationRendue: const MfaAVerifier('f-1')),
        session: direction,
        appareil: appareil,
      );
      await tester.enterText(
        find.byKey(MfaControleurPage.champCodeKey),
        '123456',
      );
      await tester.ensureVisible(find.byKey(MfaControleurPage.boutonKey));
      await tester.tap(find.byKey(MfaControleurPage.boutonKey));
      await tester.pumpAndSettle();
      expect(appareil.memorisations, 0);
      expect(appareil.refus, 1);
    });

    testWidgets('code refuse : la memoire n est pas touchee', (
      WidgetTester tester,
    ) async {
      final _AppareilFaux appareil = _AppareilFaux();
      await _monter(
        tester,
        _PortFaux(situationRendue: const MfaAVerifier('f-1'))
          ..erreurVerification = const MfaCodeRefuse(),
        session: direction,
        appareil: appareil,
      );
      await tester.ensureVisible(find.byKey(FluxMfa.caseAppareilKey));
      await tester.tap(find.byKey(FluxMfa.caseAppareilKey));
      await tester.enterText(
        find.byKey(MfaControleurPage.champCodeKey),
        '000000',
      );
      await tester.ensureVisible(find.byKey(MfaControleurPage.boutonKey));
      await tester.tap(find.byKey(MfaControleurPage.boutonKey));
      await tester.pumpAndSettle();
      expect(appareil.memorisations, 0);
      expect(appareil.refus, 0);
    });

    testWidgets('reprise reussie : le code n est pas demande', (
      WidgetTester tester,
    ) async {
      final _AppareilFaux appareil = _AppareilFaux(
        issue: RepriseAppareil.reprise,
      );
      final _PortFaux port = _PortFaux(
        situationRendue: const MfaAVerifier('f-1'),
      );
      await _monter(tester, port, session: direction, appareil: appareil);
      expect(appareil.reprises, 1);
      expect(find.byKey(MfaControleurPage.champCodeKey), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('mfa-chargement')),
        findsOneWidget,
      );
      expect(port.verifications, isEmpty);
    });

    for (final (RepriseAppareil issue, String Function() phrase)
        in <(RepriseAppareil, String Function())>[
          (RepriseAppareil.refusee, () => t.controleur.mfa.appareil.refuse),
          (RepriseAppareil.echue, () => t.controleur.mfa.appareil.echu),
        ]) {
      testWidgets('reprise ${issue.name} : une phrase vraie, puis le code', (
        WidgetTester tester,
      ) async {
        await _monter(
          tester,
          _PortFaux(situationRendue: const MfaAVerifier('f-1')),
          session: direction,
          appareil: _AppareilFaux(issue: issue),
        );
        expect(find.byKey(FluxMfa.avisAppareilKey), findsOneWidget);
        expect(find.text(phrase()), findsOneWidget);
        expect(find.byKey(MfaControleurPage.champCodeKey), findsOneWidget);
        _proprete(tester);
      });
    }

    testWidgets('reprise hors ligne : dit hors ligne, reessayer reprend', (
      WidgetTester tester,
    ) async {
      final _AppareilFaux appareil = _AppareilFaux(
        issue: RepriseAppareil.horsLigne,
      );
      await _monter(
        tester,
        _PortFaux(situationRendue: const MfaAVerifier('f-1')),
        session: direction,
        appareil: appareil,
      );
      expect(find.text(t.commun.etats.horsLigne.titre), findsWidgets);
      expect(find.byKey(MfaControleurPage.champCodeKey), findsNothing);
      appareil.issue = RepriseAppareil.aucune;
      await tester.tap(find.text(t.commun.etats.actions.reessayer));
      await tester.pumpAndSettle();
      expect(appareil.reprises, 2);
      expect(find.byKey(MfaControleurPage.champCodeKey), findsOneWidget);
    });

    testWidgets('reprise indisponible : erreur, jamais le code a l aveugle', (
      WidgetTester tester,
    ) async {
      await _monter(
        tester,
        _PortFaux(situationRendue: const MfaAVerifier('f-1')),
        session: direction,
        appareil: _AppareilFaux(issue: RepriseAppareil.indisponible),
      );
      expect(find.text(t.commun.etats.echecServeur.titre), findsOneWidget);
      expect(find.text(m.seDeconnecter), findsOneWidget);
    });
  });

  // R3 : `CAPTURE_DIR=docs/current/captures/E2E/MFA-APPAREIL`, sinon saute.
  group('Capture : MFA-APPAREIL', skip: sautSansCapture, () {
    setUp(masquerRubanDebug);
    for (final (String langue, bool ar) in <(String, bool)>[
      ('fr', false),
      ('ar', true),
    ]) {
      for (final int largeur in <int>[390, 1440]) {
        final Size taille = Size(
          largeur.toDouble(),
          largeur == 390 ? 844 : 900,
        );
        testWidgets('case cochee $langue $largeur', (
          WidgetTester tester,
        ) async {
          await _monter(
            tester,
            _PortFaux(situationRendue: const MfaAVerifier('f-1')),
            session: direction,
            ar: ar,
            taille: taille,
          );
          await tester.tap(find.byKey(FluxMfa.caseAppareilKey));
          await tester.pumpAndSettle();
          await capturerVue(tester, 'mfa_appareil_case_${langue}_$largeur');
        });
        testWidgets('appareil plus reconnu $langue $largeur', (
          WidgetTester tester,
        ) async {
          await _monter(
            tester,
            _PortFaux(situationRendue: const MfaAVerifier('f-1')),
            session: direction,
            appareil: _AppareilFaux(issue: RepriseAppareil.refusee),
            ar: ar,
            taille: taille,
          );
          await capturerVue(tester, 'mfa_appareil_refuse_${langue}_$largeur');
        });
      }
    }
  });

  // R3 : `CAPTURE_DIR=docs/current/captures/E2E/MFA-ADMIN`, sinon saute.
  group('Capture : MFA-ADMIN', skip: sautSansCapture, () {
    setUp(masquerRubanDebug);
    for (final (String langue, bool ar) in <(String, bool)>[
      ('fr', false),
      ('ar', true),
    ]) {
      for (final int largeur in <int>[390, 1440]) {
        final Size taille = Size(
          largeur.toDouble(),
          largeur == 390 ? 844 : 900,
        );
        testWidgets('direction enrolement $langue $largeur', (
          WidgetTester tester,
        ) async {
          await _monter(
            tester,
            _PortFaux(),
            session: direction,
            ar: ar,
            taille: taille,
          );
          await capturerVue(tester, 'mfa_admin_enrolement_${langue}_$largeur');
        });
        testWidgets('direction verification $langue $largeur', (
          WidgetTester tester,
        ) async {
          await _monter(
            tester,
            _PortFaux(situationRendue: const MfaAVerifier('f-1')),
            session: direction,
            ar: ar,
            taille: taille,
          );
          await capturerVue(
            tester,
            'mfa_admin_verification_${langue}_$largeur',
          );
        });
      }
    }
  });
}
