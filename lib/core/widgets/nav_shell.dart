import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../accessibilite/effacement_barre_basse.dart';
import '../accessibilite/texte_sans_coupure.dart';
import '../domain/enums.dart';
import '../gestion_eleves/porte_bureau.dart' show EntreeEspace;
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../nouveautes/nouveautes.dart';
import '../preferences/preferences_locales.dart';
import '../router/routes.dart';
import '../theme/app_elevation.dart';
import '../theme/app_gabarit.dart';
import '../theme/app_metriques.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'avatar_compte.dart';
import 'avatar_tile.dart' show AppAvatar;
import 'badge_non_lu.dart' show PastilleNombre;
import 'brand_logo.dart';
import 'cercle_selectionnable.dart';
import 'halo_compte.dart';
import 'halo_lumiere.dart' show ArbitreLumieres;
import 'indicateur_liquide.dart';
import 'menu_actions.dart';
import 'page_shell.dart' show FondDeCoquille, NavigationDeCoquille;
import 'pressable.dart';

/// Une destination de premier niveau.
@immutable
class Destination {
  /// Cree une destination.
  const Destination({
    required this.libelle,
    required this.icone,
    required this.chemin,
    this.enPied = false,
    this.essentielle = true,
    this.nouveaute,
    this.compte = false,
    this.compteur,
    this.compteurLu,
  });

  /// ACCUEIL-CANDIDAT (directeur, 20/11/2026) : un nombre a montrer en
  /// pastille sur l'icone (les messages recus non lus, par exemple), ou
  /// `null` (par defaut : rien ne change). 0 ou moins : rien n'est pose.
  final int? compteur;

  /// La phrase que le lecteur d'ecran entend apres le libelle quand
  /// [compteur] est pose (« 3 messages non lus ») ; donnee par l'appelant,
  /// qui sait ce qu'il compte.
  final String? compteurLu;

  /// La meme destination, avec [nombre] en pastille ; [lu] pour le lecteur
  /// d'ecran.
  Destination avecCompteur(int nombre, {required String lu}) => Destination(
    libelle: libelle,
    icone: icone,
    chemin: chemin,
    enPied: enPied,
    essentielle: essentielle,
    nouveaute: nouveaute,
    compte: compte,
    compteur: nombre,
    compteurLu: lu,
  );

  /// Vrai quand une pastille de [compteur] est a poser.
  bool get aCompteur => (compteur ?? 0) > 0;

  /// Le libelle lu : le nom, la nouveaute, puis le compteur.
  String libelleLu({required bool nouveau}) {
    final String base = libelleAvecNouveaute(libelle, nouveau);
    return aCompteur && compteurLu != null ? '$base, $compteurLu' : base;
  }

  /// NAV-REFONTE (decision du directeur du 09/11/2026) : vrai pour la
  /// destination du Compte (Compte, Profil, Mon espace selon le role). Sur
  /// telephone, elle quitte la pilule et devient le cercle a sa fin, avec la
  /// photo de la personne. Une seule par role ; les autres formes (rail,
  /// colonne laterale) la gardent dans leur liste.
  final bool compte;

  /// NOUVEAUTES (07/11/2026) : la cle de nouveaute de cet onglet ; le badge
  /// « Nouveau » s'y pose tant que le serveur la signale, et l'appui la
  /// marque vue.
  final String? nouveaute;

  /// Le libelle affiche et lu.
  final String libelle;

  /// L'icone, dans ses deux graisses : `regular` au repos, `fill` a l'etat
  /// actif.
  final AppIcon icone;

  /// Le chemin de la route. C'est ce que [NavShell] rend a l'appelant.
  final String chemin;

  /// Vrai quand la destination est **epinglee en bas** du rail et de la barre
  /// laterale (le Compte du tuteur, manifeste visuel Tuteur V1 section 4.2).
  ///
  /// L'ordre de la barre basse ne change pas : elle y reste a sa place dans la
  /// liste. Seule la colonne laterale la separe des autres.
  final bool enPied;

  /// Faux quand la destination n'est **pas essentielle** : le Mode
  /// Accessibilite (`InterfaceMode.enfant`) ne la met pas dans la barre
  /// (MA-NAV-1). Elle reste une route de la meme arborescence, atteinte par
  /// un autre chemin de l'ecran (l'Accueil de l'eleve porte un bloc Coran
  /// permanent). Vrai par defaut : seule une destination qui a un autre acces
  /// peut passer a faux, sinon un ecran n'aurait plus d'entree.
  final bool essentielle;
}

/// Les destinations de premier niveau d'un role, dans l'ordre de la barre.
///
/// Fonction pure, a part du cablage : la regle des quatre destinations se
/// verifie sans monter de routeur.
///
/// **MA-2 (27/09/2026) : l'eleve a les memes quatre destinations dans les
/// deux presentations**, standard et Mode Accessibilite (`InterfaceMode
/// .enfant`) : Accueil, Ma classe, Coran, Mon espace (doc 06 §3, MA17 ; choix
/// provisoire du directeur Q1). Le mode ne cree pas une seconde application :
/// fin du « aucune destination » de l'ancien mode enfant. Les routes ne
/// changent pas : Ma classe mene a `/eleve/suivi` (le Suivi s'atteint donc
/// depuis Ma classe), Mon espace a `/compte`. Le parametre [mode] reste pour
/// les autres roles et la signature ; il ne change plus rien a l'eleve.
///
/// **MA-NAV-1 (02/10/2026)** : en Mode Accessibilite la barre ne garde que
/// les destinations [Destination.essentielle] ; pour l'eleve les quatre le
/// sont (MA-CMD-1 : le Coran reste dans la barre, decision deleguee du
/// 02/10). L'arborescence et les routes ne changent pas :
/// seule la liste montree est plus courte. Pour retrouver la branche du
/// routeur d'une destination, on lit la liste **complete**
/// (`destinationsPour(mode: InterfaceMode.standard)`), jamais l'index de la
/// liste courte ([indexDansBarre]).
///
/// **Lot B2 (29/10/2026)** : l'eleve adulte ([eleveAdulte], la capacite
/// « eleve autonome » servie, jamais le role) a sa propre barre, Aujourd'hui,
/// Apprendre, Suivi, Profil (dossier maitre 08.1 ; competence mots-rewayah).
/// Memes routes que l'eleve, dans un autre ordre : les branches du routeur
/// restent celles de la liste de l'eleve ([destinationsPour] sans
/// [eleveAdulte]), retrouvees par leur chemin, jamais par leur rang.
///
/// Le comptable n'a pas de coquille : une destination unique ne monte pas une
/// barre. Le controleur en a une a quatre destinations depuis le 27/09/2026
/// (C13).
List<Destination> destinationsPour({
  required AppRole role,
  required InterfaceMode mode,
  bool eleveAdulte = false,
}) {
  final List<Destination> completes = switch (role) {
    // Lot B2 : Aujourd'hui mene a `/eleve` (que le routeur ouvre sur
    // l'accueil adulte), Apprendre a l'espace Apprendre (lot 5), Suivi a ses
    // seances, Profil au compte.
    AppRole.student when eleveAdulte => <Destination>[
      Destination(
        libelle: t.nav.eleve.aujourdhui,
        icone: AppIcons.journee,
        chemin: Routes.eleve,
      ),
      Destination(
        libelle: t.nav.eleve.apprendre,
        icone: AppIcons.apprendre,
        chemin: Routes.eleveApprendre,
      ),
      Destination(
        libelle: t.nav.eleve.suivi,
        icone: AppIcons.suivi,
        chemin: Routes.eleveSuivi,
      ),
      Destination(
        libelle: t.nav.eleve.profil,
        icone: AppIcons.profil,
        chemin: Routes.compte,
        compte: true,
      ),
    ],
    // L'ordre est celui des branches de la coquille eleve dans
    // `app_router.dart` (Accueil, Ma classe, Apprendre) : les deux doivent rester
    // d'accord. Mon espace n'a pas de branche, il se rejoint par `go`.
    AppRole.student => <Destination>[
      Destination(
        libelle: t.nav.eleve.accueil,
        icone: AppIcons.accueil,
        chemin: Routes.eleve,
      ),
      Destination(
        libelle: t.nav.eleve.maClasse,
        icone: AppIcons.classes,
        chemin: Routes.eleveSuivi,
      ),
      Destination(
        // ESPACE-APPRENDRE (lot 5, 12/11/2026) : l'onglet s'appelle
        // « Apprendre » pour le mineur comme pour l'adulte ; il ouvre
        // l'espace a trois onglets, le Coran est un document de sa
        // Bibliotheque. MA-CMD-1 (02/10/2026) : la destination RESTE dans la
        // barre du Mode Accessibilite (4 destinations).
        libelle: t.nav.eleve.apprendre,
        icone: AppIcons.apprendre,
        chemin: Routes.eleveApprendre,
      ),
      Destination(
        libelle: t.nav.eleve.monEspace,
        icone: AppIcons.profil,
        chemin: Routes.compte,
        compte: true,
      ),
    ],
    // **Accueil, Messages, Suivi, Compte**, dans cet ordre et sur tous les
    // formats (ONGLETS-FAMILLE, accepte par le directeur le 11/12/2026 ;
    // auparavant Accueil, Foyer, Historique, Compte). Le Foyer (les profils
    // des enfants) est range dans Compte : il reste une branche de la coquille
    // tuteur, la derniere, hors de cette liste, et le cercle Compte est allume
    // quand on y est (`_CoquilleNavigation`). L'ordre de cette liste est celui
    // des branches de la coquille tuteur dans `app_router.dart`.
    AppRole.guardian => <Destination>[
      Destination(
        libelle: t.nav.tuteur.accueil,
        icone: AppIcons.accueil,
        chemin: Routes.tuteurAccueil,
      ),
      Destination(
        libelle: t.com.socle.lexique.messages,
        icone: AppIcons.discussion,
        chemin: Routes.tuteurMessages,
      ),
      Destination(
        libelle: t.nav.tuteur.suivi,
        icone: AppIcons.historique,
        chemin: Routes.tuteurSuivi,
        nouveaute: CleNouveaute.historiqueClasse,
      ),
      Destination(
        libelle: t.nav.tuteur.compte,
        icone: AppIcons.profil,
        chemin: Routes.tuteurCompte,
        enPied: true,
        compte: true,
      ),
    ],
    // **Aujourd'hui, Classes, Messages, Compte** depuis NAV-REFONTE (09/11/2026),
    // auparavant Aujourd'hui, Classes, Disponibilites, Profil, dans cet ordre et sur
    // tous les formats (regle E10). ADR-027 et ses trois destinations sont
    // remplaces par la decision du directeur du 26/09/2026 : Classes devient
    // une destination de premier niveau. « Compte » ne revient pas : `ENS-05`
    // (Profil) porte toujours l'acces aux parametres, deconnexion comprise.
    // L'ordre de cette liste est celui des branches de la coquille enseignant
    // dans `app_router.dart` : les deux doivent rester d'accord.
    AppRole.teacher => <Destination>[
      Destination(
        libelle: t.nav.enseignant.journee,
        icone: AppIcons.journee,
        chemin: Routes.enseignantJournee,
      ),
      Destination(
        libelle: t.nav.enseignant.classes,
        icone: AppIcons.classes,
        chemin: Routes.enseignantClasses,
      ),
      // NAV-REFONTE (decision du directeur du 09/11/2026) : Messages entre
      // dans la barre ; les disponibilites en sortent (remplies a l'accueil,
      // salle 3, puis modifiables par « Mes disponibilites » dans Compte).
      Destination(
        libelle: t.com.socle.lexique.messages,
        icone: AppIcons.discussion,
        chemin: Routes.enseignantMessages,
      ),
      Destination(
        libelle: t.nav.enseignant.compte,
        icone: AppIcons.profil,
        chemin: Routes.enseignantProfil,
        compte: true,
      ),
    ],
    // **Controle, Historique, Echanges, Compte**, dans cet ordre et sur tous
    // les formats (C13, document 08 du 27/09/2026 §4.1). Le choix precedent,
    // « une seule destination, qui ne monte pas de barre », est remplace par
    // ce document, plus recent (DESIGN-GOV §1). Les trois premieres sont les
    // branches de la coquille controleur dans `app_router.dart`, dans le meme
    // ordre ; Compte est `/compte`, partage, rejoint par `go`.
    AppRole.controller => <Destination>[
      Destination(
        libelle: t.nav.controleur.controle,
        icone: AppIcons.controleQualite,
        chemin: Routes.controleur,
      ),
      Destination(
        libelle: t.nav.controleur.historique,
        icone: AppIcons.historique,
        chemin: Routes.controleurHistorique,
      ),
      Destination(
        libelle: t.nav.controleur.echanges,
        icone: AppIcons.discussion,
        chemin: Routes.controleurEchanges,
      ),
      Destination(
        libelle: t.nav.controleur.compte,
        icone: AppIcons.profil,
        chemin: Routes.compte,
        compte: true,
      ),
    ],
    // **Aujourd'hui, Paiements, Tresorerie, Compte**, dans cet ordre et sur
    // tous les formats (Comptable V1, CPT-F ; spec Finance operationnelle
    // §45 « bottom navigation reelle » ; `UX_REVIEW_FINANCE_COMPTABLE_L0.md`
    // §3, DR-01). Les planches montraient une barre de 7 a 10 entrees : le
    // depot n'en admet que quatre, le second niveau (A effectuer,
    // Contractuels, Beneficiaires ; Coffres, Encaissements, Rapprochement)
    // vit en onglets dans la page (`navigation_comptable.dart`). Les trois
    // premieres sont les branches de la coquille comptable dans
    // `app_router.dart`, dans le meme ordre ; Compte est `/compte`, partage,
    // rejoint par `go`. ADR-003 (« hors de l'arborescence en MVP-0 ») est
    // remplace par la spec du 04/10/2026.
    AppRole.accountant => <Destination>[
      Destination(
        libelle: t.comptable.nav.aujourdhui,
        icone: AppIcons.journee,
        chemin: Routes.comptable,
      ),
      Destination(
        libelle: t.comptable.nav.paiements,
        icone: AppIcons.paiements,
        chemin: Routes.comptablePaiements,
      ),
      Destination(
        libelle: t.comptable.nav.tresorerie,
        icone: AppIcons.coffre,
        chemin: Routes.comptableTresorerie,
      ),
      Destination(
        libelle: t.comptable.nav.compte,
        icone: AppIcons.profil,
        chemin: Routes.compte,
        compte: true,
      ),
    ],
    // **L'admin n'en tient plus aucune ici depuis le lot IA-01** (19 septembre
    // 2026) : l'operateur a impose une architecture a huit domaines, au dela
    // de ce que `maxDestinations` peut rendre en barre physique. L'admin a
    // desormais sa propre coquille, `AdminShell`
    // (`lib/core/widgets/admin_shell.dart`, `lib/core/admin/admin_domaine.dart`),
    // qui ne partage pas cette limite de quatre : elle est nee pour un role a
    // barre courte, et huit domaines en feraient un menu si on les y forcait.
    AppRole.admin => const <Destination>[],
    // L'associe n'a qu'une page, comme le comptable : pas de barre.
    AppRole.associe => const <Destination>[],
  };

  final List<Destination> destinations = mode == InterfaceMode.enfant
      ? completes.where((Destination d) => d.essentielle).toList()
      : completes;

  assert(
    destinations.length <= NavShell.maxDestinations,
    'Aucun role n a plus de ${NavShell.maxDestinations} destinations de '
    'premier niveau (03-architecture-information.md section 5).',
  );
  return destinations;
}

