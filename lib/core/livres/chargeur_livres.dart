import 'dart:async';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, VoidCallback, visibleForTesting;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../observabilite/journal_dev.dart';
import '../theme/app_delais.dart';
import 'plateforme_livres_autre.dart'
    if (dart.library.js_interop) 'plateforme_livres_web.dart'
    as plateforme;
import 'ressource_livre.dart';

/// Pourquoi une ressource n'a pas pu etre donnee.
///
/// CHARGEMENT-CODE-1 (03/12/2026, K-59, LOT-DEPOT-SIMPLE : « jamais
/// « connexion » pour un refus du serveur ») : une cause par fait prouve, et
/// [inconnue] quand on ne sait pas. Avant ce lot, tout echec du telechargement
/// etait range en [reseau], refus du serveur compris.
enum MotifEchecLivre {
  /// Aucune reponse n'est arrivee : le transport a echoue (appareil hors
  /// ligne, reseau coupe ou trop lent).
  reseau,

  /// Le serveur a repondu, par un refus (un statut autre que 200).
  serveur,

  /// Le fichier recu n'est pas celui du catalogue.
  integrite,

  /// La lecture a echoue sans cause connue : on ne la devine pas.
  inconnue,
}

/// Le serveur a repondu, mais par un refus : le fichier n'est pas venu.
class RefusServeurLivre implements Exception {
  /// Cree le refus.
  const RefusServeurLivre(this.statut, this.adresse);

  /// Le statut HTTP rendu.
  final int statut;

  /// L'adresse demandee.
  final Uri adresse;

  @override
  String toString() => 'RefusServeurLivre($statut, $adresse)';
}

/// La cause d'un echec de lecture, d'apres l'erreur levee.
///
/// - [EchecLivre] : sa cause ;
/// - [RefusServeurLivre] : le serveur a refuse ; sauf le 511 (RFC 6585, un
///   portail captif demande une connexion au reseau), qui est le reseau. Un
///   403 venu d'un portail ne se distingue pas : on ne devine rien de plus ;
/// - une coupure prouvee du transport ([plateforme.estCoupure] : la
///   `SocketException` sur l'appareil) : le reseau ;
/// - `http.ClientException` : sur l'appareil, le paquet `http` y range
///   l'erreur de socket, donc le reseau ; **dans le navigateur, elle ne
///   prouve rien** (un 403 de R2 ou du CDN sans en-tete CORS arrive ainsi,
///   l'eleve etant en ligne) : [MotifEchecLivre.inconnue]. L'ecran la dit
///   « reseau » seulement si l'appareil se sait hors ligne (`causeEchecDe`) ;
/// - tout le reste : [MotifEchecLivre.inconnue], jamais une cause devinee
///   (une attente trop longue comprise).
///
/// [navigateur] : la plateforme courante ; un test le force pour simuler le
/// navigateur.
MotifEchecLivre motifEchecDe(
  Object? erreur, {
  bool navigateur = plateforme.estNavigateur,
}) => switch (erreur) {
  EchecLivre(:final MotifEchecLivre motif) => motif,
  RefusServeurLivre(statut: 511) => MotifEchecLivre.reseau,
  RefusServeurLivre() => MotifEchecLivre.serveur,
  _ when plateforme.estCoupure(erreur) => MotifEchecLivre.reseau,
  http.ClientException() =>
    navigateur ? MotifEchecLivre.inconnue : MotifEchecLivre.reseau,
  _ => MotifEchecLivre.inconnue,
};

/// Revue adverse finale (04/12, point 4) : vrai quand [statut] est un refus
/// definitif du serveur (4xx), que relire ne changerait pas. 408 (delai de la
/// requete) et 429 (trop de requetes) ne le sont pas : un nouvel essai, plus
/// tard, peut passer.
bool refusDefinitif(int? statut) =>
    statut != null &&
    statut >= 400 &&
    statut < 500 &&
    statut != 408 &&
    statut != 429;

/// Une ressource qui n'a pas pu etre donnee.
class EchecLivre implements Exception {
  /// Cree l'echec.
  const EchecLivre(this.motif, this.raison, {this.statut});

  /// Pourquoi.
  final MotifEchecLivre motif;

  /// Ce qui a echoue, en une phrase technique.
  final String raison;

