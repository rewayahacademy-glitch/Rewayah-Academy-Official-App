// Les pages Eleves et Famille dans la VRAIE coque d'administration (barre
// laterale et barre du haut), comme `main.dart` la monte en demonstration :
// mesure des lignes d'eleves entieres visibles a 1280, 1366 et 1440 x 900, et
// capture R3 avec CAPTURE_DIR. Donnees de test seulement.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope, Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/app.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/features/admin_eleves/eleves_page.dart';

import '../../capture/outil_capture.dart'
    show capturerVue, chargerPolicesDuDepot, dossierCapture, masquerRubanDebug;
import '../../support/demo/mode_demonstration.dart';
import '../../support/demo/repere_demonstration.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_eleves_familles.dart';

const List<String> _prenoms = <String>[
  'Amine',
  'Salma',
  'Yasmine',
  'Ismael',
  'Maryam',
  'Hamza',
  'Lina',
  'Zaynab',
  'Idriss',
  'Nadia',
  'Bilal',
  'Sara',
  'Anas',
  'Hana',
];
const List<String> _noms = <String>['Diop', 'Benali', 'Camara', 'Kone', 'Sow'];

List<LigneEleve> _eleves() => <LigneEleve>[
  for (int i = 0; i < 14; i++)
    LigneEleve(
      id: 'e$i',
      matricule: 'RA-26-${4000 + i * 37}',
      prenom: _prenoms[i],
      nom: _noms[i % 5],
      genre: 'female',
      mineur: true,
      photo: true,
      phase: i % 5 == 0 ? PhaseEleve.accepteSansClasse : PhaseEleve.enClasse,
      signaux: <SignalEleve>[if (i % 4 == 1) SignalEleve.paiementRetard],
      classe: i % 5 == 0
          ? null
          : const ClasseCourte(id: 'c0', libelle: 'Lecture, mardi 18 h'),
      famille: MarqueFamille(
        id: 'f${i % 5}',
        nom: _noms[i % 5],
        membres: 3,
        couleur: i % 5,
      ),
      entreLe: DateTime(2026, 9, 1 + i),
    ),
];

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(chargerPolicesDuDepot);
  setUp(masquerRubanDebug);

  for (final double largeur in <double>[1280, 1366, 1440]) {
    testWidgets('coque complete : lignes entieres visibles a $largeur x 900', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = Size(largeur, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final List<Override> surcharges = <Override>[
        ...surchargesDemoAdmin(environnement: 'staging'),
        portElevesProvider.overrideWithValue(FauxEleves(eleves: _eleves())),
        portFamillesProvider.overrideWithValue(FauxFamilles()),
        capacitesDirectionProvider.overrideWith(
          (Ref _) => FauxCapacites.toutes().lire(),
        ),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: surcharges,
          child: TranslationProvider(
            child: RewayahApp(
              builder: (BuildContext context, Widget? child) =>
                  RepereDemonstration(child: child),
            ),
          ),
        ),
      );
      await _laisser(tester);
      final GoRouter routeur = ProviderScope.containerOf(
        tester.element(find.byType(RewayahApp)),
      ).read(routeurProvider);
      routeur.go(RoutesGestionEleves.eleves);
      await _laisser(tester);
      expect(find.byKey(ElevesPage.clePage), findsOneWidget);

      int visibles = 0;
      for (int i = 0; i < 14; i++) {
        final Finder f = find.byKey(ElevesPage.cleLigne('e$i'));
        if (f.evaluate().isEmpty) continue;
        final Rect r = tester.getRect(f.first);
        if (r.top >= 0 && r.bottom <= 900) visibles++;
      }
      // ignore: avoid_print
      print('LIGNES-VISIBLES-COQUE $largeur x 900 : $visibles');
      if (dossierCapture != null) {
        // ignore: avoid_print
        print(
          'PNG ${await capturerVue(tester, 'eleves_coque_fr_${largeur.toInt()}')}',
        );
      }
      expect(visibles, greaterThanOrEqualTo(10));
    });
  }
}
