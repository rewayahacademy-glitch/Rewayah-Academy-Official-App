import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/service_coran.dart';
import '../../core/coran/vue_lecteur.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/tc_bibliotheque/content_position.dart';
import '../../core/tc_bibliotheque/content_range.dart';
import '../../core/tc_coran/etat_lecture_coran.dart';
import '../../core/tc_coran/metrique_texte_coran.dart';
import '../../core/tc_coran/moteur_mushaf.dart';
import '../../core/tc_coran/page_mushaf_vm.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/rosace_verset.dart';
import '../../core/widgets/skeleton.dart';
import 'page_non_arrivee.dart';
import 'police_mushaf.dart';
import 'texte_continu_mushaf.dart';
import 'textes_lecteur_coran.dart';

/// Le rendu « lecture agrandie » : un verset a la fois, reflowable.
///
/// **Le zoom n'est pas un `Transform.scale`.** La largeur de colonne, la taille
/// de caractere, l'interligne et le nombre de lignes sont recalcules par
/// [MetriqueTexteCoran] a chaque largeur et a chaque zoom, et la taille est
/// bornee pour qu'aucun mot du corpus ne se coupe. C'est pourquoi ce rendu ne
/// deborde a aucune largeur, y compris au grossissement maximal que la base
/// accepte (4,0).
///
/// **Le zoom est local.** Il ne part pas dans l'etat partage de la classe, et
/// une page tournee par l'enseignant ne le remet pas a un. C'est l'invariant 5
/// du contrat `SharedContentState` et la decision D-21.
class VueVersetAgrandi extends ConsumerWidget {
  /// Cree le rendu verset.
  ///
  /// [pageFeuilletee] : la page a rendre quand ce rendu est un feuillet d'un
  /// feuilletage (MUSHAF-MODES) ; `null`, la page ouverte du lecteur.
  const VueVersetAgrandi({
    this.pageFeuilletee,
    this.lecteur = false,
    super.key,
  });

  /// La page du feuillet, ou `null` pour la page ouverte.
  final int? pageFeuilletee;

  /// MUSHAF-L20 (directeur, PDF du 01/12, p. 13 : « lecture agrandie est
  /// trop brute ») : dans le lecteur, le texte agrandi est pose sur le meme
  /// papier, dans le meme cadre que la page.
  final bool lecteur;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int numero = pageFeuilletee ?? ref.watch(lectureCoranProvider).page;
    // Revue adverse finale (04/12, point 3) : une page en echec en cache se
    // relit a l'arrivee.
    return RelectureALArrivee(
      pages: <int>[numero],
      child: _corps(context, ref),
    );
  }

  Widget _corps(BuildContext context, WidgetRef ref) {
    final EtatLectureCoran etat = ref.watch(lectureCoranProvider);
    final AsyncValue<PageMushafVM> page = ref.watch(
      pageMushafProvider(pageFeuilletee ?? etat.page),
    );

    if (!page.hasValue || page.value == null) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }
    final PageMushafVM vue = page.value!;
    if (vue.etat != EtatLecteur.lecture) {
      return _EtatNonLisible(vue: vue);
    }

    // MUSHAF-MODES : avec la mise en page de Medine, les versets se suivent en
    // texte continu, la rosace en ligne. Le texte KFGQPC va avec UthmanicHafs,
    // et seulement avec elle ; sans la police, le texte Tanzil simple.
    if (vue.estMadina15) {
      return ColonneContinueDeLaPage(
        vue: vue,
        zoom: etat.zoomLocal,
        selectionnable: pageFeuilletee == null,
        papier: lecteur,
      );
    }
    return ColonneVersetsReflow(
      versets: vue.versets,
      zoom: etat.zoomLocal,
      sections: vue.sections,
    );
  }
}

/// La page de Medine en texte continu : choisit le texte selon la police.
class ColonneContinueDeLaPage extends ConsumerWidget {
  /// Cree la colonne.
  const ColonneContinueDeLaPage({
    required this.vue,
    required this.zoom,
    this.surlignes = const <String>{},
    this.selectionnable = true,
    this.papier = false,
    super.key,
  });

  /// Voir [ColonneContinueMushaf.papier].
  final bool papier;

  /// La page.
  final PageMushafVM vue;

  /// Le grossissement local.
  final double zoom;

  /// Les references a surligner (focus).
  final Set<String> surlignes;

  /// Faux dans un feuilletage tactile.
  final bool selectionnable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<bool> lecture = ref.watch(policeMushafDisponibleProvider);
    // LIVRES-1 : tant que la police se charge, l'attente de la page ; jamais
    // le texte simple puis le texte de l'edition sous les yeux du lecteur.
    if (!lecture.hasValue && !lecture.hasError) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }
    final bool police = lecture.value ?? false;
    return ColonneContinueMushaf(
      versets: police ? versetsKfgqpc(vue) : versetsTanzil(vue),
      zoom: zoom,
      policeKfgqpc: police,
      surlignes: surlignes,
      selectionnable: selectionnable,
      papier: papier,
    );
  }
}

/// Un etat du lecteur qui n'a pas de texte a montrer.
class _EtatNonLisible extends ConsumerWidget {
  const _EtatNonLisible({required this.vue});

