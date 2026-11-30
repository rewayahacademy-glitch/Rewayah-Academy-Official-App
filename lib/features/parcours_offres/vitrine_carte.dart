// VT-F : la carte de la vitrine, telle que la maquette `classes.html` (6.
// Vitrine, v2 du 29/11) la dessine : un panneau dont la teinte dit le moment de
// la journee chez la famille, l'heure en tres grand, les jours en puces, l'etat
// en mots, puis les lignes d'information, le detail qui s'ouvre DANS la carte
// (jamais une fenetre), et « Choisir » en bouton sombre en bas, au bord de fin.
//
// Rien n'est calcule ici : etat, ordre, raisons et nombres viennent du serveur.
// Un nombre que le serveur ne rend pas (enseignants, langues) n'a pas de ligne.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/offres/service_offres.dart';
import '../../core/offres/vitrine.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_elevation.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/raccourci_tactile.dart';
import '../../core/widgets/status_pill.dart';
import 'libelles_vitrine.dart';

/// Le nom d'une langue de cours, dans la langue de l'application, ecrit en
/// minuscule dans une phrase (« Cours en francais » est un defaut : jamais un
/// code a l'ecran). `null` quand la langue est inconnue.
String? nomLangueVitrine(String? code, List<LangueCours> lues) {
  final String? connu = switch (code) {
    'poular' => t.vitrine.langues.poular,
    'francais' => t.vitrine.langues.francais,
    'english' => t.vitrine.langues.english,
    'man' => t.vitrine.langues.man,
    'ar' => t.vitrine.langues.ar,
    'pt' => t.vitrine.langues.pt,
    _ => null,
  };
  if (connu != null) return connu;
  final String? lu = lues
      .where((LangueCours x) => x.code == code)
      .firstOrNull
      ?.nom;
  return lu == null || lu.isEmpty ? null : lu.toLowerCase();
}

/// Le moment de la journee d'une carte, tire de sa premiere heure chez la
/// famille.
MomentDuJour momentDeCarte(CarteVitrine c) =>
    MomentDuJour.deHeure(c.creneaux.firstOrNull?.heure ?? 18);

IconData _iconeMoment(MomentDuJour m) => switch (m) {
  MomentDuJour.matin || MomentDuJour.soir => AppIcons.momentHorizon.repos,
  MomentDuJour.apresMidi => AppIcons.momentSoleil.repos,
  MomentDuJour.nuit => AppIcons.momentNuit.repos,
};

/// Le disque du moment (ou de l'etoile, de l'horloge...) pose sur un panneau
/// teinte.
class DisqueVitrine extends StatelessWidget {
  /// Cree le disque.
  const DisqueVitrine({
    required this.icone,
    required this.encre,
    this.petit = false,
    super.key,
  });

  /// L'icone.
  final IconData icone;

  /// L'encre de l'icone, celle du panneau.
  final Color encre;

  /// Vrai pour le disque de 32 (cartes petites, lignes d'accueil).
  final bool petit;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final double d = petit ? AppSpacing.xxxl : AppSpacing.section;
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surfaceRaised.background,
          shape: BoxShape.circle,
        ),
        child: SizedBox.square(
          dimension: d,
          child: Icon(
            icone,
            color: encre,
            size: petit ? AppSpacing.lg : AppSpacing.xl,
          ),
        ),
      ),
    );
  }
}

/// La carte d'un creneau.
class CarteVitrineVue extends ConsumerWidget {
  /// Cree la carte.
  const CarteVitrineVue({
    required this.carte,
    required this.ouvert,
    required this.onBasculer,
    this.rang,
    this.onChoisir,
    this.onRetirer,
    this.libelleAction,
    this.onAction,
    this.etiquetteRang,
    this.lectureSeule = false,
    super.key,
  });

  /// La carte du serveur.
  final CarteVitrine carte;

  /// Vrai quand le detail est ouvert, dans la carte.
  final bool ouvert;

  /// Ouvre ou ferme le detail.
  final VoidCallback onBasculer;

  /// 0 pour le premier choix ; `null` quand la carte n'est pas choisie.
  final int? rang;

  /// « Choisir » : nul, aucun bouton (hors ligne, prerequis a regler, deja
  /// choisie).
  final VoidCallback? onChoisir;

  /// « Retirer ce choix » : nul, aucun lien.
  final VoidCallback? onRetirer;

