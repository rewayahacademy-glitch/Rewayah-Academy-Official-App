import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_delais.dart';
import 'port_notifications.dart';

/// Texte prêt à afficher, produit à partir des seules données métier autorisées.
class NotificationContenu {
  /// Crée le contenu d'une notification.
  const NotificationContenu({required this.titre, this.texte});

  /// Titre localisé.
  final String titre;

  /// Détail localisé ; nul lorsque le titre suffit.
  final String? texte;
}

/// Résout un contenu localisé. Les paramètres reçus sont filtrés et ne
/// contiennent aucun identifiant de profil, foyer, demande ou groupe.
typedef NotificationContenuResolver = NotificationContenu Function(
  String evenement,
  Map<String, dynamic> params,
);

/// Les événements que le serveur écrit (contrainte `notifications_evenement_check`,
/// migration 20261027120000). Un événement hors de cette liste n'est **pas**
/// perdu : le résolveur lui donne un titre de repli lisible (fiche du 27/10,
/// ligne 13 : aucun événement inconnu ne fait planter la page).
const Set<String> evenementsNotificationConnus = <String>{
  'demande_recue',
  'classe_validee',
  'enseignant_affecte',
  'demande_close',
  'remplacement_propose',
  'remplacement_pris',
  'demande_presentation',
  'controle_mission_attribuee',
  'controle_mission_non_controlee',
  // Fusion ou transfert de l'eleve vers une classe parallele (R9, R10).
  'classe_changee',
  // SUIVI-ATTENTE (13/11/2026, migration 20261123961000) : tout est pret pour
  // le premier cours, au tuteur d'un mineur ou a l'eleve adulte.
  'tout_est_pret',
  // MESSAGERIE-PUSH (14/11/2026, migration 20261125850000) : un candidat a
  // ecrit a la direction.
  'message_candidat_recu',
  // LG-1 (migration 20261222200000) : un message attend la famille,
  // l'enseignant ou le candidat.
  'message_recu',
  // Relance avant echeance, acces suspendu pour paiement, acces retabli
  // (FAC-F-01, migration 20261018170000).
  'paiement_relance',
  'acces_suspendu_paiement',
  'acces_retabli_paiement',
  // Paiement recu par Stripe (parcours 7, migration 20261103400000).
  'paiement_recu',
  // Remboursement et contestation d'un paiement (FN-115b, 20261104300000).
  'remboursement_effectue',
  'litige_ouvert',
  'litige_clos',
  // Fiche « Fraicheur et notifications » du 27/10/2026, ligne 11.
  'classe_creee',
  'enseignant_change',
  'eleve_inscrit',
  'eleve_retire',
  'creneau_change',
  'seance_annulee',
  'seance_deplacee',
  'enseignante_absente',
  'classe_supprimee',
  // A3 (31/10/2026, migration 20261102500000) : le titulaire pas entre.
  'remplacement_avertissement',
  'remplacement_pre_alerte',
  'remplacement_inutile',
  'titulaire_en_retard',
  'remplacant_arrive',
  // FN-028 (01/11/2026, migration 20261103600000) : la fin de seance,
  // application seulement.
  'seance_terminee',
  // SNT (03/11/2026, migrations 20261106500000 et 20261106500001) : la
  // seance non tenue, reportee.
  'seance_reportee',
  // H18 (18/12/2026, migration 20261219400000) : la nouvelle date fixee, et la
  // direction relancee quand l'application n'a trouve aucun moment libre.
  'seance_reportee_fixee',
  'seance_reportee_sans_date',
  // D1-ter (03/11/2026, migrations 20261107200000 et 20261107200001) : la
  // direction a transmis un message sur l'eleve.
  'message_academie_eleve',
  // SALLE-2-ENTRETIEN (07/11/2026, migration 20261119200000) : l'entretien
  // d'une candidature, au candidat (« soi ») et a la direction.
  'entretien_reserve',
  'entretien_rappel',
  'entretien_tenu',
  'entretien_a_replanifier',
  // ENTRETIEN-SUIT-LE-DOSSIER (16/11/2026, migration 20261129750000) : un refus,
  // un retrait ou une pause annule l'entretien, ceux qui le menaient sont prevenus.
  'entretien_annule',
  // SALLE-3-ACCUEIL (07/11/2026, migrations 20261119000000 et 20261119000100) :
  // la direction accueille un enseignant dans l'equipe.
  'bienvenue_equipe',
  // NOTIF-RETENU (08/11/2026) : l'admission d'une candidature en salle 2 ;
  // H4-BIS (18/12/2026, migration 20261218200100) : le refus et la pause d'une
  // candidature, au candidat.
  'retenu_entretien',
  'candidature_refusee',
  'candidature_en_pause',
  // CALENDRIER-ET-PAUSES (12/11/2026, migration 20261123911000) : la reponse de
  // la direction a une demande de pause, au tuteur ou a l'adulte (jamais a un
  // mineur).
  'pause_repondue',
  // CALENDRIER-ET-PAUSES (13/11/2026, migration 20261123911000) : une fermeture
  // de l'academie met des seances de cote, ou est retiree : une notification par
  // classe, au tuteur, a l'adulte autonome et a l'enseignant (jamais un mineur).
  'fermeture_annoncee',
  'fermeture_levee',
  // La cloche de nuit ne peut pas retablir une seance qui n'est plus sous une
  // fermeture : la direction est avertie, un humain tranche.
  'fermeture_conflit',
  // ANNONCES-SIMPLES (14/11/2026, migration 20261126900000) : une annonce de
  // la direction, aux adultes seulement (jamais un mineur).
  'annonce_direction',
  // CY-S1 (01/12/2026, migration 20261210207000) : les demandes de creneaux.
  // La direction : regroupee, seuil d'ouverture, attente, resume du matin,
  // reponse et retrait de la famille. La famille : prise en charge, autre
  // creneau propose, places disponibles dans la vitrine.
  'creneaux_nouvelles_demandes',
  'creneaux_classe_peut_ouvrir',
  'creneaux_demande_attend',
  'creneaux_resume_matin',
  'creneaux_reponse_famille',
  'creneaux_demande_annulee',
  'demande_prise_en_charge',
  // GUIDE-PRIME (11/12/2026, migration 20261211212000) : le guide de
  // l'enseignant prime. Avertissement d'assiduite a l'enseignant, classe a
  // confier a un autre et enseignant sorti de la salle, a la direction.
  'assiduite_avertissement',
  'assiduite_classe_a_retirer',
  'enseignant_sorti_salle',
  // ABSENCE-PERIODE (11/12/2026, migration 20261211295000) : une absence
  // annoncee, avancee ou annulee par un enseignant, a la direction.
  'absence_periode',
  // ALERTES-SERVEUR (11/12/2026, migration 20261211294700) : poses par le
  // serveur seul, a la direction. Un versement de paie manquant le 3 du mois
  // (P9 du guide) et une garantie de demande a rembourser (VT-PAIEMENT).
  'paie_versement_manquant',
  'remboursement_du',
  // H13 (PR 2, migration 20261218600100) : la paie d'une seance examinee.
  // A la direction, un enseignant conteste ; a l'enseignant, la paie d'une
  // de ses seances est retenue, puis la direction a decide. Cloche et push,
  // jamais de courriel.
  'paie_contestation_deposee',
  'paie_cours_retenu',
  'paie_examen_decide',
  // H16-TER (19/12/2026, migration 20261221200000) : a la direction, une
  // somme a manque a un remboursement ; elle est a remettre dans « Seances a
  // decider ». Cloche et push, jamais de courriel.
  'somme_a_remettre',
  'creneau_contre_propose',
  'places_disponibles',
  // H14-A (18/12/2026, migration 20261218800000) : la notification d'essai,
  // demandee par la personne depuis ses reglages des notifications.
  'push_essai',
};

