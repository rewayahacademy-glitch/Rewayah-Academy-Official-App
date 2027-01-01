// Les rappels de la salle de seance.
//
// Regle de lib/CLAUDE.md : un bouton qui ne peut pas aboutir n'est pas rendu.
// Un rappel `null` ici = le bouton correspondant n'existe pas a l'ecran. Dans
// `/salle`, les outils et Supports restent nuls tant que BR-1 ne les a pas
// cables ; la demonstration les fournit tous.

import 'package:flutter/foundation.dart';

import '../../core/icons/app_icons.dart';
import 'bibliotheque_seance.dart';
import 'vue_seance.dart';

/// Les outils d'enseignement, enseignant seulement.
enum OutilEnseignement { pointeur, ecrire, marquer, masquer }

/// Le geste de bascule, qui rend la phrase de l'echec ou `null` (un nom de type
/// : l'analyse de [ActionsSeance] lit les champs).
typedef GesteChangerCamera = Future<String?> Function();

/// Un geste propre au document ouvert (« Taille des mots », « A dire ») : sa
/// cle, son icone, son nom, et ce qu'il fait.
typedef GesteDocument = ({
  Key cle,
  AppIcon icone,
  String libelle,
  VoidCallback onPress,
});

/// Les rappels d'une salle de seance.
@immutable
class ActionsSeance {
  const ActionsSeance({
    this.onRetour,
    this.onQuitter,
    this.onMicro,
    this.onCamera,
    this.onAgrandir,
    this.onReseau,
    this.onEleves,
    this.onSupports,
    this.onCommandes,
    this.onAffichage,
    this.onAjusterEcran,
    this.onOutil,
    this.onPagePrecedente,
    this.onPageSuivante,
    this.onZoomMoins,
    this.onZoomPlus,
    this.onNotifications,
    this.onReglages,
    this.onCompte,
    this.onNaviguer,
    this.onRappeler,
    this.onChoisirPourReciter,
    this.onNoter,
    this.onSignaler,
    this.onOuvrirSupport,
    this.onBibliotheque,
    this.onReessayerConnexion,
    this.onContinuerSansMicro,
    this.onOuvrirReglages,
    this.onContexte,
    this.onPresenter,
    this.onRanger,
    this.onAllerA,
    this.gestesDocument = const <GesteDocument>[],
    this.onEffacerNotes,
    this.onAutoriserEcrire,
    this.onPause,
    this.onTableau,
    this.onChangerCamera,
    this.onEcrireClasse,
  });

  /// « Changer de camera » (menu « Plus » du telephone et de la tablette),
  /// camera ouverte seulement. Rend la phrase de l'echec, ou `null` quand le
  /// cote a change. `null` : la ligne n'est pas rendue.
  final GesteChangerCamera? onChangerCamera;

  /// « Ecrire a la classe » : `null` quand le serveur ne l'ouvre pas.
  final VoidCallback? onEcrireClasse;

  /// S0.3 : ouvre ou ferme le tableau blanc pour la classe (enseignant) ;
  /// `null` : pas de bouton.
  final VoidCallback? onTableau;

  /// « Autoriser a ecrire » ou « Retirer l'autorisation d'ecrire » sur la fiche
  /// d'un eleve, selon [EleveSeance.peutEcrire] (une bascule). L'autorisation
  /// ne delegue ni la page, ni le support, ni l'effacement global. `null` :
  /// l'action n'est pas rendue.
  final ValueChanged<EleveSeance>? onAutoriserEcrire;

  /// Demarre la pause programmee, ou la termine si elle est en cours. `null` :
  /// la commande n'existe pas a l'ecran (jamais grisee) ; seul l'enseignant qui
  /// en a la capacite la recoit.
  final VoidCallback? onPause;

  /// « Ranger dans la bibliotheque » retire le support presente, sans rien
  /// effacer ; le tableau libre revient. Aucune confirmation (action
  /// reversible). `null` : l'entree n'est pas rendue (Classe Live avant TB-BR).
  final VoidCallback? onRanger;

  /// Aller ailleurs dans le document ouvert : dans le Coran (sourate, verset,
  /// recherche, signet), dans un livre de classe (sa table) ; `null` pour un
  /// document sans table.
  final VoidCallback? onAllerA;

  /// Les gestes propres au document ouvert, a cote d'« Aller a » (la taille des
  /// mots d'un livre de classe, ce que l'enseignant a a dire) ; vide sans eux.
  final List<GesteDocument> gestesDocument;

  /// Efface les notes de la surface montree (la page du support, ou le tableau
  /// libre), APRES la confirmation de la salle. `null` : l'entree n'est pas
  /// rendue.
  final VoidCallback? onEffacerNotes;

  /// « Presenter » l'apercu choisi dans la Bibliotheque en seance. Le futur se
  /// termine quand le support est charge, avec son activation pour la classe,
  /// que la Bibliotheque n'appelle que si l'enseignant n'a pas renonce
  /// entre-temps ; il echoue sinon, et la classe garde le support d'avant
  /// ([PresenterSupport]). `null` : l'ancien selecteur (SelecteurRessources).
  final PresenterSupport? onPresenter;

  /// L'avatar de la capsule deplie le contexte de l'enseignant, l'oeil le meme
  /// contexte a la section du controle ; « Reduire » rend
  /// [ContexteOuvert.aucun]. `null` : l'avatar reste une image, l'oeil un
  /// indicateur, rien n'est tapable.
  final ValueChanged<ContexteOuvert>? onContexte;

