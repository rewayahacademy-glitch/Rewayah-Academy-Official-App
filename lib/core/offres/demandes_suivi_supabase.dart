import 'package:supabase_flutter/supabase_flutter.dart';

import 'port_suivi_demandes.dart';

/// Suivi privé des demandes d'horaires, rendu par le RPC borné au foyer courant.
class DemandesSuiviSupabase implements PortSuiviDemandes {
  DemandesSuiviSupabase(this._client);

  final SupabaseClient _client;

  /// CY-E2 (consigne 29 du directeur, 03/12/2026 : « Tout ce qu'on fait on
  /// pense d'abord à performance et optimisation BD ») : une relecture par
  /// minute au plus, jamais moins (elle etait de 30 secondes).
  static const Duration periode = Duration(minutes: 1);

  /// Vrai une fois que le serveur a dit ne pas connaitre la v2 (installee
  /// par CY-S2) : la v1 est lue sans redemander la v2 a chaque minute.
  bool _sansV2 = false;

  @override
  Stream<List<SuiviDemande>> suivre() async* {
    yield await _charger();
    // Le port ne possède pas de canal Realtime sécurisé : la lecture reste
    // bornée au foyer par le RPC et n'est relancée que tant que l'écran écoute
    // (et que l'application est vue : `fluxQuandVue`, port_suivi_demandes).
    await for (final void _ in Stream<void>.periodic(periode)) {
      yield await _charger();
    }
  }

  Future<List<SuiviDemande>> _charger() async {
    final List<dynamic> rows;
    if (_sansV2) {
      rows = await _client.rpc<List<dynamic>>('suivi_demandes_horaires_foyer');
    } else {
      try {
        // CY-S2 : la v2 rend la prise en charge, l'autre creneau propose
        // (minutes comprises) et son echeance ; 1,8 ms contre 25 ms pour la
        // v1 sur la base locale.
        rows = await _client.rpc<List<dynamic>>(
          'suivi_demandes_horaires_foyer_v2',
        );
      } on PostgrestException catch (e) {
        // Un serveur d'avant CY-S2 : la fonction n'existe pas (PGRST202).
        if (e.code != 'PGRST202') rethrow;
        _sansV2 = true;
        return _charger();
      }
    }
    return rows.map(_suiviDepuisJson).toList(growable: false);
  }

  SuiviDemande _suiviDepuisJson(dynamic raw) {
    if (raw is! Map) {
      throw const FormatException('Suivi de demande invalide');
    }
    final Map<String, dynamic> row = Map<String, dynamic>.from(raw);
    final List<dynamic> rawOccurrences =
        (row['occurrences'] as List<dynamic>?) ?? const <dynamic>[];
    final EtapeDemande etape = switch (row['etape']) {
      'envoyee' => EtapeDemande.envoyee,
      'classe_validee' => EtapeDemande.classeValidee,
      'enseignant_affecte' => EtapeDemande.enseignantAffecte,
      'close' => EtapeDemande.close,
      _ => throw const FormatException('Etape de demande inconnue'),
    };
    return SuiviDemande(
      demandeId: row['demande_id'] as String,
      eleveId: row['eleve_id'] as String,
      prenom: row['prenom'] as String? ?? '',
      etape: etape,
      creneau: CreneauDemande(
        occurrences: rawOccurrences.map((dynamic item) {
          if (item is! Map) {
            throw const FormatException('Occurrence de demande invalide');
          }
          final Map<String, dynamic> occurrence = Map<String, dynamic>.from(
            item,
          );
          return OccurrenceCreneau(
            jourIso: (occurrence['jour_iso'] as num).toInt(),
            heure: (occurrence['heure'] as num).toInt(),
            minute: (occurrence['minute'] as num?)?.toInt() ?? 0,
          );
        }),
      ),
      fuseauIana: row['fuseau_iana'] as String,
      personnalise: row['personnalisee'] as bool? ?? false,
      enseignant: row['enseignant'] as String?,
      debutCours: DateTime.tryParse(row['debut_cours'] as String? ?? ''),
      motif: _motifDepuisCode(row['motif'] as String?),
      peutChoisirAutreCreneau:
          row['peut_choisir_autre_creneau'] as bool? ?? false,
      // CY-S1 : lus seulement si le serveur les rend (cles facultatives).
      priseEnCharge:
          row['pris_en_charge'] == true ||
          row['pris_en_charge'] is Map ||
          row['prise_en_charge_le'] is String,
      contreProposition: etape == EtapeDemande.envoyee
          ? ContrePropositionFamille.depuisJson(
              row['contre_proposition'],
              echeance: row['contre_proposition_echeance'],
            )
          : null,
    );
  }

  MotifCloture? _motifDepuisCode(String? code) => switch (code) {
    'retrait_famille' => MotifCloture.retraitFamille,
    'offre_retiree' => MotifCloture.offreRetiree,
    'classe_non_constituee' => MotifCloture.classeNonConstituee,
    'refus_direction' => MotifCloture.refusDirection,
    'deja_en_classe' => MotifCloture.dejaEnClasse,
    _ => null,
  };
}
