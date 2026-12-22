// Le dock de la salle de seance (I-4) et son bouton unique.
//
// Standard des commandes d'appel (directeur, 24/10/2026, docs/current/
// SALLE-PLAN-2026-10-24.md) : Google Meet sur Android et sur le web
// (Material 3). UNE pilule flottante translucide, une rangee de boutons ronds
// identiques (56 au telephone, 48 ailleurs ; ecart 12, 16 ailleurs), ICONES
// SEULES : le libelle vit dans l'infobulle et la semantique. Ordre fixe :
// micro, camera, tableau, plus, Quitter. Actif : rempli sombre ; coupe :
// rempli du violet de marque, icone barree (directeur, 25/10/2026, jamais
// rouge) ; tableau ouvert : sombre neutre comme toute bascule active ; Quitter : pilule rouge plus
// large, toujours confirmee, seul rouge de la pilule. Remplace dans la salle le mot
// d'etat sous le bouton (ETATS-BTN-1, ETATS-MA-1, MA-CMD-1).

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/bouton_icone.dart';
import '../../core/widgets/commande_salle.dart'
    show SurfaceTuilesSalle, TonTuileSalle, TuileCommandeSalle;
import '../../core/widgets/confirm_destructive.dart';
import 'actions_seance.dart';
import 'barre_support.dart' show NomsFocus, nomsFocus;
import 'feuille_micro_bloque.dart';
import 'temoin_micro.dart' show BarresVoix, VoixLocale;
import 'vue_seance.dart';

/// Pilote (26/10/2026, C1, C2, C4) : les commandes posees sur la page (la
/// capsule, le profil, la pilule de l'appel, « Commandes », le zoom) sont une
/// couche sombre dans les deux themes ([AppPalette.coucheSalle]) : leur
/// contenu se rend dans le theme sombre, encres claires.
class CoucheSalle extends StatelessWidget {
  const CoucheSalle({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
    data: AppTheme.pour(AppMetriques.of(context).mode, Brightness.dark),
    child: child,
  );
}

/// Le fond d'un [BoutonAppel].
enum FondBoutonAppel {
  /// Surface surelevee : Micro, Camera, Agrandir, Reseau.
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

/// Quitter la seance, apres confirmation : le dock (Quitter) et l'icone de
/// sortie de l'en-tete guide passent par la meme question.
///
/// Enseignant ([cahier], celui qui conduit la seance) : « Quitter et ouvrir
/// le cahier », la suite est le cahier de transmission (S l.861-863). Jamais
/// « Terminer pour tous » ni « Prolonger ». Le rail enseignant passe aussi par
/// cette question.
///
/// SORTIE-SALLE (directeur, 11/11/2026) : la consequence se dit avant le
/// choix (K-58). Quand l'appel peut continuer hors de l'ecran ([reduire]
/// renseigne : la salle l'a confie au controleur de session), la question
/// propose d'abord « Reduire la salle » (le seul bouton plein, recommande :
/// la classe continue d'entendre), puis « Quitter » (alerte douce), puis
/// « Rester ». Sans [reduire], aucun bouton qui ne pourrait pas aboutir :
/// la confirmation simple d'avant, aux mots precises.
Future<void> confirmerQuitterSeance(
  BuildContext context,
  VoidCallback quitter, {
  bool cahier = false,
  VoidCallback? reduire,
}) async {
  final String libelleQuitter = cahier
      ? t.salle.seance.quitterCahier
      : t.salle.seance.sortir;
  if (reduire == null) {
    final bool confirme = await ConfirmDestructive.demander(
      context,
      question: t.salle.sortie.question,
      // Celui qui conduit : ses eleves restent sans lui, dit en premier.
      // L'eleve : « Vous pourrez revenir si la seance est encore ouverte. »
      consequence: cahier
          ? t.salle.sortie.conduite
          : t.salle.seance.quitterConsequence,
      libelleConfirmer: cahier ? libelleQuitter : t.salle.quitter,
      // Spec CLV-06, textes exacts : « Rester » et « Quitter et ouvrir le
      // cahier ».
      libelleAnnuler: cahier ? t.salle.seance.rester : null,
    );
    if (confirme) quitter();
    return;
  }
  final ChoixSortieSalle? choix = await AppBottomSheet.ouvrir<ChoixSortieSalle>(
    context,
    titre: t.salle.sortie.question,
    constructeur: (BuildContext contexte) => Text(
      cahier ? t.salle.sortie.conduiteReduire : t.salle.sortie.eleveReduire,
      key: const ValueKey<String>('sortie-consequence'),
      style: AppPalette.of(contexte).surfaceRaised
          .applyTo(Theme.of(contexte).textTheme.bodyLarge ?? const TextStyle()),
    ),
    actions: (BuildContext contexte) => _ActionsSortie(
      libelleQuitter: libelleQuitter,
      onChoisir: (ChoixSortieSalle c) => Navigator.of(contexte).pop(c),
    ),
  );
  switch (choix) {
    case ChoixSortieSalle.reduire:
      reduire();
    case ChoixSortieSalle.quitter:
      quitter();
    case ChoixSortieSalle.rester:
    case null:
      break;
  }
}

/// La reponse a la question de sortie ([confirmerQuitterSeance]).
enum ChoixSortieSalle {
  /// La salle se reduit : l'appel continue, la barre « Seance toujours en
  /// direct » y ramene.
  reduire,

  /// La personne sort de l'appel.
  quitter,

