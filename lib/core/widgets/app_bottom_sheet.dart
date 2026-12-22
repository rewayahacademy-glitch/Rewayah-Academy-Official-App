import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueListenable, kIsWeb, visibleForTesting;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../accessibilite/effacement_barre_basse.dart';
import '../accessibilite/texte_sans_coupure.dart';
import '../formulaires/garde_saisie.dart';
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../mouvement/app_transitions.dart';
import '../navigation/retour_ferme_feuille.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_elevation.dart';
import '../theme/app_gabarit.dart';
import '../theme/app_metriques.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'entete_page.dart' show DisqueRetour;
import 'pressable.dart';

/// La forme d'une surface modale, selon le gabarit.
enum FormeModale {
  /// Telephone : la feuille de bas d'ecran, pleine largeur, au pouce.
  feuille,

  /// Tablette : la meme feuille, bornee a [AppPage.largeurDialogue] et
  /// centree. Jamais une feuille de telephone etiree sur 800 points.
  feuilleBornee,

  /// Bureau : une boite de dialogue centree, meme contenu, meme largeur
  /// bornee, sans poignee de glissement (il n'y a pas de doigt).
  dialogue,

  /// Bureau, a la demande de l'appelant : un panneau lateral ancre au bord de
  /// fin, sur toute la hauteur, a cote du contenu qui reste visible (Material 3,
  /// « at expanded, bottom sheets are swapped for a side sheet »). Le titre et
  /// le corps defilent, la croix « Fermer » reste en haut, les actions au pied.
  /// COMPLEMENT-ET-FORMATS (directeur, 14/11/2026 : « tu dois le rendre en
  /// format web normal ») : les gestes de la direction sur un dossier.
  panneau,
}

/// La feuille de bas d'ecran du produit.
///
/// **Seul point d'entree d'une surface modale.** Sur telephone, une feuille se
/// prend au pouce ; sur tablette, la meme feuille est bornee en largeur ; sur
/// bureau, elle devient une boite de dialogue centree (contrat K5 du chantier
/// Tuteur V1 : pas de feuille mobile etiree). Le contenu, les actions et leur
/// ordre ne changent pas d'une forme a l'autre : seul le gabarit decide
/// ([formePour]).
///
/// DEFIL-FEUILLE (03/11/2026, `DECISION-DEFILEMENT-2026-11-01.md`, regles 1
/// a 3) : le titre et le corps defilent ensemble, dans la seule barre de
/// defilement de la surface. Un contenu qui tient dans l'ecran donne une
/// surface a sa hauteur, comme avant. Un contenu qui ne tient pas fait prendre
/// a la surface toute la hauteur que lui laisse la route (feuille a 90 % de
/// l'ecran au telephone et a la tablette depuis PE-D3, boite pleine hauteur
/// de la fenetre au bureau, marges du gabarit) : le titre et le corps y
/// defilent d'un seul tenant, et rien ne defile dans un cadre pose au milieu.
/// Seule une barre fine reste en haut : la poignee, et la croix « Fermer »
/// quand elle existe. La zone [actions], deja collee au pied, y reste.
///
/// Le motif de mouvement est celui de `docs/archive/2026-09-pre-remise-a-plat/design/04-systeme-mouvement.md`
/// section 3 : 280 ms a l'ouverture, 200 ms a la fermeture, voile a 0,32
/// d'opacite, et **la feuille suit le doigt pendant le glissement**. Elle ne se
/// referme que si la vitesse ou la distance depasse le seuil : une feuille qui
/// se referme sur un effleurement est une feuille qu'on n'ose plus toucher.
class AppBottomSheet extends StatefulWidget {
  /// Cree le contenu d'une feuille.
  ///
  /// Rendu directement plutot que par [ouvrir] dans la galerie : c'est le seul
  /// moyen de montrer ses etats sans ouvrir une vraie modale.
  const AppBottomSheet({
    required this.titre,
    required this.child,
    super.key,
    this.actions,
    this.forme = FormeModale.feuille,
    this.libelleFermer,
    this.actionTitre,
    this.enteteFixe,
    this.hauteurPleine = false,
    this.hauteurPleineSi,
    this.rechercheFixe,
    this.enteteVisibleSi,
    this.gardeSaisie = true,
  });

  /// LG-7 (22/12/2026) : un texte ecrit par la personne ne se perd pas quand
  /// la feuille se ferme ([GardeSaisie]). Faux pour une feuille dont le champ
  /// n'est pas un travail (le mot a recopier d'une confirmation).
  final bool gardeSaisie;

  /// FLUIDITE-2 (arbitrage du pilote du 04/12/2026, point 3a) : quand il
  /// est donne, c'est lui, et non [hauteurPleineSi], qui dit si
  /// l'[enteteFixe] s'affiche. Le rattachement a une famille garde ainsi son
  /// champ et « Rechercher » au-dessus de « Famille choisie » pendant toute
  /// la saisie, comme sur `main`, alors que la feuille reprend la hauteur de
  /// son contenu. Nul : l'en-tete part avec la liste de choix.
  final ValueListenable<bool>? enteteVisibleSi;

  /// FLUIDITE-2 (directeur, 03/12/2026, video du telephone : la feuille
  /// sautait de hauteur a chaque frappe, et la recherche partait avec la
  /// liste) : un en-tete pose sous le titre, HORS du defilement (une
  /// recherche, un filtre court). Le titre reste alors fixe lui aussi, au-dessus.
  /// Arbitrage du pilote du 04/12/2026 (FLUIDITE-2, PR #821,
  /// `docs/current/REFONTE-ESPACES/ORCHESTRATION-2026-12-03.md`, « Feuille
  /// modale avec recherche, defilement » ; DECISION-DEFILEMENT ne parle pas
  /// des feuilles) : une feuille du bas est sa propre page, avec un seul
  /// defilement, le sien ; seuls le titre et UNE ligne de recherche ou de
  /// filtres restent fixes au-dessus. Jamais un bloc de texte ici. Nul : rien
  /// ne change.
  final Widget? enteteFixe;

  /// FLUIDITE-2 : vrai pour une feuille de choix dont le contenu change sous
  /// le doigt (une recherche, une liste qui se filtre ou se charge) : la
  /// feuille prend d'emblee toute sa hauteur permise
  /// ([hauteurMaxFeuille]) et la garde, quel que soit le nombre de lignes,
  /// clavier ouvert ou non. Faux (par defaut) : la feuille a la hauteur de son
  /// contenu ; quand il raccourcit, elle descend en douceur.
  final bool hauteurPleine;

  /// FLUIDITE-2 (revue du pilote, 04/12/2026) : la hauteur pleine ne vaut
  /// que pendant que la liste de choix existe. Une feuille qui passe d'une
  /// recherche a un court formulaire (l'eleve ou la famille choisis) donne
  /// ici un interrupteur : vrai, hauteur pleine ; faux, la feuille reprend
  /// la hauteur de son contenu et descend en douceur. Prevaut sur
  /// [hauteurPleine] quand il est donne. L'appelant le cree avant
  /// [ouvrir] et le libere avec la feuille ([LibererAvecLaFeuille]).
  /// L'[enteteFixe] (la recherche de la liste) ne s'affiche que tant qu'il
  /// est vrai, sauf si [enteteVisibleSi] est donne.
  final ValueListenable<bool>? hauteurPleineSi;

  /// FLUIDITE-2 (revue du pilote, 04/12/2026) : la saisie de la recherche
  /// posee dans [enteteFixe]. Quand son texte change, la liste revient en
  /// haut : une nouvelle recherche montre ses premiers resultats, jamais le
  /// milieu d'une liste deja defilee. Nulle : rien ne change.
  final ValueListenable<TextEditingValue>? rechercheFixe;

  /// CLOCHE-C (pilote, 21/11/2026) : une action courte posee sur la rangee
  /// du titre, au bord de fin, avant la croix (« Tout marquer comme lu »).
  /// Nulle : rien ne change.
  final Widget? actionTitre;

  /// Le titre de la feuille, en une phrase.
  final String titre;

  /// Le corps de la feuille.
  final Widget child;

  /// La zone d'action, collee en bas de la feuille.
  final Widget? actions;

  /// ADM-UX (03/11/2026, UX-014, WCAG 2.1.2) : quand il est donne, une croix
  /// « Fermer » se pose a cote du titre (la meme que la surface de lecture) ;
  /// elle ferme comme Echap, par `Navigator.maybePop`. Nul : rien ne change.
  final String? libelleFermer;

  /// La forme rendue. [ouvrir] la choisit d'apres le gabarit ; la galerie la
  /// fixe pour montrer les trois.
  final FormeModale forme;

  /// La forme qui convient a un gabarit.
  static FormeModale formePour(Gabarit gabarit) => switch (gabarit) {
    Gabarit.mobile => FormeModale.feuille,
    Gabarit.tablette => FormeModale.feuilleBornee,
    Gabarit.desktop => FormeModale.dialogue,
  };

  /// La cle du panneau lateral (tests).
  static const ValueKey<String> clePanneau = ValueKey<String>(
    'feuille-panneau',
  );

