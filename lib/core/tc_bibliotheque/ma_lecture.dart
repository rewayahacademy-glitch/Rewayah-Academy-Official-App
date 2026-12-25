// La place lue et l'affichage suivent la personne d'un appareil a l'autre
// (directeur, 24/12/2026 : « dire ou la personne s'est arretee, derniere
// visite, et ou reprendre [...] retenir le dernier document ouvert »). Le
// serveur : `ma_lecture` (20261226400100). La chaine, geste par geste :
// `docs/current/BIBLIOTHEQUE-VIVANTE/MOTEUR.md`, partie 3.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Le document du Coran dans la Bibliotheque (`private.coran_id`).
const String ressourceCoran = 'c0a4a000-0000-4000-8000-0000000c0a4a';

/// Ou l'on s'est arrete dans un document, et quand.
///
/// - un livre de l'academie : [endroit], la forme de `PlaceLivre.garde` ;
/// - le Coran : [sourate] et [verset], la [page] et la taille quand on les sait ;
/// - un document qui s'ouvre ailleurs : rien de plus que [le], il a ete ouvert.
@immutable
class PlaceLecture {
  /// Cree une place.
  const PlaceLecture({
    required this.ressource,
    required this.le,
    this.endroit,
    this.sourate,
    this.verset,
    this.page,
    this.zoom,
    this.avecUnParent = false,
    this.aEnvoyer = false,
    this.vue,
    this.ailleurs,
  });

  /// Relit une place, du serveur ou de l'appareil ; `null` si elle est
  /// illisible.
  static PlaceLecture? depuis(Object? brut) {
    if (brut is! Map) return null;
    final Object? ressource = brut['ressource'];
    final Object? le = brut['le'];
    final DateTime? date = le is String ? DateTime.tryParse(le) : null;
    if (ressource is! String || ressource.isEmpty || date == null) return null;
    int? entier(String cle) => (brut[cle] as num?)?.toInt();
    return PlaceLecture(
      ressource: ressource,
      le: date.toUtc(),
      endroit: brut['endroit'] as String?,
      sourate: entier('sourate'),
      verset: entier('verset'),
      page: entier('page'),
      zoom: (brut['zoom'] as num?)?.toDouble(),
      avecUnParent: brut['avec_un_parent'] == true,
      aEnvoyer: brut['a_envoyer'] == true,
      vue: PlaceLecture.depuis(brut['vue']),
    );
  }

  /// Le document (`library_resource.id`).
  final String ressource;

  /// Quand (UTC).
  final DateTime le;

  /// L'endroit dans un livre de l'academie.
  final String? endroit;

  /// La sourate, dans le Coran.
  final int? sourate;

  /// Le verset, dans le Coran.
  final int? verset;

  /// La page du Coran, quand on la sait.
  final int? page;

  /// La taille du texte du Coran, quand on la sait.
  final double? zoom;

  /// Vrai quand un parent lisait avec l'enfant, et que l'enfant n'a pas lu seul
  /// depuis.
  final bool avecUnParent;

  /// Vrai tant que le compte ne l'a pas recue.
  final bool aEnvoyer;

  /// Pour une place qui attend ([aEnvoyer]) : celle que le compte gardait, telle
  /// que la personne la connaissait quand elle a tourne cette page ; `null` : elle
  /// n'en connaissait aucune.
  final PlaceLecture? vue;

  /// Pour une place qui attend : celle que le compte garde, lue ailleurs depuis,
  /// et qu'elle effacerait. Elle ne part pas tant que la personne n'a pas tourne
  /// une page en la connaissant. L'appareil ne la garde pas, le compte la redit.
  final PlaceLecture? ailleurs;

  /// La place du compte dans ce document, la derniere qu'on lui connaisse.
  PlaceLecture? get duCompte => aEnvoyer ? ailleurs ?? vue : this;

  /// Vrai quand [autre] dit le meme endroit.
  bool memeEndroitQue(PlaceLecture autre) =>
      autre.ressource == ressource &&
      autre.endroit == endroit &&
      autre.sourate == sourate &&
      autre.verset == verset;

