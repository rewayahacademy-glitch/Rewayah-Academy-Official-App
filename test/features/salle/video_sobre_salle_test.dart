// VIDEO-SOBRE (directeur, 30/11 et 03/12/2026,
// `docs/current/DECISION-VIDEO-SOBRE-2026-11-30.md`) : la vraie page `/salle`
// (`SallePage`, faux moteur, controleur de session de l'application) dit au
// moteur ce qu'elle montre (`reglerSceneVideo`), ecoute la coupure
// automatique de la camera (`coupureCameraChange`) et la dit par une annonce
// discrete ; fermee pendant que l'appel continue, elle pose une scene « salle
// fermee » ; la sortie de la salle remet la scene a l'ordinaire.
//
// Captures (CAPTURE_DIR) : docs/current/captures/E2E/C2-VIDEO-SOBRE/.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/accessibilite/age_eleve.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_classe/session_persistante.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/video/video_sobre.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle/seance_vivante.dart';
import 'package:rewayah_academy/features/salle/synchro_salle.dart';
import 'package:rewayah_academy/features/salle_seance/annonce_geste.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';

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

/// Revue finale du 04/12 (point 7) : un faux moteur qui applique LA vraie
/// politique ([PiloteCameraSobre], [qualiteVideoRecue]) a ce que la page lui
/// dit. Les contre-epreuves de la page verifient ce qu'il fait reellement :
/// la sourdine de la camera, la raison dite a l'ecran, les videos recues.
class _MoteurSobre extends FauxMoteurSalle {
  _MoteurSobre({required this.role});

  final String role;
  final PiloteCameraSobre pilote = PiloteCameraSobre();
  final _CameraNotee camera = _CameraNotee();

  /// La qualite recue de chaque participant distant, apres chaque scene.
  final Map<String, QualiteVideoRecue> recues = <String, QualiteVideoRecue>{};

  List<ParticipantSalle> _liste = const <ParticipantSalle>[];

  @override
  void publier(List<ParticipantSalle> liste) {
    _liste = liste;
    _republier();
  }

  void _republier() {
    super.publier(<ParticipantSalle>[
      for (final ParticipantSalle p in _liste)
        p.estLocal
            ? ParticipantSalle(
                identite: p.identite,
                nom: p.nom,
                role: p.role,
                estLocal: true,
                micro: p.micro,
                camera: camera.allumee,
                parle: p.parle,
                qualite: p.qualite,
              )
            : p,
    ]);
    recues
      ..clear()
      ..addAll(<String, QualiteVideoRecue>{
        for (final ParticipantSalle p in _liste)
          if (!p.estLocal)
            p.identite: qualiteVideoRecue(
              roleLocal: role,
              roleDistant: p.role,
              identite: p.identite,
              parole: aLaParole(paroleDonnee: sceneVideo.paroleDonnee),
              vignettesSeulement: sceneVideo.vignettesSeulement,
              horsEcran: !sceneVideo.salleAffichee,
            ),
      });
  }

  void _dire() {
    if (pilote.raison != raisonCoupureCamera) direCoupureCamera(pilote.raison);
  }

  @override
  void reglerSceneVideo(SceneVideo scene) {
    super.reglerSceneVideo(scene);
    unawaited(_appliquer());
  }

  Future<void> _appliquer() async {
    await pilote.appliquer(
      roleLocal: role,
      partage: sceneVideo.partage,
      horsEcran: !sceneVideo.salleAffichee,
      camera: camera,
    );
    _dire();
    _republier();
  }

  /// Le minuteur des 2 minutes a sonne ([PiloteCameraSobre]).
  Future<void> deuxMinutes() async {
    await pilote.arreterCaptureLongue(camera);
    _dire();
  }

  @override
  Future<void> reglerCamera({required bool actif}) async {
    await super.reglerCamera(actif: actif);
    pilote.geste(allumee: actif, partage: sceneVideo.partage);
    await (actif ? camera.reprendre() : camera.eteindre());
    _dire();
    _republier();
  }
}

/// La camera du faux moteur : ce que le SDK a recu, dans l'ordre.
class _CameraNotee implements CameraLocale {
  @override
  bool allumee = true;