  /// Le geste d'un prerequis (« Ajouter la photo »), pose a la place de
  /// « Choisir » : meme libelle, meme destination, aucun appel serveur.
  final String? libelleAction;

  /// Ce que fait [libelleAction].
  final VoidCallback? onAction;

  /// Le mot du badge de rang (« 1er choix » par defaut ; « Sa classe »).
  final String? etiquetteRang;

  /// Vrai : la carte se lit seulement (demande envoyee) : ni detail, ni choix.
  final bool lectureSeule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final MomentDuJour moment = momentDeCarte(carte);
    final AppMoment teinte = palette.moment(moment);
    final List<LangueCours> lues =
        ref.watch(languesCoursProvider).value ?? const <LangueCours>[];
    final String? langue = nomLangueVitrine(carte.langue, lues);
    // Les autres langues du creneau, par leur nom traduit (jamais un code).
    final List<String> nomsLangues = <String>[
      for (final String code in carte.langues ?? const <String>[])
        if (code != carte.langue) ?nomLangueVitrine(code, lues),
    ];
    final bool feminin =
        carte.cote == CoteVitrine.filles || carte.cote == CoteVitrine.femmes;
    final bool choisie = rang != null;
    final int? ens = carte.nbEnseignants;
    final int? nbLg = carte.nbLangues;
    final TextStyle encre = TextStyle(color: teinte.encre);
    final String libMoment = switch (moment) {
      MomentDuJour.matin => t.vitrine.momentMatin,
      MomentDuJour.apresMidi => t.vitrine.momentApresMidi,
      MomentDuJour.soir => t.vitrine.momentSoir,
      MomentDuJour.nuit => t.vitrine.momentNuit,
    };

    final List<Widget> infos = <Widget>[
      if (langue != null)
        _Info(
          icone: AppIcons.langue.repos,
          texte: t.vitrine.enLangue(langue: langue),
        ),
      if (carte.etat == EtatCarteVitrine.place)
        _Info(icone: AppIcons.personne.repos, texte: t.vitrine.classeOuverte)
      else if (phraseEnseignants(ens, feminin: feminin) != null)
        _Info(
          icone: AppIcons.personne.repos,
          texte: phraseEnseignants(ens, feminin: feminin)!,
        ),
      if (nbLg != null && nbLg > 1)
        _Info(
          icone: AppIcons.bulle.repos,
          texte: t.vitrine.nbLangues(n: nbLg),
        ),
    ];

