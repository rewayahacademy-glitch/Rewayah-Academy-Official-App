/// CY-E1 : les mots de la page « Demandes de creneaux ». Rien n'est calcule :
/// les jours, les heures, l'attente et les nombres viennent du serveur ; ces
/// fonctions ne font que les dire.
library;

import '../../core/gestion_eleves/port_demandes_creneaux.dart';
import '../../core/i18n/dates_appareil.dart' show dateDansLaPhrase;
import '../../core/i18n/isolat_bidi.dart' show enTeteArabe;
import '../../core/i18n/strings.g.dart';
import '../../core/offres/offre_horaire.dart' show LangueCours;
import '../../core/offres/vitrine.dart' show CoteVitrine;
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/apercu_creneau.dart' show fuseauAcademieDefaut;
import '../../core/tc_horloge/creneau_chez_moi.dart'
    show creneauDansFuseau, fuseauVuConnu, maintenantDesCreneaux;
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../core/tc_horloge/mon_horloge.dart' show chezMoi, horlogeAcademie;
import '../parcours_offres/libelles_vitrine.dart'
    show
        joindre,
        libelleHeureVitrine,
        libelleJourVitrine,
        libelleTranche,
        majuscule,
        nomLangueVitrine,
        phrasePublic;
import '../suivi_foyer/filtres_historique.dart' show heureMinute;

/// « Mardi, jeudi, samedi à 19:00 » ; des heures differentes : « Mardi
/// 19:00, jeudi 20:00 ». Vide sans creneau.
String creneauEnMots(List<JourHeure> creneau) {
  if (creneau.isEmpty) return '';
  final bool memeHeure = creneau.every(
    (JourHeure c) =>
        c.heure == creneau.first.heure && c.minute == creneau.first.minute,
  );
  if (memeHeure) {
    return LibellesGroupe.insecable(
      t.cy.jourHeure(
        jours: majuscule(
          joindre(creneau.map((JourHeure c) => libelleJourVitrine(c.jour))),
        ),
        heure: libelleHeureVitrine(creneau.first.heure, creneau.first.minute),
      ),
    );
  }
  return majuscule(
    joindre(
      creneau.map(
        (JourHeure c) =>
            '${libelleJourVitrine(c.jour)} ${libelleHeureVitrine(c.heure, c.minute)}',
      ),
    ),
  );
}

/// Le creneau chez la famille, puis a La Mecque, sur deux lignes (directeur,
/// 31/12/2026). L'horloge de La Mecque se calcule depuis le fuseau de la famille
/// ([fuseauxDesCreneaux] le lit une fois) ; tant qu'il n'est pas lu, sa ligne se
/// tait. Sans creneau de famille, l'heure de Paris du serveur.
String creneauDeuxHeures(
  List<JourHeure> famille,
  String? fuseau, {
  List<JourHeure> paris = const <JourHeure>[],
}) {
  if (famille.isEmpty) {
    return paris.isEmpty ? '' : t.cy.aParis(creneau: creneauEnMots(paris));
  }
  final List<JourHeure> mecque = creneauALaMecque(famille, fuseau);
  return <String>[
    t.cy.chezFamille(creneau: creneauEnMots(famille)),
    if (mecque.isNotEmpty) t.cy.aLaMecque(creneau: creneauEnMots(mecque)),
  ].join('\n');
}

/// Les memes cours a l'heure de La Mecque ; vide quand le fuseau de la famille
/// n'est pas lu ou que le calcul n'est pas sur.
List<JourHeure> creneauALaMecque(List<JourHeure> famille, String? fuseau) {
  final FuseauVu? origine = fuseau == null ? null : fuseauVuConnu(fuseau);
  if (origine == null) return const <JourHeure>[];
  final List<JourHeure> lus = <JourHeure>[
    for (final JourHeure c in famille)
      if (creneauDansFuseau(
            jour: c.jour,
            heure: c.heure,
            minute: c.minute,
            origine: origine,
            // La Mecque n'a jamais de changement d'heure.
            vers:
                horlogeAcademie ??
                const FuseauVu(
                  fuseau: fuseauAcademieDefaut,
                  decalage: Duration(hours: 3),
                ),
            maintenant: maintenantDesCreneaux(),
          )
          case (:final int jour, :final int heure, :final int minute))
        JourHeure(jour: jour, heure: heure, minute: minute),
  ];
  return lus.length == famille.length ? lus : const <JourHeure>[];
}

/// « Filles de 6 a 9 ans », « Adultes » : le cote, puis la tranche.
String publicEnMots(PublicDemande p) {
  final String? cote = phrasePublic(CoteVitrine.depuisSql(p.cote));
  final String? tranche = libelleTranche(p.tranche);
  if (cote != null && tranche != null) {
    return t.vitrine.publicDe(public: cote, tranche: tranche);
  }
  return cote ??
      tranche ??
      switch (p.typePublic) {
        'adulte' => t.cy.filtres.adultes,
        'enfant' => t.cy.filtres.enfants,
        _ => '',
      };
}

/// Le nom de la langue, jamais son code (« Français »).
String langueEnMots(String? code, List<LangueCours> lues) =>
    majuscule(nomLangueVitrine(code, lues) ?? '');

