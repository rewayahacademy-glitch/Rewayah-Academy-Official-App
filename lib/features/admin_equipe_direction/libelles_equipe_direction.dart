// GESTION-ELEVES, V1-E-EQUIPE : les mots de la page « Equipe de la direction ».
// Un code serveur (`inscriptions.voir`, `fuite_signalee`, `deja_invite`) ne
// s'affiche jamais : il devient une phrase par la table de traduction ; un code
// que cette version ne connait pas devient « une autre capacite », « une autre
// alerte », jamais le code.
library;

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/gestion_eleves/modeles_equipe_direction.dart';
import '../../core/gestion_eleves/port_contacts_masques.dart'
    show DecisionContact;
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';

String? _cle(String cle) {
  final Object? v = t.$meta.getTranslation(cle);
  return v is String ? v : null;
}

/// Le titre d'une rubrique du catalogue (« Inscriptions », « Argent »...).
String libelleRubrique(String rubrique) =>
    _cle('ge.equipe.capacites.rubriques.$rubrique.titre') ??
    t.ge.equipe.capacites.rubriques.autre.titre;

/// Le titre d'une capacite : un verbe et son objet (« Decider une inscription »).
String titreCapacite(String code) =>
    _cle(_cleCapacite(code, 'titre')) ?? t.ge.equipe.capacites.inconnue.titre;

/// Ce que permet une capacite, en une phrase.
String aideCapacite(String code) =>
    _cle(_cleCapacite(code, 'aide')) ?? t.ge.equipe.capacites.inconnue.aide;

String _cleCapacite(String code, String champ) {
  final int i = code.indexOf('.');
  if (i < 0) return 'ge.equipe.capacites.inconnue.$champ';
  return 'ge.equipe.capacites.rubriques.${code.substring(0, i)}.'
      '${code.substring(i + 1)}.$champ';
}

/// Le role d'une personne de l'equipe, en mot.
String libelleRoleCollaborateur(String role) =>
    _cle('ge.equipe.roles.$role') ?? t.ge.equipe.roles.associe;

/// Le nom d'un evenement d'alerte, en phrase.
String libelleEvenement(String evenement) =>
    _cle('ge.equipe.alertes.evenements.$evenement') ??
    t.ge.equipe.alertes.evenements.autre;

/// A qui va l'alerte, en mots.
String libelleModeRoutage(ModeRoutage m) =>
    _cle('ge.equipe.alertes.modes.${m.code}') ??
    t.ge.equipe.alertes.modes.responsable_puis_capacite;

/// Quand choisir ce mode.
String aideModeRoutage(ModeRoutage m) =>
    _cle('ge.equipe.alertes.modesAide.${m.code}') ?? '';

/// La date courte d'une decision : `29/11/2026`.
String dateCourte(DateTime d) {
  final DateTime l = d.toLocal();
  return '${l.day.toString().padLeft(2, '0')}/'
      '${l.month.toString().padLeft(2, '0')}/${l.year}';
}

/// Le nom d'un collaborateur, ou le mot « sans nom » (jamais vide).
String nomAffiche(LigneCollaborateur l) =>
    l.nomComplet.isEmpty ? libelleRoleCollaborateur(l.role) : l.nomComplet;

/// La phrase d'un refus ou d'un echec, en mots : jamais le texte du serveur,
/// jamais « connexion » pour un refus.
String messageErreurEquipeDirection(Object e) {
  final r = t.ge.equipe.refus;
  if (e is GesteRefuse) {
    if (e.code == 'deja_decide' && e.params['par'] is String) {
      return r.deja_decide_par(par: e.params['par']! as String);
    }
    // Relecture du 30/11 (R4, R7) : la personne qui accepte une invitation
    // « mission seule » lit pourquoi la mission ne lui a pas ete donnee.
    if (e.code == 'mission_non_donnee') {
      return t.ge.equipe.uneEntree.nonDonnee.refus(
        raison: raisonMissionNonDonnee(
          e.params['raison'] as String?,
          pourLaPersonne: true,
        ),
      );
    }
    // Relecture du 30/11 : rien n'est pose au nom d'une direction dont le
    // compte est ferme ; l'invitation reste en attente, la personne lit
    // pourquoi.
    if (e.code == 'invitation_bloquee') {
      return t.ge.equipe.uneEntree.nonDonnee.invitationBloquee(
        raison: raisonMissionNonDonnee(
          e.params['raison'] as String?,
          pourLaPersonne: true,
        ),
      );
    }
    return _cle('ge.equipe.refus.${e.code}') ?? r.autre;
  }
  return switch (e) {
    CapaciteManquante() => r.permission,
    CapaciteIndisponible() => r.indisponible,
    _ => r.nonConfirme,
  };
}

/// Pourquoi une mission proposee n'a pas ete donnee (relecture du 30/11, R4),
/// en mots : pour la personne qui a accepte ([pourLaPersonne]), ou pour la page
/// de l'equipe (avec quoi faire). Un code inconnu de cette version devient
/// « elle n'a pas pu etre donnee », jamais le code.
String raisonMissionNonDonnee(String? raison, {required bool pourLaPersonne}) {
  final String groupe = pourLaPersonne ? 'pourVous' : 'pourEquipe';
  final r = t.ge.equipe.uneEntree.nonDonnee;
  return _cle('ge.equipe.uneEntree.nonDonnee.$groupe.${raison ?? ''}') ??
      (pourLaPersonne ? r.pourVous.autre : r.pourEquipe.autre);
}

/// La phrase de la ligne d'un collaborateur dont la mission proposee n'a pas
/// ete donnee, et pourquoi (relecture du 30/11, R4).
String phraseMissionNonDonnee(MissionNonDonnee m) =>
    t.ge.equipe.uneEntree.nonDonnee.ligne(
      nom: m.nom,
      raison: raisonMissionNonDonnee(m.raison, pourLaPersonne: false),
    );

/// Vrai si [e] est un refus nomme (rien n'a ete ecrit), faux pour une panne
/// dont l'issue est inconnue.
bool refusNomme(Object e) =>
    e is GesteRefuse || e is CapaciteManquante || e is CapaciteIndisponible;

/// Ce qui a ete masque (« Numero de telephone »), jamais le code du serveur.
String libelleTypeContact(String type) =>
    _cle('ge.antifuite.ligne.types.$type') ?? t.ge.antifuite.ligne.types.autre;

/// La decision de la direction sur un signalement, en mots.
String libelleDecisionContact(DecisionContact d) =>
    _cle('ge.antifuite.decisions.${d.code}') ?? '';

/// Quand choisir cette decision, avant le choix.
String aideDecisionContact(DecisionContact d) =>
    _cle('ge.antifuite.traiter.${d.code}Aide') ?? '';
