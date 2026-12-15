// MFA-APPAREIL (directeur, 15/12/2026) : le port reel de l'appareil
// memorise de la direction.
//
// Le niveau `aal2` n'est jamais accorde ici. Supabase Auth ne monte pas un
// jeton `aal1` en `aal2` sans code ; ce port reprend la session `aal2` qu'un
// code a deja ouverte sur cet appareil, rangee a la sortie
// (`ServiceAuthSupabase.deconnexion`). Un rafraichissement garde le niveau de
// la session : c'est le serveur qui le dit dans le jeton, et le port le
// verifie avant toute reprise.
//
// Le jeton range est rafraichi par un appel direct a `/auth/v1/token`, hors
// du client gotrue : un echec de `setSession` dans gotrue efface la session
// COURANTE (la neuve, `aal1`) et publie une sortie ; un client gotrue jetable
// diffuserait, sur le web, ses evenements aux autres onglets (canal
// `sb-<projet>-auth-token`). L'appel direct ne touche a rien de cela.

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/observabilite/journal_dev.dart';
import '../../core/session/appareil_memorise.dart';
import '../../core/session/claims_jwt.dart';
import 'port_appareil.dart';

/// Le serveur refuse le jeton range (revoque, expire, deja employe).
class SessionRangeeRefusee implements Exception {
  /// Cree l'exception.
  const SessionRangeeRefusee();
}

/// Le serveur a repondu autrement qu'attendu (5xx, corps illisible).
class SessionRangeeIndisponible implements Exception {
  /// Cree l'exception.
  const SessionRangeeIndisponible();
}

/// Delai d'un appel du port au serveur d'authentification.
const Duration _delai = Duration(seconds: 10);

/// Rafraichit [jeton] aupres de `/auth/v1/token`, sans le client gotrue.
///
/// Leve [AppareilHorsLigne] (reseau), [SessionRangeeRefusee] (4xx) ou
/// [SessionRangeeIndisponible] (5xx, corps illisible). Le client [client] est
/// ferme a la fin.
Future<Session> rafraichirSessionRangee({
  required http.Client client,
  required String urlAuth,
  required Map<String, String> entetes,
  required String jeton,
}) async {
  try {
    final http.Response reponse;
    try {
      reponse = await client
          .post(
            Uri.parse('$urlAuth/token?grant_type=refresh_token'),
            headers: <String, String>{
              ...entetes,
              'Content-Type': 'application/json',
            },
            body: jsonEncode(<String, String>{'refresh_token': jeton}),
          )
          .timeout(_delai);
    } on Object {
      throw const AppareilHorsLigne();
    }
    if (reponse.statusCode >= 500) {
      throw const SessionRangeeIndisponible();
    }
    if (reponse.statusCode != 200) {
      throw const SessionRangeeRefusee();
    }
    final Object? corps = jsonDecode(reponse.body);
    final Session? session = corps is Map<String, dynamic>
        ? Session.fromJson(corps)
        : null;
    if (session == null) {
      throw const SessionRangeeIndisponible();
    }
    return session;
  } on FormatException {
    throw const SessionRangeeIndisponible();
  } on TypeError {
    throw const SessionRangeeIndisponible();
  } finally {
    client.close();
  }
}

/// Le port reel.
class PortAppareilSupabase implements PortAppareil {
  /// Cree le port.
  PortAppareilSupabase({
    required this._auth,
    required this._memoire,
    required this._rafraichir,
    DateTime Function()? maintenant,
  }) : _maintenant = maintenant ?? DateTime.now;

  final GoTrueClient _auth;
  final MemoireAppareil _memoire;
  final Future<Session> Function(String jeton) _rafraichir;
  final DateTime Function() _maintenant;

  static bool _aal2(Session s) =>
      ClaimsJwt.depuisJeton(s.accessToken).niveauAssurance == 'aal2';

