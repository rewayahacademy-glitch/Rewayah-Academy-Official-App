// COHERENCE-VISUELLE (directeur, 11/12/2026) : la couleur de chaque profil
// (`student_profiles.accent_key`, RPC `accents_profils_du_foyer`) se voit sur
// le choix du profil et sur le selecteur de l'accueil famille : fond des
// initiales et anneau complet du cercle (`AvatarNom.couleurDuProfil`), jamais
// une bande sur un seul cote. Sans couleur choisie, le cercle reste neutre.
// Donnees de demonstration, port en memoire, aucun appel au serveur.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/capacites/port_accents_profils.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/theme/accent_profil.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/core/theme/app_theme.dart';
import 'package:rewayah_academy/core/widgets/avatar_nom.dart';
import 'package:rewayah_academy/core/widgets/selecteur_profils.dart';

Widget _hote(Widget enfant) => ProviderScope(
  overrides: <Override>[
    portAccentsProfilsProvider.overrideWithValue(
      AccentsProfilsEnMemoire(<String, AccentProfil>{
        'profil-amina': AccentProfil.rose,
      }),
    ),
  ],
  child: TranslationProvider(
    child: MaterialApp(
      theme: AppTheme.pour(InterfaceMode.standard, Brightness.light),
      home: Scaffold(body: Center(child: enfant)),
    ),
  ),
);

/// Les anneaux de couleur poses autour d'un cercle : bordure complete d'un
/// cercle, de la couleur [couleur].
Finder _anneau(Color couleur) => find.byWidgetPredicate((Widget w) {
  if (w is! DecoratedBox || w.decoration is! BoxDecoration) return false;
  final BoxDecoration d = w.decoration as BoxDecoration;
  final BoxBorder? b = d.border;
  return d.shape == BoxShape.circle &&
      b is Border &&
      b.isUniform &&
      b.top.color == couleur;
});

void main() {
  testWidgets('AvatarNom : la couleur du profil en anneau complet et en fond '
      'des initiales', (WidgetTester tester) async {
    await tester.pumpWidget(
      _hote(
        const AvatarNom.vertical(
          prenom: 'Amina',
          couleurDuProfil: 'profil-amina',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final Color couleur = AppPalette.of(tester.element(find.byType(AvatarNom)))
        .accentProfil(AccentProfil.rose)
        .background;
    expect(_anneau(couleur), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (Widget w) => w is ColoredBox && w.color == couleur,
      ),
      findsOneWidget,
    );
  });

  testWidgets('AvatarNom : sans couleur choisie, aucun anneau ni teinte', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _hote(
        const AvatarNom.vertical(
          prenom: 'Bilal',
          couleurDuProfil: 'profil-bilal',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final AppPalette palette = AppPalette.of(
      tester.element(find.byType(AvatarNom)),
    );
    for (final AccentProfil a in AccentProfil.values) {
      expect(_anneau(palette.accentProfil(a).background), findsNothing);
    }
  });

  testWidgets('SelecteurProfils : chaque profil porte sa couleur', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _hote(
        SelecteurProfils(
          profils: const <ProfilSelectionnable>[
            ProfilSelectionnable(
              id: 'profil-amina',
              prenom: 'Amina',
              etat: 'Dans 3 h',
            ),
            ProfilSelectionnable(
              id: 'profil-bilal',
              prenom: 'Bilal',
              etat: 'Aucun cours',
            ),
          ],
          selectionId: 'profil-amina',
          onSelection: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final Color rose = AppPalette.of(
      tester.element(find.byType(SelecteurProfils)),
    ).accentProfil(AccentProfil.rose).background;
    expect(_anneau(rose), findsOneWidget);
  });
}
