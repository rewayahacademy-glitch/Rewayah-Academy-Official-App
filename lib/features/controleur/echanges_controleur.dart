// Echanges avec l'administration : le modele des fils et le port de lecture et
// d'envoi.
//
// Un fil par mission seulement en V1 (UX_REVIEW_08 question 8) : il nait de «
// Ecrire a l'administration » ou de l'administration. Son titre est la Classe
// et la date de la mission, jamais un nom de personne (question 7). Le contexte
// de la visite est joint par le serveur : le controleur ne le recopie pas.
//
// Aucun serveur n'est branche (K-28) : le port par defaut echoue, honnete, et
// la demonstration le remplace.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show FutureProviderFamily, ProviderOrFamily;

import '../../core/gestion_eleves/page_curseur.dart';

/// L'etat d'un fil.
enum EtatFilEchange {
  /// L'administration a repondu au dernier message.
  reponseRecue,

  /// Le dernier message attend la reponse de l'administration.
  enAttente,
}

/// Qui a ecrit un message.
enum AuteurEchange {
  /// Le controleur qui lit le fil.
  controleur,

  /// L'administration.
  administration,
}

/// Un message d'un fil.
@immutable
class MessageEchange {
  /// Cree le message.
  const MessageEchange({
    required this.id,
    required this.auteur,
    required this.texte,
    required this.date,
  });

  /// Identifiant stable.
  final String id;

  /// L'auteur.
  final AuteurEchange auteur;

  /// Le texte, sans prenom d'eleve (C8).
  final String texte;

  /// Date d'envoi, heure de l'appareil.
  final DateTime date;
}

/// Un fil avec l'administration, rattache a une mission : ce que la liste en
/// montre.
@immutable
class ResumeFilEchange {
  /// Cree le resume.
  const ResumeFilEchange({
    required this.id,
    required this.missionId,
    required this.classe,
    required this.debutMission,
    required this.etat,
    required this.dernierMessage,
  });

  /// Identifiant du fil.
  final String id;

  /// La mission du fil (un seul fil par mission, P-CTR-06).
  final String missionId;

  /// La Classe observee.
  final String classe;

  /// Debut de la seance observee : date et heure du contexte epingle.
  final DateTime debutMission;

  /// Etat du fil.
  final EtatFilEchange etat;

  /// La date du dernier message ; nulle dans un fil sans message.
  final DateTime? dernierMessage;

  /// La derniere activite : le dernier message, ou la mission.
  DateTime get derniereActivite => dernierMessage ?? debutMission;
}

/// Un fil ouvert, avec ses messages.
@immutable
class FilEchange extends ResumeFilEchange {
  /// Cree le fil.
  FilEchange({
    required super.id,
    required super.missionId,
    required super.classe,
    required super.debutMission,
    required super.etat,
    required this.messages,
  }) : super(dernierMessage: messages.lastOrNull?.date);

  /// Les messages, du plus ancien au plus recent.
  final List<MessageEchange> messages;
}

/// Le port des echanges.
abstract interface class PortEchanges {
  /// Les fils du controleur, le dernier message d'abord : la page qui suit
  /// [curseur].
  Future<PageCurseur<ResumeFilEchange>> fils({String? curseur});

  /// Le fil canonique d'une mission, cree par le serveur s'il n'existe pas
  /// encore.
  Future<FilEchange> filDeMission(String missionId);

  /// Envoie un message dans un fil ; se termine sur la reponse, echoue si le
  /// message n'est pas parti.
  Future<void> envoyer(String filId, String texte);
}

/// Le port par defaut, sans serveur : tout echoue, rien n'est simule.
class EchangesIndisponibles implements PortEchanges {
  /// Cree le port.
  const EchangesIndisponibles();

  @override
  Future<PageCurseur<ResumeFilEchange>> fils({String? curseur}) async =>
      throw StateError('Aucun serveur branche (BR-1).');

  @override
  Future<FilEchange> filDeMission(String missionId) async =>
      throw StateError('Aucun serveur branche (BR-1).');

  @override
  Future<void> envoyer(String filId, String texte) async =>
      throw StateError('Aucun serveur branche (BR-1).');
}

/// Le port des echanges : neutre par defaut, remplace en demonstration.
final Provider<PortEchanges> portEchangesProvider = Provider<PortEchanges>(
  (Ref _) => const EchangesIndisponibles(),
);

/// Une page de fils, celle qui suit ce curseur (`null` : la premiere). Oubliee
/// des qu'elle n'est plus montree.
final FutureProviderFamily<PageCurseur<ResumeFilEchange>, String?>
filsControleurProvider = FutureProvider.autoDispose
    .family<PageCurseur<ResumeFilEchange>, String?>(
      (Ref ref, String? curseur) =>
          ref.watch(portEchangesProvider).fils(curseur: curseur),
      dependencies: <ProviderOrFamily>[portEchangesProvider],
      retry: (int _, Object _) => null,
    );
