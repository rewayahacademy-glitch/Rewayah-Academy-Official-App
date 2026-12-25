import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Une valeur de `app_config`, telle que Configuration > Regles /
/// Fonctionnalites / Conservation des donnees l'editent.
///
/// **Le defaut de plateforme, jamais une exception de profil.** Certaines de
/// ces cles (`session_duration_minutes`, `max_students_per_teacher`...) ont
/// deja une surcharge par profil sous Operations > Regles individuelles
/// (`rule_overrides`, `core/regles/service_regles.dart`). Ce service n'y touche
/// pas : il edite uniquement la valeur qui s'applique quand aucune surcharge
/// n'existe -- deux natures differentes, deux routes canoniques, jamais le meme
/// reglage a deux endroits.
@immutable
class ValeurConfig {
  /// Cree une valeur lue.
  const ValeurConfig({required this.cle, required this.valeur});

  /// Lit une ligne de `app_config`.
  factory ValeurConfig.depuisJson(Map<String, dynamic> json) =>
      ValeurConfig(cle: json['key'] as String, valeur: json['value']);

  /// La cle, telle que la base la connait.
  final String cle;

  /// La valeur brute (`jsonb`) : un entier ou un booleen selon la cle.
  final Object? valeur;

  /// La valeur lue comme un entier. Se replie sur zero -- une cle jamais
  /// seedee ne doit pas faire planter l'ecran, seulement afficher un defaut
  /// visiblement suspect.
  int get versEntier => switch (valeur) {
    final num n => n.toInt(),
    _ => 0,
  };

  /// La valeur lue comme un booleen.
  bool get versBooleen => valeur == true;
}

/// Lecture et ecriture directe de `app_config` (admin uniquement -- RLS
/// `app_config_admin_read`/`app_config_admin_update`, migration `0001`).
///
/// **Jamais par RPC** : contrairement a `video_config` (Classe en ligne, qui
/// n'a pas encore de fonction d'ecriture), `app_config` porte deja les trois
/// policies admin directement sur la table.
abstract interface class ServiceConfiguration {
  /// Les valeurs actuelles des [cles] demandees, dans l'ordre demande.
  Future<List<ValeurConfig>> lire(List<String> cles);

  /// Ecrit une valeur. Le trigger `app_config_history` journalise l'ancienne
  /// valeur automatiquement -- rien a faire ici pour l'historique.
  Future<void> ecrire(String cle, Object valeur);
}

/// L'implementation reelle.
class ServiceConfigurationSupabase implements ServiceConfiguration {
  /// Cree le service.
  const ServiceConfigurationSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<List<ValeurConfig>> lire(List<String> cles) async {
    final List<Map<String, dynamic>> lignes = await _client
        .from('app_config')
        .select()
        .inFilter('key', cles);
    final Map<String, ValeurConfig> parCle = <String, ValeurConfig>{
      for (final Map<String, dynamic> ligne in lignes)
        (ligne['key'] as String): ValeurConfig.depuisJson(ligne),
    };
    // L'ordre demande, jamais celui rendu par postgrest : une cle jamais
    // seedee ne doit pas disparaitre silencieusement de l'ecran.
    return <ValeurConfig>[
      for (final String cle in cles)
        parCle[cle] ?? ValeurConfig(cle: cle, valeur: null),
    ];
  }

  @override
  Future<void> ecrire(String cle, Object valeur) {
    final Map<String, dynamic> ligne = <String, dynamic>{
      'value': valeur,
      'updated_by': _client.auth.currentUser?.id,
    };
    // Un plafond de versement n'a aucune ligne tant que la direction ne l'a pas
    // pose : c'est ce geste-ci qui la cree.
    if (clesPlafondsVersement.contains(cle)) {
      return _client.from('app_config').upsert(<String, dynamic>{
        'key': cle,
        ...ligne,
      });
    }
    return _client.from('app_config').update(ligne).eq('key', cle);
  }
}

/// Le service de configuration employe par l'application.
final Provider<ServiceConfiguration> serviceConfigurationProvider =
    Provider<ServiceConfiguration>(
      (Ref ref) => ServiceConfigurationSupabase(Supabase.instance.client),
    );

/// La cle du reglage « Depassement autorise apres la fin prevue ».
const String cleDepassementSeance = 'grace_after_end_minutes';

