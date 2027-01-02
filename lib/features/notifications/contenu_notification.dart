// Le texte de chaque notification : une phrase du vocabulaire de l'academie, en
// francais et en arabe (slang), choisie d'apres l'evenement et, pour les
// evenements des classes, d'apres la portee que le serveur a posee (« soi » :
// l'eleve lui-meme ; « foyer » : le tuteur ; « classe » : l'enseignante) et
// l'heure locale de la seance (`debut_local`). Les identifiants restent caches.
// Un evenement inconnu (version du serveur plus recente que celle de
// l'application) a un titre de repli lisible : la page ne plante jamais.

import '../../core/calendrier/libelles_calendrier.dart'
    show jourEnMots, moisDepuisCle, periodeAbsence;
import '../../core/calendrier/port_calendrier.dart' show jourDepuisSql;
import '../../core/capacites/notifications_supabase.dart';
import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/finance/situation_paiement.dart';
import '../../core/gestion_eleves/port_demandes_creneaux.dart' show JourHeure;
import '../../core/i18n/dates_appareil.dart' show jourDansLaPhrase;
import '../../core/i18n/elision.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/seance_annulee/motif_annulation.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../admin_demandes_creneaux/libelles_demandes_creneaux.dart'
    show creneauEnMots;
import '../carte_membre/textes_carte.dart' show dateCarte;
import '../foyer/phrase_situation.dart';
import '../suivi_foyer/filtres_historique.dart'
    show dateLongueHistorique, heureMinute;

/// L'heure locale d'une seance telle que le serveur la rend, en toutes lettres
/// ; `null` quand elle manque ou ne se lit pas. Suivie de « a La Mecque » quand
/// le serveur dit que c'est l'heure de La Mecque, faute de fuseau enregistre
/// (`heure_mecque`, migration 20261220700000).
String? quandDepuis(Map<String, dynamic> params) {
  final dynamic brut = params['debut_local'];
  if (brut is! String) return null;
  final DateTime? instant = DateTime.tryParse(brut);
  if (instant == null || instant.isUtc) return null;
  final String date = dateLongueHistorique(instant);
  final String heure = heureMinute(instant);
  return params['heure_mecque'] == true
      ? t.notifications.quandMecque(date: date, heure: heure)
      : t.notifications.quand(date: date, heure: heure);
}

/// L'annonce d'un changement d'heure (notification `creneau_change` de motif
/// `changement_heure`, posee par la tache quotidienne de la base) : « A partir
/// du dimanche 28 mars 2027, votre cours du mercredi passe de 19:00 a 20:00. »
/// `null` quand la notification n'est pas une annonce ou ne se lit pas : la
/// phrase generale s'applique alors.
String? changementHeureDepuis(Map<String, dynamic> params, String portee) {
  if (params['motif'] != 'changement_heure') return null;
  final dynamic brut = params['changements'];
  final dynamic jourBrut = params['date_changement'];
  if (brut is! List<dynamic> || brut.isEmpty || jourBrut is! String) {
    return null;
  }
  final DateTime? jour = DateTime.tryParse(jourBrut);
  if (jour == null) return null;
  final evenements = t.notifications.evenements;
  final bool foyer = portee == 'foyer';
  // Le jour d'arrivee : celui d'avant quand l'annonce ne le donne pas (ancienne
  // annonce). Quand le jour change aussi, on dit les deux.
  final List<({String jourAvant, String jourApres, String avant, String apres})>
  lignes =
      <({String jourAvant, String jourApres, String avant, String apres})>[];
  for (final dynamic c in brut) {
    if (c is! Map<String, dynamic>) return null;
    final dynamic j = c['jour_avant'];
    final dynamic ja = c['jour_apres'] ?? j;
    final dynamic avant = c['avant'];
    final dynamic apres = c['apres'];
    if (j is! int ||
        j < 1 ||
        j > 7 ||
        ja is! int ||
        ja < 1 ||
        ja > 7 ||
        avant is! String ||
        apres is! String) {
      return null;
    }
    lignes.add((
      jourAvant: jourDansLaPhrase(j),
      jourApres: jourDansLaPhrase(ja),
      avant: avant,
      apres: apres,
    ));
  }
  final String date = dateLongueHistorique(jour);
  final String annonce;
  if (lignes.length == 1) {
    final l = lignes.single;
    final String cours = foyer
        ? evenements.changementHeureCoursUnFoyer
        : evenements.changementHeureCoursUn;
    annonce = l.jourAvant == l.jourApres
        ? evenements.changementHeureUn(
            date: date,
            cours: cours,
            jour: l.jourAvant,
            avant: l.avant,
            apres: l.apres,
          )
        : evenements.changementHeureUnJour(
            date: date,
            cours: cours,
            jourAvant: l.jourAvant,
            avant: l.avant,
            jourApres: l.jourApres,
            apres: l.apres,
          );
  } else {
    annonce = evenements.changementHeurePlusieurs(
      date: date,
      cours: foyer
          ? evenements.changementHeureCoursPlusieursFoyer
          : evenements.changementHeureCoursPlusieurs,
      liste: lignes
          .map(
            (l) => l.jourAvant == l.jourApres
                ? evenements.changementHeureLigne(
                    jour: l.jourAvant,
                    avant: l.avant,
                    apres: l.apres,
                  )
                : evenements.changementHeureLigneJour(
                    jourAvant: l.jourAvant,
                    avant: l.avant,
                    jourApres: l.jourApres,
                    apres: l.apres,
                  ),
          )
          .join(' ; '),
    );
  }
  // La phrase sur La Mecque n'est vraie que si la classe y est.
  return params['academie'] == true
      ? '$annonce ${evenements.changementHeureMecque}'
      : annonce;
}

/// L'avis donne a la direction quand la tache de nuit refuse de convertir une
/// classe a l'heure de La Mecque : la classe et la cause, en mots simples ;
/// `null` quand la notification n'en est pas un.
String? conversionRefuseeDepuis(Map<String, dynamic> params) {
  if (params['motif'] != 'conversion_refusee') return null;
  final dynamic classe = params['classe'];
  // La cause est fermee (`proche`, `demi_heure`, `autre`) : le serveur n'envoie
  // jamais le texte de l'erreur SQL.
  final String cause = '${params['cause'] ?? ''}';
  final evenements = t.notifications.evenements;
  return evenements.conversionRefusee(
    classe: classe is String && classe.isNotEmpty ? classe : '-',
    raison: switch (cause) {
      'proche' => evenements.conversionRefuseeProche,
      'demi_heure' => evenements.conversionRefuseeDemiHeure,
      _ => evenements.conversionRefuseeAutre,
    },
  );
}

/// La phrase d'un evenement d'argent dans la version des magasins ; `null` :
/// l'evenement n'en est pas un.
String? _titreSansArgent(String evenement, {required bool gestion}) {
  final n = t.magasin.notification;
  return switch (evenement) {
    'acces_suspendu_paiement' => gestion ? n.direction : n.pause,
    'acces_retabli_paiement' => gestion ? n.direction : n.retabli,
    'paiement_a_verifier' ||
    'paiement_verifie' ||
    'paiement_relance' ||
    'paiement_recu' ||
    'paiement_echoue' ||
    'remboursement_effectue' ||
    'remboursement_demande' ||
    'remboursement_echec' ||
    'litige_ouvert' ||
    'litige_clos' => gestion ? n.direction : n.courriel,
    _ => null,
  };
}

/// Un paiement a verifier, dit a l'equipe. La comptabilite n'ouvre pas le
/// dossier d'un eleve : sa phrase ne l'y envoie pas.
String _souciVerification(Map<String, dynamic> params) {
  final s = t.alertesServeur.notifications.souciVerification;
  final bool comptable = params['portee'] == 'comptable';
  return switch (params['sujet']) {
    'paiement_rendu_peut_etre_compte' =>
      comptable ? s.renduPeutEtreCompteComptable : s.renduPeutEtreCompte,
    'paiement_peut_etre_compte_deux_fois' =>
      comptable ? s.deuxFoisComptable : s.deuxFois,
    'contestation_sans_reponse' =>
      comptable
          ? s.contestationSansReponseComptable
          : s.contestationSansReponse,
    _ => comptable ? s.aVerifierComptable : s.aVerifier,
  };
}

