// FLUIDITE-2, revue adverse finale de #821 (arbitrage du pilote du
// 04/12/2026, point 4) : captures R3 de chaque feuille du bas touchee par le
// lot, montee par son vrai chemin (page ou geste qui l'ouvre), a 390, 1280
// et 1440, en clair et en sombre ; a 390, aussi clavier ouvert (300 px,
// `viewInsets`) et texte a 200 %. Jamais sans `CAPTURE_DIR`
// (test/capture/LISEZ-MOI.md).
//
//   CAPTURE_DIR=docs/current/captures/E2E/FLUIDITE-2 \
//     flutter test test/capture/fluidite_2_feuilles_capture_test.dart
//
// Le clavier n'est pas peint par le moteur de test : tool/ ne le dessine pas
// non plus ; la zone qu'il couvre est grisee apres coup (journal.txt).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/attente_classe/modele_attente.dart';
import 'package:rewayah_academy/core/calendrier/port_calendrier.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature.dart';
import 'package:rewayah_academy/core/capacites/port_avis.dart';
import 'package:rewayah_academy/core/capacites/port_coordonnees_versement.dart';
import 'package:rewayah_academy/core/capacites/port_partage_pedagogique.dart';
import 'package:rewayah_academy/core/capacites/port_versements_paie.dart';
import 'package:rewayah_academy/core/coran/service_coran.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_corrections_comptes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show modeThemeProvider;
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/tc_coran/navigation_coran.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/app_bottom_sheet.dart';
import 'package:rewayah_academy/core/widgets/champ_recherche.dart';
import 'package:rewayah_academy/core/widgets/setting_row.dart';
import 'package:rewayah_academy/features/admin_groupes/reglage_partage.dart';
import 'package:rewayah_academy/features/admin_pedagogie_calendrier/feuille_exception_pause.dart'
    show cleRechercheExceptionPause;
import 'package:rewayah_academy/features/admin_personnes/dossier/menu_corrections_dossier.dart';
import 'package:rewayah_academy/features/attente_classe/presentation_familles_page.dart';
import 'package:rewayah_academy/features/avis_public/avis_public_page.dart';
import 'package:rewayah_academy/features/candidature/choix_avec_recherche.dart';
import 'package:rewayah_academy/features/demo/capacites/avis_demonstration.dart';
import 'package:rewayah_academy/features/inscription/etapes/telephone_etape.dart';
import 'package:rewayah_academy/features/paiements_recus/feuille_coordonnees.dart';
import 'package:rewayah_academy/features/paiements_recus/recevoir_paiements_page.dart';
import 'package:rewayah_academy/features/tc_mushaf/navigation_coran_feuille.dart';

import '../features/candidature/hote_candidature.dart';
import '../features/paiements_recus/faux_versement.dart';
import '../fixtures/candidature/faux_ma_candidature.dart';
import '../fixtures/ped_apres/faux_partage_pedagogique.dart';
import '../router/support_routeur.dart' show sessionActive;
import '../support/calendrier_pauses_faux.dart';
import '../support/corpus_coran_depot.dart';
import '../support/gestion_eleves/faux_eleves_familles.dart';
import '../support/harnais.dart';
import '../support/monter_admin_demo.dart' show monterAdminDemo;
import '../support/monter_recrutement.dart';
import '../support/sens_et_echelle.dart';
import '../teaching_core/c/faux/faux_corpus_coran.dart';
import 'outil_capture.dart';

/// Une vue de capture : largeur, echelle du texte, clavier.
typedef _Vue = ({String nom, Size taille, double texte, double clavier});

const List<_Vue> _vues = <_Vue>[
  (nom: '390', taille: Size(390, 844), texte: 1, clavier: 0),
  (nom: '1280', taille: Size(1280, 800), texte: 1, clavier: 0),
  (nom: '1440', taille: Size(1440, 900), texte: 1, clavier: 0),
  (nom: '390_clavier', taille: Size(390, 844), texte: 1, clavier: 300),
  (nom: '390_texte200', taille: Size(390, 844), texte: 2, clavier: 0),
];

const List<(String, ThemeMode)> _themes = <(String, ThemeMode)>[
  ('clair', ThemeMode.light),
  ('sombre', ThemeMode.dark),
];

Future<void> _toucher(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await stabiliser(tester);
}

Future<void> _photo(WidgetTester tester, String nom) async {
  debugPrint('PNG ${await capturerVue(tester, 'fluidite2_$nom')}');
}

Finder _saisieDe(Finder champ) => find
    .descendant(of: champ, matching: find.byType(TextField), matchRoot: true)
    .first;

Future<void> _saisir(WidgetTester tester, Finder champ, String texte) async {
  await tester.enterText(_saisieDe(champ), texte);
  await stabiliser(tester);
}

