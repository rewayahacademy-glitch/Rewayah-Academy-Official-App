// Dans la salle, l'eleve et le tuteur qui observe lisent ce qui se passe
// vraiment, tel que le serveur le rend (`salle_etat_attente`) : un remplacant
// recherche, un remplacant qui arrive, la seance reportee (et sa nouvelle date
// quand elle est fixee), la seance annulee et son motif. Aucune promesse de
// delai, jamais « rattrapage » ; l'enfant est tutoye. Sans source, la salle
// garde sa phrase d'avant.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/capacite_indisponible.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/presence/service_presence.dart';
import 'package:rewayah_academy/core/salle_attente/port_salle_attente.dart';
import 'package:rewayah_academy/core/seance_annulee/motif_annulation.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_observation/port_annonce_observation.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/pre_vol.dart';
import 'package:rewayah_academy/core/video/service_video.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/core/vivant/entree/praxis_pancarte.dart';
import 'package:rewayah_academy/features/admin_planning/feuille_nouvelle_date.dart'
    show quandSeanceReportee;
import 'package:rewayah_academy/features/salle/salle_page.dart';
import 'package:rewayah_academy/features/salle/scene_classe.dart';

import '../../capture/outil_capture.dart'
    show chargerPolicesDuDepot, fixerVueCapture, hoteCapture;
import '../../support/harnais.dart';
import '../../teaching_core/e/faux/faux_classe.dart';

/// Le faux port : rend [etat] (ou jette [erreur]) et compte les lectures.
class FausseSalleAttente implements PortSalleAttente {
  FausseSalleAttente(this.etat);

  EtatAttenteSalle etat;
  Object? erreur;
  int lectures = 0;

  @override
  Future<EtatAttenteSalle> lire(String seanceId) {
    lectures++;
    final Object? e = erreur;
    if (e != null) return Future<EtatAttenteSalle>.error(e);
    return Future<EtatAttenteSalle>.value(etat);
  }
}

AccesSalle _acces(String role) => AccesSalle(
  urlServeur: 'wss://exemple.invalid',
  jeton: 'jeton.signe',
  nomSalle: 'r_0123456789abcdef0123456789abcdef',
  fournisseur: FournisseurVideo.cloud,
  role: role,
  capacites: CapacitesSalle(
    peutPublier: role != 'guardian_observer',
    peutPublierVideo: role != 'guardian_observer',
    peutPublierDonnees: false,
    peutRecevoir: true,
    invisible: false,
  ),
  expireLe: DateTime.now().add(const Duration(minutes: 10)),
);

ParticipantSalle _local(String role) => ParticipantSalle(
  identite: role == 'guardian_observer' ? 'g0' : 'e0',
  nom: role == 'guardian_observer' ? 'Samira' : 'Yasmine',
  role: role,
  estLocal: true,
  micro: role != 'guardian_observer',
  camera: role != 'guardian_observer',
  parle: false,
  qualite: QualiteLien.bonne,
);

/// Monte la salle, seul dedans, avec [port] comme source de l'attente.
Future<FauxMoteurSalle> _seul(
  WidgetTester tester, {
  required PortSalleAttente port,
  String role = 'student',
  Size taille = const Size(1280, 800),
  bool tutoiement = false,
  FauxServiceVideo? video,
}) async {
  fixerVueCapture(tester, taille, 1);
  final bool tuteur = role == 'guardian_observer';
  final FauxMoteurSalle moteur = FauxMoteurSalle()
    ..avecImage.addAll(<String>['e0']);
  await tester.pumpWidget(
    hoteCapture(
      SallePage(seanceId: 's1', tutoiement: tutoiement),
      surcharges: <Override>[
        sourceSessionProvider.overrideWithValue(
          FausseSourceSession(
            SessionState(
              resolue: true,
              role: tuteur ? AppRole.guardian : AppRole.student,
              profileId: tuteur ? 'g0' : 'e0',
              accountStatus: AccountStatus.active,
              lectureProfil: LectureProfil.presente,
            ),
          ),
        ),
        servicePreVolProvider.overrideWithValue(FauxServicePreVol()),
        serviceVideoProvider.overrideWithValue(
          video ?? FauxServiceVideo(acces0: _acces(role)),
        ),
        moteurSalleProvider.overrideWithValue(moteur),
        servicePresenceProvider.overrideWithValue(FauxServicePresence()),
        portAnnonceObservationEnfantProvider.overrideWithValue(
          FauxAnnonceObservationEnfant(observe: false),
        ),
        portAnnonceObservationProvider.overrideWithValue(
          FauxAnnonceObservation(lignes: const <AnnonceObservation>[]),
        ),
        portSalleAttenteProvider.overrideWithValue(port),
      ],
    ),
  );
  await tester.pumpAndSettle();
  moteur.publier(<ParticipantSalle>[_local(role)]);
  await tester.pumpAndSettle();
  return moteur;
}

