// Le carnet : ce que l'application sait de la lecture de chacun, la meme chose
// pour les livres, le Coran, la carte « Reprendre » et les couvertures.
//
// Tout s'ecrit d'abord sur l'appareil, puis sur le compte, qui dit toujours avant
// ce qu'il garde : une page lue ailleurs ne s'efface pas sans avoir ete vue. La
// lecture la plus recente gagne. Sans reseau, une place attend ici et part a la
// prochaine occasion. Regarder n'ecrit rien : seul un document ouvert
// ([LectureOuverte]) garde une place, et c'est lui qui dit quand.

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../foyer/selection_eleve.dart' show selectionEleveProvider;
import '../livres_classe/livre_classe.dart' show LivreClasse;
import '../observabilite/journal_dev.dart';
import '../preferences/preferences_locales.dart' show StockagePreferences;
import '../preferences/stockage_lecture.dart';
import '../session/session_controleur.dart';
import '../session/session_state.dart';
import '../theme/app_delais.dart';
import 'ma_lecture.dart';

/// Ce que l'application sait de la lecture du compte connecte, et de celle des
/// enfants d'un parent.
@immutable
class CarnetLecture {
  /// Cree un carnet.
  const CarnetLecture({
    this.moi = const LectureDe(),
    this.enfants = const <LectureDe>[],
    this.bibliotheque,
  });

  /// La personne connectee.
  final LectureDe moi;

  /// Les enfants avec qui un parent peut lire, dans l'ordre du serveur.
  final List<LectureDe> enfants;

  /// La grille ou la liste (`AffichagePlanche.name`), ou `null`.
  final String? bibliotheque;

  /// La lecture de [lecteur] ; `null` : la personne connectee.
  LectureDe de(String? lecteur) => lecteur == null
      ? moi
      : enfants.where((LectureDe e) => e.id == lecteur).firstOrNull ??
            LectureDe(id: lecteur);

  /// Vrai quand le compte dit que cette personne peut lire pour [lecteur].
  bool nomme(String? lecteur) =>
      lecteur == null || enfants.any((LectureDe e) => e.id == lecteur);

  /// Une copie modifiee.
  CarnetLecture avec({
    LectureDe? moi,
    List<LectureDe>? enfants,
    String? bibliotheque,
  }) => CarnetLecture(
    moi: moi ?? this.moi,
    enfants: enfants ?? this.enfants,
    bibliotheque: bibliotheque ?? this.bibliotheque,
  );

  CarnetLecture _poser(LectureDe lecture) => lecture.id == null
      ? avec(moi: lecture)
      : avec(
          enfants: <LectureDe>[
            for (final LectureDe e in enfants)
              if (e.id == lecture.id) lecture else e,
            if (!enfants.any((LectureDe e) => e.id == lecture.id)) lecture,
          ],
        );
}

/// Le compte connecte, ou `null` : une session illisible n'en a pas.
final Provider<String?> _compteProvider = Provider<String?>((Ref ref) {
  try {
    return ref.watch(sessionProvider.select((SessionState s) => s.profileId));
  } on Object {
    return null;
  }
});

/// La date d'une place retenue sur un appareil avant que les dates existent
/// (24/12/2026) : assez ancienne pour qu'une lecture faite depuis, ailleurs,
/// l'emporte. D'une place qui porte exactement cette date, on ne dit jamais « il
/// y a 3 jours ».
final DateTime placeSansDate = DateTime.utc(2026, 12, 24);

/// Porte le carnet, le garde sur l'appareil et l'echange avec le compte.
class ControleurCarnet extends Notifier<CarnetLecture> {
  String? _compte;

  /// Change a chaque compte : une reponse d'avant ne touche plus rien.
  int _tour = 0;

  /// Ce que l'appareil garde d'un enfant que le compte n'a pas encore nomme, par
  /// empreinte. Ni son nom ni son identifiant ne vont sur le disque d'un
  /// appareil partage (`SelectionEleveControleur`).
  final Map<String, LectureDe> _sansNom = <String, LectureDe>{};

  bool _bibliothequeAEnvoyer = false;

  /// La derniere place partie d'ici, par personne et par document : que le compte
  /// la rende ne dit rien de neuf, meme si sa reponse s'etait perdue.
  final Map<(String?, String), PlaceLecture> _parties =
      <(String?, String), PlaceLecture>{};

