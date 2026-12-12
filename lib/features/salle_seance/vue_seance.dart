// La salle de seance unique : ce que chaque role voit.
//
// Toutes les regles de `10_classe/V/01_MATRICE_ROLES.md` (pilotage) vivent
// ICI, en getters purs : les widgets ne decident rien, ils lisent. Ni LiveKit
// ni Supabase : une `VueSeance` se construit depuis `/salle` ou depuis la
// demonstration (`lib/features/demo/seance_demo.dart`).

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

import '../../core/domain/enums.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/pause_seance/port_pause_seance.dart'
    show PauseSeance, StatutPause;
import '../../core/tc_bibliotheque/content_position.dart';
import '../../core/tc_bibliotheque/library_resource.dart';
import '../../core/tc_classe/roster_classe_vm.dart';
import '../../core/tc_groupe/group_summary_vm.dart' show TitreEnseignant;
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/chrono_seance.dart' show BornesChrono;
import '../../core/tc_outils/annotation_layer.dart'
    show OutilTrait, TraitVectoriel;
import '../../core/theme/app_gabarit.dart';
import '../../core/video/seuils_reseau.dart' show EtatReseau;
import '../salle/vue_salle.dart';
import '../salle_enseignant/partage_support.dart' show PartageSupport;

/// Le role effectif devant l'ecran : colonnes ES, IG et EN de la matrice.
enum RoleSeance {
  /// Eleve en interface standard (CLV-04).
  eleve,

  /// Eleve en Interface guidee (CLV-05), mode `InterfaceMode.enfant`.
  guidee,

  /// Enseignant (CLV-06 a 08, 10).
  enseignant;

  /// Le role du JETON et le mode d'interface lu dans le theme donnent le role
  /// effectif. Tout autre role du jeton (tuteur observateur, controleur,
  /// administration, inconnu) rend `null` : la salle garde son ancien rendu.
  static RoleSeance? resoudre(RoleSalle role, InterfaceMode mode) =>
      switch (role) {
        RoleSalle.enseignant => RoleSeance.enseignant,
        RoleSalle.eleve =>
          mode == InterfaceMode.enfant ? RoleSeance.guidee : RoleSeance.eleve,
        _ => null,
      };

  /// Vrai pour les deux vues d'eleve.
  bool get estEleve => this != RoleSeance.enseignant;
}

/// L'horloge de la seance, vue de l'enseignant seulement.
@immutable
sealed class HorlogeSeance {
  const HorlogeSeance();
}

/// Il reste [minutes] minutes avant l'heure de fin prevue.
///
/// Jamais negatif (P11) : apres l'heure de fin, c'est [HorlogeDepassee]. Les
/// adaptateurs bornent a 0 ce que le moteur leur donne.
final class HorlogeRestante extends HorlogeSeance {
  const HorlogeRestante(this.minutes) : assert(minutes >= 0);
  final int minutes;
}

/// L'heure de fin est passee : « La seance se poursuit. », texte simple.
final class HorlogeDepassee extends HorlogeSeance {
  const HorlogeDepassee();
}

/// L'etat de la connexion de celui qui regarde (P05, P06, lot CL-7).
///
/// Tout vient du moteur ou du serveur (BR-1) : l'ecran ne detecte rien
/// lui-meme et ne tient aucune minuterie.
enum ConnexionSeance {
  /// Lien sain.
  enLigne,

  /// Room connectee, qualite degradee : jamais « hors ligne » (P06.5).
  reseauFaible,

  /// Lien perdu, le moteur retablit la connexion.
  reconnexion,

  /// La coupure vient d'etre refermee (etat transitoire).
  retablie,

  /// Le moteur a renonce a retablir la connexion.
  echec,

  /// L'appareil n'a plus de reseau (confirme par le moteur).
  horsLigne;

  /// La room est connectee : la pastille dit « En ligne ».
  bool get etablie =>
      this == enLigne || this == reseauFaible || this == retablie;
}

/// Statut d'un inscrit pendant la seance. Jamais « present » ni « absent »
/// avant la consolidation par le serveur (I-6).
enum StatutEleveSeance { connecte, pasEncoreConnecte, connexionInterrompue }

/// La fiche d'un eleve, panneau Eleves (CLV-07), enseignant seulement.
@immutable
class FicheEleveSeance {
  const FicheEleveSeance({
    required this.niveau,
    required this.objectifActuel,
    required this.derniereSeance,
    required this.aReprendre,
    required this.presenceRecente,
    required this.travailActuel,
  });

  final String niveau;
  final String objectifActuel;
  final String derniereSeance;
  final String aReprendre;
  final String presenceRecente;
  final String travailActuel;
}

/// Un inscrit de la Classe.
@immutable
class EleveSeance {
  const EleveSeance({
    required this.prenom,
    required this.statut,
    this.fiche,
    this.id,
    this.cleAvatar,
    this.peutEcrire = false,
    this.profilId,
    this.reseau,
    this.microOuvert = false,
  });

  /// RESEAU-ELEVES (directeur, 11/11/2026) : le reseau de cet eleve, tel que
  /// le serveur de visio le mesure, filtre contre le clignotement
  /// (`SuiviReseau`), ou `null` sans mesure stable : aucun signe, jamais des
  /// barres inventees. Lu par l'enseignant seul, jamais conserve.
  final EtatReseau? reseau;

  /// Le micro de cet eleve est publie (LiveKit) : la phrase d'alerte dit
  /// alors « On entend peut-etre mal Yasmine », sinon « Yasmine entend
  /// peut-etre mal ».
  final bool microOuvert;

  /// Le libelle lu du signe de reseau (« Reseau faible »), ou `null` sans
  /// signe.
  String? get libelleReseau => switch (reseau?.barres) {
    3 => t.salle.reseau.bon,
    2 => t.salle.reseau.correct,
    1 => t.salle.reseau.faible,
    0 => t.salle.reseau.perdu,
    _ => null,
  };

  /// La phrase courte de la carte quand le reseau est mauvais depuis
  /// plusieurs secondes, ou `null`. Jamais une alerte : une ligne.
  String? get phraseReseau {
    if (statut != StatutEleveSeance.connecte) return null;
    if (!(reseau?.alerte ?? false)) return null;
    return microOuvert
        ? t.salle.reseau.onEntendMal(prenom: prenom)
        : t.salle.reseau.entendMal(prenom: prenom);
  }

  /// L'identifiant de profil de l'eleve (PHOTOS-2a) : sa photo vient du
  /// fournisseur unique, selon la regle du serveur. `null` en demonstration.
  final String? profilId;

  /// L'enseignant l'a autorise a ecrire sur le support ou le tableau (plan
  /// V2 §4.3, §12, TB15). Faux par defaut : ecrire demande une autorisation
  /// explicite (TB14). En demonstration seulement : le droit effectif viendra
  /// du serveur (TB-BR-10).
  final bool peutEcrire;

  /// La cle de sa photo (E5, K-44), `null` sans photo : les initiales en
  /// repli. Nulle en demonstration, qui n'a aucune photo stockee.
  final String? cleAvatar;

  /// L'identifiant d'academie : les actions de la fiche
  /// (rappel, recitation) visent un inscrit par lui, jamais par son prenom.
  /// `null` en demonstration ; dans `/salle`, le matricule lu dans la
  /// presence (plan de composition du 26/10/2026).
  final String? id;

  final String prenom;
  final StatutEleveSeance statut;
  final FicheEleveSeance? fiche;

  /// Connecte au moins une fois pendant la seance (recapitulatif de fin).
  bool get aEteConnecte => statut != StatutEleveSeance.pasEncoreConnecte;
}

/// Une visite d'observation en cours.
@immutable
class VisiteSeance {
  const VisiteSeance({
    required this.prenomEnfant,
    required this.concerneMoi,
    this.nombre = 1,
  });

  /// Le nombre de visites en cours annoncees a l'enseignant (fiche 0 de la
  /// salle, ligne 16) : « Un parent observe », ou « {n} parents observent »,
  /// sans prenoms. Toujours 1 pour l'eleve, qui ne lit que la sienne.
  final int nombre;

  /// Le prenom de l'enfant dont le tuteur observe.
  final String prenomEnfant;

  /// Vrai si l'eleve devant l'ecran est cet enfant. Sans objet pour
  /// l'enseignant, qui voit toujours la notice.
  final bool concerneMoi;
}

/// Le support partage, tel que l'enseignant le montre.
@immutable
class SupportSeance {
  const SupportSeance({
    required this.chapitre,
    required this.titre,
    required this.encadre,
    required this.points,
    required this.page,
    required this.pages,
    this.ressourceId,
  });

  /// La ressource partagee (`supportActifId`) quand on la connait : deux
  /// ressources sans description restent distinctes (UX_REVIEW_04 n. 17 f).
  final String? ressourceId;
  final String chapitre;
  final String titre;
  final String encadre;
  final List<String> points;
  final int page;
  final int pages;
}

/// L'affichage partage de la surface pedagogique (plan V2 §2, §3, TB3).
///
/// Un AUTRE axe que `ModeAffichagePartage` (page, verset, focus), contrat de
/// base inchange : ce qui est visible (fond du support, calque des notes),
/// pas ce qui est cadre. Pas de colonne en base aujourd'hui (TB-BR-13) :
/// donnee de demonstration jusqu'a BR-1.
enum AffichagePartage {
  /// « Support » : le support seul, les notes cachees, jamais effacees (PED-02).
  support,

  /// « Avec notes » : le support et son calque (PED-03).
  avecNotes,

  /// « Tableau » : la feuille claire et les notes, le support masque (PED-04).
  tableau,
}

/// Ce que montre la surface pedagogique, derive de l'etat partage (plan V2
/// §17, PED-01 a PED-04). Lu par les widgets, jamais calcule par eux.
enum VueSurface {
  /// PED-01 : aucun support presente, le tableau libre.
  tableauLibre,

  /// PED-02 : le support seul.
  supportSeul,

  /// PED-03 : le support avec notes.
  supportAvecNotes,

  /// PED-04 : le tableau, le support retenu et masque.
  tableauSupportMasque,
}

/// TB-11b (plan V2 §10, §12, §19.5 ; ERR-01, ERR-02) : l'etat du tableau
/// partage chez la personne devant l'ecran. Un AUTRE axe que
/// [ConnexionSeance] (la room, l'audio, la video) : le tableau peut se
/// reprendre pendant que l'appel continue, et une erreur du tableau
/// n'interrompt jamais l'audio. Signal du moteur temps reel (TB-BR) ;
/// demonstration seulement aujourd'hui.
enum SynchroTableau {
  /// Le tableau est partage : rien a dire.
  partage,

  /// Synchronisation interrompue (ERR-01) : l'enseignant ecrit encore
  /// localement, ses nouveaux traits sont marques non partages ; chez
  /// l'eleve, l'ecriture distante est suspendue.
  interrompue,

