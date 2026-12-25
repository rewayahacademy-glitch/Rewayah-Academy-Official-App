// Ce que `/salle` donne a la salle de seance et qu'elle n'avait qu'en
// demonstration -- la vraie video, la vraie page du Coran, et les gestes du
// zoom.
//
// Meme forme que `PorteeSupportRecu` : la salle de seance reste pure (elle ne
// lit aucun moteur), `/salle` pose la portee autour d'elle. Absente
// (demonstration, tests d'ecran) : rien ne change, l'aplat et la page neutre
// restent.

import 'package:flutter/widgets.dart';

import '../../core/video/video_camarades.dart';
import '../../core/video/video_session_provider.dart';
import '../../core/video/video_sobre.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/cadre_visage.dart';
import '../salle/vue_salle.dart';
import 'marque_chrono.dart';
import 'panneau_bibliotheque_salle.dart' show SupportBibliotheque;
import 'pilote_dynamique.dart' show PiloteDynamique;
import 'vue_seance.dart';

/// Les paliers du zoom local de la page : 100, 125, 150 et 200 %.
const List<double> paliersZoom = <double>[1, 1.25, 1.5, 2];

/// Le palier au-dessus de [zoom], ou `null` au dernier : le bouton n'est
/// alors pas rendu (jamais grise).
double? palierSuivant(double zoom) {
  for (final double p in paliersZoom) {
    if (p > zoom + 0.001) return p;
  }
  return null;
}

/// Le palier au-dessous de [zoom], ou `null` au premier.
double? palierPrecedent(double zoom) {
  for (final double p in paliersZoom.reversed) {
    if (p < zoom - 0.001) return p;
  }
  return null;
}

/// Le zoom d'un pincement, borne aux paliers extremes.
double zoomBorne(double zoom) =>
    zoom.clamp(paliersZoom.first, paliersZoom.last).toDouble();

/// Ce que la scene montre, UN seul etat pour toute la salle, a la place des
/// drapeaux croises.
enum ModeScene {
  /// Les visages, en grille.
  classe,

  /// Une page (Coran, livret, autre document).
  document,

  /// Le tableau blanc.
  tableau,
}

/// La demande « voir la classe » telle que `/salle` la pose dans
/// [PorteeMediaSalle.scenePremierPlan]. Le tableau ouvert la tient fermee ;
/// sinon le choix de la personne ([choix], `null` : rien choisi), et sans
/// choix, la classe quand rien n'est presente ([pagePresentee]). Comportement
/// inchange (avant : `_scenePremierPlan` de `salle_page.dart`).
bool voirLaClasse({
  required bool tableauOuvert,
  required bool pagePresentee,
  bool? choix,
}) => !tableauOuvert && (choix ?? !pagePresentee);

/// Le mode de la scene, calcule a UN seul endroit.
///
/// - [sceneDisponible] : la salle fournit une scene video (`/salle`) ;
/// - [voirLaClasse] : la classe est demandee au premier plan ([voirLaClasse]) ;
/// - [tableau] : ce qui est montre est un tableau (libre ou support masque) ;
/// - [surfaceMontree] : une page ou un tableau est a montrer.
///
/// Une scene disponible et demandee, ou rien a montrer : [ModeScene.classe].
/// Sinon le tableau ou le document. Sans scene ni surface (diapositive de
/// demonstration, rien de partage), [ModeScene.document] : la zone du support
/// garde son propre rendu.
ModeScene calculerModeScene({
  required bool sceneDisponible,
  required bool voirLaClasse,
  required bool surfaceMontree,
  required bool tableau,
}) {
  if (sceneDisponible && (voirLaClasse || !surfaceMontree)) {
    return ModeScene.classe;
  }
  return tableau ? ModeScene.tableau : ModeScene.document;
}

/// CAMARADES : « la vraie video, c'est seulement celui qui recite ; sinon on ne
/// voit que sa photo. »
///
/// LA regle d'affichage de la salle, a UN seul endroit : la video de [identite]
/// est-elle montree a la personne qui regarde ([vue]) ?
///
/// - chez un eleve ([RoleSalle.eleve]) : sa propre image, l'enseignant qui
/// conduit (role signe par le serveur), et le camarade qui recite ([recitant])
/// ; tout autre camarade est montre par sa photo, ou sa couleur et son initiale
/// (`CadreVisage`), jamais par sa camera ;
/// - chez l'enseignant, le tuteur qui assiste, le controleur et la direction :
/// rien ne change.
///
/// Le moteur tient la meme regle ([videoRecue]) et ne s'abonne pas a la camera
/// d'un camarade qui ne recite pas : l'ecran ne cache pas une image recue, il
/// ne la recoit pas.
///
/// [scene] porte ce que la salle montre (support ou tableau a l'ecran, parole
/// donnee) ; c'est LA politique de `video_sobre.dart`. Support ou tableau a
/// l'ecran : les vignettes des eleves montrent l'avatar et le halo de la
/// parole, sauf l'eleve qui a la parole. Un eleve a la parole : lui seul est en
/// video, avec l'enseignant.
bool videoMontree(
  VueSalle vue,
  String identite, {
  String? recitant,
  SceneVideo scene = SceneVideo.ordinaire,
}) {
  for (final ParticipantSalle p in vue.participantsListes) {
    if (p.identite == identite) {
      return videoRecue(
        regardEleve: vue.role == RoleSalle.eleve,
        local: p.estLocal,
        roleDistant: p.role,
        identite: p.identite,
        recitant: recitant,
        scene: scene,
      );
    }
  }
  // Inconnu de la vue : rien a montrer chez un eleve.
  return vue.role != RoleSalle.eleve;
}