/// Résout uniquement des libellés traduits; les paramètres SQL restent cachés.
NotificationContenu contenuNotificationPour(
  String evenement,
  Map<String, dynamic> params,
) {
  final evenements = t.notifications.evenements;
  final String portee = params['portee'] is String
      ? params['portee'] as String
      : '';
  final String? quand = quandDepuis(params);
  // Le comptable lit la finance comme la direction.
  final bool gestion = portee == 'direction' || portee == 'comptable';
  final push1 = t.push1.evenements;

  /// Une phrase par portee, la phrase generale sinon.
  String selonPortee({
    required String soi,
    required String foyer,
    required String classe,
    required String sinon,
  }) => switch (portee) {
    'soi' => soi,
    'foyer' => foyer,
    'classe' => classe,
    _ => sinon,
  };

  // La version des magasins dit qu'un message est parti, jamais ce qu'il faut
  // payer.
  if (VersionMagasin.active) {
    final String? neutre = _titreSansArgent(evenement, gestion: gestion);
    if (neutre != null) return NotificationContenu(titre: neutre);
  }

  // Un cours individuel ne se dit jamais « classe ».
  if (params['format'] == 'individuel') {
    final NotificationContenu? seul = _coursIndividuel(
      evenement,
      params,
      portee,
    );
    if (seul != null) return seul;
  }

  // L'annonce de la direction, son titre et son debut tels que la direction les
  // a ecrits.
  if (evenement == 'annonce_direction') {
    final String titreAnnonce = '${params['titre'] ?? ''}'.trim();
    final String extrait = '${params['extrait'] ?? ''}'.trim();
    return NotificationContenu(
      titre: titreAnnonce.isEmpty
          ? evenements.annonceDirection
          : evenements.annonceDirectionTitre(titre: titreAnnonce),
      texte: extrait.isEmpty ? null : extrait,
    );
  }
  final String titre = switch (evenement) {
    'demande_recue' => evenements.demandeRecue,
    'demande_presentation' => evenements.demandePresentation,
    // L'accueil dans l'equipe, a l'activation du compte.
    'bienvenue_equipe' => evenements.bienvenueEquipe,
    // NOTIF-RETENU : l'admission en salle 2. H4-BIS (directeur, 18/12/2026 :
    // aucun entretien n'est promis) : la portee posee a l'admission dit si un moment
    // d'entretien etait ouvert ; sans portee (avis d'avant), la phrase vraie
    // dans les deux cas.
    'retenu_entretien' => switch (portee) {
      'sans_moment' => evenements.retenuEntretienSansMoment,
      'moment_ouvert' => evenements.retenuEntretienMomentOuvert,
      _ => evenements.retenuEntretien,
    },
    // Le refus et la pause d'une candidature ; la phrase du modele se lit dans
    // le Dossier.
    'candidature_refusee' => evenements.candidatureRefusee,
    'candidature_en_pause' => evenements.candidatureEnPause,
    // L'essai demande par la personne elle-meme.
    'push_essai' => evenements.pushEssai,
    // La reponse de la direction a une demande de pause. Le prenom n'est donne
    // que pour un enfant (le tuteur est destinataire) ; sans prenom, c'est
    // l'adulte lui-meme.
    'pause_repondue' => _pauseRepondue(params),
    // La fermeture de l'academie, par classe.
    'fermeture_annoncee' => _fermeture(params, levee: false),
    'fermeture_levee' => _fermeture(params, levee: true),
    'fermeture_conflit' => _fermetureConflit(params),
    // Le prenom de l'eleve, jamais le message lui-meme.
    'message_academie_eleve' => switch ((
      portee,
      '${params['prenom'] ?? ''}'.trim(),
    )) {
      ('soi', _) => t.d1ter.notifications.messageSoi,
      (_, final String prenom) when prenom.isNotEmpty =>
        t.d1ter.notifications.messageEnfant(prenom: prenom),
      _ => t.d1ter.notifications.message,
    },
    'classe_validee' when params['format'] == 'individuel' =>
      evenements.coursIndividuelPret,
    'classe_validee' => evenements.classeValidee,
    'enseignant_affecte' => selonPortee(
      soi: evenements.enseignantAffecteSoi,
      foyer: evenements.enseignantAffecte,
      classe: evenements.enseignantAffecteClasse,
      sinon: evenements.enseignantAffecte,
    ),
    // Tout est pret pour le premier cours. Le tuteur lit le prenom de l'enfant
    // ; l'eleve adulte, sa propre phrase.
    'tout_est_pret' => switch ((
      portee,
      '${params['eleve_prenom'] ?? ''}'.trim(),
    )) {
      ('soi', _) when params['format'] == 'individuel' =>
        evenements.toutEstPretSoiIndividuel,
      ('soi', _) => evenements.toutEstPretSoi,
      (_, final String prenom) when prenom.isNotEmpty =>
        evenements.toutEstPretPour(prenom: prenom),
      _ => evenements.toutEstPret,
    },
    'demande_close' => evenements.demandeClose,
    // La proposition dit le jour et l'heure de la seance chez l'enseignant.
    'remplacement_propose' =>
      quand == null
          ? evenements.remplacementPropose
          : evenements.remplacementProposeQuand(quand: quand),
    // Le remplacant retenu lit que la seance lui est confiee, avec le jour et
    // l'heure ; « maintenant » (seance commencee) sans date. L'equipe garde sa
    // phrase.
    'remplacement_pris' => switch (portee) {
      // Le titulaire a qui la direction rend son propre cours.
      'remplacant_maintenant' when params['rendu'] == true =>
        evenements.remplacementRendu,
      'remplacant_maintenant' => evenements.remplacementConfieMaintenant,
      // A celui qui tenait le cours : qui le tient, et que la classe reste la
      // sienne s'il en est l'enseignant.
      'remplace' => <String>[
        params['tenu_par'] == 'direction'
            ? t.coursDirect.avis.confieDirection
            : switch ('${params['nom'] ?? ''}'.trim()) {
                '' => t.coursDirect.avis.confieAutre,
                final String nom => t.coursDirect.avis.confieA(nom: nom),
              },
        if (params['titulaire'] == true) t.coursDirect.salle.resteLaVotre,
      ].join(' '),
      'remplacant' =>
        quand == null
            ? evenements.remplacementConfie
            : evenements.remplacementConfieQuand(quand: quand),
      _ =>
        quand == null
            ? evenements.remplacementPris
            : evenements.remplacementPrisQuand(quand: quand),
    },
    'controle_mission_attribuee' => evenements.controleMissionAttribuee,
    'controle_mission_non_controlee' => evenements.controleMissionNonControlee,
    'classe_changee' =>
      _classeChangeeHoraire(params, portee) ?? evenements.classeChangee,
    'paiement_relance' =>
      params['premier'] == true
          ? textePremierPaiement(params)
          : evenements.paiementRelance,
    'acces_suspendu_paiement' => switch (params['cause']) {
      'remboursement' => evenements.accesSuspenduRemboursement,
      'litige' => evenements.accesSuspenduLitige,
      _ => evenements.accesSuspenduPaiement,
    },
    'acces_retabli_paiement' => evenements.accesRetabliPaiement,
    'paiement_a_verifier' => evenements.paiementAVerifier,
    // L'avis ne dit « rien a payer » que si le serveur l'a dit.
    'paiement_verifie' => evenements.paiementVerifie(
      situation: phraseSituation(
        SituationPaiement.depuisJson(
          params,
          cleReste: 'reste_mineur',
          cleDevise: 'devise',
        ),
      ),
    ),
    'paiement_recu' =>
      gestion ? _paiementRecuDirection(params) : evenements.paiementRecu,
    // FN-115b : la famille et la direction ne lisent pas la meme phrase.
    'remboursement_effectue' =>
      gestion
          ? evenements.remboursementEffectueDirection
          : evenements.remboursementEffectue,
    // Un paiement a verifier : l'avis n'en dit pas la somme.
    'litige_ouvert' when params['a_verifier'] == true => switch (portee) {
      'direction' => evenements.litigeOuvertAVerifierDirection,
      'comptable' => evenements.litigeOuvertDirection,
      _ => evenements.litigeOuvertAVerifier,
    },
    'litige_clos' when params['a_verifier'] == true => switch (portee) {
      'direction' => evenements.litigeClosAVerifierDirection,
      'comptable' => evenements.litigeClosDirection,
      _ when params['issue'] == 'gagne' => evenements.litigeClosGagne,
      _ => switch (params['frais_mineur']) {
        final int f when f > 0 => evenements.litigeClosAVerifierFrais,
        _ => evenements.litigeClosAVerifier,
      },
    },
    'litige_ouvert' =>
      gestion ? evenements.litigeOuvertDirection : evenements.litigeOuvert,
    'litige_clos' =>
      gestion
          ? evenements.litigeClosDirection
          : params['issue'] == 'gagne'
          ? evenements.litigeClosGagne
          : evenements.litigeClosPerdu,
    'classe_creee' => selonPortee(
      soi: evenements.classeCreeeSoi,
      foyer: evenements.classeCreeeFoyer,
      classe: evenements.classeCreeeClasse,
      sinon: evenements.classeCreee,
    ),
    'enseignant_change' => selonPortee(
      soi: evenements.enseignantChange,
      foyer: evenements.enseignantChange,
      classe: evenements.enseignantChangeClasse,
      sinon: evenements.enseignantChange,
    ),
    'eleve_inscrit' => selonPortee(
      soi: evenements.eleveInscritSoi,
      foyer: evenements.eleveInscritFoyer,
      classe: evenements.eleveInscritClasse,
      sinon: evenements.eleveInscrit,
    ),
    'eleve_retire' => selonPortee(
      soi: evenements.eleveRetireSoi,
      foyer: evenements.eleveRetireFoyer,
      classe: evenements.eleveRetireClasse,
      sinon: evenements.eleveRetire,
    ),
    // L'annonce du changement d'heure du pays de la personne dit l'heure exacte
    // avant et apres ; un autre changement de creneau garde la phrase generale.
    'creneau_change' =>
      conversionRefuseeDepuis(params) ??
          changementHeureDepuis(params, portee) ??
          evenements.creneauChange,
    'seance_annulee' =>
      quand == null
          ? evenements.seanceAnnulee
          : evenements.seanceAnnuleeQuand(quand: quand),
    'seance_deplacee' =>
      quand == null
          ? evenements.seanceDeplacee
          : evenements.seanceDeplaceeQuand(quand: quand),
    // SNT : aucun enseignant n'a rejoint la salle a temps.
    'seance_reportee' =>
      quand == null
          ? t.snt.notifications.seanceReportee
          : t.snt.notifications.seanceReporteeQuand(quand: quand),
    // La nouvelle date d'une seance reportee est fixee (famille, eleve,
    // enseignant). Tant que personne ne l'a fixee a temps, l'enseignant de la
    // classe et la direction sont relances ; la famille ne l'est jamais.
    'seance_reportee_fixee' =>
      quand == null
          ? t.h18.notifications.fixee
          : t.h18.notifications.fixeeQuand(quand: quand),
    'seance_reportee_sans_date' => switch ((
      portee,
      '${params['classe'] ?? ''}'.trim(),
    )) {
      ('classe', '') => t.h18.notifications.sansDateEnseignant,
      ('classe', final String classe) =>
        t.h18.notifications.sansDateEnseignantClasse(classe: classe),
      (_, '') => t.h18.notifications.sansDate,
      (_, final String classe) => t.h18.notifications.sansDateClasse(
        classe: classe,
      ),
    },
    'enseignante_absente' =>
      quand == null
          ? evenements.enseignanteAbsente
          : evenements.enseignanteAbsenteQuand(quand: quand),
    // Le titulaire n'est pas entre dans la salle. Il ne perd la seance que si
    // un enseignant s'est propose.
    'remplacement_avertissement' => switch (int.tryParse(
      '${params['minutes'] ?? ''}',
    )) {
      final int minutes => t.a3bis.notifications.avertissementMinutes(
        minutes: minutes,
      ),
      null => t.a3bis.notifications.avertissement,
    },
    'remplacement_pre_alerte' => evenements.remplacementPreAlerte,
    'remplacement_inutile' => evenements.remplacementInutile,
    // Le tuteur, hors de la salle, recoit aussi ces deux avis ; « restez dans
    // la salle » ne s'adresse qu'a celui qui y est.
    'titulaire_en_retard' => switch (portee) {
      'direction' => evenements.titulaireEnRetardDirection,
      'foyer' => t.h18.notifications.titulaireEnRetardFoyer,
      _ => evenements.titulaireEnRetard,
    },
    'remplacant_arrive' =>
      params['tenu_par'] == 'direction'
          ? t.coursDirect.avis.arriveDirection
          : portee == 'foyer'
          ? t.h18.notifications.remplacantArriveFoyer
          : evenements.remplacantArrive,
    // Le guide de l'enseignant prime (parties 6 et 10).
    'assiduite_avertissement' => _assiduiteAvertissement(params),
    // La meme alerte quand l'enseignant n'est pas revenu a la date annoncee
    // (motif « non_retour »).
    'assiduite_classe_a_retirer' when params['motif'] == 'non_retour' =>
      _guidePrimeDirection(
        params,
        sansNom: t.absencePeriode.notifications.nonRetour,
        avecNom: (String enseignant, String classe) => t
            .absencePeriode
            .notifications
            .nonRetourNom(enseignant: enseignant, classe: classe),
      ),
    'assiduite_classe_a_retirer' => _guidePrimeDirection(
      params,
      sansNom: t.guidePrime.notifications.classeARetirer,
      avecNom: (String enseignant, String classe) => t.guidePrime.notifications
          .classeARetirerNom(enseignant: enseignant, classe: classe),
    ),
    'absence_periode' => _absencePeriode(params),
    'rappel_cours' => _rappelCours(params, portee),
    'eleve_absent_annonce' when portee == 'foyer' || portee == 'soi' =>
      _absenceFamille(params, soi: portee == 'soi'),
    'eleve_absent_annonce' => _eleveAbsent(params),
    'enseignant_sorti_salle' => _guidePrimeDirection(
      params,
      sansNom: t.guidePrime.notifications.enseignantSorti,
      avecNom: (String enseignant, String classe) => t.guidePrime.notifications
          .enseignantSortiNom(enseignant: enseignant, classe: classe),
    ),
    // A la direction, poses par le serveur.
    'paie_versement_manquant' => _versementManquant(params),
    // La paie d'une seance examinee. La classe et le nom de l'enseignant quand
    // le serveur les a ecrits ; jamais la phrase ni la note, ni un montant (le
    // detail est dans la page de destination).
    'paie_contestation_deposee' => _contestationDeposee(params),
    'paie_cours_retenu' => switch (_texteParam(params, 'classe')) {
      final String classe => t.paieExamen.notifications.retenue(classe: classe),
      null => t.paieExamen.notifications.retenueSansClasse,
    },
    'paie_examen_decide' => switch (_texteParam(params, 'classe')) {
      final String classe => t.paieExamen.notifications.decide(classe: classe),
      null => t.paieExamen.notifications.decideSansClasse,
    },
    // A la direction, une somme a manque a un remboursement. Ni nom ni montant
    // : la ligne se lit dans Finance.
    'somme_a_remettre' => t.admin.finance.seancesPaie.manque.notification,
    'remboursement_du' =>
      params['motif'] == 'delai_depasse'
          ? t.alertesServeur.notifications.remboursementDuDelai
          : t.alertesServeur.notifications.remboursementDu,
    'application_souci' => switch (params['sujet']) {
      'taches' => t.alertesServeur.notifications.souciTaches,
      'courriels' => t.alertesServeur.notifications.souciCourriels(
        nombre: '${params['nombre'] ?? ''}',
      ),
      'paiements' => t.alertesServeur.notifications.souciPaiements,
      'paiement_a_verifier' ||
      'paiement_rendu_peut_etre_compte' ||
      'paiement_peut_etre_compte_deux_fois' ||
      'contestation_sans_reponse' => _souciVerification(params),
      'notifications' => t.alertesServeur.notifications.souciNotifications(
        nombre: '${params['nombre'] ?? ''}',
      ),
      'visio' => t.alertesServeur.notifications.souciVisio(
        nombre: '${params['nombre'] ?? ''}',
      ),
      _ => t.alertesServeur.notifications.souci,
    },
    'classe_supprimee' => selonPortee(
      soi: evenements.classeSupprimeeSoi,
      foyer: evenements.classeSupprimeeFoyer,
      classe: evenements.classeSupprimeeClasse,
      sinon: evenements.classeSupprimee,
    ),
    // L'avis de fin de seance, application seulement.
    'seance_terminee' => texteSeanceTerminee(params, portee, quand),
    // L'entretien d'une candidature. Le candidat ne lit jamais un avis ni un
    // compte rendu.
    'entretien_reserve' ||
    'entretien_rappel' ||
    'entretien_tenu' ||
    'entretien_a_replanifier' => texteEntretien(
      evenement,
      params,
      portee,
      quand,
    ),
    // A ceux qui menaient l'entretien, jamais au candidat. La cause seule, ni
    // nom ni motif.
    'entretien_annule' => switch (params['cause']) {
      'refus' => t.recrutement.entretien.notifications.annuleRefus,
      'retrait' => t.recrutement.entretien.notifications.annuleRetrait,
      'pause' => t.recrutement.entretien.notifications.annulePause,
      _ => t.recrutement.entretien.notifications.annule,
    },
    // Ce qui attend un geste, par role. Aucun nom, aucun montant, aucun motif :
    // le detail est dans la page de destination.
    'admission_recue' => push1.admissionRecue,
    'candidature_enseignant_a_examiner' => push1.candidatureEnseignant,
    'demande_horaire_recue' => push1.demandeHoraireRecue,
    // CY-S1 : les demandes de creneaux. Aucun nom d'eleve cote direction : le
    // detail est dans la page de destination.
    'creneaux_nouvelles_demandes' ||
    'creneaux_classe_peut_ouvrir' ||
    'creneaux_demande_attend' ||
    'creneaux_resume_matin' ||
    'creneaux_reponse_famille' ||
    'creneaux_demande_annulee' ||
    'demande_prise_en_charge' ||
    'creneau_contre_propose' ||
    'places_disponibles' => texteDemandeCreneau(evenement, params),
    'creneau_personnalise_demande' => push1.creneauPersonnalise,
    'piece_identite_deposee' => push1.pieceIdentite,
    // Un candidat a ecrit a la direction.
    'message_candidat_recu' => push1.messageCandidat,
    // La famille, l'enseignant et le candidat.
    'message_recu' => push1.messageRecu,
    'signalement_eleve_recu' => push1.signalementEleve,
    'suppression_compte_demandee' => push1.suppressionCompte,
    'remplacement_personne_en_salle' => push1.personneEnSalle,
    'paiement_echoue' =>
      gestion ? push1.paiementEchoueDirection : push1.paiementEchoue,
    'versement_coordonnees_a_valider' => push1.coordonneesAValider,
    'versement_coordonnees_validees' => push1.coordonneesValidees,
    // La direction lit la demande ; celui qui a paye, la decision (`etat`).
    'remboursement_demande' =>
      portee == 'foyer' || params['etat'] != null
          ? _remboursementDecide(params)
          : push1.remboursementDemande,
    // Un remboursement refuse par Stripe apres son envoi ; la direction lit la
    // cause donnee par Stripe (failure_reason).
    'remboursement_echec' => switch (params['cause']) {
      'lost_or_stolen_card' => push1.remboursementEchecCause.cartePerdue,
      'expired_or_canceled_card' => push1.remboursementEchecCause.carteExpiree,
      'charge_for_pending_refund_disputed' =>
        push1.remboursementEchecCause.contestation,
      'insufficient_funds' => push1.remboursementEchecCause.soldeInsuffisant,
      'declined' => push1.remboursementEchecCause.refuse,
      'merchant_request' || 'canceled' => push1.remboursementEchecCause.annule,
      _ => push1.remboursementEchec,
    },
    'cahier_en_retard' => push1.cahierEnRetard,
    // Les sept evenements de la vague 1. Aucun nom, aucun motif : le detail est
    // dans la destination.
    'compte_corrige' => evenements.compteCorrige,
    // La direction demande le numero WhatsApp ; la notification informe, le
    // geste est un bouton de l'accueil.
    'whatsapp_demande' => evenements.whatsappDemande,
    // La direction relance la famille pour ce qui manque ; la notification le
    // nomme, elle n'agit pas.
    'famille_manques' => texteFamilleManques(params),
    'enfant_ajoute' => evenements.enfantAjoute,
    'eleve_depart_enregistre' => evenements.eleveDepartEnregistre,
    'dossier_attribue' => evenements.dossierAttribue,
    'contrat_a_signer' => switch (DateTime.tryParse('${params['avant']}')) {
      final DateTime d => t.contrats.notifications.aSigner(
        date: dateCarte(t, d),
      ),
      null => t.contrats.notifications.aSignerSansDate,
    },
    'studio' => switch (params['sujet']) {
      'bien' => t.studio.notifications.bien,
      'reprendre' => t.studio.notifications.reprendre,
      'laisse' => t.studio.notifications.laisse,
      _ => t.studio.notifications.mission,
    },
    // V1-EQUIPE-INVITER-EXISTANT (29/11/2026) : le meme evenement porte aussi
    // l'invitation d'une personne deja inscrite et la reponse de la personne ;
    // un parametre le dit (aucun evenement neuf : le CHECK des notifications
    // reste tel qu'installe).
    'capacites_changees' =>
      params['invitation'] == true
          ? evenements.invitationEquipe
          : params['invitation_acceptee'] == true
          ? evenements.invitationEquipeAcceptee
          : params['invitation_refusee'] == true
          ? evenements.invitationEquipeRefusee
          : evenements.capacitesChangees,
    'contact_masque' => evenements.contactMasque,
    'fuite_signalee' => evenements.fuiteSignalee,
    // Un evenement que cette version ne connait pas : dit, jamais perdu, et
    // la phrase dit quoi faire (K-59).
    _ => evenements.inconnu,
  };
  return NotificationContenu(
    titre: titre,
    texte: evenement == 'seance_annulee'
        ? raisonSeanceAnnuleeDepuis(params, portee: portee)
        : null,
  );
}

