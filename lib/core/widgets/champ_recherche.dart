// Le champ de recherche partage.
//
// Un seul champ pour toutes les recherches d'une liste (Messages, Le Studio,
// Communaute) : etiquete, avec son aide, la loupe en tete et « Effacer la
// recherche » au bout, rendu seulement s'il y a quelque chose a effacer.
// L'ecran donne ses textes et ses cles ; il ne recompose ni le champ ni son
// bouton.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../accessibilite/sens_du_contenu.dart';
import '../accessibilite/texte_sans_coupure.dart';
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import 'bouton_icone.dart';

/// Le champ de recherche d'une liste.
class ChampRecherche extends StatelessWidget {
  /// Cree le champ.
  const ChampRecherche({
    required this.controleur,
    required this.libelle,
    required this.aide,
    super.key,
    this.cleChamp,
    this.cleEffacer,
    this.autofocus = false,
    this.focusNode,
    this.onChange,
    this.onValider,
    this.compact = false,
  });

  /// Le texte cherche ; l'appelant l'ecoute, ou passe [onChange].
  final TextEditingController controleur;

  /// L'etiquette du champ, lue par le lecteur d'ecran (« Rechercher une
  /// conversation »).
  final String libelle;

  /// L'aide dans le champ vide (« Nom, Classe ou dossier »).
  final String aide;

  /// Vrai : un champ d'une ligne de 48, le mot dans le champ, sans etiquette
  /// flottante ni aide visible (l'etiquette reste dite au lecteur d'ecran),
  /// pour tenir sur la meme ligne que deux boutons d'icone.
  final bool compact;

  /// La cle du champ de saisie, pour les tests de l'ecran.
  final Key? cleChamp;

  /// La cle du bouton qui efface, pour les tests de l'ecran.
  final Key? cleEffacer;

  /// Vrai : le champ prend le focus a l'apparition (surface du telephone).
  final bool autofocus;

  /// Le noeud de focus du champ, si l'appelant en a besoin.
  final FocusNode? focusNode;

  /// Chaque changement du texte, effacement compris ; facultatif quand
  /// l'appelant ecoute [controleur].
  final ValueChanged<String>? onChange;

  /// La validation explicite (touche Entree, bouton de recherche du clavier) :
  /// la recherche partira sans attendre son delai.
  final ValueChanged<String>? onValider;

  void _effacer() {
    controleur.clear();
    onChange?.call('');
  }

  /// La place que l'etiquette perd dans le champ : la loupe (une cible de
  /// 48) et les marges interieures du theme, de part et d'autre.
  static const double _retraitEtiquette =
      AppTouchTarget.standard + 2 * AppSpacing.lg;

  /// Le nombre de lignes de l'aide quand l'etiquette est sortie du champ.
  static const int _lignesAide = 3;

  /// La largeur qu'il faut au champ pour que [libelle], et [aide] si elle est
  /// donnee, y tiennent chacun sur une ligne, a la taille du texte de [context].
  /// Plus etroit, l'etiquette se pose au-dessus du champ, et l'aide, qui garde
  /// sa place meme cachee, lui donne une ligne de plus : c'est ce qu'une
  /// `RangeeCommandes` doit lui laisser.
  static double largeurMinimale(
    BuildContext context,
    String libelle, {
    String? aide,
  }) {
    double plusLong = 0;
    for (final String texte in <String>[libelle, ?aide]) {
      final TextPainter mesure = TextPainter(
        text: TextSpan(
          text: texte,
          style: DefaultTextStyle.of(context).style
              .merge(Theme.of(context).textTheme.bodyLarge),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      plusLong = math.max(plusLong, mesure.width);
      mesure.dispose();
    }
    return plusLong + _retraitEtiquette;
  }

  /// Vrai quand l'etiquette ne tient pas sur une ligne dans le champ, a toute
  /// taille de texte.
  bool _etiquetteDehors(BuildContext context, double largeur) =>
      largeur.isFinite && largeurMinimale(context, libelle) > largeur;

  @override
  Widget build(BuildContext context) {
    // Un champ de recherche n'a pas a s'etirer sur 1046 points : il se borne
    // a la largeur d'un formulaire, pose au debut de la ligne, comme la
    // recherche de la coquille d'administration (L4-07). Sur telephone, la
    // colonne est plus etroite que la borne et rien ne change.
    return Align(
      alignment: AlignmentDirectional.centerStart,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppPage.largeurFormulaire),
        child: _champ(context),
      ),
    );
  }

  Widget _champ(BuildContext context) {
    final r = t.commun.recherche;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        final bool dehors =
            !compact && _etiquetteDehors(context, contraintes.maxWidth);
        final Widget champ = ValueListenableBuilder<TextEditingValue>(
          valueListenable: controleur,
          builder: (BuildContext context, TextEditingValue valeur, Widget? _) =>
              TextField(
                key: cleChamp,
                controller: controleur,
                focusNode: focusNode,
                autofocus: autofocus,
                // PE-D11 : le sens du texte TAPE (un nom arabe de droite a
                // gauche, un nom latin de gauche a droite), recalcule a la
                // frappe ; vide, celui de l'interface.
                textDirection: sensDeTexte(
                  valeur.text,
                  Directionality.of(context),
                ),
                textInputAction: TextInputAction.search,
                onChanged: onChange,
                onSubmitted: onValider,
                decoration: InputDecoration(
                  labelText: dehors || compact ? null : libelle,
                  hintText: compact ? libelle : aide,
                  isDense: compact,
                  constraints: compact
                      ? const BoxConstraints.tightFor(
                          height: AppTouchTarget.standard,
                        )
                      : null,
                  contentPadding: compact
                      ? const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSpacing.lg,
                        )
                      : null,
                  // L'aide passe a la ligne dans le champ au lieu d'etre tronquee.
                  hintMaxLines: _lignesAide,
                  prefixIcon: ExcludeSemantics(
                    child: Icon(AppIcons.recherche.repos),
                  ),
                  suffixIcon: valeur.text.isEmpty
                      ? null
                      : BoutonIcone(
                          key: cleEffacer,
                          icone: AppIcons.effacer,
                          libelle: r.effacer,
                          infobulle: r.effacer,
                          onPress: _effacer,
                        ),
                ),
              ),
        );
        if (!dehors) return champ;
        // Une etiquette qui ne tient pas dans le champ se pose au-dessus,
        // entiere, passee a la ligne entre ses mots. Elle reste le nom du
        // champ pour le lecteur d'ecran, posee sur le champ et non lue deux
        // fois.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ExcludeSemantics(
              child: TexteSansCoupure(
                libelle,
                style: AppPalette.of(context).inkMuted.applyTo(
                  Theme.of(context).textTheme.labelLarge ?? const TextStyle(),
                ),
              ),
            ),
            Ecart.vXs,
            Semantics(label: libelle, child: champ),
          ],
        );
      },
    );
  }
}
