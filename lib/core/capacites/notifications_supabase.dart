import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../router/routes.dart';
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
  // Tout est pret pour le premier cours, au tuteur d'un mineur ou a l'eleve
  // adulte.
  'tout_est_pret',
  // Un candidat a ecrit a la direction.
  'message_candidat_recu',
  // Un message attend la famille, l'enseignant ou le candidat.
  'message_recu',
  // Relance avant echeance, acces suspendu pour paiement, acces retabli.
  'paiement_relance',
  'acces_suspendu_paiement',
  'acces_retabli_paiement',
  // Un paiement recu d'une autre somme que celle demandee, puis verifie.
  'paiement_a_verifier',
  'paiement_verifie',
  // Paiement recu par Stripe.
  'paiement_recu',
  // Remboursement et contestation d'un paiement. Demande : a la direction, puis
  // la decision a celui qui a paye (`etat`). Envoi refuse par la banque : a la
  // direction.
  'remboursement_effectue',
  'remboursement_demande',
  'remboursement_echec',
  'litige_ouvert',
  'litige_clos',
  'classe_creee',
  'enseignant_change',
  'eleve_inscrit',
  'eleve_retire',
  'creneau_change',
  'seance_annulee',
  'seance_deplacee',
  'enseignante_absente',
  'classe_supprimee',
  'remplacement_avertissement',
  'remplacement_pre_alerte',
  'remplacement_inutile',
  'titulaire_en_retard',
  'remplacant_arrive',
  // La fin de seance, application seulement.
  'seance_terminee',
  // SNT : la seance non tenue, reportee.
  'seance_reportee',
  // La nouvelle date fixee, et la direction relancee quand l'application n'a
  // trouve aucun moment libre.
  'seance_reportee_fixee',
  'seance_reportee_sans_date',
  // La direction a transmis un message sur l'eleve.
  'message_academie_eleve',
  // L'entretien d'une candidature, au candidat (« soi ») et a la direction.
  'entretien_reserve',
  'entretien_rappel',
  'entretien_tenu',
  'entretien_a_replanifier',
  // Un refus, un retrait ou une pause annule l'entretien, ceux qui le menaient
  // sont prevenus.
  'entretien_annule',
  // La direction accueille un enseignant dans l'equipe.
  'bienvenue_equipe',
  // L'admission d'une candidature en salle 2 ; H4-BIS : le refus et la pause
  // d'une candidature, au candidat.
  'retenu_entretien',
  'candidature_refusee',
  'candidature_en_pause',
  // La reponse de la direction a une demande de pause, au tuteur ou a l'adulte
  // (jamais a un mineur).
  'pause_repondue',
  // Une fermeture de l'academie met des seances de cote, ou est retiree : une
  // notification par classe, au tuteur, a l'adulte autonome et a l'enseignant
  // (jamais un mineur).
  'fermeture_annoncee',
  'fermeture_levee',
  // La cloche de nuit ne peut pas retablir une seance qui n'est plus sous une
  // fermeture : la direction est avertie, un humain tranche.
  'fermeture_conflit',
  // Une annonce de la direction, aux adultes seulement (jamais un mineur).
  'annonce_direction',
  // CY-S1 : les demandes de creneaux. La direction : regroupee, seuil
  // d'ouverture, attente, resume du matin, reponse et retrait de la famille. La
  // famille : prise en charge, autre creneau propose, places disponibles dans
  // la vitrine.
  'creneaux_nouvelles_demandes',
  'creneaux_classe_peut_ouvrir',
  'creneaux_demande_attend',
  'creneaux_resume_matin',
  'creneaux_reponse_famille',
  'creneaux_demande_annulee',
  'demande_prise_en_charge',
  // Le guide de l'enseignant prime. Avertissement d'assiduite a l'enseignant,
  // classe a confier a un autre et enseignant sorti de la salle, a la
  // direction.
  'assiduite_avertissement',
  'assiduite_classe_a_retirer',
  'enseignant_sorti_salle',
  // Une absence annoncee, avancee ou annulee par un enseignant, a la direction.
  'absence_periode',
  // Un eleve a prevenu de son absence, a l'enseignant du cours.
  'eleve_absent_annonce',
  // Un cours commence bientot : a qui le donne et a qui le suit.
  'rappel_cours',
  // Poses par le serveur seul, a la direction. Un versement de paie manquant le
  // 3 du mois (P9 du guide) et une garantie de demande a rembourser
  // (VT-PAIEMENT).
  'paie_versement_manquant',
  'remboursement_du',
  // L'application se releve elle-meme : travaux automatiques, courriels,
  // paiements non rattaches, minutes de visio.
  'application_souci',
  // Le Studio. A la personne invitee, une mission confiee ou un retour sur son
  // travail ; a la direction, un dossier qui lui est laisse.
  'studio',
  // Un contrat attend la signature de la personne. Cloche et push, jamais de
  // courriel.
  'contrat_a_signer',
  // La paie d'une seance examinee. A la direction, un enseignant conteste ; a
  // l'enseignant, la paie d'une de ses seances est retenue, puis la direction a
  // decide. Cloche et push, jamais de courriel.
  'paie_contestation_deposee',
  'paie_cours_retenu',
  'paie_examen_decide',
  // A la direction, une somme a manque a un remboursement ; elle est a remettre
  // dans « Seances a decider ». Cloche et push, jamais de courriel.
  'somme_a_remettre',
  'creneau_contre_propose',
  'places_disponibles',
  // La notification d'essai, demandee par la personne depuis ses reglages des
  // notifications.
  'push_essai',
};

