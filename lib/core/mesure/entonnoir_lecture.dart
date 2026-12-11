/// INSCRIPTION-MESURE : l'entonnoir lu par la direction, en UN appel a
/// `inscription_entonnoir()` (migration `20261211250000`).
///
/// Des nombres seulement : par etape, les personnes distinctes vues sur 7 et
/// 30 jours. Jamais un nom, une adresse ni un identifiant. Sans port
/// ([portEntonnoirInscriptionProvider] vaut `null`), la section ne s'affiche
/// pas.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Un groupe d'etapes, dans l'ordre d'affichage.
enum GroupeEntonnoir {
  /// La page d'entree, le mode, le code, la connexion.
  entree,

  /// Les questions d'avant le compte.
  questionnaire,

  /// Les ecrans d'apres le compte.
  inscription,

  /// Le profil cree, le creneau choisi.
  suite;

  /// Le groupe du serveur, ou `null` s'il est inconnu.
  static GroupeEntonnoir? depuis(String? nom) {
    for (final GroupeEntonnoir g in values) {
      if (g.name == nom) return g;
    }
    return null;
  }
}

/// Une etape de l'entonnoir et ses nombres.
@immutable
class EtapeLue {
  /// Cree une ligne.
  const EtapeLue({
    required this.etape,
    required this.groupe,
    required this.visites7j,
    required this.visites30j,
    required this.integre30j,
    required this.comptes30j,
  });

  /// Lit une ligne du serveur ; `null` si elle est illisible.
  static EtapeLue? json(Object? brut) {
    if (brut is! Map) return null;
    final Object? etape = brut['etape'];
    final GroupeEntonnoir? groupe = GroupeEntonnoir.depuis(
      brut['groupe'] as String?,
    );
    if (etape is! String || groupe == null) return null;
    int nombre(String cle) => (brut[cle] as num?)?.toInt() ?? 0;
    return EtapeLue(
      etape: etape,
      groupe: groupe,
      visites7j: nombre('visites_7j'),
      visites30j: nombre('visites_30j'),
      integre30j: nombre('integre_30j'),
      comptes30j: nombre('comptes_30j'),
    );
  }

  /// Le nom de l'etape (liste blanche du serveur).
  final String etape;

  /// Son groupe.
  final GroupeEntonnoir groupe;

  /// Les personnes distinctes sur 7 jours.
  final int visites7j;

  /// ... sur 30 jours.
  final int visites30j;

  /// ... dont dans le navigateur d'une application (30 jours).
  final int integre30j;

  /// ... dont deja connectees (30 jours).
  final int comptes30j;
}

/// L'entonnoir tel que le serveur le rend : les etapes dans l'ordre.
@immutable
class EntonnoirInscription {
  /// Cree l'entonnoir.
  const EntonnoirInscription(this.etapes);

  /// Lit la reponse du serveur ; les lignes illisibles sont ecartees.
  factory EntonnoirInscription.json(Object? brut) {
    if (brut is! List) throw const FormatException('Liste attendue.');
    return EntonnoirInscription(
      brut.map(EtapeLue.json).whereType<EtapeLue>().toList(growable: false),
    );
  }

  /// Les etapes, dans l'ordre du parcours.
  final List<EtapeLue> etapes;

  /// Vrai quand rien n'a encore ete note sur 30 jours.
  bool get estVide => etapes.every((EtapeLue e) => e.visites30j == 0);

  /// Les etapes d'un [groupe], dans l'ordre.
  List<EtapeLue> du(GroupeEntonnoir groupe) =>
      etapes.where((EtapeLue e) => e.groupe == groupe).toList(growable: false);
}

/// Ce que la page lit.
abstract interface class PortEntonnoirInscription {
  /// L'entonnoir des 30 derniers jours. Leve si le serveur refuse ou ne
  /// repond pas.
  Future<EntonnoirInscription> lire();
}

/// Le port de l'application : `null` hors serveur (tests, demonstration).
final Provider<PortEntonnoirInscription?> portEntonnoirInscriptionProvider =
    Provider<PortEntonnoirInscription?>((Ref _) => null);

/// L'entonnoir servi par Supabase.
class EntonnoirInscriptionSupabase implements PortEntonnoirInscription {
  /// Sur le client de l'application.
  const EntonnoirInscriptionSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<EntonnoirInscription> lire() async => EntonnoirInscription.json(
    await _client.rpc<Object?>('inscription_entonnoir'),
  );
}