  /// Recuperation de l'etat courant (ERR-02) : l'ecriture est suspendue
  /// pour tous jusqu'au retour du contexte et des droits. Aucune selection
  /// manuelle de version, aucun bouton « Suivre ».
  reprise,
}

/// TB-11b (plan V2 §11, §12 « Sauvegarde en echec », §20 « Sauvegarde
/// absente » ; ERR-03) : ce que l'enseignant sait de la conservation des
/// notes. Aucune valeur « sauvegardee » : le contrat durable n'existe pas
/// encore (TB-BR-18), et un envoi LiveKit reussi n'est jamais une
/// sauvegarde.
enum ConservationNotes {
  /// Sauvegarde absente : les notes restent dans cette seance seulement.
  seanceSeulement,

  /// Sauvegarde en echec : l'enseignant doit le savoir (§19.5 point 5).
  nonSauvegardees,
}

/// L'etat d'enregistrement de la seance, a trois valeurs (UX_REVIEW_TB
/// n. 7, TB12) : le point rouge ne se montre que sur `actif`. Inconnu par
/// defaut : un etat qu'on ne connait pas ne se montre pas (TB-BR-23).
enum EtatEnregistrement { actif, inactif, inconnu }

/// TB-RC (revue TB-R, M1 ; plan V2 §12) : le support presente, tel qu'il
/// arrive chez le destinataire (eleve, guidee). L'enseignant connait deja
/// l'ouverture par la Bibliotheque (« Ouverture du support… », TB-8).
/// Demonstration : les situations « Le support arrive » et « Ressource
/// indisponible » ; production : le chargement reel des pages (BR-1).
enum EtatSupportRecu {
  /// La page presentee est affichee.
  pret,

  /// « Le support arrive… » : le dernier contenu reste, marque en attente ;
  /// l'audio continue.
  enChargement,

  /// « Le support ne s'affiche pas. » : Reessayer, sans quitter la seance.
  indisponible,
}

/// Le controle de la seance, quand la donnee existe (plan V2 §4.3, §19.6,
/// TB12) : l'oeil informe, il ne declenche rien et ne donne aucun droit.
/// Aucune valeur « inconnu » : sans donnee, [VueSeance.controle] est `null`
/// et aucun oeil n'est rendu (jamais un etat fabrique). Donnee de
/// demonstration seulement jusqu'au contrat d'observation (TB-BR-24).
enum EtatControle {
  /// « Controle possible » : une visite peut avoir lieu ; personne n'est
  /// annonce comme observant maintenant.
  possible,

  /// « Controle actif » : le contrat dit qu'une visite a lieu.
  actif,
}

/// Le contexte deplie depuis la capsule (CTX-01, CTX-02) : etat d'interface,
/// jamais diffuse.
enum ContexteOuvert {
  /// La capsule seule (UI-01).
  aucun,

  /// L'avatar touche : le contexte de l'enseignant et de la seance (CTX-01).
  enseignant,

  /// L'oeil touche : le meme contexte, a la section du controle (CTX-02).
  controle,
}

/// Un support a page fixe presente a la classe (plan V2 §8, etat partage) :
/// support, version, page et total. Distinct de `SupportSeance`, diapositive
/// de texte que la salle existante garde, et de `SupportPresente`
/// (`core/tc_outils`), declaration du support a l'hote des outils.
///
/// La page est une image immuable et versionnee (TB-BR-20) ; son ratio est
/// celui des dimensions canoniques fournies par les donnees, jamais celui de
/// l'ecran (TB4, TB19). Aucune page de Coran n'est fabriquee ici (TB27).
@immutable
class SupportPageFixe {
  const SupportPageFixe({
    required this.id,
    required this.version,
    required this.titre,
    required this.page,
    required this.total,
    required this.largeurCanonique,
    required this.hauteurCanonique,
    this.mention,
    this.cleImage,
    this.ratioFixe = false,
  }) : assert(page >= 1 && page <= total),
       assert(largeurCanonique > 0 && hauteurCanonique > 0);

  /// L'identifiant de la ressource (celui de `SupportDisponible.id`).
  final String id;

  /// La version de la ressource : un trait reste attache a cette version.
  final String version;
  final String titre;

  /// La page presentee, de 1 a [total].
  final int page;
  final int total;

  /// Les dimensions canoniques de la page, en pixels de la source.
  final int largeurCanonique;
  final int hauteurCanonique;

  /// Une mention portee par la page, ou `null` (« Support illustratif » en
  /// demonstration : un contenu, pas un libelle d'interface).
  final String? mention;

  /// La cle de l'image de la page dans le stockage, ou `null` : aucune image
  /// livree (demonstration ; fournisseur des pages a BR-1, TB-BR-19).
  final String? cleImage;

  /// PARTAGE-GENERIQUE (11/11/2026) : vrai quand la page est une image aux
  /// proportions fixes (livre de lecture, page d'un document) : en plein
  /// ecran elle garde son ratio, centree, jamais etiree, pour que le pointeur
  /// et les traits tombent au meme endroit de la page sur tous les appareils.
  /// Faux (le Coran) : la page se compose sur toute la place donnee.
  final bool ratioFixe;

  /// Le ratio largeur sur hauteur, fixe par les donnees.
  double get ratio => largeurCanonique / hauteurCanonique;

  /// La meme ressource a une autre page.
  SupportPageFixe aLaPage(int autre) => SupportPageFixe(
    id: id,
    version: version,
    titre: titre,
    page: autre,
    total: total,
    largeurCanonique: largeurCanonique,
    hauteurCanonique: hauteurCanonique,
    mention: mention,
    cleImage: cleImage,
    ratioFixe: ratioFixe,
  );
}

/// Le tableau libre de la seance, independant de tout support (plan V2 §2,
/// TB5) : les traits d'un support n'y sont jamais copies.
@immutable
class TableauLibre {
  const TableauLibre({
    required this.largeurCanonique,
    required this.hauteurCanonique,
    this.aDesNotes = false,
  }) : assert(largeurCanonique > 0 && hauteurCanonique > 0);

  /// K4 (directeur, 25/10/2026) : le tableau blanc de `/salle` a UNE forme
  /// pour toute la classe, un espace virtuel 16:9 (origine en haut a gauche,
  /// coordonnees de 0 a 1). Chaque appareil l'affiche ajuste, a echelle
  /// UNIFORME et centre ([rectanglePage], `BoxFit.contain`), avec des bandes
  /// vides la ou son ecran a un autre ratio : jamais d'etirement non
  /// uniforme (standard des tableaux partages de Zoom et Jamboard). Un trait
  /// garde donc la meme forme sur le telephone de l'eleve et l'ordinateur
  /// de l'enseignant. La page du Coran garde, elle, les coordonnees de sa
  /// page : un trait reste sous le meme mot sur tous les appareils.
  static const TableauLibre classe = TableauLibre(
    largeurCanonique: 1600,
    hauteurCanonique: 900,
  );

  /// TB-7a : la ressource a laquelle s'ancrent les notes du tableau libre,
  /// distincte de tout support (TB5 : rien n'y est copie).
  static const String idRessource = 'tableau-libre';

  /// Le repere de la feuille. Le plan ne donne pas de ratio au tableau sans
  /// support : choix provisoire, fourni par les donnees (UX_REVIEW_TB n. 15,
  /// TB-BR-14), jamais la taille de l'ecran.
  final int largeurCanonique;
  final int hauteurCanonique;

  /// Des notes existent sur le tableau libre (« Effacer les notes » n'a de
  /// sens qu'alors).
  final bool aDesNotes;

  double get ratio => largeurCanonique / hauteurCanonique;
}

/// La rubrique d'un support dans le panneau Supports (CLV-08). Ordre repris
/// de `VueCatalogue` (Bibliotheque en classe) : continuer, recents, groupe.
enum RubriqueSupport {
  /// « Reprendre » : le support de la seance en direct, avec « Ouvrir ».
  reprendre,

  /// « Recents ».
  recent,

  /// « Ressources de la Classe » : un fonds, pas un support ouvrable.
  classe,
}

/// Un support proposable (panneau Supports, CLV-08).
///
/// Forme reduite de `LibraryResource` (Bibliotheque) : ce que la salle
/// affiche, sans manifeste ni droit. Le cablage au catalogue vient a BR-1.
@immutable
class SupportDisponible {
  const SupportDisponible({
    required this.id,
    required this.titre,
    required this.detail,
    required this.rubrique,
    this.surTitre,
    this.type = TypeRessource.pdf,
    this.teinte = 1,
    this.monogramme = '',
    this.contenu,
  });

  /// Identifiant stable (celui de la ressource a BR-1).
  final String id;

  /// « Chapitre 1 » au-dessus du titre (rubrique Reprendre).
  final String? surTitre;
  final String titre;

  /// « PDF · 12 pages · v1.1 », « Support de cours · v2.0 », « 24 ressources ».
  final String detail;
  final RubriqueSupport rubrique;

  /// La couverture (grammaire de `VignetteRessource`). Teinte >= 1 : la
  /// teinte 0 est reservee au Coran.
  final TypeRessource type;
  final int teinte;
  final String monogramme;

  /// Ce que la salle montre une fois le support ouvert. `null` : le support
  /// ne s'ouvre pas dans la salle (fonds de la Classe).
  final SupportSeance? contenu;
}

/// Le recapitulatif de fin (CLV-10), enseignant seulement.
@immutable
class FinSeance {
  const FinSeance({
    required this.finA,
    required this.cahierACompleter,
    this.close = true,
  });

  /// L'INSTANT de la fin (HEURE-PROFIL, 12/11/2026) : l'heure se forme au
  /// dessin (`DepuisSalle.heureDite`), jamais une fois pour toutes.
  final DateTime finA;
  final bool cahierACompleter;

  /// UX-040, UX-043 : vrai quand le serveur a dit la seance terminee ; faux
  /// apres « Quitter » de l'enseignant, quand la seance continue (elle reste
  /// en cours tant qu'elle n'est pas close). Close : ni « Retourner dans la
  /// salle », ni rien qui dirait qu'elle continue ; ouverte : ni « Seance
  /// terminee », ni la pastille « Terminee ».
  final bool close;
}

/// Le panneau ouvert a cote du support (enseignant seulement).
enum PanneauOuvert {
  aucun,
  eleves,
  supports,

  /// EN-10 : le selecteur de ressources (04 §19).
  ressources,

  /// TB-4 (CMD-01, plan V2 §4.2) : les commandes du support et du tableau,
  /// ouvertes par le seul declencheur « Commandes ». Feuille au telephone,
  /// panneau a droite ailleurs ; un seul panneau secondaire a la fois.
  commandes,
}

