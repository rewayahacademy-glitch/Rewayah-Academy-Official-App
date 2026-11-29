// La liste d'avant reste a l'ecran pendant qu'une recherche ou un filtre
// recharge (GESTION-ELEVES, V1-RECHERCHE-LISTES, directeur, 29/11/2026 : « quand
// je tape 2 ou 3 lettres, la recherche se lance elle-meme et ca recharge la page
// entiere sans que j'aie fini »).
//
// Une requete qui change est une autre cle de fournisseur : sa premiere lecture
// n'a pas de valeur, et le bloc asynchrone affichait le squelette de la page
// entiere, champ de recherche compris (le champ etait detruit, le clavier se
// fermait, la liste sautait). Ici, apres une premiere lecture, la derniere valeur
// reste affichee ; [BarreRechargement] dit que ca charge, en une ligne fine.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_spacing.dart';

/// Garde la derniere valeur lue d'une liste, et dit si elle est en train d'etre
/// remplacee.
///
/// Se pose en champ de l'etat de l'ecran : `final DerniereLecture<X> _lecture`.
class DerniereLecture<T> {
  T? _derniere;
  bool _recharge = false;

  /// Vrai quand la valeur rendue par [lire] est celle d'avant, en attente de la
  /// nouvelle.
  bool get recharge => _recharge;

  /// La valeur a afficher : la lecture elle-meme, ou, pendant le chargement
  /// d'une autre requete, la derniere valeur lue. Une erreur n'est jamais
  /// masquee, et la premiere lecture garde son squelette.
  AsyncValue<T> lire(AsyncValue<T> lecture) {
    if (lecture.hasValue) {
      _derniere = lecture.requireValue;
      _recharge = lecture.isLoading;
      return lecture;
    }
    final T? avant = _derniere;
    if (!lecture.hasError && avant != null) {
      _recharge = true;
      return AsyncData<T>(avant);
    }
    _recharge = false;
    return lecture;
  }
}

/// La ligne fine qui dit qu'une liste se recharge. Sa place est toujours
/// reservee : la liste ne bouge pas quand elle apparait ou disparait.
class BarreRechargement extends StatelessWidget {
  /// Cree la barre.
  const BarreRechargement({required this.actif, super.key});

  /// Vrai pendant le chargement.
  final bool actif;

  /// La hauteur reservee.
  static const double hauteur = AppSpacing.xs;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: hauteur,
      child: actif
          ? const LinearProgressIndicator(
              key: ValueKey<String>('barre-rechargement'),
              minHeight: hauteur,
            )
          : null,
    ),
  );
}
