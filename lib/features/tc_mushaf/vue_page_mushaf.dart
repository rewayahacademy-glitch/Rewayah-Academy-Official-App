import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/service_coran.dart';
import '../../core/coran/vue_lecteur.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres/moteur_livres.dart';
import '../../core/livres/polices_livres.dart';
import '../../core/mouvement/attente_apres_echec.dart';
import '../../core/reseau/service_reseau.dart' show horsLigneProvider;
import '../../core/tc_coran/etat_lecture_coran.dart';
import '../../core/tc_coran/metrique_texte_coran.dart';
import '../../core/tc_coran/moteur_mushaf.dart';
import '../../core/tc_coran/page_mushaf_vm.dart';
import '../../core/tc_coran/port_layout_mushaf.dart';
import '../../core/tc_coran/port_navigation_coran.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_defilement.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/rosace_verset.dart';
import '../../core/widgets/skeleton.dart';
import 'cadre_ornement.dart';
import 'page_madina_15.dart';
import 'page_non_arrivee.dart';
import 'police_mushaf.dart';
import 'preferences_mushaf.dart';
import 'preparation_pages_madina15.dart';
import 'textes_lecteur_coran.dart';

/// Le rendu « page du mushaf ».
///
/// **Ce que ce rendu corrige, precisement** : aujourd'hui le lecteur pose le
/// texte dans une `ListView` large comme l'ecran, donc les mots se
/// redistribuent a chaque appareil et a chaque rotation. La page 293 n'a pas la
/// meme tete sur un telephone et sur une tablette, et un eleve qui memorise
/// perd ses reperes spatiaux.
///
/// Ici, le texte est compose dans un **cadre de page** dont la largeur fixe la
/// mesure : la taille de caractere est derivee de la largeur du cadre, pas de
/// celle de l'ecran. La page est donc **homothetique a elle-meme** d'un
/// appareil a l'autre, et les coupures de ligne tombent aux memes mots.
///
/// **Ce que ce rendu ne fait pas, et le dit** : il ne reproduit pas les quinze
/// lignes de l'edition de Medine, parce que la donnee n'existe pas dans la base
/// (voir `LayoutLignesIndisponible`). Il l'ecrit a l'usager plutot que de
/// dessiner quinze lignes remplies au juge.
class VuePageMushaf extends ConsumerWidget {
  /// Cree le rendu page.
  const VuePageMushaf({
    super.key,
    this.lecteur = false,
    this.onVerset,
    this.deuxPages,
  });

  /// Le nombre de pages par ouverture, quand l'ecran autour l'a deja decide :
  /// l'en-tete qui l'offre, les fleches qui le tournent et la page qui le montre
  /// lisent alors la meme reponse. `null` : la vue decide seule, dans sa place.
  final bool? deuxPages;

  /// Vrai dans le lecteur `/tc/mushaf` : la page sur son papier clair, cadre
  /// ferme, bornes dans la marge sur grand ecran ; le choix « Une page · Deux
  /// pages » s'applique, et deux pages s'ouvrent des qu'elles gardent
  /// [partMinimaleDoublePage] de leur taille. Faux ailleurs (le lecteur de la
  /// demonstration d'accessibilite) : deux pages seulement si aucune ne
  /// rapetisse.
  final bool lecteur;

  /// Un verset touche (le menu du verset) ; `null` : la page ne reagit pas au
  /// toucher.
  final void Function(String verset, Rect ancre)? onVerset;

  /// Sous cette hauteur, deux pages ne s'ouvrent jamais : elles seraient
  /// illisibles.
  static const double hauteurMinimaleDoublePage = 480;

  /// La part de sa taille, seule a l'ecran, qu'une page garde au moins a deux.
  ///
  /// La rangee de navigation, les fleches et l'en-tete prennent leur place : une
  /// tablette couchee (1024 x 768) et un ordinateur (1280 x 800, 1440 x 900)
  /// manquaient l'ouverture de 3 a 51 points et ne montraient plus qu'une page,
  /// alors que la maquette leur donne « les deux pages [qui] prennent la hauteur
  /// » (`mushaf/SPEC.md`). Une tablette debout, elle, garderait des pages de
  /// moitie : elle reste a une page.
  static const double partMinimaleDoublePage = 3 / 4;

  /// Une place plus basse que ceci, et nettement plus large que haute
  /// (telephone couche), recoit la page a la largeur de l'ecran, qui defile ; a
  /// sa hauteur, elle ne ferait que 27 % de la largeur.
  static const double hauteurPageALaLargeur = 480;

  /// La largeur maximale d'une page a la largeur de l'ecran.
  static const double largeurMaximaleALaLargeur = AppPage.largeurLecture;

