// Le carnet : ce que l'application sait de la lecture de chacun, la meme chose
// pour les livres, le Coran, la carte « Reprendre » et les couvertures.
//
// Tout s'ecrit d'abord sur l'appareil, puis sur le compte. La lecture la plus
// recente gagne. Sans reseau, une place attend ici et part a la prochaine
// occasion. Regarder n'ecrit rien : seul [ControleurCarnet.noter], appele par un
// lecteur ouvert, garde une place.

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
    this.sur = false,
  });

  /// La personne connectee.
  final LectureDe moi;

  /// Les enfants avec qui un parent peut lire, dans l'ordre du serveur.
  final List<LectureDe> enfants;

  /// La grille ou la liste (`AffichagePlanche.name`), ou `null`.
  final String? bibliotheque;

  /// Vrai quand on sait ce que le compte garde : il a repondu depuis
  /// l'ouverture, ou aucun compte n'est branche.
  final bool sur;

  /// La lecture de [lecteur] ; `null` : la personne connectee.
  LectureDe de(String? lecteur) => lecteur == null
      ? moi
      : enfants.where((LectureDe e) => e.id == lecteur).firstOrNull ??
            LectureDe(id: lecteur);

  /// Une copie modifiee.
  CarnetLecture avec({
    LectureDe? moi,
    List<LectureDe>? enfants,
    String? bibliotheque,
    bool? sur,
  }) => CarnetLecture(
    moi: moi ?? this.moi,
    enfants: enfants ?? this.enfants,
    bibliotheque: bibliotheque ?? this.bibliotheque,
    sur: sur ?? this.sur,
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
  bool _echange = false;
  bool _aRefaire = false;
  Timer? _envoi;
  Completer<void> _appareil = Completer<void>();
  Completer<void> _premiere = Completer<void>();

  @override
  CarnetLecture build() {
    _compte = ref.watch(_compteProvider);
    final int tour = ++_tour;
    _sansNom.clear();
    _bibliothequeAEnvoyer = _echange = _aRefaire = false;
    final Completer<void> appareil = _appareil = Completer<void>();
    final Completer<void> premiere = _premiere = Completer<void>();
    ref.onDispose(() {
      _envoi?.cancel();
      // Un livre qui attendait n'attend pas un compte parti.
      if (!appareil.isCompleted) appareil.complete();
      if (!premiere.isCompleted) premiere.complete();
    });
    unawaited(Future<void>.microtask(() => _ouvrir(tour)));
    return const CarnetLecture();
  }

  bool _vaut(int tour) => ref.mounted && tour == _tour;

  /// La lecture de [lecteur], quand on en sait assez pour ouvrir un livre : ce
  /// que l'appareil garde, et la reponse du compte, attendue
  /// [AppDelais.placeDuCompte] au plus.
  Future<LectureDe> pour(String? lecteur) async {
    await _appareil.future;
    if (!state.sur) {
      await _premiere.future.timeout(AppDelais.placeDuCompte, onTimeout: () {});
    }
    return state.de(lecteur);
  }

  /// Relit le compte : a l'ouverture de la Bibliotheque. Rien ne s'ecrit, sinon
  /// une lecture deja faite qui n'avait pas pu partir. Un ecran l'appelle en se
  /// construisant ou en partant : rien ne change avant qu'il ait fini.
  Future<void> relire() async {
    // Le carnet s'ouvre : il lit le compte de lui-meme.
    if (!_appareil.isCompleted) return _premiere.future;
    await _appareil.future;
    await _echanger(_tour);
  }

  /// La personne vient de lire a cet endroit : sa place est sur l'appareil tout
  /// de suite, sur le compte apres [AppDelais.envoiDeLaPlace] sans autre page.
  /// [lecteur] : l'enfant avec qui un parent lit.
  void noter(PlaceLecture place, {String? lecteur}) {
    final LectureDe lecture = state.de(lecteur);
    final DateTime? avant = lecture.places[place.ressource]?.le;
    final DateTime maintenant = DateTime.now().toUtc();
    final PlaceLecture neuve = place.avec(
      // Sur un appareil dont l'horloge retarde, cette lecture reste la plus
      // recente.
      le: avant == null || maintenant.isAfter(avant)
          ? maintenant
          : avant.add(const Duration(microseconds: 1000)),
      avecUnParent: lecteur != null,
      aEnvoyer: true,
    );
    state = state._poser(
      lecture.avec(
        places: <String, PlaceLecture>{
          ...lecture.places,
          neuve.ressource: neuve,
        },
      ),
    );
    _garder();
    _envoi?.cancel();
    _envoi = Timer(AppDelais.envoiDeLaPlace, () => unawaited(relire()));
  }

  /// L'application passe derriere : ce qui attend part.
  void envoyer() {
    if (!(_envoi?.isActive ?? false)) return;
    _envoi?.cancel();
    unawaited(relire());
  }

  /// Le livre se ferme : [derniere], la page ou l'on s'arrete, se garde, et ce
  /// qui attend part. L'ecran l'appelle en partant : rien ne change avant qu'il
  /// ait fini, et rien ne passe a un compte arrive entre-temps.
  void fermer(PlaceLecture? derniere, {String? lecteur}) {
    final int tour = _tour;
    scheduleMicrotask(() {
      if (!_vaut(tour) || ref.read(_compteProvider) != _compte) return;
      if (derniere != null) noter(derniere, lecteur: lecteur);
      envoyer();
    });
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
    await _echanger(tour);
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
    final StockagePreferences? stockage = _stockage;
    if (stockage == null || _compte == null) return;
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

  /// Envoie ce qui attend et recoit ce que le compte garde. Un echec ne perd
  /// rien et ne dit rien : la lecture n'est jamais coupee.
  Future<void> _echanger(int tour) async {
    if (!_vaut(tour)) return;
    if (_compte == null) {
      _savoir();
      return;
    }
    if (_echange) {
      _aRefaire = true;
      return;
    }
    _echange = true;
    _envoi?.cancel();
    try {
      final PortMaLecture port = ref.read(portMaLectureProvider);
      final String? rangement = _bibliothequeAEnvoyer
          ? state.bibliotheque
          : null;
      final _Envoi mien = _Envoi.de(state.moi);
      final ReponseLecture? rendu = await port.echanger(
        places: mien.places,
        mode: mien.mode,
        bibliotheque: rangement,
      );
      if (!_vaut(tour)) return;
      if (rendu == null) {
        _savoir();
        return;
      }
      if (state.bibliotheque == rangement) _bibliothequeAEnvoyer = false;
      _recevoir(rendu, mien);
      for (final LectureDe enfant in state.enfants) {
        final _Envoi envoi = _Envoi.de(enfant);
        if (envoi.vide) continue;
        final ReponseLecture? sien = await port.echanger(
          places: envoi.places,
          mode: envoi.mode,
          lecteur: enfant.id,
        );
        if (!_vaut(tour)) return;
        if (sien != null) _recevoir(sien, envoi);
      }
      _garder();
    } on Object catch (erreur) {
      journalDev('lecture non echangee avec le compte : $erreur');
      _aRefaire = false;
    } finally {
      if (tour == _tour) _echange = false;
    }
    if (!_vaut(tour)) return;
    if (!_premiere.isCompleted) _premiere.complete();
    if (_aRefaire) {
      _aRefaire = false;
      await _echanger(tour);
    }
  }

  /// On sait ce que le compte garde : rien d'autre n'arrivera.
  void _savoir() {
    if (!state.sur) state = state.avec(sur: true);
    if (!_premiere.isCompleted) _premiere.complete();
  }

  void _recevoir(ReponseLecture rendu, _Envoi envoi) {
    CarnetLecture suite = state._poser(
      _reunir(state.de(envoi.lecteur), rendu.lecture, envoi),
    );
    if (rendu.enfants case final List<LectureDe> enfants) {
      suite = suite.avec(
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
    state = suite.avec(sur: true);
  }

  /// Ce que le compte garde, avec ce qui n'est pas encore parti d'ici.
  static LectureDe _reunir(LectureDe ici, LectureDe compte, _Envoi envoi) {
    final bool modeAttend = ici.modeAEnvoyer && ici.mode != envoi.mode;
    return LectureDe(
      id: envoi.lecteur,
      prenom: compte.prenom,
      places: <String, PlaceLecture>{
        for (final PlaceLecture p in compte.places.values)
          p.ressource: switch (ici.places[p.ressource]) {
            // La meme place, lue ici : on en sait plus que le compte (la page du
            // Coran d'un adulte).
            final PlaceLecture la when la.memeQue(p) => la.avec(
              avecUnParent: p.avecUnParent,
              aEnvoyer: false,
            ),
            _ => p,
          },
        for (final PlaceLecture p in ici.places.values)
          if (p.aEnvoyer && !envoi.porte(p)) p.ressource: p,
      },
      mode: modeAttend ? ici.mode : compte.mode,
      modeAEnvoyer: modeAttend,
      age: compte.age,
      femme: compte.femme,
    );
  }
}

/// Ce qui part au compte pour une personne ; [lecteur] nul : celle qui est
/// connectee.
@immutable
class _Envoi {
  const _Envoi._(this.lecteur, this.places, this.mode);

  _Envoi.de(LectureDe l)
    : this._(
        l.id,
        l.places.values
            .where((PlaceLecture p) => p.aEnvoyer)
            .take(MaLectureSupabase.placesParEnvoi)
            .toList(),
        l.modeAEnvoyer ? l.mode : null,
      );

  /// Rien n'est parti pour [lecteur].
  const _Envoi.rien(String? lecteur)
    : this._(lecteur, const <PlaceLecture>[], null);

  final String? lecteur;
  final List<PlaceLecture> places;
  final String? mode;

  bool get vide => places.isEmpty && mode == null;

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

/// Avec qui la personne connectee lit : l'enfant qu'un parent a choisi, sur son
/// accueil ou ici, ou `null` : elle lit pour elle-meme. Jamais un enfant qu'il
/// n'a pas choisi : sa place avancerait sans qu'il l'ait voulu.
final Provider<String?> lecteurProvider = Provider<String?>((Ref ref) {
  final String? choisi = ref.watch(selectionEleveProvider);
  if (choisi == null || ref.watch(_choixMoiProvider)) return null;
  return ref.watch(
        carnetLectureProvider.select(
          (CarnetLecture c) => c.enfants.any((LectureDe e) => e.id == choisi),
        ),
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