/// La duree de la pause par defaut d'une classe d'adultes.
const String clePauseAdultes = 'seance.pause_minutes_adulte';

/// La duree de la pause par defaut d'une classe d'enfants (5 min, 12/10).
const String clePauseEnfants = 'seance.pause_minutes_enfant';

/// Le delai avant de reproposer la pause apres un Non (5 min par defaut).
const String clePauseRappel = 'seance.pause_rappel_minutes';

/// Le cours qui doit rester apres la pause pour qu'elle soit proposee
/// (15 min par defaut).
const String clePauseResteMinimum = 'seance.pause_reste_minimum_minutes';

/// Les quatre reglages de la pause pendant la seance
/// (`20261124100000_pause_proposee.sql`). Un serveur d'avant ce lot ne rend
/// pas les deux derniers : la section n'est alors pas montree.
const List<String> clesPause = <String>[
  clePauseAdultes,
  clePauseEnfants,
  clePauseRappel,
  clePauseResteMinimum,
];

/// Le journal des sorties de l'application est-il allume ?
const String cleSortiesJournalActif = 'salle.sorties.journal_actif';

/// Le delai hors de l'application avant la sortie de la salle, en secondes (30
/// par defaut, de 5 a 600, verifie par le serveur).
const String cleSortiesDelai = 'salle.sorties.delai_secondes';

/// Les deux reglages des sorties de l'application
/// (`20261124200000_journal_sorties.sql`).
const List<String> clesSorties = <String>[
  cleSortiesJournalActif,
  cleSortiesDelai,
];

/// La longueur d'une phrase ecrite a la classe, et leur nombre par seance
/// (`20261226370600_ecrire_a_la_classe.sql`).
const String clePhraseClasseLongueur = 'salle.phrase_classe.max_caracteres';
const String clePhraseClasseNombre = 'salle.phrase_classe.max_par_seance';

/// Les deux reglages d'« Ecrire a la classe ».
const List<String> clesPhraseClasse = <String>[
  clePhraseClasseLongueur,
  clePhraseClasseNombre,
];

/// Le nombre d'eleves pour ouvrir une classe (`0043`, 4 depuis
/// `20261017110800`).
const String cleClassesMinimum = 'groupe.minimum_lancement';

/// Le nombre d'eleves au plus dans une classe d'enfants (`0043`, 5).
const String cleClassesMaxEnfants = 'groupe.capacite_enfant';

/// Le nombre d'eleves au plus dans une classe d'adultes (`0043`, 6).
const String cleClassesMaxAdultes = 'groupe.capacite_adulte';

/// Le nombre d'eleves au plus dans une classe de debutants
/// (`20261017110800`, 4).
const String cleClassesMaxDebutants = 'groupe.capacite_debutant';

/// Les trois maximums d'une classe : le minimum ne depasse aucun d'eux
/// (declencheur `app_config_classes_bornes`,
/// `20261213400000_reglages_classes_bornes.sql`).
const List<String> clesClassesMaximums = <String>[
  cleClassesMaxEnfants,
  cleClassesMaxAdultes,
  cleClassesMaxDebutants,
];

/// Les quatre reglages des classes : des cles qui existaient deja, aucune
/// nouvelle.
const List<String> clesClasses = <String>[
  cleClassesMinimum,
  ...clesClassesMaximums,
];