const Set<String> _destinationsAutorisees = <String>{
  '/tuteur/demandes',
  '/enseignant/journee/remplacements',
  '/controleur',
  '/admin/securite-audit/tirages',
  // La recharge du foyer : le bouton Payer des relances.
  '/tuteur/foyer/recharge',
  // H19-D (migration 20261219900000) : un remboursement ou un litige ouvre
  // les paiements de la famille (le tuteur) ou « Mes mouvements » (l'eleve
  // adulte), plus la recharge ; la meme liste que la contrainte SQL.
  '/tuteur/compte/paiements',
  '/eleve/finances/mouvements',
  '/eleve',
  '/tuteur',
  '/enseignant/classes',
  '/enseignant/journee',
  // Le planning de la direction (titulaire en retard).
  '/admin/operations/planning',
  // FN-115b : la finance de la direction (remboursements, contestations).
  '/admin/finance',
  // L'Historique du tuteur, le Suivi de l'eleve adulte (la carte « Messages de
  // l'académie »).
  '/tuteur/suivi',
  '/eleve/suivi',
  // La direction, le comptable et l'enseignant, la meme liste que la contrainte
  // notifications_destination_check (migration 20261112000000).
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
  '/compte/contrat',
  // « une Classe à confier » ouvre l'équipe de la direction (la contrainte SQL
  // l'admet déjà).
  '/admin/equipe',
  // « Faisons connaissance » du candidat, les candidatures de la direction.
  '/attente/entretien',
  '/admin',
  '/admin/inscriptions',
  '/admin/eleves',
  '/admin/familles',
  '/admin/equipe/signalements-contact',
  // Le Studio de la personne invitee, et celui de la direction.
  '/admin/studio',
  '/admin/equipe/studio',
  // La paie des enseignants de la direction (« Seances a decider ») et « Mes
  // revenus » de l'enseignant.
  '/admin/finance/paie',
  '/enseignant/revenus',
};

/// GE-NOTIFS : le dossier d'une demande d'inscription par sa reference, d'un
/// eleve, d'une famille ou d'un collaborateur ; les memes formes que la
/// contrainte SQL `notifications_destination_check`, ni plus larges ni plus
/// etroites.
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

/// Les Messages de la direction, ou un de leurs fils (la meme forme que la
/// contrainte SQL, migration 20261125850000).
final RegExp _destinationMessagesDirection = RegExp(
  r'^/admin/operations/communications/messages(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})?$',
);

/// Une conversation de la famille, de l'enseignant ou du candidat (la meme
/// forme que la contrainte SQL).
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

