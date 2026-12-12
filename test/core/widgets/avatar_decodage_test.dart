// NOS-ENSEIGNANTS-FLUIDE (12/12/2026) : la photo d'un avatar se decode a la
// taille affichee (x densite), jamais en pleine taille ; une liste de 60
// lignes ne construit que les lignes d'un ecran.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/avatar_tile.dart';
import 'package:rewayah_academy/core/widgets/data_collection.dart';

/// Le fournisseur sous l'image du premier `Image` d'un avatar.
ImageProvider _fournisseur(WidgetTester tester) =>
    tester.widget<Image>(find.byType(Image).first).image;

Widget _hote(Widget enfant) => MaterialApp(
  theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
  home: Scaffold(body: enfant),
);

void main() {
  testWidgets('la photo se decode a la taille affichee x densite', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      _hote(
        const AvatarTile(
          prenom: 'Aminata',
          urlSignee: 'https://exemple.test/photo.jpg?sig=a',
          diametre: AppAvatar.moyen,
        ),
      ),
    );
    final ImageProvider p = _fournisseur(tester);
    final String demande = p is ResizeImage
        ? '${p.width}x${p.height}'
        : 'pleine taille';
    // ignore: avoid_print
    print('DECODAGE avatar 48 px a x3 : $demande');
    expect(p, isA<ResizeImage>());
    final ResizeImage r = p as ResizeImage;
    // 48 x 3 = 144 ; une marge de 1,5 pour une photo non carree.
    expect(r.width, lessThanOrEqualTo(216));
    expect(r.height, lessThanOrEqualTo(216));
    expect(r.width, greaterThanOrEqualTo(144));
  });

  testWidgets('60 lignes : seules les lignes de l ecran sont construites', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final List<String> lignes = <String>[
      for (int i = 0; i < 60; i++) 'Enseignant $i',
    ];
    await tester.pumpWidget(
      _hote(
        DataCollection<String>(
          lignes: lignes,
          densiteTelephone: true,
          colonnes: <ColonneDonnees<String>>[
            ColonneDonnees<String>(
              titre: 'Personne',
              role: RoleColonne.identifiante,
              texte: (String l) => l,
              portrait: (BuildContext _, String l) => AvatarTile(
                prenom: l,
                urlSignee: 'https://exemple.test/$l.jpg',
              ),
            ),
          ],
        ),
      ),
    );
    final int n = find.byType(AvatarTile).evaluate().length;
    // ignore: avoid_print
    print('LIGNES construites sur 60 (390x844) : $n');
    expect(n, lessThan(30));
  });
}
