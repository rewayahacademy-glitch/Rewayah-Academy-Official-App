import 'package:flutter/foundation.dart';

/// Ce qu'est une ressource lourde du moteur des livres (lot LIVRES-1,
/// directeur, 30/11/2026) : une police de livre, une page, un document.
enum NatureRessource {
  /// Une police de livre (Coran, livres arabes).
  police,

  /// Une page d'un livre (image ou texte compose).
  page,

  /// Un document entier (PDF, livre numerique).
  document,

  /// Les donnees d'un livre (lot LIVRES-2) : son sommaire, ou une tranche de
  /// ses pages (texte, mise en page), en JSON UTF-8.
  donnees,
}

/// D'ou vient une ressource. **Jamais de la base de donnees** : un fichier
/// statique de l'application, ou une adresse de fichier (R2).
sealed class SourceRessource {
  const SourceRessource();
}

/// Un fichier statique du deploiement web (lot LIVRES-2) : `web/livres/...`
/// dans le depot, copie tel quel dans `build/web` et servi par Vercel, a
/// cote de `main.dart.js`. Ce n'est pas un asset Flutter : il n'est ni
/// declare par `pubspec.yaml` ni precharge, le moteur le demande au bon
/// moment. Son nom porte son empreinte : une nouvelle version a une nouvelle
/// adresse.
final class SourceWeb extends SourceRessource {
  /// Cree la source sur [chemin], relatif a la racine du site (`livres/...`).
  const SourceWeb(this.chemin);

  /// Le chemin du fichier, relatif a la racine du site.
  final String chemin;
}

/// Un fichier statique de l'application (asset), servi par le meme
/// deploiement que le code.
final class SourceApplication extends SourceRessource {
  /// Cree la source sur [chemin], tel que `pubspec.yaml` le declare.
  const SourceApplication(this.chemin);

  /// Le chemin de l'asset (`assets/fonts/...`).
  final String chemin;
}

/// Un fichier a une adresse https (R2). [resoudre] rend l'adresse au moment
/// du telechargement : un lien signe expire, il ne se garde jamais.
final class SourceAdresse extends SourceRessource {
  /// Cree la source.
  const SourceAdresse(this.resoudre);

  /// Rend l'adresse a telecharger.
  final Future<Uri> Function() resoudre;
}

/// Une ressource lourde du catalogue : son identite, sa version (empreinte
/// sha256 du fichier), sa taille.
@immutable
class RessourceLivre {
  /// Cree la ressource.
  const RessourceLivre({
    required this.id,
    required this.nature,
    required this.source,
    required this.empreinte,
    required this.taille,
    this.famille,
    this.garder = false,
  });

  /// L'identite, stable d'une version a l'autre (`police/UthmanicHafs`).
  final String id;

  /// Sa nature.
  final NatureRessource nature;

  /// D'ou elle vient.
  final SourceRessource source;

  /// Le sha256 du fichier, en hexadecimal minuscule : c'est sa version. Un
  /// fichier qui change change d'empreinte, donc de cle.
  final String empreinte;

  /// La taille du fichier, en octets.
  final int taille;

  /// Le nom de famille, pour une police.
  final String? famille;

  /// Vrai : jamais evincee pour faire de la place (polices du Coran).
  final bool garder;

  /// La cle de la version gardee sur l'appareil.
  String get cle => '$id@${empreinte.substring(0, 16)}';
}

/// Ce qu'une ressource gardee sur l'appareil occupe, et quand elle a servi.
@immutable
class EntreeDepot {
  /// Cree l'entree.
  const EntreeDepot({
    required this.cle,
    required this.id,
    required this.taille,
    required this.dernierUsage,
    this.garder = false,
  });

  /// La cle de la version ([RessourceLivre.cle]).
  final String cle;

  /// L'identite de la ressource ([RessourceLivre.id]).
  final String id;

  /// Les octets occupes.
  final int taille;

  /// Le dernier usage : la moins recemment servie part la premiere.
  final DateTime dernierUsage;

  /// Jamais evincee.
  final bool garder;
}

/// Le depot des ressources sur l'appareil. Navigateur : Cache Storage
/// (`plateforme_livres_web.dart`) ; ailleurs, les fichiers de l'application
/// sont deja sur l'appareil et le depot reste en memoire.
abstract interface class DepotLivres {
  /// Les octets gardes sous [cle], ou `null`.
  Future<Uint8List?> lire(String cle);

  /// Garde [octets] sous [entree].
  Future<void> ecrire(EntreeDepot entree, Uint8List octets);

  /// Note le dernier usage de [cle].
  Future<void> marquerUsage(String cle, DateTime quand);

  /// Retire [cle].
  Future<void> retirer(String cle);

  /// Tout ce qui est garde.
  Future<List<EntreeDepot>> inventaire();
}

/// Le depot en memoire : tests, et plateformes ou les fichiers de
/// l'application sont deja sur l'appareil.
class DepotLivresMemoire implements DepotLivres {
  final Map<String, (EntreeDepot, Uint8List)> _entrees =
      <String, (EntreeDepot, Uint8List)>{};

  @override
  Future<Uint8List?> lire(String cle) async => _entrees[cle]?.$2;

  @override
  Future<void> ecrire(EntreeDepot entree, Uint8List octets) async =>
      _entrees[entree.cle] = (entree, Uint8List.fromList(octets));

  @override
  Future<void> marquerUsage(String cle, DateTime quand) async {
    final (EntreeDepot, Uint8List)? e = _entrees[cle];
    if (e == null) return;
    _entrees[cle] = (
      EntreeDepot(
        cle: cle,
        id: e.$1.id,
        taille: e.$1.taille,
        dernierUsage: quand,
        garder: e.$1.garder,
      ),
      e.$2,
    );
  }

  @override
  Future<void> retirer(String cle) async => _entrees.remove(cle);

  @override
  Future<List<EntreeDepot>> inventaire() async => <EntreeDepot>[
    for (final (EntreeDepot, Uint8List) e in _entrees.values) e.$1,
  ];

  /// Abime les octets gardes sous [cle] (tests d'integrite).
  @visibleForTesting
  void abimer(String cle) {
    final (EntreeDepot, Uint8List)? e = _entrees[cle];
    if (e != null && e.$2.isNotEmpty) e.$2[0] = e.$2[0] ^ 0xFF;
  }
}