/// Une notification qui concerne un candidat enseignant (« candidature à
/// examiner », « pièce déposée ») porte la référence de son dossier dans
/// `params.reference`. La destination enregistrée reste la liste ou « Fichiers
/// à valider » (la contrainte du serveur n'admet que des chemins fixes) :
/// l'application ouvre alors le dossier lui-même,
/// `/admin/personnes/candidatures/<référence>`. Sans référence valide, la
/// destination reste celle du serveur. Pure.
String? destinationDuDossier(String? destination, Object? reference) {
  if (destination != '/admin/personnes/candidatures' &&
      destination != '/admin/personnes/dossiers') {
    return destination;
  }
  if (reference is! String || !_referenceDossier.hasMatch(reference)) {
    return destination;
  }
  // Le dossier porte la file de la page « Personnes » (vue Candidats) : son
  // retour et son fil d'Ariane y menent.
  return '/admin/personnes/candidatures/$reference?vue=candidats&depuis=liste';
}

/// La forme d'une référence de dossier (`CAND-` puis des chiffres), la même
/// que celle du serveur (`candidatures.reference`).
final RegExp _referenceDossier = RegExp(r'^CAND-[0-9]{5,14}$');

/// Une demande de remboursement ouvre « À valider », où la direction la décide.
/// La destination enregistrée reste la page des paiements (la contrainte du
/// serveur n'admet que ses propres chemins). Sans `demande_id` (avis d'avant le
/// 24/12/2026, écrit après la décision), « À valider » n'aurait rien à montrer :
/// la destination ne change pas. Pure.
String? destinationRemboursement(
  String? destination,
  Map<dynamic, dynamic> params,
  String evenement,
) =>
    evenement == 'remboursement_demande' &&
        destination == '/admin/finance/paiements' &&
        params['demande_id'] is String
    ? '/admin/finance/a-valider'
    : destination;

/// Le premier paiement d'un élève (01/01/2027) ouvre la page de paiement sur
/// lui, sa somme déjà choisie. Pure.
String? destinationPremierPaiement(
  String? destination,
  Map<dynamic, dynamic> params,
  String evenement,
) {
  final Object? eleve = params['eleve_id'];
  return evenement == 'paiement_relance' &&
          params['premier'] == true &&
          destination == Routes.tuteurFoyerRecharge &&
          eleve is String &&
          _uuid.hasMatch(eleve)
      ? Routes.rechargePour(<String>[eleve])
      : destination;
}

/// Le cours que la direction a donné est fini : l'avis ouvre son point de fin
/// de séance. La destination enregistrée reste son accueil (contrainte de la
/// base) ; un enseignant garde sa journée. Pure.
String? destinationPointDirection(
  String? destination,
  Map<dynamic, dynamic> params,
  String evenement,
) {
  final Object? seance = params['session_id'];
  return evenement == 'seance_terminee' &&
          destination == '/admin' &&
          seance is String &&
          _uuid.hasMatch(seance)
      ? Routes.pointSeancePour(seance)
      : destination;
}

/// La page des demandes de créneaux de la direction (CY-S1).
const String _pageDemandesCreneaux = '/admin/operations/demandes-creneaux';

final RegExp _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// La cle d'un creneau de demandes (md5, CY-S1).
final RegExp _cleCreneau = RegExp(r'^[0-9a-f]{32}$');

