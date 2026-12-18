/// ELV-2-BIS (pilote, 18/12/2026) : dans la salle, l'eleve lit ce qui se passe
/// vraiment.
///
/// La pancarte de Praxis disait toujours « Votre enseignant arrive bientôt. »,
/// meme quand un remplacant etait recherche, qu'il arrivait, que la seance
/// etait reportee ou annulee. Le serveur dit l'etat d'attente de la seance
/// (`public.salle_etat_attente`, migration `20261220400000`) ; la salle le lit
/// pour l'eleve de la seance et pour le tuteur qui l'observe, et le relit tant
/// qu'elle attend. **Rien n'est calcule ici** : l'ordre des etats, le cycle du
/// remplacement, le report, le motif, tout vient du serveur.
///
/// Aucune promesse de delai : le serveur ne rend aucune heure d'arrivee.
/// Regarder n'ecrit rien : la lecture n'agit pas.
///
/// Sans source (tests, galerie), la lecture leve [CapaciteIndisponible] : la
/// salle garde alors sa phrase d'avant, jamais un etat invente.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../capacites/capacite_indisponible.dart';
import '../seance_annulee/motif_annulation.dart';

/// Ce qui se passe dans une seance qu'on attend.
enum SituationAttente {
  /// Rien d'ecrit : on attend l'enseignant de la classe.
  attenteTitulaire,

  /// L'enseignant n'est pas la : un remplacant est recherche (pre-alerte
  /// ouverte, ou absence declaree que personne n'a encore prise).
  remplacantCherche,

  /// Un remplacant a pris le cours (ou la direction l'a designe).
  remplacantArrive,

  /// Personne n'a donne le cours : il est reporte (nouvelle date a venir, ou
  /// fixee).
  reportee,

  /// La seance est annulee, avec son motif.
  annulee,

  /// La seance est finie : plus rien a attendre (l'ecran de fin le dit).
  terminee;

  /// Le nom ecrit par le serveur ; `null` pour une valeur inconnue.
  static SituationAttente? depuisSql(Object? valeur) => switch (valeur) {
    'attente_titulaire' => SituationAttente.attenteTitulaire,
    'remplacant_cherche' => SituationAttente.remplacantCherche,
    'remplacant_arrive' => SituationAttente.remplacantArrive,
    'reportee' => SituationAttente.reportee,
    'annulee' => SituationAttente.annulee,
    'terminee' => SituationAttente.terminee,
    _ => null,
  };
}

/// L'etat d'attente d'une seance, tel que le serveur le rend.
@immutable
class EtatAttenteSalle {
  /// Cree l'etat.
  const EtatAttenteSalle({
    required this.situation,
    this.motif,
    this.nouvelleDebut,
    this.depuis,
  });

  /// Lit la reponse de `salle_etat_attente` ; une reponse illisible leve
  /// [FormatException] (la salle garde alors sa phrase d'avant).
  factory EtatAttenteSalle.depuisJson(Map<String, dynamic> json) {
    final SituationAttente? situation = SituationAttente.depuisSql(
      json['etat'],
    );
    if (situation == null) {
      throw FormatException('Etat d attente inconnu : ${json['etat']}');
    }
    DateTime? date(Object? v) =>
        v is String ? DateTime.tryParse(v)?.toLocal() : null;
    return EtatAttenteSalle(
      situation: situation,
      motif: situation == SituationAttente.annulee
          ? MotifAnnulation.depuis(
              texte: json['motif'],
              code: json['motif_code'],
            )
          : null,
      nouvelleDebut: date(json['nouvelle_debut']),
      depuis: date(json['depuis']),
    );
  }

  /// Ce qui se passe.
  final SituationAttente situation;

  /// Le motif d'une seance annulee ; `null` quand le serveur n'en dit rien.
  final MotifAnnulation? motif;

  /// Le debut de la nouvelle seance d'une seance reportee, quand elle est
  /// fixee ; `null` : nouvelle date a venir.
  final DateTime? nouvelleDebut;

  /// Depuis quand, quand le serveur le sait (jamais affiche comme un delai).
  final DateTime? depuis;

  @override
  bool operator ==(Object other) =>
      other is EtatAttenteSalle &&
      other.situation == situation &&
      other.motif == motif &&
      other.nouvelleDebut == nouvelleDebut &&
      other.depuis == depuis;

  @override
  int get hashCode => Object.hash(situation, motif, nouvelleDebut, depuis);
}

/// La lecture de l'etat d'attente d'une seance.
abstract interface class PortSalleAttente {
  /// L'etat d'attente de [seanceId] pour la personne connectee (l'eleve de la
  /// seance, le tuteur d'un eleve de la seance) ; le serveur refuse tout autre.
  Future<EtatAttenteSalle> lire(String seanceId);
}

/// Sans source : la salle garde sa phrase d'avant.
class SalleAttenteIndisponible implements PortSalleAttente {
  /// Cree le port.
  const SalleAttenteIndisponible();

  @override
  Future<EtatAttenteSalle> lire(String seanceId) =>
      Future<EtatAttenteSalle>.error(
        const CapaciteIndisponible('LOT-ELV-2-BIS'),
      );
}

/// Le port employe par l'application (remplace dans `main.dart` par
/// l'adaptateur Supabase).
final Provider<PortSalleAttente> portSalleAttenteProvider =
    Provider<PortSalleAttente>((Ref ref) => const SalleAttenteIndisponible());

/// L'etat d'attente d'une seance. Lu seulement tant que la salle attend
/// (personne d'autre n'est la) : libere des qu'elle ne le regarde plus, il
/// se relit a neuf a la prochaine attente. Aucune relance automatique
/// (Riverpod 3) : la salle le relit elle-meme a son rythme.
final FutureProviderFamily<EtatAttenteSalle, String> etatAttenteSalleProvider =
    FutureProvider.autoDispose.family<EtatAttenteSalle, String>(
      (Ref ref, String seanceId) =>
          ref.watch(portSalleAttenteProvider).lire(seanceId),
      retry: (int _, Object _) => null,
    );
