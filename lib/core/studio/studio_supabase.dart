import 'package:supabase_flutter/supabase_flutter.dart';

import '../candidature/fuseau_appareil.dart';
import '../capacites/permission_insuffisante.dart';
import '../capacites/rpc_finance_supabase.dart';
import 'modeles_studio.dart';
import 'port_studio.dart';

/// Le Studio servi par Supabase.
class StudioSupabase implements PortStudio {
  /// Cree l'adaptateur sur le client de l'application.
  StudioSupabase(SupabaseClient client) : _appel = appelRpcSupabase(client);

  /// Cree l'adaptateur sur un appel injecte (tests).
  StudioSupabase.avecAppel(this._appel);

  final AppelRpc _appel;

  Future<Object?> _appeler(
    String fonction, [
    Map<String, dynamic> params = const <String, dynamic>{},
  ]) async {
    try {
      return await appelerFinance(_appel, fonction, dependanceStudio, params);
    } on PostgrestException catch (e) {
      if (e.code == '42501') {
        throw const PermissionInsuffisante(dependanceStudio);
      }
      if (e.code == '22023') throw const RefusStudio();
      rethrow;
    }
  }

  static DateTime? _instant(Object? v) =>
      v is String ? DateTime.tryParse(v) : null;

  static List<Map<String, dynamic>> _objets(Object? v, String cle) =>
      <Map<String, dynamic>>[
        for (final Object? l in listeJson(v, cle)) objetJson(l, cle),
      ];

  static ObjectifStudio? _objectif(Object? v) {
    if (v == null) return null;
    final Map<String, dynamic> j = objetJson(v, 'objectif');
    return ObjectifStudio(
      jour: entierJson(j, 'jour'),
      semaine: entierJson(j, 'semaine'),
    );
  }

  @override
  Future<MonStudio> lire() async {
    final Map<String, dynamic> j = objetJson(
      await _appeler('mon_studio', <String, dynamic>{
        'p_fuseau': fuseauIanaAppareil(),
      }),
      'mon_studio',
    );
    final Map<String, dynamic> fait = objetJson(j['fait'], 'fait');
    final Map<String, dynamic>? retour = j['retour'] == null
        ? null
        : objetJson(j['retour'], 'retour');
    return MonStudio(
      prenom: texteNullableJson(j, 'prenom'),
      femmes: switch (j['cote']) {
        'female' => true,
        'male' => false,
        _ => null,
      },
      travaux: <TravailStudio>[
        for (final Object? t in listeJson(j['travaux'], 'travaux'))
          ?TravailStudio.de(t),
      ],
      objectif: _objectif(j['objectif']),
      fait: FaitStudio(
        jour: entierJson(fait, 'jour'),
        semaine: entierJson(fait, 'semaine'),
        reponses: <ReponseStudio, int>{
          for (final ReponseStudio r in ReponseStudio.values)
            r: entierJson(fait, r.name),
        },
      ),
      taches: <TacheStudio>[
        for (final Map<String, dynamic> t in _objets(j['taches'], 'taches'))
          if (NatureTache.values.asNameMap()[t['nature']]
              case final NatureTache nature)
            TacheStudio(
              nature: nature,
              candidatureId: texteJson(t, 'id'),
              reference: texteJson(t, 'reference'),
              nom: texteJson(t, 'nom'),
              depuis: _instant(t['depuis']),
              raison: texteNullableJson(t, 'raison'),
            ),
      ],
      total: entierJson(j, 'total'),
      retour: retour == null
          ? null
          : RetourStudio(
              bien: retour['verdict'] == 'bien',
              reference: texteJson(retour, 'reference'),
              nom: texteJson(retour, 'nom'),
              reponse: ReponseStudio.de(retour['reponse']),
              raison: texteNullableJson(retour, 'raison'),
              poseLe: _instant(retour['poseLe']),
              reponduLe: _instant(retour['reponduLe']),
            ),
    );
  }

  @override
  Future<void> laisser(
    String candidatureId, {
    required String cle,
    String? remarque,
  }) async {
    await _appeler('studio_laisser', <String, dynamic>{
      'p_candidature': candidatureId,
      'p_remarque': remarque,
      'p_cle': cle,
    });
  }

