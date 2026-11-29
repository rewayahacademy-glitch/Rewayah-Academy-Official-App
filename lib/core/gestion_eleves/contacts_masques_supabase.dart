// GESTION-ELEVES, V1-E-EQUIPE : l'adaptateur Supabase des contacts masques
// (`lister_signalements_contact`, `lire_signalement_contact`,
// `traiter_signalement_contact`). Il ne decide rien : `42501` devient
// `CapaciteManquante`, `PGRST202` « pas encore installe », `ok: false` un
// `GesteRefuse` avec son code (`motif_requis`, `deja_decide`...).
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../capacites/capacite_indisponible.dart';
import 'page_curseur.dart';
import 'port_contacts_masques.dart';
import 'reponse_geste.dart';

/// Les contacts masques servis par Supabase.
class ContactsMasquesSupabase implements PortContactsMasques {
  /// Cree l'adaptateur sur le client de l'application.
  ContactsMasquesSupabase(SupabaseClient client)
    : _appel = ((String f, Map<String, dynamic> p) =>
          client.rpc<Object?>(f, params: p));

  /// Cree l'adaptateur sur un appel injecte (tests).
  ContactsMasquesSupabase.avecAppel(this._appel);

  final Future<Object?> Function(String fonction, Map<String, dynamic> params)
  _appel;

  Future<Object?> _rpc(String fonction, Map<String, dynamic> params) async {
    try {
      return await _appel(fonction, params);
    } on PostgrestException catch (e) {
      if (e.code == '42501') throw const CapaciteManquante();
      if (e.code == 'PGRST202' || e.code == '42883') {
        throw const CapaciteIndisponible(dependanceContactsMasques);
      }
      rethrow;
    }
  }

  @override
  Future<PageCurseur<SignalementContact>> lister(
    VueSignalementsContact vue, {
    String? curseur,
  }) async => PageCurseur<SignalementContact>.depuisJson(
    await _rpc('lister_signalements_contact', <String, dynamic>{
      'p_vue': vue.code,
      'p_curseur': curseur,
    }),
    SignalementContact.depuisJson,
  );

  @override
  Future<MessageSignale> lire(String id, {required String motif}) async {
    final ReponseGeste r = lireReponse(
      await _rpc('lire_signalement_contact', <String, dynamic>{
        'p_id': id,
        'p_motif': motif,
      }),
    );
    if (!r.ok) throw GesteRefuse(r.code, r.params);
    return MessageSignale.depuisDonnees(r.donnees);
  }

  @override
  Future<ReponseGeste> traiter(
    String id,
    DecisionContact decision, {
    String? note,
    required String cle,
  }) async {
    final ReponseGeste r = lireReponse(
      await _rpc('traiter_signalement_contact', <String, dynamic>{
        'p_id': id,
        'p_decision': decision.code,
        'p_note': note,
        'p_cle': cle,
      }),
    );
    if (!r.ok) throw GesteRefuse(r.code, r.params);
    return r;
  }
}
