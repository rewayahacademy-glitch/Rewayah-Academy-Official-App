// Le Studio : ce qu'une personne a qui la direction confie une mission doit
// faire, ou elle en est, et ce que la direction lui repond. Le serveur compte et
// range (migration 20261224100000) ; ici, seulement sa forme.
library;

import 'package:flutter/foundation.dart';

/// Le travail confie.
enum TravailStudio {
  /// Etudier les candidatures.
  etudier,

  /// Planifier les entretiens.
  planifier;

  /// Le travail de ce nom, ou `null`.
  static TravailStudio? de(Object? nom) => values.asNameMap()[nom];
}

/// Ce qu'est une tache.
enum NatureTache {
  /// La direction demande de reprendre une decision.
  reprendre,

  /// Un dossier attend une decision.
  etudier,

  /// Un entretien est a fixer.
  planifier,
}

/// La decision prise sur un dossier.
enum ReponseStudio {
  /// Le dossier est accepte.
  accepter,

  /// Une precision est demandee.
  precision,

  /// L'entretien est fixe.
  planifier,

  /// La direction decidera.
  laisser;

  /// La reponse de ce nom, ou `null`.
  static ReponseStudio? de(Object? nom) => values.asNameMap()[nom];
}

/// Une tache de la file.
@immutable
class TacheStudio {
  /// Cree une tache.
  const TacheStudio({
    required this.nature,
    required this.candidatureId,
    required this.reference,
    required this.nom,
    required this.depuis,
    this.raison,
  });

  /// Ce qu'il y a a faire.
  final NatureTache nature;

  /// Le dossier.
  final String candidatureId;

  /// Sa reference `CAND-…`, celle de l'adresse.
  final String reference;

  /// Le nom du candidat.
  final String nom;

  /// Depuis quand il attend.
  final DateTime? depuis;

  /// Pourquoi la direction demande de reprendre.
  final String? raison;
}

/// Combien par jour et par semaine.
@immutable
class ObjectifStudio {
  /// Cree l'objectif.
  const ObjectifStudio({required this.jour, required this.semaine});

  /// Par jour.
  final int jour;

  /// Par semaine, du lundi.
  final int semaine;
}

/// Ce que la personne a fait.
@immutable
class FaitStudio {
  /// Cree le compte.
  const FaitStudio({
    this.jour = 0,
    this.semaine = 0,
    this.reponses = const <ReponseStudio, int>{},
  });

  /// Aujourd'hui.
  final int jour;

  /// Depuis lundi.
  final int semaine;

  /// Aujourd'hui, par decision.
  final Map<ReponseStudio, int> reponses;
}

/// La reponse de la direction sur une decision.
@immutable
class RetourStudio {
  /// Cree le retour.
  const RetourStudio({
    required this.bien,
    required this.reference,
    required this.nom,
    required this.reponse,
    this.raison,
    this.poseLe,
    this.reponduLe,
  });

  /// Bien fait ; sinon, a reprendre.
  final bool bien;

  /// Le dossier.
  final String reference;

  /// Le nom du candidat.
  final String nom;

  /// Ce que la personne avait repondu.
  final ReponseStudio? reponse;

  /// La raison de la direction.
  final String? raison;

  /// Quand la direction a repondu.
  final DateTime? poseLe;

  /// Quand la personne avait repondu.
  final DateTime? reponduLe;
}

/// Le Studio de la personne connectee.
@immutable
class MonStudio {
  /// Cree le Studio.
  const MonStudio({
    required this.travaux,
    required this.fait,
    required this.taches,
    required this.total,
    this.prenom,
    this.femmes,
    this.objectif,
    this.retour,
  });

  /// Le prenom de la personne.
  final String? prenom;

  /// Vrai pour le cote des femmes, faux pour celui des hommes, `null` inconnu.
  final bool? femmes;

  /// Les travaux confies ; vide : aucune mission.
  final List<TravailStudio> travaux;

  /// L'objectif, ou `null` quand la direction n'en a pas donne.
  final ObjectifStudio? objectif;

