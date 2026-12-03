// VIDEO-SOBRE (directeur, 30/11/2026, `docs/current/DECISION-VIDEO-SOBRE-2026-11-30.md`) :
// payer le strict minimum a LiveKit sans abimer la voix ni les supports.
//
// LiveKit facture surtout le volume ENVOYE aux participants (Go), pas les
// minutes. Ce fichier porte les regles du lot, pures, sans SDK :
//
// - qui RECOIT les videos des autres (regle 7 et regle technique : une
//   vignette qui montre la photo ne recoit plus la piste) ;
// - quand la camera de cet appareil se FERME d'elle-meme (regles 4, 5, 6) ;
// - les deux points qui attendent la decision du directeur : la taille
//   maximale (regle 1, [tailleVideoSalle]) et l'eleve qui ne parle pas
//   (regle 3, [regleEleveSilencieux]). Tant qu'il n'a pas tranche, ils
//   gardent le comportement d'avant ce lot.
//
// Le moteur (`LiveKitSessionProvider`) applique ces regles ; l'ecran de la
// salle lui dit ce qui est a l'ecran ([SituationVideo]) ; les tests les
// tiennent (`test/core/video/video_sobre_test.dart`).
//
// **La voix n'est jamais concernee** (reglages D15 et voix du 11/11/2026) :
// aucun micro n'est touche ici, aucun son recu n'est desabonne. Les
// supports (documents, tableau blanc) ne passent pas par la video : rien ici
// ne les floute.

import 'package:flutter/foundation.dart';

/// Ce que l'ecran de la salle dit au moteur, a chaque changement : ce qui est
/// a l'ecran de CET appareil, et ce que la personne y fait.
///
/// Rien n'y decide d'un droit : le droit de publier reste dans le jeton signe
/// par le serveur. La situation dit seulement ce qui est montre, pour que le
/// moteur ne recoive que ce qui s'affiche et ferme ce qui ne sert plus.
@immutable
class SituationVideo {
  /// Cree une situation.
  const SituationVideo({
    required this.salleALEcran,
    this.supportALEcran = false,
    this.supportPartageParMoi = false,
    this.tableauOuvertParMoi = false,
  });

  /// La salle n'est plus a l'ecran : la personne regarde un autre ecran de
  /// l'application (salle reduite, barre « Seance toujours en direct »).
  /// L'appel continue : le micro et le son recu ne changent pas.
  const SituationVideo.horsSalle()
    : salleALEcran = false,
      supportALEcran = false,
      supportPartageParMoi = false,
      tableauOuvertParMoi = false;

  /// Vrai quand l'ecran de la salle (`/salle`) est affiche.
  final bool salleALEcran;

  /// Vrai quand un support ou le tableau blanc occupe la scene de cet
  /// appareil (modes Document et Tableau de `MODES-AFFICHAGE.md`) : les
  /// visages n'y sont que des vignettes, qui montrent la photo (regle 7).
  /// Faux en mode Classe (les visages en grille).
  final bool supportALEcran;

  /// Vrai quand cette personne presente un support a la classe (regle 4).
  final bool supportPartageParMoi;

  /// Vrai quand cette personne a ouvert le tableau blanc pour la classe
  /// (regle 5).
  final bool tableauOuvertParMoi;

  @override
  bool operator ==(Object other) =>
      other is SituationVideo &&
      other.salleALEcran == salleALEcran &&
      other.supportALEcran == supportALEcran &&
      other.supportPartageParMoi == supportPartageParMoi &&
      other.tableauOuvertParMoi == tableauOuvertParMoi;

  @override
  int get hashCode => Object.hash(
    salleALEcran,
    supportALEcran,
    supportPartageParMoi,
    tableauOuvertParMoi,
  );

  @override
  String toString() =>
      'SituationVideo(salle: $salleALEcran, support a l ecran: '
      '$supportALEcran, je partage: $supportPartageParMoi, tableau: '
      '$tableauOuvertParMoi)';
}

/// Pourquoi la camera de cet appareil s'est fermee d'elle-meme (journal du
/// developpeur, tests). Aucune n'est un geste de la personne.
enum RaisonCameraFermee {
  /// Regle 4 : la personne vient de partager un support.
  support,

  /// Regle 5 : la personne vient d'ouvrir le tableau blanc.
  tableau,

  /// Regle 6 : la salle a quitte l'ecran (autre ecran de l'application).
  horsSalle,

  /// Regle 6 : l'application est passee en arriere-plan (onglet cache,
  /// ecran eteint, autre application).
  arrierePlan,

