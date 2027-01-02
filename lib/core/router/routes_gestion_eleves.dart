// Les adresses des pages de la gestion des eleves. Une classe a part pour ne
// pas alourdir `routes.dart`. Toutes sont sous `/admin` : la direction y entre
// selon ses capacites, jamais selon un role (`CapaciteDirection`), et le
// serveur reste la barriere.

import '../gestion_eleves/capacites_direction.dart';

/// Les adresses de la gestion des eleves.
abstract final class RoutesGestionEleves {
  /// La page Inscriptions (`?vue=a_decider|a_completer|acceptees|refusees|
  /// retirees|interrompues|toutes`). Capacite : `inscriptions.voir`.
  static const String inscriptions = '/admin/inscriptions';

  /// Le motif de la route d'une demande, en page. Capacite :
  /// `inscriptions.voir`.
  static const String inscription = '/admin/inscriptions/:reference';

  /// La page Eleves (`?vue=...`). Capacite : `eleves.voir`.
  static const String eleves = '/admin/eleves';

  /// Le motif du dossier d'un eleve. Capacite : `eleves.voir`.
  static const String eleve = '/admin/eleves/:eleveId';

  /// « Eleves a placer » : ceux qui attendent un enseignant. Capacite :
  /// `classes.placer`. Declaree avant [eleve], dont elle a la forme.
  static const String aPlacer = '/admin/eleves/placer';

  /// Placer un eleve : ses enseignants possibles, ou une classe qui existe.
  static const String placerEleve = '/admin/eleves/:eleveId/placer';

  /// La fiche d'un eleve a imprimer ou a partager. Capacite : `eleves.voir`.
  static const String ficheEleve = '/admin/eleves/:eleveId/fiche';

  /// La carte de membre d'une personne, depuis son dossier (eleve, tuteur,
  /// enseignant, equipe). Le serveur decide de qui la direction peut l'ouvrir.
  static const String carteMembre = '/admin/membres/:profilId/carte';

  /// La page Familles. Capacite : `eleves.voir`.
  static const String familles = '/admin/familles';

  /// Le motif de la page Famille (l'arbre). Capacite : `eleves.voir`.
  static const String famille = '/admin/familles/:foyerId';

  /// CL-E1 : la page Classes, premiere entree du domaine Classes (`?vue=`, dont
  /// `par_horaire` ; `?aff=grille`). Capacite : `classes.voir`.
  static const String classes = '/admin/classes';

  /// Le motif de la fiche d'une classe. Capacite : `classes.voir`.
  static const String classe = '/admin/classes/:groupeId';

  /// « A ouvrir » : les classes que les demandes permettent d'ouvrir.
  static const String aOuvrir = '/admin/classes/a-ouvrir';

  /// « Seances » : la semaine, les seances a reprogrammer, les remplacements.
  static const String seances = '/admin/classes/seances';

  /// « Creneaux vitrine » : les offres de la vitrine.
  static const String creneaux = '/admin/classes/creneaux';

  /// La projection des classes sur grand ecran (sans coquille).
  static const String projection = '/admin/classes/projection';

  /// La page Equipe de la direction. Capacite : `equipe.voir`.
  static const String equipe = '/admin/equipe';

  /// Le motif d'un collaborateur et de ses capacites. Capacite :
  /// `equipe.voir`.
  static const String collaborateur = '/admin/equipe/collaborateurs/:profilId';

  /// Le Studio vu par la direction : confier une mission, suivre, repondre. A la
  /// direction seule, aucune capacite ne l'ouvre.
  static const String studio = '/admin/equipe/studio';

  /// Les messages ou un contact a ete masque. Capacite :
  /// `messages.signalements_contact`.
  static const String contactsMasques = '/admin/equipe/signalements-contact';

