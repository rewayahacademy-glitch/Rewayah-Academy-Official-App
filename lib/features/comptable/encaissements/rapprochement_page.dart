// Rapprochement et remboursements.
//
// Etats : automatique, a verifier, rapproche, conflit, sans correspondance,
// doublon potentiel. Journal par operation sans inventer d'audit. Lit
// `portRapprochementProvider` et les remboursements de
// `portEncaissementsProvider` ; sans source (`CapaciteIndisponible`), la page
// reste « en preparation ».

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/capacites/capacite_indisponible.dart';
import '../../../core/capacites/port_rapprochement.dart';
import '../../../core/comptable/navigation_comptable.dart';
import '../../../core/comptable/onglets_comptable_ouverts.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/widgets/bascule_montants.dart';
import '../../../core/widgets/page_shell.dart';
import '../../../core/widgets/sous_navigation_domaine.dart';
import 'commun_encaissements.dart';
import 'rapprochement/donnees_rapprochement.dart';
import 'rapprochement/espace_rapprochement.dart';

/// L'espace de rapprochement, onglet « Rapprochement » de Tresorerie.
class RapprochementPage extends ConsumerWidget {
  /// Cree la page.
  const RapprochementPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = t.comptable.encaissements;
    final AsyncValue<List<ElementRapprochement>> valeur = ref.watch(
      elementsRapprochementProvider,
    );
    final bool sansSource =
        valeur.hasError && valeur.error is CapaciteIndisponible;
    return PageShell(
      titre: e.rapprochementTitre,
      sousTitre: e.rapprochementSousTitre,
      entete: SousNavigationDomaine.depuis(
        ongletsComptableOuverts(
          ref,
          ongletsTresorerieComptable(),
          indexActif: 2,
        ),
      ),
      actionsEntete: const <Widget>[BasculeMontants(avecEtat: true)],
      child: sansSource
          ? const EnPreparationComptable()
          : BlocEncaissements<List<ElementRapprochement>>(
              valeur: valeur,
              onReessayer: () => ref.invalidate(elementsRapprochementProvider),
              // L'espace dit lui-meme « rien a rapprocher » et garde
              // l'acces aux remboursements.
              estVide: (List<ElementRapprochement> _) => false,
              construire: (List<ElementRapprochement> elements) =>
                  ReconciliationWorkspace(
                    elements: elements,
                    panneau: composeEnPanneau(context),
                  ),
            ),
    );
  }
}
