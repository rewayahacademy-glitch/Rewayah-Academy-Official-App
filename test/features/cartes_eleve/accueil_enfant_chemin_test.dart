// L'accueil de l'enfant avec son chemin : au telephone, le cours, le chemin,
// puis le Coran ; des qu'il y a deux colonnes, le cours et le Coran a gauche, le
// chemin a droite. Vingt minutes avant le cours, sa salle s'ouvre et la carte
// porte « Rejoindre » : elle est plus haute, et tout y tient aussi. L'essai fixe
// l'heure : il dit la meme chose a toute heure du jour ou on le lance. Prenoms
// inventes. Les images s'ecrivent avec CAPTURE_DIR.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/suivi/ma_progression.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/features/accueil_eleve/accueil_eleve_page.dart';
import 'package:rewayah_academy/features/accueil_famille/ancre_horloge_serveur.dart'
    show horlogeAppareilProvider;
import 'package:rewayah_academy/features/cartes_eleve/carte_chemin.dart';

import '../../capture/outil_capture.dart';
import '../../router/support_routeur.dart' hide stabiliser;
import '../../support/harnais.dart' show FausseSourceSession;
import '../../support/progression_factice.dart';

/// L'heure de l'essai.
final DateTime _maintenant = DateTime(2026, 12, 14, 17);

void main() {
  setUpAll(chargerPolicesDuDepot);

  for (final (Size taille, bool salleOuverte) in const <(Size, bool)>[
    (Size(390, 1100), false),
    (Size(1024, 768), false),
    (Size(1440, 900), false),
    (Size(390, 1100), true),
    (Size(1024, 768), true),
    (Size(1440, 900), true),
  ]) {
    final int l = taille.width.toInt();
    final String salle = salleOuverte ? ', la salle ouverte' : '';
    testWidgets('accueil de l enfant avec son chemin$salle, $l', (
      WidgetTester tester,
    ) async {
      final DateTime debut = _maintenant.add(
        salleOuverte ? const Duration(minutes: 10) : const Duration(hours: 1),
      );
      if (dossierCapture != null) masquerRubanDebug();
      final SessionState session = sessionActive(AppRole.student);
      await monterRouteur(
        tester,
        Routes.eleve,
        source: FausseSourceSession(session),
        taille: taille,
        planFil: planFilPour(session),
        surcharges: <Override>[
          horlogeAppareilProvider.overrideWithValue(() => _maintenant),
          maProgressionProvider(session.profileId!)
              .overrideWith((Ref _) async => progressionFactice(validees: 5)),
          seancesProvider.overrideWith(
            (Ref _) async => <Seance>[
              Seance(
                id: 's1',
                debut: debut,
                fin: debut.add(const Duration(minutes: 45)),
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
      }
      final Finder rejoindre = find.widgetWithText(
        ActionPrincipale,
        t.eleve.accueil.rejoindre,
      );
      expect(rejoindre, salleOuverte ? findsOneWidget : findsNothing);
      // Le Coran suit le cours : aucune carte a moitie vide. La salle ouverte,
      // la carte finit par « Rejoindre ».
      final Rect bouton = salleOuverte ? tester.getRect(rejoindre) : cours;
      if (salleOuverte) {
        expect(cours.bottom, lessThan(bouton.top));
        expect(bouton.left, greaterThanOrEqualTo(0));
        expect(bouton.right, lessThan(l < 600 ? l : chemin.left));
        expect(bouton.height, greaterThanOrEqualTo(48));
      }
      expect(coran.top, greaterThan(bouton.bottom));
      if (l >= 600) expect(coran.top - bouton.bottom, lessThan(150));
      // Aucun mot coupe.
      for (final RenderParagraph p in tester.renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.byType(AccueilElevePage),
          matching: find.byType(RichText),
        ),
      )) {
        expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
      }
      if (dossierCapture != null) {
        await capturerVue(
          tester,
          'enfant-accueil-chemin${salleOuverte ? '-rejoindre' : ''}-$l',
        );
      }
    });
  }
}