/// Une commande du dock, par role (I-4). S0.3 : [tableau], le tableau blanc
/// de l'enseignant (rendu seulement avec `ActionsSeance.onTableau`).
enum CommandeDock { micro, camera, agrandir, reseau, tableau, quitter }

/// Un compte affiche en haut a droite : celui de la personne devant l'ecran.
@immutable
class CompteSeance {
  const CompteSeance({
    required this.nom,
    required this.initiales,
    this.pays,
    this.id,
  });

  final String nom;

  /// PHOTOS-A (04/11/2026) : l'id de la personne, pour lire sa photo a la
  /// source unique (`photoPersonneProvider`) ; `null` : initiales seules.
  final String? id;
  final String initiales;

  /// Le pays de l'enseignant quand le compte est le sien (DRAPEAUX) ; `null`
  /// pour un eleve.
  final String? pays;
}

/// Tout ce qu'une salle affiche, pour UN role. Immuable et pure.
@immutable
class VueSeance {
  const VueSeance({
    required this.role,
    required this.nomClasse,
    required this.nomEnseignant,
    required this.initialesEnseignant,
    this.paysEnseignant,
    this.idEnseignant,
    this.idEleve,
    this.prenomEleve,
    this.horloge,
    this.chrono,
    this.pause,
    this.echecPause,
    this.apresLaFin = false,
    this.sortieSurLaScene = false,
    this.connexion = ConnexionSeance.enLigne,
    this.videoSuspendue = false,
    this.reseauDansIle = false,
    this.onVousEntendMal = false,
    this.enregistrementConfirme = true,
    this.visite,
    this.recitation = FileRecitation.vide,
    this.appelRecu = false,
    this.support,
    this.cameraEnseignantActive = true,
    this.cameraAutorisee = true,
    this.microBloque = false,
    this.causeMicro,
    this.microEnAttente = false,
    this.recitantPrenom,
    this.signalEnseignant,
    this.eleves = const <EleveSeance>[],
    this.elevesConnus = true,
    this.supports = const <SupportDisponible>[],
    this.fin,
    this.panneau = PanneauOuvert.aucun,
    this.notificationsNonLues = 0,
    this.groupeId,
    this.tutoiement,
    this.releveTenu = false,
    this.affichage = AffichagePartage.avecNotes,
    this.supportPresente,
    this.partageSupport,
    this.tableauLibre,
    this.enregistrement = EtatEnregistrement.inconnu,
    this.controle,
    this.contexte = ContexteOuvert.aucun,
    this.notesSurface = const <TraitVectoriel>[],
    this.supportsRanges = const <SupportPageFixe>[],
    this.titreEnseignant,
    this.ecritureRetiree = false,
    this.synchroTableau = SynchroTableau.partage,
    this.traitsNonPartages = const <String>{},
    this.conservation = ConservationNotes.seanceSeulement,
    this.supportRecu = EtatSupportRecu.pret,
  });

  /// TB-RC (M1, plan V2 §12) : le support presente chez le destinataire.
  /// Lu par [etatSupportRecu], jamais directement par un widget.
  final EtatSupportRecu supportRecu;

  /// TB-11b (plan V2 §10, §12 ; ERR-01, ERR-02) : l'etat du tableau
  /// partage chez la personne devant l'ecran, independant de [connexion].
  final SynchroTableau synchroTableau;

  /// TB-11b (plan V2 §10 « Les nouveaux traits locaux restent identifies
  /// comme non partages jusqu'a reconciliation ») : les identifiants des
  /// traits de [notesSurface] que la classe n'a pas recus. Statut d'envoi
  /// du moteur (TB-BR) ; demonstration : le trait de la situation ERR-01.
  final Set<String> traitsNonPartages;

  /// TB-11b (plan V2 §11, §12, §20 ; ERR-03) : la conservation des notes,
  /// lue par l'enseignant seul.
  final ConservationNotes conservation;

  /// TB-10 (plan V2 §12, §20 « Choisir Sayyid/Sayyida selon le profil
  /// reel ») : le titre de l'enseignant, ou `null` s'il n'est pas connu
  /// (le nom affiche le remplace alors, jamais « Le professeur »).
  final TitreEnseignant? titreEnseignant;

  /// TB-10 (plan V2 §12 « Droit retire », §19.3 point 7) : l'enseignant
  /// vient de retirer a la personne devant l'ecran son droit d'ecrire.
  /// Demonstration : la situation « Droit retire » ; la salle le deduit
  /// aussi du passage de [peutEcrire] de vrai a faux. Production : le
  /// signal viendra du serveur (TB-BR-10).
  final bool ecritureRetiree;

  // --- Reponses retenues aux questions Q1 a Q8 (plan de code section 4) ---
  //
  // Sans reponse du directeur, l'option deja retenue dans les images. Un
  // « non » se change ici, en une ligne.

  /// Q1 : guidee, disques pleins vert (Parler) et violet (Camera).
  static const bool optionQ1 = true;

  /// Q2 : enseignant desktop, carte « Outils d'enseignement » en colonne
  /// droite (CLV-07, 08) ; rangee au-dessus du support sur CLV-06.
  static const bool optionQ2 = true;

  /// Q3 : compte retire du coin haut droit (non : il reste en haut a droite).
  static const bool optionQ3 = false;

  /// Q4 : « Le tuteur de {prenom} observe la seance. » (non : texte de la
  /// spec, « Tuteur de {prenom} observe. »). Sans effet depuis EN-RC : la
  /// notice de l'enseignant est « Un parent observe cette seance » (EN-9).
  static const bool optionQ4 = false;

  /// Q6 : zoom local de l'eleve standard, qui ne publie rien.
  static const bool optionQ6 = true;

  // Q7 tranchee par le directeur le 12/11/2026 (CAMARADES, journal D-040) :
  // chez un eleve, la video d'un camarade n'est montree que pendant qu'il
  // recite ; sinon sa photo et son prenom. La regle vit a un seul endroit,
  // `videoMontree` (`media_salle.dart`), et dans le moteur
  // (`video_camarades.dart`) ; l'ancien drapeau, lu nulle part, est retire.

  /// Q8 : guidee desktop, video a cote du support, jamais par-dessus.
  static const bool optionQ8 = true;

  /// Q-S1 (lot CL-7) : eleve standard sans camera, le statut « Camera
  /// desactivee pour ce profil. » est visible dans la barre basse (non :
  /// aucun texte visible, libelle d'accessibilite seulement).
  static const bool optionQS1 = true;

  final RoleSeance role;
  final String nomClasse;
  final String nomEnseignant;

  /// Le pays de l'enseignant (DRAPEAUX, 04/11/2026), lu sous son nom avec son
  /// drapeau ; `null` : rien n'est ecrit.
  final String? paysEnseignant;
  final String initialesEnseignant;

  /// PHOTOS-A (04/11/2026) : l'id de l'enseignant, pour lire sa photo a la
  /// source unique ; `null` : initiales seules.
  final String? idEnseignant;

  /// PHOTOS-A : l'id de l'eleve devant l'ecran ; `null` pour l'enseignant.
  final String? idEleve;

  /// L'eleve devant l'ecran (vues eleve et guidee). `null` pour l'enseignant.
  final String? prenomEleve;

  final HorlogeSeance? horloge;

  /// LIVE-CHRONO-01 : T0 et la fin prevue de la seance, en UTC, ou `null`
  /// quand la source n'a pas les horodatages. Le chrono ne court que si
  /// elles existent ; rien n'est invente.
  final BornesChrono? chrono;

  /// LIVE-PAUSE-01 : la pause programmee de la seance, telle que le serveur
  /// la sert, ou `null` sans source. Elle ne s'affiche que dans la ligne du
  /// chrono. Jamais une preuve de presence.
  final PauseSeance? pause;

  /// N3, S2 : le dernier geste sur la pause n'est pas confirme par le serveur
  /// (phrase K-59), ou `null`. Dit sous la ligne de la pause.
  final String? echecPause;

  /// SALLE-1E (13, 14) : la fin prevue est passee. Plus de micro ni de
  /// camera a commander, et une seule facon de sortir : « Quitter » (plus
  /// de « Reduire »).
  final bool apresLaFin;

  /// SALLE-1E (14) : seul dans la salle apres la fin, la sortie est le
  /// bouton de la scene (« Ouvrir le cahier », « Quitter le cours ») : la
  /// barre n'a plus de « Quitter ».
  final bool sortieSurLaScene;
  final ConnexionSeance connexion;

  /// Lot salle 3 (audit reseau du 25/10/2026) : le repli audio est en cours
  /// (images reduites ou coupees, la voix continue). La pilule d'etat le dit.
  final bool videoSuspendue;

  /// RESEAU-ELEVES (defaut C6-4 du constat, 11/11/2026) : la salle porte une
  /// ile ([DynamiqueChrono]) toujours posee, et c'est elle, seule, qui dit le
  /// reseau de la personne (reseau faible, reconnexion, « on vous entend
  /// peut-etre mal ») ; le bandeau de secours ne le redit pas. Vrai dans
  /// `/salle` la ou l'ile reste posee (eleve, enseignant sur ordinateur) ;
  /// faux au telephone de l'enseignant (son ile ne vit que dans le profil
  /// deplie), dans la galerie et les anciennes compositions : le bandeau
  /// garde alors ces phrases, une seule fois aussi.
  final bool reseauDansIle;

  /// RESEAU-ELEVES : le lien de la personne devant l'ecran est mauvais
  /// depuis plusieurs secondes (`tenueAvantAlerte`) et son micro est ouvert :
  /// on l'entend peut-etre mal. Un indice du serveur de visio, pas une
  /// preuve que la voix est deformee : la phrase dit « peut-etre ».
  final bool onVousEntendMal;

  /// Le serveur a confirme l'enregistrement (I-1). Sans confirmation, aucune
  /// mention.
  final bool enregistrementConfirme;

  final VisiteSeance? visite;

  /// La file de recitation (EN-9) : identifiants d'academie, ou prenoms en
  /// demonstration (`cleEleveSeance`). Aucun minuteur par eleve ni
  /// evaluation (E8, E9).
  final FileRecitation recitation;

  /// L'enseignant vient d'appeler discretement cet eleve (EN-9, E16).
  final bool appelRecu;

  /// `null` : rien n'est partage.
  final SupportSeance? support;
  final bool cameraEnseignantActive;

  /// La politique du profil autorise la camera de l'eleve (ADR-009).
  final bool cameraAutorisee;

  /// Le micro est refuse par le systeme de l'appareil (P09) : signal du
  /// moteur (BR-1), jamais detecte par l'ecran. Le geste Micro ouvre alors
  /// la feuille « micro bloque » et le micro reste montre coupe (P09.6).
  final bool microBloque;

