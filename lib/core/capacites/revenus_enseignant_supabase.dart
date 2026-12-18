// Adaptateur FI-BR-11 : les revenus de l'enseignant connecte, lus par
// `mes_revenus_enseignant` et `mes_revenus_mois_disponibles` (migration
// 20261017160000). Le serveur borne la lecture a la session : aucun
// identifiant d'enseignant n'est envoye.
//
// Deux capacites restent indisponibles, faute de source serveur : le releve
// des mois arretes (aucune cloture mensuelle n'existe) et, pour un mois sans
// regle de remuneration, la vue elle-meme (`regle` nulle).
//
// REVENUS-VERITE (06/11/2026, migration 20261110200000) : ni base, ni
// plafond, ni sieges eligibles ; le detail par seance et par eleve (present
// ou absent, part calculee par le serveur) et le jour de paie (`versement`).

import 'package:supabase_flutter/supabase_flutter.dart';

import 'autres_revenus_supabase.dart';
import 'capacite_indisponible.dart';
import 'examens_paie_supabase.dart';
import 'port_revenus_enseignant.dart';
import 'rpc_finance_supabase.dart';

const String _dependance = 'FI-BR-11';

/// Les revenus servis par Supabase.
class RevenusEnseignantSupabase implements PortRevenusEnseignant {
  /// Cree l'adaptateur sur le client de l'application.
  RevenusEnseignantSupabase(SupabaseClient client)
    : _appel = appelRpcSupabase(client);

  /// Cree l'adaptateur sur un appel injecte (tests).
  RevenusEnseignantSupabase.avecAppel(this._appel);

  final AppelRpc _appel;

  @override
  Future<RevenusEnseignant> moisEnCours() => _lire(null);

  @override
  Future<RevenusEnseignant> duMois(DateTime mois) => _lire(mois);

  Future<RevenusEnseignant> _lire(DateTime? mois) async {
    final Object? brut = await appelerFinance(
      _appel,
      'mes_revenus_enseignant',
      _dependance,
      <String, dynamic>{
        'p_mois': mois == null ? null : _jour(DateTime(mois.year, mois.month)),
      },
    );
    return decoderRevenus(brut, await _durees(mois), await _motifs(mois));
  }

  /// PAIE-45-47 : la regle du mois et, par seance, le motif de la paie et celui
  /// de chaque eleve (`mes_motifs_paie_enseignant`). Une lecture absente
  /// (migration non installee) ou en echec ne casse pas les revenus : sans
  /// motifs, l'ecran garde la presence seule et ne dit aucune regle.
  Future<Map<String, dynamic>> _motifs(DateTime? mois) async {
    try {
      final Object? brut = await appelerFinance(
        _appel,
        'mes_motifs_paie_enseignant',
        _dependance,
        <String, dynamic>{
          'p_mois': mois == null
              ? null
              : _jour(DateTime(mois.year, mois.month)),
        },
      );
      return objetJson(brut, 'motifs');
    } on Object {
      return const <String, dynamic>{};
    }
  }

  /// REVENUS-DUREE-PAYEE : la duree payee et les minutes connectees dans la
  /// fenetre, par seance, lues par `mes_durees_payees_enseignant`. Une lecture
  /// absente (migration non installee) ou en echec ne casse pas les revenus :
  /// les durees restent `null` et l'ecran le dit, sans rien inventer.
  Future<Map<String, Map<String, dynamic>>> _durees(DateTime? mois) async {
    try {
      final Object? brut = await appelerFinance(
        _appel,
        'mes_durees_payees_enseignant',
        _dependance,
        <String, dynamic>{
          'p_mois': mois == null
              ? null
              : _jour(DateTime(mois.year, mois.month)),
        },
      );
      return <String, Map<String, dynamic>>{
        for (final Object? d in listeJson(brut, 'durees'))
          texteJson(objetJson(d, 'duree'), 'seanceId'): objetJson(d, 'duree'),
      };
    } on Object {
      return const <String, Map<String, dynamic>>{};
    }
  }

