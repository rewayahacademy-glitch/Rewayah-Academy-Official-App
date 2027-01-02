import '../../features/demo/mode_demonstration.dart';
import '../appairage/adresse_appareil.dart';
import '../apprendre/documents_apprendre.dart';
import '../config/env.dart';
import '../domain/enums.dart';
import '../gestion_eleves/capacites_direction.dart';
import '../gestion_eleves/porte_bureau.dart';
import '../livres_classe/livre_classe.dart';
import '../magasin/portes_magasin.dart';
import '../magasin/version_magasin.dart';
import '../session/session_state.dart';
import 'adresse_selon_espace.dart';
import 'billet_salle.dart';
import 'chemin_retour.dart';
import 'routes.dart';
import 'routes_gestion_eleves.dart';

/// Decide de la redirection a appliquer, ou `null` pour laisser passer.
///
/// Fonction pure, volontairement separee de la construction du routeur : les
/// scenarios d'acceptation 3 et 6 de l'etape 2 se verifient ici sans monter
/// d'application ni de reseau.
///
/// Rappel de cadrage : **ceci n'est pas une barriere de securite.** La
/// protection reelle reste la RLS de l'etape 1. Une route atteinte malgre cette
/// fonction ne donnerait acces a aucune donnee supplementaire.
///
/// Les etats transverses (mandat Tuteur V1 section 8) :
///
/// - [routeConnue] faux (aucune route ne correspond) : on laisse passer, et
///   le routeur rend la page « introuvable », qui ne montre aucune donnee et
///   ramene a l'accueil ou a la connexion selon la session ;
/// - une route connue d'un autre role, ou un sous-arbre `/tc/` qui lui est
///   ferme : pour le tuteur, la page « acces refuse » ([Routes.accesRefuse]),
///   qui ramene a sa racine ; pour les autres roles, leur racine, comme
///   avant le chantier Tuteur V1 ;
/// - une route protegee demandee sans session : la connexion, avec le chemin
///   demande en `retour` s'il est un chemin interne valide
///   (`cheminRetourValide`) ; une fois connecte, on y retourne s'il est ouvert
///   au role, sinon a la racine ;
/// - aucune reponse du serveur a la lecture du profil : la page hors ligne
///   ([Routes.horsLigne]), qui n'ouvre rien.
///
/// [cheminComplet] est l'adresse demandee avec sa requete (le `retour`), et
/// [retour] le parametre `retour` de cette adresse.
///
/// [espaceEleveOuvert] (H19-E, famille S1-01) : l'adulte titulaire est dans
/// son espace eleve (dernier contexte montre `/eleve`) ; son Compte
/// (`/compte` et ses pages, hors les profils du foyer) reste alors dans cet
/// espace, au lieu de rejoindre le Compte de la famille ; et l'ancienne
/// liste de la Bibliotheque (`/tc/bibliotheque`) le mene a Apprendre, comme
/// l'eleve.
///
/// [appareilEleve] : la derniere session ouverte sur cet appareil est celle
/// d'un eleve ; sans session, il mene au choix du profil, jamais a la connexion
/// par e-mail. [espaceEleveDemande] : l'adulte s'est connecte ici « pour ses
/// cours » ; il atterrit dans son espace d'eleve. Seul l'atterrissage change :
/// l'accueil de la famille lui reste ouvert.
String? deciderRedirection({
  required SessionState session,
  required String cheminDemande,
  required DateTime maintenant,
  BilletSalle? billet,
  bool routeConnue = true,
  String? cheminComplet,
  String? retour,
  String environnement = Env.environnement,
  bool resignatureContrat = false,
  bool atterrissageAdulte = false,
  bool accueilInscrits = false,
  bool villeAFournir = false,
  CapacitesDirection? capacitesBureau,
  bool capacitesBureauEnLecture = false,
  bool espaceEleveOuvert = false,
  bool appareilEleve = false,
  bool espaceEleveDemande = false,
}) {
  // La salle de demonstration passe sans session hors production : donnees
  // fictives, aucun appel serveur (K-28). En production, la route n'existe pas
  // et cette porte reste fermee. `Env.demoCompilee` d'abord : en production,
  // dart2js retire la porte.
  if (Env.demoCompilee &&
      environnementAutoriseDemo(environnement) &&
      (cheminDemande == Routes.demoSalle ||
          cheminDemande.startsWith('${Routes.demoSalle}/') ||
          cheminDemande == Routes.demoClasse ||
          cheminDemande.startsWith('${Routes.demoClasse}/') ||
          cheminDemande == Routes.demoEnseignant ||
          cheminDemande.startsWith('${Routes.demoEnseignant}/') ||
          cheminDemande == Routes.demoControleur ||
          cheminDemande.startsWith('${Routes.demoControleur}/') ||
          cheminDemande == Routes.demoAccessibilite ||
          cheminDemande.startsWith('${Routes.demoAccessibilite}/') ||
          cheminDemande == Routes.demoAdulte ||
          cheminDemande.startsWith('${Routes.demoAdulte}/') ||
          cheminDemande == Routes.demoFinance ||
          cheminDemande.startsWith('${Routes.demoFinance}/') ||
          cheminDemande == Routes.demoCommunications ||
          cheminDemande.startsWith('${Routes.demoCommunications}/') ||
          cheminDemande == Routes.demoComptable ||
          cheminDemande.startsWith('${Routes.demoComptable}/'))) {
    return null;
  }

  // La galerie de developpement echappe a la porte : elle ne montre que des
  // composants, aucune donnee. Elle n'est de toute facon pas compilee en
  // production.
  if (Env.galerieActive &&
      (cheminDemande == Routes.galerie ||
          cheminDemande.startsWith('${Routes.galerie}/'))) {
    return null;
  }

  // La version des magasins ne vend rien : les adresses de l'argent menent a
  // une page ouverte, dans tous les etats de la session.
  if (VersionMagasin.active) {
    final String? ferme = redirectionMagasin(cheminDemande);
    if (ferme != null) return ferme;
  }

  // Les textes juridiques se lisent dans tous les etats de la session : sans
  // connexion, en attente, suspendu ou actif. Texte compile, rien a proteger.
  if (_dansLeSousArbre(cheminDemande, Routes.juridique)) {
    return null;
  }

  // Le formulaire d'avis s'ouvre avec un lien, jamais avec un compte : sans
  // connexion, comme connecte, en attente ou suspendu. Il ne montre qu'un
  // formulaire ; le serveur dit si le lien est ouvert.
  if (_dansLeSousArbre(cheminDemande, Routes.avis)) {
    return null;
  }

  // La page d'installation (H14-B) s'ouvre avec le lien d'un courriel ou de
  // l'application : sans connexion, connecte, en attente ou suspendu. Elle
  // ne montre que le chemin de l'ecran d'accueil.
  if (_dansLeSousArbre(cheminDemande, Routes.installer)) {
    return null;
  }

  // Le QR d'un tuteur, filme avec l'appareil photo : la page du code s'ouvre
  // quel que soit le compte deja ouvert ici, et le dit. Un renvoi a l'accueil
  // perdrait le geste sans un mot. Sans reference, la regle commune.
  if (AdresseAppareil.reference(Uri.tryParse(cheminComplet ?? '')) != null) {
    return null;
  }

  switch (session.porte) {
    // Tant que la session n'est pas resolue, on ne decide rien : rediriger sur
    // un etat inconnu ferait clignoter l'ecran au demarrage.
    case PorteAcces.chargement:
      return null;

    // Le serveur n'a pas repondu : une seule page, qui n'ouvre rien et
    // relance la lecture. Jamais le portail d'attente, jamais un acces.
    case PorteAcces.horsLigne:
      return cheminDemande == Routes.horsLigne ? null : Routes.horsLigne;

    // Les sous-arbres publics, lus dans UNE liste (`Routes.publiques`) : la
    // connexion (celle de l'adulte, et celle de l'enfant qui arrive avec un
    // code, scanner et saisie compris), la recuperation d'acces, l'accueil
    // public, et l'entree d'un agent IA, publique par construction : un porteur
    // de jeton n'a, par definition, aucune session, et la renvoyer sur
    // `/connexion` lui ferait perdre le jeton passe dans l'URL.
    case PorteAcces.deconnecte:
      for (final String publique in Routes.publiques) {
        if (_dansLeSousArbre(cheminDemande, publique)) {
          return null;
        }
      }
      if (!routeConnue) {
        return null;
      }
      // La racine d'un visiteur sans session mene directement a la connexion :
      // plus de pages de presentation avant.
      if (cheminDemande == Routes.racine) {
        return appareilEleve ? Routes.connexionEleve : Routes.connexion;
      }
      // Session expiree, ou lien profond ouvert sans session : la connexion
      // garde la destination, si c'en est une (R7 : un chemin interne valide,
      // jamais la salle, la classe ni l'entree d'agent).
      final String? destination = cheminRetourValide(
        cheminComplet ?? cheminDemande,
      );
      final String entree = appareilEleve
          ? Routes.connexionEleve
          : Routes.connexion;
      // L'espace de l'eleve s'ouvre de lui-meme apres son code : sa page n'a
      // pas a voyager. Celle d'un adulte suit « Je suis le tuteur ».
      return destination == null ||
              (appareilEleve &&
                  _dansLeSousArbre(Uri.parse(destination).path, Routes.eleve))
          ? entree
          : Uri(
              path: entree,
              queryParameters: <String, String>{'retour': destination},
            ).toString();

    // Session valide, aucun profil : l'inscription est la seule destination.
    // Sans cette porte, ce compte retombait en `deconnecte` et repartait sur
    // l'ecran de connexion en boucle.
    case PorteAcces.inscription:
      return _dansLeSousArbre(cheminDemande, Routes.inscription) ||
              _dansLeSousArbre(cheminDemande, Routes.commencer) ||
              !routeConnue
          ? null
          : Routes.inscription;

    // Un compte en portail d'attente n'atteint aucune route protegee, quelle
    // que soit l'URL tapee directement dans un navigateur. Le portail a ses
    // propres pages, accords et depot de piece : c'est le sous-arbre
    // entier qui est ouvert, pas la seule racine.
    case PorteAcces.attente:
    case PorteAcces.suspendu:
      // K-47 : la piece d'identite ne concerne que l'enseignant. Un tuteur ne
      // depose aucune piece : le depot lui reste ferme, meme par une adresse
      // tapee a la main. Regle ecrite en positif : tout role autre que
      // l'enseignant, y compris un role illisible (nul), est ferme.
      if (session.role != AppRole.teacher &&
          _dansLeSousArbre(cheminDemande, Routes.attentePiece)) {
        return Routes.attente;
      }
      // Q-2 = a : l'enseignant en attente qui a signe le contrat 2026-09 signe
      // d'abord la nouvelle version, sur la page unique des accords.
      if (_resignature(session, resignatureContrat) &&
          session.porte == PorteAcces.attente &&
          routeConnue &&
          cheminDemande != Routes.attenteAccords) {
        return Routes.attenteAccords;
      }
      // Le candidat en attente rejoint SA seance d'entretien. Meme regle que
      // pour un compte actif : un billet present et valide, jamais l'URL seule.
      // Le serveur reste seul juge : `autoriser_jeton_video` n'admet un compte
      // en attente que dans la seance d'entretien ou il est inscrit `candidat`.
      // Seulement `PorteAcces.attente` (un compte suspendu n'entre nulle part),
      // et seulement `/salle`, pas son sous-arbre.
      if (session.porte == PorteAcces.attente &&
          cheminDemande == Routes.salle) {
        final bool presentable = billet != null && billet.valideA(maintenant);
        return presentable ? null : Routes.attente;
      }
      // Les pages a lire par un lien partage s'ouvrent au candidat enseignant
      // en attente (jamais a un compte suspendu ni a une famille) ; au sortir
      // de la connexion, il y est ramene. La page dit ensuite ce qui manque
      // (les accords).
      if (session.porte == PorteAcces.attente &&
          session.role == AppRole.teacher) {
        if (_dansLeSousArbre(cheminDemande, Routes.lecture)) {
          return null;
        }
        // « Corriger ma ville », sur l'accueil du candidat, ouvre la page de la
        // ville a sa propre adresse ; le retour du navigateur la ferme comme sa
        // fleche (avant, elle s'ouvrait sans adresse, par-dessus l'accueil).
        // Rien d'autre ne s'ouvre ici.
        if (cheminDemande == Routes.ville) {
          return null;
        }
        if (cheminDemande == Routes.connexion) {
          final String? cible = cheminRetourValide(retour);
          // Le lien d'un courriel (l'entretien, une conversation) mene ou il
          // promet, pas a l'accueil du candidat.
          final String? chemin = cible == null ? null : Uri.parse(cible).path;
          if (chemin != null &&
              (_dansLeSousArbre(chemin, Routes.lecture) ||
                  _dansLeSousArbre(chemin, Routes.attente))) {
            return cible;
          }
        }
      }
      return _dansLeSousArbre(cheminDemande, Routes.attente) || !routeConnue
          ? null
          : Routes.attente;

    case PorteAcces.actif:
      final AppRole? role = session.role;
      if (role == null) {
        return Routes.connexion;
      }
      final bool adulte = role == AppRole.guardian && atterrissageAdulte;
      final bool pourSesCours = role == AppRole.guardian && espaceEleveDemande;
      // La capacite d'eleve se lit apres la session : tant qu'elle n'est pas
      // lue, l'adulte venu « pour ses cours » attend sur la page d'entree au
      // lieu de voir passer l'accueil de la famille.
      if (pourSesCours &&
          session.capaciteEleveEnLecture &&
          (cheminDemande == Routes.racine ||
              cheminDemande == Routes.connexion)) {
        return null;
      }
      final String racine = adulte || (pourSesCours && session.eleveAutonome)
          ? Routes.eleveAdulte
          : Routes.racinePour(role);
      // Seulement a l'atterrissage. Un retour volontaire depuis l'espace de
      // l'eleve porte `retour` : le renvoyer a l'espace qu'il quitte ferait une
      // boucle.
      if (adulte && cheminDemande == Routes.tuteurAccueil && retour == null) {
        return Routes.eleveAdulte;
      }

      // Q-2 = a : l'enseignant qui a signe le contrat 2026-09 signe la nouvelle
      // version a sa prochaine entree, avant tout le reste. La page n'est
      // ouverte que dans ce cas.
      if (_resignature(session, resignatureContrat)) {
        return cheminDemande == Routes.enseignantContrat
            ? null
            : Routes.enseignantContrat;
      }
      if (cheminDemande == Routes.enseignantContrat) {
        return racine;
      }

      // Une personne qui doit encore choisir sa ville y est menee, sauf pendant
      // une seance (la salle ne se quitte jamais pour un formulaire). `/ville`
      // ne s'ouvre que dans ce cas ; le report (« Plus tard ») ou le choix la
      // referme.
      if (villeAFournir && !_dansLeSousArbre(cheminDemande, Routes.salle)) {
        return cheminDemande == Routes.ville ? null : Routes.ville;
      }

      // La seconde etape de connexion du controleur passe avant toute
      // navigation. On lit la capacite `mfaRequise`, jamais le role. Meme une
      // adresse inconnue y renvoie : rien d'autre n'est ouvert. Une fois la
      // seconde etape verifiee, la page n'a plus de raison d'etre.
      if (session.mfaRequise) {
        return _dansLeSousArbre(cheminDemande, Routes.mfaControleur)
            ? null
            : Routes.mfaControleur;
      }
      if (_dansLeSousArbre(cheminDemande, Routes.mfaControleur)) {
        return racine;
      }

      // Les pages a lire par un lien partage s'ouvrent a l'enseignant actif, a
      // lui seul.
      if (_dansLeSousArbre(cheminDemande, Routes.lecture)) {
        return role == AppRole.teacher ? null : racine;
      }

      // Un compte actif n'a plus rien a faire sur la racine, la connexion,
      // l'inscription, le portail d'attente ou la page hors ligne, sous-arbres
      // compris. Une session d'agent resolue quitte `/agent` comme un compte
      // connecte quitte `/connexion` : le tunnel d'entree a fini son travail.
      // Au sortir de la connexion, la destination gardee en `retour` est
      // reprise si elle est valide et ouverte au role. Le lien d'une invitation
      // de foyer ouvert par un compte deja connecte ne se perd pas sur
      // l'accueil : sa page dit s'il est pour cette adresse, sans rien
      // consommer.
      if (cheminDemande == Routes.connexion) {
        final String? code = _codeInvitationFoyer(cheminComplet);
        if (code != null) {
          return Uri(
            path: Routes.invitationFoyer,
            queryParameters: <String, String>{'code': code},
          ).toString();
        }
      }

      if (cheminDemande == Routes.racine ||
          cheminDemande == Routes.horsLigne ||
          _dansLeSousArbre(cheminDemande, Routes.connexion) ||
          _dansLeSousArbre(cheminDemande, Routes.bienvenue) ||
          _dansLeSousArbre(cheminDemande, Routes.commencer) ||
          _dansLeSousArbre(cheminDemande, Routes.inscription) ||
          _dansLeSousArbre(cheminDemande, Routes.agentEntree) ||
          _dansLeSousArbre(cheminDemande, Routes.attente)) {
        // Une famille deja inscrite, dont la pre-inscription vient d'etre
        // reprise, voit d'abord son accueil.
        if (accueilInscrits && role == AppRole.guardian) {
          return Routes.tuteurInscriptionReprise;
        }
        if (cheminDemande == Routes.connexion) {
          final String? reprise = _reprise(session, retour, maintenant);
          if (reprise != null) {
            return reprise;
          }
        }
        return racine;
      }

      // L'accueil des inscrits n'a rien a montrer hors de ce moment.
      if (cheminDemande == Routes.tuteurInscriptionReprise &&
          !accueilInscrits) {
        return racine;
      }

      // Le tuteur a son propre compte, quatrieme branche de sa coquille, et
      // ses classes sous `/tuteur/classes` : ses anciennes adresses communes
      // (`/compte*`, `/tc/groupes*`) le rejoignent la ou il a sa barre
      // (mapping des routes Tuteur V1, section 2). Les autres roles gardent
      // les leurs.
      // H19-E (famille S1-01) : depuis l'espace eleve de l'adulte, « Profil »
      // ouvre son Compte sous la barre de l'eleve (`_CoquilleSecondaire`) ;
      // seuls les profils du foyer restent ceux de la famille.
      final bool compteDeLEleve =
          espaceEleveOuvert &&
          session.eleveAutonome &&
          _dansLeSousArbre(cheminDemande, Routes.compte) &&
          !_dansLeSousArbre(cheminDemande, Routes.compteProfils);
      if (role == AppRole.guardian && !compteDeLEleve) {
        final String? alias = _aliasTuteur(cheminDemande);
        if (alias != null) {
          return alias;
        }
      }

      // L'eleve (le mineur, et l'adulte dont la barre est celle de l'eleve :
      // role `student`) n'a qu'une Bibliotheque, celle de l'espace Apprendre.
      // L'ancienne liste `/tc/bibliotheque` (Ma classe, espace de la classe,
      // recherche, retour par defaut d'une fiche) l'y mene ; la fiche d'un
      // document (`/tc/bibliotheque/:id`) reste ouverte. **Jamais le tuteur** :
      // un compte tuteur qui est aussi eleve autonome (`eleveAutonome`) garde
      // sa Bibliotheque dans l'espace tuteur (la coquille de `/tc/*` est celle
      // du role) ; ses entrees de l'espace eleve (Accueil adulte, Ma classe
      // adulte) menent directement a Apprendre. L'adresse seule ne dit pas
      // l'espace : la redirection se limite donc au role `student`. H19-E
      // (18/12) : l'espace se sait desormais ([espaceEleveOuvert]). Le compte a
      // double casquette qui est dans son espace eleve suit la meme regle : la
      // ligne Bibliotheque de son Compte, ouverte depuis « Profil », le mene a
      // Apprendre, sous la barre de l'eleve, jamais a l'ancienne liste de
      // l'espace tuteur. La classe d'ou il vient (`?groupe=`, posee par « Voir
      // tout » de Ma classe et par l'espace de la classe) voyage avec lui :
      // Apprendre en tire la rubrique « Pour cette classe ».
      final bool eleveIci =
          role == AppRole.student ||
          (espaceEleveOuvert && session.eleveAutonome);
      if (eleveIci && cheminDemande == Routes.tcBibliotheque) {
        final String? groupe = cheminComplet == null
            ? null
            : Uri.tryParse(cheminComplet)
                  ?.queryParameters[parametreGroupeApprendre];
        return groupe == null || groupe.isEmpty
            ? Routes.eleveApprendre
            : Uri(
                path: Routes.eleveApprendre,
                queryParameters: <String, String>{
                  parametreGroupeApprendre: groupe,
                },
              ).toString();
      }

      // Aucune route ne correspond : la page introuvable le dit, sans rien
      // montrer, et ramene a l'accueil du role.
      if (!routeConnue) {
        return null;
      }

      // La salle n'est ni partageable ni memorisable en favori. Le billet ne
      // transite pas par l'URL : une adresse copiee, rouverte dans un autre
      // onglet ou le lendemain, arrive sans billet et repart d'ou elle vient.
      if (cheminDemande == Routes.salle) {
        final bool presentable = billet != null && billet.valideA(maintenant);
        return presentable ? null : racine;
      }

      // Le compte est un espace commun : chaque role actif peut consulter ses
      // informations et ses preferences sans changer d'espace metier. La page
      // « acces refuse » est ouverte a tous, par construction.
      if (_dansLeSousArbre(cheminDemande, Routes.compte) ||
          cheminDemande == Routes.accesRefuse) {
        return null;
      }

      // RECH-1 : la recherche est une surface commune, ouverte a chaque role
      // actif ; ce qu'elle rend se decide serveur, par domaine (spec RECH-03
      // §7.1). Une session d'observation d'agent n'y ouvre rien : sa page
      // dit « indisponible » (aucune recherche par heritage, SEC-R16).
      if (cheminDemande == Routes.recherche) {
        return null;
      }

      if (cheminDemande == Routes.invitationFoyer) {
        return null;
      }

      // La ville n'a de sens que pour les deux roles qui en donnent une (regle
      // positive : tout autre role, role illisible compris, retourne a sa
      // racine).
      if (cheminDemande == Routes.ville) {
        return role == AppRole.guardian || role == AppRole.teacher
            ? null
            : racine;
      }

      // WEB-BUREAU (b), arbitrage du garde-cap du 06/11/2026 : le lecteur
      // `/tc/mushaf`, sans coquille ni sortie, ne s'ouvre plus par son
      // adresse ; l'eleve lit le Coran par `/eleve/coran`, dans sa barre.
      if (role == AppRole.student &&
          _dansLeSousArbre(cheminDemande, '/tc/mushaf')) {
        return Routes.eleveCoran;
      }

      // Le Teaching Core vit sous `/tc/`, hors du prefixe unique de chaque
      // role (plan d'integration Teaching Core, etape 7 section 8.2 point 4).
      // Sans cette autorisation explicite, les sept chemins seraient tous
      // inatteignables : `/tc/` n'appartient a aucun role.
      if (_teachingCoreAutorise(cheminDemande, role)) {
        return null;
      }

      // Une route d'un autre role demandee directement par URL n'ouvre rien,
      // sur le Web comme ailleurs. Le tuteur voit la page « acces refuse »,
      // qui le dit et ramene a sa racine (mandat Tuteur V1 section 8). Les
      // autres roles gardent le renvoi a leur racine d'avant le chantier :
      // leur navigation ne change pas sans decision du directeur (revue
      // phase 0, routes D3).
      final String nue = cheminComplet ?? cheminDemande;
      final String sienne = adresseSelonEspace(nue, eleveAdulte: () => adulte);
      if (sienne != nue) return sienne;
      final String prefixe = Routes.prefixePour(role);
      if (_dansLeSousArbre(cheminDemande, prefixe)) {
        return null;
      }
      // La direction qui a donne un cours en ecrit le point, sur la meme page
      // que l'enseignant ; le serveur n'ouvre ce point qu'a qui tient le cours.
      if (role == AppRole.admin &&
          _dansLeSousArbre(cheminDemande, Routes.enseignantSeance)) {
        return null;
      }
      // Un associe ouvre les pages de la gestion des eleves ; la garde de
      // capacite de la page et le serveur decident.
      if (role == AppRole.associe &&
          RoutesGestionEleves.estPageGestion(cheminDemande)) {
        return null;
      }
      // Une mission active lui ouvre aussi les Candidatures (liste et dossier),
      // et rien de plus. On lit la capacite, jamais le role pour decider : le
      // role ne sert qu'a dire qui est concerne, la direction et les associes
      // gardent leur regle. Une page que les capacites ne couvrent pas renvoie
      // a la premiere page permise ; tant que les capacites se lisent, on ne
      // decide rien. La barriere reste le serveur : chaque fonction exige sa
      // capacite.
      if ((role == AppRole.teacher || role == AppRole.accountant) &&
          _dansLeSousArbre(cheminDemande, Routes.admin)) {
        if (capacitesBureauEnLecture) {
          return null;
        }
        if (capacitesBureau != null && capacitesBureau.ouvreLeBureau) {
          return redirectionBureau(
            capacitesBureau,
            cheminDemande,
            racine: racine,
          );
        }
      }
      // L'adulte inscrit est un compte tuteur ; la capacite « eleve autonome »
      // servie (C-24) lui ouvre son espace d'eleve (`/eleve/*`), `/eleve` le
      // ramenant a l'accueil adulte. Le tuteur seul reste refuse. Au
      // rechargement d'une page de l'eleve adulte, la session arrive avant sa
      // capacite. Tant qu'elle n'est pas lue, on ne decide rien sur `/eleve/*`
      // (comme au chargement de la session) ; la lecture reveille le routeur,
      // qui ouvre ou refuse alors.
      if (role == AppRole.guardian &&
          session.capaciteEleveEnLecture &&
          _dansLeSousArbre(cheminDemande, Routes.eleve)) {
        return null;
      }
      if (role == AppRole.guardian && session.eleveAutonome) {
        if (cheminDemande == Routes.eleve) {
          return Routes.eleveAdulte;
        }
        if (_dansLeSousArbre(cheminDemande, Routes.eleve)) {
          return null;
        }
      }
      return role == AppRole.guardian ? Routes.accesRefuse : racine;
  }
}

