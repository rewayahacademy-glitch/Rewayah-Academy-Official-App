// FLUIDITE-2, revue finale de #821 (pilote, 04/12/2026, point 2) : captures
// R3 a 412 et 1280 de chaque feuille du bas touchee par le lot, montee par son
// vrai chemin (page ou geste qui l'ouvre). Jamais sans `CAPTURE_DIR`
// (test/capture/LISEZ-MOI.md).
//
//   CAPTURE_DIR=docs/current/captures/E2E/FLUIDITE-2 \
//     flutter test test/capture/fluidite_2_feuilles_capture_test.dart
//
// La liste des pays de l'inscription (telephone_etape) a son propre fichier
// (fluidite_2_capture_test.dart), la navigation du Coran est capturee par
// test/features/sommaire_sourates_lecteurs_test.dart.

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
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_corrections_comptes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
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
import 'package:rewayah_academy/features/paiements_recus/feuille_coordonnees.dart';
import 'package:rewayah_academy/features/paiements_recus/recevoir_paiements_page.dart';

import '../features/candidature/hote_candidature.dart';
import '../features/paiements_recus/faux_versement.dart';
import '../fixtures/candidature/faux_ma_candidature.dart';
import '../fixtures/ped_apres/faux_partage_pedagogique.dart';
import '../router/support_routeur.dart' show sessionActive;
import '../support/calendrier_pauses_faux.dart';
import '../support/gestion_eleves/faux_eleves_familles.dart';
import '../support/harnais.dart';
import '../support/monter_admin_demo.dart' show monterAdminDemo;
import '../support/monter_recrutement.dart';
import '../support/sens_et_echelle.dart';
import 'outil_capture.dart';

