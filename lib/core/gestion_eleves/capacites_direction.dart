// SOCLE TEMPORAIRE (V1-E-ELEVES-FAMILLES-B, 29/11/2026) : suit CONTRAT-V1
// §4.2, limite aux capacites que le dossier de l'eleve lit. A la fusion du
// socle (`...-dart-socle`), garder SA version : le meme enum, avec toutes les
// valeurs du §2.2.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Les capacites que lit le dossier de l'eleve (§2.2).
enum CapaciteDirection {
  /// Voir courriel, telephone et WhatsApp d'une famille.
  elevesVoirContact('eleves.voir_contact'),

  /// Voir les signalements d'un eleve.
  elevesSignalements('eleves.signalements'),

  /// Ecrire une note interne.
  elevesNoter('eleves.noter'),

  /// Placer un eleve, le retirer d'une classe.
  classesPlacer('classes.placer'),

  /// Transferer un eleve vers une classe parallele.
  classesTransferer('classes.transferer'),

  /// Corriger les comptes (K1 a K5).
  comptesCorriger('comptes.corriger');

  const CapaciteDirection(this.code);

  /// Le code serveur.
  final String code;
}

/// Ce que la personne connectee peut faire dans la direction.
class CapacitesDirection {
  /// Cree la liste.
  const CapacitesDirection({
    this.superAdministrateur = false,
    this.codes = const <String>{},
  });

  /// Le super administrateur a toutes les capacites.
  final bool superAdministrateur;

  /// Les codes accordes.
  final Set<String> codes;

  /// Vrai si [c] est accordee.
  bool a(CapaciteDirection c) => superAdministrateur || codes.contains(c.code);

  /// Vrai si l'une au moins est accordee.
  bool aUneDe(Iterable<CapaciteDirection> l) => l.any(a);
}

/// Lecture des capacites.
abstract interface class PortCapacitesDirection {
  /// `mes_capacites`.
  Future<CapacitesDirection> lire();
}

/// L'adaptateur Supabase (`rpc('mes_capacites')`).
class CapacitesDirectionSupabase implements PortCapacitesDirection {
  /// Cree l'adaptateur.
  const CapacitesDirectionSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<CapacitesDirection> lire() async {
    final Object? r = await _client.rpc<Object?>('mes_capacites');
    if (r is! Map) return const CapacitesDirection();
    final Object? l = r['capacites'];
    return CapacitesDirection(
      superAdministrateur: r['superAdministrateur'] == true,
      codes: l is List ? l.whereType<String>().toSet() : const <String>{},
    );
  }
}

/// Le port des capacites.
final Provider<PortCapacitesDirection> portCapacitesDirectionProvider =
    Provider<PortCapacitesDirection>(
      (Ref ref) => CapacitesDirectionSupabase(Supabase.instance.client),
    );

/// Les capacites de la personne connectee, relues quand on invalide le
/// provider (reprise de session, notification `capacites_changees`).
final FutureProvider<CapacitesDirection> capacitesDirectionProvider =
    FutureProvider<CapacitesDirection>(
      (Ref ref) => ref.watch(portCapacitesDirectionProvider).lire(),
    );
