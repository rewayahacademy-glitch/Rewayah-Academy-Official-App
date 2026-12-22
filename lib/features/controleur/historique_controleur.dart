// Historique du controleur : le modele des rapports de mission et le port de
// lecture.
//
// Un rapport envoye n'est jamais reecrit (C10) : le detail est en lecture, seul
// « Ajouter un complement » l'enrichit. Le statut vient du serveur, tel quel :
// Envoye, Complement ajoute, A terminer.
//
// Aucun serveur n'est branche (K-28) : le port par defaut echoue, honnete, et
// la demonstration le remplace.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'compte_rendu_controle.dart';
import 'observation_controle.dart';

/// Le statut d'un rapport.
enum StatutRapport {
  /// Envoye a l'administration.
  envoye,

  /// Un complement a ete ajoute au rapport envoye.
  complementAjoute,

  /// La visite est transmise, le compte rendu reste a terminer.
  aTerminer,
}

/// Un complement ajoute a un rapport envoye : le rapport parent n'est pas
/// modifie.
@immutable
class ComplementRapport {
  /// Cree le complement.
  const ComplementRapport({
    required this.date,
    required this.texte,
    this.motif,
    this.auteur,
  });

  /// Date et heure de l'ajout.
  final DateTime date;

  /// Le contenu.
  final String texte;

  /// Le motif, facultatif.
  final String? motif;

  /// Nom d'affichage de l'auteur, fixe par le serveur, jamais saisi par
  /// l'application. Nul : le controleur connecte (« Vous »). Revue CT-R m4.
  final String? auteur;
}

/// Un rapport de mission, en lecture.
@immutable
class RapportControle {
  /// Cree le rapport.
  const RapportControle({
    required this.id,
    required this.missionId,
    required this.classe,
    required this.enseignant,
    required this.debut,
    required this.dureeObservee,
    required this.statut,
    this.seanceId,
    this.faits,
    this.choix,
    this.observation,
    this.eleve,
    this.presents = const <String>[],
    this.complements = const <ComplementRapport>[],
    this.paysEnseignant,
  });

  /// Identifiant du rapport.
  final String id;

  /// La mission d'origine : son fil d'echanges.
  final String missionId;

  /// La seance observee : la reprise d'un compte rendu « A terminer » rouvre
  /// CETTE visite (revue CT-R B1). Nulle si le serveur ne la donne pas.
  final String? seanceId;

  /// La Classe observee.
  final String classe;

  /// L'enseignant, nom d'affichage professionnel (C8).
  final String enseignant;

  /// Le pays declare par l'enseignant (ENS-PAYS-1), nul s'il ne l'est pas ou
  /// tant que le serveur ne le rend pas (BR-1).
  final String? paysEnseignant;

  /// Debut de la seance observee.
  final DateTime debut;

  /// Duree de presence du controleur.
  final Duration dureeObservee;

  /// Statut.
  final StatutRapport statut;

  /// Les faits automatiques de la seance, nuls s'ils ne sont pas encore
  /// consolides.
  final FaitsVisite? faits;

  /// La reponse du controleur, nulle tant que le compte rendu est a terminer.
  final ChoixCompteRendu? choix;

  /// L'observation structuree, s'il y en a une.
  final ObservationControle? observation;

  /// Le prenom de l'eleve concerne, du roster autorise (C8), s'il y a lieu.
  final String? eleve;

  /// Les eleves presents seulement : prenom et initiale du nom, jamais les
  /// absents.
  final List<String> presents;

  /// Les complements, du plus ancien au plus recent.
  final List<ComplementRapport> complements;

  /// Une NOUVELLE vue du rapport avec [c] ajoute a la fin et le statut «
  /// Complement ajoute ». Le rapport d'origine n'est jamais modifie (C10) :
  /// aucun champ n'est reecrit, la liste est recopiee.
  RapportControle avecComplement(ComplementRapport c) => RapportControle(
    id: id,
    missionId: missionId,
    seanceId: seanceId,
    classe: classe,
    enseignant: enseignant,
    debut: debut,
    dureeObservee: dureeObservee,
    statut: StatutRapport.complementAjoute,
    faits: faits,
    choix: choix,
    observation: observation,
    eleve: eleve,
    presents: presents,
    complements: List<ComplementRapport>.unmodifiable(<ComplementRapport>[
      ...complements,
      c,
    ]),
  );
}

/// Le port de l'Historique.
abstract interface class PortHistorique {
  /// Les rapports du controleur, du plus recent au plus ancien.
  Future<List<RapportControle>> rapports();

  /// Ajoute un complement au rapport [rapportId] : seuls le contenu et le motif
  /// facultatif partent, jamais le rapport. Rend le complement date par le
  /// serveur ; leve une erreur sans confirmation.
  Future<ComplementRapport> ajouterComplement(
    String rapportId, {
    required String texte,
    String? motif,
  });
}

/// Le port par defaut, sans serveur : tout echoue, rien n'est simule.
class HistoriqueIndisponible implements PortHistorique {
  /// Cree le port.
  const HistoriqueIndisponible();

  @override
  Future<List<RapportControle>> rapports() async =>
      throw StateError('Aucun serveur branche (BR-1).');

  @override
  Future<ComplementRapport> ajouterComplement(
    String rapportId, {
    required String texte,
    String? motif,
  }) async => throw StateError('Aucun serveur branche (BR-1).');
}

/// Le port de l'Historique : neutre par defaut, remplace en demonstration.
final Provider<PortHistorique> portHistoriqueProvider =
    Provider<PortHistorique>((Ref _) => const HistoriqueIndisponible());