  @override
  Future<RepriseAppareil> reprendre() async {
    final Session? neuve = _auth.currentSession;
    if (neuve == null || _aal2(neuve)) return RepriseAppareil.aucune;
    final String profil = neuve.user.id;
    try {
      final AppareilMemorise? entree = await _memoire.lire(profil);
      if (entree == null) return RepriseAppareil.aucune;
      final String? jeton = entree.jetonRafraichissement;
      if (entree.echueA(_maintenant())) {
        await _memoire.effacer(profil);
        if (jeton != null) unawaited(_revoquerJeton(jeton));
        return RepriseAppareil.echue;
      }
      if (jeton == null) return RepriseAppareil.aucune;

      final Session rangee;
      try {
        rangee = await _rafraichir(jeton);
      } on AppareilHorsLigne {
        return RepriseAppareil.horsLigne;
      } on SessionRangeeIndisponible {
        return RepriseAppareil.indisponible;
      } on Object {
        await _memoire.effacer(profil);
        return RepriseAppareil.refusee;
      }

      // Le jeton a tourne : le nouveau est range tout de suite, pour qu'un
      // echec plus bas ne perde pas une session encore vivante.
      final String? suivant = rangee.refreshToken;
      if (rangee.user.id != profil || !_aal2(rangee) || suivant == null) {
        // Jamais employee pour un autre compte, ni en `aal1`.
        await _memoire.effacer(profil);
        unawaited(_revoquerAcces(rangee.accessToken));
        return RepriseAppareil.refusee;
      }
      await _memoire.ecrire(entree.avecJeton(suivant));

      try {
        await _auth
            .setSession(suivant, accessToken: rangee.accessToken)
            .timeout(_delai);
      } on Object catch (erreur) {
        journalDev(
          'Appareil memorise : reprise non posee (${erreur.runtimeType}).',
        );
        return RepriseAppareil.horsLigne;
      }
      // La session vit maintenant dans le client : le coffre ne garde que la
      // date. La session neuve, `aal1`, est revoquee (elle seule).
      await _memoire.ecrire(entree.avecJeton(null));
      unawaited(_revoquerAcces(neuve.accessToken));
      return RepriseAppareil.reprise;
    } on Object catch (erreur) {
      journalDev(
        'Appareil memorise : reprise en echec (${erreur.runtimeType}).',
      );
      return RepriseAppareil.indisponible;
    }
  }

  @override
  Future<void> memoriser() async {
    final Session? session = _auth.currentSession;
    if (session == null || !_aal2(session)) return;
    final AppareilMemorise? ancienne = await _memoire.lire(session.user.id);
    if (ancienne?.jetonRafraichissement case final String jeton) {
      unawaited(_revoquerJeton(jeton));
    }
    await _memoire.ecrire(
      AppareilMemorise(
        profilId: session.user.id,
        jusquau: _maintenant().add(dureeAppareilMemorise),
      ),
    );
  }

  @override
  Future<void> nePasMemoriser() async {
    final Session? session = _auth.currentSession;
    if (session == null) return;
    final AppareilMemorise? ancienne = await _memoire.lire(session.user.id);
    if (ancienne == null) return;
    await _memoire.effacer(session.user.id);
    if (ancienne.jetonRafraichissement case final String jeton) {
      unawaited(_revoquerJeton(jeton));
    }
  }

  @override
  Future<DateTime?> jusquau() async {
    final Session? session = _auth.currentSession;
    if (session == null) return null;
    final AppareilMemorise? entree = await _memoire.lire(session.user.id);
    if (entree == null || entree.echueA(_maintenant())) return null;
    return entree.jusquau;
  }

  @override
  Future<void> oublier() async {
    final Session? session = _auth.currentSession;
    if (session == null) return;
    final String profil = session.user.id;
    final AppareilMemorise? entree = await _memoire.lire(profil);
    if (entree == null) return;
    if (entree.jetonRafraichissement case final String jeton) {
      try {
        final Session rangee = await _rafraichir(jeton);
        await _auth.admin
            .signOut(rangee.accessToken, scope: SignOutScope.local)
            .timeout(_delai);
      } on AppareilHorsLigne {
        rethrow;
      } on AuthRetryableFetchException {
        throw const AppareilHorsLigne();
      } on TimeoutException {
        throw const AppareilHorsLigne();
      } on Object {
        // Refusee : la session rangee est deja finie cote serveur.
      }
    }
    await _memoire.effacer(profil);
  }

  /// Revoque, au mieux, la session d'un jeton range.
  Future<void> _revoquerJeton(String jeton) async {
    try {
      final Session rangee = await _rafraichir(jeton);
      await _revoquerAcces(rangee.accessToken);
    } on Object {
      // Deja finie, ou reseau absent : elle expirera d'elle-meme.
    }
  }

  /// Revoque, au mieux, la seule session de [jetonAcces].
  Future<void> _revoquerAcces(String jetonAcces) async {
    try {
      await _auth.admin
          .signOut(jetonAcces, scope: SignOutScope.local)
          .timeout(_delai);
    } on Object catch (erreur) {
      journalDev(
        'Appareil memorise : revocation non faite (${erreur.runtimeType}).',
      );
    }
  }
}