/// La decision de la direction, a celui qui a paye. Ni « votre demande » ni
/// « vous avez demande » : la direction rend aussi d'elle-meme, et l'avis ne le
/// dit pas. L'argent n'est pas dit arrive : son chemin se lit sur le paiement.
String _remboursementDecide(Map<String, dynamic> params) {
  final e = t.notifications.evenements;
  return switch ((params['etat'], params['montant_mineur'], params['devise'])) {
    ('acceptee', final int m, final String devise) when m > 0 =>
      e.remboursementAccepte(montant: formaterMontant(Montant(m, devise))),
    ('acceptee', _, _) => e.remboursementAccepteSansMontant,
    // Le motif suit la decision : dans la cloche, une ligne de texte a part
    // couperait le titre avant le mot « refuse ».
    ('refusee', _, _) => switch (_texteParam(params, 'motif')) {
      final String motif => e.remboursementRefuse(
        motif: motif.replaceAll(RegExp(r'\s+'), ' '),
      ),
      null => e.remboursementRefuseSansMotif,
    },
    // La banque a refuse l'envoi : la phrase de la page du paiement.
    ('echec', final int m, final String devise) =>
      t.ficheEleve.mouvements.suiviRemboursement.echec(
        montant: formaterMontant(Montant(m, devise)),
      ),
    _ => e.inconnu,
  };
}

