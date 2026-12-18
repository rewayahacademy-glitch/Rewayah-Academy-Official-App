// H4 CANDIDATS (harmonisation du 17/12/2026, CAN-2) : captures R3 de l'onglet
// Dossier du candidat, une phrase par etat : retenu pour l'entretien sans
// moment ouvert (« Rien a faire pour l'instant »), entretien fixe, entretien
// tenu, candidature refusee (le titre seul, aucun message invente). 390 et 1440,
// francais et arabe. Donnees fictives.
//
// CAPTURE_DIR=docs/current/captures/E2E/h4-candidats flutter test --no-pub
//   test/capture/h4_candidats_capture_test.dart
// Saute sans CAPTURE_DIR (voir test/capture/LISEZ-MOI.md).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/candidature/entretien_candidat.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';

import '../features/candidature/hote_candidature.dart';
import '../fixtures/candidature/faux_ma_candidature.dart';
import '../support/harnais.dart';
import 'outil_capture.dart';

class _SansMoment implements PortEntretienCandidat {
  const _SansMoment();
  @override
  Future<List<CreneauOuvert>> creneaux() async => const <CreneauOuvert>[];
  @override
  Future<MonEntretien?> monEntretien() async => null;
  @override
  Future<IssueReservation> reserver({
    required String creneau,
    required int version,
    required String cle,
  }) async => (entretien: null, refus: null);
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  tearDown(() => LocaleSettings.setLocale(AppLocale.fr));

  final List<(String, CandidatureDossier)> cas = <(String, CandidatureDossier)>[
    (
      'a-planifier-sans-moment',
      const CandidatureDossier(
        existe: true,
        etape: EtapeCandidature.verifications,
        etat: EtatCandidature.entretienAPlanifier,
        version: 5,
      ),
    ),
    (
      'entretien-fixe',
      const CandidatureDossier(
        existe: true,
        etape: EtapeCandidature.verifications,
        etat: EtatCandidature.entretienPlanifie,
        version: 5,
      ),
    ),
    (
      'entretien-tenu',
      const CandidatureDossier(
        existe: true,
        etape: EtapeCandidature.verifications,
        etat: EtatCandidature.decisionEnAttente,
        version: 5,
      ),
    ),
    (
      'refusee-message',
      const CandidatureDossier(
        existe: true,
        etape: EtapeCandidature.prequalification,
        etat: EtatCandidature.enExamen,
        issue: IssueCandidature.refusee,
        refusModele: 'refus_besoins',
        version: 5,
      ),
    ),
  ];

  group('H4 CANDIDATS : captures', skip: sautSansCapture, () {
    for (final (String langue, AppLocale locale) in <(String, AppLocale)>[
      ('fr', AppLocale.fr),
      ('ar', AppLocale.ar),
    ]) {
      for (final (String nomTaille, Size taille) in <(String, Size)>[
        ('390', const Size(390, 844)),
        ('1440', const Size(1440, 900)),
      ]) {
        for (final (String nom, CandidatureDossier c) in cas) {
          testWidgets('$nom $langue $nomTaille', (WidgetTester tester) async {
            await tester.runAsync(() => LocaleSettings.setLocale(locale));
            masquerRubanDebug();
            await monterQuestionnaire(
              tester,
              port: FauxMaCandidature(),
              depart: Routes.attente,
              taille: taille,
              direction: locale == AppLocale.ar
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              dossier: FauxServiceDossier()
                ..etatRendu = etatCandidat(
                  candidature: c,
                  accordsFaits: true,
                  pieceDeposee: true,
                ),
              surchargesEnPlus: <Override>[
                portEntretienCandidatProvider.overrideWithValue(
                  const _SansMoment(),
                ),
              ],
            );
            await capturerVue(tester, '${nom}_${langue}_$nomTaille');
          });
        }
      }
    }
  });
}
