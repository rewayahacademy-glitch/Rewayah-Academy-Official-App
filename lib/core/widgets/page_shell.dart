import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show clampDouble, listEquals, precisionErrorTolerance;
import 'package:flutter/gestures.dart'
    show
        GestureBinding,
        PointerDeviceKind,
        PointerScrollEvent,
        PointerSignalEvent;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart' show HardwareKeyboard;

import '../accessibilite/mode_accessibilite.dart' show EffetsReduits;
import '../accessibilite/texte_sans_coupure.dart';
import '../fraicheur/relecture_page.dart';
import '../router/fil_ariane.dart';
import '../router/retour_bureau.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_defilement.dart';
import '../theme/app_elevation.dart';
import '../theme/app_gabarit.dart';
import '../theme/app_metriques.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import 'entete_page.dart';
import 'fil_ariane.dart';
import 'offline_banner.dart';

/// Hauteur disponible sous laquelle la tete d'une page defilante defile avec
/// le corps (vue tres basse, zoom 400 %) au lieu de rester fixe.
const double _hauteurTeteFixe = 360;

/// Hauteur de fenetre sous laquelle la tete d'une page defilante defile avec le
/// corps (L4-07) : sur un portable (1366 x 650, 768 de haut), 96 a 388 px de
/// tete figee mangeaient 15 a 60 % de la fenetre. Au-dela, la tete reste fixe.
/// Meme seuil que [EnteteCompact.hauteurSeuil]. Ni sur telephone (la tete y
/// defile deja a texte agrandi) ni sous le bandeau fige de la coquille
/// d'administration.
const double _hauteurVueBasse = EnteteCompact.hauteurSeuil;

/// Le gabarit de page du produit. **Tout ecran passe par lui.**
///
/// Ce qu'il tient, et qu'aucun ecran ne refait :
///
/// - le fond creme, qui vient du theme ;
/// - la **gouttiere du gabarit courant** : 16 sur mobile, 24 sur tablette, 32
/// sur desktop (contrat A). Aucun ecran ne compare une largeur a un nombre,
/// c'est `AppGabarit` qui le fait, en un seul endroit ;
/// - la **largeur bornee a 1200**, au dela de laquelle la colonne se centre. Un
/// ecran mobile etire sur 1400 pixels donne une colonne perdue au milieu d'un
/// desert ;
/// - le bandeau hors ligne, en tete et sans gouttiere, parce qu'un bandeau de
/// pleine largeur se lit comme un etat de l'application et non de la page ;
/// - l'**en-tete** : le titre, et, quand il y en a, le disque retour, un
/// sous-titre et les actions a droite. Les actions viennent de la page
/// ([actionsEntete]) et de la coquille du role ([ActionsEnteteCoquille] : la
/// cloche et la bascule de theme du tuteur) ;
/// - la zone d'action **collee en bas**, qui flotte au dessus du contenu et
/// porte donc le niveau 2 d'elevation.
///
/// Il ne porte volontairement **ni les etats de donnees ni la navigation** :
/// les premiers viennent de `Skeleton` et d'`EmptyState`, la seconde de
/// `NavShell`. Un gabarit qui saurait tout finirait par etre la seule chose que
/// personne n'ose modifier.
///
/// **Tete confiee** : quand la tete doit defiler (texte agrandi sur telephone,
/// vue tres basse) et que le corps, non defilant, contient une liste qui la
/// prend ([TetePageConfiee], un fil de discussion), la tete defile avec cette
/// liste : le premier ecran garde le champ du fil au lieu d'une tete qui
/// repousse le corps sous le pli.
///
/// **Zone sure** : le corps est en `SafeArea`, et c'est la coquille qui retire
/// de son `MediaQuery` l'encart deja consomme par sa barre ou sa colonne
/// (`NavShell`) : aucun encart n'est applique deux fois.
class PageShell extends StatelessWidget {
  /// Cree une page.
  const PageShell({
    required this.child,
    super.key,
    this.titre,
    this.sousTitre,
    this.ligneSousTitre,
    this.onRetour,
    this.actionsEntete = const <Widget>[],
    this.entete,
    this.enteteSecondaire,
    this.actions,
    this.actionsCollees = false,
    this.defilante = true,
    this.encartBasDansLeCorps = false,
    this.actionsCoquille = true,
    this.focusTitre,
    this.bandeauHorsLigne = const OfflineBanner(),
    this.mentionHorsLigne = false,
    this.fond,
    this.bordABord = false,
    this.teteAvecLaListe = false,
    this.listeBureau = false,
  });

  /// LISTES-3 (directeur, 01/11/2026 : « le contenu prend toute la page parce
  /// que la page est faite pour », `DECISION-LISTES-2026-10-23.md`
  /// §5 quater) : vrai, **au bureau**, la liste prend toute la largeur de la
  /// zone de contenu (les gouttieres restent) au lieu d'etre bornee a
  /// [AppPage.largeurMaxContenu]. A toutes les largeurs, elle n'a pas de
  /// retour vers l'Accueil : la barre laterale de la coquille (le tiroir au
  /// telephone) est la navigation. Opt-in, adopte liste par liste.
  final bool listeBureau;

  /// LISTES-2 (directeur, 30/10/2026 : « tout ce qui n'est pas important ne
  /// doit pas apparaitre en permanence a l'ecran ; l'en-tete ne reste pas fixe
  /// au-dessus d'une liste ») : vrai, la tete de la page **defile avec la
  /// liste**. Mode opt-in, adopte liste par liste (DESIGN-GOV §4 bis.8,
  /// `docs/current/DECISION-LISTES-2026-10-23.md` §5 ter).
  ///
  /// La tete est confiee a la liste du corps qui la prend
  /// (`DataCollection(prendTeteDePage: true)`, [TetePageConfiee]) et devient
  /// son premier element ; sans liste (chargement, vide, echec), elle defile
  /// avec le corps. Quand la page a un [entete] (la sous-navigation d'un
  /// domaine), il **remplace le grand titre** sur la rangee du retour et des
  /// actions : une seule rangee, jamais deux pour dire « Comptes ». Le titre
  /// reste annonce comme en-tete au lecteur d'ecran. Exige `defilante: false`.
  final bool teteAvecLaListe;

  /// Le bandeau hors ligne pose en tete de page, sans gouttiere. Par defaut
  /// ([OfflineBanner] sans message), il n'a aucune hauteur (directeur, 12/12/2026
  /// : « la barre du reseau coupe ne doit pas pousser le contenu ») ; la coupure
  /// se dit par l'avis bref, puis par l'icone du cercle Compte.
  final Widget bandeauHorsLigne;

  /// Vrai sur une page ou l'on doit savoir, tant qu'elle dure, que le reseau est
  /// coupe (Annonces, Notifications, Communaute, liste des messages) : « Vous etes
  /// hors ligne » se lit sous son titre la ou le cercle Compte ne le montre pas
  /// ([HorsLigneSousLeTitre]), sans rien pousser. Sans titre ecrit ([titre] nul,
  /// [teteAvecLaListe] avec un [entete]), rien.
  final bool mentionHorsLigne;

  /// Vrai quand la page autour de [context] dit la coupure sous son titre
  /// ([mentionHorsLigne]) : son contenu ne la redit pas.
  static bool titreDitLaCoupure(BuildContext context) {
    final PageShell? page = context.findAncestorWidgetOfExactType<PageShell>();
    return page != null &&
        page.mentionHorsLigne &&
        page.titre != null &&
        !page._rangeeUnique;
  }

  /// La sous-navigation tient lieu de titre, sur la rangee du retour et des
  /// actions ([teteAvecLaListe]).
  bool get _rangeeUnique => teteAvecLaListe && entete != null;

  /// Le fond plein de la page, quand ce n'est pas le fond creme du theme : la
  /// surface de marque de la connexion. Le fond seul : les textes et les
  /// composants poses dessus prennent leurs paires dans le theme de l'ecran
  /// (`AppTheme.depuis`). `null` : le fond du theme.
  final AppColorPair? fond;

  /// Vrai pour un corps qui va d'un bord a l'autre, sans gouttiere ni largeur
  /// bornee ni respiration au-dessus d'une page sans titre : deux volets
  /// pleins sur ordinateur (la connexion). Le corps pose alors lui-meme ses
  /// marges. Faux par defaut.
  final bool bordABord;

  /// Le focus du titre, pour qu'une page y ramene le lecteur (voir
  /// [EntetePage.focusTitre]).
  final FocusNode? focusTitre;

  /// Le corps de la page.
  final Widget child;

  /// Le titre d'ecran. **Ne se souhaite pas la bienvenue** : « Aujourd'hui »,
  /// pas « Bienvenue sur votre tableau de bord ».
  final String? titre;

  /// Une ligne sous le titre, en encre attenuee.
  final String? sousTitre;

  /// Une ligne composee sous le titre, a la place de [sousTitre] (voir
  /// [EntetePage.ligneSousTitre]).
  final Widget? ligneSousTitre;

  /// Le retour d'une page de niveau 2 ou d'une tache focalisee. Sans lui,
  /// aucun disque retour n'est rendu, sauf au telephone hors coquille
  /// (FIL-ARIANE : l'ecran d'avant, sinon l'accueil du role).
  final VoidCallback? onRetour;

  /// Les actions propres a la page, a droite du titre, **avant** celles de la
  /// coquille.
  final List<Widget> actionsEntete;

  /// Ce qui suit immediatement le titre et ne defile pas : un onglet, un
  /// selecteur d'enfant, une ligne de contexte.
  final Widget? entete;

  /// Ce qui suit l'[entete] (une ligne d'etat, des filtres) et reste fixe avec
  /// lui **tant que la place le permet**. Quand la tete entiere ne laisserait
  /// plus au corps une cible tactile (vue basse, bandeau d'alerte fige
  /// au-dessus de la page, Interface guidee), il defile avec le corps ; le
  /// titre, ses actions et l'[entete] (les onglets) restent fixes. Nul par
  /// defaut : toute la tete se comporte en un bloc.
  final Widget? enteteSecondaire;

  /// La zone d'action : l'action principale d'un ecran de saisie.
  ///
  /// Sur une page defilante, elle est **dans le fil de la page**, apres le
  /// contenu, et defile avec lui. Plus aucune barre collee en bas. Seule une
  /// page qui porte son propre defilement la garde sous le corps.
  final Widget? actions;

  /// Vrai : [actions] reste sous le corps, a l'ecran, meme sur une page
  /// defilante. Reserve a la barre d'une selection en cours
  /// (`DECISION-DEFILEMENT-2026-11-01.md`, regle 3) : posee apres le contenu,
  /// elle ne se voyait qu'au bout de la liste.
  final bool actionsCollees;

  /// Faux quand le corps gere son propre defilement, par exemple une liste
  /// paresseuse ou une grille de semaine defilante horizontalement.
  final bool defilante;

  /// Une page qui porte son propre defilement ([defilante] faux) laisse
  /// l'encart bas (la barre flottante de `NavShell`, la zone sure) a son corps,
  /// au lieu de s'arreter au-dessus : sa liste passe sous la barre et ajoute
  /// `MediaQuery.paddingOf(context).bottom` a sa fin ; un champ fixe en bas se
  /// pose au-dessus de la barre. A n'activer que si TOUT ce que le corps fait
  /// defiler, et tout ce qu'il fixe en bas, lit cet encart.
  final bool encartBasDansLeCorps;

  /// Le titre simple (sans retour, sous-titre ni action), pour les tests et
  /// les captures.
  static const Key titreSimpleKey = ValueKey<String>('page-shell-titre-simple');

  /// Le noyau de la tete (fil, titre, actions, onglets), pour mesurer sa
  /// hauteur.
  static const Key teteKey = ValueKey<String>('page-shell-tete');

  /// La zone d'action collee en bas.
  static const Key zoneActionKey = ValueKey<String>('page-shell-zone-action');

