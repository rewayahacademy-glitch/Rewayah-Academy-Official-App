// SALLE-BIBLIOTHEQUE (directeur, 12/12/2026) : la Bibliotheque de la salle sur
// ordinateur, cote enseignant. Les actions du document ouvert, le titre en
// haut, la page la plus claire. Captures reelles (donnees de demonstration),
// sautees sans CAPTURE_DIR :
//   CAPTURE_DIR=docs/current/captures/E2E/SALLE-BIBLIOTHEQUE \
//     flutter test test/features/salle_seance/bibliotheque_actions_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart'
    show TiroirCommandesTelephone;
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart'
    show cleLigneMadina15;

import '../../capture/outil_capture.dart';
import '../../support/harnais.dart';
import '../../support/mushaf_15l.dart'
    show chargerPoliceMadina15, surchargesMadina15;
import '../../teaching_core/e/faux/faux_classe.dart';

AccesSalle _acces(String role) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: role,
  capacites: CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: role == 'teacher',
    peutPublierDonnees: role == 'teacher',
    peutRecevoir: true,
    invisible: false,
  ),
  expireLe: DateTime.now().add(const Duration(minutes: 10)),
);

ParticipantSalle _personne(
  String id,
  String role,
  bool local, {
  bool camera = false,
}) => ParticipantSalle(
  identite: id,
  nom: '',
  role: role,
  estLocal: local,
  micro: false,
  camera: camera,
  parle: false,
  qualite: QualiteLien.bonne,
);

PresenceParticipant _ligne(String id, String prenom, String role) =>
    PresenceParticipant(
      seanceId: 's1',
      profilId: id,
      role: role,
      prenom: prenom,
      identifiantImmuable: 'RA-26-$id',
      etat: EtatPresence.presente,
      consolide: false,
      entreLe: DateTime.now(),
    );

