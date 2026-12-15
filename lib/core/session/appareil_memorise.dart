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
// le lien) reste exige a chaque connexion.
//
// Le rangement passe par le coffre du systeme (`flutter_secure_storage`), le
// meme que les jetons d'appareil (`StockageSecurise`), jamais par des
// preferences en clair. Une entree par compte : un compte n'utilise jamais le
// rangement d'un autre.

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Combien de temps un appareil reste memorise apres le code.
///
/// Duree donnee par le pilote le 15/12/2026 (« pendant 30 jours ») ; elle
/// n'est pas un reglage de la direction (`app_config`) : la changer est une
/// decision de securite, datee, ici.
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