/// La portee des medias reels de `/salle`.
class PorteeMediaSalle extends InheritedWidget {
  const PorteeMediaSalle({
    required super.child,
    this.video,
    this.parle,
    this.identiteVignette,
    this.page,
    this.onZoom,
    this.scene,
    this.scenePremierPlan = false,
    this.onBasculerScene,
    this.actionScene,
    this.marques = const <MarqueChrono>[],
    this.pilote,
    this.presenceEnSalle = false,
    this.boutonEleves,
    this.alerte,
    this.numeroAlerte = 0,
    this.pleinCadre = false,
    this.eleves,
    this.onPagePrecedente,
    this.onPageSuivante,
    this.photoVignette,
    this.supports = const <SupportBibliotheque>[],
    this.messageEleves,
    this.pageEnErreur = false,
    this.cadre,
    this.identiteRecitant,
    this.identiteMoi,
    super.key,
  });

  /// LE cadre vivant d'une personne de la salle par son identite (son image,
  /// son micro, sa parole), le meme que celui de la grille, ou `null` : la
  /// personne n'est pas dans la salle. [libelleNom] : ce que le lecteur d'ecran
  /// dit a la place du nom ; [coin] : un signe pose dans le cadre ; [detache] :
  /// le filet qui detache un cadre pose seul sur la page. Absent
  /// (demonstration) : la vignette se compose elle-meme avec [CadreVisage].
  final Widget? Function(
    String identite, {
    String? libelleNom,
    Widget? coin,
    bool detache,
  })?
  cadre;

  /// L'identite de l'eleve qui recite, ou `null`. La capsule de l'enseignant au
  /// telephone le montre en mode Document ou Tableau ; la bande de cote de
  /// l'eleve le montre apres l'enseignant.
  final String? identiteRecitant;

  /// L'identite de la personne devant l'ecran, pour son temoin du micro (barres
  /// de voix) ; `null` : pas de temoin vivant.
  final String? identiteMoi;

  final String? photoVignette;

  /// Plan de composition du 26/10/2026 : ce que la Bibliotheque de la salle
  /// peut presenter maintenant (aujourd'hui le Coran seul), panneau de
  /// droite sur ordinateur.
  final List<SupportBibliotheque> supports;

  /// Plan de composition du 26/10/2026 : la page presentee ne se lit pas
  /// (erreur, corpus absent). La capsule video du telephone ne se pose pas
  /// par-dessus un constat a lire et son « Reessayer ».
  final bool pageEnErreur;

  /// Le dernier echec d'une action du panneau Eleves (rappel discret), dit
  /// sous son titre, ou `null`.
  final String? messageEleves;

  /// La scene video de `/salle`, ou `null`.
  final Widget? scene;

  /// La scene prend l'espace principal, a la place de la page.
  final bool scenePremierPlan;

  /// Toucher la vignette met la scene au premier plan ; « Revenir a la
  /// page » la renvoie. `null` : rien a basculer (aucune page derriere).
  final VoidCallback? onBasculerScene;

  /// Le bouton de coin de la scene au premier plan, a la place de
  /// « Revenir a la page » : l'enseignant sans page ouvre le Coran.
  final ({String libelle, VoidCallback onPress})? actionScene;

  /// Standard des commandes d'appel : au telephone, le bouton rond « Eleves »
  /// de l'enseignant (icone personnes, pastille du nombre), en haut a droite a
  /// cote de la vignette, ou `null`.
  final ({int nombre, VoidCallback onPress})? boutonEleves;

  /// Ce qui flottait en pastilles a cote de la barre (sa propre presence quand
  /// elle s'ecarte de « En salle », section 6.6 ; l'eleve qui recite) rentre
  /// dans la Dynamique chrono, en marques.
  final List<MarqueChrono> marques;

  /// La file des alertes et les marques de la barre (arrivees, appel,
  /// recitation, pause), ou `null` (demonstration).
  final PiloteDynamique? pilote;

  /// La presence de la personne est confirmee par le serveur. La pilule d'etat
  /// dit alors « En salle » a la place de « En ligne », et [marques] ne le
  /// repetent pas : un seul mot pour un seul etat.
  final bool presenceEnSalle;

  /// S0.2 : ce qui se dit sous l'en-tete, seulement quand il y a lieu (le
  /// refus de la camera, D14), ou `null`.
  final Widget? alerte;

  /// Change a chaque essai : le meme message, au second essai refuse, est un
  /// nouveau message.
  final int numeroAlerte;

  /// S0.2 : la salle de `/salle` en plein cadre : en-tete sur une ligne,
  /// commandes en surimpression, scene sur toute la hauteur restante.
  final bool pleinCadre;

