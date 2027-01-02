import 'package:flutter/material.dart';

import '../../core/controle/service_controle.dart' show graceApresFin;
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/icons/app_icons.dart';
import '../../core/seance_annulee/motif_annulation.dart';
import '../../core/seance_famille/seance_famille.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart' show nomFuseauClasse;
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/tc_horloge/session_clock_vm.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/video/pre_vol.dart'
    show seuilOuvertureSalle, seuleAvantSalleOuverte;
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/selecteur_profils.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_groupes/genre_classe_libelles.dart'
    show libellePublicClasseSql;
import '../cartes_eleve/carte_rendez_vous.dart'
    show debutMural, maintenantMural;

export '../../core/i18n/dates_appareil.dart'
    show dateDeLAppareil, heureDeLAppareil;

/// Ce que l'Accueil affiche d'une seance, a un instant serveur donne.
///
/// **Pure et unique** : le sous-libelle du selecteur de profils et le bloc
/// seance de la carte lisent tous deux cette valeur, calculee par
/// [AffichageSeance.depuis] depuis la meme `SeanceFamille` (contrat K2) et le
/// meme instant. Deux calculs finiraient par dire « En seance » au-dessus d'un
/// « Cours dans 13 min » (maquette V1, defaut C1 du manifeste).
@immutable
class AffichageSeance {
  const AffichageSeance._({
    required this.etat,
    required this.restant,
    required this.heure,
    required this.ville,
    required this.fuseau,
    required this.date,
    required this.duree,
    required this.dureeEnPhrase,
    this.heureClasse,
    this.debutAffiche,
    this.groupeId,
    this.debutUtc,
    this.horlogeFoyer,
    this.horlogeClasse,
    this.ouvertureAvant = seuilOuvertureSalle,
    this.avantDebut = true,
    this.apresFin = false,
    this.numero,
    this.classePublic,
    this.classeGenre,
    this.motifAnnulation,
    this.seanceId,
    this.enseignantEnClasse = false,
    this.absenceAnnoncee = false,
  });

