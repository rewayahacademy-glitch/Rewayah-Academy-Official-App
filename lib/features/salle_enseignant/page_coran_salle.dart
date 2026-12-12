// D9 (24/10/2026, decision du pilote deleguee par le directeur) : en salle,
// la page du Coran presentee se lit comme dans un mushaf, quinze lignes de
// l'edition de Medine, et non plus en texte continu.
//
// Le composant partage de page que `panneau_enseignant.dart` attendait
// (« faute d'un widget partage de page de mushaf ») : `pageMushafProvider`
// assemble corpus, sourates et mise en page ; `PageMadina15` compose la page
// avec UthmanicHafs. Sans cette police ou sans mise en page Madina, un etat
// visible dit ce qui manque et quoi faire (K-59), jamais un texte continu
// illisible.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/service_coran.dart' show pagesMushafMedine;
import '../../core/coran/vue_lecteur.dart' show CauseEchecPage, EtatLecteur;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres/moteur_livres.dart' show progresPageCoranProvider;
import '../../core/mouvement/attente_apres_echec.dart';
import '../../core/mouvement/passage_salle.dart' show FonduAuChangement;
import '../../core/reseau/service_reseau.dart' show horsLigneProvider;
import '../../core/tc_coran/moteur_mushaf.dart';
import '../../core/tc_coran/page_mushaf_vm.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/skeleton.dart';
import '../salle_seance/telephone_plein_ecran.dart'
    show arrondiPageSalle, pleinEcranSalle;
import '../tc_mushaf/page_madina_15.dart';
import '../tc_mushaf/page_non_arrivee.dart';
import '../tc_mushaf/police_mushaf.dart';
import '../tc_mushaf/preparation_pages_madina15.dart';

/// Vrai quand la page [numero] se compose vraiment (mise en page Madina et
/// police UthmanicHafs lues) : la salle ne lui donne toute la largeur ou
/// toute la hauteur qu'alors ; un etat d'attente ou d'erreur garde la
/// composition qui tient son action a l'ecran (SALLE-ERR-320-1).
bool pageCoranLisible(WidgetRef ref, int numero) =>
    ref.watch(pageMushafProvider(numero)).value?.estMadina15 == true &&
    ref.watch(policeMushafDisponibleProvider).value == true;

/// Vrai quand la page [numero] montre son etat d'erreur (« Reessayer ») :
/// mise en page et police lues, mais la page ne se compose pas. Pendant
/// l'attente, faux.
bool pageCoranEnErreur(WidgetRef ref, int numero) {
  final AsyncValue<PageMushafVM> page = ref.watch(pageMushafProvider(numero));
  final AsyncValue<bool> police = ref.watch(policeMushafDisponibleProvider);
  final bool resolues =
      (page.hasValue || page.hasError) &&
      !policeEnLecture(police) &&
      !_miseEnPageEnLecture(ref, numero);
  return resolues && !pageCoranLisible(ref, numero);
}

/// PAGES-FLUIDES : vrai tant que la mise en page de [numero] (ou ce que sa
/// source promet) n'est pas encore lue. La page calculee se resout alors
/// sans lignes : ce n'est pas une erreur, c'est une attente.
bool _miseEnPageEnLecture(WidgetRef ref, int numero) {
  bool attend(AsyncValue<Object?> v) =>
      (!v.hasValue && !v.hasError) || (v.isLoading && !v.hasValue);
  return attend(ref.watch(layoutPageProvider(numero))) ||
      attend(ref.watch(disponibiliteLayoutProvider));
}

/// S0 : les etats de la page et du panneau de l'enseignant se posent sur
/// la carte claire de la salle de seance, et non plus sur son fond
/// (`PageImmersive`) : leur encre est alors celle de la carte.
class SurCarteSalle extends InheritedWidget {
  /// Pose [child] sur la carte de la salle de seance.
  const SurCarteSalle({required super.child, super.key});

  @override
  bool updateShouldNotify(SurCarteSalle ancien) => false;
}

/// SALLE-ENCRE-1 : l'encre des etats sans page, celle du fond de la salle
/// (`surfaceInverse`), ou celle de la carte sous [SurCarteSalle].
AppColorPair encreSalle(BuildContext context) {
  final AppPalette palette = AppPalette.of(context);
  return context.dependOnInheritedWidgetOfExactType<SurCarteSalle>() == null
      ? palette.surfaceInverse
      : palette.surfaceRaised;
}

