// Demarrage et connexion. C6-CHARGEMENT (directeur, 03/12/2026) : le
// demarrage montre Praxis devant la porte (la scene pleine, la meme que
// l'ouverture HTML), plus le logo seul du lot ouverture rapide (29/10/2026) ;
// la connexion qui suit joue sa porte une fois ; mouvement reduit : fondus
// seuls ; a 8 s, le message au-dessus de la phrase du bas.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/etats_routeur.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/vivant/entree/scene_pleine.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/core/widgets/offline_banner.dart';
import 'package:rewayah_academy/core/widgets/porte_lumiere.dart';
import 'package:rewayah_academy/features/connexion/coquille_entree.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';

/// Une session deja lue active.
class _SessionActive extends SessionControleur {
  @override
  SessionState build() => const SessionState(
    resolue: true,
    role: AppRole.guardian,
    profileId: 'test',
    accountStatus: AccountStatus.active,
    lectureProfil: LectureProfil.presente,
  );
}

List<Override> _surcharges({bool active = false, bool horsLigne = false}) =>
    <Override>[
      serviceReseauProvider.overrideWithValue(
        FauxServiceReseau(horsLigneRendu: horsLigne),
      ),
      sourceSessionProvider.overrideWithValue(FausseSourceSession()),
      if (active) sessionProvider.overrideWith(_SessionActive.new),
    ];

final Widget _connexion = CoquilleEntree(
  formulaire: (bool _) => const SizedBox.shrink(),
);

/// Le symbole qui se dessine : un `ClipRect` a decoupe, sous la porte.
Finder _symboleQuiSeDessine() => find.descendant(
  of: find.byType(PorteLumiere),
  matching: find.byWidgetPredicate(
    (Widget w) => w is ClipRect && w.clipper != null,
  ),
);

/// Apres le fondu du logo (180 ms), seule la porte peut encore bouger.
const Duration _apresLogo = Duration(milliseconds: 200);

void main() {
  testWidgets('demarrage : Praxis devant la porte, sans la porte du logo', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      hoteCapture(const EcranDemarrage(), surcharges: _surcharges()),
    );
    await tester.pump();
    expect(find.byType(PorteLumiere), findsNothing);
    expect(find.byKey(EcranDemarrage.cleScene), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('scene-pleine-praxis')),
      findsOneWidget,
    );
    expect(find.text(t.chargementPraxis.titre), findsOneWidget);
  });

  testWidgets('session deja active : toujours la scene de Praxis', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      hoteCapture(
        const EcranDemarrage(),
        surcharges: _surcharges(active: true),
      ),
    );
    await tester.pump();
    expect(find.byType(PorteLumiere), findsNothing);
    expect(find.byKey(EcranDemarrage.cleScene), findsOneWidget);
  });

  testWidgets('connexion apres le demarrage : la porte joue une fois', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<bool> connexion = ValueNotifier<bool>(false);
    addTearDown(connexion.dispose);
    await tester.pumpWidget(
      hoteCapture(
        ValueListenableBuilder<bool>(
          valueListenable: connexion,
          builder: (BuildContext _, bool c, Widget? _) =>
              c ? _connexion : const EcranDemarrage(),
        ),
        surcharges: _surcharges(),
      ),
    );
    await tester.pump();
    connexion.value = true;
    await tester.pump();
    await tester.pump(_apresLogo);
    expect(find.byType(PorteLumiere), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(AppMouvement.entreeIllustration);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse, reason: 'jamais de boucle');
  });

  testWidgets('arrivee directe sur la connexion : la porte joue une fois', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(hoteCapture(_connexion, surcharges: _surcharges()));
    await tester.pump(_apresLogo);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(AppMouvement.entreeIllustration);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('connexion, mouvement reduit : fondus seuls', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(hoteCapture(_connexion, surcharges: _surcharges()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_symboleQuiSeDessine(), findsNothing);
    await tester.pump(AppMouvement.entreeIllustration);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('connexion sans mouvement reduit : le symbole se dessine', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(hoteCapture(_connexion, surcharges: _surcharges()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_symboleQuiSeDessine(), findsOneWidget);
    await tester.pump(AppMouvement.entreeIllustration);
  });

  testWidgets('a 8 s, une seule phrase (le pied) et « Recharger » dessous, '
      'comme l ouverture HTML, qui restent ; la connexion n est pas accusee', (
    WidgetTester tester,
  ) async {
    int recharges = 0;
    await tester.pumpWidget(
      hoteCapture(
        EcranDemarrage(recharger: () => recharges++),
        surcharges: _surcharges(),
      ),
    );
    await tester.pump(AppDelais.chargementProlonge);
    await tester.pump();
    final Finder relancer = find.byKey(EcranDemarrage.cleRelancer);
    final Finder titre = find.byKey(
      const ValueKey<String>('scene-pleine-titre'),
    );
    expect(relancer, findsOneWidget);
    expect(find.byType(EtatSysteme), findsNothing);
    expect(find.text(t.chargementPraxis.lent), findsOneWidget);
    expect(find.text(t.commun.etats.chargementProlonge.titre), findsNothing);
    expect(find.text(t.commun.etats.horsLigne.titre), findsNothing);
    expect(find.text(t.chargementPraxis.recharger), findsOneWidget);
    // La phrase, puis 16 points, puis « Recharger » (.ouverture-lent).
    expect(
      tester.getRect(relancer).top - tester.getRect(titre).bottom,
      closeTo(16, 0.5),
    );
    await tester.pump(const Duration(seconds: 6));
    expect(relancer, findsOneWidget);
    await tester.tap(relancer);
    await tester.pump();
    expect(recharges, 1);
  });

  testWidgets('a 8 s hors ligne : le pied dit « Vous etes hors ligne », '
      'seule phrase', (WidgetTester tester) async {
    await tester.pumpWidget(
      hoteCapture(
        const EcranDemarrage(),
        surcharges: _surcharges(horsLigne: true),
      ),
    );
    await tester.pump(AppDelais.chargementProlonge);
    await tester.pump();
    expect(find.text(t.commun.etats.horsLigne.titre), findsOneWidget);
    expect(find.text(t.chargementPraxis.lent), findsNothing);
    expect(find.byKey(EcranDemarrage.cleRelancer), findsOneWidget);
    // Une seule phrase : pas de bandeau hors ligne de l'application en plus.
    expect(find.byType(OfflineBanner), findsNothing);
    // Praxis se tait : aucune parole, jamais sa phrase d attente hors ligne.
    final ScenePleinePraxisState scene = tester.state(
      find.byType(ScenePleinePraxis),
    );
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(scene.regie.th.parole, isNull);
    }
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a 8 s en ligne : Praxis dit sa phrase d attente', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      hoteCapture(const EcranDemarrage(), surcharges: _surcharges()),
    );
    await tester.pump(AppDelais.chargementProlonge);
    final ScenePleinePraxisState scene = tester.state(
      find.byType(ScenePleinePraxis),
    );
    bool parle = false;
    for (int i = 0; i < 30 && !parle; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      parle = scene.regie.th.parole != null;
    }
    expect(parle, isTrue);
    await tester.pump(const Duration(seconds: 6));
  });
}
