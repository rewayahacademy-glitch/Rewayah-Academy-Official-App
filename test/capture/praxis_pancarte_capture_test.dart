// PRAXIS-PANCARTE (directeur, 11/12/2026) : captures de preuve de Praxis et
// de sa pancarte dans la vraie salle (`SallePage`, faux moteur du harnais,
// donnees de demonstration : un aplat a la place de la camera, jamais une
// vraie personne), seul dans la salle, pour l'eleve et l'enseignant, a 390 et
// a 1280, en clair et en sombre, en francais et en arabe. Puis les images
// successives du mouvement (levee, balancement, arrivee de l'enseignant qui
// fait baisser la pancarte ; retournement quand la phrase change), assemblees
// en GIF (Pillow : les PNG de `gif/` en ordre, 48 ms par image), puis le
// dossier `gif/` est retire.
//
// CAPTURE_DIR=$PWD/docs/current/captures/E2E/PRAXIS-PANCARTE \
//   flutter test test/capture/praxis_pancarte_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/vivant/entree/praxis_pancarte.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';

import '../support/harnais.dart';
import '../teaching_core/e/faux/faux_classe.dart';
import 'outil_capture.dart';

AccesSalle _acces(String role) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: role,
  capacites: CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: true,
    peutPublierDonnees: role == 'teacher',
    peutRecevoir: true,
    invisible: false,
  ),
  expireLe: DateTime.now().add(const Duration(minutes: 10)),
);

ParticipantSalle _enseignant({required bool local}) => ParticipantSalle(
  identite: 't1',
  nom: 'Omar',
  role: 'teacher',
  estLocal: local,
  micro: true,
  camera: true,
  parle: false,
  qualite: QualiteLien.bonne,
);

const ParticipantSalle _eleve = ParticipantSalle(
  identite: 'e0',
  nom: 'Yasmine',
  role: 'student',
  estLocal: true,
  micro: true,
  camera: true,
  parle: false,
  qualite: QualiteLien.bonne,
);

/// Monte la salle, seul dedans ; rend le faux moteur.
Future<FauxMoteurSalle> _seul(
  WidgetTester tester, {
  required String role,
  required Size taille,
  ThemeMode theme = ThemeMode.light,
}) async {
  fixerVueCapture(tester, taille, taille.width < 600 ? 2 : 1);
  final bool enseignant = role == 'teacher';
  final FauxMoteurSalle moteur = FauxMoteurSalle()
    ..avecImage.addAll(<String>['t1', 'e0']);
  await tester.pumpWidget(
    hoteCapture(
      const SallePage(seanceId: 's1'),
      surcharges: <Override>[
        sourceSessionProvider.overrideWithValue(
          FausseSourceSession(
            SessionState(
              resolue: true,
              role: enseignant ? AppRole.teacher : AppRole.student,
              profileId: enseignant ? 't1' : 'e0',
              accountStatus: AccountStatus.active,
              lectureProfil: LectureProfil.presente,
            ),
          ),
        ),
        servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
        serviceVideoProvider.overrideWithValue(
          FauxServiceVideo(acces0: _acces(role)),
        ),
        moteurSalleProvider.overrideWithValue(moteur),
        servicePresenceProvider.overrideWithValue(FauxServicePresence()),
        portAnnonceObservationEnfantProvider.overrideWithValue(
          FauxAnnonceObservationEnfant(observe: false),
        ),
        portAnnonceObservationProvider.overrideWithValue(
          FauxAnnonceObservation(lignes: const <AnnonceObservation>[]),
        ),
      ],
      themeMode: theme,
    ),
  );
  await tester.pumpAndSettle();
  moteur.publier(<ParticipantSalle>[
    if (enseignant) _enseignant(local: true) else _eleve,
  ]);
  await tester.pumpAndSettle();
  expect(find.byType(PraxisPancarte), findsOneWidget);
  expect(tester.takeException(), isNull);
  return moteur;
}