  /// SITUATIONS-GRAVES (11/11/2026) : pourquoi le micro ne s'ouvre pas, lu
  /// dans le refus du navigateur au moment du geste (ou dans sa permission
  /// avant l'entree) ; `null` tant que rien n'a echoue. La feuille « micro
  /// bloque » dit alors la vraie cause et quoi faire (K-59).
  final CauseMicroBloque? causeMicro;

  /// MICRO-AVANT-ENSEIGNANT (directeur, 11/11/2026) : le serveur garde ferme
  /// le micro (et la camera) de l'eleve tant que son enseignant n'est pas
  /// dans la salle. Decide par le serveur ; ici, seulement ce qu'on en dit.
  ///
  /// RECITATION-MICRO-SEUL (directeur, 11/11/2026) : vrai aussi pendant la
  /// recitation d'un camarade, ou le serveur ferme le micro SEUL. La camera
  /// se lit a part ([cameraAutorisee]) : si le serveur la laisse, son bouton
  /// reste dans le dock et marche.
  final bool microEnAttente;

  /// GESTES-POINTEUR (directeur, 11/11/2026) : le prenom du camarade qui
  /// recite pendant que le serveur garde ferme le micro de cet eleve, ou
  /// `null`. Il ne change que la phrase dite a la place du bouton du micro.
  final String? recitantPrenom;

  /// Barres de signal de la video de l'enseignant (0 a 3), lues seulement
  /// par l'enseignant ; `null` tant que la qualite du lien n'est pas connue.
  ///
  /// Constat de la salle, defaut R-1 (11/11/2026) : cette valeur valait 3 par
  /// defaut et personne ne l'ecrivait ; les barres etaient donc toujours
  /// pleines, meme sous « Reseau faible ». Elle vient maintenant de la qualite
  /// que le serveur de visio mesure ([DepuisSalle.barresDuLien]) ; inconnue,
  /// aucune barre n'est montree, plutot qu'un faux signal.
  final int? signalEnseignant;

  /// Les inscrits : source unique du compteur, du panneau et du
  /// recapitulatif (I-6).
  final List<EleveSeance> eleves;

  /// Faux quand la liste n'a pas pu etre lue (J3) : aucun compteur, jamais
  /// un zero invente.
  final bool elevesConnus;
  final List<SupportDisponible> supports;

  /// Non nul : la seance est finie.
  final FinSeance? fin;
  final PanneauOuvert panneau;

  /// Notifications non lues de la personne devant l'ecran : le point de la
  /// cloche (CLV-04, CLV-06 desktop). La guidee n'a pas de cloche.
  final int notificationsNonLues;

  /// La Classe de la seance : l'entree « Classes » du rail y mene.
  final String? groupeId;

  /// MA-5 : le tutoiement suit la situation (mineur ou adulte), jamais la
  /// presentation (MA1, deux axes). `null` : le choix par le role (la
  /// guidee tutoie).
  final bool? tutoiement;

  /// RESEAU-PREUVE : vrai quand le serveur tient le releve de qualite de
  /// connexion (`EnvoiReleve.tenuParLeServeur`). La phrase d'information du
  /// releve ne s'affiche qu'alors (revue du garde-cap du 11/11/2026).
  final bool releveTenu;

  // --- Supports et tableau (TB-1b, plan V2 §2, §8) : donnees pures ---
  //
  // Aucun widget ne les lit encore : la salle s'affiche comme avant. Les
  // etapes TB-2 et suivantes les rendront.

  /// L'affichage partage choisi par l'enseignant. Sans objet sans
  /// [supportPresente] : la surface est alors le tableau libre (PED-01).
  final AffichagePartage affichage;

  /// Le support a page fixe presente a la classe, ou `null` : aucun (un
  /// seul a la fois, TB2).
  final SupportPageFixe? supportPresente;

  /// L16 : le partage du document ouvert par l'enseignant (sa page, ce que
  /// la classe voit, le seul geste utile), ou `null` : aucun document ouvert
  /// par lui. Dit par la capsule du partage (`partage_support.dart`).
  final PartageSupport? partageSupport;

  /// Le tableau libre de la seance, ou `null` : non connu de cette vue.
  final TableauLibre? tableauLibre;

  /// L'enregistrement, a trois valeurs (inconnu par defaut). La mention
  /// existante (`enregistrementConfirme`) n'est pas touchee (HU-1).
  final EtatEnregistrement enregistrement;

  /// Le controle, ou `null` : la donnee manque, aucun oeil (TB-BR-24).
  final EtatControle? controle;

  /// Le contexte deplie depuis la capsule (TB-3), etat local d'interface.
  final ContexteOuvert contexte;

  /// TB-7a (plan V2 §9) : les traits valides de la surface (etat partage),
  /// chacun ancre a une page de support ou au tableau libre, en
  /// coordonnees normalisees de la page. La surface ne peint que ceux de la
  /// page montree ([notesAffichees]). Vide hors demonstration tant que le
  /// contrat des traits n'est pas branche (TB-BR).
  final List<TraitVectoriel> notesSurface;

  /// TB-9 (plan V2 §2, §3 « Ranger reellement », §19.2) : les supports
  /// ranges pendant la seance, chacun a la page ou il a ete range (son point
  /// de reprise). Ranger n'efface rien : leurs notes restent dans
  /// [notesSurface], attachees a leur page ; « Presenter » les retrouve.
  /// Donnee de la seance seulement, jamais une sauvegarde (TB-BR).
  final List<SupportPageFixe> supportsRanges;

  bool get _tutoie => tutoiement ?? _guidee;

  bool get _enseignant => role == RoleSeance.enseignant;
  bool get _guidee => role == RoleSeance.guidee;
  bool get estFinie => fin != null;

  // --- En-tete (matrice section 1, I-9) ---

  /// « Seance en direct » ou « Ma seance ».
  String get titre =>
      _guidee ? t.salle.seance.titreGuidee : t.salle.seance.titre;

  /// La ligne d'etat sous le titre, ou `null` (guidee : aucun sous-titre).
  ///
  /// Eleve : « Classe · Enseignant », et « La seance se poursuit. » en texte
  /// simple apres l'heure de fin. Enseignant : « Classe · 32 min restantes »
  /// ou « Classe · La seance se poursuit. », jamais son propre nom.
  String? get ligneEtat {
    switch (role) {
      case RoleSeance.guidee:
        return null;
      case RoleSeance.eleve:
        // `/salle` ne connait pas encore le nom de la Classe (BR-1).
        final String base = nomClasse.isEmpty
            ? nomEnseignant
            : t.salle.seance.ligne(debut: nomClasse, fin: nomEnseignant);
        return horloge is HorlogeDepassee
            ? t.salle.seance.ligne(debut: base, fin: t.salle.seance.sePoursuit)
            : base;
      case RoleSeance.enseignant:
        final String? suite = switch (horloge) {
          // LIVE-CHRONO-01 : chrono visible, il porte le temps restant ; la
          // ligne d'etat ne le repete pas.
          HorlogeRestante() when voitChrono => null,
          HorlogeRestante(:final int minutes) => LibellesGroupe.insecable(
            t.salle.seance.minutesRestantes(minutes: minutes),
          ),
          HorlogeDepassee() => t.salle.seance.sePoursuit,
          null => null,
        };
        // DUREE-INSECABLE-4 : l'ancre de sens seulement quand la duree
        // commence la ligne ; derriere le nom de la Classe, elle serait au
        // milieu du libelle.
        if (nomClasse.isEmpty) {
          return suite == null ? null : LibellesGroupe.ancreSens(suite);
        }
        return suite == null
            ? nomClasse
            : t.salle.seance.ligne(debut: nomClasse, fin: suite);
    }
  }

  /// La duree restante n'est lue que par l'enseignant.
  bool get voitDureeRestante => _enseignant;

  /// LIVE-CHRONO-01 : le chrono discret de l'en-tete, pour l'enseignant et
  /// l'eleve en interface standard quand la seance porte ses horodatages.
  /// Jamais en Interface guidee (rien qui compte ni qui presse un enfant).
  bool get voitChrono => chrono != null && !_guidee;

  /// LIVE-PAUSE-01 : une pause est a dire dans la ligne du chrono.
  bool get voitPause =>
      voitChrono && pause != null && pause!.statut != StatutPause.nonPrevue;

  /// Le libelle de la pastille de connexion : « En ligne » tant que la room
  /// est connectee, meme en reseau faible (P06.5).
  ///
  /// RESEAU-ELEVES : avec l'ile ([reseauDansIle]), le mot dit la situation
  /// de reseau entiere, une seule a la fois, la plus grave d'abord :
  /// reconnexion, puis « on vous entend peut-etre mal » (la seule qui demande
  /// un geste), puis l'image coupee, puis le reseau faible.
  String get texteConnexion {
    if (reseauDansIle) {
      // L'echec et le hors ligne ont leur bloc ([titreEchec]) : l'ile garde
      // alors son mot court, comme avant.
      if (connexion == ConnexionSeance.reconnexion) {
        return _guidee
            ? t.salle.secours.reconnexionGuidee
            : t.salle.secours.reconnexion;
      }
      if (!connexion.etablie) return t.salle.seance.reconnexion;
      if (onVousEntendMal) return texteOnVousEntendMal;
      if (videoSuspendue) return t.salle.videoSuspendue;
      if (connexion == ConnexionSeance.reseauFaible) {
        return _guidee
            ? t.salle.secours.reseauFaibleGuidee
            : t.salle.secours.reseauFaible;
      }
      return t.salle.seance.enLigne;
    }
    return videoSuspendue && connexion.etablie
        ? t.salle.videoSuspendue
        : connexion.etablie
        ? t.salle.seance.enLigne
        : t.salle.seance.reconnexion;
  }

  /// RESEAU-ELEVES : la phrase a celui qu'on entend peut-etre mal (K-59 : ce
  /// qui se passe, quoi faire). Tutoiement pour l'enfant, forme courte en
  /// Interface guidee.
  String get texteOnVousEntendMal => _guidee
      ? t.salle.reseau.onTEntendMalGuidee
      : _tutoie
      ? t.salle.reseau.onTEntendMal
      : t.salle.reseau.onVousEntendMal;

  /// RESEAU-ELEVES : une situation de reseau est dite par l'ile (le mot
  /// d'etat n'est alors pas « En salle »). Connexion etablie seulement ; la
  /// reconnexion, elle, se lit a `connexion.etablie`.
  bool get reseauADire =>
      connexion.etablie &&
      (videoSuspendue ||
          (reseauDansIle &&
              (onVousEntendMal || connexion == ConnexionSeance.reseauFaible)));

  // --- Ecrans de secours (lot CL-7, P05, P06, P09 a P12) ---

  /// Le bandeau non bloquant (reseau faible, reconnexion), ou `null`.
  /// TB-11b : sans etat de la room a dire, l'etat du tableau ([texteTableau])
  /// prend le MEME bandeau, jamais un second (UX_REVIEW_TB, ERR-01).
  String? get texteBandeau => _texteConnexion ?? texteTableau;

