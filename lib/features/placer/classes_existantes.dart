/// « Ou une classe qui existe deja » : les classes ouvertes ou l'eleve peut
/// entrer ; le geste est celui de tout placement (`placer_eleve`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gestion_eleves/port_placement.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/placer/modele_placer.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/section_header.dart';
import 'composants_placer.dart';
import 'phrases_placer.dart';

/// Met l'eleve dans une classe existante.
Future<ReponseGeste> mettreDansClasse(
  WidgetRef ref, {
  required String eleve,
  required String classe,
  required String cle,
}) => ref
    .read(portPlacementProvider)
    .placer(eleve, classe, motif: t.placer.fait.motifPlacer, cle: cle);

/// La section des classes qui existent.
class ClassesExistantes extends StatelessWidget {
  const ClassesExistantes({
    required this.classes,
    required this.fuseau,
    required this.onMettre,
    required this.enCours,
    super.key,
  });

  final List<ClassePlacer> classes;
  final String fuseau;
  final ValueChanged<ClassePlacer> onMettre;
  final String? enCours;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      SectionHeader(titre: t.placer.existante.titre),
      Ecart.vLg,
      if (classes.isEmpty)
        PhrasePlacer(t.placer.existante.aucune)
      else
        EnColonnes(
          largeurCarte: 320,
          maximum: 2,
          enfants: <Widget>[for (final ClassePlacer c in classes) _carte(c)],
        ),
    ],
  );

  Widget _carte(ClassePlacer c) {
    final PersonnePlacer? e = c.enseignant;
    final String heures =
        '${joursEtHeures(c.academie)}. ${villeEnTete(fuseau)}.';
    return AppCard(
      key: ValueKey<String>('placer-classe-${c.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (e == null) ...<Widget>[
            PhrasePlacer(c.libelle, forte: true),
            PhrasePlacer(t.placer.existante.sans),
          ] else
            TetePersonne(
              personne: e,
              titre: c.libelle,
              ligne: t.placer.existante.avec(nom: e.nomComplet),
            ),
          Ecart.vMd,
          PhrasePlacer(heures),
          PhrasePlacer(t.placer.existante.places(n: c.places)),
          Ecart.vLg,
          ActionPrincipale(
            key: ValueKey<String>('placer-mettre-${c.id}'),
            libelle: t.placer.existante.mettre,
            niveau: NiveauAction.secondaire,
            enCours: enCours == 'classe-${c.id}',
            onPress: enCours == null ? () => onMettre(c) : null,
          ),
        ],
      ),
    );
  }
}