LigneFamille _famille(int i) => LigneFamille(
  id: 'f$i',
  nom: 'Benali $i',
  etat: EtatFamille.active,
  titulairePrenom: 'Karim',
  titulaireNom: 'Benali',
  secondAdulte: false,
  eleves: 1,
  elevesActifs: 1,
  signaux: const <SignalEleve>[],
  dette: false,
  couleur: i,
);

class _Presentation implements PortPresentationEnseignant {
  @override
  Future<PresentationAuxFamilles> lire() async =>
      const PresentationAuxFamilles(montre: true, confirme: true);

  @override
  Future<void> regler({
    required bool montre,
    String? paysOrigine,
    String? paysResidence,
    String? mot,
  }) async {}
}

/// Un ecran avec un seul bouton, qui ouvre la feuille sous test.
Widget _bouton(void Function(BuildContext context) ouvrir) => Scaffold(
  body: Builder(
    builder: (BuildContext context) => Center(
      child: TextButton(
        onPressed: () => ouvrir(context),
        child: const Text('Ouvrir'),
      ),
    ),
  ),
);

/// Une feuille du lot : comment la monter et l'ouvrir, son champ de
/// recherche, une saisie et son etat, et un geste de plus s'il y en a un.
class _Feuille {
  const _Feuille({
    required this.nom,
    required this.ouvrir,
    required this.champ,
    required this.saisie,
    required this.etat,
    this.valider = false,
    this.suite,
    this.etatSuite,
    this.premiereLigne,
  });

  final String nom;
  final Future<void> Function(WidgetTester tester, _Vue vue, ThemeMode mode)
  ouvrir;
  final Finder Function() champ;
  final String saisie;
  final String etat;

  /// Vrai : la recherche part a la validation du champ (« Rechercher »).
  final bool valider;
  final Future<void> Function(WidgetTester tester)? suite;
  final String? etatSuite;

  /// La premiere ligne de resultats : aux vues de 390, une photo de plus,
  /// defilee jusqu'a elle (revue de 82a04da9, point 8).
  final Finder Function()? premiereLigne;
}

Future<void> _monterHote(
  WidgetTester tester,
  _Vue vue,
  ThemeMode mode,
  Widget ecran,
  List<Override> surcharges,
) async {
  fixerVueCapture(tester, vue.taille, 1);
  await tester.pumpWidget(
    hoteCapture(
      ecran,
      surcharges: surcharges,
      themeMode: mode,
      echelleTexte: vue.texte,
    ),
  );
  await stabiliser(tester);
}

