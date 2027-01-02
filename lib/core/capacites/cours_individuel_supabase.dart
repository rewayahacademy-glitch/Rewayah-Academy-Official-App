import 'package:supabase_flutter/supabase_flutter.dart';

import '../finance/montant.dart';
import 'port_cours_individuel.dart';
import 'rpc_finance_supabase.dart';

/// Le nom de la capacite quand le serveur ne la sert pas encore.
const String dependanceIndividuel = 'COURS-INDIVIDUEL';

/// Les cours individuels servis par Supabase.
class CoursIndividuelSupabase implements PortCoursIndividuel {
  /// Cree l'adaptateur sur le client de l'application.
  CoursIndividuelSupabase(SupabaseClient client)
    : _appel = appelRpcSupabase(client);

  /// Cree l'adaptateur sur un appel injecte (tests).
  CoursIndividuelSupabase.avecAppel(this._appel);

  final AppelRpc _appel;

  Future<Object?> _appeler(String fonction, Map<String, dynamic> params) async {
    try {
      return await appelerFinance(
        _appel,
        fonction,
        dependanceIndividuel,
        params,
      );
    } on PostgrestException catch (e) {
      if (e.message.contains('PrixInvalide')) throw const PrixCoursRefuse();
      rethrow;
    }
  }

  @override
  Future<DepartCoursIndividuel> depart() async {
    final Map<String, dynamic> j = objetJson(
      await _appeler('cours_individuel', <String, dynamic>{'p_classe': null}),
      'cours_individuel',
    );
    return DepartCoursIndividuel(
      prix: Montant(entierJson(j, 'prix_mineur'), texteJson(j, 'devise')),
      // Absent d'un serveur d'avant le prix adulte.
      prixAdulte: j['prix_adulte_mineur'] == null
          ? null
          : Montant(
              entierJson(j, 'prix_adulte_mineur'),
              texteJson(j, 'devise'),
            ),
      dureeMinutes: entierJson(j, 'duree_minutes'),
      seancesParSemaine: entierJson(j, 'seances_par_semaine'),
    );
  }

  @override
  Future<CoursIndividuel?> lire(String classeId) async {
    final Object? rendu = await _appeler('cours_individuel', <String, dynamic>{
      'p_classe': classeId,
    });
    return rendu == null ? null : decoder(rendu);
  }

  @override
  Future<CoursIndividuel> fixerPrix(String classeId, Montant prix) async =>
      decoder(
        await _appeler('cours_individuel_fixer_prix', <String, dynamic>{
          'p_classe': classeId,
          'p_prix_mineur': prix.mineur,
        }),
      );

  /// Un mois ; nul si le serveur dit qu'il n'est pas encore connu.
  static DateTime? _mois(Map<String, dynamic> j, String cle) =>
      j[cle] == null ? null : DateTime.parse(texteJson(j, cle));

  /// Le cours rendu par le serveur.
  static CoursIndividuel decoder(Object? rendu) {
    final Map<String, dynamic> j = objetJson(rendu, 'cours_individuel');
    final String devise = texteJson(j, 'devise');
    final Object? suivant = j['prix_suivant_mineur'];
    final Object? heure = j['enseignant_heure_mineur'];
    return CoursIndividuel(
      prix: Montant(entierJson(j, 'prix_mineur'), devise),
      effetLe: _mois(j, 'effet_le'),
      // Absent d'un serveur d'avant.
      pageOuverte: j['page_ouverte'] == true,
      enseignantHeure: heure is int ? Montant(heure, devise) : null,
      suivant: suivant is int
          ? (prix: Montant(suivant, devise), des: _mois(j, 'prix_suivant_le'))
          : null,
    );
  }
}
