import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../coran/pages_depart_sourates.dart';
import '../coran/service_coran.dart';
import '../tc_bibliotheque/carnet_lecture.dart';
import '../tc_bibliotheque/content_position.dart';
import '../tc_bibliotheque/ma_lecture.dart';
import '../tc_etat_partage/port_etat_partage.dart';
import '../tc_etat_partage/shared_content_state.dart';
import 'corpus_service_coran.dart';
import 'port_corpus_coran.dart';
import 'port_navigation_coran.dart';

/// La navigation du mushaf, posee au-dessus du corpus et de l'etat partage.
///
/// Elle ne lit **aucune** table elle-meme : le corpus passe par
/// [PortCorpusCoran], la position personnelle par le carnet de lecture
/// ([LectureOuverte]), et la position de groupe par [PortEtatPartage]. Trois
/// sources, trois responsabilites, et surtout **deux stockages de position qui ne
/// se touchent jamais** (invariant J2 de la migration `0007`).
class NavigationCoran implements PortNavigationCoran {
  /// Cree la navigation.
  const NavigationCoran({
    required this.corpus,
    required this.carnet,
    this.etatPartage,
  });

  /// L'acces au corpus, en lecture seule.
  final PortCorpusCoran corpus;

  /// Le carnet : la place de la personne, ou celle de l'enfant avec qui un parent
  /// lit.
  final ControleurCarnet Function() carnet;

  /// `null` tant qu'Agent F n'a pas livre son implementation.
  ///
  /// Le moteur fonctionne sans : hors classe, il n'y a pas d'etat partage, et
  /// c'est le cas nominal. Un `null` ici ne se traduit donc pas en erreur, mais
  /// en « aucune position de groupe », ce qui est exact.
  final PortEtatPartage? etatPartage;

  @override
  Future<int?> pageDe(CibleCoran cible) async {
    switch (cible) {
      case CiblePage(page: final int page):
        return page >= 1 && page <= pagesMushafMedine ? page : null;
      case CibleSourate(sourate: final int sourate):
        return corpus.pageDeDebutDeSourate(sourate);
      case CibleJuz(juz: final int juz):
        return corpus.pageDeDebutDeJuz(juz);
      case CibleAyah(sourate: final int sourate, ayah: final int ayah):
        final PageCorpus? page = await corpus.pageDeAyah(
          sourate: sourate,
          ayah: ayah,
        );
        return page?.numero;
    }
  }

  @override
  LectureCoran ouvrir({
    void Function(PositionLecture place)? asseoir,
    void Function(PositionLecture place)? proposer,
  }) => _CoranDuCarnet(this, asseoir, proposer);

  /// [place] en position du mushaf ; `null` : aucune, ou sa page ne se sait pas.
  Future<PositionLecture?> _enPosition(PlaceLecture? place) async {
    final int? sourate = place?.sourate;
    final int? verset = place?.verset;
    if (place == null || sourate == null || verset == null) return null;
    // Le compte garde le verset ; la page, seulement pour un eleve.
    int? page = place.page;
    try {
      page ??= (await corpus.pageDeAyah(
        sourate: sourate,
        ayah: verset,
      ))?.numero;
    } on Object {
      // Le texte n'est pas la.
    }
    // On sait encore ou commence sa sourate : elle y retrouve son verset, et sa
    // place ne s'efface pas sans avoir ete montree.
    page ??= pageDeDepartDeLaSourate(sourate);
    return page == null
        ? null
        : PositionLecture(
            page: page,
            sourate: sourate,
            verset: verset,
            zoom: place.zoom ?? 1,
            misAJourLe: place.le,
          );
  }

  @override
  Future<PositionLecture?> positionDeGroupe(String sessionId) async {
    final PortEtatPartage? partage = etatPartage;
    if (partage == null) {
      return null;
    }
    final SharedContentState? etat = await partage.etatCourant(sessionId);
    final ContentPosition? reprise = etat?.groupResumePosition;
    if (reprise == null) {
      return null;
    }
    return _versPositionLecture(reprise);
  }

  @override
  Future<List<ResultatRechercheCoran>> rechercheRapide(String requete) =>
      corpus.rechercher(requete);

  /// Traduit une position canonique en position de mushaf.
  ///
  /// L'ancrage semantique a besoin d'une lecture pour retrouver sa page : la
  /// pagination appartient a l'edition, et aucune formule ne la donne.
  Future<PositionLecture?> _versPositionLecture(
    ContentPosition position,
  ) async {
    switch (position.typeAncrage) {
      case TypeAncrage.ayah:
        final int? sourate = position.sourate;
        final int? ayah = position.ayah;
        if (sourate == null || ayah == null) {
          return null;
        }
        final PageCorpus? page = await corpus.pageDeAyah(
          sourate: sourate,
          ayah: ayah,
        );
        if (page == null) {
          return null;
        }
        return PositionLecture(
          page: page.numero,
          sourate: sourate,
          verset: ayah,
        );
      case TypeAncrage.page:
        final int? numero = position.page;
        if (numero == null) {
          return null;
        }
        final PageCorpus? page = await corpus.page(numero);
        final VersetCorpus? premier = page == null || page.vide
            ? null
            : page.versets.first;
        return PositionLecture(
          page: numero,
          sourate: premier?.sourate ?? 1,
          verset: premier?.numero ?? 1,
        );
      case TypeAncrage.section:
      case TypeAncrage.fraction:
        // Le Coran n'a ni section ni fraction : une position de ce type ne
        // designe pas le mushaf, et l'arrondir a la page 1 serait un mensonge.
        return null;
    }
  }
}

