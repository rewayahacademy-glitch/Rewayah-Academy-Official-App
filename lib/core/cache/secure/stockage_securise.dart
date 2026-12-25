import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../appairage/code_local.dart';
import '../../observabilite/journal_dev.dart';

/// Les secrets locaux de l'appareil.
///
/// Deux sortes de valeurs, et aucune ne remonte jamais au reseau depuis ici :
///
/// - Le **jeton d'appareil**, emis par le serveur a l'appairage. Il y en a un
/// **par profil**, pas un par appareil : une tablette partagee entre deux
/// enfants du meme foyer porte deux jetons, et changer de profil revient a
/// demander une session avec l'autre.
/// - L'**empreinte du code eleve**. Le code lui-meme ne quitte pas l'appareil :
/// on ne conserve donc pas le code, seulement de quoi verifier localement
/// qu'une saisie correspond.
///
/// Le stockage passe par le coffre du systeme, jamais par des preferences en
/// clair : sur un appareil partage entre plusieurs enfants du foyer, un fichier
/// lisible reviendrait a ne rien proteger.
abstract interface class StockageSecurise {
  /// Lit le jeton d'appareil d'un profil.
  Future<String?> jetonAppareil(String profilId);

  /// Ecrit le jeton d'appareil d'un profil, recu a l'appairage.
  Future<void> enregistrerJetonAppareil(String profilId, String jeton);

  /// Efface le jeton d'un profil, sur revocation par le tuteur.
  Future<void> oublierAppareil(String profilId);

  /// Lit l'empreinte du code d'un profil. Leve [CodePersonnelIllisible] quand ce
  /// navigateur ne sait plus la dechiffrer : il y avait un code.
  Future<String?> empreintePin(String profilId);

  /// Ecrit l'empreinte du code d'un profil.
  ///
  /// L'appelant fournit une empreinte, jamais le code en clair. Cette interface
  /// ne calcule pas l'empreinte elle-meme, pour qu'aucun chemin de code ne
  /// puisse lui passer un code brut par inadvertance.
  Future<void> enregistrerEmpreintePin(String profilId, String empreinte);

  /// Efface l'empreinte du code d'un profil.
  Future<void> effacerEmpreintePin(String profilId);

  /// L'empreinte de cet appareil, stable et locale.
  ///
  /// Elle sert a distinguer deux appareils d'un meme profil, pas a authentifier
  /// : elle vient du client, donc elle est forgeable. C'est le jeton, emis par
  /// le serveur, qui fait foi.
  Future<String> empreinteAppareil();
}

/// Un code personnel existe, et ce navigateur ne sait plus le lire. En choisir
/// un autre ouvrirait la connexion d'un eleve a qui prend l'appareil : il faut
/// un nouveau code du parent.
class CodePersonnelIllisible implements Exception {
  /// Cree l'erreur.
  const CodePersonnelIllisible();
}

/// Le coffre du systeme.
class StockageSecuriseCoffre implements StockageSecurise {
  /// Cree le stockage.
  const StockageSecuriseCoffre([
    FlutterSecureStorage? coffre,
    this._navigateur = kIsWeb,
  ]) : _coffre = coffre ?? const FlutterSecureStorage();

  final FlutterSecureStorage _coffre;
  final bool _navigateur;

  static const String _prefixeJeton = 'jeton_appareil_';
  static const String _prefixeEmpreintePin = 'empreinte_pin_';
  static const String _cleEmpreinteAppareil = 'empreinte_appareil';

  /// La valeur de [cle], ou `null` quand elle ne se dechiffre plus. Dans un
  /// navigateur, deux onglets neufs ouverts ensemble tirent chacun une cle, et la
  /// derniere rangee rend l'autre valeur illisible : laissee la, elle fermait la
  /// connexion par code pour toujours, meme avec un nouveau code (25/12/2026).
  /// Sur telephone, une lecture qui echoue est une panne : elle se dit, et rien
  /// ne s'oublie.
  Future<String?> _lire(String cle) async {
    try {
      return await _coffre.read(key: cle);
    } on Object catch (erreur) {
      if (!_navigateur) rethrow;
      journalDev('coffre de l appareil illisible : ${erreur.runtimeType}');
      return null;
    }
  }