/// CY-E2 : une notification des demandes de créneaux ouvre la demande elle-même
/// quand elle n'en concerne qu'une, sinon la page filtrée, jamais une demande
/// prise au hasard. La destination enregistrée reste la page (la contrainte du
/// serveur n'admet que des chemins fixes) ; le serveur (CY-S2) pose
/// `demande_id` seulement quand `nb = 1` ; CY-S1 posait `derniere_id` et `nb`.
/// Sans identifiant lisible, la page filtrée. Pure.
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
  // « la classe peut ouvrir » ouvre le dossier de SON creneau (`params.cle`, la
  // cle md5 que rend aussi la lecture par creneau).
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

  /// Les colonnes de « A faire » (`geste_requis`, `ecartee_le`,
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

  /// La tete seulement, jamais toute la boite : les non lues (au plus
  /// [plafondNonLues]), les « A faire » ouvertes (au plus [plafondAFaire]) et
  /// la premiere page des lues. La suite des lues se lit par [lues] (« Voir
  /// plus »).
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

  /// « Ecarter » pose `ecartee_le` (droit accorde au destinataire par la
  /// migration du lot), puis la lit si elle ne l'etait pas : une notification
  /// ecartee ne revient pas dans « Nouvelles ».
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

  final Map<String, dynamic> params = _parametresAffichables(
    rawParams,
    evenement: evenement,
  );
  final NotificationContenu contenu = titrePour(evenement, params);
  final String titre = contenu.titre.trim();
  if (titre.isEmpty) {
    throw const FormatException('Libellé de notification absent.');
  }
  final String? texte = contenu.texte?.trim();
  final bool lue = luLe != null;
  // « A faire » tant que le geste n'est ni fait ni ecarte.
  final bool gesteEnAttente =
      row['geste_requis'] == true &&
      row['ecartee_le'] == null &&
      row['geste_fait_le'] == null;
  final Object? classe = params['classe'];
  final String? destinationRetenue = destinationPointDirection(
    destinationDemandeCreneau(
      destinationPremierPaiement(
        destinationRemboursement(
          destinationDuDossier(
            destinationNotificationAutorisee(destination) ? destination : null,
            rawParams['reference'],
          ),
          rawParams,
          evenement,
        ),
        rawParams,
        evenement,
      ),
      rawParams,
      evenement,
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
    // « Changement de planning » devant la phrase coupait « cours individuel »
    // au telephone ; un nouveau cours n'est pas un changement.
    type: evenement == 'enseignant_affecte' && params['format'] == 'individuel'
        ? TypeNotification.autre
        : _typePour(evenement),
    gesteEnAttente: gesteEnAttente,
    evenement: evenement,
    // Meme evenement, meme destination, meme classe (la page y ajoute le
    // jour) : pas exactement « le meme objet », les parametres ne portant
    // aucun identifiant.
    cleRegroupement:
        '$evenement|${destinationRetenue ?? ''}|${classe is String ? classe : ''}',
  );
}

/// Les mots qu'une notification peut dire. Tout le reste est ecarte : un
/// parametre que la phrase lit et qui manque ici rend la phrase generale
/// (`parametres_notification_test.dart` compare les deux).
@visibleForTesting
const Set<String> motsNotification = <String>{
  'etat',
  'debut_local',
  // Le prochain cours dans la nouvelle classe (changement de classe).
  'prochaine_local',
  'motif',
  // A qui le fait arrive (soi, foyer, classe, direction).
  'portee',
  // Le delai laisse au titulaire pour entrer (reglage).
  'minutes',
  'classe',
  // « individuel » : le cours pret est un cours individuel, pas une classe.
  'format',
  // Le Travail a preparer, seulement si la regle de partage l'ouvre.
  'travail',
  'travail_etat',
  // La lecon ecrite au point de fin de seance : prete, ou a rattraper.
  'lecon',
  'cause',
  'issue',
  'prenom',
  // Le moment de l'avis d'un entretien.
  'sorte',
  // « Tout est pret » nomme l'enfant au tuteur.
  'eleve_prenom',
  // L'annonce de la direction.
  'titre',
  'extrait',
  // Pourquoi une seance annulee : le code et le texte de la direction.
  'motif_annulation',
  'motif_annulation_code',
  // Ce que l'application a releve sur elle-meme, ou ce que le Studio dit.
  'sujet',
  // L'enseignant concerne, dit a la direction.
  'enseignant',
  // Le jour avant lequel un contrat se signe.
  'avant',
  // Les jours d'une fermeture, d'une absence, d'un changement d'heure.
  'du',
  'au',
  'premiere_jour',
  'premiere_heure',
  'depart',
  'retour',
  'geste',
  'date_changement',
  // La reponse a une demande de pause, et le mois.
  'decision',
  'mois',
  // Une pause d'exception et ses jours ; le mois ou passe une somme payee.
  'type',
  'debut',
  'fin',
  'reporte',
  // Le premier paiement : jusqu'a quand.
  'limite_local',
  // Un cours change de mains : qui le tient (la direction), et son nom.
  'tenu_par',
  'nom',
  // L'eleve qui a prevenu de son absence, pour son enseignant.
  'eleve',
};