/// Les cles du domaine Configuration > Regles -- les defauts de plateforme,
/// jamais les surcharges par profil (Operations > Regles individuelles).
const List<String> clesRegles = <String>[
  // `absence_threshold_minutes` n'est plus lu ni montre (aucune fonction du
  // serveur ne le lit) ; la ligne d'app_config reste en base.
  'session_duration_minutes',
  'break_minutes_between_sessions',
  // Le depassement autorise apres la fin prevue d'une seance (la salle reste
  // ouverte, le chrono compte en plus). La cle existe depuis
  // `0033_tc_vues_rpc.sql` ; elle devient reglable par la direction.
  cleDepassementSeance,
  'max_students_per_teacher',
  'matching_horizon_weeks',
  'camera_auto_allow_min_age',
  'child_ui_mode_max_age',
  'max_devices_per_student',
  'max_concurrent_sessions_per_profile',
  // Le nombre maximal de Classes par enseignant : 3 par defaut, de 1 a 80. Un
  // serveur d'avant ce lot ne la rend pas.
  cleClassesParEnseignant,
  // L'enseignant qui n'a pas rejoint la salle (regle A3, migration
  // 20261102500000_remplacement_auto.sql) : trois minutes comptees depuis le
  // debut de la seance, dans cet ordre strict. Un serveur d'avant A3 ne les
  // rend pas.
  ...clesRemplacement,
  // L'alerte a la direction quand personne n'est dans la salle, et la seance
  // creee tard. Un serveur d'avant A3-bis ne les rend pas.
  ...clesRemplacementA3bis,
  // SNT : la seance non tenue, reportee. Un serveur d'avant SNT ne la rend pas.
  cleRemplacementSeanceNonTenue,
  // La regle des fondateurs d'un entretien, reglee ici (V2-a). Un serveur
  // d'avant V1-a ne les rend pas.
  cleEntretiensRegleFondateurs,
  cleEntretiensFondateursMinimum,
  // Le jour de paie, un objet {"jourDebut", "jourFin"}. Un serveur d'avant ce
  // lot ne le rend pas.
  clePaieFenetreVersement,
  // Le plafond d'un montant fixe pour une seance, et la devise de reference
  // pour le dire. Un serveur d'avant ce lot ne rend pas le plafond.
  clePaieSeanceMontantMax,
  cleDeviseReference,
  // Quand un enseignant est paye pour une seance, regle par la direction et lu
  // par la paie au moment ou elle compte la seance (migration 20261218600000).
  // La duree des enfants est la cle existante `session_paid_minimum_minutes`.
  // Un serveur d'avant H13 ne rend pas les trois autres.
  ...clesPaieDurees,
  // Le delai pour contester la paie d'une seance. Un serveur d'avant ne le rend
  // pas.
  clePaieContestationJours,
  // La pause est un reglage, le rappel apres un Non est reglable par la
  // direction.
  ...clesPause,
  // Le delai hors de l'application avant la sortie de la salle, et le journal
  // des sorties (eteint par defaut). Un serveur d'avant le lot ne les rend pas.
  ...clesSorties,
  // « Ecrire a la classe ». Un serveur d'avant le lot ne les rend pas.
  ...clesPhraseClasse,
  // Les reglages de la priere de toute l'academie. Un serveur d'avant ce lot ne
  // les rend pas.
  ...clesPriere,
  // Le minimum pour ouvrir une classe et ses trois maximums, regles par la
  // direction (migration 20261213400000_reglages_classes_bornes.sql pour la
  // garde serveur).
  ...clesClasses,
  // Les mois qu'une famille peut payer en une fois, pour chaque profil
  // (migration 20261220200000). Un serveur d'avant H22 ne le rend pas.
  clePaiementMoisMax,
  // L'offre du cours individuel. Un serveur d'avant ne rend pas tout.
  ...clesIndividuel,
  // Les versements aux enseignants. Un serveur d'avant le lot ne rend aucun
  // interrupteur ; les plafonds manquent tant qu'ils ne sont pas poses.
  ...clesVersementsActifs,
  ...clesPlafondsVersement,
];

/// Les prestataires par lesquels un versement peut se preparer, chacun son
/// interrupteur, eteint au depart (migration 20261226390520). Le fichier Wise du
/// mois n'en depend pas.
const List<String> clesVersementsActifs = <String>[
  'versement.wise_actif',
  'versement.stripe_actif',
  'versement.verto_actif',
  'versement.payoneer_actif',
  'versement.pawapay_actif',
];

/// Le plafond d'un versement et celui d'une journee, en unite mineure de la
/// devise de reference (de 100 a 10000000, verifie par le declencheur
/// `app_config_versements`). Aucune valeur de depart : sans les deux, aucun
/// versement ne se prepare.
const String clePlafondVersement = 'versement.plafond_unitaire_mineur';

/// Le plafond d'une journee.
const String clePlafondVersementsJour = 'versement.plafond_jour_mineur';

/// Les deux plafonds.
const List<String> clesPlafondsVersement = <String>[
  clePlafondVersement,
  clePlafondVersementsJour,
];