/// L'index, dans la liste montree [visibles], de la destination qui porte
/// l'index [indexComplet] de la liste [completes] (celle des branches du
/// routeur).
///
/// Nul quand cette destination n'est pas dans la barre (Coran en Mode
/// Accessibilite) : aucune destination n'est alors surlignee, comme sur un
/// ecran secondaire. En presentation standard les deux listes sont
/// identiques et l'index ne change pas.
int? indexDansBarre({
  required List<Destination> visibles,
  required List<Destination> completes,
  required int? indexComplet,
}) {
  if (indexComplet == null ||
      indexComplet < 0 ||
      indexComplet >= completes.length) {
    return null;
  }
  final int index = visibles.indexWhere(
    (Destination d) => d.chemin == completes[indexComplet].chemin,
  );
  return index == -1 ? null : index;
}

/// Les entrees secondaires d'un role : les ecrans hors barre qu'un pied de
/// coquille doit encore exposer.
///
/// **Vide pour tous les roles depuis le 24/09/2026.** Le tuteur y portait
/// « Mon compte », seule sortie vers la deconnexion, et invisible sous 600 :
/// Compte est desormais sa quatrieme destination, et le laisser ici le
/// ferait apparaitre deux fois (mandat Tuteur V1 section 4). L'eleve et
/// l'enseignant portent deja leur compte dans leurs destinations ; le
/// controleur et le comptable n'ont pas de coquille ; l'admin a la sienne.
List<Destination> secondairesPour({required AppRole role}) =>
    const <Destination>[];

/// La navigation de premier niveau, dans ses trois formes.
///
/// **Une seule liste de destinations alimente les trois formes** : barre basse
/// flottante sous 600, colonne laterale a partir de 600, repliee en rail de
/// 80 ou depliee en barre laterale de 256 avec le mot-symbole
/// (`docs/archive/2026-09-pre-remise-a-plat/design/03-architecture-information.md`
/// section 5 ; manifeste visuel Tuteur V1 sections 3.4 et 4). Trois listes
/// finiraient par diverger.
///
/// Deux regles portees par l'API :
///
/// - **quatre destinations au maximum**, pour tous les roles. C'est la seule
///   chose qui empeche la barre basse de devenir un menu. Une cinquieme est
///   refusee par une assertion, pas par la relecture ;
/// - **zero destination est un cas legitime**, et meme une : le controleur
///   n'en a qu'une (l'eleve en a quatre dans les deux presentations depuis
///   MA-2). Aucun chrome
///   n'est alors rendu, et l'ecran occupe toute la place.
///
/// **Zone sure** : la barre basse consomme l'encart bas, le contenu ne le
/// recoit donc plus ; la barre ne recoit pas l'encart haut, qui appartient au
/// contenu. Avant le 24/09/2026, la barre posee dans une `Column` sous un
/// contenu en `SafeArea` complet appliquait l'encart bas deux fois et
/// consommait aussi l'encart haut (recette C11, section 5.6). Meme regle
/// pour la colonne laterale et l'encart de son cote.
class NavShell extends StatelessWidget {
  /// Cles stables pour verifier les trois presentations adaptatives du shell.
  static const Key barreBasseKey = ValueKey<String>('nav-shell-barre-basse');

  /// La rangee d'onglets de la barre basse quand elle defile (libelles qui
  /// ne tiennent pas ensemble, meme a [echelleMinimaleLisible]).
  static const Key barreBasseDefileKey = ValueKey<String>(
    'nav-shell-barre-basse-defile',
  );
  static const Key railKey = ValueKey<String>('nav-shell-rail');

  /// H19-E (STU-3 au telephone) : la cle du nom de l'espace ecrit en haut,
  /// sous la barre basse, quand la personne a plusieurs espaces.
  static const Key cleContexteTelephone = ValueKey<String>(
    'nav-shell-contexte-telephone',
  );
  static const Key barreLateraleKey = ValueKey<String>(
    'nav-shell-barre-laterale',
  );

  /// Cle du bouton de repli ou de depli de la colonne laterale.
  static const Key boutonRepliKey = ValueKey<String>('nav-shell-bouton-repli');

  /// Cle du Compte au pied du panneau (photo, prenom, menu), sur tablette et
  /// ordinateur (NAV-REFONTE etape 3).
  static const Key piedCompteKey = ValueKey<String>('nav-shell-pied-compte');

  /// La cle de la pastille du compteur de la destination [chemin].
  static Key cleCompteur(String chemin) =>
      ValueKey<String>('nav-shell-compteur-$chemin');

  /// Cree la coquille de navigation.
  ///
  /// **Volontairement non `const`** : les deux assertions portent sur la
  /// longueur d'une liste, et la longueur d'une liste n'est pas une expression
  /// constante. Rendre le constructeur `const` obligerait a les retirer, or
  /// c'est par elles que la regle des quatre destinations tient.
  // ignore: prefer_const_constructors_in_immutables
  NavShell({
    required this.destinations,
    required this.indexActif,
    required this.onAller,
    required this.child,
    this.secondaires = const <Destination>[],
    this.onAllerSecondaire,
    this.masquerBarreBasse = false,
    this.libellesDansLeRail = false,
    this.halo,
    this.onHaloTouche,
    this.onDeconnexion,
    this.entreeEspace,
    this.contexte,
    super.key,
  }) : assert(
         destinations.length <= maxDestinations,
         'Aucun role n a plus de $maxDestinations destinations de premier '
         'niveau : au dela, la barre devient un menu '
         '(03-architecture-information.md section 5).',
       ),
       assert(
         indexActif == null ||
             indexActif >= 0 && indexActif < destinations.length ||
             destinations.isEmpty,
         'La destination active doit exister dans la liste, ou etre nulle '
         'sur un ecran secondaire qui n en est pas une.',
       );

  /// Les destinations du role courant.
  final List<Destination> destinations;

  /// L'index de la destination courante.
  ///
  /// **Nul sur un ecran secondaire** : aucune destination n'est alors
  /// surlignee, mais le chrome reste la pour qu'on puisse en sortir.
  final int? indexActif;

  /// Ce qui se passe quand une destination est choisie. Recoit son chemin.
  final void Function(String chemin) onAller;

  /// L'ecran affiche.
  final Widget child;

  /// Les entrees secondaires, sous les destinations de la colonne laterale.
  ///
  /// **Elles ne comptent pas dans les quatre destinations**, et ne sont
  /// jamais rendues dans la barre basse. Aucun role n'en a plus depuis que
  /// Compte est une destination du tuteur ([secondairesPour]) ; le parametre
  /// reste pour un ecran hors barre qui en aurait besoin.
  final List<Destination> secondaires;

  /// Ce qui se passe quand une entree secondaire est choisie.
  ///
  /// Volontairement distinct de `onAller` : une destination est une branche de
  /// la coquille `go_router` et se rejoint par son index, alors qu'une entree
  /// secondaire est une route de premier niveau **hors** de la coquille.
  final void Function(String chemin)? onAllerSecondaire;

  /// Vrai sur une **tache focalisee** (ajout de profil, questionnaire,
  /// emetteur QR, sous-pages de preferences, consentement) : sur telephone,
  /// la barre basse disparait et l'ecran porte son propre disque retour
  /// (manifeste visuel Tuteur V1 section 4.2 point 5). La colonne laterale
  /// reste visible sur tablette et bureau.
  final bool masquerBarreBasse;

  /// NAV-REFONTE, etape 2a (decision du directeur du 09/11/2026) : ce que le
  /// halo du cercle Compte signale (alerte urgente, nouveautes a lire), ou
  /// `null` : aucun halo, le cercle mene directement au Compte. Calcule hors
  /// du shell par une fonction pure de la source ; jamais deduit d'un role.
  /// La barre flottante seule le montre (le rail et la colonne a l'etape 3).
  final EtatHaloCompte? halo;

  /// Appele quand le cercle Compte est touche avec un [halo] : la coquille y
  /// marque « Nouveau » comme vu (il s'eteint) ; Urgent reste allume tant
  /// que la situation dure (arbitrage du garde-cap du 09/11/2026).
  final void Function(EtatHaloCompte halo)? onHaloTouche;

  /// NAV-REFONTE etape 3 (11/11/2026) : « Se deconnecter », dans le menu du
  /// Compte au pied du panneau (tablette et ordinateur). Nul : l'entree n'est
  /// pas proposee (un test, une galerie) ; le Compte reste atteint.
  final VoidCallback? onDeconnexion;

  /// L'autre espace de la meme personne, dans le menu du Compte (tablette et
  /// ordinateur) : « Bureau de la direction » pour un enseignant ou un comptable
  /// qui porte des capacites d'equipe. Nul : rien.
  final EntreeEspace? entreeEspace;

  /// H5-H6 (STU-3) : le nom du contexte ou la personne travaille (« Enseignant »,
  /// « Bureau de la direction »), ecrit sous son nom au pied du panneau, quand
  /// elle en a plusieurs. Nul : rien. H19-E (STU-3 au telephone) : sous la
  /// barre basse, le meme nom est ecrit en haut de l'ecran, comme le bureau
  /// ecrit le sien dans sa barre ; rien ne bouge dans la barre du bas.
  final String? contexte;

  /// Vrai quand le rail replie garde le **nom visible** de chaque
  /// destination, sous son icone, au lieu de l'infobulle seule.
  ///
  /// C'est la forme d'avant le chantier Tuteur V1 (rail Material a libelles),
  /// gardee pour l'eleve et l'enseignant : le rail a icones seules est une
  /// decision de la maquette du tuteur, et la navigation des autres roles ne
  /// change pas sans decision du directeur (revue phase 0, jetons D2 et
  /// routes D3).
  final bool libellesDansLeRail;

  /// Le nombre maximal de destinations de premier niveau.
  static const int maxDestinations = 4;

  /// Hauteur minimale de la barre basse flottante, hors zone sure.
  ///
  /// PE-E3 (directeur, 19/11/2026 : « barre du bas moins haute, zones
  /// tactiles plus genereuses ») : la hauteur de la capsule de l'onglet ouvert
  /// (une cible de 48) et un retrait de 4 de chaque cote, et plus 64. La
  /// capsule est concentrique a la pilule (rayon interieur = rayon exterieur
  /// moins la marge : deux arrondis pleins).
  static const double hauteurBarre =
      AppTouchTarget.standard + 2 * retraitCapsule;

  /// PE-E3 : le retrait de la capsule (et de chaque icone) dans la pilule.
  /// Ce retrait fait partie de la zone tactile de l'onglet : toucher le bord
  /// de la pilule au droit d'un onglet ouvre cet onglet.
  static const double retraitCapsule = AppSpacing.xs;

  /// COHERENCE-VISUELLE (11/12/2026) : le rayon de la capsule de l'onglet
  /// ouvert, concentrique a la pilule : `AppRadius.interieur(rayon de la
  /// pilule, retrait)`.
  static final double rayonCapsule = AppRadius.interieur(
    hauteurBarre / 2,
    retraitCapsule,
  );

