import 'package:flutter/material.dart';

import '../accessibilite/texte_sans_coupure.dart';
import '../icons/app_icons.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'action_principale.dart' show AttenteVivante;
import 'pressable.dart';

/// L'encre des liens posés sur une surface qui n'est pas celle de la page
/// (IMAGE-CANDIDAT, directeur, 16/11/2026) : dans la bulle « de soi » de la
/// messagerie, fond violet de marque, un lien en `inkAccent` était violet sur
/// violet. Une surface qui change le fond de ses enfants pose cette portée une
/// fois, avec la fonction `applyTo` de SA paire (la même que son texte) ; tout
/// `LienFleche` dessous prend cette encre, souligné, l'icône de la même encre.
/// Un `encre` donné explicitement au lien l'emporte.
class EncreLienSurFond extends InheritedWidget {
  /// Pose la portée.
  const EncreLienSurFond({
    required TextStyle Function(TextStyle base) this.encre,
    required super.child,
    super.key,
  });

  /// Une surface qui a son propre fond clair (`AppCard`) remet l'encre de lien
  /// de la page : un lien dans une carte posee dans une bulle « de soi » ne
  /// prend pas l'encre de la bulle.
  const EncreLienSurFond.page({required super.child, super.key}) : encre = null;

  /// La fonction `applyTo` de la paire de la surface, ou `null` : encre de la
  /// page.
  final TextStyle Function(TextStyle base)? encre;

  /// La portée la plus proche, ou `null` : encre de lien de la page.
  static EncreLienSurFond? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EncreLienSurFond>();

  @override
  bool updateShouldNotify(EncreLienSurFond ancien) => encre != ancien.encre;
}

/// Un lien de texte suivi d'une fleche : « Voir tout -> », « Voir
/// l'historique -> » (manifeste visuel Tuteur V1, section 3.4).
///
/// **Un lien, pas un bouton.** Il ne porte aucune surface : encre `inkAccent`,
/// souligne au survol, et c'est tout. L'action dominante d'un ecran reste
/// `ActionPrincipale` ; un lien fleche mene ailleurs, il n'engage rien.
///
/// La fleche est decorative : le libelle seul porte le sens, et c'est lui que
/// lit le lecteur d'ecran. Elle se miroite en arabe
/// (`AppIcons.flecheAction`). La cible tactile fait au moins 48 sur 48, meme
/// quand le texte est plus petit (`Pressable`).
class LienFleche extends StatelessWidget {
  /// Cree un lien.
  const LienFleche({
    required this.libelle,
    required this.onPress,
    super.key,
    this.fleche = true,
    this.icone,
    this.annonceLien = false,
    this.alignerEnFin = false,
    this.alignerEnDebut = false,
    this.legende = false,
    this.libelleSemantique,
    this.encre,
    this.focusNode,
    this.enCours = false,
  });

  /// Vrai : le geste du lien attend le serveur (H11-SUITE, directeur,
  /// 18/12/2026 : « tout bouton qui attend le serveur montre son attente »).
  /// L'anneau d'attente partage (`AttenteVivante`, celui d'`ActionPrincipale`
  /// et de `LigneRubrique.enCours`) prend la place de la fleche, a sa taille :
  /// rien ne bouge ; le lien ne se presse plus, un second appui ne relance
  /// rien ; « Chargement » est dit au lecteur d'ecran. Un lien sans fleche
  /// montre l'anneau au meme endroit, apres le libelle.
  final bool enCours;

  /// La cle de l'anneau d'attente, pour les tests ([enCours]).
  static const Key cleAttente = ValueKey<String>('lien-fleche-attente');

  /// Le noeud de focus du lien, pour y ramener le focus quand c'est lui qui
  /// manque (BOUTONS-GRISES-1 : « Choisissez d'abord la photo »). Par defaut,
  /// celui de `Pressable`.
  final FocusNode? focusNode;

  /// Ce que lit le lecteur d'ecran quand il doit dire plus que le texte
  /// visible (« 4 presents sur 4 attendus » pour un « 4/4 »). Par defaut, le
  /// libelle.
  final String? libelleSemantique;

  /// L'encre du lien, pour une surface qui n'est pas celle de la page (la
  /// salle en direct) : la fonction `applyTo` d'une paire ou d'une encre de la
  /// palette, jamais une couleur seule. Par defaut, `inkAccent`.
  final TextStyle Function(TextStyle base)? encre;

