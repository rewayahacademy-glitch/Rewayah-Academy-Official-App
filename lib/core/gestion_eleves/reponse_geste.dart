// GESTION-ELEVES, socle Dart (CONTRAT-V1 §1.2 et §4.2) : la reponse unique
// d'un geste et ce que l'ecran en fait. Le serveur n'ecrit aucune phrase : il
// rend un code, l'ecran le traduit (`ge.codes.<code>`).

import 'package:supabase_flutter/supabase_flutter.dart';

import '../i18n/strings.g.dart';

/// La reponse d'un geste (forme unique du contrat §1.2).
class ReponseGeste {
  /// Cree une reponse.
  const ReponseGeste({
    required this.ok,
    required this.code,
    this.params = const <String, Object?>{},
    this.donnees = const <String, Object?>{},
    this.rejoue = false,
  });

  /// Vrai si l'etat voulu est atteint (y compris `deja_fait`).
  final bool ok;

  /// Le code stable, en `snake_case`.
  final String code;

  /// Les valeurs a glisser dans la phrase.
  final Map<String, Object?> params;

  /// Ce que l'ecran doit rafraichir.
  final Map<String, Object?> donnees;

  /// Vrai quand la reponse vient de la cle d'idempotence.
  final bool rejoue;
}

/// Un refus metier : le serveur a rendu `ok: false`.
class GesteRefuse implements Exception {
  /// Cree le refus.
  const GesteRefuse(this.code, [this.params = const <String, Object?>{}]);

  /// Le code du refus.
  final String code;

  /// Les valeurs de la phrase.
  final Map<String, Object?> params;

  @override
  String toString() => 'GesteRefuse($code)';
}

/// La personne n'a pas la capacite du geste (403, `42501`).
class CapaciteManquante implements Exception {
  /// Cree l'exception.
  const CapaciteManquante();

  @override
  String toString() => 'CapaciteManquante';
}

Map<String, Object?> _carte(Object? v) => v is Map
    ? <String, Object?>{
        for (final MapEntry<dynamic, dynamic> e in v.entries)
          e.key.toString(): e.value,
      }
    : const <String, Object?>{};

/// Lit la reponse JSON d'un geste. Un JSON qui n'a pas la forme du contrat
/// rend un refus `autre`, jamais une reponse inventee.
ReponseGeste lireReponse(Object? json) {
  if (json is! Map) {
    return const ReponseGeste(ok: false, code: 'autre');
  }
  final Map<String, Object?> j = _carte(json);
  return ReponseGeste(
    ok: j['ok'] == true,
    code: j['code'] as String? ?? 'autre',
    params: _carte(j['params']),
    donnees: _carte(j['donnees']),
    rejoue: j['rejoue'] == true,
  );
}

/// La phrase d'un code (`ge.codes.<code>`), repli `ge.codes.autre`. Les
/// valeurs s'inserent la ou le texte porte `[nom]`.
String phraseDuCode(
  Traductions traductions,
  String code, [
  Map<String, Object?> params = const <String, Object?>{},
]) {
  Object? brut = traductions.$meta.getTranslation('ge.codes.$code');
  brut ??= traductions.$meta.getTranslation('ge.codes.autre');
  String phrase = brut is String ? brut : '';
  params.forEach((String cle, Object? valeur) {
    phrase = phrase.replaceAll('[$cle]', '${valeur ?? ''}');
  });
  return phrase;
}

/// Appelle un geste du serveur. `42501` devient [CapaciteManquante] ; une
/// reponse `ok: false` leve [GesteRefuse].
Future<ReponseGeste> appelerGeste(
  SupabaseClient client,
  String nom,
  Map<String, Object?> params,
) async {
  final Object? brut;
  try {
    brut = await client.rpc<Object?>(nom, params: params);
  } on PostgrestException catch (e) {
    if (e.code == '42501') throw const CapaciteManquante();
    rethrow;
  }
  final ReponseGeste r = lireReponse(brut);
  if (!r.ok) throw GesteRefuse(r.code, r.params);
  return r;
}
