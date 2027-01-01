// Fiche 1 de la salle au telephone : l'enseignant sous 840 points de large
// (telephone, iPad en portrait).
//
// Historique : au repos, l'ile en haut et « Commandes » en bas ; un tiroir a
// deux onglets. Aujourd'hui : la Dynamique chrono dans sa rangee reservee en
// haut ; une barre unique de six cases (Micro, Camera, Eleves, Pointeur, Plus,
// Quitter, `BarreCommandesTelephone`) ; « Plus » ouvre le tiroir « Bibliotheque
// et outils ». Le mot « Commandes » n'existe plus a l'ecran. Toucher la capsule
// de sa video deplie le profil.
//
// Sous 600 points, le tiroir n'a plus d'onglets ; l'ecriture et le tableau
// restent sur tablette et ordinateur, une phrase le dit ; le Pointeur est une
// case de la barre. Les eleves montent en feuille du bas, leurs cartes se
// deplient sur place. Rien de neuf : le cadre est [PanneauSeance] (feuille), la
// Bibliotheque [PanneauBibliothequeSalle], les tuiles [TuileCommandeSalle], les
// eleves [PanneauEleves].

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/mouvement/panneau_glissant.dart';
import '../../core/tc_groupe/group_summary_vm.dart' show TitreEnseignant;
import '../../core/tc_outils/etat_outils.dart';
import '../../core/tc_outils/port_dock_hote.dart' show OutilDock;
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bouton_icone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/commande_salle.dart'
    show SurfaceTuilesSalle, TuileCommandeSalle;
import '../../core/widgets/controle_segmente.dart' show Segment;
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/selecteur_section.dart';
import '../../core/widgets/setting_row.dart';
import '../salle_enseignant/partage_support.dart'
    show EtatPartage, PartageSupport;
import 'actions_seance.dart';
import 'barre_outils_salle.dart';
import 'dock_seance.dart'
    show BoutonAppel, CoucheSalle, DockSeance, diametreBoutonAppel;
import 'dynamique_chrono.dart';
import 'media_salle.dart';
import 'outils_enseignement.dart' show iconeOutilEnseignement;
import 'panneau_bibliotheque_salle.dart';
import 'panneau_eleves.dart';
import 'panneau_seance.dart';
import 'salle_ordinateur.dart' show basculerOutilSalle, tuileOutilSalle;
import 'salle_seance.dart' show EtatLocalSeance;
import 'telephone_plein_ecran.dart' show telephoneCouche;
import 'vignette_video.dart' show MesuresVignette, SignalVideo, VignetteVideo;
import 'vue_seance.dart';

/// Les deux onglets du tiroir des Commandes du telephone (fiche 1, ligne 7 :
/// l'appel est dans la pilule, jamais dans un onglet).
enum OngletTiroir { support, outils }

/// Fiche 1, ligne 2 : la capsule du haut, une seule, sombre, au centre. Ligne 5
/// : toucher le cadre deplie le profil.
///
/// Trois places, au meme rythme (cibles de 48, ecart de 8, marge de 8) : au
/// debut « Reduire la salle » (la fleche de retour), au centre LE cadre de la
/// salle ([VignetteVideo], donc [CadreVisage]) avec ses signes DANS le cadre
/// (les barres du reseau en haut a la fin, le micro coupe en bas au debut), a
/// la fin « Voir la classe » ou « Revenir a la page ». En mode Document ou
/// Tableau, le cadre montre l'eleve qui RECITE s'il y en a un ([recitant] :
/// l'enseignant voit sa bouche), sinon l'enseignant lui-meme. Le point d'etat
/// vert ne disait rien (aucun cours n'est enregistre, A-01) : il ne se pose
/// plus que s'il devient rouge ; le profil deplie le garde, avec le reseau.
class CapsuleVideoTelephone extends StatelessWidget {
  const CapsuleVideoTelephone({
    required this.vue,
    required this.onDeplier,
    this.onRevenirPage,
    this.oeil = true,
    this.onReduireSalle,
    this.recitant,
    this.nomRecitant,
    this.petite = false,
    this.action,
    super.key = cle,
  });

  /// Telephone couche : le cadre se fait petit, les eleves passent d'abord.
  final bool petite;

  /// Le geste de la scene (« Bibliothèque »), a la place de l'oeil.
  final ({String libelle, VoidCallback onPress})? action;

  /// La cle de [action].
  static const Key cleAction = ValueKey<String>('telephone-capsule-action');

  /// La largeur du cadre de la petite capsule.
  static const double largeurVideoPetite = AppSpacing.respiration;

  /// « Reduire la salle », au debut de la capsule (la place du retour sur un
  /// telephone, le meme geste que le retour du telephone) ; `null` quand
  /// l'appel ne peut pas continuer hors de l'ecran ([ActionsSeance.onRetour]
  /// absent) ou en Interface guidee.
  final VoidCallback? onReduireSalle;

  /// L'identite de l'eleve qui recite, montre dans le cadre a la place de
  /// l'enseignant ; `null` : l'enseignant lui-meme. L'appelant ne le donne
  /// jamais en mode Classe (il est deja dans la grille : une personne, un
  /// cadre).
  final String? recitant;

  /// Le prenom du recitant hors de `/salle` (demonstration), ou `null`.
  final String? nomRecitant;

  /// La cle de « Reduire la salle ».
  static const Key cleReduireSalle = ValueKey<String>(
    'telephone-capsule-reduire-salle',
  );

  /// Pilote C9 : faux dans la scene sans aucune page (rien a mettre en
  /// grand, aucune page ou revenir).
  final bool oeil;

  /// La classe est en grand devant la page : l'oeil devient « Revenir a la page
  /// » ; `null` : « Voir la classe ».
  final VoidCallback? onRevenirPage;

  final VueSeance vue;

