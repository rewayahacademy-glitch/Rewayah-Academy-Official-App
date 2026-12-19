// H26 (pilote, 18/12/2026), captures : la raison d'une annulation dans les
// listes et les endroits restes muets apres ELV-2-BIS : la page Classe de
// l'enseignant, l'historique de la famille, « Ma classe » de l'eleve, la
// salle refusee a l'enseignant. 390, 1280 et 1440, francais et arabe, polices
// reelles. Sautees sans CAPTURE_DIR (test/capture/LISEZ-MOI.md) ; dossier du
// lot : docs/current/captures/E2E/h26-motif-partout.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show TypePublicGroupe;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/port_remplacements.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/salle_attente/port_salle_attente.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/suivi/service_suivi.dart';
import 'package:rewayah_academy/core/tc_groupe/port_groupes.dart';
import 'package:rewayah_academy/core/tc_horloge/port_horloge_seance.dart';
import 'package:rewayah_academy/core/tc_horloge/session_clock_vm.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/features/fiche_groupe/fiche_groupe_page.dart';
import 'package:rewayah_academy/features/fiche_groupe/seances_annulees_classe.dart';
import 'package:rewayah_academy/features/journee/journee_page.dart'
    show dateLisible;
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/suivi_eleve/suivi_eleve_page.dart';

import '../features/historique/support_historique.dart';
import '../support/harnais.dart';
import '../teaching_core/a/faux/faux_groupes.dart' show PortHorlogeMuet;
import '../teaching_core/e/faux/faux_classe.dart';
import 'outil_capture.dart';

const String _dossier = 'h26-motif-partout';

const String _long =
    'Les élèves de cette classe rejoignent la classe du mardi à 18 h, avec '
    'le même enseignant, dès la semaine prochaine. Les familles ont reçu un '
    'message avec le nouvel horaire et le lien de la nouvelle classe.';

class _Attente implements PortSalleAttente {
  const _Attente();

  @override
  Future<EtatAttenteSalle> lire(String seanceId) =>
      Future<EtatAttenteSalle>.value(
        const EtatAttenteSalle(situation: SituationAttente.attenteTitulaire),
      );
}

SeanceEnseignant _seanceEns(
  String id,
  DateTime debut, {
  StatutSeance statut = StatutSeance.annulee,
  MotifAnnulation? motif,
}) => SeanceEnseignant(
  id: id,
  debut: debut,
  fin: debut.add(const Duration(minutes: 45)),
  statut: statut,
  nbParticipants: 3,
  cahierDepose: false,
  groupeId: 'g1',
  groupeLibelle: 'Perles du Coran',
  motifAnnulation: motif,
);

Seance _seanceEleve(
  String id,
  DateTime debut, {
  StatutSeance statut = StatutSeance.annulee,
  MotifAnnulation? motif,
}) => Seance(
  id: id,
  debut: debut,
  fin: debut.add(const Duration(minutes: 45)),
  statut: statut,
  eleveId: 'eleve-1',
  elevePrenom: 'Sofia',
  eleveIdentifiant: 'RA-26-0001',
  enseignantId: 'ens-1',
  enseignantPrenom: 'Maryam',
  enseignantIdentifiant: 'RA-26-4817',
  motifAnnulation: motif,
);

