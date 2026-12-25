// H19-F (S1-05) : le parcours de l'adulte pour lui-meme
// (`/eleve/adulte/parcours`, `soi`) le garde dans son espace d'eleve. Avant ce
// lot, « Retour au Foyer », « Voir les paiements », la photo et la fleche sans
// pile menaient a l'espace de la famille : le retour y etait ensuite refuse.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/appairage/service_appairage.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart';
import 'package:rewayah_academy/core/offres/port_vitrine.dart';
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/offres/vitrine.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/widgets/champ_heure.dart';
import 'package:rewayah_academy/core/widgets/page_shell.dart';
import 'package:rewayah_academy/features/demo/vitrine_demo.dart';
import 'package:rewayah_academy/features/foyer/photo_eleve.dart';
import 'package:rewayah_academy/features/parcours_offres/choisir_classe_page.dart';
import 'package:rewayah_academy/features/parcours_offres/parcours_offres_page.dart';

import '../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, masquerRubanDebug, sautSansCapture;
import '../support/harnais.dart';
import '../support/monter_recrutement.dart';
import '../support/tarifs_faux.dart';
import 'faux_service_offres.dart';

/// Les adresses ou un geste du parcours peut mener : celles de l'espace de
/// l'eleve, et celles de la famille qu'il ne doit plus atteindre.
const List<String> _destinations = <String>[
  Routes.eleveAdulte,
  Routes.eleveFinances,
  Routes.tuteurAccueil,
  Routes.tuteurFoyer,
  '${Routes.tuteurFoyer}/:eleveId/:segment',
];

/// La vitrine de la demonstration, avec les prerequis voulus.
class _Vitrine extends VitrineDemo {
  _Vitrine({this.dette = false, super.photoManquante});

  final bool dette;

  @override
  Future<PageVitrine> lire({
    required String eleveId,
    String? fuseau,
    VoeuVitrine? voeu,
    String? curseur,
  }) async {
    final PageVitrine page = await super.lire(
      eleveId: eleveId,
      fuseau: fuseau,
      voeu: voeu,
      curseur: curseur,
    );
    if (!dette) return page;
    final SujetVitrine s = page.sujet;
    return PageVitrine(
      sujet: SujetVitrine(
        prenom: s.prenom,
        typePublic: s.typePublic,
        fuseau: s.fuseau,
        modeVoeu: s.modeVoeu,
        voeu: s.voeu,
        prerequis: const <PrerequisVitrine>[PrerequisVitrine.familleEnDette],
      ),
      cartes: page.cartes,
      suite: page.suite,
      curseurSuivant: page.curseurSuivant,
    );
  }
}

String? _photo;

List<Override> _surcharges({
  FauxServiceOffres? offres,
  PortVitrine? vitrine,
  List<EleveDuFoyer> eleves = const <EleveDuFoyer>[],
  String? connecte,
}) => <Override>[
  if (offres != null) serviceOffresProvider.overrideWithValue(offres),
  if (vitrine != null) portVitrineProvider.overrideWithValue(vitrine),
  elevesDuFoyerProvider.overrideWith((Ref _) async => eleves),
  photoPersonneProvider.overrideWith((Ref _, String _) async => _photo),
  // [connecte], la personne de la session (l'adulte lui-meme, `e1`).
  if (connecte == null)
    sansPersonneConnectee()
  else
    sourceSessionProvider.overrideWithValue(
      FausseSourceSession(
        SessionState(
          resolue: true,
          role: AppRole.guardian,
          profileId: connecte,
          accountStatus: AccountStatus.active,
          lectureProfil: LectureProfil.presente,
        ),
      ),
    ),
  surchargeTarifs(),
];

Future<void> _monterParcours(WidgetTester tester, FauxServiceOffres offres) =>
    monterRecrutement(
      tester,
      chemin: Routes.eleveAdulteParcours,
      ecran: (_) => const ParcoursOffresPage(eleveId: 'e1', soi: true),
      autres: _destinations,
      surcharges: _surcharges(offres: offres),
      hauteur: 1600,
    );

