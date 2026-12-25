// Adaptateur des versements un par un (migrations 20261226390520 à
// 20261226390630).
//
// **Aucun calcul, aucun controle** : montants, plafonds et etats sont ceux du
// serveur. Une erreur SQL veut dire que rien n'a change : elle devient
// [RefusVersement]. Une coupure remonte telle quelle : l'ecran dit alors qu'il
// ne sait pas. Une fonction absente du serveur devient [CapaciteIndisponible].

import 'package:supabase_flutter/supabase_flutter.dart';

import 'port_coordonnees_versement.dart' show LienTitulaire;
import 'port_versement_ordres.dart';
import 'rpc_finance_supabase.dart';

const String _dependance = 'VERSEMENTS-ORDRES';

final RegExp _codeSql = RegExp(r'^[0-9A-Z]{5}$');

/// Le refus porte par [e], ou nul si l'on ne sait pas ce que le serveur a fait
/// (panne d'une passerelle, reponse perdue).
RefusVersement? refusVersementDe(PostgrestException e) {
  if (!_codeSql.hasMatch(e.code ?? '')) return null;
  if (e.message.startsWith('versement_')) return RefusVersement(e.message);
  return RefusVersement(switch (e.code) {
    '42501' when e.message.contains('double verification') =>
      RefusVersement.doubleVerification,
    '42501' => RefusVersement.nonAutorise,
    'P0002' => RefusVersement.introuvable,
    _ => RefusVersement.general,
  });
}

String _date(DateTime d) => d.toIso8601String().substring(0, 10);

VoieVersement? _voie(Object? code) {
  for (final VoieVersement v in VoieVersement.values) {
    if (v.name == code) return v;
  }
  return null;
}

EtapeVersement? _etape(
  Map<String, dynamic> j,
  String par,
  String le, [
  String? motif,
]) {
  final Object? moment = j[le];
  return moment == null
      ? null
      : EtapeVersement(
          par: texteNullableJson(j, par) ?? '',
          le: instantJson(moment, le),
          motif: motif == null ? null : texteNullableJson(j, motif),
        );
}

PrecedentVersement? _precedent(Object? brut) {
  if (brut == null) return null;
  final Map<String, dynamic> j = objetJson(brut, 'precedent');
  return PrecedentVersement(
    revenu: texteJson(j, 'etat') == EtatOrdreVersement.retourne.code,
    voie: _voie(j['voie']),
    montant: montantJson(j['montant'], 'montant'),
    etape: EtapeVersement(
      par: texteNullableJson(j, 'par') ?? '',
      le: instantJson(j['le'], 'le'),
      motif: texteNullableJson(j, 'motif'),
    ),
  );
}

/// Decode un ordre rendu par le serveur.
OrdreVersement ordreVersementJson(Object? brut) {
  final Map<String, dynamic> j = objetJson(brut, 'ordre');
  final Map<String, dynamic> compte = objetJson(j['compte'], 'compte');
  final Object? fichier = j['fichierWiseLe'];
  final Object? verseLe = j['verseLe'];
  return OrdreVersement(
    id: texteJson(j, 'id'),
    enseignantId: texteJson(j, 'enseignantId'),
    nom: texteJson(j, 'nom'),
    matricule: texteNullableJson(j, 'matricule'),
    mois: dateJson(j['mois'], 'mois'),
    voie: _voie(j['voie']),
    montant: montantJson(j['montant'], 'montant'),
    etat: EtatOrdreVersement.depuisCode(texteJson(j, 'etat')),
    enCours: booleenJson(j, 'enCours'),
    titulaire: texteNullableJson(compte, 'titulaire'),
    lienTitulaire: LienTitulaire.depuisCode(
      texteNullableJson(compte, 'lienTitulaire'),
    ),
    numeroMasque: texteNullableJson(compte, 'numeroMasque'),
    pays: texteNullableJson(compte, 'pays'),
    motifAutreVoie: texteNullableJson(j, 'motifAutreVoie'),
    fichierWiseLe: fichier == null
        ? null
        : instantJson(fichier, 'fichierWiseLe'),
    prepare: EtapeVersement(
      par: texteNullableJson(j, 'preparePar') ?? '',
      le: instantJson(j['prepareLe'], 'prepareLe'),
    ),
    decide: _etape(j, 'decidePar', 'decideLe', 'motifRefus'),
    commence: _etape(j, 'commencePar', 'commenceLe'),
    commenceParMoi: booleenJson(j, 'commenceParMoi'),
    annule: _etape(j, 'annulePar', 'annuleLe', 'motifAnnulation'),
    note: _etape(j, 'notePar', 'noteLe'),
    verseLe: verseLe == null ? null : dateJson(verseLe, 'verseLe'),
    reference: texteNullableJson(j, 'reference'),
    retour: _etape(j, 'retourPar', 'retourLe', 'motifRetour'),
    precedent: _precedent(j['precedent']),
  );
}

