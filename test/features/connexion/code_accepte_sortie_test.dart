// L1-SESSION (audit A1, P0-A, 03/12/2026) : un code de connexion accepte par
// le serveur fait quitter l'ecran « Lien envoye » sans attendre un evenement
// du flux d'authentification (qui pouvait ne jamais venir), et le bouton ne
// redevient pas actif : le meme code n'est jamais renvoye.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/auth/service_auth.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/session/source_session.dart';
import 'package:rewayah_academy/features/connexion/connexion_page.dart';
import 'package:rewayah_academy/features/connexion/ordre_entree.dart';
import 'package:rewayah_academy/features/connexion/saisie_code_courriel.dart';

import '../../capture/outil_capture.dart' as capture;
import '../../router/support_routeur.dart';
import '../../support/harnais.dart';

/// Une source dont le flux ne dit plus rien apres son premier etat : c'est ce
/// que vivait l'application quand une erreur avait ferme le flux. Le premier
/// etat d'un nouvel abonnement, lui, dit la session courante.
class _SourceMuette implements SourceSession {
  SessionState courant = const SessionState.deconnecte();
  // Jamais ferme : c est le flux muet qu on simule.
  // ignore: close_sinks
  final StreamController<SessionState> _muet = StreamController<SessionState>();

  @override
  Stream<SessionState> etats() async* {
    yield courant;
    yield* _muet.stream;
  }

  @override
  Future<void> rafraichir() async {}
}

/// Le serveur accepte le code : la session existe desormais dans ce
/// navigateur (et la source le sait), sans qu'aucun evenement ne soit emis.
class _AuthQuiConnecte extends FauxServiceAuth {
  _AuthQuiConnecte(this.source);

  final _SourceMuette source;

  @override
  Future<void> verifierCodeCourriel(String courriel, String code) async {
    await super.verifierCodeCourriel(courriel, code);
    source.courant = sessionActive(AppRole.guardian);
  }
}

Future<void> _jusquAuCode(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey<String>('connexion-courriel')),
    'famille@exemple.com',
  );
  await tester.pump();
  await tester.tap(find.text(t.connexion.envoyerLien));
  await stabiliser(tester);
  await tester.enterText(find.byKey(SaisieCodeCourriel.cleChamp), '123456');
  await tester.pump();
  await tester.ensureVisible(find.byKey(SaisieCodeCourriel.cleBouton));
}

void main() {
  testWidgets('code accepte, flux muet : l\'ecran du code s\'en va', (
    WidgetTester tester,
  ) async {
    final _SourceMuette source = _SourceMuette();
    final _AuthQuiConnecte auth = _AuthQuiConnecte(source);
    final GoRouter routeur = await monterRouteur(
      tester,
      adresseConnexionDemandee,
      source: source,
      auth: auth,
      surcharges: <Override>[
        demoAuthActiveProvider.overrideWithValue(false),
        environnementConnexionProvider.overrideWithValue('production'),
      ],
    );
    expect(lieu(routeur), startsWith('/connexion'));

    await _jusquAuCode(tester);
    await tester.tap(find.byKey(SaisieCodeCourriel.cleBouton));
    await stabiliser(tester);

    expect(auth.codesVerifies, hasLength(1));
    expect(
      lieu(routeur),
      isNot(startsWith('/connexion')),
      reason: 'la session acceptee fait quitter la connexion',
    );
    expect(find.byKey(SaisieCodeCourriel.cleChamp), findsNothing);
  });

  testWidgets('code accepte : un second appui ne renvoie pas le meme code', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1200);
    addTearDown(tester.view.reset);
    final FauxServiceAuth auth = FauxServiceAuth();
    await tester.pumpWidget(
      hote(
        const ConnexionPage(mode: ModeConnexion.connexion),
        surcharges: <Override>[
          serviceAuthProvider.overrideWithValue(auth),
          demoAuthActiveProvider.overrideWithValue(false),
          environnementConnexionProvider.overrideWithValue('production'),
          sansPersonneConnectee(),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await _jusquAuCode(tester);

    await tester.tap(find.byKey(SaisieCodeCourriel.cleBouton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(SaisieCodeCourriel.cleBouton));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(SaisieCodeCourriel.cleChamp));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 100));

    expect(auth.codesVerifies, hasLength(1));
  });

  testWidgets(
    'code accepte sans suite 8 s : la phrase et « Recharger la page »',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 1200);
      addTearDown(tester.view.reset);
      final FauxServiceAuth auth = FauxServiceAuth();
      await tester.pumpWidget(
        hote(
          const ConnexionPage(mode: ModeConnexion.connexion),
          surcharges: <Override>[
            serviceAuthProvider.overrideWithValue(auth),
            demoAuthActiveProvider.overrideWithValue(false),
            environnementConnexionProvider.overrideWithValue('production'),
            // La relecture rend toujours « deconnecte » et aucun evenement
            // n'arrive : l'ecran reste.
            sansPersonneConnectee(),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await _jusquAuCode(tester);
      await tester.tap(find.byKey(SaisieCodeCourriel.cleBouton));
      await tester.pump();
      await tester.pump(const Duration(seconds: 7));
      expect(find.text(t.connexion.code.sansSuite), findsNothing);
      expect(find.byKey(SaisieCodeCourriel.cleRecharger), findsNothing);

      await tester.pump(const Duration(seconds: 2));
      expect(find.text(t.connexion.code.sansSuite), findsOneWidget);
      expect(find.byKey(SaisieCodeCourriel.cleRecharger), findsOneWidget);
      expect(auth.codesVerifies, hasLength(1));
    },
  );

  // R3 : la preuve en image (CAPTURE_DIR, sinon sautee), 390 de large.
  group('captures L1-SESSION', skip: capture.sautSansCapture, () {
    setUpAll(capture.chargerPolicesDuDepot);
    setUp(capture.masquerRubanDebug);

    testWidgets('avant et apres le code accepte', (WidgetTester tester) async {
      final _SourceMuette source = _SourceMuette();
      final _AuthQuiConnecte auth = _AuthQuiConnecte(source);
      final GoRouter routeur = await monterRouteur(
        tester,
        adresseConnexionDemandee,
        source: source,
        auth: auth,
        surcharges: <Override>[
          demoAuthActiveProvider.overrideWithValue(false),
          environnementConnexionProvider.overrideWithValue('production'),
        ],
      );
      await _jusquAuCode(tester);
      await capture.capturerVue(tester, '01_code_saisi_390');
      await tester.tap(find.byKey(SaisieCodeCourriel.cleBouton));
      await stabiliser(tester);
      expect(lieu(routeur), isNot(startsWith('/connexion')));
      await capture.capturerVue(tester, '02_apres_code_accepte_390');
    });
  });
}