/// Pourquoi une seance annulee, dans la cloche, avec la phrase des ecrans (H26,
/// `motif_annulation.dart`) : a l'enseignant (portee `classe`) la raison de sa
/// carte d'Aujourd'hui ; aux autres, la phrase de la famille. Le serveur pose
/// le motif sur la notification (`motif_annulation_code`, `motif_annulation`,
/// migration 20261221000000) ; sans motif (notification d'avant, aucun motif
/// ecrit), `null` : le titre suffit, la raison se lit sur la seance. Pure.
String? raisonSeanceAnnuleeDepuis(
  Map<String, dynamic> params, {
  required String portee,
}) {
  final MotifAnnulation? motif = MotifAnnulation.depuis(
    texte: params['motif_annulation'],
    code: params['motif_annulation_code'],
  );
  if (motif == null) return null;
  return portee == 'classe'
      ? phraseRaisonEtSuite(
          raisonAnnulationEnseignant(motif, apresAbsenceSansRemplacant: false),
        )
      : phraseMotifAnnulation(motif, pour: LecteurMotif.famille);
}

/// Le texte de `famille_manques`, d'apres ce que le serveur a nomme (`manques`
/// : `photo`, `dossier`), la portee (`soi` : l'eleve lui-meme ; sinon un
/// tuteur) et le prenom de l'eleve. Rien de reconnu : la phrase d'un evenement
/// inconnu, jamais un manque invente. Pure.
String texteFamilleManques(Map<String, dynamic> params) {
  final e = t.notifications.evenements;
  final Object? brut = params['manques'];
  final Set<String> manques = <String>{
    if (brut is List)
      for (final Object? m in brut) '$m',
  };
  final String prenom = '${params['prenom'] ?? ''}'.trim();
  final bool photo = manques.contains('photo');
  final bool dossier = manques.contains('dossier');
  // L'eleve relance lui-meme (`portee` « soi », posee par le serveur) lit sa
  // propre phrase, a la deuxieme personne, qui nomme le bouton de son accueil.
  // Jamais de photo pour soi : le manque de photo ne vaut que pour un mineur.
  if (params['portee'] == 'soi') {
    return dossier ? e.familleDossierSoi : e.inconnu;
  }
  return switch ((photo, dossier)) {
    (true, true) => e.famillePhotoDossier(dePrenom: deDevant(prenom)),
    (true, false) => e.famillePhoto(dePrenom: deDevant(prenom)),
    (false, true) => e.familleDossier(dePrenom: deDevant(prenom)),
    (false, false) => e.inconnu,
  };
}