final List<_Feuille> _feuilles = <_Feuille>[
  _Feuille(
    nom: 'partage',
    ouvrir: (WidgetTester tester, _Vue vue, ThemeMode mode) async {
      await _monterHote(
        tester,
        vue,
        mode,
        const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: GroupePartageClasse(
              classeId: 'c1',
              nomClasse: 'Classe An-Nour',
            ),
          ),
        ),
        <Override>[
          portPartagePedagogiqueProvider.overrideWithValue(
            FauxPartagePedagogique(),
          ),
          sansPersonneConnectee(),
        ],
      );
      await _toucher(
        tester,
        find.text(t.admin.groupes.partage.gererExceptions),
      );
    },
    champ: () => find.byKey(FeuilleExceptionsPartage.rechercheKey),
    saisie: 'zzz',
    etat: 'aucun',
  ),
  _Feuille(
    nom: 'exception_pause',
    ouvrir: (WidgetTester tester, _Vue vue, ThemeMode mode) async {
      await monterAdminDemo(
        tester,
        route: Routes.adminPedagogieCalendrier,
        taille: vue.taille,
        echelle: vue.texte,
        plus: <Override>[
          modeThemeProvider.overrideWithValue(mode),
          portCalendrierDirectionProvider.overrideWithValue(
            FauxCalendrierDirection(),
          ),
          portPausesProvider.overrideWithValue(FausPauses()),
          horsLigneProvider.overrideWith(
            (Ref ref) => Stream<bool>.value(false),
          ),
        ],
      );
      await stabiliser(tester);
      if (find.text(t.calendrier.sections.pauses).evaluate().isEmpty) {
        await _toucher(tester, find.text(t.calendrier.sections.dates));
      }
      await _toucher(tester, find.text(t.calendrier.sections.pauses).last);
      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('pause-exception')),
      );
    },
    champ: () => find.byKey(cleRechercheExceptionPause),
    saisie: 'Om',
    etat: 'resultats',
    suite: (WidgetTester tester) =>
        _toucher(tester, find.text('Omar Saidi').last),
    etatSuite: 'eleve_choisi',
  ),
  _Feuille(
    nom: 'rattacher',
    ouvrir: (WidgetTester tester, _Vue vue, ThemeMode mode) async {
      await _monterHote(
        tester,
        vue,
        mode,
        _bouton(
          (BuildContext context) => FeuilleCorrection.ouvrir(
            context,
            geste: GesteCorrection.rattacherEnfant,
            cible: const CibleCorrection(
              id: 'e1',
              prenom: 'Yasmine',
              nom: 'Haddad',
              mineur: true,
              foyerId: 'f0',
            ),
          ),
        ),
        <Override>[
          portFamillesProvider.overrideWithValue(
            FauxFamilles(
              familles: <LigneFamille>[
                for (int i = 1; i <= 6; i++) _famille(i),
              ],
            ),
          ),
          serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
        ],
      );
      await _toucher(tester, find.text('Ouvrir'));
    },
    champ: () => find.byKey(cleRechercheFamille),
    saisie: 'Benali',
    etat: 'resultats',
    valider: true,
    suite: (WidgetTester tester) => _toucher(
      tester,
      find.byKey(const ValueKey<String>('correction-famille-f2')),
    ),
    etatSuite: 'famille_choisie',
    premiereLigne: () =>
        find.byKey(const ValueKey<String>('correction-famille-f1')),
  ),
  _Feuille(
    nom: 'presentation_familles',
    ouvrir: (WidgetTester tester, _Vue vue, ThemeMode mode) async {
      await monterRecrutement(
        tester,
        chemin: '/enseignant/profil/presentation',
        ecran: (_) => const PresentationFamillesPage(),
        autres: <String>['/enseignant/profil'],
        surcharges: <Override>[
          sansPersonneConnectee(),
          portPresentationEnseignantProvider.overrideWithValue(_Presentation()),
        ],
        largeur: vue.taille.width,
        hauteur: vue.taille.height,
        echelle: vue.texte,
        themeMode: mode,
      );
      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('presentation-residence')),
      );
    },
    champ: () => find.byType(ChampRecherche).last,
    saisie: 'zzz',
    etat: 'aucun',
  ),
  _Feuille(
    nom: 'avis_public',
    ouvrir: (WidgetTester tester, _Vue vue, ThemeMode mode) async {
      final DateTime maintenant = DateTime(2026, 10, 19, 10);
      await monterRecrutement(
        tester,
        chemin: '/avis/:jeton',
        depart: '/avis/ouvert',
        ecran: (state) => AvisPublicPage(jeton: state.pathParameters['jeton']!),
        surcharges: <Override>[
          portAvisProvider.overrideWithValue(
            AvisDemonstration(
              ouverts: const <String>{'ouvert'},
              maintenant: () => maintenant,
            ),
          ),
          horlogeAvisProvider.overrideWithValue(() => maintenant),
        ],
        largeur: vue.taille.width,
        hauteur: vue.taille.height,
        echelle: vue.texte,
        themeMode: mode,
      );
      await _toucher(tester, find.byKey(AvisPublicPage.paysKey));
    },
    champ: () => find.byKey(AvisPublicPage.rechercheKey),
    saisie: 'zzz',
    etat: 'aucun',
  ),
  _Feuille(
    nom: 'coordonnees',
    ouvrir: (WidgetTester tester, _Vue vue, ThemeMode mode) async {
      await _monterHote(
        tester,
        vue,
        mode,
        const RecevoirPaiementsPage(),
        <Override>[
          sourceSessionProvider.overrideWithValue(
            FausseSourceSession(sessionActive(AppRole.teacher)),
          ),
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
          portCoordonneesVersementProvider.overrideWithValue(FauxCoordonnees()),
          portVersementsPaieProvider.overrideWithValue(FauxVersements()),
        ],
      );
      await _toucher(tester, find.byKey(RecevoirPaiementsPage.actionKey));
      await _toucher(
        tester,
        find.descendant(
          of: find.byKey(
            FeuilleCoordonnees.cleChamp(ChampVersement.adressePays),
          ),
          matching: find.byType(SettingRow),
        ),
      );
    },
    champ: () => find.byType(ChampRecherche).last,
    saisie: 'zzz',
    etat: 'aucun',
  ),
  _Feuille(
    nom: 'pays_versement',
    ouvrir: (WidgetTester tester, _Vue vue, ThemeMode mode) async {
      final CandidatureDossier candidature = CandidatureDossier(
        existe: true,
        etape: EtapeCandidature.prequalification,
        etat: EtatCandidature.paiementNonDisponible,
        issue: IssueCandidature.enCours,
        version: 4,
        questionnaire: EtatQuestionnaire(envoyeLe: DateTime(2026, 11, 10)),
      );
      final FauxServiceDossier dossier = FauxServiceDossier()
        ..etatRendu = etatCandidat(candidature: candidature);
      await monterQuestionnaire(
        tester,
        port: FauxMaCandidature(),
        depart: '${Routes.attente}?onglet=academie',
        taille: vue.taille,
        echelle: vue.texte,
        themeMode: mode,
        dossier: dossier,
      );
      await toucherCle(tester, 'academie-reglages');
      await _toucher(
        tester,
        find.byKey(const ValueKey<String>('pays-versement-lien')),
      );
    },
    champ: () => find.byKey(ChoixAvecRecherche.champKey),
    saisie: 'gh',
    etat: 'recherche',
  ),
  _Feuille(
    nom: 'coran',
    ouvrir: (WidgetTester tester, _Vue vue, ThemeMode mode) async {
      await _monterHote(
        tester,
        vue,
        mode,
        _bouton(
          (BuildContext c) =>
              FeuilleNavigationCoran.ouvrir(c, onAller: (int _) {}),
        ),
        <Override>[
          souratesProvider.overrideWith((Ref _) async => souratesDuCorpus()),
          portNavigationCoranProvider.overrideWithValue(FauxNavigationCoran()),
        ],
      );
      await _toucher(tester, find.text('Ouvrir'));
    },
    champ: () => find.descendant(
      of: find.byType(AppBottomSheet),
      matching: find.byType(TextField),
    ),
    saisie: '255',
    etat: 'recherche',
  ),
  _Feuille(
    nom: 'pays_telephone',
    ouvrir: (WidgetTester tester, _Vue vue, ThemeMode mode) async {
      await _monterHote(
        tester,
        vue,
        mode,
        _bouton((BuildContext context) => choisirPays(context, 'FR')),
        const <Override>[],
      );
      await _toucher(tester, find.text('Ouvrir'));
    },
    champ: () => find.byKey(TelephoneEtape.rechercheKey),
    saisie: 'zzz',
    etat: 'aucun',
  ),
];

