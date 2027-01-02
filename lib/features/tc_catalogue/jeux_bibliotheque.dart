/// Les jeux de la Bibliotheque (directeur, 02/01/2027 : « le jeu, il est a part
/// [...] sa propre entree sur le catalogue, comme avec tous les autres jeux
/// aussi [...] avec la miniature qui est adaptee »).
///
/// Un jeu n'est pas un document du serveur : il vient d'un livre de l'academie,
/// et se montre a qui a ce livre. Ecouter le Coran n'est pas un jeu : cela
/// reste dans son livre.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/apprendre/document_planche.dart';
import '../../core/apprendre/vignette_document.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/lettres_du_jeu.dart' show leconOuverture;
import '../../core/livres_classe/livre_classe.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/image_livre.dart' show ImageDuSite;
import '../../core/widgets/pressable.dart';
import 'routes_tc_b.dart' show RoutesTcB;

/// Les jeux des livres [ressources], dans la langue courante.
List<DocumentPlanche> jeuxDeLaBibliotheque(Set<String> ressources) {
  final c = t.livresClasse.niveaux.catalogue;
  DocumentPlanche jeu(
    String cle,
    LivreClasse livre,
    String titre,
    String description, {
    String? lecon,
  }) => DocumentPlanche(
    id: 'jeu-$cle',
    titre: titre,
    description: description,
    type: TypeDocumentPlanche.jeu,
    rayon: RayonPlanche.jeux,
    ouverture: OuvrirDansLApplication(
      RoutesTcB.versJeu(livre.ressourceId, lecon: lecon),
      pardessus: true,
    ),
    motsDeLApplication: true,
    vignette: MiniatureDuJeu(cle),
  );
  return <DocumentPlanche>[
    if (ressources.contains(
      LivreClasse.apprendre.ressourceId,
    )) ...<DocumentPlanche>[
      jeu(
        'lettres',
        LivreClasse.apprendre,
        t.livresClasse.niveaux.titre,
        t.livresClasse.niveaux.description,
      ),
      jeu(
        'lecon',
        LivreClasse.apprendre,
        c.lecon,
        c.leconDetail,
        lecon: leconOuverture,
      ),
    ],
    if (ressources.contains(LivreClasse.ablutions.ressourceId))
      jeu('ablutions', LivreClasse.ablutions, c.ablutions, c.ablutionsDetail),
    if (ressources.contains(LivreClasse.priere.ressourceId))
      jeu('priere', LivreClasse.priere, c.priere, c.priereDetail),
  ];
}

/// Les jeux, au-dessus du catalogue de la direction : elle les ouvre et les
/// essaie. Ils n'ont ni version ni fiche, ce ne sont pas des documents deposes.
class RangeeDesJeux extends StatelessWidget {
  /// Cree la rangee.
  const RangeeDesJeux({super.key});

  @override
  Widget build(BuildContext context) {
    final List<DocumentPlanche> jeux = jeuxDeLaBibliotheque(<String>{
      for (final LivreClasse l in LivreClasse.values) l.ressourceId,
    });
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        // Un titre en tres grands caracteres veut toute la ligne.
        final int n = MediaQuery.textScalerOf(context).scale(1) > 1.4
            ? 1
            : c.maxWidth >= AppPage.largeurLecture
            ? jeux.length
            : 2;
        final double largeur = ((c.maxWidth - AppSpacing.sm * (n - 1)) / n)
            .floorToDouble();
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            for (final DocumentPlanche d in jeux)
              SizedBox(width: largeur, child: _CarteJeu(d)),
          ],
        );
      },
    );
  }
}

class _CarteJeu extends StatelessWidget {
  const _CarteJeu(this.jeu);

  final DocumentPlanche jeu;

  @override
  Widget build(BuildContext context) => Pressable(
    key: ValueKey<String>('catalogue-${jeu.id}'),
    onPress: () => unawaited(
      context.push((jeu.ouverture as OuvrirDansLApplication).chemin),
    ),
    libelleSemantique: jeu.titre,
    arrondiFocus: AppRadius.arrondiMd,
    child: ExcludeSemantics(
      child: DecoratedBox(
        decoration: AppPalette.of(context).surfaceRaised
            .decoration(borderRadius: AppRadius.arrondiMd),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: AppSpacing.section,
                child: VignetteDocument(document: jeu, compacte: true),
              ),
              Ecart.hMd,
              Expanded(
                child: Text(
                  jeu.titre,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// La miniature d'un jeu : une vraie scene du jeu, sans un mot, la meme dans
/// toutes les langues. Tant qu'elle n'est pas la, le ciel du jeu.
class MiniatureDuJeu extends StatelessWidget {
  /// Cree la miniature du jeu [cle].
  const MiniatureDuJeu(this.cle, {super.key});

  /// Lequel.
  final String cle;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppPaletteJeu.mer.ciel.background,
    child: Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Center(
          child: Icon(
            AppIcons.etoile.actif,
            size: AppSpacing.respiration,
            color: AppPaletteJeu.mer.ciel.onBackground,
          ),
        ),
        ImageDuSite('couvertures/${_fichiers[cle]!}'),
      ],
    ),
  );

  /// Le nom porte l'empreinte du fichier, comme les couvertures des livres.
  static const Map<String, String> _fichiers = <String, String>{
    'lettres': 'jeu-lettres-0bc3b630.webp',
    'lecon': 'jeu-lecon-5d4c541e.webp',
    'ablutions': 'jeu-ablutions-ee00b302.webp',
    'priere': 'jeu-priere-39993a0f.webp',
  };
}
