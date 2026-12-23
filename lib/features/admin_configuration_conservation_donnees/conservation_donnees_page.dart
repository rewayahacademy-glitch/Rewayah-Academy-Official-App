import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/config_edition.dart';
import '../../core/admin/service_configuration.dart';
import '../../core/capacites/port_politique_revue_kyc.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/sous_navigation_domaine.dart';

/// Deux delais aujourd'hui : les enregistrements de seance
/// (`recording_retention_days`) et les documents d'identite deposes
/// (`kyc_retention_days`, comptes depuis la verification) et l'effacement de nuit
/// qui les fait respecter (migration `20261226200000`), plus le delai de reflexion avant le traitement d'une
/// demande de suppression de compte (`compte.suppression_delai_jours`,
/// migration `20261018150000`).
class ConservationDonneesPage extends ConsumerWidget {
  /// Cree l'ecran de conservation des donnees.
  const ConservationDonneesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<ValeurConfig>> valeurs = ref.watch(
      valeursConservationDonneesProvider,
    );

    return PageShell(
      titre: t.admin.conservationDonnees.titre,
      entete: SousNavigationDomaine(
        onglets: ongletsConfiguration(
          politiqueRevueKyc: ref.watch(peutReglerPolitiqueKycProvider),
        ),
        indexActif: 2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(t.admin.conservationDonnees.intro, style: textes.bodyMedium),
          Ecart.vXl,
          switch (valeurs) {
            AsyncValue<List<ValeurConfig>>(hasValue: true) => _Corps(
              valeurs: valeurs.requireValue,
              effacement: ref.watch(etatEffacementProvider).value,
              onEcrit: () {
                ref.invalidate(valeursConservationDonneesProvider);
                ref.invalidate(etatEffacementProvider);
              },
            ),
            AsyncValue<List<ValeurConfig>>(hasError: true) => EmptyState(
              message: t.admin.conservationDonnees.erreur,
              icone: AppIcons.avertissement,
              libelleAction: t.commun.reessayer,
              onAction: () =>
                  ref.invalidate(valeursConservationDonneesProvider),
            ),
            _ => const Skeleton.liste(lignes: 2),
          },
        ],
      ),
    );
  }
}

class _Corps extends StatelessWidget {
  const _Corps({
    required this.valeurs,
    required this.effacement,
    required this.onEcrit,
  });

  final List<ValeurConfig> valeurs;

  /// `null` : pas encore lu, ou serveur sans l'effacement.
  final EtatEffacement? effacement;
  final VoidCallback onEcrit;

  @override
  Widget build(BuildContext context) {
    final Map<String, int> v = <String, int>{
      for (final ValeurConfig c in valeurs) c.cle: c.versEntier,
    };
    final bool effacementActif = valeurs.any(
      (ValeurConfig c) => c.cle == cleEffacementActif && c.versBooleen,
    );
    String erreurEcriture(String message) =>
        t.admin.conservationDonnees.erreurEcriture(message: message);

    return CarteLignes(
      lignes: <Widget>[
        ConfigLigneEntiere(
          titre: t.admin.conservationDonnees.enregistrements,
          description: t.admin.conservationDonnees.enregistrementsDetail,
          cle: 'recording_retention_days',
          valeur: v['recording_retention_days'] ?? 0,
          affichage: (int n) => LibellesGroupe.valeurSeule(
            t.admin.conservationDonnees.uniteJours(n: n),
          ),
          champValeur: t.admin.conservationDonnees.champValeur,
          envoyer: t.admin.conservationDonnees.envoyer,
          valeurInvalide: t.admin.conservationDonnees.valeurInvalide,
          erreurEcriture: erreurEcriture,
          onEcrit: onEcrit,
        ),
        ConfigLigneEntiere(
          titre: t.admin.conservationDonnees.documentsIdentite,
          description: t.admin.conservationDonnees.documentsIdentiteDetail,
          cle: 'kyc_retention_days',
          valeur: v['kyc_retention_days'] ?? 0,
          affichage: (int n) => LibellesGroupe.valeurSeule(
            t.admin.conservationDonnees.uniteJours(n: n),
          ),
          champValeur: t.admin.conservationDonnees.champValeur,
          envoyer: t.admin.conservationDonnees.envoyer,
          valeurInvalide: t.admin.conservationDonnees.valeurInvalide,
          erreurEcriture: erreurEcriture,
          onEcrit: onEcrit,
        ),
        if (effacement case final EtatEffacement e)
          ConfigLigneBooleenne(
            titre: t.admin.conservationDonnees.effacement,
            description: <String>[
              if (effacementActif)
                t.admin.conservationDonnees.effacementActif
              else
                t.admin.conservationDonnees.effacementEteint,
              if (e.dus > 0)
                t.admin.conservationDonnees.effacementDus(n: e.dus),
              if (e.attenteTropLongue > 0)
                t.admin.conservationDonnees.effacementAttente(
                  n: e.attenteTropLongue,
                ),
            ].join(' '),
            cle: cleEffacementActif,
            valeur: effacementActif,
            erreurEcriture: erreurEcriture,
            onEcrit: onEcrit,
          ),
        ConfigLigneEntiere(
          titre: t.admin.conservationDonnees.suppressionCompte,
          description: t.admin.conservationDonnees.suppressionCompteDetail,
          cle: 'compte.suppression_delai_jours',
          valeur: v['compte.suppression_delai_jours'] ?? 0,
          affichage: (int n) => LibellesGroupe.valeurSeule(
            t.admin.conservationDonnees.uniteJours(n: n),
          ),
          champValeur: t.admin.conservationDonnees.champValeur,
          envoyer: t.admin.conservationDonnees.envoyer,
          valeurInvalide: t.admin.conservationDonnees.valeurInvalide,
          erreurEcriture: erreurEcriture,
          onEcrit: onEcrit,
        ),
      ],
    );
  }
}
