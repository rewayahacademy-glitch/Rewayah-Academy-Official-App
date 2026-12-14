import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/service_coran.dart';
import '../../core/coran/sommaire_sourates.dart';
import '../../core/coran/vue_lecteur.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/service_reseau.dart' show horsLigneProvider;
import '../../core/tc_coran/moteur_mushaf.dart';
import '../../core/tc_coran/page_mushaf_vm.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/video/video_session_provider.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/barre_precedent_suivant.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/local_feedback.dart';
import '../tc_mushaf/page_non_arrivee.dart';
import 'page_coran_salle.dart';
import 'presentation_coran.dart';
import 'vue_presentation.dart';

/// `ENS-03` : la surface de l'enseignant dans la salle, le contenu presente.
///
/// **Ce panneau n'est pas un second ecran de salle.** La salle est un seul ecran
/// pour quatre roles (`lib/features/salle/salle_page.dart`) : la scene video, la
/// vignette locale, la liste de presence, le micro, la camera, la sortie et le
/// bandeau permanent y vivent deja, pour l'eleve comme pour l'enseignant. Ce
/// panneau ajoute la seule chose que l'enseignant a en plus : **le document
/// presente au groupe, et les gestes qui le tournent.** Il est insere par
/// l'integration en un seul point, et il ne reproduit aucune commande de
/// `salle_page` -- un second micro ou une seconde sortie sur le meme ecran
/// finirait par ne plus dire la meme chose que le premier.
///
/// Ce qu'il tient, dans l'ordre de la hierarchie de la salle :
///
/// 1. **le contenu pedagogique actif** : la page du mushaf presentee, rendue
///    ici comme le lecteur de l'eleve la rend chez lui -- a partir des versets,
///    jamais d'un PDF, d'une image ni d'une video (invariant J6) ;
/// 2. **les controles pedagogiques** : ouvrir le Coran, presenter la page
///    precedente ou suivante. Ils sont de premier niveau, dans le flux, et **ne
///    recouvrent jamais le texte** ;
/// 3. **l'etat du lien**, en mots, et seulement quand il change ce que
///    l'enseignant peut faire de sa page.
///
/// [QURAN-STAGE] Ce qui voyage est un **pointeur** -- page, sourate, verset --
/// et chaque client rend le Coran avec son propre lecteur. La position de
/// lecture personnelle d'un eleve n'est jamais ecrite d'ici (invariant J2) : le
/// contenu presente est ephemere, il vit le temps de la seance dans le moteur.
///
/// **Contrat de placement.** Le panneau se pose dans une region de **hauteur
/// bornee** -- le `child` de `PageImmersive`, une colonne laterale dimensionnee,
/// un `Expanded` : son texte defile a l'interieur, et rien n'y suppose autre
/// chose du parent qu'une largeur contrainte. Il se rend aux trois gabarits.
class PanneauEnseignantSalle extends ConsumerWidget {
  /// Cree le panneau pour une seance.
  const PanneauEnseignantSalle({
    required this.seanceId,
    this.peutPresenter = true,
    super.key,
  });

  /// La seance en cours.
  ///
  /// Elle n'ouvre aucune lecture ici : le contenu presente ne vit pas en base,
  /// il vit dans le moteur temps reel. Elle sert a deux choses -- **identifier
  /// l'etat local du panneau**, pour qu'un cours ne reprenne pas l'ecran du
  /// precedent, et nommer la salle dans laquelle ce panneau parle, ce qu'il
  /// faudra pour journaliser un tour de page le jour ou le protocole le
  /// demandera.
  final String seanceId;

