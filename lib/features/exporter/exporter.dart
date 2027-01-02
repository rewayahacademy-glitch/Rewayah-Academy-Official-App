// « Exporter » : un seul bouton, une seule feuille, partout. Version d'attente
// du lot CHOISIR-PLUSIEURS : elle ouvre la feuille d'impression des listes, qui
// propose deja la liste, une fiche par personne, le PDF, l'imprimante et le
// tableur. Le lot des papiers (claude/papiers-modele-final) remplace ce fichier
// en gardant la meme signature.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/documents/liste_imprimee.dart';
import '../../core/i18n/strings.g.dart';
import '../listes_imprimees/feuille_liste.dart';
import '../selection_personnes/actions_groupees.dart' show annoncerExclues;

/// Ce qu'on exporte.
enum SujetExport {
  /// Un eleve : identifiants de profil.
  eleve,

  /// Un enseignant : identifiants de candidature.
  enseignant,

  /// Un candidat : identifiants de candidature.
  candidat,

  /// Une famille : identifiants de foyer.
  famille,

  /// Une classe : ses identifiants.
  classe,

  /// Un membre de l'equipe : identifiants de profil.
  equipe,

  /// Un paiement : identifiants de la ligne de la liste.
  paiement,
}

/// Une personne cochee pour qui rien ne sortira, et pourquoi.
typedef ExclueExport = ({String nom, String raison});

/// Ouvre la feuille « Exporter » pour [ids] ; vides : pour toute la [liste]
/// filtree. [exclues] : les personnes cochees pour qui rien ne sortira.
Future<void> ouvrirExporter(
  BuildContext context,
  WidgetRef ref, {
  required SujetExport sujet,
  required List<String> ids,
  SourceListe? liste,
  List<ExclueExport> exclues = const <ExclueExport>[],
}) async {
  final bool oui = await annoncerExclues(
    context,
    titre: t.choisir.actions.exporter,
    faisables: ids.isEmpty && exclues.isEmpty ? 1 : ids.length,
    exclues: exclues,
  );
  if (!oui || !context.mounted || liste == null) return;
  await ouvrirFeuilleListe(context, liste);
}
