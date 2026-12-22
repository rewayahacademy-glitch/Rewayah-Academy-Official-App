// La commande ronde de la salle de cours : un disque, une icone, un mot dessous.
//
// ETATS-BTN-1 (revue du directeur, 01/10/2026, K-54 et K-56). Micro, camera,
// son recu, agrandir : ce sont des bascules, et leur etat se lit sans
// ambiguite par TROIS signaux cumules, jamais par la couleur seule :
//
// 1. la forme du disque : plein et contraste quand la bascule est active,
//    contour seul (fond transparent) quand elle est inactive ;
// 2. l'icone : une icone differente (micro / micro barre, camera / camera
//    barree), choisie par l'appelant ;
// 3. le mot d'etat sous l'icone (« Micro ouvert » / « Micro coupe »), jamais
//    masque, meme quand la rangee est trop etroite pour les autres libelles.
//
// Un seul composant pour le dock de la seance et pour la salle : on
// l'ameliore, on n'en recree pas un (lib/CLAUDE.md).

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/enums.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_contour.dart';
import '../theme/app_metriques.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'action_principale.dart' show AttenteVivante;
import 'pressable.dart';

/// Le fond d'une [CommandeSalle] qui n'est pas une bascule, ou le fond de sa
/// bascule quand elle est active.
enum FondCommande {
  /// Surface surelevee : Camera, Agrandir, Reseau.
  surface,

  /// Disque plein d'alerte : Quitter.
  alerte,

  /// Disque plein de la paire succes : Parler, en guidee (Q1).
  succes,

  /// Disque plein de la paire primaire : Camera, en guidee (Q1).
  primaire,

  /// Surface surelevee, icone a l'encre de succes : Reseau (image CLV-06).
  reseau,
}

/// Le diametre commun des commandes d'une rangee : la cible tactile du mode
/// d'interface, plus un palier, pour tenir la taille des images (≈ 56 en
/// standard). En Interface guidee, la cible tactile du mode enfant elle-meme
/// (Q1, S CLV-05 : 72).
double diametreCommandeSalle(BuildContext context) {
  final AppMetriques metriques = AppMetriques.of(context);
  return metriques.mode == InterfaceMode.enfant
      ? metriques.cibleTactile
      : metriques.cibleTactile + AppSpacing.sm;
}

/// Vrai tant que le texte n'est pas tres agrandi : le mot d'etat d'une bascule
/// se montre. Au-dela, il passe en infobulle (voir [CommandeSalleCompacte]).
bool motEtatVisible(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) <= AppContour.seuilTexteAgrandi;

/// ETATS-MA-1 (decision du 05/10/2026, WCAG 1.4.1) : en Mode Accessibilite,
/// texte au-dela de 130 %, les commandes de la salle passent sur deux rangees
/// ([CommandesSurDeuxRangees]) pour que le mot d'etat des bascules reste
/// visible. Hors Mode Accessibilite, rien ne change.
bool commandesSurDeuxRangees(BuildContext context) =>
    AppMetriques.of(context).mode == InterfaceMode.enfant &&
    !motEtatVisible(context);

/// La largeur d'une case de rangee pour une commande : une bascule porte un
/// mot d'etat de deux mots, donc deux cibles ; les autres, une cible et un
/// ecart. Jamais sous 48 de cible, jamais collees (revue 01/10, ETATS-BTN-1).
double largeurCaseCommande(BuildContext context, {required bool bascule}) {
  final double cible = AppMetriques.of(context).cibleTactile;
  return bascule && motEtatVisible(context) ? cible * 2 : cible + AppSpacing.sm;
}

/// La largeur de case d'une bascule qui MONTRE son mot d'etat. ETATS-MA-1 :
/// en Mode Accessibilite au-dela de 130 %, le mot reste aussi dans la
/// rangee unique du bureau ; la case garde alors deux cibles (le mot passe
/// sur deux lignes sans se couper). Ailleurs, [largeurCaseCommande].
///
/// DOCK-X2-1 (decision du 05/10/2026 : le mot d'etat reste, sans coupure) :
/// HORS Mode Accessibilite, au-dela de 130 %, la rangee du bureau montre
/// encore le mot ; la case retombait pourtant a une cible et un ecart, et le
/// mot s'y coupait (« Camér / a allu… »). Elle garde alors deux cibles, et
/// au moins la largeur du plus long mot de [libelle] au [style] et a
/// l'echelle courants : le mot passe a la ligne ENTRE ses mots, jamais
/// dedans. Jusqu'a 130 %, rien ne change.
double largeurCaseBasculeAvecMot(
  BuildContext context, {
  String? libelle,
  TextStyle? style,
}) {
  final double cible = AppMetriques.of(context).cibleTactile;
  if (commandesSurDeuxRangees(context)) return cible * 2;
  if (motEtatVisible(context)) {
    return largeurCaseCommande(context, bascule: true);
  }
  final String? mot = libelle;
  return math.max(
    cible * 2,
    mot == null ? 0 : _largeurPlusLongMot(context, mot, style),
  );
}

