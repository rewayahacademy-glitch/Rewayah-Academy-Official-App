import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../coran/service_coran.dart';
import '../tc_bibliotheque/carnet_lecture.dart';
import '../tc_bibliotheque/content_range.dart';
import '../tc_bibliotheque/ma_lecture.dart';
import '../tc_etat_partage/shared_content_state.dart';
import 'page_mushaf_vm.dart';
import 'port_navigation_coran.dart';

/// Ce que le lecteur regarde, ici, sur cet appareil.
///
/// **Le zoom vit ici et nulle part ailleurs.** C'est l'invariant 5 du contrat
/// `SharedContentState` et la decision D-21 : l'eleve suit automatiquement le
/// support que l'enseignant presente, mais son grossissement lui appartient.
/// Un eleve malvoyant qui a grossi son texte ne doit pas le voir retomber a
/// chaque page tournee par le professeur.
@immutable
class EtatLectureCoran {
  /// Cree un etat.
  const EtatLectureCoran({
    required this.page,
    required this.mode,
    required this.zoomLocal,
    required this.origine,
    this.plageFocus,
    this.revisionPartageeSuivie,
  });

  /// L'etat d'ouverture du lecteur.
  const EtatLectureCoran.ouverture({int page = 1, double zoom = 1})
    : this(
        page: page,
        mode: ModeRenduCoran.mushaf,
        zoomLocal: zoom,
        origine: OrigineNavigation.ouverture,
      );

  /// La page affichee.
  final int page;

  /// Le rendu courant.
  final ModeRenduCoran mode;

  /// Le grossissement choisi par ce lecteur-ci.
  final double zoomLocal;

  /// Qui a decide de la page affichee.
  final OrigineNavigation origine;

  /// La plage mise au centre en mode focus, quand il y en a une.
  final ContentRange? plageFocus;

  /// La derniere revision d'etat partage prise en compte.
  ///
  /// `null` tant qu'aucune presentation n'a ete suivie.
  final int? revisionPartageeSuivie;

  /// Le meme etat, ailleurs.
  EtatLectureCoran versPage(int page, {required OrigineNavigation origine}) =>
      EtatLectureCoran(
        page: page,
        mode: mode,
        zoomLocal: zoomLocal,
        origine: origine,
        plageFocus: plageFocus,
        revisionPartageeSuivie: revisionPartageeSuivie,
      );

  /// Le meme etat, dans un autre rendu.
  EtatLectureCoran versMode(ModeRenduCoran mode) => EtatLectureCoran(
    page: page,
    mode: modeRenduOffert(mode),
    zoomLocal: zoomLocal,
    origine: origine,
    plageFocus: plageFocus,
    revisionPartageeSuivie: revisionPartageeSuivie,
  );

  /// Le meme etat, a un autre grossissement, borne comme la base le veut.
  EtatLectureCoran versZoom(double valeur) => EtatLectureCoran(
    page: page,
    mode: mode,
    zoomLocal: valeur.clamp(PositionLecture.zoomMin, PositionLecture.zoomMax),
    origine: origine,
    plageFocus: plageFocus,
    revisionPartageeSuivie: revisionPartageeSuivie,
  );

  /// L'etat resultant d'une revision d'etat partage.
  ///
  /// **Fonction pure, et c'est ce qui la rend verifiable.** Trois regles, et
  /// les trois sont des invariants de contrat :
  ///
  /// 1. Une revision inferieure ou egale a celle deja suivie est **ignoree**.
  ///    Cela couvre a la fois le paquet duplique et le paquet arrive en
  ///    desordre (contrat `SharedContentState`, invariant 1).
  /// 2. L'eleve suit **automatiquement** : aucun bouton « Revenir au
  ///    professeur » n'est requis (decision D-21).
  /// 3. [zoomLocal] **ne bouge pas**. Jamais.
  ///
  /// [pagePartagee] est la page deja resolue par la navigation : cette
  /// fonction ne lit rien, elle decide.
  EtatLectureCoran fusionnerPartage(
    SharedContentState? partage, {
    required int? pagePartagee,
  }) {
    if (partage == null) {
      return this;
    }
    final int? deja = revisionPartageeSuivie;
    if (deja != null && partage.revision <= deja) {
      return this;
    }
    return EtatLectureCoran(
      page: pagePartagee ?? page,
      mode: modeRenduOffert(_modeDe(partage.displayMode)),
      zoomLocal: zoomLocal,
      origine: OrigineNavigation.groupe,
      plageFocus: partage.contentRange,
      revisionPartageeSuivie: partage.revision,
    );
  }

  static ModeRenduCoran _modeDe(ModeAffichagePartage mode) => switch (mode) {
    ModeAffichagePartage.page => ModeRenduCoran.mushaf,
    ModeAffichagePartage.verse => ModeRenduCoran.versetAgrandi,
    ModeAffichagePartage.focus => ModeRenduCoran.focus,
  };
}

/// Le lecteur courant, sur cet appareil.
///
/// La persistance de la position personnelle n'est **pas** ici : elle passe par
/// [LectureCoran.garder], qui refuse d'ecrire une page tournee par la classe. Le
/// controleur ne fait que porter l'etat.
class ControleurLectureCoran extends Notifier<EtatLectureCoran> {
  bool _demandee = false;

  /// Le Coran s'ouvre a la derniere page lue (pilote, 24/12/2026), quand on la
  /// sait deja ; sinon la page du lecteur y va des qu'elle arrive. Un parent qui
  /// choisit un autre lecteur repart de la place de celui-ci ; la liste de ses
  /// enfants, qui arrive pendant qu'il lit, ne change pas la page.
  @override
  EtatLectureCoran build() {
    _demandee = false;
    final String? lecteur = ref.watch(choixDuLecteurProvider);
    final PlaceLecture? place = ref
        .read(carnetLectureProvider)
        .de(lecteur)
        .places[ressourceCoran];
    return EtatLectureCoran.ouverture(
      page: place?.page ?? 1,
      zoom: place?.zoom ?? 1,
    );
  }

  /// Une page demandee avant d'ouvrir le Coran (une sourate du chemin) : il
  /// s'ouvre la, et la derniere page lue ne la remplace pas.
  void demander(int page) {
    _demandee = true;
    allerA(page, origine: OrigineNavigation.ouverture);
  }

  /// Vrai quand la page a ete demandee. L'ecran qui l'ouvre le demande une fois.
  bool prendreLaDemande() {
    final bool demandee = _demandee;
    _demandee = false;
    return demandee;
  }

  /// Ouvre une page.
  void allerA(int page, {required OrigineNavigation origine}) {
    final int bornee = page.clamp(1, pagesMushafMedine);
    if (bornee == state.page && origine == state.origine) {
      return;
    }
    state = state.versPage(bornee, origine: origine);
  }

  /// Change de rendu.
  void changerMode(ModeRenduCoran mode) {
    if (mode == state.mode) {
      return;
    }
    state = state.versMode(mode);
  }

  /// Grossit ou reduit le texte, pour ce lecteur seulement.
  void zoomer(double delta) => state = state.versZoom(state.zoomLocal + delta);

  /// Pose le grossissement, par exemple celui que la position personnelle
  /// avait garde.
  void definirZoom(double valeur) => state = state.versZoom(valeur);
}

/// L'etat de lecture du mushaf.
final NotifierProvider<ControleurLectureCoran, EtatLectureCoran>
lectureCoranProvider =
    NotifierProvider<ControleurLectureCoran, EtatLectureCoran>(
      ControleurLectureCoran.new,
    );