  /// Regle 3, quand le directeur l'aura tranchee ([regleEleveSilencieux]).
  eleveSilencieux,
}

/// Regle 7 et regle technique : cet appareil doit-il RECEVOIR les videos des
/// autres ?
///
/// - `null` : l'ecran de la salle n'a rien dit ([situation] absente :
///   observation par le tuteur, demonstration) ; la regle d'avant ce lot
///   s'applique, rien ne change ;
/// - faux : la salle n'est pas a l'ecran, l'application est en
///   arriere-plan ([auPremierPlan] faux), ou un support ou le tableau occupe
///   la scene : aucune video n'est montree, aucune n'est recue ;
/// - vrai : les visages sont a l'ecran (mode Classe) ; la regle des
///   camarades (`video_camarades.dart`) dit lesquels.
///
/// Cacher une video ne suffit pas : le moteur se DESABONNE des pistes que
/// cette regle ne recoit pas, sinon les Go seraient payes quand meme.
bool? videosAfficheesDe(
  SituationVideo? situation, {
  required bool auPremierPlan,
}) => situation == null
    ? null
    : situation.salleALEcran && auPremierPlan && !situation.supportALEcran;

/// Regles 4, 5 et 6 : la camera de cet appareil doit-elle se fermer
/// MAINTENANT, en passant de [avant] a [apres] ?
///
/// C'est un front, pas un etat : la camera se ferme au moment ou le support
/// est partage, ou le tableau s'ouvre, ou la salle quitte l'ecran. Une
/// camera rallumee a la main ensuite (regle 4 : « il peut l'allumer
/// manuellement ») reste allumee tant que rien de nouveau n'arrive.
///
/// [avant] `null` : rien n'avait encore ete dit depuis l'entree.
///
/// Rien ne rallume jamais la camera ici : ce calcul ne fait que fermer.
RaisonCameraFermee? fermetureCamera({
  required SituationVideo? avant,
  required SituationVideo apres,
}) {
  if (!apres.salleALEcran && (avant?.salleALEcran ?? true)) {
    return RaisonCameraFermee.horsSalle;
  }
  if (apres.supportPartageParMoi && !(avant?.supportPartageParMoi ?? false)) {
    return RaisonCameraFermee.support;
  }
  if (apres.tableauOuvertParMoi && !(avant?.tableauOuvertParMoi ?? false)) {
    return RaisonCameraFermee.tableau;
  }
  return null;
}

// ---------------------------------------------------------------------------
// Regle 1 : la taille maximale de la video publiee. ATTEND LA DECISION.
// ---------------------------------------------------------------------------

/// Les tailles que la decision du directeur peut retenir (regle 1 : « je
/// veux du 420p »). « 420p » n'est pas une taille standard : la question est
/// posee au directeur (`DECISION-VIDEO-SOBRE-2026-11-30.md`, questions
/// ouvertes).
///
/// Chaque taille porte la couche haute de la diffusion adaptative : largeur
/// et hauteur de capture, debit maximal (bit/s) et images par seconde. Les
/// couches basses (180p, puis 360p quand la taille le permet) restent celles
/// de D15 : le SDK n'en garde que celles qui sont plus petites que la
/// capture (`livekit_client` 2.12.0, `computeSimulcastPresets`).
enum TailleVideoSalle {
  /// 360p (640 x 360), taille toute prete de LiveKit : son debit et ses
  /// images par seconde sont ceux du prereglage du SDK
  /// (`VideoParametersPresets.h360_169`). Proposition, non decidee.
  p360(largeur: 640, hauteur: 360, debitMax: 450000, imagesParSeconde: 20),

  /// 748 x 420, sur mesure (le « 420p » dit par le directeur). Debit et
  /// images par seconde proposes entre ceux de 360p et de 540p, non
  /// decides.
  p420SurMesure(
    largeur: 748,
    hauteur: 420,
    debitMax: 600000,
    imagesParSeconde: 25,
  ),

  /// 540p (960 x 540), taille toute prete de LiveKit : debit et images par
  /// seconde du prereglage du SDK (`VideoParametersPresets.h540_169`).
  /// Proposition, non decidee.
  p540(largeur: 960, hauteur: 540, debitMax: 800000, imagesParSeconde: 25),

  /// 720p (1280 x 720), 1,2 Mbit/s, 30 images par seconde : le reglage D15
  /// en vigueur depuis le 26/10/2026 (mesure du test K4 du directeur).
  p720(largeur: 1280, hauteur: 720, debitMax: 1200000, imagesParSeconde: 30);

