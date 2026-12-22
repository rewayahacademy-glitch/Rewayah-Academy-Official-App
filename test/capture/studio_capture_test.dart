// Les captures du Studio, sur le vrai routeur : l'accueil, une tache, « C'est
// fait », les ressources, la premiere arrivee, et la page de la direction ; et
// l'espace enseignant a cote, pour juger la difference de teinte.
//
// CAPTURE_DIR=docs/current/captures/E2E/STUDIO-1222 flutter test \
//   test/capture/studio_capture_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/studio/modeles_studio.dart';
import 'package:rewayah_academy/features/studio/suivi_studio_page.dart';
import 'package:rewayah_academy/features/studio/tache_page.dart';

import '../fixtures/studio/faux_studio.dart';
import 'outil_capture.dart';

const Size _telephone = Size(390, 844);
const Size _tablette = Size(820, 1180);
const Size _ordinateur = Size(1440, 900);

FauxStudio _enCours() => FauxStudio(
  jour: 2,
  semaine: 11,
  reponses: const <ReponseStudio, int>{ReponseStudio.accepter: 2},
  retour: const RetourStudio(
    bien: true,
    reference: 'CAND-0000R1',
    nom: 'Salif Camara',
    reponse: ReponseStudio.accepter,
  ),
  aides: const <RessourceStudio>[
    RessourceStudio(
      id: 'r1',
      nature: NatureRessource.video,
      titre: 'Un entretien réussi',
      adresse: 'https://exemple.org/video',
      utilite: 'Un entretien filmé, du début à la fin',
      minutes: 8,
      travail: TravailStudio.planifier,
    ),
  ],
  suivi: SuiviStudio(
    personnes: const <PersonneStudio>[
      PersonneStudio(
        profilId: 'p-1',
        nom: 'Karim Benali',
        travail: TravailStudio.etudier,
        jour: 3,
        semaine: 11,
        objectif: ObjectifStudio(jour: 5, semaine: 20),
      ),
      PersonneStudio(
        profilId: 'p-2',
        nom: 'Salif Camara',
        travail: TravailStudio.planifier,
        jour: 0,
        semaine: 4,
        objectif: ObjectifStudio(jour: 3, semaine: 12),
      ),
    ],
    aRelire: <DecisionARelire>[
      for (int i = 0; i < 3; i++)
        DecisionARelire(
          evenementId: 40 + i,
          nom: 'Karim Benali',
          reference: referenceStudio(i),
          candidat: candidatsStudio[i].$2,
          reponse: ReponseStudio.accepter,
        ),
    ],
    laisses: <DossierLaisse>[
      DossierLaisse(
        id: 'l1',
        reference: referenceStudio(3),
        candidat: candidatsStudio[3].$2,
        nom: 'Karim Benali',
        remarque: 'Il enseigne déjà ailleurs. Je préfère que vous décidiez.',
      ),
    ],
  ),
);

void main() {
  group('Captures du Studio', skip: sautSansCapture, () {
    setUpAll(chargerPolicesDuDepot);

    void prendre(
      String nom,
      String depart, {
      Size taille = _telephone,
      Brightness clarte = Brightness.light,
      AppLocale langue = AppLocale.fr,
      bool direction = false,
      bool adulte = false,
      FauxStudio Function() studio = _enCours,
      FauxVusStudio Function()? vus,
      Future<void> Function(WidgetTester)? puis,
    }) {
      testWidgets(nom, (WidgetTester tester) async {
        masquerRubanDebug();
        await tester.runAsync(() => LocaleSettings.setLocale(langue));
        addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
        await monterStudio(
          tester,
          depart,
          studio: studio(),
          direction: direction,
          taille: taille,
          clarte: clarte,
          langue: langue,
          vus: vus?.call(),
          session: adulte ? sessionAdulte : null,
          autres: adulte ? surchargesAdulte() : const <Override>[],
        );
        await puis?.call(tester);
        // L'avis d'entree dans l'espace part seul au bout de quelques secondes.
        await tester.pump(const Duration(seconds: 7));
        await tester.pumpAndSettle();
        debugPrint('PNG ${await capturerVue(tester, 'STUDIO/$nom')}');
      });
    }

    Future<void> toucher(WidgetTester tester, Finder f) async {
      await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    prendre('00_espace_enseignant_390', Routes.enseignantJournee);
    prendre('30_adulte_famille_390', Routes.tuteurFoyer, adulte: true);
    prendre('31_adulte_eleve_390', Routes.eleve, adulte: true);
    prendre(
      '32_adulte_eleve_390_nuit',
      Routes.eleve,
      adulte: true,
      clarte: Brightness.dark,
    );
    prendre(
      '33_adulte_eleve_1440',
      Routes.eleve,
      adulte: true,
      taille: _ordinateur,
    );
    prendre('01_a_faire_390', Routes.adminStudio);
    prendre('02_a_faire_390_nuit', Routes.adminStudio, clarte: Brightness.dark);
    prendre('03_a_faire_390_ar', Routes.adminStudio, langue: AppLocale.ar);
    prendre('04_a_faire_1440', Routes.adminStudio, taille: _ordinateur);
    prendre('05_a_faire_820', Routes.adminStudio, taille: _tablette);
    prendre(
      '06_premiere_arrivee_390',
      Routes.adminStudio,
      studio: FauxStudio.new,
      vus: FauxVusStudio.new,
    );
    prendre('07_tache_390', Routes.studioTachePour(referenceStudio(0)));
    prendre(
      '08_tache_1440',
      Routes.studioTachePour(referenceStudio(0)),
      taille: _ordinateur,
    );
    prendre(
      '09_c_est_fait_390',
      Routes.studioTachePour(referenceStudio(0)),
      puis: (WidgetTester tester) async {
        await toucher(
          tester,
          find.byKey(TacheStudioPage.cleReponse(ReponseStudio.laisser)),
        );
        await toucher(tester, find.byKey(TacheStudioPage.cleEnvoyer));
      },
    );
    prendre('10_ressources_390', Routes.adminStudioRessources);
    prendre(
      '11_ressources_1440',
      Routes.adminStudioRessources,
      taille: _ordinateur,
    );
    prendre(
      '12_tout_fait_390',
      Routes.adminStudio,
      studio: () => FauxStudio(
        taches: const <TacheStudio>[],
        jour: 5,
        semaine: 14,
        reponses: const <ReponseStudio, int>{
          ReponseStudio.accepter: 3,
          ReponseStudio.precision: 1,
          ReponseStudio.laisser: 1,
        },
      ),
    );
    prendre(
      '20_direction_1440',
      RoutesGestionEleves.studio,
      direction: true,
      taille: _ordinateur,
    );
    prendre('21_direction_390', RoutesGestionEleves.studio, direction: true);
    prendre(
      '22_confier_390',
      RoutesGestionEleves.studio,
      direction: true,
      puis: (WidgetTester tester) async {
        await toucher(tester, find.byKey(SuiviStudioPage.cleConfier));
        await toucher(tester, find.text('Salif Camara').last);
      },
    );
    prendre(
      '23_direction_390_ar_nuit',
      RoutesGestionEleves.studio,
      direction: true,
      langue: AppLocale.ar,
      clarte: Brightness.dark,
    );
  });
}
