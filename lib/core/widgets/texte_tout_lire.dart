// Un texte long se resume puis se tronque (directeur, 18/12/2026 : « L'usage
// voudrait, si le texte est long, d'ecrire une portion et proposer un lien pour
// lire le reste »). Deux usages, un seul composant :
//
// - l'apercu (GESTION-ELEVES LOT 3B, 13/12/2026, ligne 14 de l'inventaire) :
//   un texte deja ecrit (une note interne, la note d'un signalement) se montre
//   sur quelques lignes ; « Tout lire » le deplie sur place, « Reduire » le
//   replie. Le lien n'apparait que si le texte depasse vraiment (mesure au
//   texte agrandi compris), jamais par principe ;
// - le resume (H4-BIS, 18/12/2026) : un resume ecrit pour etre lu seul, puis
//   « Lire la suite », qui deplie la suite sur place ;
// - la portion (H24, 18/12/2026 ; CLAUDE.md, regle 7 : « quelques lignes,
//   puis Lire la suite qui ouvre le texte entier ») : un texte d'un seul
//   tenant (la bio d'un enseignant sur sa fiche) montre ses quatre premieres
//   lignes, puis « Lire la suite » l'ouvre en entier sur place, « Reduire »
//   le replie. Comme l'apercu, le lien n'apparait que si le texte depasse.
//
// Rien n'est lu au serveur : le texte est deja la. Ne devoile rien d'un clic
// sur la page ailleurs (« regarder n'ecrit jamais »). Ne recompose ni bouton
// ni lien : `LienFleche` sans fleche, l'encre de la surface qui le porte
// (`EncreLienSurFond`).
//
// Ce composant etait `lib/features/admin_eleves/texte_tout_lire.dart` : il est
// monte au core par H4-BIS (le candidat et la direction s'en servent), sans
// rien recreer. `Depliant` (la hauteur qui suit le contenu) vivait dans
// l'onglet Dossier du candidat : il le suit ici, l'onglet le reexporte.

import 'package:flutter/material.dart';

import '../accessibilite/mode_accessibilite.dart';
import '../accessibilite/sens_du_contenu.dart';
import '../i18n/strings.g.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_spacing.dart';
import 'lien_fleche.dart';

bool _effetsReduits(BuildContext context) =>
    EffetsReduits.de(context) || AppMouvement.mouvementReduit(context);

/// Ce qui se deplie sous une ligne : la hauteur suit le contenu en douceur.
/// Sous « Reduire les effets », le contenu est pose d'emblee, sans mouvement
/// (un `AnimatedSize` de duree nulle se relance pendant sa propre mise en
/// page : il n'est alors pas construit du tout).
class Depliant extends StatelessWidget {
  /// Cree le depliant.
  const Depliant({required this.child, super.key});

  /// Le contenu ; une boite vide de pleine largeur quand la ligne est repliee.
  final Widget child;

  @override
  Widget build(BuildContext context) => _effetsReduits(context)
      ? child
      : AnimatedSize(
          duration: AppMouvement.apparition,
          curve: AppMouvement.entree,
          alignment: AlignmentDirectional.topStart,
          child: child,
        );
}

/// Un texte long, replie : en apercu (« Tout lire »), en resume ou en portion
/// (« Lire la suite »).
class TexteToutLire extends StatefulWidget {
  /// Un apercu : [texte] replie sur [lignes] lignes, « Tout lire » s'il
  /// depasse.
  const TexteToutLire(this.texte, {this.style, super.key})
    : suite = null,
      lignesRepliees = null,
      _portion = false;

  /// Un resume : [texte] toujours lu en entier, puis « Lire la suite » qui
  /// deplie [suite] dessous (paragraphes separes par une ligne vide).
  const TexteToutLire.resume(
    this.texte, {
    required String this.suite,
    this.style,
    super.key,
  }) : lignesRepliees = null,
       _portion = false;

