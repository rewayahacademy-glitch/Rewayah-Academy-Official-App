// CAN-2 (harmonisation du 17/12/2026, lot H4) : chaque etape de la candidature
// dit son etat en une phrase, la meme partout. Ce que l'onglet Dossier du
// candidat dit de chaque etat de la salle 2, et la lecture de la cle du modele
// de refus ou de pause que rend le serveur (jamais son texte ni son code).
//
// H4-BIS (18/12/2026) : sans moment d'entretien ouvert, le titre dit le
// dossier accepte (directeur : aucun entretien n'est promis) ; le refus et la
// pause disent la phrase courte de leur modele (Q7, `recrutement.portail
// .modeles`), jamais le code.
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/etat_dossier.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/candidature/lecture_dossier.dart';
import 'package:rewayah_academy/features/candidature/portail_candidature.dart';

EtatDossier _salle2(
  EtatCandidature etat, {
  IssueCandidature issue = IssueCandidature.enCours,
  bool pause = false,
  String? refusModele,
  String? pauseModele,
  bool accords = true,
}) => EtatDossier(
  profilExiste: true,
  role: AppRole.teacher,
  pieceDeposee: true,
  statutPiece: StatutPiece.validee,
  contratSigne: accords,
  accuseSigne: accords,
  candidature: CandidatureDossier(
    existe: true,
    etape: EtapeCandidature.verifications,
    etat: etat,
    issue: issue,
    enPause: pause,
    refusModele: refusModele,
    pauseModele: pauseModele,
    version: 3,
  ),
);

void main() {
  for (final AppLocale langue in AppLocale.values) {
    group('CAN-2 ${langue.languageCode}', () {
      setUp(() async => LocaleSettings.setLocale(langue));
      tearDown(() async => LocaleSettings.setLocale(AppLocale.fr));

      test('a planifier, des moments ouverts : choisir le moment', () {
        final LectureDossier lu = lireDossier(
          _salle2(EtatCandidature.entretienAPlanifier),
          momentsOuverts: true,
        );
        expect(lu.titre, t.recrutement.portail.entretienAFixerTitre);
        expect(lu.action?.libelle, t.recrutement.entretien.portailChoisir);
        expect(lu.sansMoment, isFalse);
      });

      test('a planifier, aucun moment : rien a faire, pas de faux bouton', () {
        final LectureDossier lu = lireDossier(
          _salle2(EtatCandidature.entretienAPlanifier),
          momentsOuverts: false,
        );
        expect(lu.titre, t.recrutement.verite.titre);
        expect(lu.action, isNull);
        expect(lu.sansMoment, isTrue);
      });

      test('a planifier, moments illisibles : la carte d\'avant', () {
        final LectureDossier lu = lireDossier(
          _salle2(EtatCandidature.entretienAPlanifier),
        );
        expect(lu.action, isNotNull);
        expect(lu.sansMoment, isFalse);
      });

      test('planifie et decision : jamais « en cours de verification »', () {
        final LectureDossier fixe = lireDossier(
          _salle2(EtatCandidature.entretienPlanifie),
        );
        expect(fixe.titre, t.recrutement.portail.entretienFixeTitre);
        expect(fixe.phrases.single.texte, t.recrutement.portail.entretienFixe);
        final LectureDossier apres = lireDossier(
          _salle2(EtatCandidature.decisionEnAttente),
        );
        expect(apres.titre, t.recrutement.portail.apresEntretienTitre);
        expect(
          apres.phrases.single.texte,
          t.recrutement.portail.apresEntretien,
        );
        for (final LectureDossier lu in <LectureDossier>[fixe, apres]) {
          expect(lu.titre, isNot(t.attente.titre));
        }
      });

      test('refus et pause : la phrase du modele, jamais le code', () {
        final LectureDossier refus = lireDossier(
          _salle2(
            EtatCandidature.entretienAPlanifier,
            issue: IssueCandidature.refusee,
            refusModele: 'refus_besoins',
          ),
        );
        expect(
          refus.phrases.map((p) => p.texte),
          contains(t.recrutement.portail.modeles.refusBesoins),
        );
        final LectureDossier pause = lireDossier(
          _salle2(
            EtatCandidature.entretienAPlanifier,
            pause: true,
            pauseModele: 'pause_general',
          ),
        );
        expect(
          pause.phrases.map((p) => p.texte),
          isNot(contains(contains('pause_general'))),
        );
        expect(
          pause.phrases.map((p) => p.texte),
          contains(t.recrutement.portail.modeles.pauseGeneral),
        );
      });

      test('une piece refusee n\'est pas « Dossier refuse »', () {
        const EtatDossier d = EtatDossier(
          profilExiste: true,
          role: AppRole.teacher,
          pieceDeposee: true,
          statutPiece: StatutPiece.refusee,
          motifRefus: 'Photo illisible.',
          contratSigne: true,
          accuseSigne: true,
          correctionAutorisee: true,
          candidature: CandidatureDossier(
            existe: true,
            etape: EtapeCandidature.verifications,
            etat: EtatCandidature.entretienAPlanifier,
            version: 3,
          ),
        );
        expect(
          lireDossier(d).titre,
          t.recrutement.portail.pieceAReprendreTitre,
        );
      });
    });
  }

  test('le serveur rend la cle du modele : elle est lue', () {
    final CandidatureDossier c = CandidatureDossier.depuisJson(
      const <String, dynamic>{
        'candidature': true,
        'etape': 'prequalification',
        'etat': 'en_examen',
        'issue': 'refusee',
        'refusModele': 'refus_general',
        'pauseModele': null,
      },
    );
    expect(c.refusModele, 'refus_general');
    expect(c.pauseModele, isNull);
    expect(phraseRefusCandidat(c), t.recrutement.portail.modeles.refusGeneral);
    // Une cle inconnue n'est jamais montree.
    expect(phraseModeleCandidat('refus_inconnu'), isNull);
  });
}
