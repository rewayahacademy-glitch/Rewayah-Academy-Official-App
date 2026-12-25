import 'package:flutter/foundation.dart';

import '../i18n/elision.dart';
import '../i18n/isolat_bidi.dart';
import '../i18n/strings.g.dart';
import '../tc_groupe/libelles_tc_groupe.dart';
import '../video/pre_vol.dart' show seuleAvantSalleOuverte;
import 'mon_horloge.dart';
import 'session_clock_vm.dart';

/// Qui regarde l'emplacement d'entree.
enum RoleEntree {
  /// Eleve en interface standard.
  eleve,

  /// Eleve en Interface guidee.
  eleveGuide,

  /// Enseignant : « Rejoindre la salle », par la preparation.
  enseignant,
}

/// Les etats de l'emplacement d'entree unique (regle R4).
enum EtatEntree {
  /// Avant l'ouverture de la fenetre : « Cours dans ... ».
  aVenir,

  /// Fenetre ouverte : « Rejoindre » ou « Preparer l'entree ».
  fenetreOuverte,

  /// La preparation (pre-vol) est en cours pour cette seance.
  preparation,

  /// Deja dans la salle avant T0 : aucun temps academique consomme.
  attente,

  /// De T0 a la fermeture, prolongation comprise.
  enDirect,

  /// Seance close.
  terminee,

  /// Seance annulee.
  annulee,

  /// Aucune occurrence connue.
  aucune,

  /// Hors ligne, ou information de seance illisible.
  indisponible,
}

/// Bouton ou ligne d'etat : jamais un bouton grise (R4, revue UX n° 1).
enum FormeEntree {
  /// Un bouton principal (hauteur 52 reservee dans tous les etats).
  bouton,

  /// Une ligne d'etat : texte et icone, ni focalisable, ni « desactive ».
  ligne,
}

/// Ce que montre l'emplacement d'entree pour un role, a un instant.
///
/// **Modele pur, sans widget.** Le temps vient exclusivement de
/// [SessionClockVM] (R5) : aucune duree en dur, aucun minuteur, aucun
/// `DateTime.now()`. Un saut d'horloge se traite en recalculant avec le nouvel
/// instant ; il n'y a aucun compteur a reprendre.
@immutable
class EmplacementEntree {
  /// Cree un emplacement deja resolu. Preferer [EmplacementEntree.pour].
  const EmplacementEntree({
    required this.role,
    required this.etat,
    required this.forme,
    required this.libelle,
    required this.annonce,
    this.libelleLecteur,
    this.detail,
    this.avisDst,
    this.reessayer = false,
    this.essaiSeulement = false,
  });

  /// Le meme emplacement, sans sa phrase d'etat au-dessus du bouton : la carte
  /// la dit deja ailleurs. L'annonce au lecteur d'ecran reste.
  EmplacementEntree sansDetail() => EmplacementEntree(
    role: role,
    etat: etat,
    forme: forme,
    libelle: libelle,
    annonce: annonce,
    libelleLecteur: libelleLecteur,
    avisDst: avisDst,
    reessayer: reessayer,
    essaiSeulement: essaiSeulement,
  );

