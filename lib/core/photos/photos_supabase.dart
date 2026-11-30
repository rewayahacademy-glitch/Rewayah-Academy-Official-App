// L'adaptateur Supabase de la photo des personnes (PHOTOS-2a), sur les
// fonctions de la migration 20261107300000 : `photos_personnes`,
// `poser_ma_photo`, `poser_photo_eleve`. L'envoi du fichier passe par le seau
// que le serveur rend pour la personne ; la politique du seau n'autorise que
// son propre dossier (`avatar_ecriture_soi`, `photos_enseignants_ecriture`)
// ou celui d'un enfant de son foyer.
//
// PERSONNES-PERF (20/11/2026) : une liste de 50 personnes posait 50 appels
// `photos_personnes` (un par avatar ; 7 555 appels en 24 h en production). Les
// demandes faites dans la meme tache (la construction d'une image de l'ecran)
// sont regroupees en UN appel, et une demande deja partie pour une personne
// est rejointe au lieu d'etre refaite. Ce que rend [PhotosSupabase.sources]
// ne change pas : le serveur filtre toujours chaque personne (droit de voir sa
// photo), une personne sans photo visible reste absente de la reponse.
// Relecture adverse du 21/11 (S1) : un identifiant qui n'est pas un UUID (en
// salle, l'identite LiveKit « Administration Rewayah ») ne part jamais au
// serveur et rend « absent » ; un lot qui echoue est refait identifiant par
// identifiant (seuls les fautifs echouent) ; le regroupement est range par
// client ET par compte connecte (un changement de compte n'en rejoint aucun).

import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../appairage/service_avatar.dart';
import '../dossier/depot_resilient.dart';
import '../theme/app_delais.dart';
import 'photo_personne.dart';

/// Duree de validite demandee pour une URL signee, en secondes (borne du
/// serveur : 600).
const int dureeUrlPhotoSecondes = 600;

/// La photo des personnes, lue et posee au serveur.
class PhotosSupabase implements PortPhotos {
  /// Cree l'adaptateur.
  const PhotosSupabase(
    this._client, {
    this.attendre = attenteReelle,
    this.compteCourant,
  });

  final SupabaseClient _client;

  /// Le compte connecte (`null` : celui de la session du client). Remplace
  /// dans les tests.
  final String? Function()? compteCourant;

  /// L'attente avant un nouvel essai (remplacee dans les tests).
  final Attente attendre;

  /// Les lignes `(profile_id, seau, cle)` rendues par le serveur.
  static Map<String, SourcePhoto> lignes(Object? brut) {
    if (brut is! List) return const <String, SourcePhoto>{};
    return <String, SourcePhoto>{
      for (final Object? l in brut)
        if (l is Map && l['profile_id'] is String && l['seau'] is String)
          l['profile_id'] as String: SourcePhoto(
            seau: l['seau'] as String,
            cle: l['cle'] as String?,
          ),
    };
  }

  /// Le regroupement des demandes, un par client (l'adaptateur reste `const`)
  /// et par compte connecte.
  static final Expando<RegroupementPhotos> _regroupements =
      Expando<RegroupementPhotos>('photos_personnes');

  @override
  Future<Map<String, SourcePhoto>> sources(List<String> profileIds) {
    if (profileIds.isEmpty) {
      return Future<Map<String, SourcePhoto>>.value(
        const <String, SourcePhoto>{},
      );
    }
    final String compte =
        (compteCourant ?? () => _client.auth.currentUser?.id)() ?? '';
    final RegroupementPhotos? actuel = _regroupements[_client];
    final RegroupementPhotos regroupement =
        actuel != null && actuel.compte == compte
        ? actuel
        : _regroupements[_client] = RegroupementPhotos(
            (List<String> ids) async => lignes(
              await _client.rpc<Object?>(
                'photos_personnes',
                params: <String, dynamic>{'p_ids': ids},
              ),
            ),
            compte: compte,
          );
    return regroupement.demander(profileIds);
  }

