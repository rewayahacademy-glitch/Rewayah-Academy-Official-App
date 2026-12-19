// H28 (pilote, 19/12/2026), captures : ce que lisent la direction et le
// remplacant parti pendant une seance commencee.
// - La feuille « Remplacant pour la seance » ouverte sur une seance en cours
//   (point 9) : la phrase d'avant la liste dit que l'enseignant designe est
//   prevenu d'entrer tout de suite.
// - La salle refusee au remplacant parti qui revient (point 12) : « Cette
//   seance a ete confiee a un autre enseignant pendant votre absence. »
// 1280 et 1440, francais et arabe, polices reelles. Donnees de test
// seulement. Sautees sans CAPTURE_DIR (test/capture/LISEZ-MOI.md) ; dossier
// du lot : docs/current/captures/E2E/h28-remplacement-restes.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/port_planning_direction.dart';
import 'package:rewayah_academy/core/admin/port_remplacements_direction.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/salle_attente/port_salle_attente.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/features/admin_planning/planning_page.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';

import '../features/admin_planning/session_direction.dart';
import '../support/harnais.dart';
import '../teaching_core/e/faux/faux_classe.dart';
import 'outil_capture.dart';

const String _dossier = 'h28-remplacement-restes';

class _Attente implements PortSalleAttente {
  const _Attente();

  @override
  Future<EtatAttenteSalle> lire(String seanceId) =>
      Future<EtatAttenteSalle>.value(
        const EtatAttenteSalle(situation: SituationAttente.attenteTitulaire),
      );
}

/// Une seance commencee il y a dix minutes, deja confiee a un remplacant qui
/// l'a laissee.
SeancePlanning _seanceEnCours() => SeancePlanning(
  id: 's-1',
  classe: 'Perles du Coran',
  debut: DateTime.now().subtract(const Duration(minutes: 10)),
  dureeMinutes: 45,
  statut: StatutSeance.enCours,
  enseignant: 'Maryam K.',
);

class _Planning implements PortPlanningDirection {
  @override
  Future<List<SeancePlanning>> semaine(DateTime lundi) async =>
      <SeancePlanning>[_seanceEnCours()];
}

class _Remplacements implements PortRemplacementsDirection {
  @override
  Future<BilanRemplacements> periode(DateTime debut, DateTime fin) async =>
      const BilanRemplacements(
        parTitulaire: <RemplacementsTitulaire>[],
        seances: <String, RemplacementSeanceDirection>{
          's-1': RemplacementSeanceDirection(
            seanceId: 's-1',
            etat: EtatRemplacementSeance.remplacee,
            remplacant: 'Yusuf A.',
          ),
        },
      );

  @override
  Future<List<RemplacantPossible>> possibles(String seanceId) async =>
      const <RemplacantPossible>[
        RemplacantPossible(
          id: 'e-1',
          nom: 'Aisha B.',
          identifiant: 'RA-26-4817',
          genreCompatible: true,
        ),
        RemplacantPossible(
          id: 'e-2',
          nom: 'Khadija S.',
          identifiant: 'RA-26-5123',
          genreCompatible: true,
        ),
      ];

  @override
  Future<ResultatDesignation> designer({
    required String seanceId,
    required String remplacantId,
    required bool horsGenre,
  }) async => ResultatDesignation.designe;

  @override
  Future<List<RemplacantPossible>> possiblesReaffectation(
    String groupeId,
  ) async => const <RemplacantPossible>[];

  @override
  Future<ResultatReaffectation> reaffecter({
    required String groupeId,
    required String enseignantId,
  }) async => ResultatReaffectation.reaffecte;
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  group('H28 : captures', skip: sautSansCapture, () {
    for (final Size taille in <Size>[
      const Size(1280, 800),
      const Size(1440, 900),
    ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String suffixe = '${taille.width.toInt()}_${langue.languageCode}';

        testWidgets('feuille_direction_en_cours_$suffixe', (
          WidgetTester tester,
        ) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(tester, taille, 1);
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            hoteCapture(
              PlanningPage(semaineInitiale: lundiDe(DateTime.now())),
              surcharges: <Override>[
                portPlanningDirectionProvider.overrideWithValue(_Planning()),
                portRemplacementsDirectionProvider.overrideWithValue(
                  _Remplacements(),
                ),
                horsLigneProvider.overrideWith(
                  (Ref _) => Stream<bool>.value(false),
                ),
                sessionProvider.overrideWith(SessionPlanning.new),
              ],
            ),
          );
          await stabiliser(tester);
          final Finder menu = find.bySemanticsLabel(
            t.commun.listes.actionsDe(objet: 'Perles du Coran'),
          );
          await tester.ensureVisible(menu.first);
          await tester.tap(menu.first);
          await stabiliser(tester);
          await tester.tap(
            find.text(
              t.admin.planning.remplacement.action(
                deClasse: deDevant('Perles du Coran'),
              ),
            ),
          );
          await stabiliser(tester);
          expect(
            find.text(t.admin.planning.remplacement.contexteEnCours),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          debugPrint(
            'PNG ${await capturer(tester, '$_dossier/feuille_direction_en_cours_$suffixe')}',
          );
        });

        testWidgets('salle_remplacant_confiee_autre_$suffixe', (
          WidgetTester tester,
        ) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(tester, taille, 1);
          addTearDown(tester.view.reset);
          final DateTime debut = DateTime.now().subtract(
            const Duration(minutes: 20),
          );
          await tester.pumpWidget(
            hoteCapture(
              const SallePage(seanceId: 's1'),
              surcharges: <Override>[
                sourceSessionProvider.overrideWithValue(
                  FausseSourceSession(
                    const SessionState(
                      resolue: true,
                      role: AppRole.teacher,
                      profileId: 'ens-2',
                      accountStatus: AccountStatus.active,
                      lectureProfil: LectureProfil.presente,
                    ),
                  ),
                ),
                serviceEnseignantProvider.overrideWithValue(
                  FauxServiceEnseignant()
                    ..seancesRendues = <SeanceEnseignant>[
                      SeanceEnseignant(
                        id: 's1',
                        debut: debut,
                        fin: debut.add(const Duration(minutes: 45)),
                        statut: StatutSeance.enCours,
                        nbParticipants: 3,
                        cahierDepose: false,
                        groupeId: 'g1',
                        groupeLibelle: 'Perles du Coran',
                      ),
                    ],
                ),
                servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
                serviceVideoProvider.overrideWithValue(
                  FauxServiceVideo(
                    motifARefuser: MotifRefusSalle.acces,
                    detailARefuser: DetailRefusSalle(
                      motif: MotifServeurSalle.confieeAutre,
                      finUtc: debut
                          .add(const Duration(minutes: 45))
                          .toUtc(),
                    ),
                  ),
                ),
                moteurSalleProvider.overrideWithValue(FauxMoteurSalle()),
                servicePresenceProvider.overrideWithValue(
                  FauxServicePresence(),
                ),
                portAnnonceObservationEnfantProvider.overrideWithValue(
                  FauxAnnonceObservationEnfant(observe: false),
                ),
                portAnnonceObservationProvider.overrideWithValue(
                  FauxAnnonceObservation(lignes: const <AnnonceObservation>[]),
                ),
                portSalleAttenteProvider.overrideWithValue(const _Attente()),
              ],
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text(t.a3bis.salle.confieeAutre), findsOneWidget);
          expect(tester.takeException(), isNull);
          debugPrint(
            'PNG ${await capturer(tester, '$_dossier/salle_remplacant_confiee_autre_$suffixe')}',
          );
        });
      }
    }
  });
}