/// Un nombre de `params.eleves`, ou `null`.
int? _nombreEleves(Map<String, dynamic> params, String cle) {
  final Object? eleves = params['eleves'];
  return eleves is Map && eleves[cle] is num
      ? (eleves[cle] as num).toInt()
      : null;
}

/// CY-S1 : le texte d'une notification des demandes de creneaux, d'apres ce que
/// le serveur a pose dans `params`. Un nombre absent ou illisible donne la
/// phrase sans nombre, jamais un nombre invente. Pure.
String texteDemandeCreneau(String evenement, Map<String, dynamic> params) {
  final k = t.cy.notifications;
  int? entier(String cle) => switch (params[cle]) {
    final num n => n.toInt(),
    final String s => int.tryParse(s),
    _ => null,
  };
  // Aucun enseignant actif ne tient le creneau : « 1 candidat a recevoir », ou
  // personne ('') ; `null` : le serveur ne le dit pas, ou un actif le tient.
  final String? sansActif = switch ((entier('actifs'), entier('candidats'))) {
    (0, final int c) when c > 20 => t.cy.dossier.plusDe20Candidats,
    (0, final int c) when c > 0 => LibellesGroupe.insecable(
      t.cy.dossier.candidatsARecevoir(n: c),
    ),
    (0, 0) => '',
    _ => null,
  };
  return switch (evenement) {
    'creneaux_nouvelles_demandes' => switch (entier('nb')) {
      final int nb when nb > 1 => k.nouvellesDemandes(nb: '$nb'),
      _ when sansActif == '' => k.nouvelleDemandeSansPersonne,
      _ when sansActif != null => k.nouvelleDemandeSansActif(
        candidats: sansActif,
      ),
      _ => k.nouvelleDemande,
    },
    'creneaux_classe_peut_ouvrir' => switch (entier('nb')) {
      final int nb when nb > 0 && sansActif == '' =>
        k.classePeutOuvrirSansPersonne(nb: '$nb'),
      final int nb when nb > 0 && sansActif != null =>
        k.classePeutOuvrirSansActif(nb: '$nb', candidats: sansActif),
      final int nb when nb > 0 => k.classePeutOuvrirNb(nb: '$nb'),
      _ => k.classePeutOuvrir,
    },
    // CY-S2 : une notification regroupee dit le nombre de demandes ; seule
    // une demande garde la phrase au singulier.
    'creneaux_demande_attend' => switch ((entier('nb'), entier('heures'))) {
      (final int nb, final int h) when nb > 1 && h > 0 =>
        LibellesGroupe.insecable(k.demandesAttendent(nb: '$nb', heures: '$h')),
      (final int nb, _) when nb > 1 => k.demandesAttendentSans(nb: '$nb'),
      (_, final int h) when h > 0 => LibellesGroupe.insecable(
        k.demandeAttend(heures: '$h'),
      ),
      _ => k.demandeAttendSans,
    },
    // Le resume du matin parle aussi des eleves a placer et bloques
    // (`params.eleves`, les nombres de la page Eleves).
    'creneaux_resume_matin' => switch ((
      entier('a_traiter'),
      entier('nouvelles_24h'),
      _nombreEleves(params, 'aPlacer'),
      _nombreEleves(params, 'bloques'),
    )) {
      (final int a, final int n, final int p, final int b) =>
        LibellesGroupe.insecable(
          <String>[
            k.resumeMatinEleves(
              aTraiter: '$a',
              nouvelles: '$n',
              aPlacer: '$p',
              bloques: '$b',
            ),
            if (entier('creneaux_sans_actif') case final int s when s > 0)
              k.resumeSansActif(n: s),
          ].join(' '),
        ),
      (final int a, final int n, _, _) => k.resumeMatin(
        aTraiter: '$a',
        nouvelles: '$n',
      ),
      _ => k.resumeMatinSans,
    },
    'creneaux_reponse_famille' => switch ((
      entier('nb'),
      entier('acceptees'),
      entier('refusees'),
    )) {
      (final int nb, final int a, final int r) when nb > 1 => k.reponses(
        nb: '$nb',
        acceptees: '$a',
        refusees: '$r',
      ),
      (final int nb, _, _) when nb > 1 => k.reponsesSans(nb: '$nb'),
      _ => switch (params['reponse']) {
        'acceptee' => k.reponseAcceptee,
        'refusee' => k.reponseRefusee,
        _ => k.reponse,
      },
    },
    'creneaux_demande_annulee' => switch (entier('nb')) {
      final int nb when nb > 1 => k.demandesAnnulees(nb: '$nb'),
      _ => k.demandeAnnulee,
    },
    'demande_prise_en_charge' => k.priseEnCharge,
    'creneau_contre_propose' => switch (creneauDeNotification(
      params['creneau'],
    )) {
      final String c => k.contreProposeCreneau(creneau: c),
      null => k.contrePropose,
    },
    'places_disponibles' => switch ('${params['prenom'] ?? ''}'.trim()) {
      final String p when p.isNotEmpty => k.placesDisponiblesPour(prenom: p),
      _ => k.placesDisponibles,
    },
    _ => t.notifications.evenements.inconnu,
  };
}