  /// Les documents ouverts, et ceux qui se sont fermes sur une page qu'on ne
  /// peut pas encore ecrire.
  final List<LectureOuverte> _ouvertes = <LectureOuverte>[];

  /// Le rang du dernier echange commence avec le compte.
  int _rang = 0;
  bool _aRefaire = false;
  Future<void>? _echanges;
  Timer? _envoi;

  /// Fini quand l'appareil a dit ce qu'il garde.
  Completer<void> _appareil = Completer<void>();
  bool _aGarder = false;

  @override
  CarnetLecture build() {
    _compte = ref.watch(_compteProvider);
    final int tour = ++_tour;
    _sansNom.clear();
    _parties.clear();
    _bibliothequeAEnvoyer = _aRefaire = _aGarder = false;
    _echanges = null;
    final Completer<void> appareil = _appareil = Completer<void>();
    ref.onDispose(() {
      _envoi?.cancel();
      // Un livre qui attendait n'attend pas un compte parti.
      if (!appareil.isCompleted) appareil.complete();
      for (final LectureOuverte l in _ouvertes) {
        l._finir();
      }
      _ouvertes.clear();
    });
    unawaited(Future<void>.microtask(() => _ouvrir(tour)));
    return const CarnetLecture();
  }

  /// Fini quand l'appareil a dit ce qu'il garde.
  Future<void> get surAppareil => _appareil.future;

  bool _vaut(int tour) =>
      ref.mounted && tour == _tour && ref.read(_compteProvider) == _compte;

  bool _nomme(String? enfant) => state.nomme(enfant);

  /// Un document s'ouvre, pour la personne qu'on a choisie
  /// ([choixDuLecteurProvider]) ; le compte se relit. Les regles :
  /// [LectureOuverte].
  ///
  /// [asseoir] : on en sait plus, et rien n'est tourne ; l'ecran va ou en est la
  /// personne. [proposer] : il reste a sa page, et celle-ci a ete lue ailleurs.
  LectureOuverte ouvrir(
    String ressource, {
    void Function()? asseoir,
    void Function(PlaceLecture place)? proposer,
  }) {
    final LectureOuverte lecture = LectureOuverte._(
      this,
      ressource,
      enfant: ref.read(choixDuLecteurProvider),
      asseoir: asseoir,
      proposer: proposer,
    );
    // Rouvert avant que la derniere page tournee ait pu s'ecrire : c'est la qu'on
    // en est.
    for (final LectureOuverte avant in _ouvertes.toList()) {
      if (!avant._fermee || !avant._memeQue(lecture)) continue;
      lecture
        .._retenue = avant._retenue
        .._sansVoir = avant._sansVoir
        .._mode = avant._mode;
      _ouvertes.remove(avant);
    }
    _ouvertes.add(lecture);
    lecture._relire();
    return lecture;
  }

  /// Relit le compte : a l'ouverture de la Bibliotheque et de chaque document.
  /// Fini quand un echange parti apres cet appel a repondu, ou echoue. Rien ne
  /// s'ecrit, sinon une lecture deja faite qui n'avait pas pu partir. Un ecran
  /// l'appelle en se construisant ou en partant : rien ne change avant qu'il ait
  /// fini.
  Future<void> relire() {
    _aRefaire = true;
    return _echanges ??= _echanger(_tour);
  }

  /// La personne vient de lire a cet endroit : sa place est sur l'appareil tout
  /// de suite, sur le compte apres [AppDelais.envoiDeLaPlace] sans autre page.
  /// [lecteur] : l'enfant avec qui un parent lit. [sansVoir] : elle n'avait pas vu
  /// ce que le compte garde ; il se montre d'abord. Un ecran ne l'appelle pas :
  /// [LectureOuverte.garder] sait quand une page peut s'ecrire.
  @visibleForTesting
  void noter(PlaceLecture place, {String? lecteur, bool sansVoir = false}) {
    final LectureDe lecture = state.de(lecteur);
    final PlaceLecture? avant = lecture.places[place.ressource];
    final DateTime lue = place.le.toUtc();
    final PlaceLecture? compte = avant?.duCompte;
    final PlaceLecture neuve = place
        .avec(
          // Sur un appareil dont l'horloge retarde, cette lecture reste la plus
          // recente.
          le: avant == null || lue.isAfter(avant.le)
              ? lue
              : avant.le.add(const Duration(microseconds: 1000)),
          avecUnParent: lecteur != null,
        )
        .enAttente(vue: sansVoir ? avant?.vue : compte, compte: compte);
    state = state._poser(
      lecture.avec(
        places: <String, PlaceLecture>{
          ...lecture.places,
          neuve.ressource: neuve,
        },
      ),
    );
    _garder();
    _planifier();
  }