  /// Rien ne change.
  rester,
}

/// Les trois actions de la question de sortie. Un seul bouton plein (K-56) :
/// « Reduire la salle ». « Quitter » est l'alerte douce de la sortie d'une
/// salle, ni le premier atteint au doigt (« Rester » est en bas) ni le premier
/// au clavier (ordre : Reduire, Rester, Quitter), comme [ConfirmDestructive].
class _ActionsSortie extends StatelessWidget {
  const _ActionsSortie({required this.libelleQuitter, required this.onChoisir});

  final String libelleQuitter;
  final ValueChanged<ChoixSortieSalle> onChoisir;

  @override
  Widget build(BuildContext context) => FocusTraversalGroup(
    policy: OrderedTraversalPolicy(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        FocusTraversalOrder(
          order: const NumericFocusOrder(1),
          child: ActionPrincipale(
            key: const ValueKey<String>('sortie-reduire'),
            libelle: t.salle.sortie.reduire,
            onPress: () => onChoisir(ChoixSortieSalle.reduire),
          ),
        ),
        Ecart.vMd,
        FocusTraversalOrder(
          order: const NumericFocusOrder(3),
          child: ActionPrincipale(
            key: const ValueKey<String>('sortie-quitter'),
            libelle: libelleQuitter,
            niveau: NiveauAction.destructive,
            doux: true,
            onPress: () => onChoisir(ChoixSortieSalle.quitter),
          ),
        ),
        Ecart.vMd,
        FocusTraversalOrder(
          order: const NumericFocusOrder(2),
          child: ActionPrincipale(
            key: const ValueKey<String>('sortie-rester'),
            libelle: t.salle.seance.rester,
            niveau: NiveauAction.secondaire,
            onPress: () => onChoisir(ChoixSortieSalle.rester),
          ),
        ),
      ],
    ),
  );
}

/// Le diametre des boutons d'appel du standard : 56 au telephone, 48 sur
/// tablette et ordinateur.
double diametreBoutonAppel(BuildContext context) =>
    AppGabarit.de(context) == Gabarit.mobile
    ? AppTouchTarget.standard + AppSpacing.sm
    : AppTouchTarget.standard;

/// Un bouton de la pilule d'appel : rond, icone seule, rempli selon son etat
/// (standard Meet). Le dessin vit dans [BoutonIcone] (forme `appel`, core).
///
/// [bascule] renseigne : c'est une bascule (micro, camera, tableau) ;
/// SALLE-UN-SEUL-CORPS (directeur, 11/12/2026) : le fond de la barre dans
/// tous les etats ; ouverte, le signe vivant ([TemoinBoutonMicro]) ; fermee,
/// l'icone barree seule ([TonAppel.coupe]) ; le rouge reste a Quitter.
/// [libelle] (l'etat, « Micro coupé ») est
/// l'infobulle ; le lecteur d'ecran lit l'acte puis l'etat.
class BoutonAppel extends StatelessWidget {
  const BoutonAppel({
    required this.icone,
    required this.libelle,
    required this.onPress,
    this.libelleSemantique,
    this.fond = FondBoutonAppel.surface,
    this.actif = true,
    this.bascule,
    this.ouvertPrimaire = false,
    this.focusNode,
    this.selectionne,
    this.nom,
    this.retenu,
    this.pastille,
    this.ouvert,
    this.iconePleine = false,
    this.raccourci,
    this.enCours = false,
    super.key,
  });

  /// L'appareil n'a pas encore repondu a l'appui : l'anneau d'attente a la
  /// place de l'icone, rien d'autre ne change.
  final bool enCours;

  /// BARRE-ORDINATEUR (directeur, 11/11/2026), tuile nommee seulement : un
  /// panneau ouvert ou le tableau montre ([TonTuileSalle.ouvert], un trait
  /// sous l'icone) ; `null` : ni l'un ni l'autre. L'aplat lilas ([retenu])
  /// reste a l'outil tenu.
  final bool? ouvert;

  /// L'icone pleine ([AppIcon.actif]) : deuxieme signal d'un etat tenu ou
  /// ouvert, apres l'aplat ou le trait (jamais la couleur seule).
  final bool iconePleine;

  /// La touche du clavier qui fait la meme chose (« M »), montree dans
  /// l'infobulle et lue apres l'etat ; `null` : aucune.
  final String? raccourci;

  /// Un nombre en pastille au coin de la tuile nommee (Eleves presents).
  final int? pastille;

  /// Plan de composition du 26/10/2026 (Q1) : sur ordinateur, le nom de la
  /// commande sous son icone ([TuileCommandeSalle], barre sombre) ; `null` : icone seule
  /// (standard du 24/10, telephone).
  final String? nom;

  /// Un outil ou un panneau (Bibliotheque, Pointeur, Ecrire, Eleves) : la
  /// regle des bascules du lot 3 (25/10/2026), comme le tableau : retenu ou
  /// ouvert, sombre neutre ; ferme, violet de marque. Jamais la couleur
  /// primaire seule, qui se confondait avec un micro coupe. `null` : bouton
  /// ordinaire.
  final bool? retenu;

  /// Le noeud de focus du bouton : la salle y rend le focus a la fermeture
  /// d'une feuille ouverte par ce bouton (micro bloque, W2 2.4.3).
  final FocusNode? focusNode;

  /// Le bouton se dit « selectionne » (son panneau est ouvert).
  final bool? selectionne;

  final AppIcon icone;
  final String libelle;
  final String? libelleSemantique;
  final VoidCallback onPress;
  final FondBoutonAppel fond;

  /// Faux : le bouton reste rendu mais ne repond pas (Micro et Camera
  /// pendant la reconnexion, lot CL-7, UX_REVIEW U1). Aucun gris (K-56) :
  /// sa couleur reste celle de son etat.
  final bool actif;

  /// `null` : bouton ordinaire. Sinon l'etat de la bascule (vrai : active).
  final bool? bascule;

