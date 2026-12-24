import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rewayah_academy/core/cache/media/cache_media.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/catalogue_local.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/donnees_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/library_resource.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/port_catalogue.dart';
import 'package:rewayah_academy/core/tc_bibliotheque/resource_version.dart';
import 'package:rewayah_academy/core/tc_telechargement/download_asset.dart';
import 'package:rewayah_academy/core/tc_telechargement/port_enregistrement_fichier.dart';
import 'package:rewayah_academy/core/tc_telechargement/port_etat_offline.dart';

/// Un cache media en memoire, pour mesurer l'etat hors ligne sans disque.
///
/// `CacheMediaFichiers` (la vraie implementation) passe par
/// `flutter_cache_manager`, indisponible sans plateforme dans ces tests.
class FauxCacheMedia implements CacheMedia {
  final Map<String, List<int>> _octets = <String, List<int>>{};

  @override
  Future<void> deposer(String cle, List<int> octets) async {
    _octets[cle] = List<int>.unmodifiable(octets);
  }

  @override
  Future<List<int>?> obtenir(String cle) async => _octets[cle];

  @override
  Future<void> retirer(String cle) async {
    _octets.remove(cle);
  }

  @override
  Future<Set<String>> clesConservees() async => Set<String>.of(_octets.keys);
}

/// Un service de reseau en memoire.
///
/// Aucun test de CI ne peut couper le reseau d'une machine : sans ce faux, le
/// comportement hors ligne de la Bibliotheque ne serait pas mesurable.
class FauxServiceReseau implements ServiceReseau {
  /// Cree le faux.
  FauxServiceReseau({this.horsLigneRendu = false});

  /// Ce que [horsLigne] emettra.
  bool horsLigneRendu;

  final StreamController<bool> _controleur = StreamController<bool>.broadcast();

  @override
  Stream<bool> horsLigne() async* {
    yield horsLigneRendu;
    yield* _controleur.stream;
  }

  /// Bascule l'etat du reseau en cours de test.
  void basculer({required bool horsLigne}) {
    horsLigneRendu = horsLigne;
    _controleur.add(horsLigne);
  }

  /// Ferme le flux.
  Future<void> fermer() => _controleur.close();
}

/// Un catalogue qui echoue.
///
/// Une absence n'est pas un echec : ce faux sert a mesurer le second cas, que
/// l'ecran doit distinguer du premier.
class CatalogueEnEchec implements PortCatalogue {
  @override
  Future<List<LibraryResource>> tous({FiltreCatalogue? filtre}) =>
      Future<List<LibraryResource>>.error(
        const EchecCatalogue('lecture refusee'),
      );

  @override
  Future<List<LibraryResource>> recents({int limite = 10}) =>
      Future<List<LibraryResource>>.error(
        const EchecCatalogue('lecture refusee'),
      );

  @override
  Future<List<LibraryResource>> pourGroupe(String groupeId) =>
      Future<List<LibraryResource>>.error(
        const EchecCatalogue('lecture refusee'),
      );

  @override
  Future<LibraryResource?> parId(String resourceId) =>
      Future<LibraryResource?>.error(const EchecCatalogue('lecture refusee'));

  @override
  Future<List<LibraryResource>> rechercher(
    String requete, {
    FiltreCatalogue? filtre,
  }) => Future<List<LibraryResource>>.error(
    const EchecCatalogue('lecture refusee'),
  );

  @override
  Future<ReprisLecture?> derniereLecture() =>
      Future<ReprisLecture?>.error(const EchecCatalogue('lecture refusee'));

  @override
  Future<List<RayonBibliotheque>> rayons() =>
      Future<List<RayonBibliotheque>>.error(
        const EchecCatalogue('lecture refusee'),
      );
}

/// Un catalogue dont SEULE la lecture par groupe echoue.
///
/// C'est le comportement exact du serveur : `ressources_du_groupe`
/// (migration 0033) leve `insufficient_privilege` sur un groupe qui n'est pas
/// celui de l'appelant, la ou les autres lectures rendent simplement ce que
/// l'appelant voit. Le groupe venant de l'adresse, cette valeur est
/// falsifiable : ce double sert a mesurer ce qui reste debout quand elle l'est.
class CatalogueGroupeRefuse implements PortCatalogue {
  /// Cree le double, avec le catalogue que voient les autres lectures.
  CatalogueGroupeRefuse({
    List<LibraryResource> ressources = const <LibraryResource>[],
    List<String> recents = const <String>[],
    ReprisLecture? reprise,
  }) : _vu = CatalogueLocal(
         ressources: ressources,
         ordreRecents: recents,
         reprise: reprise,
       );