  /// Faux pour une tache focalisee (ajout de profil, admission par etapes) :
  /// ni cloche ni bascule de theme de la coquille, la page ne garde que ses
  /// propres [actionsEntete] (demande B-3 ; planche V6, la rangee d'etape est
  /// la premiere ligne). Voir `PageEtape`.
  final bool actionsCoquille;

  @override
  Widget build(BuildContext context) {
    final AppMetriques metriques = AppMetriques.of(context);
    final Gabarit gabarit = AppGabarit.de(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final List<Widget> deLaCoquille = <Widget>[
      if (actionsCoquille) ...ActionsEnteteCoquille.de(context),
    ];
    final List<Widget> actionsTete = <Widget>[
      ...actionsEntete,
      ...deLaCoquille,
    ];
    // Une liste de la coquille n'a pas de retour ; la barre laterale (au
    // telephone, le tiroir) est la navigation.
    final bool sansRetourDeCoquille = listeBureau;
    final VoidCallback? retourPose =
        onRetour ??
        (actionsCoquille && !sansRetourDeCoquille
            ? ActionsEnteteCoquille.retourDe(context)
            : null);
    // Le fil se calcule depuis l'arbre des routes du role ([ContexteFilAriane])
    // et la pile du routeur ; jamais ecrit page par page. Sur tablette et
    // ordinateur, au-dessus du titre de toute page de niveau 2 ou plus, sauf
    // quand la page pose deja le sien ([FilAriane] en [ligneSousTitre], la
    // fiche de l'eleve).
    final PlanFil? plan = ContexteFilAriane.de(context);
    final ({String chemin, String? precedent, bool peutRevenir})? position =
        plan == null ? null : positionDansLaPile(context);
    final List<SegmentFil> fil = plan == null || position == null
        ? const <SegmentFil>[]
        : filAriane(
            plan: plan,
            chemin: position.chemin,
            titre: titre,
            precedent: position.precedent,
          );
    final Widget? filPose =
        gabarit != Gabarit.mobile &&
            fil.isNotEmpty &&
            ligneSousTitre is! FilAriane
        ? FilAriane(key: FilAriane.cleFil, segments: fil)
        : null;
    // Au telephone, une page hors coquille (aucune barre basse pour en
    // sortir) garde toujours son disque retour : l'ecran d'avant, sinon
    // l'accueil du role. Une tache focalisee ([actionsCoquille] faux) et une
    // liste de la coquille ([listeBureau]) gardent leur regle.
    final VoidCallback? retour =
        retourPose ??
        (gabarit == Gabarit.mobile &&
                actionsCoquille &&
                !sansRetourDeCoquille &&
                plan != null &&
                position != null &&
                !NavigationDeCoquille.visibleAuDessus(context) &&
                (position.peutRevenir || fil.isNotEmpty)
            // Le retour commun (il recule dans l'historique du navigateur ; la
            // page fermee ne se rouvre pas) ; sans page d'avant, l'accueil du
            // role, comme avant.
            ? () => retourBureau(context, repli: plan.accueil.chemin)
            : null);
    final bool enteteRiche =
        retour != null ||
        sousTitre != null ||
        ligneSousTitre != null ||
        actionsTete.isNotEmpty;

    // La tete ne defile pas : le titre d'ecran, puis l'en-tete. C'est une zone
    // distincte de la zone defilante, au meme titre que la zone d'action collee
    // en bas.
    final bool sousBandeau = ActionsEnteteCoquille.sousBandeauDe(context);
    final bool compact = EnteteCompact.actif(context);
    final TextStyle styleTitreSimple =
        textes.headlineLarge ?? const TextStyle();
    final List<Widget> tete = <Widget>[
      if (_rangeeUnique) ...<Widget>[
        // La sous-navigation tient lieu de titre, sur la rangee du retour et
        // des actions de la coquille.
        if (filPose != null) ...<Widget>[Ecart.vSm, filPose] else if (gabarit ==
            Gabarit.mobile)
          Ecart.vSm
        else
          Ecart.vLg,
        // Le titre reste le point de retour du focus ([focusTitre]) : une
        // decision qui vide une file le lui rend.
        if (titre != null)
          titreFocalisable(
            focusTitre,
            Semantics(
              header: true,
              label: titre,
              child: const SizedBox.shrink(),
            ),
          ),
        // Texte agrandi ou Interface guidee sur telephone : la liste
        // deroulante n'aurait plus la place de son mot ; elle passe sous la
        // rangee du retour et des actions, jamais rognee.
        if (gabarit == Gabarit.mobile &&
            (metriques.estEnfant ||
                MediaQuery.textScalerOf(context).scale(1) > 1.3)) ...<Widget>[
          Row(
            children: <Widget>[
              if (retour != null) DisqueRetour(onPress: retour),
              const Spacer(),
              for (final Widget action in actionsTete) ...<Widget>[
                Ecart.hXs,
                action,
              ],
            ],
          ),
          Ecart.vSm,
          entete!,
        ] else
          Row(
            children: <Widget>[
              if (retour != null) ...<Widget>[
                DisqueRetour(onPress: retour),
                Ecart.hMd,
              ],
              Expanded(
                child: actionsEntete.isEmpty
                    ? entete!
                    : _EnteteEtActions(entete: entete!, actions: actionsEntete),
              ),
              for (final Widget action in deLaCoquille) ...<Widget>[
                Ecart.hXs,
                action,
              ],
            ],
          ),
        if (gabarit == Gabarit.mobile) Ecart.vSm else Ecart.vMd,
      ] else if (titre != null) ...<Widget>[
        // 48 au dessus d'un titre d'ecran, c'est le rythme de page. En mode
        // enfant, la marge de respiration prend le relais. Un en-tete a actions
        // (cloche, disque retour) porte deja sa cible de 48 : il ne prend que
        // 24. Le fil prend la marge au-dessus du titre (sa cible de 48 porte sa
        // respiration) ; la tete ne grandit presque pas.
        if (filPose != null) ...<Widget>[Ecart.vSm, filPose] else
          SizedBox(
            height: metriques.estEnfant && !sousBandeau
                ? AppSpacing.respiration
                : enteteRiche
                ? AppSpacing.xxl
                : AppSpacing.titreEcran,
          ),
        if (enteteRiche)
          EntetePage(
            titre: titre!,
            sousTitre: sousTitre,
            ligneSousTitre: ligneSousTitre,
            onRetour: retour,
            actions: actionsTete,
            focusTitre: focusTitre,
            mentionHorsLigne: mentionHorsLigne,
          )
        else ...<Widget>[
          // COUPE-MOTS-1 : un titre de page passe a la ligne entre ses mots,
          // jamais dans un mot (« Aujourd'hu / i » a 320 px, 200 %).
          // PAGESHELL-200-1e : a texte agrandi (ou vue basse), le titre
          // simple suit l'echelle compacte HIER-1 de `EntetePage`
          // ([EnteteCompact.echelleTitre]) : un palier au-dessus d'un titre
          // de section agrandi, jamais sous la taille du theme.
          titreFocalisable(
            focusTitre,
            MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: compact
                    ? EnteteCompact.echelleTitre(context, styleTitreSimple)
                    : MediaQuery.textScalerOf(context),
              ),
              child: TexteSansCoupure(
                titre!,
                key: PageShell.titreSimpleKey,
                style: styleTitreSimple,
                nomsComposesEntiers: compact,
              ),
            ),
          ),
          if (mentionHorsLigne) const HorsLigneSousLeTitre(),
        ],
        Ecart.vXxl,
      ] else if (enteteRiche) ...<Widget>[
        // Sans titre, la page garde son disque retour et les actions de la
        // coquille : une ligne, retour au debut, actions a la fin.
        if (filPose != null) ...<Widget>[Ecart.vSm, filPose] else Ecart.vLg,
        Row(
          children: <Widget>[
            if (retour != null) DisqueRetour(onPress: retour),
            const Spacer(),
            for (final Widget action in actionsTete) ...<Widget>[
              Ecart.hXs,
              action,
            ],
          ],
        ),
        Ecart.vLg,
      ] else if (filPose != null) ...<Widget>[
        Ecart.vSm,
        filPose,
        Ecart.vLg,
      ] else if (!bordABord)
        // Bord a bord, le corps pose lui-meme son haut : une bande de fond
        // au-dessus de ses volets les couperait du haut de l'ecran.
        Ecart.vXxl,
      if (entete != null && !_rangeeUnique) ...<Widget>[
        entete!,
        if (enteteSecondaire == null) Ecart.vXl else Ecart.vLg,
      ],
    ];
    // PAGESHELL-200-1e : la partie de la tete qui peut defiler avec le corps
    // quand la tete entiere ne tient pas (voir [enteteSecondaire]).
    final List<Widget> complement = <Widget>[
      if (enteteSecondaire != null) ...<Widget>[enteteSecondaire!, Ecart.vXl],
    ];

