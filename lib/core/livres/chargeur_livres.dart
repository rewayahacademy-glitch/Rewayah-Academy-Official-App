import 'dart:async';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../observabilite/journal_dev.dart';
import 'plateforme_livres_autre.dart'
    if (dart.library.js_interop) 'plateforme_livres_web.dart'
    as plateforme;
import 'ressource_livre.dart';

/// Pourquoi une ressource n'a pas pu etre donnee.
enum MotifEchecLivre {
  /// Le fichier n'a pas pu etre telecharge (hors ligne, serveur).
  reseau,

  /// Le fichier recu n'est pas celui du catalogue.
  integrite,
}

/// Une ressource qui n'a pas pu etre donnee.
class EchecLivre implements Exception {
  /// Cree l'echec.
  const EchecLivre(this.motif, this.raison);

  /// Pourquoi.
  final MotifEchecLivre motif;

  /// Ce qui a echoue, en une phrase technique.
  final String raison;

  @override
  String toString() => 'EchecLivre(${motif.name}): $raison';
}

/// Lit un fichier de l'application.
typedef LectureAsset = Future<Uint8List> Function(String chemin);

/// Telecharge un fichier a une adresse.
typedef Telechargement = Future<Uint8List> Function(Uri adresse);

/// Calcule le sha256 hexadecimal d'octets.
typedef CalculEmpreinte = Future<String> Function(Uint8List octets);

/// Le chargeur du moteur des livres (lot LIVRES-1) : il donne une ressource du
/// catalogue a la demande.
///
/// - Gardee sur l'appareil et intacte : servie sans reseau (hors ligne
///   compris), son dernier usage note.
/// - Sinon telechargee **une fois par version** (la cle porte l'empreinte),
///   verifiee (taille et sha256), gardee, puis les anciennes versions et les
///   moins utilisees retirees au-dela de [limiteOctets].
/// - Un fichier recu qui n'est pas celui du catalogue n'est jamais garde. Venu
///   de R2, il est refuse ([MotifEchecLivre.integrite]). Venu du meme
///   deploiement que le code (asset), il est affiche une fois et signale :
///   c'est le catalogue qui est en retard, pas le fichier qui est faux.
/// - Deux demandes de la meme ressource en meme temps partagent un seul
///   telechargement.
///
/// Aucune lecture de la base de donnees : les fichiers viennent de
/// l'application ou de R2.
class ChargeurLivres {
  /// Cree le chargeur.
  ChargeurLivres({
    required this._depot,
    LectureAsset? lireAsset,
    Telechargement? telecharger,
    CalculEmpreinte? empreinte,
    DateTime Function()? horloge,
    this.limiteOctets = 150 * 1024 * 1024,
    this.fichiersAppLocaux = plateforme.fichiersAppSurLAppareil,
  }) : _lireAsset = lireAsset ?? _lireAssetParDefaut,
       _telecharger = telecharger ?? _telechargerParDefaut,
       _empreinte = empreinte ?? empreinteSha256,
       _horloge = horloge ?? DateTime.now;

  /// Le chargeur de la plateforme : Cache Storage dans le navigateur.
  factory ChargeurLivres.dePlateforme() =>
      ChargeurLivres(depot: plateforme.depotLivresDeLaPlateforme());

  final DepotLivres _depot;
  final LectureAsset _lireAsset;
  final Telechargement _telecharger;
  final CalculEmpreinte _empreinte;
  final DateTime Function() _horloge;

  /// La place au-dela de laquelle les moins utilisees sont retirees.
  final int limiteOctets;

  /// Vrai quand les fichiers de l'application sont deja sur l'appareil
  /// (application installee) : ils sont lus tels quels, jamais recopies.
  final bool fichiersAppLocaux;

  final Map<String, Future<Uint8List>> _enVol = <String, Future<Uint8List>>{};

  /// Les octets de [ressource]. Leve [EchecLivre].
  Future<Uint8List> obtenir(RessourceLivre ressource) =>
      _enVol[ressource.cle] ??= _obtenir(ressource).whenComplete(() {
        // Un bloc, pas une fleche : `remove` rend ce futur lui-meme, et
        // `whenComplete` attendrait sa propre fin.
        _enVol.remove(ressource.cle);
      });

  /// Vrai quand une version intacte de [ressource] est sur l'appareil : elle
  /// s'ouvrira hors ligne.
  Future<bool> estGardee(RessourceLivre ressource) async {
    if (_estLocale(ressource)) return true;
    final Uint8List? o = await _lireDepot(ressource.cle);
    return o != null && await _intacte(ressource, o);
  }

