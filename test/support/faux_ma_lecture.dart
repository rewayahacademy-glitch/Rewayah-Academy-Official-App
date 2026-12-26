import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/preferences/preferences_locales.dart'
    show StockagePreferences;
import 'package:rewayah_academy/core/preferences/stockage_lecture.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/ma_lecture.dart';

/// Le compte vu par la lecture, en memoire. Il garde comme `ma_lecture` : la
/// lecture la plus recente gagne, celle d'un parent pour son enfant est
/// marquee, les enfants ne sont rendus qu'a qui lit pour lui-meme.
class FauxMaLecture implements PortMaLecture {
  /// Cree un compte.
  FauxMaLecture({
    this.moi = const LectureDe(),
    List<LectureDe> enfants = const <LectureDe>[],
    this.bibliotheque,
  }) : enfants = <String, LectureDe>{
         for (final LectureDe e in enfants) e.id!: e,
       };

  /// Ce que le compte garde pour la personne connectee.
  LectureDe moi;

  /// Et pour ses enfants, par profil.
  final Map<String, LectureDe> enfants;

  /// La grille ou la liste.
  String? bibliotheque;

  /// Chaque echange recu, dans l'ordre.
  final List<EchangeLecture> appels = <EchangeLecture>[];

  /// Les echanges qui portaient quelque chose a garder.
  Iterable<EchangeLecture> get envois => appels.where(
    (EchangeLecture e) =>
        e.places.isNotEmpty || e.mode != null || e.bibliotheque != null,
  );

  /// Vrai quand rien ne repond (hors ligne).
  bool panne = false;

  /// Les documents que la personne ne voit pas aujourd'hui : leur place est
  /// ignoree, sans rien dire.
  final Set<String> refuses = <String>{};

  /// L'heure du serveur, quand elle est posee : une date d'apres y est ramenee.
  DateTime? maintenant;

  /// Ce que la reponse attend, quand il est pose.
  Completer<void>? attente;

  /// Ce qu'attend la reponse a un envoi, quand il est pose.
  Completer<void>? attenteDEnvoi;

  /// Vrai quand un envoi arrive, mais que sa reponse se perd.
  bool perdreLaReponse = false;

  @override
  Future<ReponseLecture?> echanger({
    List<PlaceLecture> places = const <PlaceLecture>[],
    String? mode,
    String? bibliotheque,
    String? lecteur,
  }) async {
    appels.add((
      places: places,
      mode: mode,
      bibliotheque: bibliotheque,
      lecteur: lecteur,
    ));
    await attente?.future;
    if (places.isNotEmpty) await attenteDEnvoi?.future;
    if (panne) throw StateError('hors ligne');
    LectureDe garde(LectureDe l) => l.avec(
      mode: mode,
      places: <String, PlaceLecture>{
        ...l.places,
        for (final PlaceLecture p in places)
          if (!refuses.contains(p.ressource) &&
              (l.places[p.ressource] == null ||
                  p.le.isAfter(l.places[p.ressource]!.le)))
            p.ressource: p.avec(
              le: maintenant?.isBefore(p.le) ?? false ? maintenant : p.le,
              avecUnParent: lecteur != null,
              aEnvoyer: false,
            ),
      },
    );
    this.bibliotheque = bibliotheque ?? this.bibliotheque;
    if (places.isNotEmpty && perdreLaReponse) {
      lecteur == null
          ? moi = garde(moi)
          : enfants[lecteur] = garde(enfants[lecteur]!);
      throw StateError('reponse perdue');
    }
    if (lecteur != null) {
      return (
        lecture: enfants[lecteur] = garde(enfants[lecteur]!),
        enfants: null,
        bibliotheque: this.bibliotheque,
      );
    }
    moi = garde(moi);
    return (
      lecture: moi,
      enfants: enfants.values.toList(),
      bibliotheque: this.bibliotheque,
    );
  }
}

/// Ce qu'un echange a porte.
typedef EchangeLecture = ({
  List<PlaceLecture> places,
  String? mode,
  String? bibliotheque,
  String? lecteur,
});

/// Des places, par document.
Map<String, PlaceLecture> placesDe(List<PlaceLecture> places) =>
    <String, PlaceLecture>{for (final PlaceLecture p in places) p.ressource: p};

/// Une session deja resolue, qui ne change pas.
class SessionFixe extends SessionControleur {
  /// Cree la session de [profil].
  SessionFixe(this.profil, {this.role = AppRole.student});

  /// La personne connectee.
  final String? profil;

  /// Son role.
  final AppRole role;

  @override
  SessionState build() => profil == null
      ? const SessionState.deconnecte()
      : SessionState(
          resolue: true,
          role: role,
          profileId: profil,
          accountStatus: AccountStatus.active,
          lectureProfil: LectureProfil.presente,
        );
}

/// Les surcharges de [profil], connecte : [compte] garde sa lecture (`null` :
/// aucun compte branche, tout reste sur l'appareil), [appareil] son carnet.
List<Override> lecteurConnecte({
  FauxMaLecture? compte,
  StockagePreferences? appareil,
  String? profil = 'moi',
  AppRole role = AppRole.student,
}) => <Override>[
  sessionProvider.overrideWith(() => SessionFixe(profil, role: role)),
  if (compte != null) portMaLectureProvider.overrideWithValue(compte),
  if (appareil != null) stockageMushafProvider.overrideWithValue(appareil),
];

/// Ecrit sur [appareil] ce que [profil] y a deja lu, comme le carnet.
Future<void> carnetSurAppareil(
  StockagePreferences appareil,
  LectureDe lecture, {
  String profil = 'moi',
}) => appareil.ecrire(
  'lecture.carnet.$profil',
  jsonEncode(<String, Object?>{
    'moi': <String, Object?>{
      'places': <Object?>[
        for (final PlaceLecture p in lecture.places.values) p.enGarde(),
      ],
      'mode': ?lecture.mode,
    },
  }),
);
