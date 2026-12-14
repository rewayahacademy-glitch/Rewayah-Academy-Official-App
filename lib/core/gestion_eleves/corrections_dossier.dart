// LOT 5A (14/12/2026, lignes 47 et 48 de l'inventaire) : les corrections du
// dossier d'un eleve que le lot ajoute a « Corriger le compte » : la photo et
// la langue de cours, avec un motif ; et l'etape, choisie a la main dans le
// programme PUBLIE (aucune etape inventee).
//
// Fonctions serveur de la migration 20261214500000, reponse uniforme du socle
// des gestes : `preparer_photo_eleve_direction` puis
// `poser_photo_eleve_direction` (comptes.corriger), `corriger_langue_cours`
// (comptes.corriger), `etapes_programme_publie` et `definir_etape_eleve`
// (evaluation.evaluer). `faits_corrections_eleve` rend, pour chacune, qui
// l'a faite et quand : le dossier l'ecrit sur l'objet.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../admin/service_programme.dart' show NiveauProgramme;
import 'reponse_geste.dart';

/// Qui a fait une correction, et quand.
typedef FaitCorrection = ({String par, DateTime? le});

/// Les dernieres corrections ecrites sur le dossier.
class FaitsCorrections {
  /// Cree les faits.
  const FaitsCorrections({
    this.photo,
    this.langue,
    this.etape,
    this.nomEtape,
    this.etapeEnCours,
  });

  /// Lit la reponse de `faits_corrections_eleve`.
  factory FaitsCorrections.depuisJson(Object? json) {
    FaitCorrection? fait(Object? v) {
      if (v is! Map) return null;
      final Object? par = v['par'];
      return (
        par: par is String ? par : '',
        le: DateTime.tryParse((v['le'] as String?) ?? ''),
      );
    }

    String? nom(Object? v) {
      if (v is! Map) return null;
      final Object? n = v['nom'];
      return n is String && n.trim().isNotEmpty ? n : null;
    }

    if (json is! Map) return const FaitsCorrections();
    return FaitsCorrections(
      photo: fait(json['photo']),
      langue: fait(json['langue']),
      etape: fait(json['etape']),
      nomEtape: nom(json['etape']),
      etapeEnCours: nom(json['etapeEnCours']),
    );
  }

  /// La photo changee par la direction.
  final FaitCorrection? photo;

  /// La langue de cours corrigee.
  final FaitCorrection? langue;

  /// L'etape definie a la main.
  final FaitCorrection? etape;

  /// Le nom de l'etape que ce geste a posee (revue du 14/12).
  final String? nomEtape;

  /// Le nom de l'etape en cours de l'eleve, avec ou sans classe, quel que
  /// soit qui l'a posee : le dossier ne dit jamais « aucune etape » quand
  /// elle existe (revue du 14/12).
  final String? etapeEnCours;
}

/// Les corrections du dossier.
abstract interface class PortCorrectionsDossier {
  /// Qui a fait les dernieres corrections.
  Future<FaitsCorrections> faits(String eleveId);

  /// Les etapes de la version publiee du programme, dans son ordre.
  Future<List<NiveauProgramme>> etapesPubliees();

  /// Ouvre, pour dix minutes, le depot de la photo de [eleveId] dans le seau.
  Future<void> preparerPhoto(String eleveId);

  /// Pose la photo deposee ([clePhoto]) sur le dossier.
  Future<ReponseGeste> poserPhoto(
    String eleveId,
    String clePhoto, {
    required String motif,
    required String cle,
  });

  /// Corrige la langue de cours ([langue] : code de `langues_cours`).
  Future<ReponseGeste> corrigerLangue(
    String eleveId,
    String langue, {
    required String motif,
    required String cle,
  });

  /// Definit l'etape ([niveauId] : une etape du programme publie).
  Future<ReponseGeste> definirEtape(
    String eleveId,
    String niveauId, {
    required String motif,
    required String cle,
  });
}

