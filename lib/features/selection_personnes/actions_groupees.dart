// Ce que l'on fait des personnes cochees, le meme geste sur toutes les listes de
// la direction. Chaque action existe deja pour une personne : ici elle se fait
// pour plusieurs, et dit, avec les prenoms, pour qui elle ne se fera pas. Le
// serveur garde le dernier mot.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/service_comptes.dart' show CompteAdmin;
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../admin_comptes/gestes_compte.dart';
import '../exporter/exporter.dart' show ExclueExport;

/// Une personne pour qui une action ne se fera pas, et pourquoi.
typedef Exclue = ExclueExport;

/// Les personnes exclues, rangees par raison : « Amine, Salma : deja en
/// classe. »
class ListeExclues extends StatelessWidget {
  /// Cree la liste.
  const ListeExclues({required this.exclues, this.aucune = false, super.key});

  /// Les personnes exclues.
  final List<Exclue> exclues;

  /// Vrai : l'action ne se fait pour personne.
  final bool aucune;

  /// La cle de la liste.
  static const Key cle = ValueKey<String>('selection-exclues');

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final Map<String, List<String>> parRaison = <String, List<String>>{};
    for (final Exclue e in exclues) {
      (parRaison[e.raison] ??= <String>[]).add(e.nom);
    }
    final p = t.choisir.pourQui;
    return Column(
      key: cle,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: <Widget>[
        Text(
          aucune ? p.aucune : p.exclus(n: exclues.length),
          style: textes.titleSmall,
        ),
        for (final MapEntry<String, List<String>> r in parRaison.entries)
          Text(
            p.ligne(
              noms: r.value.join(
                LocaleSettings.currentLocale == AppLocale.ar ? '، ' : ', ',
              ),
              raison: r.key,
            ),
            style: AppPalette.of(context).inkMuted
                .applyTo(textes.bodyMedium ?? const TextStyle()),
          ),
      ],
    );
  }
}

/// Dit pour qui [titre] ne se fera pas, avant de la faire pour les [faisables]
/// autres. Rend vrai quand la personne continue. Sans exclue et sans [note],
/// rien ne s'ouvre : l'action part tout de suite.
Future<bool> annoncerExclues(
  BuildContext context, {
  required String titre,
  required int faisables,
  required List<Exclue> exclues,
  String? note,
}) async {
  if (exclues.isEmpty && note == null) return faisables > 0;
  final bool? oui = await AppBottomSheet.ouvrir<bool>(
    context,
    titre: titre,
    gardeSaisie: false,
    constructeur: (BuildContext contexte) {
      final TextTheme textes = Theme.of(contexte).textTheme;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (faisables > 0) ...<Widget>[
            Text(
              t.choisir.pourQui.faisables(n: faisables),
              style: textes.bodyMedium,
            ),
            Ecart.vMd,
          ],
          if (note != null) ...<Widget>[
            Text(note, style: textes.bodyMedium),
            Ecart.vMd,
          ],
          if (exclues.isNotEmpty)
            ListeExclues(exclues: exclues, aucune: faisables == 0),
          Ecart.vLg,
          if (faisables > 0)
            ActionPrincipale(
              key: cleContinuer,
              libelle: t.choisir.pourQui.continuer,
              onPress: () => Navigator.of(contexte).pop(true),
            )
          else
            ActionPrincipale(
              key: cleFermerAnnonce,
              libelle: t.commun.fermer,
              niveau: NiveauAction.secondaire,
              onPress: () => Navigator.of(contexte).pop(false),
            ),
        ],
      );
    },
  );
  return oui ?? false;
}

/// « Continuer » de [annoncerExclues].
const Key cleContinuer = ValueKey<String>('selection-continuer');

/// « Fermer » de [annoncerExclues], quand l'action ne se fait pour personne.
const Key cleFermerAnnonce = ValueKey<String>('selection-fermer');

/// « Supprimer » : le geste, la confirmation et la double verification qui
/// existent deja, pour [comptes] ; un compte de la direction n'y est jamais. Au
/// dela du plafond du serveur, rien ne part et la feuille le dit.
Future<BilanSuppression?> supprimerLesChoisis(
  BuildContext context,
  WidgetRef ref, {
  required List<CompteAdmin> comptes,
  List<Exclue> exclues = const <Exclue>[],
  VoidCallback? onDebut,
}) async {
  final List<CompteAdmin> possibles = comptes
      .where(compteSupprimable)
      .toList(growable: false);
  final List<Exclue> toutes = <Exclue>[
    ...exclues,
    for (final CompteAdmin c in comptes)
      if (!compteSupprimable(c))
        (
          nom: c.libelle,
          raison: t.admin.comptes.retrait.raison.compteDirection,
        ),
  ];
  final bool trop = possibles.length > plafondSuppressionComptes;
  final bool oui = await annoncerExclues(
    context,
    titre: t.choisir.actions.supprimer,
    faisables: trop ? 0 : possibles.length,
    exclues: trop ? const <Exclue>[] : toutes,
    note: trop
        ? t.choisir.tropDeComptes(
            max: '$plafondSuppressionComptes',
            n: '${possibles.length}',
          )
        : null,
  );
  if (!oui || !context.mounted) return null;
  final BilanSuppression? bilan = await supprimerComptes(
    context,
    ref,
    possibles,
    onDebut: onDebut,
  );
  if (bilan == null) return null;
  // Le bilan reste en tete de la liste ; l'avis le redit en haut de l'ecran,
  // ou que la liste ait defile.
  final r = t.admin.comptes.retrait;
  final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
  if (bilan.message case final String m) {
    avis.echec(m);
  } else if (bilan.refus.isNotEmpty) {
    avis.echec(
      <String>[
        if (bilan.supprimes > 0) r.supprimes(n: bilan.supprimes),
        '${r.nonSupprimes(n: bilan.refus.length)}.',
      ].join(' '),
    );
  } else {
    avis.reussite(r.supprimes(n: bilan.supprimes));
  }
  return bilan;
}

/// « Ajouter a une classe » : la page ou un eleve se place. Un seul eleve : la
/// sienne ; plusieurs : la liste de ceux qui attendent, ou ils sont tous.
void ouvrirPlacement(BuildContext context, List<String> eleves) => unawaited(
  context.push<void>(
    eleves.length == 1
        ? RoutesGestionEleves.placerPour(eleves.single)
        : RoutesGestionEleves.aPlacer,
  ),
);
