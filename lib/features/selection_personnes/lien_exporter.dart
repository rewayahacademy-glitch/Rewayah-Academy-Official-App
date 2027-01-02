// « Exporter », au-dessus d'une liste de la direction : rien de coche, toute la
// liste filtree ; des cases cochees, elles seulement. La meme feuille que la
// barre des cases et que le dossier d'une personne.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/documents/liste_imprimee.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/widgets/lien_fleche.dart';
import '../exporter/exporter.dart';
import '../listes_imprimees/feuille_liste.dart' show ClesListeImprimee;

/// Le lien. Absent tant que le serveur ne sait pas noter l'export.
class LienExporter extends ConsumerWidget {
  /// Cree le lien.
  const LienExporter({required this.sujet, required this.liste, super.key});

  /// Ce que la liste montre.
  final SujetExport sujet;

  /// La liste filtree, avec les lignes cochees ; `null` : la lecture a echoue,
  /// et l'a dit.
  final FutureOr<SourceListe?> Function() liste;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(portListeImprimeeProvider) == null
      ? const SizedBox.shrink()
      : LienFleche(
          key: ClesListeImprimee.lien,
          libelle: t.choisir.actions.exporter,
          icone: AppIcons.fichierPdf,
          fleche: false,
          onPress: () async {
            final SourceListe? source = await liste();
            if (source == null || !context.mounted) return;
            await ouvrirExporter(
              context,
              ref,
              sujet: sujet,
              ids: <String>[for (final LigneListe l in source.choisis) l.id],
              liste: source,
            );
          },
        );
}