  /// Calcule l'affichage de [seance] a [maintenantServeurUtc].
  ///
  /// `null` pour l'instant : aucune horloge serveur, l'etat est
  /// `horaireIncertain` et l'heure est celle de l'appareil, **dite comme
  /// telle** (« Heure de cet appareil »), jamais un fuseau devine.
  ///
  /// [maintenantAppareilUtc] : l'horloge de l'appareil (tests) ; elle ne sert
  /// qu'a choisir la phrase d'une ouverture non verifiee, jamais un etat.
  ///
  /// [groupeId] : la classe connue de l'ecran, quand la seance ne la porte pas
  /// (`mes_seances_v` n'a pas `groupe_id`) ; elle sert a lire l'heure de
  /// l'enseignant.
  ///
  /// [horlogeClasse] : l'horloge de la classe lue au serveur
  /// (`horloge_classe`), quand l'ecran l'a deja. La seance sans fenetre ni
  /// instant serveur reste `horaireIncertain`, mais si l'horloge de la classe
  /// ouvre la porte pour **la meme occurrence**, c'est elle qui dit l'etat ;
  /// sinon l'Accueil affichait « Rejoindre la salle avec Yanis » au-dessus de «
  /// Ouverture de la salle non confirmée pour l'instant ». Un seul message vrai
  /// (K-59).
  factory AffichageSeance.depuis(
    SeanceFamille seance, {
    required DateTime? maintenantServeurUtc,
    String? groupeId,
    SessionClockVM? horlogeClasse,
    DateTime? maintenantAppareilUtc,
    bool enseignantEnClasse = false,
  }) {
    final EtatSeanceFamille brut = etatSeanceFamille(
      seance,
      maintenantServeurUtc: maintenantServeurUtc,
      grace: horlogeClasse?.graceApresFin ?? graceApresFin,
    );
    // Sans fenetre lisible pour la seance, l'horloge de la classe tranche avant
    // tout calcul, « terminee » comprise ; seul un statut clos passe devant.
    final bool sansFenetre =
        brut == EtatSeanceFamille.horaireIncertain ||
        seance.fenetre == null &&
            etatSeanceFamille(seance, maintenantServeurUtc: null) ==
                EtatSeanceFamille.horaireIncertain;
    final SessionClockVM? porte =
        sansFenetre && horlogeConfirmeLaPorte(horlogeClasse, seance)
        ? horlogeClasse
        : null;
    final HorlogeAffichee? foyer = seance.heureFoyer;
    final HorlogeAffichee? classe = seance.heureGroupe;
    // Sans heure du foyer rendue par horloge_seance, le fuseau du profil, et
    // l'appareil seulement en dernier : un tuteur a Paris lit « Heure de Paris
    // », jamais « Heure de cet appareil » quand son profil la connait.
    final DateTime local = chezMoi(seance.debutUtc);
    final String? profil = foyer == null
        ? fuseauChezMoi(seance.debutUtc)
        : null;
    // Une ville vide : l'heure de l'appareil, qui n'est pas dans sa ville.
    final String? ville = foyer != null
        ? (foyer.libelleVille.isEmpty ? null : foyer.libelleVille)
        : profil == null
        ? null
        : villeDuFuseauLibelle(profil);
    return AffichageSeance._(
      etat: porte == null ? brut : etatDePhase(porte.phase),
      restant: porte == null
          ? restantAvant(seance, maintenantServeurUtc: maintenantServeurUtc)
          : _restantPorte(porte),
      groupeId: seance.groupeId ?? groupeId,
      numero: seance.numero,
      classePublic: seance.classePublic,
      classeGenre: seance.classeGenre,
      motifAnnulation: seance.motifAnnulation,
      absenceAnnoncee: seance.absenceAnnoncee,
      seanceId: seance.seanceId,
      enseignantEnClasse: enseignantEnClasse,
      debutUtc: seance.debutUtc,
      horlogeFoyer: foyer,
      horlogeClasse: classe,
      heure: foyer?.heureLocaleRendue ?? heureDeLAppareil(local),
      ville: ville,
      fuseau: ville == null
          ? t.tuteur.accueil.heureAppareil
          : t.tuteur.accueil.heureDe(deVille: deDevant(ville)),
      date: foyer?.dateLocaleRendue ?? dateDeLAppareil(local),
      duree: LibellesGroupe.dureeSeule(seance.dureePrevue),
      dureeEnPhrase: LibellesGroupe.dureeLisible(seance.dureePrevue),
      debutAffiche: debutMural(
        seance.debutUtc,
        heure: foyer?.heureLocaleRendue ?? heureDeLAppareil(local),
        date: foyer?.dateLocaleRendue ?? dateDeLAppareil(local),
      ),
      // Le delai d'ouverture de la salle n'est jamais ecrit en dur : la
      // fenetre rendue par le serveur pour la seance, sinon celle de
      // l'horloge de la classe, sinon la constante unique alignee sur
      // `app_config_int('join_window_minutes', 20)` (pre_vol.dart).
      ouvertureAvant:
          seance.fenetre?.fenetreAcces ??
          horlogeClasse?.fenetreAcces ??
          seuilOuvertureSalle,
      // « Avant le cours » ou « a l'heure » : l'instant serveur quand il est
      // lu ; sinon l'horloge de l'appareil, SEULEMENT pour choisir la phrase
      // (aucun etat ni compte a rebours n'en depend).
      avantDebut:
          (maintenantServeurUtc ?? maintenantAppareilUtc ?? DateTime.now())
              .toUtc()
              .isBefore(seance.debutUtc.toUtc()),
      apresFin:
          !(maintenantServeurUtc ?? maintenantAppareilUtc ?? DateTime.now())
              .toUtc()
              .isBefore(seance.finPrevueUtc.toUtc()),
      // L'academie se dit « Heure de La Mecque », jamais « Riyadh » ; une
      // classe restee dans un autre fuseau garde « Heure du cours ».
      heureClasse: classe == null
          ? null
          : nomFuseauClasse(classe.fuseauIana) == t.tc.groupe.horloges.laMecque
          ? '${t.tc.groupe.horloges.heureMecque}\u00a0: '
                '${classe.heureLocaleRendue}'
          : t.tuteur.accueil.heureClasse(
              heure: classe.heureLocaleRendue,
              ville: classe.libelleVille,
            ),
    );
  }

  static Duration? _restantPorte(SessionClockVM porte) => switch (porte.phase) {
    PhaseSeance.salleOuverte || PhaseSeance.attenteAvantT0 => porte.restant,
    _ => null,
  };

  /// Le rang de la seance dans sa classe, rendu par le serveur (« Seance 14 ») ;
  /// nul : rien ne s'affiche.
  final int? numero;

  /// Le public et le genre de la classe, rendus par le serveur ; nuls : rien
  /// ne s'affiche.
  final String? classePublic;