  bool _estLocale(RessourceLivre r) =>
      fichiersAppLocaux && r.source is SourceApplication;

  Future<Uint8List> _obtenir(RessourceLivre r) async {
    if (_estLocale(r)) {
      return _lireAsset((r.source as SourceApplication).chemin);
    }
    final Uint8List? gardee = await _lireDepot(r.cle);
    if (gardee != null) {
      if (await _intacte(r, gardee)) {
        await _sansEchec(() => _depot.marquerUsage(r.cle, _horloge()));
        return gardee;
      }
      journalDev('Livre ${r.cle} abime sur l appareil : retelecharge');
      await _sansEchec(() => _depot.retirer(r.cle));
    }
    final Uint8List recus;
    try {
      recus = switch (r.source) {
        SourceApplication(:final String chemin) => await _lireAsset(chemin),
        SourceAdresse(:final Future<Uri> Function() resoudre) =>
          await _telecharger(await resoudre()),
      };
    } on Object catch (erreur) {
      throw EchecLivre(MotifEchecLivre.reseau, '${r.id} : $erreur');
    }
    if (!await _intacte(r, recus)) {
      if (r.source is SourceApplication) {
        journalDev('Livre ${r.id} : empreinte du catalogue en retard');
        return recus;
      }
      throw EchecLivre(MotifEchecLivre.integrite, '${r.id} : empreinte');
    }
    await _sansEchec(() => _garder(r, recus));
    return recus;
  }

  Future<bool> _intacte(RessourceLivre r, Uint8List octets) async =>
      octets.length == r.taille && await _empreinte(octets) == r.empreinte;

  Future<Uint8List?> _lireDepot(String cle) async {
    try {
      return await _depot.lire(cle);
    } on Object catch (erreur) {
      journalDev('Depot des livres illisible : $erreur');
      return null;
    }
  }

  /// Garde la version, retire les autres versions de la meme ressource, puis
  /// les moins recemment servies tant que la place depasse [limiteOctets].
  /// Une ressource plus grosse que la limite n'est pas gardee.
  Future<void> _garder(RessourceLivre r, Uint8List octets) async {
    if (octets.length > limiteOctets) return;
    final List<EntreeDepot> gardees = await _depot.inventaire();
    for (final EntreeDepot e in gardees.where(
      (EntreeDepot e) => e.id == r.id && e.cle != r.cle,
    )) {
      await _depot.retirer(e.cle);
    }
    final List<EntreeDepot> autres =
        gardees.where((EntreeDepot e) => e.id != r.id).toList()..sort(
          (EntreeDepot a, EntreeDepot b) =>
              a.dernierUsage.compareTo(b.dernierUsage),
        );
    int place =
        octets.length +
        autres.fold<int>(0, (int s, EntreeDepot e) => s + e.taille);
    for (final EntreeDepot e in autres) {
      if (place <= limiteOctets) break;
      if (e.garder) continue;
      await _depot.retirer(e.cle);
      place -= e.taille;
    }
    if (place > limiteOctets) return;
    await _depot.ecrire(
      EntreeDepot(
        cle: r.cle,
        id: r.id,
        taille: octets.length,
        dernierUsage: _horloge(),
        garder: r.garder,
      ),
      octets,
    );
  }

  /// Un depot plein ou refuse ne fait jamais echouer la lecture : la
  /// ressource est servie, simplement pas gardee.
  static Future<void> _sansEchec(Future<void> Function() geste) async {
    try {
      await geste();
    } on Object catch (erreur) {
      journalDev('Depot des livres : $erreur');
    }
  }

  static Future<Uint8List> _lireAssetParDefaut(String chemin) async {
    final ByteData d = await rootBundle.load(chemin);
    return d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
  }

  static Future<Uint8List> _telechargerParDefaut(Uri adresse) async {
    final http.Response r = await http.get(adresse);
    if (r.statusCode != 200) {
      throw http.ClientException('statut ${r.statusCode}', adresse);
    }
    return r.bodyBytes;
  }
}

/// Le sha256 hexadecimal de [octets] : natif dans le navigateur
/// (`crypto.subtle`), `package:crypto` ailleurs.
Future<String> empreinteSha256(Uint8List octets) async {
  try {
    final String? natif = await plateforme.empreinteNative(octets);
    if (natif != null) return natif;
  } on Object catch (erreur) {
    journalDev('Empreinte native indisponible : $erreur');
  }
  return sha256.convert(octets).toString();
}

/// Le mode economie de donnees de l'appareil (navigateur seulement).
bool economieDeDonneesAppareil() => plateforme.economieDeDonnees();