  /// Le droit de presenter, celui du jeton (`can_publish_data`).
  ///
  /// Vrai par defaut : l'integration n'insere aujourd'hui ce panneau que pour
  /// un enseignant dont le jeton porte ce droit (voir le commentaire de
  /// `build`). C'est la ligne qui le branchera ; elle permet deja de verifier
  /// l'etat « sans droit » a sa vraie place (SALLE-ERR-320-1).
  final bool peutPresenter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<EtatSalle> lien = ref.watch(etatLienSalleProvider);
    final AsyncValue<ContenuPresente?> contenu = ref.watch(
      contenuPresenteProvider,
    );

    return _Corps(
      // La seance identifie l'etat local du panneau : changer de cours repart
      // d'un panneau neuf, sans qu'un echec de la seance precedente reste
      // affiche sous les commandes de la suivante.
      key: ValueKey<String>(seanceId),
      vue: VuePresentation.depuis(
        // `.value` et non un filtrage par le type de l'AsyncValue : Riverpod 3
        // relance un provider en echec et repasse par AsyncLoading en gardant
        // hasError. Avant le premier evenement, on n'est pas en salle.
        etatMoteur: lien.value ?? EtatSalle.absent,
        contenu: contenu.value,
        // **Le droit de presenter est celui du jeton**, `can_publish_data`, et il
        // est verifie au point d'insertion : `salle_page` connait l'`AccesSalle`,
        // ce panneau non -- le moteur ne l'expose pas, et son etat est prive.
        // `CONTRACT_REQUEST_B` demande le getter qui le rendra lisible ici ; tant
        // qu'il n'existe pas, l'integration n'insere ce panneau que pour un
        // enseignant dont le jeton porte ce droit, et le parametre reste porte
        // par la vue pure pour qu'une seule ligne suffise a le brancher.
        peutPresenter: peutPresenter,
      ),
    );
  }
}

/// La bibliotheque du Coran de la salle (sourate, verset), ou `null` si
/// rien n'est choisi. S0 : aussi ouverte depuis la scene video au premier
/// plan, ou le panneau n'est pas a l'ecran.
Future<({int sourate, int verset})?> choisirVersetCoran(BuildContext context) =>
    AppBottomSheet.ouvrir<({int sourate, int verset})>(
      context,
      titre: t.enseignant.salle.bibliotheque,
      constructeur: (BuildContext _) => const _Bibliotheque(),
    );

/// Le corps du panneau, et le seul endroit qui porte un etat local.
///
/// Deux faits seulement y vivent : une demande en cours, et le dernier echec a
/// dire. **La page presentee, elle, n'y est pas** : elle vient du flux du
/// moteur, ce qui interdit a cet ecran d'afficher une page qu'il aurait demandee
/// sans que le groupe la recoive.
class _Corps extends ConsumerStatefulWidget {
  const _Corps({required this.vue, super.key});

  final VuePresentation vue;

  @override
  ConsumerState<_Corps> createState() => _CorpsEtat();
}

class _CorpsEtat extends ConsumerState<_Corps> {
  bool _enCours = false;
  String? _echec;

  /// Presente une page, et dit ce qui s'est passe si rien n'est parti.
  ///
  /// CHARGEMENT-CODE-1 : l'echec d'une page parle d'une page, et dit la
  /// cause (K-59) ; « ce verset » ne vaut que pour un verset choisi.
  Future<void> _presenterPage(int page) async {
    Object? erreur;
    await _demander(() async {
      final IssuePresentationPage issue = await ref
          .read(presentateurCoranProvider)
          .presenterPageDetaillee(page);
      erreur = issue.erreur;
      return issue.sort;
    }, echec: () => _echecPage(page, erreur));
  }

  /// La phrase d'une page qui n'a pas pu etre presentee, d'apres l'erreur de
  /// la lecture qui vient d'echouer (revue du pilote du 04/12 : jamais une
  /// erreur plus ancienne gardee en cache). Sans erreur, la page est lue mais
  /// vide. Hors ligne, ce fait passe avant toute cause, comme au lecteur.
  String _echecPage(int page, Object? erreur) {
    final Traductions$tc$coran$echecPage$fr e = t.tc.coran.echecPage;
    if (erreur == null) {
      return e.presentationVide(page: page);
    }
    final bool horsLigne = ref.read(horsLigneProvider).value ?? false;
    final String cause = phraseCausePage(
      causeEchecDe(erreur, horsLigne: horsLigne),
      RegistrePageNonArrivee.salle,
      horsLigne: horsLigne,
    );
    return '${e.presentation(page: page)} $cause';
  }