  void _planifier() {
    _envoi?.cancel();
    _envoi = Timer(AppDelais.envoiDeLaPlace, () => unawaited(relire()));
  }

  /// Ce qui attend part tout de suite.
  void envoyer() {
    if (!(_envoi?.isActive ?? false)) return;
    _envoi?.cancel();
    unawaited(relire());
  }

  /// Garde l'affichage choisi dans les livres.
  void choisirMode(String mode, {String? lecteur}) {
    final LectureDe lecture = state.de(lecteur);
    if (lecture.mode == mode) return;
    state = state._poser(lecture.avec(mode: mode, modeAEnvoyer: true));
    _garder();
    unawaited(relire());
  }

  /// Garde la grille ou la liste, choisie par la personne connectee.
  void choisirBibliotheque(String affichage) {
    if (state.bibliotheque == affichage) return;
    _bibliothequeAEnvoyer = true;
    state = state.avec(bibliotheque: affichage);
    _garder();
    unawaited(relire());
  }

  // Sur l'appareil ------------------------------------------------------------

  StockagePreferences? get _stockage {
    try {
      return ref.read(stockageMushafProvider);
    } on Object {
      return null;
    }
  }

  String get _cle => 'lecture.carnet.$_compte';

  /// Ce qui designe un enfant sur l'appareil, sans le nommer.
  String _empreinte(String enfant) => sha256
      .convert(utf8.encode('$_compte|$enfant'))
      .toString()
      .substring(0, 16);

  /// La lecture de [lecteur], meme quand le compte n'a pas encore nomme cet
  /// enfant : ce que l'appareil garde de lui.
  LectureDe _lectureDe(String? lecteur) =>
      (state.nomme(lecteur) ? null : _sansNom[_empreinte(lecteur!)])?.avec(
        id: lecteur,
      ) ??
      state.de(lecteur);

  Future<void> _ouvrir(int tour) async {
    if (_compte != null) {
      try {
        final String? garde = await _stockage?.lire(_cle);
        final LectureDe? avant = garde == null ? await _avantLeCarnet() : null;
        if (!_vaut(tour)) return;
        if (garde != null) _relireGarde(garde);
        if (avant != null) {
          // Une page tournee pendant la lecture est plus recente : elle reste.
          state = state.avec(
            moi: state.moi.avec(
              places: <String, PlaceLecture>{
                ...avant.places,
                ...state.moi.places,
              },
              mode: state.moi.mode ?? avant.mode,
              modeAEnvoyer: state.moi.modeAEnvoyer || avant.modeAEnvoyer,
            ),
          );
        }
      } on Object catch (erreur) {
        journalDev('carnet de lecture illisible : $erreur');
      }
    }
    if (!_vaut(tour)) return;
    if (!_appareil.isCompleted) _appareil.complete();
    if (_aGarder) _garder();
    await relire();
  }

  void _relireGarde(String garde) {
    final Object? j = jsonDecode(garde);
    if (j is! Map) return;
    LectureDe lire(Object? brut) => brut is Map
        ? LectureDe(
            places: LectureDe.enPlaces(brut['places']),
            mode: brut['mode'] as String?,
            modeAEnvoyer: brut['mode_a_envoyer'] == true,
            age: brut['age'] as String?,
            femme: brut['femme'] as bool?,
          )
        : const LectureDe();
    final LectureDe moi = lire(j['moi']);
    if (j['enfants'] case final Map<dynamic, dynamic> enfants) {
      for (final MapEntry<dynamic, dynamic> e in enfants.entries) {
        _sansNom['${e.key}'] = lire(e.value);
      }
    }
    _bibliothequeAEnvoyer |= j['bibliotheque_a_envoyer'] == true;
    state = state.avec(
      moi: moi.avec(
        places: <String, PlaceLecture>{...moi.places, ...state.moi.places},
        mode: state.moi.mode,
        modeAEnvoyer: state.moi.modeAEnvoyer ? true : null,
      ),
      bibliotheque: state.bibliotheque ?? j['bibliotheque'] as String?,
    );
  }