  @override
  Future<List<RessourceStudio>> ressources() async => <RessourceStudio>[
    for (final Map<String, dynamic> r in _objets(
      await _appeler('studio_ressources'),
      'studio_ressources',
    ))
      RessourceStudio(
        id: texteJson(r, 'id'),
        nature:
            NatureRessource.values.asNameMap()[r['nature']] ??
            NatureRessource.lien,
        titre: texteJson(r, 'titre'),
        adresse: texteJson(r, 'adresse'),
        travail: TravailStudio.de(r['travail']),
        utilite: texteNullableJson(r, 'utilite'),
        minutes: r['minutes'] is int ? r['minutes'] as int : null,
        creeLe: _instant(r['creeLe']),
      ),
  ];

  @override
  Future<SuiviStudio> suivre() async {
    final Map<String, dynamic> j = objetJson(
      await _appeler('studio_suivi'),
      'studio_suivi',
    );
    return SuiviStudio(
      personnes: <PersonneStudio>[
        for (final Map<String, dynamic> p in _objets(
          j['personnes'],
          'personnes',
        ))
          if (TravailStudio.de(p['travail']) case final TravailStudio travail)
            PersonneStudio(
              profilId: texteJson(p, 'profilId'),
              nom: texteNullableJson(p, 'nom') ?? '',
              travail: travail,
              jour: entierJson(p, 'jour'),
              semaine: entierJson(p, 'semaine'),
              objectif: _objectif(p['objectif']),
              derniere: _instant(p['derniere']),
            ),
      ],
      aRelire: <DecisionARelire>[
        for (final Map<String, dynamic> d in _objets(j['aRelire'], 'aRelire'))
          if (ReponseStudio.de(d['reponse']) case final ReponseStudio reponse)
            DecisionARelire(
              evenementId: entierJson(d, 'evenementId'),
              nom: texteNullableJson(d, 'nom') ?? '',
              reference: texteJson(d, 'reference'),
              candidat: texteJson(d, 'candidat'),
              reponse: reponse,
              le: _instant(d['le']),
            ),
      ],
      laisses: <DossierLaisse>[
        for (final Map<String, dynamic> d in _objets(j['laisses'], 'laisses'))
          DossierLaisse(
            id: texteJson(d, 'id'),
            reference: texteJson(d, 'reference'),
            candidat: texteJson(d, 'candidat'),
            nom: texteNullableJson(d, 'nom') ?? '',
            remarque: texteNullableJson(d, 'remarque'),
            le: _instant(d['le']),
          ),
      ],
    );
  }

  @override
  Future<List<({String id, String nom})>> personnes() async =>
      <({String id, String nom})>[
        for (final Map<String, dynamic> p in _objets(
          await _appeler('lister_personnes_mission'),
          'lister_personnes_mission',
        ))
          (id: texteJson(p, 'id'), nom: texteNullableJson(p, 'nom') ?? ''),
      ];

  @override
  Future<void> confier(
    String profilId, {
    required TravailStudio travail,
    required ObjectifStudio objectif,
    required String cle,
  }) async {
    await _appeler('studio_confier', <String, dynamic>{
      'p_profil': profilId,
      'p_travail': travail.name,
      'p_jour': objectif.jour,
      'p_semaine': objectif.semaine,
      'p_cle': cle,
    });
  }

  @override
  Future<void> repondre(
    int evenementId, {
    required bool bien,
    String? raison,
  }) async {
    await _appeler('studio_retourner', <String, dynamic>{
      'p_evenement': evenementId,
      'p_verdict': bien ? 'bien' : 'reprendre',
      'p_raison': raison,
    });
  }

  @override
  Future<void> ajouterRessource({
    required NatureRessource nature,
    required String titre,
    required String adresse,
    required String cle,
    TravailStudio? travail,
    String? utilite,
    int? minutes,
  }) async {
    await _appeler('studio_ressource_ajouter', <String, dynamic>{
      'p_travail': travail?.name,
      'p_nature': nature.name,
      'p_titre': titre,
      'p_utilite': utilite,
      'p_adresse': adresse,
      'p_minutes': minutes,
      'p_cle': cle,
    });
  }

  @override
  Future<void> retirerRessource(String id) async {
    await _appeler('studio_ressource_retirer', <String, dynamic>{'p_id': id});
  }
}
