// Captures : la salle de l'eleve seul (remplacant recherche, remplacant qui
// arrive a l'enfant, seance reportee a une date fixee, seance annulee et son
// motif) et le bloc seance de la famille (seance annulee, motif long resume
// puis « Lire la suite »), 390, 1280 et 1440, francais et arabe.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/salle_attente/port_salle_attente.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/accueil_famille/bloc_seance.dart';
import 'package:rewayah_academy/features/accueil_famille/carte_classe_seance.dart';
import 'package:rewayah_academy/features/salle/salle_page.dart';

import '../support/harnais.dart';
import '../teaching_core/e/faux/faux_classe.dart';
import 'outil_capture.dart';

class _Port implements PortSalleAttente {
  const _Port(this.etat);

  final EtatAttenteSalle etat;

  @override
  Future<EtatAttenteSalle> lire(String seanceId) =>
      Future<EtatAttenteSalle>.value(etat);
}

AccesSalle _acces() => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: 'student',
  capacites: const CapacitesSalle(
    peutPublier: true,
    peutPublierVideo: true,
    peutPublierDonnees: false,
    peutRecevoir: true,
    invisible: false,
  ),
  expireLe: DateTime.now().add(const Duration(minutes: 10)),
);

const String _motifLong =
    'Les élèves de cette classe rejoignent la classe du mardi à 18 h, avec '
    'le même enseignant, dès la semaine prochaine. Les familles ont reçu un '
    'message avec le nouvel horaire et le lien de la nouvelle classe.';

void main() {
  setUpAll(chargerPolicesDuDepot);
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  final Map<String, (EtatAttenteSalle, bool)> etats =
      <String, (EtatAttenteSalle, bool)>{
        'cherche': (
          const EtatAttenteSalle(situation: SituationAttente.remplacantCherche),
          false,
        ),
        'arrive_enfant': (
          const EtatAttenteSalle(situation: SituationAttente.remplacantArrive),
          true,
        ),
        'reportee_fixee': (
          EtatAttenteSalle(
            situation: SituationAttente.reportee,
            nouvelleDebut: DateTime(2026, 12, 22, 18),
          ),
          false,
        ),
        'annulee': (
          const EtatAttenteSalle(
            situation: SituationAttente.annulee,
            motif: MotifAnnulation(texte: 'Fermeture exceptionnelle'),
          ),
          false,
        ),
        // Un cours individuel ne se dit jamais « classe » (24/12/2026).
        'cours_arrete': (
          const EtatAttenteSalle(
            situation: SituationAttente.annulee,
            motif: MotifAnnulation(code: CodeMotifAnnulation.coursArrete),
          ),
          false,
        ),
      };

  group('ELV-2-BIS : captures', skip: sautSansCapture, () {
    for (final Size taille in <Size>[
      const Size(390, 844),
      const Size(1280, 800),
      const Size(1440, 900),
    ]) {
      for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
        final String suffixe = '${taille.width.toInt()}_${langue.languageCode}';
        for (final MapEntry<String, (EtatAttenteSalle, bool)> cas
            in etats.entries) {
          final String nom = 'salle_${cas.key}_$suffixe';
          testWidgets(nom, (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(langue));
            fixerVueCapture(tester, taille, 1);
            addTearDown(tester.view.reset);
            final FauxMoteurSalle moteur = FauxMoteurSalle()
              ..avecImage.add('e0');
            await tester.pumpWidget(
              hoteCapture(
                SallePage(seanceId: 's1', tutoiement: cas.value.$2),
                surcharges: <Override>[
                  sourceSessionProvider.overrideWithValue(
                    FausseSourceSession(
                      const SessionState(
                        resolue: true,
                        role: AppRole.student,
                        profileId: 'e0',
                        accountStatus: AccountStatus.active,
                        lectureProfil: LectureProfil.presente,
                      ),
                    ),
                  ),
                  servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
                  serviceVideoProvider.overrideWithValue(
                    FauxServiceVideo(acces0: _acces()),
                  ),
                  moteurSalleProvider.overrideWithValue(moteur),
                  servicePresenceProvider.overrideWithValue(
                    FauxServicePresence(),
                  ),
                  portAnnonceObservationEnfantProvider.overrideWithValue(
                    FauxAnnonceObservationEnfant(observe: false),
                  ),
                  portAnnonceObservationProvider.overrideWithValue(
                    FauxAnnonceObservation(
                      lignes: const <AnnonceObservation>[],
                    ),
                  ),
                  portSalleAttenteProvider.overrideWithValue(
                    _Port(cas.value.$1),
                  ),
                ],
              ),
            );
            await tester.pumpAndSettle();
            moteur.publier(const <ParticipantSalle>[
              ParticipantSalle(
                identite: 'e0',
                nom: 'Yasmine',
                role: 'student',
                estLocal: true,
                micro: true,
                camera: true,
                parle: false,
                qualite: QualiteLien.bonne,
              ),
            ]);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            debugPrint('PNG ${await capturer(tester, nom)}');
          });
        }

        final String nomFamille = 'famille_annulee_$suffixe';
        testWidgets(nomFamille, (WidgetTester tester) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          fixerVueCapture(tester, Size(taille.width, 640), 1);
          addTearDown(tester.view.reset);
          final DateTime base = DateTime.utc(2026, 12, 18, 16);
          final AffichageSeance affichage = AffichageSeance.depuis(
            SeanceFamille(
              seanceId: 's14',
              eleveId: 'e1',
              debutUtc: base.add(const Duration(hours: 2)),
              finPrevueUtc: base.add(const Duration(hours: 2, minutes: 45)),
              enseignant: const EnseignantSeance(prenom: 'Maryam'),
              statutServeur: StatutSeance.annulee,
              motifAnnulation: const MotifAnnulation(
                code: CodeMotifAnnulation.classeFermee,
                texte: _motifLong,
              ),
            ),
            maintenantServeurUtc: base,
          );
          await tester.pumpWidget(
            hoteCapture(
              Align(
                alignment: AlignmentDirectional.topStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: RendezVousFamille(surtitre: 'Yanis', maintenantUtc: base, affichage: affichage,),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(ClesSeance.motif), findsOneWidget);
          debugPrint('PNG ${await capturer(tester, nomFamille)}');
        });
      }
    }
  });
}
