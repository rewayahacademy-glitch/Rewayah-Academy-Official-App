// VIDEO-SOBRE (directeur, 30/11 et 03/12/2026,
// `docs/current/DECISION-VIDEO-SOBRE-2026-11-30.md`) : la vraie page `/salle`
// (`SallePage`, faux moteur, controleur de session de l'application) dit au
// moteur ce qu'elle montre (`reglerSceneVideo`), ecoute la coupure
// automatique de la camera (`coupureCameraChange`) et la dit par une annonce
// discrete ; fermee pendant que l'appel continue, elle pose une scene « salle
// fermee » ; la sortie de la salle remet la scene a l'ordinaire.
//
// Captures (CAPTURE_DIR) : docs/current/captures/E2E/C2-VIDEO-SOBRE/.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_classe/session_persistante.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/video/video_sobre.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle/seance_vivante.dart';
import 'package:rewayah_academy/features/salle/synchro_salle.dart';

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart'
    show FauxMoteurAvecRecitant, FauxMoteurSalle;
import '../../support/salle_chrono.dart';

const Key _cleHote = ValueKey<String>('hote-salle-sobre');
const Key _cleAnnonce = ValueKey<String>('video-sobre-camera-coupee');

ParticipantSalle _qui(String id, String role, {bool local = false}) =>
    ParticipantSalle(
      identite: id,
      nom: '',
      role: role,
      estLocal: local,
      micro: false,
      camera: true,
      parle: false,
      qualite: QualiteLien.bonne,
    );

/// La page de l'enseignant qu'on ferme et qu'on rouvre, dans le meme appel.
class _Salle {
  _Salle(this.moteur, this.ouverte, this.tester);

  final FauxMoteurSalle moteur;
  final ValueNotifier<bool> ouverte;
  final WidgetTester tester;

  ControleurSessionPersistante get controleur =>
      ProviderScope.containerOf(tester.element(find.byKey(_cleHote)))
          .read(controleurSessionProvider);

  Future<void> fermer() async {
    ouverte.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(SallePage), findsNothing);
  }

  /// L'annonce passee, la page fermee, la seance quittee.
  Future<void> fin() async {
    await tester.pump(AppMouvement.annonceGesteMaintien);
    await tester.pump(const Duration(seconds: 1));
    await fermer();
    await controleur.quitter();
    await tester.pump();
  }

  Future<void> rouvrir() async {
    ouverte.value = true;
    await tester.pumpAndSettle();
    expect(find.byType(SallePage), findsOneWidget);
  }
}

Future<_Salle> _monter(
  WidgetTester tester, {
  Size taille = const Size(412, 915),
  bool presenter = true,
  String role = 'teacher',
  FauxMoteurSalle? avec,
}) async {
  fixerVueCapture(tester, taille, 1);
  final FauxMoteurSalle moteur = (avec ?? FauxMoteurSalle())
    ..avecImage.addAll(<String>{'t1', 'e1', 'e2'});
  final bool enseignant = role == 'teacher';
  final ValueNotifier<bool> ouverte = ValueNotifier<bool>(true);
  addTearDown(ouverte.dispose);
  await tester.pumpWidget(
    hoteCapture(
      ValueListenableBuilder<bool>(
        key: _cleHote,
        valueListenable: ouverte,
        builder: (BuildContext _, bool salle, Widget? _) =>
            salle ? const SallePage(seanceId: 's1') : const SizedBox.expand(),
      ),
      surcharges: surchargesSalleChrono(role, moteur, moderer: enseignant),
    ),
  );
  await tester.pumpAndSettle();
  moteur
    ..publier(<ParticipantSalle>[
      _qui('t1', 'teacher', local: enseignant),
      _qui('e1', 'student', local: !enseignant),
      _qui('e2', 'student'),
    ])
    ..publierQualite(QualiteLien.bonne);
  if (presenter) {
    moteur.publierContenu(
      ContenuPresente(
        page: 42,
        sourate: 2,
        verset: 255,
        presentePar: 't1',
        emisLe: DateTime.now(),
      ),
    );
  }
  await tester.pumpAndSettle();
  return _Salle(moteur, ouverte, tester);
}