  /// PERF-C : les signatures demandees dans la meme fenetre, par client et
  /// par compte connecte (comme les sources).
  static final Expando<RegroupementSignatures> _signatures =
      Expando<RegroupementSignatures>('photos_signatures');

  /// PERF-C (29/11/2026) : en production, chaque avatar signait son URL a
  /// part (11 URL signees a chaque renouvellement d'une page de 11 photos).
  /// Les demandes d'une meme fenetre partent en UN appel par seau
  /// (`createSignedUrlsResult`) ; la reponse de chaque avatar ne change pas.
  @override
  Future<String> urlSignee(String seau, String cle) {
    final String compte =
        (compteCourant ?? () => _client.auth.currentUser?.id)() ?? '';
    final RegroupementSignatures? actuel = _signatures[_client];
    final RegroupementSignatures regroupement =
        actuel != null && actuel.compte == compte
        ? actuel
        : _signatures[_client] = RegroupementSignatures(
            signerLot: (String s, List<String> cles) async => <String, String>{
              for (final SignedUrlResult r
                  in await _client.storage
                      .from(s)
                      .createSignedUrlsResult(cles, dureeUrlPhotoSecondes))
                if (r case SignedUrlSuccess(
                  :final String path,
                  :final String signedUrl,
                ))
                  path: signedUrl,
            },
            signerUne: (String s, String c) => _client.storage
                .from(s)
                .createSignedUrl(c, dureeUrlPhotoSecondes),
            compte: compte,
          );
    return regroupement.signer(seau, cle);
  }

  @override
  Future<String> televerser({
    required String profileId,
    required String seau,
    required PhotoEnfant photo,
  }) async {
    final String cle =
        '$profileId/${DateTime.now().toUtc().millisecondsSinceEpoch}'
        '.${photo.extension}';
    // PE-B10 : nouveaux essais sur une panne passagere, cle stable (un
    // nouvel essai qui trouve le fichier deja la le tient pour envoye).
    await envoyerAuSeau(
      _client,
      seau: seau,
      cle: cle,
      octets: photo.octets,
      typeMime: photo.typeMime,
      attendre: attendre,
    );
    return cle;
  }

  @override
  ///
  /// PE-B10 (relecture du 20/11, S2) : la pose remplace la cle de la photo
  /// (idempotente) ; elle se reessaie seule sur une panne passagere, comme
  /// celle du candidat.
  Future<SourcePhoto?> poserMaPhoto(String? cle) async => lignes(
    await avecNouveauxEssais<Object?>(
      () => _client.rpc<Object?>(
        'poser_ma_photo',
        params: <String, dynamic>{'p_cle': cle},
      ),
      attendre: attendre,
      delai: delaiEtapeCourte,
    ),
  ).values.firstOrNull;

  @override
  Future<SourcePhoto?> poserPhotoEleve(String eleveId, String? cle) async =>
      lignes(
        await _client.rpc<Object?>(
          'poser_photo_eleve',
          params: <String, dynamic>{'p_eleve': eleveId, 'p_cle': cle},
        ),
      ).values.firstOrNull;

  /// CAND-PHOTO : `poser_photo_candidat` (20261110330000).
  ///
  /// PE-B10 : la pose est idempotente (elle remplace la cle de la photo du
  /// candidat) ; elle est reessayee seule sur une panne passagere.
  @override
  Future<SourcePhoto?> poserPhotoCandidat(String? cle) async => lignes(
    await avecNouveauxEssais<Object?>(
      () => _client.rpc<Object?>(
        'poser_photo_candidat',
        params: <String, dynamic>{'p_cle': cle},
      ),
      attendre: attendre,
      delai: delaiEtapeCourte,
    ),
  ).values.firstOrNull;

