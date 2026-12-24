// TABLETTE-ORDINATEUR, lot 1 (directeur, 24/12/2026 : « pour chaque appareil,
// les elements doivent etre dessines pour cet appareil, pas adaptes »).
//
// Les accueils, « Classes » et la salle, aux quatre largeurs de l'ordre :
// tablette debout (768 x 1024), tablette couchee (1024 x 768), ordinateur
// (1280 x 800 et 1440 x 900) ; les accueils aussi au telephone (390 x 844), qui
// ne doit pas changer. Donnees de demonstration ou de test seulement, aucune
// personne reelle.
//
// Saute sans CAPTURE_DIR. Le meme fichier rend « avant » (sur `main`) et
// « apres » : il n'emploie que ce qui existait avant le lot.
//   CAPTURE_DIR=<dossier> flutter test --no-pub \
//     test/capture/tablette_ordinateur_lot1_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref, WidgetRef;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/accessibilite/port_accueil_accessibilite.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart'
    show TelephonePleinEcran;

import '../features/historique/support_historique.dart' show monterHistorique;
import '../fixtures/tuteur/faux_classes_foyer.dart';
import '../fixtures/tuteur/faux_seances_famille.dart';
import '../router/support_routeur.dart' hide stabiliser;
import '../support/captures_livres.dart' show capturerLivre;
import '../support/demo/accessibilite_demo.dart';
import '../support/demo/classe_demo.dart';
import '../support/demo/demo_adulte_page.dart';
import '../support/demo/demo_enseignant_page.dart';
import '../support/demo/enseignant_demo.dart' show EcranDemoEnseignant;
import '../support/ecrans_larges.dart';
import '../support/ecrans_roles.dart' show monterEcranRouteur;
import '../support/harnais.dart' hide seanceDeTest;
import '../support/salle_chrono.dart' show monterSalleChrono;
import 'outil_capture.dart';

/// Les quatre largeurs de l'ordre du 24/12/2026.
const List<Size> _tailles = <Size>[
  tabletteDebout,
  tabletteCouchee,
  ordinateur,
  grandOrdinateur,
];

/// La famille de test : une classe, une seance a venir, une finie.
List<Override> _famille() => <Override>[
  portSeancesFamilleProvider.overrideWithValue(
    FauxSeancesFamille(
      seances: <SeanceFamille>[
        seanceFictive(
          seanceId: 's1',
          debutUtc: instantServeurFige.add(const Duration(hours: 3)),
          heureFoyer: heureRendue('Europe/Paris', 'Paris', '19:00'),
        ),
        seanceFictive(
          seanceId: 's-presente',
          debutUtc: instantServeurFige.subtract(const Duration(days: 2)),
          statut: StatutSeance.terminee,
          heureFoyer: heureRendue(
            'Europe/Paris',
            'Paris',
            '18:00',
            date: 'Samedi 19 septembre',
          ),
        ),
      ],
    ),
  ),
  portClassesFoyerProvider.overrideWithValue(
    FauxClassesFoyer(
      classes: <ClasseFoyer>[
        ClasseFoyer(eleveId: 'foyer-a-eleve-1', classe: classeFictive()),
      ],
    ),
  ),
];

void main() {
  group('Capture TABLETTE-ORDINATEUR-1', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);
    setUp(masquerRubanDebug);

    for (final Size taille in <Size>[telephone, ..._tailles]) {
      final int l = taille.width.toInt();

      testWidgets('accueil de l eleve, interface guidee $l', (
        WidgetTester tester,
      ) async {
        await monterRouteur(
          tester,
          Routes.eleve,
          source: FausseSourceSession(
            sessionActive(AppRole.student, mode: InterfaceMode.enfant),
          ),
          taille: taille,
          interface: InterfaceMode.enfant,
          surcharges: <Override>[
            portAccueilAccessibiliteProvider.overrideWithValue(
              const PortAccueilAccessibiliteDemo(
                eleve: EleveDemoAccessibilite.mariam,
              ),
            ),
          ],
        );
        await capturerVue(tester, 'accueil-eleve-guide-$l');
      });

      testWidgets('accueil de l eleve $l', (WidgetTester tester) async {
        final SessionState session = sessionActive(AppRole.student);
        await monterRouteur(
          tester,
          Routes.eleve,
          source: FausseSourceSession(session),
          taille: taille,
          planFil: planFilPour(session),
          surcharges: <Override>[
            seancesProvider.overrideWith(
              (Ref _) async => <Seance>[
                Seance(
                  id: 's1',
                  debut: DateTime.now().add(const Duration(hours: 3)),
                  fin: DateTime.now().add(const Duration(hours: 4)),
                  statut: StatutSeance.planifiee,
                  eleveId: 'e1',
                  elevePrenom: 'Eleve A1',
                  eleveIdentifiant: 'RA-26-0001',
                  enseignantId: 't1',
                  enseignantPrenom: 'Enseignant X',
                  enseignantIdentifiant: 'RA-26-0002',
                ),
              ],
            ),
          ],
        );
        await capturerVue(tester, 'accueil-eleve-$l');
      });

      testWidgets('accueil de l eleve adulte $l', (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 1);
        await monterEcranRouteur(
          tester,
          routeur: (WidgetRef _) => GoRouter(
            initialLocation: adresseDemoAdulte(
              EcranDemoAdulte.accueil,
              seance: EtatDemoClasse.fenetreOuverte,
            ),
            routes: routesDemoAdulte('dev'),
          ),
          mode: ThemeMode.light,
          echelle: 1,
        );
        await capturer(tester, 'accueil-adulte-$l');
      });

      for (final (String nom, String adresse) in <(String, String)>[
        ('accueil-famille', Routes.tuteurAccueil),
        ('suivi-famille', Routes.tuteurSuivi),
      ]) {
        testWidgets('$nom $l', (WidgetTester tester) async {
          await monterHistorique(
            tester,
            depart: adresse,
            taille: taille,
            plan: planFilPour(sessionActive(AppRole.guardian)),
            autres: _famille(),
          );
          await capturerVue(tester, '$nom-$l');
        });
      }
    }

    for (final Size taille in _tailles) {
      final int l = taille.width.toInt();

      testWidgets('classes de l enseignant $l', (WidgetTester tester) async {
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          hoteCapture(
            const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.classes),
          ),
        );
        await stabiliser(tester);
        await capturer(tester, 'classes-enseignant-$l');
      });

      // Les commandes de la salle ramenees d'un toucher : la barre du temps,
      // le micro, la camera, la loupe.
      testWidgets('salle, eleve $l', (WidgetTester tester) async {
        await monterSalleChrono(tester, role: 'student', taille: taille);
        await tester.pump(AppMouvement.masquageSalle);
        await tester.pump(const Duration(milliseconds: 600));
        await tester.tapAt(
          tester.getCenter(find.byKey(TelephonePleinEcran.clePage).first),
        );
        await tester.pump(const Duration(milliseconds: 600));
        // Sans attendre : `capturer` laisserait les commandes se masquer.
        await capturerLivre(tester, 'salle-eleve-$l');
      });
    }
  });
}