  /// Epaisseur du soulignement de la destination active de la barre basse.
  /// Gardee pour la colonne laterale ; la barre flottante n'a plus de
  /// soulignement depuis NAV-REFONTE.
  static const double epaisseurSoulignement = 3;

  /// NAV-REFONTE : l'anneau d'accent du cercle Compte quand il est ouvert.
  static const double epaisseurAnneauCompte = 3;

  /// NAV-REFONTE : sous cette largeur d'ecran, les marges laterales de la
  /// barre flottante passent de 16 a 12 (le cercle prend sa place).
  static const double largeurEtroite = 360;

  /// Vrai quand la presentation courante est le Mode Accessibilite (guide) :
  /// lu dans le theme (`AppMetriques`), jamais passe en parametre d'ecran
  /// (MA-NAV-1).
  static bool guide(BuildContext context) =>
      Theme.of(context).extension<AppMetriques>()?.estEnfant ?? false;

  /// Echelle de texte maximale des libelles de la barre basse : au-dela, un
  /// libelle de quatre onglets ne tient plus dans sa colonne. Le libelle
  /// reste lu en entier par le lecteur d'ecran.
  static const double echelleTexteMaxBarre = 1.5;

  /// Echelle de texte maximale des libelles de la barre du Mode Accessibilite.
  ///
  /// Plafond de 1,3 : le theme du guide part deja de 20 pt, et a 1,5 un mot de
  /// sept lettres se coupe dans un onglet de 320. Un texte regle a x2 par
  /// l'utilisateur grandit bien dans la barre. Le libelle passe a la ligne
  /// sans ellipse (la barre grandit avec lui) et le lecteur d'ecran le lit
  /// toujours en entier.
  static const double echelleTexteMaxGuide = 1.3;

  /// Epaisseur du contour franc de la barre du Mode Accessibilite (le filet de
  /// carte standard fait 1) : le seul trait plus epais du composant, nomme ici
  /// pour ne pas etre un chiffre litteral au milieu du dessin.
  static const double epaisseurContourGuide = 2;

  // HALO 2a-bis (pilote, 11/11/2026) : l'arbitre des lumieres, pose une
  // seule fois ici, couvre l'ecran et le cercle Compte reunis ; une seule
  // lumiere y tourne a la fois.
  @override
  Widget build(BuildContext context) =>
      ArbitreLumieres(child: _construire(context));

  Widget _construire(BuildContext context) {
    // Moins de deux destinations : il n'y a rien a choisir, donc rien a
    // afficher. Une barre a une seule entree n'est pas une navigation, c'est
    // un titre.
    if (destinations.length < 2) {
      return child;
    }

    final Gabarit gabarit = AppGabarit.de(context);
    if (gabarit.chrome == ChromeNavigation.barreBasse) {
      if (masquerBarreBasse) {
        return child;
      }
      // FIL-ARIANE : la barre basse est une sortie visible ; `PageShell` n'y
      // ajoute pas de disque retour de repli.
      return NavigationDeCoquille(
        child: _CoquilleBarreBasse(
          guide: guide(context),
          destinations: destinations,
          indexActif: indexActif,
          onAller: onAller,
          halo: halo,
          onHaloTouche: onHaloTouche,
          child: switch (contexte) {
            final String ici => _ContexteEcritEnHaut(
              contexte: ici,
              child: child,
            ),
            null => child,
          },
        ),
      );
    }

    return NavigationDeCoquille(
      child: _AvecColonne(
        gabarit: gabarit,
        destinations: destinations,
        indexActif: indexActif,
        onAller: onAller,
        secondaires: secondaires,
        onAllerSecondaire: onAllerSecondaire,
        libellesDansLeRail: libellesDansLeRail,
        guide: guide(context),
        halo: halo,
        onHaloTouche: onHaloTouche,
        onDeconnexion: onDeconnexion,
        entreeEspace: entreeEspace,
        contexte: contexte,
        child: child,
      ),
    );
  }
}

/// Le contenu et la barre basse flottante, sur telephone.
///
/// MA-CMD-1 (finition, 02/10/2026) : la coquille pose un
/// [ControleurBarreBasse] ; pendant la lecture du Coran en Mode
/// Accessibilite, `CommandesMasquables(effacerBarreBasse: true)` y signale
/// que ses commandes se sont masquees, et la barre s'efface avec elles pour
/// rendre sa hauteur au Coran. Elle revient a la meme touche, et des que le
/// lecteur se ferme. Aucun autre ecran ne la pilote : partout ailleurs elle
/// reste ou elle est.
class _CoquilleBarreBasse extends StatefulWidget {
  const _CoquilleBarreBasse({
    required this.guide,
    required this.destinations,
    required this.indexActif,
    required this.onAller,
    required this.child,
    this.halo,
    this.onHaloTouche,
  });

  final bool guide;
  final List<Destination> destinations;
  final int? indexActif;
  final void Function(String chemin) onAller;
  final Widget child;
  final EtatHaloCompte? halo;
  final void Function(EtatHaloCompte halo)? onHaloTouche;

  @override
  State<_CoquilleBarreBasse> createState() => _CoquilleBarreBasseEtat();
}

class _CoquilleBarreBasseEtat extends State<_CoquilleBarreBasse> {
  final ControleurBarreBasse _controleur = ControleurBarreBasse();

  /// Le fond de la page affichee, publie par elle ([FondDeCoquille]).
  final ValueNotifier<Color?> _fondDePage = ValueNotifier<Color?>(null);

  /// Les cles de l'effet liquide : stables d'une construction a l'autre.
  final _ClesLiquide _cles = _ClesLiquide();

  /// BANDE-BARRE : la hauteur de la barre flottante, mesuree (zone sure
  /// comprise) ; l'encart bas de la page. Avant la premiere mesure, celle
  /// de la barre standard.
  final ValueNotifier<double> _hauteurBarre = ValueNotifier<double>(
    NavShell.hauteurBarre + AppSpacing.md,
  );

  /// Vrai quand la barre effacee a fini son fondu et a quitte l'arbre.
  bool _barreRetiree = false;

  /// BARRE-FLUIDE-ONGLETS (directeur, 12/12/2026 : « le switch entre les
  /// liens plante un peu, surtout juste apres le chargement ») : le routeur
  /// reconstruit la coquille a chaque changement d'un provider qu'il lit
  /// (notifications, nouveautes, session), avec une liste de destinations
  /// NEUVE mais identique. Sans memoire, chaque tick reconstruisait toute la
  /// barre pendant la goutte (mesure : 10 ticks = 36 onglets reconstruits au
  /// lieu de 6). La barre est donc gardee tant que ce qu'elle montre ne change
  /// pas ; ses callbacks passent par le widget courant, jamais figes.
  Widget? _barre;
  List<Destination>? _destinationsBarre;
  int? _indexBarre;
  bool? _guideBarre;
  EtatHaloCompte? _haloBarre;
  bool? _haloTouchableBarre;

