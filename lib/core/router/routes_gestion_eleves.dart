// GESTION-ELEVES (CONTRAT-V1 §4.4) : les adresses des pages de la gestion des
// eleves. Une classe a part pour ne pas alourdir `routes.dart`. Toutes sont
// sous `/admin` : la direction y entre selon ses capacites, jamais selon un
// role (`CapaciteDirection`), et le serveur reste la barriere.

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

  /// La page Familles. Capacite : `eleves.voir`.
  static const String familles = '/admin/familles';

  /// Le motif de la page Famille (l'arbre). Capacite : `eleves.voir`.
  static const String famille = '/admin/familles/:foyerId';

  /// CL-E1 (30/11/2026) : la page Classes, premiere entree du domaine Classes
  /// (`?vue=`, dont `par_horaire` ; `?aff=grille`). Capacite : `classes.voir`.
  static const String classes = '/admin/classes';

  /// Le motif de la fiche d'une classe. Capacite : `classes.voir`.
  static const String classe = '/admin/classes/:groupeId';

  /// CL-E3 : « Creer une classe » (origine : a la main), une page de geste.
  /// Declaree avant la fiche d'une classe : `nouvelle` n'est pas un identifiant.
  static const String nouvelleClasse = '/admin/classes/nouvelle';

  /// CL-E3 : le motif de la page d'un geste sur une classe
  /// (`/admin/classes/:groupeId/:geste`).
  static const String classeGeste = '/admin/classes/:groupeId/:geste';

  /// Les gestes d'une classe qui ont leur page : placer et retirer un eleve,
  /// changer l'enseignant, regler, modifier les creneaux, fermer, fixer la
  /// nouvelle date d'une seance, designer un remplacant.
  static const Set<String> gestesClasse = <String>{
    'placer',
    'retirer',
    'enseignant',
    'regler',
    'creneaux',
    'fermer',
    'date',
    'remplacant',
  };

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

  /// L'adresse d'une demande, par sa reference `CAND-00000`. [vue] et
  /// [recherche] gardent la file d'ou l'on vient (Precedent et Suivant, retour).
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

  /// L'adresse de la page Classes ouverte sur une vue (valeur du serveur).
  static String classesVue(String vue) =>
      '$classes?vue=${Uri.encodeQueryComponent(vue)}';

  /// L'adresse de la fiche d'une classe.
  static String classePour(String classeId) =>
      '$classes/${Uri.encodeComponent(classeId)}';

  /// L'adresse de la page d'un geste sur une classe ; [query] : l'eleve
  /// (`eleve`), le report (`report`) ou la seance (`seance`) vise.
  static String classeGestePour(
    String classeId,
    String geste, {
    Map<String, String> query = const <String, String>{},
  }) => Uri(
    path: '$classes/${Uri.encodeComponent(classeId)}/$geste',
    queryParameters: query.isEmpty ? null : query,
  ).toString();

  /// L'adresse du dossier d'un eleve.
  static String elevePour(String eleveId) =>
      '$eleves/${Uri.encodeComponent(eleveId)}';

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
