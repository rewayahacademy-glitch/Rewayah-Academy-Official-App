// MFA-DIRECTION : Compte > Securite de la direction. A activer : le flux du
// controleur (QR, cle, premier code) avec les textes de la direction, sans
// « Se deconnecter » ; code accepte : « activee ». Deja activee : la carte le
// dit. 390 et 1440, un seul bouton plein.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/dates_appareil.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/compte/double_verification_page.dart';
import 'package:rewayah_academy/features/mfa_controleur/flux_mfa.dart';
import 'package:rewayah_academy/features/mfa_controleur/port_appareil.dart';
import 'package:rewayah_academy/features/mfa_controleur/port_mfa.dart';

import '../../capture/outil_capture.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart';

class _Port implements PortMfa {
  _Port(this.situationRendue);
  SituationMfa situationRendue;
  final List<String> codes = <String>[];

  @override
  Future<SituationMfa> situation() async => situationRendue;

  @override
  Future<EnrolementTotp> enroler() async => const EnrolementTotp(
    facteurId: 'f-nouveau',
    uri: 'otpauth://totp/Rewayah:d@test?secret=JBSWY3DPEHPK3PXP&issuer=Rewayah',
    secret: 'JBSWY3DPEHPK3PXP',
  );

  @override
  Future<void> verifier({
    required String facteurId,
    required String code,
  }) async {
    codes.add(code);
  }
}

/// MFA-APPAREIL : le faux port de l'appareil memorise.
class _Appareil implements PortAppareil {
  _Appareil({this.fin});

  DateTime? fin;
  Object? erreurOubli;
  int oublis = 0;

  @override
  Future<DateTime?> jusquau() async => fin;

  @override
  Future<void> oublier() async {
    oublis++;
    final Object? e = erreurOubli;
    if (e != null) {
      // ignore: only_throw_errors
      throw e;
    }
    fin = null;
  }

  @override
  Future<RepriseAppareil> reprendre() async => RepriseAppareil.aucune;

  @override
  Future<void> memoriser() async {}

  @override
  Future<void> nePasMemoriser() async {}
}

Future<_Port> _monter(
  WidgetTester tester,
  SituationMfa situation, {
  double largeur = 390,
  double hauteur = 1600,
  _Appareil? appareil,
  bool ar = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(largeur, hauteur);
  addTearDown(tester.view.reset);
  final _Port port = _Port(situation);
  await tester.pumpWidget(
    hote(
      Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: const DoubleVerificationPage(),
      ),
      surcharges: <Override>[
        portMfaProvider.overrideWithValue(port),
        portAppareilProvider.overrideWithValue(appareil ?? _Appareil()),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return port;
}

void main() {
  for (final double largeur in <double>[390, 1440]) {
    testWidgets('$largeur : activer, premier code, puis activee', (
      tester,
    ) async {
      final _Port port = await _monter(
        tester,
        const MfaAEnroler(),
        largeur: largeur,
      );
      expect(find.text('Activez la double vérification'), findsOneWidget);
      expect(find.text('JBSWY3DPEHPK3PXP'), findsOneWidget);
      expect(find.text('Se déconnecter'), findsNothing);
      verifierUnSeulBoutonPlein(tester);
      await tester.enterText(find.byKey(FluxMfa.champCodeKey), '123456');
      await tester.ensureVisible(find.byKey(FluxMfa.boutonKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(FluxMfa.boutonKey));
      await tester.pumpAndSettle();
      expect(port.codes, <String>['123456']);
      expect(find.byKey(DoubleVerificationPage.activeeKey), findsOneWidget);
    });
  }

  testWidgets('deja activee : la carte le dit, aucun enrolement', (
    tester,
  ) async {
    await _monter(tester, const MfaAVerifier('f1'));
    expect(find.byKey(DoubleVerificationPage.activeeKey), findsOneWidget);
    expect(find.byKey(FluxMfa.champCodeKey), findsNothing);
  });

  // MFA-APPAREIL (directeur, 15/12/2026) : ce que cet appareil retient.
  group('cet appareil (MFA-APPAREIL)', () {
    final DateTime fin = DateTime(2027, 1, 14, 9, 30);

    testWidgets('non memorise : la phrase vraie, aucun bouton', (tester) async {
      await _monter(tester, const MfaAVerifier('f1'));
      final a = t.compte.doubleVerification.appareil;
      expect(find.text(a.nonMemorise), findsOneWidget);
      expect(find.byKey(DoubleVerificationPage.oublierKey), findsNothing);
    });

    for (final double largeur in <double>[390, 1440]) {
      testWidgets('$largeur : memorise jusqu au …, puis oublie', (
        tester,
      ) async {
        final _Appareil appareil = _Appareil(fin: fin);
        await _monter(
          tester,
          const MfaAVerifier('f1'),
          largeur: largeur,
          appareil: appareil,
        );
        final a = t.compte.doubleVerification.appareil;
        expect(
          find.text(a.memorise(date: dateHeureDuGeste(fin))),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(DoubleVerificationPage.oublierKey));
        await tester.pumpAndSettle();
        expect(appareil.oublis, 1);
        expect(find.text(a.nonMemorise), findsOneWidget);
        expect(find.byKey(DoubleVerificationPage.oublierKey), findsNothing);
      });
    }

    testWidgets('oublier hors ligne : le dit, la memoire reste', (
      tester,
    ) async {
      final _Appareil appareil = _Appareil(fin: fin)
        ..erreurOubli = const AppareilHorsLigne();
      await _monter(tester, const MfaAVerifier('f1'), appareil: appareil);
      await tester.tap(find.byKey(DoubleVerificationPage.oublierKey));
      await tester.pumpAndSettle();
      expect(find.text(t.commun.etats.horsLigne.phrase), findsOneWidget);
      expect(find.byKey(DoubleVerificationPage.oublierKey), findsOneWidget);
    });
  });

  // R3 : `CAPTURE_DIR=docs/current/captures/E2E/MFA-APPAREIL`, sinon saute.
  group('Capture : MFA-APPAREIL securite', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);
    for (final (String langue, bool ar) in <(String, bool)>[
      ('fr', false),
      ('ar', true),
    ]) {
      for (final double largeur in <double>[390, 1440]) {
        testWidgets('securite memorise $langue $largeur', (tester) async {
          await tester.runAsync(
            () => LocaleSettings.setLocale(ar ? AppLocale.ar : AppLocale.fr),
          );
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await _monter(
            tester,
            const MfaAVerifier('f1'),
            largeur: largeur,
            hauteur: largeur == 390 ? 844 : 900,
            appareil: _Appareil(fin: DateTime(2027, 1, 14, 9, 30)),
            ar: ar,
          );
          await capturerVue(
            tester,
            'securite_appareil_${langue}_${largeur.toInt()}',
          );
        });
      }
    }
  });
}