  /// Revue adverse finale (04/12, point 4) : le statut HTTP du refus du
  /// serveur, quand il a repondu ; `null` sinon. Un refus 4xx (hors 408 et
  /// 429) n'est pas repris : relire rendrait le meme refus.
  final int? statut;

  @override
  String toString() => 'EchecLivre(${motif.name}): $raison';
}

/// Lit un fichier de l'application.
typedef LectureAsset = Future<Uint8List> Function(String chemin);

/// Telecharge un fichier a une adresse.
typedef Telechargement = Future<Uint8List> Function(Uri adresse);

/// Lit un fichier statique du deploiement web ([SourceWeb]).
typedef LectureWeb = Future<Uint8List> Function(String chemin);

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
///   de R2 ou du site ([SourceWeb] : le texte du Coran et sa mise en page,
///   lot LIVRES-2), il est refuse ([MotifEchecLivre.integrite]) : un texte
///   sacre ne s'affiche jamais sans etre verifie. Venu du meme deploiement que
///   le code (asset, une police), il est affiche une fois et signale : c'est
///   le catalogue qui est en retard, pas le fichier qui est faux.
/// - Deux demandes de la meme ressource en meme temps partagent un seul
///   telechargement.
///
/// Aucune lecture de la base de donnees : les fichiers viennent de
/// l'application, du site ou de R2.
class ChargeurLivres {
  /// Cree le chargeur.
  ChargeurLivres({
    required this._depot,
    LectureAsset? lireAsset,
    Telechargement? telecharger,
    LectureWeb? lireWeb,
    CalculEmpreinte? empreinte,
    DateTime Function()? horloge,
    this.limiteOctets = 150 * 1024 * 1024,
    this.fichiersAppLocaux = plateforme.fichiersAppSurLAppareil,
  }) : _lireAsset = lireAsset ?? _lireAssetParDefaut,
       _telechargerInjecte = telecharger,
       _lireWebInjecte = lireWeb ?? lectureWebDesTests,
       _empreinte = empreinte ?? empreinteSha256,
       _horloge = horloge ?? DateTime.now;

  /// La lecture des fichiers du site sous `flutter test`, ou il n'y a ni
  /// navigateur ni serveur : `test/flutter_test_config.dart` y pose les
  /// fichiers de `web/livres/`, lus une fois avant les tests.
  @visibleForTesting
  static LectureWeb? lectureWebDesTests;

  /// Le chargeur de la plateforme : Cache Storage dans le navigateur.
  factory ChargeurLivres.dePlateforme() =>
      ChargeurLivres(depot: plateforme.depotLivresDeLaPlateforme());

  final DepotLivres _depot;
  final LectureAsset _lireAsset;
  final Telechargement? _telechargerInjecte;
  final LectureWeb? _lireWebInjecte;
  final CalculEmpreinte _empreinte;
  final DateTime Function() _horloge;

  /// La place au-dela de laquelle les moins utilisees sont retirees.
  final int limiteOctets;

  /// Vrai quand les fichiers de l'application sont deja sur l'appareil
  /// (application installee) : ils sont lus tels quels, jamais recopies.
  final bool fichiersAppLocaux;

  final Map<String, Future<Uint8List>> _enVol = <String, Future<Uint8List>>{};

  final Map<String, ValueNotifier<int>> _progresParCle =
      <String, ValueNotifier<int>>{};

  int _epoque = 0;

  /// CHARGEMENT-CODE-1 (revue adverse finale, 04/12, point 2) : le signal
  /// « le telechargement de CETTE ressource avance », par cle de version
  /// ([RessourceLivre.cle]). Il change a chaque reponse ou morceau recu pour
  /// cette ressource seulement : le prechargement du livre, les polices ou les
  /// pages voisines ne le touchent pas. Un ecran qui attend une page ecoute
  /// les ressources de cette page, et dit « pas arrivee » apres
  /// [AppDelais.requeteMax] **sans aucun octet recu pour elle**.
  ValueListenable<int> progresDe(String cle) =>
      _progresParCle.putIfAbsent(cle, () => ValueNotifier<int>(0));

  /// L'epoque des lectures : elle change a chaque [relancer]. Une lecture en
  /// vol d'une epoque passee n'est plus partagee (voir `LecteurLivre`).
  int get epoque => _epoque;