  /// Voir [classePublic].
  final String? classeGenre;

  /// Ce que dit la classe d'elle-meme (« Filles », « Adultes »), ou `null`.
  String? get publicClasse => libellePublicClasseSql(classePublic, classeGenre);

  /// Le motif de l'annulation rendu par le serveur.
  final MotifAnnulation? motifAnnulation;

  /// Vrai quand l'eleve a une absence annoncee ce jour-la.
  final bool absenceAnnoncee;

  /// L'absence se dit tant que le cours n'est pas passe : ensuite, la presence
  /// ou l'annulation la dit.
  bool get absenceADire =>
      absenceAnnoncee &&
      switch (etat) {
        EtatSeanceFamille.aVenir ||
        EtatSeanceFamille.salleOuverte ||
        EtatSeanceFamille.enDirect ||
        EtatSeanceFamille.prolongee ||
        EtatSeanceFamille.horaireIncertain => true,
        _ => false,
      };

  /// La seance montree.
  final String? seanceId;

  /// Vrai quand le serveur dit l'enseignant dans la salle : « En direct » est
  /// alors vrai.
  final bool enseignantEnClasse;

  /// La seance dont on veut savoir si l'enseignant est en classe : de
  /// l'ouverture de l'avant-salle a la fin ; `null` sinon.
  String? get seanceASuivre => switch (etat) {
    EtatSeanceFamille.salleOuverte ||
    EtatSeanceFamille.enDirect ||
    EtatSeanceFamille.prolongee => seanceId,
    _ => null,
  };

  /// Pourquoi la seance annulee n'a pas lieu, pour la famille, quand le serveur
  /// le dit ; `null` pour une seance qui n'est pas annulee ou sans motif
  /// (l'ecran garde sa phrase).
  String? get raisonAnnulation =>
      etat == EtatSeanceFamille.annulee ||
          etat == EtatSeanceFamille.annuleeTardive
      ? motifAnnulation?.phrase(pour: LecteurMotif.famille)
      : null;

  /// L'etat de la seance (K2).
  final EtatSeanceFamille etat;

  /// Combien de temps avant le debut la salle s'ouvre (lu, jamais ecrit).
  final Duration ouvertureAvant;

  /// Vrai avant l'heure de debut (voir [AffichageSeance.depuis]).
  final bool avantDebut;

  /// Vrai apres l'heure de fin : il n'y a plus d'ouverture a verifier.
  final bool apresFin;

  /// L'ouverture ne se verifie pas : etat incertain, ou a venir sans compte a
  /// rebours (aucun instant serveur).
  bool get _incertain =>
      etat == EtatSeanceFamille.horaireIncertain ||
      (etat == EtatSeanceFamille.aVenir && restant == null);

  /// Vrai quand la ligne d'etat demande de recharger : l'heure du cours est
  /// la, et l'ouverture de la salle ne se verifie toujours pas (K-59).
  bool get aRecharger => _incertain && !avantDebut && !apresFin;

  /// Le texte de l'ouverture non verifiee : avant l'heure, quand le bouton
  /// parait ; a l'heure, quoi faire.
  String get _texteIncertain => avantDebut
      ? t.tuteur.accueil.horaireIncertainAvant(n: ouvertureAvant.inMinutes)
      : apresFin
      ? t.tuteur.accueil.horaireIncertainApres
      : t.tuteur.accueil.horaireIncertainPendant;

  /// Le temps avant le debut, seulement a venir ou salle ouverte ; jamais
  /// negatif.
  final Duration? restant;

  /// De T-20 a T-5, seule l'avant-salle est ouverte (essai de la camera et du
  /// micro) ; la classe ouvre a T-5. Les etiquettes le disent (« Essai possible
  /// »), jamais « Salle ouverte ».
  bool get essaiSeulement =>
      etat == EtatSeanceFamille.salleOuverte && seuleAvantSalleOuverte(restant);

  /// Le mot court de la phase « salle ouverte », juste a chaque minute.
  String get salleCourt => essaiSeulement
      ? t.avantSalle.phaseCourt
      : LibellesGroupe.salleOuverteCourt;

  /// L'heure de debut : rendue par le serveur, sinon celle de l'appareil.
  final String heure;

  /// La ville du fuseau du foyer, rendue par le serveur ; nulle sans heure
  /// serveur.
  final String? ville;