void main() {
  group('Capture : FLUIDITE-2, les feuilles du lot', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final _Feuille f in _feuilles) {
      for (final _Vue vue in _vues) {
        for (final (String theme, ThemeMode mode) in _themes) {
          final String suffixe = '${vue.nom}_$theme';
          testWidgets('${f.nom}_$suffixe', (WidgetTester tester) async {
            await f.ouvrir(tester, vue, mode);
            if (vue.clavier > 0) {
              await tester.showKeyboard(_saisieDe(f.champ()));
              tester.view.viewInsets = FakeViewPadding(bottom: vue.clavier);
              addTearDown(tester.view.resetViewInsets);
              await stabiliser(tester);
              await _photo(tester, '${f.nom}_${suffixe}_1_ouverte');
            } else {
              await _photo(tester, '${f.nom}_${suffixe}_1_ouverte');
            }
            await _saisir(tester, f.champ(), f.saisie);
            if (f.valider) {
              await tester.testTextInput.receiveAction(TextInputAction.done);
            }
            await tester.pump(const Duration(milliseconds: 400));
            await stabiliser(tester);
            await _photo(tester, '${f.nom}_${suffixe}_2_${f.etat}');
            if (f.premiereLigne case final Finder Function() ligne
                when vue.nom.startsWith('390')) {
              await tester.ensureVisible(ligne());
              await stabiliser(tester);
              await _photo(tester, '${f.nom}_${suffixe}_2b_premiere_ligne');
            }
            if (f.suite case final Future<void> Function(WidgetTester) suite) {
              await suite(tester);
              await _photo(tester, '${f.nom}_${suffixe}_3_${f.etatSuite}');
            }
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    // Revue adverse de 6d6bbd36 (point 6) : la phrase « Personne ne
    // correspond » en arabe, avec une recherche latine.
    for (final (String l, Size taille) in <(String, Size)>[
      ('390', const Size(390, 844)),
      ('1440', const Size(1440, 900)),
    ]) {
      testWidgets('partage_ar_$l : recherche latine sans resultat, en arabe', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              portPartagePedagogiqueProvider.overrideWithValue(
                FauxPartagePedagogique(),
              ),
              sansPersonneConnectee(),
            ],
            child: TranslationProvider(
              child: MaterialApp(
                theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
                builder: sensEtEchelle(direction: TextDirection.rtl),
                home: const Scaffold(
                  body: SingleChildScrollView(
                    padding: EdgeInsets.all(16),
                    child: GroupePartageClasse(
                      classeId: 'c1',
                      nomClasse: 'Classe An-Nour',
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await stabiliser(tester);
        await _toucher(
          tester,
          find.text(t.admin.groupes.partage.gererExceptions),
        );
        await _saisir(
          tester,
          find.byKey(FeuilleExceptionsPartage.rechercheKey),
          'zzz',
        );
        await tester.pump(const Duration(milliseconds: 400));
        await stabiliser(tester);
        expect(
          find.text(t.commun.selecteurPersonne.aucunResultat(recherche: 'zzz')),
          findsOneWidget,
        );
        await _photo(tester, 'partage_ar_${l}_clair_2_aucun');
      });
    }
  });
}
