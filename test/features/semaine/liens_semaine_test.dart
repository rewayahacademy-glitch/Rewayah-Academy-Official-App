// Les acces a « La semaine » : Aujourd'hui de l'enseignant, l'accueil de la
// famille, celui de l'eleve adulte. Le quatrieme, la classe cote famille, est
// touche dans `classe_tuteur_test.dart`. L'enfant n'en a pas.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/tc_groupe/group_summary_vm.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/features/semaine/lien_semaine.dart';
import 'package:rewayah_academy/features/semaine/semaine_page.dart';

import '../../fixtures/tuteur/faux_classes_foyer.dart';
import '../../fixtures/tuteur/faux_seances_famille.dart';
import '../../fixtures/tuteur/foyers.dart';
import '../../router/support_routeur.dart';
import '../../support/harnais.dart';
import '../accueil_adulte/support_accueil_adulte_route.dart';
import 'jeu_semaine.dart';

Future<void> _toucher(
  WidgetTester tester,
  GoRouter routeur,
  String libelle,
  String chemin,
) async {
  await stabiliser(tester);
  expect(find.byType(LienSemaine), findsOneWidget);
  final Finder lien = find.descendant(
    of: find.byType(LienSemaine),
    matching: find.text(libelle),
  );
  await tester.ensureVisible(lien);
  await stabiliser(tester);
  await tester.tap(lien);
  await stabiliser(tester);
  expect(find.byType(SemainePage), findsOneWidget);
  expect(
    routeur.routerDelegate.currentConfiguration.last.matchedLocation,
    chemin,
  );
}

void main() {
  tearDown(() => poserMonHorlogePourTest(null));

  testWidgets('enseignant : « Ma semaine » dans Aujourd hui', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await monterRouteur(
      tester,
      Routes.enseignantJournee,
      taille: const Size(390, 2400),
      source: FausseSourceSession(sessionActive(AppRole.teacher)),
      surcharges: surchargesEnseignante(),
    );
    await _toucher(tester, routeur, t.semaine.mienne, Routes.enseignantSemaine);
  });

  testWidgets('famille : « La semaine » sous la carte du cours', (
    WidgetTester tester,
  ) async {
    final GoRouter routeur = await monterRouteur(
      tester,
      Routes.tuteurAccueil,
      taille: const Size(390, 2400),
      appairage: FauxServiceAppairage()..elevesRendus = FoyersFictifs.foyerA,
      classesFoyer: FauxClassesFoyer(
        classes: <ClasseFoyer>[
          ClasseFoyer(
            eleveId: FoyersFictifs.a1.id,
            classe: const GroupSummaryVM(
              groupeId: 'classe-a',
              libelle: 'Classe fictive A',
              couleurJeton: JetonCouleurGroupe(index: 0, codeStable: 'g0'),
              enseignant: EnseignantVM(
                enseignantId: 'enseignant-x',
                titre: TitreEnseignant.sayyid,
                nomAffichage: 'Enseignant X',
              ),
              nombreMembres: 3,
              seuilMax: 6,
              typePublic: TypePublicGroupeVM.enfant,
              actif: true,
            ),
          ),
        ],
      ),
      surcharges: <Override>[
        ...surchargesFoyer(),
        portSeancesFamilleProvider.overrideWithValue(
          FauxSeancesFamille(seances: const <Never>[]),
        ),
      ],
    );
    await _toucher(tester, routeur, t.semaine.titre, Routes.tuteurSemaine);
  });

  for (final AppRole role in <AppRole>[AppRole.guardian, AppRole.student]) {
    testWidgets('adulte (${role.name}) : « Ma semaine » sur son accueil', (
      WidgetTester tester,
    ) async {
      final GoRouter routeur = await monterAccueilAdulteReel(
        tester,
        depart: Routes.eleveAdulte,
        role: role,
        taille: const Size(390, 2400),
        surcharges: surchargesAccueilAdulte(accueil: Valeur(accueilDemo())),
      );
      await _toucher(
        tester,
        routeur,
        t.semaine.mienne,
        Routes.eleveAdulteSemaine,
      );
    });
  }

  testWidgets('enfant : aucun acces', (WidgetTester tester) async {
    await monterRouteur(
      tester,
      Routes.eleve,
      taille: const Size(390, 2400),
      source: FausseSourceSession(sessionActive(AppRole.student)),
      surcharges: surchargesFoyer(),
    );
    await stabiliser(tester);
    expect(find.byType(LienSemaine), findsNothing);
    expect(find.text(t.semaine.mienne), findsNothing);
  });
}
