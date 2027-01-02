// L'absence annoncee d'un eleve (directeur, 01/01/2027) : le dossier, la
// feuille, le planning de la direction, la carte de l'enseignante. Personnes
// inventees. Saute sans CAPTURE_DIR :
//   CAPTURE_DIR=<dossier> flutter test --no-pub \
//     test/capture/absence_annoncee_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_planning_direction.dart';
import 'package:rewayah_academy/core/admin/port_remplacements_direction.dart';
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart'
    show GenreClasse;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/eleves_a_savoir.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/gestion_eleves/absences_eleve.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/widgets/app_card.dart';
import 'package:rewayah_academy/features/absences_eleve/correction_seance.dart';
import 'package:rewayah_academy/features/absences_eleve/section_absences_eleve.dart';
import 'package:rewayah_academy/features/accueil_famille/bloc_seance.dart';
import 'package:rewayah_academy/features/accueil_famille/carte_classe_seance.dart';
import 'package:rewayah_academy/features/admin_planning/planning_page.dart';
import 'package:rewayah_academy/features/journee/ses_eleves.dart';

import '../fixtures/tuteur/faux_seances_famille.dart';
import '../support/banc_absences_eleve.dart';
import '../support/faux_absences_eleve.dart';
import 'outil_capture.dart';

class _Lecture implements LectureElevesASavoir {
  @override
  Future<ElevesASavoir> lire(String seanceId) async => const ElevesASavoir(
    eleves: <EleveASavoir>[
      EleveASavoir(id: 'e1', prenom: 'Amina', fait: FaitEleve.absentPrevenu),
    ],
    pasDeCours: true,
  );

  @override
  Future<bool> jeSuisEnSalle(String seanceId) async => false;
}

AbsencesLues _lues() => AbsencesLues(
  eleves: <EleveEtAbsences>[
    eleveEssai(
      'Amina',
      absences: <AbsenceEleve>[
        absenceEssai(motif: 'En voyage avec sa famille'),
        absenceEssai(
          id: 'a0',
          du: 2,
          au: 2,
          etat: EtatAbsenceEleve.passee,
          seances: 0,
        ),
      ],
    ),
  ],
);

