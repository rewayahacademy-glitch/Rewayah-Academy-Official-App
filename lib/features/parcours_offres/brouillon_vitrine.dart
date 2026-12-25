// Ce que la famille a deja repondu dans le parcours « Choisir un creneau »,
// garde HORS de l'ecran. Quitter (la croix), revenir d'un pas, aller voir une
// autre page puis revenir : les jours, l'heure et la place choisie restent, et
// l'Accueil dit « Reprendre » a l'etape ou l'on etait. En memoire seulement,
// pour la session.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/offres/format_cours.dart';
import '../../core/offres/vitrine.dart';

/// Les etapes du parcours, dans l'ordre.
enum EtapeVitrine {
  /// Fille ou garcon : seulement si le serveur ne connait pas le genre.
  genre,

  /// En classe, ou un cours individuel (« Changer », sur la page des jours).
  format,

  /// Les trois jours, un par un.
  jours,

  /// L'heure, dans un seul champ.
  heure,

  /// La recherche : elle tourne tant que le serveur repond.
  recherche,

  /// Les places rendues par le serveur.
  places,

  /// Les places suivantes (« Voir d'autres places »).
  autres,

  /// La photo : seulement si elle manque.
  photo,

  /// Verifier et envoyer.
  verifier,

  /// La demande est envoyee : la suite, etape par etape.
  envoyee,
}

const Object _garder = Object();

/// Le brouillon d'un eleve : la pile des etapes et les reponses.
@immutable
class BrouillonVitrine {
  /// Cree un brouillon.
  BrouillonVitrine({
    this.pile = const <EtapeVitrine>[],
    this.jours = const <int>[],
    this.heure,
    this.minute = 0,
    this.genre,
    this.format,
    this.choisie,
    this.curseurs = const <String>[],
    String? cle,
  }) : cle = cle ?? const Uuid().v4();

  /// Les etapes ouvertes, de la premiere a la courante. Vide : rien commence.
  final List<EtapeVitrine> pile;

  /// Les jours choisis (ISO, 1 pour lundi), dans l'ordre des touchers : trois
  /// au plus.
  final List<int> jours;

  /// L'heure choisie chez la famille.
  final int? heure;

  /// La minute de [heure] (0, 15, 30 ou 45).
  final int minute;

  /// L'heure et sa minute, en minutes depuis minuit, ou `null`.
  int? get minutes => heure == null ? null : heure! * 60 + minute;

  /// Le genre touche a l'etape du genre (`female`, `male`), avant l'envoi.
  final String? genre;

  /// Le choix fait ici ; `null` : celui que le serveur connait.
  final FormatCours? format;

  /// La place choisie.
  final CarteVitrine? choisie;

  /// Les curseurs des pages « Voir d'autres places » deja ouvertes.
  final List<String> curseurs;

  /// La cle d'envoi : gardee tant que le serveur n'a pas repondu.
  final String cle;

  /// L'etape courante, ou `null` quand rien n'est commence.
  EtapeVitrine? get courante => pile.isEmpty ? null : pile.last;

  /// Le voeu : les [attendus] jours a l'heure choisie (trois pour une classe).
  VoeuVitrine? voeu(String fuseau, {int attendus = 3}) =>
      jours.length == attendus && heure != null
      ? VoeuVitrine(
          creneaux: <CreneauVoeu>[
            for (final int j in List<int>.of(jours)..sort())
              CreneauVoeu(jour: j, heure: heure!, minute: minute),
          ],
          fuseau: fuseau,
        )
      : null;

  /// Une copie modifiee. Passer `null` a [heure], [genre] ou [choisie]
  /// l'efface ; ne pas les passer les garde. [minute] suit [heure] : effacer
  /// l'heure remet la minute a 0.
  BrouillonVitrine copie({
    List<EtapeVitrine>? pile,
    List<int>? jours,
    Object? heure = _garder,
    int? minute,
    Object? genre = _garder,
    FormatCours? format,
    Object? choisie = _garder,
    List<String>? curseurs,
    String? cle,
  }) => BrouillonVitrine(
    pile: pile ?? this.pile,
    jours: jours ?? this.jours,
    heure: identical(heure, _garder) ? this.heure : heure as int?,
    minute: identical(heure, _garder) || heure != null
        ? (minute ?? this.minute)
        : 0,
    genre: identical(genre, _garder) ? this.genre : genre as String?,
    format: format ?? this.format,
    choisie: identical(choisie, _garder)
        ? this.choisie
        : choisie as CarteVitrine?,
    curseurs: curseurs ?? this.curseurs,
    cle: cle ?? this.cle,
  );
}

/// Les brouillons, par eleve.
class BrouillonsVitrine extends Notifier<Map<String, BrouillonVitrine>> {
  @override
  Map<String, BrouillonVitrine> build() => const <String, BrouillonVitrine>{};

  /// Le brouillon de [eleveId] (vide s'il n'existe pas).
  BrouillonVitrine de(String eleveId) => state[eleveId] ?? BrouillonVitrine();

  /// Change le brouillon de [eleveId].
  void changer(
    String eleveId,
    BrouillonVitrine Function(BrouillonVitrine b) changement,
  ) => state = <String, BrouillonVitrine>{
    ...state,
    eleveId: changement(de(eleveId)),
  };

  /// Oublie le brouillon de [eleveId].
  void oublier(String eleveId) => state = <String, BrouillonVitrine>{
    for (final MapEntry<String, BrouillonVitrine> e in state.entries)
      if (e.key != eleveId) e.key: e.value,
  };
}

/// Les brouillons du parcours, lus par l'ecran et par la carte de l'Accueil.
final NotifierProvider<BrouillonsVitrine, Map<String, BrouillonVitrine>>
brouillonsVitrineProvider =
    NotifierProvider<BrouillonsVitrine, Map<String, BrouillonVitrine>>(
      BrouillonsVitrine.new,
    );
