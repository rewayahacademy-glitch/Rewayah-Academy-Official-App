/// La reponse uniforme d'un geste de la gestion des eleves (CONTRAT-V1
/// section 1.2) et l'appel qui la lit.
///
/// Le serveur rend toujours la meme forme (`ok`, `code`, `message`, `params`,
/// `donnees`, `rejoue`) et ne rend aucune phrase : `message` est une cle de
/// traduction, `ge.codes.<code>`, que l'ecran traduit avec [phraseDuCode].
/// Ce qui n'est pas une reponse (absence de capacite, 42501) devient
/// [CapaciteManquante] ; un refus metier (`ok` faux) devient [GesteRefuse].
library;

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../i18n/strings.g.dart';

/// La reponse d'un geste qui a abouti, ou la lecture d'une reponse.
@immutable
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

  /// Le mot stable du resultat (`fait`, `deja_fait`, `classe_pleine`...).
  final String code;

  /// Les valeurs a glisser dans la phrase (`par`, `le`, `classe`...).
  final Map<String, Object?> params;

  /// Ce que l'ecran doit rafraichir.
  final Map<String, Object?> donnees;

  /// Vrai si la reponse vient de la cle d'idempotence : rien n'a ete refait.
  final bool rejoue;
}

/// Le serveur a refuse le geste pour une raison metier (`ok` faux).
class GesteRefuse implements Exception {
  /// Cree le refus.
  const GesteRefuse(this.code, [this.params = const <String, Object?>{}]);

  /// Le code du refus (`motif_requis`, `deja_decide`, `classe_pleine`...).
  final String code;

  /// Les valeurs de la phrase du refus.
  final Map<String, Object?> params;

  @override
  String toString() => 'GesteRefuse($code)';
}

/// La personne n'a pas la capacite du geste (le serveur a leve 42501).
class CapaciteManquante implements Exception {
  /// Cree l'exception.
  const CapaciteManquante();

  @override
  String toString() => 'CapaciteManquante';
}

/// Le code rendu quand la reponse n'en porte pas, ou n'est pas lisible.
const String codeAutre = 'autre';

Map<String, Object?> _objet(Object? v) {
  if (v is Map) {
    return Map<String, Object?>.unmodifiable(<String, Object?>{
      for (final MapEntry<Object?, Object?> e in v.entries)
        if (e.key is String) e.key! as String: e.value,
    });
  }
  return const <String, Object?>{};
}

/// Lit la reponse JSON d'un geste. Une reponse qui n'est pas un objet est une
/// erreur de format ([FormatException]) : l'ecran ne suppose jamais un succes.
ReponseGeste lireReponse(Object? json) {
  if (json is! Map) {
    throw const FormatException('Reponse de geste illisible');
  }
  final Object? code = json['code'];
  return ReponseGeste(
    ok: json['ok'] == true,
    code: code is String && code.isNotEmpty ? code : codeAutre,
    params: _objet(json['params']),
    donnees: _objet(json['donnees']),
    rejoue: json['rejoue'] == true,
  );
}

/// La phrase d'un code, dans la langue courante, ou la phrase neutre
/// `ge.codes.autre` si le code n'a pas de texte. Jamais le code brut.
///
/// Une phrase qui porte des valeurs (`{par}`, `{le}`) est une fonction a
/// parametres nommes obligatoires : on l'appelle avec les [params] du serveur,
/// en retirant ceux qu'elle ne prend pas. Si une valeur qu'elle exige manque,
/// repli sur la phrase neutre.
String phraseDuCode(Traductions t, String code, Map<String, Object?> params) {
  final String? phrase = phraseDeCle(t, 'ge.codes.$code', params);
  if (phrase != null) {
    return phrase;
  }
  return phraseDeCle(t, 'ge.codes.$codeAutre', const <String, Object?>{}) ?? '';
}