  bool _memeDestinations(List<Destination> a, List<Destination> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      final Destination x = a[i];
      final Destination y = b[i];
      if (x.libelle != y.libelle ||
          x.chemin != y.chemin ||
          x.icone != y.icone ||
          x.compte != y.compte ||
          x.nouveaute != y.nouveaute ||
          x.compteur != y.compteur ||
          x.compteurLu != y.compteurLu) {
        return false;
      }
    }
    return true;
  }

  Widget _barreFlottante() {
    final List<Destination>? avant = _destinationsBarre;
    if (_barre != null &&
        avant != null &&
        _memeDestinations(avant, widget.destinations) &&
        _indexBarre == widget.indexActif &&
        _guideBarre == widget.guide &&
        _haloBarre == widget.halo &&
        _haloTouchableBarre == (widget.onHaloTouche != null)) {
      return _barre!;
    }
    _destinationsBarre = widget.destinations;
    _indexBarre = widget.indexActif;
    _guideBarre = widget.guide;
    _haloBarre = widget.halo;
    _haloTouchableBarre = widget.onHaloTouche != null;
    return _barre = _BarreFlottante(
      guide: widget.guide,
      destinations: widget.destinations,
      indexActif: widget.indexActif,
      onAller: (String chemin) => widget.onAller(chemin),
      halo: widget.halo,
      onHaloTouche: widget.onHaloTouche == null
          ? null
          : (EtatHaloCompte h) => widget.onHaloTouche?.call(h),
      cles: _cles,
    );
  }

  @override
  void dispose() {
    _controleur.dispose();
    _fondDePage.dispose();
    _hauteurBarre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    // Le contenu garde son identite quand la barre s'efface : seul son
    // encart bas change.
    final Widget contenu = FondDeCoquille(
      fond: _fondDePage,
      child: EffacementBarreBasse(controleur: _controleur, child: widget.child),
    );
    // BANDE-BARRE (directeur, 11/11/2026, apres le 10/11) : la barre FLOTTE
    // sur la page. Aucune place reservee : le contenu passe sous la pilule
    // et le cercle, et jamais un rectangle ne le coupe au-dessus d'eux. La
    // fin du contenu n'est jamais cachee : la page recoit la hauteur de la
    // barre en encart bas (`MediaQuery.padding`), qu'une page qui defile
    // ajoute a sa fin et qu'un menu evite. Une feuille du bas ouverte par la
    // page efface la barre le temps qu'elle reste ouverte
    // (`ControleurBarreBasse.effacerPourUneFeuille`).
    final MediaQueryData requete = MediaQuery.of(context);
    return ValueListenableBuilder<Color?>(
      valueListenable: _fondDePage,
      builder: (BuildContext context, Color? fond, Widget? enfant) =>
          ColoredBox(
            color: fond ?? palette.surfaceCanvas.background,
            child: enfant,
          ),
      child: ValueListenableBuilder<bool>(
        valueListenable: _controleur,
        child: contenu,
        builder: (BuildContext context, bool effacee, Widget? contenu) {
          return ValueListenableBuilder<double>(
            valueListenable: _hauteurBarre,
            child: contenu,
            builder: (BuildContext context, double hauteur, Widget? contenu) {
              // La barre revient : elle rentre dans l'arbre, puis en fondu.
              if (!effacee) _barreRetiree = false;
              final double encart = effacee
                  ? requete.padding.bottom
                  : math.max(requete.padding.bottom, hauteur);
              return Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  MediaQuery(
                    data: requete.copyWith(
                      padding: requete.padding.copyWith(bottom: encart),
                      viewPadding: requete.viewPadding.copyWith(
                        bottom: math.max(requete.viewPadding.bottom, encart),
                      ),
                    ),
                    child: contenu!,
                  ),
                  PositionedDirectional(
                    start: 0,
                    end: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      ignoring: effacee,
                      child: ExcludeSemantics(
                        excluding: effacee,
                        child: AnimatedOpacity(
                          opacity: effacee ? 0 : 1,
                          duration: AppMouvement.feuilleFermeture,
                          curve: AppMouvement.sortie,
                          // Effacee : une fois le fondu fini, la barre quitte
                          // l'arbre (MA-CMD-1 : elle n'existe plus pour le
                          // lecteur d'ecran ni pour le toucher).
                          onEnd: () {
                            if (mounted && _controleur.value) {
                              setState(() => _barreRetiree = true);
                            }
                          },
                          child: effacee && _barreRetiree
                              ? const SizedBox.shrink()
                              : _MesureHauteur(
                                  onHauteur: (double h) {
                                    if (_hauteurBarre.value != h) {
                                      _hauteurBarre.value = h;
                                    }
                                  },
                                  child: MediaQuery.removePadding(
                                    context: context,
                                    removeTop: true,
                                    child: _barreFlottante(),
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// H19-E (STU-3 au telephone, decision du pilote du 18/12/2026 : « l'espace
/// de l'enseignant ecrit son nom comme le bureau ecrit "Bureau de la
/// direction", rien deplace dans la barre du bas ») : le nom de l'espace ou
/// travaille la personne qui en a plusieurs, une ligne en haut de l'ecran,
/// dans la zone sure, au-dessus de la page. Texte seul, jamais un bouton : on
/// change d'espace au cercle Compte (« Profil »), la ligne qui ecrit la cible.
class _ContexteEcritEnHaut extends StatelessWidget {
  const _ContexteEcritEnHaut({required this.contexte, required this.child});

  final String contexte;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final double haut = MediaQuery.paddingOf(context).top;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsetsDirectional.only(
            start: AppPage.gouttiereMobile,
            end: AppPage.gouttiereMobile,
            top: haut + AppSpacing.sm,
          ),
          child: Text(
            contexte,
            key: NavShell.cleContexteTelephone,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.graisse(
              Theme.of(context).textTheme.labelLarge ?? const TextStyle(),
              FontWeight.w600,
            ).copyWith(color: palette.inkMuted.asBorderSide().color),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: child,
          ),
        ),
      ],
    );
  }
}

/// Rend la hauteur de son enfant apres chaque mise en page (la barre
/// flottante : sa hauteur devient l'encart bas de la page).
class _MesureHauteur extends SingleChildRenderObjectWidget {
  const _MesureHauteur({required this.onHauteur, required super.child});

  final ValueChanged<double> onHauteur;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenduMesureHauteur(onHauteur);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenduMesureHauteur renderObject,
  ) => renderObject.onHauteur = onHauteur;
}

class _RenduMesureHauteur extends RenderProxyBox {
  _RenduMesureHauteur(this.onHauteur);

  ValueChanged<double> onHauteur;
  double? _signalee;

  @override
  void performLayout() {
    super.performLayout();
    final double h = size.height;
    if (h == _signalee) return;
    _signalee = h;
    // Apres l'image : jamais de reconstruction pendant la mise en page.
    SchedulerBinding.instance.addPostFrameCallback((_) => onHauteur(h));
  }
}

/// La barre basse flottante : une pilule arrondie posee au-dessus de la zone
/// sure (manifeste visuel Tuteur V1 section 3.4, maquette V3).
///
/// Destination active : icone pleine, libelle en accent et soulignement de
/// trois points. Inactive : icone au trait et encre attenuee. Jamais la
/// couleur seule : l'etat « selectionne » est aussi annonce.
/// Les cles de l'effet liquide de la barre flottante : une par onglet, la
/// pilule et le cercle Compte.
class _ClesLiquide {
  final List<GlobalKey> onglets = List<GlobalKey>.generate(
    NavShell.maxDestinations,
    (int i) => GlobalKey(debugLabel: 'onglet-liquide-$i'),
  );
  final GlobalKey pilule = GlobalKey(debugLabel: 'pilule-liquide');
  final GlobalKey cercle = GlobalKey(debugLabel: 'cercle-liquide');
}

class _BarreFlottante extends StatelessWidget {
  const _BarreFlottante({
    required this.guide,
    required this.destinations,
    required this.indexActif,
    required this.onAller,
    required this.cles,
    this.halo,
    this.onHaloTouche,
  });

  /// Les cles de l'effet liquide.
  final _ClesLiquide cles;

  /// Le halo du cercle Compte, ou `null`.
  final EtatHaloCompte? halo;

  /// Le cercle a ete touche avec un halo.
  final void Function(EtatHaloCompte halo)? onHaloTouche;

  /// Mode Accessibilite : barre plus haute, onglets plus larges et espaces,
  /// libelles toujours visibles, contraste renforce (MA-NAV-1).
  final bool guide;
  final List<Destination> destinations;
  final int? indexActif;
  final void Function(String chemin) onAller;

  /// NAV-REFONTE (09/11/2026) : les onglets de la pilule, toutes les
  /// destinations sauf celle du cercle Compte ([Destination.compte]).
  List<Destination> get _onglets => <Destination>[
    for (final Destination d in destinations)
      if (!d.compte) d,
  ];

  /// La destination du cercle Compte, ou nulle (aucune pour ce role).
  Destination? get _compte {
    for (final Destination d in destinations) {
      if (d.compte) return d;
    }
    return null;
  }

  /// L'index de l'onglet actif dans [_onglets], nul si l'actif est le cercle
  /// ou si aucune destination n'est active.
  int? get _actifOnglet {
    final int? i = indexActif;
    if (i == null || i < 0 || i >= destinations.length) return null;
    if (destinations[i].compte) return null;
    return _onglets.indexOf(destinations[i]);
  }

  /// Vrai quand la destination active est le cercle Compte.
  bool get _compteActif {
    final int? i = indexActif;
    return i != null &&
        i >= 0 &&
        i < destinations.length &&
        destinations[i].compte;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppMetriques metriques = _metriques(context);

    // MA-CMD-1 : quatre onglets de 72 doivent tenir a 320 ; marges et ecarts
    // se resserrent alors (le Coran reste dans la barre).
    final bool serre = destinations.length >= 4;
    final double ecart = serre ? AppSpacing.xs : AppSpacing.sm;

    return KeyedSubtree(
      key: NavShell.barreBasseKey,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: AppSpacing.md),
        // INTEG-MINEURS-1 : la marge laterale ne tombe jamais a zero (la barre
        // touchait les deux bords a 320). Quand les minimums des onglets ne
        // tiennent plus dans ce qui reste, ce sont les onglets qui prennent des
        // parts egales (`_largeursOnglets` rend nul), pas la marge qui cede.
        child: Builder(
          builder: (BuildContext contexte) => _cadre(
            contexte,
            palette,
            metriques,
            serre ? AppSpacing.xs : AppSpacing.sm,
            ecart,
          ),
        ),
      ),
    );
  }

  Widget _cadre(
    BuildContext context,
    AppPalette palette,
    AppMetriques metriques,
    double margeGuide,
    double ecart,
  ) {
    final bool serre = destinations.length >= 4;
    final Destination? compte = _compte;
    // NAV-REFONTE : marges laterales de 16, 12 sous 360 (le cercle prend sa
    // place a cote de la pilule) ; 8 en Mode Accessibilite.
    final double marge = guide
        ? margeGuide
        : (MediaQuery.sizeOf(context).width < NavShell.largeurEtroite
              ? AppSpacing.md
              : AppSpacing.lg);
    final Widget pilule = DecoratedBox(
      decoration: BoxDecoration(
        // LIQUIDE-MATIERE (directeur, 11/11/2026) : la matiere de la barre,
        // sans contour (il cassait l'illusion). COHERENCE-VISUELLE
        // (directeur, 11/12/2026 : l'ombre est « primitive, années 1990 ») :
        // plus d'ombre ; la barre se detache par sa teinte
        // ([AppPalette.surfaceMatiere]).
        color: guide
            ? palette.surfaceRaised.background
            : palette.surfaceMatiere.background,
        borderRadius: guide ? metriques.arrondi : AppRadius.arrondiFull,
        // Guide (sans effet liquide) : contour franc (`borderStrong`), pour
        // que la barre se detache du fond (MA-NAV-1).
        border: guide
            ? Border.fromBorderSide(
                palette.borderStrong.asBorderSide(
                  width: NavShell.epaisseurContourGuide,
                ),
              )
            : null,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: guide
              ? metriques.cibleTactile + AppSpacing.xl
              : NavShell.hauteurBarre,
        ),
        // Guide : la hauteur de la barre suit le libelle, qui passe a la
        // ligne sans ellipse, plafonne par `echelleTexteMaxGuide`.
        child: guide
            ? Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: serre ? 0 : AppSpacing.xs,
                  vertical: AppSpacing.sm,
                ),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: NavShell.echelleTexteMaxGuide,
                  child: LayoutBuilder(
                    builder: (BuildContext contexte, BoxConstraints c) =>
                        _rangeesGuide(contexte, metriques, c, ecart),
                  ),
                ),
              )
            // PE-E3 : aucun retrait autour de la rangee. Chaque onglet prend
            // toute sa colonne, bord de la pilule compris (zone tactile), et
            // pose lui-meme sa capsule a 4 du bord ([NavShell.retraitCapsule]).
            : Padding(
                padding: EdgeInsets.zero,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: NavShell.echelleTexteMaxBarre,
                  // La part de la goutte dans la pilule : entre son fond et
                  // ses onglets.
                  child: CoucheLiquide(
                    child: LayoutBuilder(builder: _rangeeStandard),
                  ),
                ),
              ),
      ),
    );
    // Aucune marge au-dessus : l'ombre detache la pilule, et la barre ne
    // prend pas plus de hauteur que l'ancienne (une publication de la
    // Communaute se voit encore au premier ecran a 320 en texte x2).
    return Padding(
      padding: EdgeInsetsDirectional.symmetric(horizontal: marge),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: t.nav.principale,
        child: _liquide(
          context,
          palette,
          compte == null
              ? KeyedSubtree(key: cles.pilule, child: pilule)
              : Row(
                  children: <Widget>[
                    Expanded(
                      // LIQUIDE-MATIERE : le bout de la pilule reprend sa
                      // forme d'un petit rebond (mesure, rebond compris).
                      child: BordLiquide(
                        child: KeyedSubtree(key: cles.pilule, child: pilule),
                      ),
                    ),
                    // MA-CMD-1 : en Mode Accessibilite, quatre cibles de 72
                    // tiennent a 320 ; l'ecart avec la tuile se resserre a 4,
                    // comme entre les onglets.
                    // Le rond reserve deja sa place choisie (64) : 8 jusqu'a la
                    // pilule, meme ouvert (decision du 10/11/2026).
                    if (guide && serre) Ecart.hXs else Ecart.hSm,
                    // LIQUIDE-MATIERE : le cercle se detache de la pilule (ou
                    // y est absorbe) par un cou de matiere.
                    ReceptionLiquide(
                      child: _CercleCompte(
                        key: cles.cercle,
                        destination: compte,
                        actif: _compteActif,
                        guide: guide,
                        onAller: onAller,
                        halo: halo,
                        onHaloTouche: onHaloTouche,
                        apparition: indexActif,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// L'effet liquide (decisions du directeur du 10/11/2026) autour de la
  /// rangee standard : la goutte de l'onglet ouvert, et le pont jusqu'au
  /// cercle Compte. Le Mode Accessibilite garde ses tuiles, sans goutte.
  Widget _liquide(BuildContext context, AppPalette palette, Widget rangee) {
    if (guide) return rangee;
    final List<Destination> onglets = _onglets;
    final bool avecCompte = _compte != null;
    return IndicateurLiquide(
      cibles: <GlobalKey>[
        for (int i = 0; i < onglets.length; i++) cles.onglets[i],
        if (avecCompte) cles.cercle,
      ],
      zones: <GlobalKey>[cles.pilule, if (avecCompte) cles.cercle],
      indexActif: _compteActif ? onglets.length : _actifOnglet,
      couleur: palette.selectionBarre.background,
      // LIQUIDE-MATIERE (directeur, 11/11/2026) : la pilule et le cercle sont
      // une meme matiere, sans contour ; le cou qui les relie en a le fond,
      // jamais la couleur de selection (aucune ombre depuis
      // COHERENCE-VISUELLE, 11/12/2026).
      matiere: palette.surfaceMatiere.background,
      rapportDisque:
          MesuresCercle.compte.rondRepos / MesuresCercle.compte.rondChoisi,
      child: rangee,
    );
  }

  /// La rangee de la pilule standard (NAV-REFONTE) : l'onglet actif montre son
  /// nom a cote de l'icone pleine, sur un fond doux ; les autres n'ont que leur
  /// icone (cible de 48, nom lu et en infobulle).
  ///
  /// Si le nom ne tient pas a cote de l'icone (320 points, texte x2), il passe
  /// SOUS l'icone, sans ellipse ni coupure (arbitrage du garde-cap du 09/11).
  Widget _rangeeStandard(BuildContext contexte, BoxConstraints c) {
    final List<Destination> onglets = _onglets;
    final int? actif = _actifOnglet;
    const double cible = AppTouchTarget.standard;
    const double retrait = NavShell.retraitCapsule;
    // La largeur ou se posent les capsules (celle d'avant PE-E3, quand la
    // pilule avait 4 de marge interieure de chaque cote).
    final double interieur = c.maxWidth - 2 * retrait;
    bool empile = false;
    double? capsuleOuverte;
    if (actif != null && c.maxWidth.isFinite) {
      final TextStyle style = AppTypography.graisse(
        Theme.of(contexte).textTheme.labelLarge ?? const TextStyle(),
        FontWeight.w700,
      );
      final TextPainter p = TextPainter(
        text: TextSpan(text: onglets[actif].libelle, style: style),
        textDirection: Directionality.of(contexte),
        textScaler: MediaQuery.textScalerOf(contexte),
        maxLines: 1,
      )..layout();
      final double capsule = math.max(
        cible,
        // Arrondi au point superieur : la colonne ne coupe jamais le nom.
        (AppSpacing.xxl + AppSpacing.sm + p.width + 2 * AppSpacing.md)
            .ceilToDouble(),
      );
      p.dispose();
      empile = (onglets.length - 1) * cible + capsule > interieur;
      if (!empile) capsuleOuverte = capsule;
    }
    // PE-E3 : la zone tactile de chaque onglet remplit toute sa colonne, en
    // largeur comme en hauteur ; plus aucun vide entre deux onglets ou on
    // touchait la pilule sans rien ouvrir. L'onglet ouvert garde la largeur
    // de sa capsule et ses deux retraits ; les autres se partagent le reste
    // a parts egales.
    // L'onglet ouvert recoit en plus jusqu'a 16 de jeu, pris sur la place
    // laissee par les cibles minimales des autres : sa capsule n'est jamais
    // serree au point pres par la mesure de son nom.
    final double? colonneOuverte = capsuleOuverte == null
        ? null
        : capsuleOuverte +
              2 * retrait +
              math.min(
                AppSpacing.lg,
                math.max(
                  0,
                  interieur - (onglets.length - 1) * cible - capsuleOuverte,
                ),
              );
    // Nom empile (place insuffisante) : les onglets fermes gardent la cible
    // minimale, l'onglet ouvert prend tout le reste pour son nom (comme
    // avant PE-E3). Aucun onglet ouvert : parts egales.
    final double? ouverte =
        colonneOuverte ??
        (actif != null && empile
            ? c.maxWidth - (onglets.length - 1) * cible
            : null);
    final List<double>? largeurs = c.maxWidth.isFinite
        ? <double>[
            for (int i = 0; i < onglets.length; i++)
              ouverte == null
                  ? c.maxWidth / onglets.length
                  : i == actif
                  ? ouverte
                  : (c.maxWidth - ouverte) / (onglets.length - 1),
          ]
        : null;
    Widget colonne(int i, Widget onglet) => largeurs == null
        ? Expanded(child: onglet)
        : SizedBox(width: largeurs[i], child: onglet);
    // La hauteur de la rangee est celle de l'onglet le plus haut (la capsule
    // et ses retraits, ou le nom empile) ; chaque colonne la prend entiere.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < onglets.length; i++)
            colonne(
              i,
              _OngletBarre(
                cleDessin: cles.onglets[i],
                destination: onglets[i],
                actif: i == actif,
                empile: i == actif && empile,
                onAller: onAller,
              ),
            ),
        ],
      ),
    );
  }

  /// Les onglets du Mode Accessibilite dans [c] (ecart [ecart]).
  ///
  /// COUPE-MOTS-4 (decide par delegation le 09/10) : a 320 en texte x2,
  /// l'echelle commune des libelles ne descendait jamais sous 1, et quatre
  /// onglets ne laissaient pas a « Historique » ou « Disponibilités » leur
  /// largeur : « Historiq / ue », « Contrôl / e », « Échang / es ». Dans
  /// l'ordre, et seulement si le cas precedent ne suffit pas :
  ///
  /// 1. une rangee, chaque onglet recevant son mot le plus long a l'echelle
  ///    de l'appareil (au plus 1) ;
  /// 2. une rangee, l'echelle reduite jusqu'a [echelleMinimaleLisible]
  ///    (reduction bornee, comme la barre standard) ;
  /// 3. deux rangees de deux onglets : la barre grandit, chaque onglet a la
  ///    moitie de la largeur. Toutes les destinations restent visibles
  ///    (pas de defilement, qui en cacherait une a l'utilisateur guide).
  Widget _rangeesGuide(
    BuildContext contexte,
    AppMetriques metriques,
    BoxConstraints c,
    double ecart,
  ) {
    final List<Destination> destinations = _onglets;
    final int n = destinations.length;
    final double disponible = c.maxWidth - ecart * (n - 1);
    final double facteur = MediaQuery.textScalerOf(contexte).scale(1);
    double somme(List<double> l) =>
        l.fold<double>(0, (double a, double b) => a + b);
    List<double>? largeurs = _largeursOnglets(
      _minimumsOnglets(contexte, metriques),
      disponible,
    );
    if (largeurs == null && facteur > echelleMinimaleLisible) {
      final List<double> reduits = _minimumsOnglets(
        contexte,
        metriques,
        echelle: echelleMinimaleLisible,
      );
      if (somme(reduits) <= disponible) {
        largeurs = _largeursOnglets(reduits, disponible);
      }
    }
    // Parts egales (minimums de cible tactile trop larges ensemble) : la
    // rangee unique reste, tant que chaque mot y tient a l'echelle reduite.
    final TextStyle styleMot = DefaultTextStyle.of(contexte).style.merge(
      AppTypography.graisse(
        Theme.of(contexte).textTheme.labelLarge ?? const TextStyle(),
        FontWeight.w700,
      ),
    );
    final bool motsTiennentEnParts = destinations.every(
      (Destination d) =>
          _motLePlusLong(
            contexte,
            d.libelle,
            styleMot,
            const TextScaler.linear(echelleMinimaleLisible),
          ) <=
          disponible / n - 2 * AppSpacing.xs,
    );
    final bool deuxRangees =
        largeurs == null &&
        !motsTiennentEnParts &&
        n > 2 &&
        disponible.isFinite;
    final int parRangee = deuxRangees ? (n + 1) ~/ 2 : n;
    final double largeurDeux =
        (c.maxWidth - ecart * (parRangee - 1)) / parRangee;
    // COUPE-MOTS-1 point 6 : une seule echelle pour les libelles, celle du
    // plus contraint ; plus un onglet reduit et son voisin non.
    final TextScaler commune = echelleCommuneSansCoupure(
      contexte,
      textes: <String>[for (final Destination d in destinations) d.libelle],
      largeurs: <double>[
        for (int i = 0; i < n; i++)
          (deuxRangees
                  ? largeurDeux
                  : largeurs == null
                  ? disponible / n
                  : largeurs[i]) -
              2 * AppSpacing.xs,
      ],
      style: AppTypography.graisse(
        Theme.of(contexte).textTheme.labelLarge ?? const TextStyle(),
        FontWeight.w700,
      ),
      plancher: echelleMinimaleLisible,
    );
    Widget onglet(int i) => _OngletBarreGuide(
      destination: destinations[i],
      actif: i == _actifOnglet,
      onAller: onAller,
    );
    Widget rangee(int debut, int fin, List<double>? parts) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = debut; i < fin; i++) ...<Widget>[
            if (i > debut) SizedBox(width: ecart),
            _part(parts == null || i == fin - 1 ? null : parts[i], onglet(i)),
          ],
        ],
      ),
    );
    return MediaQuery(
      data: MediaQuery.of(contexte).copyWith(textScaler: commune),
      child: deuxRangees
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                rangee(0, parRangee, null),
                SizedBox(height: ecart),
                rangee(parRangee, n, null),
              ],
            )
          : rangee(0, n, largeurs),
    );
  }

  /// Un onglet de largeur fixe [largeur], ou qui prend le reste (nulle).
  static Widget _part(double? largeur, Widget onglet) => largeur == null
      ? Expanded(child: onglet)
      : SizedBox(width: largeur, child: onglet);

  /// Les largeurs des onglets du Mode Accessibilite dans [disponible] (ecarts
  /// deja retires), ou nul pour des parts egales.
  ///
  /// INTEG-RC-1 : avec quatre onglets a 320 (Coran garde dans la barre,
  /// MA-CMD-1), des parts egales ne laissaient pas a « Accueil » ses 4 de
  /// chaque cote (MA-NAV-1). Chaque onglet recoit donc son minimum
  /// ([_minimumsOnglets]), puis une part egale du reste. Si ces minimums ne
  /// tiennent pas, parts egales.
  List<double>? _largeursOnglets(List<double> minimums, double disponible) {
    if (!disponible.isFinite) return null;
    final double somme = minimums.fold<double>(
      0,
      (double a, double b) => a + b,
    );
    if (somme > disponible) return null;
    final double reste = (disponible - somme) / minimums.length;
    return <double>[for (final double m in minimums) m + reste];
  }

  /// La largeur minimale de chaque onglet du Mode Accessibilite : la cible
  /// tactile, ou son mot le plus long a l'echelle 1 plus 4 de chaque cote
  /// ([TexteSansCoupure] ne descend jamais sous 1).
  ///
  /// [echelle] : l'echelle de la mesure, a la place de celle de l'appareil
  /// (au plus 1).
  List<double> _minimumsOnglets(
    BuildContext context,
    AppMetriques metriques, {
    double? echelle,
  }) {
    final double facteur = echelle ?? MediaQuery.textScalerOf(context).scale(1);
    final TextStyle style = DefaultTextStyle.of(context).style.merge(
      AppTypography.graisse(
        Theme.of(context).textTheme.labelLarge ?? const TextStyle(),
        FontWeight.w700,
      ),
    );
    return <double>[
      for (final Destination d in _onglets)
        math.max(
          metriques.cibleTactile,
          _motLePlusLong(
                context,
                d.libelle,
                style,
                TextScaler.linear(math.min(facteur, 1)),
              ) +
              2 * AppSpacing.xs,
        ),
    ];
  }

  static double _motLePlusLong(
    BuildContext context,
    String texte,
    TextStyle style,
    TextScaler echelle,
  ) {
    double max = 0;
    for (final String mot in texte.split(RegExp(r'\s+'))) {
      if (mot.isEmpty) continue;
      final TextPainter p = TextPainter(
        text: TextSpan(text: mot, style: style),
        textDirection: Directionality.of(context),
        textScaler: echelle,
        maxLines: 1,
      )..layout();
      if (p.width > max) max = p.width;
      p.dispose();
    }
    return max;
  }
}

