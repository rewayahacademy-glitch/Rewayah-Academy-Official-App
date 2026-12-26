// La racine que `main.dart` passe a `runApp` en production.
// 18) et aucun lanceur de demonstration.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/app.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/session/deconnexion.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/session/source_session.dart';
import 'package:rewayah_academy/features/demo/racine_demonstrable.dart';
import 'package:rewayah_academy/racine_reelle.dart';

import 'router/support_routeur.dart';
import 'support/harnais.dart' show FausseSourceSession;

/// Une source de session qui emet plusieurs etats, comme le fait une session
/// expiree suivie d'une autre connexion.
class _SessionQuiChange implements SourceSession {
  final StreamController<SessionState> _flux =
      StreamController<SessionState>.broadcast();

  SessionState _etat = const SessionState.deconnecte();

  void passer(SessionState etat) {
    _etat = etat;
    _flux.add(etat);
  }

  @override
  Stream<SessionState> etats() async* {
    yield _etat;
    yield* _flux.stream;
  }

  @override
  Future<void> rafraichir() async {}
}

SessionState _compte(String profil) => SessionState(
  resolue: true,
  role: AppRole.guardian,
  profileId: profil,
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
);

void main() {
  testWidgets('une session expiree : un autre compte repart de zero, le meme '
      'compte garde sa memoire', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final _SessionQuiChange session = _SessionQuiChange();
    await tester.pumpWidget(
      RacineReelle(surcharges: surchargesRouteur(session)),
    );
    await stabiliser(tester);
    ProviderContainer conteneur() =>
        ProviderScope.containerOf(tester.element(find.byType(RewayahApp)));

    session.passer(_compte('compte-a'));
    await stabiliser(tester);
    final ProviderContainer deA = conteneur();
    expect(deA.read(sessionProvider).profileId, 'compte-a');

    session.passer(const SessionState.deconnecte());
    await stabiliser(tester);
    session.passer(_compte('compte-a'));
    await stabiliser(tester);
    expect(identical(conteneur(), deA), isTrue, reason: 'le meme compte');

    session.passer(const SessionState.deconnecte());
    await stabiliser(tester);
    session.passer(_compte('compte-b'));
    await stabiliser(tester);
    expect(identical(conteneur(), deA), isFalse, reason: 'un autre compte');
    expect(conteneur().read(sessionProvider).profileId, 'compte-b');

    // Une seule remise a zero : la racine neuve ne se renouvelle pas en boucle.
    final ProviderContainer deB = conteneur();
    await stabiliser(tester);
    expect(identical(conteneur(), deB), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'la racine reelle se remet a zero, sans lanceur de demonstration',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        RacineReelle(surcharges: surchargesRouteur(FausseSourceSession())),
      );
      await stabiliser(tester);

      ProviderContainer conteneur() =>
          ProviderScope.containerOf(tester.element(find.byType(RewayahApp)));

      final ProviderContainer avant = conteneur();
      expect(avant.read(lanceurDemoProvider), isNull);
      expect(find.byType(RacineDemonstrable), findsNothing);
      avant.read(avisEphemereProvider.notifier).dire('memoire de la personne');
      await tester.pump();
      expect(find.text('memoire de la personne'), findsOneWidget);

      avant.read(remiseAZeroProvider)();
      await stabiliser(tester);

      final ProviderContainer apres = conteneur();
      expect(identical(avant, apres), isFalse);
      expect(apres.read(avisEphemereProvider), isNull);
      expect(find.text('memoire de la personne'), findsNothing);
    },
  );
}
