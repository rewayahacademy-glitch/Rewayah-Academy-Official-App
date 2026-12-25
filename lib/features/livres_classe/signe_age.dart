import 'dart:convert' show jsonDecode;

import 'package:flutter/material.dart';

import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/signes_age.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import 'peintre_page_livre.dart';

/// Les six signes, lus une fois : un garcon, un adolescent, un homme ; une
/// fille, une adolescente, une femme.
final LivreLu _signes = LivreLu.depuisJson(
  jsonDecode(signesDeLAge) as Map<String, Object?>,
);

/// Un signe n'a aucun texte a composer.
final TextesPageLivre _sansTexte = TextesPageLivre();

/// Le petit signe d'un age, en haut d'un livre (directeur, 24/12/2026 : « il
/// faut juste afficher un petit icône en haut qui désigne l'enfant ou
/// l'adulte »).
///
/// C'est la personne des pages, vue dans un cadre qui ne bouge pas, comme sur un
/// mur ou l'on marque les tailles : un enfant n'arrive qu'a mi-hauteur, un
/// adulte le remplit. Il ne remplace jamais le nom de l'age, qui est toujours lu
/// par le lecteur d'ecran.
class SigneDeLAge extends StatelessWidget {
  /// Cree le signe.
  const SigneDeLAge({
    required this.age,
    required this.femme,
    super.key,
    this.diametre = AppSpacing.xxxl,
  });

  /// L'age.
  final AgeLivre age;

  /// Une fille ou une femme.
  final bool femme;

  /// Le diametre du disque.
  final double diametre;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: diametre,
      child: DecoratedBox(
        decoration: AppPalette.of(context).washAccent
            .decoration(borderRadius: AppRadius.arrondiFull),
        child: ClipOval(
          child: CustomPaint(
            painter: PeintrePageLivre(
              livre: _signes,
              page: _signes.page('${age.name}-${femme ? 'f' : 'h'}', 1),
              textes: _sansTexte,
            ),
          ),
        ),
      ),
    ),
  );
}