  @override
  Future<List<DateTime>> moisDisponibles() async {
    final Object? brut = await appelerFinance(
      _appel,
      'mes_revenus_mois_disponibles',
      _dependance,
    );
    return List<DateTime>.unmodifiable(<DateTime>[
      for (final Object? m in listeJson(brut, 'mois')) dateJson(m, 'mois'),
    ]);
  }

  /// Aucune cloture mensuelle n'existe cote serveur : jamais un releve
  /// invente.
  @override
  Future<List<LigneReleve>> releve() =>
      Future<List<LigneReleve>>.error(const CapaciteIndisponible(_dependance));

  /// Decode la reponse de `mes_revenus_enseignant`, sans rien recalculer.
  ///
  /// [durees] : les durees payees par seance (`mes_durees_payees_enseignant`),
  /// vides quand la lecture manque.
  /// [motifs] : la lecture de `mes_motifs_paie_enseignant` (PAIE-45-47), vide
  /// quand elle manque.
  static RevenusEnseignant decoderRevenus(
    Object? brut, [
    Map<String, Map<String, dynamic>> durees =
        const <String, Map<String, dynamic>>{},
    Map<String, dynamic> motifs = const <String, dynamic>{},
  ]) {
    final RegleAbsence? regle = _regle(motifs['regle']);
    final Map<String, Map<String, dynamic>> parSeance =
        <String, Map<String, dynamic>>{
          if (motifs['seances'] is List<dynamic>)
            for (final Object? m in motifs['seances'] as List<dynamic>)
              if (m is Map<String, dynamic> && m['seanceId'] is String)
                m['seanceId'] as String: m,
        };
    final Map<String, dynamic> j = objetJson(brut, 'revenus');
    if (j['regle'] == null) throw const CapaciteIndisponible(_dependance);
    final Map<String, dynamic> t = objetJson(j['total'], 'total');
    final Object? versement = j['versement'];
    return RevenusEnseignant(
      debut: dateJson(j['debut'], 'debut'),
      fin: dateJson(j['fin'], 'fin'),
      classes: List<RevenusClasse>.unmodifiable(<RevenusClasse>[
        for (final Object? c in listeJson(j['classes'], 'classes'))
          _classe(objetJson(c, 'classe')),
      ]),
      seances: List<RevenusSeance>.unmodifiable(<RevenusSeance>[
        if (j['seances'] != null)
          for (final Object? s in listeJson(j['seances'], 'seances'))
            _seance(objetJson(s, 'seance'), durees, parSeance, regle),
      ]),
      total: TotalRevenus(
        minutesAssurees: entierJson(t, 'minutesAssurees'),
        capacite: entierJson(t, 'capacite'),
        tauxHoraireMoyen: montantJson(t['tauxHoraireMoyen'], 'tauxMoyen'),
      ),
      totalEstime: montantJson(j['totalEstime'], 'totalEstime'),
      versement: versement == null
          ? null
          : _fenetre(objetJson(versement, 'versement')),
      autres: List<AutreRevenu>.unmodifiable(<AutreRevenu>[
        if (j['autres'] != null)
          for (final Object? a in listeJson(j['autres'], 'autres'))
            AutresRevenusSupabase.ligne(objetJson(a, 'autre')),
      ]),
      totalAutres: montantNullableJson(j['totalAutres'], 'totalAutres'),
      allocationInternet: montantNullableJson(
        j['allocationInternet'],
        'allocationInternet',
      ),
      // REVENUS (07/11/2026, migration 20261121200000) : absents avant.
      totalARecevoir: montantNullableJson(
        j['totalARecevoir'],
        'totalARecevoir',
      ),
      totalAttenteCahier: montantNullableJson(
        j['totalAttenteCahier'],
        'totalAttenteCahier',
      ),
      // REVENUS-DUREE-PAYEE (migration 20261125310000) : absent avant.
      seancesSansDureePayee: j['seancesSansDureePayee'] is num
          ? (j['seancesSansDureePayee'] as num).toInt()
          : null,
      // PAIE-45-47 (migration 20261211143000) : absente avant.
      regleAbsence: regle,
      // PAIE-SUITE (migration 20261211261000) : absent avant ou sans
      // remplacement.
      remplacements: _remplacements(j['remplacement']),
      // POINT-DE-SEANCE (migration 20261211294000) : absent avant ou sans
      // point manquant.
      attentePoint: attentePointJson(j['attentePoint']),
    );
  }

