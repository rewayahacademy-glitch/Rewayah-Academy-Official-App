import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import '../observabilite/journal_dev.dart';
import '../theme/app_mouvement.dart';
import 'lecteur_du_jeu.dart';
import 'session_son.dart';

@JS('AudioContext')
extension type _Contexte._(JSObject _) implements JSObject {
  external factory _Contexte();
  external String get state;
  external JSPromise<JSAny?> resume();
  external JSPromise<JSAny?> close();
  external JSPromise<_Tampon> decodeAudioData(JSArrayBuffer octets);
  external _Source createBufferSource();
  external _Volume createGain();
  external JSObject get destination;
}

extension type _Tampon._(JSObject _) implements JSObject {
  external double get duration;
}

extension type _Parametre._(JSObject _) implements JSObject {
  external set value(double v);
}

extension type _Volume._(JSObject _) implements JSObject {
  external _Parametre get gain;
  external void connect(JSObject cible);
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
  _Volume? _volume;
  bool _muet = false;
  Completer<FinDuSon>? _fin;
  int _tour = 0;

  @override
  void reveiller() {
    try {
      // iPhone : le son sort meme quand le bouton « silencieux » est mis, comme
      // une video ; jamais quand le micro sert.
      SessionSon.laSeule.jouer();
      if (_contexte?.state == 'running') return;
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
  Future<void> preparer(Iterable<Uri> sons) => SonsCharges.preparer(sons);

  @override
  void assourdir({required bool muet}) {
    _muet = muet;
    _volume?.gain.value = muet ? 0 : 1;
  }

  @override
  Future<FinDuSon> jouer(Uri son, {bool muet = false}) async {
    taire();
    _muet = muet;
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
      // Muet, il passe par un volume a zero : il dure autant que chez la classe.
      final _Volume v = _volume = c.createGain();
      v.gain.value = _muet ? 0 : 1;
      v.connect(c.destination);
      final _Source s = _source = c.createBufferSource();
      s
        ..buffer = t
        ..connect(v)
        ..onended = (() {
          if (!fin.isCompleted) fin.complete(FinDuSon.entendu);
        }).toJS
        ..start();
      // Un appel, une alarme ferment le son en plein milieu : sa fin n'arrive
      // alors jamais. On ne l'attend pas, et le jeu continue.
      return await fin.future.timeout(
        const Duration(seconds: 1) * (t.duration + 1),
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
    // Une copie : le navigateur vide ce qu'on lui donne a lire.
    final Uint8List octets = Uint8List.fromList(await SonsCharges.lire(son));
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
    _volume = null;
  }

  @override
  void fermer() {
    taire();
    _sons.clear();
    SessionSon.laSeule.rendre();
  }
}