List<Override> _surcharges(
  String role,
  FauxMoteurSalle moteur, {
  bool pageLisible = true,
}) => <Override>[
  sourceSessionProvider.overrideWithValue(
    FausseSourceSession(
      SessionState(
        resolue: true,
        role: role == 'teacher' ? AppRole.teacher : AppRole.student,
        profileId: role == 'teacher' ? 't1' : 'e1',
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
  servicePresenceProvider.overrideWithValue(
    FauxServicePresence(
      lignes: <PresenceParticipant>[
        _ligne('t1', 'Amina', 'teacher'),
        _ligne('e1', 'Yasmine', 'student'),
        _ligne('e2', 'Ilyes', 'student'),
      ],
    ),
  ),
  portAnnonceObservationEnfantProvider.overrideWithValue(
    FauxAnnonceObservationEnfant(observe: false),
  ),
  portAnnonceObservationProvider.overrideWithValue(
    FauxAnnonceObservation(lignes: const <AnnonceObservation>[]),
  ),
  // La page 42 se lit (sinon son etat d'erreur pose « Reessayer »).
  if (pageLisible) ...surchargesMadina15(page: 42),
  if (pageLisible)
    pageCoranProvider.overrideWith(
      (Ref _, int n) async => PageCoran(
        numero: n,
        versets: <VersetCoran>[
          VersetCoran(
            sourateNumero: 2,
            numero: 255,
            texte: 'verset',
            pageNumero: n,
          ),
        ],
      ),
    ),
];

Future<void> _monter(
  WidgetTester tester, {
  String role = 'teacher',
  Size taille = const Size(1440, 900),
  double texte = 1,
  ThemeMode theme = ThemeMode.light,
  bool pageLisible = true,
  bool cameraEnseignant = false,
}) async {
  fixerVueCapture(tester, taille, 1);
  final FauxMoteurSalle moteur = FauxMoteurSalle();
  await tester.pumpWidget(
    hoteCapture(
      const SallePage(seanceId: 's1'),
      surcharges: _surcharges(role, moteur, pageLisible: pageLisible),
      echelleTexte: texte,
      themeMode: theme,
    ),
  );
  await tester.pumpAndSettle();
  moteur.publier(<ParticipantSalle>[
    _personne('t1', 'teacher', role == 'teacher', camera: cameraEnseignant),
    _personne('e1', 'student', role == 'student'),
    _personne('e2', 'student', false),
  ]);
  await tester.pumpAndSettle();
  final ContenuPresente contenu = ContenuPresente(
    page: 42,
    sourate: 2,
    verset: 255,
    presentePar: 't1',
    emisLe: DateTime.now(),
  );
  // L'enseignant presente ; l'eleve recoit (il ne presente rien : le faux
  // moteur refuse, comme le vrai, faute de capacite).
  if (role == 'teacher') {
    await moteur.presenterContenu(contenu);
  } else {
    moteur.publierContenu(contenu);
  }
  await tester.pumpAndSettle();
}

/// La largeur du texte de la page (une ligne justifiee) et la hauteur du

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });

  group('SALLE-BIBLIOTHEQUE : actions du document ouvert', () {
    const Key geste = ValueKey<String>('tiroir-geste-partage');
    const Key ouvrir = ValueKey<String>('bibliotheque-ouvrir-coran');

    testWidgets('ouvert : cacher la page et ranger, sous le document', (
      WidgetTester tester,
    ) async {
      await _monter(tester, taille: const Size(1280, 800));
      await tester.tap(find.byKey(ouvrir));
      await tester.pumpAndSettle();
      expect(find.byKey(geste), findsOneWidget);
      expect(find.byKey(TiroirCommandesTelephone.cleRanger), findsOneWidget);
      expect(find.text(t.salle.etagere.cacherPage), findsOneWidget);
      expect(find.text(t.salle.etagere.rangerDocument), findsOneWidget);
      // Aucune grosse ligne en tete, la capsule de la page n'existe plus.
      expect(find.text(t.salle.partage.cacher), findsNothing);
      // Le titre est au-dessus de la liste, les actions sous le document.
      final double titre = tester
          .getTopLeft(
            find.byKey(const ValueKey<String>('bibliotheque-languette')),
          )
          .dy;
      final double doc = tester.getTopLeft(find.byKey(ouvrir)).dy;
      final double action = tester.getTopLeft(find.byKey(geste)).dy;
      expect(titre, lessThan(doc));
      expect(action, greaterThan(doc));
      // La phrase d'aide disparait quand un document est ouvert.
      expect(find.text(t.salle.etagere.intro), findsNothing);
    });

    testWidgets('« Cacher la page » devient « Montrer la page »', (
      WidgetTester tester,
    ) async {
      await _monter(tester, taille: const Size(1280, 800));
      await tester.tap(find.byKey(geste));
      await tester.pumpAndSettle();
      expect(find.text(t.salle.etagere.montrerPage), findsOneWidget);
      expect(find.text(t.salle.etagere.cacherPage), findsNothing);
    });

    testWidgets('rien d ouvert : aucune action, la phrase d aide revient', (
      WidgetTester tester,
    ) async {
      await _monter(tester, taille: const Size(1280, 800));
      await tester.tap(find.byKey(TiroirCommandesTelephone.cleRanger));
      await tester.pumpAndSettle();
      // La classe voit la page : le rangement se confirme.
      await tester.tap(find.text(t.salle.partage.fermerConfirmer));
      await tester.pumpAndSettle();
      expect(find.byKey(geste), findsNothing);
      expect(find.byKey(TiroirCommandesTelephone.cleRanger), findsNothing);
      expect(find.text(t.salle.etagere.intro), findsOneWidget);
    });
  });

  group('SALLE-BIBLIOTHEQUE : recherche', () {
    testWidgets('la loupe est sur la ligne du titre et deplie son champ', (
      WidgetTester tester,
    ) async {
      await _monter(tester, taille: const Size(1280, 800));
      const Key loupe = ValueKey<String>('bibliotheque-loupe');
      const Key titre = ValueKey<String>('bibliotheque-languette');
      const Key fermer = ValueKey<String>('bibliotheque-fermer');
      expect(
        tester.getCenter(find.byKey(loupe)).dy,
        closeTo(tester.getCenter(find.byKey(titre)).dy, 1),
      );
      expect(
        tester.getCenter(find.byKey(loupe)).dx,
        lessThan(tester.getCenter(find.byKey(fermer)).dx),
      );
      await tester.tap(find.byKey(loupe));
      await tester.pumpAndSettle();
      final Finder champ = find.byKey(
        const ValueKey<String>('bibliotheque-recherche'),
      );
      expect(champ, findsOneWidget);
      expect(
        tester.getCenter(champ).dy,
        closeTo(tester.getCenter(find.byKey(fermer)).dy, 4),
      );
      // Une seule croix a cote du champ : celle du panneau ; celle du champ
      // n'apparait qu'avec du texte, DANS le champ.
      expect(
        find.byKey(const ValueKey<String>('bibliotheque-loupe')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('salle-panneau-bibliotheque')),
          matching: find.byIcon(AppIcons.fermer.repos),
        ),
        findsOneWidget,
      );
      final Finder effacer = find.descendant(
        of: find.byType(TextField),
        matching: find.byIcon(AppIcons.effacer.repos),
      );
      expect(effacer, findsNothing);
      // L'indication tient sur une ligne : le champ fait 48 de haut.
      expect(tester.getSize(champ).height, lessThanOrEqualTo(48));
      await tester.enterText(champ, 'lettres');
      await tester.pumpAndSettle();
      expect(effacer, findsOneWidget);
    });
  });

  group('SALLE-BIBLIOTHEQUE : la page, la plus claire', () {
    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      testWidgets('enseignant et eleve : meme luminosite (${theme.name})', (
        WidgetTester tester,
      ) async {
        final Map<String, double> lum = <String, double>{};
        for (final String role in <String>['teacher', 'student']) {
          await _monter(
            tester,
            taille: const Size(1280, 800),
            theme: theme,
            role: role,
          );
          // Le fond peint derriere les lignes du Coran : celui de la page.
          final ColoredBox fond = tester.widget<ColoredBox>(
            find
                .ancestor(
                  of: find.byKey(cleLigneMadina15(3)),
                  matching: find.byType(ColoredBox),
                )
                .first,
          );
          lum[role] = fond.color.computeLuminance();
        }
        expect(lum['teacher'], lum['student']);
        // Et c'est la plus claire de l'ecran : plus que le fond de la salle.
        // La salle rend le papier de la bibliotheque personnelle.
        expect(
          lum['student'],
          (theme == ThemeMode.light ? AppPalette.claire() : AppPalette.sombre())
              .surfaceRaised
              .background
              .computeLuminance(),
        );
        // En sombre : le papier `surfaceRaised`, un ton au-dessus du fond.
        expect(
          lum['teacher'],
          greaterThan(theme == ThemeMode.light ? 0.85 : 0.015),
        );
      });
    }
  });

  group('SALLE-BIBLIOTHEQUE : captures', skip: sautSansCapture, () {
    Future<void> prise(
      WidgetTester tester,
      String nom, {
      required Size taille,
      required ThemeMode theme,
      String role = 'teacher',
      bool ouvrir = true,
    }) async {
      await _monter(tester, taille: taille, theme: theme, role: role);
      if (ouvrir && role == 'teacher') {
        await tester.tap(
          find.byKey(const ValueKey<String>('bibliotheque-ouvrir-coran')),
        );
        await tester.pumpAndSettle();
      }
      await capturerVue(tester, nom);
    }

    testWidgets('1280 clair, Coran ouvert', (WidgetTester tester) async {
      await prise(
        tester,
        'apres-coran-ouvert-1280',
        taille: const Size(1280, 800),
        theme: ThemeMode.light,
      );
    });
    testWidgets('1280 sombre, Coran ouvert', (WidgetTester tester) async {
      await prise(
        tester,
        'apres-coran-ouvert-1280-sombre',
        taille: const Size(1280, 800),
        theme: ThemeMode.dark,
      );
    });
    testWidgets('1280 sombre, eleve', (WidgetTester tester) async {
      await prise(
        tester,
        'apres-coran-eleve-1280-sombre',
        taille: const Size(1280, 800),
        theme: ThemeMode.dark,
        role: 'student',
      );
    });
    testWidgets('1440 clair, Coran ouvert', (WidgetTester tester) async {
      await prise(
        tester,
        'apres-coran-ouvert-1440',
        taille: const Size(1440, 900),
        theme: ThemeMode.light,
      );
    });
    testWidgets('1280 clair, recherche depliee', (WidgetTester tester) async {
      await _monter(
        tester,
        taille: const Size(1280, 800),
        theme: ThemeMode.light,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('bibliotheque-ouvrir-coran')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('bibliotheque-loupe')),
      );
      await tester.pumpAndSettle();
      await capturerVue(tester, 'apres-recherche-depliee-1280');
    });
    testWidgets('1280 clair, rien d ouvert', (WidgetTester tester) async {
      await _monter(
        tester,
        taille: const Size(1280, 800),
        theme: ThemeMode.light,
      );
      await tester.tap(find.byKey(TiroirCommandesTelephone.cleRanger));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.salle.partage.fermerConfirmer));
      await tester.pumpAndSettle();
      await capturerVue(tester, 'apres-rien-ouvert-1280');
    });
  });
}
