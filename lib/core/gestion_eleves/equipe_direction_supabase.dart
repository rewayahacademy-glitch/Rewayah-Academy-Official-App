// GESTION-ELEVES, V1-E-EQUIPE : l'adaptateur Supabase de l'equipe de la
// direction (contrat §3.5). Il transmet les fonctions `catalogue_capacites`,
// `lister_collaborateurs`, `lire_collaborateur`, `inviter_collaborateur`,
// `donner_capacite`, `retirer_capacite`, `regler_capacites`,
// `attribuer_dossier`, `lire_routage_notifications` et
// `regler_routage_notification`. Il ne calcule aucun droit : `42501` devient
// `CapaciteManquante` (l'ecran demande la double verification puis
// rejoue), `PGRST202` / `42883` dit « pas encore installe », `ok: false` devient
// un `GesteRefuse` avec son code.
library;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../capacites/capacite_indisponible.dart';
import 'modeles_equipe_direction.dart';
import 'modeles_personnes.dart';
import 'page_curseur.dart';
import 'port_equipe_direction.dart';
import 'reponse_geste.dart';

/// L'equipe de la direction servie par Supabase.
class EquipeDirectionSupabase implements PortEquipeDirection {
  /// Cree l'adaptateur sur le client de l'application.
  EquipeDirectionSupabase(SupabaseClient client)
    : _appel = ((String f, Map<String, dynamic> p) =>
          client.rpc<Object?>(f, params: p));

  /// Cree l'adaptateur sur un appel injecte (tests).
  EquipeDirectionSupabase.avecAppel(this._appel);

  final Future<Object?> Function(String fonction, Map<String, dynamic> params)
  _appel;

  Future<Object?> _rpc(String fonction, [Map<String, dynamic>? params]) async {
    try {
      return await _appel(fonction, params ?? const <String, dynamic>{});
    } on PostgrestException catch (e) {
      if (e.code == '42501') throw const CapaciteManquante();
      if (e.code == 'PGRST202' || e.code == '42883') {
        throw const CapaciteIndisponible(dependanceEquipeDirection);
      }
      rethrow;
    }
  }

  Future<ReponseGeste> _geste(
    String fonction,
    Map<String, dynamic> params,
  ) async {
    final ReponseGeste r = lireReponse(await _rpc(fonction, params));
    if (!r.ok) throw GesteRefuse(r.code, r.params);
    return r;
  }

  @override
  Future<List<RubriqueCapacites>> catalogue() async {
    final Object? brut = await _rpc('catalogue_capacites');
    final Object? liste = brut;
    final List<RubriqueCapacites> r =
        <RubriqueCapacites>[
          if (liste is List)
            for (final Object? l in liste)
              if (RubriqueCapacites.depuisJson(l)
                  case final RubriqueCapacites v)
                v,
        ]..sort(
          (RubriqueCapacites a, RubriqueCapacites b) =>
              a.ordre.compareTo(b.ordre),
        );
    return r;
  }

  @override
  Future<EquipeDirection> lister() async =>
      EquipeDirection.depuisJson(await _rpc('lister_collaborateurs'));

  @override
  Future<Collaborateur?> lire(String profil) async => Collaborateur.depuisJson(
    await _rpc('lire_collaborateur', <String, dynamic>{'p_profil': profil}),
  );

  @override
  Future<ReponseGeste> inviter(
    String courriel,
    String nom, {
    List<String>? capacites,
    required String motif,
    required String cle,
  }) => _geste('inviter_collaborateur', <String, dynamic>{
    'p_courriel': courriel,
    'p_nom': nom,
    'p_capacites': capacites,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> donner(
    String profil,
    String code, {
    required String motif,
    required String cle,
  }) => _geste('donner_capacite', <String, dynamic>{
    'p_profil': profil,
    'p_capacite': code,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> retirer(
    String profil,
    String code, {
    required String motif,
    required String cle,
  }) => _geste('retirer_capacite', <String, dynamic>{
    'p_profil': profil,
    'p_capacite': code,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> regler(
    String profil, {
    required List<String> accordees,
    required List<String> retirees,
    required String motif,
    required String cle,
  }) => _geste('regler_capacites', <String, dynamic>{
    'p_profil': profil,
    'p_accordees': accordees,
    'p_retirees': retirees,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> attribuerDossier(
    String foyer,
    String? responsable, {
    required String motif,
    required String cle,
  }) => _geste('attribuer_dossier', <String, dynamic>{
    'p_foyer': foyer,
    'p_responsable': responsable,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<PageCurseur<MarqueFamille>> mesDossiers({String? curseur}) async {
    final Object? brut = await _rpc('mes_dossiers', <String, dynamic>{
      'p_curseur': curseur,
    });
    if (brut is! Map) throw const FormatException('Page illisible');
    final Object? liste = brut['familles'];
    final List<MarqueFamille> lignes = <MarqueFamille>[
      if (liste is List)
        for (final Object? l in liste)
          if (l is Map && l['id'] is String)
            MarqueFamille(
              id: l['id'] as String,
              nom: (l['nom'] as String?) ?? '',
              membres: (l['eleves'] as num?)?.toInt() ?? 0,
              couleur: 0,
            ),
    ];
    return PageCurseur<MarqueFamille>(
      lignes: lignes,
      total: (brut['total'] as num?)?.toInt() ?? lignes.length,
      suivant: brut['suivant'] as String?,
      taille: lignes.length,
    );
  }

  @override
  Future<List<RoutageNotification>> routage() async {
    final Object? brut = await _rpc('lire_routage_notifications');
    final Object? liste = brut is Map ? brut['routes'] : null;
    return <RoutageNotification>[
      if (liste is List)
        for (final Object? l in liste)
          if (RoutageNotification.depuisJson(l)
              case final RoutageNotification v)
            v,
    ];
  }

  @override
  Future<ReponseGeste> reglerRoutage(
    String evenement,
    ModeRoutage mode,
    bool copieSuperAdmin, {
    required String motif,
    required String cle,
  }) => _geste('regler_routage_notification', <String, dynamic>{
    'p_evenement': evenement,
    'p_mode': mode.code,
    'p_copie_super_admin': copieSuperAdmin,
    'p_motif': motif,
    'p_cle': cle,
  });
}
