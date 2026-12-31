// CLASSE-ET-PAIEMENT D (directeur, 31/12/2026) : le jour et l'heure choisis, a
// l'heure de la famille puis a celle de La Mecque ; un seul appel par image.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/creneaux_choisis.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_demandes_creneaux.dart';
import 'package:rewayah_academy/core/tc_horloge/creneau_chez_moi.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/ligne_creneau_choisi.dart';

class _Fuseaux implements PortFuseauVu {
  @override
  Future<FuseauVu?> lire(String fuseau) async =>
      FuseauVu(fuseau: fuseau, decalage: const Duration(hours: 1));
}

void main() {
  setUp(viderFuseauxLusPourTest);

  testWidgets('famille puis La Mecque, le jour suit ; un appel pour deux '
      'eleves', (WidgetTester tester) async {
    final List<List<String>> appels = <List<String>>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          portFuseauVuProvider.overrideWithValue(_Fuseaux()),
          lectureCreneauxChoisisProvider.overrideWithValue((
            List<String> ids,
          ) async {
            appels.add(ids);
            return <String, CreneauChoisi>{
              'e1': const CreneauChoisi(
                fuseau: 'Africa/Algiers',
                creneaux: <JourHeure>[
                  JourHeure(jour: 1, heure: 22, minute: 30),
                ],
              ),
            };
          }),
        ],
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          home: const Scaffold(
            body: Column(
              children: <Widget>[
                LigneCreneauChoisi(eleveId: 'e1'),
                LigneCreneauChoisi(eleveId: 'e2'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(appels, <List<String>>[
      <String>['e1', 'e2'],
    ]);
    final String texte = tester
        .widgetList<RichText>(find.byType(RichText))
        .map((RichText r) => r.text.toPlainText())
        .join('\n')
        .replaceAll('\u00a0', ' ');
    expect(texte, contains('Lundi à 22:30 chez la famille'));
    expect(texte, contains('Mardi à 00:30 à La Mecque'));
    // Sans demande en cours, rien d'invente.
    expect(find.byKey(const ValueKey<String>('creneau-choisi-e2')), findsNothing);
  });
}