/// Vrai quand l'enseignant doit signer de nouveau son contrat (Q-2 = a) ;
/// jamais pour un autre role.
/// Le code d'une invitation de foyer porte par l'adresse de la connexion
/// (`?mode=creer&foyer=1&code=...`), ou `null`.
String? _codeInvitationFoyer(String? cheminComplet) {
  if (cheminComplet == null) return null;
  final Uri? uri = Uri.tryParse(cheminComplet);
  if (uri == null) return null;
  final String code = (uri.queryParameters['code'] ?? '').trim();
  return uri.queryParameters['mode'] == 'creer' &&
          uri.queryParameters['foyer'] == '1' &&
          code.isNotEmpty &&
          code.length <= 24
      ? code
      : null;
}

bool _resignature(SessionState session, bool resignatureContrat) =>
    resignatureContrat && session.role == AppRole.teacher;

/// La destination gardee en `retour`, si elle est un chemin interne valide et
/// **ouverte a cette session** ; sinon `null` (la racine du role).
String? _reprise(SessionState session, String? retour, DateTime maintenant) {
  final String? cible = cheminRetourValide(retour);
  if (cible == null) {
    return null;
  }
  final String chemin = Uri.parse(cible).path;
  // Jamais de retour vers le tunnel d'entree lui-meme : ce serait une boucle.
  // Jamais non plus vers une page d'etat (acces refuse, hors ligne) : elle
  // n'est pas une destination, et l'utilisateur qui se reconnecte y
  // atterrirait sans raison (revue phase 0, routes D6).
  if (chemin == Routes.racine ||
      chemin == Routes.accesRefuse ||
      chemin == Routes.horsLigne ||
      _dansLeSousArbre(chemin, Routes.connexion) ||
      _dansLeSousArbre(chemin, Routes.inscription) ||
      _dansLeSousArbre(chemin, Routes.attente)) {
    return null;
  }
  return deciderRedirection(
            session: session,
            cheminDemande: chemin,
            maintenant: maintenant,
          ) ==
          null
      ? cible
      : null;
}