/// La largeur du plus long mot de [texte] (suite sans espace), au [style] et
/// a l'echelle de texte courants, arrondie au pixel superieur.
double _largeurPlusLongMot(
  BuildContext context,
  String texte,
  TextStyle? style,
) {
  double plusLarge = 0;
  for (final String mot in texte.split(RegExp(r'\s+'))) {
    if (mot.isEmpty) continue;
    final TextPainter peintre = TextPainter(
      text: TextSpan(text: mot, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    plusLarge = math.max(plusLarge, peintre.width.ceilToDouble());
    peintre.dispose();
  }
  return plusLarge;
}

/// EN-12 (UX_REVIEW_04 n° 17 d, K-42) : la rangee est trop serree ou le texte
/// agrandi. Les commandes ordinaires y passent en icone seule (le libelle reste
/// lu par le lecteur d'ecran et montre en infobulle) et le disque tient sa case
/// moins un ecart, sans descendre sous la cible tactile. Une bascule garde son
/// mot d'etat : c'est un de ses trois signaux.
class CommandeSalleCompacte extends InheritedWidget {
  const CommandeSalleCompacte({
    required this.diametre,
    required super.child,
    this.garderMotEtat = false,
    super.key,
  });

  /// Le diametre des disques de la rangee compacte.
  final double diametre;

  /// Vrai : une bascule garde son mot d'etat a toute taille de texte, et
  /// remplit la case que lui donne sa rangee (ETATS-MA-1, deux rangees).
  final bool garderMotEtat;

  @override
  bool updateShouldNotify(CommandeSalleCompacte ancien) =>
      ancien.diametre != diametre || ancien.garderMotEtat != garderMotEtat;
}

/// ETATS-MA-1 (decision du 05/10/2026, par delegation du directeur ; regle du
/// 02/10, DECISIONS_DELEGUEES_2026-10-02.md : « le mot d'etat reste ») : en
/// Mode Accessibilite, texte au-dela de 130 %, une seule rangee de disques ne
/// laisse plus la place au mot d'etat des bascules. Les commandes passent
/// donc sur deux rangees, deux par deux et dans leur ordre (micro et camera,
/// puis la suivante et Quitter) : chaque commande prend la moitie de la
/// largeur, la bascule y garde son mot sous le disque (« Micro ouvert »,
/// sur deux lignes au besoin, jamais coupe), la commande ordinaire reste en
/// icone seule (MA-CMD-1, nom lu et en infobulle). Le support cede la hauteur
/// d'une rangee.
class CommandesSurDeuxRangees extends StatelessWidget {
  const CommandesSurDeuxRangees({
    required this.commandes,
    required this.diametre,
    super.key,
  });

  /// Les commandes, dans l'ordre de la rangee unique.
  final List<Widget> commandes;

  /// Le diametre des disques.
  final double diametre;

  /// La cle de la grille (tests, captures).
  static const Key grilleKey = ValueKey<String>('commandes-deux-rangees');

  @override
  Widget build(BuildContext context) => CommandeSalleCompacte(
    diametre: diametre,
    garderMotEtat: true,
    child: Column(
      key: grilleKey,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.sm,
      children: <Widget>[
        for (int i = 0; i < commandes.length; i += 2)
          Row(
            // Les disques d'une rangee s'alignent en haut, meme quand un mot
            // passe sur deux lignes et l'autre non.
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: Center(child: commandes[i])),
              if (i + 1 < commandes.length)
                Expanded(child: Center(child: commandes[i + 1])),
            ],
          ),
      ],
    ),
  );
}

/// Une commande ronde de la salle. Si [bascule] est renseigne, c'est une
/// bascule : `true` = active (disque plein), `false` = inactive (contour
/// seul). [libelle] est alors le mot d'etat (« Micro ouvert »).
class CommandeSalle extends StatelessWidget {
  const CommandeSalle({
    required this.icone,
    required this.libelle,
    required this.onPress,
    this.libelleSemantique,
    this.fond = FondCommande.surface,
    this.actif = true,
    this.bascule,
    this.focusNode,
    this.selectionne,
    this.encreLibelle,
    this.motGarde = false,
    this.enCours = false,
    super.key,
  });