/// Le Coran ouvert, dans le carnet de la personne.
class _CoranDuCarnet implements LectureCoran {
  _CoranDuCarnet(this._navigation, this._asseoir, this._proposer) {
    _lecture = _navigation.carnet().ouvrir(
      ressourceCoran,
      asseoir: _chercher,
      proposer: _chercher,
    );
    // Ce que l'appareil sait deja, sans attendre le compte.
    _chercher();
  }

  final NavigationCoran _navigation;
  final void Function(PositionLecture place)? _asseoir;
  final void Function(PositionLecture place)? _proposer;
  late final LectureOuverte _lecture;

  /// Les places dont on cherche encore la page (celle d'un adulte : le compte
  /// garde le verset seul) ; elles se montrent dans l'ordre.
  Future<void> _recherches = Future<void>.value();
  int _cherchees = 0;

  /// Le rang de la derniere place ou aller : une plus ancienne, trouvee tard, ne
  /// se montre plus.
  int _rang = 0;

  /// Vrai quand une page a ete tournee pendant qu'on cherchait : l'ecran ne bouge
  /// plus, ce qu'on trouve se propose.
  bool _tourneeSansVoir = false;

  /// Cherche la page de [lue], une place lue ailleurs, ou de l'endroit ou elle en
  /// est, et la montre.
  void _chercher([PlaceLecture? lue]) {
    if (lue == null) _rang++;
    final int rang = _rang;
    _cherchees++;
    PlaceLecture? cherchee;
    final Future<PositionLecture?> trouvee = _lecture.surAppareil.then(
      (_) => _navigation._enPosition(cherchee = lue ?? _lecture.place),
    );
    _recherches = _recherches.then((_) async {
      final PositionLecture? place = await trouvee;
      final bool proposee = lue != null || _tourneeSansVoir;
      if (--_cherchees == 0) _tourneeSansVoir = false;
      if (place == null || lue == null && rang < _rang) return;
      _lecture.montree(cherchee!);
      (proposee ? _proposer : _asseoir)?.call(place);
    });
  }

  @override
  String? get enfant => _lecture.enfant;

  @override
  Future<PositionLecture?> get place async {
    await _lecture.prete;
    return _navigation._enPosition(_lecture.place);
  }

  /// Pendant qu'on cherche ou elle en etait, la page qu'elle tourne se garde ici ;
  /// elle ne part pas avant que l'autre se soit montree.
  @override
  void tourner() {
    _tourneeSansVoir = _cherchees > 0;
    _lecture.tourner(sansVoir: _tourneeSansVoir);
  }

  @override
  bool garder(PageArretee page) {
    final PlaceLecture? place = _enPlace(page);
    return place != null && _lecture.garder(place);
  }

  @override
  void envoyer() => _lecture.envoyer();

  @override
  void rouvrir() => _lecture.rouvrir();

  @override
  void fermer([PageArretee? derniere]) => _lecture.fermer(_enPlace(derniere));

  /// La barriere, et elle est ici plutot que dans l'ecran : un ecran se reecrit,
  /// une regle posee au point d'ecriture ne se contourne pas par distraction.
  static PlaceLecture? _enPlace(PageArretee? page) =>
      page == null || page.origine != OrigineNavigation.personnelle
      ? null
      : PlaceLecture(
          ressource: ressourceCoran,
          le: DateTime.now(),
          sourate: page.position.sourate,
          verset: page.position.verset,
          page: page.position.page,
          zoom: page.position.zoom.clamp(
            PositionLecture.zoomMin,
            PositionLecture.zoomMax,
          ),
        );
}

/// La navigation employee par l'application.
final Provider<PortNavigationCoran> portNavigationCoranProvider =
    Provider<PortNavigationCoran>(
      (Ref ref) => NavigationCoran(
        corpus: ref.watch(portCorpusCoranProvider),
        carnet: () => ref.read(carnetLectureProvider.notifier),
        etatPartage: ref.watch(portEtatPartageCoranProvider),
      ),
    );

/// L'etat partage, vu par le moteur Coran.
///
/// **Surcharge par Agent Z a l'integration**, quand `PortEtatPartage` d'Agent F
/// existera. `null` par defaut, et c'est le comportement correct hors classe :
/// il n'y a alors aucun etat partage a suivre.
final Provider<PortEtatPartage?> portEtatPartageCoranProvider =
    Provider<PortEtatPartage?>((Ref ref) => null);