  /// Sans effet depuis le lot salle 3 (pilote, 25/10/2026, « active =
  /// neutre ») : le tableau suit la regle des autres bascules, ouvert sombre
  /// neutre, ferme violet de marque (son icone ne change pas d'un etat a
  /// l'autre : la teinte et le libelle portent l'etat). Garde pour l'appelant.
  final bool ouvertPrimaire;

  @override
  Widget build(BuildContext context) {
    final double diametre = diametreBoutonAppel(context);
    final bool quitter = fond == FondBoutonAppel.alerte;
    final TonAppel ton = switch (bascule) {
      _ when quitter => TonAppel.quitter,
      // Un panneau ou un outil n'est jamais « coupe » : retenu, il prend
      // l'aplat lilas de la tuile ; sinon, la tuile au repos.
      _ when retenu != null => TonAppel.actif,
      false => TonAppel.coupe,
      // SALLE-UN-SEUL-CORPS : ouverte, le fond de la barre ; le signe vivant
      // est pose par-dessus ([TemoinBoutonMicro]).
      true || null => TonAppel.actif,
    };
    final String semantique = libelleSemantique ?? libelle;
    final String acteEtEtat = bascule != null && semantique != libelle
        ? '$semantique, $libelle'
        : semantique;
    final String lu = enCours
        ? '$acteEtEtat, ${t.commun.chargement}'
        : acteEtEtat;
    // Ordinateur (plan du 26/10/2026) : la tuile nommee de la barre sombre.
    final String? leNom = nom;
    if (leNom != null) {
      final String? touche = raccourci;
      return TuileCommandeSalle(
        icone: iconePleine ? icone.actif : icone.repos,
        nom: leNom,
        libelle: touche == null
            ? lu
            : t.salle.barre.infobulle(etat: lu, touche: touche),
        infobulle: touche == null
            ? libelle
            : t.salle.barre.infobulle(etat: libelle, touche: touche),
        ton: switch (ton) {
          TonAppel.quitter => TonTuileSalle.quitter,
          TonAppel.coupe || TonAppel.eteint => TonTuileSalle.coupe,
          _ when retenu ?? false => TonTuileSalle.retenu,
          _ when ouvert ?? false => TonTuileSalle.ouvert,
          _ => TonTuileSalle.repos,
        },
        selectionne: selectionne,
        actif: actif,
        focusNode: focusNode,
        pastille: pastille,
        enCours: enCours,
        onPress: onPress,
      );
    }
    return BoutonIcone(
      forme: FormeBoutonIcone.appel,
      enCours: enCours,
      icone: icone,
      tonAppel: ton,
      diametre: diametre,
      largeur: quitter ? diametre + AppSpacing.lg : null,
      // L'acte puis l'etat pour une bascule (« Fermer le micro, Micro
      // ouvert ») ; l'infobulle dit l'etat.
      libelle: lu,
      infobulle: libelle,
      selectionne: selectionne,
      focusNode: focusNode,
      actif: actif,
      onPress: onPress,
    );
  }
}

/// Le dock : les commandes de [VueSeance.commandesDock], dans l'ordre.
///
/// Desktop : une pilule centree. Telephone et web etroit : un panneau sur
/// toute la largeur, boutons repartis.
class DockSeance extends StatelessWidget {
  const DockSeance({
    required this.vue,
    required this.actions,
    this.microOuvert = true,
    this.cameraAllumee = true,
    this.imageRetenue = false,
    this.microEnAttente = false,
    this.cameraEnAttente = false,
    this.imageDansLeNom = true,
    this.agrandi = false,
    this.plus,
    this.nommee = false,
    this.commandes,
    this.avant = const <Widget>[],
    this.avantQuitter = const <Widget>[],
    this.rond = false,
    this.raccourcis = false,
    this.colonne = false,
    this.avecReduire = true,
    this.statutEnTete = false,
    this.cleDock = const ValueKey<String>('dock-seance'),
    super.key,
  });

  /// La cle du dock (tests, captures). `null` dans la barre du telephone de
  /// l'enseignant : c'est la barre entiere qui la porte, une seule fois.
  final Key? cleDock;

  /// GRILLE-COMMANDES (11/11/2026) : faux dans la barre du telephone de
  /// l'enseignant, ou « Reduire la salle » est en haut (la fleche de retour
  /// de la capsule) et dans la question de Quitter, jamais dans la barre.
  final bool avecReduire;

  /// RUBAN-TELEPHONE (directeur, 11/11/2026, cahier §8) : vrai quand la salle
  /// pose la phrase d'etat de l'eleve en haut ([StatutMicroEnAttente]) : la pilule ne la porte plus au-dessus d'elle.
  final bool statutEnTete;

  /// CORAN-GRAND (directeur, 11/11/2026), avec [nommee] : les tuiles se
  /// posent l'une sous l'autre, a la largeur de la colonne des commandes de
  /// l'ordinateur, dans le meme ordre.
  final bool colonne;

  /// BARRE-ORDINATEUR (11/11/2026) : les raccourcis clavier sont actifs ;
  /// chaque tuile nommee montre sa touche dans l'infobulle (M, V, T).
  final bool raccourcis;

  /// Plan de composition du 26/10/2026 (Q1) : sur ordinateur, chaque bouton
  /// porte son nom dessous ([BoutonAppel.nom]).
  final bool nommee;

  /// Fiche 1 (26/10/2026), ligne 4 : la pilule de l'enseignant au telephone,
  /// des disques nommes (Micro, Camera, Eleves, Quitter) sur la pilule
  /// sombre ; une bascule coupee porte son etat pour nom (« Micro coupé »).
  final bool rond;