/// Les reglages de la priere, `app_config` (cles `priere.*`).
const String clePriereMethode = 'priere.methode_defaut';

/// L'ecole pour l'Asr de l'academie.
const String clePriereEcoleAsr = 'priere.ecole_asr_defaut';

/// La duree de la pause de priere.
const String clePrierePause = 'priere.pause_minutes';

/// La duree de la pause du Maghrib pendant le Ramadan.
const String clePrierePauseRamadan = 'priere.pause_ramadan_maghrib_minutes';

/// Le Ramadan est en cours (pose a la main, en attendant le calendrier).
const String clePriereRamadan = 'priere.ramadan_en_cours';

/// La marge de debut de seance.
const String clePriereMargeDebut = 'priere.debut_marge_minutes';

/// La marge de fin de seance.
const String clePriereMargeFin = 'priere.fin_marge_minutes';

/// L'horizon du recalcul de nuit, en jours.
const String clePriereHorizon = 'priere.horizon_jours';

/// Une priere entree moins de ce temps avant le cours, dont le temps se ferme
/// pendant le cours, porte la pause.
const String clePriereMargeAvant = 'priere.marge_avant_cours_minutes';

/// Le debut de cette pause, apres le debut du cours.
const String clePriereDelaiFermeture = 'priere.delai_fermeture_minutes';

/// La methode usuelle du pays du lieu s'applique.
const String clePriereMethodeSelonPays = 'priere.methode_selon_pays';

/// Toutes les cles de la priere de l'academie.
const List<String> clesPriere = <String>[
  clePriereMethode,
  clePriereEcoleAsr,
  clePrierePause,
  clePrierePauseRamadan,
  clePriereRamadan,
  clePriereMargeDebut,
  clePriereMargeFin,
  clePriereHorizon,
  clePriereMargeAvant,
  clePriereDelaiFermeture,
  clePriereMethodeSelonPays,
];

/// La fenetre du jour de paie, du jour `jourDebut` au jour `jourFin` du mois
/// suivant (defaut du 1er au 10 ; 1 <= debut <= fin <= 28, verifie par le
/// declencheur `app_config_paie_fenetre_versement`).
const String clePaieFenetreVersement = 'paie.fenetre_versement';

/// Le plafond d'un montant fixe a la main pour une seance dont la paie attend
/// la direction, en unite mineure (entier de 100 a 100000, verifie par le
/// declencheur `app_config_paie_seance_montant_max`). Lu par
/// `paie_seance_fixer_montant` et `decider_tresorerie_montant`.
const String clePaieSeanceMontantMax = 'paie.seance_montant_max_mineur';

/// La presence de l'enseignant qui donne droit a la seance entiere, classes
/// d'enfants, en minutes (cle existante, 45 au depart ; de 1 a 240, verifie par
/// le declencheur `app_config_paie_reglages_h13`).
const String clePaieDureeEnfants = 'session_paid_minimum_minutes';

/// La meme duree pour les classes d'adultes (70 au depart).
const String clePaieDureeAdultes = 'paie.duree_due_adulte_minutes';

/// La presence minimale d'un eleve pour compter present (10 au depart ; de 1 a
/// 120).
const String clePaiePresenceEleve = 'paie.presence_eleve_minutes';

/// La presence de l'enseignant attendu qui fait compter une seance ou aucun
/// eleve n'est venu (15 au depart ; de 1 a 120).
const String clePaieClasseVide = 'paie.classe_vide_minutes';

/// Les quatre reglages de la paie d'une seance, dans l'ordre de l'ecran, avec
/// les bornes du declencheur serveur (`private.h13_bornes_reglage`).
const List<({String cle, int min, int max})> reglagesPaieDurees =
    <({String cle, int min, int max})>[
      (cle: clePaieDureeEnfants, min: 1, max: 240),
      (cle: clePaieDureeAdultes, min: 1, max: 240),
      (cle: clePaiePresenceEleve, min: 1, max: 120),
      (cle: clePaieClasseVide, min: 1, max: 120),
    ];

/// Les cles des quatre reglages de la paie d'une seance.
const List<String> clesPaieDurees = <String>[
  clePaieDureeEnfants,
  clePaieDureeAdultes,
  clePaiePresenceEleve,
  clePaieClasseVide,
];