    return Semantics(
      container: true,
      label: '${joursDeCarte(carte.creneaux)} ${heuresDeCarte(carte.creneaux)}',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surfaceRaised.background,
          borderRadius: AppRadius.arrondiLg,
          border: Border.fromBorderSide(
            choisie || carte.conseillee
                ? palette.inkAccent.asBorderSide(width: choisie ? 2 : 1)
                : palette.contourCarte.asBorderSide(),
          ),
          boxShadow: carte.conseillee && !lectureSeule
              ? AppElevation.lueurConseillee(palette.lueurAccent)
              : AppElevation.niveau1(palette.ombre),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: teinte.fond,
                  borderRadius: AppRadius.arrondiMd,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Tooltip(
                            message: libMoment,
                            child: Semantics(
                              label: libMoment,
                              child: DisqueVitrine(
                                icone: _iconeMoment(moment),
                                encre: teinte.encre,
                              ),
                            ),
                          ),
                          if (rang != null)
                            _Badge(
                              texte: etiquetteRang ?? t.vitrine.premierChoix,
                            ),
                        ],
                      ),
                      Ecart.vSm,
                      // Toucher l'en-tete ouvre le detail, dans la carte.
                      RaccourciTactile(
                        onPress: onBasculer,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              heuresDeCarte(carte.creneaux),
                              style: textes.displayLarge
                                  ?.copyWith(
                                    fontSize: AppTypography.tailleHeureCarte,
                                    height: 1,
                                  )
                                  .merge(encre),
                            ),
                            Text(
                              carte.creneaux.any(
                                    (CreneauVitrine c) => c.varieSelonSaison,
                                  )
                                  ? t.vitrine.heureSaison
                                  : t.vitrine.heureToutAnnee,
                              style: textes.bodySmall?.merge(encre),
                            ),
                            Ecart.vSm,
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              children: <Widget>[
                                for (final CreneauVitrine c in carte.creneaux)
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: teinte.pastille,
                                      borderRadius: AppRadius.arrondiFull,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.md,
                                        vertical: AppSpacing.xs,
                                      ),
                                      child: Text(
                                        libellePuceJour(c.jour),
                                        style: textes.labelLarge?.merge(encre),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Ecart.vSm,
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              children: <Widget>[
                                StatusPill(
                                  libelle: phraseEtat(carte.etat),
                                  ton: switch (carte.etat) {
                                    EtatCarteVitrine.place => TonEtat.succes,
                                    EtatCarteVitrine.ouvreBientot =>
                                      TonEtat.accent,
                                    EtatCarteVitrine.enFormation =>
                                      TonEtat.neutre,
                                  },
                                ),
                                if (carte.conseillee && !lectureSeule)
                                  StatusPill(
                                    libelle: t.vitrine.conseillee,
                                    ton: TonEtat.succes,
                                    marqueur: Icon(
                                      AppIcons.etoile.repos,
                                      size: AppSpacing.lg,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final Widget i in infos) ...<Widget>[i, Ecart.vSm],
                    if (ouvert)
                      _Detail(carte: carte, langue: langue, noms: nomsLangues),
                    if (!lectureSeule)
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        runSpacing: AppSpacing.sm,
                        spacing: AppSpacing.md,
                        children: <Widget>[
                          ActionPrincipale(
                            libelle: ouvert
                                ? t.vitrine.moinsDetails
                                : t.vitrine.plusDetails,
                            niveau: NiveauAction.tertiaire,
                            margeHorizontaleReduite: true,
                            iconeFin: ouvert
                                ? AppIcons.replierHaut
                                : AppIcons.deplier,
                            pleineLargeur: false,
                            onPress: onBasculer,
                          ),
                          if (onRetirer != null)
                            ActionPrincipale(
                              libelle: t.vitrine.retirerChoix,
                              niveau: NiveauAction.tertiaire,
                              pleineLargeur: false,
                              onPress: onRetirer,
                            )
                          else if (onChoisir != null)
                            ActionPrincipale(
                              libelle: t.vitrine.choisirCourt,
                              niveau: NiveauAction.secondaire,
                              sombre: true,
                              fleche: true,
                              pleineLargeur: false,
                              onPress: onChoisir,
                            )
                          else if (libelleAction != null && onAction != null)
                            ActionPrincipale(
                              libelle: libelleAction!,
                              niveau: NiveauAction.secondaire,
                              pleineLargeur: false,
                              onPress: onAction,
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.texte});

  final String texte;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return DecoratedBox(
      decoration: palette.surfaceInverse.decoration(
        borderRadius: AppRadius.arrondiXs,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Text(
          texte,
          style: palette.surfaceInverse.applyTo(
            Theme.of(context).textTheme.labelMedium ?? const TextStyle(),
          ),
        ),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.icone, required this.texte});

  final IconData icone;
  final String texte;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Row(
      children: <Widget>[
        ExcludeSemantics(
          child: Icon(
            icone,
            size: AppSpacing.lg,
            color: palette.inkMuted.asIconTheme().color,
          ),
        ),
        Ecart.hSm,
        Expanded(
          child: TexteSansCoupure(
            texte,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

/// Le detail, ouvert dans la carte : ce qui est sur, ce qui ne l'est pas, le
/// delai. Les phrases ne portent aucun nombre que le serveur ne rend pas.
class _Detail extends StatelessWidget {
  const _Detail({
    required this.carte,
    required this.langue,
    required this.noms,
  });

  final CarteVitrine carte;
  final String? langue;

  /// Les noms des autres langues du creneau.
  final List<String> noms;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final CreneauVitrine? premier = carte.creneaux.firstOrNull;
    final (List<String>, List<String>, String) etat = switch (carte.etat) {
      EtatCarteVitrine.place => (
        <String>[t.vitrine.surPlace],
        <String>[t.vitrine.pasPlace, t.vitrine.pasPlace2],
        t.vitrine.delaiPlace,
      ),
      EtatCarteVitrine.ouvreBientot => (
        <String>[t.vitrine.surBientot],
        <String>[t.vitrine.pasBientot],
        t.vitrine.delaiAutre,
      ),
      EtatCarteVitrine.enFormation => (
        <String>[t.vitrine.surFormation],
        <String>[t.vitrine.pasFormation],
        t.vitrine.delaiAutre,
      ),
    };
    final String? cote = phraseCote(carte.cote);
    final List<String> pourquoi = <String>[
      for (final RaisonVitrine r in carte.raisons) ?phraseRaison(r),
    ];

    Widget bloc(String titre, List<String> lignes, {AppInkColor? couleur}) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              titre,
              style: (couleur ?? palette.inkStrong).applyTo(
                textes.titleSmall ?? const TextStyle(),
              ),
            ),
            Ecart.vXs,
            for (final String l in lignes)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text(l, style: textes.bodyMedium),
              ),
          ],
        );

    final List<Widget> blocs = <Widget>[
      if (premier != null)
        bloc(t.vitrine.detQuand, <String>[
          t.vitrine.detQuandTexte(
            jours: joursDeCarte(carte.creneaux),
            heure: heuresDeCarte(carte.creneaux),
          ),
        ]),
      bloc(t.vitrine.detClasse, <String>[
        <String>[
          ?cote,
          if (langue != null) t.vitrine.enLangue(langue: langue!),
        ].join(', '),
        if (premier?.duree != null)
          t.vitrine.detClasseTexte(
            duree: LibellesGroupe.insecable(
              t.vitrine.duree(duree: premier!.duree!),
            ),
          ),
      ]),
      bloc(t.vitrine.detSur, etat.$1, couleur: palette.inkSuccess),
      bloc(t.vitrine.detPas, etat.$2, couleur: palette.inkWarning),
      bloc(t.vitrine.detDelai, <String>[etat.$3]),
      if (noms.isNotEmpty)
        bloc(t.vitrine.detLangues, <String>[
          t.vitrine.detLanguesTexte(langues: listeLangues(noms)),
        ]),
      if (pourquoi.isNotEmpty) bloc(t.vitrine.detPourquoi, pourquoi),
      bloc(t.vitrine.detEnsuite, <String>[t.vitrine.detEnsuiteTexte]),
    ];

    return Padding(
      key: const ValueKey<String>('vitrine-detail'),
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Divider(
            height: AppSpacing.lg,
            color: palette.borderHairline.asBorderSide().color,
          ),
          for (final Widget b in blocs) ...<Widget>[b, Ecart.vMd],
        ],
      ),
    );
  }
}