  /// Le panneau lateral du bureau ([FormeModale.panneau]) : il glisse depuis
  /// le bord de fin (le debut en arabe), sur toute la hauteur, borne a
  /// [AppPage.largeurFormulaire]. Le voile, `Echap` et la croix le ferment.
  static Future<T?> _ouvrirPanneau<T>(
    BuildContext context, {
    required AppPalette palette,
    required String titre,
    required Widget Function(BuildContext context) constructeur,
    Widget Function(BuildContext context)? actions,
    String? libelleFermer,
    Widget Function(BuildContext context)? enteteFixe,
    ValueListenable<TextEditingValue>? rechercheFixe,
  }) => showDialog<T>(
    context: context,
    barrierLabel: libelleFermer ?? t.commun.fermer,
    barrierColor: palette.voile,
    // Le panneau prend toute la hauteur : pas de marge de zone sure autour.
    useSafeArea: false,
    animationStyle: const AnimationStyle(
      curve: AppMouvement.entree,
      duration: AppMouvement.feuilleOuverture,
      reverseCurve: AppMouvement.sortie,
      reverseDuration: AppMouvement.feuilleFermeture,
    ),
    // TRANSITIONS : le panneau glisse depuis le bord de fin (catalogue).
    builder: (BuildContext contexte) => AppTransitions.glissementDeCote(
      contexte,
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: SizedBox(
          key: clePanneau,
          width: AppPage.largeurFormulaire,
          height: double.infinity,
          child: Material(
            type: MaterialType.transparency,
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                bottom: MediaQuery.viewInsetsOf(contexte).bottom,
              ),
              child: AppBottomSheet(
                titre: titre,
                forme: FormeModale.panneau,
                actions: actions?.call(contexte),
                libelleFermer: libelleFermer ?? t.commun.fermer,
                enteteFixe: enteteFixe?.call(contexte),
                rechercheFixe: rechercheFixe,
                child: constructeur(contexte),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// FLUIDITE-2 : vrai quand le retrait du clavier s'anime, c'est-a-dire
  /// sur le web seulement (voir [ouvrir]). Modifiable par un test, qui le
  /// remet en place a la fin.
  @visibleForTesting
  static bool clavierAnime = kIsWeb;

  /// PE-D3 : la part de la hauteur de l'ecran qu'une feuille ne depasse
  /// jamais (Material 3 et Apple HIG : la page reste visible au-dessus).
  static const double partHauteurMax = 0.9;

  /// La hauteur maximale d'une feuille sur un ecran haut de [hauteurEcran].
  static double hauteurMaxFeuille(double hauteurEcran) =>
      hauteurEcran * partHauteurMax;

  /// Largeur de la poignee de glissement.
  static const double largeurPoignee = AppSpacing.section;

  /// Hauteur de la poignee de glissement.
  static const double hauteurPoignee = AppSpacing.xs;

  /// La cle de la croix « Fermer » (tests).
  static const ValueKey<String> cleFermer = ValueKey<String>('feuille-fermer');

  /// Ouvre une feuille modale et rend ce que sa fermeture renvoie.
  ///
  /// `Echap` la ferme, comme le veut la regle du clavier
  /// (`05-regles-responsive.md` section 5). C'est bien le comportement par
  /// defaut d'une route modale -- `ModalRoute` associe `DismissIntent` a
  /// `Navigator.maybePop()` (framework, `widgets/routes.dart`) -- mais il a
  /// fallu le lot de remise au vert pour que ce soit vrai ici, et la cause
  /// merite d'etre ecrite parce qu'elle ne se devine pas.
  ///
  /// **La feuille se depopait sans jamais se retirer de l'ecran.** Cette
  /// methode fournissait son propre `transitionAnimationController`. Or
  /// `ModalBottomSheetRoute` pose alors `willDisposeAnimationController =
  /// false` : le controleur appartient a l'appelant. Et l'appelant, ici, le
  /// detruisait par `.whenComplete(animation.dispose)`, c'est-a-dire quand la
  /// future de la feuille se complete -- **au pop, pas au retrait**. Le
  /// controleur mourait donc au milieu de l'animation de sortie, la route
  /// n'atteignait jamais l'etat qui la fait retirer de l'overlay, et la
  /// feuille restait affichee sur une route deja depopee. `Echap` faisait
  /// exactement ce qu'il fallait, et rien ne bougeait.
  ///
  /// Le remede supprime le controleur au lieu d'en ajouter : `AnimationStyle`
  /// porte aussi bien les durees que les courbes, et `showModalBottomSheet`
  /// construit alors le controleur lui-meme -- et le detruit lui-meme, au bon
  /// moment. **Ne jamais repasser de `transitionAnimationController` ici** :
  /// ce serait reprendre la propriete du controleur, donc le bug.
  ///
  /// **Sur bureau, une boite de dialogue** (voir [FormeModale]) : meme titre,
  /// meme corps, memes actions dans le meme ordre, fermee par `Echap`, par le
  /// voile ou par ses actions, et rendant la meme valeur. Sur tablette, la
  /// feuille est bornee a [AppPage.largeurDialogue].
  ///
  /// Le voile est `palette.voile` (noir a 32 % en clair, 56 % en sombre) : il
  /// derivait de `surfaceInverse`, qui est **clair** dans le theme sombre et
  /// voilait donc l'ecran de blanc (defaut releve par l'audit C02 et la phase
  /// 0b du chantier Tuteur V1).
  static Future<T?> ouvrir<T>(
    BuildContext context, {
    required String titre,
    required Widget Function(BuildContext context) constructeur,
    Widget Function(BuildContext context)? actions,
    String? libelleFermer,
    bool panneauLateral = false,
    Widget Function(BuildContext context)? actionTitre,
    Widget Function(BuildContext context)? enteteFixe,
    bool hauteurPleine = false,
    ValueListenable<bool>? hauteurPleineSi,
    ValueListenable<TextEditingValue>? rechercheFixe,
    ValueListenable<bool>? enteteVisibleSi,
    bool gardeSaisie = true,
  }) {
    final AppPalette palette = AppPalette.of(context);
    // WEB-BUREAU (B9, P2 ; M3 bottom sheets : « Use bottom sheets in compact
    // and medium », « at expanded … swapped for a side sheet ») : a partir de
    // la classe etendue (840), jamais de feuille du bas ; la boite bornee a
    // 560 (`largeurDialogue`), comme sur ordinateur.
    final ClasseLargeur classe = AppGabarit.classe(
      MediaQuery.sizeOf(context).width,
    );
    final FormeModale forme =
        classe == ClasseLargeur.etendue || classe == ClasseLargeur.large
        ? FormeModale.dialogue
        : formePour(AppGabarit.de(context));

    if (forme == FormeModale.dialogue && panneauLateral) {
      return _ouvrirPanneau<T>(
        context,
        palette: palette,
        titre: titre,
        constructeur: constructeur,
        actions: actions,
        libelleFermer: libelleFermer,
        enteteFixe: enteteFixe,
        rechercheFixe: rechercheFixe,
      );
    }

    if (forme == FormeModale.dialogue) {
      return showDialog<T>(
        context: context,
        barrierColor: palette.voile,
        animationStyle: const AnimationStyle(
          curve: AppMouvement.entree,
          duration: AppMouvement.feuilleOuverture,
          reverseCurve: AppMouvement.sortie,
          reverseDuration: AppMouvement.feuilleFermeture,
        ),
        // TRANSITIONS : une fenetre au-dessus, zoom leger et fondu.
        builder: (BuildContext contexte) => AppTransitions.zoomDeFenetre(
          contexte,
          // FLUIDITE-2 (arbitrage du pilote du 04/12/2026, point 3b) : la
          // boite prend la taille de son contenu, comme sur `main`, et ne
          // devient la fenetre entiere que si ce contenu ne tient pas.
          _CadreDialogue(
            child: AppBottomSheet(
              titre: titre,
              forme: FormeModale.dialogue,
              actions: actions?.call(contexte),
              libelleFermer: libelleFermer,
              enteteFixe: enteteFixe?.call(contexte),
              hauteurPleine: hauteurPleine,
              hauteurPleineSi: hauteurPleineSi,
              rechercheFixe: rechercheFixe,
              enteteVisibleSi: enteteVisibleSi,
              gardeSaisie: gardeSaisie,
              child: constructeur(contexte),
            ),
          ),
        ),
      );
    }

    // BANDE-BARRE : sous la barre flottante de `NavShell`, la feuille monte
    // depuis le bord de l'ecran ; la barre s'efface le temps qu'elle reste
    // ouverte.
    //
    // Directeur, 11/11/2026 (production, enseignant au telephone : « la
    // barre disparait sans raison et on est oblige de fermer l'app ») : la
    // barre ne dependait que du resultat de la feuille. Or une feuille dont
    // on quitte l'onglet sans la fermer (retour du navigateur, lien de la
    // feuille, notification) reste ouverte, hors scene, dans son onglet : son
    // resultat n'arrive jamais et la barre restait effacee partout. La
    // feuille tient donc la barre effacee seulement tant qu'elle est A
    // L'ECRAN ([_BarreEffaceeTantQueVisible]) ; le resultat ne fait que la
    // rendre plus tot, des que la feuille commence a descendre.
    final ControleurBarreBasse? barre = EffacementBarreBasse.de(context);
    final VoidCallback? rendreBarre = barre?.effacerPourUneFeuille();
    final Future<T?> resultat = showModalBottomSheet<T>(
      context: context,
      // La feuille peut depasser la moitie de l'ecran : une confirmation
      // destructive qui explique sa consequence prend la place qu'il faut.
      isScrollControlled: true,
      useSafeArea: true,
      // Les durees et les courbes du budget de mouvement, jamais celles de
      // Material : 280 ms a l'ouverture, 200 ms a la fermeture -- la sortie
      // plus courte que l'entree d'environ un tiers -- et ce qui entre
      // s'installe doucement quand ce qui sort part plus vite
      // (`04-systeme-mouvement.md` section 2).
      sheetAnimationStyle: const AnimationStyle(
        curve: AppMouvement.entree,
        duration: AppMouvement.feuilleOuverture,
        reverseCurve: AppMouvement.sortie,
        reverseDuration: AppMouvement.feuilleFermeture,
      ),
      // FEUILLE-CONTRASTE : la meme surface que la feuille (voir `_construire`).
      backgroundColor: palette.surfaceCanvas.background,
      // Le voile du theme, sombre dans les deux themes (voir plus haut).
      barrierColor: palette.voile,
      // Tablette : la feuille garde sa forme mais ne s'etire plus.
      // PE-D3 (directeur, 19/11/2026 ; contrat de navigation §1) : jamais
      // plus de 90 % de la hauteur de l'ecran. Au-dessus, la page voilee
      // reste visible (un toucher la ferme) et la poignee ne passe jamais
      // sous la barre d'etat : elle reste a portee du pouce.
      constraints: BoxConstraints(
        maxWidth: forme == FormeModale.feuilleBornee
            ? AppPage.largeurDialogue
            : double.infinity,
        maxHeight: hauteurMaxFeuille(MediaQuery.sizeOf(context).height),
      ),
      // L'ombre et le filet viennent d'AppElevation, sur la surface elle-meme
      // (voir `build`) : le `Material` de la feuille ne fait que clipper les
      // coins.
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadius.arrondiFeuille,
      ),
      // Le clavier : une route modale n'evite pas les `viewInsets` d'elle-meme.
      // Sans ce retrait, a 390 le clavier recouvrait le champ et les actions
      // d'une feuille de saisie (HL-A-4) ; le corps defile, titre et actions
      // restent au-dessus du clavier.
      // FLUIDITE-2 (directeur, 03/12/2026 ; reprise du pilote, 04/12) : sur
      // le web seulement ([clavierAnime]), le retrait s'anime : la fenetre du
      // navigateur saute d'un coup a l'arrivee du clavier, et une bande vide
      // apparaissait. Sur Android et iOS natifs, `viewInsets` suit deja le
      // clavier image par image : un second amorti ferait passer le champ un
      // instant sous le clavier, d'ou un retrait simple. Nul en mouvement
      // reduit, comme toute duree du produit.
      builder: (BuildContext contexte) => _RetraitClavier(
        child: _BarreEffaceeTantQueVisible(
          barre: barre,
          premierBail: rendreBarre,
          child: _GardeGlissement(
            child: AppBottomSheet(
              titre: titre,
              forme: forme,
              actions: actions?.call(contexte),
              libelleFermer: libelleFermer,
              actionTitre: actionTitre?.call(contexte),
              enteteFixe: enteteFixe?.call(contexte),
              hauteurPleine: hauteurPleine,
              hauteurPleineSi: hauteurPleineSi,
              rechercheFixe: rechercheFixe,
              enteteVisibleSi: enteteVisibleSi,
              gardeSaisie: gardeSaisie,
              child: constructeur(contexte),
            ),
          ),
        ),
      ),
    );
    if (rendreBarre == null) return resultat;
    return resultat.whenComplete(rendreBarre);
  }

  /// CLOCHE-C (directeur, 21/11/2026, decision ANNONCES-NOTIFS regle 1) : un
  /// panneau FLOTTANT ancre sous un bouton de l'en-tete, sur ordinateur (840
  /// et plus) : [largeur] (400 pour la cloche), son bord de fin aligne sur
  /// celui de [ancre] (le debut en arabe), jamais hors de la fenetre ;
  /// hauteur bornee a la fenetre, il defile seul (seule exception admise au
  /// defilement de la page : un panneau flottant, comme un menu). Le voile,
  /// `Echap` et un geste du contenu le ferment. Zoom leger et fondu du
  /// catalogue (`AppTransitions.zoomDeFenetre`).
  static Future<T?> ouvrirAncre<T>(
    BuildContext context, {
    required Rect ancre,
    required Widget Function(BuildContext context) constructeur,
    double largeur = AppPage.largeurVolet,
    String? libelleFermer,
    Key? cle,
  }) {
    final AppPalette palette = AppPalette.of(context);
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return showDialog<T>(
      context: context,
      barrierLabel: libelleFermer ?? t.commun.fermer,
      barrierColor: palette.voile,
      useSafeArea: false,
      animationStyle: const AnimationStyle(
        curve: AppMouvement.entree,
        duration: AppMouvement.feuilleOuverture,
        reverseCurve: AppMouvement.sortie,
        reverseDuration: AppMouvement.feuilleFermeture,
      ),
      builder: (BuildContext contexte) => _PanneauAncre(
        cle: cle,
        ancre: ancre,
        largeur: largeur,
        rtl: rtl,
        child: AppTransitions.zoomDeFenetre(
          contexte,
          Builder(builder: constructeur),
        ),
      ),
    );
  }

  /// Ouvre une surface de LECTURE modale (visionneuse de piece, AD-7).
  ///
  /// Sous [AppGabarit.seuilEtendu] (classes compacte et moyenne), c'est un
  /// plein ecran : disque retour au debut, titre, sous-titre, corps extensible,
  /// pied. A partir de 840, une boite de dialogue bornee a
  /// [AppPage.largeurLecture], tenue a 32 des bords. Le voile ne ferme pas
  /// (`barrierDismissible: false`) ; `Echap` et le retour systeme passent par
  /// `Navigator.maybePop`. Durees gelees 180 / 120, nulles en reduction de
  /// mouvement. [ouvrir] reste inchange.
  static Future<T?> ouvrirLecture<T>(
    BuildContext context, {
    required String titre,
    required String libelleFermer,
    required Widget Function(BuildContext context) constructeur,
    String? sousTitre,
    Widget Function(BuildContext context)? actions,
  }) {
    final AppPalette palette = AppPalette.of(context);
    final bool pleinEcran =
        MediaQuery.sizeOf(context).width < AppGabarit.seuilEtendu;
    return showDialog<T>(
      context: context,
      barrierDismissible: false,
      barrierColor: palette.voile,
      useSafeArea: false,
      animationStyle: AnimationStyle(
        curve: AppMouvement.entree,
        duration: AppMouvement.duree(context, AppMouvement.feuilleOuverture),
        reverseCurve: AppMouvement.sortie,
        reverseDuration: AppMouvement.duree(
          context,
          AppMouvement.feuilleFermeture,
        ),
      ),
      builder: (BuildContext contexte) {
        final Widget surface = _SurfaceLecture(
          titre: titre,
          sousTitre: sousTitre,
          libelleFermer: libelleFermer,
          pleinEcran: pleinEcran,
          actions: actions?.call(contexte),
          child: constructeur(contexte),
        );
        if (pleinEcran) {
          return _GardeGlissement(
            toujours: true,
            child: Material(type: MaterialType.transparency, child: surface),
          );
        }
        return AppTransitions.zoomDeFenetre(
          contexte,
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xxxl),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppPage.largeurLecture,
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: surface,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Ramene en haut le seul corps defilant de la feuille qui contient
  /// [context] (une nouvelle liste de resultats, par exemple), sans toucher
  /// au reste : en vue basse, ou la feuille entiere defile avec le champ, on
  /// ne fait rien, pour que le champ ne quitte pas l'ecran (revue de
  /// 82a04da9, point 1).
  static void remonterLeCorps(BuildContext context) {
    context.findAncestorStateOfType<_AppBottomSheetEtat>()?._remonterLeCorps();
  }

  @override
  State<AppBottomSheet> createState() => _AppBottomSheetEtat();
}

class _AppBottomSheetEtat extends State<AppBottomSheet> {
  /// m15 (AD-NETTOYAGE) : le corps garde son etat (saisie, focus) quand la
  /// feuille bascule entre le corps defilant seul et la feuille entiere
  /// defilante (rotation, texte a 200 %). Sans cle, le corps changeait de
  /// parent et son etat partait.
  final GlobalKey _cleCorps = GlobalKey();

  /// FLUIDITE-2 : l'en-tete fixe garde lui aussi son etat (la saisie, le
  /// focus, le clavier) quand la surface change de forme (boite devenue la
  /// fenetre, vue tres basse).
  final GlobalKey _cleEntete = GlobalKey();

  /// Le defilement unique de la surface (titre et corps).
  final ScrollController _defilement = ScrollController();

  /// Vrai quand le contenu ne tient pas : la croix « Fermer » quitte alors le
  /// titre (qui defile) pour la barre fine du haut, toujours visible.
  bool _deborde = false;

  /// L'en-tete fixe tel qu'il s'affiche : avec [AppBottomSheet.hauteurPleineSi],
  /// il n'existe que pendant la liste de choix (la recherche part avec
  /// elle).
  Widget? get _enteteActif =>
      (widget.enteteVisibleSi ?? widget.hauteurPleineSi)?.value ?? true
      ? widget.enteteFixe
      : null;

  @override
  void initState() {
    super.initState();
    widget.hauteurPleineSi?.addListener(_surHauteurPleine);
    widget.enteteVisibleSi?.addListener(_surHauteurPleine);
    _texteRecherche = widget.rechercheFixe?.value.text;
    widget.rechercheFixe?.addListener(_surRecherche);
  }

  @override
  void didUpdateWidget(AppBottomSheet ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.hauteurPleineSi != widget.hauteurPleineSi) {
      ancien.hauteurPleineSi?.removeListener(_surHauteurPleine);
      widget.hauteurPleineSi?.addListener(_surHauteurPleine);
    }
    if (ancien.enteteVisibleSi != widget.enteteVisibleSi) {
      ancien.enteteVisibleSi?.removeListener(_surHauteurPleine);
      widget.enteteVisibleSi?.addListener(_surHauteurPleine);
    }
    if (ancien.rechercheFixe != widget.rechercheFixe) {
      ancien.rechercheFixe?.removeListener(_surRecherche);
      _texteRecherche = widget.rechercheFixe?.value.text;
      widget.rechercheFixe?.addListener(_surRecherche);
    }
  }

  /// Le dernier texte lu de [AppBottomSheet.rechercheFixe] : un simple
  /// deplacement du curseur ne ramene pas la liste en haut.
  String? _texteRecherche;

  void _surRecherche() {
    final String? texte = widget.rechercheFixe?.value.text;
    if (texte == _texteRecherche) return;
    _texteRecherche = texte;
    if (mounted && _defilement.hasClients) _defilement.jumpTo(0);
  }

  void _surHauteurPleine() {
    if (mounted) setState(() {});
  }

  /// Voir [AppBottomSheet.remonterLeCorps].
  void _remonterLeCorps() {
    if (!mounted || _basse || !_defilement.hasClients) return;
    _defilement.jumpTo(0);
  }

  @override
  void dispose() {
    // Permis meme si l'interrupteur est deja libere (ChangeNotifier).
    widget.hauteurPleineSi?.removeListener(_surHauteurPleine);
    widget.enteteVisibleSi?.removeListener(_surHauteurPleine);
    widget.rechercheFixe?.removeListener(_surRecherche);
    _defilement.dispose();
    super.dispose();
  }

  /// Relit le debordement apres la mise en page. Le passage est a sens
  /// unique : une fois que le contenu a deborde, la croix reste dans la barre
  /// fine jusqu'a la fermeture. Sans cela, un titre long pouvait osciller :
  /// sorti du titre, la croix lui rend de la largeur, il tient sur moins de
  /// lignes, le contenu tient de nouveau, la croix y revient, et ainsi de
  /// suite.
  void _mesurer() {
    if (_deborde || !mounted || !_defilement.hasClients) return;
    final ScrollPosition position = _defilement.position;
    if (!position.hasContentDimensions) return;
    if (position.maxScrollExtent > 0) {
      setState(() => _deborde = true);
      // DEFIL-FEUILLE-bis : au bureau, la boite qui deborde devient la
      // fenetre entiere (voir `_CadreDialogue`).
      _CadreDebordement.signaler(context);
    }
  }

  void _mesurerApres() {
    // La croix change de place quand le contenu deborde ; au bureau, la boite
    // entiere change de forme (DEFIL-FEUILLE-bis) : la mesure vaut aussi sans
    // croix.
    if (_deborde ||
        (widget.libelleFermer == null &&
            widget.forme != FormeModale.dialogue)) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _mesurer());
  }

  @override
  Widget build(BuildContext context) {
    final Widget feuille = LayoutBuilder(
      builder: (BuildContext contexte, BoxConstraints contraintes) =>
          _construire(contexte, contraintes.maxHeight),
    );
    return widget.gardeSaisie ? GardeSaisie(child: feuille) : feuille;
  }

  /// La hauteur mesuree de la colonne de la surface (sans ses marges).
  double? _hauteurColonne;

  /// La hauteur mesuree de la partie qui defile (le corps seul en vue
  /// basse).
  double? _hauteurZone;

  /// La vue basse decidee a la derniere construction.
  bool _basse = false;

  /// La hauteur permise a la derniere construction, et les marges du haut et
  /// du bas de la surface.
  double _dispo = double.infinity;
  double _margesVerticales = 0;

  /// Ce qui ne defile pas (titre et en-tete fixes, poignee, actions,
  /// ecarts), mesure a l'image precedente ; nul avant la premiere mesure.
  double? get _hauteurFixe {
    final double? colonne = _hauteurColonne;
    final double? zone = _hauteurZone;
    if (colonne == null || zone == null) return null;
    return colonne - zone;
  }

  /// Arbitrage du pilote du 04/12/2026 (revue adverse finale de #821,
  /// point 1) : la vue basse se decide sur la place REELLEMENT disponible,
  /// clavier retire ([dispo], la hauteur que la route laisse a la surface).
  /// Quand la partie fixe et une ligne de liste n'y tiennent plus (375x667
  /// avec un clavier de 260, 844x390 avec un clavier de 200), toute la
  /// feuille defile d'un bloc ([_defilerSiBasse]) : plus de champ sous le
  /// clavier, plus de liste de hauteur nulle.
  bool _vueBasse(double dispo, double hauteurVue, double echelleTexte) {
    // AD-11 : une vue tres basse defile toujours d'un bloc.
    if (hauteurVue < _seuilVueBasse) return true;
    final double? fixe = _hauteurFixe;
    if (fixe == null) {
      // Avant la premiere mesure : le seuil d'avant, qui grandit avec le
      // texte quand un en-tete fixe existe.
      return _enteteActif != null &&
          hauteurVue < _seuilVueBasse * (echelleTexte < 1 ? 1 : echelleTexte);
    }
    if (!dispo.isFinite) return false;
    return dispo < fixe + _margesVerticales + _placeLigne(echelleTexte);
  }

  /// Relit la decision apres une mesure : si la partie fixe a change au
  /// point de changer la vue, la surface se reconstruit a l'image suivante.
  void _surMesure() {
    if (!mounted) return;
    final double? fixe = _hauteurFixe;
    if (fixe == null || !_dispo.isFinite) return;
    final bool basse =
        _dispo < fixe + _margesVerticales + _placeLigne(_echelle);
    // On ne sort de la vue basse que par une construction (le clavier qui
    // se ferme change la place permise) : jamais d'aller-retour sur une
    // mesure.
    if (basse && !_basse) {
      SchedulerBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted) setState(() {});
      });
    }
  }

  Widget _construire(BuildContext context, double dispo) {
    final AppPalette palette = AppPalette.of(context);
    final AppMetriques metriques = AppMetriques.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool dialogue = widget.forme == FormeModale.dialogue;
    final Widget corps = KeyedSubtree(key: _cleCorps, child: widget.child);
    final double hauteurVue = MediaQuery.sizeOf(context).height;
    final double echelleTexte = MediaQuery.textScalerOf(context).scale(1);
    _dispo = dispo;
    _echelle = echelleTexte;
    _margesVerticales = dialogue
        ? 2 * AppSpacing.xxl
        : 2 * metriques.marge + MediaQuery.paddingOf(context).bottom;
    final bool basse = _vueBasse(dispo, hauteurVue, echelleTexte);
    _basse = basse;
    _alignerEnteteSiClavier(
      basse && _enteteActif != null,
      MediaQuery.viewInsetsOf(context).bottom > 0,
    );
    // La boite de dialogue prend la surface des superpositions (plus claire
    // que la carte en sombre) et arrondit ses quatre coins : elle n'est
    // ancree a aucun bord.
    //
    // FEUILLE-CONTRASTE (directeur, fiche eleve de l'enseignant) : la feuille
    // du bas prend la surface du FOND DE PAGE, et les cartes qu'elle porte
    // (`GroupeReglages`, `CarteLignes`, `CarteGroupee`, `AppCard`) gardent leur
    // surface elevee : la carte se detache de la feuille, en clair comme en
    // sombre. Avec la meme surface pour les deux, elle s'y fondait. Les
    // cartes hors feuille ne changent pas.
    final AppColorPair surface = dialogue
        ? palette.surfaceOverlay
        : palette.surfaceCanvas;
    // DEFIL-FEUILLE-bis : la boite devenue la fenetre n'a plus de voile ou
    // cliquer pour fermer ; elle porte toujours la croix « Fermer ».
    final bool pleineFenetre = dialogue && _deborde && !basse;
    // COMPLEMENT-ET-FORMATS : le panneau lateral a toujours la forme de la
    // fenetre entiere, dans sa propre largeur.
    if (widget.forme == FormeModale.panneau) {
      return _pleineFenetre(
        palette.surfaceOverlay,
        _croix(context, palette, parDefaut: true),
        _titre(palette.surfaceOverlay, textes),
        KeyedSubtree(key: _cleCorps, child: widget.child),
        panneau: true,
      );
    }
    final Widget? croix = _croix(context, palette, parDefaut: pleineFenetre);
    final Widget? enteteFixe = _enteteActif == null
        ? null
        : KeyedSubtree(key: _cleEntete, child: _enteteActif!);
    // FLUIDITE-2 : avec un en-tete fixe, le titre est fixe lui aussi ; la
    // croix reste alors a cote de lui, toujours visible, jamais dans la barre
    // fine.
    // Revue adverse de 6d6bbd36 (point 5) : une feuille qui a un en-tete
    // fixe garde son titre fixe quand l'en-tete part (eleve ou famille
    // choisis) ; la place de l'en-tete descend alors en douceur, avec le
    // corps, au lieu de tomber d'un coup.
    final bool titreFixe =
        widget.actionTitre != null || widget.enteteFixe != null;
    // La boite devenue la fenetre garde sa croix en haut, seule : jamais une
    // seconde croix a cote du titre.
    // Revue de 82a04da9 (point 2) : la place de la croix ne depend plus de
    // l'en-tete du moment (qui part et revient d'une etape a l'autre), mais
    // de la feuille : avec un titre fixe, elle reste a cote de lui pendant
    // tout le parcours ; sans titre fixe, la regle de `main` (barre fine des
    // que le contenu deborde, a sens unique). Seule la boite du bureau
    // devenue la fenetre la porte en haut, seule, comme sur `main`.
    final bool croixEnBarre =
        croix != null && _deborde && !basse && (!titreFixe || pleineFenetre);
    // FLUIDITE-2 : la hauteur pleine vaut ici pour la feuille du telephone
    // et de la tablette ; la boite du bureau garde la taille de son contenu,
    // comme sur `main` (arbitrage du pilote du 04/12/2026, point 3b).
    final bool pleine =
        (widget.hauteurPleineSi?.value ?? widget.hauteurPleine) &&
        !dialogue &&
        !basse;
    final Widget titre = _titre(surface, textes);
    final Widget? action = widget.actionTitre;
    final Widget tete = (croix == null || croixEnBarre) && action == null
        ? titre
        : Row(
            crossAxisAlignment: action == null
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(child: titre),
              if (action != null) ...<Widget>[
                Ecart.hSm,
                // L'action ne prend jamais plus de 40 % de la rangee : le titre
                // garde sa place (aucun mot coupe a 200 %).
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.4,
                  ),
                  child: action,
                ),
              ],
              if (croix != null && !croixEnBarre) ...<Widget>[Ecart.hMd, croix],
            ],
          );
    _mesurerApres();

    // DEFIL-FEUILLE-bis (03/11/2026, DECISION-DEFILEMENT regle 1) : au bureau,
    // une boite trop haute ne defile plus au milieu de l'ecran. Elle devient
    // la fenetre entiere, comme la feuille du telephone : une seule barre de
    // defilement, au bord de la fenetre ; le titre defile avec le corps, dans
    // la largeur de lecture d'une boite ; la barre fine (la croix) reste en
    // haut, les actions au pied, a leur place.
    if (pleineFenetre) {
      return _pleineFenetre(surface, croix, tete, corps);
    }

    final Widget defilant = NotificationListener<ScrollMetricsNotification>(
      onNotification: (ScrollMetricsNotification _) {
        _mesurerApres();
        return false;
      },
      child: SingleChildScrollView(
        controller: _defilement,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!titreFixe) ...<Widget>[tete, Ecart.vLg],
            corps,
          ],
        ),
      ),
    );

    final Widget feuille = DecoratedBox(
      // Un filet ET une ombre, composes en une fois : une feuille est une
      // surface elevee, et une surface elevee ne porte jamais l'un sans
      // l'autre (`01-systeme-visuel.md` section 2). Niveau 3 pour les deux
      // formes : c'est le niveau de « ce qui recouvre » (`app_elevation.dart`).
      decoration: AppElevation.avecFilet(
        surface: surface,
        filet: palette.borderHairline,
        ombre: palette.ombre,
        arrondi: dialogue ? AppRadius.arrondiLg : AppRadius.arrondiFeuille,
        ombres: AppElevation.niveau3(palette.ombre),
      ),
      child: Padding(
        // PE-D3 : au telephone, le pied de la feuille (ses actions) reste
        // au-dessus de la zone systeme (barre de gestes, indicateur
        // d'accueil) ; clavier ouvert, cette zone vaut zero.
        padding: dialogue
            ? const EdgeInsets.all(AppSpacing.xxl)
            : EdgeInsetsDirectional.fromSTEB(
                metriques.marge,
                metriques.marge,
                metriques.marge,
                metriques.marge + MediaQuery.paddingOf(context).bottom,
              ),
        child: _defilerSiBasse(
          basse,
          _Mesure(
            surTaille: (Size taille) {
              _hauteurColonne = taille.height;
              _surMesure();
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // La poignee dit que la feuille se glisse. Elle est decorative :
                // le glissement double toujours un bouton ou la touche Echap,
                // aucun geste n'est le seul chemin (`06-accessibilite.md` section 2).
                // Une boite de dialogue ne se glisse pas : pas de poignee.
                // La barre fine du haut : la poignee, et la croix quand le
                // contenu deborde (elle ne cache aucune ligne : le corps
                // commence dessous).
                // CLOCHE-C : avec une action de titre, la rangee titre, action
                // et croix reste fixe en haut (sous la poignee), le corps defile
                // dessous : jamais de croix seule dans la barre fine.
                if (!dialogue || (croixEnBarre && action == null)) ...<Widget>[
                  _barreFine(
                    palette,
                    dialogue,
                    croixEnBarre && action == null ? croix : null,
                  ),
                  action == null ? Ecart.vLg : Ecart.vSm,
                ],
                if (titreFixe && !basse) ...<Widget>[
                  if (croixEnBarre && action != null)
                    Row(
                      children: <Widget>[
                        Expanded(child: titre),
                        Ecart.hSm,
                        // L'action ne prend jamais plus de 40 % de la rangee : le titre
                        // garde sa place (aucun mot coupe a 200 %).
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.sizeOf(context).width * 0.4,
                          ),
                          child: action,
                        ),
                        Ecart.hMd,
                        croix,
                      ],
                    )
                  else
                    tete,
                  Ecart.vLg,
                  if (widget.enteteFixe != null)
                    _HauteurQuiDescend(
                      child: enteteFixe == null
                          ? const SizedBox.shrink()
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[enteteFixe, Ecart.vLg],
                            ),
                    ),
                ],
                if (basse) ...<Widget>[
                  tete,
                  Ecart.vLg,
                  if (enteteFixe != null) ...<Widget>[enteteFixe, Ecart.vLg],
                  _Mesure(
                    surTaille: (Size taille) => _hauteurZone = taille.height,
                    child: corps,
                  ),
                ] else
                  // FLUIDITE-2 : en hauteur pleine, la hauteur est fixe, le
                  // corps prend le reste (`FlexFit.tight`) et defile seul ;
                  // rien ne bouge quand il change. Le meme arbre sert aux deux
                  // cas : quand la hauteur pleine s'eteint ([hauteurPleineSi]),
                  // la feuille descend en douceur, sans reconstruire le corps.
                  // Sinon, une feuille a la hauteur de son contenu qui
                  // raccourcit (une recherche sans resultat, une ligne qui
                  // part) descend en douceur, jamais d'une image a l'autre.
                  // Quand elle grandit, elle prend sa hauteur tout de suite :
                  // une `AnimatedSize` rognait le contenu arrive pendant
                  // 180 ms, et un toucher sur le bouton qui venait d'entrer
                  // tombait sur le fond et fermait la boite (CI de #821,
                  // calendrier_page_test, « Modifier »).
                  Flexible(
                    fit: pleine ? FlexFit.tight : FlexFit.loose,
                    child: _Mesure(
                      surTaille: (Size taille) => _hauteurZone = taille.height,
                      child: _HauteurQuiDescend(child: defilant),
                    ),
                  ),
                if (widget.actions != null) ...<Widget>[
                  Ecart.vXxl,
                  widget.actions!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
    // FLUIDITE-2 : toute la hauteur que la route permet (90 % de l'ecran,
    // moins le clavier quand il est ouvert). Le haut de la feuille ne bouge
    // donc pas a la frappe. En vue basse aussi (toute la feuille defile) :
    // une recherche sans resultat laisse la feuille a sa hauteur.
    final bool hauteurFixe =
        (widget.hauteurPleineSi?.value ?? widget.hauteurPleine) && !dialogue;
    return SizedBox(
      height: hauteurFixe ? double.infinity : null,
      child: feuille,
    );
  }

  /// La boite devenue la fenetre (DEFIL-FEUILLE-bis).
  Widget _pleineFenetre(
    AppColorPair surface,
    Widget? croix,
    Widget tete,
    Widget corps, {
    bool panneau = false,
  }) {
    Widget colonne(Widget enfant) => panneau
        ? enfant
        : Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppPage.largeurDialogue,
              ),
              child: enfant,
            ),
          );
    final AppPalette palette = AppPalette.of(context);
    return DecoratedBox(
      // Le panneau porte l'ombre et le filet des surfaces qui recouvrent ; la
      // fenetre entiere n'en a pas besoin.
      decoration: panneau
          ? AppElevation.avecFilet(
              surface: surface,
              filet: palette.borderHairline,
              ombre: palette.ombre,
              arrondi: BorderRadius.zero,
              ombres: AppElevation.niveau3(palette.ombre),
            )
          : BoxDecoration(color: surface.background),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (croix != null)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xxl,
                AppSpacing.lg,
                AppSpacing.xxl,
                0,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: croix,
              ),
            ),
          // FLUIDITE-2 : le titre et l'en-tete fixe restent en haut, hors du
          // defilement.
          if (_enteteActif case final Widget fixe)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xxl,
                AppSpacing.xxl,
                AppSpacing.xxl,
                AppSpacing.lg,
              ),
              child: colonne(
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    tete,
                    Ecart.vLg,
                    KeyedSubtree(key: _cleEntete, child: fixe),
                  ],
                ),
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              controller: _defilement,
              padding: EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xxl,
                _enteteActif == null ? AppSpacing.xxl : 0,
                AppSpacing.xxl,
                AppSpacing.xxl,
              ),
              child: colonne(
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (_enteteActif == null) ...<Widget>[tete, Ecart.vLg],
                    corps,
                  ],
                ),
              ),
            ),
          ),
          if (widget.actions != null)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xxl,
                0,
                AppSpacing.xxl,
                AppSpacing.xxl,
              ),
              child: colonne(widget.actions!),
            ),
        ],
      ),
    );
  }

  Widget _titre(AppColorPair surface, TextTheme textes) => Semantics(
    header: true,
    child: TexteSansCoupure(
      widget.titre,
      style: surface.applyTo(textes.headlineSmall ?? const TextStyle()),
    ),
  );

  Widget? _croix(
    BuildContext context,
    AppPalette palette, {
    bool parDefaut = false,
  }) {
    final String? libelle =
        widget.libelleFermer ?? (parDefaut ? t.commun.fermer : null);
    if (libelle == null) return null;
    return Tooltip(
      message: libelle,
      excludeFromSemantics: true,
      child: Pressable(
        key: AppBottomSheet.cleFermer,
        onPress: () => unawaited(Navigator.of(context).maybePop()),
        libelleSemantique: libelle,
        arrondiFocus: AppRadius.arrondiFull,
        child: ExcludeSemantics(
          child: SizedBox.square(
            dimension: AppTouchTarget.standard,
            child: Center(
              child: IconTheme(
                data: palette.inkMuted.asIconTheme(size: AppSpacing.xxl),
                child: Icon(AppIcons.effacer.repos),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// La barre fine du haut : la poignee (feuille) et, quand le contenu
  /// deborde, la croix « Fermer » a la fin.
  Widget _barreFine(AppPalette palette, bool dialogue, Widget? croix) {
    final Widget? poignee = dialogue
        ? null
        : ExcludeSemantics(
            child: SizedBox(
              width: AppBottomSheet.largeurPoignee,
              height: AppBottomSheet.hauteurPoignee,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.borderResting.asBorderSide().color,
                  borderRadius: AppRadius.arrondiFull,
                ),
              ),
            ),
          );
    if (croix == null) return Center(child: poignee);
    return SizedBox(
      height: AppTouchTarget.standard,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          ?poignee,
          Align(alignment: AlignmentDirectional.centerEnd, child: croix),
        ],
      ),
    );
  }

  /// La hauteur sous laquelle une vue est « tres basse » (AD-11).
  static const double _seuilVueBasse = 360;

  /// La place d'une ligne de liste sous la partie fixe : une cible de 48 et
  /// ses marges (AppSpacing.lg dessus et dessous), a l'echelle du texte.
  static const double _placeDUneLigne =
      AppTouchTarget.standard + 2 * AppSpacing.lg;

  /// [_placeDUneLigne] a l'echelle du texte de [echelle].
  static double _placeLigne(double echelle) =>
      _placeDUneLigne * (echelle < 1 ? 1 : echelle);

  /// L'echelle du texte a la derniere construction.
  double _echelle = 1;

  /// Vrai quand l'en-tete a deja ete place en haut pour ce clavier.
  bool _enteteAlignee = false;

  /// FLUIDITE-2 (revue du pilote, 04/12/2026) : vue basse, clavier ouvert
  /// sur le champ de l'en-tete. Le champ ramene seul au-dessus du clavier se
  /// pose tout en bas de ce qui reste, et la liste passe sous le clavier. On
  /// le pose donc en HAUT de la partie visible, une fois par ouverture du
  /// clavier (jamais contre un defilement de la personne) : la liste se voit
  /// dessous.
  void _alignerEnteteSiClavier(bool enteteDefile, bool clavier) {
    if (!enteteDefile || !clavier) {
      _enteteAlignee = false;
      return;
    }
    if (_enteteAlignee) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? entete = _cleEntete.currentContext;
      final BuildContext? focus = FocusManager.instance.primaryFocus?.context;
      if (!mounted || _enteteAlignee || entete == null || focus == null) {
        return;
      }
      bool dansEntete = false;
      BuildContext? boite;
      focus.visitAncestorElements((Element e) {
        if (boite == null && e.widget is InputDecorator) boite = e;
        dansEntete = identical(e, entete);
        return !dansEntete;
      });
      if (!dansEntete) return;
      _enteteAlignee = true;
      // L'en-tete entier en haut s'il laisse la place d'une ligne dessous ;
      // sinon (texte a 200 %, etiquette au-dessus du champ), la boite du
      // champ seule : l'etiquette passe au-dessus, la liste reste visible.
      // La place est celle qui restera au-dessus du clavier : sur le web, le
      // retrait de la feuille s'anime encore quand ceci s'execute.
      final RenderObject? rendu = entete.findRenderObject();
      final ScrollableState? defilement = Scrollable.maybeOf(entete);
      final RenderObject? vue = defilement?.context.findRenderObject();
      bool tient = false;
      if (rendu is RenderBox && vue is RenderBox && defilement != null) {
        final MediaQueryData media = MediaQuery.of(context);
        final double basUtile =
            media.size.height -
            media.viewInsets.bottom -
            AppMetriques.of(context).marge;
        final double haut = vue.localToGlobal(Offset.zero).dy;
        final double place = math.min(
          defilement.position.viewportDimension,
          basUtile - haut,
        );
        tient = rendu.size.height + _placeLigne(_echelle) <= place;
      }
      final BuildContext cible = tient ? entete : (boite ?? entete);
      if (cible.mounted) Scrollable.ensureVisible(cible);
    });
  }

  /// AD-11 (1.4.10) : sur une vue tres basse (1280x1024 a 400 %, 256 de
  /// haut), titre et actions fixes ne laissent plus de place au corps et la
  /// feuille debordait ; toute la feuille defile alors d'un bloc.
  static Widget _defilerSiBasse(bool basse, Widget colonne) =>
      basse ? SingleChildScrollView(child: colonne) : colonne;
}

