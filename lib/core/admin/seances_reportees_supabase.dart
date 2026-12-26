// SNT : l'adaptateur Supabase des seances reportees, sur les RPC
// `seances_reportees_page` (migration 20261226398975) et
// `fixer_nouvelle_date_seance` (20261106500000) ; H18 : `mes_seances_reportees`
// (l'enseignant) et `seances_reportees_famille`. Le serveur decide de tout ;
// l'adaptateur traduit ses reponses et ses refus, il ne calcule rien.

import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../gestion_eleves/page_curseur.dart';
import 'creation_classe_refusee.dart' show conflitDuDetail;
import 'port_seances_reportees.dart';

/// Lit les lignes de `seances_reportees_page` et de `mes_seances_reportees`.
/// Pure, pour les tests ; une ligne illisible est ecartee, jamais completee.
List<SeanceReportee> seancesReporteesDepuisJson(
  Object? reponse,
) => <SeanceReportee>[
  for (final Object? l in reponse is List ? reponse : const <Object?>[])
    if (l is Map)
      if ((DateTime.tryParse('${l['debut']}'), DateTime.tryParse('${l['fin']}'))
          case (final DateTime debut, final DateTime fin))
        SeanceReportee(
          id: '${l['id']}',
          seanceId: '${l['session_id']}',
          classe: l['classe'] as String? ?? '',
          debut: debut.toUtc(),
          fin: fin.toUtc(),
          fuseau: l['fuseau'] as String? ?? 'UTC',
          enseignant: (l['enseignant'] as String? ?? '').trim(),
          groupeId: l['groupe_id'] as String?,
          proposee: _instant(l['proposee']),
          echeance: _instant(l['echeance']),
          relanceLe: _instant(l['relance_le']),
          preavisHeures: switch (l['preavis_heures']) {
            final num n => n.toInt(),
            _ => null,
          },
        ),
];

/// Lit une page de `seances_reportees_page`. Pure, pour les tests.
PageCurseur<SeanceReportee> pageSeancesReportees(Object? reponse) {
  final PageCurseur<Map<String, Object?>> page =
      PageCurseur<Map<String, Object?>>.depuisJson(
        reponse,
        (Map<String, Object?> ligne) => ligne,
      );
  return PageCurseur<SeanceReportee>(
    lignes: seancesReporteesDepuisJson(page.lignes),
    total: page.total,
    suivant: page.suivant,
    taille: page.taille,
  );
}

/// Un instant du serveur, en UTC ; nul s'il manque ou ne se lit pas.
DateTime? _instant(Object? valeur) =>
    valeur == null ? null : DateTime.tryParse('$valeur')?.toUtc();

/// Lit la liste rendue par `seances_reportees_famille`. Pure, pour les tests ;
/// une ligne illisible est ecartee, jamais completee. Un report dit fixe sans
/// sa nouvelle date, ni son moment, n'est pas dit fixe.
List<ReportFamille> reportsFamilleDepuisJson(Object? reponse) =>
    <ReportFamille>[
      for (final Object? l in reponse is List ? reponse : const <Object?>[])
        if (l is Map)
          if (_instant(l['debut']) case final DateTime debut)
            ReportFamille(
              id: '${l['id']}',
              classe: l['classe'] as String? ?? '',
              debut: debut,
              eleves: <String>[
                for (final Object? e
                    in l['eleves'] is List
                        ? l['eleves'] as List<Object?>
                        : const <Object?>[])
                  if (e != null) '$e',
              ],
              nouvelleDebut: _instant(l['nouvelle_debut']),
              fixeeLe: _instant(l['fixee_le']),
              fixeePar: switch (l['fixee_par']) {
                'enseignant' => AuteurNouvelleDate.enseignant,
                'direction' => AuteurNouvelleDate.direction,
                'application' => AuteurNouvelleDate.application,
                _ => null,
              },
            ),
    ];

