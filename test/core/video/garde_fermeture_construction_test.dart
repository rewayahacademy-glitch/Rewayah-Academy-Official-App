// C7-BUGS 1 (reprise du 11/12/2026) : armer la garde pendant une construction
// (`SallePage.initState`) ne doit pas reconstruire ceux qui l'ecoutent a ce
// moment-la (« setState() called during build »).

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/video/garde_fermeture.dart';

class _ArmeurPendantConstruction extends StatefulWidget {
  const _ArmeurPendantConstruction();

  @override
  State<_ArmeurPendantConstruction> createState() => _Etat();
}

class _Etat extends State<_ArmeurPendantConstruction> {
  @override
  void initState() {
    super.initState();
    GardeFermeture.suivre(const Stream<bool>.empty(), initial: true);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  tearDown(GardeFermeture.remettre);

  testWidgets('armee en initState : aucune exception, l avis est prevenu '
      'apres l image', (WidgetTester tester) async {
    int notifications = 0;
    void ecoute() => notifications++;
    GardeFermeture.suivi.addListener(ecoute);
    addTearDown(() => GardeFermeture.suivi.removeListener(ecoute));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListenableBuilder(
          listenable: GardeFermeture.suivi,
          builder: (BuildContext context, Widget? _) => Column(
            children: <Widget>[
              Text('${GardeFermeture.suivi.value}'),
              const _ArmeurPendantConstruction(),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(GardeFermeture.armee, isTrue);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(GardeFermeture.suivi.value, isTrue);
    expect(notifications, 1);
  });

  test('hors construction, la mention est immediate', () {
    GardeFermeture.suivre(const Stream<bool>.empty(), initial: true);
    expect(GardeFermeture.suivi.value, isTrue);
  });
}
