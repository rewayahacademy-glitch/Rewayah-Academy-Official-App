// Ce que l'enseignant avait ecrit dans l'ancien cahier d'une seance deja close :
// a relire, jamais a changer. Les mots sont ceux que la direction lit du meme
// cahier (`PartagePedagogiqueSupabase.rubriquesEvaluation`).

import 'package:flutter/material.dart';

import '../../core/capacites/partage_pedagogique_supabase.dart';
import '../../core/capacites/port_partage_pedagogique.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/section_header.dart';

/// Ce que l'ancien cahier [ancien] dit de l'eleve [eleveId], une ligne par
/// rubrique ; nul s'il n'en dit rien.
String? ditDeLEleve(Map<String, Object?>? ancien, String? eleveId) {
  final Object? eleves = ancien?['eleves'];
  if (eleves is! List || eleveId == null) return null;
  final List<String> lignes = <String>[];
  for (final Object? brut in eleves) {
    if (brut is! Map || brut['student_id'] != eleveId) continue;
    final Map<String, dynamic> eleve = brut.cast<String, dynamic>();
    // Une valeur que l'application ne sait pas nommer ne ferme pas la page.
    for (final MapEntry<String, dynamic> e in eleve.entries) {
      List<RubriqueInterne> rubriques;
      try {
        rubriques = PartagePedagogiqueSupabase.rubriquesEvaluation(
          <String, dynamic>{e.key: e.value},
        );
      } on Object {
        continue;
      }
      for (final RubriqueInterne r in rubriques) {
        lignes.add(t.commun.filtres.axeValeur(axe: r.libelle, valeur: r.texte));
      }
    }
    final Object? motif = eleve['motif_exception'];
    if (motif is String && motif.trim().isNotEmpty) {
      lignes.add(
        t.commun.filtres.axeValeur(
          axe: t.admin.groupes.cahiers.rubriqueMotif,
          valeur: motif.trim(),
        ),
      );
    }
  }
  return lignes.isEmpty ? null : lignes.join('\n');
}

/// Ce que l'ancien cahier disait de toute la classe.
class AncienCahierLu extends StatelessWidget {
  /// Cree le bloc.
  const AncienCahierLu({required this.ancien, super.key});

  /// Le cahier, tel que le serveur l'a garde.
  final Map<String, Object?> ancien;

  @override
  Widget build(BuildContext context) {
    final String? arret = switch ((
      ancien['position_reprise'],
      ancien['page_reprise'],
    )) {
      (final String ou, _) when ou.trim().isNotEmpty => ou.trim(),
      (_, final num page) => t.pointSeance.arretLu(page: '${page.toInt()}'),
      _ => null,
    };
    final Object? note = ancien['note_groupe'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (arret != null) ...<Widget>[
          SectionHeader(titre: t.pointSeance.arretTitre),
          Ecart.vSm,
          Text(arret, key: const ValueKey<String>('ancien-cahier-arret')),
          Ecart.vXl,
        ],
        if (note is String && note.trim().isNotEmpty) ...<Widget>[
          Text(t.historiqueSeances.noteDe(note: note.trim())),
          Ecart.vXl,
        ],
      ],
    );
  }
}
