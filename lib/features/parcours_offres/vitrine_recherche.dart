// VT-F : l'accueil de la vitrine (un seul bouton plein, « Trouver les meilleurs
// creneaux ») et la recherche animee d'environ trois secondes, comme la
// maquette `classes.html` (6. Vitrine, v2 du 29/11) les dessine.
//
// Les etapes montrent ce que le serveur regarde vraiment : les heures de la
// famille, les enseignants qui parlent sa langue, les classes de sa tranche
// d'age, puis les creneaux rendus. Le nombre d'enseignants n'est dit que si le
// serveur le rend. Sous « reduire les animations » : aucune attente, les
// resultats directs (le fondu court est pose par `MonteVitrine`).

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/offres/vitrine.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import 'libelles_vitrine.dart';
import 'vitrine_carte.dart';

const List<int> _heuresGrille = <int>[10, 13, 15, 17, 19, 21];

/// Le cadre des deux premieres phases : une carte blanche, un panneau teinte
/// (le soir) et, dessous, l'action.
class _CadrePhase extends StatelessWidget {
  const _CadrePhase({required this.panneau, required this.pied, super.key});

  final Widget panneau;
  final Widget pied;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surfaceRaised.background,
        borderRadius: AppRadius.arrondiLg,
        border: Border.fromBorderSide(palette.contourCarte.asBorderSide()),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.moment(MomentDuJour.soir).fond,
                borderRadius: AppRadius.arrondiMd,
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                child: panneau,
              ),
            ),
            Padding(padding: const EdgeInsets.all(AppSpacing.lg), child: pied),
          ],
        ),
      ),
    );
  }
}

/// La semaine chez la famille : sept jours, six heures. Pendant la recherche,
/// un balayage la parcourt et les cases s'allument ; les creneaux rendus par
/// le serveur ressortent a la fin.
class SemaineVitrine extends StatelessWidget {
  /// Cree la grille. [avance] va de 0 a 1 ; [cartes] sont les creneaux rendus.
  const SemaineVitrine({
    required this.avance,
    this.cartes = const <CarteVitrine>[],
    super.key,
  });

  /// L'avancement du balayage.
  final double avance;

  /// Les creneaux du serveur, une fois lus.
  final List<CarteVitrine> cartes;