  /// Les places et l'affichage d'avant le carnet, gardes par livre sur
  /// l'appareil jusqu'au 24/12/2026.
  Future<LectureDe?> _avantLeCarnet() async {
    final StockagePreferences? stockage = _stockage;
    if (stockage == null) return null;
    final Map<String, PlaceLecture> places = <String, PlaceLecture>{};
    for (final LivreClasse l in LivreClasse.values) {
      final String? place = await stockage.lire(
        'livresClasse.place.${l.name}.$_compte',
      );
      if (place == null || place.isEmpty) continue;
      places[l.ressourceId] = PlaceLecture(
        ressource: l.ressourceId,
        le: placeSansDate,
        endroit: place,
        aEnvoyer: true,
      );
    }
    final String? mode = await stockage.lire('livresClasse.reglage.$_compte');
    return places.isEmpty && mode == null
        ? null
        : LectureDe(places: places, mode: mode, modeAEnvoyer: mode != null);
  }

  void _garder() {
    // Ce qu'il garde se lit d'abord : ecrire maintenant l'effacerait.
    _aGarder = !_appareil.isCompleted;
    final StockagePreferences? stockage = _stockage;
    if (_aGarder || stockage == null || _compte == null) return;
    Map<String, Object?> garde(LectureDe l) => <String, Object?>{
      'places': <Map<String, Object?>>[
        for (final PlaceLecture p in l.places.values) p.enGarde(),
      ],
      'mode': ?l.mode,
      if (l.modeAEnvoyer) 'mode_a_envoyer': true,
      'age': ?l.age,
      'femme': ?l.femme,
    };
    final String carnet = jsonEncode(<String, Object?>{
      'moi': garde(state.moi),
      'enfants': <String, Object?>{
        for (final MapEntry<String, LectureDe> e in _sansNom.entries)
          e.key: garde(e.value),
        for (final LectureDe e in state.enfants) _empreinte(e.id!): garde(e),
      },
      'bibliotheque': ?state.bibliotheque,
      if (_bibliothequeAEnvoyer) 'bibliotheque_a_envoyer': true,
    });
    unawaited(
      stockage.ecrire(_cle, carnet).onError<Object>((Object e, StackTrace _) {
        // La lecture continue ; la place reste en memoire, et part au compte.
        journalDev('carnet de lecture non garde : $e');
      }),
    );
  }

  // Avec le compte ------------------------------------------------------------

  /// Recoit ce que le compte garde et envoie ce qui attend, aussi souvent qu'on
  /// l'a demande, un echange a la fois.
  Future<void> _echanger(int tour) async {
    await _appareil.future;
    while (_aRefaire && _vaut(tour)) {
      _aRefaire = false;
      await _unEchange(tour, ++_rang);
    }
    if (tour == _tour) _echanges = null;
  }

  /// Le compte dit d'abord ce qu'il garde ; ce qui attend ne part qu'apres, et
  /// jamais une page qui effacerait celle lue ailleurs ([PlaceLecture.ailleurs]).
  /// Un echec ne perd rien et ne dit rien : la lecture n'est jamais coupee.
  Future<void> _unEchange(int tour, int rang) async {
    _envoi?.cancel();
    if (_compte == null) return _recevoir(rang, null, const _Envoi.rien(null));
    if (!await _demander(tour, rang, const _Envoi.rien(null))) {
      if (!_vaut(tour)) return;
      for (final LectureOuverte l in _ouvertes.toList()) {
        l._renoncer(rang);
      }
      return;
    }
    for (final String? lecteur in <String?>[
      null,
      for (final LectureDe e in state.enfants) e.id,
    ]) {
      final _Envoi envoi = _Envoi.de(
        state.de(lecteur),
        bibliotheque: lecteur == null && _bibliothequeAEnvoyer
            ? state.bibliotheque
            : null,
      );
      if (envoi.vide) continue;
      await _demander(tour, rang, envoi);
      if (!_vaut(tour)) return;
    }
  }

