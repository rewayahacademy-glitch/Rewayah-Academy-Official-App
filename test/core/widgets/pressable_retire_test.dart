import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';

/// Panne du 22/12/2026 (page de candidature) : la zone disparait pendant que le
/// doigt appuie, Flutter annule le geste, et la zone lisait un contexte mort.
void main() {
  testWidgets('retiree sous le doigt, la zone ne casse rien', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<bool> la = ValueNotifier<bool>(true);
    addTearDown(la.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
          home: ValueListenableBuilder<bool>(
            valueListenable: la,
            builder: (BuildContext context, bool oui, Widget? _) => oui
                ? Pressable(onPress: () {}, child: const Text('Continuer'))
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
    final TestGesture doigt = await tester.startGesture(
      tester.getCenter(find.text('Continuer')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    la.value = false;
    await tester.pump();
    expect(tester.takeException(), isNull);
    await doigt.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('deplacee sous le doigt, elle repond encore', (
    WidgetTester tester,
  ) async {
    int touches = 0;
    final GlobalKey cle = GlobalKey();
    Widget page({required bool bas}) => ProviderScope(
      child: MaterialApp(
        theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
        home: Align(
          alignment: bas ? Alignment.bottomCenter : Alignment.topCenter,
          child: bas
              ? Padding(
                  padding: EdgeInsets.zero,
                  child: Pressable(
                    key: cle,
                    onPress: () => touches++,
                    child: const Text('Continuer'),
                  ),
                )
              : Pressable(
                  key: cle,
                  onPress: () => touches++,
                  child: const Text('Continuer'),
                ),
        ),
      ),
    );
    await tester.pumpWidget(page(bas: false));
    await tester.pumpWidget(page(bas: true));
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    expect(touches, 1);
    expect(tester.takeException(), isNull);
  });
}