/// La nouvelle adresse d'un chemin commun pour le tuteur, ou `null`.
///
/// - `/compte` et ses pages rejoignent `/tuteur/compte` : profil vers
///   `informations`, reglages vers `preferences` ; les profils du foyer
///   rejoignent le Foyer et la fiche d'un eleve ;
/// - `/tc/groupes` rejoint l'Accueil (la classe se choisit depuis lui), et
///   `/tc/groupes/:id` la classe `/tuteur/classes/:id`, dans la branche
///   Accueil.
String? _aliasTuteur(String chemin) {
  if (chemin == Routes.compte) {
    return Routes.tuteurCompte;
  }
  if (chemin == Routes.compteProfil) {
    return Routes.compteTuteurSousPage('informations');
  }
  if (chemin == Routes.compteReglages) {
    return Routes.tuteurCompte;
  }
  // La connexion du titulaire porte un autre nom sous le Compte du tuteur
  // (`/compte/securite` y est deja la meme page).
  if (chemin == Routes.compteConnexion) {
    return Routes.compteTuteurSousPage('securite');
  }
  if (chemin == Routes.compteProfils) {
    return Routes.tuteurFoyer;
  }
  if (chemin.startsWith('${Routes.compteProfils}/')) {
    final String reste = chemin.substring(Routes.compteProfils.length + 1);
    return reste.isEmpty || reste.contains('/')
        ? Routes.tuteurFoyer
        : Routes.ficheElevePour(reste);
  }
  if (_dansLeSousArbre(chemin, Routes.compte)) {
    // Une page de compte inconnue garde son nom sous `/tuteur/compte` : si
    // elle n'y existe pas non plus, la page introuvable le dit.
    return '${Routes.tuteurCompte}${chemin.substring(Routes.compte.length)}';
  }
  if (chemin == Routes.tcGroupes) {
    return Routes.tuteurAccueil;
  }
  if (chemin.startsWith('${Routes.tcGroupes}/')) {
    final String groupe = chemin
        .substring(Routes.tcGroupes.length + 1)
        .split('/')
        .first;
    return groupe.isEmpty ? Routes.tuteurAccueil : Routes.classePour(groupe);
  }
  return null;
}