  @override
  Future<String?> jetonAppareil(String profilId) =>
      _lire('$_prefixeJeton$profilId');

  @override
  Future<void> enregistrerJetonAppareil(String profilId, String jeton) =>
      _coffre.write(key: '$_prefixeJeton$profilId', value: jeton);

  @override
  Future<void> oublierAppareil(String profilId) async {
    await _coffre.delete(key: '$_prefixeJeton$profilId');
    await _coffre.delete(key: '$_prefixeEmpreintePin$profilId');
  }

  @override
  Future<String?> empreintePin(String profilId) async {
    try {
      return await _coffre.read(key: '$_prefixeEmpreintePin$profilId');
    } on Object {
      if (!_navigateur) rethrow;
      throw const CodePersonnelIllisible();
    }
  }

  @override
  Future<void> enregistrerEmpreintePin(String profilId, String empreinte) =>
      _coffre.write(key: '$_prefixeEmpreintePin$profilId', value: empreinte);

  @override
  Future<void> effacerEmpreintePin(String profilId) =>
      _coffre.delete(key: '$_prefixeEmpreintePin$profilId');

  @override
  Future<String> empreinteAppareil() async {
    final String? existante = await _lire(_cleEmpreinteAppareil);
    if (existante != null && existante.isNotEmpty) {
      return existante;
    }
    final String nouvelle = jetonAleatoire();
    await _coffre.write(key: _cleEmpreinteAppareil, value: nouvelle);
    return nouvelle;
  }
}

/// Le coffre employe par l'application.
final Provider<StockageSecurise> stockageSecuriseProvider =
    Provider<StockageSecurise>((Ref ref) => const StockageSecuriseCoffre());

// MFA-APPAREIL (directeur, 15/12/2026 : « tu as omis d'ajouter "se souvenir
// de cet appareil" sinon je vais souffrir vu que je dois me connecter sur
// plusieurs comptes pour tester nos implementations »).
//
// Ce que cet appareil retient d'un compte de la direction qui a coche « Se
// souvenir de cet appareil pendant 30 jours » apres un code juste :
//
// - la date de fin (30 jours apres le code) ;
// - quand la direction se deconnecte, le jeton de rafraichissement de sa
//   session `aal2`, que le serveur ne revoque pas a cette sortie-la.
//
// A la connexion suivante du meme compte sur cet appareil, la seconde etape
// reprend cette session `aal2` au lieu de redemander le code. Rien ici ne
// donne un droit : le serveur ne monte jamais un jeton en `aal2` sans code, et
// la session reprise est celle qu'un code a deja ouverte. Le mot de passe (ou
// le lien) est demande par l'APPLICATION a chaque connexion ; le serveur, lui,
// accepte le jeton range seul.
//
// Le rangement passe par `flutter_secure_storage`, le meme que les jetons
// d'appareil (`StockageSecurise`). Une entree par compte : un compte n'utilise
// jamais le rangement d'un autre. LIMITE (relecture de securite, 15/12/2026) :
// sur le web, ce coffre chiffre dans `localStorage` avec une cle rangee a cote ;
// pendant 30 jours, quelqu'un devant ce navigateur (outils de developpement) ou
// un script injecte sur le domaine peut lire une session `aal2` de la
// direction, meme apres sa sortie. Equivaut a « ne jamais se deconnecter » :
// a ne cocher que sur un poste personnel. Les 30 jours ne sont verifies que
// par l'application ; cote serveur, le jeton vit tant qu'aucune duree de
// session n'est reglee dans Supabase Auth (Sessions). Un changement de mot de
// passe ou la suppression du facteur TOTP le coupent.

/// Combien de temps un appareil reste memorise apres le code.
const Duration dureeAppareilMemorise = Duration(days: 30);

/// Ce que l'appareil retient d'un compte.
class AppareilMemorise {
  /// Cree l'entree.
  const AppareilMemorise({
    required this.profilId,
    required this.jusquau,
    this.jetonRafraichissement,
  });