/// Les avis d'une classe, dits d'un cours individuel ; `null` quand la phrase
/// ordinaire convient deja. L'enseignant lit avec qui, quels jours et a quelle
/// heure chez lui, quand le serveur les donne.
NotificationContenu? _coursIndividuel(
  String evenement,
  Map<String, dynamic> params,
  String portee,
) {
  final k = t.notifications.evenements.individuel;
  final String? creneau = creneauDeNotification(params['creneau']);
  final String prenom = '${params['eleve_prenom'] ?? ''}'.trim();
  if ((evenement, portee) case ('enseignant_affecte', 'classe')) {
    return NotificationContenu(
      titre: k.confie,
      texte: creneau == null || prenom.isEmpty
          ? creneau
          : k.confieAvec(prenom: isolerSens(prenom), creneau: creneau),
    );
  }
  // Un changement d'heure du pays a deja sa phrase, qui dit « votre cours ».
  final String? titre = switch ((evenement, portee)) {
    ('enseignant_affecte', 'soi') => k.affecteSoi,
    ('enseignant_affecte', 'foyer') => k.affecteFoyer,
    ('enseignant_change', 'classe') => k.enseignantChangeEnseignant,
    ('enseignant_change', _) => k.enseignantChange,
    ('eleve_inscrit', 'soi') => k.inscritSoi,
    ('eleve_inscrit', 'foyer') => k.inscritFoyer,
    ('eleve_inscrit', 'classe') => k.inscritEnseignant,
    ('eleve_retire', 'soi') => k.retireSoi,
    ('eleve_retire', 'foyer') => k.retireFoyer,
    ('eleve_retire', 'classe') => k.retireEnseignant,
    ('creneau_change', _) when params['motif'] == null => k.creneauChange,
    ('classe_supprimee', 'soi') => k.arreteSoi,
    ('classe_supprimee', 'foyer') => k.arreteFoyer,
    ('classe_supprimee', 'classe') => k.arreteEnseignant,
    _ => null,
  };
  return titre == null ? null : NotificationContenu(titre: titre);
}

/// L'eleve vient d'etre place dans une classe : ses jours et ses heures, la
/// somme, la date limite. Un avis d'avant le 01/01/2027, sans ces precisions,
/// garde sa phrase.
String textePremierPaiement(Map<String, dynamic> params) {
  final p = t.notifications.evenements.premierPlacement;
  final String? creneau = creneauDeNotification(params['creneau']);
  final Object? mineur = params['montant_mineur'];
  final Object? devise = params['devise'];
  if (creneau == null || mineur is! int || devise is! String) {
    return t.notifications.evenements.paiementPremier;
  }
  final String montant = formaterMontant(Montant(mineur, devise));
  final Object? prenom = params['eleve_prenom'];
  final bool seul = params['format'] == 'individuel';
  final String phrase = switch (prenom) {
    final String nom when seul => p.eleveIndividuel(
      prenom: nom,
      creneau: creneau,
      montant: montant,
    ),
    final String nom => p.eleve(
      prenom: nom,
      creneau: creneau,
      montant: montant,
    ),
    _ when seul => p.soiIndividuel(creneau: creneau, montant: montant),
    _ => p.soi(creneau: creneau, montant: montant),
  };
  final DateTime? limite = DateTime.tryParse('${params['limite_local']}');
  return limite == null
      ? phrase
      : p.avecLimite(
          phrase: phrase,
          date: dateLongueHistorique(limite),
          heure: heureMinute(limite),
        );
}

/// « Mardi, jeudi, samedi a 19:00 » depuis le creneau d'une
/// contre-proposition (`jours`, `heures_locales`, et depuis CY-S2
/// `minutes_locales`), a l'heure de la famille ; `null` s'il ne se lit pas.
String? creneauDeNotification(Object? brut) {
  if (brut is! Map) return null;
  final Object? jours = brut['jours'];
  final Object? heures = brut['heures_locales'];
  final Object? minutes = brut['minutes_locales'];
  if (jours is! List || heures is! List || jours.isEmpty) return null;
  if (jours.length != heures.length) return null;
  final List<JourHeure> c = <JourHeure>[
    for (int i = 0; i < jours.length; i++)
      if (jours[i] is num && heures[i] is num)
        JourHeure(
          jour: (jours[i] as num).toInt(),
          heure: (heures[i] as num).toInt(),
          minute: minutes is List && i < minutes.length && minutes[i] is num
              ? (minutes[i] as num).toInt()
              : 0,
        ),
  ];
  if (c.length != jours.length) return null;
  return creneauEnMots(c);
}

/// Le texte de l'avis de fin de seance, d'apres ce que le serveur a pose.
/// Enseignant (portee « classe ») : les presents sur les inscrits, puis le
/// cahier (a remplir, ou depose). Eleve et tuteur : le Travail a preparer
/// seulement si la regle de partage l'ouvre (`travail_etat` « partage ») ; «
/// Aucun travail a preparer. » seulement si le cahier, partage, n'en porte pas
/// (« aucun ») ; sinon rien n'est dit du travail.
String texteSeanceTerminee(
  Map<String, dynamic> params,
  String portee,
  String? quand,
) {
  final evenements = t.notifications.evenements;
  final Object? brutClasse = params['classe'];
  final String? classe = brutClasse is String && brutClasse.trim().isNotEmpty
      ? brutClasse.trim()
      : null;
  final String premiere = classe != null && quand != null
      ? evenements.seanceTermineeDe(
          // « de » ou « d' » devant le nom de la Classe (elision.dart).
          deClasse: deDevant(classe),
          quand: quand,
        )
      : evenements.seanceTerminee;
  String? suite;
  if (portee == 'classe') {
    final int? presents = int.tryParse('${params['presents'] ?? ''}');
    final int? inscrits = int.tryParse('${params['inscrits'] ?? ''}');
    final String cahier = params['cahier_depose'] == true
        ? evenements.seanceTermineeCahierDepose
        : evenements.seanceTermineeCahierAttend;
    suite = presents == null || inscrits == null
        ? cahier
        // Personne n'est venu, ou pas assez longtemps : le serveur n'attend
        // aucun point.
        : presents == 0 || params['sans_point'] == true
        ? evenements.seanceTermineePresents(n: presents, total: inscrits)
        : evenements.seanceTermineePhrases(
            premiere: evenements.seanceTermineePresents(
              n: presents,
              total: inscrits,
            ),
            suite: cahier,
          );
  } else {
    final Object? travail = params['travail'];
    // L'avis du point de fin de seance : la lecon s'ouvre sur l'accueil.
    final String? lecon = switch (params['lecon']) {
      'prete' => evenements.seanceTermineeLecon,
      'a_rattraper' => evenements.seanceTermineeRattraper,
      _ => null,
    };
    suite =
        lecon ??
        switch (params['travail_etat']) {
          'partage' when travail is String && travail.trim().isNotEmpty =>
            evenements.seanceTermineeTravail(travail: travail.trim()),
          'aucun' => evenements.seanceTermineeAucunTravail,
          _ => null,
        };
  }
  return suite == null
      ? premiere
      : evenements.seanceTermineePhrases(premiere: premiere, suite: suite);
}

