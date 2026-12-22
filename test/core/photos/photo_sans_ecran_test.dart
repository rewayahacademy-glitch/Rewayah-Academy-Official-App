// Un papier lit une photo sans qu'aucun ecran ne l'ecoute : l'adresse doit
// arriver quand meme. Elle etait perdue, et aucune photo ne s'imprimait
// (directeur, 22/12/2026).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/photos/photo_personne.dart';

class _Lent extends PhotosNeutres {
  const _Lent();

  @override
  Future<Map<String, SourcePhoto>> sources(List<String> profileIds) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return <String, SourcePhoto>{
      for (final String i in profileIds)
        i: const SourcePhoto(seau: 'avatars', cle: 'k'),
    };
  }

  @override
  Future<String> urlSignee(String seau, String cle) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return 'https://exemple.org/k';
  }
}

void main() {
  testWidgets('la photo d un papier arrive sans ecran qui l ecoute', (
    WidgetTester tester,
  ) async {
    late WidgetRef lecteur;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [portPhotosProvider.overrideWithValue(const _Lent())],
        child: Consumer(
          builder: (BuildContext _, WidgetRef ref, Widget? _) {
            lecteur = ref;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    String? url;
    unawaited(
      lecteur
          .read(photoPersonneProvider('p-1').future)
          .then((String? u) => url = u),
    );
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(url, 'https://exemple.org/k');
  });
}