/// Les nombres qu'une notification peut dire.
@visibleForTesting
const Set<String> nombresNotification = <String>{
  'presents',
  'inscrits',
  'nb',
  'heures',
  'a_traiter',
  'nouvelles_24h',
  // Un creneau que seuls des candidats tiennent (20261226398000).
  'actifs',
  'candidats',
  'creneaux_sans_actif',
  'acceptees',
  'refusees',
  'nombre',
  'rang',
  'max',
  'retablies',
  'abandonnees',
};

/// Les oui ou non qui choisissent la phrase.
@visibleForTesting
const Set<String> drapeauxNotification = <String>{
  'cahier_depose',
  // Aucun eleve present assez longtemps : aucun point a ecrire.
  'sans_point',
  // Tous les eleves de la seance ont prevenu : pas de cours.
  'sans_cours',
  // La direction rend son cours au titulaire.
  'rendu',
  // Le changement de classe change aussi l'horaire.
  'horaire_change',
  // La demande de paiement est la premiere (« derniere etape »).
  'premier',
  // La notification regroupe plusieurs demandes.
  'groupe',
  'academie',
  'heure_mecque',
  'invitation',
  'invitation_acceptee',
  'invitation_refusee',
  // Une contestation qui touche un paiement a verifier.
  'a_verifier',
  // Une fois ce paiement verifie : rien ne reste a payer.
  'a_jour',
  // Le mois en pause etait commence : il reste du.
  'mois_du',
  // Le cours lui est repris, la classe reste la sienne.
  'titulaire',
};

/// Les parametres composes, lus un par un sous leur forme exacte.
@visibleForTesting
const Set<String> formesNotification = <String>{
  'reponse',
  'manques',
  'creneau',
  'changements',
  'eleves',
  // La somme et sa monnaie : un remboursement, ou le premier paiement.
  'montant_mineur',
  'devise',
  // Ce qui reste a payer apres la verification d'un paiement, et les frais.
  'reste_mineur',
  'frais_mineur',
  'date_limite',
};

