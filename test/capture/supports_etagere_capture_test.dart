// Captures de recette SUPPORTS-ETAGERE (directeur, 11/11/2026 ; CAHIER-SALLE
// §7) et L16 (refonte des espaces, 04/12/2026 ; salle/SPEC.md §8) :
// l'etagere des supports dans la vraie salle de l'enseignant (`SallePage`,
// moteur de visio simule), a 1440 et 1280 (panneau de droite) et a 390
// (tiroir de la Bibliotheque), clair, sombre et arabe ; le document ouvert
// pour l'enseignant seul et les etats du partage dans la salle (la classe le
// voit, cache, ecart, pour moi seul). Plus l'etagere seule avec les supports
// de demonstration « a valider ».
// Saute sans CAPTURE_DIR. Captures de test, pas de la vraie application.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/couverture_ressource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/widgets/setting_row.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle_enseignant/etagere_supports.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';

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

/// L16 : la classe voit [page] du Coran (ou rien, [page] nul), comme si un
/// autre geste l'avait change.
Future<void> _classeVoit(
  WidgetTester tester,
  FauxMoteurSalle moteur,
  int? page,
) async {
  await moteur.presenterContenu(
    page == null
        ? ContenuPresente.retire(presentePar: 't1', emisLe: DateTime.now())
        : ContenuPresente(
            page: page,
            sourate: 2,
            verset: 1,
            presentePar: 't1',
            emisLe: DateTime.now(),
          ),
  );
  await tester.pumpAndSettle();
}

