// C6-CHARGEMENT (directeur, 03/12/2026 : « et la page de mise a jour ») :
// « Mettre a jour » pose l'ecran de mise a jour avec Praxis, qui recharge
// ensuite la page, une seule fois ; l'avis ne se montre jamais pendant une
// seance (/salle).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/version/bandeau_nouvelle_version.dart';
import 'package:rewayah_academy/core/version/ecran_mise_a_jour.dart';
import 'package:rewayah_academy/core/version/nouvelle_version.dart';

import '../../capture/outil_capture.dart';

/// Un `version.json` servi, modifiable entre deux lectures.
class _Serveur {
  String corps = '{"version":"1.0.0","build_number":"7"}';

  Future<String?> lire() async => empreinteVersion(corps);
}

Future<void> _monter(
  WidgetTester tester,
  _Serveur serveur, {
  required VoidCallback recharger,
  bool Function()? enSeance,
}) async {
  await tester.pumpWidget(
    hoteCapture(
      CoucheMiseAJour(
        recharger: recharger,
        child: Scaffold(
          body: BandeauNouvelleVersion(enSeance: enSeance ?? () => false),
        ),
      ),
      surcharges: <Override>[
        surveillanceVersionActiveProvider.overrideWithValue(true),
        lecteurVersionProvider.overrideWithValue(serveur.lire),
        horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(false)),
      ],
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _nouvelleVersion(WidgetTester tester, _Serveur serveur) async {
  serveur.corps = '{"version":"1.0.0","build_number":"8"}';
  await tester.pump(cadenceVersion);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  testWidgets('« Mettre a jour » : Praxis, puis un seul rechargement', (
    WidgetTester tester,
  ) async {
    final _Serveur serveur = _Serveur();
    int recharges = 0;
    await _monter(tester, serveur, recharger: () => recharges++);
    await _nouvelleVersion(tester, serveur);
    expect(find.text(t.miseAJour.prete), findsOneWidget);
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsNothing);

    await tester.tap(find.text(t.racine.miseAJour.mettre));
    await tester.pump();
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsOneWidget);
    expect(find.text(t.chargementPraxis.miseAJourTitre), findsOneWidget);
    // L'avis se retire : on ne propose plus ce qui est lance.
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(t.racine.miseAJour.mettre), findsNothing);
    expect(recharges, 0, reason: 'Praxis parle avant le rechargement');

    // Quoi qu'il arrive, la page se recharge, une seule fois.
    await tester.pump(attenteMiseAJourMax);
    await tester.pump(attenteMiseAJourMax);
    expect(recharges, 1);
  });

  testWidgets('en seance : aucun avis, aucune mise a jour', (
    WidgetTester tester,
  ) async {
    final _Serveur serveur = _Serveur();
    int recharges = 0;
    await _monter(
      tester,
      serveur,
      recharger: () => recharges++,
      enSeance: () => true,
    );
    await _nouvelleVersion(tester, serveur);
    expect(find.text(t.miseAJour.prete), findsNothing);
    expect(find.byKey(EcranMiseAJourPraxis.cle), findsNothing);
    await tester.pump(attenteMiseAJourMax);
    expect(recharges, 0);
  });
}