/// D'ou vient la demande, dans la langue de l'ecran (le serveur ne rend ses
/// mots qu'en francais : ils ne servent que pour une source inconnue).
String sourceEnMots(LigneDemandeCreneau l) => switch (l.source) {
  _ when l.individuel != null => t.choixCours.individuel,
  'personnalisee' => t.cy.sources.personnalisee,
  'offre' => t.cy.sources.offre,
  'classe' => t.cy.sources.classe,
  'avant_vitrine' => t.cy.sources.avantVitrine,
  _ => l.sourceMots ?? '',
};

/// L'attente : « 35 min », « 5 h », « 3 j ».
String attenteEnMots(int? minutes) {
  if (minutes == null) return '';
  if (minutes < 60) {
    return LibellesGroupe.insecable(t.cy.ligne.minutes(n: minutes));
  }
  if (minutes < 48 * 60) {
    return LibellesGroupe.insecable(t.cy.ligne.heures(n: minutes ~/ 60));
  }
  return LibellesGroupe.insecable(t.cy.ligne.jours(n: minutes ~/ (24 * 60)));
}

/// Une date courte, au jour que l'ecran montre ([chezMoi]) : « mardi 1 decembre ».
String dateCourte(DateTime d) {
  final DateTime l = chezMoi(d);
  return enTeteArabe(
    t.commun.dates.jourDate(
      jour: t.commun.dates.jours[l.weekday - 1],
      numero: l.day,
      mois: t.commun.dates.mois[l.month - 1],
    ),
  );
}

/// La meme date au milieu d'une phrase (« Zakaria, le dimanche 29 novembre », «
/// avant le mardi 1 decembre ») : en francais, le jour prend une minuscule ;
/// l'anglais garde sa majuscule, l'arabe n'en a pas.
String dateDansPhrase(DateTime d) => dateDansLaPhrase(dateCourte(d));

/// L'etat du cycle, en mots.
String etatEnMots(EtatCycle e) => switch (e) {
  EtatCycle.aTraiter => t.cy.etats.aTraiter,
  EtatCycle.priseEnCharge => t.cy.etats.priseEnCharge,
  EtatCycle.contreProposee => t.cy.etats.contreProposee,
  EtatCycle.placee => t.cy.etats.placee,
  EtatCycle.fermee => t.cy.etats.fermee,
};

/// La phrase d'etat d'une demande, la meme sur la ligne de la liste et sur la
/// page de la demande : qui la suit, depuis quand (« Prise en charge par Nadia
/// B., le mardi 1 decembre a 06:35 ») ; « A traiter : personne ne suit encore
/// cette demande » ; sinon l'etat en mots.
String phraseEtatDemande(LigneDemandeCreneau l) {
  final PriseEnCharge? p = l.priseEnCharge;
  final String? prise = p == null || p.nom.isEmpty
      ? null
      : phrasePriseEnCharge(p);
  if (l.etat == EtatCycle.aTraiter && prise == null) {
    return t.cy.detail.phraseATraiter;
  }
  if (l.etat == EtatCycle.priseEnCharge && prise != null) return prise;
  // La prise en charge reste ecrite sur la demande pour toujours, apres la
  // contre-proposition, le placement ou la fermeture.
  return prise == null ? etatEnMots(l.etat) : '${etatEnMots(l.etat)} · $prise';
}

/// « Prise en charge par X, le … a …. » : qui, depuis quand, en une phrase.
String phrasePriseEnCharge(PriseEnCharge p) {
  final DateTime? le = p.le;
  return le == null
      ? '${etatEnMots(EtatCycle.priseEnCharge)} · ${p.nom}'
      : t.cy.detail.phrasePrise(
          nom: p.nom,
          date: dateDansPhrase(le),
          heure: heureMinute(chezMoi(le)),
        );
}

/// Le filtre d'etat, en mots.
String filtreEnMots(FiltreEtatDemandes f) => switch (f) {
  FiltreEtatDemandes.aTraiter => t.cy.etats.aTraiter,
  FiltreEtatDemandes.avantVitrine => t.cy.etats.avantVitrine,
  FiltreEtatDemandes.priseEnCharge => t.cy.etats.priseEnCharge,
  FiltreEtatDemandes.contreProposee => t.cy.etats.contreProposee,
  FiltreEtatDemandes.vivantes => t.cy.etats.vivantes,
  FiltreEtatDemandes.individuelles => t.cy.individuel.filtre,
  FiltreEtatDemandes.placee => t.cy.etats.placee,
  FiltreEtatDemandes.fermee => t.cy.etats.fermee,
  FiltreEtatDemandes.toutes => t.cy.etats.toutes,
};

/// Le nom de l'eleve d'une ligne, ou « Eleve sans nom ».
String nomEleve(LigneDemandeCreneau l) {
  final String nom = <String>[
    if (l.prenom case final String p when p.trim().isNotEmpty) p.trim(),
    if (l.nom case final String n when n.trim().isNotEmpty) n.trim(),
  ].join(' ');
  return nom.isEmpty ? t.cy.ligne.sansNom : nom;
}

/// Le prenom seul, pour les phrases (« Demande de Yusuf »).
String prenomEleve(LigneDemandeCreneau l) =>
    (l.prenom ?? '').trim().isEmpty ? t.cy.ligne.sansNom : l.prenom!.trim();