  /// Vrai quand la place tient deux pages lisibles en vis-a-vis.
  static bool deuxPagesTiennent(
    BoxConstraints contraintes,
    Gabarit gabarit, {
    double partMinimale = partMinimaleDoublePage,
  }) => PlancheMushafVM.tientEnDoublePage(
    largeurDisponible: contraintes.maxWidth - gabarit.gouttiere * 2,
    hauteurDisponible: contraintes.maxHeight,
    ecartEntrePages: AppSpacing.lg,
    gabaritLarge: gabarit.estLarge,
    partMinimale: partMinimale,
    hauteurMinimale: hauteurMinimaleDoublePage,
  );

  /// Vrai quand l'ouverture montre deux pages : elles tiennent, et la personne
  /// n'a pas choisi « Une page » ([affichage]).
  ///
  /// Partage avec les fleches de page, qui doivent savoir de combien de pages
  /// elles tournent : une ouverture compte deux pages.
  static bool doublePageDans(
    BoxConstraints contraintes,
    Gabarit gabarit, {
    AffichagePagesMushaf? affichage,
    double partMinimale = partMinimaleDoublePage,
  }) =>
      affichage != AffichagePagesMushaf.unePage &&
      deuxPagesTiennent(contraintes, gabarit, partMinimale: partMinimale);

  /// Vrai quand une page seule se pose a la largeur de l'ecran et defile
  /// (telephone couche).
  static bool pageALaLargeur(BoxConstraints contraintes) =>
      contraintes.hasBoundedHeight &&
      contraintes.maxHeight < hauteurPageALaLargeur &&
      contraintes.maxWidth > contraintes.maxHeight * 1.3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int page = ref.watch(
      lectureCoranProvider.select((EtatLectureCoran e) => e.page),
    );
    final AffichagePagesMushaf? affichage = lecteur
        ? ref.watch(
            preferencesMushafProvider.select(
              (PreferencesMushaf p) => p.affichage,
            ),
          )
        : null;
    final Gabarit gabarit = AppGabarit.de(context);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        final bool doublePage =
            deuxPages ??
            doublePageDans(
              contraintes,
              gabarit,
              affichage: affichage,
              partMinimale: lecteur ? partMinimaleDoublePage : 1,
            );

        return _Feuilleteur(
          // Changer de forme d'ouverture change la numerotation des feuillets :
          // un controleur qui survivrait au changement afficherait la page 8
          // la ou l'on etait page 15.
          key: ValueKey<bool>(doublePage),
          doublePage: doublePage,
          pageCourante: page,
          gouttiere: gabarit.gouttiere,
          lecteur: lecteur,
          bornesEnMarge:
              lecteur && gabarit.estLarge && !pageALaLargeur(contraintes),
          onVerset: onVerset,
        );
      },
    );
  }
}

/// Le feuilletage : un feuillet par ouverture, de la droite vers la gauche.
class _Feuilleteur extends ConsumerStatefulWidget {
  const _Feuilleteur({
    required this.doublePage,
    required this.pageCourante,
    required this.gouttiere,
    this.lecteur = false,
    this.bornesEnMarge = false,
    this.onVerset,
    super.key,
  });

  final bool doublePage;
  final int pageCourante;
  final double gouttiere;
  final bool lecteur;
  final bool bornesEnMarge;
  final void Function(String verset, Rect ancre)? onVerset;

  @override
  ConsumerState<_Feuilleteur> createState() => _FeuilleteurEtat();
}

class _FeuilleteurEtat extends ConsumerState<_Feuilleteur> {
  late final PageController _controleur = PageController(
    initialPage: _feuilletDe(widget.pageCourante),
  );

  @override
  void dispose() {
    _controleur.dispose();
    super.dispose();
  }

  int _feuilletDe(int page) => widget.doublePage ? (page - 1) ~/ 2 : page - 1;

  int _pageDe(int feuillet) =>
      widget.doublePage ? feuillet * 2 + 1 : feuillet + 1;

  int get _nombreFeuillets =>
      widget.doublePage ? (pagesMushafMedine / 2).ceil() : pagesMushafMedine;

  @override
  Widget build(BuildContext context) {
    // Une navigation venue d'ailleurs -- la feuille « Aller a », une reprise,
    // l'etat partage de la classe -- doit deplacer le feuilletage. Sans cela,
    // l'ecran afficherait la bonne page dans l'entete et une autre sous le
    // doigt.
    ref.listen<int>(
      lectureCoranProvider.select((EtatLectureCoran e) => e.page),
      (int? _, int page) {
        final int cible = _feuilletDe(page);
        if (!_controleur.hasClients || _controleur.page?.round() == cible) {
          return;
        }
        _controleur.jumpToPage(cible);
      },
    );

    // La physique native du feuilletage (`AppDefilement.feuilletage`), et une
    // ouverture montee pendant le glisser hors de la vue composee au repos
    // (`PageConstruiteAuRepos`).
    return AppDefilement.feuilletage(context, child: _pages(context));
  }