  /// Resout l'emplacement depuis l'horloge de seance (source unique du temps).
  ///
  /// [horloge] `null` : aucune occurrence connue. [horsLigne] et
  /// [lectureEchouee] priment sur le temps : sans information fiable, on ne
  /// propose pas d'entrer. [annulee] vient du serveur. [preparationEnCours]
  /// est vrai pendant le pre-vol de cette seance. [accesInverifiable] est
  /// vrai quand la fenetre est ouverte mais qu'aucune seance n'est
  /// materialisee (aucun `sessionId`) : on ne peut pas y entrer.
  /// [tutoiement] est vrai pour l'eleve mineur en Mode Accessibilite (MA4) :
  /// les phrases qui s'adressent a lui le tutoient ; un adulte est vouvoye.
  /// [enseignantEnClasse] : le serveur dit l'enseignant dans la salle.
  factory EmplacementEntree.pour({
    required RoleEntree role,
    required SessionClockVM? horloge,
    required String nomClasse,
    bool annulee = false,
    bool horsLigne = false,
    bool lectureEchouee = false,
    bool preparationEnCours = false,
    bool accesInverifiable = false,
    bool tutoiement = false,
    bool enseignantEnClasse = false,
  }) {
    final String? dst = _avisDst(horloge?.noticeDst);
    if (horsLigne || lectureEchouee) {
      final String texte = horsLigne
          ? (tutoiement
                ? t.accessibilite.tutoiement.horsLigne
                : t.classe.entree.horsLigne)
          : t.classe.entree.indisponible;
      return EmplacementEntree(
        role: role,
        etat: EtatEntree.indisponible,
        forme: FormeEntree.ligne,
        libelle: texte,
        annonce: texte,
        reessayer: true,
        avisDst: dst,
      );
    }
    if (annulee) {
      return _ligne(role, EtatEntree.annulee, t.classe.entree.annulee, dst);
    }
    if (horloge == null) {
      return _ligne(role, EtatEntree.aucune, t.classe.entree.aucune, null);
    }
    final Duration reste = _positif(horloge.restant);
    final bool imminent = reste.inMinutes <= 0;
    final bool enseignant = role == RoleEntree.enseignant;
    final String duree = LibellesGroupe.dureeLisible(reste);
    switch (horloge.phase) {
      case PhaseSeance.avantFenetre:
        return EmplacementEntree(
          role: role,
          etat: EtatEntree.aVenir,
          forme: FormeEntree.ligne,
          libelle: imminent
              ? t.classe.entree.coursImminent
              : role == RoleEntree.enseignant
              ? dansEnseignant(reste, chezMoi(horloge.debutUtc))
              : _coursDans(reste, chezMoi(horloge.debutUtc)),
          annonce: t.classe.entree.annonce.aVenir,
          avisDst: dst,
        );
      case PhaseSeance.terminee:
        return _ligne(role, EtatEntree.terminee, t.classe.entree.terminee, dst);
      case PhaseSeance.salleOuverte ||
          PhaseSeance.attenteAvantT0 ||
          PhaseSeance.enCours ||
          PhaseSeance.prolongee:
        break;
    }
    if (preparationEnCours) {
      return _ligne(
        role,
        EtatEntree.preparation,
        t.classe.entree.preparation,
        dst,
      );
    }
    // Fenetre ouverte sans seance materialisee : rien ne permet d'entrer. Ni
    // bouton grise, ni bouton muet : la ligne d'etat et « Reessayer » (R4).
    if (accesInverifiable) {
      final String texte = t.classe.entree.accesInverifiable;
      return EmplacementEntree(
        role: role,
        etat: EtatEntree.indisponible,
        forme: FormeEntree.ligne,
        libelle: texte,
        annonce: texte,
        reessayer: true,
        avisDst: dst,
      );
    }
    // « Séance en direct » serait faux quand l'enseignant est en retard :
    // l'eleve ne le lit que si le serveur dit l'enseignant en classe.
    // Autrement, l'heure du cours, toujours vraie.
    final String heureDuCours = enseignant || enseignantEnClasse
        ? t.classe.entree.enDirect
        : t.classe.entree.heureDuCours;
    return switch (horloge.phase) {
      PhaseSeance.attenteAvantT0 => _bouton(
        role,
        EtatEntree.attente,
        nomClasse,
        detail: tutoiement
            ? (imminent
                  ? t.accessibilite.tutoiement.attenteImminent
                  : phraseAvecValeur(
                      (String d) =>
                          t.accessibilite.tutoiement.attente(duree: d),
                      duree,
                    ))
            : imminent
            ? t.classe.entree.attenteImminent
            : phraseAvecValeur(
                (String d) => t.classe.entree.attente(duree: d),
                duree,
              ),
        annonce: tutoiement
            ? t.accessibilite.tutoiement.annonceAttente
            : t.classe.entree.annonce.attente,
        dst: dst,
      ),
      // Pendant la seance, le temps restant jusqu'a la fin prevue, sur toutes
      // les cartes qui lisent cet emplacement (Journee de l'enseignant, Accueil
      // de l'adulte, Ma classe). Le minuteur de l'ecran avance a chaque minute
      // pleine (`CadenceSeance`).
      PhaseSeance.enCours => _bouton(
        role,
        EtatEntree.enDirect,
        nomClasse,
        detail: horloge.restant == null
            ? heureDuCours
            : LibellesGroupe.joindre(
                heureDuCours,
                LibellesGroupe.tempsRestant(horloge.restant!),
              ),
        annonce: heureDuCours,
        dst: dst,
      ),
      // Jamais de nombre negatif, « Temps prevu ecoule ».
      PhaseSeance.prolongee => _bouton(
        role,
        EtatEntree.enDirect,
        nomClasse,
        // Apres l'heure de fin, « Séance en direct » seulement si l'enseignant
        // est encore la.
        detail: enseignant || enseignantEnClasse
            ? LibellesGroupe.joindre(
                t.classe.entree.enDirect,
                t.classe.entree.tempsEcoule,
              )
            : t.classe.entree.tempsEcoule,
        annonce: enseignant || enseignantEnClasse
            ? t.classe.entree.enDirect
            : t.classe.entree.tempsEcoule,
        dst: dst,
      ),
      _ => _bouton(
        role,
        EtatEntree.fenetreOuverte,
        nomClasse,
        detail: imminent
            ? t.classe.entree.salleOuverteImminent
            // Avant T-5, c'est l'avant-salle (essai de la camera et du micro) ;
            // la salle ouvre 5 minutes avant. Pas pour l'enseignant, dont la
            // salle s'ouvre avec l'avant-salle.
            : seuleAvantSalleOuverte(reste, enseignant: enseignant)
            ? phraseAvecValeur(
                // L'eleve en Interface guidee est tutoye.
                (String d) => tutoiement
                    ? t.avantSalle.tu.entreeEssai(duree: d)
                    : t.avantSalle.entreeEssai(duree: d),
                duree,
              )
            : phraseAvecValeur(
                (String d) => t.classe.entree.salleOuverte(duree: d),
                duree,
              ),
        annonce:
            seuleAvantSalleOuverte(reste, enseignant: enseignant) && !imminent
            ? t.avantSalle.haloTitre
            : t.classe.entree.annonce.fenetreOuverte,
        dst: dst,
        essaiSeulement:
            !imminent && seuleAvantSalleOuverte(reste, enseignant: enseignant),
      ),
    };
  }