  /// Vrai quand elle dit un endroit lu depuis [connue], ailleurs que la. Un
  /// document qui s'ouvre hors de l'application n'en dit aucun.
  bool luDepuis(PlaceLecture? connue) =>
      (endroit != null || sourate != null) &&
      (connue == null || le.isAfter(connue.le) && !memeEndroitQue(connue));

  /// La place, telle que le serveur la recoit. Un parent qui lit avec son enfant
  /// n'en change pas la taille du texte.
  Map<String, Object?> enJson() => <String, Object?>{
    'ressource': ressource,
    'le': le.toUtc().toIso8601String(),
    'endroit': ?endroit,
    'sourate': ?sourate,
    'verset': ?verset,
    'page': ?page,
    if (!avecUnParent) 'zoom': ?zoom,
  };

  /// La place, telle que l'appareil la garde.
  Map<String, Object?> enGarde() => <String, Object?>{
    ...enJson(),
    'zoom': ?zoom,
    if (avecUnParent) 'avec_un_parent': true,
    if (aEnvoyer) 'a_envoyer': true,
    'vue': ?vue?.enJson(),
  };

  /// La meme place, a un autre moment, ou recue par le compte ; [page] et [zoom]
  /// la completent, ils ne changent pas ce qu'elle dit deja.
  PlaceLecture avec({
    DateTime? le,
    bool? avecUnParent,
    bool? aEnvoyer,
    int? page,
    double? zoom,
  }) => PlaceLecture(
    ressource: ressource,
    le: le ?? this.le,
    endroit: endroit,
    sourate: sourate,
    verset: verset,
    page: this.page ?? page,
    zoom: this.zoom ?? zoom,
    avecUnParent: avecUnParent ?? this.avecUnParent,
    aEnvoyer: aEnvoyer ?? this.aEnvoyer,
  );

  /// La meme place, qui attend de partir. La personne connaissait [vue] ; le
  /// compte garde [compte] : lu ailleurs depuis, il ne s'efface pas ([ailleurs]).
  PlaceLecture enAttente({PlaceLecture? vue, PlaceLecture? compte}) {
    final bool cache =
        compte != null && !memeEndroitQue(compte) && compte.luDepuis(vue);
    return PlaceLecture(
      ressource: ressource,
      le: le,
      endroit: endroit,
      sourate: sourate,
      verset: verset,
      page: page,
      zoom: zoom,
      avecUnParent: avecUnParent,
      aEnvoyer: true,
      vue: cache ? vue : compte ?? vue,
      ailleurs: cache ? compte : null,
    );
  }
}

/// La lecture d'une personne : ses places, et comment elle lit.
@immutable
class LectureDe {
  /// Cree une lecture.
  const LectureDe({
    this.id,
    this.prenom = '',
    this.places = const <String, PlaceLecture>{},
    this.mode,
    this.modeAEnvoyer = false,
    this.age,
    this.femme,
  });

  /// Relit une lecture rendue par le serveur ; `null` si elle est illisible.
  static LectureDe? depuis(Object? brut) {
    if (brut is! Map || brut['lecteur'] is! String) return null;
    return LectureDe(
      id: brut['lecteur'] as String,
      prenom: brut['prenom'] as String? ?? '',
      places: enPlaces(brut['places']),
      mode: brut['mode'] as String?,
      age: brut['age'] as String?,
      femme: brut['femme'] as bool?,
    );
  }

  /// Une liste de places, par document ; les illisibles sont ecartees.
  static Map<String, PlaceLecture> enPlaces(Object? brut) =>
      <String, PlaceLecture>{
        if (brut is List)
          for (final Object? p in brut)
            if (PlaceLecture.depuis(p) case final PlaceLecture place)
              place.ressource: place,
      };

  /// Le profil ; `null` : la personne connectee.
  final String? id;

  /// Le prenom.
  final String prenom;

  /// Les places, par document.
  final Map<String, PlaceLecture> places;