  /// PHOTO-CAPACITE : `photo_adulte_moi()` (PHOTOS-1), la regle de
  /// `poser_ma_photo` et de l'ecriture dans le seau. Seul un `true` explicite
  /// vaut oui.
  @override
  Future<bool> peutPoserMaPhoto() async =>
      await _client.rpc<Object?>('photo_adulte_moi') == true;
}

/// Un identifiant que `photos_personnes(p_ids uuid[])` accepte. Pure.
bool estIdentifiantPhoto(String id) => _uuid.hasMatch(id);

final RegExp _uuid = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

/// Regroupe les demandes de photos faites dans la meme tache en un seul appel
/// au serveur, et rejoint une demande deja en vol pour la meme personne.
///
/// Public pour les tests. [lire] recoit des identifiants distincts (des UUID)
/// et rend les sources trouvees (une personne sans photo visible n'y est pas).
/// Un identifiant qui n'est pas un UUID rend « absent » sans appel. Un lot qui
/// echoue est refait identifiant par identifiant : seuls les fautifs echouent.
class RegroupementPhotos {
  /// Cree le regroupement sur la lecture [lire], pour le compte [compte].
  RegroupementPhotos(
    this.lire, {
    this.compte = '',
    this.fenetre = AppDelais.regroupementPhotos,
  });

  /// Le temps pendant lequel les demandes s'additionnent avant de partir.
  final Duration fenetre;

  /// La lecture d'un lot d'identifiants.
  final Future<Map<String, SourcePhoto>> Function(List<String> ids) lire;

  /// Le compte pour lequel ce regroupement lit.
  final String compte;

  /// Les personnes demandees, pas encore parties au serveur.
  final Map<String, Completer<SourcePhoto?>> _enAttente =
      <String, Completer<SourcePhoto?>>{};

  /// Les personnes parties au serveur, reponse pas encore arrivee.
  final Map<String, Future<SourcePhoto?>> _enVol =
      <String, Future<SourcePhoto?>>{};

  bool _planifie = false;

  /// Les sources de [ids] : rendues par un appel commun aux demandes de la
  /// meme tache.
  Future<Map<String, SourcePhoto>> demander(List<String> ids) async {
    final List<String> distincts = <String>[
      for (final String id in ids.toSet())
        if (estIdentifiantPhoto(id)) id,
    ];
    final List<SourcePhoto?> trouvees = await Future.wait(
      <Future<SourcePhoto?>>[for (final String id in distincts) _une(id)],
    );
    return <String, SourcePhoto>{
      for (int i = 0; i < distincts.length; i++)
        if (trouvees[i] case final SourcePhoto s) distincts[i]: s,
    };
  }

  Future<SourcePhoto?> _une(String id) {
    final Future<SourcePhoto?>? deja = _enVol[id] ?? _enAttente[id]?.future;
    if (deja != null) return deja;
    final Completer<SourcePhoto?> attente = Completer<SourcePhoto?>();
    _enAttente[id] = attente;
    if (!_planifie) {
      _planifie = true;
      // PERF-C (29/11/2026) : une fenetre d'une image ou deux au lieu d'une
      // micro-tache. En production, l ouverture d Eleves faisait 8 appels :
      // les lignes construites au defilement, image apres image, partaient
      // chacune seule.
      Timer(fenetre, () => unawaited(_partir()));
    }
    return attente.future;
  }

  Future<void> _partir() async {
    _planifie = false;
    final Map<String, Completer<SourcePhoto?>> lot =
        Map<String, Completer<SourcePhoto?>>.of(_enAttente);
    _enAttente.clear();
    for (final MapEntry<String, Completer<SourcePhoto?>> e in lot.entries) {
      _enVol[e.key] = e.value.future;
    }
    try {
      final Map<String, SourcePhoto> lues = await lire(lot.keys.toList());
      for (final MapEntry<String, Completer<SourcePhoto?>> e in lot.entries) {
        e.value.complete(lues[e.key]);
      }
    } on Object catch (erreur, pile) {
      if (lot.length == 1) {
        lot.values.single.completeError(erreur, pile);
      } else {
        // Le lot a echoue : un appel par identifiant, pour que seul le fautif
        // echoue.
        await Future.wait(<Future<void>>[
          for (final MapEntry<String, Completer<SourcePhoto?>> e in lot.entries)
            _seul(e.key, e.value),
        ]);
      }
    } finally {
      _enVol.removeWhere(
        (String id, Future<SourcePhoto?> _) => lot.containsKey(id),
      );
    }
  }

