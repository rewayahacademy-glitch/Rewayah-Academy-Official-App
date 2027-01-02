/// « Avec d'autres eleves » : les classes ouvertes ou l'eleve peut entrer, dans
/// l'ordre du moteur ; le geste est celui de tout placement (`placer_eleve`).
library;

import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/placer/modele_placer.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/section_header.dart';
import 'composants_placer.dart';
import 'phrases_placer.dart';

/// Les classes qui existent et ou il peut entrer : elles passent avant un
/// nouvel enseignant. Rien quand aucune ne lui convient.
class ClassesExistantes extends StatelessWidget {
  const ClassesExistantes({
    required this.classes,
    required this.fuseau,
    required this.onMettre,
    required this.enCours,
    this.principale = false,
    super.key,
  });

  final List<ClassePlacer> classes;
  final String fuseau;

  /// Nul tant qu'un geste attend le serveur.
  final ValueChanged<ClassePlacer>? onMettre;

  /// La classe dont le geste attend le serveur, ou `null`.
  final String? enCours;

  /// Vrai si la premiere porte le bouton plein de l'ecran.
  final bool principale;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      SectionHeader(titre: t.placer.existante.titre),
      Ecart.vLg,
      EnColonnes(
        largeurCarte: 320,
        maximum: 2,
        enfants: <Widget>[
          for (final (int i, ClassePlacer c) in classes.indexed)
            AppCard(
              key: ValueKey<String>('placer-classe-${c.id}'),
              child: ClasseExistante(
                classe: c,
                fuseau: fuseau,
                principale: principale && i == 0,
                enCours: enCours == c.id,
                onMettre: onMettre == null ? null : () => onMettre!(c),
              ),
            ),
        ],
      ),
    ],
  );
}

/// Une classe qui existe : ses eleves, son enseignant, ses heures, et le geste.
/// Un seul eleve : on le nomme, lui ; plusieurs : leurs visages.
class ClasseExistante extends StatelessWidget {
  const ClasseExistante({
    required this.classe,
    required this.fuseau,
    required this.principale,
    required this.enCours,
    required this.onMettre,
    super.key,
  });

  final ClassePlacer classe;
  final String fuseau;
  final bool principale;
  final bool enCours;
  final VoidCallback? onMettre;

  @override
  Widget build(BuildContext context) {
    final ClassePlacer c = classe;
    final AppPalette palette = AppPalette.of(context);
    final PersonnePlacer? e = c.enseignant;
    final PersonnePlacer? seul = c.eleves.length == 1 ? c.eleves.single : null;
    final String enseignant = e == null
        ? t.placer.existante.sans
        : t.placer.existante.avec(nom: e.nomComplet);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (seul != null)
          TetePersonne(
            personne: seul,
            titre: t.placer.existante.avecEleve(prenom: seul.prenom),
            ligne: enseignant,
          )
        else if (c.eleves.isEmpty) ...<Widget>[
          PhrasePlacer(c.libelle, forte: true),
          PhrasePlacer(enseignant),
        ] else
          TetePersonnes(
            personnes: c.eleves,
            titre: c.libelle,
            ligne: enseignant,
          ),
        Ecart.vMd,
        PhrasePlacer('${joursEtHeures(c.academie)}. ${villeEnTete(fuseau)}.'),
        if (c.horsLangue)
          PhrasePlacer(phraseHorsLangue(c.langue), encre: palette.inkAlert)
        else if (phraseLangue(c.langue, seconde: c.seconde) case final String l)
          PhrasePlacer(l, forte: c.seconde),
        PhrasePlacer(t.placer.existante.places(n: c.places)),
        if (c.choisie) PhrasePlacer(t.placer.existante.choisie, forte: true),
        for (final String r in reservesDe(c))
          PhrasePlacer(r, encre: palette.inkWarning),
        Ecart.vLg,
        ActionPrincipale(
          key: ValueKey<String>('placer-mettre-${c.id}'),
          libelle: seul == null
              ? t.placer.existante.mettre
              : t.placer.existante.mettreAvec(prenom: seul.prenom),
          niveau: principale
              ? NiveauAction.principale
              : NiveauAction.secondaire,
          enCours: enCours,
          onPress: onMettre,
        ),
      ],
    );
  }
}