/// Un serveur qui n'a pas encore repondu.
class _PortLent implements PortSalleAttente {
  final Completer<EtatAttenteSalle> reponse = Completer<EtatAttenteSalle>();

  @override
  Future<EtatAttenteSalle> lire(String seanceId) => reponse.future;
}

const ParticipantSalle _camarade = ParticipantSalle(
  identite: 'e1',
  nom: 'Ilyes',
  role: 'student',
  estLocal: false,
  micro: false,
  camera: false,
  parle: false,
  qualite: QualiteLien.bonne,
);

const ParticipantSalle _enseignant = ParticipantSalle(
  identite: 'p1',
  nom: 'Idris',
  role: 'teacher',
  estLocal: false,
  micro: true,
  camera: false,
  parle: false,
  qualite: QualiteLien.bonne,
);

const EtatAttenteSalle _enClasse = EtatAttenteSalle(
  situation: SituationAttente.attenteTitulaire,
  enseignantPresent: true,
  enseignantVenu: true,
);
const EtatAttenteSalle _cherche = EtatAttenteSalle(
  situation: SituationAttente.remplacantCherche,
);
const EtatAttenteSalle _arrive = EtatAttenteSalle(
  situation: SituationAttente.remplacantArrive,
);

void main() {
  setUpAll(chargerPolicesDuDepot);

  group('EtatAttenteSalle.depuisJson', () {
    test('chaque etat du serveur se lit, le motif seulement annulee', () {
      expect(
        EtatAttenteSalle.depuisJson(const <String, dynamic>{
          'etat': 'attente_titulaire',
        }).situation,
        SituationAttente.attenteTitulaire,
      );
      expect(
        EtatAttenteSalle.depuisJson(const <String, dynamic>{
          'etat': 'remplacant_cherche',
          'depuis': '2026-12-18T17:58:00Z',
        }).depuis,
        DateTime.utc(2026, 12, 18, 17, 58).toLocal(),
      );
      final EtatAttenteSalle reportee = EtatAttenteSalle.depuisJson(
        const <String, dynamic>{
          'etat': 'reportee',
          'nouvelle_debut': '2026-12-22T18:00:00Z',
          'motif': 'ne se lit pas ici',
        },
      );
      expect(reportee.situation, SituationAttente.reportee);
      expect(reportee.nouvelleDebut, DateTime.utc(2026, 12, 22, 18).toLocal());
      expect(reportee.motif, isNull);
      final EtatAttenteSalle annulee = EtatAttenteSalle.depuisJson(
        const <String, dynamic>{
          'etat': 'annulee',
          'motif': 'Fêtes de fin d année',
          'motif_code': null,
        },
      );
      expect(annulee.situation, SituationAttente.annulee);
      expect(annulee.motif?.texte, 'Fêtes de fin d année');
      expect(annulee.motif?.code, isNull);
    });

    test('un etat inconnu est une erreur, jamais une attente inventee', () {
      expect(
        () => EtatAttenteSalle.depuisJson(const <String, dynamic>{
          'etat': 'autre',
        }),
        throwsFormatException,
      );
    });
  });

  group('MotifAnnulation : un code connu se traduit, un texte libre reste', () {
    test('rien ecrit : pas de motif', () {
      expect(MotifAnnulation.depuis(texte: '  ', code: null), isNull);
      expect(
        phraseMotifAnnulation(null, pour: LecteurMotif.famille),
        t.etat.motifNonCommunique,
      );
    });

    test('acces suspendu : une phrase par lecteur, l enfant tutoye, '
        'sans argent', () {
      final MotifAnnulation m = MotifAnnulation.depuis(code: 'acces_suspendu')!;
      expect(
        m.phrase(pour: LecteurMotif.enseignant),
        t.etat.motifs.accesSuspenduEnseignant,
      );
      expect(
        m.phrase(pour: LecteurMotif.famille),
        t.etat.motifs.accesSuspenduFamille,
      );
      final String enfant = m.phrase(pour: LecteurMotif.enfant);
      expect(enfant, t.etat.motifs.accesSuspenduEnfant);
      expect(enfant, contains('Ton '));
      for (final String mot in <String>['pai', 'factur', r'$', '€']) {
        expect(enfant.toLowerCase(), isNot(contains(mot)));
      }
    });

    test('aucun eleve, classe fermee avec ou sans texte, texte libre', () {
      expect(
        MotifAnnulation.depuis(code: 'aucun_eleve')!
            .phrase(pour: LecteurMotif.enseignant),
        t.etat.motifs.aucunEleve,
      );
      expect(
        MotifAnnulation.depuis(code: 'classe_fermee')!
            .phrase(pour: LecteurMotif.famille),
        t.etat.motifs.classeFermee,
      );
      expect(
        MotifAnnulation.depuis(
          code: 'classe_fermee',
          texte: 'Fin de l année',
        )!.phrase(pour: LecteurMotif.famille),
        t.etat.motifs.classeFermeeAvec(motif: isolerSens('Fin de l année')),
      );
      // Un cours individuel arrete : jamais « classe ».
      for (final String? texte in <String?>[null, 'Fin de l année']) {
        for (final LecteurMotif pour in LecteurMotif.values) {
          final String dit = MotifAnnulation.depuis(
            code: 'cours_arrete',
            texte: texte,
          )!.phrase(pour: pour);
          expect(
            dit,
            texte == null
                ? t.etat.motifs.coursArrete
                : t.etat.motifs.coursArreteAvec(motif: isolerSens(texte)),
          );
          expect(dit.toLowerCase(), isNot(contains('classe')));
        }
      }
      expect(
        MotifAnnulation.depuis(texte: 'Changement de jour')!
            .phrase(pour: LecteurMotif.enseignant),
        isolerSens('Changement de jour'),
      );
    });
  });

  group('l eleve entre : jamais « pas encore arrive » a tort', () {
    testWidgets('le serveur n a pas encore repondu : rien n est affirme', (
      WidgetTester tester,
    ) async {
      final _PortLent port = _PortLent();
      await _seul(tester, port: port);
      expect(find.text(t.salle.arrivee.titre), findsOneWidget);
      expect(find.text(t.salle.seulEnseignant), findsNothing);
      expect(find.text(t.salle.pancarte.enseignantPasEncore), findsNothing);
      port.reponse.complete(
        const EtatAttenteSalle(
          situation: SituationAttente.attenteTitulaire,
          enseignantPresent: false,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.salle.arrivee.titre), findsNothing);
      expect(find.text(t.salle.pancarte.enseignantPasEncore), findsOneWidget);
    });

    testWidgets('l enseignant est en classe, son image arrive : c est dit', (
      WidgetTester tester,
    ) async {
      await _seul(tester, port: FausseSalleAttente(_enClasse));
      expect(find.text(t.classe.enseignantEnClasse.present), findsOneWidget);
      expect(find.text(t.salle.arrivee.imageArrive), findsOneWidget);
      expect(find.text(t.salle.seulEnseignant), findsNothing);
      expect(find.byType(PraxisPancarte), findsNothing);
    });

    testWidgets('un camarade parait avant l enseignant : aucune annonce '
        'd absence tant que le serveur le dit en classe', (
      WidgetTester tester,
    ) async {
      final FausseSalleAttente port = FausseSalleAttente(_enClasse);
      final FauxMoteurSalle moteur = await _seul(tester, port: port);
      moteur.publier(<ParticipantSalle>[_local('student'), _camarade]);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(t.salle.seulEnseignant), findsNothing);
      // Il n'y est plus : l'annonce vient a la relecture.
      port.etat = const EtatAttenteSalle(
        situation: SituationAttente.attenteTitulaire,
        enseignantPresent: false,
      );
      await tester.pump(const Duration(seconds: 21));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(t.salle.seulEnseignant), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('le serveur ne repond jamais : 20 s, puis la scene d avant', (
      WidgetTester tester,
    ) async {
      await _seul(tester, port: _PortLent());
      await tester.pump(const Duration(seconds: 10));
      expect(find.text(t.salle.arrivee.titre), findsOneWidget);
      await tester.pump(const Duration(seconds: 11));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(t.salle.arrivee.titre), findsNothing);
      expect(find.text(t.salle.pancarte.enseignantPasEncore), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('l enseignant sort : la scene et l annonce disent la meme '
        'chose', (WidgetTester tester) async {
      // Le serveur ne sait pas encore qu'il est sorti.
      final FausseSalleAttente port = FausseSalleAttente(_enClasse);
      final FauxMoteurSalle moteur = await _seul(tester, port: port);
      moteur.publier(<ParticipantSalle>[_local('student'), _enseignant]);
      await tester.pump(const Duration(seconds: 1));
      moteur.publier(<ParticipantSalle>[_local('student')]);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(t.classe.enseignantEnClasse.present), findsNothing);
      expect(find.text(t.salle.arrivee.imageArrive), findsNothing);
      expect(find.text(t.salle.seulEnseignant), findsNothing);
      expect(
        find.descendant(
          of: find.byType(SceneClasse),
          matching: find.text(t.salle.situations.enseignantPartiTitre),
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('le serveur est interroge juste avant chaque annonce : une '
        'vieille reponse ne sert pas', (WidgetTester tester) async {
      final FausseSalleAttente port = FausseSalleAttente(
        const EtatAttenteSalle(
          situation: SituationAttente.attenteTitulaire,
          enseignantPresent: false,
        ),
      );
      final FauxMoteurSalle moteur = await _seul(tester, port: port);
      await tester.pump(const Duration(seconds: 1));
      // Il entre en classe ; un camarade parait ici avant lui.
      port.etat = _enClasse;
      moteur.publier(<ParticipantSalle>[_local('student'), _camarade]);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(t.salle.seulEnseignant), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('La pancarte de l eleve dit ce qui se passe vraiment', () {
    testWidgets('sans source : la phrase d avant, rien d invente', (
      WidgetTester tester,
    ) async {
      final FausseSalleAttente port = FausseSalleAttente(_cherche)
        ..erreur = const CapaciteIndisponible('test');
      await _seul(tester, port: port);
      expect(find.text(t.salle.pancarte.enseignantPasEncore), findsOneWidget);
      expect(
        find.text(t.h18.notifications.titulaireEnRetardFoyer),
        findsNothing,
      );
    });

    testWidgets('remplacant recherche : la pancarte le dit, sans delai', (
      WidgetTester tester,
    ) async {
      await _seul(tester, port: FausseSalleAttente(_cherche));
      expect(find.byType(PraxisPancarte), findsOneWidget);
      expect(find.text(t.salle.pancarte.premierArrive), findsOneWidget);
      expect(
        find.text(t.h18.notifications.titulaireEnRetardFoyer),
        findsOneWidget,
      );
      expect(find.text(t.salle.pancarte.enseignantPasEncore), findsNothing);
      // Le titre de la scene ne nomme plus le titulaire.
      expect(find.text(t.salle.seulEnseignant), findsOneWidget);
      expect(find.textContaining('rattrapage'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('il est venu puis sorti, un remplacant est cherche : jamais '
        '« pas encore dans la salle »', (WidgetTester tester) async {
      await _seul(
        tester,
        port: FausseSalleAttente(
          const EtatAttenteSalle(
            situation: SituationAttente.remplacantCherche,
            enseignantPresent: false,
            enseignantVenu: true,
          ),
        ),
      );
      expect(
        find.text(t.classe.enseignantEnClasse.remplacantCherche),
        findsOneWidget,
      );
      expect(
        find.text(t.h18.notifications.titulaireEnRetardFoyer),
        findsNothing,
      );
    });

    testWidgets('absence declaree, personne ne cherche : ni recherche ni '
        '« On attend votre enseignant »', (WidgetTester tester) async {
      await _seul(
        tester,
        port: FausseSalleAttente(
          EtatAttenteSalle.depuisJson(const <String, dynamic>{
            'etat': 'attente_titulaire',
            'enseignant_absent': true,
            'enseignant_present': false,
            'enseignant_venu': false,
          }),
        ),
      );
      final p = t.classe.enseignantEnClasse;
      expect(find.text(p.absentTitre), findsOneWidget);
      expect(find.text(p.absentSuite), findsOneWidget);
      expect(find.text(t.salle.pancarte.enseignantPasEncore), findsNothing);
      expect(find.text(t.salle.seulEnseignant), findsNothing);
      expect(find.textContaining('recherché'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('remplacant qui arrive : la phrase deja validee', (
      WidgetTester tester,
    ) async {
      await _seul(tester, port: FausseSalleAttente(_arrive));
      expect(
        find.text(t.notifications.evenements.remplacantArrive),
        findsOneWidget,
      );
    });

    testWidgets('l enfant est tutoye : « reste dans la salle »', (
      WidgetTester tester,
    ) async {
      await _seul(tester, port: FausseSalleAttente(_arrive), tutoiement: true);
      expect(
        find.text(t.salle.pancarte.remplacantArriveTutoie),
        findsOneWidget,
      );
      expect(
        find.text(t.notifications.evenements.remplacantArrive),
        findsNothing,
      );
      expect(find.text(t.salle.seulEnseignantTutoie), findsOneWidget);
    });

    testWidgets('seance reportee, date pas encore fixee : « Nouvelle date a '
        'venir », jamais « rattrapage »', (WidgetTester tester) async {
      await _seul(
        tester,
        port: FausseSalleAttente(
          const EtatAttenteSalle(situation: SituationAttente.reportee),
        ),
      );
      expect(find.text(t.h18.famille.titre), findsOneWidget);
      expect(find.text(t.snt.salle.reporteeTitre), findsOneWidget);
      expect(find.text(t.snt.salle.reportee), findsOneWidget);
      expect(find.text(t.salle.pancarte.premierArrive), findsNothing);
      expect(find.textContaining('rattrapage'), findsNothing);
    });

    testWidgets('seance reportee, date fixee : la nouvelle date', (
      WidgetTester tester,
    ) async {
      final DateTime nouvelle = DateTime(2026, 12, 22, 18);
      await _seul(
        tester,
        port: FausseSalleAttente(
          EtatAttenteSalle(
            situation: SituationAttente.reportee,
            nouvelleDebut: nouvelle,
          ),
        ),
      );
      expect(find.text(t.h18.famille.titreFixee), findsOneWidget);
      expect(
        find.text(
          t.h18.notifications.fixeeQuand(quand: quandSeanceReportee(nouvelle)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('seance annulee : la pancarte et le motif ecrit', (
      WidgetTester tester,
    ) async {
      await _seul(
        tester,
        port: FausseSalleAttente(
          const EtatAttenteSalle(
            situation: SituationAttente.annulee,
            motif: MotifAnnulation(texte: 'Fermeture exceptionnelle'),
          ),
        ),
      );
      expect(find.text(t.tuteur.accueil.motifAnnulee), findsOneWidget);
      expect(find.text(t.salle.refusAnnulee), findsOneWidget);
      expect(find.textContaining('Fermeture exceptionnelle'), findsOneWidget);
    });

    testWidgets('la salle relit l etat : le remplacant qui arrive se voit '
        'sans recharger', (WidgetTester tester) async {
      final FausseSalleAttente port = FausseSalleAttente(_cherche);
      await _seul(tester, port: port);
      final int avant = port.lectures;
      expect(
        find.text(t.h18.notifications.titulaireEnRetardFoyer),
        findsOneWidget,
      );
      port.etat = _arrive;
      await tester.pump(const Duration(seconds: 21));
      await tester.pumpAndSettle();
      expect(port.lectures, greaterThan(avant));
      expect(
        find.text(t.notifications.evenements.remplacantArrive),
        findsOneWidget,
      );
      // La relecture s'arrete avec la page (aucun minuteur qui reste).
      await tester.pumpWidget(const SizedBox.shrink());
      final int apres = port.lectures;
      await tester.pump(const Duration(seconds: 45));
      expect(port.lectures, apres);
    });

    testWidgets('une salle annulee refusee dit pourquoi', (
      WidgetTester tester,
    ) async {
      fixerVueCapture(tester, const Size(1280, 800), 1);
      await _seul(
        tester,
        port: FausseSalleAttente(
          const EtatAttenteSalle(
            situation: SituationAttente.annulee,
            motif: MotifAnnulation(code: CodeMotifAnnulation.classeFermee),
          ),
        ),
        video: FauxServiceVideo(
          motifARefuser: MotifRefusSalle.acces,
          detailARefuser: const DetailRefusSalle(
            motif: MotifServeurSalle.annulee,
          ),
        ),
      );
      expect(find.text(t.salle.refusAnnulee), findsOneWidget);
      expect(find.text(t.etat.motifs.classeFermee), findsOneWidget);
    });
  });

  testWidgets('le tuteur qui observe lit la meme verite', (
    WidgetTester tester,
  ) async {
    await _seul(
      tester,
      port: FausseSalleAttente(_arrive),
      role: 'guardian_observer',
    );
    expect(
      find.text(t.h18.notifications.remplacantArriveFoyer),
      findsOneWidget,
    );
    expect(find.text(t.salle.pancarte.observationDetail), findsOneWidget);
    expect(find.text(t.salle.pancarte.observation), findsNothing);
  });
}