/// La page [numero] du mushaf, telle que la salle la montre.
///
/// PAGES-FLUIDES (directeur, 12/11/2026 : « tourner une page donne
/// l'impression que ca plante ») :
///
/// - **l'ancienne page reste** a l'ecran tant que la nouvelle n'est pas
///   composee, puis la nouvelle entre par un fondu court
///   ([FonduAuChangement], [AppMouvement.fonduEntree]) ; sous « reduire les
///   animations », le changement est immediat ;
/// - le squelette ne sert qu'au tout premier affichage, a la forme d'une page
///   entiere ;
/// - les pages voisines (precedente et suivante) sont lues en avance
///   ([pagesVoisines]) : le tour suivant n'attend aucune lecture.
class PageCoranSalle extends ConsumerStatefulWidget {
  /// Cree la page.
  const PageCoranSalle({
    required this.numero,
    this.surCarte = false,
    this.enPreparation = false,
    this.pourEleve = false,
    this.tutoie = false,
    super.key,
  });

  /// Revue finale (04/12, point 2) : vrai quand la salle montre cette page a
  /// qui ne la presente pas (l'eleve) : la phrase l'envoie vers son
  /// enseignant, jamais vers la direction. Fourni par la salle, qui sait qui
  /// presente ; ce widget ne lit aucun role.
  final bool pourEleve;

  /// Le tutoiement de la salle (Interface guidee), lu par la salle.
  final bool tutoie;

  /// S0 : posee dans la surface a page fixe de la salle de seance.
  final bool surCarte;

  /// Le numero de la page du mushaf, de 1 a 604.
  final int numero;

  /// PAGES-FLUIDES : vrai quand l'enseignant a demande une autre page, qui
  /// n'est pas encore lue : une barre fine le dit en tete de la page (le
  /// geste est compris), l'ancienne page reste lisible dessous.
  final bool enPreparation;

  /// La page composee (tests et captures).
  static const Key cle = ValueKey<String>('page-coran-salle');

  /// L'etat qui dit que la page ne peut pas s'afficher.
  static const Key cleIndisponible = ValueKey<String>(
    'page-coran-salle-indisponible',
  );

  /// PAGES-FLUIDES : le squelette du premier affichage, a la forme d'une page.
  static const Key cleSquelette = ValueKey<String>('page-coran-salle-attente');

  /// PAGES-FLUIDES : la barre « page demandee, en lecture ».
  static const Key clePreparation = ValueKey<String>(
    'page-coran-salle-preparation',
  );

  @override
  ConsumerState<PageCoranSalle> createState() => _EtatPageCoranSalle();
}