/// Vrai quand [chemin] est [racine] ou l'une de ses pages filles.
///
/// La comparaison teste `racine/` et non un simple prefixe : sans le separateur,
/// `/attentes-du-tuteur` passerait pour une page de `/attente`.
bool _dansLeSousArbre(String chemin, String racine) =>
    chemin == racine || chemin.startsWith('$racine/');

/// Autorise un role a entrer dans un sous-arbre `/tc/` precis.
///
/// **Chaque sous-arbre porte ses propres roles**, contrairement au prefixe
/// unique de [Routes.prefixePour] : `/tc/groupes` s'ouvre a l'eleve et au
/// tuteur ; `/tc/bibliotheque` a l'eleve, au tuteur et a l'enseignant, et la
/// direction y ouvre un livre ; `/tc/mushaf` a l'enseignant, au tuteur et a la
/// direction (l'eleve lit par `/eleve/coran`) ; `/tc/observation/...` au tuteur,
/// a l'admin et au controleur. La table vient du plan d'integration Teaching
/// Core, section 8.2.
bool _teachingCoreAutorise(String chemin, AppRole role) {
  if (_dansLeSousArbre(chemin, Routes.tcGroupes)) {
    return role == AppRole.student || role == AppRole.guardian;
  }
  // CAP29-F : la bibliotheque est la meme pour les trois roles de la classe ;
  // l'enseignant y arrive depuis la salle (aucun onglet principal), et ce que
  // chacun voit reste decide par le serveur, ressource par ressource.
  if (_dansLeSousArbre(chemin, Routes.tcBibliotheque)) {
    // La direction ouvre un livre de classe depuis sa fiche, meme quand elle le
    // retient encore, et son jeu avec lui ; elle garde sa propre page pour la
    // Bibliotheque.
    if (role == AppRole.admin) {
      final String livre =
          chemin
              .substring(Routes.tcBibliotheque.length)
              .split('/')
              .skip(1)
              .firstOrNull ??
          '';
      return LivreClasse.deRessource(livre) != null;
    }
    return role == AppRole.student ||
        role == AppRole.guardian ||
        role == AppRole.teacher;
  }
  if (_dansLeSousArbre(chemin, Routes.tcMushaf)) {
    // L'enseignant, le parent et la direction lisent le Coran hors de la salle ;
    // l'eleve garde `/eleve/coran` (la redirection ci-dessus).
    return role == AppRole.student ||
        role == AppRole.guardian ||
        role == AppRole.teacher ||
        role == AppRole.admin;
  }
  if (_dansLeSousArbre(chemin, '/tc/observation')) {
    return role == AppRole.guardian ||
        role == AppRole.admin ||
        role == AppRole.controller;
  }
  return false;
}