  /// Qui regarde.
  final RoleEntree role;

  /// L'etat.
  final EtatEntree etat;

  /// Bouton ou ligne d'etat.
  final FormeEntree forme;

  /// Le texte visible : libelle du bouton, ou texte de la ligne d'etat.
  final String libelle;

  /// Le libelle du bouton pour le lecteur d'ecran, `null` pour une ligne.
  final String? libelleLecteur;

  /// La phrase d'etat qui accompagne le bouton (decompte compris).
  final String? detail;

  /// Le texte annonce (region live polie) **aux seuls changements d'etat** :
  /// jamais de decompte dedans. Voir [annonceDepuis].
  final String annonce;

  /// La notice de changement d'heure, sous les heures, au-dessus de
  /// l'emplacement (revue UX n° 15). `null` sans transition qui deplace
  /// l'heure.
  final String? avisDst;

  /// Vrai quand « Reessayer » occupe l'emplacement (hors ligne, lecture).
  final bool reessayer;

  /// Vrai de T-20 a T-5, quand le bouton mene a l'avant-salle (essai de la
  /// camera et du micro) et que la classe n'est pas encore ouverte.
  final bool essaiSeulement;

  /// Vrai quand l'emplacement est un bouton.
  bool get estBouton => forme == FormeEntree.bouton;

  /// Le texte a annoncer en passant de [precedent] a cet emplacement, ou
  /// `null` quand l'etat n'a pas change (le decompte seul ne s'annonce pas).
  /// C1-FENETRE : le passage de l'avant-salle a la salle ouverte (T-5) est un
  /// changement d'etat, annonce une fois, a la place de l'annonce precedente.
  String? annonceDepuis(EmplacementEntree? precedent) =>
      precedent == null ||
          precedent.etat != etat ||
          precedent.essaiSeulement != essaiSeulement
      ? annonce
      : null;

  static EmplacementEntree _ligne(
    RoleEntree role,
    EtatEntree etat,
    String texte,
    String? dst,
  ) => EmplacementEntree(
    role: role,
    etat: etat,
    forme: FormeEntree.ligne,
    libelle: texte,
    annonce: texte,
    avisDst: dst,
  );