  /// Le fuseau lisible : « Heure de Riyad », ou « Heure de cet appareil ».
  final String fuseau;

  /// La date lisible : « Lundi 21 septembre ».
  final String date;

  /// La duree prevue, « 1 h 30 », affichee seule : ancree en interface de
  /// droite a gauche ([LibellesGroupe.dureeSeule]).
  final String duree;

  /// La meme duree, sans ancre : elle suit la date dans [dateEtDuree], ou
  /// l'heure dans la ligne du planning de la classe (« 18:10 · 45 min »).
  /// Jamais [duree] au milieu d'un libelle.
  final String dureeEnPhrase;

  /// « Lundi 21 septembre · 45 min » : la duree suit la date, l'ancre de sens
  /// n'a rien a faire au milieu du libelle.
  String get dateEtDuree => enTeteArabe(
    t.tuteur.accueil.dateEtDuree(date: date, duree: dureeEnPhrase),
  );

  /// L'heure dans le fuseau de la classe quand il differe, sinon `null`.
  final String? heureClasse;

  /// La classe de la seance, pour lire ses interlocuteurs ; `null` hors classe.
  final String? groupeId;

  /// Le debut de la seance, en UTC.
  final DateTime? debutUtc;

  /// L'heure du foyer et celle de la classe, deja rendues par le serveur.
  final HorlogeAffichee? horlogeFoyer;

  /// L'heure de la classe, deja rendue par le serveur.
  final HorlogeAffichee? horlogeClasse;

  /// Le debut a l'heure affichee ([heure]) : « Demain à » et les jours du compte
  /// a rebours se lisent a cette heure-la, comme sur la carte du rendez-vous.
  final DateTime? debutAffiche;

  /// L'instant de lecture, a la meme heure que [debutAffiche].
  DateTime? get _maintenantAffiche {
    final DateTime? utc = debutUtc;
    final DateTime? debut = debutAffiche;
    final Duration? r = restant;
    return utc == null || debut == null || r == null
        ? null
        : maintenantMural(utc.subtract(r), debutUtc: utc, debut: debut);
  }

  String get _compte => LibellesGroupe.compteARebours(
    restant!,
    debut: debutAffiche,
    maintenant: _maintenantAffiche,
    heureRendue: heure,
  );

  /// La ligne d'etat, sous l'heure : « Cours dans 3 h 28 », « Seance en
  /// direct », « Seance toujours en direct »... **Jamais de nombre negatif.**
  String get ligneEtat => switch (etat) {
    EtatSeanceFamille.aVenir => restant == null ? _texteIncertain : _compte,
    // Une salle ouverte se dit ouverte, meme sans compte a rebours.
    EtatSeanceFamille.salleOuverte =>
      restant == null ? LibellesGroupe.salleOuverteCourt : _compte,
    // « Séance en direct » seulement quand le serveur dit l'enseignant en
    // classe ; autrement, l'heure du cours est la, c'est tout ce qui est sur.
    EtatSeanceFamille.enDirect =>
      enseignantEnClasse
          ? t.classe.entree.enDirect
          : t.classe.entree.heureDuCours,
    // Meme regle apres l'heure de fin.
    EtatSeanceFamille.prolongee =>
      enseignantEnClasse
          ? LibellesGroupe.prolongee
          : t.classe.entree.tempsEcoule,
    EtatSeanceFamille.terminee => t.tuteur.accueil.seanceTerminee,
    EtatSeanceFamille.annulee => t.tuteur.accueil.seanceAnnulee,
    EtatSeanceFamille.annuleeTardive => t.tuteur.accueil.motifAnnuleeTard,
    EtatSeanceFamille.nonTenue ||
    EtatSeanceFamille.reportee => t.tuteur.accueil.seanceNonTenue,
    EtatSeanceFamille.horaireIncertain => _texteIncertain,
  };

  /// L'etat de seance a reconnaitre d'un coup d'oeil (en direct, annulee), ou
  /// `null`. Ces deux etats se montrent par [PastilleEtatSeance] et jamais par
  /// une `StatusPill` seule.
  EtatPastilleSeance? get etatPastille =>
      etat == EtatSeanceFamille.prolongee && !enseignantEnClasse
      ? null
      : etatPastilleDe(etat);