  /// L'appareil repond (micro, camera) : l'anneau d'attente prend la place de
  /// l'icone, a sa taille et dans son encre.
  final bool enCours;

  /// TB-2 (fiche TB-2, defaut TB-F « Quitter sans libelle ») : vrai, la
  /// commande garde son mot dans une rangee compacte, comme une bascule
  /// (Quitter, la sortie de l'appel). Il ne cede, comme le mot d'etat, que
  /// devant un texte tres agrandi ([motEtatVisible]) : il passe alors en
  /// infobulle et dans la voix du lecteur d'ecran.
  final bool motGarde;

  /// L'icone : pour une bascule, celle de l'etat courant (micro / micro
  /// barre).
  final IconData icone;

  /// Le mot sous l'icone : l'etat pour une bascule, le nom sinon.
  final String libelle;

  /// Ce que le lecteur d'ecran annonce : l'acte (« Fermer le micro »).
  final String? libelleSemantique;

  /// `null` : la commande reste rendue mais ne repond pas.
  final VoidCallback? onPress;

  /// Le fond d'une commande ordinaire ; pour une bascule, le fond de l'etat
  /// actif (`surface` : le disque de contraste du theme).
  final FondCommande fond;

  /// Faux : la commande reste rendue mais ne repond pas (reconnexion, lot
  /// CL-7). Aucune transparence : disque neutre et encre `inkMuted`.
  final bool actif;

  /// `null` : commande ordinaire. Sinon l'etat de la bascule.
  final bool? bascule;

  /// Le noeud de focus, rendu a la commande a la fermeture d'une feuille
  /// ouverte par elle (W2 2.4.3).
  final FocusNode? focusNode;

  /// Annonce « selectionne » quand son panneau est ouvert (EN-10).
  final bool? selectionne;

  /// L'encre du mot, quand la commande se pose sur le fond du registre `salle`
  /// (controleur, mode accessibilite) : sinon l'encre du theme.
  final AppColorPair? encreLibelle;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final ThemeData theme = Theme.of(context);
    final CommandeSalleCompacte? compacte = context
        .dependOnInheritedWidgetOfExactType<CommandeSalleCompacte>();
    final bool estBascule = bascule != null;
    // Une bascule garde son mot : sans lui il ne reste que deux signaux. Il ne
    // cede que devant un texte tres agrandi (plus de 130 %), ou deux lignes de
    // mot par commande ne tiennent plus dans la hauteur d'un telephone : le mot
    // passe alors en infobulle et dans la voix du lecteur d'ecran, comme les
    // libelles du Teaching Dock (`BoutonOutil`).
    // ETATS-MA-1 : sur deux rangees, le mot d'une bascule reste a toute taille.
    final bool garderMot = compacte?.garderMotEtat ?? false;
    final bool iconeSeule =
        compacte != null &&
        (!(estBascule || motGarde) || (!garderMot && !motEtatVisible(context)));
    final double diametre =
        compacte?.diametre ?? diametreCommandeSalle(context);
    final double tailleIcone =
        AppMetriques.of(context).mode == InterfaceMode.enfant
        ? AppSpacing.xxxl
        : AppSpacing.xxl;
    final bool allumee = bascule ?? false;
    final bool repondre = actif && onPress != null;

    // Le plein de l'etat actif d'une bascule : le disque de contraste du
    // theme (surfaceInverse), ou la couleur de son fond en guidee.
    final AppColorPair pleinBascule = switch (fond) {
      FondCommande.succes => palette.surfaceSuccess,
      FondCommande.primaire => palette.surfacePrimary,
      FondCommande.alerte => palette.surfaceAlert,
      FondCommande.surface || FondCommande.reseau => palette.surfaceInverse,
    };

