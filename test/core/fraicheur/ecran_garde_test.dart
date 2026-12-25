// Une relecture rate : ce qui garde l'ecran, ce qui le remplace, et l'heure de
// la derniere lecture quand la panne dure (pilote, 25/12/2026).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/fraicheur/ecran_garde.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:rewayah_academy/core/widgets/bloc_asynchrone.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../support/harnais.dart';

PostgrestException _code(String code) =>
    PostgrestException(message: 'x', code: code);

/// Une lecture qui avait reussi, puis qui rate avec [erreur].
Future<AsyncValue<int>> _ratee(Object erreur) async {
  bool rate = false;
  final FutureProvider<int> source = FutureProvider<int>((Ref _) async {
    // ignore: only_throw_errors
    if (rate) throw erreur;
    return 7;
  }, retry: (int _, Object _) => null);
  final FutureProvider<int> suivante = FutureProvider<int>(
    (Ref ref) => ref.watch(source.future),
    retry: (int _, Object _) => null,
  );
  final ProviderContainer c = ProviderContainer();
  addTearDown(c.dispose);
  final ProviderSubscription<AsyncValue<int>> vue = c.listen(
    suivante,
    (_, _) {},
  );
  await c.read(suivante.future);
  rate = true;
  c.invalidate(source);
  await pumpEventQueue();
  expect(vue.read().hasError, isTrue);
  expect(vue.read().hasValue, isTrue);
  return vue.read();
}

void main() {
  test('un refus remplace l ecran, une panne le garde', () async {
    for (final String refus in <String>['42501', '403', 'P0001', 'PGRST202']) {
      expect(
        erreurARemplacer(await _ratee(_code(refus))),
        isTrue,
        reason: refus,
      );
    }
    for (final Object panne in <Object>[
      TimeoutException('reseau'),
      _code('57014'),
      _code('PGRST301'),
      _code('503'),
    ]) {
      expect(erreurARemplacer(await _ratee(panne)), isFalse, reason: '$panne');
    }
    expect(
      erreurARemplacer(
        AsyncError<int>(TimeoutException('reseau'), StackTrace.empty),
      ),
      isTrue,
      reason: 'rien n a encore ete lu',
    );
  });

  testWidgets('un bloc de page garde son contenu en panne, dit l heure apres '
      'trois minutes, et le refus le remplace', (WidgetTester tester) async {
    Object? erreur;
    int lectures = 0;
    final FutureProvider<String> source = FutureProvider<String>((Ref _) async {
      lectures++;
      final Object? e = erreur;
      // ignore: only_throw_errors
      if (e != null) throw e;
      return 'le contenu';
    }, retry: (int _, Object _) => null);
    late WidgetRef lecteur;
    await tester.pumpWidget(
      hote(
        Scaffold(
          body: Consumer(
            builder: (BuildContext _, WidgetRef ref, Widget? _) {
              lecteur = ref;
              return BlocAsynchrone<String>(
                valeur: ref.watch(source),
                squelette: const SizedBox(),
                onReessayer: () => ref.invalidate(source),
                construire: (String v) =>
                    TextField(decoration: InputDecoration(labelText: v)),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ce que je tape');
    erreur = TimeoutException('reseau');
    lecteur.invalidate(source);
    await tester.pumpAndSettle();
    expect(find.text('le contenu'), findsOneWidget);
    expect(find.byKey(LectureAncienne.cle), findsNothing);
    // Une relecture ratee par minute : le compte part de la premiere.
    for (int i = 0; i < 3; i++) {
      await tester.pump(const Duration(minutes: 1));
      lecteur.invalidate(source);
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 1));
    expect(AppDelais.lectureAncienne, const Duration(minutes: 3));
    expect(find.byKey(LectureAncienne.cle), findsOneWidget);
    // Ce que la personne ecrit n'est pas perdu quand la ligne arrive.
    expect(find.text('ce que je tape'), findsOneWidget);
    final int avant = lectures;
    erreur = null;
    await tester.tap(find.text(t.commun.reessayer));
    await tester.pumpAndSettle();
    expect(lectures, avant + 1);
    expect(find.byKey(LectureAncienne.cle), findsNothing);
    expect(find.text('ce que je tape'), findsOneWidget);

    erreur = _code('42501');
    lecteur.invalidate(source);
    await tester.pumpAndSettle();
    expect(find.text('le contenu'), findsNothing);
    expect(find.text(t.commun.reessayer), findsOneWidget);
  });
}
