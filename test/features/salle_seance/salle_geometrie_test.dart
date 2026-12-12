// GARDE-FOUS-COHERENCE (11/12/2026) : dans la salle, devant un support
// partage, quand les commandes sont masquees, la page (la boite que calcule
// `GeometrieEleve.calculer`, celle que `pageSalle` recoit) occupe au moins
// 90 % de la hauteur utile : la hauteur de l'ecran moins la zone sure (haut et
// bas) moins la ligne de la mention permanente (ADR-011, arbitrage du pilote
// du 11/12/2026 : `hauteurMentionSalle`, 16 au plus), seule chose qui garde
// sa place en haut ; l'ile et les commandes flottent (SALLE-UN-SEUL-CORPS).
//
// La fonction de geometrie est pure : on la teste directement, a 390 x 844
// (telephone), 768 x 1024 (tablette en portrait) et 1080 x 810 (tablette en
// paysage). Commandes masquees : ni vignette ni zoom, et aucune hauteur de
// commandes mesuree.
//
// SALLE-UN-SEUL-CORPS (PR 3) : le cas du telephone n'est plus saute ; la page
// ne reserve plus la place des commandes de l'appel.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/theme/app_spacing.dart';
import 'package:rewayah_academy/features/salle_seance/telephone_plein_ecran.dart';

void main() {
  for (final (String nom, Size ecran, EdgeInsets zoneSure, double diametre)
      in <(String, Size, EdgeInsets, double)>[
        // Telephone : diametre du bouton d'appel en gabarit mobile (48 + 8).
        (
          'telephone 390 x 844',
          const Size(390, 844),
          const EdgeInsets.only(top: 47, bottom: 34),
          AppTouchTarget.standard + AppSpacing.sm,
        ),
        (
          'tablette 768 x 1024',
          const Size(768, 1024),
          const EdgeInsets.only(top: 24, bottom: 20),
          AppTouchTarget.standard,
        ),
        (
          'tablette 1080 x 810',
          const Size(1080, 810),
          const EdgeInsets.only(top: 24, bottom: 20),
          AppTouchTarget.standard,
        ),
      ]) {
    test('$nom : la page prend au moins 90 % de la hauteur utile, '
        'commandes masquees', () {
      final GeometrieEleve g = GeometrieEleve.calculer(
        ecran: ecran,
        zoneSure: zoneSure,
        diametre: diametre,
        vignette: false,
        zoom: false,
        mention: hauteurMentionSalle,
      );
      final double utile =
          ecran.height - zoneSure.vertical - hauteurMentionSalle;
      expect(
        g.page.height,
        greaterThanOrEqualTo(0.9 * utile),
        reason:
            'page ${g.page} (${(100 * g.page.height / utile).round()} % '
            'de $utile), cote : ${g.cote}',
      );
    });
  }
}