/// L'adaptateur Supabase.
class CorrectionsDossierSupabase implements PortCorrectionsDossier {
  /// Cree l'adaptateur.
  const CorrectionsDossierSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<FaitsCorrections> faits(String eleveId) async =>
      FaitsCorrections.depuisJson(
        await _client.rpc<Object?>(
          'faits_corrections_eleve',
          params: <String, dynamic>{'p_eleve': eleveId},
        ),
      );

  @override
  Future<List<NiveauProgramme>> etapesPubliees() async {
    final Object? brut = await _client.rpc<Object?>('etapes_programme_publie');
    return <NiveauProgramme>[
      if (brut is List)
        for (final Object? n in brut)
          if (n is Map<String, dynamic>) NiveauProgramme.depuisJson(n),
    ];
  }

  @override
  Future<void> preparerPhoto(String eleveId) async {
    await appelerGeste(
      _client,
      'preparer_photo_eleve_direction',
      <String, Object?>{'p_eleve': eleveId},
      signaler: false,
    );
  }

  @override
  Future<ReponseGeste> poserPhoto(
    String eleveId,
    String clePhoto, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'poser_photo_eleve_direction', <String, Object?>{
    'p_eleve': eleveId,
    'p_cle_photo': clePhoto,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> corrigerLangue(
    String eleveId,
    String langue, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'corriger_langue_cours', <String, Object?>{
    'p_eleve': eleveId,
    'p_langue': langue,
    'p_motif': motif,
    'p_cle': cle,
  });

  @override
  Future<ReponseGeste> definirEtape(
    String eleveId,
    String niveauId, {
    required String motif,
    required String cle,
  }) => appelerGeste(_client, 'definir_etape_eleve', <String, Object?>{
    'p_eleve': eleveId,
    'p_niveau': niveauId,
    'p_motif': motif,
    'p_cle': cle,
  });
}

/// La source des corrections, posee par `main.dart` ; `null` hors
/// production (les lectures echouent, aucun geste n'est propose).
final Provider<PortCorrectionsDossier?> portCorrectionsDossierProvider =
    Provider<PortCorrectionsDossier?>((Ref _) => null);

/// Le port, ou une erreur s'il n'y en a pas.
PortCorrectionsDossier _port(Ref ref) =>
    ref.watch(portCorrectionsDossierProvider) ??
    (throw StateError('corrections du dossier : aucune source'));

/// Qui a fait les dernieres corrections d'un eleve.
final faitsCorrectionsProvider = FutureProvider.autoDispose
    .family<FaitsCorrections, String>(
      (Ref ref, String eleveId) => _port(ref).faits(eleveId),
      retry: (int _, Object _) => null,
    );

/// Les etapes du programme publie.
final etapesPublieesProvider =
    FutureProvider.autoDispose<List<NiveauProgramme>>(
      (Ref ref) => _port(ref).etapesPubliees(),
      retry: (int _, Object _) => null,
    );

// --- MANQUES-GESTES (14/12/2026) : « Relancer la famille » -----------------
//
// Migration 20261214600000. `relance_manques_eleve` (eleves.voir) dit ce qui
// manque et que la famille peut donner (`photo`, `dossier`), la derniere
// relance (« Famille relancee par X, le ... », lue au journal) et si le geste
// peut aboutir ; sinon pourquoi. `relancer_famille_manques`
// (messages.ecrire_familles) previent la famille, une fois par jour, et rend
// le nombre de personnes prevenues (`notifies`) ; personne de prevenu : refus
// `famille_injoignable`, rien n'est ecrit comme fait.

/// Ce qui manque et que la famille peut donner.
enum ManqueFamille {
  /// La photo de l'enfant (signal `photo_manquante`).
  photo('photo'),

  /// La fiche d'inscription non terminee (signal `dossier_incomplet`).
  dossier('dossier');

  const ManqueFamille(this.code);

  /// Le code du serveur.
  final String code;

  /// Le manque d'un code ; `null` pour un code inconnu (tu, jamais invente).
  static ManqueFamille? deCode(Object? code) {
    for (final ManqueFamille m in values) {
      if (m.code == code) return m;
    }
    return null;
  }
}

/// Pourquoi « Relancer la famille » ne peut pas aboutir.
enum RaisonRelance {
  /// Rien ne manque que la famille puisse donner.
  rienNeManque('rien_ne_manque'),

  /// Personne dans la famille n'a de compte actif a prevenir.
  familleInjoignable('famille_injoignable'),

  /// Deja relancee aujourd'hui (une fois par jour).
  dejaRelanceeAujourdhui('deja_relance_aujourdhui');

  const RaisonRelance(this.code);

  /// Le code du serveur.
  final String code;

  /// La raison d'un code ; `null` sinon.
  static RaisonRelance? deCode(Object? code) {
    for (final RaisonRelance r in values) {
      if (r.code == code) return r;
    }
    return null;
  }
}

/// La lecture de `relance_manques_eleve`.
class FicheRelance {
  /// Cree la fiche.
  const FicheRelance({
    this.manques = const <ManqueFamille>[],
    this.derniere,
    this.aujourdhui = false,
    this.raison,
    this.peutRelancer = false,
  });

  /// Lit la reponse du serveur.
  factory FicheRelance.depuisJson(Object? json) {
    if (json is! Map) return const FicheRelance();
    final Object? brut = json['manques'];
    final Object? d = json['derniere'];
    return FicheRelance(
      manques: <ManqueFamille>[
        if (brut is List)
          for (final Object? c in brut)
            if (ManqueFamille.deCode(c) case final ManqueFamille m) m,
      ],
      derniere: d is Map
          ? (
              par: d['par'] is String ? d['par'] as String : '',
              le: DateTime.tryParse((d['le'] as String?) ?? ''),
            )
          : null,
      aujourdhui: json['aujourdhui'] == true,
      raison: RaisonRelance.deCode(json['raison']),
      peutRelancer: json['peutRelancer'] == true,
    );
  }

  /// Ce qui manque, dans l'ordre du serveur.
  final List<ManqueFamille> manques;

  /// La derniere relance faite, ou `null`.
  final FaitCorrection? derniere;

  /// Vrai si la relance a deja ete faite aujourd'hui.
  final bool aujourdhui;

  /// Pourquoi le geste ne peut pas aboutir, ou `null`.
  final RaisonRelance? raison;

  /// Vrai si « Relancer la famille » peut aboutir (capacite comprise).
  final bool peutRelancer;
}

/// La relance de la famille.
abstract interface class PortRelanceFamille {
  /// Ce qui manque a [eleveId], et la derniere relance.
  Future<FicheRelance> lire(String eleveId);

  /// Previent la famille de [eleveId]. Leve [GesteRefuse] ou
  /// [CapaciteManquante] ; `donnees.notifies` : les personnes prevenues.
  Future<ReponseGeste> relancer(String eleveId, {required String cle});
}

/// L'adaptateur Supabase.
class RelanceFamilleSupabase implements PortRelanceFamille {
  /// Cree l'adaptateur.
  const RelanceFamilleSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<FicheRelance> lire(String eleveId) async => FicheRelance.depuisJson(
    await _client.rpc<Object?>(
      'relance_manques_eleve',
      params: <String, dynamic>{'p_eleve': eleveId},
    ),
  );

  @override
  Future<ReponseGeste> relancer(String eleveId, {required String cle}) =>
      appelerGeste(_client, 'relancer_famille_manques', <String, Object?>{
        'p_eleve': eleveId,
        'p_cle': cle,
      });
}

/// La source de la relance, posee par `main.dart` ; `null` hors production
/// (aucun bouton n'est propose).
final Provider<PortRelanceFamille?> portRelanceFamilleProvider =
    Provider<PortRelanceFamille?>((Ref _) => null);

/// La lecture de la relance d'un eleve.
final relanceFamilleProvider = FutureProvider.autoDispose
    .family<FicheRelance, String>(
      (Ref ref, String eleveId) =>
          (ref.watch(portRelanceFamilleProvider) ??
                  (throw StateError('relance : aucune source')))
              .lire(eleveId),
      retry: (int _, Object _) => null,
    );