const Set<String> _destinationsAutorisees = <String>{
  '/tuteur/demandes',
  '/enseignant/journee/remplacements',
  '/controleur',
  '/admin/securite-audit/tirages',
  // La recharge du foyer : le bouton Payer des relances (FAC-F-01).
  '/tuteur/foyer/recharge',
  // H19-D (migration 20261219900000) : un remboursement ou un litige ouvre
  // les paiements de la famille (le tuteur) ou « Mes mouvements » (l'eleve
  // adulte), plus la recharge ; la meme liste que la contrainte SQL.
  '/tuteur/compte/paiements',
  '/eleve/finances/mouvements',
  // Fiche du 27/10 : les accueils et les classes de chaque role.
  '/eleve',
  '/tuteur',
  '/enseignant/classes',
  '/enseignant/journee',
  // A3 : le planning de la direction (titulaire en retard).
  '/admin/operations/planning',
  // FN-115b : la finance de la direction (remboursements, contestations).
  '/admin/finance',
  // D1-ter : l'Historique du tuteur, le Suivi de l'eleve adulte (la carte
  // « Messages de l'académie »).
  '/tuteur/suivi',
  '/eleve/suivi',
  // PUSH-1 (07/11/2026) : la direction, le comptable et l'enseignant, la
  // meme liste que la contrainte notifications_destination_check
  // (migration 20261112000000).
  '/admin/personnes/candidatures',
  '/admin/personnes/demandes',
  '/admin/operations/demandes',
  // CY-S1 : toutes les notifications de la direction sur les demandes de
  // creneaux ouvrent cette page.
  '/admin/operations/demandes-creneaux',
  '/admin/personnes/dossiers',
  '/admin/alertes',
  '/admin/personnes/suppressions',
  '/admin/finance/paiements',
  '/comptable/tresorerie/paiements-familles',
  '/comptable/paiements/beneficiaires',
  '/compte/paiements-recus',
  // GUIDE-PRIME (A2, 11/12/2026) : « une Classe à confier » ouvre l'équipe
  // de la direction (la contrainte SQL l'admet déjà).
  '/admin/equipe',
  // SALLE-2-ENTRETIEN : « Faisons connaissance » du candidat, les
  // candidatures de la direction.
  '/attente/entretien',
  // GE-NOTIFS (migration 20261210115500, CONTRAT-V1 4.4), alignes le
  // 13/12/2026 (lot 2, ligne 50 de la carte des consequences) : les pages de
  // la gestion des eleves, que le serveur admettait et que ce filtre effacait.
  '/admin',
  '/admin/inscriptions',
  '/admin/eleves',
  '/admin/familles',
  '/admin/equipe/signalements-contact',
  // H13 (PR 2, migration 20261218600100) : la paie des enseignants de la
  // direction (« Seances a decider ») et « Mes revenus » de l'enseignant.
  '/admin/finance/paie',
  '/enseignant/revenus',
};

