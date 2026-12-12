// Plan de la salle du 26/10/2026 (§3) : les dix couleurs du nuancier des
// traits, mesurees sur ce qui les porte (la page, claire dans les deux
// themes, et la feuille blanche du tableau) : au moins 3:1 pour toutes
// (WCAG 1.4.11, objet graphique), 4,5:1 pour les six franches ; dix
// couleurs deux a deux differentes.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/tc_outils/annotation_layer.dart';
import 'package:rewayah_academy/core/tc_outils/couleur_intention.dart';
import 'package:rewayah_academy/core/theme/app_palette.dart';
import 'package:rewayah_academy/features/salle_seance/ecriture_seance.dart'
    show couleursEcriture;

import 'support/contraste.dart';

void main() {
  // SALLE-PAGE-THEME (12/12/2026) : la page suit le theme de celui qui
  // regarde ; l'encre se choisit au rendu, la couleur enregistree reste la
  // meme. Mesure sur les deux pages.
  for (final (String theme, AppPalette palette) in <(String, AppPalette)>[
    ('clair', AppPalette.claire()),
    ('sombre', AppPalette.sombre()),
  ]) {
    final bool sombre = palette.estSombre;
    final Map<String, Color> fonds = <String, Color>{
      'page': palette.surfaceRaised.background,
      'panneau': palette.surfaceCanvas.background,
    };
    final Map<String, Color> intentions = <String, Color>{
      for (final i in couleursEcriture)
        i.valeurSql: CouleurIntention.encre(palette, i).couleur(),
    };
    final Map<String, Color> franches = <String, Color>{
      for (final CouleurFranche c in CouleurFranche.values)
        c.valeurSql: encreFranche(c, sombre: sombre).couleur(),
    };

    test('$theme : dix couleurs, toutes differentes', () {
      final Map<String, Color> toutes = <String, Color>{
        ...intentions,
        ...franches,
      };
      expect(toutes, hasLength(10));
      expect(toutes.values.toSet(), hasLength(10));
    });

    for (final MapEntry<String, Color> fond in fonds.entries) {
      for (final MapEntry<String, Color> c in intentions.entries) {
        // Le neutre (ardoise) est une encre franche : 4,5:1.
        final double seuil = c.key == 'a_revoir' ? 4.5 : 3;
        test('$theme : ${c.key} sur ${fond.key} : $seuil:1 au moins', () {
          expect(contraste(c.value, fond.value), greaterThanOrEqualTo(seuil));
        });
      }
      for (final MapEntry<String, Color> c in franches.entries) {
        test('$theme : ${c.key} sur ${fond.key} : 4,5:1 au moins', () {
          expect(contraste(c.value, fond.value), greaterThanOrEqualTo(4.5));
        });
      }
    }
  }

  test('un trait pose en clair, rendu sur la page sombre : 3:1 au moins', () {
    final Color page = AppPalette.sombre().surfaceRaised.background;
    for (final CouleurFranche c in CouleurFranche.values) {
      expect(
        contraste(encreFranche(c, sombre: true).couleur(), page),
        greaterThanOrEqualTo(3),
        reason: c.valeurSql,
      );
    }
  });

  test('le surligneur en sombre ne masque pas le texte (4,5:1 gardes)', () {
    final AppPalette sombre = AppPalette.sombre();
    final Color page = sombre.surfaceRaised.background;
    final Color texte = sombre.surfaceRaised.onBackground;
    for (final CouleurFranche c in CouleurFranche.values) {
      final Color pose = Color.alphaBlend(
        encreFranche(c, sombre: true).couleur().withValues(alpha: 0.32),
        page,
      );
      expect(
        contraste(texte, pose),
        greaterThanOrEqualTo(4.5),
        reason: c.valeurSql,
      );
    }
  });

  test('l\'orange du surligneur en sombre : franc et texte lisible', () {
    final AppPalette sombre = AppPalette.sombre();
    final Color page = sombre.surfaceRaised.background;
    final Color pose = Color.alphaBlend(
      encreFranche(
        CouleurFranche.orange,
        sombre: true,
        surligneur: true,
      ).couleur().withValues(alpha: 0.5),
      page,
    );
    expect(
      contraste(sombre.surfaceRaised.onBackground, pose),
      greaterThanOrEqualTo(4.5),
    );
  });
}
