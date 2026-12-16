// SALLE-UX-1216 (directeur, 16/12/2026, essai reel au telephone, enseignant) :
//
// 1. Un toucher sur le contenu cache l'ile et la barre meme quand le focus est
//    reste dans les commandes (apres un bouton, une feuille refermee) ; un
//    autre les ramene ; le masquage automatique reste.
// 6. L'entree depuis l'avant-salle rend la camera et le micro de l'essai
//    AVANT de se connecter ; une connexion audio et video qui echoue apres le
//    jeton se dit comme telle, jamais « la demande n'est pas parvenue ».
// 5. Le chrono : voir `test/features/salle_seance/chrono_salle_test.dart`
//    (« avant T0, la barre est la et dit l heure du debut »).
//
// Tout se joue dans la VRAIE `SallePage`.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:rewayah_academy/core/accessibilite/commandes_masquables.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle/essai_materiel.dart';
import 'package:rewayah_academy/features/salle/position_reprise.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/panneau_seance.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';

import '../../capture/outil_capture.dart';
import '../../support/faux_essai.dart';
import '../../support/harnais.dart';
import '../../support/scene_salle.dart';

/// Le moteur qui note si l'essai etait rendu quand l'entree a commence, et
/// qui echoue a la liaison (jeton deja la), comme l'iPhone du 16/12.
class _MoteurEssaiRendu extends FauxMoteurSalle {
  _MoteurEssaiRendu(this.essai);

  final FauxEssaiMateriel essai;
  final List<bool> essaiRenduALEntree = <bool>[];

  @override
  Future<void> rejoindre(AccesSalle acces, {ChoixCamera? camera}) {
    essaiRenduALEntree.add(
      essai.ouvertes.every((FaussesPistesEssai p) => p.fermee),
    );
    return super.rejoindre(acces, camera: camera);
  }
}

/// Le serveur rend la page de la classe (494), comme en production le 16/12.
class _Reprise494 implements PortPositionReprise {
  @override
  Future<int?> pageDeLaClasse(String groupeId) async => 494;

  @override
  Future<int?> pageDeLaSeance(String sessionId) async => 494;

  @override
  Future<void> enregistrer({
    required String sessionId,
    required int page,
  }) async {}
}

const Offset _page = Offset(195, 450);