/// GE-NOTIFS (migration 20261210115500, alignee le 13/12/2026, ligne 50) : le
/// dossier d'une demande d'inscription par sa reference, d'un eleve, d'une
/// famille ou d'un collaborateur ; les memes formes que la contrainte SQL
/// `notifications_destination_check`, ni plus larges ni plus etroites.
final List<RegExp> _destinationsGestionEleves = <RegExp>[
  RegExp(r'^/admin/inscriptions/[A-Za-z0-9_-]{1,64}$'),
  RegExp(
    r'^/admin/(eleves|familles)/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  ),
  RegExp(
    r'^/admin/equipe/collaborateurs/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  ),
];

/// La classe d'un eleve du foyer, et son planning : `/tuteur/classes/<uuid>`
/// ou `/tuteur/classes/<uuid>/planning` (la meme forme que la contrainte SQL).
final RegExp _destinationClasse = RegExp(
  r'^/tuteur/classes/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}(/planning)?$',
);

/// CY-S1 : « places disponibles » ouvre la vitrine de l'enfant,
/// `/tuteur/parcours/<uuid>` (la meme forme que la contrainte SQL).
final RegExp _destinationVitrine = RegExp(
  r'^/tuteur/parcours/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// RESTES-CL R-07a : la demande de creneau elle-meme,
/// `/admin/operations/demandes-creneaux/<uuid>` (la meme forme que la
/// contrainte SQL, migration 20261211100000) : la notification poussee d'une
/// seule demande l'ouvre directement.
final RegExp _destinationDemandeCreneau = RegExp(
  r'^/admin/operations/demandes-creneaux/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// MESSAGERIE-PUSH (14/11/2026) : les Messages de la direction, ou un de leurs
/// fils (la meme forme que la contrainte SQL, migration 20261125850000).
final RegExp _destinationMessagesDirection = RegExp(
  r'^/admin/operations/communications/messages(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})?$',
);

/// LG-1 (migration 20261222200000) : une conversation de la famille, de
/// l'enseignant ou du candidat (la meme forme que la contrainte SQL).
final RegExp _destinationConversation = RegExp(
  r'^/(tuteur|enseignant|attente)/messages/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// Vrai si [destination] est un ecran que l'ouverture d'une notification peut
/// atteindre. Pure.
bool destinationNotificationAutorisee(String? destination) =>
    destination != null &&
    (_destinationsAutorisees.contains(destination) ||
        _destinationClasse.hasMatch(destination) ||
        _destinationVitrine.hasMatch(destination) ||
        _destinationDemandeCreneau.hasMatch(destination) ||
        _destinationMessagesDirection.hasMatch(destination) ||
        _destinationConversation.hasMatch(destination) ||
        _destinationsGestionEleves.any(
          (RegExp forme) => forme.hasMatch(destination),
        ));

/// DOSSIER-DIRECTION (PE-C1, migration 20261130965000) : une notification
/// qui concerne un candidat enseignant (« candidature à examiner », « pièce
/// déposée ») porte la référence de son dossier dans `params.reference`.
/// La destination enregistrée reste la liste ou « Fichiers à valider » (la
/// contrainte du serveur n'admet que des chemins fixes) : l'application ouvre
/// alors le dossier lui-même, `/admin/personnes/candidatures/<référence>`.
/// Sans référence valide, la destination reste celle du serveur. Pure.
String? destinationDuDossier(String? destination, Object? reference) {
  if (destination != '/admin/personnes/candidatures' &&
      destination != '/admin/personnes/dossiers') {
    return destination;
  }
  if (reference is! String || !_referenceDossier.hasMatch(reference)) {
    return destination;
  }
  // PERSONNES-UNE-PAGE (e) : le dossier porte la file de la page
  // « Personnes » (vue Candidats) : son retour et son fil d'Ariane y menent.
  return '/admin/personnes/candidatures/$reference?vue=candidats&depuis=liste';
}

/// La forme d'une référence de dossier (`CAND-` puis des chiffres), la même
/// que celle du serveur (`candidatures.reference`).
final RegExp _referenceDossier = RegExp(r'^CAND-[0-9]{5,14}$');

/// La page des demandes de créneaux de la direction (CY-S1).
const String _pageDemandesCreneaux = '/admin/operations/demandes-creneaux';

final RegExp _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// La cle d'un creneau de demandes (md5, CY-S1).
final RegExp _cleCreneau = RegExp(r'^[0-9a-f]{32}$');

/// CY-E2 (03/12/2026) : une notification des demandes de créneaux ouvre la
/// demande elle-même quand elle n'en concerne qu'une, sinon la page filtrée,
/// jamais une demande prise au hasard. La destination enregistrée reste la
/// page (la contrainte du serveur n'admet que des chemins fixes) ; le serveur
/// (CY-S2) pose `demande_id` seulement quand `nb = 1` ; CY-S1 posait
/// `derniere_id` et `nb`. Sans identifiant lisible, la page filtrée. Pure.
String? destinationDemandeCreneau(
  String? destination,
  Map<dynamic, dynamic> params,
  String evenement,
) {
  if (destination != _pageDemandesCreneaux) return destination;
  final Object? brutNb = params['nb'];
  final int? nb = brutNb is num ? brutNb.toInt() : null;
  final bool groupe = params['groupe'] == true;
  String? uuid(Object? v) => v is String && _uuid.hasMatch(v) ? v : null;
  final String? une =
      (!groupe || nb == 1 ? uuid(params['demande_id']) : null) ??
      (nb == 1 ? uuid(params['derniere_id']) : null);
  if (une != null) return '$destination/$une';
  // LOT 4 (ligne 50) : « la classe peut ouvrir » ouvre le dossier de SON
  // creneau (`params.cle`, la cle md5 que rend aussi la lecture par creneau).
  final Object? cle = params['cle'];
  if (evenement == 'creneaux_classe_peut_ouvrir' &&
      cle is String &&
      _cleCreneau.hasMatch(cle)) {
    return '$destination?vue=par_creneau&creneau=$cle';
  }
  return switch (evenement) {
    'creneaux_classe_peut_ouvrir' => '$destination?vue=par_creneau',
    'creneaux_reponse_famille' => '$destination?vue=une_par_une&etat=vivantes',
    'creneaux_demande_annulee' => '$destination?vue=une_par_une&etat=fermee',
    'creneaux_nouvelles_demandes' ||
    'creneaux_demande_attend' ||
    'creneaux_resume_matin' => '$destination?vue=une_par_une&etat=a_traiter',
    _ => destination,
  };
}

/// Adaptateur Supabase de la boîte privée de notifications.
class NotificationsSupabase
    implements
        PortNotifications,
        PortLectureNotifications,
        PortLectureGroupeeNotifications,
        PortPagesNotifications,
        PortEcartNotifications {
  /// Crée l'adaptateur avec le client de l'application et le résolveur localisé.
  const NotificationsSupabase(this._client, {required this.contenuPour});

  final SupabaseClient _client;
  final NotificationContenuResolver contenuPour;

  String get _destinataire {
    final String? id = _client.auth.currentUser?.id;
    if (id == null || id.isEmpty) {
      throw StateError('Session requise pour lire les notifications.');
    }
    return id;
  }

  /// NOTIFS-L6 : les colonnes de « A faire » (`geste_requis`, `ecartee_le`,
  /// `geste_fait_le`) n'existent qu'apres la migration du lot. Avant, une
  /// lecture qui les nomme est refusee (Postgres 42703) : l'adaptateur lit
  /// alors sans elles, et « A faire » reste vide, comme avant le lot.
  static bool _avecGestes = true;

  /// Les colonnes lues.
  static String get _colonnes => _avecGestes
      ? '$_colonnesBase, geste_requis, ecartee_le, geste_fait_le'
      : _colonnesBase;

  static const String _colonnesBase =
      'id, evenement, params, destination, cree_le, lu_le';

  /// Le plafond des non lues lues d'un coup (la cloche compte au plus cela).
  static const int plafondNonLues = 100;

  /// Le plafond des « A faire » ouvertes lues d'un coup.
  static const int plafondAFaire = 50;

  /// Vrai si [e] dit qu'une colonne nommee n'existe pas (migration absente).
  static bool _colonneAbsente(Object e) =>
      e is PostgrestException &&
      (e.code == '42703' || (e.message.contains('geste_requis')));

  /// Lance [lecture], et la relance sans les colonnes de « A faire » si la
  /// base ne les connait pas encore.
  Future<dynamic> _lire(Future<dynamic> Function() lecture) async {
    try {
      return await lecture();
    } on Object catch (e) {
      if (!_avecGestes || !_colonneAbsente(e)) rethrow;
      _avecGestes = false;
      return lecture();
    }
  }

  /// NOTIFS-L6 : la tete seulement, jamais toute la boite : les non lues
  /// (au plus [plafondNonLues]), les « A faire » ouvertes (au plus
  /// [plafondAFaire]) et la premiere page des lues. La suite des lues se lit
  /// par [lues] (« Voir plus »).
  @override
  Future<List<NotificationTuteur>> liste() async {
    final String destinataire = _destinataire;
    PostgrestFilterBuilder<dynamic> base() => _client
        .from('notifications')
        .select(_colonnes)
        .eq('destinataire', destinataire);
    final List<dynamic> nonLues = await _lignes(
      () => base()
          .isFilter('lu_le', null)
          .order('cree_le', ascending: false)
          .limit(plafondNonLues)
          .timeout(AppDelais.requeteMax),
    );
    final List<dynamic> lues = await _lignes(
      () => base()
          .not('lu_le', 'is', null)
          .order('cree_le', ascending: false)
          .limit(PortPagesNotifications.taillePage)
          .timeout(AppDelais.requeteMax),
    );
    final List<dynamic> aFaire = _avecGestes
        ? await _lignes(
            () => base()
                .eq('geste_requis', true)
                .isFilter('ecartee_le', null)
                .isFilter('geste_fait_le', null)
                .order('cree_le', ascending: false)
                .limit(plafondAFaire)
                .timeout(AppDelais.requeteMax),
          )
        : const <dynamic>[];
    final Map<String, NotificationTuteur> parId = <String, NotificationTuteur>{
      for (final NotificationTuteur n in notificationsDepuis(<dynamic>[
        ...aFaire,
        ...nonLues,
        ...lues,
      ], titrePour: contenuPour))
        n.id: n,
    };
    final List<NotificationTuteur> toutes = parId.values.toList()
      ..sort((NotificationTuteur a, NotificationTuteur b) {
        final int c = b.date.compareTo(a.date);
        return c != 0 ? c : b.id.compareTo(a.id);
      });
    return List<NotificationTuteur>.unmodifiable(toutes);
  }

  /// Une lecture qui rend une liste de lignes.
  Future<List<dynamic>> _lignes(Future<dynamic> Function() lecture) async {
    final dynamic rows = await _lire(lecture);
    if (rows is! List) {
      throw const FormatException('Réponse notifications invalide.');
    }
    return rows;
  }

  @override
  Future<List<NotificationTuteur>> lues({
    required DateTime avant,
    int limite = PortPagesNotifications.taillePage,
  }) async {
    final String destinataire = _destinataire;
    final List<dynamic> rows = await _lignes(
      () => _client
          .from('notifications')
          .select(_colonnes)
          .eq('destinataire', destinataire)
          .not('lu_le', 'is', null)
          .lt('cree_le', avant.toUtc().toIso8601String())
          .order('cree_le', ascending: false)
          .limit(limite)
          .timeout(AppDelais.requeteMax),
    );
    return notificationsDepuis(rows, titrePour: contenuPour);
  }

  /// NOTIFS-L6 : « Ecarter » pose `ecartee_le` (droit accorde au
  /// destinataire par la migration du lot), puis la lit si elle ne l'etait
  /// pas : une notification ecartee ne revient pas dans « Nouvelles ».
  @override
  Future<void> ecarter(String id) async {
    final String identifiant = id.trim();
    if (identifiant.isEmpty) {
      throw ArgumentError.value(id, 'id', 'Identifiant requis.');
    }
    final String destinataire = _destinataire;
    final String maintenant = DateTime.now().toUtc().toIso8601String();
    await _client
        .from('notifications')
        .update(<String, dynamic>{'ecartee_le': maintenant})
        .eq('id', identifiant)
        .eq('destinataire', destinataire)
        .timeout(AppDelais.requeteMax);
    await _client
        .from('notifications')
        .update(<String, dynamic>{'lu_le': maintenant})
        .eq('id', identifiant)
        .eq('destinataire', destinataire)
        .isFilter('lu_le', null)
        .timeout(AppDelais.requeteMax);
  }

  @override
  Future<NotificationTuteur?> detail(String id) async {
    final String identifiant = id.trim();
    if (identifiant.isEmpty) return null;

    final String destinataire = _destinataire;
    final dynamic row = await _lire(
      () => _client
          .from('notifications')
          .select(_colonnes)
          .eq('destinataire', destinataire)
          .eq('id', identifiant)
          .maybeSingle()
          .timeout(AppDelais.requeteMax),
    );
    if (row == null) return null;
    if (row is! Map) {
      throw const FormatException('Réponse notification invalide.');
    }
    try {
      return notificationDepuis(
        Map<String, dynamic>.from(row),
        titrePour: contenuPour,
      );
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> marquerLue(String id) async {
    final String identifiant = id.trim();
    if (identifiant.isEmpty) {
      throw ArgumentError.value(id, 'id', 'Identifiant requis.');
    }
    final String destinataire = _destinataire;
    await _client
        .from('notifications')
        .update(<String, dynamic>{
          'lu_le': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', identifiant)
        .eq('destinataire', destinataire)
        .timeout(AppDelais.requeteMax);
  }

  /// Toutes les non-lues de la personne en une requête (politique
  /// `notifications_destinataire_accuse` de 0063 : UPDATE de `lu_le` par le
  /// destinataire seulement). Realtime transmet la mise à jour aux autres
  /// appareils de la personne, qui relisent la liste (ligne 14).
  @override
  Future<void> marquerToutesLues() async {
    final String destinataire = _destinataire;
    await _client
        .from('notifications')
        .update(<String, dynamic>{
          'lu_le': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('destinataire', destinataire)
        .isFilter('lu_le', null)
        .timeout(AppDelais.requeteMax);
  }
}

/// Décode les lignes indépendamment : une ligne mal formée ne rend pas
/// illisible toute la boîte du destinataire. Un événement inconnu est gardé,
/// avec le titre de repli du résolveur (ligne 13).
List<NotificationTuteur> notificationsDepuis(
  List<dynamic> rows, {
  required NotificationContenuResolver titrePour,
}) {
  final List<NotificationTuteur> notifications = <NotificationTuteur>[];
  for (final dynamic row in rows) {
    if (row is! Map || row['evenement'] is! String) continue;
    try {
      notifications.add(
        notificationDepuis(
          Map<String, dynamic>.from(row),
          titrePour: titrePour,
        ),
      );
    } on FormatException {
      continue;
    }
  }
  return List<NotificationTuteur>.unmodifiable(notifications);
}

/// Décode et réduit une ligne SQL sans laisser les paramètres serveur devenir
/// des liens, des noms d'acteurs ou des identifiants exposés à l'écran.
NotificationTuteur notificationDepuis(
  Map<String, dynamic> row, {
  required NotificationContenuResolver titrePour,
}) {
  final dynamic rawId = row['id'];
  final dynamic rawEvent = row['evenement'];
  final dynamic rawParams = row['params'];
  final dynamic rawCreated = row['cree_le'];
  final dynamic rawRead = row['lu_le'];
  final String? destination = row['destination'] is String
      ? row['destination'] as String
      : null;

  final String id = rawId is String ? rawId.trim() : '';
  final String? evenement = rawEvent is String ? rawEvent.trim() : null;
  final DateTime? date = DateTime.tryParse(rawCreated?.toString() ?? '');
  final DateTime? luLe = rawRead == null
      ? null
      : DateTime.tryParse(rawRead.toString());

  if (id.isEmpty ||
      evenement == null ||
      evenement.isEmpty ||
      rawParams is! Map ||
      date == null ||
      (rawRead != null && luLe == null)) {
    throw const FormatException('Notification Supabase invalide.');
  }

  final Map<String, dynamic> params = _parametresAffichables(rawParams);
  final NotificationContenu contenu = titrePour(evenement, params);
  final String titre = contenu.titre.trim();
  if (titre.isEmpty) {
    throw const FormatException('Libellé de notification absent.');
  }
  final String? texte = contenu.texte?.trim();
  final bool lue = luLe != null;
  // NOTIFS-L6 : « A faire » tant que le geste n'est ni fait ni ecarte.
  final bool gesteEnAttente =
      row['geste_requis'] == true &&
      row['ecartee_le'] == null &&
      row['geste_fait_le'] == null;
  final Object? classe = params['classe'];
  final String? destinationRetenue = destinationDemandeCreneau(
    destinationDuDossier(
      destinationNotificationAutorisee(destination) ? destination : null,
      rawParams['reference'],
    ),
    rawParams,
    evenement,
  );

  return NotificationTuteur(
    id: id,
    titre: titre,
    texte: texte == null || texte.isEmpty ? null : texte,
    date: date.toUtc(),
    destination: destinationRetenue,
    niveau: lue ? NiveauAttention.information : NiveauAttention.aLire,
    lue: lue,
    type: _typePour(evenement),
    gesteEnAttente: gesteEnAttente,
    evenement: evenement,
    // Meme evenement, meme destination, meme classe (la page y ajoute le
    // jour) : pas exactement « le meme objet », les parametres ne portant
    // aucun identifiant.
    cleRegroupement:
        '$evenement|${destinationRetenue ?? ''}|${classe is String ? classe : ''}',
  );
}

Map<String, dynamic> _parametresAffichables(Map<dynamic, dynamic> bruts) {
  // `portee` (soi, foyer, classe) dit a qui le fait arrive, pour choisir la
  // phrase ; `debut_local` est l'heure de la seance dans le fuseau de la
  // personne. Jamais un identifiant.
  const Set<String> clesAutorisees = <String>{
    'etat',
    'debut_local',
    'motif',
    'portee',
    // A3 : le delai laisse au titulaire pour entrer, en minutes (reglage).
    'minutes',
    // FN-028 : la fin de seance. Le nom de la Classe et le Travail a
    // preparer (texte de l'enseignant, seulement si la regle de partage
    // l'ouvre) ; jamais un identifiant.
    'classe',
    'travail',
    'travail_etat',
    // FN-115b : la cause d'une suspension (remboursement, litige) et l'issue
    // d'une contestation (gagne, perdu). Des mots, jamais un montant ni un
    // identifiant.
    'cause',
    'issue',
    // D1-ter : le prenom de l'eleve concerne par un message de l'academie
    // (jamais le message, jamais un identifiant).
    'prenom',
    // SALLE-2-ENTRETIEN : le moment de l'avis (`reserve`, `veille`,
    // `quinze`, `tenu`, `a_replanifier`).
    'sorte',
    // SUIVI-ATTENTE : « Tout est pret » nomme l'enfant au tuteur (un tuteur de
    // deux enfants dans la meme classe recoit deux avis). Un prenom, jamais un
    // identifiant ; jamais pose pour l'eleve adulte lui-meme.
    'eleve_prenom',
    // ANNONCES-SIMPLES : le titre de l'annonce et son debut, ecrits par la
    // direction pour ce public (jamais un identifiant).
    'titre',
    'extrait',
    // H27 (19/12/2026) : pourquoi une seance annulee, la regle des vues
    // (H26) : le code (`classe_fermee`, `acces_suspendu`, `aucun_eleve`) et
    // le texte ecrit par la direction (jamais un identifiant).
    'motif_annulation',
    'motif_annulation_code',
  };
  // FN-028 : des comptes et un drapeau, jamais un identifiant.
  // CY-E2 : les nombres des notifications des demandes de creneaux (CY-S1,
  // CY-S2) : combien de demandes, depuis combien d'heures, combien
  // acceptees ou refusees. Avant CY-E2, ils etaient ecartes ici et les
  // textes retombaient toujours sur la phrase sans nombre.
  const Set<String> clesNombres = <String>{
    'presents',
    'inscrits',
    'nb',
    'heures',
    'a_traiter',
    'nouvelles_24h',
    'acceptees',
    'refusees',
  };
  // PAIEMENT-UNIFIE P6 : `premier` dit que la demande de paiement est la
  // premiere (« derniere etape »), un drapeau, jamais un montant.
  // CY-S2 : `groupe` dit qu'une notification regroupe plusieurs demandes.
  const Set<String> clesDrapeaux = <String>{
    'cahier_depose',
    'premier',
    'groupe',
  };
  final Map<String, dynamic> valeurs = <String, dynamic>{};
  for (final MapEntry<dynamic, dynamic> entree in bruts.entries) {
    final Object? cle = entree.key;
    final Object? brut = entree.value;
    if (cle is! String) continue;
    if (clesAutorisees.contains(cle) && brut is String) {
      final String valeur = brut.trim();
      if (valeur.isNotEmpty) valeurs[cle] = valeur;
    } else if (clesNombres.contains(cle) && brut is int && brut >= 0) {
      valeurs[cle] = brut;
    } else if (clesDrapeaux.contains(cle) && brut is bool) {
      valeurs[cle] = brut;
    } else if (cle == 'reponse' && (brut == 'acceptee' || brut == 'refusee')) {
      // CY-S1 : la reponse de la famille a un autre creneau, un mot ferme.
      valeurs[cle] = brut;
    } else if (cle == 'manques' && brut is List) {
      // ADULTE-FICHE (14/12/2026) : ce qui manque au dossier, dans la relance
      // `famille_manques` (MANQUES-GESTES). Des mots fermes (`photo`,
      // `dossier`), jamais un texte du serveur. Avant, la liste etait ecartee
      // ici et la phrase retombait toujours sur celle d'un evenement inconnu.
      final List<String> manques = <String>[
        for (final Object? m in brut)
          if (m == 'photo' || m == 'dossier') m! as String,
      ];
      if (manques.isNotEmpty) valeurs[cle] = List<String>.unmodifiable(manques);
    } else if (cle == 'creneau') {
      // CY-S1 : l'autre creneau propose a la famille, des nombres seulement.
      final Map<String, List<int>>? creneau = _creneauAffichable(brut);
      if (creneau != null) valeurs[cle] = creneau;
    }
  }
  return Map<String, dynamic>.unmodifiable(valeurs);
}

/// Le creneau d'une contre-proposition (`jours`, `heures_locales`,
/// `minutes_locales`), reduit a des listes d'entiers bornes ; `null` s'il ne
/// se lit pas. Jamais un texte du serveur.
Map<String, List<int>>? _creneauAffichable(Object? brut) {
  if (brut is! Map) return null;
  List<int>? entiers(Object? v, int max) {
    if (v is! List || v.isEmpty || v.length > 7) return null;
    final List<int> r = <int>[
      for (final Object? x in v)
        if (x is int && x >= 0 && x <= max) x,
    ];
    return r.length == v.length ? r : null;
  }

  final List<int>? jours = entiers(brut['jours'], 7);
  final List<int>? heures = entiers(brut['heures_locales'], 23);
  if (jours == null || heures == null || jours.length != heures.length) {
    return null;
  }
  final List<int>? minutes = entiers(brut['minutes_locales'], 59);
  return <String, List<int>>{
    'jours': jours,
    'heures_locales': heures,
    if (minutes != null && minutes.length == jours.length)
      'minutes_locales': minutes,
  };
}

TypeNotification _typePour(String evenement) => switch (evenement) {
  'demande_recue' => TypeNotification.messageMetier,
  'classe_validee' ||
  'enseignant_affecte' ||
  'tout_est_pret' ||
  'classe_changee' ||
  'classe_creee' ||
  'enseignant_change' ||
  'eleve_inscrit' ||
  'eleve_retire' ||
  'creneau_change' ||
  'classe_supprimee' => TypeNotification.changementPlanning,
  'seance_annulee' ||
  'seance_deplacee' ||
  'seance_reportee' ||
  'seance_reportee_fixee' ||
  'seance_reportee_sans_date' ||
  'enseignante_absente' ||
  'remplacement_avertissement' ||
  'titulaire_en_retard' ||
  'remplacant_arrive' => TypeNotification.changementSeance,
  'demande_close' => TypeNotification.decisionDossier,
  'remplacement_propose' ||
  'remplacement_pris' ||
  'remplacement_pre_alerte' ||
  'remplacement_inutile' => TypeNotification.remplacement,
  'demande_presentation' ||
  'bienvenue_equipe' ||
  'message_academie_eleve' ||
  'entretien_reserve' ||
  'entretien_rappel' ||
  'entretien_tenu' ||
  'entretien_a_replanifier' ||
  'entretien_annule' => TypeNotification.messageMetier,
  // H4-BIS : la decision sur une candidature, lue par le candidat.
  'retenu_entretien' ||
  'candidature_refusee' ||
  'candidature_en_pause' => TypeNotification.decisionDossier,
  'controle_mission_attribuee' => TypeNotification.mission,
  'controle_mission_non_controlee' => TypeNotification.evenementOperationnel,
  'paiement_relance' ||
  'acces_suspendu_paiement' ||
  'acces_retabli_paiement' ||
  'paiement_recu' ||
  'remboursement_effectue' ||
  'litige_ouvert' ||
  'litige_clos' ||
  // PUSH-1 (07/11/2026).
  'paiement_echoue' ||
  'remboursement_demande' ||
  'remboursement_echec' ||
  'versement_coordonnees_a_valider' ||
  'versement_coordonnees_validees' ||
  // H13 (PR 2) : la paie d'une seance examinee.
  'paie_contestation_deposee' ||
  'paie_cours_retenu' ||
  'paie_examen_decide' ||
  // H16-TER : une somme a remettre.
  'somme_a_remettre' => TypeNotification.accesFinance,
  'admission_recue' ||
  'candidature_enseignant_a_examiner' ||
  'demande_horaire_recue' ||
  'creneau_personnalise_demande' ||
  'piece_identite_deposee' ||
  'suppression_compte_demandee' ||
  // CY-S1 : les demandes de creneaux, cote direction.
  'creneaux_nouvelles_demandes' ||
  'creneaux_classe_peut_ouvrir' ||
  'creneaux_demande_attend' ||
  'creneaux_resume_matin' ||
  'creneaux_reponse_famille' ||
  'creneaux_demande_annulee' => TypeNotification.decisionDossier,
  // CY-S1 : la famille suit sa demande.
  'demande_prise_en_charge' ||
  'creneau_contre_propose' ||
  'places_disponibles' => TypeNotification.messageMetier,
  'message_candidat_recu' ||
  'message_recu' => TypeNotification.messageMetier,
  'push_essai' => TypeNotification.messageMetier,
  'annonce_direction' => TypeNotification.annonceDirection,
  'remplacement_personne_en_salle' => TypeNotification.remplacement,
  'signalement_eleve_recu' => TypeNotification.evenementOperationnel,
  'cahier_en_retard' => TypeNotification.changementSeance,
  // GESTION-ELEVES (28/11/2026).
  'dossier_attribue' ||
  'capacites_changees' => TypeNotification.decisionDossier,
  'contact_masque' => TypeNotification.messageMetier,
  'fuite_signalee' => TypeNotification.evenementOperationnel,
  _ => TypeNotification.autre,
};
