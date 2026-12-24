/// Les livres a venir, a la fin du second rayon (directeur, 24/12/2026) :
/// quatre emplacements, un par age. Un appui dit qu'ils se preparent, et rien
/// d'autre : ni prix, ni achat, ni date, ni titre invente. Un vrai livre
/// arrivera comme une ligne ordinaire du catalogue
/// (`docs/current/CANAL-SUPPORTS/00-LIRE-D-ABORD.md`), avant eux.
library;

import 'package:flutter/material.dart';

import '../i18n/strings.g.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../widgets/couverture_support.dart';
import '../widgets/ornement_marque.dart';
import 'document_planche.dart';

/// Les quatre emplacements, dans la langue courante.
List<DocumentPlanche> livresAVenir() {
  final c = t.apprendre.bibliotheque.aVenir;
  return <DocumentPlanche>[
    for (final (String cle, String titre) in <(String, String)>[
      ('enfants', c.enfants),
      ('jeunes', c.jeunes),
      ('adultes', c.adultes),
      ('familles', c.familles),
    ])
      DocumentPlanche(
        id: 'a-venir-$cle',
        titre: titre,
        description: c.bientot,
        type: TypeDocumentPlanche.document,
        rayon: RayonPlanche.pourAllerPlusLoin,
        ouverture: const Bientot(),
        motsDeLApplication: true,
        vignette: const CouvertureAVenir(),
      ),
  ];
}

/// La couverture d'un livre qui n'existe pas encore : la forme et le cadre d'un
/// livre de l'academie, sans titre ni couleur de livre.
class CouvertureAVenir extends StatelessWidget {
  /// Cree la couverture.
  const CouvertureAVenir({super.key});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints c) => DecoratedBox(
        decoration: palette.washAccent.decoration(),
        child: Padding(
          padding: EdgeInsets.all(c.maxWidth / 14),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: AppRadius.arrondiXs,
              border: Border.fromBorderSide(
                BorderSide(
                  color: palette.inkAccent.asBorderSide().color.withValues(
                    alpha: CouvertureSupport.opaciteFilet,
                  ),
                ),
              ),
            ),
            child: Center(
              child: OrnementMarque(
                taille: c.maxWidth < CouvertureSupport.largeurPetite
                    ? TailleOrnement.petit
                    : TailleOrnement.grand,
                opacite: OrnementMarque.opaciteSignature,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
