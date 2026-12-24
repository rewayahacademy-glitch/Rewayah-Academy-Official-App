// L'accueil de l'enfant avec son chemin : au telephone, le cours, le chemin,
// puis le Coran ; des qu'il y a deux colonnes, le cours et le Coran a gauche, le
// chemin a droite. Prenoms inventes. Les images s'ecrivent avec CAPTURE_DIR.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/suivi/ma_progression.dart';
import 'package:rewayah_academy/features/cartes_eleve/carte_chemin.dart';

import '../../capture/outil_capture.dart';
import '../../router/support_routeur.dart' hide stabiliser;
import '../../support/harnais.dart' show FausseSourceSession;
import '../../support/progression_factice.dart';

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final Size taille in const <Size>[
    Size(390, 1100),
    Size(1024, 768),
    Size(1440, 900),
  ]) {
    final int l = taille.width.toInt();
    testWidgets('accueil de l enfant avec son chemin, $l', (
      WidgetTester tester,
    ) async {
      if (dossierCapture != null) masquerRubanDebug();
      final SessionState session = sessionActive(AppRole.student);
      await monterRouteur(
        tester,
        Routes.eleve,
        source: FausseSourceSession(session),
        taille: taille,
        planFil: planFilPour(session),
        surcharges: <Override>[
          maProgressionProvider(session.profileId!)
              .overrideWith((Ref _) async => progressionFactice(validees: 5)),
          seancesProvider.overrideWith(
            (Ref _) async => <Seance>[
              Seance(
                id: 's1',
                // Ce soir : l'accueil ne montre que la seance du jour, quelle
                // que soit l'heure ou l'essai tourne.
                debut: DateUtils.dateOnly(DateTime.now())
                    .add(const Duration(hours: 23, minutes: 59)),
                fin: DateUtils.dateOnly(DateTime.now())
                    .add(const Duration(hours: 24, minutes: 44)),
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
      expect(tester.takeException(), isNull);
      final Rect cours = tester.getRect(find.textContaining('Enseignant X'));
      final Rect chemin = tester.getRect(find.byType(CarteChemin));
      final Rect coran = tester.getRect(find.text('Le Coran'));
      if (l < 600) {
        expect(cours.bottom, lessThan(chemin.top));
        expect(chemin.bottom, lessThan(coran.top));
      } else {
        expect(cours.right, lessThan(chemin.left));
        expect(chemin.top, lessThan(cours.top));
        expect(coran.right, lessThan(chemin.left));
        // Le Coran suit le cours : aucune carte a moitie vide.
        expect(coran.top - cours.bottom, lessThan(150));
      }
      if (dossierCapture != null) {
        await capturerVue(tester, 'enfant-accueil-chemin-$l');
      }
    });
  }
}
