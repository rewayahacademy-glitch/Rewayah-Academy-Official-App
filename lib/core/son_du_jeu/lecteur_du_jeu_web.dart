import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../observabilite/journal_dev.dart';
import '../theme/app_mouvement.dart';
import 'lecteur_du_jeu.dart';

@JS('navigator.audioSession')
external _Session? get _session;

/// Ce que l'iPhone et l'iPad demandent de dire d'un son.
extension type _Session._(JSObject _) implements JSObject {
  external set type(String valeur);
}

@JS('AudioContext')
extension type _Contexte._(JSObject _) implements JSObject {
  external factory _Contexte();
  external String get state;
  external JSPromise<JSAny?> resume();
  external JSPromise<JSAny?> close();
  external JSPromise<_Tampon> decodeAudioData(JSArrayBuffer octets);
  external _Source createBufferSource();
  external JSObject get destination;
}

extension type _Tampon._(JSObject _) implements JSObject {
  external double get duration;
}

extension type _Source._(JSObject _) implements JSObject {
  external set buffer(_Tampon? tampon);
  external set onended(JSFunction? f);
  external void connect(JSObject cible);
  external void start();
  external void stop();
}

/// Dans un navigateur : un seul contexte de son, ouvert par un toucher. Une fois
/// ouvert, il joue sans nouveau geste, meme sur un iPad ; un element audio, lui,
/// en redemanderait un a chaque phrase.
LecteurDuJeu lecteurDeLAppareil() => _LecteurWeb();

/// Un seul par page, comme le demande le navigateur.
_Contexte? _contexte;

class _LecteurWeb implements LecteurDuJeu {
  final Map<Uri, _Tampon> _sons = <Uri, _Tampon>{};
  _Source? _source;
  Completer<FinDuSon>? _fin;
  int _tour = 0;

  @override
  void reveiller() {
    try {
      if (_contexte?.state == 'running') return;
      // iPhone : le son sort meme quand le bouton « silencieux » est mis, comme
      // une video.
      _session?.type = 'playback';
      // Un son que l'appareil a ferme pour de bon s'ouvre a neuf ; ce qui est
      // deja charge sert encore.
      if (_contexte?.state == 'closed') _contexte = null;
      final _Contexte c = _contexte ??= _Contexte();
      if (c.state != 'running') {
        unawaited(c.resume().toDart.then((_) {}, onError: (Object _) {}));
      }
    } on Object catch (e) {
      journalDev('son indisponible : $e');
    }
  }

  @override
  Future<FinDuSon> jouer(Uri son) async {
    taire();
    final int tour = _tour;
    try {
      reveiller();
      final _Contexte? c = _contexte;
      if (c == null) return FinDuSon.absent;
      final _Tampon t = _sons[son] ??= await _lire(c, son);
      // Un toucher vient peut-etre d'ouvrir le son : il met un instant.
      for (int i = 0; i < 40 && c.state != 'running' && tour == _tour; i++) {
        await Future<void>.delayed(AppMouvement.jeuOuvertureDuSon);
      }
      if (tour != _tour) return FinDuSon.coupe;
      if (c.state != 'running') return FinDuSon.absent;
      final Completer<FinDuSon> fin = _fin = Completer<FinDuSon>();
      final _Source s = _source = c.createBufferSource();
      s
        ..buffer = t
        ..connect(c.destination)
        ..onended = (() {
          if (!fin.isCompleted) fin.complete(FinDuSon.entendu);
        }).toJS
        ..start();
      // Un appel, une alarme ferment le son en plein milieu : sa fin n'arrive
      // alors jamais. On ne l'attend pas, et le jeu continue.
      final Duration duree = Duration(milliseconds: (t.duration * 1000).ceil());
      return await fin.future.timeout(
        duree + const Duration(seconds: 1),
        onTimeout: () {
          if (tour == _tour) taire();
          // « Ouvert », mais plus personne ne l'entend : le prochain toucher
          // l'ouvre a neuf.
          if (identical(_contexte, c) && c.state == 'running') {
            _contexte = null;
            unawaited(c.close().toDart.then((_) {}, onError: (Object _) {}));
          }
          return FinDuSon.absent;
        },
      );
    } on Object catch (e) {
      journalDev('son du jeu absent : $e');
      return tour == _tour ? FinDuSon.absent : FinDuSon.coupe;
    }
  }

  static Future<_Tampon> _lire(_Contexte c, Uri son) async {
    final http.Response r = await http
        .get(son)
        .timeout(const Duration(seconds: 6));
    if (r.statusCode != 200) throw StateError('${r.statusCode}');
    final Uint8List octets = Uint8List.fromList(r.bodyBytes);
    return c.decodeAudioData(octets.buffer.toJS).toDart;
  }

  @override
  void taire() {
    _tour++;
    final Completer<FinDuSon>? fin = _fin;
    _fin = null;
    if (fin != null && !fin.isCompleted) fin.complete(FinDuSon.coupe);
    try {
      _source?.stop();
    } on Object catch (_) {
      // Deja fini.
    }
    _source = null;
  }

  @override
  void fermer() {
    taire();
    _sons.clear();
  }
}