  /// Ce qui est fait.
  final FaitStudio fait;

  /// Les premieres taches, dans l'ordre.
  final List<TacheStudio> taches;

  /// Toutes les taches qui attendent.
  final int total;

  /// Le dernier retour de la direction, ou `null`.
  final RetourStudio? retour;

  /// La tache du dossier [reference], ou `null`.
  TacheStudio? tacheDe(String reference) {
    for (final TacheStudio t in taches) {
      if (t.reference == reference) return t;
    }
    return null;
  }

  /// La tache qui suit celle du dossier [reference].
  TacheStudio? apres(String reference) {
    for (final TacheStudio t in taches) {
      if (t.reference != reference) return t;
    }
    return null;
  }
}

/// Une aide ajoutee par la direction.
enum NatureRessource {
  /// Une video.
  video,

  /// Un document a lire.
  document,

  /// Un lien a envoyer.
  lien,
}

/// Une ressource du Studio.
@immutable
class RessourceStudio {
  /// Cree la ressource.
  const RessourceStudio({
    required this.id,
    required this.nature,
    required this.titre,
    required this.adresse,
    this.travail,
    this.utilite,
    this.minutes,
    this.creeLe,
  });

  /// Son identifiant.
  final String id;

  /// Ce qu'elle est.
  final NatureRessource nature;

  /// Son titre.
  final String titre;

  /// Ou elle s'ouvre (https).
  final String adresse;

  /// Le travail qu'elle aide ; `null` : pour toute personne invitee.
  final TravailStudio? travail;

  /// A quoi elle sert.
  final String? utilite;

  /// Le temps qu'elle prend.
  final int? minutes;

  /// Quand elle a ete ajoutee.
  final DateTime? creeLe;
}

/// Ou en est une personne, vu par la direction.
@immutable
class PersonneStudio {
  /// Cree la ligne.
  const PersonneStudio({
    required this.profilId,
    required this.nom,
    required this.travail,
    required this.jour,
    required this.semaine,
    this.objectif,
    this.derniere,
  });

  /// Le compte.
  final String profilId;

  /// Son nom.
  final String nom;

  /// Le travail confie.
  final TravailStudio travail;

  /// Fait aujourd'hui.
  final int jour;

  /// Fait depuis lundi.
  final int semaine;

  /// L'objectif, ou `null`.
  final ObjectifStudio? objectif;

  /// Sa derniere decision.
  final DateTime? derniere;
}

/// Une decision que la direction peut relire.
@immutable
class DecisionARelire {
  /// Cree la decision.
  const DecisionARelire({
    required this.evenementId,
    required this.nom,
    required this.reference,
    required this.candidat,
    required this.reponse,
    this.le,
  });

  /// L'evenement precis.
  final int evenementId;

  /// Qui a decide.
  final String nom;

  /// Le dossier.
  final String reference;

  /// Le candidat.
  final String candidat;

  /// La decision.
  final ReponseStudio reponse;

  /// Quand.
  final DateTime? le;
}

/// Un dossier laisse a la direction.
@immutable
class DossierLaisse {
  /// Cree la remise.
  const DossierLaisse({
    required this.id,
    required this.reference,
    required this.candidat,
    required this.nom,
    this.remarque,
    this.le,
  });

  /// La remise.
  final String id;

  /// Le dossier.
  final String reference;

  /// Le candidat.
  final String candidat;

  /// Qui l'a laisse.
  final String nom;

  /// Son mot.
  final String? remarque;

  /// Quand.
  final DateTime? le;
}

/// Le Studio vu par la direction.
@immutable
class SuiviStudio {
  /// Cree le suivi.
  const SuiviStudio({
    this.personnes = const <PersonneStudio>[],
    this.aRelire = const <DecisionARelire>[],
    this.laisses = const <DossierLaisse>[],
  });

  /// Ou en est chacun.
  final List<PersonneStudio> personnes;

  /// Les decisions recentes sans reponse.
  final List<DecisionARelire> aRelire;

  /// Les dossiers laisses a la direction.
  final List<DossierLaisse> laisses;
}