  final PageMushafVM vue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // MA-TUTOIEMENT-1 : l'enrobage peut fournir ses phrases (vouvoiement).
    final TextesLecteurCoran? enrobage = TextesLecteurCoran.de(context);
    return switch (vue.etat) {
      // LIVRES-2 : la page arrive du moteur des livres ; le squelette.
      // Revue finale (04/12, point 6) : passe 20 s sans un octet recu, « la
      // page n'est pas arrivee » et « Reessayer », comme le lecteur et la vue
      // de la classe ; jamais un squelette sans fin.
      EtatLecteur.chargement => AttentePageCoran(
        page: vue.numero,
        attente: const Skeleton.texte(lignes: 6),
        onReessayer: () => relireSourcesDeLaPage(ref, vue.numero),
        registre: registrePageNonArrivee(enrobage),
      ),
      EtatLecteur.corpusAbsent => EtatSansTexteLecteur(
        EmptyState(
          message: t.eleve.coran.absent,
          invitation: enrobage?.absentDetail ?? t.eleve.coran.absentDetail,
          icone: AppIcons.rienAAfficher,
        ),
      ),
      // CHARGEMENT-CODE-1 (K-59) : une phrase vraie par cause.
      EtatLecteur.indisponible || EtatLecteur.lecture => EtatSansTexteLecteur(
        PageNonArrivee(
          page: vue.numero,
          cause: vue.causeEchec ?? CauseEchecPage.inconnue,
          onReessayer: () => relireSourcesDeLaPage(ref, vue.numero),
          registre: registrePageNonArrivee(enrobage),
        ),
      ),
    };
  }
}

/// Une colonne de versets, recomposee a chaque largeur et a chaque zoom.
class ColonneVersetsReflow extends StatelessWidget {
  /// Cree la colonne.
  const ColonneVersetsReflow({
    required this.versets,
    required this.zoom,
    this.sections = const <SectionSourate>[],
    super.key,
  });

  /// Les versets a rendre, dans l'ordre du texte.
  final List<VersetCoran> versets;

  /// Le grossissement local du lecteur.
  final double zoom;

  /// Les sections, pour savoir ou une sourate commence.
  final List<SectionSourate> sections;

  @override
  Widget build(BuildContext context) {
    final Gabarit gabarit = AppGabarit.de(context);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        // [RESPONSIVE]
        final MetriqueTexteCoran metrique = MetriqueTexteCoran.calculer(
          largeurDisponible: contraintes.maxWidth,
          zoom: zoom,
          marge: gabarit.gouttiere,
          largeurMaximaleColonne: AppPage.largeurLecture,
        );

        final Widget colonne = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final VersetCoran verset in versets) ...<Widget>[
              BlocVerset(
                verset: verset,
                metrique: metrique,
                debutDeSourate: _commenceUneSourate(verset),
              ),
              const SizedBox(height: AppSpacing.xxl),
            ],
          ],
        );

        return SingleChildScrollView(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: gabarit.gouttiere,
            vertical: AppSpacing.lg,
          ),
          child: Center(
            child: SizedBox(
              width: metrique.largeurColonne,
              child: SelectionArea(child: colonne),
            ),
          ),
        );
      },
    );
  }

  bool _commenceUneSourate(VersetCoran verset) {
    for (final SectionSourate section in sections) {
      if (section.sourateNumero == verset.sourateNumero &&
          section.commenceLaSourate &&
          section.versets.isNotEmpty &&
          section.versets.first.numero == verset.numero) {
        return true;
      }
    }
    return false;
  }
}

/// Un verset, avec sa reference et sa rosace.
class BlocVerset extends StatelessWidget {
  /// Cree un bloc de verset.
  const BlocVerset({
    required this.verset,
    required this.metrique,
    this.debutDeSourate = false,
    super.key,
  });

  /// Le verset a rendre.
  final VersetCoran verset;

  /// Les metriques recalculees pour la largeur et le zoom courants.
  final MetriqueTexteCoran metrique;

  /// Vrai quand ce verset ouvre une sourate.
  final bool debutDeSourate;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          verset.reference,
          // La reference est de l'interface, pas du document : elle se lit de
          // gauche a droite meme au milieu d'un texte arabe.
          textAlign: TextAlign.center,
          style: palette.inkFaint.applyTo(
            AppTypography.tabulaire(textes.labelSmall ?? const TextStyle()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Directionality(
          textDirection: TextDirection.rtl,
          child: Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(text: '${verset.texte} '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: ExcludeSemantics(
                    child: RosaceVerset(
                      numero: verset.numero,
                      echelle: metrique.echelleRosace,
                    ),
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.justify,
            style: palette.inkStrong.applyTo(
              AppTypography.document(
                taille: metrique.tailleTexte,
                interligne: metrique.interligne,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Le passage qu'une plage de travail designe, dans une page.
///
/// Pose ici parce que le mode focus et le mode verset le partagent : c'est la
/// meme question, « quels versets de cette page sont dans la plage ».
List<VersetCoran> versetsDansPlage(
  List<VersetCoran> versets,
  ContentRange? plage,
) {
  if (plage == null) {
    return versets;
  }
  final List<VersetCoran> retenus = <VersetCoran>[
    for (final VersetCoran v in versets)
      if (plage.contient(
        ContentPosition.ayah(
          resourceId: plage.resourceId,
          sourate: v.sourateNumero,
          ayah: v.numero,
        ),
      ))
        v,
  ];
  // Une plage qui ne recoupe pas la page ouverte ne doit pas vider l'ecran :
  // mieux vaut la page entiere qu'une page blanche.
  return retenus.isEmpty ? versets : retenus;
}

/// La position par defaut d'un ecran de lecture agrandie.
PositionLecture positionDe(PageMushafVM vue) {
  final List<VersetCoran> versets = vue.versets;
  if (versets.isEmpty) {
    return PositionLecture(page: vue.numero, sourate: 1, verset: 1);
  }
  final VersetCoran premier = versets.first;
  return PositionLecture(
    page: vue.numero,
    sourate: premier.sourateNumero,
    verset: premier.numero,
  );
}
