// TEMPORAIRE (phase 1, SALLE-BIBLIOTHEQUE) : captures avant/apres.
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';
import 'package:rewayah_academy/core/widgets/commande_salle.dart'
    show TonTuileSalle, TuileCommandeSalle;
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_enseignant/partage_support.dart';
import 'package:rewayah_academy/features/salle_seance/barre_outils_salle.dart';
import 'package:rewayah_academy/features/salle_seance/dock_seance.dart'
    show BoutonPlusAppel;
import 'package:rewayah_academy/features/salle_seance/dynamique_chrono.dart';
import 'package:rewayah_academy/features/salle_seance/panneau_bibliotheque_salle.dart';
import 'package:rewayah_academy/features/salle_seance/panneau_eleves.dart';
import 'package:rewayah_academy/features/salle_seance/salle_ordinateur.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart'
    show TelephonePleinEcran, margeFlechePage;
import 'package:rewayah_academy/features/salle_seance/vignette_video.dart';
import 'package:rewayah_academy/features/tc_mushaf/page_madina_15.dart'
    show cleLigneMadina15, ratioHauteurPageMadina15;

import 'package:rewayah_academy/core/icons/app_icons.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couverture_ressource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart'
    show TypeRessource;
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/core/theme/app_radius.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/widgets/bouton_icone.dart';
import 'package:rewayah_academy/core/widgets/bouton_outil.dart';
import 'package:rewayah_academy/core/widgets/champ_recherche.dart';
import 'package:rewayah_academy/core/widgets/couverture_support.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/core/widgets/tete_panneau.dart';

import '../../capture/outil_capture.dart';
import '../../support/aucun_mot_coupe.dart';
import '../../support/garde_interface.dart';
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

/// MAQUETTE « apres » : le panneau, avec les vrais composants du depot.
class _PanneauApres extends StatelessWidget {
  const _PanneauApres({required this.ouvert});
  final bool ouvert;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextEditingController rech = TextEditingController();
    const List<(String, String)> docs = <(String, String)>[
      ('Les lettres', 'Étape 1 des bases'),
      ('Lire avec les voyelles', 'Étape 2 des bases'),
      ('Les paroles de la prière', 'Matière secondaire'),
      ('Les règles du tajwid', 'Étape 4'),
      ('Les petites sourates', 'Étape 3'),
      ('Les invocations du matin', 'Matière secondaire'),
    ];
    Widget ligne(String titre, String detail, {bool actif = false}) =>
        Pressable(
          onPress: () {},
          libelleSemantique: titre,
          arrondiFocus: AppRadius.arrondiMd,
          child: DecoratedBox(
            decoration: actif
                ? palette.washAccent.decoration(
                    borderRadius: AppRadius.arrondiMd,
                  )
                : const BoxDecoration(),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                spacing: AppSpacing.md,
                children: <Widget>[
                  SizedBox(
                    width: 40,
                    child: CouvertureSupport(
                      titre: titre,
                      couverture: titre == 'Coran'
                          ? CouvertureRessource.coran('Coran')
                          : CouvertureRessource(
                              indexTeinte: 1 + titre.length % 30,
                              motif: MotifCouverture.values[titre.length % 4],
                              monogramme: titre.substring(0, 1),
                              type: TypeRessource.pdf,
                            ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          titre,
                          style: palette.inkStrong.applyTo(
                            textes.titleSmall ?? const TextStyle(),
                          ),
                        ),
                        Text(
                          detail,
                          style: palette.inkMuted.applyTo(
                            textes.bodySmall ?? const TextStyle(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (actif)
                    const StatusPill(libelle: 'Ouvert', ton: TonEtat.accent),
                ],
              ),
            ),
          ),
        );
    final AppColorPairFond fond = AppColorPairFond(palette);
    return DecoratedBox(
      decoration: fond.pair.decoration(
        borderRadius: AppRadius.arrondiLg,
        side: palette.borderHairline.asBorderSide(),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TetePanneau(titre: 'Bibliothèque', marque: true, onFermer: () {}),
            Ecart.vLg,
            ChampRecherche(
              controleur: rech,
              libelle: 'Rechercher un document',
              aide: 'Rechercher un document',
            ),
            Ecart.vMd,
            Expanded(
              child: ClipRect(
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (ouvert) ...<Widget>[
                        ligne(
                          'Coran',
                          'Page 42, la classe la voit',
                          actif: true,
                        ),
                        Row(
                          children: <Widget>[
                            Ecart.hXl,
                            BoutonOutil(
                              icone: AppIcons.masquer,
                              libelle: 'Cacher la page',
                              avecLibelle: true,
                              serre: true,
                              onPress: () {},
                            ),
                            BoutonOutil(
                              icone: AppIcons.supports,
                              libelle: 'Ranger',
                              avecLibelle: true,
                              serre: true,
                              onPress: () {},
                            ),
                          ],
                        ),
                        Ecart.vSm,
                      ] else
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Text(
                            "Touchez un document\u00a0: il s'ouvre et la classe le voit.",
                            style: palette.inkMuted.applyTo(
                              textes.bodySmall ?? const TextStyle(),
                            ),
                          ),
                        ),
                      if (!ouvert) ligne('Coran', 'Page 42, reprise'),
                      for (final (String, String) d in docs) ligne(d.$1, d.$2),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppColorPairFond {
  AppColorPairFond(this.palette);
  final AppPalette palette;
  // Clair : surfaceCanvas ; sombre : surfaceRaised (inchange).
  get pair => palette.estSombre ? palette.surfaceRaised : palette.surfaceCanvas;
}

void main() {
  setUpAll(() async {
    await chargerPolicesDuDepot();
    await chargerPoliceMadina15();
    LocaleSettings.setLocaleSync(AppLocale.fr);
  });
  group('SALLE-BIBLIOTHEQUE', skip: sautSansCapture, () {
    for (final ThemeMode th in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
      for (final bool ouvert in <bool>[true, false]) {
        testWidgets('panneau apres ${th.name} $ouvert', (
          WidgetTester tester,
        ) async {
          fixerVueCapture(tester, const Size(320, 768), 1);
          await tester.pumpWidget(
            hoteCapture(
              Material(
                color: Colors.transparent,
                child: SizedBox(
                  width: 320,
                  height: 768,
                  child: _PanneauApres(ouvert: ouvert),
                ),
              ),
              themeMode: th,
            ),
          );
          await tester.pumpAndSettle();
          await capturerVue(
            tester,
            'brut-panneau-${th.name}-${ouvert ? 'ouvert' : 'rien'}',
          );
        });
      }
    }
    for (final ThemeMode th in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
      testWidgets('avant ${th.name}', (WidgetTester tester) async {
        await _monter(tester, taille: const Size(1280, 800), theme: th);
        await tester.tap(
          find.byKey(const ValueKey<String>('bibliotheque-ouvrir-coran')),
        );
        await tester.pumpAndSettle();
        await capturerVue(
          tester,
          'avant-1280${th == ThemeMode.dark ? '-sombre' : ''}',
        );
      });
    }
  });
}