  /// Envoie [envoi] et garde la reponse. Faux quand le compte n'a pas repondu, ou
  /// que ce n'est pas lui.
  Future<bool> _demander(int tour, int rang, _Envoi envoi) async {
    final ReponseLecture? rendu;
    for (final PlaceLecture p in envoi.places) {
      _parties[(envoi.lecteur, p.ressource)] = p;
    }
    try {
      rendu = await ref
          .read(portMaLectureProvider)
          .echanger(
            places: envoi.places,
            mode: envoi.mode,
            bibliotheque: envoi.bibliotheque,
            lecteur: envoi.lecteur,
          );
      if (rendu?.lecture.id case final String id
          when id != (envoi.lecteur ?? _compte)) {
        throw StateError("la lecture d'un autre");
      }
    } on Object catch (erreur) {
      journalDev('lecture non echangee avec le compte : $erreur');
      return false;
    }
    if (!_vaut(tour)) return false;
    if (envoi.bibliotheque != null &&
        state.bibliotheque == envoi.bibliotheque) {
      _bibliothequeAEnvoyer = false;
    }
    _recevoir(rang, rendu, envoi);
    return rendu != null;
  }

  /// Garde la reponse a l'echange [rang], et la dit a chaque document ouvert ;
  /// `null` : aucun compte n'est branche.
  void _recevoir(int rang, ReponseLecture? rendu, _Envoi envoi) {
    // Ce que chacun savait, juste avant.
    final Map<LectureOuverte, PlaceLecture?> avant =
        <LectureOuverte, PlaceLecture?>{
          for (final LectureOuverte l in _ouvertes) l: l._sue,
        };
    if (rendu != null) {
      state = _reuni(rendu, envoi);
      _garder();
    }
    for (final MapEntry<LectureOuverte, PlaceLecture?> l in avant.entries) {
      l.key._apprendre(rang, l.value);
    }
  }

  CarnetLecture _reuni(ReponseLecture rendu, _Envoi envoi) {
    final CarnetLecture suite = state._poser(
      _reunir(state.de(envoi.lecteur), rendu.lecture, envoi),
    );
    final List<LectureDe>? enfants = rendu.enfants;
    if (enfants == null) return suite;
    return suite.avec(
      // Un enfant qui n'est plus au foyer quitte la rangee.
      enfants: <LectureDe>[
        for (final LectureDe e in enfants)
          _reunir(
            suite.enfants.where((LectureDe x) => x.id == e.id).firstOrNull ??
                _sansNom.remove(_empreinte(e.id!)) ??
                const LectureDe(),
            e,
            _Envoi.rien(e.id),
          ),
      ],
      bibliotheque: _bibliothequeAEnvoyer ? null : rendu.bibliotheque,
    );
  }

  /// Ce que le compte garde, avec ce qui n'est pas encore parti d'ici.
  LectureDe _reunir(LectureDe ici, LectureDe compte, _Envoi envoi) {
    final bool modeAttend = ici.modeAEnvoyer && ici.mode != envoi.mode;
    return LectureDe(
      id: envoi.lecteur,
      prenom: compte.prenom,
      places: <String, PlaceLecture>{
        // Une place que le compte n'a pas rendue n'est pas arrivee : il n'a pas
        // voulu de ce document, aujourd'hui. Elle reste ici, et attend.
        for (final PlaceLecture p in ici.places.values)
          if (p.aEnvoyer) p.ressource: p,
        for (final PlaceLecture p in compte.places.values)
          p.ressource: _laPlusRecente(ici.places[p.ressource], p, envoi),
      },
      mode: modeAttend ? ici.mode : compte.mode,
      modeAEnvoyer: modeAttend,
      age: compte.age,
      femme: compte.femme,
    );
  }

  /// De la place d'ici et de celle du compte, la lecture la plus recente. Celle
  /// d'ici est arrivee quand il rend le meme endroit ; sinon elle attend encore.
  PlaceLecture _laPlusRecente(
    PlaceLecture? ici,
    PlaceLecture compte,
    _Envoi envoi,
  ) {
    if (ici == null) return compte;
    final bool meme = ici.memeEndroitQue(compte);
    final bool arrivee = meme && envoi.porte(ici);
    if (ici.aEnvoyer && !arrivee && ici.le.isAfter(compte.le)) {
      final PlaceLecture? partie = _parties[(envoi.lecteur, compte.ressource)];
      final bool dIci = partie?.memeEndroitQue(compte) ?? false;
      return ici.enAttente(vue: dIci ? compte : ici.vue, compte: compte);
    }
    // On en sait parfois plus que lui : la page du Coran d'un adulte.
    return meme ? compte.avec(page: ici.page, zoom: ici.zoom) : compte;
  }
}