  /// Deplie la carte du profil ([ProfilTelephone]).
  final VoidCallback onDeplier;

  /// La cle de la capsule (tests, captures).
  static const Key cle = ValueKey<String>('telephone-capsule');

  /// La cle de « Voir la classe ».
  static const Key cleVoir = ValueKey<String>('telephone-capsule-voir');

  /// La cle de « Revenir a la page ».
  static const Key cleRevenir = ValueKey<String>('telephone-capsule-revenir');

  /// La cle de la partie qui deplie le profil.
  static const Key cleDeplier = ValueKey<String>('telephone-capsule-deplier');

  /// La largeur du cadre dans la capsule.
  static const double largeurVideo = AppSpacing.respiration * 1.5;

  /// La hauteur de la capsule : la plus haute du cadre et des cibles, et sa
  /// marge.
  static double hauteur(BuildContext context, {bool petite = false}) =>
      2 * AppSpacing.sm +
      math.max(
        (petite ? largeurVideoPetite : largeurVideo) / MesuresVignette.ratio,
        math.max(AppTouchTarget.standard, diametreBoutonAppel(context)),
      );

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final VoidCallback? enGrand = PorteeMediaSalle.de(context)?.onBasculerScene;
    final String? recitant = this.recitant;
    final VoidCallback? revenir = onRevenirPage;
    final ({String libelle, VoidCallback onPress})? action = this.action;
    final Widget? fin = action != null
        ? BoutonIcone(
            key: cleAction,
            icone: AppIcons.bibliotheque,
            libelle: action.libelle,
            infobulle: action.libelle,
            forme: FormeBoutonIcone.appel,
            onPress: action.onPress,
          )
        : !oeil
        ? null
        : revenir != null
        ? BoutonIcone(
            key: cleRevenir,
            icone: AppIcons.coran,
            libelle: t.salle.revenirALaPage,
            infobulle: t.salle.revenirALaPage,
            forme: FormeBoutonIcone.appel,
            onPress: revenir,
          )
        : enGrand != null
        ? BoutonIcone(
            key: cleVoir,
            icone: AppIcons.oeil,
            libelle: t.salle.scene.voirLaClasse,
            infobulle: t.salle.scene.voirLaClasse,
            forme: FormeBoutonIcone.appel,
            onPress: enGrand,
          )
        : null;
    final VoidCallback? reduire = onReduireSalle;
    final Widget? debut = reduire == null
        ? null
        : BoutonIcone(
            key: cleReduireSalle,
            icone: AppIcons.retour,
            libelle: t.salle.sortie.reduireSemantique,
            infobulle: t.salle.sortie.reduire,
            forme: FormeBoutonIcone.appel,
            onPress: reduire,
          );
    // UNE surface sombre qui porte les trois places.
    return CoucheSalle(
      child: DecoratedBox(
        decoration: palette.coucheSalle.decoration(
          borderRadius: AppRadius.arrondiLg,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.sm,
            children: <Widget>[
              ?debut,
              Pressable(
                key: cleDeplier,
                onPress: onDeplier,
                libelleSemantique: t.salle.seance.contexte.titre,
                arrondiFocus: AppRadius.arrondiMd,
                child: Stack(
                  children: <Widget>[
                    VignetteVideo(
                      vue: vue,
                      largeur: petite ? largeurVideoPetite : largeurVideo,
                      touchable: false,
                      avecNom: false,
                      identite: recitant,
                      nom: recitant == null ? null : (nomRecitant ?? ''),
                      // Les barres disent le lien de l'enseignant : elles
                      // ne se posent pas sur le visage du recitant.
                      avecSignal: recitant == null,
                    ),
                    // Rouge seulement sur un enregistrement reel (A-01).
                    if (PointEtatTelephone.rouge(vue))
                      PositionedDirectional(
                        top: AppSpacing.sm,
                        start: AppSpacing.sm,
                        child: PointEtatTelephone(vue: vue),
                      ),
                  ],
                ),
              ),
              ?fin,
            ],
          ),
        ),
      ),
    );
  }
}

/// Le point d'etat de la capsule et du profil : rouge seulement sur un
/// enregistrement reel ([VueSeance.voitPointEnregistrement], faux tant
/// qu'aucun cours n'est capte, A-01), vert sinon.
class PointEtatTelephone extends StatelessWidget {
  const PointEtatTelephone({required this.vue, super.key = cle});

  final VueSeance vue;

  /// La cle du point (tests).
  static const Key cle = ValueKey<String>('telephone-point-etat');

  /// Vrai quand le point est rouge (tests).
  static bool rouge(VueSeance vue) => vue.voitPointEnregistrement;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return SizedBox.square(
      dimension: AppSpacing.md,
      child: DecoratedBox(
        decoration:
            (rouge(vue)
                    ? palette.pointsStatut.alerte
                    : palette.pointsStatut.succes)
                .pastille(),
      ),
    );
  }
}

/// Fiche 1, ligne 5 : la carte du profil, depliee depuis la capsule, en haut :
/// la video, le nom, le role, le point d'etat et le signal, « Reduire ». La
/// ligne d'etat de la salle n'y est plus redite ; la Dynamique chrono
/// ([DynamiqueChrono]) reste au-dessus, a sa place reservee.
class ProfilTelephone extends StatelessWidget {
  const ProfilTelephone({
    required this.vue,
    required this.onReduire,
    super.key = cle,
  });

  final VueSeance vue;
  final VoidCallback onReduire;

  /// La cle de la carte (tests, captures).
  static const Key cle = ValueKey<String>('telephone-profil');

  /// La cle de « Reduire ».
  static const Key cleReduire = ValueKey<String>('telephone-profil-reduire');

  // La capsule depliee, meme surface sombre, texte clair.
  @override
  Widget build(BuildContext context) =>
      CoucheSalle(child: Builder(builder: _contenu));

