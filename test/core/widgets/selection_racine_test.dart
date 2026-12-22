// La selection de toute l'application : tout texte a lire se copie, et rien ne
// se selectionne par accident (bouton, vide, champ, defilement).

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/widgets/pressable.dart';
import 'package:rewayah_academy/core/widgets/texte_protege.dart';

import '../../support/hote_selection.dart';

Future<void> _monter(WidgetTester tester, Widget corps) =>
    tester.pumpWidget(hoteSelection(Scaffold(body: corps), brut: true));

SelectableRegionState _region(WidgetTester tester) =>
    tester.state<SelectableRegionState>(find.byType(SelectableRegion).first);

bool _selection(WidgetTester tester) =>
    _region(tester).contextMenuButtonItems
        .any((ContextMenuButtonItem b) => b.type == ContextMenuButtonType.copy);

List<String> _pressePapiers(WidgetTester tester) {
  final List<String> copies = <String>[];
  final TestDefaultBinaryMessenger messager =
      tester.binding.defaultBinaryMessenger;
  messager.setMockMethodCallHandler(SystemChannels.platform, (
    MethodCall appel,
  ) async {
    if (appel.method == 'Clipboard.setData') {
      copies.add((appel.arguments as Map<Object?, Object?>)['text']! as String);
    }
    return null;
  });
  addTearDown(
    () => messager.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return copies;
}

void main() {
  testWidgets('appui long sur un texte : « Copier » seul, et il copie', (
    WidgetTester tester,
  ) async {
    final List<String> copies = _pressePapiers(tester);
    await _monter(tester, const Center(child: Text('Bismillah')));
    await tester.longPress(find.text('Bismillah'));
    await tester.pumpAndSettle();
    expect(find.text('Copier'), findsOneWidget);
    expect(find.text('Tout sélectionner'), findsNothing);
    await tester.tap(find.text('Copier'));
    await tester.pumpAndSettle();
    expect(copies, <String>['Bismillah']);
  });

  testWidgets('un doigt pose puis leve vite ne selectionne rien', (
    WidgetTester tester,
  ) async {
    await _monter(tester, const Center(child: Text('Bismillah')));
    await tester.tap(find.text('Bismillah'));
    await tester.pumpAndSettle();
    expect(_selection(tester), isFalse);
    expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);
  });

  testWidgets('appui long sur un bouton : le bouton repond, aucun menu', (
    WidgetTester tester,
  ) async {
    int touches = 0;
    await _monter(
      tester,
      Column(
        children: <Widget>[
          Pressable(
            onPress: () => touches++,
            libelleSemantique: 'Payer',
            child: const Padding(
              padding: EdgeInsets.all(20),
              child: Text('Payer'),
            ),
          ),
          TextButton(onPressed: () => touches++, child: const Text('Suite')),
        ],
      ),
    );
    await tester.longPress(find.text('Payer'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Suite'));
    await tester.pumpAndSettle();
    expect(touches, 2);
    expect(_selection(tester), isFalse);
    expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);
  });

  testWidgets('appui long dans le vide : rien', (WidgetTester tester) async {
    await _monter(
      tester,
      const Align(alignment: Alignment.topLeft, child: Text('Bismillah')),
    );
    await tester.longPressAt(const Offset(400, 400));
    await tester.pumpAndSettle();
    expect(_selection(tester), isFalse);
    expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);
  });

  testWidgets('defiler en partant d un texte defile, sans rien selectionner', (
    WidgetTester tester,
  ) async {
    final ScrollController defilement = ScrollController();
    addTearDown(defilement.dispose);
    await _monter(
      tester,
      ListView(
        controller: defilement,
        children: <Widget>[
          for (int i = 0; i < 60; i++)
            SizedBox(height: 60, child: Text('Ligne numero $i')),
        ],
      ),
    );
    await tester.drag(find.text('Ligne numero 5'), const Offset(0, -220));
    await tester.pump();
    expect(defilement.offset, greaterThan(150));
    expect(_selection(tester), isFalse);

    // Un doigt repose juste apres un defilement l'arrete, sans plus.
    await tester.longPress(find.text('Ligne numero 6'));
    await tester.pump();
    expect(_selection(tester), isFalse);
  });

  testWidgets(
    'tourner une page du doigt en partant d un texte la tourne',
    (WidgetTester tester) async {
      final PageController pages = PageController();
      addTearDown(pages.dispose);
      await _monter(
        tester,
        PageView(
          controller: pages,
          children: const <Widget>[
            Center(child: Text('Premiere page a lire')),
            Center(child: Text('Seconde page')),
          ],
        ),
      );
      await tester.timedDrag(
        find.text('Premiere page a lire'),
        const Offset(-500, 0),
        const Duration(milliseconds: 200),
      );
      await tester.pumpAndSettle();
      expect(pages.page, 1);
      expect(_selection(tester), isFalse);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('toucher ailleurs efface la selection', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      const Align(alignment: Alignment.topLeft, child: Text('Bismillah')),
    );
    await tester.longPress(find.text('Bismillah'));
    await tester.pumpAndSettle();
    expect(_selection(tester), isTrue);
    await tester.tapAt(const Offset(500, 500));
    await tester.pumpAndSettle();
    expect(_selection(tester), isFalse);
    expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);
  });

  testWidgets('un texte protege ne se selectionne pas', (
    WidgetTester tester,
  ) async {
    await _monter(
      tester,
      const Center(child: TexteProtege(child: Text('CODE 1234'))),
    );
    await tester.longPress(find.text('CODE 1234'));
    await tester.pumpAndSettle();
    expect(_selection(tester), isFalse);
    expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);
  });

  testWidgets('un champ garde sa propre selection et son clavier', (
    WidgetTester tester,
  ) async {
    final TextEditingController champ = TextEditingController(text: 'Salam');
    addTearDown(champ.dispose);
    await _monter(tester, Center(child: TextField(controller: champ)));
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.longPress(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(_selection(tester), isFalse);
    expect(
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .widget
          .focusNode
          .hasFocus,
      isTrue,
    );
  });

  testWidgets('un simple toucher sur un texte rend le focus a la page', (
    WidgetTester tester,
  ) async {
    final FocusNode bouton = FocusNode();
    addTearDown(bouton.dispose);
    await _monter(
      tester,
      Column(
        children: <Widget>[
          TextButton(
            focusNode: bouton,
            onPressed: () {},
            child: const Text('Fermer'),
          ),
          const Text('Bismillah'),
        ],
      ),
    );
    bouton.requestFocus();
    await tester.pump();
    await tester.tap(find.text('Bismillah'));
    await tester.pumpAndSettle();
    expect(bouton.hasFocus, isTrue);
  });

  testWidgets(
    'a la souris : glisser sur le texte le selectionne',
    (WidgetTester tester) async {
      await _monter(
        tester,
        const Align(
          alignment: Alignment.topLeft,
          child: Text('Bismillah ar-Rahman', style: TextStyle(fontSize: 20)),
        ),
      );
      final Rect zone = tester.getRect(find.byType(RichText).first);
      final TestGesture souris = await tester.startGesture(
        zone.centerLeft + const Offset(2, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await souris.moveTo(zone.centerRight - const Offset(2, 0));
      await tester.pump();
      await souris.up();
      await tester.pumpAndSettle();
      expect(_selection(tester), isTrue);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.windows,
      TargetPlatform.macOS,
    }),
  );
}