  bool get _nommee => nommee || rond;

  /// Les commandes de cette pilule, a la place de [VueSeance.commandesDock]
  /// (ordinateur : deux groupes) ; toujours filtrees par la vue.
  final List<CommandeDock>? commandes;

  /// Les boutons poses en tete de la pilule (ordinateur : Bibliotheque,
  /// Pointeur, Ecrire).
  final List<Widget> avant;

  /// Les boutons poses juste avant Quitter (ordinateur : Eleves).
  final List<Widget> avantQuitter;

  /// Le bouton « Plus » ([BoutonPlusAppel]) quand il y a des Commandes a
  /// ouvrir, sinon `null`.
  final Widget? plus;

  final VueSeance vue;
  final ActionsSeance actions;
  final bool microOuvert;
  final bool cameraAllumee;

  /// VIDEO-SOBRE : la camera est coupee d'elle-meme ([EtatLocalSeance
  /// .imageRetenue]) : la commande dit que l'image n'est pas envoyee.
  final bool imageRetenue;

  /// Le micro ou la camera n'a pas encore repondu a l'appui
  /// ([BoutonAppel.enCours]).
  final bool microEnAttente;

  /// Voir [microEnAttente].
  final bool cameraEnAttente;

  /// Faux dans la barre du telephone de l'enseignant (arbitrage du pilote du
  /// 04/12, barre sous 840) : la case garde « Camera », jamais une barre
  /// passee en icones ; c'est l'annonce qui dit l'image non envoyee.
  final bool imageDansLeNom;

  /// Le support occupe l'ecran (focus local) : « Reduire » est rendu avant
  /// Quitter, pour en sortir (TB-2).
  final bool agrandi;

  Widget? _bouton(BuildContext context, CommandeDock commande) {
    // Guidee (Q1) : « Parler » et « Camera » en disques pleins.
    final bool colore = vue.dockColore;
    switch (commande) {
      case CommandeDock.micro:
        final VoidCallback? micro = actions.onMicro;
        if (micro == null) return null;
        return _BoutonMicro(
          vue: vue,
          actions: actions,
          microOuvert: microOuvert,
          enCours: microEnAttente,
          onMicro: micro,
          nom: _nommee ? t.salle.micro : null,
          nomCoupe: rond ? t.salle.microCoupe : null,
          raccourci: nommee && raccourcis && !vue.microBloque ? 'M' : null,
        );
      case CommandeDock.camera:
        final VoidCallback? camera = actions.onCamera;
        if (camera == null) return null;
        final Widget boutonCamera = BoutonAppel(
          icone: (cameraAllumee ? AppIcons.camera : AppIcons.cameraCoupee),
          bascule: cameraAllumee,
          enCours: cameraEnAttente,
          // Le mot d'etat sous l'icone (ETATS-BTN-1) ; la reconnexion garde
          // le nom de la commande, qu'elle dit indisponible.
          libelle: cameraAllumee
              ? t.salle.cameraAllumee
              : imageRetenue
              ? t.videoSobre.imageNonEnvoyee
              : t.salle.cameraCoupee,
          libelleSemantique:
              vue.libelleIndisponible(t.salle.camera) ??
              (cameraAllumee
                  ? t.salle.fermerCamera
                  : imageRetenue
                  ? ((vue.tutoiement ?? false)
                        ? t.videoSobre.envoyerImageTutoie
                        : t.videoSobre.envoyerImage)
                  : t.salle.ouvrirCamera),
          actif: vue.commandesPublicationActives,
          fond: colore ? FondBoutonAppel.primaire : FondBoutonAppel.surface,
          // Revue finale du 04/12 (point 2) : l'image retenue se dit dans
          // le nom de la colonne de l'ordinateur ; sous 840 points, la case
          // garde « Camera » (arbitrage du pilote du 04/12).
          nom: _nommee
              ? (!cameraAllumee && imageRetenue && imageDansLeNom
                    ? t.videoSobre.imageNonEnvoyee
                    : rond && !cameraAllumee
                    ? t.salle.cameraCoupee
                    : t.salle.camera)
              : null,
          // V coupe la camera, ne l'allume jamais : la touche ne se montre
          // que camera allumee.
          raccourci: nommee && raccourcis && cameraAllumee ? 'V' : null,
          onPress: camera,
        );
        // SALLE-UN-SEUL-CORPS (directeur, 11/12/2026) : la camera allumee
        // porte le meme signe que le micro ouvert (la pastille ; sans voix).
        return cameraAllumee
            ? TemoinBoutonMicro(
                rond: !_nommee,
                voix: false,
                child: boutonCamera,
              )
            : boutonCamera;
      case CommandeDock.agrandir:
        final VoidCallback? agrandir = actions.onAgrandir;
        if (agrandir == null) return null;
        // Revue TB-R m1 : le nom du focus, le meme que dans les Commandes et
        // la barre du support ; jamais « Reduire », le mot d'un panneau.
        final NomsFocus noms = nomsFocus(context, agrandi: agrandi);
        return BoutonAppel(
          key: const ValueKey<String>('bouton-agrandir'),
          icone: noms.icone,
          // Bascule a deux etats comme micro et camera (ETATS-BTN-1) : plein
          // quand le support occupe l'ecran, contour seul sinon, mot d'etat.
          bascule: agrandi,
          libelle: noms.etat,
          libelleSemantique: noms.semantique,
          nom: _nommee ? noms.etat : null,
          onPress: agrandir,
        );
      case CommandeDock.reseau:
        final VoidCallback? reseau = actions.onReseau;
        if (reseau == null) return null;
        return BoutonAppel(
          key: const ValueKey<String>('bouton-reseau'),
          icone: AppIcons.reseau,
          libelle: t.salle.seance.reseau,
          fond: FondBoutonAppel.reseau,
          onPress: reseau,
        );
      case CommandeDock.tableau:
        final VoidCallback? tableau = actions.onTableau;
        if (tableau == null) return null;
        final bool ouvert = vue.tableauOuvert;
        // Une bascule comme micro et camera (ETATS-BTN-1) : disque plein
        // quand le tableau est ouvert, mot d'etat dessous.
        //
        // BARRE-ORDINATEUR (directeur, 11/11/2026), sur ordinateur : le
        // tableau n'est plus une bascule « coupee » en violet (le violet,
        // tableau ferme, se lisait « Tableau allume » sur le Coran) ; c'est
        // un support montre a la classe : ferme au repos, ouvert avec le
        // trait, l'icone pleine et l'etat lu. Son icone est celle du
        // tableau, plus celle d'Ecrire.
        return BoutonAppel(
          key: const ValueKey<String>('bouton-tableau'),
          icone: nommee ? AppIcons.tabletteOuOrdinateur : AppIcons.annoter,
          ouvertPrimaire: true,
          bascule: nommee ? null : ouvert,
          ouvert: nommee ? ouvert : null,
          selectionne: nommee ? ouvert : null,
          iconePleine: nommee && ouvert,
          raccourci: nommee && raccourcis ? 'T' : null,
          libelle: ouvert
              ? t.salle.seance.tableauOuvert
              : t.salle.seance.tableauFerme,
          libelleSemantique: ouvert
              ? t.salle.seance.fermerTableau
              : t.salle.seance.ouvrirTableau,
          nom: _nommee ? t.salle.seance.commandes.affichageTableau : null,
          onPress: tableau,
        );
      case CommandeDock.quitter:
        final VoidCallback? quitter = actions.onQuitter;
        if (quitter == null) return null;
        return BoutonAppel(
          icone: AppIcons.raccrocher,
          libelle: t.salle.quitter,
          libelleSemantique: t.salle.seance.sortir,
          // SALLE-1E (13) : apres la fin, l'action de fin est la seule pleine.
          fond: vue.apresLaFin
              ? FondBoutonAppel.surface
              : FondBoutonAppel.alerte,
          nom: _nommee ? t.salle.quitter : null,
          onPress: () => confirmerQuitterSeance(
            context,
            quitter,
            cahier: vue.quitterOuvreCahier,
            // SORTIE-SALLE : `onRetour` n'est donne par `/salle` que si
            // l'appel continue hors de l'ecran ; la question propose alors
            // de reduire la salle plutot que d'en sortir (jamais en
            // Interface guidee, voir `_boutonReduire`).
            reduire: vue.role == RoleSeance.guidee ? null : actions.onRetour,
          ),
        );
    }
  }