/// Un document ouvert, un livre ou le Coran, sous les yeux d'une personne : ce
/// qui s'ecrit de sa lecture, et quand. Quatre regles, posees ici et nulle part
/// ailleurs (pilote, 25/12/2026, apres quatre relectures qui trouvaient encore une
/// place perdue) :
///
/// 1. **Ouvrir n'ecrit rien.** Une place s'ecrit quand la personne a tourne ou
///    choisi une page ([tourner]) et s'y est arretee ([garder]). Regarder,
///    fermer, changer la taille, revenir a l'application : non.
/// 2. **Le compte parle d'abord.** Il est relu a chaque ouverture, et avant chaque
///    envoi. La page tournee est sur l'appareil tout de suite ; sans reponse, elle
///    y attend.
/// 3. **Une page lue ailleurs ne s'efface pas sans avoir ete vue.** Rien n'est
///    tourne : on y va. Sinon elle se propose, et la page d'ici reste ici ; rien ne
///    part avant qu'une page soit tournee apres cela.
/// 4. **Tout reste a la personne de l'ouverture** : au compte connecte alors, et a
///    l'enfant que son parent avait choisi. Tant que le compte ne l'a pas nomme,
///    rien ne s'ecrit, ni pour lui ni pour son parent.
class LectureOuverte {
  LectureOuverte._(
    this._carnet,
    this.ressource, {
    required this._enfant,
    required this._asseoir,
    required this._proposer,
  }) : _tour = _carnet._tour;

  final ControleurCarnet _carnet;
  final int _tour;
  final void Function()? _asseoir;
  final void Function(PlaceLecture place)? _proposer;

  /// Le document (`library_resource.id`).
  final String ressource;

  /// L'enfant que le parent a choisi, ou `null` : la personne connectee.
  String? _enfant;

  /// Le rang du premier echange qui repond a cette ouverture ; `null` : le
  /// compte a repondu, ou on ne l'attend plus.
  int? _attendu;
  final Completer<void> _reponse = Completer<void>();

  /// Vrai quand une page a ete tournee depuis l'ouverture : l'ecran ne bouge plus
  /// de lui-meme.
  bool _tournee = false;

  /// Vrai quand la page sous ses yeux est a garder : elle l'a tournee, en lisant
  /// pour la personne de l'ouverture.
  bool _compte = false;

  /// Vrai quand elle l'est deja.
  bool _gardee = false;

  /// Vrai quand elle l'a tournee sans avoir vu ce qui a ete lu ailleurs.
  bool _sansVoir = false;

  /// Quand a ete lue ailleurs la derniere page qu'on lui a montree.
  DateTime? _montree;
  bool _fermee = false;

  /// La page lue avec un enfant que le compte n'a pas encore nomme, et
  /// l'affichage choisi : a ecrire des qu'il l'a fait.
  PlaceLecture? _retenue;
  String? _mode;

  bool get _vit => _carnet._vaut(_tour);
  bool get _nomme => _carnet._nomme(_enfant);

  /// L'enfant avec qui un parent lit ; `null` : la personne connectee.
  String? get enfant => _enfant;

  /// La lecture de la personne, telle qu'on la sait maintenant.
  LectureDe get lecture =>
      _vit ? _carnet._lectureDe(_enfant) : const LectureDe();

  /// Ou elle en est dans ce document, ou `null` : la derniere page tournee, meme
  /// si elle n'a pas encore pu s'ecrire.
  PlaceLecture? get place => _retenue ?? _sue;

  /// Ce que le carnet en sait.
  PlaceLecture? get _sue => lecture.places[ressource];

  bool _memeQue(LectureOuverte autre) =>
      autre.ressource == ressource && autre._enfant == _enfant;

  /// Fini quand l'appareil a dit ce qu'il garde.
  Future<void> get surAppareil => _carnet.surAppareil;