  final CatalogueLocal _vu;

  @override
  Future<List<LibraryResource>> pourGroupe(String groupeId) =>
      Future<List<LibraryResource>>.error(
        const EchecCatalogue('insufficient_privilege'),
      );

  @override
  Future<List<LibraryResource>> tous({FiltreCatalogue? filtre}) =>
      _vu.tous(filtre: filtre);

  @override
  Future<List<LibraryResource>> recents({int limite = 10}) =>
      _vu.recents(limite: limite);

  @override
  Future<LibraryResource?> parId(String resourceId) => _vu.parId(resourceId);

  @override
  Future<List<LibraryResource>> rechercher(
    String requete, {
    FiltreCatalogue? filtre,
  }) => _vu.rechercher(requete, filtre: filtre);

  @override
  Future<ReprisLecture?> derniereLecture() => _vu.derniereLecture();

  @override
  Future<List<RayonBibliotheque>> rayons() => _vu.rayons();
}

/// Un enregistrement de fichier qui n'ouvre aucune boite de dialogue.
class FauxEnregistrementFichier implements PortEnregistrementFichier {
  /// Cree le faux.
  FauxEnregistrementFichier({this.destinationRendue = 'file:///copie.pdf'});

  /// Ce que le selecteur rendra. `null` simule une renonciation.
  String? destinationRendue;

  /// Les appels recus, pour verifier le nom et le type propose.
  final List<({String nom, String mime, int taille})> appels =
      <({String nom, String mime, int taille})>[];

  @override
  Future<String?> enregistrerCopie({
    required List<int> octets,
    required String nomFichierPropose,
    required String typeMime,
  }) async {
    appels.add((nom: nomFichierPropose, mime: typeMime, taille: octets.length));
    return destinationRendue;
  }
}

/// Une ressource de test.
///
/// Toutes les valeurs ont un defaut credible : un test ne dit que ce qui
/// compte pour lui, et le reste ne le distrait pas.
LibraryResource ressource({
  required String id,
  String? titre,
  String? titreCourt,
  TypeRessource type = TypeRessource.lecon,
  String langue = 'fr',
  String categorie = 'Tajwid',
  List<String> niveaux = const <String>['F1'],
  String? versionCourante = 'v1',
  String? couverture,
  String? edition,
  PolitiqueAcces acces = PolitiqueAcces.inscrits,
  PolitiqueOffline horsLigne = PolitiqueOffline.surDemande,
  Set<CapaciteRessource> capacites = const <CapaciteRessource>{
    CapaciteRessource.searchable,
    CapaciteRessource.supportsOffline,
    CapaciteRessource.presentableInClass,
  },
  String? description,
  String? lienExterne,
  String rayon = codeRayonCours,
  int ordre = 0,
  List<String> etapes = const <String>[],
  bool aVignette = false,
  List<String> tranches = tranchesToutes,
  String? lectureCoran,
  String? ecolePriere,
}) => LibraryResource(
  tranches: tranches,
  lectureCoran: lectureCoran,
  ecolePriere: ecolePriere,
  description: description,
  lienExterne: lienExterne,
  rayon: rayon,
  ordre: ordre,
  etapes: etapes,
  aVignette: aVignette,
  id: id,
  title: titre ?? 'Support $id',
  shortTitle: titreCourt ?? 'S $id',
  resourceType: type,
  language: langue,
  category: categorie,
  levelScope: niveaux,
  accessPolicy: acces,
  offlinePolicy: horsLigne,
  currentVersionId: versionCourante,
  coverAsset: couverture,
  edition: edition,
  capabilities: capacites,
);

/// Une version publiee de test.
ResourceVersion version({
  required String id,
  required String resourceId,
  int numero = 1,
  String? artefactId,
  StatutVersionRessource statut = StatutVersionRessource.publiee,
}) => ResourceVersion(
  id: id,
  resourceId: resourceId,
  numeroVersion: numero,
  statut: statut,
  publieeLeUtc: DateTime.utc(2026, 9, 1),
  downloadAssetId: artefactId,
);