class _EtatPageCoranSalle extends ConsumerState<PageCoranSalle>
    with WidgetsBindingObserver {
  /// La derniere page composee : elle reste a l'ecran pendant que la
  /// suivante se lit.
  PageMushafVM? _montree;

  /// Revue du pilote (04/12, point 2) : la page demandee pendant que
  /// l'ancienne reste montree, et son delai de 20 s (A8).
  int? _attendue;
  late final DelaiSansNouvelle _delai;
  bool _perdue = false;

  RegistrePageNonArrivee get _registre =>
      registreSalle(pourEleve: widget.pourEleve, tutoie: widget.tutoie);

  @override
  void initState() {
    super.initState();
    // Revue finale (04/12, point 3) : « pas arrivee » apres 20 s sans aucun
    // octet recu pour CETTE page, jamais pendant qu'elle avance.
    WidgetsBinding.instance.addObserver(this);
    _delai = DelaiSansNouvelle(
      surPerdu: () {
        if (mounted) setState(() => _perdue = true);
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _delai.arreter();
    super.dispose();
  }

  /// Revue finale (04/12, point A) : une page, ou sa voisine preparee, qui a
  /// echoue pendant une coupure se relit sans appui, au tour de page et au
  /// retour de l'application au premier plan.
  void _relireLesEchecs() {
    for (final int n in <int>[widget.numero, ...pagesVoisines(widget.numero)]) {
      relireSiEnEchec(ref, n);
    }
  }

  @override
  void didUpdateWidget(PageCoranSalle ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.numero != widget.numero) _relireLesEchecs();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    if (etat == AppLifecycleState.resumed) _relireLesEchecs();
  }

  /// Arme le delai de [numero], une fois par page demandee.
  void _attendre(int numero) {
    if (_attendue == numero) return;
    _attendue = numero;
    _perdue = false;
    _delai.armer(ref.read(progresPageCoranProvider(numero)));
  }

  /// La page demandee est la, ou on la relit : plus de delai.
  void _finAttente() {
    _delai.arreter();
    _attendue = null;
    _perdue = false;
  }

  // MUSHAF-FLUIDE (10/12/2026) : la page precedente et la suivante sont
  // mesurees au repos ; le tour de page ne mesure plus rien dans l'image du
  // geste (une page par tour dans la salle : une de chaque cote).
  @override
  Widget build(BuildContext context) => PreparationPagesMadina15(
    page: widget.numero,
    portee: 1,
    child: widget.surCarte ? SurCarteSalle(child: _page()) : _page(),
  );

  // Revue finale (04/12, point F) : echec, attente, echec ne clignote pas.
  Widget _page() => Builder(
    builder: (BuildContext context) => AttenteApresEchec(
      identite: widget.numero,
      estEchec: (Widget w) =>
          w is PageNonArrivee || w.key == PageCoranSalle.cleIndisponible,
      estAttente: (Widget w) =>
          w is AttentePageCoran || w.key == PageCoranSalle.cleSquelette,
      child: _rendu(context),
    ),
  );

  /// Lit en avance les pages voisines de [numero]. Les familles de pages ne
  /// se jettent pas : une lecture faite reste en cache pour le tour suivant.
  /// LIVRES-2 : aucune requete en base ; une voisine est le plus souvent dans
  /// la meme tranche de vingt pages, deja lue, et sinon sa tranche est un
  /// petit fichier du site, garde sur l'appareil.
  void _prechargerVoisines(int numero) {
    for (final int voisine in pagesVoisines(numero)) {
      ref.read(pageMushafProvider(voisine));
    }
  }

  Widget _rendu(BuildContext context) {
    final int numero = widget.numero;
    final AsyncValue<PageMushafVM> page = ref.watch(pageMushafProvider(numero));
    final AsyncValue<bool> police = ref.watch(policeMushafDisponibleProvider);
    // Les etats sans page se posent sur le fond de la salle (SALLE-ENCRE-1).
    final AppColorPair salle = encreSalle(context);
    // Revue du pilote (04/12, point mineur) : un numero hors de l'edition
    // n'est pas une page « pas arrivee » ; « Reessayer » n'y changerait rien.
    if (numero < 1 || numero > pagesMushafMedine) {
      _montree = null;
      _finAttente();
      return EmptyState(
        key: PageCoranSalle.cleIndisponible,
        message: t.tc.coran.echecPage.salleHorsEditionTitre(page: numero),
        invitation: t.tc.coran.echecPage.salleHorsEdition,
        icone: AppIcons.rienAAfficher,
        encre: salle,
      );
    }
    _prechargerVoisines(numero);

    // `hasValue` et non le type d'execution (piege deja paye, lib/CLAUDE.md).
    final bool resolue =
        (page.hasValue || page.hasError) && !policeEnLecture(police);
    final PageMushafVM? vue = page.value;
    final bool lisible =
        resolue &&
        vue != null &&
        vue.numero == numero &&
        vue.estMadina15 &&
        police.value == true;
    if (lisible) {
      _montree = vue;
      _finAttente();
      return _composee(context, vue);
    }
    // En lecture (premiere lecture, ou relecture apres un changement de
    // source) : l'ancienne page reste ; sans ancienne page, la forme d'une
    // page.
    // Revue adverse finale (04/12, point 1) : un echec connu de CETTE page se
    // dit tout de suite, meme si la police se prepare encore (ou se relance
    // apres « Reessayer ») ; il n'attend pas la borne de la police.
    final bool echecConnu =
        vue != null &&
        vue.numero == numero &&
        vue.etat == EtatLecteur.indisponible &&
        !page.isLoading;
    final bool enLecture =
        !echecConnu &&
        (!resolue ||
            _miseEnPageEnLecture(ref, numero) ||
            (page.isLoading && !page.hasError) ||
            // Revue finale (04/12, point 2) : une relecture apres un echec
            // rend une page en chargement (la source se relit) : une attente,
            // jamais l'ancienne cause.
            (vue != null &&
                vue.numero == numero &&
                vue.etat == EtatLecteur.chargement));
    if (enLecture) {
      final PageMushafVM? ancienne = _montree;
      // Revue finale (04/12, point 1) : la page est arrivee (sans echec), la
      // mise en page aussi, et c'est la police qui se prepare encore. Le delai de 20 s ne vaut que
      // quand c'est la PAGE qui manque : ici, une attente sans phrase
      // d'echec, et sans bouton qui ne relancerait rien. La preparation de la
      // police a sa propre borne (90 s) ; a cette borne, la phrase de la
      // police s'affiche (plus bas).
      final bool policeSeule =
          vue != null &&
          vue.numero == numero &&
          vue.etat != EtatLecteur.chargement &&
          vue.etat != EtatLecteur.indisponible &&
          page.hasValue &&
          policeEnLecture(police) &&
          !_miseEnPageEnLecture(ref, numero);
      if (policeSeule) {
        _finAttente();
        return ancienne == null
            ? _squelette(context)
            : _composee(
                context,
                ancienne,
                enAttente: ancienne.numero != numero,
              );
      }
      // Revue du pilote (04/12, point 2) : l'ancienne page reste, mais la
      // barre dit que la page demandee se lit, et passe 20 s sans reponse,
      // « la page N n'est pas arrivee » et « Reessayer » (A8).
      // Le delai vit ici, et non dans `AttentePageCoran` : envelopper la
      // page changerait l'arbre, et la nouvelle page perdrait son fondu.
      if (ancienne != null && ancienne.numero != numero) {
        _attendre(numero);
        if (_perdue) {
          return PageNonArrivee(
            key: PageCoranSalle.cleIndisponible,
            page: numero,
            cause: CauseEchecPage.inconnue,
            onReessayer: () {
              setState(_finAttente);
              _relire(numero);
            },
            registre: _registre,
            encre: salle,
          );
        }
        return _composee(context, ancienne, enAttente: true);
      }
      _finAttente();
      return ancienne != null
          ? _composee(context, ancienne)
          : AttentePageCoran(
              // CHARGEMENT-CODE-1 : passe 20 s sans reponse, la page est dite
              // « pas arrivee », sans cause (A8).
              page: numero,
              attente: _squelette(context),
              onReessayer: () => _relire(numero),
              registre: _registre,
              encre: salle,
            );
    }
    _montree = null;
    _finAttente();
    if (vue != null && vue.numero == numero) {
      // Revue du pilote (04/12, point mineur) : le texte de cette page n'est
      // pas installe. Reessayer n'y changerait rien : la phrase le dit, sans
      // bouton.
      if (vue.etat == EtatLecteur.corpusAbsent) {
        return EmptyState(
          key: PageCoranSalle.cleIndisponible,
          message: t.tc.coran.echecPage.salleAbsenteTitre(page: numero),
          invitation: switch (_registre) {
            RegistrePageNonArrivee.salleEleve =>
              t.tc.coran.echecPage.eleveAbsente,
            RegistrePageNonArrivee.salleEleveTutoiement =>
              t.tc.coran.echecPage.eleveTuAbsente,
            _ => t.tc.coran.echecPage.salleAbsente,
          },
          icone: AppIcons.rienAAfficher,
          encre: salle,
        );
      }
      // Revue du pilote (04/12, point 5) : le texte est arrive, la
      // composition de Medine non. La phrase le dit, avec sa cause ; ce
      // n'est pas une page « pas arrivee ».
      if (vue.etat == EtatLecteur.lecture && !vue.estMadina15) {
        // Revue finale (04/12, point 4) : hors ligne d'abord, comme la page
        // « pas arrivee » et le panneau : « Vous etes hors ligne », sans
        // bouton, et la page se relit seule au retour du reseau.
        if (ref.watch(horsLigneProvider).value ?? false) {
          return PageNonArrivee(
            key: PageCoranSalle.cleIndisponible,
            page: numero,
            cause: CauseEchecPage.reseau,
            onReessayer: () => _relire(numero),
            registre: _registre,
            encre: salle,
          );
        }
        return EmptyState(
          key: PageCoranSalle.cleIndisponible,
          message: t.tc.coran.echecPage.compositionTitre(page: numero),
          invitation: _phraseComposition(vue.causeComposition, _registre),
          icone: AppIcons.rienAAfficher,
          libelleAction: t.commun.reessayer,
          onAction: () => _relire(numero),
          encre: salle,
        );
      }
    }
    // CHARGEMENT-CODE-1 (K-59) : la phrase de la police seulement quand c'est
    // la police qui manque ; une page qui n'est pas arrivee dit sa cause.
    final bool pageEnDefaut = vue == null || vue.numero != numero
        ? page.hasError
        : vue.etat == EtatLecteur.indisponible;
    final bool policeEnDefaut =
        !policeEnLecture(police) && (police.hasError || police.value == false);
    if (policeEnDefaut && !pageEnDefaut) {
      // Revue adverse finale (04/12, point 5) : hors ligne d'abord, comme
      // partout ailleurs ; jamais « prevenez la direction » hors ligne.
      if (ref.watch(horsLigneProvider).value ?? false) {
        return PageNonArrivee(
          key: PageCoranSalle.cleIndisponible,
          page: numero,
          cause: CauseEchecPage.reseau,
          onReessayer: () => _relire(numero),
          registre: _registre,
          encre: salle,
        );
      }
      return EmptyState(
        key: PageCoranSalle.cleIndisponible,
        message: t.salle.coran.indisponible,
        invitation: switch (_registre) {
          RegistrePageNonArrivee.salleEleve =>
            t.salle.coran.indisponibleDetailEleve,
          RegistrePageNonArrivee.salleEleveTutoiement =>
            t.salle.coran.indisponibleDetailEleveTu,
          _ => t.salle.coran.indisponibleDetail,
        },
        icone: AppIcons.rienAAfficher,
        libelleAction: t.commun.reessayer,
        onAction: () => _relire(numero),
        encre: salle,
      );
    }
    return PageNonArrivee(
      key: PageCoranSalle.cleIndisponible,
      page: numero,
      cause: vue != null && vue.numero == numero
          ? vue.causeEchec ?? CauseEchecPage.inconnue
          : causeEchecDe(
              page.error,
              horsLigne: ref.watch(horsLigneProvider).value ?? false,
            ),
      onReessayer: () => _relire(numero),
      registre: _registre,
      encre: salle,
    );
  }

  /// La phrase de la composition manquante, selon sa cause et selon qui la
  /// lit : qui ne presente pas la page est renvoye vers son enseignant. (Hors
  /// ligne, l'appelant n'arrive pas ici.)
  static String _phraseComposition(
    CauseEchecPage? cause,
    RegistrePageNonArrivee registre,
  ) {
    final e = t.tc.coran.echecPage;
    final bool tu = registre == RegistrePageNonArrivee.salleEleveTutoiement;
    final bool eleve = registre == RegistrePageNonArrivee.salleEleve || tu;
    return switch (cause) {
      CauseEchecPage.reseau =>
        tu ? e.eleveTuCompositionReseau : e.compositionReseau,
      CauseEchecPage.serveur =>
        tu
            ? e.eleveTuCompositionServeur
            : eleve
            ? e.eleveCompositionServeur
            : e.compositionServeur,
      CauseEchecPage.integrite =>
        tu
            ? e.eleveTuCompositionIntegrite
            : eleve
            ? e.eleveCompositionIntegrite
            : e.compositionIntegrite,
      CauseEchecPage.inconnue || null =>
        tu
            ? e.eleveTuCompositionInconnue
            : eleve
            ? e.eleveCompositionInconnue
            : e.compositionInconnue,
    };
  }

  /// RECHARGE-1 (03/11/2026) : la page se calcule a partir de quatre
  /// lectures ; une source en echec restait en echec si on n'invalidait que
  /// la page. On relit tout, police comprise.
  void _relire(int numero) {
    ref.invalidate(policeMushafDisponibleProvider);
    relireSourcesDeLaPage(ref, numero);
  }

  /// PAGES-FLUIDES : le premier affichage, a la forme d'une page entiere
  /// (et non six lignes en haut d'un ecran vide).
  Widget _squelette(BuildContext context) {
    final bool plein = pleinEcranSalle(context);
    return Padding(
      key: PageCoranSalle.cleSquelette,
      padding: plein ? EdgeInsets.zero : const EdgeInsets.all(AppSpacing.md),
      child: LayoutBuilder(
        builder: (BuildContext _, BoxConstraints c) {
          final double largeur = c.maxWidth.isFinite ? c.maxWidth : 0;
          final double naturelle = largeur * ratioHauteurPageMadina15;
          final double hauteur = c.maxHeight.isFinite
              ? (plein ? c.maxHeight : math.min(c.maxHeight, naturelle))
              : naturelle;
          return Center(
            child: Skeleton(hauteur: hauteur, largeur: largeur),
          );
        },
      ),
    );
  }

  Widget _composee(
    BuildContext context,
    PageMushafVM vue, {
    bool enAttente = false,
  }) {
    final AppPalette palette = AppPalette.of(context);
    final AppMetriques metriques = AppMetriques.of(context);
    final bool plein = pleinEcranSalle(context);
    // Meme papier que la bibliotheque personnelle (`surfaceRaised`, SALLE-PAGE-THEME,
    // 12/12/2026) : un texte coranique ne se lit pas sur un fond de scene video.
    return DecoratedBox(
      key: PageCoranSalle.cle,
      // S0.2c, K4 : dans `/salle`, la page remplit sa boite. Amende par la
      // demande du directeur du 12/11/2026 (cadre et marges, PAGES-FLUIDES) :
      // la boite de la page est entouree d'une marge et arrondie
      // (`margesPageSalle`, `pageSalle`) ; la page en suit l'arrondi.
      decoration: palette.surfaceRaised.decoration(
        borderRadius: plein ? arrondiPageSalle : metriques.arrondi,
      ),
      // S0.2d, K4 : aucune marge interieure en plein cadre ; la marge est
      // celle de la boite (demande du directeur du 12/11/2026).
      child: Padding(
        padding: plein ? EdgeInsets.zero : const EdgeInsets.all(AppSpacing.md),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints contraintes) =>
                    FonduAuChangement(
                      cle: vue.numero,
                      child: Center(
                        child: PageMadina15(
                          vue: vue,
                          largeur: contraintes.maxWidth,
                          hauteur: contraintes.maxHeight.isFinite
                              ? contraintes.maxHeight
                              : null,
                          pleineHauteur: plein,
                        ),
                      ),
                    ),
              ),
            ),
            if (widget.enPreparation || enAttente)
              PositionedDirectional(
                top: 0,
                start: 0,
                end: 0,
                child: _BarrePreparation(palette: palette),
              ),
          ],
        ),
      ),
    );
  }
}