  /// SORTIE-SALLE (directeur, 11/11/2026) : « Reduire la salle », la seance
  /// continue et la barre « Seance toujours en direct » y ramene. Seulement
  /// sur tablette et ordinateur (la barre nommee [nommee], ou la pilule de
  /// l'eleve) : au telephone, la pilule micro · camera · quitter ne grossit
  /// pas (fiche 1), et le geste est propose par la question de Quitter et
  /// par le retour du telephone. Rendu seulement quand l'appel peut
  /// continuer hors de l'ecran ([ActionsSeance.onRetour] renseigne).
  Widget? _boutonReduire(BuildContext context) {
    final VoidCallback? reduire = actions.onRetour;
    // L'Interface guidee (un mode d'affichage, pas un droit) garde un seul
    // geste de sortie : un enfant seul ne doit pas laisser l'appel ouvert
    // sans le voir.
    // SALLE-1E (14) : apres la fin, une seule facon de sortir.
    // SALLE-1E (15) : l'eleve n'a pas une fleche sans mot dans sa barre ;
    // « Reduire » lui est propose par la question de « Quitter ».
    if (reduire == null ||
        vue.apresLaFin ||
        (!nommee && vue.role == RoleSeance.eleve) ||
        rond ||
        !avecReduire ||
        vue.role == RoleSeance.guidee) {
      return null;
    }
    if (!nommee && AppGabarit.de(context) == Gabarit.mobile) return null;
    return BoutonAppel(
      key: cleReduire,
      icone: AppIcons.retour,
      libelle: t.salle.sortie.reduire,
      libelleSemantique: t.salle.sortie.reduireSemantique,
      nom: nommee ? t.salle.sortie.reduireNom : null,
      onPress: reduire,
    );
  }