    // Un `Column` donne a ses enfants non flexibles une hauteur **non bornee**.
    // Envelopper le contenu de l'ecran pour lui ajouter une respiration de bas
    // de page cassait donc tout ecran qui gere son propre defilement avec un
    // `Expanded` : la mesure echouait, et en build release, ou les assertions
    // sont retirees, le corps disparaissait sans une ligne d'erreur ni un appel
    // reseau en echec. Cinq ecrans de production etaient dans ce cas
    // (`ADM-07`, `ADM-04`, `CTR-01`, le suivi eleve et `TUT-06`), et la dette
    // etait deja ecrite dans la fiche `TUT-00b` du catalogue sans avoir jamais
    // ete payee.
    //
    // En mode non defilant, le contenu devient l'enfant direct de l'`Expanded`
    // ci-dessous et recoit donc une hauteur bornee. La respiration n'a de sens
    // que dans le cas defilant, ou c'est le contenu qui pousse le bas de page.
    final bool collee = actions != null && (!defilante || actionsCollees);
    final Widget corps = defilante
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              child,
              // Les actions suivent le contenu, dans le fil de la page ; elles
              // defilent avec lui.
              if (actions != null && !collee) ...<Widget>[
                Ecart.vXl,
                // Meme pose que l'ancienne zone : centree, largeur lache (un
                // bouton garde la largeur de son contenu au bureau, B5).
                Align(
                  key: PageShell.zoneActionKey,
                  alignment: AlignmentDirectional.topCenter,
                  heightFactor: 1,
                  child: actions,
                ),
              ],
              // La respiration de bas de page : sans elle, le dernier element
              // colle au bord de l'ecran.
              Ecart.vSection,
              // La page defile jusqu'au bord de l'ecran, sous la barre
              // flottante de `NavShell` et la zone sure ; sa fin s'arrete
              // au-dessus d'elles.
              if (!collee)
                SizedBox(height: MediaQuery.paddingOf(context).bottom),
            ],
          )
        : child;

    // A texte agrandi (au-dela de 130 %), la tete (titre sur plusieurs lignes,
    // phrase d'introduction) peut prendre toute la hauteur d'un telephone et
    // ne laisser aucune place a la zone qui defile (MA15) : elle defile alors
    // avec le contenu. En taille normale, rien ne change.
    final bool teteDefile =
        defilante && MediaQuery.textScalerOf(context).scale(1) > 1.3;

    // Une page qui defile se tire vers le bas pour relire ses donnees. La
    // relecture est posee par l'application (`RelectureGenerale`) ; une page
    // montee seule (un test) ne se tire pas.
    final Future<void> Function()? relire = defilante
        ? RelecturePage.de(context)
        : null;

    // La coquille peint la place de sa barre du fond de cette page.
    FondDeCoquille.publier(
      context,
      fond?.background ?? Theme.of(context).scaffoldBackgroundColor,
    );
    final Widget page = Scaffold(
      backgroundColor: fond?.background,
      body: SafeArea(
        // Une page qui defile garde l'encart bas DANS son defilement (voir
        // `corps`) : son contenu passe sous la barre flottante au lieu de
        // s'arreter net au bord d'un rectangle.
        bottom: (collee || !defilante) && !encartBasDansLeCorps,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            bandeauHorsLigne,
            Expanded(
              child: _PlaceDePage(
                bordABord: bordABord,
                // AD-11 (1.4.10) : sur une vue tres basse (1280x1024 a
                // 400 %, soit 256 de haut), la tete fixe ne laisse plus de
                // place au corps et deborde ; la page defilante fait alors
                // defiler la tete avec le corps. Un corps non defilant (liste
                // paresseuse) y recoit la hauteur laissee sous la tete
                // (PAGESHELL-200-1), ou, si la tete en laisse moins de la
                // moitie, la hauteur de la vue : la tete defile, puis la
                // liste occupe tout l'ecran. Jamais moins que ce qu'il
                // signale lui manquer (`ColonneCorps`, `DefileurCorps`,
                // PAGESHELL-200-1b et 1c) ; une colonne a qui il manque de
                // la hauteur sous une tete fixe fait passer la page en
                // defilement global (PAGESHELL-200-1c).
                // Meme regle sur mobile a 200 % de texte : la tete (titre,
                // sous-titre, onglets) y prend presque toute la hauteur et
                // ne laissait au corps qu'une bande (390x844, 44 de
                // debordement, ligne de la file hors d'atteinte).
                // Le clavier virtuel ne compte pas dans ce seuil : il est
                // passager, et basculer la structure a son ouverture
                // remontait le corps (la revue et le motif de 02D, ouvert
                // dessus, a 320x640 avec un clavier de 300). Lu sur la vue :
                // le Scaffold de la coquille retire le clavier du MediaQuery
                // de son corps.
                // MA-RC B1 : une page defilante a texte agrandi (au-dela de
                // 130 %) fait aussi defiler sa tete, sur tout gabarit.
                // PAGESHELL-200-1e (decide par delegation le 09/10) : un
                // bandeau fige au-dessus de la page ne fait plus defiler la
                // tete. Sous lui, la vue « tres basse » se lit sur la fenetre
                // entiere et non sur la place qui reste sous le bandeau
                // (1440x500 : 358 sous le bandeau, fenetre de 500) ; c'est
                // [_Bascule] qui mesure la tete et ne la fait defiler que si
                // elle ne laisse plus au corps une cible tactile.
                child: TirerPourActualiser(
                  relire: relire,
                  child: _Bascule(
                    tirable: relire != null,
                    gouttiere: bordABord ? 0 : gabarit.gouttiere,
                    // LISTES-3 ([listeBureau]) : aucune largeur maximale.
                    largeurMax:
                        bordABord || (listeBureau && gabarit == Gabarit.desktop)
                        ? double.infinity
                        : AppPage.largeurMaxContenu,
                    // Sur une page defilante, la tete defile TOUJOURS avec le
                    // contenu. Les autres regles ne servent plus qu'aux pages
                    // qui portent leur propre defilement.
                    teteDefilante: (double hauteur) =>
                        defilante ||
                        teteAvecLaListe ||
                        teteDefile ||
                        (defilante &&
                            !sousBandeau &&
                            gabarit != Gabarit.mobile &&
                            MediaQuery.sizeOf(context).height <
                                _hauteurVueBasse) ||
                        (sousBandeau
                                ? MediaQuery.sizeOf(context).height
                                : hauteur +
                                      View.of(context).viewInsets.bottom /
                                          View.of(context).devicePixelRatio) <
                            _hauteurTeteFixe ||
                        (gabarit == Gabarit.mobile &&
                            MediaQuery.textScalerOf(context).scale(1) >= 2),
                    tete: tete,
                    complement: complement,
                    corps: corps,
                    defilante: defilante,
                  ),
                ),
              ),
            ),
            // Seules une page qui porte son propre defilement et la barre d'une
            // selection ([actionsCollees]) gardent leurs actions sous le corps.
            if (collee)
              _ZoneAction(gouttiere: gabarit.gouttiere, child: actions!),
          ],
        ),
      ),
    );
    // Le plafond du lancer, pour tout defilement de la page qui ne pose pas sa
    // propre limite (`AppDefilement.plafonner`).
    return AppDefilement.plafonner(context, child: page);
  }
}

/// L'[entete] d'une page de liste et les actions de la page, dans la place que
/// les actions de la coquille leur laissent.
///
/// Une action ne depasse jamais cette place : une `RangeeFiltres` posee la range
/// donc sous « Plus » ce qui ne tient pas. Sans cette borne, les cinq menus des
/// eleves poussaient la bascule du theme, les messages et la cloche hors de
/// l'ecran (55 points a 1200, 89 a 1280 avec « Absences repetees » retenu).
class _EnteteEtActions extends StatelessWidget {
  const _EnteteEtActions({required this.entete, required this.actions});

  final Widget entete;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext _, BoxConstraints place) => Row(
      children: <Widget>[
        Expanded(child: entete),
        for (final Widget action in actions) ...<Widget>[
          Ecart.hXs,
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.max(0, place.maxWidth - AppSpacing.xs),
            ),
            child: action,
          ),
        ],
      ],
    ),
  );
}

/// R3 puis PE-D12 : le geste « tirer pour actualiser » de toute page qui
/// defile, pose une fois ici et jamais par un ecran.
///
/// - **Au doigt seulement** (et au stylet) : sur ordinateur, ni la souris, ni
/// le pave tactile, ni le clavier ne declenchent rien ; la page s'y comporte
/// comme avant.
/// - **Aux couleurs de la marque** : l'anneau prend l'encre d'accent (violet en
/// clair, lavande en sombre, jamais le violet sur un fond sombre) sur le disque
/// des surfaces elevees.
/// - **Une attente qui se voit** : l'anneau reste au moins
/// [AppMouvement.reussiteMaintien] apres la relecture, qui rend la main tout de
/// suite (les lectures se relisent ensuite, en gardant leurs donnees affichees)
/// ; sans ce maintien, il disparaissait avant d'avoir ete vu.
/// - **« Reduire les effets »** (reglage du compte ou du systeme) : aucun
/// anneau qui tourne ; un anneau fixe dit l'attente, au meme endroit, le temps
/// de la relecture (le mouvement reduit ne supprime pas l'information).
///
/// [relire] nul (une page montee seule, une page qui porte son propre
/// defilement) : [child] est rendu tel quel.
class TirerPourActualiser extends StatefulWidget {
  /// Pose le geste autour de [child].
  const TirerPourActualiser({
    required this.relire,
    required this.child,
    super.key,
  });

  /// La relecture, ou `null` : aucun geste.
  final Future<void> Function()? relire;

  /// Le contenu qui defile.
  final Widget child;

  /// La cle de l'anneau fixe des effets reduits (tests).
  static const Key anneauFixeKey = ValueKey<String>('tirer-anneau-fixe');

  /// Vrai pour un appareil qui tire au doigt (le doigt, le stylet).
  static bool appareilTactile(PointerDeviceKind? appareil) =>
      appareil == PointerDeviceKind.touch ||
      appareil == PointerDeviceKind.stylus ||
      appareil == PointerDeviceKind.invertedStylus;

  @override
  State<TirerPourActualiser> createState() => _TirerPourActualiserEtat();
}

class _TirerPourActualiserEtat extends State<TirerPourActualiser> {
  /// Le dernier geste de defilement vient-il d'un doigt ?
  bool _auDoigt = false;

  /// Une relecture est en cours (l'anneau fixe des effets reduits).
  bool _enCours = false;

  /// Le geste ne s'arme qu'au doigt : chaque debut de glissement dit d'ou il
  /// vient, et tout ce qui suit en depend.
  bool _accepte(ScrollNotification avis) {
    if (avis is ScrollStartNotification) {
      _auDoigt = TirerPourActualiser.appareilTactile(avis.dragDetails?.kind);
    }
    return _auDoigt && defaultScrollNotificationPredicate(avis);
  }