  String? get _texteConnexion => reseauDansIle
      ? null
      // RESEAU-ELEVES : sans ile posee, c'est le bandeau qui dit a celui
      // qu'on entend peut-etre mal ce qui se passe et quoi faire.
      : onVousEntendMal && connexion.etablie
      ? texteOnVousEntendMal
      : switch (connexion) {
          ConnexionSeance.reseauFaible =>
            _guidee
                ? t.salle.secours.reseauFaibleGuidee
                : t.salle.secours.reseauFaible,
          ConnexionSeance.reconnexion =>
            _guidee
                ? t.salle.secours.reconnexionGuidee
                : t.salle.secours.reconnexion,
          ConnexionSeance.enLigne ||
          ConnexionSeance.retablie ||
          ConnexionSeance.echec ||
          ConnexionSeance.horsLigne => null,
        };

  /// Le sous-texte du bandeau : guidee en reseau faible ; TB-11b, la suite
  /// de l'etat du tableau quand c'est lui que le bandeau dit.
  String? get sousTexteBandeau {
    if (_guidee &&
        !reseauDansIle &&
        !onVousEntendMal &&
        connexion == ConnexionSeance.reseauFaible) {
      return t.salle.secours.reseauFaibleGuideeSuite;
    }
    return bandeauDitTableau ? _suiteTableau : null;
  }

  /// TB-11b (tour 2) : le bandeau dit l'etat du tableau ([texteTableau]),
  /// faute d'etat de la room a dire ; son icone est celle du tableau.
  bool get bandeauDitTableau => _texteConnexion == null && texteTableau != null;

  // --- Tableau partage et conservation des notes (TB-11b) ---

  /// TB-11b (plan V2 §12, §19.5 ; ERR-01 a ERR-03) : l'etat du tableau, ou
  /// `null`. Enseignant : « Vos nouvelles notes ne sont pas partagees. »,
  /// « Reprise du tableau… », « Les notes de cette seance ne sont pas
  /// sauvegardees. » ; eleve et guidee : « Le tableau se reconnecte. »,
  /// « Le tableau revient. », jamais d'alerte de sauvegarde (§12 « pas
  /// d'alerte inutile »). Aucun texte de succes : ni « Sauvegarde », ni
  /// retour a chaque trait. Le bloc d'echec de la room le remplace.
  String? get texteTableau {
    if (estFinie || voitBlocEchec) return null;
    final Traductions$salle$seance$synchro$fr textes = t.salle.seance.synchro;
    return switch (synchroTableau) {
      SynchroTableau.interrompue =>
        _enseignant ? textes.nonPartagees : textes.seReconnecte,
      SynchroTableau.reprise => _enseignant ? textes.reprise : textes.revient,
      SynchroTableau.partage =>
        _enseignant && conservation == ConservationNotes.nonSauvegardees
            ? textes.nonSauvegardees
            : null,
    };
  }

  /// La suite de [texteTableau] (K-59 : ce qui manque, la cause, la suite),
  /// ou `null`.
  String? get _suiteTableau {
    final Traductions$salle$seance$synchro$fr textes = t.salle.seance.synchro;
    if (_enseignant && synchroTableau == SynchroTableau.interrompue) {
      return textes.nonPartageesSuite;
    }
    // Tour 2 : en guidee, le bandeau reste court (plan V2 §20 « Reprise
    // eleve guide » : « Le tableau revient. ») ; la suspension de l'ecriture
    // se lit dans les Commandes, a la place d'« Ecrire ».
    // Tour 3 : Commandes de l'eleve ouvertes, la phrase est dite une fois, a
    // la place d'« Ecrire » ([texteEcritureSuspendue], toujours visible
    // dans ses Commandes) ; le bandeau garde son etat. L'enseignant la lit
    // dans l'onglet Outils seulement : son bandeau la garde.
    if (ecritureSuspendue &&
        peutEcrire &&
        !_guidee &&
        !(!_enseignant &&
            panneau == PanneauOuvert.commandes &&
            texteEcritureSuspendue != null)) {
      return textes.ecritureSuspendue;
    }
    if (_enseignant &&
        synchroTableau == SynchroTableau.partage &&
        conservation == ConservationNotes.nonSauvegardees) {
      return textes.nonSauvegardeesSuite;
    }
    return null;
  }

  /// TB-RC (revue TB-R, m20) : l'etat du tableau tel qu'il COMPORTE, la
  /// coupure de la room comprise. Une room en reconnexion, hors ligne ou en
  /// echec n'envoie plus rien : le tableau est au moins interrompu, meme si
  /// le moteur du tableau ne l'a pas encore dit (`synchroTableau`). La
  /// reprise, plus stricte, reste la reprise. Les phrases du bandeau
  /// (`texteTableau`) suivent le signal du moteur ; l'ecriture et la marque
  /// « non partage » suivent cet etat. Lie a TB-BR-06.
  SynchroTableau get synchroEffective {
    if (synchroTableau == SynchroTableau.reprise) return synchroTableau;
    final bool coupee =
        connexion == ConnexionSeance.reconnexion ||
        connexion == ConnexionSeance.echec ||
        connexion == ConnexionSeance.horsLigne;
    return coupee ? SynchroTableau.interrompue : synchroTableau;
  }

  /// TB-11b (plan V2 §10, §19.5 point 2) : l'ecriture est suspendue
  /// pendant la reprise, pour tous ; pendant l'interruption, chez l'eleve
  /// (« ecriture distante suspendue »). L'enseignant interrompu ecrit
  /// encore : ses nouveaux traits sont marques non partages.
  bool get ecritureSuspendue => switch (synchroEffective) {
    SynchroTableau.partage => false,
    SynchroTableau.interrompue => !_enseignant,
    SynchroTableau.reprise => true,
  };

  /// La personne peut ecrire maintenant : son droit ([peutEcrire]) et le
  /// tableau qui le permet (TB-11b).
  bool get ecritPossible => peutEcrire && !ecritureSuspendue;

  /// TB-11b (plan V2 §10) : la nouvelle encre de la personne n'est pas
  /// partagee (enseignant, tableau interrompu) : elle est marquee.
  bool get encreNonPartagee =>
      _enseignant && synchroEffective == SynchroTableau.interrompue;

  /// TB-11b (plan V2 §11, §20 « Sauvegarde absente ») : « Les notes sont
  /// conservees dans cette seance uniquement. », dans le contexte de
  /// conservation de l'enseignant (les Commandes, sous le support ou le
  /// tableau montre), ou `null` : sans surface qui prend des notes ni
  /// support range, rien a conserver. Vrai que des notes existent ou non :
  /// la phrase dit ce que devient ce qu'on ecrit. Jamais chez l'eleve.
  String? get texteConservation {
    if (!_enseignant || estFinie) return null;
    return ancrageSurface != null || supportsRanges.isNotEmpty
        ? t.salle.seance.rangement.notesConservees
        : null;
  }

  /// Le retour bref « Connexion retablie. », ou `null`.
  String? get texteRetabli =>
      connexion == ConnexionSeance.retablie ? t.salle.secours.retablie : null;

  /// Le bloc d'erreur remplace le bandeau : reconnexion impossible ou hors
  /// ligne confirme. La salle reste montee.
  bool get voitBlocEchec =>
      connexion == ConnexionSeance.echec ||
      connexion == ConnexionSeance.horsLigne;

  /// Le titre du bloc d'erreur, ou `null`. La guidee n'a qu'un texte pour
  /// les deux etats (S l.775).
  String? get titreEchec {
    if (!voitBlocEchec) return null;
    if (_guidee) return t.salle.secours.echecGuidee;
    return connexion == ConnexionSeance.echec
        ? t.salle.secours.echec
        : t.salle.secours.horsLigne;
  }

  /// Le bloc d'erreur offre la sortie : toujours en echec ; hors ligne,
  /// seulement en guidee (S l.655 : « Reessayer » seul).
  bool get echecPermetQuitter =>
      connexion == ConnexionSeance.echec ||
      (connexion == ConnexionSeance.horsLigne && _guidee);

  /// La sortie du bloc d'erreur : « Quitter » en guidee, « Quitter la
  /// seance » ailleurs (la confirmation existante suit).
  String get libelleQuitterEchec =>
      _guidee ? t.salle.secours.quitter : t.salle.seance.sortir;

  /// Micro et Camera repondent-ils ? Faux tant que la connexion n'est pas
  /// etablie : les boutons restent rendus, desactives (UX_REVIEW U1).
  bool get commandesPublicationActives =>
      connexion != ConnexionSeance.reconnexion &&
      connexion != ConnexionSeance.echec &&
      connexion != ConnexionSeance.horsLigne;

  /// Le libelle d'accessibilite d'une commande desactivee, ou `null`.
  String? libelleIndisponible(String commande) => commandesPublicationActives
      ? null
      : t.salle.secours.indisponible(commande: commande);

  // SALLE-1B (SPEC §0) : « Camera desactivee pour ce profil. » n'existe plus.
  // Un texte d'etat interne ; le bouton de la camera n'est tout simplement pas
  // rendu pour qui n'y a pas droit.

  /// MICRO-AVANT-ENSEIGNANT (directeur, 11/11/2026) : la phrase rendue a la
  /// place du bouton du micro tant que l'enseignant n'est pas dans la salle,
  /// ou `null`. Un bouton qui ne peut pas aboutir n'est pas rendu, une phrase
  /// explique. Courte en Interface guidee ; tutoiement selon l'age.
  String? get texteMicroEnAttente {
    if (!microEnAttente || _enseignant) return null;
    // P6-MICRO-PAUSE : le serveur a retire le droit de publier pour la pause ;
    // la phrase dit la vraie raison et quand le micro revient.
    if (pause?.statut == StatutPause.enCours) {
      if (_guidee) return t.salle.microAttente.pauseGuidee;
      return _tutoie
          ? t.salle.microAttente.pauseTutoie
          : t.salle.microAttente.pause;
    }
    // GESTES-POINTEUR : le micro est ferme par la recitation d'un camarade,
    // pas par l'attente de l'enseignant ; la phrase dit la vraie raison.
    if (recitantPrenom case final String prenom) {
      if (_guidee) return t.salle.gestes.microFermeGuidee(prenom: prenom);
      return _tutoie
          ? t.salle.gestes.microFermeTutoie(quePrenom: queDevant(prenom))
          : t.salle.gestes.microFerme(quePrenom: queDevant(prenom));
    }
    if (_guidee) return t.salle.microAttente.guidee;
    return _tutoie
        ? t.salle.microAttente.phraseTutoie
        : t.salle.microAttente.phrase;
  }