  /// Le compte (identifiant d'authentification).
  final String profilId;

  /// La fin de la memoire de cet appareil (30 jours apres le code).
  final DateTime jusquau;

  /// Le jeton de rafraichissement de la session `aal2` rangee a la sortie ;
  /// nul tant que la direction est connectee (la session vit dans le client).
  /// Ne se journalise jamais.
  final String? jetonRafraichissement;

  /// Vrai quand la memoire est echue a [maintenant].
  bool echueA(DateTime maintenant) => !maintenant.isBefore(jusquau);

  /// La meme entree, avec ou sans jeton range.
  AppareilMemorise avecJeton(String? jeton) => AppareilMemorise(
    profilId: profilId,
    jusquau: jusquau,
    jetonRafraichissement: jeton,
  );

  /// La forme rangee dans le coffre.
  String versJson() => jsonEncode(<String, Object?>{
    'profil': profilId,
    'jusquau': jusquau.toUtc().toIso8601String(),
    if (jetonRafraichissement != null) 'jeton': jetonRafraichissement,
  });

  /// Relit une entree ; nul si elle est illisible.
  static AppareilMemorise? depuisJson(String? texte) {
    if (texte == null || texte.isEmpty) return null;
    try {
      final Object? brut = jsonDecode(texte);
      if (brut is! Map<String, dynamic>) return null;
      final String? profil = brut['profil'] as String?;
      final DateTime? fin = DateTime.tryParse(brut['jusquau'] as String? ?? '');
      if (profil == null || profil.isEmpty || fin == null) return null;
      final String? jeton = brut['jeton'] as String?;
      return AppareilMemorise(
        profilId: profil,
        jusquau: fin,
        jetonRafraichissement: (jeton == null || jeton.isEmpty) ? null : jeton,
      );
    } on Object {
      return null;
    }
  }
}

/// Le rangement des appareils memorises, une entree par compte.
abstract interface class MemoireAppareil {
  /// L'entree de [profilId] ; nulle s'il n'y en a pas.
  Future<AppareilMemorise?> lire(String profilId);

  /// Range [entree] (remplace celle du meme compte).
  Future<void> ecrire(AppareilMemorise entree);

  /// Efface l'entree de [profilId].
  Future<void> effacer(String profilId);
}

/// Le coffre du systeme.
class MemoireAppareilCoffre implements MemoireAppareil {
  /// Cree le rangement.
  const MemoireAppareilCoffre([FlutterSecureStorage? coffre])
    : _coffre = coffre ?? const FlutterSecureStorage();

  final FlutterSecureStorage _coffre;

  static const String _prefixe = 'mfa_appareil_';

  @override
  Future<AppareilMemorise?> lire(String profilId) async {
    final AppareilMemorise? entree = AppareilMemorise.depuisJson(
      await _coffre.read(key: '$_prefixe$profilId'),
    );
    // Une entree rangee sous un compte et portant un autre n'est jamais lue.
    return entree?.profilId == profilId ? entree : null;
  }

  @override
  Future<void> ecrire(AppareilMemorise entree) => _coffre.write(
    key: '$_prefixe${entree.profilId}',
    value: entree.versJson(),
  );

  @override
  Future<void> effacer(String profilId) =>
      _coffre.delete(key: '$_prefixe$profilId');
}

/// Une memoire en memoire vive, pour les tests et la demonstration.
class MemoireAppareilVive implements MemoireAppareil {
  /// Les entrees, par compte.
  final Map<String, AppareilMemorise> entrees = <String, AppareilMemorise>{};

  @override
  Future<AppareilMemorise?> lire(String profilId) async => entrees[profilId];

  @override
  Future<void> ecrire(AppareilMemorise entree) async =>
      entrees[entree.profilId] = entree;

  @override
  Future<void> effacer(String profilId) async => entrees.remove(profilId);
}

/// Le rangement employe par l'application.
final Provider<MemoireAppareil> memoireAppareilProvider =
    Provider<MemoireAppareil>((Ref ref) => const MemoireAppareilCoffre());