  static EmplacementEntree _bouton(
    RoleEntree role,
    EtatEntree etat,
    String nomClasse, {
    required String detail,
    required String annonce,
    required String? dst,
    bool essaiSeulement = false,
  }) {
    final bool enseignant = role == RoleEntree.enseignant;
    return EmplacementEntree(
      role: role,
      etat: etat,
      forme: FormeEntree.bouton,
      // De T-20 a T-5, le bouton dit ce qu'il fait (essayer la camera et le
      // micro) ; a T-5, il redevient « Rejoindre la salle ».
      libelle: essaiSeulement
          ? t.avantSalle.essayerBouton
          : enseignant
          ? t.enseignant.journee.rejoindreSalle
          : t.classe.entree.rejoindre,
      libelleLecteur: essaiSeulement
          ? t.avantSalle.essayerLecteur(classe: nomClasse)
          : enseignant
          ? t.enseignant.journee.rejoindreSalleLecteur(classe: nomClasse)
          : t.classe.entree.rejoindreLecteur(deClasse: deDevant(nomClasse)),
      detail: detail,
      annonce: annonce,
      avisDst: dst,
      essaiSeulement: essaiSeulement,
    );
  }

  static Duration _positif(Duration? d) =>
      d == null || d.isNegative ? Duration.zero : d;

  static String? _avisDst(NoticeDst? notice) =>
      notice == null || !notice.deplaceLHeure
      ? null
      : t.classe.entree.dst(
          avant: notice.heureAvantRendue,
          apres: notice.heureApresRendue,
        );
}

/// Le compte a rebours de l'eleve et du tuteur : « Cours dans 3 h 28 », puis,
/// au-dela du jour, « Cours demain a 19:00 » ou « Cours dans 4 jours », jamais
/// « Cours dans 110 h 14 ». [debut] : l'heure du profil, jamais celle de
/// l'appareil. Chaque valeur passe par [phraseAvecValeur] (« الدرس بعد 3 h 28
/// », jamais « h 28 3 »).
String _coursDans(Duration reste, DateTime debut) {
  // Sous le jour, la duree reste celle d'avant (a la minute, tronquee) : seul
  // le franchissement du jour change de mot.
  final String duree = LibellesGroupe.dureeLisible(reste);
  String sousLeJour() => phraseAvecValeur(
    (String d) => t.classe.entree.coursDans(duree: d),
    duree,
  );
  return LibellesGroupe.compteAReboursAvec(
    reste,
    debut: debut,
    textes: (
      imminent: () => t.classe.entree.coursImminent,
      minutes: (int _) => sousLeJour(),
      heures: (int _, String _) => sousLeJour(),
      demain: (String heure) => phraseAvecValeur(
        (String h) => t.classe.entree.coursDemainA(heure: h),
        heure,
      ),
      jours: (int j) => t.classe.entree.coursDansJours(jours: j),
    ),
  );
}

/// La ligne de contexte de l'enseignant, au format d'E11 : « Dans 1 h 24 », et
/// non « Cours dans 1 h 24 ».
///
/// Le formateur unique ([LibellesGroupe.compteAReboursAvec]) avec les mots de
/// l'enseignant : au-dela du jour, « Demain a 19:00 » ou « Dans 4 jours »,
/// jamais « Dans 116 h 52 ». [debut] : l'heure locale du cours.
String dansEnseignant(Duration reste, DateTime debut) =>
    LibellesGroupe.compteAReboursAvec(
      reste,
      debut: debut,
      textes: (
        imminent: () => t.enseignant.journee.minuteurImminent,
        minutes: (int m) => LibellesGroupe.insecable(
          t.enseignant.journee.minuteurMinutes(minutes: m),
        ),
        heures: (int h, String m) => LibellesGroupe.insecable(
          t.enseignant.journee.minuteurHeures(heures: h, minutes: m),
        ),
        demain: (String heure) => LibellesGroupe.insecable(
          t.enseignant.journee.minuteurDemain(heure: heure),
        ),
        jours: (int j) => LibellesGroupe.insecable(
          t.enseignant.journee.minuteurJours(jours: j),
        ),
      ),
    );