    // Un disque a contour seul laisse voir le fond sous l'icone : posee sur le
    // fond du registre `salle`, elle prend l'encre de [encreLibelle]
    // (SALLE-CORR-3), sinon celle du theme.
    final AppColorPair? fondPose = encreLibelle;
    final BoxDecoration disque;
    final IconThemeData encre;
    if (!repondre && estBascule && !allumee) {
      // Bascule inactive et inerte : le contour seul reste, l'encre s'attenue.
      disque = BoxDecoration(
        shape: BoxShape.circle,
        border: Border.fromBorderSide(
          palette.borderResting.asBorderSide(width: AppContour.fort),
        ),
      );
      encre = fondPose != null
          ? IconThemeData(color: fondPose.onBackground, size: tailleIcone)
          : palette.inkMuted.asIconTheme(size: tailleIcone);
    } else if (!repondre) {
      // Commande inerte, ou bascule active et inerte : le disque plein reste
      // (surface neutre), seule l'encre s'attenue. L'etat se lit donc encore.
      disque = palette.surfaceRaised.decoration(
        borderRadius: AppRadius.arrondiFull,
        side: palette.borderResting.asBorderSide(),
      );
      encre = palette.inkMuted.asIconTheme(size: tailleIcone);
    } else if (estBascule && !allumee) {
      // Inactive : contour seul, fond transparent, encre forte.
      disque = BoxDecoration(
        shape: BoxShape.circle,
        border: Border.fromBorderSide(
          palette.borderStrong.asBorderSide(width: AppContour.fort),
        ),
      );
      encre = fondPose != null
          ? IconThemeData(color: fondPose.onBackground, size: tailleIcone)
          : palette.inkStrong.asIconTheme(size: tailleIcone);
    } else if (estBascule) {
      disque = pleinBascule.decoration(borderRadius: AppRadius.arrondiFull);
      encre = IconThemeData(
        color: pleinBascule.onBackground,
        size: tailleIcone,
      );
    } else {
      switch (fond) {
        case FondCommande.surface || FondCommande.reseau:
          disque = palette.surfaceOverlay.decoration(
            borderRadius: AppRadius.arrondiFull,
            side: palette.borderHairline.asBorderSide(),
          );
          encre =
              (fond == FondCommande.reseau
                      ? palette.inkSuccess
                      : palette.inkStrong)
                  .asIconTheme(size: tailleIcone);
        case FondCommande.alerte:
          disque = palette.pointsStatut.alerte.pastille();
          // Encre claire fixe, dans les deux themes : le disque est un point
          // d'alerte, pas la paire `surfaceAlert`. Le blanc tient 4,1:1
          // (clair) et 3,3:1 (sombre), au-dessus de 3:1 (WCAG 1.4.11).
          encre = IconThemeData(
            color: AppPalette.claire().surfaceAlert.onBackground,
            size: tailleIcone,
          );
        case FondCommande.succes:
          disque = palette.surfaceSuccess.decoration(
            borderRadius: AppRadius.arrondiFull,
          );
          encre = IconThemeData(
            color: palette.surfaceSuccess.onBackground,
            size: tailleIcone,
          );
        case FondCommande.primaire:
          disque = palette.surfacePrimary.decoration(
            borderRadius: AppRadius.arrondiFull,
          );
          encre = IconThemeData(
            color: palette.surfacePrimary.onBackground,
            size: tailleIcone,
          );
      }
    }

    final TextStyle base = theme.textTheme.labelMedium ?? const TextStyle();
    final TextStyle styleLibelle = encreLibelle != null
        ? encreLibelle!.applyTo(base)
        : (repondre ? palette.inkStrong : palette.inkMuted).applyTo(base);

