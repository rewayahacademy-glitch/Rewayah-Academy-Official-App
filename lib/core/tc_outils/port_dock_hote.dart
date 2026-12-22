import 'package:flutter/foundation.dart';

import '../tc_bibliotheque/content_position.dart';
import '../tc_bibliotheque/library_resource.dart';
import '../tc_etat_partage/shared_content_state.dart' show ModeAffichagePartage;
import 'ancrage_annotation.dart';

/// Les sept outils du Teaching Dock, dans l'ordre de la spec (section 8).
enum OutilDock {
  /// Ouvre la Bibliotheque de l'hote. **Une seule Bibliotheque** (D-20) : le
  /// dock ne la possede pas, il la demande.
  bibliotheque,

  /// Met une plage au centre et reduit le chrome.
  focus,

  /// Associe une intention pedagogique a une plage.
  marquer,

  /// Cache une plage pour la recitation, avec revelation controlee.
  masquer,

  /// Ecrit sur la couche d'annotation.
  stylet,

  /// Indication ephemere, non persistante.
  pointeur,

  /// Cree un travail a preparer depuis la selection.
  revision,
}

/// Le support que l'hote presente en ce moment.
@immutable
class SupportPresente {
  /// Declare le support courant.
  const SupportPresente({
    required this.resourceId,
    required this.capacites,
    required this.modeAffichage,
    this.resourceVersionId,
    this.blocs = CarteDesBlocs.vide,
    this.ancrageCadre,
  });

  /// La ressource presentee.
  final String resourceId;

  /// La version presentee, quand elle est connue.
  final String? resourceVersionId;

  /// Ce que le support sait faire. **La seule source du comportement offert.**
  final Set<CapaciteRessource> capacites;

  /// Comment il est rendu : page figee, verset reflowable, focus.
  final ModeAffichagePartage modeAffichage;

  /// La geometrie courante des blocs ancrables, pour poser et resoudre les
  /// annotations. Vide tant que l'hote ne la fournit pas : la couche
  /// d'annotation ne peint alors rien, plutot qu'au mauvais endroit.
  final CarteDesBlocs blocs;

  /// Ce que le cadre affiche, en termes **spatiaux** : la page courante, ou une
  /// fraction du support. C'est l'ancrage de repli d'un trait pose la ou aucun
  /// bloc de texte ne se trouve -- une fleche dans la marge, une accolade entre
  /// deux lignes.
  ///
  /// `null` quand l'hote ne sait pas nommer spatialement ce qu'il montre : on
  /// ne devine alors pas, et un trait hors bloc n'est simplement pas pose.
  final ContentPosition? ancrageCadre;
}

/// Ce que l'hote sait de la classe autour du support.
///
/// Trois faits, et aucun de plus : le dock n'a pas besoin d'en savoir
/// davantage, et surtout pas de la moindre donnee de famille.
@immutable
class ContexteDock {
  /// Declare le contexte courant.
  const ContexteDock({this.groupeId, this.sessionId, this.profilId});

  /// Le groupe, quand le support est ouvert dans un groupe. Sans lui, aucun
  /// travail a preparer ne peut etre pose : une assignation appartient a un
  /// groupe.
  final String? groupeId;

  /// La seance, quand le support est ouvert en classe. `null` hors classe :
  /// les couches d'annotation sont alors personnelles.
  final String? sessionId;

  /// Le profil qui manipule les outils. Auteur des couches, emetteur des
  /// evenements.
  final String? profilId;

  /// Vrai quand le support est ouvert dans une classe en cours.
  bool get enClasse => sessionId != null;
}