class _OngletBarre extends ConsumerWidget {
  const _OngletBarre({
    required this.cleDessin,
    required this.destination,
    required this.actif,
    required this.empile,
    required this.onAller,
  });

  /// PE-E3 : la cle de ce que la goutte recouvre (la capsule ouverte, ou le
  /// carre de l'icone), et non de toute la colonne tactile.
  final GlobalKey cleDessin;

  final Destination destination;
  final bool actif;

  /// Le nom passe sous l'icone au lieu d'a cote (place insuffisante).
  final bool empile;
  final void Function(String chemin) onAller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool nouveau = estNouveau(ref, destination.nouveaute);
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    // COHERENCE-VISUELLE : les encres de la barre lavande (au repos,
    // l'encre de la barre ; ouvert, celle de la pastille).
    final Color encre = actif
        ? palette.selectionBarre.onBackground
        : palette.surfaceMatiere.onBackground;
    final Widget icone = IconTheme(
      data: IconThemeData(color: encre, size: AppSpacing.xxl),
      child: Icon(destination.icone.resoudre(selectionne: actif)),
    );
    // NOUVEAUTES : le badge au-dessus de l'icone, a cheval sur le bord de la
    // pilule : il ne cache ni l'icone ni le nom et ne change pas la hauteur.
    final Widget iconeEtBadge = Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: <Widget>[
        icone,
        if (nouveau)
          Positioned(
            top: -AppSpacing.xl,
            child: BadgeNouveau(cle: destination.nouveaute!),
          ),
        // ACCUEIL-CANDIDAT : le compteur a cheval sur le coin de fin de
        // l'icone, cercle borde de la couleur de la barre.
        if (destination.aCompteur)
          PositionedDirectional(
            top: -AppSpacing.sm,
            end: -AppSpacing.sm,
            child: PastilleNombre(
              key: NavShell.cleCompteur(destination.chemin),
              nombre: destination.compteur!,
              bordure: palette.surfaceMatiere.background,
            ),
          ),
      ],
    );

    // NAV-REFONTE : onglet ouvert = fond doux, icone pleine, nom visible
    // (trois signaux, jamais la couleur seule) ; fermes = icone seule, le nom
    // lu par le lecteur d'ecran et montre en infobulle.
    // Pendant que la goutte se deplace, c'est elle qui peint le fond doux.
    final bool goutte = IndicateurLiquide.enMouvement(context);
    // LIQUIDE-MATIERE : arrivee depuis le cercle, la couleur gagne l'onglet
    // en fondu, une fois le pont de matiere rompu.
    final Animation<double>? fondu = IndicateurLiquide.fonduDestination(
      context,
    );
    // COHERENCE-VISUELLE : rayon concentrique a la pilule (rayon de la
    // pilule moins le retrait). Nom empile, la pilule grandit avec son nom et
    // reste une pilule : la capsule, plus basse de deux retraits, l'est aussi.
    final BorderRadius rayon = empile
        ? AppRadius.arrondiFull
        : BorderRadius.circular(NavShell.rayonCapsule);
    Widget fond({required Widget child}) => fondu == null || goutte
        ? DecoratedBox(
            decoration: BoxDecoration(
              color: goutte
                  ? palette.selectionBarre.background.withValues(alpha: 0)
                  : palette.selectionBarre.background,
              borderRadius: rayon,
            ),
            child: child,
          )
        : AnimatedBuilder(
            animation: fondu,
            child: child,
            builder: (BuildContext _, Widget? enfant) => DecoratedBox(
              decoration: BoxDecoration(
                color: palette.selectionBarre.background.withValues(
                  alpha: palette.selectionBarre.background.a * fondu.value,
                ),
                borderRadius: rayon,
              ),
              child: enfant,
            ),
          );
    final Widget dessin = actif
        ? fond(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppTouchTarget.standard,
                minWidth: AppTouchTarget.standard,
              ),
              child: Padding(
                // Empile (place insuffisante) : marges reduites a 4, et le
                // nom peut descendre jusqu'au plancher de lecture (0,85),
                // comme l'ancienne barre ; jamais coupe.
                padding: EdgeInsets.symmetric(
                  horizontal: empile ? AppSpacing.xs : AppSpacing.md,
                  vertical: empile ? AppSpacing.xs : 0,
                ),
                child: Flex(
                  direction: empile ? Axis.vertical : Axis.horizontal,
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    iconeEtBadge,
                    if (empile) Ecart.vXs else Ecart.hSm,
                    Flexible(
                      child: TexteSansCoupure(
                        destination.libelle,
                        textAlign: TextAlign.center,
                        plancher: empile ? echelleMinimaleLisible : 1,
                        style: AppTypography.graisse(
                          textes.labelLarge ?? const TextStyle(),
                          FontWeight.w700,
                        ).copyWith(color: encre),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        : SizedBox.square(
            dimension: AppTouchTarget.standard,
            child: Center(child: iconeEtBadge),
          );

    // Un seul noeud par onglet : bouton, libelle, etat selectionne.
    // PE-E3 : le toucher couvre toute la colonne de l'onglet ; la capsule (ou
    // l'icone) y est centree, a [NavShell.retraitCapsule] des bords.
    final Widget onglet = Semantics(
      container: true,
      selected: actif,
      child: Pressable(
        onPress: () {
          if (nouveau) marquerNouveauteVue(ref, destination.nouveaute!);
          onAller(destination.chemin);
        },
        libelleSemantique: destination.libelleLu(nouveau: nouveau),
        arrondiFocus: AppRadius.arrondiFull,
        // COHERENCE-VISUELLE (directeur, 11/12/2026, regle `rayon-imbrique`) :
        // la capsule de l'onglet ouvert remplit sa colonne, a
        // [NavShell.retraitCapsule] des quatre bords. Centree, elle laissait
        // 11 a 12 sur les cotes (le jeu de la colonne ouverte) contre 4 en
        // haut et en bas.
        child: ExcludeSemantics(
          child: actif
              ? Padding(
                  padding: const EdgeInsets.all(NavShell.retraitCapsule),
                  child: KeyedSubtree(key: cleDessin, child: dessin),
                )
              : Center(
                  child: Padding(
                    padding: const EdgeInsets.all(NavShell.retraitCapsule),
                    child: KeyedSubtree(key: cleDessin, child: dessin),
                  ),
                ),
        ),
      ),
    );
    if (actif) return onglet;
    return Tooltip(
      message: destination.libelle,
      excludeFromSemantics: true,
      child: onglet,
    );
  }
}

/// Le cercle Compte de la barre flottante (NAV-REFONTE, decision du
/// directeur du 09/11/2026) : la photo de la personne, ou son initiale, dans
/// un cercle a cote de la pilule, du cote de la fin (a gauche en arabe). Il
/// mene toujours au Compte : jamais une action contextuelle.
///
/// Ouvert : anneau d'accent de 3 et nom annonce « selectionne ». En Mode
/// Accessibilite, une tuile nommee (le nom toujours visible, MA-NAV-1), pleine
/// quand elle est ouverte (trois signaux : fond plein, nom en gras, etat
/// annonce).
class _CercleCompte extends StatelessWidget {
  const _CercleCompte({
    super.key,
    required this.destination,
    required this.actif,
    required this.guide,
    required this.onAller,
    this.halo,
    this.onHaloTouche,
    this.apparition,
  });

  /// Le cercle a ete touche avec un halo.
  final void Function(EtatHaloCompte halo)? onHaloTouche;

  /// L'ecran affiche : quand il change, la rotation du halo se rejoue.
  final Object? apparition;

  final Destination destination;
  final bool actif;
  final bool guide;
  final void Function(String chemin) onAller;

  /// Le halo, ou `null` : sans halo, le toucher ouvre le Compte ; avec un
  /// halo, la feuille « En ce moment » (decision du directeur du 09/11).
  final EtatHaloCompte? halo;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final EtatHaloCompte? etat = halo;
    final Widget dessin;
    if (guide) {
      final AppMetriques metriques = _metriques(context);
      final Color encre = actif
          ? palette.surfacePrimary.onBackground
          : palette.inkStrong.asBorderSide().color;
      dessin = DecoratedBox(
        decoration: BoxDecoration(
          color: actif
              ? palette.surfacePrimary.background
              : palette.surfaceRaised.background,
          borderRadius: metriques.arrondi,
          border: Border.fromBorderSide(
            palette.borderStrong.asBorderSide(
              width: NavShell.epaisseurContourGuide,
            ),
          ),
          // NAV-REFONTE 2a : la tuile n'est pas un cercle, aucune rotation ;
          // une lueur fixe de la couleur de l'etat sur son contour.
          boxShadow: etat == null
              ? AppElevation.niveau1(palette.ombre)
              : AppElevation.lueurHaloTuile(etat.couleurs.lueur),
        ),
        child: ConstrainedBox(
          // La meme hauteur minimale que la pilule du Mode Accessibilite.
          // Une cible de large (72) au moins : la tuile prend la part d'un
          // onglet, pour que quatre cibles tiennent a 320 (MA-CMD-1).
          // Revue du pilote du 09/11/2026 : « Compte » touchait le contour
          // a 320 en texte x2. La tuile garde 4 de chaque cote du nom et
          // s'elargit d'un palier (8) au plus : les onglets gardent 72.
          constraints: BoxConstraints(
            minWidth: metriques.cibleTactile,
            maxWidth: metriques.cibleTactile + AppSpacing.sm,
            minHeight: metriques.cibleTactile + AppSpacing.xl,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: AppSpacing.sm,
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: NavShell.echelleTexteMaxGuide,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      AvatarCompte(
                        repli: destination.libelle,
                        diametre: AppAvatar.petit,
                      ),
                      if (etat != null)
                        PositionedDirectional(
                          end: -AppSpacing.sm,
                          top: -AppSpacing.xs,
                          child: PastilleHaloCompte(etat: etat),
                        ),
                    ],
                  ),
                  Ecart.vXs,
                  TexteSansCoupure(
                    destination.libelle,
                    textAlign: TextAlign.center,
                    plancher: echelleMinimaleLisible,
                    style: AppTypography.graisse(
                      Theme.of(context).textTheme.labelLarge ??
                          const TextStyle(),
                      actif ? FontWeight.w700 : FontWeight.w600,
                    ).copyWith(color: encre),
                  ),
                  // Le mot d'etat ecrit sous « Compte » (Urgent, A lire).
                  if (etat != null)
                    TexteSansCoupure(
                      etat.motCourt,
                      textAlign: TextAlign.center,
                      plancher: echelleMinimaleLisible,
                      style: AppTypography.graisse(
                        Theme.of(context).textTheme.labelMedium ??
                            const TextStyle(),
                        FontWeight.w700,
                      ).copyWith(color: encre),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      // Decisions du directeur du 10/11/2026 : non choisi, un rond de 58 et
      // une photo de 48 dans un bord clair ; choisi, un rond de 64 et une
      // photo de 52, bord d'accent ; le passage suit un ressort. Jamais la
      // couleur seule : la taille change, et l'etat « selectionne » est lu.
      dessin = Tooltip(
        message: destination.libelle,
        excludeFromSemantics: true,
        child: CercleSelectionnable(
          choisi: actif,
          // LIQUIDE-MATIERE : un morceau de la meme matiere que la pilule
          // (son fond, son ombre, aucun contour) ; l'accent n'y vient qu'une
          // fois le cou rompu.
          matiere: palette.surfaceMatiere.background,
          fonduAccent: IndicateurLiquide.fonduDestination(context),
          // COHERENCE-VISUELLE (directeur, 11/12/2026) : la pastille au
          // premier plan, entiere par-dessus le bord ; l'evenement s'il y en
          // a un, sinon l'engrenage (le cercle abrite aussi les reglages).
          pastille: etat == null
              ? const PastilleHaloCompte.reglages()
              : PastilleHaloCompte(etat: etat),
          // Le halo entoure la photo, a sa taille du moment.
          photo: (double d) => HaloCompte(
            etat: etat,
            apparition: apparition,
            avecPastille: false,
            diametre: d,
            child: AvatarCompte(repli: destination.libelle, diametre: d),
          ),
        ),
      );
    }
    return Semantics(
      container: true,
      selected: actif,
      child: Pressable(
        onPress: etat == null
            ? () => onAller(destination.chemin)
            : () {
                onHaloTouche?.call(etat);
                toucherHalo(
                  context,
                  etat: etat,
                  cheminCompte: destination.chemin,
                  onAller: onAller,
                );
              },
        libelleSemantique: etat == null
            ? destination.libelle
            : etat.nomAccessible(destination.libelle),
        arrondiFocus: guide
            ? _metriques(context).arrondi
            : AppRadius.arrondiFull,
        child: ExcludeSemantics(child: dessin),
      ),
    );
  }
}

/// Un onglet de la barre basse du Mode Accessibilite (MA-NAV-1).
///
/// Memes destinations et memes routes que [_OngletBarre] ; seule la
/// presentation change : cible de `cibleTactile` (72) au moins, icone de 32,
/// libelle de corps toujours visible sous l'icone (jusqu'a trois lignes, sans
/// plafond de texte), encre forte au repos.
///
/// **Destination active, trois signaux** (jamais la couleur seule) : fond plein
/// `surfacePrimary`, icone pleine, libelle en gras sur l'encre posee sur ce
/// fond.
class _OngletBarreGuide extends StatelessWidget {
  const _OngletBarreGuide({
    required this.destination,
    required this.actif,
    required this.onAller,
  });

  final Destination destination;
  final bool actif;
  final void Function(String chemin) onAller;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppMetriques metriques = _metriques(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final Color encre = actif
        ? palette.surfacePrimary.onBackground
        : palette.inkStrong.asBorderSide().color;

    return Semantics(
      container: true,
      selected: actif,
      child: Pressable(
        onPress: () => onAller(destination.chemin),
        libelleSemantique: destination.libelle,
        arrondiFocus: metriques.arrondiInterieur,
        child: ExcludeSemantics(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: actif ? palette.surfacePrimary.background : null,
              borderRadius: metriques.arrondiInterieur,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: metriques.cibleTactile),
              child: Padding(
                // MA-NAV-1 : 4 au moins de chaque cote du libelle, qui ne
                // touche jamais le bord de sa pastille ; il reduit au besoin
                // son echelle (jamais sous 1) au lieu de couper un mot.
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.sm,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    IconTheme(
                      data: IconThemeData(color: encre, size: AppSpacing.xxxl),
                      child: Icon(
                        destination.icone.resoudre(selectionne: actif),
                      ),
                    ),
                    Ecart.vXs,
                    TexteSansCoupure(
                      destination.libelle,
                      textAlign: TextAlign.center,
                      style: AppTypography.graisse(
                        textes.labelLarge ?? const TextStyle(),
                        actif ? FontWeight.w700 : FontWeight.w600,
                      ).copyWith(color: encre),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// La colonne laterale et le contenu, cote a cote.
///
/// Repliee (rail de 80, icones seules, infobulles) ou depliee (barre laterale
/// de 256, mot-symbole, libelles) : par defaut selon la largeur, repliee sur
/// tablette et depliee sur bureau ; le bouton de repli en fait un **choix de
/// cet appareil** (`navigationReplieeProvider`, persiste par `RewayahApp`).
class _AvecColonne extends ConsumerWidget {
  const _AvecColonne({
    required this.gabarit,
    required this.destinations,
    required this.indexActif,
    required this.onAller,
    required this.secondaires,
    required this.onAllerSecondaire,
    required this.libellesDansLeRail,
    required this.guide,
    required this.child,
    this.halo,
    this.onHaloTouche,
    this.onDeconnexion,
    this.entreeEspace,
    this.contexte,
  });

  final EtatHaloCompte? halo;
  final void Function(EtatHaloCompte halo)? onHaloTouche;
  final VoidCallback? onDeconnexion;
  final EntreeEspace? entreeEspace;
  final String? contexte;
  final Gabarit gabarit;
  final List<Destination> destinations;
  final int? indexActif;
  final void Function(String chemin) onAller;
  final List<Destination> secondaires;
  final void Function(String chemin)? onAllerSecondaire;
  final bool libellesDansLeRail;
  final bool guide;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool? choix = ref.watch(navigationReplieeProvider);
    final bool repliee = choix ?? gabarit == Gabarit.tablette;
    final bool rtl = Directionality.of(context) == TextDirection.rtl;

    return Row(
      children: <Widget>[
        _Colonne(
          repliee: repliee,
          // Guide : le nom reste toujours visible, meme sur le rail replie.
          libellesDansLeRail: libellesDansLeRail || guide,
          guide: guide,
          destinations: destinations,
          indexActif: indexActif,
          onAller: onAller,
          secondaires: secondaires,
          onAllerSecondaire: onAllerSecondaire,
          onBasculer: () => ref
              .read(navigationReplieeProvider.notifier)
              .choisir(repliee: !repliee),
          halo: halo,
          onHaloTouche: onHaloTouche,
          onDeconnexion: onDeconnexion,
          entreeEspace: entreeEspace,
          contexte: contexte,
        ),
        Expanded(
          // La colonne consomme l'encart de son cote (debut de lecture) : le
          // contenu ne le recoit plus.
          // WEB-BUREAU (A11Y, 06/11/2026) : le contenu est un conteneur
          // semantique a lui. Sans lui, la barriere modale des pages de son
          // navigateur (`BlockSemantics`) effacait de l'arbre d'accessibilite
          // tout ce qui est peint avant elle, donc la colonne : ni lecteur
          // d'ecran ni robot n'y trouvaient la navigation.
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: !rtl,
              removeRight: rtl,
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}

class _Colonne extends StatelessWidget {
  const _Colonne({
    required this.repliee,
    required this.libellesDansLeRail,
    required this.guide,
    required this.destinations,
    required this.indexActif,
    required this.onAller,
    required this.secondaires,
    required this.onAllerSecondaire,
    required this.onBasculer,
    this.halo,
    this.onHaloTouche,
    this.onDeconnexion,
    this.entreeEspace,
    this.contexte,
  });

  final EtatHaloCompte? halo;
  final void Function(EtatHaloCompte halo)? onHaloTouche;
  final VoidCallback? onDeconnexion;
  final EntreeEspace? entreeEspace;
  final String? contexte;
  final bool repliee;
  final bool libellesDansLeRail;
  final bool guide;
  final List<Destination> destinations;
  final int? indexActif;
  final void Function(String chemin) onAller;
  final List<Destination> secondaires;
  final void Function(String chemin)? onAllerSecondaire;
  final VoidCallback onBasculer;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextScaler? commune = _echelleLibelles(context);

    Widget item(Destination d, {required bool actif, required bool entree}) {
      final Widget rendu = _ItemColonne(
        destination: d,
        actif: actif,
        repliee: repliee,
        libelleSousIcone: libellesDansLeRail,
        guide: guide,
        onPress: () =>
            entree ? onAllerSecondaire?.call(d.chemin) : onAller(d.chemin),
      );
      return commune == null
          ? rendu
          : MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: commune),
              child: rendu,
            );
    }

    // NAV-REFONTE etape 3 (09/11/2026) : la destination du Compte (Compte,
    // Profil, Mon espace) quitte la liste ; elle vit au pied du panneau, en
    // photo, prenom et menu ([PiedComptePanneau]).
    final int iCompte = destinations.indexWhere((Destination d) => d.compte);
    final List<Widget> haut = <Widget>[
      for (int i = 0; i < destinations.length; i++)
        if (!destinations[i].enPied && i != iCompte)
          item(destinations[i], actif: i == indexActif, entree: false),
      if (secondaires.isNotEmpty) ...<Widget>[
        const Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Divider(height: 1),
        ),
        for (final Destination entree in secondaires)
          item(entree, actif: false, entree: true),
      ],
    ];
    final List<Widget> pied = <Widget>[
      for (int i = 0; i < destinations.length; i++)
        if (destinations[i].enPied && i != iCompte)
          item(destinations[i], actif: i == indexActif, entree: false),
      if (iCompte != -1)
        // COUPE-MOTS-1 : la meme echelle que les libelles de la colonne (une
        // seule echelle par rail), initiale de la photo comprise.
        MediaQuery(
          data: commune == null
              ? MediaQuery.of(context)
              : MediaQuery.of(context).copyWith(textScaler: commune),
          child: PiedComptePanneau(
            destination: destinations[iCompte],
            actif: iCompte == indexActif,
            repliee: repliee,
            guide: guide,
            halo: halo,
            onHaloTouche: onHaloTouche,
            onAller: onAller,
            onDeconnexion: onDeconnexion,
            entreeEspace: entreeEspace,
            contexte: contexte,
          ),
        ),
    ];

    return SizedBox(
      key: repliee ? NavShell.railKey : NavShell.barreLateraleKey,
      // Guide : le rail est plus large (96) pour que le libelle, toujours
      // visible, tienne sous l'icone ; elargi si un mot n'y tient pas.
      width: _largeur(context, commune),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surfaceRaised.background,
          // Directionnel : en arabe, la colonne passe a droite et son filet
          // avec elle.
          border: BorderDirectional(end: palette.contourCarte.asBorderSide()),
        ),
        child: SafeArea(
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            label: t.nav.principale,
            child: LayoutBuilder(
              builder: (BuildContext _, BoxConstraints contraintes) =>
                  SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: contraintes.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            _EnteteColonne(
                              repliee: repliee,
                              onBasculer: onBasculer,
                              // LOGO-APP : la premiere destination est
                              // l'accueil du role.
                              onAccueil: () =>
                                  onAller(destinations.first.chemin),
                            ),
                            Ecart.vLg,
                            ...haut,
                            const Spacer(),
                            ...pied,
                            Ecart.vLg,
                          ],
                        ),
                      ),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

extension on _Colonne {
  /// La largeur du rail replie avant tout elargissement.
  double get _largeurRailDeBase =>
      guide ? AppGabarit.largeurRail + AppSpacing.lg : AppGabarit.largeurRail;

  /// Ce que le rail retire autour d'un libelle : 4 de chaque cote de l'item
  /// (et 4 dans l'item en guide).
  double get _retraitLibelleRail =>
      guide ? 4 * AppSpacing.xs : 2 * AppSpacing.xs;

  TextStyle _styleLibelleRail(TextTheme textes) => guide
      ? AppTypography.graisse(
          textes.labelLarge ?? const TextStyle(),
          FontWeight.w700,
        )
      : textes.labelMedium ?? const TextStyle();

  /// La largeur de la colonne. Rail replie a libelles : sa largeur de base,
  /// elargie quand le mot le plus long, a l'[commune] (jamais sous 0,85 ;
  /// jamais sous 1 quand le texte est agrandi), n'y tient pas : le
  /// conteneur s'elargit au lieu de reduire le texte davantage ou de le
  /// couper. En vraies polices, francais, a 100 %, le rail garde sa largeur
  /// de base (80, 96 en guide) ; texte agrandi, il s'elargit.
  double _largeur(BuildContext context, TextScaler? commune) {
    if (!repliee) return AppGabarit.largeurBarreLaterale;
    final double base = _largeurRailDeBase;
    if (commune == null) return base;
    double mot = 0;
    for (final Destination d in <Destination>[
      ...destinations,
      ...secondaires,
    ]) {
      final double m = largeurMotLePlusLong(
        context,
        d.libelle,
        _styleLibelleRail(Theme.of(context).textTheme),
        commune,
      );
      if (m > mot) mot = m;
    }
    // La marge d'arrondi (2) est deja comptee dans l'echelle commune : on
    // ne s'elargit que si le mot depasse vraiment la place de base.
    final double besoin = mot + _retraitLibelleRail + 2;
    return besoin > base + 1 ? besoin.ceilToDouble() : base;
  }

  /// L'echelle commune des libelles visibles de la colonne (COUPE-MOTS-1
  /// points 5 et 6), ou nulle quand le rail n'a que des icones.
  ///
  /// - Rail a libelles (80, ou 96 en guide) : le plafond de la barre basse
  ///   (1,5 ; 1,3 en guide), puis l'echelle qui fait tenir le mot le plus
  ///   long de tous (« Disponibilites », « Historique »), jamais sous
  ///   [echelleMinimaleLisible] (0,85) a 100 %, ni sous 1 quand le texte
  ///   est agrandi ; au-dela, le rail s'elargit ([_largeur]) plutot que de
  ///   tronquer « Contr... Histori... » ou de couper « Disponibilit / es ».
  /// - Barre laterale depliee : l'echelle de l'appareil, reduite au besoin
  ///   pour tous les libelles a la fois, jamais sous 1.
  TextScaler? _echelleLibelles(BuildContext context) {
    if (repliee && !libellesDansLeRail) return null;
    final TextTheme textes = Theme.of(context).textTheme;
    final List<String> libelles = <String>[
      for (final Destination d in <Destination>[
        ...destinations,
        ...secondaires,
      ])
        d.libelle,
    ];
    if (repliee) {
      final double plafond = guide
          ? NavShell.echelleTexteMaxGuide
          : NavShell.echelleTexteMaxBarre;
      return _commune(
        context,
        libelles,
        MediaQuery.textScalerOf(context).clamp(maxScaleFactor: plafond),
        _largeurRailDeBase - _retraitLibelleRail,
        _styleLibelleRail(textes),
        // Reduction bornee : jamais sous 85 % du theme a 100 % ; quand
        // l'utilisateur agrandit le texte (facteur > 1), jamais sous la
        // taille du theme (WCAG 1.4.4, revue COUPE-MOTS-1-R M1). Au-dela,
        // le rail s'elargit ([_largeur]).
        plancher: MediaQuery.textScalerOf(context).scale(1) > 1
            ? 1
            : echelleMinimaleLisible,
      );
    }
    // Depliee : 12 (ou 8) de chaque cote de l'item, 12 dans la pastille,
    // l'icone et l'ecart de 12.
    final double largeur =
        AppGabarit.largeurBarreLaterale -
        2 * AppSpacing.md -
        2 * AppSpacing.md -
        (guide ? AppSpacing.xxxl : AppSpacing.xxl) -
        AppSpacing.md;
    return _commune(
      context,
      libelles,
      MediaQuery.textScalerOf(context),
      largeur,
      AppTypography.graisse(
        textes.bodyLarge ?? const TextStyle(),
        guide ? FontWeight.w700 : FontWeight.w600,
      ),
      plancher: 1,
    );
  }
}

/// [echelleCommuneSansCoupure] a partir de l'echelle [depart] (deja
/// plafonnee) plutot que de celle du contexte.
TextScaler _commune(
  BuildContext context,
  List<String> libelles,
  TextScaler depart,
  double largeur,
  TextStyle style, {
  required double plancher,
}) {
  final TextScaler commune = echelleCommuneSansCoupure(
    context,
    textes: libelles,
    largeurs: <double>[largeur],
    style: style,
    plancher: plancher,
  );
  final double f = commune.scale(1);
  final double d = depart.scale(1);
  return f < d ? TextScaler.linear(f) : depart;
}

/// Le bouton du panneau de navigation (NAV-REFONTE etape 3, brief du
/// 09/11/2026) : un seul carre a icone de panneau, toujours a la meme place,
/// panneau ouvert ou replie ; les deux fleches d'avant disparaissent. Le seul
/// composant de sa fonction : `NavShell` et `AdminShell` le posent tous deux.
class BoutonPanneau extends StatelessWidget {
  /// Cree le bouton.
  const BoutonPanneau({
    required this.repliee,
    required this.onBasculer,
    this.cleBouton,
    super.key,
  });

  /// La cle posee sur le bouton lui-meme (le noeud lu par le lecteur
  /// d'ecran), pour les tests et les robots.
  final Key? cleBouton;

  /// Vrai quand le panneau est replie : le bouton dit « Deplier ».
  final bool repliee;

  /// Ouvre ou replie le panneau.
  final VoidCallback onBasculer;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final String libelle = repliee ? t.nav.deplier : t.nav.replier;
    return Tooltip(
      message: libelle,
      // Une seule annonce : le bouton porte deja le libelle ; sans cela le
      // lecteur d'ecran lisait « Replier la navigation » deux fois.
      excludeFromSemantics: true,
      child: Semantics(
        expanded: !repliee,
        child: Pressable.selon(
          key: cleBouton,
          onPress: onBasculer,
          libelleSemantique: libelle,
          arrondiFocus: AppRadius.arrondiSm,
          // Un carre de 40 dans une cible de 48 (manifeste 3.4 : cible
          // jamais sous 48) ; maquette Panneau du 09/11 : fond creuse, filet.
          constructeur: (BuildContext _, EtatPression etat) => SizedBox.square(
            dimension: AppTouchTarget.standard,
            child: Center(
              child: SizedBox.square(
                dimension: AppSpacing.section,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: AppRadius.arrondiSm,
                    color: etat.survole || etat.presse
                        ? palette.washAccent.background
                        : palette.surfaceSunken.background,
                    border: Border.fromBorderSide(
                      palette.contourCarte.asBorderSide(),
                    ),
                  ),
                  child: Center(
                    child: IconTheme(
                      data: palette.inkStrong.asIconTheme(size: AppSpacing.xl),
                      child: Icon(AppIcons.panneauNavigation.repos),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// La tete du panneau (NAV-REFONTE etape 3, brief du 09/11/2026) : **un seul
/// bouton carre**, icone de panneau, toujours a la meme place en haut, le
/// panneau ouvert ou replie (les deux fleches de l'ancien bouton rond
/// disparaissent) ; ouvert, le logo horizontal le suit. Replie, le bouton
/// reste seul en tete du rail : son bord de debut tombe a 16 dans les deux
/// formes (16 de marge ouverte, cible de 48 centree dans le rail de 80).
///
/// Le logo (LOGO-APP, README du logo : en-tete large `logo-horizontal`) est
/// le seul de l'ecran et ramene a l'accueil du role ; au debut de ligne,
/// jamais retourne en arabe. Le bouton, lui, suit la `Directionality` : son
/// trait de panneau passe a droite avec le panneau.
class _EnteteColonne extends StatelessWidget {
  const _EnteteColonne({
    required this.repliee,
    required this.onBasculer,
    required this.onAccueil,
  });

  final bool repliee;
  final VoidCallback onBasculer;
  final VoidCallback onAccueil;

  @override
  Widget build(BuildContext context) {
    final Widget bouton = BoutonPanneau(
      cleBouton: NavShell.boutonRepliKey,
      repliee: repliee,
      onBasculer: onBasculer,
    );

    if (repliee) {
      // Le bouton en tete, a sa place ; puis le symbole (32, zone de
      // protection de 8 comprise dans ses 48), seul logo du rail (LOGO-APP,
      // `symbole-plein` en barre etroite).
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.md),
        child: Column(
          children: <Widget>[
            // A 16 du bord de debut, comme ouvert, meme quand le rail
            // s'elargit pour un nom (COUPE-MOTS-1) : il ne bouge jamais.
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: AppSpacing.lg),
                child: bouton,
              ),
            ),
            Ecart.vSm,
            BrandLogo(
              variante: VarianteLogo.symbole,
              hauteur: AppSpacing.xxxl,
              onAccueil: onAccueil,
            ),
          ],
        ),
      );
    }
    // Le logo porte sa zone de protection (8). Il ne grandit pas avec le
    // texte (un logo n'est pas un texte) ; s'il manquait de place, il
    // passerait au symbole plutot que de descendre sous 28 (BrandLogo).
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      child: Row(
        children: <Widget>[
          bouton,
          Ecart.hSm,
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: BrandLogo(
                variante: VarianteLogo.horizontal,
                hauteur: AppSpacing.xxxl,
                onAccueil: onAccueil,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Le Compte au pied du panneau (NAV-REFONTE etape 3, brief du 09/11/2026) :
/// la photo de la personne (ou son initiale), son prenom quand le panneau
/// est ouvert, et un menu : le Compte du role (Compte, Profil, Mon espace),
/// le theme, « Se deconnecter ». Replie : la photo seule, et son nom en
/// infobulle. Le halo du cercle Compte du telephone l'entoure ; il ajoute en
/// tete du menu l'entree « En ce moment », qui ouvre la meme feuille.
///
/// Mode Accessibilite (MA-NAV-1) : le nom de la destination reste ecrit sous
/// la photo dans le rail replie, cible de 72.
class PiedComptePanneau extends ConsumerWidget {
  /// Cree le pied.
  const PiedComptePanneau({
    super.key,
    required this.destination,
    required this.actif,
    required this.repliee,
    required this.guide,
    required this.onAller,
    this.halo,
    this.onHaloTouche,
    this.onDeconnexion,
    this.entreeEspace,
    this.contexte,
  });

  final Destination destination;
  final bool actif;
  final bool repliee;
  final bool guide;
  final void Function(String chemin) onAller;
  final EtatHaloCompte? halo;
  final void Function(EtatHaloCompte halo)? onHaloTouche;
  final VoidCallback? onDeconnexion;

  /// L'autre espace de la meme personne (« Bureau de la direction », « Mon
  /// espace enseignant ») : une entree du menu, juste apres le Compte. Nul : rien.
  final EntreeEspace? entreeEspace;

  /// La cle de la ligne du contexte, sous le nom.
  static const Key cleContexte = ValueKey<String>('pied-compte-contexte');

  /// H5-H6 (17/12/2026, STU-3) : le contexte ou la personne travaille, ecrit
  /// sous son nom, au meme endroit que le selecteur (l'entree [entreeEspace]
  /// du menu, qui nomme l'autre). Nul : rien (une personne d'un seul contexte).
  final String? contexte;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final AppMetriques metriques = _metriques(context);
    final bool sombre = Theme.of(context).brightness == Brightness.dark;
    final EtatHaloCompte? etat = halo;
    final String? prenom = ref.watch(prenomDuCompteProvider).value?.trim();
    final String nom = prenom == null || prenom.isEmpty
        ? destination.libelle
        : prenom;
    final double diametre = guide ? AppAvatar.moyen : AppAvatar.petit;

    final Widget photo = HaloCompte(
      etat: etat,
      diametre: diametre,
      child: AvatarCompte(repli: destination.libelle, diametre: diametre),
    );

    final List<EntreeAction> actions = <EntreeAction>[
      // C7-BUGS 3 (directeur, 01/12/2026 : « le halo [...] ne mene nulle
      // part ») : la premiere entree porte le titre du halo et y mene tout
      // droit, alerte comprise : le Compte est l'entree suivante de ce menu,
      // aucune feuille n'est utile ici (allerAuHalo).
      if (etat != null)
        EntreeAction(
          libelle: etat.titre,
          icone: AppIcons.notifications,
          onChoix: () {
            onHaloTouche?.call(etat);
            allerAuHalo(context, etat: etat, onAller: onAller);
          },
        ),
      EntreeAction(
        libelle: destination.libelle,
        icone: destination.icone,
        separateurAvant: etat != null,
        onChoix: () => onAller(destination.chemin),
      ),
      if (entreeEspace case final EntreeEspace autre)
        EntreeAction(
          libelle: autre.libelle,
          icone: autre.icone,
          onChoix: () => onAller(autre.chemin),
        ),
      // Le theme affiche bascule vers l'autre (la meme preference que la
      // page Apparence et la bascule de l'en-tete).
      EntreeAction(
        libelle: sombre ? t.commun.theme.clair : t.commun.theme.sombre,
        icone: sombre ? AppIcons.themeClair : AppIcons.themeSombre,
        onChoix: () => ref
            .read(preferencesLocalesProvider.notifier)
            .theme(sombre ? PreferenceTheme.clair : PreferenceTheme.sombre),
      ),
      if (onDeconnexion case final VoidCallback sortir)
        EntreeAction(
          libelle: t.compte.deconnexion,
          icone: AppIcons.sortie,
          separateurAvant: true,
          onChoix: sortir,
        ),
    ];

    final String quoi = etat == null
        ? destination.libelle
        : etat.nomAccessible(destination.libelle);
    final String libelleLu = contexte == null
        ? '$nom, $quoi'
        : '$nom, $contexte, $quoi';

    Widget declencheur(BuildContext _, EtatPression pression) {
      final Color? fond = actif
          ? palette.washAccent.background
          : pression.survole || pression.presse
          ? palette.surfaceSunken.background
          : null;
      if (repliee) {
        return Tooltip(
          message: nom,
          excludeFromSemantics: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fond,
              borderRadius: guide
                  ? metriques.arrondiInterieur
                  : AppRadius.arrondiSm,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: metriques.cibleTactile,
                minHeight: metriques.cibleTactile,
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xs),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    photo,
                    if (guide) ...<Widget>[
                      Ecart.vXs,
                      TexteSansCoupure(
                        destination.libelle,
                        textAlign: TextAlign.center,
                        style:
                            AppTypography.graisse(
                              textes.labelLarge ?? const TextStyle(),
                              FontWeight.w700,
                            ).copyWith(
                              color: palette.inkStrong.asBorderSide().color,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      }
      return DecoratedBox(
        decoration: BoxDecoration(
          color: fond,
          borderRadius: AppRadius.arrondiSm,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: metriques.cibleTactile),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              children: <Widget>[
                photo,
                Ecart.hMd,
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      // COUPE-MOTS-1 : le nom passe a la ligne entre ses mots ;
                      // un mot trop long reduit le texte, jamais sous 1.
                      TexteSansCoupure(
                        nom,
                        style:
                            AppTypography.graisse(
                              textes.bodyLarge ?? const TextStyle(),
                              FontWeight.w600,
                            ).copyWith(
                              color: palette.inkStrong.asBorderSide().color,
                            ),
                      ),
                      if (contexte case final String ici)
                        Text(
                          ici,
                          key: cleContexte,
                          style: palette.inkMuted.applyTo(
                            textes.bodySmall ?? const TextStyle(),
                          ),
                        ),
                      if (etat != null)
                        Text(
                          etat.motCourt,
                          style: palette.inkMuted.applyTo(
                            textes.bodySmall ?? const TextStyle(),
                          ),
                        ),
                    ],
                  ),
                ),
                Ecart.hSm,
                IconTheme(
                  data: palette.inkMuted.asIconTheme(size: AppSpacing.xl),
                  child: Icon(AppIcons.menuCompte.repos),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: repliee ? AppSpacing.xs : AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      // Le panneau n'a pas de Material au-dessus de lui : le menu en a besoin
      // (comme le cercle Compte du telephone, revue du pilote du 09/11).
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          selected: actif,
          child: MenuActions(
            key: NavShell.piedCompteKey,
            libelle: libelleLu,
            actions: actions,
            declencheur: declencheur,
          ),
        ),
      ),
    );
  }
}

/// Une destination de la colonne laterale.
///
/// Active : pastille `washAccent`, icone pleine et libelle d'accent en
/// clair ; aplat `surfacePrimary` et encre posee dessus en sombre (manifeste
/// visuel section 3.4, maquettes V2 A et C). Inactive : icone au trait en
/// encre attenuee, libelle en encre forte. Repliee, l'item n'est qu'une icone
/// de 48 : son nom passe par l'infobulle et le lecteur d'ecran.
class _ItemColonne extends ConsumerWidget {
  const _ItemColonne({
    required this.destination,
    required this.actif,
    required this.repliee,
    required this.libelleSousIcone,
    required this.guide,
    required this.onPress,
  });

  final Destination destination;
  final bool actif;
  final bool repliee;

  /// Replie, le nom reste visible sous l'icone (eleve, enseignant), au lieu
  /// de l'infobulle seule (tuteur). Sans effet quand la colonne est depliee.
  final bool libelleSousIcone;

  /// Mode Accessibilite : cible de 72, icone de 32, fond plein a l'etat actif
  /// dans les deux themes, encre forte au repos (MA-NAV-1).
  final bool guide;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool nouveau = estNouveau(ref, destination.nouveaute);
    final String libelleLu = destination.libelleLu(nouveau: nouveau);
    void onPress() {
      if (nouveau) marquerNouveauteVue(ref, destination.nouveaute!);
      this.onPress();
    }

    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool sombre = palette.estSombre;

    final AppMetriques metriques = _metriques(context);
    // Guide : fond plein et encre posee dessus dans les deux themes ; au repos
    // l'icone prend l'encre forte comme le libelle (contraste renforce).
    final Color? fond = !actif
        ? null
        : guide
        ? palette.surfacePrimary.background
        : sombre
        ? palette.surfacePrimary.background
        : palette.washAccent.background;
    final Color couleurIcone = !actif
        ? (guide ? palette.inkStrong : palette.inkMuted).asBorderSide().color
        : guide || sombre
        ? palette.surfacePrimary.onBackground
        : palette.inkAccent.asBorderSide().color;
    final Color couleurLibelle = !actif
        ? palette.inkStrong.asBorderSide().color
        : guide || sombre
        ? palette.surfacePrimary.onBackground
        : palette.inkAccent.asBorderSide().color;

    final Widget icone = IconTheme(
      data: IconThemeData(
        color: couleurIcone,
        size: guide ? AppSpacing.xxxl : AppSpacing.xxl,
      ),
      child: Icon(destination.icone.resoudre(selectionne: actif)),
    );

    final Widget pastille = DecoratedBox(
      decoration: BoxDecoration(
        color: fond,
        borderRadius: guide ? metriques.arrondiInterieur : AppRadius.arrondiSm,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: metriques.cibleTactile,
          minWidth: metriques.cibleTactile,
        ),
        child: repliee
            ? Center(child: icone)
            : Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: <Widget>[
                    icone,
                    Ecart.hMd,
                    Expanded(
                      child: TexteSansCoupure(
                        destination.libelle,
                        style: AppTypography.graisse(
                          textes.bodyLarge ?? const TextStyle(),
                          actif
                              ? (guide ? FontWeight.w700 : FontWeight.w600)
                              : (guide ? FontWeight.w600 : FontWeight.w500),
                        ).copyWith(color: couleurLibelle),
                      ),
                    ),
                    if (nouveau) ...<Widget>[
                      Ecart.hSm,
                      BadgeNouveau(cle: destination.nouveaute!),
                    ],
                    if (destination.aCompteur) ...<Widget>[
                      Ecart.hSm,
                      PastilleNombre(
                        key: NavShell.cleCompteur(destination.chemin),
                        nombre: destination.compteur!,
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );

    if (repliee && libelleSousIcone && guide) {
      // Rail du Mode Accessibilite : l'item entier est le bloc plein de l'etat
      // actif (icone, libelle), cible de 72 au moins, libelle jusqu'a trois
      // lignes et sans plafond de texte.
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xs,
        ),
        child: Semantics(
          container: true,
          selected: actif,
          child: Pressable(
            onPress: onPress,
            libelleSemantique: libelleLu,
            arrondiFocus: metriques.arrondiInterieur,
            child: ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: fond,
                  borderRadius: metriques.arrondiInterieur,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: metriques.cibleTactile,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.sm,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        icone,
                        Ecart.vXs,
                        // Echelle commune du rail, deja plafonnee a 1,3
                        // (`_Colonne`) : entre les mots, jamais dans un mot.
                        TexteSansCoupure(
                          destination.libelle,
                          textAlign: TextAlign.center,
                          style: AppTypography.graisse(
                            textes.labelLarge ?? const TextStyle(),
                            actif ? FontWeight.w700 : FontWeight.w600,
                          ).copyWith(color: couleurLibelle),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (repliee && libelleSousIcone) {
      // Le rail a libelles : pastille d'icone, puis le nom en dessous, dans
      // toute la largeur du rail. Le nom reste lu en entier par le lecteur
      // d'ecran ; a l'ecran il est borne comme celui de la barre basse.
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xs,
        ),
        child: Semantics(
          container: true,
          selected: actif,
          child: Pressable(
            onPress: onPress,
            libelleSemantique: libelleLu,
            arrondiFocus: AppRadius.arrondiSm,
            child: ExcludeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: fond,
                      borderRadius: AppRadius.arrondiSm,
                    ),
                    child: SizedBox(
                      width: AppTouchTarget.standard,
                      height: AppSpacing.xxxl,
                      child: Center(child: icone),
                    ),
                  ),
                  Ecart.vXs,
                  // COUPE-MOTS-1 (VERIF-CT-2) : plus de « Contr... Histori... »
                  // a 768 px et 200 % : l'echelle commune du rail
                  // (`_Colonne`, plafonnee a 1,5) fait tenir chaque mot.
                  TexteSansCoupure(
                    destination.libelle,
                    textAlign: TextAlign.center,
                    style: (textes.labelMedium ?? const TextStyle()).copyWith(
                      color: !actif
                          ? palette.inkMuted.asBorderSide().color
                          : palette.inkAccent.asBorderSide().color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final Widget pressable = Semantics(
      container: true,
      selected: actif,
      child: Pressable(
        onPress: onPress,
        libelleSemantique: libelleLu,
        arrondiFocus: guide ? metriques.arrondiInterieur : AppRadius.arrondiSm,
        child: ExcludeSemantics(child: pastille),
      ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: repliee ? AppSpacing.lg : AppSpacing.md,
        vertical: guide ? AppSpacing.sm : AppSpacing.xs,
      ),
      child: repliee
          ? Tooltip(message: destination.libelle, child: pressable)
          : pressable,
    );
  }
}

/// Les mesures du theme, ou celles du mode standard quand le theme n'en porte
/// pas (un test qui monte la coquille sans `AppTheme`).
AppMetriques _metriques(BuildContext context) =>
    Theme.of(context).extension<AppMetriques>() ??
    AppMetriques.pour(InterfaceMode.standard);