  bool capture = true;

  final List<String> journal = <String>[];

  @override
  Future<void> mettreEnSourdine() async {
    journal.add('sourdine');
    allumee = false;
  }

  @override
  Future<void> arreterCapture() async {
    journal.add('arret de la capture');
    capture = false;
  }

  @override
  Future<void> reprendre() async {
    journal.add(capture ? 'sourdine levee' : 'getUserMedia');
    capture = true;
    allumee = true;
  }

  @override
  Future<void> eteindre() async {
    journal.add('eteindre');
    allumee = false;
    capture = false;
  }
}

class _AgeFixe implements PortAgeEleve {
  const _AgeFixe(this.age);

  final AgeEleve age;

  @override
  AgeEleve ageDeLEleve() => age;
}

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
    // Jamais `pumpAndSettle` ici : il avancerait l'horloge au-dela du
    // maintien de l'annonce a dire au retour.
    await _laisser(tester);
    expect(find.byType(SallePage), findsOneWidget);
  }
}

Future<_Salle> _monter(
  WidgetTester tester, {
  Size taille = const Size(412, 915),
  bool presenter = true,
  String role = 'teacher',
  FauxMoteurSalle? avec,
  ThemeMode theme = ThemeMode.light,
  AgeEleve? age,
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
      surcharges: surchargesSalleChrono(
        role,
        moteur,
        moderer: enseignant,
        autres: <Override>[
          if (age != null)
            portAgeEleveProvider.overrideWithValue(_AgeFixe(age)),
        ],
      ),
      themeMode: theme,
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

/// Quelques images, sans avancer l'horloge au-dela du maintien d'une
/// annonce (un `pumpAndSettle` peut la faire passer).
Future<void> _laisser(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  // Image par image : l'entree de l'annonce va au bout (un seul saut de
  // 600 ms la laisserait a son debut).
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Le partage commence apres le montage : l'annonce est fraiche.
Future<void> _partager(WidgetTester tester, FauxMoteurSalle moteur) async {
  moteur.publierContenu(
    ContenuPresente(
      page: 42,
      sourate: 2,
      verset: 255,
      presentePar: 't1',
      emisLe: DateTime.now(),
    ),
  );
  await _laisser(tester);
}

/// Aucun nom de commande n'est coupe (une seule ligne, rien de retenu).
void _aucunNomCoupe(WidgetTester tester) {
  final Finder noms = find.byKey(const ValueKey<String>('nom-commande'));
  expect(noms, findsWidgets);
  for (final Element e in noms.evaluate()) {
    final Iterable<RenderParagraph> textes = <RenderParagraph>[
      if (e.renderObject is RenderParagraph) e.renderObject! as RenderParagraph,
      ...find
          .descendant(
            of: find.byWidget(e.widget),
            matching: find.byType(RichText),
          )
          .evaluate()
          .map((Element r) => r.renderObject! as RenderParagraph),
    ];
    for (final RenderParagraph r in textes) {
      expect(r.didExceedMaxLines, isFalse, reason: 'nom coupe');
    }
  }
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
    final _MoteurSobre moteur = _MoteurSobre(role: 'teacher');
    final _Salle salle = await _monter(tester, presenter: false, avec: moteur);
    expect(salle.moteur.sceneVideo.paroleDonnee, isNull);
    // Contre-epreuve d'abord : sans parole, les deux eleves sont recus en
    // basse.
    expect(moteur.recues['e1'], QualiteVideoRecue.basse);
    expect(moteur.recues['e2'], QualiteVideoRecue.basse);
    final SynchroSalle? synchro = seanceTenue(salle.controleur, 's1')?.synchro;
    expect(synchro, isNotNull);
    synchro!.diffuserParole(const ParoleSalle(profilId: 'e1', prenom: 'Yusuf'));
    await tester.pumpAndSettle();
    expect(salle.moteur.sceneVideo.paroleDonnee, 'e1');
    // Ce que le moteur fait de la scene posee par la page : seul e1 est
    // recu (en haute), e2 ne l'est plus.
    expect(moteur.recues['e1'], QualiteVideoRecue.haute);
    expect(moteur.recues['e2'], QualiteVideoRecue.aucune);
    expect(
      moteur.camera.journal,
      isEmpty,
      reason: 'la camera n\'est pas touchee',
    );

    synchro.diffuserParole(null);
    await tester.pumpAndSettle();
    expect(salle.moteur.sceneVideo.paroleDonnee, isNull);
    expect(moteur.recues['e2'], QualiteVideoRecue.basse);
    await salle.fin();
  });

  testWidgets('point 5 : le tableau ouvert par l\'enseignant est un partage, '
      'et sa camera se coupe d\'elle-meme', (WidgetTester tester) async {
    final _MoteurSobre moteur = _MoteurSobre(role: 'teacher');
    final _Salle salle = await _monter(
      tester,
      taille: const Size(1280, 800),
      presenter: false,
      avec: moteur,
    );
    expect(salle.moteur.sceneVideo.partage, isFalse);
    // Contre-epreuve : sans tableau, rien n'est coupe ni dit.
    expect(moteur.camera.journal, isEmpty);
    expect(find.byKey(_cleAnnonce), findsNothing);
    expect(find.text(t.videoSobre.imageNonEnvoyee), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('bouton-tableau')));
    await _laisser(tester);
    expect(salle.moteur.sceneVideo.partage, isTrue);
    // Ce que le moteur a fait : sourdine (capture gardee), raison dite,
    // annonce et commande « Image non envoyee ».
    expect(moteur.camera.journal, <String>['sourdine']);
    expect(moteur.camera.capture, isTrue);
    expect(moteur.raisonCoupureCamera, RaisonCoupureCamera.partage);
    expect(find.byKey(_cleAnnonce), findsOneWidget);
    expect(find.text(t.videoSobre.imageNonEnvoyee), findsOneWidget);
    // Le tableau referme : plus de partage, la camera est rendue sans
    // getUserMedia.
    await tester.tap(find.byKey(const ValueKey<String>('bouton-tableau')));
    await _laisser(tester);
    expect(salle.moteur.sceneVideo.partage, isFalse);
    expect(moteur.camera.journal, <String>['sourdine', 'sourdine levee']);
    expect(moteur.raisonCoupureCamera, isNull);
    expect(find.text(t.videoSobre.imageNonEnvoyee), findsNothing);
    await salle.fin();
  });

  for (final Size taille in const <Size>[Size(1280, 800), Size(1440, 900)]) {
    testWidgets('revue finale, point 2 : la commande nommee de l\'ordinateur '
        'dit « Image non envoyee » pendant la coupure (${taille.width})', (
      WidgetTester tester,
    ) async {
      final _MoteurSobre moteur = _MoteurSobre(role: 'teacher');
      final _Salle salle = await _monter(tester, taille: taille, avec: moteur);
      expect(moteur.camera.journal, <String>['sourdine']);
      expect(find.text(t.videoSobre.imageNonEnvoyee), findsOneWidget);
      expect(find.text(t.salle.camera), findsNothing);
      await salle.fin();
    });

    testWidgets('revue finale, point 2, contre-epreuve : eteinte par la '
        'personne, la commande dit « Camera » (${taille.width})', (
      WidgetTester tester,
    ) async {
      final _MoteurSobre moteur = _MoteurSobre(role: 'teacher');
      final _Salle salle = await _monter(
        tester,
        taille: taille,
        presenter: false,
        avec: moteur,
      );
      await moteur.reglerCamera(actif: false);
      await tester.pumpAndSettle();
      expect(moteur.raisonCoupureCamera, isNull);
      expect(find.text(t.videoSobre.imageNonEnvoyee), findsNothing);
      expect(find.text(t.salle.camera), findsOneWidget);
      await salle.fin();
    });
  }

  Future<void> montrerCommandes(WidgetTester tester, Size taille) async {
    await tester.tapAt(Offset(taille.width / 2, taille.height / 2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  for (final Size taille in const <Size>[
    Size(390, 844),
    Size(412, 915),
    Size(768, 1024),
  ]) {
    testWidgets('arbitrage du 04/12, barre sous 840 (${taille.width}) : '
        'pendant la coupure, la barre garde ses noms, la case dit « Camera » '
        'avec l\'icone barree, aucun nom coupe ; le lecteur d\'ecran dit '
        '« Envoyer de nouveau votre image »', (WidgetTester tester) async {
      final SemanticsHandle semantique = tester.ensureSemantics();
      final _MoteurSobre moteur = _MoteurSobre(role: 'teacher');
      final _Salle salle = await _monter(tester, taille: taille, avec: moteur);
      expect(moteur.camera.journal, <String>['sourdine']);
      await montrerCommandes(tester, taille);
      expect(find.text(t.salle.micro), findsOneWidget);
      expect(find.text(t.salle.camera), findsOneWidget);
      expect(find.text(t.videoSobre.imageNonEnvoyee), findsNothing);
      _aucunNomCoupe(tester);
      expect(
        find.bySemanticsLabel(RegExp(RegExp.escape(t.videoSobre.envoyerImage))),
        findsOneWidget,
      );
      await salle.fin();
      semantique.dispose();
    });

    testWidgets('arbitrage du 04/12, barre sous 840, contre-epreuve '
        '(${taille.width}) : eteinte par la personne, la meme barre, les '
        'memes noms, et le lecteur d\'ecran dit « Ouvrir la camera »', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantique = tester.ensureSemantics();
      final _MoteurSobre moteur = _MoteurSobre(role: 'teacher');
      final _Salle salle = await _monter(
        tester,
        taille: taille,
        presenter: false,
        avec: moteur,
      );
      await moteur.reglerCamera(actif: false);
      await tester.pumpAndSettle();
      await montrerCommandes(tester, taille);
      expect(find.text(t.salle.micro), findsOneWidget);
      expect(find.text(t.salle.camera), findsOneWidget);
      _aucunNomCoupe(tester);
      expect(
        find.bySemanticsLabel(RegExp(RegExp.escape(t.videoSobre.envoyerImage))),
        findsNothing,
      );
      await salle.fin();
      semantique.dispose();
    });
  }

  for (final Size taille in const <Size>[Size(390, 844), Size(412, 915)]) {
    testWidgets('arbitrage du 04/12, annonce et capsule (${taille.width}) : '
        'l\'annonce « image non envoyee » est entiere, sous la capsule de '
        'l\'enseignant, sans la recouvrir ; la capsule ne bouge pas', (
      WidgetTester tester,
    ) async {
      final _MoteurSobre moteur = _MoteurSobre(role: 'teacher');
      final _Salle salle = await _monter(
        tester,
        taille: taille,
        presenter: false,
        avec: moteur,
      );
      final Finder capsule = find.byKey(CapsuleVideoTelephone.cle);
      await _partager(tester, moteur);
      expect(capsule, findsOneWidget);
      final Rect avant = tester.getRect(capsule);
      final Rect annonce = tester.getRect(find.byKey(CoucheAnnonceGeste.cle));
      final Rect lacapsule = tester.getRect(capsule);
      expect(lacapsule, avant, reason: 'la capsule ne bouge pas');
      expect(annonce.overlaps(lacapsule), isFalse);
      expect(annonce.top, greaterThanOrEqualTo(lacapsule.bottom));
      expect(annonce.bottom, lessThanOrEqualTo(taille.height));
      expect(find.text(t.videoSobre.imageNonEnvoyeePartage), findsOneWidget);
      await salle.fin();
    });

    testWidgets('arbitrage du 04/12, annonce et capsule, contre-epreuve '
        '(${taille.width}) : sans capsule (l\'eleve), l\'annonce reste en '
        'tete, a sa place ordinaire', (WidgetTester tester) async {
      final _MoteurSobre moteur = _MoteurSobre(role: 'student');
      final _Salle salle = await _monter(
        tester,
        taille: taille,
        role: 'student',
        presenter: false,
        avec: moteur,
      );
      await salle.fermer();
      await moteur.deuxMinutes();
      await salle.rouvrir();
      await _laisser(tester);
      expect(find.byKey(CapsuleVideoTelephone.cle), findsNothing);
      final Rect annonce = tester.getRect(find.byKey(CoucheAnnonceGeste.cle));
      expect(annonce.top, AppSpacing.lg);
      await salle.fin();
    });
  }

  testWidgets('revue finale, point 1 : apres l\'arret des 2 minutes, la fin '
      'du partage ne rouvre rien ; l\'annonce dit de toucher Camera, et le '
      'bouton la rouvre', (WidgetTester tester) async {
    final _MoteurSobre moteur = _MoteurSobre(role: 'teacher');
    final _Salle salle = await _monter(
      tester,
      taille: const Size(1280, 800),
      presenter: false,
      avec: moteur,
    );
    await tester.tap(find.byKey(const ValueKey<String>('bouton-tableau')));
    await _laisser(tester);
    await moteur.deuxMinutes();
    await tester.pump(AppMouvement.annonceGesteMaintien);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey<String>('bouton-tableau')));
    await _laisser(tester);
    expect(moteur.camera.journal, <String>['sourdine', 'arret de la capture']);
    expect(moteur.raisonCoupureCamera, RaisonCoupureCamera.aRallumer);
    expect(find.text(t.videoSobre.imageARenvoyerTitre), findsOneWidget);
    expect(find.text(t.videoSobre.imageARenvoyer), findsOneWidget);
    expect(find.text(t.videoSobre.imageNonEnvoyee), findsOneWidget);
    // Le geste : Camera.
    await moteur.reglerCamera(actif: true);
    await tester.pumpAndSettle();
    expect(moteur.camera.journal.last, 'getUserMedia');
    expect(moteur.raisonCoupureCamera, isNull);
    expect(find.text(t.videoSobre.imageNonEnvoyee), findsNothing);
    await salle.fin();
  });

  testWidgets('revue finale, point 1, contre-epreuve : sans arret (moins de '
      '2 minutes), la fin du partage rend l\'image sans annonce', (
    WidgetTester tester,
  ) async {
    final _MoteurSobre moteur = _MoteurSobre(role: 'teacher');
    final _Salle salle = await _monter(
      tester,
      taille: const Size(1280, 800),
      presenter: false,
      avec: moteur,
    );
    await tester.tap(find.byKey(const ValueKey<String>('bouton-tableau')));
    await _laisser(tester);
    await tester.pump(AppMouvement.annonceGesteMaintien);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey<String>('bouton-tableau')));
    await _laisser(tester);
    expect(moteur.camera.journal, <String>['sourdine', 'sourdine levee']);
    expect(find.text(t.videoSobre.imageARenvoyerTitre), findsNothing);
    await salle.fin();
  });

  testWidgets('revue finale, point 1 : chez un eleve mineur, de retour sur '
      'la page apres 2 minutes, l\'annonce le tutoie', (
    WidgetTester tester,
  ) async {
    final _MoteurSobre moteur = _MoteurSobre(role: 'student');
    final _Salle salle = await _monter(
      tester,
      role: 'student',
      avec: moteur,
      age: AgeEleve.mineur,
    );
    await salle.fermer();
    expect(moteur.camera.journal, <String>['sourdine']);
    await moteur.deuxMinutes();
    await salle.rouvrir();
    expect(moteur.camera.journal, <String>['sourdine', 'arret de la capture']);
    expect(moteur.raisonCoupureCamera, RaisonCoupureCamera.aRallumer);
    expect(find.text(t.videoSobre.imageARenvoyerTitreTutoie), findsOneWidget);
    expect(find.text(t.videoSobre.imageARenvoyerTutoie), findsOneWidget);
    await salle.fin();
  });

  group('captures (C2-VIDEO-SOBRE)', skip: sautSansCapture, () {
    for (final Size taille in const <Size>[
      Size(390, 844),
      Size(412, 915),
      Size(1280, 800),
      Size(1440, 900),
    ]) {
      final String nom = '${taille.width.toInt()}x${taille.height.toInt()}';
      final bool telephone = taille.width < 840;

      /// Sur ordinateur, la colonne nommee dit l'image non envoyee ; sous
      /// 840 points, la case garde « Camera » (arbitrage du 04/12).
      void commandeDitImage() {
        if (telephone) return;
        expect(find.text(t.videoSobre.imageNonEnvoyee), findsOneWidget);
      }

      Future<void> partager(WidgetTester tester, FauxMoteurSalle moteur) =>
          _partager(tester, moteur);

      for (final ThemeMode theme in const <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        final String suffixe = theme == ThemeMode.dark ? '_sombre' : '';
        testWidgets('document a l\'ecran, image non envoyee$suffixe : $nom', (
          WidgetTester tester,
        ) async {
          final _MoteurSobre moteur = _MoteurSobre(role: 'teacher');
          final _Salle salle = await _monter(
            tester,
            taille: taille,
            presenter: false,
            avec: moteur,
            theme: theme,
          );
          await partager(tester, moteur);
          expect(moteur.camera.allumee, isFalse, reason: 'etat possible');
          expect(
            find.text(t.videoSobre.imageNonEnvoyeePartage),
            findsOneWidget,
          );
          commandeDitImage();
          await capturerVue(
            tester,
            'C2-VIDEO-SOBRE/enseignant_document${suffixe}_$nom',
          );
          await salle.fin();
        });
      }

      testWidgets('arabe, image non envoyee pendant le partage : $nom', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
        addTearDown(() => LocaleSettings.setLocale(AppLocale.fr));
        final _MoteurSobre moteur = _MoteurSobre(role: 'teacher');
        final _Salle salle = await _monter(
          tester,
          taille: taille,
          presenter: false,
          avec: moteur,
        );
        await partager(tester, moteur);
        expect(moteur.camera.allumee, isFalse, reason: 'etat possible');
        expect(find.text(t.videoSobre.imageNonEnvoyeePartage), findsOneWidget);
        commandeDitImage();
        expect(
          Directionality.of(tester.element(find.byKey(_cleAnnonce))),
          TextDirection.rtl,
        );
        await capturerVue(tester, 'C2-VIDEO-SOBRE/annonce_ar_$nom');
        await salle.fin();
      });

      testWidgets('apres 2 minutes, de retour sur la page : $nom', (
        WidgetTester tester,
      ) async {
        final _MoteurSobre moteur = _MoteurSobre(role: 'teacher');
        final _Salle salle = await _monter(
          tester,
          taille: taille,
          presenter: false,
          avec: moteur,
        );
        await salle.fermer();
        await moteur.deuxMinutes();
        await salle.rouvrir();
        expect(moteur.camera.capture, isFalse);
        commandeDitImage();
        expect(find.text(t.videoSobre.imageARenvoyer), findsOneWidget);
        await capturerVue(tester, 'C2-VIDEO-SOBRE/image_a_renvoyer_$nom');
        await salle.fin();
      });

      if (telephone) {
        testWidgets('barre de l\'enseignant pendant la coupure : $nom', (
          WidgetTester tester,
        ) async {
          final _MoteurSobre moteur = _MoteurSobre(role: 'teacher');
          final _Salle salle = await _monter(
            tester,
            taille: taille,
            presenter: false,
            avec: moteur,
          );
          await partager(tester, moteur);
          await tester.pump(AppMouvement.annonceGesteMaintien);
          await tester.pump(const Duration(seconds: 1));
          await tester.tapAt(Offset(taille.width / 2, taille.height / 2));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(moteur.camera.allumee, isFalse);
          await capturerVue(
            tester,
            'C2-VIDEO-SOBRE/enseignant_barre_coupure_$nom',
          );
          await salle.fin();
        });
      }

      testWidgets('eleve mineur, tutoiement, apres 2 minutes : $nom', (
        WidgetTester tester,
      ) async {
        final _MoteurSobre moteur = _MoteurSobre(role: 'student');
        final _Salle salle = await _monter(
          tester,
          taille: taille,
          role: 'student',
          avec: moteur,
          age: AgeEleve.mineur,
        );
        await salle.fermer();
        await moteur.deuxMinutes();
        await salle.rouvrir();
        expect(find.text(t.videoSobre.imageARenvoyerTutoie), findsOneWidget);
        await capturerVue(
          tester,
          'C2-VIDEO-SOBRE/eleve_tutoiement_a_renvoyer_$nom',
        );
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
    }
  });
}
