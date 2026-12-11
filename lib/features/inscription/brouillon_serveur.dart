// R-03 : les reponses du parcours d'inscription gardees cote serveur.
//
// Releve R50 du 11/12/2026 : 73 comptes sans profil. Le brouillon ne vivait que
// dans la memoire du navigateur ou la personne avait commence (souvent celui de
// Facebook ou d'Instagram) : en reprenant ailleurs, elle retrouvait un parcours
// vide. Tant que le profil n'existe pas, le serveur garde ses reponses
// (`inscription_brouillon_ecrire` / `inscription_brouillon_lire`, migration
// `20261211170000`) ; elle les retrouve sur tout appareil, une fois connectee.
//
// Le serveur est un secours : l'ecriture ne bloque jamais l'ecran et une panne
// est silencieuse (la memoire de l'appareil continue de servir).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'brouillon_inscription.dart';
import 'brouillon_persistant.dart';

/// Le brouillon garde par le serveur pour la personne connectee.
abstract interface class PortBrouillonServeur {
  /// Garde les reponses ; des reponses vides valent « effacer ».
  Future<void> ecrire(BrouillonInscription brouillon);

  /// Les reponses gardees, ou `null` (rien, trop ancien, profil deja cree).
  Future<BrouillonInscription?> lire();
}

/// Le port de l'application. `null` hors de l'application reelle (tests) :
/// seul `main.dart` le pose.
final Provider<PortBrouillonServeur?> portBrouillonServeurProvider =
    Provider<PortBrouillonServeur?>((Ref _) => null);

/// Un appel RPC injectable (tests) ; en production, `client.rpc`.
typedef AppelBrouillonServeur = Future<Object?> Function(
  String fonction,
  Map<String, dynamic>? params,
);

/// Le brouillon sur Supabase.
class BrouillonServeurSupabase implements PortBrouillonServeur {
  /// Sur le client de l'application.
  BrouillonServeurSupabase(SupabaseClient client)
    : _rpc = ((String f, Map<String, dynamic>? p) =>
          client.rpc<Object?>(f, params: p));

  /// Sur un appel injecte (tests).
  BrouillonServeurSupabase.avecAppel(this._rpc);

  final AppelBrouillonServeur _rpc;

  @override
  Future<void> ecrire(BrouillonInscription brouillon) async {
    await _rpc('inscription_brouillon_ecrire', <String, dynamic>{
      'p_reponses': brouillonVide(brouillon)
          ? <String, Object?>{}
          : brouillonVersJson(brouillon),
    });
  }

  @override
  Future<BrouillonInscription?> lire() async =>
      brouillonDepuisJson(await _rpc('inscription_brouillon_lire', null));
}