/// Le nombre de jours, apres la fin du mois de paie d'une seance, pendant
/// lesquels l'enseignant peut contester sa paie.
const String clePaieContestationJours = 'paie.contestation_jours';

/// Les bornes du delai de contestation (declencheur serveur).
const ({int min, int max}) bornesPaieContestationJours = (min: 1, max: 365);

/// H22 (directeur, 18/12/2026 : « Pour chaque personne, par defaut, il ne
/// peut payer qu'un seul mois [...] Ca doit etre activable pour plusieurs mois
/// dans les reglages de l'admin ») : le nombre de mois qu'un profil peut payer
/// en une fois, ce qui est du compris (1 par defaut ; de 1 a 12, verifie par
/// le declencheur `app_config_paie_reglages_h13`, migration 20261220200000).
/// Le serveur le lit au moment de proposer et d'accepter un paiement.
const String clePaiementMoisMax = 'paiement.mois_max';

/// Le prix par mois, hors taxes, propose pour le cours individuel d'un enfant, en
/// unite mineure (de 1000 a 100000, verifie par le declencheur
/// `app_config_individuel`).
const String cleIndividuelPrix = 'individuel.prix_mensuel_mineur';

/// Le meme prix pour un adulte (migration 20261226260000).
const String cleIndividuelPrixAdulte = 'individuel.prix_mensuel_adulte_mineur';

/// Les seances par semaine d'un nouveau cours individuel.
const String cleIndividuelSeances = 'individuel.seances_par_semaine';

/// La duree d'une seance d'un nouveau cours individuel, en minutes.
const String cleIndividuelDuree = 'individuel.duree_minutes';

/// Les reglages du cours individuel, `app_config`.
const List<String> clesIndividuel = <String>[
  cleIndividuelPrix,
  cleIndividuelPrixAdulte,
  cleIndividuelSeances,
  cleIndividuelDuree,
];

/// Les bornes des seances par semaine (declencheur serveur).
const ({int min, int max}) bornesIndividuelSeances = (min: 1, max: 7);

/// Les bornes de la duree : 45 minutes au plus (directeur, 23/12/2026 : « C'est
/// 3 séances de 45 minutes max »), gardees par le declencheur serveur.
const ({int min, int max}) bornesIndividuelDuree = (min: 15, max: 45);

/// Les bornes du reglage des mois payables en une fois (declencheur serveur).
const ({int min, int max}) bornesPaiementMoisMax = (min: 1, max: 12);

/// La devise de reference de l'academie (`app_config`), pour dire un montant
/// de reglage en unite de la devise.
const String cleDeviseReference = 'devise_reference';

/// Les deux jours du jour de paie, lus dans [valeur] ; nul si la valeur n'a
/// pas cette forme.
({int debut, int fin})? fenetreVersementDe(Object? valeur) => switch (valeur) {
  {'jourDebut': final num debut, 'jourFin': final num fin} => (
    debut: debut.toInt(),
    fin: fin.toInt(),
  ),
  _ => null,
};

/// La regle des fondateurs d'un entretien est-elle active (vrai par defaut) ?
const String cleEntretiensRegleFondateurs =
    'entretiens.regle_fondateurs_active';

/// Le nombre minimum de fondateurs parmi les participants d'un entretien (2 par
/// defaut, de 1 a 99).
const String cleEntretiensFondateursMinimum = 'entretiens.fondateurs_minimum';

/// La cle du reglage « Classes au plus par enseignant ».
const String cleClassesParEnseignant = 'enseignant.classes_max';

/// L'enseignant est prevenu qu'il va perdre la seance (3 par defaut).
const String cleRemplacementAvertissement =
    'remplacement.avertissement_minutes';

/// L'enseignant est note absent et perd la seance du jour (8 par defaut).
const String cleRemplacementPerteAcces = 'remplacement.perte_acces_minutes';

/// L'objectif, le remplacant est dans la salle (11 par defaut).
const String cleRemplacementObjectif = 'remplacement.debut_remplacant_minutes';

/// Les trois reglages A3, dans l'ordre que le serveur exige :
/// avertissement < perte de la seance < objectif.
const List<String> clesRemplacement = <String>[
  cleRemplacementAvertissement,
  cleRemplacementPerteAcces,
  cleRemplacementObjectif,
];