  /// Ouvre la bibliotheque, puis presente ce qui y a ete choisi.
  Future<void> _ouvrirBibliotheque() async {
    final ({int sourate, int verset})? choix = await choisirVersetCoran(
      context,
    );
    if (choix == null || !mounted) {
      return;
    }
    await _demander(
      () => ref
          .read(presentateurCoranProvider)
          .presenterVerset(sourate: choix.sourate, verset: choix.verset),
    );
  }

  Future<void> _demander(
    Future<SortPresentation> Function() geste, {
    String Function()? echec,
  }) async {
    // Un seul geste a la fois : deux tours de page qui se croisent feraient
    // reculer la classe d'une page, et le moteur ne peut pas les remettre en
    // ordre a notre place.
    if (_enCours) {
      return;
    }
    setState(() {
      _enCours = true;
      _echec = null;
    });
    final SortPresentation sort = await geste();
    if (!mounted) {
      return;
    }
    setState(() {
      _enCours = false;
      _echec = sort == SortPresentation.introuvable
          ? (echec?.call() ?? t.enseignant.salle.echecPresentation)
          : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Ecoute de l'etat du reseau : une simple lecture rendrait « en attente »
    // tant que personne n'ecoute, et la phrase ignorerait le hors-ligne.
    ref.watch(horsLigneProvider);
    final VuePresentation vue = widget.vue;
    final Widget contenu = switch (vue.contenu) {
      final ContenuPresente pointeur => PageCoranPresentee(contenu: pointeur),
      null => _Vide(
        onOuvrir: vue.commandesActives
            ? () => unawaited(_ouvrirBibliotheque())
            : null,
      ),
    };

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Reference(vue: vue),
          Ecart.vSm,
          // Le contenu prend toute la place qui reste : c'est le premier niveau de
          // la hierarchie de la salle, et rien ne se pose par-dessus. D9 : sans
          // hauteur bornee (telephone en portrait), la page prend sa hauteur
          // naturelle, celle de toute la largeur.
          if (contraintes.hasBoundedHeight)
            Expanded(child: contenu)
          else
            contenu,
          if (_echec case final String message) ...<Widget>[
            Ecart.vSm,
            LocalFeedback(
              message: message,
              nature: NatureAvis.information,
              surPlace: true,
            ),
          ],
          // Les commandes sont dans le flux, sous le texte : une barre d'outils
          // posee par-dessus couvrirait le Coran, ce que la fiche interdit.
          if (vue.presente && vue.peutPresenter) ...<Widget>[
            Ecart.vSm,
            _Commandes(
              vue: vue,
              actives: vue.commandesActives && !_enCours,
              onPresenter: (int page) => unawaited(_presenterPage(page)),
              onBibliotheque: () => unawaited(_ouvrirBibliotheque()),
            ),
          ],
          // Un droit que le jeton refuse ne se grise pas : le bouton n'existe pas,
          // et une phrase prend sa place -- sans quoi l'enseignant chercherait la
          // commande manquante.
          if (!vue.peutPresenter) ...<Widget>[
            Ecart.vSm,
            Text(
              t.enseignant.salle.sansDroitPresentation,
              style: AppPalette.of(context).surfaceInverse.applyTo(
                Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// La page presentee, toujours identifiable, et l'etat du lien en mots.
///
/// **Chaque etat porte son mot** (invariant J7) : aucune couleur ne porte seule
/// une information ici, et aucune pastille ne double celle de l'en-tete de la
/// salle -- ce qui se dit ici n'est pas l'etat du lien pour lui-meme, c'est ce
/// qu'il change pour la page presentee.
class _Reference extends StatelessWidget {
  const _Reference({required this.vue});

  final VuePresentation vue;

  /// Le mot de l'etat, ou `null` quand il n'y a rien a dire.
  ///
  /// Rien a dire en phase active : « En direct » est deja dans l'en-tete de la
  /// salle, et le repeter ici prendrait la place du texte.
  static String? _mot(VuePresentation vue) => switch (vue.phase) {
    PhasePresentation.active => null,
    PhasePresentation.instable =>
      '${t.salle.lienMediocre} - ${t.enseignant.salle.lienFaibleDetail}',
    PhasePresentation.reconnexion =>
      '${t.salle.reconnexionCourt} - ${t.enseignant.salle.presentationConservee}',
    PhasePresentation.retabli => t.reseau.retabli,
    PhasePresentation.echec =>
      '${t.salle.lienPerdu} - ${t.enseignant.salle.presentationSuspendue}',
    PhasePresentation.horsSalle => t.enseignant.salle.attenteSalle,
  };

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    // SALLE-ENCRE-1 (reserve R1 de C1-SALLE-R) : le panneau se pose sur le
    // fond de la salle (`surfaceInverse`, `PageImmersive`) ; un style du theme
    // porte l'encre des surfaces claires et y disparaissait.
    final AppColorPair salle = AppPalette.of(context).surfaceInverse;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (vue.contenu case final ContenuPresente pointeur)
          Text(
            t.enseignant.salle.reference(
              page: '${pointeur.page}',
              total: '$pagesMushafMedine',
              reference: pointeur.reference,
            ),
            style: salle.applyTo(
              AppTypography.tabulaire(textes.labelLarge ?? const TextStyle()),
            ),
          ),
        if (_mot(vue) case final String mot) ...<Widget>[
          Ecart.vXs,
          Text(
            mot,
            style: salle.applyTo(textes.bodySmall ?? const TextStyle()),
          ),
        ],
      ],
    );
  }
}

/// PAGES-FLUIDES (directeur, 12/11/2026) : l'etat de lecture de la page
/// presentee [numero], lu dans **le meme cache que le rendu**
/// ([pageMushafProvider], qui lit [pageCorpusProvider]) : la page que le
/// presentateur a lue avant de l'envoyer sert aussi a l'afficher, sans
/// seconde requete.
EtatLecteur etatPagePresentee(WidgetRef ref, int numero) {
  final PageMushafVM? vue = ref.watch(pageMushafProvider(numero)).value;
  if (vue == null || vue.numero != numero) return EtatLecteur.chargement;
  return vue.etat;
}

/// CHARGEMENT-CODE-1 : pourquoi la page presentee [numero] est indisponible.
CauseEchecPage causePagePresentee(WidgetRef ref, int numero) =>
    ref.watch(pageMushafProvider(numero)).value?.causeEchec ??
    CauseEchecPage.inconnue;

/// K-56 (pilote, 26/10/2026) : vrai quand la page presentee [numero] montre
/// un etat d'erreur avec « Reessayer » (page du Coran injoignable, ou page
/// lue mais qui ne se compose pas) : « Reessayer » reste alors le seul bouton
/// plein de la salle.
bool pagePresenteeEnErreur(WidgetRef ref, int numero) {
  final EtatLecteur etat = etatPagePresentee(ref, numero);
  return etat == EtatLecteur.indisponible ||
      (etat == EtatLecteur.lecture && pageCoranEnErreur(ref, numero));
}

/// Le contenu presente : la page du mushaf, dans ses quatre etats de lecture.
///
/// S0 : aussi posee par `/salle` dans la surface a page fixe de la salle de
/// seance ([surCarte] : l'encre de la carte, [SurCarteSalle]).
///
/// PAGES-FLUIDES : pendant la lecture, c'est encore [PageCoranSalle] qui est
/// rendue (elle garde l'ancienne page a l'ecran, ou la forme d'une page au
/// tout premier affichage) ; quand l'enseignant a demande une page qui se
/// lit encore ([pageEnPreparationProvider]), une barre fine le dit.
class PageCoranPresentee extends ConsumerWidget {
  /// Cree la page presentee.
  const PageCoranPresentee({
    required this.contenu,
    this.surCarte = false,
    super.key,
  });

  /// Le pointeur presente a la classe.
  final ContenuPresente contenu;

  /// Posee sur la carte de la salle de seance.
  final bool surCarte;

  @override
  Widget build(BuildContext context, WidgetRef ref) => surCarte
      ? SurCarteSalle(
          child: Builder(builder: (BuildContext c) => _etat(c, ref)),
        )
      : _etat(context, ref);

  Widget _etat(BuildContext context, WidgetRef ref) {
    // SALLE-ENCRE-1 : les etats sans page se posent sur le fond de la salle.
    final AppColorPair salle = encreSalle(context);
    final int? demandee = ref.watch(pageEnPreparationProvider);

    // [QURAN-STAGE] Aucune position personnelle : l'etat presente est
    // ephemere, il n'a rien a voir avec le marque-page de qui que ce soit, et
    // l'enseignant n'a donc aucune reprise a se voir proposer.
    return switch (etatPagePresentee(ref, contenu.page)) {
      // CHARGEMENT-CODE-1 (K-59) : une phrase vraie par cause, plus l'icone
      // hors ligne pour tout.
      EtatLecteur.indisponible => PageNonArrivee(
        page: contenu.page,
        cause: causePagePresentee(ref, contenu.page),
        // LIVRES-2 : relit aussi la mise en page (sa tranche du moteur).
        onReessayer: () => relireSourcesDeLaPage(ref, contenu.page),
        registre: RegistrePageNonArrivee.salle,
        encre: salle,
      ),
      EtatLecteur.corpusAbsent => EmptyState(
        message: t.enseignant.salle.corpusAbsent,
        invitation: t.enseignant.salle.corpusAbsentDetail,
        icone: AppIcons.rienAAfficher,
        registre: RegistreVide.subi,
        encre: salle,
      ),
      // D9 : la page du mushaf a quinze lignes, plus le texte continu.
      EtatLecteur.chargement || EtatLecteur.lecture => PageCoranSalle(
        numero: contenu.page,
        surCarte: surCarte,
        enPreparation: demandee != null && demandee != contenu.page,
      ),
    };
  }
}

/// Rien n'est presente au groupe.
///
/// Le seul chemin d'entree du Coran est ici quand la salle n'a pas encore de
/// page : un second bouton « Ouvrir le Coran » sous l'etat vide serait deux
/// fois la meme action sur le meme ecran.
class _Vide extends StatelessWidget {
  const _Vide({required this.onOuvrir});

  /// Ouvre la bibliotheque. `null` quand le lien ne porterait rien.
  final VoidCallback? onOuvrir;

  @override
  Widget build(BuildContext context) {
    final bool possible = onOuvrir != null;

    return EmptyState(
      message: t.enseignant.salle.rien,
      invitation: possible
          ? t.enseignant.salle.rienInvitation
          : t.enseignant.salle.attenteSalleDetail,
      icone: AppIcons.coran,
      libelleAction: t.salle.ouvrirCoran,
      onAction: onOuvrir,
      // Un vide qu'on ne peut pas combler ne propose rien : tant que la salle
      // n'est pas connectee, ouvrir le Coran n'atteindrait personne.
      registre: possible ? RegistreVide.actionnable : RegistreVide.subi,
      // SALLE-ENCRE-1 : pose sur le fond de la salle.
      encre: AppPalette.of(context).surfaceInverse,
    );
  }
}

/// Les controles pedagogiques : tourner la page pour tout le groupe.
///
/// **De premier niveau, jamais dans un menu.** Tourner la page est le geste de
/// l'enseignant pendant un cours de Coran ; le cacher derriere trois points
/// couterait un geste a chaque verset.
///
/// `[RESPONSIVE]` NAV-FLECHES-1 : deux fleches rondes de part et d'autre de la
/// page presentee ([BarrePrecedentSuivant]), a toutes les largeurs. Les verbes
/// complets (« Presenter la page precedente ») sont lus par le lecteur
/// d'ecran ; a l'ecran, une fleche ne se tronque pas, a 320 points ni a 200 %.
class _Commandes extends StatelessWidget {
  const _Commandes({
    required this.vue,
    required this.actives,
    required this.onPresenter,
    required this.onBibliotheque,
  });

  final VuePresentation vue;
  final bool actives;

  /// Presente la page demandee. Appele avec une page deja bornee a l'edition.
  final void Function(int page) onPresenter;

  final VoidCallback onBibliotheque;

  @override
  Widget build(BuildContext context) {
    final int? avant = vue.pagePrecedente;
    final int? apres = vue.pageSuivante;

    // NAV-FLECHES-1 : fleche, page presentee, fleche, a toutes les largeurs.
    // Premiere ou derniere page : la fleche n'est pas rendue.
    final int page = vue.contenu?.page ?? 1;
    // SALLE-ENCRE-1 : la position et « Ouvrir le Coran » se posent sur le
    // fond de la salle, et en prennent l'encre.
    final AppColorPair salle = AppPalette.of(context).surfaceInverse;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        BarrePrecedentSuivant(
          position: t.salle.seance.page(page: page, pages: pagesMushafMedine),
          positionSemantique: t.salle.seance.pageSemantique(
            page: page,
            pages: pagesMushafMedine,
          ),
          libellePrecedent: t.enseignant.salle.precedente,
          libelleSuivant: t.enseignant.salle.suivante,
          // Borne atteinte : rappel nul, la fleche disparait. Commande
          // momentanement inactive (reconnexion, envoi en cours) : la fleche
          // reste, inerte et attenuee, au lieu de disparaitre sans explication.
          actives: actives,
          onPrecedent: avant != null ? () => onPresenter(avant) : null,
          onSuivant: apres != null ? () => onPresenter(apres) : null,
          encrePosition: salle,
        ),
        Ecart.vSm,
        ActionPrincipale(
          libelle: t.salle.ouvrirCoran,
          niveau: NiveauAction.tertiaire,
          onPress: actives ? onBibliotheque : null,
          encre: salle,
        ),
      ],
    );
  }
}

/// La bibliotheque : la table des sourates, pour presenter un debut de sourate.
///
/// Elle rend une reference, pas une page : c'est le presentateur qui situe
/// « 2:1 » dans le mushaf, et lui seul, parce qu'une page ne se devine pas d'un
/// numero de sourate.
///
/// SOMMAIRE-SOURATES (directeur, 11/11/2026) : la table est celle du core
/// (`SommaireSourates`), la meme que dans le lecteur de l'eleve : numero, nom
/// arabe, nom translittere, page de depart.
class _Bibliotheque extends StatelessWidget {
  const _Bibliotheque();

  @override
  Widget build(BuildContext context) => SommaireSourates(
    invitationIndisponible: t.enseignant.salle.souratesIndisponiblesDetail,
    // Le libelle parle dit l'ACTE, parce qu'un element se lit par ce qu'il
    // declenche : ici, presenter le debut de cette sourate a tout le groupe.
    libelleSemantique: (Sourate sourate, int _) => t.enseignant.salle
        .presenterSourate(deSourate: deDevant(sourate.nomTranslittere)),
    onChoisir: (Sourate sourate, int _) =>
        Navigator.of(context).pop((sourate: sourate.numero, verset: 1)),
  );
}