  /// S0.2 : le contenu du panneau Eleves de l'enseignant (colonne ou
  /// panneau) : la presence (J3) et le roster reel, ou `null`.
  final Widget? eleves;

  /// S0.2 : les deux grandes fleches de page, a mi-hauteur de chaque cote de la
  /// page ; `null` aux bornes, ou pour qui ne tourne pas la page.
  final VoidCallback? onPagePrecedente;
  final VoidCallback? onPageSuivante;

  /// Le rendu reel de la camera d'un participant, par son identite (le
  /// `profile_id`), ou `null` : camera coupee ou pas encore recue.
  final Widget? Function(String identite)? video;

  /// La parole d'un participant par son identite (vrai : du son sort de son
  /// micro), pour l'anneau des cadres du ruban. Seul le cadre l'ecoute : la
  /// page ne se reconstruit pas a chaque changement d'orateur. `null` : pas
  /// d'anneau.
  final Stream<bool> Function(String identite)? parle;

  /// L'identite montree dans la vignette : l'enseignant chez l'eleve, sa
  /// propre image chez l'enseignant.
  final String? identiteVignette;

  /// Le rendu de la page fixe presentee (la page Madina), a la place de la
  /// page neutre.
  final Widget Function(SupportPageFixe page)? page;

  /// Le zoom voulu par un pincement ou un double toucher (retour a 100 %).
  final ValueChanged<double>? onZoom;

  static PorteeMediaSalle? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PorteeMediaSalle>();

  /// La video de la vignette, ou `null`.
  static Widget? videoVignette(BuildContext context) {
    final PorteeMediaSalle? portee = de(context);
    final String? identite = portee?.identiteVignette;
    if (portee == null || identite == null) return null;
    return portee.video?.call(identite);
  }

  // Les pistes changent sans que les rappels changent : la portee se relit
  // a chaque reconstruction de `/salle`.
  @override
  bool updateShouldNotify(PorteeMediaSalle ancien) => true;
}

/// Au telephone, l'action de la scene (« Ouvrir le Coran ») est posee PAR la
/// scene elle-meme, sous la phrase d'attente quand personne n'est la, au centre
/// de la video sinon, au lieu d'etre centree par-dessus la phrase d'attente («
/// aucun element ne recouvre un contenu a lire »). Seul le telephone plein
/// ecran la fournit ; l'ordinateur pose son action a part
/// (`zone_support.dart`).
class ActionSousLaScene extends InheritedWidget {
  const ActionSousLaScene({
    required this.action,
    required super.child,
    super.key,
  });

  /// L'action, son libelle et son geste.
  final ({String libelle, VoidCallback onPress}) action;

  /// La cle du bouton (tests, captures).
  static const Key cleBouton = ValueKey<String>('action-scene');

  /// Le seul bouton plein de la scene, pour [action] (K-56) : le meme, que
  /// la scene le pose sous la phrase d'attente ou au centre de la video.
  static Widget bouton(({String libelle, VoidCallback onPress}) action) =>
      ActionPrincipale(
        key: cleBouton,
        libelle: action.libelle,
        pleineLargeur: false,
        onPress: action.onPress,
      );

  /// [action] avec le geste de la Bibliotheque de l'appareil quand il existe ;
  /// le libelle reste celui de la salle.
  static ({String libelle, VoidCallback onPress})? avecGeste(
    ({String libelle, VoidCallback onPress})? action,
    VoidCallback? geste,
  ) => action == null || geste == null
      ? action
      : (libelle: action.libelle, onPress: geste);

  /// L'action fournie au-dessus de [context], ou `null`.
  static ({String libelle, VoidCallback onPress})? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ActionSousLaScene>()?.action;

  @override
  bool updateShouldNotify(ActionSousLaScene ancien) =>
      ancien.action.libelle != action.libelle ||
      ancien.action.onPress != action.onPress;
}

/// Au-dessus de la scene de l'enseignant au telephone. [couchee] : le telephone
/// est couche, la hauteur manque ; la grille prend tout, ses pages passent sur
/// le cote, et « Bibliothèque » quitte le dessous de la grille pour la petite
/// capsule. Toujours pose, debout compris : tourner le telephone ne recree
/// aucune image.
class SceneCouchee extends InheritedWidget {
  const SceneCouchee({
    required this.couchee,
    required super.child,
    this.enFile = false,
    super.key,
  });

  final bool couchee;

  /// Telephone debout, sous le tableau : quand les visages ne tiennent pas
  /// tous, une seule rangee qu'on fait glisser.
  final bool enFile;

  static bool enFileDe(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SceneCouchee>()?.enFile ??
      false;

  /// Le plus petit cote d'un visage : celui dont la largeur (4/3) laisse
  /// encore ecrire le prenom ([CadreVisage.seuilNom]).
  static const double coteMin = CadreVisage.seuilNom * 3 / 4;

  static bool de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SceneCouchee>()?.couchee ??
      false;

  @override
  bool updateShouldNotify(SceneCouchee ancien) =>
      ancien.couchee != couchee || ancien.enFile != enFile;
}