  /// Lit `attentePoint` (enseignant et direction) ; `null` sans attente.
  static AttentePoint? attentePointJson(Object? a) {
    if (a is! Map<String, dynamic>) return null;
    return AttentePoint(
      nombre: entierJson(a, 'nombre'),
      seances: List<SeanceSansPoint>.unmodifiable(<SeanceSansPoint>[
        for (final Object? x in listeJson(a['seances'], 'seances'))
          _seanceSansPoint(objetJson(x, 'seance')),
      ]),
    );
  }

  static SeanceSansPoint _seanceSansPoint(Map<String, dynamic> x) =>
      SeanceSansPoint(
        seanceId: texteJson(x, 'seanceId'),
        classe: texteNullableJson(x, 'classe') ?? '',
        debut: instantJson(x['debut'], 'debut').toLocal(),
      );

  static RemplacementsVersement? _remplacements(Object? r) {
    if (r is! Map<String, dynamic>) return null;
    return RemplacementsVersement(
      gainsMois: montantJson(r['gainsMois'], 'gainsMois'),
      reportEntrant: montantJson(r['reportEntrant'], 'reportEntrant'),
      minimum: montantJson(r['minimum'], 'minimum'),
      verse: montantJson(r['verse'], 'verse'),
      retenu: montantJson(r['retenu'], 'retenu'),
    );
  }

  static CorrectionPaie? _correction(Object? c) {
    if (c is! Map<String, dynamic>) return null;
    return CorrectionPaie(
      ancien: montantJson(c['ancien'], 'ancien'),
      nouveau: montantJson(c['nouveau'], 'nouveau'),
      ecart: montantJson(c['ecart'], 'ecart'),
    );
  }

  static RegleAbsence? _regle(Object? r) {
    if (r is! Map<String, dynamic>) return null;
    final Object? presence = r['presenceMinutes'];
    final Object? classeVide = r['classeVideMinutes'];
    if (presence is! num || classeVide is! num) return null;
    return RegleAbsence(
      presenceMinutes: presence.toInt(),
      classeVideMinutes: classeVide.toInt(),
    );
  }

  static FenetreVersement _fenetre(Map<String, dynamic> v) => FenetreVersement(
    du: dateJson(v['du'], 'du'),
    au: dateJson(v['au'], 'au'),
  );

  static TypeClasseRevenus _type(Object? x) => switch (x) {
    'enfants' => TypeClasseRevenus.enfants,
    'debutants' => TypeClasseRevenus.debutants,
    'adultes' => TypeClasseRevenus.adultes,
    _ => throw FormatException('type de classe inconnu: $x'),
  };

  static RevenusClasse _classe(Map<String, dynamic> c) => RevenusClasse(
    classeId: texteJson(c, 'classeId'),
    classe: texteJson(c, 'classe'),
    type: _type(c['type']),
    minutesAssurees: entierJson(c, 'minutesAssurees'),
    capacite: entierJson(c, 'capacite'),
    tauxHoraireEffectif: montantJson(c['tauxHoraireEffectif'], 'taux'),
    montantEstime: montantJson(c['montantEstime'], 'montant'),
    montantARecevoir: montantNullableJson(
      c['montantARecevoir'],
      'montantARecevoir',
    ),
    enRemplacement: booleenJson(c, 'enRemplacement'),
  );

  static int? _minutesOuNul(Map<String, dynamic>? d, String cle) {
    final Object? v = d?[cle];
    return v is num ? v.toInt() : null;
  }

  static RevenusSeance _seance(
    Map<String, dynamic> s,
    Map<String, Map<String, dynamic>> durees,
    Map<String, Map<String, dynamic>> motifs,
    RegleAbsence? regle,
  ) {
    final Map<String, dynamic>? m = motifs[s['seanceId']];
    final Map<String, Map<String, dynamic>> elevesMotif =
        <String, Map<String, dynamic>>{
          if (m?['eleves'] is List<dynamic>)
            for (final Object? e in m!['eleves'] as List<dynamic>)
              if (e is Map<String, dynamic> && e['eleveId'] is String)
                e['eleveId'] as String: e,
        };
    return _seanceAvecMotifs(s, durees, m, elevesMotif, regle);
  }