void main() {
  setUpAll(chargerPolicesDuDepot);

  testWidgets('la page pose sa scene au moteur : sans support, la scene '
      'ordinaire ; un document a l\'ecran, le partage', (
    WidgetTester tester,
  ) async {
    final _Salle salle = await _monter(tester, presenter: false);
    expect(salle.moteur.sceneVideo.partage, isFalse);
    expect(salle.moteur.sceneVideo.salleAffichee, isTrue);

    salle.moteur.publierContenu(
      ContenuPresente(
        page: 42,
        sourate: 2,
        verset: 255,
        presentePar: 't1',
        emisLe: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();
    expect(salle.moteur.sceneVideo.partage, isTrue);
    expect(salle.moteur.sceneVideo.salleAffichee, isTrue);
    // Une scene n'est posee que quand elle change : pas une par dessin.
    final int posees = salle.moteur.scenesVideo.length;
    await tester.pump();
    await tester.pump();
    expect(salle.moteur.scenesVideo.length, posees);
    await salle.fin();
  });

  testWidgets('la camera coupee pendant le partage se dit par une annonce ; '
      'hors de l\'ecran, rien ne se dit', (WidgetTester tester) async {
    final _Salle salle = await _monter(tester);
    expect(find.byKey(_cleAnnonce), findsNothing);

    salle.moteur.direCoupureCamera(RaisonCoupureCamera.horsEcran);
    await tester.pump();
    expect(find.byKey(_cleAnnonce), findsNothing);

    salle.moteur.direCoupureCamera(RaisonCoupureCamera.partage);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(_cleAnnonce), findsOneWidget);
    expect(find.text(t.videoSobre.imageNonEnvoyeeTitre), findsOneWidget);
    expect(find.text(t.videoSobre.imageNonEnvoyeePartage), findsOneWidget);
    await salle.fin();
  });

  testWidgets('la page fermee, l\'appel continue : scene « salle fermee », '
      'partage garde ; rouverte, la salle est de nouveau affichee ; la sortie '
      'remet la scene a l\'ordinaire', (WidgetTester tester) async {
    final _Salle salle = await _monter(tester);
    expect(salle.moteur.sceneVideo.partage, isTrue);

    await salle.fermer();
    expect(salle.moteur.departs, 0, reason: 'l\'appel continue');
    expect(salle.moteur.sceneVideo.salleAffichee, isFalse);
    expect(salle.moteur.sceneVideo.partage, isTrue);
    // Aucun dessin tardif n'ecrase la scene « salle fermee ».
    await tester.pump(const Duration(seconds: 1));
    expect(salle.moteur.sceneVideo.salleAffichee, isFalse);
    // L'ecoute de la coupure est fermee avec la page : rien ne casse.
    salle.moteur.direCoupureCamera(RaisonCoupureCamera.partage);
    await tester.pump();
    expect(tester.takeException(), isNull);

    await salle.rouvrir();
    expect(salle.moteur.sceneVideo.salleAffichee, isTrue);

    await salle.fermer();
    await salle.controleur.quitter();
    await tester.pump();
    expect(salle.moteur.sceneVideo, SceneVideo.ordinaire);
  });

  testWidgets('point 5 : la parole donnee (main levee acceptee) passe de la '
      'synchro de la salle a la scene du moteur', (WidgetTester tester) async {
    final _Salle salle = await _monter(tester, presenter: false);
    expect(salle.moteur.sceneVideo.paroleDonnee, isNull);
    final SynchroSalle? synchro = seanceTenue(salle.controleur, 's1')?.synchro;
    expect(synchro, isNotNull);
    synchro!.diffuserParole(const ParoleSalle(profilId: 'e1', prenom: 'Yusuf'));
    await tester.pumpAndSettle();
    expect(salle.moteur.sceneVideo.paroleDonnee, 'e1');
    // LA politique, sur la scene posee par la page : chez l'enseignant,
    // seul e1 est recu (en haute), e2 ne l'est pas.
    final SceneVideo scene = salle.moteur.sceneVideo;
    QualiteVideoRecue recue(String identite) => qualiteVideoRecue(
      roleLocal: 'teacher',
      roleDistant: 'student',
      identite: identite,
      parole: aLaParole(paroleDonnee: scene.paroleDonnee),
      vignettesSeulement: scene.vignettesSeulement,
    );
    expect(recue('e1'), QualiteVideoRecue.haute);
    expect(recue('e2'), QualiteVideoRecue.aucune);

    synchro.diffuserParole(null);
    await tester.pumpAndSettle();
    expect(salle.moteur.sceneVideo.paroleDonnee, isNull);
    await salle.fin();
  });

  testWidgets('point 5 : le tableau ouvert par l\'enseignant est un partage, '
      'et sa camera se coupe d\'elle-meme', (WidgetTester tester) async {
    final _Salle salle = await _monter(
      tester,
      taille: const Size(1280, 800),
      presenter: false,
    );
    expect(salle.moteur.sceneVideo.partage, isFalse);
    await tester.tap(find.byKey(const ValueKey<String>('bouton-tableau')));
    await tester.pumpAndSettle();
    final SceneVideo scene = salle.moteur.sceneVideo;
    expect(scene.partage, isTrue);
    expect(scene.salleAffichee, isTrue);
    expect(
      coupureCamera(
        roleLocal: 'teacher',
        partage: scene.partage,
        horsEcran: !scene.salleAffichee,
      ),
      RaisonCoupureCamera.partage,
    );
    // Le tableau referme : plus de partage, la camera est rendue.
    await tester.tap(find.byKey(const ValueKey<String>('bouton-tableau')));
    await tester.pumpAndSettle();
    expect(salle.moteur.sceneVideo.partage, isFalse);
    await salle.fin();
  });

  group('captures (C2-VIDEO-SOBRE)', skip: sautSansCapture, () {
    for (final Size taille in const <Size>[
      Size(412, 915),
      Size(1280, 800),
      Size(1440, 900),
    ]) {
      final String nom = '${taille.width.toInt()}x${taille.height.toInt()}';
      testWidgets('document a l\'ecran, image non envoyee : $nom', (
        WidgetTester tester,
      ) async {
        final _Salle salle = await _monter(tester, taille: taille);
        salle.moteur.direCoupureCamera(RaisonCoupureCamera.partage);
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text(t.videoSobre.imageNonEnvoyeePartage), findsOneWidget);
        await capturerVue(tester, 'C2-VIDEO-SOBRE/enseignant_document_$nom');
        await salle.fin();
      });

      testWidgets('vue de l\'eleve, document a l\'ecran : $nom', (
        WidgetTester tester,
      ) async {
        final _Salle salle = await _monter(
          tester,
          taille: taille,
          role: 'student',
        );
        expect(salle.moteur.sceneVideo.partage, isTrue);
        await tester.pump(const Duration(milliseconds: 600));
        await capturerVue(tester, 'C2-VIDEO-SOBRE/eleve_document_$nom');
        await salle.fin();
      });

      testWidgets('recitation : seul le recitant en video : $nom', (
        WidgetTester tester,
      ) async {
        final FauxMoteurAvecRecitant moteur = FauxMoteurAvecRecitant();
        final _Salle salle = await _monter(
          tester,
          taille: taille,
          presenter: false,
          avec: moteur,
        );
        moteur.poserRecitant('e1');
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 600));
        await capturerVue(tester, 'C2-VIDEO-SOBRE/recitation_$nom');
        moteur.poserRecitant(null);
        await salle.fin();
      });

      testWidgets('arabe, image non envoyee pendant le partage : $nom', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
        addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
        final _Salle salle = await _monter(tester, taille: taille);
        salle.moteur.direCoupureCamera(RaisonCoupureCamera.partage);
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text(t.videoSobre.imageNonEnvoyeePartage), findsOneWidget);
        expect(
          Directionality.of(tester.element(find.byKey(_cleAnnonce))),
          TextDirection.rtl,
        );
        await capturerVue(tester, 'C2-VIDEO-SOBRE/annonce_ar_$nom');
        await salle.fin();
      });
    }
  });
}