  Future<void> _actualiser() async {
    final Future<void> Function()? relire = widget.relire;
    if (relire == null) return;
    setState(() => _enCours = true);
    try {
      await Future.wait(<Future<void>>[
        relire(),
        Future<void>.delayed(AppMouvement.reussiteMaintien),
      ]);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.relire == null) return widget.child;
    final AppPalette palette = AppPalette.of(context);
    final Color encre = palette.inkAccent.asBorderSide().color;
    final Color disque = palette.surfaceRaised.background;
    final bool reduits =
        AppMouvement.mouvementReduit(context) || EffetsReduits.de(context);
    if (!reduits) {
      return RefreshIndicator(
        onRefresh: _actualiser,
        notificationPredicate: _accepte,
        color: encre,
        backgroundColor: disque,
        child: widget.child,
      );
    }
    return Stack(
      children: <Widget>[
        RefreshIndicator.noSpinner(
          onRefresh: _actualiser,
          notificationPredicate: _accepte,
          child: widget.child,
        ),
        if (_enCours)
          PositionedDirectional(
            top: AppSpacing.section,
            start: 0,
            end: 0,
            child: Center(
              child: Semantics(
                liveRegion: true,
                label: MaterialLocalizations.of(context)
                    .refreshIndicatorSemanticLabel,
                child: DecoratedBox(
                  key: TirerPourActualiser.anneauFixeKey,
                  decoration: BoxDecoration(
                    color: disque,
                    shape: BoxShape.circle,
                    boxShadow: AppElevation.niveau1(palette.ombre),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: SizedBox.square(
                      dimension: AppSpacing.xxl,
                      // Un anneau aux trois quarts, immobile : une valeur
                      // donnee ne lance aucune animation.
                      child: CircularProgressIndicator(
                        value: 0.75,
                        color: encre,
                        backgroundColor: disque,
                      ),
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

/// Les actions d'en-tete qu'une **coquille de role** pose sur chacune de ses
/// pages : la cloche des notifications, et, a partir de la tablette, la
/// bascule clair / sombre (manifeste visuel Tuteur V1 section 4.2).
///
/// Posee par la coquille au-dessus de ses branches, lue par [PageShell] :
/// aucun ecran n'a a savoir qu'elles existent, et un role sans cloche n'en
/// recoit aucune. Hors de toute coquille, la liste est vide.
class ActionsEnteteCoquille extends InheritedWidget {
  /// Pose les actions pour tout le sous-arbre.
  const ActionsEnteteCoquille({
    required this.actions,
    required super.child,
    super.key,
    this.onRetour,
    this.sousBandeau = false,
  });

  /// Les actions, dans l'ordre de lecture (la cloche en dernier).
  final List<Widget> actions;

  /// Vrai quand la coquille pose, au-dessus de chacune de ses pages et hors de
  /// leur zone qui defile, un bandeau fige : l'alerte urgente de la direction.
  /// La page ne le rend pas ; elle en tient compte : sa tete reste fixe sous
  /// lui tant qu'elle laisse au corps une cible tactile (sinon son
  /// [PageShell.enteteSecondaire], puis toute la tete, defilent), la vue « tres
  /// basse » se lit sur la fenetre entiere, et l'Interface guidee n'y ajoute
  /// pas sa respiration de haut d'ecran.
  final bool sousBandeau;

  /// Le retour que la coquille pose sur chacune de ses pages quand la page
  /// n'en donne pas (l'admin : retour vers l'Accueil, spec section 26 ter).
  /// Nul par defaut : le tuteur n'en pose aucun.
  final VoidCallback? onRetour;

  /// Les actions posees au-dessus de [context], ou une liste vide.
  static List<Widget> de(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<ActionsEnteteCoquille>()
          ?.actions ??
      const <Widget>[];

  /// Le retour pose au-dessus de [context], ou nul.
  static VoidCallback? retourDe(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ActionsEnteteCoquille>()
      ?.onRetour;

  /// Vrai quand un bandeau fige est pose au-dessus de la page de [context].
  static bool sousBandeauDe(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<ActionsEnteteCoquille>()
          ?.sousBandeau ??
      false;

  @override
  bool updateShouldNotify(ActionsEnteteCoquille ancien) =>
      !listEquals(actions, ancien.actions) ||
      onRetour != ancien.onRetour ||
      sousBandeau != ancien.sousBandeau;
}

/// Pose par une coquille qui montre sa navigation (barre basse, rail, barre
/// laterale, menu de la direction) : la page a deja une sortie visible.
/// `PageShell` n'ajoute alors pas, au telephone, le disque retour de repli.
class NavigationDeCoquille extends InheritedWidget {
  /// Marque le sous-arbre.
  const NavigationDeCoquille({required super.child, super.key});

  /// Vrai quand une coquille montre sa navigation au-dessus de [context].
  static bool visibleAuDessus(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NavigationDeCoquille>() !=
      null;

  @override
  bool updateShouldNotify(NavigationDeCoquille ancien) => false;
}

/// Le fond de la page affichee dans une coquille a barre flottante (`NavShell`
/// sur telephone) : la page le publie, la coquille en peint la place reservee a
/// sa barre.
class FondDeCoquille extends InheritedWidget {
  /// Pose le canal du fond.
  const FondDeCoquille({required this.fond, required super.child, super.key});

  /// Le fond publie par la page affichee.
  final ValueNotifier<Color?> fond;

  /// Publie [couleur] comme fond de la page de [context], apres l'image en
  /// cours ; sans coquille au-dessus, rien.
  static void publier(BuildContext context, Color couleur) {
    final ValueNotifier<Color?>? canal = context
        .getInheritedWidgetOfExactType<FondDeCoquille>()
        ?.fond;
    if (canal == null || canal.value == couleur) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      canal.value = couleur;
    });
  }

  @override
  bool updateShouldNotify(FondDeCoquille ancien) => ancien.fond != fond;
}

/// La bascule entre la tete fixe (`Column(tete, Expanded(corps))`) et le
/// defilement global (`SingleChildScrollView(Column(tete, corps))`).
///
///
/// AD-RC M4 : la tete et le corps changent de parent a chaque bascule
/// (rotation, redimensionnement, texte a 200 %). Sans cle, leur etat local
/// (saisie, focus, position d'une liste) etait recree. Chacun porte donc une
/// `GlobalKey` tenue par ce `State` : Flutter deplace le sous-arbre au lieu de
/// le reconstruire. Une seule branche est rendue a la fois, chaque cle n'est
/// donc jamais a deux endroits de l'arbre.
class _Bascule extends StatefulWidget {
  const _Bascule({
    required this.tirable,
    required this.gouttiere,
    required this.largeurMax,
    required this.teteDefilante,
    required this.tete,
    required this.corps,
    required this.defilante,
    required this.complement,
  });

  /// Vrai quand, pour la hauteur disponible, la tete doit defiler avec le
  /// corps.
  final bool Function(double hauteur) teteDefilante;

  /// Le noyau de la tete : titre, actions, [PageShell.entete].
  final List<Widget> tete;

  /// PAGESHELL-200-1e : la partie de la tete qui defile avec le corps quand
  /// la tete entiere ne tient pas ([PageShell.enteteSecondaire]) ; vide
  /// sans elle.
  final List<Widget> complement;
  final Widget corps;
  final bool defilante;

  /// La page se tire pour rafraichir ; son defilement accepte le geste meme
  /// quand le contenu tient dans l'ecran.
  final bool tirable;

  /// La gouttiere du gabarit, posee autour de la tete et du corps, a
  /// l'interieur du defilement ; la zone qui defile va d'un bord a l'autre et
  /// ne coupe plus ce qui deborde d'une carte dans la gouttiere. 0 pour une
  /// page bord a bord.
  final double gouttiere;

  /// La largeur du contenu, gouttieres comprises ; au-dela, il est centre et
  /// ses marges grandissent. La zone qui defile, elle, garde toute la largeur
  /// de la page : sa barre de defilement est au bord de la fenetre, et la
  /// molette defile aussi au-dessus des marges.
  final double largeurMax;

  @override
  State<_Bascule> createState() => _BasculeState();
}

class _BasculeState extends State<_Bascule> {
  final GlobalKey _cleTete = GlobalKey(debugLabel: 'PageShell.tete');
  final GlobalKey _cleComplement = GlobalKey(
    debugLabel: 'PageShell.complement',
  );
  final GlobalKey _cleCorps = GlobalKey(debugLabel: 'PageShell.corps');
  final RelaisTetePage _relais = RelaisTetePage._();
  bool _reconstructionPrevue = false;

  /// Un preneur arrive ou part pendant une construction : la bascule se
  /// reconstruit a l'image suivante, jamais pendant la construction en
  /// cours.
  void _auChangementDePreneur() {
    if (_reconstructionPrevue) return;
    _reconstructionPrevue = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _reconstructionPrevue = false;
        if (mounted) setState(() {});
      })
      ..ensureVisualUpdate();
  }

  /// Ce que les `ColonneCorps` du corps signalent leur manquer.
  final _ManqueCorps _manque = _ManqueCorps();

  /// Vrai quand le corps ne tient pas sous la tete fixe : la page passe en
  /// defilement global, la tete defile et le corps recoit la hauteur qui lui
  /// manque. Un corps qui tient de nouveau sous la tete fixe (un etat de
  /// reconnexion qui se referme, la salle remplacee par le resultat de la
  /// visite, le clavier referme) en reprend d'abord la geometrie dans la meme
  /// image : le corps recoit `vue - tete` et la page ne defile plus
  /// ([_RenduTeteEtCorps.performLayout]). D'ici la, elle garde sa forme quand la
  /// vue change : repasser par la tete fixe a chaque vue la ramenait a son
  /// debut, et le clavier referme laissait le champ sous l'ecran.
  bool _forcee = false;

  /// La meme dans toutes les branches : il y recoit la meme largeur et une
  /// hauteur libre.
  double? _hauteurNoyau;

  /// La hauteur du complement a sa derniere mise en page (0 sans lui).
  double _hauteurComplement = 0;

  /// La hauteur et la largeur de la vue du dernier rendu.
  double _hauteurVue = 0;
  double _largeurVue = 0;

  /// La hauteur du clavier au dernier rendu.
  double _clavier = 0;

  /// Le mode mesure ([_modeMesure]) du dernier rendu.
  _Mode _modeAuRendu = _Mode.teteFixe;

  /// Vrai quand une reevaluation est deja demandee pour cette image.
  bool _reevaluationDemandee = false;

  /// Le debut du report en cours du retour a la tete fixe.
  Duration? _debutReport;

  /// PAGESHELL-200-1e : ce que la mesure de la tete permet dans une vue de
  /// [hauteur], hors des regles de [_Bascule.teteDefilante].
  ///
  /// La tete reste fixe tant qu'elle laisse au corps au moins une cible
  /// tactile, sous le bandeau d'alerte fige comme ailleurs. Sinon, le noyau
  /// (titre, actions, onglets) reste fixe s'il laisse lui-meme une cible
  /// tactile, et le complement defile avec le corps (le Journal : bandeau de
  /// la chaine et filtres). Sinon, toute la tete defile (une tete plus haute
  /// que la vue debordait : Journal en Interface guidee a 390x684, 22 de
  /// debordement en bas).
  ///
  /// Decide par delegation le 09/10 : la tete n'est jamais rendue mobile par
  /// la seule presence du bandeau ; elle ne defile que lorsqu'elle ne peut
  /// physiquement plus rester fixe, ou par les regles de texte agrandi
  /// (200 % sur telephone, PAGESHELL-200-1d ; 130 % sur une page
  /// defilante, MA-RC B1).
  _Mode _modeMesure(double hauteur) {
    final double? noyau = _hauteurNoyau;
    if (noyau == null || !hauteur.isFinite) {
      return _Mode.teteFixe;
    }
    final double limite =
        hauteur - AppTouchTarget.standard + _ManqueCorps.tolerance;
    if (noyau + _hauteurComplement <= limite) {
      return _Mode.teteFixe;
    }
    if (widget.complement.isNotEmpty && noyau <= limite) {
      return _Mode.noyauFixe;
    }
    return _Mode.defilementGlobal;
  }

  /// Une partie de la tete vient d'etre mise en page : si le mode mesure du
  /// dernier rendu n'est plus le bon, la bascule est reevaluee a la fin de
  /// l'image (la tete et le corps ne changent pas de parent pendant une
  /// mise en page).
  void _surMesure() {
    if (_reevaluationDemandee || _modeMesure(_hauteurVue) == _modeAuRendu) {
      return;
    }
    _reevaluationDemandee = true;
    SchedulerBinding.instance.addPostFrameCallback((Duration _) {
      _reevaluationDemandee = false;
      if (mounted && _modeMesure(_hauteurVue) != _modeAuRendu) {
        setState(() {});
      }
    });
  }

  void _surHauteurNoyau(double hauteur) {
    _hauteurNoyau = hauteur;
    _surMesure();
  }

  void _surHauteurComplement(double hauteur) {
    _hauteurComplement = hauteur;
    _surMesure();
  }

  @override
  void initState() {
    super.initState();
    _relais._auChangement = _auChangementDePreneur;
    _manque
      ..surManqueTeteFixe = _forcerDefilement
      ..surTientTeteFixe = _revenirTeteFixe;
  }

  /// Tant qu'une animation tourne (une boite de dialogue qui se referme, une
  /// transition de page), la bascule attend la fin de l'image suivante :
  /// deplacer la tete et le corps (cles globales) pendant la fermeture d'une
  /// boite de dialogue casse l'arbre semantique de Flutter. D'ici la, la page
  /// garde la geometrie de la tete fixe.
  ///
  /// Une animation qui tourne sans fin (une pulsation, un indicateur
  /// indetermine) le prolongeait indefiniment ; la bascule se fait au plus tard
  /// [AppMouvement.plafond] apres la premiere demande, le plafond de toute
  /// animation du produit (une boite de dialogue s'est refermee bien avant).
  void _revenirTeteFixe() {
    if (!mounted || !_forcee) {
      _debutReport = null;
      return;
    }
    if (!_manque.tient || _manque.valeur() > _ManqueCorps.tolerance) {
      // Le corps n'y tient plus depuis (le clavier s'est rouvert), ou une
      // source remise en page apres la verification (deplacee avec le corps)
      // dit qu'il lui manque encore de la hauteur.
      _debutReport = null;
      return;
    }
    final SchedulerBinding planificateur = SchedulerBinding.instance;
    if (planificateur.transientCallbackCount > 0) {
      final Duration maintenant = planificateur.currentFrameTimeStamp;
      final Duration debut = _debutReport ??= maintenant;
      if (maintenant - debut < AppMouvement.plafond) {
        // Aucune image demandee ici : les animations en cours en produisent.
        planificateur.addPostFrameCallback((Duration _) => _revenirTeteFixe());
        return;
      }
    }
    _debutReport = null;
    setState(() => _forcee = false);
  }

  void _forcerDefilement() {
    if (!mounted || widget.defilante || _forcee) return;
    setState(() => _forcee = true);
  }

  static const int _imagesAuMoins = 4;

  /// Les images du suivi du champ, et l'heure de la premiere.
  int _imagesSuivies = 0;
  Duration _debutSuivi = Duration.zero;

  /// Vrai quand la fin de l'image montrera le champ.
  bool _suiviDemande = false;

  /// Vrai quand le clavier a lance le suivi.
  bool _suiviDuClavier = false;

  /// Le champ de cette page ou l'on ecrit, ou `null`. Un champ retire de l'ecran
  /// a cette image n'y a plus de place.
  EditableTextState? _champEnSaisie() {
    final BuildContext? lieu = FocusManager.instance.primaryFocus?.context;
    if (lieu is! Element || !(lieu.renderObject?.attached ?? false)) {
      return null;
    }
    final EditableTextState? champ = lieu
        .findAncestorStateOfType<EditableTextState>();
    return champ != null &&
            champ.textEditingValue.selection.isValid &&
            champ.context.findAncestorStateOfType<_BasculeState>() == this
        ? champ
        : null;
  }

  /// La ligne ou l'on ecrit, dans [champ].
  static Rect _ligneEcrite(EditableTextState champ) => champ.renderEditable
      .getLocalRectForCaret(champ.textEditingValue.selection.extent);

  /// Vrai quand la derniere image montrait la ligne ou l'on ecrit, autant que la
  /// page a de hauteur. Se lit avant la mise en page de la suivante.
  bool _champVisible() {
    final EditableTextState? champ = _champEnSaisie();
    if (champ == null) return false;
    final RenderEditable rendu = champ.renderEditable;
    final Rect ligne = _ligneEcrite(champ);
    final RenderObject? page = context.findRenderObject();
    for (
      RenderObject? vue = rendu.parent;
      vue != null && vue != page;
      vue = vue.parent
    ) {
      if (vue is! RenderAbstractViewport) continue;
      final double hauteur = vue.paintBounds.height;
      final Rect place = MatrixUtils.transformRect(
        rendu.getTransformTo(vue),
        ligne,
      );
      final double vu =
          math.min(place.bottom, hauteur) - math.max(place.top, 0);
      // `!` et non `<` : une liste qui garde le champ sans le montrer n'en
      // donne pas la place (NaN).
      if (!(vu >= math.min(ligne.height, hauteur) - precisionErrorTolerance)) {
        return false;
      }
    }
    return true;
  }

  /// Le clavier s'ouvre, ou la page change de place sous le champ (un bandeau
  /// arrive, l'appareil tourne). Au clavier, Flutter montre une fois le champ ou
  /// l'on ecrit ; mais, sur un telephone couche, la page change encore de forme
  /// aux images suivantes (sa tete se met a defiler, son corps recoit ce qui lui
  /// manque, la liste revient a sa fin) et le laissait sous le clavier. Il se
  /// montre donc jusqu'a ce qu'elle soit posee : [_imagesAuMoins], car un
  /// appareil lent peut mettre longtemps a rendre la premiere, et
  /// [AppMouvement.plafond] au [clavier], qui monte. Ensuite, et des que le
  /// doigt fait defiler, la page ne bouge plus que sous lui.
  void _suivreLeChamp({required bool clavier}) {
    _imagesSuivies = 0;
    _suiviDuClavier = clavier || _suiviDemande && _suiviDuClavier;
    if (_suiviDemande) return;
    _suiviDemande = true;
    SchedulerBinding.instance.addPostFrameCallback(_montrerLeChamp);
  }

  void _montrerLeChamp(Duration image) {
    _suiviDemande = false;
    if (_imagesSuivies == 0) _debutSuivi = image;
    _imagesSuivies++;
    if (!mounted ||
        _imagesSuivies > _imagesAuMoins &&
            (!_suiviDuClavier || image - _debutSuivi > AppMouvement.plafond)) {
      return;
    }
    final EditableTextState? champ = _champEnSaisie();
    if (champ == null) return;
    double place = _hauteurVue;
    // Une liste laissee au-dela de sa fin y revient d'un coup : en y glissant,
    // elle emportait le champ sous le clavier.
    for (
      ScrollableState? zone = Scrollable.maybeOf(champ.context);
      zone != null;
      zone = Scrollable.maybeOf(zone.context)
    ) {
      final ScrollPosition position = zone.position;
      if (position.userScrollDirection != ScrollDirection.idle) return;
      if (position.axis == Axis.vertical && position.hasViewportDimension) {
        place = math.min(place, position.viewportDimension);
      }
      if (position.hasContentDimensions && position.outOfRange) {
        position.jumpTo(
          clampDouble(
            position.pixels,
            position.minScrollExtent,
            position.maxScrollExtent,
          ),
        );
      }
    }
    final Rect ligne = _ligneEcrite(champ);
    // Deja a l'ecran, avec son air : rien ne bouge. Une page plus basse que la
    // ligne et son air (telephone couche, sous un bandeau) montre la ligne
    // entiere, avec l'air qui reste.
    final EdgeInsets air = champ.widget.scrollPadding;
    final double reste = math.max(0, (place - ligne.height) / 2);
    champ.renderEditable.showOnScreen(
      rect: air
          .copyWith(
            top: math.min(air.top, reste),
            bottom: math.min(air.bottom, reste),
          )
          .inflateRect(ligne),
    );
    _suiviDemande = true;
    SchedulerBinding.instance.addPostFrameCallback(_montrerLeChamp);
    // Une page posee ne rend plus d'image : le suivi attendait la suivante, et
    // ramenait au champ la page que la molette faisait defiler.
    if (_imagesSuivies <= _imagesAuMoins) {
      SchedulerBinding.instance.scheduleFrame();
    }
  }

  /// AD-M4-DEFIL : le defileur d'une page defilante, recree a chaque bascule
  /// avec la position de l'ancien. Le meme decalage garde le meme contenu
  /// sous la tete dans les deux branches : en tete fixe, le haut du corps
  /// visible est a l'offset du corps ; en defilement global, le corps est
  /// pose sous la tete et defile du meme offset.
  ScrollController? _defileur;

  /// La branche du dernier rendu : nul avant le premier.
  _Mode? _modePrecedent;

  ScrollController _defileurPour(_Mode mode) {
    final ScrollController? ancien = _defileur;
    if (ancien != null && _modePrecedent == mode) {
      return ancien;
    }
    final double offset = ancien != null && ancien.hasClients
        ? ancien.offset
        : ancien?.initialScrollOffset ?? 0;
    _modePrecedent = mode;
    if (ancien != null) {
      // L'ancien defileur reste attache jusqu'a la fin de cette image.
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        ancien.dispose();
      });
    }
    return _defileur = ScrollController(initialScrollOffset: offset);
  }

  @override
  void dispose() {
    // Un preneur peut se retirer apres cette page (meme demontage) : le
    // relais ne rappelle plus personne.
    _relais._auChangement = null;
    _manque
      ..surManqueTeteFixe = null
      ..surTientTeteFixe = null;
    _defileur?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // La tete garde sa mise en page d'avant : une colonne etiree de hauteur
    // minimale rend ses enfants comme s'ils etaient ceux de la colonne
    // exterieure.
    final Widget noyau = KeyedSubtree(
      key: _cleTete,
      child: _MesureTete(
        surHauteur: _surHauteurNoyau,
        child: Column(
          key: PageShell.teteKey,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: widget.tete,
        ),
      ),
    );
    final Widget? complement = widget.complement.isEmpty
        ? null
        : KeyedSubtree(
            key: _cleComplement,
            child: _MesureTete(
              surHauteur: _surHauteurComplement,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: widget.complement,
              ),
            ),
          );
    if (complement == null) {
      _hauteurComplement = 0;
    }
    // La tete entiere : le noyau, puis le complement.
    final Widget tete = complement == null
        ? noyau
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[noyau, complement],
          );
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints contraintes) {
        final double marge =
            widget.gouttiere +
            math.max(0, (contraintes.maxWidth - widget.largeurMax) / 2);
        // Directionnel : en arabe, la gouttiere de debut est a droite.
        Widget avecGouttiere(Widget enfant) => marge == 0
            ? enfant
            : Padding(
                padding: EdgeInsetsDirectional.symmetric(horizontal: marge),
                child: enfant,
              );
        // [seul] : rien d'autre que le corps ne defile dans la page.
        Widget corpsAvec({bool confiee = false, bool seul = false}) {
          final Widget corps = avecGouttiere(
            KeyedSubtree(
              key: _cleCorps,
              child: _PorteeManque(
                manque: _manque,
                child: TetePageConfiee._(
                  relais: _relais,
                  titulaire: _relais.titulaire,
                  tete: confiee ? tete : null,
                  child: widget.corps,
                ),
              ),
            ),
          );
          return seul && !AppDefilement.tactile
              ? _BarreDePage(
                  // Une liste plus etroite est dans une colonne de la page.
                  largeurMin: contraintes.maxWidth - 2 * marge - AppSpacing.lg,
                  child: corps,
                )
              : corps;
        }

        // Le clavier mene au champ. Un bandeau ou une rotation l'y laissent s'il
        // se voyait ; la page qu'on lit plus loin ne bouge pas.
        final double clavier = View.of(context).viewInsets.bottom;
        final bool moinsHaute = contraintes.maxHeight < _hauteurVue;
        final bool ouvert = moinsHaute && clavier > _clavier;
        if (ouvert ||
            (moinsHaute || contraintes.maxWidth != _largeurVue) &&
                _champVisible()) {
          _suivreLeChamp(clavier: ouvert);
        }
        _hauteurVue = contraintes.maxHeight;
        _largeurVue = contraintes.maxWidth;
        _clavier = clavier;
        final _Mode mesure = _modeMesure(contraintes.maxHeight);
        _modeAuRendu = mesure;
        final bool teteDefilante =
            widget.teteDefilante(contraintes.maxHeight) ||
            mesure == _Mode.defilementGlobal;
        final bool forcee = _forcee && !widget.defilante;
        // Force seulement : une page dont la tete defile de toute facon
        // garde la regle de `_hauteurCorps`.
        _manque.forcee = forcee && !teteDefilante;
        if (teteDefilante && !widget.defilante && _relais.pris) {
          return corpsAvec(confiee: true, seul: true);
        }
        final _Mode mode = teteDefilante || forcee
            ? _Mode.defilementGlobal
            : mesure;
        final ScrollController? defileur = widget.defilante
            ? _defileurPour(mode)
            : null;

        // La tete [enTete] puis le corps, dans une zone de [hauteur] qui
        // defile.
        Widget defilement(Widget enTete, double hauteur) =>
            SingleChildScrollView(
              // Un corps non defilant (liste paresseuse) garde le defileur
              // principal de la page dans les deux branches : sur mobile,
              // sa liste reste attachee au meme controleur et garde sa
              // position.
              controller: defileur,
              primary: widget.defilante ? null : false,
              physics: widget.tirable
                  ? const AlwaysScrollableScrollPhysics()
                  : null,
              // Le contenu qui defile a sa propre couche. Sans elle, chaque
              // image du defilement repeignait toute la page
              // (`SingleChildScrollView` ne la pose pas, a la difference d'une
              // liste) ; avec elle, la page deja peinte se deplace.
              child: widget.defilante
                  ? RepaintBoundary(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[avecGouttiere(enTete), corpsAvec()],
                      ),
                    )
                  // Le corps non defilant recoit la hauteur reellement
                  // disponible sous la tete, pas toute celle de la vue. Sinon
                  // il depassait de la hauteur de la tete et son bas (la barre
                  // de la salle d'observation a 200 % sur telephone) passait
                  // sous la zone sure au premier affichage.
                  : _TeteEtCorps(
                      hauteurVue: hauteur,
                      manque: _manque,
                      children: <Widget>[avecGouttiere(enTete), corpsAvec()],
                    ),
            );

        return switch (mode) {
          _Mode.defilementGlobal => defilement(tete, contraintes.maxHeight),
          _Mode.noyauFixe => _TeteFixe(
            children: <Widget>[
              avecGouttiere(noyau),
              LayoutBuilder(
                builder: (BuildContext _, BoxConstraints reste) =>
                    defilement(complement!, reste.maxHeight),
              ),
            ],
          ),
          // Comme `Column(tete, Expanded(corps))`, sans le debordement de
          // l'image ou la tete s'avere trop haute (la bascule change alors de
          // mode a la fin de l'image).
          _Mode.teteFixe => _TeteFixe(
            children: <Widget>[
              avecGouttiere(tete),
              if (widget.defilante)
                SingleChildScrollView(
                  controller: defileur,
                  physics: widget.tirable
                      ? const AlwaysScrollableScrollPhysics()
                      : null,
                  // Le corps qui defile a sa propre couche (voir plus haut).
                  child: RepaintBoundary(child: corpsAvec()),
                )
              else
                corpsAvec(seul: true),
            ],
          ),
        };
      },
    );
  }
}

/// Les trois geometries de [_Bascule].
enum _Mode {
  /// Toute la tete fixe, le corps dessous.
  teteFixe,

  /// Le noyau fixe (titre, actions, onglets) ; le complement de la tete
  /// defile avec le corps.
  noyauFixe,

  /// Toute la tete defile avec le corps.
  defilementGlobal,
}

/// Mesure la tete de la page et la signale a [_Bascule].
class _MesureTete extends SingleChildRenderObjectWidget {
  const _MesureTete({required this.surHauteur, required super.child});

  final ValueChanged<double> surHauteur;

  @override
  _RenduMesureTete createRenderObject(BuildContext context) =>
      _RenduMesureTete(surHauteur);

  @override
  void updateRenderObject(BuildContext context, _RenduMesureTete renderObject) {
    renderObject.surHauteur = surHauteur;
  }
}

class _RenduMesureTete extends RenderProxyBox {
  _RenduMesureTete(this.surHauteur);

  ValueChanged<double> surHauteur;

  @override
  void performLayout() {
    super.performLayout();
    surHauteur(size.height);
  }
}

/// La tete fixe, puis le corps dans la hauteur qui reste.
///
/// La geometrie de `Column(tete, Expanded(corps))` (tete a sa hauteur naturelle
/// sur toute la largeur, corps dans le reste), sans son avertissement de
/// debordement : quand la tete s'avere plus haute que la place qu'elle doit
/// laisser au corps, [_Bascule] passe en defilement global a la fin de l'image
/// ; d'ici la, ce qui depasse est coupe.
class _TeteFixe extends MultiChildRenderObjectWidget {
  const _TeteFixe({required super.children})
    : assert(children.length == 2, 'une tete et un corps');

  @override
  _RenduTeteFixe createRenderObject(BuildContext context) => _RenduTeteFixe();
}

class _RenduTeteFixe extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ParentDataTeteEtCorps>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ParentDataTeteEtCorps> {
  RenderBox get _tete => firstChild!;
  RenderBox get _corps => lastChild!;

  final LayerHandle<ClipRectLayer> _coupe = LayerHandle<ClipRectLayer>();

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ParentDataTeteEtCorps) {
      child.parentData = _ParentDataTeteEtCorps();
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _tete.getMinIntrinsicWidth(double.infinity),
    _corps.getMinIntrinsicWidth(double.infinity),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => math.max(
    _tete.getMaxIntrinsicWidth(double.infinity),
    _corps.getMaxIntrinsicWidth(double.infinity),
  );

  @override
  double computeMinIntrinsicHeight(double width) =>
      _tete.getMinIntrinsicHeight(width) + _corps.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _tete.getMaxIntrinsicHeight(width) + _corps.getMaxIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.biggest;

  /// Vrai quand la tete depasse la vue a la derniere mise en page.
  bool _deborde = false;

  @override
  void performLayout() {
    final Size vue = constraints.biggest;
    _tete.layout(
      BoxConstraints.tightFor(width: vue.width),
      parentUsesSize: true,
    );
    final double tete = _tete.size.height;
    _corps.layout(
      BoxConstraints.tight(Size(vue.width, math.max(0, vue.height - tete))),
    );
    _deborde = tete > vue.height;
    (_tete.parentData! as _ParentDataTeteEtCorps).offset = Offset.zero;
    (_corps.parentData! as _ParentDataTeteEtCorps).offset = Offset(
      0,
      math.min(tete, vue.height),
    );
    size = vue;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_deborde) {
      _coupe.layer = null;
      defaultPaint(context, offset);
      return;
    }
    _coupe.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      defaultPaint,
      oldLayer: _coupe.layer,
    );
  }

  @override
  void dispose() {
    _coupe.layer = null;
    super.dispose();
  }
}

/// La tete puis le corps non defilant, en defilement global.
///
/// Le corps recoit `max(minimum utile, vue - tete)` :
///
/// - **vue - tete** : au premier affichage, la page tient dans la vue et le bas
/// du corps (une barre de commandes, une zone de saisie) reste dans la zone
/// sure ;
/// - quand la tete laisse moins de la moitie de la vue, un corps aussi ecrase
/// serait inutilisable : il recoit alors toute la hauteur de la vue, la tete
/// defile, puis le corps occupe l'ecran ;
/// - **le minimum utile** : ce que les [ColonneCorps] du corps signalent leur
/// manquer. Une salle dont le bandeau et la barre agrandis ne tiennent pas dans
/// `vue - tete` (telephone en paysage a 200 % sous les barres du systeme,
/// 320x568 a 200 %) recoit la hauteur qui lui manque : la page defile d'autant,
/// la barre se rejoint au lieu de deborder hors d'atteinte. S'y ajoute ce que
/// ses [DefileurCorps] cachent de leur minimum utile, que la page defile deja
/// ou non : la salle montre son en-tete et son support a sa hauteur lisible,
/// jamais une fenetre de 48 px ou de 13 px, et la page defile pour le reste.
///
/// La hauteur de la tete n'est connue qu'a sa mise en page, et le manque du
/// corps qu'a la sienne : un `Column` ne sait faire ni l'un ni l'autre dans une
/// hauteur non bornee, d'ou ce rendu a deux enfants.
class _TeteEtCorps extends MultiChildRenderObjectWidget {
  const _TeteEtCorps({
    required this.hauteurVue,
    required this.manque,
    required super.children,
  }) : assert(children.length == 2, 'une tete et un corps');

