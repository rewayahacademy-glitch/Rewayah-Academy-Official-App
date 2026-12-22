// Les capacites Communications de la personne connectee.
//
// **Un widget lit une capacite, jamais un role**. Publier une annonce, la
// programmer, ecrire dans un fil, envoyer un vocal : chacune de ces actions
// n'est rendue que si la capacite est donnee ici.
//
// Moderer et ouvrir les parametres d'un canal NE sont PAS ici : leur source
// unique est portee par leur domaine, `CapacitesModeration` et
// `CapaciteCanal.parametres` (port du Studio). Deux sources pour la meme action
// finiraient par diverger. Une capacite absente n'est pas rendue (jamais
// grisee) ; le serveur refuse quand meme.
//
// **Source unique** : [capacitesCommunicationProvider], lu par toutes les
// voies. Par defaut, le port est neutre
// ([CapacitesCommunicationsIndisponibles]) : il leve `CapaciteIndisponible`,
// comme tout port COM neutre, et le provider rend alors l'ensemble ferme.
// Depuis N1, l'application reelle surcharge le port dans `main.dart` par
// `CapacitesCommunicationsSupabase` (`com_mes_capacites`, migration
// 20261105400000) ; la demonstration et les tests le surchargent par
// [CapacitesCommunicationsFixes].
//
// Une capacite liee a un objet (ecrire dans CE fil, parametres de CE canal) est
// aussi portee par l'objet rendu, sur le modele de
// `lib/core/tc_bibliotheque/library_resource.dart` (`peut(capacite)`) : les
// voies l'ajoutent a leurs modeles, sans rouvrir ce fichier.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../capacites/capacite_indisponible.dart';

/// Une action de communication soumise a capacite.
enum CapaciteCommunication {
  /// Publier une annonce (Classe pour l'enseignant, audience large pour
  /// l'Administration).
  publierAnnonce,

  /// Programmer une annonce a une date future.
  programmer,

  /// Ecrire dans un fil.
  ecrireDansFil,

  /// Enregistrer et envoyer un message vocal dans un fil ou un canal. Fermee en
  /// production tant que le port est neutre : le composer vocal n'est alors pas
  /// rendu du tout.
  envoyerVocal,
}

/// Les capacites Communications de la personne connectee.
@immutable
class CapacitesCommunication {
  /// Cree un ensemble de capacites.
  CapacitesCommunication([
    Set<CapaciteCommunication> capacites = const <CapaciteCommunication>{},
  ]) : capacites = Set<CapaciteCommunication>.unmodifiable(capacites);

  /// Tout ferme : la valeur par defaut, et celle d'un refus du serveur.
  static final CapacitesCommunication aucune = CapacitesCommunication();

  /// Les capacites ouvertes.
  final Set<CapaciteCommunication> capacites;

  /// Vrai si [capacite] est ouverte.
  bool peut(CapaciteCommunication capacite) => capacites.contains(capacite);

  @override
  bool operator ==(Object other) =>
      other is CapacitesCommunication && setEquals(other.capacites, capacites);

  @override
  int get hashCode => Object.hashAllUnordered(capacites);
}

/// La source des capacites Communications, projetees par le serveur.
abstract interface class PortCapacitesCommunications {
  /// Les capacites de la personne connectee.
  Future<CapacitesCommunication> capacites();
}

/// Le port de production tant qu'aucun contrat n'existe : il leve
/// [CapaciteIndisponible], jamais un ensemble invente.
class CapacitesCommunicationsIndisponibles
    implements PortCapacitesCommunications {
  /// Cree l'implementation.
  const CapacitesCommunicationsIndisponibles();

  @override
  Future<CapacitesCommunication> capacites() =>
      Future<CapacitesCommunication>.error(
        const CapaciteIndisponible('COM-BR-16'),
      );
}

/// Un ensemble fixe, pour la demonstration (hors production) et les tests.
class CapacitesCommunicationsFixes implements PortCapacitesCommunications {
  /// Cree le port avec les capacites ouvertes [ouvertes].
  const CapacitesCommunicationsFixes(this.ouvertes);

  /// Les capacites ouvertes.
  final Set<CapaciteCommunication> ouvertes;

  @override
  Future<CapacitesCommunication> capacites() =>
      Future<CapacitesCommunication>.value(CapacitesCommunication(ouvertes));
}

/// Le port par defaut, neutre ; `main.dart` le remplace par l'adaptateur
/// Supabase (N1).
final Provider<PortCapacitesCommunications>
portCapacitesCommunicationsProvider = Provider<PortCapacitesCommunications>(
  (Ref ref) => const CapacitesCommunicationsIndisponibles(),
);

/// Les capacites lues une fois, **la seule source que lit un widget**.
///
/// Une capacite indisponible (port neutre) donne l'ensemble ferme
/// ([CapacitesCommunication.aucune]) : une action absente n'est pas rendue,
/// et l'ecran n'a rien a reessayer. Toute autre erreur reste une erreur, que
/// l'ecran traite comme une lecture en echec.
final FutureProvider<CapacitesCommunication> capacitesCommunicationProvider =
    FutureProvider<CapacitesCommunication>((Ref ref) async {
      try {
        return await ref.watch(portCapacitesCommunicationsProvider).capacites();
      } on CapaciteIndisponible {
        return CapacitesCommunication.aucune;
      }
    });