  /// Le corps de la feuille « micro bloque » (P09).
  ///
  /// SITUATIONS-GRAVES (11/11/2026) : quand le refus du navigateur est connu
  /// ([causeMicro]), la feuille dit la vraie cause et le geste a faire.
  String get texteMicroBloque => switch (causeMicro) {
    final CauseMicroBloque cause => texteCauseMicro(cause),
    null =>
      _guidee ? t.salle.secours.microBloqueGuidee : t.salle.secours.microBloque,
  };

  /// Le compte en haut a droite : TOUJOURS celui de la personne devant
  /// l'ecran (I-9). L'enseignant ne voit jamais le compte d'un eleve.
  CompteSeance get compte => _enseignant || prenomEleve == null
      ? CompteSeance(
          nom: nomEnseignant,
          initiales: initialesEnseignant,
          pays: paysEnseignant,
          id: idEnseignant,
        )
      : CompteSeance(
          nom: prenomEleve!,
          id: idEleve,
          // Un grapheme entier (lettre arabe avec haraka) ; vide sans prenom.
          initiales: prenomEleve!.characters.isEmpty
              ? ''
              : prenomEleve!.characters.first.toUpperCase(),
        );

  /// Guidee : ni theme, ni cloche, ni reglages, ni menu de compte.
  bool get voitReglagesEnTete => !_guidee;

  // --- Appel discret (EN-9, E16) ---

  /// Ce que voit l'eleve appele : le titre et le nom de l'enseignant viennent
  /// des donnees (« Sayyid Ibrahim vous appelle »), jamais « Le professeur ».
  String? get texteAppel => !_enseignant && appelRecu && !estFinie
      ? t.salle.seance.vousAppelle(nom: nomEnseignant)
      : null;

  // --- Mention et notice (I-1, I-2) ---

  /// Le texte de la mention d'enregistrement, ou `null` (non confirme, fin).
  String? get texteMention {
    if (!enregistrementConfirme || estFinie) return null;
    return t.salle.bandeauPermanent;
  }

  /// La visite est-elle annoncee a ce role ? Toujours a l'enseignant ;
  /// a un eleve seulement si c'est son parent qui observe.
  bool get visiteVisible =>
      visite != null &&
      texteMention != null &&
      (_enseignant || visite!.concerneMoi);

  /// La notice de visite, qui remplace le texte de la mention, ou `null`.
  String? get texteNotice {
    if (!visiteVisible) return null;
    return switch (role) {
      RoleSeance.eleve || RoleSeance.guidee =>
        _tutoie
            ? t.salle.seance.tonParentObserve
            : t.salle.seance.votreParentObserve,
      // Vague Enseignant : « Un parent observe cette seance », sans prenom
      // (02_DECOUPAGE, detail EN-9 ; choix provisoire consigne au directeur).
      // Plusieurs visites en meme temps : « {n} parents observent cette
      // seance » (fiche 0, ligne 16), toujours sans prenoms.
      RoleSeance.enseignant => t.salle.seance.parentsObservent(
        n: visite!.nombre,
      ),
    };
  }

  /// Le point clignote pendant une visite visible, jamais en guidee (S l.781).
  bool get pointClignote => visiteVisible && !_guidee;

  /// L'icone oeil accompagne la notice en guidee seulement.
  bool get voitOeilNotice => visiteVisible && _guidee;

  // --- Commandes reservees a l'enseignant (I-4, I-6, I-10) ---

  bool get voitCompteurEleves => _enseignant;
  bool get voitBoutonsPanneaux => _enseignant;

  /// Les outils d'enseignement (onglet « Outils » des Commandes, TB-4) :
  /// enseignant, un support montre. TB-7b (plan V2 §12, « Aucun support » :
  /// « Bibliotheque, Ecrire cote enseignant ») : aussi sur le tableau libre.
  bool get voitOutils =>
      _enseignant && (support != null || ancrageSurface != null);

  /// TB-7b (plan V2 §4.2) : « Ecrire » ; la surface montree prend des notes
  /// (page fixe ou tableau libre), et la personne peut ecrire. TB-10 (plan
  /// V2 §5, §19.3 points 4 et 5) : chez l'eleve et en guidee, seulement si
  /// sa ligne porte l'autorisation ; ecrire n'ouvre aucun autre droit.
  bool get voitEcriture =>
      !estFinie &&
      peutEcrire &&
      ancrageSurface != null &&
      (!_enseignant || voitOutils);

  /// TB-11b (tour 2) : « Ecrire » se propose maintenant : la personne voit
  /// l'ecriture ([voitEcriture]) et le tableau la permet (pas de reprise,
  /// pas d'ecriture distante suspendue). Pendant la suspension, ni la tuile
  /// « Ecrire », ni la barre (Stylo, Gomme, Annuler, Terminer), ni l'aide
  /// qui dit d'ecrire : une phrase dit pourquoi ([texteEcritureSuspendue]).
  bool get ecritureProposee => voitEcriture && !ecritureSuspendue;

  /// TB-11b (tour 2, K-58 et « un bouton qui ne peut pas aboutir n'est pas
  /// rendu ; une phrase explique la limite ») : la ou « Ecrire » se
  /// proposerait, « L'ecriture reprend des le retour du tableau. » ; `null`
  /// ailleurs.
  String? get texteEcritureSuspendue => voitEcriture && ecritureSuspendue
      ? t.salle.seance.synchro.ecritureSuspendue
      : null;

  /// TB-10 (plan V2 §5, §19.3 point 6) : les outils de trace proposes.
  /// L'enseignant : Stylo, Surligner, Gomme ; l'eleve autorise : Stylo et
  /// Gomme (« Stylo, Gomme, Annuler, Terminer »).
  List<OutilTrait> get outilsEcriture => _enseignant
      ? OutilTrait.values
      : const <OutilTrait>[OutilTrait.stylet, OutilTrait.gomme];

  /// TB-10 : « Couleur » et « Epaisseur » (la couleur dit l'intention pour
  /// toute la classe) : l'enseignant seulement ; la barre de l'eleve reste
  /// courte (plan V2 §5).
  bool get voitOptionsEcriture => _enseignant;

  /// TB-10 (plan V2 §5, §12, §20) : l'information courte de l'eleve
  /// autorise, « Tu peux ecrire sur le tableau. » ou la variante adulte
  /// (tutoiement selon l'age, A4) ; `null` ailleurs.
  String? get avisEcriture {
    // TB-11b : pendant la reprise, la phrase du bandeau le remplace ; « Tu
    // peux ecrire » mentirait.
    if (_enseignant || !voitEcriture || ecritureSuspendue) return null;
    return _tutoie
        ? t.salle.seance.ecriture.tuPeuxEcrire
        : t.salle.seance.ecriture.vousPouvezEcrire;
  }

  /// TB-10 (plan V2 §12 « Droit retire ») : « Sayyid reprend le tableau. »
  /// ou « Sayyida reprend le tableau. » selon le titre reel ; sans titre
  /// connu, le nom affiche (jamais « Le professeur ») ; `null` ailleurs.
  String? get avisRetrait {
    if (_enseignant || estFinie || !ecritureRetiree || peutEcrire) {
      return null;
    }
    return switch (titreEnseignant) {
      TitreEnseignant.sayyid => t.salle.seance.ecriture.repriseSayyid,
      TitreEnseignant.sayyida => t.salle.seance.ecriture.repriseSayyida,
      null => t.salle.seance.ecriture.repriseNom(nom: nomEnseignant),
    };
  }

  /// TB-10 (K-58) : ce que fait « Ecrire » avant de le choisir, puis ce que
  /// font les outils une fois choisi ; tutoiement selon l'age (A4).
  String get aideChoisirEcrire => _tutoie
      ? t.salle.seance.ecriture.choisirTu
      : t.salle.seance.ecriture.choisirVous;

  /// TB-10 : la phrase des outils de l'eleve.
  String get aideOutilsEleve => _tutoie
      ? t.salle.seance.ecriture.aideEleveTu
      : t.salle.seance.ecriture.aideEleveVous;

  /// TB-10 (plan V2 §4.3, §20, UX-20) : « Autoriser a ecrire » et « Retirer
  /// l'autorisation d'ecrire » sur la fiche de chaque eleve, dans les
  /// Participants ; l'enseignant seulement.
  bool get voitAutorisationEcrire => _enseignant && !estFinie;

  /// TB-7b : le Pointeur montre un passage sur la surface montree.
  bool get peutPointer => voitOutils && ancrageSurface != null;

  /// TB-7b (UX_REVIEW_TB n. 21, plan V2 §19.3.6) : la gomme retire tout
  /// trait de la surface (l'enseignant la gere) ; sinon, seulement ceux de
  /// la personne.
  bool get gereToutesLesNotes => _enseignant;

  /// TB-4 (CMD-01) : le declencheur « Commandes » et son panneau. Enseignant
  /// seulement : l'eleve ne voit ni Bibliotheque, ni affichages, ni page
  /// partagee (TB14, plan V2 §5) ; son contenu propre (lecture, focus,
  /// ecriture autorisee) vient avec TB-10. Le declencheur n'est rendu que si
  /// une de ses entrees a un rappel (UX_REVIEW_TB §3 bis).
  ///
  /// TB-10 (plan V2 §19.3 point 4) : l'eleve et la guidee ont aussi leurs
  /// Commandes, qui ne montrent que la lecture, l'ajustement, le focus et
  /// l'ecriture si elle est accordee ; rien d'autre (TB14).
  bool get voitCommandes => !estFinie;

  /// TB-10 : les Commandes de l'enseignant (Bibliotheque, affichages, page,
  /// outils), ou celles de l'eleve (lecture, focus, ecriture accordee).
  bool get commandesCompletes => _enseignant;

  /// TB-10 (plan V2 §5) : le zoom local dans les Commandes ; l'enseignant,
  /// l'eleve standard (Q6), jamais la guidee (« Agrandir », « Voir toute la
  /// page »).
  bool get voitZoomCommandes =>
      _enseignant || (role == RoleSeance.eleve && optionQ6);

  /// « Support », « Avec notes », « Tableau » : invisibles sans support
  /// presente (plan V2 §4.2) ; jamais chez l'eleve.
  bool get voitAffichagesPartages => _enseignant && supportPresente != null;

  /// TB-9 : « Ranger dans la bibliotheque », au menu du titre du support
  /// presente ; enseignant seulement, jamais chez l'eleve (TB14).
  bool get voitRanger => _enseignant && supportPresente != null && !estFinie;

  /// TB-9 (plan V2 §12) : « Effacer les notes » de la surface montree (la
  /// page du support, ou le tableau libre), quand des notes s'y voient ;
  /// jamais en « Support » (notes cachees), jamais chez l'eleve.
  bool get voitEffacerNotes {
    if (!_enseignant || estFinie) return false;
    final VueSurface surface = vueSurface;
    if (surface == VueSurface.supportSeul) return false;
    if (notesAffichees.isNotEmpty) return true;
    return surface == VueSurface.tableauLibre &&
        (tableauLibre?.aDesNotes ?? false);
  }