  /// La hauteur de la vue qui defile.
  final double hauteurVue;

  /// Ce que les colonnes du corps signalent leur manquer.
  final _ManqueCorps manque;

  @override
  _RenduTeteEtCorps createRenderObject(BuildContext context) =>
      _RenduTeteEtCorps(hauteurVue, manque);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenduTeteEtCorps renderObject,
  ) {
    renderObject
      ..hauteurVue = hauteurVue
      ..manque = manque;
  }
}

class _ParentDataTeteEtCorps extends ContainerBoxParentData<RenderBox> {}

class _RenduTeteEtCorps extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ParentDataTeteEtCorps>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ParentDataTeteEtCorps> {
  _RenduTeteEtCorps(this._hauteurVue, this._manque);

  /// Au plus ce nombre de mises en page du corps par passe : une colonne
  /// signale son manque, une colonne imbriquee le sien a la passe suivante.
  static const int _passesMax = 6;

  double _hauteurVue;
  set hauteurVue(double valeur) {
    if (valeur == _hauteurVue) {
      return;
    }
    _hauteurVue = valeur;
    markNeedsLayout();
  }

  _ManqueCorps _manque;
  set manque(_ManqueCorps valeur) {
    if (identical(valeur, _manque)) {
      return;
    }
    if (identical(_manque.rendu, this)) {
      _manque.rendu = null;
    }
    _manque = valeur;
    if (attached) {
      _manque.rendu = this;
    }
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _manque.rendu = this;
  }

