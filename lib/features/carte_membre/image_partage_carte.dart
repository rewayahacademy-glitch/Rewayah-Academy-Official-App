// L'image a partager, carree ou verticale : une annonce, pas une copie de la
// carte. Elle ne porte jamais le code de verification, pour qu'une carte vraie
// ne se fabrique pas a partir d'une publication.
//
// Une personne non majeure n'y est qu'un prenom et un role : ni photo, ni nom de
// famille, ni matricule. La regle est ici, dans le dessin : aucun ecran ne peut
// l'oublier.
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/documents/carte_membre.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_spacing.dart';
import '../fiche_partage/decor_fiche.dart';
import '../fiche_partage/decor_papier.dart';
import 'dessin_carte.dart';
import 'textes_carte.dart';

/// La forme de l'image.
enum FormeImageCarte {
  /// 1080 x 1080, une publication.
  carree(Size(1080, 1080)),

  /// 1080 x 1920, une story.
  verticale(Size(1080, 1920));

  const FormeImageCarte(this.taille);

  /// La taille, en pixels.
  final Size taille;
}

/// L'image a partager.
class ImagePartageCarte extends StatelessWidget {
  /// Cree l'image.
  const ImagePartageCarte({
    required this.faits,
    required this.textes,
    required this.forme,
    this.photo,
    super.key,
  });

  /// Les faits de la carte.
  final FaitsCarte faits;

  /// Les mots, dans la langue de la carte.
  final Traductions textes;

  /// La forme.
  final FormeImageCarte forme;

  /// La photo, deja decodee ; ignoree pour une personne non majeure.
  final ui.Image? photo;

  /// La cle du nom.
  static const Key cleNom = ValueKey<String>('image-carte-nom');

  @override
  Widget build(BuildContext context) {
    final bool arabe = faits.langue == LangueCarte.ar;
    final RobeCarte robe = RobeCarte.de(faits.espace);
    final StylesCarte s = StylesCarte(arabe: arabe);
    final ui.Image? portrait = faits.mineur ? null : photo;
    final String nom = faits.mineur ? faits.prenom : faits.nomComplet;
    final bool carree = forme == FormeImageCarte.carree;
    const double marge = 72;
    // La bande du pied, ou la porte de l'image carree se tient debout.
    const double bande = PiedMedaillon.bande;
    const double pied = bande + PiedMedaillon.depassement;
    final Widget texte = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TitreAjuste(
          nom,
          key: cleNom,
          lignes: 3,
          styles: <TextStyle>[
            for (final double t
                in carree
                    ? const <double>[96, 84, 72, 60, 50, 42]
                    : const <double>[120, 104, 88, 74, 62])
              robe.fond.applyTo(s.nom(nom, t)),
          ],
        ),
        Ecart.vXxl,
        BandeSituation(
          texte: roleCarte(textes, faits),
          style: s.role(carree ? 46 : 54),
          couleur: robe.bande,
        ),
        Ecart.vXxxl,
        Text(
          textes.carteMembre.carte.membre,
          style: robe.fond.applyTo(s.valeur(carree ? 32 : 40)),
        ),
        if (!faits.mineur) ...<Widget>[
          Ecart.vSm,
          SuiteLatine(
            faits.matricule,
            style: robe.fond.applyTo(StylesCarte.latin(carree ? 36 : 44)),
          ),
        ],
      ],
    );
    final Widget piedDePage = PositionedDirectional(
      start: 0,
      end: 0,
      bottom: 0,
      child: PiedMedaillon(
        fond: robe.fond,
        mention: mentionCarte(textes),
        styleReseaux: StylesCarte.latin(22),
        styleMention: s.corps(20),
      ),
    );
    return Directionality(
      textDirection: arabe ? TextDirection.rtl : TextDirection.ltr,
      child: SizedBox.fromSize(
        size: forme.taille,
        child: ColoredBox(
          color: robe.fond.background,
          child: Stack(
            children: <Widget>[
              if (carree) ...<Widget>[
                PositionedDirectional(
                  end: marge,
                  bottom: bande,
                  width: 400,
                  height: 720,
                  child: PorteCarte(robe: robe, photo: portrait),
                ),
                PositionedDirectional(
                  start: marge,
                  top: marge,
                  child: LogoCale(hauteur: 88, fond: robe.logo),
                ),
                PositionedDirectional(
                  start: marge,
                  top: marge + 88,
                  bottom: pied,
                  end: marge + 400 + AppSpacing.section,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: texte,
                  ),
                ),
              ] else ...<Widget>[
                PositionedDirectional(
                  start: marge,
                  top: 160,
                  child: LogoCale(hauteur: 104, fond: robe.logo),
                ),
                PositionedDirectional(
                  start: marge,
                  end: marge,
                  top: 336,
                  // Une photo se tient debout sur la bande ; le logo garde de
                  // l'air tout autour de lui.
                  bottom: portrait == null
                      ? pied + AppSpacing.titreEcran
                      : bande,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      texte,
                      Ecart.vRespiration,
                      // La porte prend la place que le nom lui laisse.
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.bottomEnd,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 680),
                            child: AspectRatio(
                              aspectRatio: largeurArc / hauteurArc,
                              child: PorteCarte(robe: robe, photo: portrait),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              piedDePage,
            ],
          ),
        ),
      ),
    );
  }
}
