// Une rubrique des reglages : quelques groupes courts, une phrase et sa valeur
// par ligne. Ce qui se regle sur une autre page y mene, sans le redire ici.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/reglages/port_reglages.dart';
import '../../core/admin/reglages/reglage.dart';
import '../../core/capacites/port_politique_revue_kyc.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import 'ligne_reglage.dart';
import 'reglages_page.dart';

/// La page d'une rubrique.
class RubriqueReglagesPage extends ConsumerWidget {
  /// Cree la page.
  const RubriqueReglagesPage({
    required this.rubrique,
    required this.onRetour,
    super.key,
  });

  /// La rubrique.
  final RubriqueReglages rubrique;

  /// La fleche.
  final VoidCallback onRetour;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.admin.reglages;
    final List<({String libelle, String chemin})> liens = liensDeLaRubrique(
      rubrique,
      politiqueKyc:
          rubrique == RubriqueReglages.securite &&
          ref.watch(peutReglerPolitiqueKycProvider),
    );
    final AsyncValue<ValeursReglages> lecture = ref.watch(
      valeursReglagesProvider,
    );
    final ({String titre, List<Widget> lignes})? voisines = liens.isEmpty
        ? null
        : (
            titre: k.aussi,
            lignes: <Widget>[
              for (final ({String libelle, String chemin}) l in liens)
                SettingRow(
                  key: ValueKey<String>('reglages-lien-${l.chemin}'),
                  title: l.libelle,
                  lien: true,
                  onPress: () =>
                      unawaited(GoRouter.of(context).push<void>(l.chemin)),
                ),
            ],
          );
    return PageShell(
      titre: rubrique.textes.titre,
      onRetour: onRetour,
      mentionHorsLigne: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (rubrique == RubriqueReglages.avance) ...<Widget>[
            BandeauAttention(
              titre: rubrique.textes.contenu,
              message: k.avertissement,
            ),
            Ecart.vXl,
          ],
          BlocAsynchrone<ValeursReglages>(
            valeur: lecture,
            squelette: const Skeleton.liste(lignes: 6),
            titreEchec: k.erreur,
            onReessayer: () => ref.invalidate(valeursReglagesProvider),
            construire: (ValeursReglages v) => _Groupes(
              groupes: <({String titre, List<Widget> lignes})>[
                ..._groupes(v),
                ?voisines,
              ],
            ),
          ),
          // Ces pages s'ouvrent meme quand les valeurs n'ont pas pu etre lues.
          if (voisines != null &&
              lecture.hasError &&
              !lecture.hasValue) ...<Widget>[
            Ecart.vXl,
            _Groupe(titre: voisines.titre, lignes: voisines.lignes),
          ],
        ],
      ),
    );
  }

  List<({String titre, List<Widget> lignes})> _groupes(ValeursReglages v) {
    final Map<String, List<Widget>> parGroupe = <String, List<Widget>>{};
    for (final Reglage r in reglagesDe(rubrique)) {
      // Un serveur qui ne connait pas encore ce reglage ne le montre pas.
      if (!reglageMontre(r) || v.de(r) == null) continue;
      parGroupe
          .putIfAbsent(r.titreGroupe, () => <Widget>[])
          .add(LigneReglage(reglage: r, valeurs: v));
    }
    return <({String titre, List<Widget> lignes})>[
      for (final MapEntry<String, List<Widget>> e in parGroupe.entries)
        (titre: e.key, lignes: e.value),
    ];
  }
}

/// Les groupes, repartis sur deux colonnes de hauteur proche quand il y a la
/// place.
class _Groupes extends StatelessWidget {
  const _Groupes({required this.groupes});

  final List<({String titre, List<Widget> lignes})> groupes;

  @override
  Widget build(BuildContext context) {
    final int total = groupes.fold(
      0,
      (int n, ({String titre, List<Widget> lignes}) g) =>
          n + g.lignes.length + 1,
    );
    int cumul = 0;
    final List<Widget> debut = <Widget>[];
    final List<Widget> fin = <Widget>[];
    for (final ({String titre, List<Widget> lignes}) g in groupes) {
      final int poids = g.lignes.length + 1;
      (debut.isEmpty || (fin.isEmpty && cumul + poids / 2 <= total / 2)
              ? debut
              : fin)
          .add(_Groupe(titre: g.titre, lignes: g.lignes));
      cumul += poids;
    }
    return DeuxColonnes(debut: debut, fin: fin);
  }
}

class _Groupe extends StatelessWidget {
  const _Groupe({required this.titre, required this.lignes});

  final String titre;
  final List<Widget> lignes;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Semantics(
        header: true,
        child: Text(titre, style: Theme.of(context).textTheme.titleMedium),
      ),
      Ecart.vMd,
      CarteLignes(lignes: lignes),
    ],
  );
}

/// Les pages voisines ou se regle le reste de la rubrique.
List<({String libelle, String chemin})> liensDeLaRubrique(
  RubriqueReglages rubrique, {
  required bool politiqueKyc,
}) {
  final l = t.admin.reglages.liens;
  return switch (rubrique) {
    RubriqueReglages.cours => <({String libelle, String chemin})>[
      (libelle: l.priere, chemin: Routes.adminConfigurationPriere),
    ],
    RubriqueReglages.enseignants => <({String libelle, String chemin})>[
      (libelle: l.contrats, chemin: Routes.adminConfigurationContrats),
      if (!VersionMagasin.active)
        (libelle: l.paie, chemin: Routes.adminFinancePaie),
    ],
    RubriqueReglages.familles => <({String libelle, String chemin})>[
      (libelle: l.prix, chemin: Routes.adminFinancePolitiques),
    ],
    RubriqueReglages.messages => <({String libelle, String chemin})>[
      (libelle: l.whatsapp, chemin: Routes.adminConfigurationWhatsapp),
    ],
    RubriqueReglages.programme => <({String libelle, String chemin})>[
      (libelle: l.calendrier, chemin: Routes.adminPedagogieCalendrier),
      (libelle: l.tirage, chemin: Routes.adminSecuriteAuditTirages),
    ],
    RubriqueReglages.securite => <({String libelle, String chemin})>[
      (libelle: l.enfants, chemin: Routes.adminConfigurationProtectionEnfants),
      if (politiqueKyc)
        (libelle: l.kyc, chemin: Routes.adminConfigurationPolitiqueRevueKyc),
    ],
    RubriqueReglages.classes ||
    RubriqueReglages.absences ||
    RubriqueReglages.inscriptions ||
    RubriqueReglages.avance => const <({String libelle, String chemin})>[],
  };
}