/// Une image toutes les [pas] pendant [duree], numerotees a partir de [n].
Future<int> _images(
  WidgetTester tester,
  String prefixe,
  int n,
  Duration duree, {
  Duration pas = const Duration(milliseconds: 48),
}) async {
  int i = n;
  for (int t = 0; t < duree.inMilliseconds; t += pas.inMilliseconds) {
    // L'horloge de Praxis avance par images de 16 ms au plus (comme sur un
    // appareil) : on pompe image par image.
    for (int k = 0; k < pas.inMilliseconds ~/ 16; k++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await capturer(tester, '$prefixe-${i.toString().padLeft(3, '0')}');
    i++;
  }
  return i;
}

void main() {
  group('Capture : PRAXIS-PANCARTE', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    tearDown(() {
      LocaleSettings.setLocaleSync(AppLocale.fr);
      PraxisPancarte.boucle = false;
    });

    for (final (String role, String nomRole) in const <(String, String)>[
      ('student', 'eleve'),
      ('teacher', 'enseignant'),
    ]) {
      for (final (AppLocale langue, String nomLangue)
          in const <(AppLocale, String)>[
            (AppLocale.fr, 'fr'),
            (AppLocale.ar, 'ar'),
          ]) {
        for (final Size taille in const <Size>[
          Size(390, 844),
          Size(1280, 800),
        ]) {
          for (final (ThemeMode theme, String nomTheme)
              in const <(ThemeMode, String)>[
                (ThemeMode.light, 'clair'),
                (ThemeMode.dark, 'sombre'),
              ]) {
            final String nom =
                '${taille.width.toInt()}-$nomRole-$nomTheme-$nomLangue';
            testWidgets(nom, (WidgetTester tester) async {
              await tester.runAsync(() => LocaleSettings.setLocale(langue));
              await _seul(tester, role: role, taille: taille, theme: theme);
              debugPrint('PNG ${await capturer(tester, nom)}');
            });
          }
        }
      }
    }

    testWidgets('mouvement : levee, balancement, puis l enseignant arrive', (
      WidgetTester tester,
    ) async {
      fixerVueCapture(tester, const Size(390, 844), 1);
      // La salle se monte (boucle coupee : pumpAndSettle), l'enseignant est
      // la ; puis il sort : l'eleve est seul, Praxis apparait et leve la
      // pancarte, la balance ; l'enseignant revient : il la baisse.
      final FauxMoteurSalle moteur = await _seulSansAttendre(tester);
      moteur.publier(<ParticipantSalle>[_enseignant(local: false), _eleve]);
      await tester.pumpAndSettle();
      PraxisPancarte.boucle = true;
      moteur.publier(const <ParticipantSalle>[_eleve]);
      int n = await _images(
        tester,
        'gif/salle',
        0,
        AppMouvement.leveePancarte + AppMouvement.balancementPancarte,
      );
      moteur.publier(<ParticipantSalle>[_enseignant(local: false), _eleve]);
      n = await _images(
        tester,
        'gif/salle',
        n,
        AppMouvement.baissePancarte + const Duration(milliseconds: 320),
      );
      debugPrint('IMAGES $n');
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('mouvement : la phrase change, il retourne la pancarte', (
      WidgetTester tester,
    ) async {
      PraxisPancarte.boucle = true;
      fixerVueCapture(tester, const Size(390, 520), 1);
      final ValueNotifier<String> phrase = ValueNotifier<String>(
        'Vous êtes le premier arrivé.',
      );
      await tester.pumpWidget(
        hoteCapture(
          Scaffold(
            body: Center(
              child: ValueListenableBuilder<String>(
                valueListenable: phrase,
                builder: (BuildContext context, String p, Widget? _) =>
                    PraxisPancarte(phrase: p),
              ),
            ),
          ),
        ),
      );
      int n = await _images(
        tester,
        'gif/tour',
        0,
        AppMouvement.leveePancarte + const Duration(milliseconds: 1200),
      );
      phrase.value = 'Votre enseignant arrive bientôt.';
      n = await _images(
        tester,
        'gif/tour',
        n,
        AppMouvement.retournementPancarte + const Duration(milliseconds: 1200),
      );
      debugPrint('IMAGES $n');
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}

/// La salle de l'eleve montee, personne encore dans la salle (la scene de
/// connexion), sans attendre Praxis.
Future<FauxMoteurSalle> _seulSansAttendre(WidgetTester tester) async {
  final FauxMoteurSalle moteur = FauxMoteurSalle()
    ..avecImage.addAll(<String>['t1', 'e0']);
  await tester.pumpWidget(
    hoteCapture(
      const SallePage(seanceId: 's1'),
      surcharges: <Override>[
        sourceSessionProvider.overrideWithValue(
          FausseSourceSession(
            const SessionState(
              resolue: true,
              role: AppRole.student,
              profileId: 'e0',
              accountStatus: AccountStatus.active,
              lectureProfil: LectureProfil.presente,
            ),
          ),
        ),
        servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
        serviceVideoProvider.overrideWithValue(
          FauxServiceVideo(acces0: _acces('student')),
        ),
        moteurSalleProvider.overrideWithValue(moteur),
        servicePresenceProvider.overrideWithValue(FauxServicePresence()),
        portAnnonceObservationEnfantProvider.overrideWithValue(
          FauxAnnonceObservationEnfant(observe: false),
        ),
        portAnnonceObservationProvider.overrideWithValue(
          FauxAnnonceObservation(lignes: const <AnnonceObservation>[]),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return moteur;
}
