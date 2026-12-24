// Les signets du Moushaf suivent la personne d'un appareil a l'autre
// (directeur, 23/12/2026 : « les signets »). Chaque geste (poser, retirer) porte
// sa date : le plus recent gagne, au serveur comme ici. Un signet retire garde
// sa trace, sinon un second appareil le ferait revenir.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Un geste sur un signet : une page (ou un verset), pose ou retire, quand.
@immutable
class GesteSignet {
  /// Cree un geste.
  const GesteSignet({
    required this.page,
    required this.pose,
    required this.le,
    this.verset,
    this.aEnvoyer = false,
  });

  /// La page du mushaf (1 a 604).
  final int page;

  /// Le verset, « 2:255 », ou `null` pour la page entiere.
  final String? verset;

  /// Vrai : pose ; faux : retire.
  final bool pose;

  /// Quand (UTC).
  final DateTime le;

  /// Vrai tant que le compte ne l'a pas recu.
  final bool aEnvoyer;

  /// Ce que le geste designe : le dernier geste d'une meme cle compte seul.
  String get cle => '$page|${verset ?? ''}';

  /// Le geste, tel que le serveur le recoit et le rend.
  Map<String, Object?> enJson() => <String, Object?>{
    'page': page,
    'verset': verset,
    'pose': pose,
    'le': le.toUtc().toIso8601String(),
  };

  /// Le meme geste, recu par le compte ou non.
  GesteSignet marque({required bool aEnvoyer}) => GesteSignet(
    page: page,
    verset: verset,
    pose: pose,
    le: le,
    aEnvoyer: aEnvoyer,
  );

  /// Relit un geste ; `null` s'il est illisible.
  static GesteSignet? depuis(Object? brut) {
    if (brut is! Map) return null;
    final Object? page = brut['page'];
    final Object? pose = brut['pose'];
    final Object? verset = brut['verset'];
    final Object? le = brut['le'];
    final DateTime? date = le is String ? DateTime.tryParse(le) : null;
    if (page is! int || page < 1 || page > 604) return null;
    if (pose is! bool || date == null) return null;
    return GesteSignet(
      page: page,
      verset: verset is String && verset.isNotEmpty ? verset : null,
      pose: pose,
      le: date.toUtc(),
      aEnvoyer: brut['aEnvoyer'] == true,
    );
  }

  /// La liste, telle que l'appareil la garde.
  static String ecrire(Iterable<GesteSignet> gestes) =>
      jsonEncode(<Map<String, Object?>>[
        for (final GesteSignet g in gestes)
          <String, Object?>{...g.enJson(), if (g.aEnvoyer) 'aEnvoyer': true},
      ]);

  /// Relit ce que l'appareil garde ; un texte illisible vaut aucune liste.
  static List<GesteSignet> lire(String brut) {
    try {
      final Object? liste = jsonDecode(brut);
      return liste is List
          ? <GesteSignet>[for (final Object? g in liste) ?depuis(g)]
          : const <GesteSignet>[];
    } on FormatException {
      return const <GesteSignet>[];
    }
  }
}

/// Le compte, vu par les signets.
// ignore: one_member_abstracts
abstract interface class PortSignets {
  /// Envoie [gestes] (vide : une simple lecture) et rend tous ceux du compte ;
  /// `null` quand aucun compte n'est branche. Leve si l'echange echoue.
  Future<List<GesteSignet>?> echanger(List<GesteSignet> gestes);
}

/// Aucun compte : les signets restent sur l'appareil.
class SignetsSurAppareil implements PortSignets {
  /// Cree le port neutre.
  const SignetsSurAppareil();

  @override
  Future<List<GesteSignet>?> echanger(List<GesteSignet> gestes) async => null;
}

/// Les signets du compte connecte (`signets_mushaf`, 20261226290000).
class SignetsSupabase implements PortSignets {
  /// Cree l'adaptateur.
  const SignetsSupabase(this._client);

  final SupabaseClient _client;

  /// Le nombre de gestes que le serveur accepte d'un coup.
  static const int gestesParEnvoi = 200;

  @override
  Future<List<GesteSignet>?> echanger(List<GesteSignet> gestes) async {
    final Object? rendu = await _client.rpc<Object?>(
      'signets_mushaf',
      params: <String, Object?>{
        'p_gestes': <Map<String, Object?>>[
          for (final GesteSignet g in gestes.take(gestesParEnvoi)) g.enJson(),
        ],
      },
    );
    if (rendu is! List) throw const FormatException('signets illisibles');
    return <GesteSignet>[for (final Object? g in rendu) ?GesteSignet.depuis(g)];
  }
}

/// Le port employe par l'application ; `main.dart` pose celui du compte.
final Provider<PortSignets> portSignetsProvider = Provider<PortSignets>(
  (Ref _) => const SignetsSurAppareil(),
);
