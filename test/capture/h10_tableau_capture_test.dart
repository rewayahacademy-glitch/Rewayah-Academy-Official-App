// Captures de H10 (tableau de bord simplifie, directeur, 18/12/2026 : « Pour
// mon tableau de bord tu le simplifies car il affiche des doublons (une
// donnée mais de deux manières différentes j'ai l'impression). »).
//
// La page entiere, chaque case avec un nombre, au telephone (390, rapport
// 2,625 comme celui du directeur) et a l'ordinateur (1440). Le meme fichier
// se lance sur la base (avant) puis sur la branche (apres) : il n'emploie que
// des lectures qui existent des deux cotes.
//
// Personnes fictives seulement. Saute sans CAPTURE_DIR : la CI ne l'execute
// jamais et n'ecrit rien. Voir LISEZ-MOI.md.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_admin.dart';
import 'package:rewayah_academy/core/candidature/attentes_recrutement.dart';
import 'package:rewayah_academy/core/candidature/creneaux_direction.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidature.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidatures_direction.dart';
import 'package:rewayah_academy/core/candidature/port_candidatures_direction.dart';
import 'package:rewayah_academy/core/candidature/port_prevenir_candidats.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/dossier/service_validation.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_demandes_creneaux.dart';
import 'package:rewayah_academy/core/journal/service_journal.dart';
import 'package:rewayah_academy/features/admin_tableau/adresses_vivant.dart';
import 'package:rewayah_academy/features/admin_tableau/dernier_non_lu.dart';
import 'package:rewayah_academy/features/admin_tableau/tableau_de_bord_page.dart';
import 'package:rewayah_academy/features/com_messages/non_lus_messages.dart';

import '../support/harnais.dart';
import 'outil_capture.dart';

final DateTime _maintenant = DateTime(2026, 12, 18, 9);

Widget _tableau() => TableauDeBordPage(horloge: () => _maintenant);

/// Une page de candidatures fictives.
PageCandidatures _page(List<(String, String, int)> personnes) =>
    PageCandidatures.depuisJson(<String, Object?>{
      'total': personnes.length,
      'page': 1,
      'taillePage': 50,
      'lignes': <Object?>[
        for (final (String ref, String nom, int jours) in personnes)
          <String, Object?>{
            'id': 'id-$ref',
            'reference': ref,
            'nomComplet': nom,
            'issue': 'en_cours',
            'paysResidence': 'GN',
            'derniereActivite': _maintenant
                .subtract(Duration(days: jours))
                .toUtc()
                .toIso8601String(),
          },
      ],
    });

List<Override> _surcharges() => <Override>[
  serviceAdminProvider.overrideWithValue(
    FauxServiceAdmin()
      ..indicateursRendus = const IndicateursAdmin(
        dossiersEnAttente: 2,
        // Le compteur des foyers sans affectation individuelle : il n'est
        // plus affiche apres H10.
        foyersSansEnseignant: 7,
        rapportsManquants: 1,
        incidents24h: 2,
        comptesEchus: 1,
        // Les demandes des indicateurs (avant H10) ; apres, le nombre de la
        // page des demandes de creneaux (5).
        demandesEnAttente: 1,
      ),
  ),
  serviceValidationProvider.overrideWithValue(
    FauxServiceValidation()
      ..file = <DossierAValider>[
        for (final (String, String, int) d in <(String, String, int)>[
          ('d1', 'Exemple', 6),
          ('d2', 'Essai', 2),
        ])
          DossierAValider(
            documentId: d.$1,
            profilId: 'p-${d.$1}',
            type: TypePiece.carteIdentite,
            cleObjet: 'p/${d.$1}.webp',
            deposeLe: _maintenant.subtract(Duration(days: d.$3)),
            prenom: d.$2,
            nom: 'Fictif',
            identifiantImmuable: 'TEACHER-EF-00000${d.$3}',
            role: AppRole.teacher,
          ),
      ],
  ),
  serviceJournalProvider.overrideWithValue(
    FauxServiceJournal()
      ..entreesEnBase = <EntreeJournal>[
        for (final (int, String, String, int) e in <(int, String, String, int)>[
          (3, 'kyc_decision', 'Exemple Fictif', 1),
          (2, 'demande_creee', 'Essai Modele', 3),
        ])
          EntreeJournal(
            id: e.$1,
            survenuLe: _maintenant.subtract(Duration(hours: e.$4)),
            typeEvenement: e.$2,
            tableVisee: 'profiles',
            acteur: 'a${e.$1}',
            nomActeur: e.$3,
            details: const <String, dynamic>{},
          ),
      ],
  ),
  attentesRecrutementProvider.overrideWith(
    (_) async => AttentesRecrutement(
      parEtat: <EtatCandidature, Attente>{
        EtatCandidature.aCompleter: Attente(
          nombre: 40,
          plusAncien: DateTime(2026, 12, 2, 9),
        ),
        EtatCandidature.enExamen: Attente(
          nombre: 12,
          plusAncien: DateTime(2026, 12, 15, 9),
        ),
        EtatCandidature.entretienAPlanifier: Attente(
          nombre: 5,
          plusAncien: DateTime(2026, 12, 16, 9),
        ),
      },
      pieceAValider: Attente(nombre: 3, plusAncien: DateTime(2026, 12, 17, 9)),
      creneauxOuverts: 0,
    ),
  ),
  creneauxDirectionProvider.overrideWith((_) async => <CreneauDirection>[]),
  pageCandidaturesProvider(requetePieces).overrideWith(
    (_) async => _page(<(String, String, int)>[
      ('RA-26-6031', 'Essai Modele', 3),
      ('RA-26-5920', 'Exemple Fictif', 1),
      ('RA-26-4817', 'Personne De Test', 0),
    ]),
  ),
  etatFileCourrielsProvider.overrideWith(
    (_) async => const EtatFileCourriels(
      parJour: 900,
      partis24h: 412,
      enAttente: 0,
      joursEstimes: 0,
    ),
  ),
  nonLusMessagesProvider.overrideWith((_) async => 7),
  dernierNonLuProvider.overrideWith(
    (_) async => ('Personne De Test', 'Premiere ligne'),
  ),
  // La page Eleves : 4 a placer, 6 avec une demande, 2 acces coupes.
  compteursGestionProvider.overrideWith(
    (_) async => const CompteursGestion(
      situations: SituationsEleves(
        aPlacer: 4,
        demandes: 6,
        bloques: 2,
        enClasse: 30,
        enPause: 1,
        partis: 3,
        tous: 43,
      ),
    ),
  ),
  // La page des demandes de creneaux : 5 a traiter (la barre le dit aussi).
  capacitesDirectionProvider.overrideWith(
    (_) async => const CapacitesDirection(superAdministrateur: true),
  ),
  nombreDemandesCreneauxATraiterProvider.overrideWith((_) async => 5),
];

void main() {
  group('Capture : H10 tableau de bord simplifie', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    for (final (Size, double, String) cas in <(Size, double, String)>[
      (const Size(390, 3900), 2.625, 'h10_tableau_390_2625'),
      (const Size(1440, 1700), 1, 'h10_tableau_1440'),
    ]) {
      testWidgets(cas.$3, (WidgetTester tester) async {
        fixerVueCapture(tester, cas.$1, cas.$2);
        await tester.pumpWidget(
          hoteCapture(_tableau(), surcharges: _surcharges()),
        );
        // Les lectures arrivent, les lumieres font leurs tours, les ressorts
        // se posent : l'arret.
        for (int i = 0; i < 100; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull);
        debugPrint('PNG ${await capturer(tester, cas.$3)}');
      });
    }
  });
}
