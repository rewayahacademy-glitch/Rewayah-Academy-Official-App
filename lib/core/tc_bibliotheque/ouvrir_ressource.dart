// Toucher la couverture d'un document l'ouvre (directeur, 23/12/2026 : « on
// clique sur une couverture et c'est ouvert »).
//
// Un seul chemin pour la Bibliotheque de l'enseignant et celle de l'eleve. Ce
// qui ne peut pas s'ouvrir d'un toucher rend « faux » : l'ecran montre alors la
// page du document, qui dit pourquoi et propose le geste suivant. C'est aussi
// la que tombe un document que le serveur refuse (droit absent, support payant
// non achete) : aucun document ne s'ouvre sans son accord.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../livres_classe/livre_classe.dart';
import '../reseau/service_reseau.dart';
import '../tc_telechargement/port_telechargement.dart';
import 'carnet_lecture.dart';
import 'donnees_catalogue.dart' show portTelechargementProvider;
import 'library_resource.dart';
import 'ma_lecture.dart';
import 'ouvreur_onglet.dart';

/// Vrai pour un document qui a son lecteur dans l'application (un livre de
/// classe) : son adresse l'ouvre tout de suite, sans fichier ni nouvel onglet.
final Provider<bool Function(String resourceId)> aSonLecteurProvider =
    Provider<bool Function(String)>(
      (Ref _) =>
          (String id) => LivreClasse.deRessource(id) != null,
    );

/// Vrai pour un type qui se lit par un lien de lecture court. Une image se lit
/// sur la page du document ; un lien externe et une video demandent d'abord
/// l'accord de quitter l'application : tous passent par cette page.
bool lisibleParLien(TypeRessource type) => switch (type) {
  TypeRessource.pdf ||
  TypeRessource.texteStructure ||
  TypeRessource.lecon ||
  TypeRessource.audio => true,
  TypeRessource.quran ||
  TypeRessource.image ||
  TypeRessource.video ||
  TypeRessource.lienExterne => false,
};

/// Pourquoi un document ne s'est pas ouvert.
enum EchecOuverture {
  /// L'appareil est hors ligne : aucune demande n'est partie.
  horsLigne,

  /// Le navigateur a bloque l'onglet.
  bloque,

  /// Le serveur refuse ce document (droit absent, support non achete).
  indisponible,

  /// La demande n'a pas abouti (reseau, panne).
  echec,
}

/// La cause du dernier document qui ne s'est pas ouvert d'un toucher : posee
/// par [ouvrirVersion], prise une seule fois par la page du document, qui la
/// dit.
class CauseOuverture {
  String? _versionId;
  EchecOuverture? _cause;

  /// Garde [cause] pour la page de [versionId].
  void poser(String versionId, EchecOuverture cause) {
    _versionId = versionId;
    _cause = cause;
  }

  /// La cause pour [versionId], ou `null` ; elle ne se lit qu'une fois.
  EchecOuverture? prendre(String versionId) {
    final EchecOuverture? cause = _versionId == versionId ? _cause : null;
    _versionId = null;
    _cause = null;
    return cause;
  }
}

/// La cause en attente de sa page.
final Provider<CauseOuverture> causeOuvertureProvider =
    Provider<CauseOuverture>((Ref _) => CauseOuverture());

/// Ouvre la version [versionId] du document [ressource] dans un nouvel onglet ;
/// faux quand elle ne s'est pas ouverte : la page du document prend la suite et
/// dit la cause ([causeOuvertureProvider]).
///
/// Ouvert ailleurs, le document ne dit pas ou l'on en est : on retient qu'il a
/// ete ouvert, et quand.
Future<bool> ouvrirVersion(
  WidgetRef ref,
  String versionId, {
  required String ressource,
}) async {
  final OuvreurOnglet? ouvreur = ref.read(ouvreurOngletProvider);
  final PortTelechargement port = ref.read(portTelechargementProvider);
  if (ouvreur == null || !port.lienLectureServi) return false;
  final CauseOuverture causes = ref.read(causeOuvertureProvider);
  bool rate(EchecOuverture cause) {
    causes.poser(versionId, cause);
    return false;
  }

  if (ref.read(horsLigneProvider).value ?? false) {
    return rate(EchecOuverture.horsLigne);
  }
  final LectureOuverte lecture = ref
      .read(carnetLectureProvider.notifier)
      .ouvrir(ressource, avecPage: false);
  PlaceLecture? ouvert;
  bool reussi() {
    lecture.tourner();
    ouvert = PlaceLecture(ressource: ressource, le: DateTime.now());
    return true;
  }

  // Sous le doigt, avant toute attente.
  final OngletEnAttente? onglet = ref.read(ongletEnAttenteProvider)();
  try {
    final Uri lien = await port.lienLecture(versionId);
    if (onglet == null) {
      return ouvreur(lien) ? reussi() : rate(EchecOuverture.bloque);
    }
    onglet.mener(lien);
    return reussi();
  } on EchecArtefact {
    onglet?.fermer();
    return rate(EchecOuverture.indisponible);
  } on Object {
    onglet?.fermer();
    return rate(EchecOuverture.echec);
  } finally {
    lecture.fermer(ouvert);
  }
}