  /// Une portion (regle 7 du directeur, 18/12/2026) : [texte] replie sur
  /// [lignesPortion] lignes, puis « Lire la suite » qui l'ouvre en entier
  /// sur place, s'il depasse.
  ///
  /// H26 (18/12/2026) : [lignesRepliees] replie sur moins de lignes la ou la
  /// portion est une ligne de liste (le motif d'une seance annulee dans
  /// l'historique de l'eleve) ; `null` : [lignesPortion].
  const TexteToutLire.portion(
    this.texte, {
    this.style,
    this.lignesRepliees,
    super.key,
  }) : suite = null,
       _portion = true;

  /// Le texte, ou le resume, deja isole (`isolerSens`) si besoin.
  final String texte;

  /// La suite d'un resume ; `null` pour un apercu.
  final String? suite;

  /// Le style du texte.
  final TextStyle? style;

  /// Vrai pour une portion ([TexteToutLire.portion]).
  final bool _portion;

  /// Le nombre de lignes d'une portion repliee, quand il n'est pas
  /// [lignesPortion] ; `null` hors d'une portion.
  final int? lignesRepliees;

  /// Le nombre de lignes d'un apercu replie.
  static const int lignes = 3;

  /// Le nombre de lignes d'une portion repliee (« quelques lignes », H21 :
  /// quatre).
  static const int lignesPortion = 4;

  /// La cle du lien « Tout lire » / « Lire la suite » / « Reduire ».
  static const Key cleLien = ValueKey<String>('texte-tout-lire');

  /// La cle de la suite d'un resume, quand elle est depliee.
  static const Key cleSuite = ValueKey<String>('texte-tout-lire-suite');

  @override
  State<TexteToutLire> createState() => _TexteToutLireState();
}

class _TexteToutLireState extends State<TexteToutLire> {
  bool _ouvert = false;

  int get _lignes => widget._portion
      ? widget.lignesRepliees ?? TexteToutLire.lignesPortion
      : TexteToutLire.lignes;

  bool _depasse(BoxConstraints c, TextStyle style) {
    if (!c.hasBoundedWidth || c.maxWidth <= 0) return false;
    final TextPainter mesure = TextPainter(
      text: TextSpan(text: widget.texte, style: style),
      maxLines: _lignes,
      textDirection: sensDuContenu(context, widget.texte),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: c.maxWidth);
    final bool depasse = mesure.didExceedMaxLines;
    mesure.dispose();
    return depasse;
  }

  Widget _lien(String libelle) => Semantics(
    expanded: _ouvert,
    child: LienFleche(
      key: TexteToutLire.cleLien,
      libelle: _ouvert ? t.commun.texteLong.reduire : libelle,
      fleche: false,
      alignerEnDebut: true,
      onPress: () => setState(() => _ouvert = !_ouvert),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final TextStyle style =
        widget.style ??
        Theme.of(context).textTheme.bodyMedium ??
        const TextStyle();
    final String? suite = widget.suite;
    if (suite != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(widget.texte, style: style),
          Depliant(
            child: _ouvert
                ? Padding(
                    padding: const EdgeInsetsDirectional.only(
                      top: AppSpacing.md,
                    ),
                    child: Text(
                      suite,
                      key: TexteToutLire.cleSuite,
                      style: style,
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          Ecart.vXs,
          _lien(t.commun.texteLong.lireLaSuite),
        ],
      );
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final bool depasse = _depasse(c, style);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Depliant(
              child: Text(
                widget.texte,
                style: style,
                maxLines: _ouvert || !depasse ? null : _lignes,
                overflow: _ouvert || !depasse
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
              ),
            ),
            if (depasse) ...<Widget>[
              Ecart.vXs,
              _lien(
                widget._portion
                    ? t.commun.texteLong.lireLaSuite
                    : t.commun.texteLong.toutLire,
              ),
            ],
          ],
        );
      },
    );
  }
}