  Widget _pages(BuildContext context) {
    return Directionality(
      // Le sens de lecture appartient au document, pas a l'application : on
      // tourne les pages d'un mushaf de la droite vers la gauche, meme quand
      // l'interface autour est en francais.
      textDirection: TextDirection.rtl,
      child: PageView.builder(
        controller: _controleur,
        // Les pages voisines sont preparees avant le geste : tourner une page
        // ne montre jamais un cadre vide.
        allowImplicitScrolling: true,
        itemCount: _nombreFeuillets,
        onPageChanged: (int feuillet) {
          // Une page demandee d'ailleurs (« Aller a », la reprise, la classe) :
          // le feuilletage la rejoint, personne ne l'a tournee.
          if (_feuilletDe(ref.read(lectureCoranProvider).page) == feuillet) {
            return;
          }
          ref
              .read(lectureCoranProvider.notifier)
              .allerA(
                _pageDe(feuillet),
                origine: OrigineNavigation.personnelle,
              );
        },
        // Une ouverture montee pendant le glisser, hors de la vue, se compose
        // au repos.
        itemBuilder: (BuildContext context, int feuillet) =>
            PageConstruiteAuRepos(
              controleur: _controleur,
              feuillet: feuillet,
              child: OuvertureMushaf(
                pageDeDroite: _pageDe(feuillet),
                doublePage: widget.doublePage,
                gouttiere: widget.gouttiere,
                papier: widget.lecteur,
                bornesEnMarge: widget.bornesEnMarge,
                onVerset: widget.onVerset,
              ),
            ),
      ),
    );
  }
}

/// Une ouverture : une page seule, ou deux pages en vis-a-vis.
class OuvertureMushaf extends ConsumerWidget {
  /// Cree une ouverture.
  const OuvertureMushaf({
    required this.pageDeDroite,
    required this.doublePage,
    required this.gouttiere,
    this.papier = false,
    this.bornesEnMarge = false,
    this.onVerset,
    super.key,
  });

  /// Voir [PageMadina15.papier].
  final bool papier;

  /// Voir [PageMadina15.bornesEnMarge].
  final bool bornesEnMarge;

  /// Voir [PageMadina15.onVerset].
  final void Function(String verset, Rect ancre)? onVerset;

  /// La page de droite, celle que l'on lit en premier.
  final int pageDeDroite;

  /// Vrai quand la place tient deux pages.
  final bool doublePage;

