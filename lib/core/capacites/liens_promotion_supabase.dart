// Adaptateur LIENS-PROMOTION : `liens_promotion`, `liens_promotion_creer` et
// `lien_promotion_ranger` (migration 20261222600000), réservées à la direction
// par le serveur.

import 'package:supabase_flutter/supabase_flutter.dart';

import 'permission_insuffisante.dart';
import 'port_liens_promotion.dart';
import 'rpc_finance_supabase.dart';

/// Le nom de la capacité quand le serveur ne la sert pas encore.
const String dependanceLiens = 'LIENS-PROMOTION';

/// Les liens servis par Supabase.
class LiensPromotionSupabase implements PortLiensPromotion {
  /// Cree l'adaptateur sur le client de l'application.
  LiensPromotionSupabase(SupabaseClient client)
    : _appel = appelRpcSupabase(client);

  /// Cree l'adaptateur sur un appel injecte (tests).
  LiensPromotionSupabase.avecAppel(this._appel);

  final AppelRpc _appel;

  Future<Object?> _appeler(String fonction, Map<String, dynamic> params) async {
    try {
      return await appelerFinance(_appel, fonction, dependanceLiens, params);
    } on PostgrestException catch (e) {
      if (e.code == '42501') {
        throw const PermissionInsuffisante(dependanceLiens);
      }
      if (e.message.contains('FinPrise')) throw const FinLienPrise();
      rethrow;
    }
  }

  @override
  Future<LecturePromotion> lire({int? jours}) async {
    final Map<String, dynamic> j = objetJson(
      await _appeler('liens_promotion', <String, dynamic>{'p_jours': jours}),
      'liens_promotion',
    );
    return LecturePromotion(
      liens: <LienPromotion>[
        for (final Object? l in listeJson(j['liens'], 'liens'))
          _lien(objetJson(l, 'lien')),
      ],
      sansLien: entierJson(
        objetJson(j['sans_lien'], 'sans_lien'),
        'inscriptions',
      ),
    );
  }

  LienPromotion _lien(Map<String, dynamic> j) => LienPromotion(
    fin: texteJson(j, 'ref'),
    nom: texteNullableJson(j, 'nom'),
    source: SourceLien.values.asNameMap()[j['source']],
    page: PageLien.values.asNameMap()[j['page']] ?? PageLien.accueil,
    langue: texteNullableJson(j, 'langue') ?? 'fr',
    promotion: texteNullableJson(j, 'promotion'),
    range: booleenJson(j, 'range'),
    visites: entierJson(j, 'visites'),
    clics: entierJson(j, 'clics'),
    inscriptions: entierJson(j, 'inscriptions'),
    candidats: entierJson(j, 'candidats'),
    eleves: entierJson(j, 'eleves'),
    payes: entierJson(j, 'payes'),
  );

  @override
  Future<List<String>> creer(
    List<({String fin, String nom})> liens, {
    required SourceLien source,
    required PageLien page,
    required String langue,
    String? promotion,
  }) async => <String>[
    for (final Object? fin in listeJson(
      await _appeler('liens_promotion_creer', <String, dynamic>{
        'p_liens': <Map<String, String>>[
          for (final (:String fin, :String nom) in liens)
            <String, String>{'ref': fin, 'nom': nom.trim()},
        ],
        'p_source': source.name,
        'p_page': page.name,
        'p_langue': langue,
        'p_promotion': promotion,
      }),
      'liens_promotion_creer',
    ))
      '$fin',
  ];

  @override
  Future<void> ranger(String fin, {required bool ranger}) => _appeler(
    'lien_promotion_ranger',
    <String, dynamic>{'p_ref': fin, 'p_ranger': ranger},
  );
}