    final Widget pressable = Pressable(
      onPress: onPress,
      actif: actif,
      focusNode: focusNode,
      libelleSemantique: libelleSemantique ?? libelle,
      arrondiFocus: AppRadius.arrondiMd,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox.square(
            key: const ValueKey<String>('disque-appel'),
            dimension: diametre,
            child: DecoratedBox(
              decoration: disque,
              child: Center(
                child: enCours
                    ? SizedBox.square(
                        dimension: tailleIcone,
                        child: AttenteVivante(
                          encre: encre.color,
                          taille: tailleIcone,
                        ),
                      )
                    : IconTheme(data: encre, child: Icon(icone)),
              ),
            ),
          ),
          if (!iconeSeule) ...<Widget>[
            Ecart.vXs,
            // TB-RC : le `Pressable` porte deja le nom lu (« Quitter la
            // seance ») ; le mot peint se tait, sinon « Quitter » est lu deux
            // fois. Seule une bascule garde son mot d'etat dans le nom lu
            // (acte puis etat : « Fermer le micro, Micro ouvert »).
            ExcludeSemantics(
              excluding:
                  !estBascule ||
                  libelleSemantique == null ||
                  libelleSemantique == libelle,
              child: Text(
                libelle,
                key: const ValueKey<String>('mot-commande'),
                // Un mot d'etat de deux mots passe a la ligne, centre ligne a
                // ligne (K-54), plutot que de se tronquer.
                maxLines: estBascule ? 2 : 1,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: styleLibelle,
              ),
            ),
          ],
        ],
      ),
    );
    // Une bascule tient une case de largeur fixe : son mot d'etat change de
    // longueur (« Micro ouvert », « Micro coupe ») sans deplacer ses voisines.
    // Sur deux rangees (ETATS-MA-1), elle remplit la moitie de rangee que sa
    // case lui donne : son mot y passe a la ligne sans se couper. TB-2 :
    // texte tres agrandi hors rangee compacte (bureau), le mot reste visible :
    // la case suit sa largeur, jamais un mot coupe dans une case pensee pour
    // l'icone seule.
    final Widget case_ =
        estBascule && !garderMot && (iconeSeule || motEtatVisible(context))
        ? SizedBox(
            width: iconeSeule
                ? largeurCaseCommande(context, bascule: true)
                : largeurCaseBasculeAvecMot(
                    context,
                    libelle: libelle,
                    style: styleLibelle,
                  ),
            child: pressable,
          )
        : pressable;
    // Doc 04 §28 et §33 n. 13 : en icone seule, le libelle reste visible en
    // infobulle (comme `nav_shell`), deja lu par `Pressable`.
    final Widget bouton = iconeSeule
        ? Tooltip(
            // Une bascule dit son etat (« Micro coupe »), pas seulement son acte.
            message: estBascule ? libelle : libelleSemantique ?? libelle,
            excludeFromSemantics: true,
            child: case_,
          )
        : case_;
    final Widget annonce = estBascule
        ? Semantics(toggled: allumee, child: bouton)
        : bouton;
    final bool? choisi = selectionne;
    return choisi == null
        ? annonce
        : Semantics(selected: choisi, child: annonce);
  }
}

/// L'etat d'une [TuileCommandeSalle].
enum TonTuileSalle {
  /// Au repos, ou bascule active (micro ouvert, camera allumee : son signe
  /// est pose par l'appelant) : la tuile se fond dans la barre.
  repos,

  /// Un outil retenu (Pointeur, Ecrire) : SALLE-UN-SEUL-CORPS (directeur,
  /// 11/12/2026 : le meme fond pour tous les etats) : plus d'aplat ; le trait
  /// sous l'icone et l'icone pleine le disent.
  retenu,

  /// Bascule fermee (micro coupe, camera eteinte, tableau ferme) : le fond
  /// de la barre, l'icone barree seule (SALLE-UN-SEUL-CORPS, directeur,
  /// 11/12/2026 ; prevaut sur le violet du 25/10/2026).
  coupe,

  /// Garde pour les appelants : se lit comme [coupe] (plus de rouge).
  eteint,

  /// Quitter : le seul rouge de la barre.
  quitter,

  /// BARRE-ORDINATEUR (directeur, 11/11/2026) : un panneau ouvert (Eleves,
  /// Bibliotheque) ou le tableau montre a la classe. Pas d'aplat : un trait
  /// sous l'icone, l'icone pleine choisie par l'appelant et l'etat
  /// « selectionne » lu.
  ouvert,
}

/// Fiche 1 de la salle au telephone (26/10/2026) : la surface ou se posent
/// les [TuileCommandeSalle] de dessous, quand ce n'est pas la barre sombre de
/// l'ordinateur. [rond] : la pilule de l'appel du telephone (maquette M1),
/// chaque commande est un disque cerne et son nom dessous ; Quitter, seul
/// disque plein (rouge) ; une bascule coupee se lit par l'icone barree et son
/// nom (« Micro coupé »), sans aplat violet (ligne 4, juste milieu du pilote).
class SurfaceTuilesSalle extends InheritedWidget {
  const SurfaceTuilesSalle({
    required this.surface,
    required super.child,
    this.rond = false,
    this.sansNom = false,
    this.egale = false,
    this.marge,
    super.key,
  });

  /// SALLE-UN-SEUL-CORPS (point 9) : la marge de la barre autour des tuiles
  /// (la meme des quatre cotes) ; l'aplat d'une tuile prend alors le rayon
  /// concentrique `AppRadius.interieur(AppRadius.lg, marge)`. `null` : le
  /// rayon de carte.
  final double? marge;