Map<String, dynamic> _parametresAffichables(
  Map<dynamic, dynamic> bruts, {
  required String evenement,
}) {
  final Map<String, dynamic> valeurs = <String, dynamic>{};
  for (final MapEntry<dynamic, dynamic> entree in bruts.entries) {
    final Object? cle = entree.key;
    final Object? brut = entree.value;
    if (cle is! String) continue;
    if (motsNotification.contains(cle) && brut is String) {
      final String valeur = brut.trim();
      if (valeur.isNotEmpty) valeurs[cle] = valeur;
    } else if (nombresNotification.contains(cle) && brut is int && brut >= 0) {
      valeurs[cle] = brut;
    } else if (drapeauxNotification.contains(cle) && brut is bool) {
      valeurs[cle] = brut;
    } else if (cle == 'reponse' && (brut == 'acceptee' || brut == 'refusee')) {
      // CY-S1 : la reponse de la famille a un autre creneau, un mot ferme.
      valeurs[cle] = brut;
    } else if (cle == 'manques' && brut is List) {
      // Ce qui manque au dossier, dans la relance `famille_manques`. Des mots
      // fermes (`photo`, `dossier`), jamais un texte du serveur. Avant, la
      // liste etait ecartee ici et la phrase retombait toujours sur celle d'un
      // evenement inconnu.
      final List<String> manques = <String>[
        for (final Object? m in brut)
          if (m == 'photo' || m == 'dossier') m! as String,
      ];
      if (manques.isNotEmpty) valeurs[cle] = List<String>.unmodifiable(manques);
    } else if (cle == 'creneau') {
      // CY-S1 : l'autre creneau propose a la famille, des nombres seulement.
      final Map<String, List<int>>? creneau = _creneauAffichable(brut);
      if (creneau != null) valeurs[cle] = creneau;
    } else if (cle == 'changements' && brut is List) {
      // Un changement d'heure : le jour et l'heure, avant et apres.
      valeurs[cle] = <Map<String, dynamic>>[
        for (final Object? c in brut)
          if (c is Map)
            <String, dynamic>{
              for (final String k in const <String>[
                'jour_avant',
                'jour_apres',
                'avant',
                'apres',
              ])
                if (c[k] is int || c[k] is String) k: c[k],
            },
      ];
    } else if (cle == 'eleves' &&
        (evenement == 'classe_changee' || evenement == 'rappel_cours') &&
        brut is List) {
      // Les prenoms des enfants du foyer, dits a leur famille.
      valeurs[cle] = List<String>.unmodifiable(brut.whereType<String>());
    } else if (cle == 'eleves' && brut is Map) {
      // Combien d'eleves attendent ; jamais la liste des eleves.
      valeurs[cle] = <String, dynamic>{
        for (final MapEntry<dynamic, dynamic> e in brut.entries)
          if (e.key is String && e.value is num) e.key as String: e.value,
      };
    } else if ((evenement == 'remboursement_demande' ||
            evenement == 'paiement_relance' ||
            (evenement == 'paiement_recu' && bruts['portee'] == 'direction')) &&
        ((cle == 'montant_mineur' && brut is int) ||
            (cle == 'devise' && brut is String))) {
      // La somme rendue, a payer ou recue, telle que le serveur l'ecrit.
      valeurs[cle] = brut;
    } else if (evenement == 'paiement_verifie' &&
        ((const <String>{'reste_mineur', 'frais_mineur'}.contains(cle) &&
                brut is int) ||
            (const <String>{'devise', 'date_limite'}.contains(cle) &&
                brut is String))) {
      // Ce qui reste a payer, tel que le serveur l'ecrit.
      valeurs[cle] = brut;
    } else if (evenement == 'litige_clos' &&
        cle == 'frais_mineur' &&
        brut is int) {
      // Des frais de la banque : la phrase dit qu'il y en a, pas combien.
      valeurs[cle] = brut;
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
  'rappel_cours' ||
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
  // La decision sur une candidature, lue par le candidat.
  'retenu_entretien' ||
  'candidature_refusee' ||
  'candidature_en_pause' => TypeNotification.decisionDossier,
  'controle_mission_attribuee' => TypeNotification.mission,
  'controle_mission_non_controlee' => TypeNotification.evenementOperationnel,
  'paiement_a_verifier' ||
  'paiement_verifie' ||
  'paiement_relance' ||
  'acces_suspendu_paiement' ||
  'acces_retabli_paiement' ||
  'paiement_recu' ||
  'remboursement_effectue' ||
  'litige_ouvert' ||
  'litige_clos' ||
  'paiement_echoue' ||
  'remboursement_demande' ||
  'remboursement_echec' ||
  'versement_coordonnees_a_valider' ||
  'versement_coordonnees_validees' ||
  // La paie d'une seance examinee.
  'paie_contestation_deposee' ||
  'paie_cours_retenu' ||
  'paie_examen_decide' ||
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
  'message_candidat_recu' || 'message_recu' => TypeNotification.messageMetier,
  'push_essai' => TypeNotification.messageMetier,
  'annonce_direction' => TypeNotification.annonceDirection,
  'remplacement_personne_en_salle' => TypeNotification.remplacement,
  'signalement_eleve_recu' ||
  'application_souci' => TypeNotification.evenementOperationnel,
  'cahier_en_retard' => TypeNotification.changementSeance,
  'dossier_attribue' ||
  'studio' ||
  'capacites_changees' => TypeNotification.decisionDossier,
  // La phrase se suffit : « Decision sur un dossier » devant elle etait faux, et
  // poussait la date limite hors de la ligne au telephone.
  'contrat_a_signer' => TypeNotification.autre,
  'contact_masque' => TypeNotification.messageMetier,
  'fuite_signalee' => TypeNotification.evenementOperationnel,
  _ => TypeNotification.autre,
};