  /// Vrai pour une adresse d'une page de la gestion des eleves : un associe y
  /// entre (la capacite et le serveur decident), au lieu d'etre renvoye a ses
  /// seules candidatures.
  static bool estPageGestion(String chemin) {
    bool sous(String base) => chemin == base || chemin.startsWith('$base/');
    return sous(inscriptions) || sous(eleves) || sous(familles) || sous(equipe);
  }

  /// L'adresse de la page Inscriptions ouverte sur une file.
  static String inscriptionsVue(String vue) =>
      '$inscriptions?vue=${Uri.encodeQueryComponent(vue)}';

  /// [vue] et [recherche] gardent la file d'ou l'on vient (Precedent et
  /// Suivant, retour).
  static String inscriptionPour(
    String reference, {
    String? vue,
    String? recherche,
  }) => Uri(
    path: '$inscriptions/${Uri.encodeComponent(reference)}',
    queryParameters: <String, String>{
      'vue': ?vue,
      if (recherche != null && recherche.isNotEmpty) 'q': recherche,
    },
  ).toString();

  /// L'adresse de la page Eleves ouverte sur une vue.
  static String elevesVue(String vue) =>
      '$eleves?vue=${Uri.encodeQueryComponent(vue)}';

  /// L'adresse de la fiche d'une classe.
  static String classePour(String classeId) =>
      '$classes/${Uri.encodeComponent(classeId)}';

  /// L'adresse du dossier d'un eleve.
  static String elevePour(String eleveId) =>
      '$eleves/${Uri.encodeComponent(eleveId)}';

  /// L'adresse ou l'on place [eleveId].
  static String placerPour(String eleveId) =>
      '$eleves/${Uri.encodeComponent(eleveId)}/placer';

  /// L'adresse de la fiche a imprimer ou a partager d'un eleve.
  static String fichePour(String eleveId) =>
      '$eleves/${Uri.encodeComponent(eleveId)}/fiche';

  /// L'adresse de la carte de membre de [profilId].
  static String carteMembrePour(String profilId) =>
      '/admin/membres/${Uri.encodeComponent(profilId)}/carte';

  /// L'adresse de la page d'une famille.
  static String famillePour(String foyerId) =>
      '$familles/${Uri.encodeComponent(foyerId)}';

  /// Le parametre qui ouvre la feuille « Inviter une personne » en arrivant
  /// sur la page Equipe (une seule feuille, une seule page).
  static const String parametreInviter = 'inviter';

  /// L'adresse de la page Equipe ouverte sur la feuille « Inviter une
  /// personne ». [recherche] : le nom deja cherche (« Ajouter a l'equipe » depuis
  /// la liste des enseignants).
  static String equipeInviter({String? recherche}) => Uri(
    path: equipe,
    queryParameters: <String, String>{
      parametreInviter: '1',
      if (recherche != null && recherche.trim().isNotEmpty)
        'q': recherche.trim(),
    },
  ).toString();

  /// L'adresse d'un collaborateur.
  static String collaborateurPour(String profilId) =>
      '$equipe/collaborateurs/${Uri.encodeComponent(profilId)}';

  /// La capacite exigee par une adresse de la gestion des eleves, ou `null`
  /// quand l'adresse n'en est pas une. Sans elle : retour a `/admin`.
  static CapaciteDirection? capacitePour(String chemin) {
    if (chemin == contactsMasques) {
      return CapaciteDirection.messagesSignalementsContact;
    }
    if (chemin == classes || chemin.startsWith('$classes/')) {
      return CapaciteDirection.classesVoir;
    }
    if (chemin == equipe || chemin.startsWith('$equipe/')) {
      return CapaciteDirection.equipeVoir;
    }
    if (chemin == inscriptions || chemin.startsWith('$inscriptions/')) {
      return CapaciteDirection.inscriptionsVoir;
    }
    if (chemin == eleves ||
        chemin.startsWith('$eleves/') ||
        chemin == familles ||
        chemin.startsWith('$familles/')) {
      return CapaciteDirection.elevesVoir;
    }
    return null;
  }
}