void main() {
  group('Capture : absence annoncee', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final (AppLocale langue, ThemeMode theme, double largeur)
        in const <(AppLocale, ThemeMode, double)>[
          (AppLocale.fr, ThemeMode.light, 390),
          (AppLocale.fr, ThemeMode.dark, 390),
          (AppLocale.ar, ThemeMode.light, 390),
          (AppLocale.fr, ThemeMode.light, 1280),
        ]) {
      final String suite =
          '${largeur.toInt()}-${langue.languageCode}-${theme.name}';
      Future<void> preparer(WidgetTester tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
      }

      testWidgets('dossier-$suite', (WidgetTester tester) async {
        await preparer(tester);
        await monterAbsences(
          tester,
          const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: SectionAbsencesEleve(eleveId: 'id-Amina'),
            ),
          ),
          port: FauxAbsencesEleve(_lues()),
          theme: theme,
          taille: Size(largeur, 860),
        );
        await capturerVue(tester, 'dossier-$suite');
        await tester.tap(find.byKey(SectionAbsencesEleve.cleModifier('a1')));
        await laisserAbsences(tester);
        await capturerVue(tester, 'feuille-$suite');
      });

      testWidgets('planning-$suite', (WidgetTester tester) async {
        await preparer(tester);
        final DateTime lundi = lundiDe(DateTime(2027, 1, 13));
        SeancePlanning s(String id, String c, int h, StatutSeance statut) =>
            SeancePlanning(
              id: id,
              classe: c,
              debut: DateTime(2027, 1, 12, h),
              dureeMinutes: 45,
              statut: statut,
              enseignant: 'Salma I.',
            );
        await monterAbsences(
          tester,
          PlanningPage(semaineInitiale: lundi),
          port: FauxAbsencesEleve(
            AbsencesLues(
              eleves: <EleveEtAbsences>[eleveEssai('Amina')],
              reportAnnonce: true,
            ),
          ),
          theme: theme,
          taille: Size(largeur, 1100),
          plus: <Override>[
            portPlanningDirectionProvider.overrideWithValue(
              PlanningEssai(<SeancePlanning>[
                s('s2', 'Classe du jasmin', 17, StatutSeance.annulee),
                s(
                  's3',
                  'Classe des palmiers',
                  18,
                  StatutSeance.enseignantAbsent,
                ),
                s('s4', 'Classe de la lune', 20, StatutSeance.planifiee),
              ]),
            ),
            portRemplacementsDirectionProvider.overrideWithValue(
              RemplacementsEssai(const <RemplacementSeanceDirection>[
                RemplacementSeanceDirection(
                  seanceId: 's2',
                  etat: EtatRemplacementSeance.sansEleveAbsence,
                ),
                RemplacementSeanceDirection(
                  seanceId: 's4',
                  etat: EtatRemplacementSeance.elevesAbsents,
                  absents: 1,
                ),
              ]),
            ),
          ],
        );
        await capturerVue(tester, 'planning-$suite');
        final Finder menu = find
            .bySemanticsLabel(
              t.commun.listes.actionsDe(objet: 'Classe des palmiers'),
            )
            .first;
        await tester.ensureVisible(menu);
        await tester.tap(menu);
        await laisserAbsences(tester);
        await tester.tap(
          find.text(
            t.absenceEleve.corriger.action(
              deClasse: deDevant('Classe des palmiers'),
            ),
          ),
        );
        await laisserAbsences(tester);
        await capturerVue(tester, 'corriger-$suite');
      });

      testWidgets('corriger-plusieurs-$suite', (WidgetTester tester) async {
        await preparer(tester);
        await monterAbsences(
          tester,
          Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) =>
                Scaffold(
                  body: TextButton(
                    key: const ValueKey<String>('ouvrir'),
                    onPressed: () =>
                        ouvrirCorrectionSeance(context, ref, seanceId: 's3'),
                    child: const SizedBox(width: 80, height: 48),
                  ),
                ),
          ),
          port: FauxAbsencesEleve(
            AbsencesLues(
              eleves: <EleveEtAbsences>[
                eleveEssai('Amina', absences: <AbsenceEleve>[absenceEssai()]),
                eleveEssai('Sirine'),
              ],
            ),
          ),
          theme: theme,
          taille: Size(largeur, 640),
        );
        await tester.tap(find.byKey(const ValueKey<String>('ouvrir')));
        await laisserAbsences(tester);
        await capturerVue(tester, 'corriger-plusieurs-$suite');
      });

      testWidgets('enseignante-$suite', (WidgetTester tester) async {
        await preparer(tester);
        final DateTime debut = DateTime(2027, 1, 8, 18);
        await monterAbsences(
          tester,
          Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: AppCard(
                dominante: true,
                child: SesEleves(
                  cours: SeanceEnseignant(
                    id: 's1',
                    debut: debut,
                    fin: debut.add(const Duration(minutes: 45)),
                    statut: StatutSeance.planifiee,
                    nbParticipants: 1,
                    cahierDepose: false,
                    groupeId: 'g1',
                    groupeGenre: GenreClasse.femmes,
                  ),
                  enCours: false,
                  retard: false,
                  remplacement: false,
                  preparation: null,
                  maintenant: jourAbsences,
                ),
              ),
            ),
          ),
          port: FauxAbsencesEleve(_lues()),
          theme: theme,
          taille: Size(largeur, 320),
          plus: <Override>[
            lectureElevesASavoirProvider.overrideWithValue(_Lecture()),
            presenceSeanceProvider.overrideWith(
              (Ref _, String _) =>
                  Stream<List<PresenceParticipant>?>.value(null),
            ),
            photoPersonneProvider.overrideWith((Ref _, String _) async => null),
          ],
        );
        await capturerVue(tester, 'enseignante-$suite');
      });

      testWidgets('famille-$suite', (WidgetTester tester) async {
        await preparer(tester);
        final SeanceFamille base = seanceFictive(
          debutUtc: instantServeurFige.add(const Duration(hours: 2)),
        );
        await monterAbsences(
          tester,
          Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: AppCard(
                dominante: true,
                child: RendezVousFamille(
                  surtitre: 'Amina',
                  maintenantUtc: instantServeurFige,
                  affichage: AffichageSeance.depuis(
                    SeanceFamille(
                      seanceId: base.seanceId,
                      eleveId: base.eleveId,
                      debutUtc: base.debutUtc,
                      finPrevueUtc: base.finPrevueUtc,
                      enseignant: base.enseignant,
                      statutServeur: base.statutServeur,
                      fenetre: base.fenetre,
                      absenceAnnoncee: true,
                    ),
                    maintenantServeurUtc: instantServeurFige,
                  ),
                ),
              ),
            ),
          ),
          port: FauxAbsencesEleve(_lues()),
          theme: theme,
          taille: Size(largeur, 320),
        );
        await capturerVue(tester, 'famille-$suite');
      });
    }
  });
}