  /// La pastille a afficher pour cet etat : [PastilleEtatSeance] pour « En
  /// direct » et « Annulee », la `StatusPill` de [pastille] pour les autres,
  /// `null` quand l'etat n'en porte pas.
  Widget? get widgetPastille {
    final EtatPastilleSeance? seance = etatPastille;
    if (seance != null) {
      return PastilleEtatSeance(
        etat: seance,
        libelle: etat == EtatSeanceFamille.enDirect && !enseignantEnClasse
            ? t.etat.cestLHeure
            : null,
      );
    }
    final ({String libelle, TonEtat ton})? p = pastille;
    return p == null ? null : StatusPill(libelle: p.libelle, ton: p.ton);
  }

  /// La pastille d'etat, ou `null` quand l'etat n'en porte pas (a venir,
  /// horaire incertain : une pastille n'y dirait rien de sur).
  ({String libelle, TonEtat ton})? get pastille => switch (etat) {
    EtatSeanceFamille.salleOuverte => (
      libelle: salleCourt,
      ton: essaiSeulement ? TonEtat.neutre : TonEtat.succes,
    ),
    // « En direct » seulement quand le serveur dit l'enseignant en classe.
    EtatSeanceFamille.enDirect when !enseignantEnClasse => (
      libelle: t.etat.cestLHeure,
      ton: TonEtat.succes,
    ),
    EtatSeanceFamille.prolongee when !enseignantEnClasse => (
      libelle: t.classe.entree.tempsEcoule,
      ton: TonEtat.neutre,
    ),
    EtatSeanceFamille.enDirect || EtatSeanceFamille.prolongee => (
      libelle: LibellesGroupe.enDirect,
      ton: TonEtat.succes,
    ),
    EtatSeanceFamille.annulee || EtatSeanceFamille.annuleeTardive => (
      libelle: t.tuteur.accueil.pastilleAnnulee,
      ton: TonEtat.alerte,
    ),
    EtatSeanceFamille.nonTenue || EtatSeanceFamille.reportee => (
      libelle: t.tuteur.accueil.pastilleNonTenue,
      ton: TonEtat.avertissement,
    ),
    EtatSeanceFamille.terminee => (
      libelle: t.tuteur.accueil.pastilleTerminee,
      ton: TonEtat.neutre,
    ),
    EtatSeanceFamille.aVenir || EtatSeanceFamille.horaireIncertain => null,
  };

  /// Le sous-libelle court du selecteur de profils.
  String get etatCourt {
    final e = t.tuteur.accueil.etatCourt;
    return switch (etat) {
      _ when absenceADire => t.absenceEleve.carte,
      EtatSeanceFamille.enDirect when !enseignantEnClasse => t.etat.cestLHeure,
      EtatSeanceFamille.prolongee when !enseignantEnClasse =>
        t.classe.entree.tempsEcoule,
      EtatSeanceFamille.enDirect ||
      EtatSeanceFamille.prolongee => LibellesGroupe.enDirect,
      EtatSeanceFamille.salleOuverte =>
        essaiSeulement ? t.avantSalle.phaseCourt : e.salleOuverte,
      EtatSeanceFamille.aVenir => _dans(),
      EtatSeanceFamille.annulee ||
      EtatSeanceFamille.annuleeTardive => e.annulee,
      EtatSeanceFamille.nonTenue || EtatSeanceFamille.reportee => e.nonTenue,
      EtatSeanceFamille.terminee => e.terminee,
      EtatSeanceFamille.horaireIncertain => e.prevue,
    };
  }

  /// Le point de statut du selecteur, toujours double par [etatCourt].
  PointStatut get point => switch (etat) {
    _ when absenceADire => PointStatut.neutre,
    EtatSeanceFamille.salleOuverte when essaiSeulement => PointStatut.neutre,
    // Le point dit la meme chose que le mot : « Temps prévu écoulé ».
    EtatSeanceFamille.prolongee when !enseignantEnClasse => PointStatut.neutre,
    EtatSeanceFamille.enDirect ||
    EtatSeanceFamille.prolongee ||
    EtatSeanceFamille.salleOuverte => PointStatut.succes,
    EtatSeanceFamille.aVenir => PointStatut.attention,
    EtatSeanceFamille.annulee ||
    EtatSeanceFamille.annuleeTardive ||
    EtatSeanceFamille.nonTenue ||
    EtatSeanceFamille.reportee => PointStatut.alerte,
    EtatSeanceFamille.terminee ||
    EtatSeanceFamille.horaireIncertain => PointStatut.neutre,
  };

