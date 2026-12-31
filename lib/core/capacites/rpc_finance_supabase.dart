// Appel et decodage stricts des RPC de lecture finance (BF1, migrations
// 20261017160000 et 20261017160100).
//
// **Aucun calcul** : chaque montant arrive en unites mineures + ISO 4217,
// deja arrete par le serveur. Le decodage refuse une forme inattendue
// (`FormatException`) plutot que de completer une valeur manquante.
//
// Erreurs : une fonction absente du serveur (PGRST202, migration pas encore
// appliquee) se dit [CapaciteIndisponible] ; un refus (42501), une autre
// erreur serveur ou une coupure reseau remontent tels quels, pour que l'ecran
// dise l'erreur ou le hors ligne, jamais une liste vide.

import 'package:supabase_flutter/supabase_flutter.dart';

import '../finance/finances_profil.dart';
import '../finance/montant.dart';
import '../finance/mouvements_profil.dart';
import '../gestion_eleves/page_curseur.dart';
import 'capacite_indisponible.dart';

/// Un appel RPC : le nom de la fonction et ses parametres. Injecte pour les
/// tests ; en production, `client.rpc`.
typedef AppelRpc = Future<Object?> Function(
  String fonction,
  Map<String, dynamic>? params,
);

/// L'appel RPC servi par le client Supabase de l'application.
AppelRpc appelRpcSupabase(SupabaseClient client) =>
    (String fonction, Map<String, dynamic>? params) =>
        client.rpc<Object?>(fonction, params: params);

/// Appelle [fonction] ; une RPC absente du serveur devient
/// [CapaciteIndisponible] ([dependance]).
Future<Object?> appelerFinance(
  AppelRpc appel,
  String fonction,
  String dependance, [
  Map<String, dynamic>? params,
]) async {
  try {
    return await appel(fonction, params);
  } on PostgrestException catch (e) {
    if (e.code == 'PGRST202') throw CapaciteIndisponible(dependance);
    rethrow;
  }
}

/// Un objet JSON, ou [FormatException].
Map<String, dynamic> objetJson(Object? v, String cle) {
  if (v is Map) return Map<String, dynamic>.from(v);
  throw FormatException('objet JSON invalide: $cle');
}

/// Une liste JSON, ou [FormatException].
List<Object?> listeJson(Object? v, String cle) {
  if (v is List) return List<Object?>.from(v);
  throw FormatException('liste JSON invalide: $cle');
}

/// Un texte non vide.
String texteJson(Map<String, dynamic> j, String cle) {
  final Object? v = j[cle];
  if (v is String && v.isNotEmpty) return v;
  throw FormatException('texte absent ou invalide: $cle');
}

/// Un texte nullable.
String? texteNullableJson(Map<String, dynamic> j, String cle) {
  final Object? v = j[cle];
  if (v == null || v is String) return v as String?;
  throw FormatException('texte invalide: $cle');
}

/// Un entier.
int entierJson(Map<String, dynamic> j, String cle) {
  final Object? v = j[cle];
  if (v is int) return v;
  throw FormatException('entier absent ou invalide: $cle');
}

/// Un booleen.
bool booleenJson(Map<String, dynamic> j, String cle) {
  final Object? v = j[cle];
  if (v is bool) return v;
  throw FormatException('booleen absent ou invalide: $cle');
}

/// Un montant `{mineur, devise}`.
Montant montantJson(Object? v, String cle) {
  final Map<String, dynamic> m = objetJson(v, cle);
  final Object? mineur = m['mineur'];
  final Object? devise = m['devise'];
  if (mineur is int &&
      devise is String &&
      RegExp(r'^[A-Z]{3}$').hasMatch(devise)) {
    return Montant(mineur, devise);
  }
  throw FormatException('montant invalide: $cle');
}

/// Un montant nullable.
Montant? montantNullableJson(Object? v, String cle) =>
    v == null ? null : montantJson(v, cle);

DateTime dateJson(Object? v, String cle) {
  if (v is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v)) {
    final DateTime d = DateTime.parse(v);
    if (d.toIso8601String().substring(0, 10) == v) return d;
  }
  throw FormatException('date invalide: $cle');
}