/// Un artefact PDF de test.
DownloadAsset artefact({
  required String id,
  required String versionId,
  String cle = 'supports/demo.pdf',
  int taille = 1024,
}) => DownloadAsset(
  id: id,
  resourceVersionId: versionId,
  format: FormatArtefact.pdf,
  cleStockage: cle,
  tailleOctets: taille,
  origine: OrigineArtefact.importeTelQuel,
  creeLeUtc: DateTime.utc(2026, 9, 1),
);

/// Les versions publiees implicites d'un jeu de ressources.
///
/// Sans elles, une ressource qui declare `current_version_id` n'aurait aucune
/// version en face : l'etat hors ligne vaudrait `indisponible` pour tout le
/// catalogue, et chaque test devrait recopier la meme carte de versions. La
/// coherence du double est ici, pas dans chaque test.
Map<String, List<ResourceVersion>> versionsImplicites(
  List<LibraryResource> ressources,
) => <String, List<ResourceVersion>>{
  for (final LibraryResource r in ressources)
    if (r.currentVersionId != null)
      r.id: <ResourceVersion>[
        version(id: r.currentVersionId!, resourceId: r.id),
      ],
};

/// Le cablage complet d'un catalogue de test.
///
/// Une seule fonction pour les surcharges : chaque test qui composerait la
/// sienne finirait par en oublier une, et le provider reel irait alors chercher
/// un catalogue vide sans que rien ne le dise.
List<Override> surchargesCatalogue({
  List<LibraryResource> ressources = const <LibraryResource>[],
  Map<String, List<ResourceVersion>> versions =
      const <String, List<ResourceVersion>>{},
  Map<String, List<String>> assignations = const <String, List<String>>{},
  List<String> recents = const <String>[],
  ReprisLecture? reprise,
  Map<String, List<DownloadAsset>> artefacts =
      const <String, List<DownloadAsset>>{},
  Map<String, List<int>> octets = const <String, List<int>>{},
  CacheMedia? depot,
  ServiceReseau? reseau,
  PortCatalogue? catalogue,
  PortEnregistrementFichier? enregistrement,
  ArtefactsLocaux? depotArtefactsPropre,
  Map<String, EtatOffline>? etats,
}) {
  final ArtefactsLocaux depotArtefacts =
      depotArtefactsPropre ??
      ArtefactsLocaux(parVersion: artefacts, octetsParCle: octets);
  return <Override>[
    if (etats != null)
      portEtatOfflineProvider.overrideWithValue(EtatsFixes(etats)),
    portCatalogueProvider.overrideWithValue(
      catalogue ??
          CatalogueLocal(
            ressources: ressources,
            assignationsParGroupe: assignations,
            ordreRecents: recents,
            reprise: reprise,
          ),
    ),
    portVersionsRessourceProvider.overrideWithValue(
      VersionsLocales(
        parRessource: versions.isEmpty
            ? versionsImplicites(ressources)
            : versions,
      ),
    ),
    portTelechargementProvider.overrideWithValue(depotArtefacts),
    lecteurArtefactProvider.overrideWithValue(depotArtefacts),
    depotOctetsProvider.overrideWithValue(depot ?? FauxCacheMedia()),
    serviceReseauProvider.overrideWithValue(reseau ?? FauxServiceReseau()),
    portEnregistrementFichierProvider.overrideWithValue(
      enregistrement ?? FauxEnregistrementFichier(),
    ),
  ];
}

/// Des etats hors ligne donnes ; un document absent reste « a telecharger ».
class EtatsFixes implements PortEtatOffline {
  /// Cree les etats.
  EtatsFixes(this._etats);

  final Map<String, EtatOffline> _etats;

  @override
  Future<EtatOffline> etatDe(String resourceId) async =>
      _etats[resourceId] ?? EtatOffline.aTelecharger;

  @override
  Stream<EtatOffline> suivre(String resourceId) async* {
    yield await etatDe(resourceId);
  }

  @override
  Future<void> demanderTelechargement(String resourceId) async {}

  @override
  Future<void> libererCache(String resourceId) async {}
}