  /// GRILLE-COMMANDES (directeur, 11/11/2026 : « il faut bien aligner les
  /// icones partout ») : les tuiles sont posees dans des cases EGALES,
  /// donnees par l'appelant (une rangee de `Expanded`). La tuile prend alors
  /// toute sa case, son nom tient sur UNE ligne, et c'est l'appelant qui
  /// decide, pour toute la rangee a la fois, si les noms tiennent
  /// ([TuileCommandeSalle.nomsTiennent]) : jamais un nom coupe, jamais une
  /// case plus large que sa voisine.
  final bool egale;

  /// Fiche 1, ligne 14 : a 320 en texte x2, les noms des disques se
  /// reduisent a l'icone (l'infobulle et la semantique les gardent).
  final bool sansNom;

  /// La surface ou les tuiles se posent : leur encre est la sienne.
  final AppColorPair surface;

  /// Les tuiles sont des disques nommes (pilule du telephone).
  final bool rond;

  /// La surface la plus proche, ou `null` (barre sombre de l'ordinateur).
  static SurfaceTuilesSalle? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SurfaceTuilesSalle>();

  @override
  bool updateShouldNotify(SurfaceTuilesSalle ancien) =>
      ancien.surface != surface ||
      ancien.rond != rond ||
      ancien.sansNom != sansNom ||
      ancien.egale != egale ||
      ancien.marge != marge;
}

/// Plan de composition du 26/10/2026 (Q1, decision du directeur : « oui » ;
/// maquette « ordinateur, trois panneaux », barre precisee par le pilote le
/// 26/10) : la tuile d'une commande de la barre sombre de la salle sur
/// ordinateur, une icone et son NOM dessous (« Micro », « Bibliotheque »).
/// Ecart date au standard des commandes d'appel du 24/10/2026 (icones
/// seules), qui reste celui du telephone.
///
/// **Seul point d'entree** de cette tuile (K-54) : contenu centre ligne a
/// ligne, cible de 48 au moins, le nom passe sur deux lignes entre ses mots,
/// jamais coupe. L'etat se lit par trois signaux : l'aplat ([ton]), l'icone
/// (barree pour une bascule coupee, choisie par l'appelant) et le lecteur
/// d'ecran ([libelle], [selectionne]) ; le [nom] peint se tait.
class TuileCommandeSalle extends StatelessWidget {
  const TuileCommandeSalle({
    required this.icone,
    required this.nom,
    required this.libelle,
    required this.onPress,
    this.ton = TonTuileSalle.repos,
    this.selectionne,
    this.actif = true,
    this.focusNode,
    this.infobulle,
    this.pastille,
    this.enCours = false,
    super.key,
  });

  /// Voir [CommandeSalle.enCours].
  final bool enCours;

  /// Un nombre pose en pastille au coin de l'icone (Eleves presents), ou
  /// `null`.
  final int? pastille;

  final IconData icone;

  /// Le nom peint sous l'icone.
  final String nom;

  /// Ce que lit le lecteur d'ecran : l'acte, puis l'etat.
  final String libelle;

  final VoidCallback? onPress;
  final TonTuileSalle ton;
  final bool? selectionne;

  /// Faux : la tuile reste dans la couleur de son etat mais ne repond pas
  /// (reconnexion, lot CL-7) ; aucun gris.
  final bool actif;

  final FocusNode? focusNode;

  /// L'etat montre au survol (« Micro coupé »), ou `null`.
  final String? infobulle;

  /// La largeur minimale d'une tuile.
  static const double largeurMin = AppSpacing.respiration + AppSpacing.lg;

  /// CORAN-GRAND (directeur, 11/11/2026) : la barre de l'ordinateur passe
  /// en colonne sur un cote. Les tuiles y prennent toutes la largeur de la
  /// colonne (une cible plus large, Fitts) ; cette largeur est celle du nom
  /// le plus long sur une ligne, marges comprises, jamais moins que
  /// [largeurMin]. [avecNom] faux : les tuiles n'ont que l'icone
  /// ([SurfaceTuilesSalle.sansNom]).
  static double largeurColonne(
    BuildContext context,
    Iterable<String> noms, {
    required bool avecNom,
  }) {
    if (!avecNom) return largeurMin;
    double plusLong = 0;
    for (final String nom in noms) {
      plusLong = math.max(plusLong, _mesurerNom(context, nom).width);
    }
    return math.max(largeurMin, plusLong.ceilToDouble() + 2 * AppSpacing.md);
  }