/// Le texte d'un avis de l'entretien. La direction (portee « direction ») lit
/// la reservation et le rappel ; le candidat lit les cinq moments (`sorte`
/// distingue la veille des 15 minutes).
String texteEntretien(
  String evenement,
  Map<String, dynamic> params,
  String portee,
  String? quand,
) {
  final n = t.recrutement.entretien.notifications;
  if (portee == 'direction') {
    return switch (evenement) {
      'entretien_reserve' =>
        quand == null
            ? n.reserveDirection
            : n.reserveDirectionQuand(quand: quand),
      _ =>
        quand == null
            ? n.rappelDirection
            : n.rappelDirectionQuand(quand: quand),
    };
  }
  return switch (evenement) {
    'entretien_reserve' =>
      quand == null ? n.reserve : n.reserveQuand(quand: quand),
    'entretien_rappel' when params['sorte'] == 'quinze' => n.quinze,
    'entretien_rappel' =>
      quand == null ? n.veille : n.veilleQuand(quand: quand),
    'entretien_tenu' => n.tenu,
    _ => n.aReplanifier,
  };
}

/// La phrase d'une reponse a une demande de pause : acceptee ou refusee, pour un
/// enfant (son prenom) ou pour l'adulte. Un mois illisible se dit sans mois
/// (jamais devine).
String _pauseRepondue(Map<String, dynamic> params) {
  final evenements = t.notifications.evenements;
  final bool acceptee = params['decision'] == 'acceptee';
  final String prenom = '${params['prenom'] ?? ''}'.trim();
  final String mois = moisDepuisCle(params['mois']) ?? '';
  if (!acceptee) {
    return prenom.isEmpty
        ? evenements.pauseRepondueRefuseeAdulte(mois: mois)
        : evenements.pauseRepondueRefusee(
            dePrenom: deDevant(prenom),
            mois: mois,
          );
  }
  // Une pause d'exception que la direction accorde : ses dates.
  final DateTime? debut = jourDepuisSql(params['debut']);
  final DateTime? fin = jourDepuisSql(params['fin']);
  final String reponse;
  if (params['type'] == 'exception' && debut != null && fin != null) {
    final String du = jourEnMots(debut);
    final String au = jourEnMots(fin);
    reponse = prenom.isEmpty
        ? evenements.pauseRepondueExceptionAdulte(du: du, au: au)
        : evenements.pauseRepondueException(
            dePrenom: deDevant(prenom),
            du: du,
            au: au,
          );
  } else {
    reponse = prenom.isEmpty
        ? evenements.pauseRepondueAccepteeAdulte(mois: mois)
        : evenements.pauseRepondueAcceptee(
            dePrenom: deDevant(prenom),
            mois: mois,
          );
  }
  // Ce que devient l'argent, quand le serveur le dit ; jamais dans la version
  // des magasins.
  if (VersionMagasin.active) return reponse;
  final String? reporte = moisDepuisCle(params['reporte']);
  return <String>[
    reponse,
    if (params['mois_du'] == true && mois.isNotEmpty)
      evenements.pauseRepondueMoisDu(mois: mois)
    else if (params['mois_du'] == false)
      t.pause.regle.sansPayer,
    if (reporte != null) evenements.pauseRepondueReporte(mois: reporte),
  ].join(' ');
}

/// La fermeture de l'academie, dite a la famille, a l'adulte et a l'enseignant
/// (jamais a un mineur). La seance se dit a l'heure de la personne quand le
/// serveur la donne (`debut_local`), toujours avec l'heure de La Mecque, le jour
/// de reference de l'academie ; sans heure locale, a l'heure de La Mecque seule.
String _fermeture(Map<String, dynamic> params, {required bool levee}) {
  final n = t.calendrier.dates.notification;
  final DateTime? du = jourDepuisSql(params['du']);
  final DateTime? au = jourDepuisSql(params['au']);
  final DateTime? jour = jourDepuisSql(params['premiere_jour']);
  final String heure = '${params['premiere_heure'] ?? ''}'.trim();
  final String? local = quandDepuis(params);
  final String quand = jour == null || heure.isEmpty
      ? (local ?? '')
      : local != null
      ? n.quandLocal(local: local, mecque: heure)
      : n.quandMecque(jour: jourEnMots(jour), heure: heure);
  final int total = (params['nombre'] as num?)?.toInt() ?? 1;
  if (!levee) {
    final String dateDu = du == null ? '' : jourEnMots(du);
    final String dateAu = au == null ? '' : jourEnMots(au);
    return total > 1
        ? n.annoncee.plusieurs(du: dateDu, au: dateAu, n: total, quand: quand)
        : n.annoncee.une(du: dateDu, au: dateAu, quand: quand);
  }
  final int retablies = (params['retablies'] as num?)?.toInt() ?? total;
  final int abandonnees = (params['abandonnees'] as num?)?.toInt() ?? 0;
  if (abandonnees == 0) {
    return retablies > 1
        ? n.levee.plusieurs(n: retablies, quand: quand)
        : n.levee.une(quand: quand);
  }
  if (retablies == 0) {
    return abandonnees > 1
        ? n.levee.abandonPlusieurs(n: abandonnees, quand: quand)
        : n.levee.abandonUne(quand: quand);
  }
  return n.levee.mixte(retablies: retablies, abandonnees: abandonnees);
}

/// L'avertissement d'assiduite, avec son rang quand le serveur le donne.
String _assiduiteAvertissement(Map<String, dynamic> params) {
  final int? rang = int.tryParse('${params['rang'] ?? ''}');
  final int? max = int.tryParse('${params['max'] ?? ''}');
  if (rang == null || max == null || rang < 1 || max < 1) {
    return t.guidePrime.notifications.avertissement;
  }
  return t.guidePrime.notifications.avertissementRang(
    rang: '$rang',
    max: '$max',
  );
}

/// Une absence annoncee, avancee ou annulee par un enseignant, dite a la
/// direction ; nommee et datee quand le serveur le donne.
String _absencePeriode(Map<String, dynamic> params) {
  final n = t.absencePeriode.notifications;
  final String enseignant = '${params['enseignant'] ?? ''}'.trim();
  final DateTime? depart = jourDepuisSql(params['depart']);
  final DateTime? retour = jourDepuisSql(params['retour']);
  final bool complet =
      enseignant.isNotEmpty && depart != null && retour != null;
  return switch (params['geste']) {
    'ecourtee' =>
      complet
          ? n.ecourteeNom(enseignant: enseignant, retour: jourEnMots(retour))
          : n.ecourtee,
    'annulee' =>
      complet
          ? n.annuleeNom(
              enseignant: enseignant,
              depart: jourEnMots(depart),
              retour: jourEnMots(retour),
            )
          : n.annulee,
    _ =>
      complet
          ? n.declareeNom(
              enseignant: enseignant,
              depart: jourEnMots(depart),
              retour: jourEnMots(retour),
            )
          : n.declaree,
  };
}

/// Un cours commence bientot, a l'heure de la personne ; ou aucun eleve n'est
/// attendu, et l'enseignant n'a pas a venir.
String _rappelCours(Map<String, dynamic> params, String? portee) {
  final n = t.notifications.rappelCours;
  final String? quand = quandDepuis(params);
  // Un cours individuel n'a pas de nom de classe a dire.
  final String? classe = params['format'] == 'individuel'
      ? null
      : _texteParam(params, 'classe');
  if (portee == 'sans_eleve') {
    return quand == null || classe == null
        ? n.sansEleve
        : n.sansEleveClasse(quand: quand, classe: classe);
  }
  if (quand == null) return n.sansDate;
  if (portee == 'foyer') {
    final Object? prenoms = params['eleves'];
    final List<String> eleves = prenoms is List
        ? prenoms.whereType<String>().toList()
        : const <String>[];
    return eleves.isEmpty
        ? n.foyerSansNom(quand: quand)
        : n.foyer(
            eleves: eleves
                .map(isolerSens)
                .join(t.recrutement.parcours.creneaux.separateurListe),
            quand: quand,
          );
  }
  return classe == null || portee == 'soi'
      ? n.cours(quand: quand)
      : n.classe(classe: classe, quand: quand);
}