  @override
  void detach() {
    if (identical(_manque.rendu, this)) {
      _manque.rendu = null;
    }
    super.detach();
  }

  /// La hauteur donnee au corps sous une tete de hauteur [tete], avant ce
  /// que le corps signale lui manquer.
  double _hauteurCorps(double tete) {
    if (!_hauteurVue.isFinite) {
      return 0;
    }
    final double reste = _hauteurVue - tete;
    return reste >= _hauteurVue / 2 ? reste : _hauteurVue;
  }

  RenderBox get _tete => firstChild!;
  RenderBox get _corps => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ParentDataTeteEtCorps) {
      child.parentData = _ParentDataTeteEtCorps();
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _tete.getMinIntrinsicWidth(double.infinity),
    _corps.getMinIntrinsicWidth(double.infinity),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => math.max(
    _tete.getMaxIntrinsicWidth(double.infinity),
    _corps.getMaxIntrinsicWidth(double.infinity),
  );

  // Les mesures sans mise en page ignorent le manque du corps : il n'est
  // connu qu'en le mettant en page.
  @override
  double computeMinIntrinsicHeight(double width) {
    final double tete = _tete.getMinIntrinsicHeight(width);
    return tete + _hauteurCorps(tete);
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    final double tete = _tete.getMaxIntrinsicHeight(width);
    return tete + _hauteurCorps(tete);
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final double tete = _tete
        .getDryLayout(BoxConstraints.tightFor(width: constraints.maxWidth))
        .height;
    return constraints.constrain(
      Size(constraints.maxWidth, tete + _hauteurCorps(tete)),
    );
  }

  @override
  void performLayout() {
    final double largeur = constraints.maxWidth;
    _tete.layout(BoxConstraints.tightFor(width: largeur), parentUsesSize: true);
    final double tete = _tete.size.height;
    double base = _hauteurCorps(tete);
    double corps = base;
    _manque.enMiseEnPage = true;
    try {
      // PAGESHELL-200-1c : en defilement global force (la tete fixe ne
      // laissait pas au corps ce qu'il lui faut), le corps est d'abord mis
      // en page a la hauteur que la tete fixe lui donnerait. S'il y tient
      // de nouveau (son contenu a rapetisse), il la garde : tete et corps
      // remplissent la vue, la page ne defile plus, comme sous une tete
      // fixe.
      final double teteFixe = _hauteurVue - tete;
      _manque.tient = false;
      if (_manque.forcee && teteFixe.isFinite && teteFixe > 0) {
        _corps.layout(BoxConstraints.tight(Size(largeur, teteFixe)));
        if (_manque.valeur() <= _ManqueCorps.tolerance) {
          base = corps = teteFixe;
          _manque.tientTeteFixe();
        }
      }
      for (int passe = 1; ; passe++) {
        _corps.layout(BoxConstraints.tight(Size(largeur, corps)));
        final double manque = _manque.valeur();
        if (manque <= _ManqueCorps.tolerance || passe == _passesMax) {
          break;
        }
        corps += manque;
      }
    } finally {
      _manque
        ..enMiseEnPage = false
        ..supplement = corps - base;
    }
    (_tete.parentData! as _ParentDataTeteEtCorps).offset = Offset.zero;
    (_corps.parentData! as _ParentDataTeteEtCorps).offset = Offset(0, tete);
    size = constraints.constrain(Size(largeur, tete + corps));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// Ce que les [ColonneCorps] d'un corps non defilant signalent leur manquer. Un
/// par `PageShell`.
class _ManqueCorps {
  /// En deca, un ecart est un arrondi, pas un debordement.
  static const double tolerance = 0.5;

  /// L'ecart de chaque colonne entre son besoin et sa hauteur : positif, il
  /// lui manque de la hauteur ; negatif, elle en a de trop.
  final Map<RenderObject, double> _ecarts = <RenderObject, double>{};

  /// Le rendu de la tete et du corps en defilement global, quand il est
  /// monte. Nul en tete fixe : le manque n'y est pas pris en compte.
  _RenduTeteEtCorps? rendu;

  /// Vrai pendant que [rendu] met le corps en page : il lit le manque juste
  /// apres, rien a relancer.
  bool enMiseEnPage = false;

  /// Ce que [rendu] a donne au corps en plus de `vue - tete` a sa derniere
  /// mise en page.
  double supplement = 0;

  /// Appele a la fin de l'image quand il manque de la hauteur au corps en tete
  /// fixe : la page passe en defilement global.
  VoidCallback? surManqueTeteFixe;

  /// Vrai quand la page est en defilement global parce que le corps
  /// manquait de hauteur sous la tete fixe.
  bool forcee = false;

  /// Vrai quand ce passage est deja demande pour cette image.
  bool _basculeDemandee = false;

  /// Appele a la fin de l'image quand, en defilement global force, le corps
  /// tient de nouveau sous la tete fixe.
  VoidCallback? surTientTeteFixe;

  /// Vrai quand le retour a la tete fixe est deja demande pour cette image.
  bool _retourDemande = false;

  /// Vrai quand le corps tenait sous la tete fixe a la derniere mise en page de
  /// [rendu].
  bool tient = false;

  /// Demande le retour a la tete fixe a la fin de l'image.
  void tientTeteFixe() {
    tient = true;
    if (_retourDemande || surTientTeteFixe == null) {
      return;
    }
    _retourDemande = true;
    SchedulerBinding.instance.addPostFrameCallback((Duration _) {
      _retourDemande = false;
      surTientTeteFixe?.call();
    });
  }

  /// Le plus grand manque signale : la hauteur a ajouter au corps.
  double valeur() {
    double plus = 0;
    for (final double ecart in _ecarts.values) {
      plus = math.max(plus, ecart);
    }
    return plus;
  }

  /// Enregistre l'[ecart] de [source] entre son besoin et sa hauteur.
  ///
  /// Une colonne remise en page seule (son bandeau change de hauteur sans que
  /// la page bouge) ne peut pas redemander la mise en page de la page pendant
  /// la sienne : la page est relancee a la fin de l'image, quand il manque de
  /// la hauteur ou qu'un supplement donne n'est peut-etre plus utile. Rend vrai
  /// quand cette relance doit combler un manque.
  ///
  /// En tete fixe, toute source a qui il manque de la hauteur fait passer la
  /// page en defilement global, quelle que soit la taille du texte : une
  /// colonne qui deborde, une zone etiree sous son minimum, un defileur
  /// imbrique qui cache son minimum utile. La page defile alors pour le reste,
  /// barre comprise.
  bool signaler(RenderObject source, double ecart) {
    final double ancien = _ecarts[source] ?? 0;
    _ecarts[source] = ecart;
    if (rendu == null) {
      return ecart > tolerance && _basculer();
    }
    // En defilement global force, tout changement relance la page : un
    // corps qui rapetisse peut y reprendre la geometrie de la tete fixe.
    if (enMiseEnPage ||
        (ecart - ancien).abs() <= tolerance ||
        (ecart <= tolerance && supplement <= tolerance && !forcee)) {
      return false;
    }
    return _relancer() && ecart > tolerance;
  }

  /// [source] quitte l'arbre : son manque ne compte plus.
  void oublier(RenderObject source) {
    final double? ancien = _ecarts.remove(source);
    if (ancien != null && !enMiseEnPage && (supplement > tolerance || forcee)) {
      _relancer();
    }
  }

  /// Demande le defilement global a la fin de l'image. Faux hors
  /// `PageShell`.
  bool _basculer() {
    final VoidCallback? rappel = surManqueTeteFixe;
    if (rappel == null) {
      return false;
    }
    if (!_basculeDemandee) {
      _basculeDemandee = true;
      SchedulerBinding.instance.addPostFrameCallback((Duration _) {
        _basculeDemandee = false;
        surManqueTeteFixe?.call();
      });
    }
    return true;
  }

  /// Redemande la mise en page de [rendu] a la fin de l'image. Faux s'il
  /// n'est pas monte.
  bool _relancer() {
    final _RenduTeteEtCorps? cible = rendu;
    if (cible == null || !cible.attached) {
      return false;
    }
    SchedulerBinding.instance.addPostFrameCallback((Duration _) {
      if (cible.attached) {
        cible.markNeedsLayout();
      }
    });
    return true;
  }
}

/// Donne aux [ColonneCorps] du corps le [_ManqueCorps] de leur `PageShell`.
class _PorteeManque extends InheritedWidget {
  const _PorteeManque({required this.manque, required super.child});

  final _ManqueCorps manque;

  @override
  bool updateShouldNotify(_PorteeManque ancien) =>
      !identical(manque, ancien.manque);
}

/// Une colonne de corps non defilant qui dit a `PageShell` la hauteur qui lui
/// manque.
///
/// Ses enfants sans flex gardent leur hauteur naturelle (un bandeau, une barre
/// de commandes) ; ses enfants flexibles se partagent le reste, sans descendre
/// ensemble sous [minimumEtire]. Quand la hauteur recue n'y suffit pas, la
/// colonne signale a la page ce qui lui manque, et la page, quand sa tete
/// defile avec le corps, donne au corps cette hauteur en plus : la page defile
/// au lieu de couper le bas de la colonne.
///
/// En tete fixe, une colonne a qui il manque de la hauteur (enfants qui
/// debordent, zone etiree sous [minimumEtire]) fait passer la page en
/// defilement global, ou elle recoit ce qui lui manque. Hors `PageShell`, c'est
/// un `Column` ordinaire.
class ColonneCorps extends Column {
  /// Cree la colonne.
  const ColonneCorps({
    required super.children,
    super.key,
    super.crossAxisAlignment = CrossAxisAlignment.stretch,
    this.minimumEtire = 0,
  });

  /// La hauteur sous laquelle les enfants flexibles, ensemble, ne sont plus
  /// utiles.
  final double minimumEtire;

  @override
  RenderFlex createRenderObject(BuildContext context) => _RenduColonneCorps(
    context.dependOnInheritedWidgetOfExactType<_PorteeManque>()?.manque,
    minimumEtire,
    crossAxisAlignment: crossAxisAlignment,
    textDirection: getEffectiveTextDirection(context),
    verticalDirection: verticalDirection,
    textBaseline: textBaseline,
    clipBehavior: clipBehavior,
    spacing: spacing,
  );

  @override
  void updateRenderObject(BuildContext context, RenderFlex renderObject) {
    super.updateRenderObject(context, renderObject);
    (renderObject as _RenduColonneCorps)
      ..manque = context
          .dependOnInheritedWidgetOfExactType<_PorteeManque>()
          ?.manque
      ..minimumEtire = minimumEtire;
  }
}

class _RenduColonneCorps extends RenderFlex {
  _RenduColonneCorps(
    this._manque,
    this._minimumEtire, {
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.textBaseline,
    super.clipBehavior,
    super.spacing,
  }) : super(direction: Axis.vertical);

  _ManqueCorps? _manque;
  set manque(_ManqueCorps? valeur) {
    if (identical(valeur, _manque)) {
      return;
    }
    _manque?.oublier(this);
    _manque = valeur;
    markNeedsLayout();
  }

  double _minimumEtire;
  set minimumEtire(double valeur) {
    if (valeur == _minimumEtire) {
      return;
    }
    _minimumEtire = valeur;
    markNeedsLayout();
  }

  /// Vrai quand la page est relancee a la fin de cette image pour combler
  /// le manque : la colonne ne le signale pas comme un debordement.
  bool _relancePrevue = false;

  @override
  void performLayout() {
    super.performLayout();
    final _ManqueCorps? manque = _manque;
    if (manque == null) {
      return;
    }
    double besoin = 0;
    bool flexible = false;
    int enfants = 0;
    for (RenderBox? enfant = firstChild; enfant != null;) {
      final FlexParentData donnees = enfant.parentData! as FlexParentData;
      if ((donnees.flex ?? 0) > 0) {
        flexible = true;
      } else {
        besoin += enfant.size.height;
      }
      enfants++;
      enfant = donnees.nextSibling;
    }
    if (enfants > 1) {
      besoin += spacing * (enfants - 1);
    }
    final double minimum = flexible ? _minimumEtire : 0;
    _relancePrevue = manque.signaler(this, besoin + minimum - size.height);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_relancePrevue) {
      defaultPaint(context, offset);
      return;
    }
    super.paint(context, offset);
  }

  // Deplacee d'une branche a l'autre (tete fixe, defilement global), la source
  // a oublie son manque en quittant l'arbre : elle le redit meme quand ses
  // contraintes n'ont pas change.
  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    markNeedsLayout();
  }

  @override
  void detach() {
    _manque?.oublier(this);
    super.detach();
  }
}