  /// La hauteur d'une tuile de la colonne ([largeurColonne]) : marges,
  /// icone et, [avecNom], la ligne du nom le plus haut. Sans nom, la cible
  /// tactile (48).
  static double hauteurColonne(
    BuildContext context,
    Iterable<String> noms, {
    required bool avecNom,
  }) {
    const double sansNom = 2 * AppSpacing.sm + AppSpacing.xxl;
    if (!avecNom) return math.max(AppTouchTarget.standard, sansNom);
    double ligne = 0;
    for (final String nom in noms) {
      ligne = math.max(ligne, _mesurerNom(context, nom).height);
    }
    return math.max(
      AppTouchTarget.standard,
      sansNom + AppSpacing.xs + ligne.ceilToDouble(),
    );
  }

  /// GRILLE-COMMANDES : vrai quand chacun des [noms] tient sur une ligne
  /// dans une case large de [largeurCase] ([SurfaceTuilesSalle.egale]). Un
  /// seul nom trop long, et toute la rangee passe en icones seules (le nom
  /// reste dans l'infobulle et pour le lecteur d'ecran).
  static bool nomsTiennent(
    BuildContext context,
    Iterable<String> noms, {
    required double largeurCase,
  }) {
    for (final String nom in noms) {
      if (_mesurerNom(context, nom).width + AppSpacing.xs > largeurCase) {
        return false;
      }
    }
    return true;
  }