Future<void> _toucher(WidgetTester tester) async {
  await tester.tapAt(_page);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  group('1. toucher-cacher', () {
    testWidgets('enseignant 390 seul, page : le focus reste dans les '
        'commandes, un toucher les cache quand meme, un autre les ramene', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'teacher', seul: true);
      expect(commandesVisibles(tester), isTrue);
      // Le focus pose dans les commandes (un bouton du dock, une feuille
      // refermee qui le rend) : rien ne le fait sortir d'un toucher.
      Focus.of(tester.element(find.byKey(CommandesMasquables.commandesKey)))
          .requestFocus();
      await tester.pump();
      await _toucher(tester);
      expect(commandesVisibles(tester), isFalse);
      await _toucher(tester);
      expect(commandesVisibles(tester), isTrue);
      // Le masquage automatique reste.
      await tester.pump(AppMouvement.masquageSalle);
      await tester.pump(const Duration(milliseconds: 300));
      expect(commandesVisibles(tester), isFalse);
    });

    testWidgets('enseignant 390 seul : Plus, Reduire, puis le toucher cache '
        'et ramene ; feuille ouverte, il ne cache rien', (
      WidgetTester tester,
    ) async {
      await monterScene(tester, role: 'teacher', seul: true);
      await tester.tap(find.byKey(BarreCommandesTelephone.clePlus));
      await tester.pumpAndSettle();
      expect(find.byKey(TiroirCommandesTelephone.cle), findsOneWidget);
      // Feuille visible : les commandes restent.
      await tester.tapAt(const Offset(195, 120));
      await tester.pump(const Duration(milliseconds: 300));
      expect(commandesVisibles(tester), isTrue);
      if (find.byKey(TiroirCommandesTelephone.cle).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(PanneauSeance.cleReduire).first);
        await tester.pumpAndSettle();
      }
      expect(find.byKey(TiroirCommandesTelephone.cle), findsNothing);
      for (int i = 0; i < 3; i++) {
        await _toucher(tester);
        expect(commandesVisibles(tester), isFalse);
        await _toucher(tester);
        expect(commandesVisibles(tester), isTrue);
      }
    });
  });

  // SALLE-UX-1216, piste du pilote (16/12) : sur le web, le moteur met
  // `accessibleNavigation` a vrai quand ses semantiques s'activent (toucher
  // au centre du placeholder, service d'accessibilite) et ne le remet jamais
  // a faux : l'ile et la barre restaient alors affichees pour toujours.
  group('1 bis. semantiques du web activees en cours de route', () {
    tearDown(() => CommandesMasquables.debugWeb = null);

    testWidgets('web, enseignant 390 seul : le toucher cache et ramene, le '
        'masquage automatique reste ; masquees, aucun bouton n agit, la zone '
        'les ramene', (WidgetTester tester) async {
      CommandesMasquables.debugWeb = true;
      final SemanticsHandle semantiques = tester.ensureSemantics();
      final FauxMoteurSalle moteur = await monterScene(
        tester,
        role: 'teacher',
        seul: true,
      );
      await _toucher(tester);
      expect(commandesVisibles(tester), isFalse);
      await _toucher(tester);
      expect(commandesVisibles(tester), isTrue);
      final Offset micro = tester.getCenter(find.text(t.salle.micro));
      // Les semantiques du moteur s'activent quelques minutes apres.
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await _toucher(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(commandesVisibles(tester), isFalse);
      // Masquees : aucun bouton dans l'arbre d'accessibilite.
      expect(
        find.semantics.byLabel(RegExp('^${t.salle.quitter}')),
        findsNothing,
      );
      // Sur le web, un vrai toucher devient l'action semantique du noeud
      // touche : sur le micro cache, il ramene les commandes sans agir.
      final int microAvant = moteur.microDemande.length;
      tester.binding.renderViews.first.owner!.semanticsOwner!.performActionAt(
        micro,
        SemanticsAction.tap,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(commandesVisibles(tester), isTrue);
      expect(moteur.microDemande.length, microAvant);
      expect(find.semantics.byLabel(RegExp('^${t.salle.quitter}')), findsAny);
      await tester.pump(AppMouvement.masquageSalle);
      await tester.pump(const Duration(milliseconds: 300));
      expect(commandesVisibles(tester), isFalse);
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      semantiques.dispose();
    });

    testWidgets('hors du web, un vrai lecteur d ecran garde les commandes', (
      WidgetTester tester,
    ) async {
      CommandesMasquables.debugWeb = false;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      await monterScene(tester, role: 'teacher', seul: true);
      await _toucher(tester);
      expect(commandesVisibles(tester), isTrue);
      await tester.pump(AppMouvement.masquageSalle);
      await tester.pump(const Duration(milliseconds: 300));
      expect(commandesVisibles(tester), isTrue);
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    });
  });

  // Point 2 (directeur, 16/12) : non reproduit. Le meme chemin, avant
  // (be6713109) et apres #978 (b69e6e8f2), propose la page au rendu ; ce test
  // tient le chemin complet par l'avant-salle.
  group('2. la derniere page a l arrivee', () {
    testWidgets('enseignant 390, avant-salle puis « Rejoindre » : Plus, la '
        'Bibliotheque dit la page ou la classe s est arretee', (
      WidgetTester tester,
    ) async {
      fixerVueCapture(tester, const Size(390, 844), 1);
      final FauxMoteurSalle moteur = FauxMoteurSalle()..avecImage.add('t1');
      await tester.pumpWidget(
        hoteCapture(
          const SallePage(
            seanceId: seanceScene,
            groupeId: 'classe-fictive',
            verifierAvantEntree: true,
          ),
          surcharges: <Override>[
            ...surchargesScene('teacher', moteur),
            portPositionRepriseProvider.overrideWithValue(_Reprise494()),
          ],
        ),
      );
      await tester.pumpAndSettle();
      const Key rejoindre = ValueKey<String>('avant-salle-rejoindre');
      await tester.ensureVisible(find.byKey(rejoindre));
      await tester.tap(find.byKey(rejoindre));
      await tester.pumpAndSettle();
      moteur.publier(classeScene('teacher', seul: true));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(BarreCommandesTelephone.clePlus));
      await tester.pumpAndSettle();
      expect(find.text(t.salle.etagere.reprise(page: 494)), findsOneWidget);
    });
  });

  group('6 ter. la cause dite', () {
    test('seul l echec de la liaison media se dit « audio et video »', () {
      expect(echecDuLienMedia(lk.MediaConnectException()), isTrue);
      expect(echecDuLienMedia(StateError('salle tombee')), isTrue);
      for (final int statut in <int>[401, 403]) {
        expect(
          echecDuLienMedia(
            lk.ConnectException(
              'jeton refuse',
              reason: lk.ConnectionErrorReason.NotAllowed,
              statusCode: statut,
            ),
          ),
          isFalse,
        );
      }
      expect(
        echecDuLienMedia(
          lk.ConnectException(
            'signalisation',
            reason: lk.ConnectionErrorReason.InternalError,
            statusCode: 503,
          ),
        ),
        isFalse,
      );
      expect(
        echecDuLienMedia(const EchecSalle(MotifRefusSalle.reseau)),
        isFalse,
      );
    });
  });

  group('6 bis. une piste qui ne se rend pas', () {
    testWidgets('iOS, eleve 390 : la fermeture de l essai echoue, l entree '
        'part quand meme', (WidgetTester tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        fixerVueCapture(tester, const Size(390, 844), 1);
        final FauxEssaiMateriel essai = FauxEssaiMateriel(
          liste: const <AppareilEssai>[
            AppareilEssai(id: 'cam', libelle: 'camera', camera: true),
            AppareilEssai(id: 'mic', libelle: 'micro', camera: false),
          ],
        )..erreurFermeture = StateError('piste non rendue');
        final _MoteurEssaiRendu moteur = _MoteurEssaiRendu(essai);
        await tester.pumpWidget(
          hoteCapture(
            const SallePage(seanceId: seanceScene, verifierAvantEntree: true),
            surcharges: <Override>[
              ...surchargesScene('student', moteur, essai: essai),
            ],
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        const Key rejoindre = ValueKey<String>('avant-salle-rejoindre');
        await tester.ensureVisible(find.byKey(rejoindre));
        await tester.tap(find.byKey(rejoindre));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(seconds: 1));
        expect(moteur.essaiRenduALEntree, hasLength(1));
        await tester.pumpWidget(const SizedBox());
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });

  group('6. entree depuis l avant-salle', () {
    for (final String role in <String>['student', 'teacher']) {
      testWidgets('$role 390 : l essai est rendu avant la connexion ; une '
          'liaison qui echoue apres le jeton se dit comme telle', (
        WidgetTester tester,
      ) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        try {
          fixerVueCapture(tester, const Size(390, 844), 1);
          final FauxEssaiMateriel essai = FauxEssaiMateriel(
            liste: const <AppareilEssai>[
              AppareilEssai(id: 'cam', libelle: 'camera', camera: true),
              AppareilEssai(id: 'mic', libelle: 'micro', camera: false),
            ],
          );
          final _MoteurEssaiRendu moteur = _MoteurEssaiRendu(essai)
            ..erreurEntree = StateError('liaison media impossible');
          await tester.pumpWidget(
            hoteCapture(
              const SallePage(seanceId: seanceScene, verifierAvantEntree: true),
              surcharges: <Override>[
                ...surchargesScene(role, moteur, essai: essai),
              ],
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(essai.ouvertes, isNotEmpty);
          expect(essai.ouvertes.last.fermee, isFalse);
          const Key rejoindre = ValueKey<String>('avant-salle-rejoindre');
          await tester.ensureVisible(find.byKey(rejoindre));
          await tester.tap(find.byKey(rejoindre));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump(const Duration(seconds: 1));
          expect(moteur.essaiRenduALEntree, <bool>[true]);
          expect(find.text(t.salle.refusLienMedia), findsOneWidget);
          expect(find.text(t.salle.refusReseauDetail), findsNothing);
          await tester.pumpWidget(const SizedBox());
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }
  });
}