/// Un horodatage serveur, rendu en heure locale.
DateTime instantJson(Object? v, String cle) {
  if (v is String) {
    final DateTime? d = DateTime.tryParse(v);
    if (d != null) return d.toLocal();
  }
  throw FormatException('horodatage invalide: $cle');
}

/// L'etat financier rendu par le serveur.
EtatFinancier etatFinancierJson(Object? v) => switch (v) {
  'finance' => EtatFinancier.finance,
  'essai' => EtatFinancier.essai,
  'manque' => EtatFinancier.manque,
  'en_confirmation' => EtatFinancier.enConfirmation,
  'expire' => EtatFinancier.expire,
  'pause' => EtatFinancier.pause,
  'a_regulariser' => EtatFinancier.aRegulariser,
  _ => throw FormatException('etat financier inconnu: $v'),
};

/// La finance d'un profil (`private.bf1_finance_profil`).
FinancesProfil financesProfilJson(Object? brut) {
  final Map<String, dynamic> j = objetJson(brut, 'finance');
  final Object? age = j['age'];
  final Object? essais = j['essaisUtilises'];
  if ((age != null && age is! int) || (essais != null && essais is! int)) {
    throw const FormatException('age ou essais invalides');
  }
  final Object? periode = j['periode'];
  final Object? debit = j['prochainDebit'];
  final Object? fin = j['finConservation'];
  return FinancesProfil(
    profilId: texteJson(j, 'profilId'),
    prenom: texteJson(j, 'prenom'),
    cleAccent: texteJson(j, 'cleAccent'),
    estAdulte: booleenJson(j, 'estAdulte'),
    cleAvatar: texteNullableJson(j, 'cleAvatar'),
    classe: texteNullableJson(j, 'classe'),
    age: age as int?,
    etat: etatFinancierJson(j['etat']),
    solde: montantJson(j['solde'], 'solde'),
    periode: periode == null
        ? null
        : PeriodeFinancee(
            debut: dateJson(objetJson(periode, 'periode')['debut'], 'debut'),
            fin: dateJson(objetJson(periode, 'periode')['fin'], 'fin'),
          ),
    prochainDebit: debit == null
        ? null
        : ProchainDebit(
            date: dateJson(objetJson(debit, 'prochainDebit')['date'], 'date'),
            montant: montantJson(
              objetJson(debit, 'prochainDebit')['montant'],
              'montant',
            ),
          ),
    mensualite: montantJson(j['mensualite'], 'mensualite'),
    lignesMensualite: List<LigneMensualite>.unmodifiable(<LigneMensualite>[
      for (final Object? l in listeJson(j['lignesMensualite'], 'lignes'))
        _ligneMensualite(objetJson(l, 'ligne')),
    ]),
    essaisUtilises: essais as int?,
    manque: montantNullableJson(j['manque'], 'manque'),
    finConservation: fin == null ? null : dateJson(fin, 'finConservation'),
    pause: _pauseJson(j['pause']),
  );
}

/// Les mois en pause. La base d'avant ne rend pas la cle : aucune pause a dire.
MoisEnPause? _pauseJson(Object? brut) {
  if (brut == null) return null;
  final Map<String, dynamic> p = objetJson(brut, 'pause');
  final Object? reporte = p['reporteAu'];
  return MoisEnPause(
    debut: dateJson(p['debut'], 'debut'),
    fin: dateJson(p['fin'], 'fin'),
    reporteAu: reporte == null ? null : dateJson(reporte, 'reporteAu'),
  );
}

LigneMensualite _ligneMensualite(Map<String, dynamic> l) {
  final Object? rang = l['rang'];
  if (rang != null && rang is! int) throw const FormatException('rang');
  return LigneMensualite(
    nature: switch (l['nature']) {
      'tarif' => NatureLigneMensualite.tarif,
      'remise_rang' => NatureLigneMensualite.remiseRang,
      'prorata' => NatureLigneMensualite.prorata,
      // La ligne « bourse » dit la nature de la remise.
      'bourse' => switch (l['remise']) {
        'acces_offert' => NatureLigneMensualite.accesOffert,
        'prix_special' => NatureLigneMensualite.prixSpecial,
        _ => NatureLigneMensualite.bourse,
      },
      'remise_prepaiement' => NatureLigneMensualite.remisePrepaiement,
      'avoir' => NatureLigneMensualite.avoir,
      'taxe' => NatureLigneMensualite.taxe,
      final Object? n => throw FormatException('ligne inconnue: $n'),
    },
    montant: montantJson(l['montant'], 'montant'),
    rang: rang as int?,
  );
}

