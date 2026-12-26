// Une relecture rate sur un ecran deja juste (pilote, 25/12/2026) : la panne
// garde l'ecran, le refus du serveur le remplace, « Reessayer » relit.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/fraicheur/ecran_garde.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// Le refus de droits de la base, tel que l'adaptateur le laisse remonter.
const PostgrestException refusServeur = PostgrestException(
  message: 'permission denied',
  code: '42501',
);

/// Laisse passer les relances automatiques de Riverpod, jusqu'a la derniere.
Future<void> epuiserLesRelances(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(seconds: 7));
  }
}

/// Deroule les trois temps sur la page [page], deja affichee. [casser] pose
/// l'erreur de la prochaine lecture (`null` : elle reussit), [relire] la
/// demande.
Future<void> panneGardeRefusRemplace(
  WidgetTester tester, {
  required Finder page,
  required Finder contenu,
  required Finder erreur,
  required void Function(Object? erreur) casser,
  required void Function(ProviderContainer conteneur) relire,
}) async {
  Future<void> laisserFaire() async {
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  final ProviderContainer conteneur = ProviderScope.containerOf(
    tester.element(page),
  );
  expect(contenu, findsWidgets, reason: 'premiere lecture');
  expect(erreur, findsNothing, reason: 'premiere lecture');

  casser(TimeoutException('reseau'));
  relire(conteneur);
  await laisserFaire();
  expect(contenu, findsWidgets, reason: 'une panne garde l ecran');
  expect(erreur, findsNothing, reason: 'une panne garde l ecran');

  // La panne dure : l'heure de la derniere lecture, et « Reessayer ».
  final Finder ancienne = find.byKey(LectureAncienne.cle);
  expect(ancienne, findsNothing);
  await tester.pump(AppDelais.lectureAncienne);
  await laisserFaire();
  expect(ancienne, findsWidgets, reason: 'une panne qui dure se dit');
  expect(contenu, findsWidgets);

  casser(refusServeur);
  relire(conteneur);
  await laisserFaire();
  expect(erreur, findsWidgets, reason: 'un refus se dit');
  expect(contenu, findsNothing, reason: 'un refus remplace l ecran');

  casser(null);
  final Finder reessayer = find.text(t.commun.reessayer).first;
  await tester.ensureVisible(reessayer);
  await tester.tap(reessayer);
  await laisserFaire();
  expect(contenu, findsWidgets, reason: 'Reessayer relit');
  expect(erreur, findsNothing, reason: 'Reessayer relit');
  expect(ancienne, findsNothing);
}

/// L'horloge d'une classe relue : une panne garde le bouton [rejoindre], un refus
/// du serveur le retire. [relire] pose l'erreur et relit.
Future<void> horlogeRelue(
  WidgetTester tester, {
  required Finder rejoindre,
  required void Function(Object erreur) relire,
}) async {
  expect(rejoindre, findsOneWidget, reason: 'premiere lecture');
  for (final (Object erreur, Matcher attendu) in <(Object, Matcher)>[
    (TimeoutException('reseau'), findsOneWidget),
    (refusServeur, findsNothing),
  ]) {
    relire(erreur);
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(rejoindre, attendu, reason: '$erreur');
  }
}
