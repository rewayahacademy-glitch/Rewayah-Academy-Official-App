// La couverture d'un support, comme un livre pose sur une etagere.
//
//
// Un seul dessin d'attente ([CouvertureDocument]) : la couleur du livre, ou celle
// de la sorte de document, et son titre, dans le cadre « Le jardin » (directeur,
// 23/12/2026). Le Coran aussi : son violet et « القرآن الكريم » ; son ancien
// dessin (double filet, medaillon) est retire (directeur, 02/01/2027).

import 'package:flutter/material.dart';

import '../i18n/strings.g.dart';
import '../tc_bibliotheque/couverture_ressource.dart';
import '../tc_bibliotheque/couvertures_livres.dart';
import '../tc_bibliotheque/library_resource.dart';
import '../theme/app_radius.dart';
import 'couverture_document.dart';
import 'image_livre.dart';

/// La couverture d'un support : un livre, un document, ou le Coran. La meme dans la Bibliotheque et sur l'etagere de la salle.
///
/// **Aucune couleur n'est posee ici** : elles viennent de
/// [AppCouleursCouverture], identiques en clair et en sombre (une couverture
/// est un objet). Le titre ne se reduit que si la hauteur manque, jamais en
/// coupant un mot ; il est lu en entier, dans la langue de l'interface, par le
/// lecteur d'ecran.
class CouvertureSupport extends StatelessWidget {
  /// Cree une couverture.
  ///
  /// Le Coran a toujours son image : elle vient de son type, l'appelant n'a pas
  /// a la nommer (02/01/2027, l'ancienne couverture restait sur l'accueil).
  const CouvertureSupport({
    required this.titre,
    required this.couverture,
    this.mention,
    this.repere,
    this._livre,
    this.aSonImage = false,
    super.key,
  });

  /// Le titre du support, dans la langue de l'interface : ecrit sur la
  /// couverture de l'academie, lu par le lecteur d'ecran (le Coran ecrit, lui,
  /// « القرآن الكريم »).
  final String titre;

  /// Ce qui choisit la couverture : le type du support.
  final CouvertureRessource couverture;

  /// Une mention courte sous le titre (« A valider »), ou `null`.
  final String? mention;

  /// Le repere du support dans le parcours (« Etape 1 »), ou `null`.
  final String? repere;

  /// La couverture dessinee du livre, quand il en a une : elle se pose sur la
  /// couverture ci-dessous des que son image est la. Un support a valider garde
  /// la couverture qui porte sa mention.
  CouvertureLivre? get livre =>
      _livre ?? (coran ? CouvertureLivre.moushaf : null);
  final CouvertureLivre? _livre;

  /// Vrai quand une image deposee par la direction arrive par-dessus.
  final bool aSonImage;

  /// Le rapport largeur sur hauteur : celui d'un livre, jamais un carre.
  static const double rapport = 3 / 4;

  /// En dessous, une couverture est petite (une ligne de liste).
  static const double largeurPetite = 96;

  /// La part du blanc reprise par le dos et le filet de l'academie.
  static const double opaciteFilet = 0.36;

  /// Vrai pour la couverture du Coran.
  bool get coran => couverture.type == TypeRessource.quran;

  @override
  Widget build(BuildContext context) {
    final String? mention = this.mention;
    return Semantics(
      label: <String>[titre, ?repere, ?mention].join(', '),
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: rapport,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            CouvertureDocument(
              titre: coran ? t.salle.etagere.coranCouverture.titre : titre,
              type: couverture.type,
              livre: mention == null || coran ? livre : null,
              aSonImage: aSonImage,
              repere: repere,
              mention: mention,
            ),
            if (livre case final CouvertureLivre l when mention == null)
              ClipRRect(
                borderRadius: AppRadius.arrondiXs,
                child: ImageLivre(livre: l),
              ),
          ],
        ),
      ),
    );
  }
}
