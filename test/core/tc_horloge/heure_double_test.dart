// FUSEAUX : l'heure d'une seance, chez soi et chez l'enseignant, a 390 et a
// 1440 ; une seule ligne quand tout le monde vit a la meme heure ; le pays
// affiche est celui du fuseau.
//
// SALLE-1C (E06) : l'heure courante qui avance (« En ce moment ») est retiree
// de la carte de seance : l'heure locale se lit UNE fois. Ces tests lisent
// maintenant l'heure de la seance elle-meme.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/pays_iso.dart' show nomDuPays;
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/heure_double.dart';
import 'package:rewayah_academy/core/tc_horloge/port_interlocuteurs.dart';

import '../../support/harnais.dart';

class _Port implements PortInterlocuteurs {
  const _Port({this.memeFuseau = false});
  final bool memeFuseau;

  @override
  Future<InterlocuteursClasse?> lire(String groupeId) async =>
      InterlocuteursClasse.lire(<String, Object?>{
        'maintenant': '2026-11-04T07:00:30Z',
        'moi': const <String, Object?>{
          'fuseau': 'Europe/Paris',
          'decalage_secondes': 3600,
          'prochain_changement': '2027-03-28T01:00:00Z',
          'decalage_apres': 7200,
          'changement_suivant': '2027-10-31T01:00:00Z',
        },
        'enseignant': <String, Object?>{
          'titre': 'sayyid',
          'prenom': 'Karim',
          // Pays declare (Guinee) different du fuseau (Abidjan) : la ligne
          // montre le pays du fuseau seulement.
          'pays': 'GN',
          'remplacant': false,
          'fuseau': memeFuseau ? 'Europe/Paris' : 'Africa/Abidjan',
          'decalage_secondes': memeFuseau ? 3600 : 0,
          'prochain_changement': memeFuseau ? '2027-03-28T01:00:00Z' : null,
          'decalage_apres': memeFuseau ? 7200 : null,
          'changement_suivant': memeFuseau ? '2027-10-31T01:00:00Z' : null,
          'source': 'enseignant',
        },
      });
}

void main() {
  Future<void> monter(
    WidgetTester tester, {
    double largeur = 390,
    bool memeFuseau = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(largeur, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      hote(
        MediaQuery(
          data: MediaQueryData(size: Size(largeur, 900)),
          child: Scaffold(
            body: HeureDouble(
              groupeId: 'g1',
              // 07:00 UTC : 08:00 a Paris, 07:00 a Abidjan.
              instantUtc: DateTime.utc(2026, 11, 4, 7),
            ),
          ),
        ),
        surcharges: <Override>[
          portInterlocuteursProvider.overrideWithValue(
            _Port(memeFuseau: memeFuseau),
          ),
        ],
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  for (final double largeur in <double>[390, 1440]) {
    testWidgets(
      '$largeur : 08:00 chez vous, 07:00 chez Sayyid Karim, une fois chacune',
      (tester) async {
        await monter(tester, largeur: largeur);
        expect(find.text(t.tc.groupe.horloges.chezVous), findsOneWidget);
        expect(find.text('Chez Sayyid Karim'), findsOneWidget);
        expect(find.textContaining('08:00'), findsOneWidget);
        expect(find.textContaining('07:00'), findsOneWidget);
        // Plus de bloc « En ce moment » : l'heure qu'il est n'est pas montree.
        expect(find.text(t.tc.groupe.horloges.enCeMoment), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('un seul pays, celui du fuseau, sans drapeau', (tester) async {
    await monter(tester);
    expect(find.text(nomDuPays('CI')), findsOneWidget);
    expect(find.text(nomDuPays('GN')), findsNothing);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('meme heure que l enseignant : la seule ligne est la sienne', (
    tester,
  ) async {
    await monter(tester, memeFuseau: true);
    expect(find.text(t.tc.groupe.horloges.chezVous), findsOneWidget);
    expect(find.textContaining('Chez Sayyid'), findsNothing);
    expect(find.textContaining('08:00'), findsOneWidget);
  });
}