  // Les ecrans de secours. `null` : l'action n'est pas rendue.

  /// « Reessayer » du bloc d'erreur de connexion.
  final VoidCallback? onReessayerConnexion;

  /// « Continuer sans micro » de la feuille micro bloque.
  final VoidCallback? onContinuerSansMicro;

  /// « Ouvrir les reglages » : `null` tant que la plateforme ne le permet
  /// pas (BR-1, aucun paquet de permission).
  final VoidCallback? onOuvrirReglages;

  // Les quatre actions de la fiche d'un eleve, reprises de l'ancienne fiche de
  // seance : aucune ne touche au support ni a la page. `null` : l'action n'est
  // pas rendue (jamais grisee).
  final ValueChanged<EleveSeance>? onRappeler;
  final ValueChanged<EleveSeance>? onChoisirPourReciter;
  final ValueChanged<EleveSeance>? onNoter;
  final ValueChanged<EleveSeance>? onSignaler;

  // Le panneau Supports, repris de `ClassLibraryPicker` : l'appelant reste
  // maitre de la suite (remplacer le support partage, fermer le panneau).

  /// « Ouvrir » (Reprendre) et les lignes des Recents.
  final ValueChanged<SupportDisponible>? onOuvrirSupport;

  /// « Voir tout », la ligne de la Bibliotheque de la Classe et « Voir toute
  /// la bibliotheque ».
  final VoidCallback? onBibliotheque;

  /// Le chevron ‹ de l'en-tete. Passe par la meme confirmation que Quitter.
  final VoidCallback? onRetour;

  /// Quitter (dock) et l'icone de sortie de la guidee.
  final VoidCallback? onQuitter;
  final VoidCallback? onMicro;
  final VoidCallback? onCamera;
  final VoidCallback? onAgrandir;
  final VoidCallback? onReseau;
  final VoidCallback? onEleves;
  final VoidCallback? onSupports;

  /// Le declencheur « Commandes » ouvre ou reduit le panneau pedagogique (etat
  /// local, jamais diffuse). Nul : pas de declencheur.
  final VoidCallback? onCommandes;

  /// TB-4 : « Support », « Avec notes », « Tableau », un clic chacun (TB3).
  /// Nul : le choix n'est pas rendu (aucun champ partage avant TB-BR-13 en
  /// Classe Live).
  final ValueChanged<AffichagePartage>? onAffichage;

  /// « Ajuster a l'ecran » (section Lecture) retablit le cadrage personnel,
  /// sans rien diffuser. Nul : pas de bouton.
  final VoidCallback? onAjusterEcran;
  final ValueChanged<OutilEnseignement>? onOutil;
  final VoidCallback? onPagePrecedente;
  final VoidCallback? onPageSuivante;
  final VoidCallback? onZoomMoins;
  final VoidCallback? onZoomPlus;
  final VoidCallback? onNotifications;
  final VoidCallback? onReglages;

  /// Le menu du compte. `null` : le compte s'affiche sans chevron.
  final VoidCallback? onCompte;

  /// Une entree du rail enseignant (desktop) : la route cible, apres la
  /// confirmation de Quitter. `null` : le rail n'est pas rendu.
  final ValueChanged<String>? onNaviguer;

  /// Les memes rappels, Focus et sa sortie passes par la salle, qui replie puis
  /// restaure ses panneaux.
  ActionsSeance avecAgrandir(VoidCallback? onAgrandir) =>
      avecPanneaux(onAgrandir: onAgrandir);

  ActionsSeance avecPanneaux({
    VoidCallback? onAgrandir,
    VoidCallback? onEleves,
    VoidCallback? onBibliotheque,
    VoidCallback? onTableau,
  }) => ActionsSeance(
    onRetour: onRetour,
    onQuitter: onQuitter,
    onMicro: onMicro,
    onCamera: onCamera,
    onAgrandir: onAgrandir ?? this.onAgrandir,
    onReseau: onReseau,
    onEleves: onEleves ?? this.onEleves,
    onSupports: onSupports,
    onCommandes: onCommandes,
    onAffichage: onAffichage,
    onAjusterEcran: onAjusterEcran,
    onOutil: onOutil,
    onPagePrecedente: onPagePrecedente,
    onPageSuivante: onPageSuivante,
    onZoomMoins: onZoomMoins,
    onZoomPlus: onZoomPlus,
    onNotifications: onNotifications,
    onReglages: onReglages,
    onCompte: onCompte,
    onNaviguer: onNaviguer,
    onRappeler: onRappeler,
    onChoisirPourReciter: onChoisirPourReciter,
    onNoter: onNoter,
    onSignaler: onSignaler,
    onOuvrirSupport: onOuvrirSupport,
    onBibliotheque: onBibliotheque ?? this.onBibliotheque,
    onReessayerConnexion: onReessayerConnexion,
    onContinuerSansMicro: onContinuerSansMicro,
    onOuvrirReglages: onOuvrirReglages,
    onContexte: onContexte,
    onPause: onPause,
    onPresenter: onPresenter,
    onRanger: onRanger,
    onAllerA: onAllerA,
    gestesDocument: gestesDocument,
    onEffacerNotes: onEffacerNotes,
    onAutoriserEcrire: onAutoriserEcrire,
    onTableau: onTableau ?? this.onTableau,
    onChangerCamera: onChangerCamera,
    onEcrireClasse: onEcrireClasse,
  );
}