  /// La cle de la commande « Reduire la salle ».
  static const Key cleReduire = ValueKey<String>('bouton-reduire-salle');

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final bool telephone = AppGabarit.de(context) == Gabarit.mobile;
    // MICRO-AVANT-ENSEIGNANT : la phrase d'attente du micro, au-dessus du dock.
    final String? texteMicro = vue.texteMicroEnAttente;
    final Widget? statutCamera = statutEnTete || texteMicro == null
        ? null
        : StatutMicroEnAttente(texte: texteMicro);
    // TB-2 : tant que le focus local est actif ([agrandi]), sa sortie reste
    // dans la pilule, avant Quitter.
    final List<CommandeDock> voulues = <CommandeDock>[
      for (final CommandeDock c in commandes ?? vue.commandesDock)
        if (vue.commandesDock.contains(c)) c,
    ];
    final List<CommandeDock> commandesRendues = <CommandeDock>[
      for (final CommandeDock c in voulues) ...<CommandeDock>[
        if (c == CommandeDock.quitter &&
            agrandi &&
            !voulues.contains(CommandeDock.agrandir))
          CommandeDock.agrandir,
        c,
      ],
    ];
    final List<Widget> boutons = <Widget>[...avant];
    final Widget? reduire = _boutonReduire(context);
    for (final CommandeDock commande in commandesRendues) {
      // Standard : « Plus » est DANS la pilule, juste avant Quitter, et ouvre
      // les Commandes (Bibliotheque, Outils, Eleves).
      if (commande == CommandeDock.quitter) {
        boutons.addAll(avantQuitter);
        if (plus != null) boutons.add(plus!);
        // SORTIE-SALLE : les deux gestes cote a cote, jamais confondus.
        if (reduire != null) boutons.add(reduire);
      }
      final Widget? bouton = _bouton(context, commande);
      if (bouton != null) boutons.add(bouton);
      // SALLE-CONFORT-ELEVE (pilote, 12/12/2026) : le geste standard des
      // applications de visio, a cote de la camera ; l'enseignant garde sa
      // ligne du tiroir « Plus » (CHANGER-CAMERA-2).
      final Future<String?> Function()? changer = actions.onChangerCamera;
      if (commande == CommandeDock.camera &&
          bouton != null &&
          changer != null &&
          cameraAllumee &&
          !rond &&
          vue.role == RoleSeance.eleve) {
        boutons.add(BoutonChangerCamera(geste: changer, nom: _nommee));
      }
    }
    if (!commandesRendues.contains(CommandeDock.quitter)) {
      boutons.addAll(avantQuitter);
      if (plus != null) boutons.add(plus!);
    }
    // SALLE-CONFORT-ELEVE : la phrase d'un echec du changement de camera se
    // pose au-dessus de la barre.
    Widget hote(Widget barre) =>
        boutons.any((Widget b) => b is BoutonChangerCamera)
        ? HotePhraseCamera(child: barre)
        : barre;
    // SALLE-1E (14) : plus rien a commander (apres la fin, seul dans la
    // salle : la sortie est sur la scene) : ni pilule vide ni point.
    if (boutons.isEmpty && statutCamera == null) {
      return const SizedBox.shrink();
    }
    // Ordinateur (plan du 26/10/2026) : les tuiles nommees se posent dans la
    // barre sombre de la salle, sans pilule.
    if (rond) {
      // Fiche 1, ligne 4 : la pilule sombre de l'appel, les disques nommes
      // centres ; texte agrandi, elle passe sur deux rangees.
      // Pilote C2 : la pilule sombre dans les deux themes, disques clairs.
      // SALLE-UN-SEUL-CORPS (directeur, 11/12/2026) : la pilule prend la
      // surface du theme courant (claire ou sombre), plus de couche sombre
      // imposee.
      return Center(
        heightFactor: 1,
        child: DecoratedBox(
          key: const ValueKey<String>('dock-seance'),
          decoration: palette.surfaceRaised.decoration(
            borderRadius: AppRadius.arrondiLg,
            side: palette.borderHairline.asBorderSide(),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: SurfaceTuilesSalle(
              surface: palette.surfaceRaised,
              rond: true,
              marge: AppSpacing.sm,
              // Ligne 14 : a 320 en texte x2, les noms se reduisent a
              // l'icone, jamais les disques.
              sansNom:
                  MediaQuery.sizeOf(context).width < 360 &&
                  MediaQuery.textScalerOf(context).scale(1) > 1.5,
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.start,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: boutons,
              ),
            ),
          ),
        ),
      );
    }
    if (nommee && colonne) {
      return Column(
        key: cleDock,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.sm,
        children: boutons,
      );
    }
    if (nommee) {
      return hote(
        Wrap(
          key: const ValueKey<String>('dock-seance'),
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: boutons,
        ),
      );
    }
    final double ecart = telephone ? AppSpacing.md : AppSpacing.lg;
    final Widget dock = DecoratedBox(
      key: const ValueKey<String>('dock-seance'),
      decoration: palette.piluleSalle.decoration(
        borderRadius: AppRadius.arrondiFull,
      ),
      child: Padding(
        // Au telephone, 4 : les cinq boutons de l'enseignant (4 x 56, Quitter
        // 72, ecarts 12) tiennent en une rangee a 390 avec la marge de 16.
        padding: EdgeInsets.all(telephone ? AppSpacing.xs : AppSpacing.sm),
        // Les boutons gardent leur taille a toute echelle de texte ; si la
        // rangee ne tient plus en largeur, la pilule passe sur deux rangees,
        // toujours sans mot (directeur, 24/10/2026).
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: ecart,
          runSpacing: ecart,
          children: boutons,
        ),
      ),
    );
    final Widget pilule = Center(heightFactor: 1, child: dock);
    if (statutCamera == null) return hote(pilule);
    // Q-S1 : le statut est une ligne de texte d'etat discret au-dessus de la
    // pilule, ecart 8.
    return hote(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[statutCamera, Ecart.vSm, pilule],
      ),
    );
  }
}

/// SALLE-CONFORT-ELEVE : « Changer de camera » dans la barre de l'eleve,
/// juste apres la camera. Meme composant que les autres commandes
/// ([BoutonAppel]) ; [geste] rend la phrase de l'echec, ou `null`. La phrase
/// se pose au-dessus de la barre, dans [HotePhraseCamera] (la camera d'avant
/// reste allumee) ; on peut toujours reessayer, le bouton n'est jamais grise.
class BoutonChangerCamera extends StatefulWidget {
  const BoutonChangerCamera({
    required this.geste,
    this.nom = false,
    super.key = cle,
  });

  final Future<String?> Function() geste;

  /// Vrai : le nom sous l'icone (tablette large, colonne nommee).
  final bool nom;

  /// La cle du bouton (tests, captures).
  static const Key cle = ValueKey<String>('bouton-changer-camera');