  /// La gouttiere laterale du gabarit courant.
  final double gouttiere;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int? numeroGauche = doublePage
        ? GeometrieMushaf.pageDeGaucheDe(pageDeDroite)
        : null;
    // Revue adverse finale (04/12, point 3) : une page en echec en cache se
    // relit a l'arrivee.
    return RelectureALArrivee(
      pages: <int>[pageDeDroite, ?numeroGauche],
      child: _corps(context, ref, numeroGauche),
    );
  }

  Widget _corps(BuildContext context, WidgetRef ref, int? numeroGauche) {
    // Le texte KFGQPC va avec UthmanicHafs, et seulement avec elle : sans la
    // police, la page de Medine ne se dessine pas, la page du mushaf rend le
    // texte Tanzil simple en police arabe de l'application.
    final bool police =
        ref.watch(policeMushafDisponibleProvider).value ?? false;

    final AsyncValue<PageMushafVM> droite = ref.watch(
      pageMushafProvider(pageDeDroite),
    );
    final AsyncValue<PageMushafVM>? gauche = numeroGauche == null
        ? null
        : ref.watch(pageMushafProvider(numeroGauche));

    // L'ouverture s'affiche d'un seul tenant : montrer une page puis l'autre
    // ferait changer la largeur des cadres sous les yeux du lecteur.
    final PageMushafVM? vueDroite = droite.hasValue ? droite.value : null;
    final PageMushafVM? vueGauche = gauche == null
        ? null
        : (gauche.hasValue ? gauche.value : null);
    // Le verset dont le menu est ouvert se surligne.
    final String? choisi = onVerset == null
        ? null
        : ref.watch(versetChoisiMushafProvider);
    final Set<String> surlignes = <String>{?choisi};
    // Les signets de la personne : dans son lecteur seulement, jamais sur la
    // page que la classe regarde.
    final Set<int> signets = !papier
        ? const <int>{}
        : <int>{
            for (final MarquePageMushaf m in ref.watch(
              preferencesMushafProvider.select(
                (PreferencesMushaf p) => p.marquePages,
              ),
            ))
              m.page,
          };
    final PlancheMushafVM? planche = _composer(
      droite: vueDroite,
      gauche: vueGauche,
      attendGauche: numeroGauche != null,
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        // La page de Medine n'est ni dans une carte ni dans une zone defilante.
        // Elle occupe toute la place entre l'en-tete et la barre de navigation,
        // avec une gouttiere fine, comme dans les applications de mushaf : le
        // corps du texte est calcule pour que les quinze lignes remplissent la
        // hauteur et la largeur.
        if (planche != null &&
            police &&
            planche.pages.every((PageMushafVM p) => p.estMadina15) &&
            contraintes.hasBoundedHeight) {
          return _OuvertureMadina15(
            planche: planche,
            contraintes: contraintes,
            papier: papier,
            bornesEnMarge: bornesEnMarge,
            onVerset: onVerset,
            versetsSurlignes: surlignes,
            signets: signets,
          );
        }
        final double utile = math.max(0, contraintes.maxWidth - gouttiere * 2);
        final bool deuxCadres = planche?.estDouble ?? numeroGauche != null;
        final double largeurCadre = deuxCadres
            ? math.max(0, (utile - AppSpacing.lg) / 2)
            : math.min(utile, AppPage.largeurLecture);

        return SingleChildScrollView(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: gouttiere,
            vertical: AppSpacing.sm,
          ),
          child: Semantics(
            label: planche != null && planche.estDouble
                ? t.tc.coran.mushaf.ouverture(
                    droite: planche.droite.numero,
                    gauche: planche.gauche!.numero,
                  )
                : null,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (planche == null)
                  SizedBox(
                    width: largeurCadre,
                    child: _CadreEnAttente(largeur: largeurCadre),
                  )
                else
                  for (final PageMushafVM page in planche.pages) ...<Widget>[
                    if (page != planche.droite)
                      const SizedBox(width: AppSpacing.lg),
                    SizedBox(
                      width: largeurCadre,
                      child: CadrePageMushaf(vue: page, largeur: largeurCadre),
                    ),
                  ],
              ],
            ),
          ),
        );
      },
    );
  }

  /// Compose l'ouverture, ou `null` tant qu'il manque une page.
  static PlancheMushafVM? _composer({
    required PageMushafVM? droite,
    required PageMushafVM? gauche,
    required bool attendGauche,
  }) {
    if (droite == null) {
      return null;
    }
    if (!attendGauche) {
      return PlancheMushafVM.simple(droite);
    }
    if (gauche == null) {
      return null;
    }
    return PlancheMushafVM.doublePage(droite: droite, gauche: gauche);
  }
}

/// Une ouverture du Mushaf de Medine : une page seule, ou deux pages en
/// vis-a-vis (grand ecran), chacune remplissant la hauteur disponible.
class _OuvertureMadina15 extends StatelessWidget {
  const _OuvertureMadina15({
    required this.planche,
    required this.contraintes,
    this.papier = false,
    this.bornesEnMarge = false,
    this.onVerset,
    this.versetsSurlignes = const <String>{},
    this.signets = const <int>{},
  });

  /// Les pages ou la personne a pose un signet.
  final Set<int> signets;

  final PlancheMushafVM planche;
  final BoxConstraints contraintes;
  final bool papier;
  final bool bornesEnMarge;
  final void Function(String verset, Rect ancre)? onVerset;
  final Set<String> versetsSurlignes;

  /// La cle du defilement d'une page a la largeur de l'ecran (tests).
  static const Key cleALaLargeur = ValueKey<String>('mushaf-page-a-la-largeur');