/// Un defileur imbrique dans un corps non defilant, qui dit a `PageShell`
/// ce qu'il cache de son minimum utile (PAGESHELL-200-1c).
///
/// Le minimum utile est tout le contenu du defileur. La page donne au corps
/// la hauteur qu'il faut pour que ce contenu tienne dans le defileur, que la
/// page defile deja ou non (sous une tete fixe, elle passe d'abord en
/// defilement global) : une salle montre son en-tete, son support a hauteur
/// lisible et ses vignettes, et c'est la page qui defile pour le reste. Avant,
/// ce minimum etait une cible tactile : une fenetre de 48 px ou l'on ne
/// voyait que le haut de l'en-tete. PAGESHELL-200-1d : il n'y a plus de
/// repere qui arretait le minimum avant les vignettes ; elles restaient
/// cachees dans le defileur imbrique (142 px a 390x844 a 200 % en Interface
/// guidee), la page defilee jusqu'au bout ne les montrait pas.
///
/// [builder] recoit le controleur a donner au **seul** defileur vertical
/// qu'il construit. Hors `PageShell`, c'est un defileur ordinaire.
class DefileurCorps extends StatefulWidget {
  /// Cree le defileur.
  const DefileurCorps({required this.builder, super.key});

  /// Construit le defileur avec le controleur donne.
  final Widget Function(BuildContext context, ScrollController defileur)
  builder;

  @override
  State<DefileurCorps> createState() => _DefileurCorpsEtat();
}

class _DefileurCorpsEtat extends State<DefileurCorps> {
  final ScrollController _defileur = ScrollController();
  final GlobalKey _cleSignal = GlobalKey(debugLabel: 'DefileurCorps.signal');

  @override
  void dispose() {
    _defileur.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        // Le contenu change de hauteur sans que la page bouge (une ligne
        // d'etat apparait) : le defileur se remet en page seul, la mesure
        // est relue a la fin de l'image.
        onNotification: (ScrollMetricsNotification avis) {
          if (avis.depth == 0) {
            (_cleSignal.currentContext?.findRenderObject()
                    as _RenduSignalDefileur?)
                ?.signaler();
          }
          return false;
        },
        child: _SignalDefileur(
          key: _cleSignal,
          manque: context
              .dependOnInheritedWidgetOfExactType<_PorteeManque>()
              ?.manque,
          defileur: _defileur,
          child: widget.builder(context, _defileur),
        ),
      );
}

class _SignalDefileur extends SingleChildRenderObjectWidget {
  const _SignalDefileur({
    required this.manque,
    required this.defileur,
    required super.child,
    super.key,
  });

  final _ManqueCorps? manque;
  final ScrollController defileur;

  @override
  _RenduSignalDefileur createRenderObject(BuildContext context) =>
      _RenduSignalDefileur(manque, defileur);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenduSignalDefileur renderObject,
  ) {
    renderObject
      ..manque = manque
      ..defileur = defileur;
  }
}

class _RenduSignalDefileur extends RenderProxyBox {
  _RenduSignalDefileur(this._manque, this.defileur);

  ScrollController defileur;

  _ManqueCorps? _manque;
  set manque(_ManqueCorps? valeur) {
    if (identical(valeur, _manque)) {
      return;
    }
    _manque?.oublier(this);
    _manque = valeur;
    markNeedsLayout();
  }

  /// Ce que le defileur cache de son minimum utile : tout ce qui depasse.
  double get _cache {
    if (!defileur.hasClients || defileur.positions.length != 1) {
      return 0;
    }
    final ScrollPosition position = defileur.position;
    if (!position.hasContentDimensions || !position.hasViewportDimension) {
      return 0;
    }
    return position.maxScrollExtent - position.minScrollExtent;
  }