  /// La cle de la phrase d'echec.
  static const Key cleEchec = ValueKey<String>('changer-camera-echec');

  @override
  State<BoutonChangerCamera> createState() => _EtatBoutonChangerCamera();
}

class _EtatBoutonChangerCamera extends State<BoutonChangerCamera> {
  bool _enCours = false;

  Future<void> _changer() async {
    if (_enCours) return;
    final ValueChanged<String?>? poser = _PhraseCamera.de(context);
    poser?.call(null);
    _enCours = true;
    final String? echec = await widget.geste();
    _enCours = false;
    if (mounted) poser?.call(echec);
  }

  @override
  Widget build(BuildContext context) => BoutonAppel(
    icone: AppIcons.reconnexion,
    libelle: t.salle.seance.commandes.changerCamera,
    nom: widget.nom ? t.salle.seance.commandes.changerCamera : null,
    onPress: () => unawaited(_changer()),
  );
}

class _PhraseCamera extends InheritedWidget {
  const _PhraseCamera({required this.poser, required super.child});

  final ValueChanged<String?> poser;

  static ValueChanged<String?>? de(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_PhraseCamera>()?.poser;

  @override
  bool updateShouldNotify(_PhraseCamera ancien) => false;
}

/// Pose, au-dessus de la barre de l'eleve, la phrase d'un echec de
/// [BoutonChangerCamera] ; elle se retire d'elle-meme. Le reste ne bouge pas.
class HotePhraseCamera extends StatefulWidget {
  const HotePhraseCamera({required this.child, super.key});

  final Widget child;

  @override
  State<HotePhraseCamera> createState() => _EtatHotePhraseCamera();
}

class _EtatHotePhraseCamera extends State<HotePhraseCamera> {
  String? _echec;
  Timer? _fin;

  void _poser(String? echec) {
    _fin?.cancel();
    if (!mounted) return;
    setState(() => _echec = echec);
    if (echec != null) {
      _fin = Timer(AppMouvement.alerteChronoBreve * 4, () {
        if (mounted) setState(() => _echec = null);
      });
    }
  }

  @override
  void dispose() {
    _fin?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String? echec = _echec;
    return _PhraseCamera(
      poser: _poser,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (echec != null) ...<Widget>[
            FondStatutSalle(
              child: Semantics(
                key: BoutonChangerCamera.cleEchec,
                liveRegion: true,
                child: Text(echec, textAlign: TextAlign.center),
              ),
            ),
            Ecart.vSm,
          ],
          widget.child,
        ],
      ),
    );
  }
}

/// Le bouton « Plus » de la pilule d'appel : il ouvre les Commandes.
class BoutonPlusAppel extends StatelessWidget {
  const BoutonPlusAppel({
    required this.onPress,
    this.ouvert = false,
    this.focusNode,
    this.nom,
    super.key = cle,
  });

  /// Le nom sous le bouton, sur ordinateur ([BoutonAppel.nom]).
  final String? nom;

  /// La cle du bouton.
  static const Key cle = ValueKey<String>('bouton-plus-appel');

  final VoidCallback onPress;

  /// Le panneau des Commandes est ouvert.
  final bool ouvert;

  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => BoutonAppel(
    icone: AppIcons.plusCommandes,
    libelle: t.salle.seance.commandes.declencheur,
    libelleSemantique: t.salle.seance.commandes.declencheurSemantique,
    selectionne: ouvert,
    focusNode: focusNode,
    nom: nom,
    retenu: nom == null ? null : ouvert,
    onPress: onPress,
  );
}

/// MICRO-AVANT-ENSEIGNANT (directeur, 11/11/2026) : « Votre micro s'ouvrira
/// quand votre enseignant sera là. », rendue au-dessus de la pilule a la
/// place du bouton du micro que le serveur refuserait
/// ([VueSeance.texteMicroEnAttente]). Un texte d'etat non interactif, lu avant le dock ; annonce par le lecteur
/// d'ecran quand il apparait, et centre parce qu'il parle de la pilule qu'il
/// surmonte.
///
/// Il porte son propre fond (la surface des pilules de la salle, opaque) : a
/// 320 points en texte x2, le dock flotte sur le support, et une phrase sans
/// fond s'y melerait au texte qu'elle recouvre.
class StatutMicroEnAttente extends StatelessWidget {
  const StatutMicroEnAttente({required this.texte, super.key});

  final String texte;

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: const ValueKey<String>('statut-micro-en-attente'),
    child: FondStatutSalle(
      child: Semantics(
        liveRegion: true,
        child: Text(texte, textAlign: TextAlign.center),
      ),
    ),
  );
}