  @override
  Widget build(BuildContext context) {
    // Une gouttiere fine : la page est la matiere de l'ecran.
    const double gouttiere = AppSpacing.xs;
    if (!planche.estDouble && VuePageMushaf.pageALaLargeur(contraintes)) {
      // Le defilement est vertical : le feuilletage garde le glisser
      // horizontal, au doigt, sans rien changer a son geste.
      final PageMushafVM page = planche.droite;
      final double largeur = math.min(
        contraintes.maxWidth - 2 * gouttiere,
        VuePageMushaf.largeurMaximaleALaLargeur,
      );
      return SingleChildScrollView(
        key: cleALaLargeur,
        padding: const EdgeInsets.all(gouttiere),
        child: Center(
          child: Semantics(
            label: page.cote == CoteDePage.droite
                ? t.tc.coran.mushaf.coteDroite
                : t.tc.coran.mushaf.coteGauche,
            child: PageMadina15(
              vue: page,
              largeur: largeur,
              papier: papier,
              signet: signets.contains(page.numero),
              onVerset: onVerset,
              versetsSurlignes: versetsSurlignes,
            ),
          ),
        ),
      );
    }
    final int n = planche.pages.length;
    final double ecart = n > 1 ? AppSpacing.md : 0;
    final double largeurPage = math.max(
      0,
      (contraintes.maxWidth - 2 * gouttiere - ecart * (n - 1)) / n,
    );
    final double hauteur = math.max(0, contraintes.maxHeight - 2 * gouttiere);
    return Padding(
      padding: const EdgeInsets.all(gouttiere),
      child: Semantics(
        label: planche.estDouble
            ? t.tc.coran.mushaf.ouverture(
                droite: planche.droite.numero,
                gauche: planche.gauche!.numero,
              )
            : null,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            for (final PageMushafVM page in planche.pages) ...<Widget>[
              if (page != planche.droite) SizedBox(width: ecart),
              Semantics(
                label: page.cote == CoteDePage.droite
                    ? t.tc.coran.mushaf.coteDroite
                    : t.tc.coran.mushaf.coteGauche,
                child: PageMadina15(
                  vue: page,
                  enFace: page == planche.droite
                      ? planche.gauche
                      : planche.droite,
                  largeur: largeurPage,
                  hauteur: hauteur,
                  papier: papier,
                  signet: signets.contains(page.numero),
                  bornesEnMarge: bornesEnMarge,
                  onVerset: onVerset,
                  versetsSurlignes: versetsSurlignes,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Un cadre de page, en attendant que la page arrive.
class _CadreEnAttente extends StatelessWidget {
  const _CadreEnAttente({required this.largeur});

  final double largeur;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: largeur / GeometrieMushaf.ratioCadreTexte,
        ),
        child: const Skeleton.texte(lignes: 6),
      ),
    );
  }
}

/// Le cadre d'une page : la feuille, et ce qu'elle porte.
///
/// La hauteur **minimale** du cadre respecte la proportion de l'edition. Elle
/// grandit quand le texte de la page demande plus de place a une taille
/// lisible : sans les donnees de ligne, rien ne garantit qu'une page tienne en
/// quinze lignes a l'ecran, et couper le texte pour tenir dans un cadre serait
/// exactement l'improvisation que la specification interdit.
class CadrePageMushaf extends StatelessWidget {
  /// Cree un cadre de page.
  const CadrePageMushaf({required this.vue, required this.largeur, super.key});

  /// La page a rendre.
  final PageMushafVM vue;

  /// La largeur du cadre, qui fixe la mesure du texte.
  final double largeur;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);

    return Semantics(
      label: vue.cote == CoteDePage.droite
          ? t.tc.coran.mushaf.coteDroite
          : t.tc.coran.mushaf.coteGauche,
      child: AppCard(
        surface: palette.surfaceRaised,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: largeur / vue.ratioLargeurSurHauteur,
          ),
          // Ni `Expanded`, ni `mainAxisSize.max` : le cadre vit dans une zone
          // defilante, donc sa hauteur est non bornee. C'est le `minHeight`
          // ci-dessus qui donne au cadre la proportion de l'edition, et
          // `spaceBetween` qui colle le pied de page en bas quand la page
          // porte moins de texte que le cadre n'a de place.
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _ContenuDePage(vue: vue, largeur: largeur),
              const SizedBox(height: AppSpacing.md),
              _PiedDePage(vue: vue),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ce que la page porte, selon son etat.
class _ContenuDePage extends ConsumerWidget {
  const _ContenuDePage({required this.vue, required this.largeur});

  final PageMushafVM vue;
  final double largeur;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // L'enrobage peut fournir ses phrases (vouvoiement).
    final TextesLecteurCoran? enrobage = TextesLecteurCoran.de(context);
    final Widget contenu = switch (vue.etat) {
      // La page (texte et mise en page) arrive du moteur des livres ; pendant
      // l'attente, le squelette, comme pour la police. Passe 20 s sans reponse,
      // la page est dite « pas arrivee », sans cause (A8).
      EtatLecteur.chargement => AttentePageCoran(
        page: vue.numero,
        attente: const Skeleton.texte(lignes: 6),
        onReessayer: () => relireSourcesDeLaPage(ref, vue.numero),
        registre: registrePageNonArrivee(enrobage),
      ),
      // Une phrase vraie par cause.
      EtatLecteur.indisponible => EtatSansTexteLecteur(
        PageNonArrivee(
          page: vue.numero,
          cause: vue.causeEchec ?? CauseEchecPage.inconnue,
          onReessayer: () => relireSourcesDeLaPage(ref, vue.numero),
          registre: registrePageNonArrivee(enrobage),
        ),
      ),
      EtatLecteur.corpusAbsent => EtatSansTexteLecteur(
        EmptyState(
          message: t.eleve.coran.absent,
          invitation: enrobage?.absentDetail ?? t.eleve.coran.absentDetail,
          icone: AppIcons.rienAAfficher,
        ),
      ),
      EtatLecteur.lecture => TexteDePage(vue: vue, largeur: largeur),
    };
    // Revue finale (04/12, point F) : echec, attente, echec ne clignote pas.
    return AttenteApresEchec(
      identite: vue.numero,
      estEchec: (Widget w) => w is EtatSansTexteLecteur,
      estAttente: (Widget w) => w is AttentePageCoran,
      child: contenu,
    );
  }
}

/// Le texte d'une page.
///
/// Deux chemins, et un seul est emprunte aujourd'hui :
///
/// - **lignes reelles** : quand une source de layout les fournit, chaque ligne
///   est posee telle que l'edition la compose. Ce chemin est ecrit, il n'a
///   aucune donnee a rendre ;
/// - **flux continu** : les versets exacts de la page, composes dans la largeur
///   du cadre. C'est le chemin courant, et [NoticeComposition] le dit.
class TexteDePage extends ConsumerWidget {
  /// Cree le texte d'une page.
  const TexteDePage({required this.vue, required this.largeur, super.key});

  /// La page a rendre.
  final PageMushafVM vue;

  /// La largeur du cadre.
  final double largeur;

  /// L'etat qui dit que la page ne peut pas s'afficher (police absente, D9).
  static const Key cleCoranIndisponible = ValueKey<String>(
    'mushaf-page-indisponible',
  );

  static bool _estEchecPolice(Widget w) => w.key == cleCoranIndisponible;

  static bool _estAttentePolice(Widget w) => w is Skeleton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<bool> lecturePolice = ref.watch(
      policeMushafDisponibleProvider,
    );
    final bool police = lecturePolice.value ?? false;
    // Une source de layout reelle (quinze lignes, cadres de sourate, basmala,
    // rosaces) se compose en page du Mushaf de Medine, avec UthmanicHafs.
    // Jamais le texte KFGQPC sans elle.
    //
    // La police absente ne retombe plus sur le flux Tanzil simple, illisible a
    // cette echelle ; un etat visible dit ce qui manque et quoi faire (K-59).
    // Pendant sa lecture, un squelette plutot qu'un eclair de texte continu.
    if (vue.estMadina15 && !police) {
      // Relance comprise : l'ancienne phrase d'echec ne reste pas a l'ecran.
      if (policeEnLecture(lecturePolice)) {
        return AttenteApresEchec(
          identite: vue.numero,
          estEchec: _estEchecPolice,
          estAttente: _estAttentePolice,
          child: const Skeleton.texte(lignes: 6),
        );
      }
      final TextesLecteurCoran? enrobage = TextesLecteurCoran.de(context);
      final bool eleve = enrobage?.pourEleve ?? false;
      final bool vous = enrobage?.vouvoiement ?? false;
      void relancerPolice() {
        // Comme dans la salle : la lecture bloquee est abandonnee, puis la
        // preparation des polices repart.
        ref.read(chargeurLivresProvider).relancer();
        PolicesLivres.relancer();
        ref.invalidate(policeMushafDisponibleProvider);
      }

      // Revue adverse finale (04/12, point 5) : hors ligne d'abord, comme
      // partout ailleurs. « Vous etes hors ligne », jamais « prevenez la
      // direction » ; la preparation repart seule au retour du reseau.
      if (ref.watch(horsLigneProvider).value ?? false) {
        return AttenteApresEchec(
          identite: vue.numero,
          estEchec: _estEchecPolice,
          estAttente: _estAttentePolice,
          child: PageNonArrivee(
            key: cleCoranIndisponible,
            page: vue.numero,
            cause: CauseEchecPage.reseau,
            onReessayer: relancerPolice,
            registre: registrePageNonArrivee(enrobage),
          ),
        );
      }
      return AttenteApresEchec(
        identite: vue.numero,
        estEchec: _estEchecPolice,
        estAttente: _estAttentePolice,
        child: EmptyState(
          key: cleCoranIndisponible,
          message: t.salle.coran.indisponible,
          invitation: !eleve
              ? t.salle.coran.indisponibleDetail
              : vous
              ? t.salle.coran.indisponibleDetailEleve
              : t.salle.coran.indisponibleDetailEleveTu,
          icone: AppIcons.rienAAfficher,
          libelleAction: t.commun.reessayer,
          onAction: relancerPolice,
        ),
      );
    }
    if (vue.estMadina15 && police) {
      return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints contraintes) =>
            PageMadina15(
              vue: vue,
              largeur: contraintes.maxWidth.isFinite
                  ? contraintes.maxWidth
                  : largeur,
            ),
      );
    }
    final AppPalette palette = AppPalette.of(context);
    // La mesure vient du CADRE, pas de l'ecran : c'est toute la difference
    // avec le rendu actuel, et c'est ce qui rend la page reconnaissable.
    final MetriqueTexteCoran metrique = MetriqueTexteCoran.calculer(
      largeurDisponible: largeur,
      zoom: 1,
    );
    final TextStyle base = palette.inkStrong.applyTo(
      AppTypography.document(
        taille: metrique.tailleTexte,
        interligne: metrique.interligne,
      ),
    );

    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (vue.lignes.isNotEmpty && !vue.estMadina15)
            for (final SectionLigne ligne in vue.lignes)
              LigneComposee(ligne: ligne, style: base, echelle: metrique)
          else
            for (final SectionSourate section in vue.sections) ...<Widget>[
              if (section.commenceLaSourate) EnteteSourate(section: section),
              ParagrapheVersets(
                versets: section.versets,
                style: base,
                echelleRosace: metrique.echelleRosace,
              ),
              const SizedBox(height: AppSpacing.md),
            ],
        ],
      ),
    );
  }
}