  void signaler() {
    if (attached) {
      _manque?.signaler(this, _cache);
    }
  }

  @override
  void performLayout() {
    super.performLayout();
    signaler();
  }

  // Deplacee d'une branche a l'autre (tete fixe, defilement global), la source
  // a oublie son manque en quittant l'arbre : elle le redit meme quand ses
  // contraintes n'ont pas change.
  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    markNeedsLayout();
  }

  @override
  void detach() {
    _manque?.oublier(this);
    super.detach();
  }
}

/// Le relais entre [PageShell] et la liste qui peut prendre sa tete : un
/// preneur s'y declare, la page le sait a l'image suivante.
class RelaisTetePage {
  RelaisTetePage._();

  final Set<Object> _preneurs = <Object>{};
  VoidCallback? _auChangement;

  /// Vrai quand au moins une liste a pris la tete.
  bool get pris => _preneurs.isNotEmpty;

  /// Le seul preneur a qui la tete est confiee : le premier arrive encore
  /// present. La tete porte une cle globale : deux preneurs sous la meme page
  /// (deux fils) ne la montent jamais ensemble. Quand le titulaire la rend, le
  /// suivant la recoit a l'image suivante.
  Object? get titulaire => _preneurs.isEmpty ? null : _preneurs.first;

  /// [preneur] (l'etat d'un fil) sait faire defiler la tete de la page avec
  /// sa liste.
  void prendre(Object preneur) {
    if (_preneurs.add(preneur)) _auChangement?.call();
  }

  /// [preneur] ne prend plus la tete (demontage, autre page).
  void rendre(Object preneur) {
    if (_preneurs.remove(preneur)) _auChangement?.call();
  }
}

/// Ce que [PageShell] confie au corps d'une page **non defilante** : la tete de
/// la page, quand elle doit defiler (texte agrandi sur telephone, vue tres
/// basse) et qu'une liste du corps l'a prise.
///
/// Un fil de discussion ([FilDiscussion]) se declare preneur par [relais] ; la
/// page lui confie alors sa tete ([tete] non nul), qu'il pose en premier
/// element de sa liste. Un seul preneur la pose : le [titulaire] (deux fils
/// sous la meme page ne se partagent jamais sa cle globale). Sans preneur
/// (chargement, erreur, liste des fils), la tete reste a sa place et defile
/// au-dessus du corps, comme avant.
class TetePageConfiee extends InheritedWidget {
  const TetePageConfiee._({
    required this.relais,
    required this.titulaire,
    required this.tete,
    required super.child,
  });

  /// Le relais ou se declarer preneur.
  final RelaisTetePage relais;

  /// Le seul preneur autorise a poser [tete] ([RelaisTetePage.titulaire]) ;
  /// tout autre preneur la laisse de cote.
  final Object? titulaire;

  /// La tete confiee, ou nul : la page la rend elle-meme.
  final Widget? tete;

  /// La tete confiee au-dessus de [context], ou nul hors d'une page non
  /// defilante.
  static TetePageConfiee? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TetePageConfiee>();

  @override
  bool updateShouldNotify(TetePageConfiee ancien) =>
      relais != ancien.relais ||
      !identical(titulaire, ancien.titulaire) ||
      tete != ancien.tete;
}

/// Pour la liste d'une page qui porte son propre defilement : prendre la tete de
/// la page ([PageShell.teteAvecLaListe]) et la poser en premier element
/// ([tetePage]), pour qu'elle defile avec elle. Une seule liste la recoit : elle
/// porte une cle globale et ne se monte jamais a deux endroits ; une seconde
/// attend que la premiere la rende.
mixin PreneuseDeTete<T extends StatefulWidget> on State<T> {
  /// Le relais de la page ou la liste s'est declaree preneuse.
  RelaisTetePage? _relaisDeTete;
  Widget? _tetePage;

  /// Faux : la liste laisse la tete a la page.
  @protected
  bool get prendLaTete => true;

  /// La tete confiee, ou nul : la page la rend elle-meme.
  @protected
  Widget? get tetePage => _tetePage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final TetePageConfiee? page = prendLaTete
        ? TetePageConfiee.de(context)
        : null;
    final RelaisTetePage? relais = page?.relais;
    if (!identical(relais, _relaisDeTete)) {
      _relaisDeTete?.rendre(this);
      _relaisDeTete = relais?..prendre(this);
    }
    _tetePage = page != null && identical(page.titulaire, this)
        ? page.tete
        : null;
  }

  @override
  void dispose() {
    _relaisDeTete?.rendre(this);
    super.dispose();
  }
}

/// Le corps d'une page qui ne defile pas elle-meme, sur un ordinateur : la barre
/// de defilement de sa liste est au bord de la page, la ou une page qui defile a
/// la sienne, jamais sur les cartes ; la molette defile aussi au-dessus des
/// marges. Une liste a cote d'une autre colonne garde sa barre a son bord.
class _BarreDePage extends StatefulWidget {
  const _BarreDePage({required this.largeurMin, required this.child});

  /// La largeur a partir de laquelle une liste est celle de la page.
  final double largeurMin;
  final Widget child;

  @override
  State<_BarreDePage> createState() => _BarreDePageState();
}

class _BarreDePageState extends State<_BarreDePage> {
  final List<_BarreDeListeState> _listes = <_BarreDeListeState>[];

  /// Le defileur de la liste de la page.
  ScrollController? _defileur;
  bool _revuePrevue = false;

  void entrer(_BarreDeListeState liste) {
    _listes.add(liste);
    revoir();
  }

  void sortir(_BarreDeListeState liste) {
    _listes.remove(liste);
    revoir();
  }

  /// Une liste arrive, part ou change de largeur : la premiere qui a celle de la
  /// page se lit apres la mise en page.
  void revoir() {
    if (_revuePrevue) return;
    _revuePrevue = true;
    SchedulerBinding.instance.addPostFrameCallback((Duration _) {
      _revuePrevue = false;
      if (!mounted) return;
      final ScrollController? defileur = _listes
          .where((_BarreDeListeState l) => l.largeur >= widget.largeurMin)
          .firstOrNull
          ?.widget
          .defileur;
      if (!identical(defileur, _defileur)) setState(() => _defileur = defileur);
    });
  }

  @override
  void didUpdateWidget(_BarreDePage ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.largeurMin != widget.largeurMin) revoir();
  }

  /// La molette la ou la liste n'est pas : sous la souris, la liste s'inscrit
  /// avant la page. Comme `Scrollable`, la page ne prend que ce qui la fait
  /// defiler : un glissement de cote reste au navigateur (revenir en arriere),
  /// la molette avec Maj aux rangees.
  void _defilerDepuisLaMarge(PointerSignalEvent signal) {
    final ScrollController? defileur = _defileur;
    if (signal is! PointerScrollEvent ||
        !(defileur?.hasClients ?? false) ||
        HardwareKeyboard.instance.isShiftPressed) {
      return;
    }
    final ScrollPosition position = defileur!.position;
    final double pas = signal.scrollDelta.dy;
    final double arrivee = clampDouble(
      position.pixels + pas,
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (pas == 0 ||
        arrivee == position.pixels ||
        !position.physics.shouldAcceptUserOffset(position)) {
      return;
    }
    GestureBinding.instance.pointerSignalResolver.register(
      signal,
      (PointerSignalEvent _) => position.pointerScroll(pas),
    );
  }

  bool _estDeLaListe(ScrollNotification avis) =>
      _defileur != null &&
      avis.depth == 0 &&
      identical(
        avis.context
            ?.findAncestorStateOfType<_BarreDeListeState>()
            ?.widget
            .defileur,
        _defileur,
      );

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerSignal: _defilerDepuisLaMarge,
    child: Scrollbar(
      controller: _defileur,
      interactive: _defileur != null,
      notificationPredicate: _estDeLaListe,
      child: _PorteeBarre(
        page: this,
        defileur: _defileur,
        child: ScrollConfiguration(
          behavior: const _DefilementCorps(),
          child: widget.child,
        ),
      ),
    ),
  );
}

class _PorteeBarre extends InheritedWidget {
  const _PorteeBarre({
    required this.page,
    required this.defileur,
    required super.child,
  });

  final _BarreDePageState page;
  final ScrollController? defileur;

  @override
  bool updateShouldNotify(_PorteeBarre ancien) =>
      !identical(page, ancien.page) || !identical(defileur, ancien.defileur);
}

/// Le defilement de l'application ; seule la barre d'une liste passe par
/// [_BarreDeListe].
class _DefilementCorps extends MaterialScrollBehavior {
  const _DefilementCorps();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final Widget avecSaBarre = super.buildScrollbar(context, child, details);
    return avecSaBarre is Scrollbar
        ? _BarreDeListe(defileur: details.controller!, child: child)
        : avecSaBarre;
  }
}

/// La barre d'une liste : la sienne, sauf quand la page la porte
/// ([_BarreDePage]).
class _BarreDeListe extends StatefulWidget {
  const _BarreDeListe({required this.defileur, required this.child});

  final ScrollController defileur;
  final Widget child;

  @override
  State<_BarreDeListe> createState() => _BarreDeListeState();
}

class _BarreDeListeState extends State<_BarreDeListe> {
  _BarreDePageState? _page;

  double get largeur => (context.findRenderObject()! as RenderBox).size.width;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Une liste dans une autre zone qui defile garde sa barre.
    final _BarreDePageState? page = Scrollable.maybeOf(context) == null
        ? context.dependOnInheritedWidgetOfExactType<_PorteeBarre>()?.page
        : null;
    if (identical(page, _page)) return;
    _page?.sortir(this);
    _page = page?..entrer(this);
  }

  @override
  void didUpdateWidget(_BarreDeListe ancien) {
    super.didUpdateWidget(ancien);
    if (!identical(ancien.defileur, widget.defileur)) _page?.revoir();
  }

  @override
  void dispose() {
    _page?.sortir(this);
    super.dispose();
  }

  static bool _aucun(ScrollNotification _) => false;

  @override
  Widget build(BuildContext context) {
    final bool parLaPage = identical(_page?._defileur, widget.defileur);
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (SizeChangedLayoutNotification _) {
        _page?.revoir();
        return false;
      },
      child: SizeChangedLayoutNotifier(
        child: Scrollbar(
          controller: widget.defileur,
          interactive: parLaPage ? false : null,
          notificationPredicate: parLaPage
              ? _aucun
              : defaultScrollNotificationPredicate,
          child: widget.child,
        ),
      ),
    );
  }
}

/// La place de la page sous le bandeau : toute la largeur de la fenetre, et en
/// haut quand elle est courte ; bord a bord, elle la remplit.
class _PlaceDePage extends StatelessWidget {
  const _PlaceDePage({required this.bordABord, required this.child});

  final bool bordABord;
  final Widget child;

  @override
  Widget build(BuildContext context) => bordABord
      ? child
      : Align(alignment: AlignmentDirectional.topCenter, child: child);
}

/// La zone d'action collee en bas de la page.
class _ZoneAction extends StatelessWidget {
  const _ZoneAction({required this.gouttiere, required this.child});

  final double gouttiere;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);

    return DecoratedBox(
      key: PageShell.zoneActionKey,
      decoration: BoxDecoration(
        color: palette.surfaceRaised.background,
        border: Border(top: palette.borderHairline.asBorderSide()),
        // La barre de selection flotte au dessus de la liste : niveau 2.
        boxShadow: AppElevation.niveau2(palette.ombre),
      ),
      child: Align(
        alignment: AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppPage.largeurMaxContenu,
          ),
          child: Padding(
            // La seule zone encore collee (une barre de selection, page a
            // defilement propre) tient sur une ligne de 56 dp au plus : aucune
            // marge verticale.
            padding: EdgeInsetsDirectional.symmetric(horizontal: gouttiere),
            child: child,
          ),
        ),
      ),
    );
  }
}