/// Le preavis en heures, lu dans le DETAIL d'un refus « trop proche »
/// (`{"heures": 24}`) ; nul s'il ne se lit pas.
int? heuresDuDetail(String? detail) {
  if (detail == null || detail.isEmpty) return null;
  try {
    final Object? lu = jsonDecode(detail);
    return lu is Map && lu['heures'] is num
        ? (lu['heures'] as num).toInt()
        : null;
  } on FormatException {
    return null;
  }
}

/// Vrai quand le code d'une erreur dit que la lecture n'existe pas pour ce
/// compte (`42501`) ou pas encore dans la base (`PGRST202`, `42883`). Pure,
/// pour les tests.
bool lectureSansCapacite(String? code) =>
    code == '42501' || code == 'PGRST202' || code == '42883';

/// Le refus du serveur, d'apres son code et son message. Pure, pour les
/// tests.
NouvelleDateRefusee refusNouvelleDate({
  required String? code,
  required String message,
  String? detail,
}) {
  if (message.startsWith('chevauchement avec une séance existante') ||
      code == '23P01') {
    return NouvelleDateRefusee(
      MotifNouvelleDateRefusee.chevauchement,
      conflit: conflitDuDetail(detail),
    );
  }
  if (message == 'NouvelleDateTropProche') {
    return NouvelleDateRefusee(
      MotifNouvelleDateRefusee.tropProche,
      heures: heuresDuDetail(detail),
    );
  }
  return NouvelleDateRefusee(switch (message) {
    'NouvelleDateInvalide' => MotifNouvelleDateRefusee.datePassee,
    'NouvelleDateDejaFixee' => MotifNouvelleDateRefusee.dejaFixee,
    'SeanceReporteeIntrouvable' => MotifNouvelleDateRefusee.dejaFixee,
    'ClasseClose' => MotifNouvelleDateRefusee.classeClose,
    'NouvelleDateFermee' => MotifNouvelleDateRefusee.jourFerme,
    'NouvelleDateNonAutorisee' => MotifNouvelleDateRefusee.nonAutorisee,
    _ =>
      code == '42501'
          ? MotifNouvelleDateRefusee.nonAutorisee
          : MotifNouvelleDateRefusee.inconnu,
  });
}

/// Les seances reportees servies par Supabase.
class SeancesReporteesSupabase implements PortSeancesReportees {
  /// Cree l'adaptateur.
  const SeancesReporteesSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<PageCurseur<SeanceReportee>> lister({String? curseur}) async =>
      pageSeancesReportees(
        await _client.rpc<Object?>(
          'seances_reportees_page',
          params: <String, Object?>{'p_curseur': curseur},
        ),
      );

  @override
  Future<List<SeanceReportee>> mesReports() async =>
      seancesReporteesDepuisJson(await _lire('mes_seances_reportees'));

  @override
  Future<List<ReportFamille>> reportsFamille() async =>
      reportsFamilleDepuisJson(await _lire('seances_reportees_famille'));

  /// Une lecture que ce compte n'a pas (refus 42501), ou que la base n'a pas
  /// encore (fonction absente tant que la migration n'est pas installee), rend
  /// une liste vide : il n'y a alors rien a dire, et rien ne doit s'afficher
  /// comme un echec. Toute autre erreur remonte.
  Future<Object?> _lire(String fonction) async {
    try {
      return await _client.rpc<Object?>(fonction);
    } on PostgrestException catch (e) {
      if (lectureSansCapacite(e.code)) return const <Object?>[];
      rethrow;
    }
  }

  @override
  Future<String> fixer({
    required String reportId,
    required DateTime debut,
  }) async {
    try {
      final Object? id = await _client.rpc<Object?>(
        'fixer_nouvelle_date_seance',
        params: <String, dynamic>{
          'p_report': reportId,
          'p_debut': debut.toUtc().toIso8601String(),
        },
      );
      if (id is String && id.isNotEmpty) return id;
      throw const FormatException('Réponse de nouvelle date inconnue');
    } on PostgrestException catch (e) {
      throw refusNouvelleDate(
        code: e.code,
        message: e.message,
        detail: e.details?.toString(),
      );
    }
  }
}