Future<void> _monterChoix(
  WidgetTester tester,
  _Vitrine vitrine, {
  String? connecte,
  double largeur = 1280,
  double hauteur = 1600,
  TextDirection? direction,
}) => monterRecrutement(
  tester,
  chemin: Routes.eleveAdulteParcours,
  ecran: (_) => ChoisirClassePage(
    eleveId: 'e1',
    soi: true,
    fuseau: 'Europe/Paris',
    prenom: 'Bocar',
    langue: 'francais',
    onQuitter: () {},
  ),
  autres: _destinations,
  surcharges: _surcharges(vitrine: vitrine, connecte: connecte),
  largeur: largeur,
  hauteur: hauteur,
  direction: direction,
);

/// Du choix des jours jusqu'a l'etape de la photo (la carte « demo-a »).
Future<void> _jusquALaPhoto(WidgetTester tester) async {
  for (final int j in <int>[2, 4, 6]) {
    await _toucher(tester, find.byKey(ValueKey<String>('vitrine-jour-$j')));
  }
  await _toucher(tester, find.text(t.commun.continuer));
  await tester.enterText(
    find.descendant(
      of: find.byKey(ChampHeure.champKey),
      matching: find.byType(TextField),
    ),
    '17',
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(t.vitrine.chercher));
  await tester.pumpAndSettle();
  await tester.tap(find.text(t.vitrine.chercher));
  for (int i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  await tester.pumpAndSettle();
  await _toucher(tester, find.byKey(const ValueKey<String>('carte-demo-a')));
  await _toucher(tester, find.text(t.vitrine.choisir));
}

Future<void> _toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

void _ici(String chemin) {
  expect(find.text('temoin:$chemin'), findsOneWidget, reason: chemin);
  for (final String autre in _destinations) {
    if (autre != chemin) expect(find.text('temoin:$autre'), findsNothing);
  }
}

void main() {
  setUp(() => _photo = null);

  testWidgets('recapitulatif : « Retour a l accueil » mene a son accueil '
      'd eleve, plus au Foyer', (WidgetTester tester) async {
    await _monterParcours(
      tester,
      FauxServiceOffres(
        parcoursRendu: <ParcoursApprenant>[
          apprenantDeTest(
            cohorte: 'adulte_18_plus',
            langue: 'francais',
            onboardingFaitLe: DateTime(2026, 9, 20, 10),
            fuseauFoyer: 'Europe/Paris',
            intention: EtatIntention.enregistree,
            offreId: 'ancienne',
          ),
        ],
      ),
    );
    expect(find.byKey(ParcoursOffresPage.recapitulatifKey), findsOneWidget);
    expect(find.text(t.parcours.retourFoyer), findsNothing);
    await _toucher(tester, find.text(t.parcours.retourAccueil));
    _ici(Routes.eleveAdulte);
  });

  testWidgets('profil introuvable : le bouton et la fleche sans pile menent '
      'a son accueil d eleve', (WidgetTester tester) async {
    await _monterParcours(tester, FauxServiceOffres());
    expect(find.text(t.parcours.introuvableDetailSoi), findsOneWidget);
    expect(find.text(t.parcours.introuvableDetail), findsNothing);
    expect(find.text(t.parcours.retourFoyer), findsNothing);
    await _toucher(tester, find.text(t.parcours.retourAccueil));
    _ici(Routes.eleveAdulte);
  });

  testWidgets('la fleche sans pile mene a son accueil d eleve', (
    WidgetTester tester,
  ) async {
    await _monterParcours(tester, FauxServiceOffres());
    tester.widget<PageShell>(find.byType(PageShell).first).onRetour!.call();
    await tester.pumpAndSettle();
    _ici(Routes.eleveAdulte);
  });

  testWidgets('bloque par une dette : « Voir les paiements » ouvre ses '
      'paiements d eleve', (WidgetTester tester) async {
    await _monterChoix(tester, _Vitrine(dette: true));
    await _toucher(tester, find.text(t.vitrine.prerequis.detteAction));
    _ici(Routes.eleveFinances);
  });

  testWidgets('la photo manque : elle se pose sur place, sans ouvrir la '
      'fiche de la famille', (WidgetTester tester) async {
    await _monterChoix(tester, _Vitrine(photoManquante: true));
    for (final int j in <int>[2, 4, 6]) {
      await _toucher(tester, find.byKey(ValueKey<String>('vitrine-jour-$j')));
    }
    await _toucher(tester, find.text(t.commun.continuer));
    await tester.enterText(
      find.descendant(
        of: find.byKey(ChampHeure.champKey),
        matching: find.byType(TextField),
      ),
      '17',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(t.vitrine.chercher));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.vitrine.chercher));
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
    await _toucher(tester, find.byKey(const ValueKey<String>('carte-demo-a')));
    await _toucher(tester, find.text(t.vitrine.choisir));

    expect(find.text(t.vitrine.photoQuestionSoi), findsOneWidget);
    expect(find.byType(EditeurPhotoEleve), findsOneWidget);
    expect(find.text(t.vitrine.prerequis.photoSoi), findsNothing);
    // Sa photo posee (relue au serveur) : « Continuer » mene a la verification.
    _photo = 'https://photo.test/moi.jpg';
    ProviderScope.containerOf(tester.element(find.byType(ChoisirClassePage)))
        .invalidate(photoPersonneProvider('e1'));
    await tester.pumpAndSettle();
    await _toucher(tester, find.text(t.commun.continuer));
    expect(find.text(t.vitrine.verifierQuestion), findsOneWidget);
    for (final String autre in _destinations) {
      expect(find.text('temoin:$autre'), findsNothing);
    }
  });

  // H24 (relevé de H19-F) : l'adulte qui pose SA photo dans son parcours lit
  // « votre visage », « Votre enseignant », plus « le visage de Bocar ».
  testWidgets('sa photo dans son parcours : la legende dit « votre visage »', (
    WidgetTester tester,
  ) async {
    await _monterChoix(tester, _Vitrine(photoManquante: true), connecte: 'e1');
    await _jusquALaPhoto(tester);
    expect(find.byType(EditeurPhotoEleve), findsOneWidget);
    expect(
      find.text(t.ficheEleve.informations.photoLegendeSoi),
      findsOneWidget,
    );
    expect(
      find.textContaining('Votre foyer, votre enseignant'),
      findsOneWidget,
    );
    expect(find.textContaining('son enseignant'), findsNothing);
    expect(find.textContaining('du visage de Bocar'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // Captures H24 (docs/current/captures/E2E/h24-petits-defauts/), polices du
  // depot :
  //   CAPTURE_DIR=docs/current/captures/E2E/h24-petits-defauts flutter test \
  //     --no-pub test/parcours/parcours_soi_espace_test.dart --plain-name h24
  group('captures h24', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final double largeur in <double>[390, 1280, 1440]) {
        final String nom =
            'h24_photo_soi_${langue.languageCode}_${largeur.toInt()}';
        testWidgets(nom, (WidgetTester tester) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await _monterChoix(
            tester,
            _Vitrine(photoManquante: true),
            connecte: 'e1',
            largeur: largeur,
            hauteur: largeur < 600 ? 844 : 900,
            direction: langue == AppLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
          );
          await _jusquALaPhoto(tester);
          expect(
            find.text(t.ficheEleve.informations.photoLegendeSoi),
            findsOneWidget,
          );
          await tester.ensureVisible(find.byType(EditeurPhotoEleve));
          await tester.pumpAndSettle();
          debugPrint('PNG ${await capturerVue(tester, nom)}');
        });
      }
    }
  });
}