/// La direction recoit un e-mail si ni l'enseignant ni un remplacant n'a
/// rejoint la salle a ce delai.
const String cleRemplacementAlerteDirection =
    'remplacement.alerte_direction_minutes';

/// Une seance creee moins de ce delai avant son debut ne declenche ni absence
/// ni prise automatique.
const String cleRemplacementSeanceTardive =
    'remplacement.seance_tardive_minutes';

/// Les deux reglages A3-bis, sans ordre impose entre eux.
const List<String> clesRemplacementA3bis = <String>[
  cleRemplacementAlerteDirection,
  cleRemplacementSeanceTardive,
];

/// SNT : a ce delai depuis le debut, si aucun enseignant n'a rejoint la salle,
/// la seance n'est pas tenue : elle est reportee et la direction fixe la
/// nouvelle date. Le serveur exige qu'il vienne apres
/// [cleRemplacementObjectif].
const String cleRemplacementSeanceNonTenue =
    'remplacement.seance_non_tenue_minutes';

/// Les cles du domaine Configuration > Fonctionnalites.
const List<String> clesFonctionnalites = <String>[
  'allow_multi_participant_sessions',
  'max_participants_per_session',
  // GE V1-S-PLACEMENT : photo obligatoire pour placer un enfant (vrai par
  // defaut, seme par la migration).
  'placement.photo_enfant_obligatoire',
];

/// Les defauts d'Academie de l'observation par les tuteurs.
///
/// **Aucun ecran de Configuration ne les edite aujourd'hui**, et cette liste ne
/// les y inscrit pas : elle sert a les LIRE, pour qu'un groupe personnalise
/// puisse afficher honnetement ce dont il herite. Le reglage par groupe, lui,
/// passe par `definir_politique_observation_groupe` depuis Operations >
/// Groupes -- deux natures differentes, jamais le meme reglage a deux endroits.
const List<String> clesObservation = <String>[
  'observation.policy_version',
  'observation.max_visits_per_session',
  'observation.max_total_seconds',
  'observation.max_seconds_per_visit',
];

/// L'effacement de nuit des fichiers dont la duree est passee est-il allume ?
const String cleEffacementActif = 'conservation.effacement_actif';

/// Ce que l'effacement a devant lui (`effacement_etat`,
/// `20261226200000_effacement_pieces_identite.sql`).
typedef EtatEffacement = ({int dus, int attenteTropLongue});

/// L'etat de l'effacement ; `null` : serveur d'avant ce lot, la ligne n'est pas
/// montree.
final FutureProvider<EtatEffacement?> etatEffacementProvider =
    FutureProvider<EtatEffacement?>((Ref ref) async {
      try {
        final Map<String, dynamic> lu = await Supabase.instance.client
            .rpc<Map<String, dynamic>>('effacement_etat');
        return (
          dus: (lu['aEffacer'] as num).toInt(),
          attenteTropLongue: (lu['enAttenteTropLongue'] as num).toInt(),
        );
      } on PostgrestException catch (e) {
        if (e.code == 'PGRST202') return null;
        rethrow;
      }
    });

/// Les cles du domaine Configuration > Conservation des donnees.
const List<String> clesConservationDonnees = <String>[
  'recording_retention_days',
  'kyc_retention_days',
  cleEffacementActif,
  'compte.suppression_delai_jours',
];

/// Les valeurs de Configuration > Regles.
final FutureProvider<List<ValeurConfig>> valeursReglesProvider =
    FutureProvider<List<ValeurConfig>>(
      (Ref ref) => ref.watch(serviceConfigurationProvider).lire(clesRegles),
    );

/// Les valeurs de Configuration > Fonctionnalites.
final FutureProvider<List<ValeurConfig>> valeursFonctionnalitesProvider =
    FutureProvider<List<ValeurConfig>>(
      (Ref ref) =>
          ref.watch(serviceConfigurationProvider).lire(clesFonctionnalites),
    );

/// Les valeurs de Configuration > Conservation des donnees.
final FutureProvider<List<ValeurConfig>> valeursConservationDonneesProvider =
    FutureProvider<List<ValeurConfig>>(
      (Ref ref) =>
          ref.watch(serviceConfigurationProvider).lire(clesConservationDonnees),
    );