  const TailleVideoSalle({
    required this.largeur,
    required this.hauteur,
    required this.debitMax,
    required this.imagesParSeconde,
  });

  /// La largeur de capture, en pixels.
  final int largeur;

  /// La hauteur de capture, en pixels.
  final int hauteur;

  /// Le debit maximal de la couche haute, en bits par seconde.
  final int debitMax;

  /// Les images par seconde de la couche haute.
  final int imagesParSeconde;
}

/// LE point unique de la regle 1 : la taille maximale de la video publiee
/// par l'enseignant et par l'eleve qui parle.
///
/// **En attente de la decision du directeur** (360p, 540p ou 748 x 420 sur
/// mesure). Tant qu'elle n'est pas transmise, la valeur actuelle reste :
/// 720p, comme avant ce lot. Changer cette ligne suffit : `optionsSalle()`
/// la lit, et le test `reglages_salle_test.dart` dit ce qu'elle donne.
const TailleVideoSalle tailleVideoSalle = TailleVideoSalle.p720;

// ---------------------------------------------------------------------------
// Regle 3 : l'eleve qui ne parle pas. ATTEND LA DECISION.
// ---------------------------------------------------------------------------

/// Les deux voies posees au directeur pour la regle 3 (« l'eleve qui ne
/// parle pas, on ferme automatiquement sa camera »).
enum RegleEleveSilencieux {
  /// La decision n'est pas transmise : RIEN ne change (camera fermee a
  /// l'entree, comme depuis le 25/10/2026 ; l'eleve l'allume d'un appui).
  enAttente,

  /// Premiere voie : la camera de l'eleve reste fermee tant qu'il n'a pas
  /// la parole (le serveur dit qui recite) ; elle se ferme quand il la
  /// perd, et son bouton n'est pas rendu sans la parole. Elle ne s'ouvre
  /// jamais seule (decision du 25/10/2026).
  fermeeHorsParole,

  /// Seconde voie : la camera ouverte de l'eleve qui n'a pas la parole se
  /// ferme apres [secondesSilenceAvantFermeture] secondes sans parler. Le
  /// directeur a ete prevenu qu'elle fait clignoter les cameras a chaque
  /// pause.
  fermeeApresSilence,
}

/// LE point unique de la regle 3. **En attente de la decision du
/// directeur** : aucun comportement n'est active.
const RegleEleveSilencieux regleEleveSilencieux = RegleEleveSilencieux.enAttente;

/// Seconde voie de la regle 3 : le nombre de secondes de silence avant la
/// fermeture. `null` tant que le directeur n'a pas donne le nombre : rien
/// ne se ferme, meme si la voie est choisie.
const int? secondesSilenceAvantFermeture = null;

/// Regle 3 : le bouton de la camera de l'eleve est-il rendu ?
///
/// Seule la premiere voie ([RegleEleveSilencieux.fermeeHorsParole]) le
/// retire a l'eleve qui n'a pas la parole (un bouton qui ne peut pas aboutir
/// n'est pas rendu, jamais grise). Ailleurs, et pour tout autre role, rien
/// ne change.
bool cameraEleveOfferte({
  required bool eleve,
  required bool aLaParole,
  RegleEleveSilencieux regle = regleEleveSilencieux,
}) => !eleve || regle != RegleEleveSilencieux.fermeeHorsParole || aLaParole;

/// Regle 3 : la camera ouverte de l'eleve doit-elle se fermer maintenant ?
///
/// - [eleve] faux, ou camera deja fermee : non ;
/// - en attente de la decision : non, jamais ;
/// - premiere voie : des qu'il n'a pas la parole ;
/// - seconde voie : sans la parole, apres [secondesSilence] secondes de
///   [silence] (le temps depuis sa derniere parole, ou depuis l'ouverture de
///   sa camera) ; sans nombre decide, jamais.
///
/// L'eleve qui a la parole (il recite) garde toujours sa camera : c'est lui
/// que la classe regarde (regle 1 : « l'eleve qui parle »).
bool cameraEleveAFermer({
  required bool eleve,
  required bool cameraOuverte,
  required bool aLaParole,
  required Duration silence,
  RegleEleveSilencieux regle = regleEleveSilencieux,
  int? secondesSilence = secondesSilenceAvantFermeture,
}) {
  if (!eleve || !cameraOuverte || aLaParole) return false;
  return switch (regle) {
    RegleEleveSilencieux.enAttente => false,
    RegleEleveSilencieux.fermeeHorsParole => true,
    RegleEleveSilencieux.fermeeApresSilence =>
      secondesSilence != null && silence.inSeconds >= secondesSilence,
  };
}