/// Une carte qui monte : opacite et 28 points, apres [delai]. Sous mouvement
/// reduit : un fondu court et, directement, le resultat.
class MonteVitrine extends StatefulWidget {
  /// Cree l'animation.
  const MonteVitrine({required this.delai, required this.child, super.key});

  /// Le temps avant que la carte monte (rang x [AppMouvement.vitrineEchelonCarte]).
  final Duration delai;

  /// La carte.
  final Widget child;

  @override
  State<MonteVitrine> createState() => _MonteVitrineState();
}

class _MonteVitrineState extends State<MonteVitrine>
    with SingleTickerProviderStateMixin {
  AnimationController? _c;
  late Animation<double> _v;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c != null) return;
    final bool reduit = AppMouvement.mouvementReduit(context);
    // Une seule horloge : l'attente puis la montee. Sous mouvement reduit,
    // un fondu court, sans attente.
    final Duration montee = reduit
        ? AppMouvement.vitrineFondu
        : AppMouvement.vitrineMontee;
    final Duration attente = reduit ? Duration.zero : widget.delai;
    final Duration total = attente + montee;
    final AnimationController c = AnimationController(
      vsync: this,
      duration: total,
    );
    _c = c;
    _v = CurvedAnimation(
      parent: c,
      curve: Interval(
        attente.inMilliseconds / total.inMilliseconds,
        1,
        curve: AppMouvement.entree,
      ),
    );
    unawaited(c.forward());
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool reduit = AppMouvement.mouvementReduit(context);
    return AnimatedBuilder(
      animation: _v,
      child: widget.child,
      builder: (BuildContext _, Widget? enfant) => Opacity(
        opacity: _v.value,
        child: Transform.translate(
          offset: Offset(
            0,
            reduit ? 0 : (1 - _v.value) * AppMouvement.vitrineMonteeDistance,
          ),
          child: enfant,
        ),
      ),
    );
  }
}
