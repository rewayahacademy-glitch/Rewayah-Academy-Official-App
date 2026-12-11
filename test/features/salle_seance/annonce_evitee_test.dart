// VIDEO-SOBRE (arbitrage du pilote du 04/12/2026) : l'annonce d'un geste ne
// passe jamais sous ce qui est marque [EviteParAnnonce] (la capsule de la
// video de l'enseignant au telephone) ; elle se pose dessous, sans le
// deplacer. Contre-epreuve : sans zone evitee, l'annonce reste en tete.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/features/salle_seance/annonce_geste.dart';

const Key _cleZone = ValueKey<String>('zone-evitee');

Widget _salle({required bool evitee, required bool annonce}) {
  const Widget zone = SizedBox(key: _cleZone, width: 200, height: 100);
  return MaterialApp(
    theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
    home: Scaffold(
      body: CoucheAnnonceGeste(
        annonce: annonce
            ? const AnnonceGeste(
                titre: 'Votre image n est pas envoyee',
                message: 'Pendant le partage.',
              )
            : null,
        child: const Stack(
          children: <Widget>[
            Positioned(
              top: 40,
              left: 50,
              child: _Peut(evitee: true, child: zone),
            ),
          ],
        ),
      ),
    ),
    builder: (BuildContext context, Widget? enfant) =>
        _Choix(evitee: evitee, child: enfant!),
  );
}

/// Pose ou non la zone evitee, selon le cas du test.
class _Choix extends InheritedWidget {
  const _Choix({required this.evitee, required super.child});
  final bool evitee;
  @override
  bool updateShouldNotify(_Choix old) => old.evitee != evitee;
}

class _Peut extends StatelessWidget {
  const _Peut({required this.evitee, required this.child});
  final bool evitee;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final bool oui =
        evitee &&
        (context.dependOnInheritedWidgetOfExactType<_Choix>()?.evitee ?? false);
    return oui ? EviteParAnnonce(child: child) : child;
  }
}

Future<void> _laisser(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('l\'annonce se pose sous la zone evitee, sans la recouvrir ; '
      'la zone ne bouge pas', (WidgetTester tester) async {
    await tester.pumpWidget(_salle(evitee: true, annonce: false));
    await tester.pump();
    final Rect avant = tester.getRect(find.byKey(_cleZone));
    await tester.pumpWidget(_salle(evitee: true, annonce: true));
    await _laisser(tester);
    final Rect zone = tester.getRect(find.byKey(_cleZone));
    final Rect annonce = tester.getRect(find.byKey(CoucheAnnonceGeste.cle));
    expect(zone, avant);
    expect(annonce.overlaps(zone), isFalse);
    expect(annonce.top, zone.bottom + AppSpacing.sm);
  });

  testWidgets('contre-epreuve : sans zone evitee, l\'annonce reste en tete '
      'et recouvre ce qui est dessous', (WidgetTester tester) async {
    await tester.pumpWidget(_salle(evitee: false, annonce: true));
    await _laisser(tester);
    final Rect zone = tester.getRect(find.byKey(_cleZone));
    final Rect annonce = tester.getRect(find.byKey(CoucheAnnonceGeste.cle));
    expect(annonce.top, AppSpacing.lg);
    expect(annonce.overlaps(zone), isTrue);
  });

  testWidgets('la zone retiree, l\'annonce revient en tete', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_salle(evitee: true, annonce: true));
    await _laisser(tester);
    await tester.pumpWidget(_salle(evitee: false, annonce: true));
    await _laisser(tester);
    expect(
      tester.getRect(find.byKey(CoucheAnnonceGeste.cle)).top,
      AppSpacing.lg,
    );
  });
}