/// Tient la barre du bas effacee tant que la feuille est A L'ECRAN, et la
/// rend des qu'elle ne l'est plus : feuille fermee, feuille retiree avec son
/// navigateur, ou onglet de la feuille quitte (la pile indexee des onglets
/// garde la feuille montee mais coupe ses animations : `TickerMode`). Quand
/// l'onglet revient, la feuille est de nouveau la et la barre s'efface.
///
/// [premierBail] est le bail pris a l'ouverture, avant le premier cadre de la
/// feuille (la barre commence son fondu avec la montee de la feuille).
class _BarreEffaceeTantQueVisible extends StatefulWidget {
  const _BarreEffaceeTantQueVisible({
    required this.barre,
    required this.premierBail,
    required this.child,
  });

  final ControleurBarreBasse? barre;
  final VoidCallback? premierBail;
  final Widget child;

  @override
  State<_BarreEffaceeTantQueVisible> createState() =>
      _BarreEffaceeTantQueVisibleEtat();
}

class _BarreEffaceeTantQueVisibleEtat
    extends State<_BarreEffaceeTantQueVisible> {
  VoidCallback? _bail;
  ValueListenable<TickerModeData>? _scene;
  bool _libere = false;

  /// RETOUR-FERME-FEUILLE : la feuille dans le registre des feuilles
  /// ouvertes, pour que le retour du navigateur la ferme d'abord. Elle en
  /// sort a son demontage, quel que soit le chemin de fermeture.
  late final FeuilleInscrite _inscrite = FeuillesOuvertes.inscrire(
    contexte: () => context,
    enScene: () => !_libere && mounted && (_scene?.value.enabled ?? true),
  );

  @override
  void initState() {
    super.initState();
    _bail = widget.premierBail;
    _inscrite;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ValueListenable<TickerModeData> scene = TickerMode.getValuesNotifier(
      context,
    );
    if (identical(scene, _scene)) return;
    _scene?.removeListener(_surScene);
    _scene = scene..addListener(_surScene);
    _surScene();
  }

  /// La feuille entre en scene ou en sort : le bail suit, au cadre suivant
  /// (le controleur previent la coquille, qui ne peut pas se reconstruire
  /// pendant la construction en cours).
  void _surScene() {
    final bool enScene = _scene?.value.enabled ?? true;
    SchedulerBinding.instance.addPostFrameCallback((Duration _) {
      if (_libere) return;
      if (enScene && (_scene?.value.enabled ?? true)) {
        _bail ??= widget.barre?.effacerPourUneFeuille();
      } else if (!enScene) {
        _rendre();
      }
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _rendre() {
    _bail?.call();
    _bail = null;
  }

  @override
  void dispose() {
    _libere = true;
    _inscrite.retirer();
    _scene?.removeListener(_surScene);
    // Differe : l'arbre est verrouille pendant la fermeture.
    final VoidCallback? bail = _bail;
    _bail = null;
    if (bail != null) {
      SchedulerBinding.instance.addPostFrameCallback((Duration _) => bail());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Rapporte la taille de son enfant a chaque mise en page (FLUIDITE-2 : la
/// partie fixe d'une feuille, pour decider la vue basse).
class _Mesure extends SingleChildRenderObjectWidget {
  const _Mesure({required this.surTaille, required super.child});

  final ValueChanged<Size> surTaille;

  @override
  _RenduMesure createRenderObject(BuildContext context) =>
      _RenduMesure(surTaille);

  @override
  void updateRenderObject(BuildContext context, _RenduMesure renderObject) {
    renderObject.surTaille = surTaille;
  }
}

class _RenduMesure extends RenderProxyBox {
  _RenduMesure(this.surTaille);

  ValueChanged<Size> surTaille;

  @override
  void performLayout() {
    super.performLayout();
    surTaille(size);
  }
}

/// FLUIDITE-2 : la hauteur du corps d'une feuille ajustee a son contenu.
/// Elle descend en douceur quand le contenu raccourcit, et prend tout de
/// suite la hauteur d'un contenu qui grandit. Le contenu n'est donc jamais
/// rogne : tout ce qui est peint se touche, a chaque image. Duree nulle en
/// mouvement reduit ([AppMouvement.duree]).
class _HauteurQuiDescend extends StatefulWidget {
  const _HauteurQuiDescend({required this.child});

  final Widget child;

  @override
  State<_HauteurQuiDescend> createState() => _HauteurQuiDescendEtat();
}

class _HauteurQuiDescendEtat extends State<_HauteurQuiDescend>
    with SingleTickerProviderStateMixin {
  @override
  Widget build(BuildContext context) => _HauteurQuiDescendObjet(
    vsync: this,
    duree: AppMouvement.duree(context, AppMouvement.apparition),
    child: widget.child,
  );
}

class _HauteurQuiDescendObjet extends SingleChildRenderObjectWidget {
  const _HauteurQuiDescendObjet({
    required this.vsync,
    required this.duree,
    required super.child,
  });

  final TickerProvider vsync;
  final Duration duree;

  @override
  _RenduHauteurQuiDescend createRenderObject(BuildContext context) =>
      _RenduHauteurQuiDescend(vsync: vsync, duree: duree);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenduHauteurQuiDescend renderObject,
  ) {
    renderObject
      ..vsync = vsync
      ..duree = duree;
  }
}

class _RenduHauteurQuiDescend extends RenderProxyBox {
  _RenduHauteurQuiDescend({
    required TickerProvider vsync,
    required Duration duree,
  }) : _duree = duree,
       _vsync = vsync,
       _controleur = AnimationController(vsync: vsync, duration: duree) {
    _controleur.addListener(() {
      if (_controleur.value != _derniere) markNeedsLayout();
    });
  }

  final AnimationController _controleur;
  double _derniere = 0;
  double? _depart;
  double? _cible;

  TickerProvider _vsync;
  set vsync(TickerProvider valeur) {
    if (identical(valeur, _vsync)) return;
    _vsync = valeur;
    _controleur.resync(valeur);
  }

  Duration _duree;
  set duree(Duration valeur) {
    if (valeur == _duree) return;
    _duree = valeur;
    _controleur.duration = valeur;
  }

  double get _affichee {
    final double cible = _cible ?? 0;
    if (!_controleur.isAnimating || _depart == null) return cible;
    return _depart! +
        (cible - _depart!) * AppMouvement.entree.transform(_controleur.value);
  }

  @override
  void performLayout() {
    final RenderBox? enfant = child;
    if (enfant == null) {
      size = constraints.smallest;
      return;
    }
    enfant.layout(constraints, parentUsesSize: true);
    final double hauteur = enfant.size.height;
    final double actuelle = _affichee;
    if (_cible == null || hauteur >= actuelle || _duree == Duration.zero) {
      // Premiere mesure, contenu qui grandit, ou mouvement reduit : la
      // hauteur du contenu, tout de suite.
      _controleur.stop();
      _depart = null;
      _cible = hauteur;
    } else if (hauteur != _cible) {
      _depart = actuelle;
      _cible = hauteur;
      _derniere = 0;
      _controleur.forward(from: 0);
    }
    _derniere = _controleur.value;
    // Jamais plus bas que le contenu : rien n'est rogne.
    size = constraints.constrain(
      Size(enfant.size.width, _affichee < hauteur ? hauteur : _affichee),
    );
  }

  @override
  void detach() {
    _controleur.stop();
    super.detach();
  }

  @override
  void dispose() {
    _controleur.dispose();
    super.dispose();
  }
}

/// Le retrait du clavier sous une feuille du bas (FLUIDITE-2) : anime sur le
/// web ([AppBottomSheet.clavierAnime]), simple ailleurs, ou le systeme anime
/// deja `viewInsets`. Sur le web, le champ qui a le focus revient a l'ecran a
/// la fin du retrait.
class _RetraitClavier extends StatefulWidget {
  const _RetraitClavier({required this.child});

  final Widget child;

  @override
  State<_RetraitClavier> createState() => _RetraitClavierEtat();
}

class _RetraitClavierEtat extends State<_RetraitClavier> {
  double _dernier = 0;

  /// Vrai entre l'arrivee du clavier et la fin du retrait anime.
  bool _clavierArrive = false;

  /// Revue adverse de #821 (pilote, 04/12/2026) : quand le clavier arrive,
  /// le champ recale son curseur a l'image suivante, alors que le retrait
  /// anime vaut encore presque zero ; la zone qui defile retrecit ensuite, et
  /// un champ du bas finissait sous le clavier jusqu'a la premiere frappe. A
  /// la fin du retrait, le champ qui a le focus revient donc a l'ecran, en
  /// entier (son cadre, pas seulement le texte), sans animation, et
  /// seulement apres une arrivee du clavier.
  void _ramenerLeChamp() {
    if (!_clavierArrive) return;
    _clavierArrive = false;
    // `onEnd` part avant la mise en page de l'image : la zone qui defile n'a
    // pas encore sa taille finale. On attend la fin de l'image.
    SchedulerBinding.instance
      ..addPostFrameCallback((Duration _) => _montrerLeChamp())
      ..ensureVisualUpdate();
  }

  void _montrerLeChamp() {
    if (!mounted) return;
    final BuildContext? focus = FocusManager.instance.primaryFocus?.context;
    if (focus == null || !focus.mounted) return;
    RenderObject? cible = focus.findRenderObject();
    focus.visitAncestorElements((Element e) {
      if (e.widget is InputDecorator) {
        cible = e.findRenderObject();
        return false;
      }
      return e.widget is! BottomSheet;
    });
    final RenderObject? objet = cible;
    if (objet != null && objet.attached) objet.showOnScreen();
  }

  @override
  Widget build(BuildContext context) {
    final double bas = MediaQuery.viewInsetsOf(context).bottom;
    if (bas > _dernier) _clavierArrive = true;
    if (bas < _dernier) _clavierArrive = false;
    _dernier = bas;
    final EdgeInsetsDirectional retrait = EdgeInsetsDirectional.only(
      bottom: bas,
    );
    if (!AppBottomSheet.clavierAnime) {
      return Padding(padding: retrait, child: widget.child);
    }
    return AnimatedPadding(
      duration: AppMouvement.duree(context, AppMouvement.apparition),
      curve: AppMouvement.entree,
      padding: retrait,
      onEnd: _ramenerLeChamp,
      child: widget.child,
    );
  }
}

/// Retient le glissement d'une feuille qu'une `PopScope` interdit de fermer.
///
/// Le glissement de `BottomSheet` ferme par `Navigator.pop`, qui ignore
/// `PopScope` : une feuille de saisie (motif de refus, AD-8) se refermait sur
/// un glisser et le texte partait sans la question d'abandon (HL-A-4). Quand
/// la route refuse de se fermer ([RoutePopDisposition.doNotPop]), ce
/// recognizer gagne l'arene avant celui de la feuille et un glisser vers le
/// bas passe par `Navigator.maybePop` -- le meme chemin qu'`Echap` -- ce qui
/// laisse la `PopScope` poser sa question. Sinon il ne participe pas et la
/// feuille suit le doigt comme avant.
class _GardeGlissement extends StatelessWidget {
  const _GardeGlissement({required this.child, this.toujours = false});

  final Widget child;

  /// NAV-FAMILLE-ENSEIGNANT (critere NAV-26) : la surface de lecture plein
  /// ecran (`ouvrirLecture`) n'a pas le glissement de `BottomSheet` : le
  /// glissement vers le bas la ferme, quelle que soit la route.
  final bool toujours;

  /// Part de la hauteur a descendre pour fermer (`BottomSheet` : 0,5).
  static const double _seuilDescente = 0.5;

  /// Vitesse (px/s) au-dela de laquelle un geste ferme (`BottomSheet` : 700).
  static const double _vitesseGeste = 700;

  @override
  Widget build(BuildContext context) {
    final ModalRoute<Object?>? route = ModalRoute.of(context);
    double descente = 0;
    double tire = 0;
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      gestures: <Type, GestureRecognizerFactory>{
        _GlissementRetenu:
            GestureRecognizerFactoryWithHandlers<_GlissementRetenu>(
              () => _GlissementRetenu(route, toujours: toujours),
              (_GlissementRetenu r) => r
                ..route = route
                ..toujours = toujours
                ..onStart = ((DragStartDetails _) => descente = 0)
                ..onUpdate = ((DragUpdateDetails d) => descente += d.delta.dy)
                ..onEnd = (DragEndDetails d) {
                  // AD-NETTOYAGE-2 (n7) : memes seuils que `BottomSheet` :
                  // une descente d'au moins la moitie de la feuille, ou un
                  // geste rapide. Un simple effleurement ne pose plus la
                  // question d'abandon.
                  final double hauteur = context.size?.height ?? 0;
                  if ((hauteur > 0 && descente >= hauteur * _seuilDescente) ||
                      (d.primaryVelocity ?? 0) > _vitesseGeste) {
                    unawaited(Navigator.of(context).maybePop());
                  }
                },
            ),
      },
      // NAV-FAMILLE-ENSEIGNANT (contrat de navigation §4, 11/12/2026) : le
      // corps qui defile prenait le geste, et une feuille longue ne se
      // fermait plus qu'en tirant sa poignee. Tirer vers le bas n'importe ou,
      // contenu tout en haut (defilement a 0), ferme la feuille : memes
      // seuils que le glissement de la poignee, par `maybePop` (une
      // `PopScope` garde sa question).
      child: NotificationListener<ScrollNotification>(
        onNotification: (ScrollNotification n) {
          if (n.metrics.axis != Axis.vertical) return false;
          final bool enHaut = n.metrics.pixels <= n.metrics.minScrollExtent;
          if (n is ScrollStartNotification) {
            tire = 0;
          } else if (n is OverscrollNotification &&
              n.dragDetails != null &&
              enHaut) {
            tire -= n.overscroll;
          } else if (n is ScrollUpdateNotification &&
              n.dragDetails != null &&
              enHaut) {
            // Physique a rebond (iOS) : le contenu passe sous 0.
            tire -= n.scrollDelta ?? 0;
          } else if (n is ScrollEndNotification) {
            // La hauteur visible du defilement, lue dans la notification :
            // jamais `context.size`, que le clavier peut rendre sale (layout
            // en cours) au moment ou la notification arrive.
            final double hauteur = n.metrics.viewportDimension;
            final double vitesse = n.dragDetails?.primaryVelocity ?? 0;
            if (tire > 0 &&
                ((hauteur > 0 && tire >= hauteur * _seuilDescente) ||
                    vitesse > _vitesseGeste)) {
              unawaited(Navigator.of(context).maybePop());
            }
            tire = 0;
          }
          return false;
        },
        child: child,
      ),
    );
  }
}

class _GlissementRetenu extends VerticalDragGestureRecognizer {
  _GlissementRetenu(this.route, {this.toujours = false});

  ModalRoute<Object?>? route;

  bool toujours;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      (toujours || route?.popDisposition == RoutePopDisposition.doNotPop) &&
      super.isPointerAllowed(event);
}

/// Le cadre de la boite de dialogue de bureau : centree, bornee a
/// [AppPage.largeurDialogue], tenue a distance des bords, jamais plus haute que
/// la fenetre (le corps defile dans [AppBottomSheet]).
class _CadreDialogue extends StatefulWidget {
  const _CadreDialogue({required this.child});

  final Widget child;

  @override
  State<_CadreDialogue> createState() => _CadreDialogueEtat();
}

class _CadreDialogueEtat extends State<_CadreDialogue> {
  /// DEFIL-FEUILLE-bis : vrai quand le contenu de la boite ne tient pas ; la
  /// boite prend alors toute la fenetre. A sens unique, comme la mesure de
  /// la feuille.
  late final ValueNotifier<bool> _deborde = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _deborde.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Un `Material` transparent : le texte et les controles du corps
    // trouvent leur ancetre Material sans qu'aucune couleur ni ombre
    // Material ne s'ajoute a celles d'AppElevation.
    final Widget surface = Material(
      type: MaterialType.transparency,
      child: _CadreDebordement(deborde: _deborde, child: widget.child),
    );
    // AD-11 (2.4.11) : le clavier virtuel, comme la feuille (HL-A-4). Sans ce
    // retrait, a 1440x900 les actions de 02D (Annuler, 582 a 634) passaient
    // sous un clavier de 300. Nul sans clavier : rendu inchange.
    return Padding(
      padding: EdgeInsetsDirectional.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ValueListenableBuilder<bool>(
        valueListenable: _deborde,
        // Le corps garde sa place dans l'arbre quand la forme change : la
        // meme surface, seuls ses bords changent.
        child: surface,
        // La meme suite de widgets dans les deux formes, seules les mesures
        // changent : le corps garde son etat (saisie, message d'erreur) au
        // passage a la fenetre entiere. Changer de parents le reconstruirait.
        builder: (BuildContext _, bool deborde, Widget? enfant) => SafeArea(
          child: Padding(
            padding: deborde
                ? EdgeInsets.zero
                : const EdgeInsets.all(AppSpacing.xxxl),
            child: Center(
              child: ConstrainedBox(
                constraints: deborde
                    ? const BoxConstraints.expand()
                    : const BoxConstraints(maxWidth: AppPage.largeurDialogue),
                child: enfant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Le signal « le contenu ne tient pas » de la feuille vers son cadre de
/// bureau (DEFIL-FEUILLE-bis). Hors d'une boite de dialogue, absent : rien
/// ne change.
class _CadreDebordement extends InheritedWidget {
  const _CadreDebordement({required this.deborde, required super.child});

  final ValueNotifier<bool> deborde;

  static void signaler(BuildContext context) {
    final _CadreDebordement? cadre = context
        .getInheritedWidgetOfExactType<_CadreDebordement>();
    cadre?.deborde.value = true;
  }

  @override
  bool updateShouldNotify(_CadreDebordement ancien) =>
      ancien.deborde != deborde;
}

/// La surface de lecture de [AppBottomSheet.ouvrirLecture] : plein ecran
/// (disque retour au debut) ou dialogue borne (croix a la fin). Le corps
/// occupe toute la hauteur restante.
class _SurfaceLecture extends StatelessWidget {
  const _SurfaceLecture({
    required this.titre,
    required this.sousTitre,
    required this.libelleFermer,
    required this.pleinEcran,
    required this.actions,
    required this.child,
  });

  final String titre;
  final String? sousTitre;
  final String libelleFermer;
  final bool pleinEcran;
  final Widget? actions;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppMetriques metriques = AppMetriques.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final AppColorPair surface = pleinEcran
        ? palette.surfaceRaised
        : palette.surfaceOverlay;
    void fermer() => unawaited(Navigator.of(context).maybePop());

    final Widget entete = Row(
      children: <Widget>[
        if (pleinEcran) ...<Widget>[
          DisqueRetour(onPress: fermer, libelleSemantique: libelleFermer),
          Ecart.hMd,
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Semantics(
                header: true,
                child: TexteSansCoupure(
                  titre,
                  style: surface.applyTo(
                    textes.headlineSmall ?? const TextStyle(),
                  ),
                ),
              ),
              if (sousTitre != null) ...<Widget>[
                Ecart.vSm,
                Text(
                  sousTitre!,
                  style: palette.inkMuted.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (!pleinEcran) ...<Widget>[
          Ecart.hMd,
          Tooltip(
            message: libelleFermer,
            excludeFromSemantics: true,
            child: Pressable(
              onPress: fermer,
              libelleSemantique: libelleFermer,
              arrondiFocus: AppRadius.arrondiFull,
              child: ExcludeSemantics(
                child: SizedBox.square(
                  dimension: AppTouchTarget.standard,
                  child: Center(
                    child: IconTheme(
                      data: palette.inkMuted.asIconTheme(size: AppSpacing.xxl),
                      child: Icon(AppIcons.effacer.repos),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );

    final Widget colonne = Padding(
      padding: EdgeInsetsDirectional.all(
        pleinEcran ? metriques.marge : AppSpacing.xxl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          entete,
          Ecart.vLg,
          Expanded(child: child),
          if (actions != null) ...<Widget>[Ecart.vLg, actions!],
        ],
      ),
    );

    // Le voile ne ferme pas (`barrierDismissible: false`), ce qui desactive
    // aussi le `DismissIntent` de la route : Echap est donc rebranche ici,
    // sur la meme fermeture que la croix.
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) {
              fermer();
              return null;
            },
          ),
        },
        child: pleinEcran
            ? ColoredBox(
                color: surface.background,
                child: SafeArea(child: colonne),
              )
            : _decorer(palette, surface, colonne),
      ),
    );
  }

  Widget _decorer(AppPalette palette, AppColorPair surface, Widget colonne) {
    return DecoratedBox(
      decoration: AppElevation.avecFilet(
        surface: surface,
        filet: palette.borderHairline,
        ombre: palette.ombre,
        arrondi: AppRadius.arrondiLg,
        ombres: AppElevation.niveau3(palette.ombre),
      ),
      child: colonne,
    );
  }
}

/// Le panneau flottant de [AppBottomSheet.ouvrirAncre].
class _PanneauAncre extends StatelessWidget {
  const _PanneauAncre({
    required this.ancre,
    required this.largeur,
    required this.rtl,
    required this.child,
    this.cle,
  });

  final Rect ancre;
  final double largeur;
  final bool rtl;
  final Widget child;
  final Key? cle;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final Size ecran = MediaQuery.sizeOf(context);
    const double bord = AppSpacing.lg;
    final double l = largeur < ecran.width - 2 * bord
        ? largeur
        : ecran.width - 2 * bord;
    final double maxGauche = ecran.width - l - bord;
    final double voulue = rtl ? ancre.left : ancre.right - l;
    final double gauche = voulue < bord
        ? bord
        : (voulue > maxGauche ? maxGauche : voulue);
    final double haut = ancre.bottom + AppSpacing.sm;
    final double hauteurMax = ecran.height - haut - bord;
    return Stack(
      children: <Widget>[
        PositionedDirectional(
          start: rtl ? ecran.width - gauche - l : gauche,
          top: haut,
          width: l,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: hauteurMax < AppSpacing.respiration
                  ? AppSpacing.respiration
                  : hauteurMax,
            ),
            child: Material(
              key: cle,
              type: MaterialType.transparency,
              child: DecoratedBox(
                decoration: AppElevation.avecFilet(
                  surface: palette.surfaceRaised,
                  filet: palette.borderHairline,
                  ombre: palette.ombre,
                  arrondi: AppRadius.arrondiMd,
                  ombres: AppElevation.niveau3(palette.ombre),
                ),
                child: ClipRRect(
                  borderRadius: AppRadius.arrondiMd,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.lg,
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// FLUIDITE-2 : libere, quand la feuille quitte l'ecran, les objets que son
/// en-tete fixe et son corps se partagent (le controleur d'une recherche).
///
/// L'en-tete et le corps sont deux enfants distincts de la feuille : aucun des
/// deux ne peut posseder seul la saisie que l'autre lit. On enveloppe l'en-tete
/// de ce widget ; il vit exactement autant que la feuille (meme apres
/// l'animation de sortie, quand le resultat est deja rendu), et l'en-tete
/// garde son etat quand la surface change de forme ([AppBottomSheet] le tient
/// par une cle globale). Retirer un ecouteur d'un objet deja libere est
/// permis : le corps peut partir apres lui.
class LibererAvecLaFeuille extends StatefulWidget {
  /// Enveloppe [child] et liberera [objets] a son retrait.
  const LibererAvecLaFeuille({
    required this.objets,
    required this.child,
    super.key,
  });

  /// Les objets a liberer.
  final List<ChangeNotifier> objets;

  /// L'en-tete.
  final Widget child;

  @override
  State<LibererAvecLaFeuille> createState() => _LibererAvecLaFeuilleEtat();
}

class _LibererAvecLaFeuilleEtat extends State<LibererAvecLaFeuille> {
  @override
  void dispose() {
    for (final ChangeNotifier objet in widget.objets) {
      objet.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
