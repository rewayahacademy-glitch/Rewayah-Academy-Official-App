// DONNEES-1223 : la ligne « Effacement automatique » de Conservation des
// donnees. Eteinte, elle dit que rien n'est efface et combien de fichiers ont
// depasse leur duree ; l'interrupteur ecrit le reglage ; sur un serveur d'avant
// ce lot, la ligne n'existe pas. Et la fiche d'un candidat : la decision reste
// lisible avec la date de l'effacement.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_configuration.dart';
import 'package:rewayah_academy/core/candidature/piece_candidature.dart';
import 'package:rewayah_academy/core/capacites/port_politique_revue_kyc.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/features/admin_configuration_conservation_donnees/conservation_donnees_page.dart';

import '../../support/harnais.dart';

class _Config implements ServiceConfiguration {
  final Map<String, Object?> valeurs = <String, Object?>{
    'recording_retention_days': 30,
    'kyc_retention_days': 90,
    'compte.suppression_delai_jours': 14,
    cleEffacementActif: false,
  };

  @override
  Future<List<ValeurConfig>> lire(List<String> cles) async => <ValeurConfig>[
    for (final String c in cles) ValeurConfig(cle: c, valeur: valeurs[c]),
  ];

  @override
  Future<void> ecrire(String cle, Object valeur) async => valeurs[cle] = valeur;
}

Future<_Config> _monter(WidgetTester tester, EtatEffacement? etat) async {
  final _Config config = _Config();
  tester.view.physicalSize = const Size(900, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    hote(
      const ConservationDonneesPage(),
      surcharges: <Override>[
        serviceConfigurationProvider.overrideWithValue(config),
        etatEffacementProvider.overrideWith((_) async => etat),
        peutReglerPolitiqueKycProvider.overrideWithValue(false),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return config;
}

void main() {
  testWidgets('eteint : rien n\'est efface, le nombre se lit ; allumer ecrit', (
    WidgetTester tester,
  ) async {
    final _Config config = await _monter(tester, (
      dus: 23,
      attenteTropLongue: 1,
    ));
    final c = t.admin.conservationDonnees;
    expect(find.textContaining(c.effacementEteint), findsOneWidget);
    expect(find.textContaining(c.effacementDus(n: 23)), findsOneWidget);
    expect(find.textContaining(c.effacementAttente(n: 1)), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(config.valeurs[cleEffacementActif], isTrue);
    expect(find.textContaining(c.effacementActif), findsOneWidget);
    expect(find.textContaining(c.effacementEteint), findsNothing);
  });

  testWidgets('rien a dire : aucun nombre ; serveur d\'avant : aucune ligne', (
    WidgetTester tester,
  ) async {
    final c = t.admin.conservationDonnees;
    await _monter(tester, (dus: 0, attenteTropLongue: 0));
    expect(find.text(c.effacementEteint), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await _monter(tester, null);
    expect(find.text(c.effacement), findsNothing);
    expect(find.text(c.documentsIdentite), findsOneWidget);
  });

  test('la piece lit la date de l\'effacement, et rien quand elle manque', () {
    final PieceCandidature? partie = PieceCandidature.depuisJson(
      <String, Object?>{
        'statut': 'approved',
        'fichierEffaceLe': '2027-02-12T03:11:00+00:00',
      },
    );
    expect(partie!.statut, StatutPieceCandidature.validee);
    expect(partie.fichierEffaceLe, DateTime.utc(2027, 2, 12, 3, 11));
    expect(
      PieceCandidature.depuisJson(<String, Object?>{'statut': 'approved'})!
          .fichierEffaceLe,
      isNull,
    );
  });
}