CompteAPayer _compte(Object? brut) {
  final Map<String, dynamic> j = objetJson(brut, 'compte');
  return CompteAPayer(
    libelle: texteJson(j, 'libelle'),
    titulaire: texteNullableJson(j, 'titulaire'),
    numeroCompte: texteNullableJson(j, 'numeroCompte'),
    iban: texteNullableJson(j, 'iban'),
    swift: texteNullableJson(j, 'swift'),
    pays: texteNullableJson(j, 'pays'),
    region: texteNullableJson(j, 'region'),
    ville: texteNullableJson(j, 'ville'),
    adresse: texteNullableJson(j, 'adresse'),
    codePostal: texteNullableJson(j, 'codePostal'),
    courriel: texteNullableJson(j, 'courriel'),
    referenceCompte: texteNullableJson(j, 'referenceCompte'),
    quatreDerniers: texteNullableJson(j, 'quatreDerniers'),
  );
}

PersonneAVerser _personne(Object? brut) {
  final Map<String, dynamic> j = objetJson(brut, 'enseignant');
  final Map<String, dynamic> refus = objetJson(j['refus'], 'refus');
  final Object? fichier = j['fichierWiseLe'];
  return PersonneAVerser(
    enseignantId: texteJson(j, 'enseignantId'),
    nom: texteJson(j, 'nom'),
    matricule: texteNullableJson(j, 'matricule'),
    reste: montantJson(j['reste'], 'reste'),
    fichierWiseLe: fichier == null
        ? null
        : instantJson(fichier, 'fichierWiseLe'),
    refus: <VoieVersement, String?>{
      for (final VoieVersement v in VoieVersement.values)
        if (refus.containsKey(v.name)) v: texteNullableJson(refus, v.name),
    },
  );
}

/// Les versements un par un, servis par Supabase.
class VersementOrdresSupabase implements PortVersementOrdres {
  /// Cree l'adaptateur sur le client de l'application.
  VersementOrdresSupabase(SupabaseClient client)
    : _appel = appelRpcSupabase(client);

  /// Cree l'adaptateur sur un appel injecte (tests).
  VersementOrdresSupabase.avecAppel(this._appel);

  final AppelRpc _appel;

  Future<Object?> _rpc(String fonction, Map<String, dynamic> params) async {
    try {
      return await appelerFinance(_appel, fonction, _dependance, params);
    } on PostgrestException catch (e) {
      final RefusVersement? refus = refusVersementDe(e);
      if (refus != null) throw refus;
      rethrow;
    }
  }

  @override
  Future<TableauVersements> tableau({DateTime? mois}) async {
    final Map<String, dynamic> j = objetJson(
      await _rpc('versement_tableau_direction', <String, dynamic>{
        'p_mois': mois == null ? null : _date(mois),
      }),
      'tableau',
    );
    return TableauVersements(
      voies: listeJson(
        j['voies'],
        'voies',
      ).map(_voie).whereType<VoieVersement>().toList(growable: false),
      refus: texteNullableJson(j, 'refus'),
      ordres: <OrdreVersement>[
        for (final Object? o in listeJson(j['ordres'], 'ordres'))
          ordreVersementJson(o),
      ],
      personnes: <PersonneAVerser>[
        if (mois != null)
          for (final Object? p in listeJson(j['enseignants'], 'enseignants'))
            _personne(p),
      ],
    );
  }

  @override
  Future<OrdreVersement> preparer({
    required String enseignantId,
    required DateTime mois,
    required VoieVersement voie,
    required String cle,
    String? motif,
  }) async => ordreVersementJson(
    await _rpc('versement_ordre_preparer', <String, dynamic>{
      'p_enseignant': enseignantId,
      'p_mois': _date(mois),
      'p_voie': voie.name,
      'p_cle': cle,
      'p_motif_autre_voie': motif,
    }),
  );

  @override
  Future<(OrdreVersement, CompteAPayer)> commencer(
    String ordreId, {
    bool reprendre = false,
  }) async {
    final Map<String, dynamic> j = objetJson(
      await _rpc('versement_ordre_commencer', <String, dynamic>{
        'p_ordre': ordreId,
        'p_reprendre': reprendre,
      }),
      'commencer',
    );
    return (ordreVersementJson(j['ordre']), _compte(j['compte']));
  }

  @override
  Future<OrdreVersement> noterEnvoi({
    required String ordreId,
    required DateTime verseLe,
    required String reference,
    required String cle,
  }) async => ordreVersementJson(
    await _rpc('versement_ordre_noter_envoi', <String, dynamic>{
      'p_ordre': ordreId,
      'p_verse_le': _date(verseLe),
      'p_reference': reference,
      'p_cle': cle,
    }),
  );

  @override
  Future<OrdreVersement> noterRetour({
    required String ordreId,
    required String motif,
  }) async => ordreVersementJson(
    await _rpc('versement_ordre_noter_retour', <String, dynamic>{
      'p_ordre': ordreId,
      'p_motif': motif,
    }),
  );

  @override
  Future<OrdreVersement> annuler({
    required String ordreId,
    required String motif,
  }) async => ordreVersementJson(
    await _rpc('versement_ordre_annuler', <String, dynamic>{
      'p_ordre': ordreId,
      'p_motif': motif,
    }),
  );
}