  Widget _contenu(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String role = vue.titreEnseignant == TitreEnseignant.sayyida
        ? t.salle.seance.contexte.enseignante
        : t.commun.roles.enseignant;
    final Widget identite = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: <Widget>[
        Text(
          vue.nomEnseignant,
          style: palette.coucheSalle.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Text(
          role,
          style: palette.coucheSalle.applyTo(
            textes.bodySmall ?? const TextStyle(),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: <Widget>[
            // Plus de point vert ; le point d'etat ne reste que rouge
            // (enregistrement). Les barres de reseau disent le lien.
            if (PointEtatTelephone.rouge(vue)) PointEtatTelephone(vue: vue),
            if (vue.voitSignalVideo)
              SignalVideo(
                key: const ValueKey<String>('telephone-profil-signal'),
                barres: vue.signalEnseignant ?? 0,
              ),
          ],
        ),
      ],
    );
    // Le profil se deplie EN LARGEUR, sur toute la largeur de la capsule, dans
    // la meme hauteur qu'elle ; il ne descend plus sur la page. « Reduire » est
    // une icone a la fin, comme la fleche de retour de la capsule est une icone
    // au debut.
    final Widget reduire = BoutonIcone(
      key: cleReduire,
      forme: FormeBoutonIcone.appel,
      icone: AppIcons.replier,
      libelle: t.salle.seance.contexte.reduireInformations,
      infobulle: t.salle.seance.contexte.reduire,
      onPress: onReduire,
    );
    final Widget photo = VignetteVideo(
      vue: vue,
      largeur: CapsuleVideoTelephone.largeurVideo,
      avecSignal: false,
      avecNom: false,
    );
    return DecoratedBox(
      decoration: palette.coucheSalle.decoration(
        borderRadius: AppRadius.arrondiLg,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: CapsuleVideoTelephone.hauteur(context),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            spacing: AppSpacing.md,
            children: <Widget>[
              photo,
              Expanded(child: identite),
              reduire,
            ],
          ),
        ),
      ),
    );
  }
}

/// GRILLE-COMMANDES (directeur, 11/11/2026 : « aucun patterne, pas bien
/// aligne, ni coordonne... il faut bien aligner les icones partout ») : LA
/// barre de l'enseignant sous 840 points de large, la seule. Une surface
/// sombre, des cases EGALES, dans l'ordre de la colonne de l'ordinateur :
///
///     Micro · Camera · Eleves · Tableau · Pointeur · Plus · Quitter
///
/// Chaque case est la tuile commune ([TuileCommandeSalle]) : l'icone, et
/// dessous un nom FIXE sur une ligne (« Micro », jamais « Micro coupe » :
/// l'etat se lit par l'icone barree et l'aplat, comme sur ordinateur). Si un
/// seul nom ne tient pas dans sa case (ecran etroit, texte agrandi), toute
/// la rangee passe en icones seules : jamais un nom coupe, jamais une case
/// plus large que sa voisine.
///
/// Elle remplace la pilule a disques, le bouton « Commandes » pose au-dessus
/// d'elle et le Pointeur flottant a cote (trois objets, trois alignements).
/// « Plus » ouvre le tiroir (la Bibliotheque ; sur tablette, aussi les outils
/// d'ecriture). « Reduire la salle » reste en haut, a la fleche de retour.
///
/// [seulPointeur] : au repos (commandes masquees), le Pointeur tenu reste
/// seul, A SA PLACE dans la rangee : l'enseignant voit qu'il l'a en main et
/// le repose d'un appui, sans que rien n'ait bouge.
class BarreCommandesTelephone extends StatelessWidget {
  const BarreCommandesTelephone({
    required this.vue,
    required this.actions,
    required this.local,
    this.onPlus,
    this.seulPointeur = false,
    this.pointeurTenu = false,
    this.enColonne = false,
    this.tableauEnColonne = false,
    this.ecart = 0,
    super.key,
  });

  /// Vrai (telephone couche, le tableau ou une page devant soi) : les cases
  /// l'une sous l'autre, en icones seules, [ecart] entre elles : Micro, Camera,
  /// Plus, Quitter, et le Pointeur quand il est en main. Les eleves sont dans
  /// « Plus ». Sans surface : la bande porte la sienne.
  final bool enColonne;
  final double ecart;

  /// Le Pointeur est en main : sa case le repose.
  final bool pointeurTenu;

  /// [enColonne] : la case est libre (ni recitant, ni Pointeur en main), le
  /// Tableau la prend.
  final bool tableauEnColonne;

  final VueSeance vue;
  final ActionsSeance actions;
  final EtatLocalSeance local;

  /// Ouvre ou referme le tiroir ; `null` : rien a y mettre, pas de case.
  final VoidCallback? onPlus;

  final bool seulPointeur;

  /// La cle de la barre (tests, captures).
  static const Key cle = ValueKey<String>('dock-seance');

  /// Les cles des cases propres a cette barre.
  static const Key cleEleves = ValueKey<String>('telephone-pilule-eleves');
  static const Key clePointeur = ValueKey<String>('telephone-pointeur');
  static const Key clePlus = ValueKey<String>('telephone-barre-plus');

  /// Vrai quand le Pointeur a sa case ([VueSeance.voitOutils], donne par le
  /// serveur).
  static bool aLePointeur(
    BuildContext context,
    VueSeance vue,
    ActionsSeance actions,
  ) =>
      vue.voitOutils &&
      actions.onOutil != null &&
      context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
          null;