/// Une ligne de l'edition, posee telle qu'elle est composee.
///
/// **Chemin non emprunte aujourd'hui** : aucune source de layout ne livre de
/// [SectionLigne]. Il est ecrit parce que c'est lui qui rend
/// `PortLayoutMushaf` utile : le jour ou les lignes arrivent, seul le port
/// change.
class LigneComposee extends StatelessWidget {
  /// Cree une ligne composee.
  const LigneComposee({
    required this.ligne,
    required this.style,
    required this.echelle,
    super.key,
  });

  /// La ligne a rendre.
  final SectionLigne ligne;

  /// Le style du texte du document.
  final TextStyle style;

  /// Les metriques courantes, pour la rosace.
  final MetriqueTexteCoran echelle;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          for (final SegmentVersetLigne segment
              in ligne.segments) ...<InlineSpan>[
            TextSpan(text: segment.texte),
            if (segment.termineLAyah) ...<InlineSpan>[
              const TextSpan(text: ' '),
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: ExcludeSemantics(
                  child: RosaceVerset(
                    numero: segment.ayah,
                    echelle: echelle.echelleRosace,
                  ),
                ),
              ),
              const TextSpan(text: ' '),
            ],
          ],
        ],
      ),
      textAlign: ligne.centree ? TextAlign.center : TextAlign.justify,
      style: style,
    );
  }
}