/// PAGES-FLUIDES : la barre fine qui dit « la page demandee se lit ». Sous
/// « reduire les animations », une barre fixe : l'information reste, sans
/// mouvement.
///
/// C7-BUGS 2 (directeur, 01/12/2026) : elle ne s'allume qu'apres
/// [AppMouvement.delaiBarrePreparation]. Avant, elle naissait des la demande
/// et disparaissait des la page lue (souvent moins de 0,3 s) : un trait
/// anime traversait toute la largeur de la page en un eclair, a chaque tour
/// de page non prechargee. Meme regle que le squelette
/// ([AppMouvement.delaiSquelette]) : sous le delai, on n'affiche rien.
class _BarrePreparation extends StatefulWidget {
  const _BarrePreparation({required this.palette});

  final AppPalette palette;

  @override
  State<_BarrePreparation> createState() => _EtatBarrePreparation();
}

class _EtatBarrePreparation extends State<_BarrePreparation> {
  Timer? _minuteur;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _minuteur = Timer(AppMouvement.delaiBarrePreparation, () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: LinearProgressIndicator(
        key: PageCoranSalle.clePreparation,
        value: AppMouvement.mouvementReduit(context) ? 1 : null,
        minHeight: AppSpacing.xs,
        color: widget.palette.surfacePrimary.background,
        backgroundColor: widget.palette.surfaceSunken.background,
      ),
    );
  }
}
