// H28, captures : ce que lit le remplacant parti pendant une seance commencee.
// La salle refusee au remplacant parti qui revient (point 12) : « Cette
// seance a ete confiee a un autre enseignant pendant votre absence. » 1280 et
// 1440, francais et arabe, polices reelles. Donnees de test seulement.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/enseignant/service_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/salle_attente/port_salle_attente.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';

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
                      finUtc: debut.add(const Duration(minutes: 45)).toUtc(),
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