/// Les versets d'une sourate presents sur la page, en un seul flux.
///
/// **Un flux continu, et non une liste de cartes** : c'est la forme d'un
/// mushaf. Les numeros de verset passent par la rosace **dessinee** de
/// `RosaceVerset`, qui resout deja le piege U+06DD.
class ParagrapheVersets extends StatelessWidget {
  /// Cree un paragraphe de versets.
  const ParagrapheVersets({
    required this.versets,
    required this.style,
    required this.echelleRosace,
    super.key,
  });

  /// Les versets a poser.
  final List<VersetCoran> versets;

  /// Le style du texte du document.
  final TextStyle style;

  /// Le grossissement de la rosace.
  final double echelleRosace;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          for (final VersetCoran verset in versets) ...<InlineSpan>[
            TextSpan(text: '${verset.texte} '),
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              // La numerotation est un repere de mise en page, pas du texte
              // revele : un lecteur d'ecran doit lire le verset, pas epeler
              // son numero au milieu de la phrase.
              child: ExcludeSemantics(
                child: RosaceVerset(
                  numero: verset.numero,
                  echelle: echelleRosace,
                ),
              ),
            ),
            const TextSpan(text: ' '),
          ],
        ],
      ),
      textAlign: TextAlign.justify,
      style: style,
    );
  }
}

/// Le titre d'une sourate qui commence sur cette page.
class EnteteSourate extends StatelessWidget {
  /// Cree un en-tete de sourate.
  const EnteteSourate({required this.section, super.key});