void main() {
  setUpAll(chargerPolicesDuDepot);
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  group('H26 : captures', skip: sautSansCapture, () {
    for (final Size taille in <Size>[
      const Size(390, 844),
      const Size(1280, 800),
      const Size(1440, 900),
    ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String suffixe = '${taille.width.toInt()}_${langue.languageCode}';

        testWidgets('classe_enseignant_$suffixe', (WidgetTester tester) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(tester, taille, 1);
          addTearDown(tester.view.reset);
          final DateTime maintenant = DateTime.now();
          // Le creneau de la Classe : le mercredi a 17:00 ; la premiere
          // seance annulee est le prochain mercredi, la suivante une semaine
          // plus tard, la seance vivante la semaine d'apres.
          final int jours = (DateTime.wednesday - maintenant.weekday + 7) % 7;
          final DateTime demain = DateTime(
            maintenant.year,
            maintenant.month,
            maintenant.day + (jours == 0 ? 7 : jours),
            17,
          );
          final DateTime prochaine = demain.add(const Duration(days: 14));
          final SessionClockVM horloge = SessionClockVM.depuisFenetre(
            fenetre: FenetreSeance(
              debutUtc: prochaine.toUtc(),
              finPrevueUtc: prochaine.add(const Duration(minutes: 45)).toUtc(),
              fenetreAcces: const Duration(minutes: 20),
              graceApresFin: const Duration(minutes: 15),
            ),
            maintenantServeurUtc: maintenant.toUtc(),
            sessionId: 'vivante',
            horlogeUtilisateur: HorlogeAffichee(
              fuseauIana: 'Europe/Paris',
              libelleVille: 'Paris',
              heureLocaleRendue: '17:00',
              dateLocaleRendue: dateLisible(prochaine),
            ),
          );
          await tester.pumpWidget(
            hoteCapture(
              const FicheGroupePage(groupeId: 'g1'),
              surcharges: <Override>[
                serviceEnseignantProvider.overrideWithValue(
                  FauxServiceEnseignant()
                    ..groupesRendus = <GroupeEnseignant>[
                      GroupeEnseignant(
                        id: 'g1',
                        libelle: 'Perles du Coran',
                        type: TypePublicGroupe.enfant,
                        seuilMax: 5,
                        creneau: const Creneau(
                          jour: 3,
                          heure: 17,
                          fuseau: 'Europe/Paris',
                        ),
                        nbMembres: 0,
                        creeLe: DateTime(2026, 9, 1),
                      ),
                    ]
                    ..membresRendus = <String, List<MembreSeance>>{
                      'g1': const <MembreSeance>[],
                    }
                    ..seancesRendues = <SeanceEnseignant>[
                      _seanceEns(
                        'a1',
                        demain,
                        motif: const MotifAnnulation(
                          code: CodeMotifAnnulation.accesSuspendu,
                        ),
                      ),
                      _seanceEns(
                        'a2',
                        demain.add(const Duration(days: 7)),
                        motif: const MotifAnnulation(texte: _long),
                      ),
                      _seanceEns(
                        'vivante',
                        prochaine,
                        statut: StatutSeance.planifiee,
                      ),
                    ],
                ),
                serviceReseauProvider.overrideWithValue(FauxServiceReseau()),
                groupeProvider('g1').overrideWith((Ref _) async => null),
                portHorlogeSeanceProvider.overrideWithValue(
                  const PortHorlogeMuet(),
                ),
                horlogeClasseLueProvider('g1')
                    .overrideWith((Ref _) async => horloge),
                horlogeGroupeProvider('g1').overrideWith(
                  (Ref _) => Stream<SessionClockVM>.value(horloge),
                ),
                offresCommunesProvider.overrideWith(
                  (Ref _) =>
                      Stream<List<OffreCommune>>.value(const <OffreCommune>[]),
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(SeancesAnnuleesClasse.cle), findsOneWidget);
          expect(tester.takeException(), isNull);
          debugPrint(
            'PNG ${await capturer(tester, '$_dossier/classe_enseignant_$suffixe')}',
          );
        });

        testWidgets('historique_famille_$suffixe', (WidgetTester tester) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          await monterHistorique(
            tester,
            taille: taille,
            seances: <Seance>[
              for (final Seance s in seancesFoyerA)
                if (s.id == 's-annulee')
                  Seance(
                    id: s.id,
                    debut: s.debut,
                    fin: s.fin,
                    statut: s.statut,
                    eleveId: s.eleveId,
                    elevePrenom: s.elevePrenom,
                    eleveIdentifiant: s.eleveIdentifiant,
                    enseignantId: s.enseignantId,
                    enseignantPrenom: s.enseignantPrenom,
                    enseignantIdentifiant: s.enseignantIdentifiant,
                    motifAnnulation: const MotifAnnulation(
                      code: CodeMotifAnnulation.accesSuspendu,
                    ),
                  )
                else
                  s,
            ],
          );
          await toucherDestination(tester, t.nav.tuteur.suivi);
          final Finder ligne = find.byKey(
            const ValueKey<String>('seance-s-annulee-foyer-a-eleve-1'),
          );
          await tester.ensureVisible(ligne);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          debugPrint(
            'PNG ${await capturerVue(tester, '$_dossier/historique_famille_$suffixe')}',
          );
        });

        testWidgets('ma_classe_eleve_$suffixe', (WidgetTester tester) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(tester, taille, 1);
          addTearDown(tester.view.reset);
          final DateTime maintenant = DateTime(2026, 12, 18, 20);
          await tester.pumpWidget(
            hoteCapture(
              SuiviElevePage(horloge: () => maintenant),
              surcharges: <Override>[
                serviceSuiviProvider.overrideWithValue(
                  FauxServiceSuivi(
                    seancesRendues: <Seance>[
                      _seanceEleve(
                        's3',
                        DateTime(2026, 12, 17, 17),
                        motif: const MotifAnnulation(
                          code: CodeMotifAnnulation.aucunEleve,
                        ),
                      ),
                      _seanceEleve(
                        's2',
                        DateTime(2026, 12, 15, 17),
                        motif: const MotifAnnulation(texte: _long),
                      ),
                      _seanceEleve(
                        's1',
                        DateTime(2026, 12, 10, 17),
                        statut: StatutSeance.terminee,
                      ),
                    ],
                    presencesRendues: const <PresenceParticipant>[],
                  ),
                ),
                sansPersonneConnectee(),
              ],
            ),
          );
          await tester.pumpAndSettle();
          final Finder raison = find.byKey(cleRaisonSuiviEleve).first;
          await tester.ensureVisible(raison);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          debugPrint(
            'PNG ${await capturer(tester, '$_dossier/ma_classe_eleve_$suffixe')}',
          );
        });

        testWidgets('salle_enseignant_annulee_$suffixe', (
          WidgetTester tester,
        ) async {
          masquerRubanDebug();
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(tester, taille, 1);
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            hoteCapture(
              const SallePage(seanceId: 's1'),
              surcharges: <Override>[
                sourceSessionProvider.overrideWithValue(
                  FausseSourceSession(
                    const SessionState(
                      resolue: true,
                      role: AppRole.teacher,
                      profileId: 'ens-1',
                      accountStatus: AccountStatus.active,
                      lectureProfil: LectureProfil.presente,
                    ),
                  ),
                ),
                serviceEnseignantProvider.overrideWithValue(
                  FauxServiceEnseignant()
                    ..seancesRendues = <SeanceEnseignant>[
                      _seanceEns(
                        's1',
                        DateTime.now(),
                        motif: const MotifAnnulation(
                          code: CodeMotifAnnulation.aucunEleve,
                        ),
                      ),
                    ],
                ),
                servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
                serviceVideoProvider.overrideWithValue(
                  FauxServiceVideo(
                    motifARefuser: MotifRefusSalle.acces,
                    detailARefuser: const DetailRefusSalle(
                      motif: MotifServeurSalle.annulee,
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
          expect(find.text(t.salle.refusAnnulee), findsOneWidget);
          expect(tester.takeException(), isNull);
          debugPrint(
            'PNG ${await capturer(tester, '$_dossier/salle_enseignant_annulee_$suffixe')}',
          );
        });
      }
    }
  });
}