/// La nature d'un mouvement rendu par le serveur.
///
/// Chaque nature serveur a sa valeur : `debit` (debit de seance), `correction`
/// (ajustement negatif) et `remboursement` ne se rangent plus sous la
/// mensualite. Le montant reste signe tel que rendu.
NatureMouvement natureMouvementJson(Object? v) => switch (v) {
  'recharge' => NatureMouvement.recharge,
  'avoir' => NatureMouvement.avoir,
  'remise' => NatureMouvement.remise,
  'taxe' => NatureMouvement.taxe,
  'debit_periode' => NatureMouvement.debitPeriode,
  'debit' => NatureMouvement.debitSeance,
  'correction' => NatureMouvement.correction,
  'remboursement' => NatureMouvement.remboursement,
  _ => throw FormatException('nature de mouvement inconnue: $v'),
};

/// Un mouvement (`private.bf1_mouvement_json`).
MouvementProfil mouvementProfilJson(Object? brut) {
  final Map<String, dynamic> j = objetJson(brut, 'mouvement');
  final Object? periode = j['periode'];
  return MouvementProfil(
    id: texteJson(j, 'id'),
    date: instantJson(j['date'], 'date'),
    nature: natureMouvementJson(j['nature']),
    montant: montantJson(j['montant'], 'montant'),
    statut: switch (j['statut']) {
      'enregistre' => StatutMouvement.enregistre,
      'en_confirmation' => StatutMouvement.enConfirmation,
      final Object? s => throw FormatException('statut inconnu: $s'),
    },
    periode: periode == null ? null : dateJson(periode, 'periode'),
    // H1-SUITE R2 : la cle n'existe que sur un paiement rembourse ; sans
    // elle, la ligne se decode exactement comme avant.
    remboursement: remboursementJson(j['remboursement']),
    // La cle n'existe que sur ce que l'academie offre.
    geste: j['geste'] == true,
  );
}

/// Le remboursement d'un paiement (`private.h1s_remboursement_json`, H1-SUITE
/// R2), ou `null` quand la cle est absente. Une forme inattendue est refusee
/// ([FormatException]), comme pour tout le decodage de la finance.
RemboursementPaiement? remboursementJson(Object? brut) {
  if (brut == null) return null;
  final Map<String, dynamic> j = objetJson(brut, 'remboursement');
  DateTime? instant(String cle) {
    final Object? v = j[cle];
    return v == null ? null : instantJson(v, cle);
  }

  return RemboursementPaiement(
    etat: switch (j['etat']) {
      'demande' => EtatRemboursement.demande,
      'envoye' => EtatRemboursement.envoye,
      'echec' => EtatRemboursement.echec,
      final Object? e => throw FormatException('remboursement inconnu: $e'),
    },
    montant: montantJson(j['montant'], 'montant'),
    demandeLe: instant('demandeLe'),
    envoyeLe: instant('envoyeLe'),
    echecLe: instant('echecLe'),
  );
}

/// Une page d'ecritures, dans l'ordre rendu. Une forme inattendue est refusee
/// comme partout ici : jamais une ligne d'argent sautee, jamais une page lue
/// vide.
PageCurseur<T> pageFinanceJson<T>(
  Object? brut,
  T Function(Object? ligne) ligne,
) {
  final Map<String, dynamic> j = objetJson(brut, 'page');
  return PageCurseur<T>(
    lignes: List<T>.unmodifiable(<T>[
      for (final Object? l in listeJson(j['lignes'], 'lignes')) ligne(l),
    ]),
    total: entierJson(j, 'total'),
    suivant: texteNullableJson(j, 'suivant'),
    taille: entierJson(j, 'taille'),
  );
}

/// La meme page, avec le nombre de lignes qui attendent un geste.
PageAvecAttente<T> pageAvecAttenteJson<T>(
  Object? brut,
  T Function(Object? ligne) ligne,
) => PageAvecAttente<T>(
  pageFinanceJson(brut, ligne),
  attendent: entierJson(objetJson(brut, 'page'), 'attendent'),
);