  /// La section concernee.
  final SectionSourate section;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final Sourate? sourate = section.sourate;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        children: <Widget>[
          // Sans la mise en page de l'edition, rien n'impose la taille du nom :
          // elle suit le reglage du texte.
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final double taille = EnteteSourateOrnee.tailleReglee(
                MediaQuery.textScalerOf(context).scale(24),
                largeur: c.maxWidth,
                nomLePlusLong: EnteteSourateOrnee.nomLePlusLongDocument,
              );
              return SizedBox(
                height: EnteteSourateOrnee.hauteurPour(taille),
                child: EnteteSourateOrnee(
                  titre: sourate?.titreArabe ?? '',
                  couleur: palette.surfacePrimary.background,
                  fond: palette.washAccent.background,
                  nomLePlusLong: EnteteSourateOrnee.nomLePlusLongDocument,
                  taille: taille,
                  style: AppTypography.document(
                    taille: taille,
                    interligne: 1.2,
                  ).copyWith(color: palette.washAccent.onBackground),
                ),
              );
            },
          ),
          if (sourate != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              // En arabe, le nom est deja au-dessus.
              <String>[
                if (sourate.nom != sourate.titreArabe) sourate.nom,
                sourate.mecquoise
                    ? t.eleve.coran.mecquoise
                    : t.eleve.coran.medinoise,
              ].join(' - '),
              textAlign: TextAlign.center,
              style: palette.inkMuted.applyTo(
                textes.bodySmall ?? const TextStyle(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Le pied de page : numero, juz, cote, et l'etat de la composition.
class _PiedDePage extends ConsumerWidget {
  const _PiedDePage({required this.vue});

  final PageMushafVM vue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<bool> lecture = ref.watch(policeMushafDisponibleProvider);
    // Pendant le chargement de la police, la composition n'est pas dite
    // indisponible ; seul un echec le dit. Revue finale (04/12, point B) :
    // pendant une relance de la police, la composition n'est pas dite «
    // approchee » (`policeEnLecture`, comme le texte de la page) ; seul un
    // echec le dit.
    final bool police = policeEnLecture(lecture) || lecture.value == true;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        NoticeComposition(
          // Pendant que la tranche de la page arrive, ou si elle n'a pas pu
          // arriver, la page attendue est celle de l'edition : elle n'est pas
          // dite « approchee ».
          fidelite: vue.etat != EtatLecteur.lecture && vue.lignesPromises
              ? DisponibiliteLayout.fidele
              // Sans la police, la page est composee d'apres le texte Tanzil :
              // la composition n'est pas celle de l'edition.
              : vue.estMadina15 && !police
              ? DisponibiliteLayout.indisponible
              : vue.fidelite,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          <String>[
            t.commun.formats.pageSur(
              page: '${vue.numero}',
              total: '${vue.nombrePages}',
            ),
            if (vue.juzNumero != null)
              t.eleve.coran.juz(juz: '${vue.juzNumero}'),
            vue.cote == CoteDePage.droite
                ? t.tc.coran.mushaf.coteDroite
                : t.tc.coran.mushaf.coteGauche,
          ].join(' . '),
          textAlign: TextAlign.center,
          style: palette.inkFaint.applyTo(
            AppTypography.tabulaire(textes.labelSmall ?? const TextStyle()),
          ),
        ),
      ],
    );
  }
}

/// Ce que la composition de la page vaut reellement.
///
/// **Elle n'est pas masquable et ne vit pas dans un reglage.** Une page
/// approximee qui ne le dirait pas tromperait exactement les lecteurs qui ont
/// le plus besoin de la verite : ceux qui memorisent par la position des mots.
class NoticeComposition extends StatelessWidget {
  /// Cree la notice.
  const NoticeComposition({required this.fidelite, super.key});

  /// L'etat de la composition.
  final DisponibiliteLayout fidelite;

  @override
  Widget build(BuildContext context) => Directionality(
    // Une phrase francaise, au sens de la langue de l'interface (le point final
    // reste a la fin), meme posee dans une page feuilletee de droite a gauche.
    textDirection: sensInterface(context),
    child: _notice(context),
  );

  Widget _notice(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;

    if (fidelite == DisponibiliteLayout.fidele) {
      return Text(
        t.tc.coran.fidelite.fidele,
        textAlign: TextAlign.center,
        style: palette.inkFaint.applyTo(textes.labelSmall ?? const TextStyle()),
      );
    }

    final AppColorPair fond = palette.washWarning;
    return DecoratedBox(
      // Une notice posee DANS une carte prend le cran de rayon inferieur.
      decoration: fond.decoration(
        borderRadius: AppRadius.arrondiEnfantDe(AppRadius.md),
        side: palette.borderHairline.asBorderSide(),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              t.tc.coran.fidelite.approchee,
              textAlign: TextAlign.center,
              style: fond.applyTo(textes.labelMedium ?? const TextStyle()),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              t.tc.coran.fidelite.approcheeDetail,
              textAlign: TextAlign.center,
              style: fond.applyTo(textes.labelSmall ?? const TextStyle()),
            ),
          ],
        ),
      ),
    );
  }
}