  Future<void> _seul(String id, Completer<SourcePhoto?> attente) async {
    try {
      attente.complete((await lire(<String>[id]))[id]);
    } on Object catch (erreur, pile) {
      attente.completeError(erreur, pile);
    }
  }
}

/// PERF-C (29/11/2026) : regroupe les signatures d'URL demandees pendant
/// [fenetre] en un appel par seau ([signerLot]), et rejoint une signature deja
/// demandee pour la meme cle. Public pour les tests.
///
/// Un chemin que le lot ne signe pas (fichier absent) echoue seul, par
/// [signerUne], qui leve l'erreur du serveur comme avant. Un lot qui echoue
/// en entier est refait cle par cle : seuls les fautifs echouent.
class RegroupementSignatures {
  /// Cree le regroupement.
  RegroupementSignatures({
    required this.signerLot,
    required this.signerUne,
    this.compte = '',
    this.fenetre = AppDelais.regroupementPhotos,
  });

  /// Signe plusieurs cles d'un seau ; rend les URL des cles signees.
  final Future<Map<String, String>> Function(String seau, List<String> cles)
  signerLot;

  /// Signe une cle seule (repli).
  final Future<String> Function(String seau, String cle) signerUne;

  /// Le compte pour lequel ce regroupement signe.
  final String compte;

  /// Le temps pendant lequel les demandes s'additionnent avant de partir.
  final Duration fenetre;

  final Map<String, Map<String, Completer<String>>> _enAttente =
      <String, Map<String, Completer<String>>>{};
  bool _planifie = false;

  /// L'URL signee de [cle] dans [seau].
  Future<String> signer(String seau, String cle) {
    final Map<String, Completer<String>> parCle = _enAttente.putIfAbsent(
      seau,
      () => <String, Completer<String>>{},
    );
    final Completer<String>? deja = parCle[cle];
    if (deja != null) return deja.future;
    final Completer<String> attente = Completer<String>();
    parCle[cle] = attente;
    if (!_planifie) {
      _planifie = true;
      Timer(fenetre, () => unawaited(_partir()));
    }
    return attente.future;
  }

  Future<void> _partir() async {
    _planifie = false;
    final Map<String, Map<String, Completer<String>>> lots =
        Map<String, Map<String, Completer<String>>>.of(_enAttente);
    _enAttente.clear();
    await Future.wait(<Future<void>>[
      for (final MapEntry<String, Map<String, Completer<String>>> lot
          in lots.entries)
        _signerSeau(lot.key, lot.value),
    ]);
  }

  Future<void> _signerSeau(
    String seau,
    Map<String, Completer<String>> parCle,
  ) async {
    Map<String, String> signees = const <String, String>{};
    if (parCle.length > 1) {
      try {
        signees = await signerLot(seau, parCle.keys.toList());
      } on Object {
        signees = const <String, String>{};
      }
    }
    await Future.wait(<Future<void>>[
      for (final MapEntry<String, Completer<String>> e in parCle.entries)
        if (signees[e.key] case final String url)
          Future<void>.sync(() => e.value.complete(url))
        else
          _seule(seau, e.key, e.value),
    ]);
  }

  Future<void> _seule(
    String seau,
    String cle,
    Completer<String> attente,
  ) async {
    try {
      attente.complete(await signerUne(seau, cle));
    } on Object catch (erreur, pile) {
      attente.completeError(erreur, pile);
    }
  }
}