  /// TB-9 : l'effacement porte sur le tableau libre (« … du tableau ? »),
  /// sinon sur la page du support (« … de cette page ? »).
  bool get effacementDuTableau => vueSurface == VueSurface.tableauLibre;

  /// TB-9 : le nombre de notes de la seance attachees a un support range
  /// (toutes pages de sa version) : la carte dit qu'elles sont conservees.
  int notesDuSupport(SupportPageFixe range) => notesSurface
      .where(
        (TraitVectoriel trait) =>
            trait.ancrage.resourceId == range.id &&
            trait.ancrage.resourceVersionId == range.version,
      )
      .length;
  bool get voitSignalVideo => _enseignant && signalEnseignant != null;

  /// CHRONO-ETAT (11/11/2026) : la personne conduit la seance, c'est elle
  /// qui tient l'heure. Son chrono prend les teintes d'urgence et sonne ;
  /// celui des autres reste sobre et muet.
  bool get conduitLaSeance => _enseignant;

  /// Le rail de navigation enseignant : desktop seulement (image CLV-06).
  bool voitRail(Gabarit gabarit) => _enseignant && gabarit == Gabarit.desktop;

  /// Quitter mene l'enseignant au cahier de transmission (S l.861-863).
  bool get quitterOuvreCahier => _enseignant;

  /// Guidee : la vignette est plus grande (S CLV-05, ≈ 160 a 300 de large).
  bool get vignetteAgrandie => _guidee;

  /// Q8 : guidee desktop, la video dans une colonne a droite du support,
  /// jamais par-dessus. Ailleurs, la vignette reste en coin du support.
  bool videoACoteDuSupport(Gabarit gabarit) =>
      _guidee && optionQ8 && gabarit == Gabarit.desktop;

  /// Guidee : le micro s'appelle « Parler » et les disques Parler et Camera
  /// sont pleins (Q1).
  bool get dockColore => _guidee && optionQ1;

  /// Connectes maintenant, derive de la liste (I-6).
  int get connectes => eleves
      .where((EleveSeance e) => e.statut == StatutEleveSeance.connecte)
      .length;

  /// Inscrits de la Classe.
  int get inscrits => eleves.length;

  /// « Eleves 1/3 », ou `null` hors enseignant.
  String? get compteurEleves => _enseignant && elevesConnus
      ? t.salle.seance.compteurEleves(connectes: connectes, inscrits: inscrits)
      : null;

  /// Le recapitulatif de fin (CLV-10) : enseignant seulement, seance finie.
  /// L'eleve et la guidee ne voient jamais ni presence ni recapitulatif.
  bool get voitRecapitulatifFin => _enseignant && fin != null;

  /// Connectes au moins une fois (recapitulatif de fin, meme source).
  int get connectesAuMoinsUneFois =>
      eleves.where((EleveSeance e) => e.aEteConnecte).length;

  // --- Barre du support (I-5, I-7) ---

  /// « Page {numero} sur {total} » et ses fleches, qui changent la page de
  /// tous : enseignant, dans les Commandes, a toutes les tailles (TB-4,
  /// UX_REVIEW_TB n. 10).
  bool get voitPaginationCommandes =>
      _enseignant && (support != null || supportPresente != null);

  /// La page montree dans les Commandes : celle du support presente, sinon
  /// celle de la diapositive, ou `null` sans support.
  ({int page, int total})? get pageCommandes {
    final SupportPageFixe? fixe = supportPresente;
    if (fixe != null) return (page: fixe.page, total: fixe.total);
    final SupportSeance? diapositive = support;
    if (diapositive != null) {
      return (page: diapositive.page, total: diapositive.pages);
    }
    return null;
  }

  /// Lecture (zoom local, « Ajuster a l'ecran ») et Affichage (Focus) dans
  /// les Commandes : enseignant, un support montre ; rien n'est diffuse.
  bool get voitLectureCommandes => _enseignant
      ? support != null
      : support != null || supportPresente != null;

  /// « 1 / 12 » en lecture seule : eleve standard, desktop.
  bool voitIndicateurPage(Gabarit gabarit) =>
      role == RoleSeance.eleve && support != null && gabarit == Gabarit.desktop;

  /// Zoom local : enseignant, et eleve standard si Q6 ; jamais en guidee.
  bool voitZoomLocal(Gabarit gabarit) =>
      support != null &&
      gabarit == Gabarit.desktop &&
      (_enseignant || (role == RoleSeance.eleve && optionQ6));

  /// Le dock, dans l'ordre (I-4).
  ///
  /// TB-2 (VIS-01, plan V2 §4.1, UX_REVIEW_TB n. 1) : la barre de l'appel
  /// est Micro, Camera, Quitter, dans cet ordre. Agrandir la quitte (le
  /// Focus est dans Commandes ; la salle garde « Reduire » tant que le focus
  /// local est actif, [DockSeance.agrandi]) ; Reseau la quitte (un
  /// indicateur, D5). TB-4 (CMD-01) : Supports devient la Bibliotheque des
  /// Commandes, les outils leur onglet « Outils » ; Partager, sans effet
  /// avant BR-1, n'est pas repris (« Presenter » de la Bibliotheque, TB-8).
  List<CommandeDock> get commandesDock => _sansVoixApresFin(_commandesDock);

  /// SALLE-1E (13) : la seance est finie, on ne parle plus ni ne montre plus
  /// d'image ; il ne reste que la sortie.
  List<CommandeDock> _sansVoixApresFin(List<CommandeDock> toutes) => apresLaFin
      ? <CommandeDock>[
          for (final CommandeDock c in toutes)
            if (c != CommandeDock.micro &&
                c != CommandeDock.camera &&
                !(sortieSurLaScene && c == CommandeDock.quitter))
              c,
        ]
      : toutes;

  List<CommandeDock> get _commandesDock => switch (role) {
    RoleSeance.enseignant => const <CommandeDock>[
      CommandeDock.micro,
      CommandeDock.camera,
      CommandeDock.tableau,
      CommandeDock.quitter,
    ],
    RoleSeance.eleve => <CommandeDock>[
      CommandeDock.micro,
      if (cameraAutorisee) CommandeDock.camera,
      CommandeDock.quitter,
    ],
    // SALLE-1B (B05) : l'enfant en Interface guidee suit la page partagee, avec
    // le micro et quitter, rien d'autre a toucher.
    RoleSeance.guidee => const <CommandeDock>[
      CommandeDock.micro,
      CommandeDock.quitter,
    ],
  };

  /// S0.3 : le tableau blanc est affiche (aucune page presentee, la feuille
  /// du tableau libre a sa place).
  bool get tableauOuvert => supportPresente == null && tableauLibre != null;

  /// TB-2 (plan V2 §18.1) : la barre de l'appel reste visible, sans
  /// masquage temporise : un panneau ouvert, une erreur critique de
  /// connexion (reconnexion, echec, hors ligne) ou de media (micro refuse
  /// par le systeme, P09).
  bool get visioMaintenue =>
      (voitBoutonsPanneaux && panneau != PanneauOuvert.aucun) ||
      // TB-10 : les Commandes de l'eleve ouvertes sont un panneau ouvert.
      (!_enseignant && panneau == PanneauOuvert.commandes) ||
      // TB-3 : le contexte deplie est un panneau ouvert (TB7).
      contexteOuvert ||
      !commandesPublicationActives ||
      microBloque;

  // --- Capsule et contexte (TB-3 : UI-01, CTX-01, CTX-02 ; plan V2 §4.3) ---

  /// Pendant le partage, la capsule compacte remplace la vignette video :
  /// avatar statique, temoin d'enregistrement reel, oeil du controle. Hors
  /// partage, la vignette reste (00_REPRISE §6.5).
  ///
  /// Le partage est celui du chantier (plan V2 §8) : un support PRESENTE a
  /// la classe ([supportPresente], TB-1b), affiche par la surface
  /// ([support]). Les etats anterieurs (diapositive seule) et la Classe
  /// Live, qui ne portent pas encore [supportPresente] (TB-BR), gardent la
  /// vignette.
  bool get voitCapsule =>
      supportPresente != null && support != null && !estFinie;

  /// La vignette video de l'enseignant se pose sur la surface : jamais
  /// pendant le partage (la capsule la remplace), et seulement si la camera
  /// de l'enseignant publie.
  bool get voitVignetteSurSupport => cameraEnseignantActive && !voitCapsule;

  /// TB-6 (plan V2 §12) : sur le tableau libre, la phrase « Choisissez un
  /// support ou ecrivez au tableau. » s'adresse a qui peut choisir le
  /// support : l'enseignant ; l'eleve voit le tableau sans consigne.
  bool get voitConsigneTableauLibre => role == RoleSeance.enseignant;

  /// TB-RC (revue TB-R, m23) : la salle de qui mene la seance (colonne
  /// d'outils et vignette de tablette plus etroite). Capacite lue par les
  /// widgets a la place du role.
  bool get meneLaSeance => _enseignant;

  // --- Support recu (TB-RC, revue TB-R M1 ; plan V2 §12) ---

  /// L'etat du support presente chez la personne devant l'ecran : le
  /// destinataire seul (eleve, guidee) ; l'enseignant suit l'ouverture dans
  /// la Bibliotheque. Sans support presente, rien a attendre.
  EtatSupportRecu get etatSupportRecu =>
      _enseignant || supportPresente == null || estFinie
      ? EtatSupportRecu.pret
      : supportRecu;

  /// La phrase du §12 cote eleve, ou `null` quand le support est la.
  String? get texteSupportRecu => switch (etatSupportRecu) {
    EtatSupportRecu.pret => null,
    EtatSupportRecu.enChargement => t.salle.seance.surface.supportArrive,
    EtatSupportRecu.indisponible => t.salle.seance.surface.supportIndisponible,
  };

  /// La cause probable et quoi faire (K-59), sous la phrase de l'echec.
  String? get detailSupportRecu =>
      etatSupportRecu == EtatSupportRecu.indisponible
      ? t.salle.seance.surface.supportIndisponibleDetail
      : null;

  /// Le dernier contenu reste, marque « en attente » (§12).
  bool get supportEnAttente => etatSupportRecu != EtatSupportRecu.pret;

  /// « Reessayer » sans quitter la seance (§12) : seulement l'echec.
  bool get voitReessayerSupport =>
      etatSupportRecu == EtatSupportRecu.indisponible;

  /// TB-RC (revue TB-R, m11) : un changement de presentation (page, support,
  /// Tableau) est annonce discretement a qui le recoit : eleve, guidee et
  /// observateurs (lecture). L'enseignant, qui le fait, ne l'entend pas.
  bool get annonceLaPresentation => !_enseignant;