  /// Fini quand on en sait assez pour ouvrir : le compte a repondu, ou l'attente
  /// a dure ce qu'elle peut. Courte quand l'appareil sait deja ou l'on en est.
  Future<void> get prete async {
    await surAppareil;
    if (!_vit || _attendu == null) return;
    await _reponse.future.timeout(
      place == null ? AppDelais.placeDuCompte : AppDelais.placeDejaSue,
      onTimeout: () {},
    );
  }

  /// L'ecran vient de lui montrer [place], que l'appareil savait deja du compte.
  void montree(PlaceLecture place) {
    if (!place.aEnvoyer) _montree = place.le;
  }

  /// La personne vient de tourner, ou de choisir, une page. [sansVoir] : l'ecran
  /// n'a pas encore pu lui montrer ou elle en etait.
  void tourner({bool sansVoir = false}) {
    _tournee = _compte = true;
    _gardee = false;
    // Le carnet connait peut-etre deja une page lue ailleurs ; pas elle.
    final PlaceLecture? la = _sue?.ailleurs;
    _sansVoir = sansVoir || la != null && la.le != _montree;
  }

  /// Elle s'est arretee a [place]. Faux quand rien n'est tourne : rien ne se
  /// garde.
  bool garder(PlaceLecture place) {
    if (!_compte || !_vit) return false;
    _retenue = place;
    _gardee = true;
    _ecrire();
    // Le compte ne repondait pas : on lui redemande qui est cet enfant.
    if (_retenue != null && _attendu == null) _carnet._planifier();
    return true;
  }

  /// L'affichage choisi dans ce livre : il vaut la prochaine fois aussi.
  void choisirMode(String mode) {
    if (!_vit) return;
    _mode = mode;
    _ecrire();
  }

  /// Elle le quitte des yeux : ce qui attend part.
  void envoyer() {
    if (_vit) _carnet.envoyer();
  }

  /// Elle retrouve le document : c'est une nouvelle ouverture. La page tournee
  /// juste avant de partir compte toujours.
  void rouvrir() {
    if (!_vit || _fermee) return;
    _tournee = false;
    _relire();
  }

  /// Le document se ferme sur [derniere], la page ou l'on s'arrete. L'ecran
  /// l'appelle en partant : rien ne change avant qu'il ait fini.
  void fermer([PlaceLecture? derniere]) {
    _fermee = true;
    scheduleMicrotask(() {
      if (derniere != null) garder(derniere);
      envoyer();
      _oublier();
    });
  }

  void _relire() {
    _attendu = _carnet._rang + 1;
    unawaited(_carnet.relire());
  }

  /// Le compte vient de repondre pendant l'echange [rang] ; [connue] : la place
  /// qu'on connaissait jusque-la.
  void _apprendre(int rang, PlaceLecture? connue) {
    final bool aller = _attendu != null && !_tournee;
    PlaceLecture? avant = connue;
    if (rang >= (_attendu ?? 0)) {
      _attendu = null;
      if (!_nomme) {
        // Il ne lit pas pour cet enfant : la personne lit pour elle-meme, et ce
        // qu'elle croyait lire avec lui n'est a personne.
        _enfant = _mode = null;
        avant = _retenue = null;
        _compte = false;
      }
    }
    // Une page lue ailleurs : plus recente que celle d'ici, ou celle d'ici attend
    // qu'on l'ait vue.
    final PlaceLecture? sue = _sue;
    final PlaceLecture? la = sue?.ailleurs ?? sue;
    final bool neuve =
        la != null &&
        la.le != _montree &&
        (!identical(la, sue) || la.luDepuis(avant));
    if (neuve) {
      _montree = la.le;
      _sansVoir = true;
      _compte = _compte && _tournee && !_gardee;
    }
    _ecrire();
    _finir();
    if (_fermee) return _oublier();
    if (aller) _asseoir?.call();
    // C'est peut-etre la qu'il vient d'aller.
    if (neuve && !(aller && identical(la, _sue))) _proposer?.call(la);
  }

  /// Le compte n'a pas repondu a l'echange [rang] : on ne l'attend plus.
  void _renoncer(int rang) {
    if (rang < (_attendu ?? 0)) return;
    _attendu = null;
    _finir();
    if (_fermee) _oublier();
  }