  String _dans() {
    final e = t.tuteur.accueil.etatCourt;
    final Duration? restant = this.restant;
    if (restant == null) {
      return e.prevue;
    }
    // Le formateur unique (directeur, 30/10/2026), avec les mots courts du
    // selecteur : « Demain à 18:00 », puis « Dans 4 j ». COM-RC tour 7
    // (lot L) : arrondi au superieur, comme l'heure affichee ; jamais moins
    // d'une minute.
    return LibellesGroupe.compteAReboursAvec(
      restant,
      debut: debutAffiche,
      maintenant: _maintenantAffiche,
      heureRendue: heure,
      textes: (
        imminent: () => LibellesGroupe.insecable(e.dansMinutes(minutes: 1)),
        minutes: (int m) => LibellesGroupe.insecable(e.dansMinutes(minutes: m)),
        heures: (int h, String m) =>
            LibellesGroupe.insecable(e.dansHeures(heures: h, minutes: m)),
        demain: (String heure) =>
            LibellesGroupe.insecable(t.cartesEleve.demainA(heure: heure)),
        jours: (int j) => LibellesGroupe.insecable(e.dansJours(jours: j)),
      ),
    );
  }
}

/// Vrai quand [horloge] (l'horloge de la classe, calculee au serveur) ouvre la
/// porte de la salle pour la meme occurrence que [seance] : meme seance, ou
/// meme debut. Pure.
bool horlogeConfirmeLaPorte(SessionClockVM? horloge, SeanceFamille seance) =>
    horloge != null &&
    horloge.rejoindreOuvert &&
    (horloge.sessionId == seance.seanceId ||
        horloge.debutUtc.toUtc() == seance.debutUtc.toUtc());

/// L'etat famille d'une phase de l'horloge serveur. Pure.
EtatSeanceFamille etatDePhase(PhaseSeance phase) => switch (phase) {
  PhaseSeance.avantFenetre => EtatSeanceFamille.aVenir,
  PhaseSeance.salleOuverte ||
  PhaseSeance.attenteAvantT0 => EtatSeanceFamille.salleOuverte,
  PhaseSeance.enCours => EtatSeanceFamille.enDirect,
  PhaseSeance.prolongee => EtatSeanceFamille.prolongee,
  PhaseSeance.terminee => EtatSeanceFamille.terminee,
};

/// Les cles des lignes de seance, communes a l'Accueil et a la classe (tests).
abstract final class ClesSeance {
  /// Le lien « Recharger ».
  static const Key recharger = ValueKey<String>('bloc-seance-recharger');

  /// Pour qui est la classe.
  static const Key public = ValueKey<String>('bloc-seance-public');

  /// Le rang « Seance 14 ».
  static const Key numero = ValueKey<String>('bloc-seance-numero');

  /// Pourquoi la seance est annulee.
  static const Key motif = ValueKey<String>('bloc-seance-motif');
}

/// Le filet horizontal qui separe deux sujets dans une meme carte : une ligne
/// `contourCarte`, sans marge propre.
class FiletHorizontal extends StatelessWidget {
  /// Cree le filet.
  const FiletHorizontal({super.key});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: palette.contourCarte.asBorderSide()),
      ),
      child: const SizedBox(width: double.infinity),
    );
  }
}

/// Le conseil d'appareil, discret : « Tablette ou ordinateur conseille. »
class ConseilAppareil extends StatelessWidget {
  /// Cree le conseil.
  const ConseilAppareil({super.key});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return _LigneIcone(
      icone: AppIcons.tabletteOuOrdinateur,
      texte: LibellesGroupe.conseilAppareil,
      style: palette.inkMuted.applyTo(textes.bodyMedium ?? const TextStyle()),
      encreIcone: palette.inkMuted,
    );
  }
}

class _LigneIcone extends StatelessWidget {
  const _LigneIcone({
    required this.icone,
    required this.texte,
    required this.style,
    required this.encreIcone,
  });

  final AppIcon icone;
  final String texte;
  final TextStyle style;
  final AppInkColor encreIcone;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      ExcludeSemantics(
        child: IconTheme(
          data: encreIcone.asIconTheme(size: AppSpacing.xxl),
          child: Icon(icone.repos),
        ),
      ),
      Ecart.hMd,
      // Le conseil d'appareil, encore sans traduction arabe, garde son point en
      // fin de phrase (jamais « .téléphone »).
      Expanded(
        child: Text(
          isolerSiAutreSens(texte, Directionality.of(context)),
          style: style,
        ),
      ),
    ],
  );
}