  /// Le contexte deplie se montre : seulement depuis la capsule.
  bool get contexteOuvert => voitCapsule && contexte != ContexteOuvert.aucun;

  /// Le point rouge d'enregistrement n'est jamais montre : aucun cours n'est
  /// capte (reponse A-01 du directeur, 17/10/2026). Le champ [enregistrement]
  /// reste lu par la demonstration, sans effet a l'ecran.
  bool get voitPointEnregistrement => false;

  /// L'oeil : seulement si la donnee du controle existe (§4.3).
  bool get voitOeilControle => controle != null;

  /// Le nom lu de l'avatar de la capsule (§20) : « Afficher les informations
  /// de Sayyid Ibrahim » ; le nom n'est jamais ecrit dans la capsule.
  String get libelleAvatarCapsule =>
      t.salle.seance.capsule.avatar(deNom: deDevant(nomEnseignant));

  /// Le nom lu de l'oeil (§20), ou `null` sans donnee.
  String? get libelleOeilCapsule => switch (controle) {
    EtatControle.possible => t.salle.seance.capsule.controlePossible,
    EtatControle.actif => t.salle.seance.capsule.controleActif,
    null => null,
  };

  /// L'etat du controle ecrit dans le contexte, ou `null` sans donnee.
  String? get texteControle => switch (controle) {
    EtatControle.possible => t.salle.seance.contexte.controlePossible,
    EtatControle.actif => t.salle.seance.contexte.controleActif,
    null => null,
  };

  /// L'explication sous l'etat du controle : un controle possible ne dit
  /// pas qu'une personne observe maintenant (§19.6).
  String? get explicationControle => switch (controle) {
    EtatControle.possible => t.salle.seance.contexte.controlePossibleDetail,
    EtatControle.actif => t.salle.seance.contexte.controleActifDetail,
    null => null,
  };

  /// Le nom lu de « Reduire » (§20) : le panneau des participants de
  /// l'enseignant, ou les informations de la seance d'un eleve.
  String get libelleReduireContexte => _enseignant
      ? t.salle.seance.contexte.reduireParticipants
      : t.salle.seance.contexte.reduireInformations;

  // --- Surface pedagogique (TB-1b) ---

  /// Ce que montre la surface (PED-01 a PED-04), derive de l'etat partage.
  VueSurface get vueSurface {
    if (supportPresente == null) return VueSurface.tableauLibre;
    return switch (affichage) {
      AffichagePartage.support => VueSurface.supportSeul,
      AffichagePartage.avecNotes => VueSurface.supportAvecNotes,
      AffichagePartage.tableau => VueSurface.tableauSupportMasque,
    };
  }

  /// TB-7a : l'ancrage des notes de la surface montree : la page presentee
  /// (ressource, version, numero), ou la feuille du tableau libre. Un trait
  /// d'une autre page ou d'une autre version ne s'y peint jamais (§13 :
  /// « ancien trait recu sur une nouvelle page »).
  ContentPosition? get ancrageSurface {
    final SupportPageFixe? page = supportPresente;
    if (page != null) {
      return ContentPosition.page(
        resourceId: page.id,
        resourceVersionId: page.version,
        page: page.page,
      );
    }
    if (tableauLibre != null) {
      return const ContentPosition.page(
        resourceId: TableauLibre.idRessource,
        page: 1,
      );
    }
    return null;
  }

  /// Les notes de la surface montree, et elles seules.
  List<TraitVectoriel> get notesAffichees {
    final ContentPosition? ancrage = ancrageSurface;
    if (ancrage == null) return const <TraitVectoriel>[];
    return <TraitVectoriel>[
      for (final TraitVectoriel trait in notesSurface)
        if (trait.ancrage == ancrage) trait,
    ];
  }

  /// Les inscrits autorises a ecrire (Participants, TB15).
  List<EleveSeance> get elevesAutorisesAEcrire =>
      eleves.where((EleveSeance e) => e.peutEcrire).toList();

  /// La personne devant l'ecran peut-elle ecrire ? L'enseignant toujours ;
  /// un eleve seulement si sa ligne porte l'autorisation (TB14). En
  /// demonstration, l'eleve est retrouve par son prenom.
  bool get peutEcrire =>
      _enseignant ||
      (prenomEleve != null &&
          eleves.any(
            (EleveSeance e) => e.prenom == prenomEleve && e.peutEcrire,
          ));

  /// Copie modifiee.
  VueSeance copyWith({
    RoleSeance? role,
    HorlogeSeance? horloge,
    bool sansHorloge = false,
    BornesChrono? chrono,
    bool sansChrono = false,
    PauseSeance? pause,
    bool sansPause = false,
    String? echecPause,
    bool? apresLaFin,
    bool? sortieSurLaScene,
    ConnexionSeance? connexion,
    bool? videoSuspendue,
    bool? reseauDansIle,
    bool? onVousEntendMal,
    VisiteSeance? visite,
    bool sansVisite = false,
    FileRecitation? recitation,
    bool? appelRecu,
    SupportSeance? support,
    bool sansSupport = false,
    bool? enregistrementConfirme,
    bool? cameraAutorisee,
    bool? microBloque,
    CauseMicroBloque? causeMicro,
    bool? microEnAttente,
    String? recitantPrenom,
    List<EleveSeance>? eleves,
    FinSeance? fin,
    PanneauOuvert? panneau,
    bool? tutoiement,
    bool? releveTenu,
    AffichagePartage? affichage,
    SupportPageFixe? supportPresente,
    bool sansSupportPresente = false,
    PartageSupport? partageSupport,
    TableauLibre? tableauLibre,
    EtatEnregistrement? enregistrement,
    EtatControle? controle,
    bool sansControle = false,
    ContexteOuvert? contexte,
    List<TraitVectoriel>? notesSurface,
    List<SupportPageFixe>? supportsRanges,
    bool? ecritureRetiree,
    SynchroTableau? synchroTableau,
    Set<String>? traitsNonPartages,
    ConservationNotes? conservation,
    EtatSupportRecu? supportRecu,
  }) => VueSeance(
    role: role ?? this.role,
    nomClasse: nomClasse,
    nomEnseignant: nomEnseignant,
    initialesEnseignant: initialesEnseignant,
    idEnseignant: idEnseignant,
    idEleve: idEleve,
    prenomEleve: prenomEleve,
    horloge: sansHorloge ? null : horloge ?? this.horloge,
    chrono: sansChrono ? null : chrono ?? this.chrono,
    pause: sansPause ? null : pause ?? this.pause,
    echecPause: echecPause ?? this.echecPause,
    apresLaFin: apresLaFin ?? this.apresLaFin,
    sortieSurLaScene: sortieSurLaScene ?? this.sortieSurLaScene,
    connexion: connexion ?? this.connexion,
    videoSuspendue: videoSuspendue ?? this.videoSuspendue,
    reseauDansIle: reseauDansIle ?? this.reseauDansIle,
    onVousEntendMal: onVousEntendMal ?? this.onVousEntendMal,
    enregistrementConfirme:
        enregistrementConfirme ?? this.enregistrementConfirme,
    visite: sansVisite ? null : visite ?? this.visite,
    recitation: recitation ?? this.recitation,
    appelRecu: appelRecu ?? this.appelRecu,
    support: sansSupport ? null : support ?? this.support,
    cameraEnseignantActive: cameraEnseignantActive,
    cameraAutorisee: cameraAutorisee ?? this.cameraAutorisee,
    microBloque: microBloque ?? this.microBloque,
    causeMicro: causeMicro ?? this.causeMicro,
    microEnAttente: microEnAttente ?? this.microEnAttente,
    recitantPrenom: recitantPrenom ?? this.recitantPrenom,
    signalEnseignant: signalEnseignant,
    eleves: eleves ?? this.eleves,
    elevesConnus: elevesConnus,
    supports: supports,
    fin: fin ?? this.fin,
    panneau: panneau ?? this.panneau,
    notificationsNonLues: notificationsNonLues,
    groupeId: groupeId,
    tutoiement: tutoiement ?? this.tutoiement,
    releveTenu: releveTenu ?? this.releveTenu,
    affichage: affichage ?? this.affichage,
    supportPresente: sansSupportPresente
        ? null
        : supportPresente ?? this.supportPresente,
    partageSupport: sansSupportPresente
        ? null
        : partageSupport ?? this.partageSupport,
    tableauLibre: tableauLibre ?? this.tableauLibre,
    enregistrement: enregistrement ?? this.enregistrement,
    controle: sansControle ? null : controle ?? this.controle,
    contexte: contexte ?? this.contexte,
    notesSurface: notesSurface ?? this.notesSurface,
    supportsRanges: supportsRanges ?? this.supportsRanges,
    titreEnseignant: titreEnseignant,
    ecritureRetiree: ecritureRetiree ?? this.ecritureRetiree,
    synchroTableau: synchroTableau ?? this.synchroTableau,
    traitsNonPartages: traitsNonPartages ?? this.traitsNonPartages,
    conservation: conservation ?? this.conservation,
    supportRecu: supportRecu ?? this.supportRecu,
  );
}

/// SITUATIONS-GRAVES (directeur, 11/11/2026, defaut n° 3 du releve) :
/// pourquoi le navigateur n'ouvre pas le micro.
enum CauseMicroBloque {
  /// La permission du micro est refusee (par la personne ou le navigateur).
  refuse,

  /// Le micro est deja pris par une autre application ou une autre fenetre.
  occupe,

  /// Aucun micro n'est trouve sur l'appareil.
  absent,

  /// Une autre raison, que le navigateur ne nomme pas clairement.
  autre,
}

/// La cause probable d'un refus du micro, lue dans la phrase du navigateur
/// (`getUserMedia`), comme pour la camera (`causeEchecCamera`, D14).
CauseMicroBloque causeEchecMicro(String erreur) {
  bool dit(List<String> mots) => mots.any(erreur.contains);
  if (dit(<String>[
    'NotAllowedError',
    'PermissionDenied',
    'Permission',
    'permission',
    'SecurityError',
  ])) {
    return CauseMicroBloque.refuse;
  }
  if (dit(<String>[
    'NotReadableError',
    'TrackStartError',
    'Could not start',
    'AbortError',
  ])) {
    return CauseMicroBloque.occupe;
  }
  if (dit(<String>['NotFoundError', 'DevicesNotFound', 'not found'])) {
    return CauseMicroBloque.absent;
  }
  return CauseMicroBloque.autre;
}

/// Ce qui se passe et quoi faire, en mots simples (K-59).
String texteCauseMicro(CauseMicroBloque cause) => switch (cause) {
  CauseMicroBloque.refuse => t.salle.situations.microRefuse,
  CauseMicroBloque.occupe => t.salle.situations.microOccupe,
  CauseMicroBloque.absent => t.salle.situations.microAbsent,
  CauseMicroBloque.autre => t.salle.situations.microAutre,
};