const List<(String, Size)> _tailles = <(String, Size)>[
  ('412', Size(412, 915)),
  ('1280', Size(1280, 800)),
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

Future<void> _saisir(WidgetTester tester, Finder champ, String texte) async {
  final Finder saisie = find.descendant(
    of: champ,
    matching: find.byType(TextField),
    matchRoot: true,
  );
  await tester.enterText(saisie.first, texte);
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

void main() {
  group('Capture : FLUIDITE-2, les feuilles du lot', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final (String l, Size taille) in _tailles) {
      testWidgets('partage_$l : exceptions de partage, recherche fixe', (
        WidgetTester tester,
      ) async {
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          hote(
            const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: GroupePartageClasse(
                  classeId: 'c1',
                  nomClasse: 'Classe An-Nour',
                ),
              ),
            ),
            surcharges: <Override>[
              portPartagePedagogiqueProvider.overrideWithValue(
                FauxPartagePedagogique(),
              ),
              sansPersonneConnectee(),
            ],
          ),
        );
        await stabiliser(tester);
        await _toucher(
          tester,
          find.text(t.admin.groupes.partage.gererExceptions),
        );
        await _photo(tester, 'partage_1_ouverte_$l');
        await _saisir(
          tester,
          find.byKey(FeuilleExceptionsPartage.rechercheKey),
          'zzz',
        );
        await tester.pump(const Duration(milliseconds: 400));
        await stabiliser(tester);
        await _photo(tester, 'partage_2_aucun_$l');
      });

      // Revue adverse de 6d6bbd36 (point 6) : la phrase « Personne ne
      // correspond » en arabe, avec une recherche latine.
      testWidgets('partage_ar_$l : recherche latine sans resultat, en arabe', (
        WidgetTester tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.ar));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        fixerVueCapture(tester, taille, 1);
        // L'application entiere en arabe, de droite a gauche : la feuille
        // vit dans l'Overlay de l'application, hors de l'ecran.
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
        await _photo(tester, 'partage_2_aucun_ar_$l');
      });

      testWidgets('exception_pause_$l : recherche fixe, puis eleve choisi', (
        WidgetTester tester,
      ) async {
        await monterAdminDemo(
          tester,
          route: Routes.adminPedagogieCalendrier,
          taille: taille,
          plus: <Override>[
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
        await _photo(tester, 'exception_pause_1_ouverte_$l');
        await _saisir(tester, find.byKey(cleRechercheExceptionPause), 'Om');
        await _photo(tester, 'exception_pause_2_resultats_$l');
        await _toucher(tester, find.text('Omar Saidi').last);
        await _photo(tester, 'exception_pause_3_eleve_choisi_$l');
      });

      testWidgets('rattacher_$l : recherche fixe, puis famille choisie', (
        WidgetTester tester,
      ) async {
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          hote(
            Builder(
              builder: (BuildContext context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => FeuilleCorrection.ouvrir(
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
                    child: const Text('Ouvrir'),
                  ),
                ),
              ),
            ),
            surcharges: <Override>[
              portFamillesProvider.overrideWithValue(
                FauxFamilles(
                  familles: <LigneFamille>[
                    for (int i = 1; i <= 6; i++) _famille(i),
                  ],
                ),
              ),
              serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
            ],
          ),
        );
        await stabiliser(tester);
        await _toucher(tester, find.text('Ouvrir'));
        await _photo(tester, 'rattacher_1_ouverte_$l');
        await _saisir(
          tester,
          find.byKey(const ValueKey<String>('correction-recherche-famille')),
          'Benali',
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await stabiliser(tester);
        await _photo(tester, 'rattacher_2_resultats_$l');
        await _toucher(
          tester,
          find.byKey(const ValueKey<String>('correction-famille-f2')),
        );
        await _photo(tester, 'rattacher_3_famille_choisie_$l');
      });

      testWidgets('presentation_familles_$l : pays de residence', (
        WidgetTester tester,
      ) async {
        await monterRecrutement(
          tester,
          chemin: '/enseignant/profil/presentation',
          ecran: (_) => const PresentationFamillesPage(),
          autres: <String>['/enseignant/profil'],
          surcharges: <Override>[
            portPresentationEnseignantProvider.overrideWithValue(
              _Presentation(),
            ),
          ],
          largeur: taille.width,
          hauteur: taille.height,
        );
        await _toucher(
          tester,
          find.byKey(const ValueKey<String>('presentation-residence')),
        );
        await _photo(tester, 'presentation_familles_1_ouverte_$l');
        await _saisir(tester, find.byType(ChampRecherche), 'zzz');
        await _photo(tester, 'presentation_familles_2_aucun_$l');
      });

      testWidgets('avis_public_$l : pays', (WidgetTester tester) async {
        final DateTime maintenant = DateTime(2026, 10, 19, 10);
        await monterRecrutement(
          tester,
          chemin: '/avis/:jeton',
          depart: '/avis/ouvert',
          ecran: (state) =>
              AvisPublicPage(jeton: state.pathParameters['jeton']!),
          surcharges: <Override>[
            portAvisProvider.overrideWithValue(
              AvisDemonstration(
                ouverts: const <String>{'ouvert'},
                maintenant: () => maintenant,
              ),
            ),
            horlogeAvisProvider.overrideWithValue(() => maintenant),
          ],
          largeur: taille.width,
          hauteur: taille.height,
        );
        await _toucher(tester, find.byKey(AvisPublicPage.paysKey));
        await _photo(tester, 'avis_public_1_ouverte_$l');
        await _saisir(tester, find.byKey(AvisPublicPage.rechercheKey), 'zzz');
        await _photo(tester, 'avis_public_2_aucun_$l');
      });

      testWidgets('coordonnees_$l : pays du compte', (
        WidgetTester tester,
      ) async {
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          hoteCapture(
            const RecevoirPaiementsPage(),
            surcharges: <Override>[
              sourceSessionProvider.overrideWithValue(
                FausseSourceSession(sessionActive(AppRole.teacher)),
              ),
              horsLigneProvider.overrideWith(
                (Ref _) => Stream<bool>.value(false),
              ),
              portCoordonneesVersementProvider.overrideWithValue(
                FauxCoordonnees(),
              ),
              portVersementsPaieProvider.overrideWithValue(FauxVersements()),
            ],
          ),
        );
        await stabiliser(tester);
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
        await _photo(tester, 'coordonnees_1_ouverte_$l');
      });

      testWidgets('pays_versement_$l : panneau du versement', (
        WidgetTester tester,
      ) async {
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
          taille: taille,
          dossier: dossier,
        );
        await toucherCle(tester, 'academie-reglages');
        await _toucher(
          tester,
          find.byKey(const ValueKey<String>('pays-versement-lien')),
        );
        await _photo(tester, 'pays_versement_1_ouvert_$l');
        await _saisir(tester, find.byKey(ChoixAvecRecherche.champKey), 'gh');
        await _photo(tester, 'pays_versement_2_recherche_$l');
      });
    }
  });
}
