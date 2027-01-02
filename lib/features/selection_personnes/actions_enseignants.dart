// « Supprimer » pour des enseignants ou des candidats
// coches. Leurs listes ne portent pas l'identifiant du compte : il se retrouve
// par la reference du dossier, comme dans la page Comptes.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin/service_comptes.dart'
    show CompteAdmin, comptesProvider;
import '../../core/enseignants/modeles_enseignants.dart';
import '../../core/i18n/strings.g.dart';
import '../admin_candidature/references_dossiers.dart';
import '../admin_candidatures/libelles_candidatures.dart' show nomAffiche;
import '../admin_comptes/gestes_compte.dart' show profilsAvecDossierPossible;
import 'actions_groupees.dart';

/// Les comptes de ces [enseignants], et ceux dont le dossier n'est relie a
/// aucun compte. Leve si les comptes ou leurs dossiers ne se lisent pas : on ne
/// dit jamais « sans compte » faute d'avoir lu.
Future<({List<CompteAdmin> comptes, List<Exclue> sans})> comptesDesEnseignants(
  WidgetRef ref,
  List<LigneEnseignant> enseignants,
) async {
  final ProviderSubscription<AsyncValue<List<CompteAdmin>>> ecoute = ref
      .listenManual(comptesProvider, (_, _) {});
  ProviderSubscription<AsyncValue<Map<String, String>>>? ecouteDossiers;
  try {
    final List<CompteAdmin> comptes = await ref.read(comptesProvider.future);
    final ProfilsDemandes demande = profilsAvecDossierPossible(comptes);
    ecouteDossiers = ref.listenManual(
      referencesDossiersProvider(demande),
      (_, _) {},
    );
    final Map<String, String> references = await ref.read(
      referencesDossiersProvider(demande).future,
    );
    if (references.isEmpty && demande.profils.isNotEmpty) {
      throw StateError('references des dossiers non lues');
    }
    final Map<String, CompteAdmin> parReference = <String, CompteAdmin>{
      for (final CompteAdmin c in comptes)
        if (references[c.profilId] case final String r) r: c,
    };
    return (
      comptes: <CompteAdmin>[
        for (final LigneEnseignant l in enseignants)
          ?parReference[l.dossier.reference],
      ],
      sans: <Exclue>[
        for (final LigneEnseignant l in enseignants)
          if (!parReference.containsKey(l.dossier.reference))
            (nom: nomAffiche(l.dossier), raison: t.choisir.raisons.sansCompte),
      ],
    );
  } finally {
    ecoute.close();
    ecouteDossiers?.close();
  }
}