  /// Le nom peint sur une ligne, dans le style de la tuile nommee.
  static Size _mesurerNom(BuildContext context, String nom) {
    final TextPainter peintre = TextPainter(
      text: TextSpan(text: nom, style: Theme.of(context).textTheme.labelMedium),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final Size taille = peintre.size;
    peintre.dispose();
    return taille;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppPalette claire = AppPalette.claire();
    final SurfaceTuilesSalle? surface = SurfaceTuilesSalle.de(context);
    final bool rond = surface?.rond ?? false;
    final bool egale = !rond && (surface?.egale ?? false);
    // La barre est `surfaceInverse` (ordinateur) ou la surface donnee par
    // [SurfaceTuilesSalle] ; la tuile au repos prend son encre.
    final Color encreSurface =
        (surface?.surface ?? palette.surfaceInverse).onBackground;
    final AppColorPair? aplat = switch (ton) {
      // SALLE-UN-SEUL-CORPS (directeur, 11/12/2026 : « le meme fond, celui
      // de la barre ») : dans une barre, aucun aplat selon l'etat ; Quitter
      // garde le sien. Hors des barres (outils du tiroir), l'outil tenu garde
      // son aplat lilas.
      TonTuileSalle.retenu =>
        surface != null && !egale && !rond ? palette.washAccent : null,
      TonTuileSalle.repos ||
      TonTuileSalle.coupe ||
      TonTuileSalle.eteint ||
      TonTuileSalle.ouvert => null,
      TonTuileSalle.quitter => claire.surfaceAlert,
    };
    // Disques : seul Quitter est plein ; les autres sont cernes.
    final AppColorPair? disque = rond
        ? (ton == TonTuileSalle.quitter ? aplat : null)
        : null;
    final Color encre = rond
        ? encreSurface
        : aplat?.onBackground ?? encreSurface;
    final Color encreIcone = disque?.onBackground ?? encre;
    // Telephone : le nom en petit, pour que deux disques au moins tiennent
    // sur une rangee de la pilule a 390 en texte x2.
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle style =
        ((rond ? textes.labelSmall : textes.labelMedium) ?? const TextStyle())
            .copyWith(color: encre);
    final Widget icon = IconTheme(
      data: IconThemeData(color: encreIcone, size: AppSpacing.xxl),
      child: enCours
          ? SizedBox.square(
              dimension: AppSpacing.xxl,
              child: AttenteVivante(encre: encreIcone, taille: AppSpacing.xxl),
            )
          : Icon(icone),
    );
    final Widget dessin = rond
        ? SizedBox.square(
            key: const ValueKey<String>('disque-commande'),
            dimension: AppTouchTarget.standard,
            child: DecoratedBox(
              decoration: disque != null
                  ? disque.decoration(borderRadius: AppRadius.arrondiFull)
                  : BoxDecoration(
                      borderRadius: AppRadius.arrondiFull,
                      border: Border.fromBorderSide(
                        BorderSide(color: encre, width: 2),
                      ),
                    ),
              child: Center(child: icon),
            ),
          )
        : icon;
    final int? nombre = pastille;
    final Widget tete = nombre == null || nombre <= 0
        ? dessin
        : Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              dessin,
              PositionedDirectional(
                top: -AppSpacing.xs,
                // Tuile : la pastille part du coin de fin de l'icone et
                // grandit vers la fin (texte agrandi), sans la recouvrir.
                start: rond ? null : AppSpacing.lg,
                end: rond ? -AppSpacing.sm : null,
                child: ExcludeSemantics(
                  child: DecoratedBox(
                    key: const ValueKey<String>('pastille-commande'),
                    decoration: palette.surfacePrimary.decoration(
                      borderRadius: AppRadius.arrondiFull,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: AppSpacing.lg + AppSpacing.xs,
                        minHeight: AppSpacing.lg + AppSpacing.xs,
                      ),
                      child: Center(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                          ),
                          child: Text(
                            '$nombre',
                            style: palette.surfacePrimary.applyTo(
                              Theme.of(context).textTheme.labelMedium ??
                                  const TextStyle(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
    final Widget tuile = Pressable(
      onPress: onPress,
      actif: actif,
      focusNode: focusNode,
      libelleSemantique: libelle,
      selectionne: selectionne,
      arrondiFocus: AppRadius.arrondiMd,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: egale
              ? 0
              : rond
              ? AppTouchTarget.standard
              : largeurMin,
          // Case egale : la cible suit le Mode Accessibilite (72).
          minHeight: egale
              ? AppMetriques.of(context).cibleTactile
              : AppTouchTarget.standard,
        ),
        child: DecoratedBox(
          key: const ValueKey<String>('tuile-commande'),
          decoration: aplat == null || rond
              ? const BoxDecoration()
              // SALLE-UN-SEUL-CORPS (point 9) : coins concentriques, le rayon
              // de la barre moins sa marge.
              : aplat.decoration(
                  borderRadius: surface?.marge == null
                      ? AppRadius.arrondiMd
                      : BorderRadius.all(
                          Radius.circular(
                            AppRadius.interieur(AppRadius.lg, surface!.marge!),
                          ),
                        ),
                ),
          child: _AvecTraitOuvert(
            ouvert:
                (ton == TonTuileSalle.ouvert ||
                    (ton == TonTuileSalle.retenu && aplat == null)) &&
                !rond,
            encre: encre,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: egale
                    ? AppSpacing.xs / 2
                    : rond
                    ? AppSpacing.xs
                    : AppSpacing.md,
                vertical: rond ? AppSpacing.xs : AppSpacing.sm,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  tete,
                  if (!(surface?.sansNom ?? false)) ...<Widget>[
                    Ecart.vXs,
                    ExcludeSemantics(
                      child: egale
                          // Case egale : une ligne, l'appelant a verifie
                          // qu'elle tient ([nomsTiennent]).
                          ? Text(
                              nom,
                              key: const ValueKey<String>('nom-commande'),
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.clip,
                              textAlign: TextAlign.center,
                              style: style,
                            )
                          : ConstrainedBox(
                              constraints: BoxConstraints(
                                minWidth: _largeurPlusLongMot(
                                  context,
                                  nom,
                                  style,
                                ),
                              ),
                              child: Text(
                                nom,
                                key: const ValueKey<String>('nom-commande'),
                                maxLines: 2,
                                textAlign: TextAlign.center,
                                style: style,
                              ),
                            ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final String? bulle = infobulle;
    return bulle == null
        ? tuile
        : Tooltip(message: bulle, excludeFromSemantics: true, child: tuile);
  }
}

/// Le trait de [TonTuileSalle.ouvert] : 24 sur 4, centre dans la marge basse
/// de la tuile (8). Pose par-dessus, il ne change jamais la hauteur de la
/// tuile : rien ne bouge dans la barre quand un panneau s'ouvre.
class _AvecTraitOuvert extends StatelessWidget {
  const _AvecTraitOuvert({
    required this.ouvert,
    required this.encre,
    required this.child,
  });

  final bool ouvert;
  final Color encre;
  final Widget child;

  /// La cle du trait (tests).
  static const Key cle = ValueKey<String>('trait-ouvert');

  @override
  Widget build(BuildContext context) {
    if (!ouvert) return child;
    return Stack(
      // GRILLE-COMMANDES : le contenu reste CENTRE dans sa case, comme celui
      // des tuiles voisines (sans cela, l'icone et le nom d'une tuile
      // « ouverte » se collaient au bord de debut d'une case large).
      alignment: Alignment.topCenter,
      children: <Widget>[
        child,
        PositionedDirectional(
          start: 0,
          end: 0,
          bottom: 0,
          child: Center(
            child: SizedBox(
              key: cle,
              width: AppSpacing.xxl,
              height: AppSpacing.xs,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: encre,
                  borderRadius: AppRadius.arrondiFull,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
