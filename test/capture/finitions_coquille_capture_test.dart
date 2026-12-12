// FINITIONS-COQUILLE (12/12/2026) : preuves du lot. Tests de comportement
// (FIN-03 a FIN-05) et captures reelles (vraies polices, donnees de demo)
// de FIN-01 (avis hors ligne, cercle Compte hors ligne) et de FIN-05 (la
// feuille de la Bibliotheque tiree vers le bas). Captures sautees sans
// CAPTURE_DIR.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/avis_ephemere.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_seance/panneau_seance.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_enseignant.dart';

import '../support/harnais.dart';
import '../support/mushaf_15l.dart'
    show chargerPoliceMadina15, surchargesMadina15;
import '../teaching_core/e/faux/faux_classe.dart';
import 'outil_capture.dart';

AccesSalle _acces() => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: 'teacher',
  capacites: const CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: true,
    peutPublierDonnees: true,
    peutRecevoir: true,
    invisible: false,
  ),
  expireLe: DateTime.now().add(const Duration(minutes: 10)),
);

ParticipantSalle _personne(String id, String role, bool local) =>
    ParticipantSalle(
      identite: id,
      nom: '',
      role: role,
      estLocal: local,
      micro: false,
      camera: false,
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

List<Override> _surcharges(FauxMoteurSalle moteur) => <Override>[
  sourceSessionProvider.overrideWithValue(
    FausseSourceSession(
      const SessionState(
        resolue: true,
        role: AppRole.teacher,
        profileId: 't1',
        accountStatus: AccountStatus.active,
        lectureProfil: LectureProfil.presente,
      ),
    ),
  ),
  servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
  serviceVideoProvider.overrideWithValue(FauxServiceVideo(acces0: _acces())),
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
  ...surchargesMadina15(page: 42),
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

Future<FauxMoteurSalle> _monterSalle(
  WidgetTester tester,
  Size taille,
  ThemeMode theme,
) async {
  fixerVueCapture(tester, taille, 1);
  final FauxMoteurSalle moteur = FauxMoteurSalle();
  await tester.pumpWidget(
    hoteCapture(
      const SallePage(seanceId: 's1'),
      surcharges: _surcharges(moteur),
      themeMode: theme,
    ),
  );
  await tester.pumpAndSettle();
  moteur.publier(<ParticipantSalle>[
    _personne('t1', 'teacher', true),
    _personne('e1', 'student', false),
    _personne('e2', 'student', false),
  ]);
  moteur.publierQualite(QualiteLien.bonne);
  await tester.pumpAndSettle();
  await moteur.presenterContenu(
    ContenuPresente(
      page: 42,
      sourate: 2,
      verset: 255,
      presentePar: 't1',
      emisLe: DateTime.now(),
    ),
  );
  await tester.pumpAndSettle();
  return moteur;
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));

  group('FIN-03 : l onglet allume est celui qui possede la page', () {
    test('les pages d une classe, d une seance, du foyer ont leur onglet', () {
      expect(
        proprietaireDeLaPage('${Routes.enseignantGroupe}/g1'),
        Routes.enseignantClasses,
      );
      expect(
        proprietaireDeLaPage('${Routes.enseignantGroupe}/g1/revue'),
        Routes.enseignantClasses,
      );
      expect(
        proprietaireDeLaPage('${Routes.enseignantSeance}/s1/cahier'),
        Routes.enseignantJournee,
      );
      expect(
        proprietaireDeLaPage('${Routes.tcGroupes}/x'),
        Routes.tuteurAccueil,
      );
      expect(proprietaireDeLaPage(Routes.enseignantProfil), isNull);
    });
  });

  group('FIN-04 : le Coran pour l enseignant, par la capacite', () {
    test('l enseignant peut lire le Coran, le tuteur seul non', () {
      SessionState session(AppRole role) => SessionState(
        resolue: true,
        role: role,
        profileId: 'p',
        accountStatus: AccountStatus.active,
        lectureProfil: LectureProfil.presente,
      );
      expect(session(AppRole.teacher).peutLireLeCoran, isTrue);
      expect(session(AppRole.student).peutLireLeCoran, isTrue);
      expect(session(AppRole.guardian).peutLireLeCoran, isFalse);
      expect(session(AppRole.admin).peutLireLeCoran, isFalse);
    });
  });

  group('FIN-05 : la feuille se ferme en la tirant vers le bas', () {
    Future<int> tirer(WidgetTester tester, Offset geste) async {
      int fermetures = 0;
      await tester.pumpWidget(
        hoteCapture(
          Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              height: 300,
              child: PanneauSeance(
                titre: 'Bibliotheque',
                forme: FormePanneau.feuille,
                onFermer: () => fermetures++,
                enfant: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      await tester.fling(find.byKey(PanneauSeance.cleTirage), geste, 1000);
      await tester.pumpAndSettle();
      return fermetures;
    }

    testWidgets('tirer vers le bas ferme', (WidgetTester tester) async {
      expect(await tirer(tester, const Offset(0, 200)), 1);
    });

    testWidgets('tirer vers le haut ne ferme pas', (WidgetTester tester) async {
      expect(await tirer(tester, const Offset(0, -200)), 0);
    });
  });

  group('FIN-01 : captures du reseau coupe', skip: sautSansCapture, () {
    for (final Size taille in <Size>[
      const Size(390, 844),
      const Size(1280, 800),
    ]) {
      for (final ThemeMode theme in <ThemeMode>[
        ThemeMode.light,
        ThemeMode.dark,
      ]) {
        testWidgets(
          '${taille.width.toInt()} ${theme.name} : avis et cercle Compte',
          (WidgetTester tester) async {
            fixerVueCapture(tester, taille, 1);
            final StreamController<bool> reseau = StreamController<bool>();
            addTearDown(reseau.close);
            await tester.pumpWidget(
              hoteCapture(
                CoucheAvis(
                  avis: const <Widget>[BandeauAvisEphemere()],
                  child: NavShell(
                    destinations: destinationsPour(
                      role: AppRole.teacher,
                      mode: InterfaceMode.standard,
                    ),
                    indexActif: 0,
                    onAller: (_) {},
                    child: const PageShell(
                      titre: 'Aujourd\u2019hui',
                      child: SizedBox(height: 300),
                    ),
                  ),
                ),
                surcharges: <Override>[
                  sansPersonneConnectee(),
                  horsLigneProvider.overrideWith((Ref _) => reseau.stream),
                ],
                themeMode: theme,
              ),
            );
            reseau.add(false);
            await tester.pumpAndSettle();
            reseau.add(true);
            await tester.pumpAndSettle();
            await capturer(
              tester,
              'fin01_hors_ligne_${taille.width.toInt()}_${theme.name}',
            );
          },
        );
      }
    }
  });

  group('FIN-05 : capture de la feuille tiree', skip: sautSansCapture, () {
    testWidgets('390 : le tiroir de la Bibliotheque, tire', (
      WidgetTester tester,
    ) async {
      await chargerPoliceMadina15();
      await _monterSalle(tester, const Size(390, 844), ThemeMode.light);
      await tester.tap(find.byKey(BarreCommandesTelephone.clePlus));
      await tester.pumpAndSettle();
      await capturerVue(tester, 'fin05_etagere_ouverte');
      final Finder zone = find.byKey(PanneauSeance.cleTirage);
      await tester.fling(zone.first, const Offset(0, 300), 1200);
      await tester.pumpAndSettle();
      await capturerVue(tester, 'fin05_etagere_tiree');
    });
  });
}
