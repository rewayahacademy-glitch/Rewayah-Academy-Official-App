/// Joue un petit son servi par l'application (`web/supports/voix/`), un seul a la
/// fois : la voix de Bilal et de Khadija, le nom d'une lettre. Un jeu charge les
/// siens en s'ouvrant ([LecteurDuJeu.preparer]).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../magasin/version_magasin.dart';
import '../observabilite/journal_dev.dart';
import 'lecteur_du_jeu_appareil.dart'
    if (dart.library.js_interop) 'lecteur_du_jeu_web.dart';

/// Comment un son s'est termine.
enum FinDuSon {
  /// On l'a entendu jusqu'au bout.
  entendu,

  /// Une autre voix, ou un geste, l'a fait taire : il n'a rien d'absent.
  coupe,

  /// Il ne s'entend pas : pas de reseau, ou le son de l'appareil est ferme.
  absent,
}

/// Un lecteur de petits sons.
abstract interface class LecteurDuJeu {
  /// A appeler dans un toucher : un iPhone et un iPad n'ouvrent le son qu'apres
  /// un geste.
  void reveiller();

  /// Charge [sons] d'avance : avec un reseau lent, une phrase telechargee au
  /// dernier moment ne s'entendait pas. Un son qui manque se redemande quand il
  /// sert.
  Future<void> preparer(Iterable<Uri> sons);

  /// Joue [son] jusqu'au bout ; ce qui se disait se tait d'abord. Se termine
  /// toujours, meme si l'appareil ferme le son en plein milieu. [muet] : il dure
  /// autant, sans qu'on l'entende.
  Future<FinDuSon> jouer(Uri son, {bool muet = false});

  /// Ce qui se dit en ce moment ne s'entend plus, ou s'entend de nouveau.
  void assourdir({required bool muet});

  /// Se tait.
  void taire();

  /// Rend ce qu'il tient.
  void fermer();
}

/// Le lecteur de l'appareil ; un essai en met un faux.
final Provider<LecteurDuJeu Function()> lecteurDuJeuProvider =
    Provider<LecteurDuJeu Function()>((Ref _) => lecteurDeLAppareil);

/// L'adresse d'un son des jeux : le site ou l'on est ; hors du web, l'adresse
/// servie de l'application.
Uri adresseDuSon(String fichier) =>
    Uri.parse(kIsWeb ? Uri.base.origin : VersionMagasin.origine)
        .replace(path: '/supports/voix/$fichier');

/// Les sons des jeux deja telecharges, gardes tant que l'application est
/// ouverte : les memes servent a tous les jeux, et pesent moins de deux
/// megaoctets en tout.
class SonsCharges {
  SonsCharges._();

  static final Map<Uri, Future<Uint8List>> _sons = <Uri, Future<Uint8List>>{};

  /// Les octets de [son], telecharges une seule fois ; un echec se retente.
  static Future<Uint8List> lire(Uri son) => _sons[son] ??= _charger(son);

  static Future<Uint8List> _charger(Uri son) async {
    try {
      final http.Response r = await http
          .get(son)
          .timeout(const Duration(seconds: 6));
      if (r.statusCode != 200) throw StateError('${r.statusCode}');
      return r.bodyBytes;
    } on Object {
      unawaited(_sons.remove(son)?.then((_) {}, onError: (Object _) {}));
      rethrow;
    }
  }

  /// Charge [sons], trois a la fois : la salle garde son reseau.
  static Future<void> preparer(Iterable<Uri> sons) async {
    final Iterator<Uri> reste = sons.toSet().iterator;
    Future<void> file() async {
      while (reste.moveNext()) {
        try {
          await lire(reste.current);
        } on Object catch (e) {
          journalDev('son du jeu pas encore la : $e');
        }
      }
    }

    await Future.wait(<Future<void>>[file(), file(), file()]);
  }
}
