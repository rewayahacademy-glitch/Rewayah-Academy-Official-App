// Le document ouvert par l'enseignant et son partage avec la classe.
//
//
// Le document s'ouvre pour l'enseignant seul, au centre de la salle. Une
// capsule accrochee au document dit l'etat du partage et porte le seul geste
// utile : au telephone juste au-dessus de la barre d'actions (elle s'efface et
// revient avec elle), sur ordinateur en tete de la colonne, sous le titre du
// document.
//
// Ce fichier est pur : l'etat se calcule a un seul endroit ([etatPartage]), le
// tiroir et la Bibliotheque ne font que le dire. La salle (`salle_page.dart`)
// tient la page lue par l'enseignant et envoie les gestes par le canal de la
// visio.

import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';

/// Les etats du partage d'un document ouvert par l'enseignant.
enum EtatPartage {
  /// Le document est ouvert pour l'enseignant seul : la classe ne voit rien
  /// de ce document.
  pourMoiSeul,

  /// Le partage part : aucun geste le temps de l'envoi.
  envoi,

  /// Un tour de page part, et l'enseignant est deja a la page ou la classe va :
  /// on ne dit pas qu'elle y est tant que l'envoi n'a pas repondu. « Cacher »
  /// reste.
  enRoute,

  /// La classe voit la page que l'enseignant regarde.
  partage,

  /// La classe voit une autre page de ce document.
  ecart,

  /// L'enseignant a cache la page a la classe ; il la garde ouverte.
  cache,

  /// L'envoi n'a pas ete confirme (droit refuse, delai, panne) : la classe
  /// ne voit peut-etre pas la page.
  echec,

  /// Ce document ne se partage pas encore en classe : il se lit seulement.
  nonPartageable,
}

/// LA regle de l'etat du partage, a un seul endroit.
///
/// [supportMoi] et [pageMoi] : le document et la page que l'enseignant
/// regarde ; [supportClasse] et [pageClasse] : ce que la classe voit (`null` :
/// rien). [envoi], [enRoute] (la classe va a la page de l'enseignant), [echec]
/// et [cache] viennent de la salle, dans cet ordre de priorite.
EtatPartage etatPartage({
  required String supportMoi,
  required int pageMoi,
  required String? supportClasse,
  required int? pageClasse,
  required bool partageable,
  bool envoi = false,
  bool enRoute = false,
  bool echec = false,
  bool cache = false,
}) {
  if (!partageable) return EtatPartage.nonPartageable;
  if (envoi) return EtatPartage.envoi;
  if (enRoute) return EtatPartage.enRoute;
  if (echec) return EtatPartage.echec;
  if (cache) return EtatPartage.cache;
  if (supportClasse != null && supportClasse == supportMoi) {
    return pageClasse == pageMoi ? EtatPartage.partage : EtatPartage.ecart;
  }
  return EtatPartage.pourMoiSeul;
}

/// Le partage du document ouvert par l'enseignant, tel que la capsule le dit.
@immutable
class PartageSupport {
  /// Cree l'etat du partage.
  const PartageSupport({
    required this.etat,
    required this.pageMoi,
    this.pageClasse,
    this.onPartager,
    this.onCacher,
    this.onRevenirClasse,
  });

  /// L'etat ([etatPartage]).
  final EtatPartage etat;

  /// La page que l'enseignant regarde.
  final int pageMoi;

  /// La page que la classe voit, ou `null`.
  final int? pageClasse;

  /// Partager la page regardee : « Partager », « Montrer », « Amener la
  /// classe ici », « Reessayer ». `null` sans le droit de presenter.
  final VoidCallback? onPartager;

  /// « Cacher » : la classe ne voit plus la page ; l'enseignant la garde.
  final VoidCallback? onCacher;

  /// L'ecart : revenir a la page que la classe voit (appui long).
  final VoidCallback? onRevenirClasse;

  /// La phrase a dire a la place de « La classe voit la page 7 » quand on n'en
  /// est pas sur (un envoi sans reponse, ou refuse) ; `null` : on l'est.
  String? get reserve => switch (etat) {
    EtatPartage.envoi || EtatPartage.enRoute || EtatPartage.echec => phrase,
    _ => null,
  };

  /// Le geste de la capsule dans cet etat, ou `null` quand il n'y en a pas.
  ({String libelle, String semantique, VoidCallback onPress})? get geste {
    final VoidCallback? partager = onPartager;
    final VoidCallback? cacher = onCacher;
    return switch (etat) {
      EtatPartage.pourMoiSeul when partager != null => (
        libelle: t.salle.partage.partager,
        semantique: t.salle.partage.partagerSemantique(page: pageMoi),
        onPress: partager,
      ),
      EtatPartage.partage || EtatPartage.enRoute when cacher != null => (
        libelle: t.salle.partage.cacher,
        semantique: t.salle.partage.cacherSemantique(page: pageMoi),
        onPress: cacher,
      ),
      EtatPartage.ecart when partager != null => (
        libelle: t.salle.partage.amener,
        semantique: t.salle.partage.amenerSemantique(page: pageMoi),
        onPress: partager,
      ),
      EtatPartage.cache when partager != null => (
        libelle: t.salle.partage.montrer,
        semantique: t.salle.partage.montrerSemantique(page: pageMoi),
        onPress: partager,
      ),
      EtatPartage.echec when partager != null => (
        libelle: t.commun.reessayer,
        semantique: t.salle.partage.reessayerSemantique(page: pageMoi),
        onPress: partager,
      ),
      _ => null,
    };
  }

  /// La phrase de l'etat.
  String get phrase => switch (etat) {
    EtatPartage.pourMoiSeul => t.salle.partage.pourMoiSeul,
    EtatPartage.envoi || EtatPartage.enRoute => t.salle.partage.envoi,
    EtatPartage.partage => t.salle.partage.partage(page: pageMoi),
    EtatPartage.ecart => t.salle.partage.ecart(
      classe: pageClasse ?? pageMoi,
      moi: pageMoi,
    ),
    EtatPartage.cache => t.salle.partage.cache,
    EtatPartage.echec => t.salle.partage.echec,
    EtatPartage.nonPartageable => t.salle.partage.nonPartageable,
  };

  @override
  bool operator ==(Object other) =>
      other is PartageSupport &&
      other.etat == etat &&
      other.pageMoi == pageMoi &&
      other.pageClasse == pageClasse;

  @override
  int get hashCode => Object.hash(etat, pageMoi, pageClasse);
}