/// Le texte d'une cle de traduction, avec ses valeurs, ou `null` s'il manque
/// ou ne peut pas s'ecrire.
String? phraseDeCle(Traductions t, String cle, Map<String, Object?> params) {
  final Object? brut = t.$meta.getTranslation(cle);
  if (brut is String) {
    return brut.isEmpty ? null : brut;
  }
  if (brut is! Function) {
    return null;
  }
  final List<MapEntry<String, Object?>> valeurs = <MapEntry<String, Object?>>[
    for (final MapEntry<String, Object?> e in params.entries)
      MapEntry<String, Object?>(e.key, e.value ?? ''),
  ];
  // Du plus grand sous-ensemble au plus petit : la phrase prend ce qu'elle
  // connait, le serveur peut envoyer davantage.
  final int n = valeurs.length > 8 ? 8 : valeurs.length;
  final List<int> masques = <int>[for (int m = (1 << n) - 1; m >= 0; m--) m]
    ..sort((int a, int b) => _bits(b).compareTo(_bits(a)));
  for (final int m in masques) {
    final Map<Symbol, Object?> nommes = <Symbol, Object?>{
      for (int i = 0; i < n; i++)
        if (m & (1 << i) != 0) Symbol(valeurs[i].key): valeurs[i].value,
    };
    try {
      final Object? r = Function.apply(brut, const <Object?>[], nommes);
      if (r is String && r.isNotEmpty) {
        return r;
      }
    } on NoSuchMethodError {
      continue;
    } on TypeError {
      continue;
    }
  }
  return null;
}

int _bits(int v) {
  int n = 0;
  for (int x = v; x != 0; x &= x - 1) {
    n++;
  }
  return n;
}

/// Appelle un geste du serveur et rend sa reponse.
///
/// - 42501 (capacite requise) : [CapaciteManquante] ;
/// - `ok` faux : [GesteRefuse] (code et valeurs de la phrase) ;
/// - toute autre erreur reseau ou serveur : relancee telle quelle, l'ecran
///   dit alors « le geste n'est pas confirme » et rejoue avec la MEME cle.
///
/// [signaler] : faux pour une LECTURE qui emprunte la forme d'un geste
/// (`lister_notes_eleve`) : elle ne change rien, elle ne relit donc rien
/// (sinon chaque ouverture d'un dossier relancerait toutes les listes).
Future<ReponseGeste> appelerGeste(
  SupabaseClient c,
  String nom,
  Map<String, Object?> params, {
  bool signaler = true,
}) async {
  final Object? brut;
  try {
    brut = await c.rpc<Object?>(nom, params: <String, dynamic>{...params});
  } on PostgrestException catch (e) {
    if (e.code == '42501') {
      throw const CapaciteManquante();
    }
    rethrow;
  }
  final ReponseGeste reponse = lireReponse(brut);
  // Ligne 53 (lot 2) : les listes et compteurs concernes se relisent ensemble
  // (`veille_fraicheur.dart`, `apresGeste`), une fois, ici. Apres un REFUS aussi : le serveur a
  // repondu, et ce qu'il refuse (`sous_minimum`, `classe_pleine`,
  // `deja_decide`) dit que l'ecran montrait un etat perime (la page d'une
  // demande disait encore « la classe peut ouvrir »). Pas apres une erreur
  // reseau ni une capacite manquante : rien n'a ete lu.
  if (signaler) signalerGeste();
  if (!reponse.ok) {
    throw GesteRefuse(reponse.code, reponse.params);
  }
  return reponse;
}

// FLUIDITE-REACTIVITE (lot 2, ligne 53 de la carte des consequences,
// 13/12/2026) : le signal « le serveur a repondu a un geste de la gestion
// des eleves » (fait ou refuse).
//
// Ici, a cote d'`appelerGeste` : aucun import d'ecran. Les adaptateurs qui parlent au serveur
// (`appelerGeste`, et les gestes qui ne passent pas par lui) l'emettent sans
// avoir de `Ref` ; le relais monte par l'application (`relaisGestesProvider`,
// `veille_fraicheur.dart`) le recoit et relit, en un seul endroit, toutes les
// listes et tous les compteurs concernes.
/// Le nombre de reponses du serveur a un geste depuis le lancement.
final ValueNotifier<int> gestesAboutis = ValueNotifier<int>(0);

/// Dit que le serveur a repondu a un geste de la gestion des eleves : il l'a
/// fait, l'avait deja fait, ou l'a refuse (un refus dit que l'ecran montrait
/// un etat perime). A appeler APRES la reponse, jamais avant ; jamais sur une
/// erreur reseau (rien n'a ete lu).
void signalerGeste() => gestesAboutis.value++;