/// L16 : le parcours des etats du partage dans la salle, une capture par
/// etat atteint : la classe voit la page, cachee, montree de nouveau, ecart,
/// pour moi seul.
Future<void> _parcoursPartage(
  WidgetTester tester,
  FauxMoteurSalle moteur,
  String prefixe, {
  bool telephone = false,
}) async {
  // Au telephone, la capsule s'efface avec la barre d'actions (3 s) : un
  // toucher de la page la ramene, comme pour la personne.
  Future<void> montrer() async {
    if (!telephone ||
        find
            .byKey(const ValueKey<String>('tiroir-geste-partage'))
            .hitTestable()
            .evaluate()
            .isNotEmpty) {
      return;
    }
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  await _toucherCle(tester, 'bibliotheque-deplier-coran');
  expect(find.text(t.salle.partage.partage(page: 42)), findsOneWidget);
  await capturerVue(tester, '${prefixe}_partage');
  // Le geste de la capsule, appele comme le ferait son bouton : au
  // telephone, la barre d'actions peut s'effacer entre deux captures.
  tester
      .widget<SettingRow>(
        find.byKey(const ValueKey<String>('tiroir-geste-partage')),
      )
      .onPress
      ?.call();
  await tester.pumpAndSettle();
  await montrer();
  expect(find.text(t.salle.partage.cache), findsOneWidget);
  await capturerVue(tester, '${prefixe}_cache');
  // Le geste de la capsule, appele comme le ferait son bouton : au
  // telephone, la barre d'actions peut s'effacer entre deux captures.
  tester
      .widget<SettingRow>(
        find.byKey(const ValueKey<String>('tiroir-geste-partage')),
      )
      .onPress
      ?.call();
  await tester.pumpAndSettle();
  await montrer();
  expect(find.text(t.salle.partage.partage(page: 42)), findsOneWidget);
  await _classeVoit(tester, moteur, 40);
  await montrer();
  expect(find.text(t.salle.partage.ecart(classe: 40, moi: 42)), findsOneWidget);
  await capturerVue(tester, '${prefixe}_ecart');
  await _classeVoit(tester, moteur, null);
  await montrer();
  expect(find.text(t.salle.partage.pourMoiSeul), findsOneWidget);
  await capturerVue(tester, '${prefixe}_pour_moi_seul');
  expect(tester.takeException(), isNull);
}

Future<void> _toucherCle(WidgetTester tester, String cle) async {
  final Finder f = find.byKey(ValueKey<String>(cle));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _ouvrirTiroir(WidgetTester tester) async {
  await tester.tapAt(const Offset(10, 10));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(TelephonePleinEcran.cleCommandesToucher));
  await tester.pumpAndSettle();
}

/// Les supports de demonstration « a valider » (CAHIER-SALLE §7) : titres
/// tires du programme, aucun contenu ; ils ne vivent que dans les tests et
/// la galerie.
List<SupportBibliotheque> _demo() => <SupportBibliotheque>[
  SupportBibliotheque(
    id: 'coran',
    titre: t.salle.supports.coran,
    detail: t.cahierC1.onReprendPage(page: 42),
    couverture: CouvertureRessource.coran(t.salle.supports.coran),
    onOuvrir: () {},
    pageArret: 42,
  ),
  for (final (String id, String titre, String detail, int nuance, int? etape)
      in <(String, String, String, int, int?)>[
        (
          'lettres',
          t.salle.etagere.demo.lettres,
          t.salle.etagere.demo.lettresDetail,
          0,
          1,
        ),
        (
          'voyelles',
          t.salle.etagere.demo.voyelles,
          t.salle.etagere.demo.voyellesDetail,
          1,
          2,
        ),
        (
          'priere',
          t.salle.etagere.demo.priere,
          t.salle.etagere.demo.priereDetail,
          2,
          null,
        ),
      ])
    SupportBibliotheque(
      id: id,
      titre: titre,
      detail: detail,
      couverture: CouvertureRessource(
        indexTeinte: nuance,
        motif: MotifCouverture.lignes,
        monogramme: titre.substring(0, 1),
        type: TypeRessource.texteStructure,
      ),
      aValider: true,
      repere: etape == null ? null : t.salle.etagere.etape(numero: etape),
    ),
];

void main() {
  group('Capture : SUPPORTS-ETAGERE', skip: sautSansCapture, () {
    setUpAll(() async {
      await chargerPolicesDuDepot();
      await chargerPoliceMadina15();
    });
    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));

    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      for (final Size taille in const <Size>[
        Size(1440, 900),
        Size(1280, 800),
      ]) {
        final int l = taille.width.toInt();
        testWidgets('ordinateur $l, ${theme.name} : etagere, document ouvert '
            'pour soi, etats du partage', (WidgetTester tester) async {
          final FauxMoteurSalle moteur = await _monterSalle(
            tester,
            taille,
            theme,
          );
          await capturerVue(tester, 'l16_${l}_etagere_${theme.name}');
          await _parcoursPartage(tester, moteur, 'l16_${l}_${theme.name}');
        });
      }

      testWidgets('telephone 390, ${theme.name} : tiroir, document ouvert '
          'pour soi, etats du partage', (WidgetTester tester) async {
        final FauxMoteurSalle moteur = await _monterSalle(
          tester,
          const Size(390, 844),
          theme,
        );
        await _ouvrirTiroir(tester);
        await capturerVue(tester, 'l16_390_etagere_${theme.name}');
        await _parcoursPartage(
          tester,
          moteur,
          'l16_390_${theme.name}',
          telephone: true,
        );
      });
    }

    testWidgets('arabe : ordinateur 1440 et telephone 390', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
      await _monterSalle(tester, const Size(1440, 900), ThemeMode.light);
      await capturerVue(tester, 'l16_1440_etagere_light_ar');
      await _toucherCle(tester, 'bibliotheque-deplier-coran');
      await capturerVue(tester, 'l16_1440_partage_light_ar');
      await _monterSalle(tester, const Size(390, 844), ThemeMode.light);
      await _ouvrirTiroir(tester);
      await capturerVue(tester, 'l16_390_etagere_light_ar');
      expect(tester.takeException(), isNull);
    });

    for (final ThemeMode theme in <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      testWidgets('etagere seule, supports de demonstration a valider, '
          '${theme.name}', (WidgetTester tester) async {
        fixerVueCapture(tester, const Size(392, 900), 1);
        await tester.pumpWidget(
          hoteCapture(
            Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: EtagereSupports(supports: _demo(), onFermer: () {}),
              ),
            ),
            themeMode: theme,
          ),
        );
        await tester.pumpAndSettle();
        await capturerVue(tester, 'l16_demo_a-valider_${theme.name}');
        expect(tester.takeException(), isNull);
      });
    }
  });
}
