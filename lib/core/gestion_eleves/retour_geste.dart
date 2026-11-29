// V1-GESTES-SUITE (29/11/2026) : la phrase de confirmation d'un geste fait sur
// une page qui disparait avec lui (le dossier d'un eleve dont le profil vient
// d'etre retire), dite par la page ou l'ecran arrive (la page de la famille).
//
// En memoire seulement : la page d'arrivee la prend une fois, et elle est
// effacee. Jamais dans l'adresse : recharger la page ne la redit pas.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Une phrase a dire en arrivant sur [adresse].
@immutable
class RetourGeste {
  /// Cree le retour.
  const RetourGeste({required this.adresse, required this.phrase});

  /// L'adresse de la page qui dit la phrase.
  final String adresse;

  /// La phrase de confirmation, deja traduite.
  final String phrase;
}

/// La phrase en attente, ou `null`.
class RetourGesteControleur extends Notifier<RetourGeste?> {
  @override
  RetourGeste? build() => null;

  /// Pose la phrase a dire en arrivant sur son adresse (remplace la
  /// precedente).
  void poser(RetourGeste retour) => state = retour;

  /// Rend la phrase destinee a [adresse] et l'efface, ou `null` si aucune
  /// phrase n'attend cette page.
  String? prendre(String adresse) {
    final RetourGeste? r = state;
    if (r == null || r.adresse != adresse) {
      return null;
    }
    state = null;
    return r.phrase;
  }
}

/// La phrase de confirmation laissee par un geste a la page d'arrivee.
final NotifierProvider<RetourGesteControleur, RetourGeste?>
retourGesteProvider = NotifierProvider<RetourGesteControleur, RetourGeste?>(
  RetourGesteControleur.new,
);