  /// L'affichage choisi dans les livres (`ReglageLivre.garde`), ou `null`.
  final String? mode;

  /// Vrai tant que le compte n'a pas recu [mode].
  final bool modeAEnvoyer;

  /// L'age, d'apres le profil (`AgeLivre.name`), ou `null`.
  final String? age;

  /// Vrai pour une fille ou une femme, d'apres le profil ; `null` : pas connu.
  final bool? femme;

  /// La place la plus recente, ou `null`.
  PlaceLecture? get derniere {
    PlaceLecture? d;
    for (final PlaceLecture p in places.values) {
      if (d == null || p.le.isAfter(d.le)) d = p;
    }
    return d;
  }

  /// Une copie modifiee.
  LectureDe avec({
    String? id,
    String? prenom,
    Map<String, PlaceLecture>? places,
    String? mode,
    bool? modeAEnvoyer,
    String? age,
    bool? femme,
  }) => LectureDe(
    id: id ?? this.id,
    prenom: prenom ?? this.prenom,
    places: places ?? this.places,
    mode: mode ?? this.mode,
    modeAEnvoyer: modeAEnvoyer ?? this.modeAEnvoyer,
    age: age ?? this.age,
    femme: femme ?? this.femme,
  );
}

/// Ce que le compte rend : la lecture demandee, et pour un parent celle de
/// chacun de ses enfants.
typedef ReponseLecture = ({
  LectureDe lecture,
  List<LectureDe>? enfants,
  String? bibliotheque,
});

/// Le compte, vu par la lecture.
// ignore: one_member_abstracts
abstract interface class PortMaLecture {
  /// Envoie ce qui a change (rien : une simple lecture) et rend ce que le compte
  /// garde ; `null` quand aucun compte n'est branche. Leve si l'echange echoue.
  Future<ReponseLecture?> echanger({
    List<PlaceLecture> places,
    String? mode,
    String? bibliotheque,
    String? lecteur,
  });
}

/// Aucun compte : tout reste sur l'appareil.
class LectureSurAppareil implements PortMaLecture {
  /// Cree le port neutre.
  const LectureSurAppareil();

  @override
  Future<ReponseLecture?> echanger({
    List<PlaceLecture> places = const <PlaceLecture>[],
    String? mode,
    String? bibliotheque,
    String? lecteur,
  }) async => null;
}

/// La lecture du compte connecte (`ma_lecture`).
class MaLectureSupabase implements PortMaLecture {
  /// Cree l'adaptateur.
  const MaLectureSupabase(this._client);

  final SupabaseClient _client;

  /// Le nombre de places que le serveur accepte d'un coup.
  static const int placesParEnvoi = 50;

  @override
  Future<ReponseLecture?> echanger({
    List<PlaceLecture> places = const <PlaceLecture>[],
    String? mode,
    String? bibliotheque,
    String? lecteur,
  }) async => lire(
    await _client.rpc<Object?>(
      'ma_lecture',
      params: <String, Object?>{
        'p_places': <Map<String, Object?>>[
          for (final PlaceLecture p in places) p.enJson(),
        ],
        'p_mode': mode,
        'p_bibliotheque': bibliotheque,
        'p_lecteur': lecteur,
      },
    ),
  );

  /// La reponse du serveur. Leve [FormatException] si elle est illisible.
  static ReponseLecture lire(Object? rendu) {
    final LectureDe? lecture = LectureDe.depuis(rendu);
    if (lecture == null || rendu is! Map) {
      throw const FormatException('lecture illisible');
    }
    final Object? enfants = rendu['enfants'];
    return (
      lecture: lecture,
      enfants: enfants is List
          ? <LectureDe>[for (final Object? e in enfants) ?LectureDe.depuis(e)]
          : null,
      bibliotheque: rendu['bibliotheque'] as String?,
    );
  }
}

/// Le port employe par l'application ; `main.dart` pose celui du compte.
final Provider<PortMaLecture> portMaLectureProvider = Provider<PortMaLecture>(
  (Ref _) => const LectureSurAppareil(),
);