  bool _retenue(int jour, int ligne) {
    final int debut = _heuresGrille[ligne];
    final int fin = ligne == _heuresGrille.length - 1
        ? 24
        : _heuresGrille[ligne + 1];
    return cartes.any(
      (CarteVitrine k) => k.creneaux.any(
        (CreneauVitrine c) =>
            c.jour == jour && c.heure >= debut && c.heure < fin,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final AppMoment soir = palette.moment(MomentDuJour.soir);
    final TextStyle legende = (textes.labelSmall ?? const TextStyle()).copyWith(
      color: soir.encre,
    );
    return Semantics(
      label: t.vitrine.accueilHeures,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surfaceRaised.background,
            borderRadius: AppRadius.arrondiMd,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const SizedBox(width: AppSpacing.xxxl + AppSpacing.md),
                    for (int j = 1; j <= 7; j++)
                      Expanded(
                        child: Center(
                          child: Text(
                            libelleJourVitrine(j).substring(0, 3),
                            style: legende,
                          ),
                        ),
                      ),
                  ],
                ),
                for (int r = 0; r < _heuresGrille.length; r++)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: AppSpacing.xxxl + AppSpacing.md,
                          child: Text(
                            libelleHeureVitrine(_heuresGrille[r]),
                            style: legende,
                          ),
                        ),
                        for (int j = 1; j <= 7; j++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs / 2,
                              ),
                              child: SizedBox(
                                height: AppSpacing.xl,
                                child: ClipRRect(
                                  borderRadius: AppRadius.arrondiXs,
                                  child: ColoredBox(
                                    color: avance >= 1 && _retenue(j, r)
                                        ? palette.surfacePrimary.background
                                        : avance > j / 8
                                        ? soir.pastille
                                        : palette.surfaceSunken.background,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Ligne extends StatelessWidget {
  const _Ligne({required this.icone, required this.titre});

  final IconData icone;
  final String titre;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppMoment soir = AppPalette.of(context).moment(MomentDuJour.soir);
    return Row(
      children: <Widget>[
        DisqueVitrine(icone: icone, encre: soir.encre, petit: true),
        Ecart.hMd,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TexteSansCoupure(
                titre,
                style: textes.titleSmall?.copyWith(color: soir.encre),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// L'accueil : « Trouvons le meilleur creneau pour [prenom] ».
class AccueilVitrine extends StatelessWidget {
  /// Cree l'accueil.
  const AccueilVitrine({
    required this.prenom,
    required this.onTrouver,
    this.langue,
    this.tranche,
    super.key,
  });

  /// Le prenom de l'eleve.
  final String prenom;

  /// Le nom de la langue du cours, si connu.
  final String? langue;

  /// La tranche d'age, si connue.
  final String? tranche;

  /// Lance la recherche.
  final VoidCallback onTrouver;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppMoment soir = AppPalette.of(context).moment(MomentDuJour.soir);
    final bool large = MediaQuery.sizeOf(context).width >= 720;
    final List<Widget> lignes = <Widget>[
      _Ligne(icone: AppIcons.horloge.repos, titre: t.vitrine.accueilHeures),
      if (langue != null)
        _Ligne(
          icone: AppIcons.langue.repos,
          titre: t.vitrine.accueilLangue(langue: langue!),
        ),
      if (tranche != null)
        _Ligne(
          icone: AppIcons.classes.repos,
          titre: t.vitrine.accueilTranche(tranche: tranche!),
        ),
      _Ligne(
        icone: AppIcons.personne.repos,
        titre: t.vitrine.accueilEnseignants,
      ),
    ];
    final Widget texte = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DisqueVitrine(icone: AppIcons.etoile.repos, encre: soir.encre),
        Ecart.vMd,
        Semantics(
          header: true,
          child: Text(
            t.vitrine.accueilTitre(prenom: prenom),
            style: textes.headlineSmall?.copyWith(color: soir.encre),
          ),
        ),
        Ecart.vSm,
        Text(
          t.vitrine.accueilIntro(prenom: prenom),
          style: textes.bodyMedium?.copyWith(color: soir.encre),
        ),
        Ecart.vLg,
        for (final Widget l in lignes) ...<Widget>[l, Ecart.vMd],
      ],
    );
    return _CadrePhase(
      key: const ValueKey<String>('vitrine-accueil'),
      panneau: large
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(child: texte),
                Ecart.hXxl,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const SemaineVitrine(avance: 0),
                      Ecart.vMd,
                      Text(
                        LibellesGroupe.insecable(
                          t.vitrine.accueilGrille(n: _heuresGrille.length * 7),
                        ),
                        style: textes.bodyMedium?.copyWith(color: soir.encre),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : texte,
      pied: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: ActionPrincipale(
          libelle: t.vitrine.accueilAction,
          affirmee: true,
          fleche: true,
          pleineLargeur: !large,
          onPress: onTrouver,
        ),
      ),
    );
  }
}

/// La recherche : quatre etapes qui se cochent, la semaine qui s'allume, un
/// balayage. [onTermine] est appele une fois, a la fin ou tout de suite sous
/// mouvement reduit ; « Passer » l'appelle aussi.
class RechercheVitrine extends StatefulWidget {
  /// Cree la recherche.
  const RechercheVitrine({
    required this.prenom,
    required this.cartes,
    required this.onTermine,
    this.langue,
    this.enseignants,
    super.key,
  });

  /// Le prenom de l'eleve.
  final String prenom;

  /// Le nom de la langue du cours, si connu.
  final String? langue;

  /// Les creneaux rendus par le serveur (la recherche est deja faite).
  final List<CarteVitrine> cartes;

  /// La phrase du nombre d'enseignants (« 12 enseignants », « Plus de 20 »),
  /// **seulement si le serveur la rend** ; sinon, aucune ligne.
  final String? enseignants;

  /// La fin de la recherche.
  final VoidCallback onTermine;

  @override
  State<RechercheVitrine> createState() => _RechercheVitrineState();
}

class _RechercheVitrineState extends State<RechercheVitrine>
    with SingleTickerProviderStateMixin {
  AnimationController? _c;
  bool _fini = false;

  void _terminer() {
    if (_fini) return;
    _fini = true;
    widget.onTermine();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c != null) return;
    if (AppMouvement.mouvementReduit(context)) {
      _c = AnimationController(vsync: this);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _terminer();
      });
      return;
    }
    final AnimationController c = AnimationController(
      vsync: this,
      duration: AppMouvement.vitrineRecherche,
    );
    _c = c;
    unawaited(
      c.forward().whenComplete(() {
        if (mounted) _terminer();
      }),
    );
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppMoment soir = AppPalette.of(context).moment(MomentDuJour.soir);
    final AppPalette palette = AppPalette.of(context);
    final bool large = MediaQuery.sizeOf(context).width >= 720;
    final String? ens = widget.enseignants;
    final List<(IconData, String, String?)> etapes =
        <(IconData, String, String?)>[
          (
            AppIcons.horloge.repos,
            t.vitrine.etapeHeures,
            t.vitrine.etapeHeuresSous,
          ),
          if (widget.langue != null)
            (
              AppIcons.personne.repos,
              t.vitrine.etapeEnseignants(langue: widget.langue!),
              ens,
            ),
          (
            AppIcons.classes.repos,
            t.vitrine.etapeClasses,
            t.vitrine.etapeClassesSous,
          ),
          (
            AppIcons.etoile.repos,
            t.vitrine.etapeCreneaux,
            t.vitrine.etapeCreneauxSous(n: widget.cartes.length),
          ),
        ];
    final AnimationController c = _c!;
    return AnimatedBuilder(
      animation: c,
      builder: (BuildContext context, Widget? _) {
        final double ms =
            c.value * AppMouvement.vitrineRecherche.inMilliseconds;
        final Widget liste = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                t.vitrine.rechercheTitre(prenom: widget.prenom),
                style: textes.headlineSmall?.copyWith(color: soir.encre),
              ),
            ),
            Ecart.vLg,
            for (int i = 0; i < etapes.length; i++) ...<Widget>[
              Opacity(
                opacity: ms >= i * AppMouvement.vitrineEtape.inMilliseconds
                    ? 1
                    : 0.35,
                child: Row(
                  children: <Widget>[
                    DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color:
                            ms >=
                                    i *
                                            AppMouvement
                                                .vitrineEtape
                                                .inMilliseconds +
                                        AppMouvement
                                                .vitrineFondu
                                                .inMilliseconds *
                                            3 &&
                                i < etapes.length - 1
                            ? palette.surfaceSuccess.background
                            : palette.surfaceRaised.background,
                      ),
                      child: SizedBox.square(
                        dimension: AppSpacing.section,
                        child: Icon(
                          ms >=
                                      i *
                                              AppMouvement
                                                  .vitrineEtape
                                                  .inMilliseconds +
                                          AppMouvement
                                                  .vitrineFondu
                                                  .inMilliseconds *
                                              3 &&
                                  i < etapes.length - 1
                              ? AppIcons.succes.repos
                              : etapes[i].$1,
                          size: AppSpacing.xl,
                          color: soir.encre,
                        ),
                      ),
                    ),
                    Ecart.hMd,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          TexteSansCoupure(
                            etapes[i].$2,
                            style: textes.titleSmall?.copyWith(
                              color: soir.encre,
                            ),
                          ),
                          if (etapes[i].$3 != null)
                            TexteSansCoupure(
                              etapes[i].$3!,
                              style: textes.bodySmall?.copyWith(
                                color: soir.encre,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Ecart.vMd,
            ],
          ],
        );
        return _CadrePhase(
          key: const ValueKey<String>('vitrine-recherche'),
          panneau: Semantics(
            liveRegion: true,
            child: large
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Expanded(child: liste),
                      Ecart.hXxl,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            SemaineVitrine(
                              avance: c.value,
                              cartes: widget.cartes,
                            ),
                            Ecart.vMd,
                            Text(
                              t.vitrine.rechercheHeuresVues(
                                n: widget.cartes.length,
                              ),
                              style: textes.titleSmall?.copyWith(
                                color: soir.encre,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : liste,
          ),
          pied: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ActionPrincipale(
              libelle: t.vitrine.passer,
              niveau: NiveauAction.tertiaire,
              pleineLargeur: false,
              onPress: _terminer,
            ),
          ),
        );
      },
    );
  }
}