  /// « Reessayer » : abandonne toutes les lectures en vol, pour que la
  /// prochaine demande envoie une **nouvelle** requete au lieu de se
  /// raccrocher a celle qui est bloquee. L'ancienne requete finit seule (son
  /// propre delai) sans rien retirer de la nouvelle.
  void relancer() {
    _epoque++;
    _enVol.clear();
  }

  void _signaler(String cle) {
    final ValueNotifier<int>? progres = _progresParCle[cle];
    if (progres != null) progres.value++;
  }

  /// Les octets de [ressource]. Leve [EchecLivre].
  Future<Uint8List> obtenir(RessourceLivre ressource) {
    final Future<Uint8List>? enVol = _enVol[ressource.cle];
    if (enVol != null) return enVol;
    late final Future<Uint8List> futur;
    futur = _obtenir(ressource).whenComplete(() {
      // Un bloc, pas une fleche. Ne retire que sa propre entree : apres
      // `relancer`, la cle porte la nouvelle lecture.
      if (identical(_enVol[ressource.cle], futur)) {
        _enVol.remove(ressource.cle);
      }
    });
    return _enVol[ressource.cle] = futur;
  }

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
        SourceWeb(:final String chemin) => await _lireWeb(r, chemin),
        SourceAdresse(:final Future<Uri> Function() resoudre) =>
          await _telecharger(r, await resoudre()),
      };
    } on Object catch (erreur) {
      throw EchecLivre(
        motifEchecDe(erreur),
        '${r.id} : $erreur',
        statut: erreur is RefusServeurLivre ? erreur.statut : null,
      );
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

  Future<Uint8List> _lireWeb(RessourceLivre r, String chemin) {
    final LectureWeb? injectee = _lireWebInjecte;
    return injectee != null
        ? injectee(chemin)
        : _lireWebParDefaut(chemin, surOctets: () => _signaler(r.cle));
  }

  Future<Uint8List> _telecharger(RessourceLivre r, Uri adresse) {
    final Telechargement? injecte = _telechargerInjecte;
    return injecte != null
        ? injecte(adresse)
        : _telechargerParDefaut(adresse, surOctets: () => _signaler(r.cle));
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

  /// Telecharge [adresse].
  ///
  /// CHARGEMENT-CODE-1 (revue du pilote, 04/12) : une requete bloquee gardait
  /// sa place dans `_enVol`, et « Reessayer » s'y raccrochait sans rien
  /// relancer. Le delai [AppDelais.requeteMax] vaut **sans nouvelle** : pour
  /// la reponse, puis entre deux morceaux recus. Un telechargement lent qui
  /// avance n'est jamais coupe ; une requete muette echoue en
  /// `TimeoutException`, rangee « inconnue » (on ne sait pas si c'est le
  /// reseau ou le serveur).
  ///
  /// [surOctets] est appele a la reponse puis a chaque morceau recu.
  Future<Uint8List> _telechargerParDefaut(
    Uri adresse, {
    VoidCallback? surOctets,
  }) async {
    final http.Client client = http.Client();
    try {
      final http.StreamedResponse r = await client
          .send(http.Request('GET', adresse))
          .timeout(AppDelais.requeteMax);
      if (r.statusCode != 200) {
        // Une reponse est arrivee : le reseau a marche, le serveur a refuse.
        throw RefusServeurLivre(r.statusCode, adresse);
      }
      surOctets?.call();
      final BytesBuilder octets = BytesBuilder(copy: false);
      final StreamIterator<List<int>> morceaux = StreamIterator<List<int>>(
        r.stream,
      );
      try {
        while (await morceaux.moveNext().timeout(AppDelais.requeteMax)) {
          octets.add(morceaux.current);
          surOctets?.call();
        }
      } on Object {
        // Delai ou erreur : on lache le flux, sans attendre sa fermeture
        // (un flux muet ne la donnerait jamais). Fini normalement, il n'y a
        // rien a lacher.
        unawaited(morceaux.cancel());
        rethrow;
      }
      return octets.takeBytes();
    } finally {
      client.close();
    }
  }

  Future<Uint8List> _lireWebParDefaut(
    String chemin, {
    VoidCallback? surOctets,
  }) {
    final Uri? adresse = plateforme.adresseFichierWeb(chemin);
    if (adresse == null) {
      throw StateError('aucune adresse pour $chemin hors du site');
    }
    return _telechargerParDefaut(adresse, surOctets: surOctets);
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