  /// Le Pointeur a sa case dans la barre du bas. Devant le tableau, au
  /// telephone, on ecrit : il passe dans « Plus » (comme telephone couche),
  /// sauf s'il est en main ([tenu]) ; la barre garde les six cases de la classe
  /// et ne bouge pas quand le tableau s'ouvre.
  static bool pointeurEnBarre(
    BuildContext context,
    VueSeance vue,
    ActionsSeance actions, {
    required bool tenu,
  }) =>
      aLePointeur(context, vue, actions) &&
      (tenu ||
          !vue.tableauOuvert ||
          MediaQuery.sizeOf(context).width >= AppGabarit.seuilTablette);

  /// La plus petite largeur d'une case de la barre.
  static const double caseMin = 44;

  /// Le Tableau a sa case dans la barre, telephone debout comme couche
  /// (directeur, 01/01/2027 : « tu as juste cache le bouton qui mene a lui en
  /// mode vertical. Alors tu ramenes ce lien pour que les gens puissent y
  /// acceder vertical et horizontal »). Seulement devant une page, sous 360 de
  /// large, sept cases ne tiennent plus : il reste alors dans « Plus ».
  static bool aLeTableau(
    BuildContext context,
    VueSeance vue,
    ActionsSeance actions, {
    required bool tenu,
  }) {
    if (actions.onTableau == null ||
        context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() ==
            null) {
      return false;
    }
    final MediaQueryData ecran = MediaQuery.of(context);
    final double marge = margeBarreTelephone(ecran.size);
    final double largeur =
        ecran.size.width - ecran.padding.horizontal - 2 * marge;
    final int cases = pointeurEnBarre(context, vue, actions, tenu: tenu)
        ? 7
        : 6;
    return (largeur - (cases + 1) * AppSpacing.xs / 2) / cases >= caseMin;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    bool dock(CommandeDock c) => vue.commandesDock.contains(c);
    Widget appel(CommandeDock c, [ActionsSeance? gestes]) => DockSeance(
      vue: vue,
      actions: gestes ?? actions,
      microOuvert: local.microOuvert,
      cameraAllumee: local.cameraAllumee,
      imageRetenue: local.imageRetenue,
      microEnAttente: local.microEnAttente,
      cameraEnAttente: local.cameraEnAttente,
      imageDansLeNom: false,
      nommee: true,
      colonne: true,
      avecReduire: false,
      cleDock: null,
      commandes: <CommandeDock>[c],
    );
    final VoidCallback? eleves = actions.onEleves;
    final VoidCallback? plus = onPlus;
    final bool pointeur = enColonne
        ? pointeurTenu && aLePointeur(context, vue, actions)
        : pointeurEnBarre(context, vue, actions, tenu: pointeurTenu);
    final bool elevesOuverts = vue.panneau == PanneauOuvert.eleves;
    final bool plusOuvert = vue.panneau == PanneauOuvert.commandes;
    final List<({String nom, Widget tuile, bool pointeur})>
    cases = <({String nom, Widget tuile, bool pointeur})>[
      if (actions.onMicro != null && dock(CommandeDock.micro))
        (nom: t.salle.micro, tuile: appel(CommandeDock.micro), pointeur: false),
      if (actions.onCamera != null && dock(CommandeDock.camera))
        (
          // Sous 840 points, la case garde « Camera » : l'annonce dit l'image
          // non envoyee.
          nom: t.salle.camera,
          tuile: appel(CommandeDock.camera),
          pointeur: false,
        ),
      if (eleves != null && !enColonne)
        (
          nom: t.salle.seance.eleves,
          tuile: BoutonAppel(
            key: cleEleves,
            icone: AppIcons.eleves,
            libelle: t.salle.seance.compteurEleves(
              connectes: vue.connectes,
              inscrits: vue.inscrits,
            ),
            libelleSemantique: t.salle.seance.eleves,
            nom: t.salle.seance.eleves,
            pastille: vue.connectes,
            ouvert: elevesOuverts,
            selectionne: elevesOuverts,
            iconePleine: elevesOuverts,
            onPress: eleves,
          ),
          pointeur: false,
        ),
      if (enColonne
          ? tableauEnColonne
          : aLeTableau(context, vue, actions, tenu: pointeurTenu))
        (
          nom: t.salle.seance.commandes.affichageTableau,
          // Le meme bouton que dans la barre de l'ordinateur et de l'iPad.
          tuile: Consumer(
            builder: (BuildContext _, WidgetRef ref, Widget? _) => appel(
              CommandeDock.tableau,
              actions.avecPanneaux(
                onTableau: gesteTableau(context, ref, vue, actions),
              ),
            ),
          ),
          pointeur: false,
        ),
      if (pointeur)
        (
          nom: t.salle.seance.outils.pointeur,
          tuile: Consumer(
            builder: (BuildContext _, WidgetRef ref, Widget? _) => KeyedSubtree(
              key: clePointeur,
              child: tuileOutilSalle(
                ref,
                actions: actions,
                outil: ref.watch(
                  etatOutilsProvider.select((EtatOutils e) => e.outilActif),
                ),
                o: OutilEnseignement.pointeur,
              ),
            ),
          ),
          pointeur: true,
        ),
      if (plus != null)
        (
          nom: t.salle.seance.commandes.declencheur,
          tuile: BoutonAppel(
            key: clePlus,
            icone: AppIcons.plusCommandes,
            libelle: t.salle.seance.commandes.declencheur,
            libelleSemantique: t.salle.seance.commandes.declencheurSemantique,
            nom: t.salle.seance.commandes.declencheur,
            ouvert: plusOuvert,
            selectionne: plusOuvert,
            onPress: plus,
          ),
          pointeur: false,
        ),
      if (actions.onQuitter != null && dock(CommandeDock.quitter))
        (
          nom: t.salle.quitter,
          tuile: appel(CommandeDock.quitter),
          pointeur: false,
        ),
    ];
    if (cases.isEmpty) return const SizedBox.shrink();
    if (enColonne) {
      // Le Pointeur en main, ou le Tableau, en tete : la case du recitant.
      final int tete = cases.indexWhere(
        (e) => e.pointeur || e.nom == t.salle.seance.commandes.affichageTableau,
      );
      if (tete > 0) cases.insert(0, cases.removeAt(tete));
      return SurfaceTuilesSalle(
        key: cle,
        surface: palette.surfaceRaised,
        egale: true,
        marge: AppSpacing.xs,
        sansNom: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ecart,
          children: <Widget>[
            for (final e in cases)
              SizedBox(height: AppTouchTarget.standard, child: e.tuile),
          ],
        ),
      );
    }
    // La barre prend la surface du theme courant, claire en theme clair, sombre
    // en theme sombre ; plus de couche sombre imposee.
    return LayoutBuilder(
      builder: (BuildContext contexte, BoxConstraints c) {
        final int n = cases.length;
        // Ecran tres etroit (320) : les ecarts se resserrent pour que
        // chaque case garde sa cible de 48 ; les cases restent egales.
        final bool serre =
            (c.maxWidth - (n + 1) * AppSpacing.xs) / n <
            AppTouchTarget.standard;
        bool nomsA(double ecart) => TuileCommandeSalle.nomsTiennent(
          contexte,
          <String>[for (final e in cases) e.nom],
          largeurCase: (c.maxWidth - (n + 1) * ecart) / n,
        );
        // Ou quand tous les noms y tiennent a ce prix : un nom vaut mieux
        // qu'une icone seule.
        final bool nomsSerres =
            !serre && !nomsA(AppSpacing.xs) && nomsA(AppSpacing.xs / 2);
        final double ecart = serre || nomsSerres
            ? AppSpacing.xs / 2
            : AppSpacing.xs;
        final bool noms = nomsA(ecart);
        return DecoratedBox(
          key: cle,
          decoration: seulPointeur
              ? const BoxDecoration()
              : palette.surfaceRaised.decoration(
                  borderRadius: AppRadius.arrondiLg,
                  side: palette.borderHairline.asBorderSide(),
                ),
          child: Padding(
            padding: EdgeInsets.all(ecart),
            child: SurfaceTuilesSalle(
              surface: palette.surfaceRaised,
              egale: true,
              marge: ecart,
              sansNom: !noms,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: ecart,
                children: <Widget>[
                  for (final e in cases)
                    Expanded(
                      child: !seulPointeur
                          ? e.tuile
                          : e.pointeur
                          ? DecoratedBox(
                              decoration: palette.surfaceRaised.decoration(
                                borderRadius: AppRadius.arrondiMd,
                                side: palette.borderHairline.asBorderSide(),
                              ),
                              child: e.tuile,
                            )
                          // Sa place reste, vide : rien a voir, a toucher
                          // ni a lire.
                          : Visibility(
                              visible: false,
                              maintainSize: true,
                              maintainAnimation: true,
                              maintainState: true,
                              child: e.tuile,
                            ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// La marge de la barre de l'enseignant aux bords de l'ecran : 8 au telephone
/// debout, 16 ailleurs.
double margeBarreTelephone(Size ecran) =>
    ecran.width < AppGabarit.seuilTablette ? AppSpacing.sm : AppSpacing.lg;

/// Ouvrir ou fermer le tableau, d'un toucher, de la barre comme de « Plus ». Au
/// telephone, il s'ouvre le stylo en main (on y ecrit du doigt tout de suite)
/// et le repose en se fermant ; un panneau ouvert se referme, le tableau est
/// devant soi.
VoidCallback? gesteTableau(
  BuildContext context,
  WidgetRef ref,
  VueSeance vue,
  ActionsSeance actions,
) {
  final VoidCallback? basculer = actions.onTableau;
  if (basculer == null) return null;
  final bool telephone =
      MediaQuery.sizeOf(context).shortestSide < AppGabarit.seuilTablette;
  return () {
    if (telephone) {
      final ControleurOutils outils = ref.read(etatOutilsProvider.notifier);
      if (vue.tableauOuvert) {
        outils.relacherOutil();
      } else if (!ref.read(etatOutilsProvider).styletArme) {
        outils.choisirOutil(OutilDock.stylet);
      }
    }
    basculer();
    if (vue.panneau == PanneauOuvert.commandes) actions.onCommandes?.call();
    if (vue.panneau == PanneauOuvert.eleves) actions.onEleves?.call();
  };
}

/// Le tiroir ouvert par « Plus » : la Bibliotheque (et, sur tablette, les
/// outils d'ecriture en second onglet), sur une seule surface du theme
/// (fiche 1, ligne 7).
class TiroirCommandesTelephone extends ConsumerStatefulWidget {
  const TiroirCommandesTelephone({
    required this.vue,
    required this.actions,
    required this.local,
    required this.hauteur,
    this.ajuste = false,
    this.reduit = false,
    this.court = false,
    this.couche = false,
    this.debout = false,
    this.tableauDansLaBarre,
    super.key = cle,
  });

  /// Le Tableau a sa case dans la barre ; `null` : la barre du bas le dit
  /// ([BarreCommandesTelephone.aLeTableau]).
  final bool? tableauDansLaBarre;

  /// Telephone couche, le tableau ou une page devant soi : les outils sont a
  /// l'ecran, le tiroir ne les redit pas (aucun onglet) ; il porte ce qui n'a
  /// pas de place dans les deux bandes : les eleves, voir la classe, le
  /// Pointeur, reduire la salle.
  final bool couche;

  /// Telephone debout, le tableau ouvert ou l'ecriture sur la page : le meme
  /// menu ; les eleves et le Pointeur ont deja leur case dans la barre.
  final bool debout;

  final VueSeance vue;
  final ActionsSeance actions;
  final EtatLocalSeance local;

  /// Le telephone de l'enseignant, sous 600 points. Le tiroir n'a plus qu'une
  /// section, la Bibliotheque, sans onglet Outils : les outils sont a l'ecran
  /// quand on ecrit. « Ecrire sur la page » et « Tableau » y sont, comme
  /// couche (directeur, 25/12/2026 : « Quand le telephone est en vertical, il
  /// n'y a pas d'action pour activer le tableau »). Le Pointeur est dans la
  /// barre.
  final bool reduit;

  /// « Ecrire sur la page ».
  static const Key cleEcrire = ValueKey<String>('telephone-tiroir-ecrire');

  final bool ajuste;

  /// La hauteur manque (telephone couche, texte agrandi) : les onglets defilent
  /// avec le contenu.
  final bool court;

  /// La hauteur maximale du tiroir : il la prend si la place le permet (la
  /// meme pour les trois onglets, rien ne saute quand on change d'onglet),
  /// et se tasse quand la pilule de l'appel grandit (texte agrandi).
  final double hauteur;

  /// La cle du tiroir (tests, captures).
  static const Key cle = ValueKey<String>('telephone-tiroir');

  /// La cle des onglets.
  static const Key cleOnglets = ValueKey<String>('telephone-tiroir-onglets');

  /// La ligne « Changer de camera ».
  static const Key cleChangerCamera = LigneChangerCamera.cle;

  /// La cle de « Aller a » (le Coran ouvert).
  static const Key cleAllerA = ValueKey<String>('tiroir-aller-a');

  /// La cle de « Ranger le support » (fiche 1, ligne 9).
  static const Key cleRanger = ValueKey<String>('salle-ranger-support');

  @override
  ConsumerState<TiroirCommandesTelephone> createState() => _EtatTiroir();
}

/// Les lignes du geste du partage (« Cacher », « Partager », « Amener la classe
/// ici », « Reessayer ») et du retour a la page de la classe : les memes dans
/// le tiroir du telephone et dans la Bibliotheque de l'ordinateur.
List<Widget> lignesGestePartage(PartageSupport? partage) {
  if (partage == null) return const <Widget>[];
  final ({String libelle, String semantique, VoidCallback onPress})? geste =
      partage.geste;
  final VoidCallback? revenirClasse = partage.etat == EtatPartage.ecart
      ? partage.onRevenirClasse
      : null;
  return <Widget>[
    if (geste != null)
      SettingRow(
        key: const ValueKey<String>('tiroir-geste-partage'),
        icon: switch (partage.etat) {
          EtatPartage.partage || EtatPartage.enRoute => AppIcons.masquer,
          _ => AppIcons.partager,
        },
        title: geste.libelle,
        value: partage.phrase,
        onPress: geste.onPress,
      ),
    if (revenirClasse != null)
      SettingRow(
        key: const ValueKey<String>('tiroir-revenir-classe'),
        icon: AppIcons.partager,
        title: t.salle.partage.revenirClasse,
        onPress: revenirClasse,
      ),
  ];
}

/// La ligne « Changer de camera », la meme dans le tiroir « Plus » du telephone
/// et dans la Bibliotheque de l'enseignant sur iPad couche. [geste] rend la
/// phrase de l'echec, ou `null` ; la phrase reste sous le titre, la ligne aussi
/// (on peut reessayer, jamais un bouton grise).
class LigneChangerCamera extends StatefulWidget {
  const LigneChangerCamera({required this.geste, super.key = cle});

  final Future<String?> Function() geste;

  /// La cle de la ligne (tests, captures).
  static const Key cle = ValueKey<String>('telephone-tiroir-changer-camera');

  @override
  State<LigneChangerCamera> createState() => _EtatLigneChangerCamera();
}

class _EtatLigneChangerCamera extends State<LigneChangerCamera> {
  String? _echec;
  bool _enCours = false;

  Future<void> _changer() async {
    if (_enCours) return;
    setState(() {
      _enCours = true;
      _echec = null;
    });
    final String? echec = await widget.geste();
    if (!mounted) return;
    setState(() {
      _enCours = false;
      _echec = echec;
    });
  }

  @override
  Widget build(BuildContext context) => SettingRow(
    icon: AppIcons.camera,
    title: t.salle.seance.commandes.changerCamera,
    value: _echec,
    onPress: () => unawaited(_changer()),
  );
}

class _EtatTiroir extends ConsumerState<TiroirCommandesTelephone> {
  /// Un outil retenu rouvre le tiroir sur « Outils », la ou il se change.
  late OngletTiroir _onglet =
      widget.reduit || ref.read(etatOutilsProvider).outilActif == null
      ? OngletTiroir.support
      : OngletTiroir.outils;

  /// Le Pointeur est en main.
  bool get _pointeurTenu =>
      ref.watch(etatOutilsProvider.select((EtatOutils e) => e.outilActif)) ==
      OutilDock.pointeur;

  /// Les gestes sans place a l'ecran pendant qu'on ecrit.
  List<Widget> _lignesEcriture(PorteeMediaSalle? media) {
    final VueSeance vue = widget.vue;
    final ActionsSeance actions = widget.actions;
    final bool pointeurTenu = _pointeurTenu;
    void basculerPointeur() {
      basculerOutilSalle(ref, actions, OutilEnseignement.pointeur);
      actions.onCommandes?.call();
    }

    return <Widget>[
      // Fermer ce qu'on a devant soi, en premier.
      if (_gesteTableau case final VoidCallback fermer when vue.tableauOuvert)
        SettingRow(
          key: const ValueKey<String>('bouton-tableau'),
          icon: AppIcons.fermer,
          title: t.salle.seance.fermerTableau,
          // Ferme, son stylo se repose : la page revient a la lecture.
          onPress: fermer,
        ),
      if (widget.debout && !vue.tableauOuvert) _ligneEcrire(retenu: true),
      if (actions.onEleves case final VoidCallback eleves when !widget.debout)
        SettingRow(
          key: BarreCommandesTelephone.cleEleves,
          icon: AppIcons.eleves,
          title: t.salle.seance.compteurEleves(
            connectes: vue.connectes,
            inscrits: vue.inscrits,
          ),
          onPress: eleves,
        ),
      if (media?.onBasculerScene case final VoidCallback classe)
        SettingRow(
          key: CapsuleVideoTelephone.cleVoir,
          icon: AppIcons.oeil,
          title: t.salle.scene.voirLaClasse,
          onPress: () {
            actions.onCommandes?.call();
            classe();
          },
        ),
      if (widget.debout
          ? BarreCommandesTelephone.aLePointeur(context, vue, actions) &&
                !BarreCommandesTelephone.pointeurEnBarre(
                  context,
                  vue,
                  actions,
                  tenu: pointeurTenu,
                )
          : BarreCommandesTelephone.aLePointeur(context, vue, actions))
        SettingRow(
          key: BarreCommandesTelephone.clePointeur,
          icon: iconeOutilEnseignement(OutilEnseignement.pointeur),
          title: t.salle.seance.outils.pointeur,
          // En main : la ligne le dit, et le repose.
          controle: pointeurTenu
              ? Switch(value: true, onChanged: (_) => basculerPointeur())
              : null,
          onPress: basculerPointeur,
        ),
      if (actions.onRetour case final VoidCallback reduire)
        SettingRow(
          key: CapsuleVideoTelephone.cleReduireSalle,
          icon: AppIcons.retour,
          title: t.salle.sortie.reduire,
          onPress: reduire,
        ),
    ];
  }

  /// Ecrire du doigt sur la page ouverte, telephone debout ; la meme ligne
  /// revient a la lecture.
  Widget _ligneEcrire({required bool retenu}) {
    void basculer() {
      final ControleurOutils outils = ref.read(etatOutilsProvider.notifier);
      if (retenu) {
        outils.relacherOutil();
      } else {
        outils.choisirOutil(OutilDock.stylet);
      }
      widget.actions.onCommandes?.call();
    }

    return SettingRow(
      key: TiroirCommandesTelephone.cleEcrire,
      icon: AppIcons.stylet,
      title: t.salle.telephone.ecrireSurLaPage,
      controle: retenu
          ? Switch(value: true, onChanged: (_) => basculer())
          : null,
      onPress: basculer,
    );
  }

  /// Le Tableau, seulement quand sa case n'est pas dans la barre : jamais deux
  /// fois a l'ecran.
  VoidCallback? get _gesteTableau =>
      widget.tableauDansLaBarre ??
          BarreCommandesTelephone.aLeTableau(
            context,
            widget.vue,
            widget.actions,
            tenu: _pointeurTenu,
          )
      ? null
      : gesteTableau(context, ref, widget.vue, widget.actions);

  Widget _ligneTableau(VoidCallback basculer) => SettingRow(
    key: const ValueKey<String>('bouton-tableau'),
    icon: AppIcons.tabletteOuOrdinateur,
    title: t.salle.seance.commandes.affichageTableau,
    value: widget.vue.tableauOuvert
        ? t.salle.seance.tableauOuvert
        : t.salle.seance.tableauFerme,
    onPress: basculer,
  );

  @override
  Widget build(BuildContext context) {
    final VueSeance vue = widget.vue;
    final ActionsSeance actions = widget.actions;
    final PorteeMediaSalle? media = PorteeMediaSalle.de(context);
    final bool reduit = widget.reduit;
    final bool ecriture = widget.couche || widget.debout;
    // Telephone debout, une page a lire : la ligne qui permet d'y ecrire.
    final bool proposerEcrire =
        reduit &&
        !widget.debout &&
        vue.ecritureProposee &&
        vue.supportPresente != null;
    // Telephone couche : les outils d'ecriture sont a l'ecran, a cote de la
    // page ; le tiroir ne les redit pas.
    final bool avecOnglets = !reduit && !telephoneCouche(context);
    final VoidCallback? tableau = _gesteTableau;
    final VoidCallback? ranger = vue.voitRanger ? actions.onRanger : null;
    // Le geste du partage (« Cacher », « Partager », « Amener la classe ici »,
    // « Reessayer ») et le retour a la page de la classe quittent la pilule
    // posee sur la page : une ligne du tiroir chacun, l'etat se lisant dans
    // l'ile.
    final PartageSupport? partage = vue.partageSupport;
    final bool avecPartage = lignesGestePartage(partage).isNotEmpty;
    final Future<String?> Function()? changerCamera = actions.onChangerCamera;
    final VoidCallback? ecrire = actions.onEcrireClasse;
    // Peu de hauteur ([court]) : les onglets defilent avec le contenu, dans la
    // seule liste du menu ; ils ne lui prennent plus sa place.
    final List<Widget> onglets = <Widget>[
      if (avecOnglets) ...<Widget>[
        KeyedSubtree(
          key: TiroirCommandesTelephone.cleOnglets,
          // Le selecteur du core, deux segments.
          child: SelecteurSection<OngletTiroir>(
            libelle: t.salle.seance.commandes.titreTiroir,
            sections: <Segment<OngletTiroir>>[
              Segment<OngletTiroir>(
                valeur: OngletTiroir.support,
                libelle: t.salle.seance.commandes.ongletSupport,
              ),
              Segment<OngletTiroir>(
                valeur: OngletTiroir.outils,
                libelle: t.salle.seance.commandes.ongletOutils,
              ),
            ],
            valeur: _onglet,
            onChange: (OngletTiroir o) => setState(() => _onglet = o),
          ),
        ),
        Ecart.vMd,
      ],
    ];
    final Widget contenu = switch (!avecOnglets
        ? OngletTiroir.support
        : _onglet) {
      // Fiche 1, ligne 9 : le Tableau, « Ranger le support » (a la place de
      // la croix du haut), puis la Bibliotheque (le Coran et les supports).
      OngletTiroir.support => PanneauBibliothequeSalle(
        supports: media?.supports ?? const <SupportBibliotheque>[],
        entete: <Widget>[
          if (widget.court) ...onglets,
          if (ecriture ||
              proposerEcrire ||
              avecPartage ||
              actions.gestesDocument.isNotEmpty ||
              tableau != null ||
              ranger != null ||
              ecrire != null ||
              changerCamera != null) ...<Widget>[
            CarteLignes(
              lignes: <Widget>[
                if (ecriture) ..._lignesEcriture(media),
                // Au telephone, en tete : c'est ce qu'on vient y chercher.
                if (proposerEcrire) _ligneEcrire(retenu: false),
                if (tableau != null &&
                    reduit &&
                    !(ecriture && vue.tableauOuvert))
                  _ligneTableau(tableau),
                ...lignesGestePartage(partage),
                if (ecrire != null)
                  SettingRow(
                    key: const ValueKey<String>('bouton-ecrire-classe'),
                    icon: AppIcons.envoyerMessage,
                    title: t.salle.phraseClasse.titre,
                    onPress: ecrire,
                  ),
                for (final GesteDocument g in actions.gestesDocument)
                  SettingRow(
                    key: g.cle,
                    icon: g.icone,
                    title: g.libelle,
                    onPress: g.onPress,
                  ),
                // Camera ouverte seulement ; la phrase d'un echec reste sous le
                // titre, jamais un bouton grise.
                if (changerCamera != null)
                  LigneChangerCamera(geste: changerCamera),
                if (tableau != null &&
                    !reduit &&
                    !(ecriture && vue.tableauOuvert))
                  _ligneTableau(tableau),
                if (ranger != null)
                  SettingRow(
                    key: TiroirCommandesTelephone.cleRanger,
                    // Un document que l'on range, jamais une croix (la croix
                    // ferme le tiroir, a sa tete).
                    icon: AppIcons.supports,
                    title: t.salle.seance.rangement.rangerSupport,
                    onPress: ranger,
                  ),
              ],
            ),
            Ecart.vLg,
          ],
        ],
      ),
      // Fiche 1, ligne 8 : Stylo, Surligner, Gomme, Annuler.
      OngletTiroir.outils => SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (widget.court) ...onglets,
            OutilsTelephone(vue: vue, actions: actions),
          ],
        ),
      ),
    };
    // Le tiroir monte du bas sur le ressort sans rebond, dans sa propre place :
    // jamais par-dessus la pilule.
    return MonteeDuBas(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.hauteur),
        child: PanneauSeance(
          // Au telephone, le tiroir EST la Bibliotheque ; il porte son nom (le
          // mot « Commandes » ne disait rien).
          titre: ecriture
              ? t.salle.seance.commandes.titre
              : !avecOnglets
              ? t.salle.seance.commandes.bibliotheque
              : t.salle.seance.commandes.titreTiroir,
          onFermer: actions.onCommandes,
          libelleFermer: t.salle.seance.commandes.reduire,
          semantiqueFermer: t.salle.seance.commandes.reduireSemantique,
          forme: FormePanneau.feuille,
          ajusteAuContenu: widget.ajuste,
          sansOmbre: true,
          enfant: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: widget.ajuste ? MainAxisSize.min : MainAxisSize.max,
            children: <Widget>[
              if (!widget.court) ...onglets,
              // Les tuiles se posent sur la surface du tiroir, sans bloc d'une
              // autre couleur ; leur encre est la sienne.
              Flexible(
                fit: widget.ajuste ? FlexFit.loose : FlexFit.tight,
                child: SurfaceTuilesSalle(
                  surface: AppPalette.of(context).surfaceRaised,
                  child: contenu,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Les eleves de l'enseignant au telephone : une feuille du bas, une carte
/// par eleve qui se deplie sur place (les memes cartes que sur ordinateur).
class FeuilleElevesTelephone extends StatelessWidget {
  const FeuilleElevesTelephone({
    required this.vue,
    required this.actions,
    required this.hauteur,
    this.ajuste = false,
    super.key = cle,
  });

  final VueSeance vue;
  final ActionsSeance actions;
  final double hauteur;

  final bool ajuste;

  /// La cle de la feuille (tests, captures).
  static const Key cle = ValueKey<String>('telephone-feuille-eleves');

  @override
  Widget build(BuildContext context) {
    final PorteeMediaSalle? media = PorteeMediaSalle.de(context);
    final String? message = media?.messageEleves;
    // La feuille des eleves monte comme le tiroir.
    return MonteeDuBas(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: hauteur),
        child: PanneauSeance(
          titre: t.salle.seance.compteurEleves(
            connectes: vue.connectes,
            inscrits: vue.inscrits,
          ),
          onFermer: actions.onEleves,
          // Fiche 1, ligne 11 : « Reduire » comme le tiroir.
          libelleFermer: t.salle.seance.contexte.reduire,
          semantiqueFermer: t.salle.seance.contexte.reduireParticipants,
          forme: FormePanneau.feuille,
          ajusteAuContenu: ajuste,
          sansOmbre: true,
          enfant: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: ajuste ? MainAxisSize.min : MainAxisSize.max,
            children: <Widget>[
              LocalFeedback(
                message: message,
                nature: NatureAvis.information,
                surPlace: true,
              ),
              Flexible(
                fit: ajuste ? FlexFit.loose : FlexFit.tight,
                child: PanneauEleves(
                  entete: media?.eleves,
                  eleves: vue.eleves,
                  actions: actions,
                  recitation: vue.recitation,
                  autorisationEcrire: vue.voitAutorisationEcrire,
                  apresFin: vue.apresLaFin || vue.fin != null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