  static RevenusSeance _seanceAvecMotifs(
    Map<String, dynamic> s,
    Map<String, Map<String, dynamic>> durees,
    Map<String, dynamic>? m,
    Map<String, Map<String, dynamic>> elevesMotif,
    RegleAbsence? regle,
  ) => RevenusSeance(
    motifPaie: MotifPaieSeance.depuisJson(m?['motif']),
    // H13 : la valeur employee pour cette seance quand le serveur l'a ecrite,
    // sinon la regle du mois.
    minutesPreuveRequises:
        _minutesOuNul(m, 'classeVideMinutes') ?? regle?.classeVideMinutes,
    duree: DureePayee.depuisJson(durees[s['seanceId']]?['duree']),
    minutesEnseignantPreuve: _minutesOuNul(m, 'enseignantMinutes'),
    seanceId: texteJson(s, 'seanceId'),
    minutesPayees: _minutesOuNul(durees[s['seanceId']], 'minutesPayees'),
    minutesConnectees: _minutesOuNul(
      durees[s['seanceId']],
      'minutesConnectees',
    ),
    debut: instantJson(s['debut'], 'debut'),
    classeId: texteJson(s, 'classeId'),
    classe: texteJson(s, 'classe'),
    type: _type(s['type']),
    minutes: entierJson(s, 'minutes'),
    montant: montantNullableJson(s['montant'], 'montant'),
    attente: switch (s['attente']) {
      null => null,
      'cahier' => AttenteVersement.cahier,
      'direction' => AttenteVersement.direction,
      'signalee' => AttenteVersement.signalee,
      final Object x => throw FormatException('attente inconnue: $x'),
    },
    // H16-CAISSE (migration 20261219100000) : absente avant le lot.
    attenteFonds: _attenteFonds(s['attenteFonds']),
    // H13 (PR 2, migration 20261218600100) : l'examen de la paie de ce cours.
    examen: ExamensPaieSupabase.decoderEnseignant(s['examen']),
    enRemplacement: booleenJson(s, 'enRemplacement'),
    // PAIE-SUITE (migration 20261211260000) : absente avant ou sans
    // correction.
    correction: _correction(s['correction']),
    eleves: List<RevenusEleveSeance>.unmodifiable(<RevenusEleveSeance>[
      for (final Object? e in listeJson(s['eleves'], 'eleves'))
        _eleve(objetJson(e, 'eleve'), elevesMotif),
    ]),
  );

  static AttenteFonds? _attenteFonds(Object? brut) {
    if (brut == null) return null;
    final Map<String, dynamic> a = objetJson(brut, 'attenteFonds');
    return AttenteFonds(
      du: montantJson(a['du'], 'du'),
      depuis: instantJson(a['depuis'], 'depuis'),
    );
  }

  static RevenusEleveSeance _eleve(
    Map<String, dynamic> e,
    Map<String, Map<String, dynamic>> elevesMotif,
  ) {
    // PAIE-45-47 : quand le serveur a ecrit un motif pour cet eleve, sa part et
    // son motif viennent de la lecture des motifs ; sinon la lecture d'avant.
    final Map<String, dynamic>? m = elevesMotif[e['eleveId']];
    final Object? part = m?['part'];
    return RevenusEleveSeance(
      eleveId: texteJson(e, 'eleveId'),
      prenom: texteJson(e, 'prenom'),
      present: booleenJson(e, 'present'),
      montant: part == null
          ? montantNullableJson(e['montant'], 'montant')
          : montantJson(part, 'part'),
      presence: PresenceRevenus.depuisJson(e['presence']),
      motif: MotifPaieEleve.depuisJson(m?['motif']),
      minutesConnecte: _minutesOuNul(m, 'minutes'),
    );
  }

  static String _jour(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-01';
}