  /// Vrai : le lien se range au bord de fin, comme les actions qu'il suit
  /// (HL-A-3) : aucun retrait de fin, lignes alignees en fin quand le texte
  /// passe a la ligne (200 %, 390). Faux (defaut) : rendu inchange.
  final bool alignerEnFin;

  /// Vrai : le lien part du bord de debut, comme le texte qu'il precede
  /// (aucun retrait de debut) : un « Revenir aux supports » en tete d'un
  /// contenu, aligne sur les lignes qui suivent. Faux (defaut) : rendu
  /// inchange. La cible tactile reste de 48 sur 48.
  final bool alignerEnDebut;

  /// Registre de legende (`labelSmall`, fleche plus petite) : le « Voir tout »
  /// d'un titre de rubrique dense. La cible tactile reste de 48 sur 48.
  final bool legende;

  /// Icone decorative facultative devant le libelle (« Comment ca marche ? »
  /// precede de `AppIcons.info`). Le libelle seul reste lu.
  final AppIcon? icone;

  /// Le texte du lien : un verbe et son objet (« Voir l'historique »).
  final String libelle;

  /// La destination. `null` rend le lien inerte ; un lien qui ne mene nulle
  /// part ne devrait d'ailleurs pas etre rendu.
  final VoidCallback? onPress;

  /// Vrai : annonce comme lien (Semantics.link), non comme bouton. Pour un
  /// lien qui deplace le focus dans l'ecran (AD-6).
  final bool annonceLien;

  /// Faux pour un lien sans fleche, en fin de phrase par exemple.
  final bool fleche;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle base =
        (legende ? textes.labelSmall : textes.labelLarge) ?? const TextStyle();
    final double tailleIcone = legende ? AppSpacing.md : AppSpacing.lg;
    final EncreLienSurFond? surFond = EncreLienSurFond.maybeOf(context);
    final TextStyle Function(TextStyle) encreLien =
        encre ?? surFond?.encre ?? palette.inkAccent.applyTo;
    // Sur un fond qui n'est pas celui de la page, le lien ne se distingue plus
    // par sa couleur : il est souligne en permanence.
    final bool souligneToujours = encre == null && surFond?.encre != null;
    final Color? couleurIcone = encreLien(const TextStyle()).color;

    return Pressable.selon(
      // H11-SUITE : en attente, le lien ne se presse plus.
      onPress: enCours ? null : onPress,
      libelleSemantique: libelleSemantique ?? libelle,
      lien: annonceLien,
      focusNode: focusNode,
      arrondiFocus: AppRadius.arrondiSm,
      constructeur: (BuildContext contexte, EtatPression etat) => Padding(
        padding: alignerEnFin
            ? const EdgeInsetsDirectional.only(start: AppSpacing.xs)
            : alignerEnDebut
            ? const EdgeInsetsDirectional.only(end: AppSpacing.xs)
            : const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        // Le libelle est deja porte par `Pressable` : le texte visible est
        // retire de l'arbre semantique pour ne pas etre lu deux fois. Seule
        // l'attente (H11-SUITE) y reste : « Chargement » est dit.
        child: Row(
          mainAxisSize: MainAxisSize.min,
          // K-54 : sous la cible minimale de 48, le contenu reste au centre.
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (icone != null) ...<Widget>[
              ExcludeSemantics(
                child: IconTheme(
                  data: IconThemeData(color: couleurIcone, size: AppSpacing.lg),
                  child: Icon(icone!.repos),
                ),
              ),
              Ecart.hXs,
            ],
            // COUPE-MOTS-1 : le libelle passe a la ligne entre les mots,
            // jamais dans un mot (« Ecrire a l'admini / stration » a 200 %).
            Flexible(
              child: ExcludeSemantics(
                child: TexteSansCoupure(
                  libelle,
                  textAlign: alignerEnFin ? TextAlign.end : null,
                  style: encreLien(base).copyWith(
                    decoration: souligneToujours || etat.survole || etat.focus
                        ? TextDecoration.underline
                        : TextDecoration.none,
                  ),
                ),
              ),
            ),
            if (enCours) ...<Widget>[
              Ecart.hXs,
              SizedBox.square(
                key: LienFleche.cleAttente,
                dimension: tailleIcone,
                child: AttenteVivante(encre: couleurIcone, taille: tailleIcone),
              ),
            ] else if (fleche) ...<Widget>[
              Ecart.hXs,
              ExcludeSemantics(
                child: IconTheme(
                  data: IconThemeData(color: couleurIcone, size: tailleIcone),
                  child: Icon(AppIcons.flecheAction.repos),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