  /// Ecrit ce qui attend, quand on sait pour qui.
  void _ecrire() {
    if (!_nomme) return;
    if (_mode case final String mode) {
      _mode = null;
      _carnet.choisirMode(mode, lecteur: _enfant);
    }
    if (_retenue case final PlaceLecture place) {
      _retenue = null;
      _carnet.noter(place, lecteur: _enfant, sansVoir: _sansVoir);
    }
  }

  /// Ferme, et plus rien a ecrire : le carnet ne la suit plus.
  void _oublier() {
    if (_retenue == null && _mode == null) _carnet._ouvertes.remove(this);
  }

  void _finir() {
    if (!_reponse.isCompleted) _reponse.complete();
  }
}

/// Ce qui part au compte pour une personne ; [lecteur] nul : celle qui est
/// connectee.
@immutable
class _Envoi {
  /// Ce qui attend pour [l] ; une page qui en effacerait une autre reste.
  _Envoi.de(LectureDe l, {this.bibliotheque})
    : lecteur = l.id,
      places = l.places.values
          .where((PlaceLecture p) => p.aEnvoyer && p.ailleurs == null)
          .take(MaLectureSupabase.placesParEnvoi)
          .toList(),
      mode = l.modeAEnvoyer ? l.mode : null;

  /// Rien ne part pour [lecteur] : on demande ce que le compte garde.
  const _Envoi.rien(this.lecteur)
    : places = const <PlaceLecture>[],
      mode = null,
      bibliotheque = null;

  final String? lecteur;
  final List<PlaceLecture> places;
  final String? mode;
  final String? bibliotheque;

  bool get vide => places.isEmpty && mode == null && bibliotheque == null;

  /// Vrai quand [place] elle-meme est partie, pas une plus recente.
  bool porte(PlaceLecture place) =>
      places.any((PlaceLecture p) => identical(p, place));
}

/// Le carnet de lecture du compte connecte.
final NotifierProvider<ControleurCarnet, CarnetLecture> carnetLectureProvider =
    NotifierProvider<ControleurCarnet, CarnetLecture>(ControleurCarnet.new);

/// Vrai quand un parent a choisi « Moi » dans la Bibliotheque. Choisir un enfant
/// sur son accueil l'efface.
class ChoixMoi extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(selectionEleveProvider);
    return false;
  }

  /// « Moi ».
  void choisir() => state = true;
}

final NotifierProvider<ChoixMoi, bool> _choixMoiProvider =
    NotifierProvider<ChoixMoi, bool>(ChoixMoi.new);

/// L'enfant qu'un parent a choisi, sur son accueil ou ici, ou `null` : il lit
/// pour lui-meme. Jamais un enfant qu'il n'a pas choisi : sa place avancerait
/// sans qu'il l'ait voulu.
final Provider<String?> choixDuLecteurProvider = Provider<String?>((Ref ref) {
  final String? choisi = ref.watch(selectionEleveProvider);
  return ref.watch(_choixMoiProvider) ? null : choisi;
});

/// Avec qui la personne connectee lit : l'enfant choisi
/// ([choixDuLecteurProvider]), une fois que le compte l'a nomme, ou `null`.
final Provider<String?> lecteurProvider = Provider<String?>((Ref ref) {
  final String? choisi = ref.watch(choixDuLecteurProvider);
  return ref.watch(
        carnetLectureProvider.select((CarnetLecture c) => c.nomme(choisi)),
      )
      ? choisi
      : null;
});

/// La lecture de la personne choisie ([lecteurProvider]).
final Provider<LectureDe> lectureProvider = Provider<LectureDe>((Ref ref) {
  final String? lecteur = ref.watch(lecteurProvider);
  return ref.watch(
    carnetLectureProvider.select((CarnetLecture c) => c.de(lecteur)),
  );
});

/// Choisit avec qui on lit : un enfant, ou soi-meme (`null`).
void choisirLecteur(WidgetRef ref, String? enfant) {
  if (enfant == null) {
    ref.read(_choixMoiProvider.notifier).choisir();
  } else {
    ref.read(selectionEleveProvider.notifier).choisir(enfant);
    // Le meme enfant qu'avant « Moi » : le choix n'a pas change de valeur.
    ref.invalidate(_choixMoiProvider);
  }
}