/// A l'enseignant : un eleve a prevenu de son absence (ou est de nouveau
/// attendu), ou sa seance passee est corrigee. Jamais le motif.
String _eleveAbsent(Map<String, dynamic> params) {
  final n = t.absenceEleve.notifications;
  final String? quand = quandDepuis(params);
  final String eleve = '${params['eleve'] ?? ''}'.trim();
  final String classe = '${params['classe'] ?? ''}'.trim();
  final bool complet = quand != null && classe.isNotEmpty;
  return switch (params['geste']) {
    'corrigee' =>
      complet ? n.corrigeeQuand(quand: quand, classe: classe) : n.corrigee,
    'present' =>
      complet && eleve.isNotEmpty
          ? n.presentQuand(quand: quand, eleve: eleve, classe: classe)
          : n.present,
    _ when params['sans_cours'] == true =>
      complet ? n.sansCoursQuand(quand: quand, classe: classe) : n.sansCours,
    _ =>
      complet && eleve.isNotEmpty
          ? n.absentQuand(quand: quand, eleve: eleve, classe: classe)
          : n.absent,
  };
}

/// A la direction : la somme recue, et pour qui.
String _paiementRecuDirection(Map<String, dynamic> params) {
  final e = t.notifications.evenements;
  final Object? mineur = params['montant_mineur'];
  final Object? devise = params['devise'];
  if (mineur is! int || devise is! String) return e.paiementRecuDirection;
  final String montant = formaterMontant(Montant(mineur, devise));
  final Object? nombre = params['nombre'];
  return switch (_texteParam(params, 'eleve')) {
    final String eleve => e.paiementRecuPour(eleve: eleve, montant: montant),
    _ when nombre is int => e.paiementRecuPlusieurs(
      nombre: '$nombre',
      montant: montant,
    ),
    _ => e.paiementRecuDirection,
  };
}

/// L'eleve change de classe et d'horaire : la nouvelle classe et le prochain
/// cours, a l'heure de la famille. Nul quand l'horaire ne change pas.
String? _classeChangeeHoraire(Map<String, dynamic> params, String portee) {
  if (params['horaire_change'] != true) return null;
  final e = t.notifications.evenements;
  final String? classe = _texteParam(params, 'classe');
  final Object? eleves = params['eleves'];
  final String? eleve = eleves is List && eleves.isNotEmpty
      ? '${eleves.first}'
      : null;
  final String phrase = switch ((portee, classe, eleve)) {
    ('soi', final String c, _) => e.classeChangeeHoraireSoi(classe: c),
    (_, final String c, final String p) => e.classeChangeeHoraireFoyer(
      eleve: p,
      classe: c,
    ),
    _ => e.classeChangeeHoraire,
  };
  final String? quand = quandDepuis(<String, dynamic>{
    'debut_local': params['prochaine_local'],
  });
  return quand == null
      ? phrase
      : '$phrase ${e.classeChangeeProchain(quand: quand)}';
}

/// A la famille ou a l'eleve adulte : son absence est notee, changee ou annulee,
/// avec ses jours ; ou son cours, dit « reporte » a tort, n'avait pas lieu.
String _absenceFamille(Map<String, dynamic> params, {required bool soi}) {
  final n = t.absenceEleve.notifications;
  final Object? geste = params['geste'];
  if (geste == 'corrigee') {
    final String? quand = quandDepuis(params);
    return quand == null
        ? n.familleCorrigee
        : n.familleCorrigeeQuand(quand: quand);
  }
  final DateTime? du = jourDepuisSql(params['du']);
  final DateTime? au = jourDepuisSql(params['au']);
  final String? eleve = _texteParam(params, 'eleve');
  if (du == null || au == null || (eleve == null && !soi)) {
    return n.familleSansDates;
  }
  final String quand = periodeAbsence(du, au);
  final String nom = eleve ?? '';
  return switch (geste) {
    'changee' =>
      soi
          ? n.soiChangee(quand: quand)
          : n.foyerChangee(quand: quand, eleve: nom),
    'annulee' =>
      soi
          ? n.soiAnnulee(quand: quand)
          : n.foyerAnnulee(quand: quand, eleve: nom),
    _ =>
      soi ? n.soiNotee(quand: quand) : n.foyerNotee(quand: quand, eleve: nom),
  };
}

/// Une alerte de la direction, nommee quand le serveur donne l'enseignant et la
/// classe. Un versement de paie manquant pour le mois ecoule. Le nom quand un
/// seul enseignant manque, le nombre sinon ; la phrase generale quand le mois
/// ne se lit pas. Un texte du serveur, sans ses blancs ; `null` quand il
/// manque.
String? _texteParam(Map<String, dynamic> params, String cle) {
  final String texte = '${params[cle] ?? ''}'.trim();
  return texte.isEmpty ? null : texte;
}

/// A la direction, un enseignant conteste la paie d'une seance.
String _contestationDeposee(Map<String, dynamic> params) {
  final n = t.paieExamen.notifications;
  final String? enseignant = _texteParam(params, 'enseignant');
  final String? classe = _texteParam(params, 'classe');
  if (enseignant == null || classe == null) return n.contestationSansNom;
  return n.contestation(enseignant: enseignant, classe: classe);
}

String _versementManquant(Map<String, dynamic> params) {
  final n = t.alertesServeur.notifications;
  final String? mois = moisDepuisCle(params['mois']);
  final int? nombre = int.tryParse('${params['nombre'] ?? ''}');
  final String enseignant = '${params['enseignant'] ?? ''}'.trim();
  if (mois == null || nombre == null || nombre < 1) return n.versementManquant;
  if (nombre == 1 && enseignant.isNotEmpty) {
    return n.versementManquantUn(enseignant: enseignant, mois: mois);
  }
  if (nombre == 1) return n.versementManquant;
  return n.versementManquantPlusieurs(nombre: nombre, mois: mois);
}

String _guidePrimeDirection(
  Map<String, dynamic> params, {
  required String sansNom,
  required String Function(String enseignant, String classe) avecNom,
}) {
  final String enseignant = '${params['enseignant'] ?? ''}'.trim();
  final String classe = '${params['classe'] ?? ''}'.trim();
  if (enseignant.isEmpty || classe.isEmpty) return sansNom;
  return avecNom(enseignant, classe);
}

/// La direction : une seance n'est plus sous une fermeture mais ne peut pas etre
/// retablie (l'enseignant a pris un autre cours a la meme heure).
String _fermetureConflit(Map<String, dynamic> params) {
  final n = t.calendrier.dates.notification.conflit;
  // La relance de la veille (motif « veille ») ne redit pas la detection : elle rappelle.
  final bool rappel = params['motif'] == 'veille';
  final String classe = '${params['classe'] ?? ''}'.trim();
  final String enseignant = '${params['enseignant'] ?? ''}'.trim();
  final DateTime? jour = jourDepuisSql(params['premiere_jour']);
  final String heure = '${params['premiere_heure'] ?? ''}'.trim();
  if (classe.isEmpty || jour == null || heure.isEmpty) {
    return rappel ? n.rappelGenerale : n.generale;
  }
  if (enseignant.isEmpty) {
    return rappel
        ? n.rappelSansNom(classe: classe, jour: jourEnMots(jour), heure: heure)
        : n.sansNom(classe: classe, jour: jourEnMots(jour), heure: heure);
  }
  return rappel
      ? n.rappelAvecNom(
          classe: classe,
          jour: jourEnMots(jour),
          heure: heure,
          enseignant: enseignant,
        )
      : n.avecNom(
          classe: classe,
          jour: jourEnMots(jour),
          heure: heure,
          enseignant: enseignant,
        );
}