/// Le fond des phrases d'etat de la salle : la surface des pilules (opaque),
/// un filet qui la detache d'un support de meme couleur, et l'encre de cette
/// surface pour le texte ([child]). Partage par [StatutMicroEnAttente] (RUBAN-TELEPHONE).
class FondStatutSalle extends StatelessWidget {
  const FondStatutSalle({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppColorPair surface = palette.surfaceRaised;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppPage.largeurEtatVide),
      child: DecoratedBox(
        decoration: surface.decoration(
          borderRadius: AppRadius.arrondiLg,
          side: palette.borderHairline.asBorderSide(),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: DefaultTextStyle.merge(
            textAlign: TextAlign.center,
            style: surface.applyTo(
              Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Le bouton Micro du dock. Micro bloque par le systeme
/// ([VueSeance.microBloque], P09) : le geste ouvre la feuille « micro
/// bloque » au lieu de basculer le micro, le bouton reste « coupe » et, a la
/// fermeture, le focus revient ici (UX_REVIEW U5, W2 2.4.3).
class _BoutonMicro extends StatefulWidget {
  const _BoutonMicro({
    required this.vue,
    required this.actions,
    required this.microOuvert,
    required this.onMicro,
    this.enCours = false,
    this.nom,
    this.nomCoupe,
    this.raccourci,
  });

  /// La touche montree dans l'infobulle ([BoutonAppel.raccourci]).
  final String? raccourci;

  final VueSeance vue;
  final ActionsSeance actions;
  final bool microOuvert;

  /// Voir [BoutonAppel.enCours].
  final bool enCours;
  final VoidCallback onMicro;
  final String? nom;

  /// Le nom peint quand le micro est coupe (telephone : « Micro coupé ») ;
  /// `null` : [nom].
  final String? nomCoupe;

  @override
  State<_BoutonMicro> createState() => _BoutonMicroState();
}

class _BoutonMicroState extends State<_BoutonMicro> {
  final FocusNode _focus = FocusNode(debugLabel: 'bouton-micro');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<void> _ouvrirFeuille() async {
    await ouvrirFeuilleMicroBloque(
      context,
      vue: widget.vue,
      actions: widget.actions,
    );
    if (mounted) _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final VueSeance vue = widget.vue;
    // Guidee (Q1) : « Parler » en disque plein.
    final bool colore = vue.dockColore;
    // Bloque : jamais montre ouvert (P09.6).
    final bool ouvert = widget.microOuvert && !vue.microBloque;
    // Le mot d'etat (ETATS-BTN-1) : « Micro ouvert » / « Micro coupe », en
    // standard comme en guidee ; le nom de la commande (« Micro », « Parler »
    // en guidee) reste dit par l'indisponibilite (reconnexion) et par l'acte
    // lu.
    final String libelle = ouvert ? t.salle.microOuvert : t.salle.microCoupe;
    final Widget bouton = BoutonAppel(
      key: const ValueKey<String>('bouton-micro'),
      focusNode: _focus,
      icone: ouvert ? AppIcons.micro : AppIcons.microCoupe,
      bascule: ouvert,
      enCours: widget.enCours,
      libelle: libelle,
      libelleSemantique:
          vue.libelleIndisponible(
            colore ? t.salle.seance.parler : t.salle.micro,
          ) ??
          (ouvert ? t.salle.fermerMicro : t.salle.ouvrirMicro),
      actif: vue.commandesPublicationActives,
      // SALLE-UN-SEUL-CORPS : plus de vert ; ouvert, le violet de marque.
      fond: FondBoutonAppel.surface,
      nom: ouvert ? widget.nom : widget.nomCoupe ?? widget.nom,
      raccourci: widget.raccourci,
      onPress: vue.microBloque ? _ouvrirFeuille : widget.onMicro,
    );
    if (!ouvert) return bouton;
    return TemoinBoutonMicro(rond: widget.nom == null, child: bouton);
  }
}

/// SALLE-L14-L15 (PDF du 01/12 p. 2 : « ajouter un petit effet quand le micro
/// est allume pour permettre de le voir d'un coup en plus de la couleur
/// violette qui disparait ») : sur le bouton Micro ouvert, trois barres qui
/// suivent la voix dans une pastille au coin, et, quand la personne parle, un
/// anneau autour du bouton rond (comme Google Meet). Rien ne change de place ni
/// de taille : la pastille et l'anneau sont peints par-dessus le bord. L'etat
/// reste dit par le mot et l'icone (« Micro ouvert »), jamais par la couleur
/// seule ; la pastille n'est pas lue (elle redirait le meme etat).
class TemoinBoutonMicro extends StatelessWidget {
  /// Pose le temoin sur [child] ; [rond] : le bouton est un disque (anneau).
  const TemoinBoutonMicro({
    required this.child,
    this.rond = true,
    this.voix = true,
    super.key,
  });

  /// SALLE-UN-SEUL-CORPS : faux pour la camera allumee : la meme pastille,
  /// barres au repos, sans anneau (rien a entendre).
  final bool voix;

  /// Le bouton Micro.
  final Widget child;

  /// Vrai : le bouton est un disque, l'anneau en suit le bord.
  final bool rond;

  /// La pastille des barres (tests).
  static const Key clePastille = ValueKey<String>('bouton-micro-voix');

  /// SALLE-UN-SEUL-CORPS : la meme pastille sur la camera allumee (tests).
  static const Key clePastilleCamera = ValueKey<String>('bouton-camera-signe');

  /// L'anneau de la voix (tests).
  static const Key cleAnneau = ValueKey<String>('bouton-micro-anneau');

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final Duration duree = AppMouvement.duree(context, AppMouvement.apparition);
    Widget temoin(bool parle) => Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        child,
        if (rond && voix)
          PositionedDirectional(
            start: -AppSpacing.xs,
            top: -AppSpacing.xs,
            end: -AppSpacing.xs,
            bottom: -AppSpacing.xs,
            child: IgnorePointer(
              child: AnimatedOpacity(
                key: cleAnneau,
                opacity: parle ? 1 : 0,
                duration: duree,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: palette.surfaceSuccess.background,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        PositionedDirectional(
          top: -AppSpacing.xs,
          end: -AppSpacing.xs,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: DecoratedBox(
                key: voix ? clePastille : clePastilleCamera,
                decoration: palette.surfaceSuccess.decoration(
                  borderRadius: AppRadius.arrondiFull,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  child: BarresVoix(
                    couleur: palette.surfaceSuccess.onBackground,
                    parle: parle,
                    hauteur: AppSpacing.sm,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    if (!voix) return temoin(false);
    return VoixLocale(builder: (BuildContext _, bool parle) => temoin(parle));
  }
}
