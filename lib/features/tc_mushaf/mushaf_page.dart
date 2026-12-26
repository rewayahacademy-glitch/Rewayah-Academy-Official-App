import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/age_eleve.dart';
import '../../core/accessibilite/texte_sans_coupure.dart'
    show largeurMotLePlusLong;
import '../../core/coran/service_coran.dart';
import '../../core/coran/vue_lecteur.dart' show SectionSourate;
import '../../core/domain/enums.dart' show InterfaceMode;
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres/moteur_livres.dart' show prechargerLivresALaLecture;
import '../../core/session/session_controleur.dart';
import '../../core/tc_bibliotheque/sous_les_yeux.dart';
import '../../core/tc_coran/etat_lecture_coran.dart';
import '../../core/tc_coran/layout_lignes_indisponible.dart';
import '../../core/tc_coran/layout_madina_15.dart';
import '../../core/tc_coran/metrique_texte_coran.dart';
import '../../core/tc_coran/moteur_mushaf.dart';
import '../../core/tc_coran/navigation_coran.dart';
import '../../core/tc_coran/page_mushaf_vm.dart';
import '../../core/tc_coran/port_layout_mushaf.dart';
import '../../core/tc_coran/port_navigation_coran.dart';
import '../../core/theme/app_contour.dart';
import '../../core/theme/app_defilement.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/barre_precedent_suivant.dart';
import '../../core/widgets/bouton_icone.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/entete_page.dart' show DisqueRetour;
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/page_immersive.dart';
import '../../core/widgets/selecteur_section.dart';
// L'attribution Tanzil compacte (deux lignes au plus, jamais sous la taille de
// base) est celle du lecteur accessible : on la reprend, on ne la refait pas.
import '../accueil_eleve/coran_accessibilite.dart'
    show AttributionCoranCompacte;
import 'a_propos_edition.dart';
import 'fleches_page_mushaf.dart';
import 'languette_reprise.dart';
import 'menu_verset_mushaf.dart';
import 'navigation_coran_feuille.dart';
import 'preferences_mushaf.dart';
import 'sous_titre_lecture.dart';
import 'textes_lecteur_coran.dart';
import 'vue_focus_classe.dart';
import 'vue_page_mushaf.dart';
import 'vue_verset_agrandi.dart';

/// Le moteur Coran : les trois rendus sur la meme source canonique.
///
/// **Il ne remplace pas `lib/features/coran/coran_page.dart`.** L'ecran
/// `ELV-04` actuel reste en place, sur sa route, avec ses consommateurs : c'est
/// Agent Z qui arbitrera le remplacement, apres l'integration. Les deux lisent
/// le meme corpus par le meme service.
///
/// Ce que cet ecran reprend de l'existant, sans le reecrire : la coquille
/// immersive [PageImmersive] en registre lecture, l'enregistrement differe de
/// la position, la regle « ne rien ecrire tant que le lecteur n'a pas navigue »,
/// et l'attribution Tanzil rendue dans le flux.
class MushafPage extends ConsumerStatefulWidget {
  /// Cree l'ecran.
  const MushafPage({
    super.key,
    this.sessionId,
    this.pourEleve = false,
    this.onRetour,
  });

  /// Le retour de l'en-tete, pose quand le lecteur est une page empilee (celui
  /// de l'enseignant, qui n'a pas de branche Apprendre) ; `null` : pas de
  /// fleche.
  final VoidCallback? onRetour;

  /// Vrai quand la route est celle de l'eleve (`/eleve/coran`) : fourni par
  /// l'appelant, jamais lu dans un role. Les phrases des etats suivent alors
  /// son registre : vouvoiement ou tutoiement, et « dites-le a votre enseignant
  /// » plutot que la direction.
  final bool pourEleve;

  /// La seance en cours, quand l'ecran est ouvert depuis une classe.
  ///
  /// `null` hors classe, et c'est le cas nominal : il n'y a alors ni etat
  /// partage a suivre, ni position de groupe a proposer.
  final String? sessionId;

  /// La cle de l'en-tete (tests de geometrie, captures).
  static const Key enteteKey = ValueKey<String>('mushaf-entete');

  /// La cle de la fleche de retour de l'en-tete.
  static const Key retourKey = ValueKey<String>('mushaf-retour');

  /// La cle des commandes du bas (tests de geometrie, captures).
  static const Key commandesKey = ValueKey<String>('mushaf-commandes');

  /// Les cles des deux boutons de taille de l'en-tete serre.
  static const Key reduireKey = ValueKey<String>('mushaf-reduire');

  /// Voir [reduireKey].
  static const Key agrandirKey = ValueKey<String>('mushaf-agrandir');

  /// La cle de l'attribution Tanzil (tests de geometrie, captures).
  static const Key attributionKey = ValueKey<String>('mushaf-attribution');

  /// La cle du menu du lecteur, dans l'en-tete serre.
  static const Key menuKey = ValueKey<String>('mushaf-menu');

  /// La bande de reprise (lot CORAN-ELEVE : elle s'efface seule).
  static const Key repriseKey = ValueKey<String>('mushaf-reprise');

  /// Le signet de l'en-tete qui rappelle la reprise effacee.
  static const Key signetRepriseKey = ValueKey<String>('mushaf-signet-reprise');

  /// La languette « Revenir page N » (la position du lecteur).
  static const Key languettePersonnelleKey = ValueKey<String>(
    'mushaf-languette-reprise',
  );

  /// La languette « Revenir a la page N de la classe ».
  static const Key languetteClasseKey = ValueKey<String>(
    'mushaf-languette-reprise-classe',
  );

  /// La cle du bouton qui deplie le choix du rendu, a texte agrandi.
  static const Key optionsKey = ValueKey<String>('mushaf-options');

  /// Le choix du rendu (« Mode de lecture »).
  static const Key choixModeKey = ValueKey<String>('mushaf-choix-mode');

  /// Le marque-page de l'en-tete : pose ou retire un marque-page sur la page
  /// lue.
  static const Key marquePageKey = ValueKey<String>('mushaf-marque-page');

  /// La hauteur que l'en-tete large et les marges prennent au-dessus de la
  /// page : de quoi savoir, depuis l'en-tete, si deux pages tiendront.
  static const double _hauteurHabillage = 160;

  /// Vrai sur un telephone couche : l'ecran est bas et plus large que haut. Le
  /// lecteur y prend la forme du telephone (en-tete d'une ligne, glisser) et la
  /// page y prend la largeur.
  static bool telephoneCouche(BuildContext context) {
    final Size ecran = MediaQuery.sizeOf(context);
    return ecran.height < 500 && ecran.width > ecran.height;
  }

  /// Vrai quand « Deux pages » peut etre offert : deux pages lisibles
  /// tiennent entre les fleches, sous l'en-tete.
  ///
  /// [place] : ce que le lecteur RECOIT, pas l'ecran. Dans l'espace d'un eleve
  /// ou d'un enseignant, la navigation prend 80 points sur tablette et 256 sur
  /// ordinateur : mesure sur l'ecran, le choix « Deux pages » se montrait retenu
  /// alors qu'une seule page tenait.
  static bool deuxPagesOffertes(BuildContext context, Size place) {
    if (telephoneCouche(context)) return false;
    final double cible = AppMetriques.of(context).cibleTactile;
    return VuePageMushaf.deuxPagesTiennent(
      BoxConstraints(
        maxWidth: place.width - 2 * cible,
        maxHeight: place.height - _hauteurHabillage,
      ),
      AppGabarit.de(context),
    );
  }

  /// Vrai quand le texte est agrandi jusqu'au seuil des rangees compactes :
  /// en-tete, mentions et pagination se resserrent alors pour laisser la
  /// hauteur aux versets.
  ///
  /// A 130 %, le chrome n'est pas plafonne (il l'est a 130 % justement) :
  /// l'ancien saut laissait 9 % de la hauteur aux versets en page du mushaf et
  /// 0 % en lecture agrandie, contre 54 % un centieme plus haut.
  static bool texteAgrandi(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) >= AppContour.seuilTexteAgrandi;

  /// Plafonne l'echelle du texte de [enfant] au seuil du texte agrandi.
  ///
  /// CORAN-320-1 (decision deleguee du 05/10, choix a) : a texte x2, l'en-tete,
  /// les mentions et la pagination prenaient toute la page de 320 x 568. Ils
  /// restent agrandis (jusqu'a 130 %), dans l'ordre de la hierarchie HIER-1
  /// puisque tous leurs styles passent par le meme plafond ; **le texte des
  /// versets n'est jamais sous ce plafond** : il garde l'echelle de l'usager.
  static Widget plafonner(Widget enfant) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: AppContour.seuilTexteAgrandi,
    child: enfant,
  );

  @override
  ConsumerState<MushafPage> createState() => _MushafPageEtat();
}

class _MushafPageEtat extends ConsumerState<MushafPage>
    with SousLesYeux<MushafPage> {
  /// Le delai avant d'ecrire la position, une fois la page posee.
  ///
  /// Repris de l'ecran actuel : assez long pour qu'un feuilletage rapide
  /// n'ecrive pas quinze fois, assez court pour qu'une lecture interrompue
  /// garde sa place.
  static const Duration _delaiEnregistrement = Duration(seconds: 3);

  Timer? _enregistrement;
  PositionLecture? _positionPersonnelle;
  PositionLecture? _positionDeGroupe;

  /// Le Coran ouvert : ou en est la personne, et ce qui s'en garde.
  late final LectureCoran _lecture;

  /// Vrai quand une page tournee n'est pas encore gardee.
  bool _aGarder = false;

  /// La page sous les yeux, et qui l'a tournee ; `null` tant qu'elle n'est pas
  /// lue.
  PageArretee? _lue;

  /// Vrai quand le Coran s'est ouvert a une page demandee : la derniere page lue
  /// ne la remplace pas, elle se propose.
  bool _demandee = false;

  /// Hors seance, la page que propose la languette : le debut quand le Coran
  /// s'est ouvert plus loin, celle qu'on a quittee par « Aller a », ou celle
  /// qu'on a lue sur un autre appareil.
  int? _pageQuittee;

  /// La page ou ramene la languette, ou `null`.
  int? get _retour =>
      widget.sessionId == null ? _pageQuittee : _positionPersonnelle?.page;

  /// Lot CORAN-ELEVE (cahier de la salle, §8 : « "Reprendre la lecture"
  /// [...] ne disparait jamais et est laid. Il devrait s'effacer seul apres
  /// quelques secondes. ») : la bande de reprise se pose par-dessus le haut
  /// de la page, sans la pousser, le temps de [AppMouvement.ilePassage],
  /// puis s'efface ; le signet de l'en-tete la rappelle d'un appui.
  bool _repriseVisible = false;
  Timer? _repriseMinuterie;

  void _montrerReprise() {
    _repriseMinuterie?.cancel();
    if (mounted) setState(() => _repriseVisible = true);
    _repriseMinuterie = Timer(AppMouvement.ilePassage, () {
      if (mounted) setState(() => _repriseVisible = false);
    });
  }

  /// Le court message local (« Taille maximale atteinte », « Marque-page
  /// pose »).
  String? _messageTaille;
  bool _alterne = false;

  void _direTailleMaximale() => _dire(t.tc.coran.zoom.maximale);

  void _dire(String message) {
    // Deux appuis de suite rejouent le message : le texte change d'un signe
    // invisible.
    _alterne = !_alterne;
    setState(() => _messageTaille = '$message${_alterne ? '\u200B' : ''}');
  }

  /// L'icone de l'en-tete : pose un marque-page sur la page lue, ou retire ceux
  /// qu'elle porte. Aucun message : l'icone pleine, sous le doigt, dit que la
  /// page est marquee, et elle le dit tant qu'elle l'est (un avis en haut de
  /// l'ecran la couvrait).
  void _basculerMarquePage(int page) {
    final ControleurPreferencesMushaf marques = ref.read(
      preferencesMushafProvider.notifier,
    );
    if (ref.read(preferencesMushafProvider).pageMarquee(page)) {
      marques.retirerPage(page);
    } else {
      marques.basculer(MarquePageMushaf(page: page));
    }
  }

  /// La page (lue ou voisine) qui porte le verset [reference].
  PageMushafVM? _pageDuVerset(String reference) {
    final int page = ref.read(lectureCoranProvider).page;
    for (final int p in <int>[page, page + 1, page - 1]) {
      final PageMushafVM? vue = ref.read(pageMushafProvider(p)).value;
      if (vue != null &&
          vue.versets.any((VersetCoran v) => v.reference == reference)) {
        return vue;
      }
    }
    return null;
  }

  /// Un verset touche : il se surligne, un petit menu s'ouvre pres de lui.
  Future<void> _surVerset(String reference, Rect ancre) async {
    final PageMushafVM? vue = _pageDuVerset(reference);
    final int page = vue?.numero ?? ref.read(lectureCoranProvider).page;
    final List<String> parts = reference.split(':');
    final int? numeroSourate = int.tryParse(parts.first);
    final String sourate =
        vue?.sections
            .where((SectionSourate s) => s.sourateNumero == numeroSourate)
            .map<String?>((SectionSourate s) => s.sourate?.nom)
            .whereType<String>()
            .firstOrNull ??
        t.eleve.coran.titre;
    final MarquePageMushaf marque = MarquePageMushaf(
      page: page,
      verset: reference,
    );
    final ControleurVersetChoisi choisi = ref.read(
      versetChoisiMushafProvider.notifier,
    );
    _versetTrouve?.cancel();
    choisi.poser(reference);
    final ActionVerset? action = await ouvrirMenuVerset(
      context,
      reference: reference,
      titre: t.tc.coran.menuVerset.titre(
        sourate: sourate,
        verset: parts.length > 1 ? parts[1] : reference,
      ),
      marque: ref.read(preferencesMushafProvider).marquePages.contains(marque),
      ancre: ancre,
    );
    if (!mounted) return;
    choisi.poser(null);
    switch (action) {
      case ActionVerset.marquePage:
        ref.read(preferencesMushafProvider.notifier).basculer(marque);
      case ActionVerset.agrandir:
        _allerA(page, origine: OrigineNavigation.personnelle);
        ref
            .read(lectureCoranProvider.notifier)
            .changerMode(ModeRenduCoran.versetAgrandi);
      case ActionVerset.copier:
        await Clipboard.setData(ClipboardData(text: reference));
        if (mounted) {
          _dire(t.tc.coran.menuVerset.copie(reference: reference));
        }
      case null:
        break;
    }
  }

  @override
  void initState() {
    super.initState();
    _demandee = ref.read(lectureCoranProvider.notifier).prendreLaDemande();
    _lecture = ref
        .read(portNavigationCoranProvider)
        .ouvrir(
          asseoir: (PositionLecture ici) => montrer(() => _asseoir(ici)),
          proposer: (PositionLecture la) => montrer(() => _proposer(la)),
        );
    if (widget.sessionId case final String session) {
      unawaited(_lirePositionDeGroupe(session));
    }
    // La page ouverte arrive seule (sa tranche) ; le reste du Coran suit en
    // tache de fond, au bon moment (sans effet dans les tests).
    prechargerLivresALaLecture(ref);
  }

  @override
  void surQuitte() {
    _enregistrer();
    _lecture.envoyer();
  }

  @override
  void surRetrouve() {
    // Une page demandee pendant que le Coran attendait derriere un autre onglet :
    // celle ou l'on en est reste a un geste.
    _demandee = ref.read(lectureCoranProvider.notifier).prendreLaDemande();
    if (_demandee) {
      if (_positionPersonnelle case final PositionLecture place) {
        setState(() => _pageQuittee = place.page);
        _montrerReprise();
      }
    }
    _lecture.rouvrir();
  }

  @override
  void dispose() {
    // La page qu'on vient de tourner est celle ou l'on s'arrete.
    _lecture.fermer(_prendre());
    _repriseMinuterie?.cancel();
    if (_versetTrouve?.isActive ?? false) {
      _versetTrouve?.cancel();
      // Hors de la construction en cours.
      final ControleurVersetChoisi? choisi = _choisi;
      scheduleMicrotask(() => choisi?.effacerSiMonte());
    }
    super.dispose();
  }

  /// Rien n'est tourne : le Coran s'ouvre ou en est la personne ([place]), comme
  /// un livre. Le debut, ou la page qu'elle voyait, reste a un geste. En seance, il
  /// ne bouge pas de lui-meme ; une page demandee reste.
  void _asseoir(PositionLecture place) {
    if (!mounted) return;
    final int? sue = _positionPersonnelle?.page;
    final int ici = ref.read(lectureCoranProvider).page;
    // Elle y est deja : ce qu'on lui propose reste.
    if (place.page == sue || sue != null && place.page == ici) return;
    final ControleurLectureCoran lecture = ref.read(
      lectureCoranProvider.notifier,
    );
    setState(() {
      _positionPersonnelle = place;
      if (_demandee || widget.sessionId != null) {
        _pageQuittee = place.page;
        return;
      }
      _pageQuittee = sue == null ? (place.page == 1 ? null : 1) : ici;
      lecture.allerA(place.page, origine: OrigineNavigation.ouverture);
    });
    // Le grossissement voyage avec la position depuis les `0007` : un lecteur qui
    // a grossi son texte le retrouve grossi.
    lecture.definirZoom(place.zoom);
    _montrerReprise();
  }

  /// Une page est deja tournee, et celle-ci a ete lue ailleurs : elle se propose.
  void _proposer(PositionLecture place) {
    if (!mounted) return;
    setState(() {
      _positionPersonnelle = place;
      _pageQuittee = place.page;
    });
    _montrerReprise();
  }

  Future<void> _lirePositionDeGroupe(String session) async {
    final PositionLecture? groupe = await ref
        .read(portNavigationCoranProvider)
        .positionDeGroupe(session);
    if (!mounted || groupe == null) return;
    setState(() => _positionDeGroupe = groupe);
    _montrerReprise();
  }

  /// Une page choisie dans « Aller a », celle ou l'on est comprise : celle qu'on
  /// quitte reste a un geste.
  void _sauterA(int page) {
    final int ici = ref.read(lectureCoranProvider).page;
    if (page != ici) {
      setState(() => _pageQuittee = ici);
      _montrerReprise();
    }
    _allerA(page, origine: OrigineNavigation.personnelle);
    _surPageTournee();
  }

  void _allerA(int page, {required OrigineNavigation origine}) =>
      ref.read(lectureCoranProvider.notifier).allerA(page, origine: origine);

  /// Le temps ou un verset trouve par la recherche reste surligne.
  static const Duration _dureeVersetTrouve = Duration(seconds: 4);
  Timer? _versetTrouve;
  ControleurVersetChoisi? _choisi;

  /// Ouvre la page du verset et le surligne un instant : on l'a cherche, on le
  /// trouve sans relire la page. Le debut d'une sourate se voit seul.
  void _allerAuVerset(int sourate, int verset, int page) {
    _sauterA(page);
    if (verset == 1) return;
    final ControleurVersetChoisi choisi = ref.read(
      versetChoisiMushafProvider.notifier,
    );
    _choisi = choisi..poser('$sourate:$verset');
    _versetTrouve?.cancel();
    _versetTrouve = Timer(_dureeVersetTrouve, () {
      if (mounted) choisi.poser(null);
    });
  }

  /// La personne a tourne une page : elle se garde si elle y reste, ou si elle
  /// part.
  void _surPageTournee() {
    _lecture.tourner();
    _planifierEnregistrement();
  }

  void _planifierEnregistrement() {
    _aGarder = true;
    _enregistrement?.cancel();
    _enregistrement = Timer(_delaiEnregistrement, _enregistrer);
  }

  /// La page a garder, s'il y en a une : elle est lue, et pas encore gardee.
  PageArretee? _prendre() {
    _enregistrement?.cancel();
    return _aGarder ? _lue : null;
  }

  /// Ouvrir le Coran ne doit pas ecraser le marque-page par la page d'accueil, et
  /// une page tournee par la classe ne doit jamais ecrire la position personnelle
  /// (invariant J2) : c'est [LectureCoran.garder] qui le tient, pas l'ecran.
  void _enregistrer() {
    final PageArretee? page = _prendre();
    if (page == null || !_lecture.garder(page)) return;
    _aGarder = false;
    setState(() => _positionPersonnelle = page.position);
  }

  /// Le tutoiement de l'eleve devant l'ecran : la meme regle que l'Accueil et
  /// la salle (age legal : mineur ; ou Interface guidee), jamais un role. Age
  /// inconnu : vouvoiement.
  bool _tutoieEleve() {
    final AgeEleve repli = ref.watch(portAgeEleveProvider).ageDeLEleve();
    final String? eleve = ref.watch(sessionProvider).profileId;
    final AgeEleve age = eleve == null || repli != AgeEleve.inconnu
        ? repli
        : ref.watch(ageEleveProvider(eleve)).value ?? repli;
    return age.tutoiement ||
        ref.watch(sessionProvider).interfaceMode == InterfaceMode.enfant;
  }

  @override
  Widget build(BuildContext context) {
    final Widget ecran = _ecran(context);
    if (!widget.pourEleve) return ecran;
    final bool tu = _tutoieEleve();
    return TextesLecteurCoran(
      vouvoiement: !tu,
      pourEleve: true,
      absentDetail: tu
          ? t.eleve.coran.absentDetail
          : t.accessibilite.coran.absentDetailVous,
      child: ecran,
    );
  }

  /// Le retour de l'en-tete (le meme disque que les pages du Compte), devant
  /// [entete] ; sans [MushafPage.onRetour], l'en-tete seul.
  Widget _avecRetour(Widget entete) {
    final VoidCallback? retour = widget.onRetour;
    if (retour == null) return entete;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DisqueRetour(key: MushafPage.retourKey, onPress: retour),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: entete),
      ],
    );
  }

  Widget _ecran(BuildContext context) {
    // Une page tournee, au doigt, a la fleche ou par « Aller a », est lue : sa
    // place se garde.
    ref.listen<EtatLectureCoran>(lectureCoranProvider, (
      EtatLectureCoran? avant,
      EtatLectureCoran apres,
    ) {
      if (avant?.page == apres.page && avant?.origine == apres.origine) return;
      // Celle qu'on quitte ne se garde pas a la place de celle qui arrive.
      if (avant?.page != apres.page) _lue = null;
      if (apres.origine == OrigineNavigation.personnelle) _surPageTournee();
    });
    final EtatLectureCoran etat = ref.watch(lectureCoranProvider);
    final ModeRenduCoran mode = modeRenduOffert(etat.mode);
    final AsyncValue<PageMushafVM> page = ref.watch(
      pageMushafProvider(etat.page),
    );
    final PageMushafVM? vue = page.hasValue ? page.value : null;
    final bool attendue = _lue == null;
    _lue = vue == null || !vue.aDuTexte
        ? null
        : (
            position: positionDe(vue).avecZoom(etat.zoomLocal),
            origine: etat.origine,
          );
    // La page tournee arrive : son temps commence.
    if (attendue && _lue != null && _aGarder) _planifierEnregistrement();
    // Une reprise qui mene ailleurs que la page ouverte (voir [_Reprises]).
    final int? retour = _retour;
    final bool aReprise =
        (retour != null && retour != etat.page) ||
        (_positionDeGroupe != null && _positionDeGroupe!.page != etat.page);
    final VoidCallback? retrouverReprise = aReprise && !_repriseVisible
        ? _montrerReprise
        : null;
    // La page de Medine prend toute la place que l'en-tete et les commandes lui
    // laissent ; sur telephone, ils prennent leur forme serree (celle du texte
    // agrandi) pour lui en laisser le plus, et le fond est la surface de
    // l'application, pas le parchemin du registre.
    final bool madina15 = ref.watch(portLayoutMushafProvider) is LayoutMadina15;
    final bool large = AppGabarit.de(context).estLarge;
    // L'habillage serre est la forme du telephone a toute echelle de texte, pas
    // seulement des 130 % : la part des versets ne saute plus d'un seuil a
    // l'autre, et elle tient au moins la moitie de l'ecran a 320 x 568 des le
    // texte de base. Le telephone couche garde la forme du telephone.
    final bool couche = MushafPage.telephoneCouche(context);
    final bool compact = MushafPage.texteAgrandi(context) || !large || couche;
    // Sur telephone, au glisser (un PageView, avec des actions d'accessibilite)
    // ; sur tablette et bureau, avec une fleche de chaque cote de la page et
    // les touches gauche et droite. Le numero de page est la rosace au pied de
    // la page ; le menu (aller a, a propos) et le reglage de taille sont dans
    // l'en-tete, la zone de lecture prend le reste.
    final bool balayage = madina15 && (!large || couche);
    final bool fleches = madina15 && large && !couche;
    final PreferencesMushaf preferences = ref.watch(preferencesMushafProvider);
    final bool marquee = preferences.pageMarquee(etat.page);
    void onMarquePage() => _basculerMarquePage(etat.page);
    final double cible = AppMetriques.of(context).cibleTactile;

    void ouvrirNavigation() => unawaited(
      FeuilleNavigationCoran.ouvrir(
        context,
        onAller: _sauterA,
        onVerset: _allerAuVerset,
        onAPropos: madina15
            ? () => unawaited(FeuilleAProposEdition.ouvrir(context))
            : null,
        pageReprise: _positionPersonnelle?.page,
        pageEnCours: etat.page,
      ),
    );

    // Une seule mesure, celle de la place RECUE : l'en-tete qui offre « Deux
    // pages », les fleches qui en tournent deux et la page qui les montre lisent
    // la meme reponse.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        final Size place = contraintes
            .deflate(MediaQuery.paddingOf(context))
            .biggest;
        final bool deuxOffertes = MushafPage.deuxPagesOffertes(context, place);
        final bool deuxPages =
            deuxOffertes &&
            preferences.affichage != AffichagePagesMushaf.unePage;
        // Au grossissement maximal que la colonne tient : « Agrandir » se grise
        // au dela (la borne d'integrite du mot reste, la notice a disparu).
        final double zoomMax = MetriqueTexteCoran.calculer(
          largeurDisponible: place.width - (fleches ? 2 * cible : 0),
          zoom: PositionLecture.zoomMax,
          marge: AppGabarit.de(context).gouttiere,
          largeurMaximaleColonne: AppPage.largeurLecture,
        ).zoomApplique;
        void zoomer(double delta) {
          // Au maximum de la colonne, le bouton reste actif (regle des boutons
          // grises) : un appui le dit, il ne grossit plus.
          if (delta > 0 && etat.zoomLocal >= zoomMax - 0.001) {
            _direTailleMaximale();
            return;
          }
          ref.read(lectureCoranProvider.notifier).zoomer(delta);
          _planifierEnregistrement();
        }

        // En seance, chacun suit la classe : rien ne change.
        final String? enfant = widget.sessionId == null
            ? _lecture.enfant
            : null;
        final Widget commandes = _Commandes(
          key: MushafPage.commandesKey,
          compact: compact,
          vue: vue,
          mode: mode,
          zoom: etat.zoomLocal,
          onPage: (int p) => _allerA(p, origine: OrigineNavigation.personnelle),
          onZoom: zoomer,
          onNavigation: ouvrirNavigation,
        );

        return PageImmersive(
          registre: RegistreImmersif.lecture,
          surface: madina15 ? AppPalette.of(context).surfaceCanvas : null,
          // A texte agrandi, l'en-tete passe dans le contenu, sous une marge
          // serree, au lieu de la marge de l'emplacement d'en-tete.
          entete: compact
              ? null
              : _avecRetour(
                  _Entete(
                    key: MushafPage.enteteKey,
                    enfant: enfant,
                    vue: vue,
                    mode: mode,
                    deuxPages: deuxOffertes,
                    zoom: etat.zoomLocal,
                    onZoom: madina15 && mode != ModeRenduCoran.mushaf
                        ? zoomer
                        : null,
                    onMenu: madina15 ? ouvrirNavigation : null,
                    onReprise: retrouverReprise,
                    marquee: marquee,
                    onMarquePage: onMarquePage,
                  ),
                ),
          commandes: compact || madina15 ? null : commandes,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (compact)
                _avecRetour(
                  _EnteteCompact(
                    key: MushafPage.enteteKey,
                    enfant: enfant,
                    vue: vue,
                    mode: mode,
                    deuxPages: deuxOffertes,
                    onMenu: madina15 ? ouvrirNavigation : null,
                    onReprise: retrouverReprise,
                    marquee: marquee,
                    onMarquePage: onMarquePage,
                    zoom: etat.zoomLocal,
                    onReduire: mode == ModeRenduCoran.mushaf
                        ? null
                        : () => zoomer(-0.2),
                    onAgrandir: mode == ModeRenduCoran.mushaf
                        ? null
                        : () => zoomer(0.2),
                  ),
                ),
              Expanded(
                child: Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: _Corps(
                        mode: mode,
                        fleches: fleches,
                        balayage: balayage,
                        page: etat.page,
                        nombrePages: vue?.nombrePages ?? pagesMushafMedine,
                        deuxPages: deuxPages,
                        onVerset: (String verset, Rect ancre) =>
                            unawaited(_surVerset(verset, ancre)),
                        onAller: (int p) =>
                            _allerA(p, origine: OrigineNavigation.personnelle),
                      ),
                    ),
                    // La reprise passe par-dessus le haut de la page un court
                    // instant (elle ne la pousse plus), puis s'efface.
                    PositionedDirectional(
                      top: 0,
                      start: 0,
                      end: 0,
                      child: AnimatedSwitcher(
                        duration: AppMouvement.duree(
                          context,
                          AppMouvement.apparition,
                        ),
                        child: _repriseVisible && aReprise
                            ? _Reprises(
                                key: MushafPage.repriseKey,
                                personnelle: retour,
                                groupe: _positionDeGroupe,
                                pageAffichee: etat.page,
                                onReprendre: (int p) {
                                  _repriseMinuterie?.cancel();
                                  // Le signet ramene d'ou l'on part.
                                  setState(() {
                                    _repriseVisible = false;
                                    _pageQuittee = etat.page;
                                  });
                                  _allerA(
                                    p,
                                    origine: OrigineNavigation.personnelle,
                                  );
                                },
                                onFermer: () {
                                  _repriseMinuterie?.cancel();
                                  setState(() => _repriseVisible = false);
                                },
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                    if (_messageTaille != null)
                      PositionedDirectional(
                        start: 0,
                        end: 0,
                        bottom: AppSpacing.lg,
                        child: Center(
                          child: LocalFeedback(
                            message: _messageTaille,
                            nature: NatureAvis.information,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              // Les credits quittent l'ecran : feuille « A propos de cette
              // edition ».
              if (vue != null && vue.aDuTexte && !madina15)
                _Attribution(
                  key: MushafPage.attributionKey,
                  compact: compact,
                  miseEnPage: vue.fidelite == DisponibiliteLayout.fidele,
                ),
              // A texte agrandi, les commandes passent dans le contenu, sous une
              // marge serree, au lieu de la marge de l'emplacement des
              // commandes.
              if (compact && !madina15)
                Padding(
                  padding: EdgeInsetsDirectional.symmetric(
                    horizontal: AppGabarit.de(context).gouttiere,
                    vertical: AppSpacing.xs,
                  ),
                  child: commandes,
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Le corps du lecteur : le rendu choisi, et ce qui tourne les pages.
class _Corps extends StatelessWidget {
  const _Corps({
    required this.mode,
    required this.fleches,
    required this.balayage,
    required this.page,
    required this.nombrePages,
    required this.onAller,
    required this.deuxPages,
    this.onVerset,
  });

  /// Vrai quand l'ouverture de la page du mushaf montre deux pages : decide une
  /// fois, au niveau de l'ecran.
  final bool deuxPages;

  /// Le menu du verset.
  final void Function(String verset, Rect ancre)? onVerset;

  final ModeRenduCoran mode;

  /// Vrai sur tablette et bureau, avec la mise en page de Medine : une fleche
  /// de chaque cote de la page.
  final bool fleches;

  /// Vrai sur telephone, avec la mise en page de Medine : le glisser tourne les
  /// pages, et il n'est pas accessible seul. Les lecteurs d'ecran recoivent
  /// donc « page suivante » et « page precedente » en actions.
  final bool balayage;

  final int page;
  final int nombrePages;
  final void Function(int page) onAller;

  /// La page de l'ouverture suivante : une ouverture compte deux pages quand la
  /// place en tient deux (la page de droite est alors impaire).
  int? _suivante({required bool deuxPages}) {
    final int cible = deuxPages ? ((page - 1) ~/ 2 + 1) * 2 + 1 : page + 1;
    return cible > nombrePages ? null : cible;
  }

  int? _precedente({required bool deuxPages}) {
    final int cible = deuxPages ? ((page - 1) ~/ 2 - 1) * 2 + 1 : page - 1;
    return cible < 1 ? null : cible;
  }

  @override
  Widget build(BuildContext context) {
    final Widget rendu = switch (mode) {
      ModeRenduCoran.mushaf => VuePageMushaf(
        lecteur: true,
        onVerset: onVerset,
        deuxPages: deuxPages,
      ),
      ModeRenduCoran.versetAgrandi => const VueVersetAgrandi(lecteur: true),
      ModeRenduCoran.focus => const VueFocusClasse(),
    };
    if (fleches) {
      // Seule la page du mushaf compte deux pages par ouverture.
      final bool ouverture = mode == ModeRenduCoran.mushaf && deuxPages;
      final int? precedente = _precedente(deuxPages: ouverture);
      final int? suivante = _suivante(deuxPages: ouverture);
      return PageAvecFlechesMushaf(
        libellePrecedente: t.eleve.coran.pagePrecedente,
        libelleSuivante: t.eleve.coran.pageSuivante,
        onPrecedente: precedente == null ? null : () => onAller(precedente),
        onSuivante: suivante == null ? null : () => onAller(suivante),
        // Au doigt, une tablette se feuillette comme le telephone, les fleches
        // en plus ; a la souris, le texte garde sa selection. La page du mushaf
        // a deja son feuilletage.
        child: mode == ModeRenduCoran.mushaf || !AppDefilement.tactile
            ? rendu
            : FeuilletageDesModes(
                mode: mode,
                page: page,
                nombrePages: nombrePages,
                onAller: onAller,
              ),
      );
    }
    if (balayage) {
      final int? precedente = _precedente(deuxPages: false);
      final int? suivante = _suivante(deuxPages: false);
      return Semantics(
        customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
          CustomSemanticsAction(label: t.eleve.coran.pageSuivante):
              ?(suivante == null ? null : () => onAller(suivante)),
          CustomSemanticsAction(label: t.eleve.coran.pagePrecedente):
              ?(precedente == null ? null : () => onAller(precedente)),
        },
        // La page du mushaf a son propre feuilletage ; les deux autres rendus
        // reçoivent le leur.
        child: mode == ModeRenduCoran.mushaf
            ? rendu
            : FeuilletageDesModes(
                mode: mode,
                page: page,
                nombrePages: nombrePages,
                onAller: onAller,
              ),
      );
    }
    return rendu;
  }
}

/// Le feuilletage des rendus « lecture agrandie » et « focus » au doigt
/// (telephone et tablette) : un feuillet par page, glisse de la droite vers la
/// gauche comme un mushaf, la page suivante arrivant de la gauche, meme en
/// interface francaise.
class FeuilletageDesModes extends StatefulWidget {
  /// Cree le feuilletage.
  const FeuilletageDesModes({
    required this.mode,
    required this.page,
    required this.nombrePages,
    required this.onAller,
    super.key,
  });

  /// Le rendu de chaque feuillet.
  final ModeRenduCoran mode;

  /// La page ouverte.
  final int page;

  /// Le nombre de pages du mushaf.
  final int nombrePages;

  /// Appele avec la page ou le glisser s'arrete.
  final void Function(int page) onAller;

  @override
  State<FeuilletageDesModes> createState() => _FeuilletageDesModesEtat();
}

class _FeuilletageDesModesEtat extends State<FeuilletageDesModes> {
  late final PageController _controleur = PageController(
    initialPage: widget.page - 1,
  );

  @override
  void dispose() {
    _controleur.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(FeuilletageDesModes ancien) {
    super.didUpdateWidget(ancien);
    // Une navigation venue d'ailleurs (menu, reprise, classe) deplace le
    // feuilletage ; celle qui vient du glisser est deja en place.
    final int cible = widget.page - 1;
    if (_controleur.hasClients && _controleur.page?.round() != cible) {
      _controleur.jumpToPage(cible);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextDirection sens = Directionality.of(context);
    // La physique native du feuilletage.
    return AppDefilement.feuilletage(context, child: _pages(sens));
  }

  Widget _pages(TextDirection sens) {
    return Directionality(
      // Le sens de lecture appartient au document, pas a l'application.
      textDirection: TextDirection.rtl,
      child: PageView.builder(
        controller: _controleur,
        allowImplicitScrolling: true,
        itemCount: widget.nombrePages,
        onPageChanged: (int feuillet) {
          // Une page demandee d'ailleurs : personne ne l'a tournee.
          if (feuillet + 1 != widget.page) widget.onAller(feuillet + 1);
        },
        itemBuilder: (BuildContext context, int feuillet) => Directionality(
          textDirection: sens,
          child: switch (widget.mode) {
            ModeRenduCoran.versetAgrandi => VueVersetAgrandi(
              pageFeuilletee: feuillet + 1,
              lecteur: true,
            ),
            ModeRenduCoran.focus => VueFocusClasse(
              pageFeuilletee: feuillet + 1,
            ),
            ModeRenduCoran.mushaf => const VuePageMushaf(),
          },
        ),
      ),
    );
  }
}

/// La plage de versets de la page, pour l'en-tete (« v. 105 à 107 », ou
/// « 17:105 à 18:3 » quand la page change de sourate) ; `null` sans versets.
String? plageVersets(PageMushafVM? vue) {
  final List<VersetCoran> versets = vue?.versets ?? const <VersetCoran>[];
  if (versets.isEmpty) return null;
  final VersetCoran premier = versets.first;
  final VersetCoran dernier = versets.last;
  return premier.sourateNumero == dernier.sourateNumero
      ? t.tc.coran.modes.versets(
          debut: '${premier.numero}',
          fin: '${dernier.numero}',
        )
      : t.tc.coran.modes.versetsEntre(
          debut: premier.reference,
          fin: dernier.reference,
        );
}

/// La ligne de contexte : ou l'on est, et dans quel rendu.
///
/// Elle reste visible, et ce n'est pas une entorse au mode immersif : ce sont
/// les **controles** que la Bible demande de masquer, pas le reperage. Un
/// lecteur qui ne sait plus quelle sourate il lit a perdu davantage qu'un peu
/// de place a l'ecran.
class _Entete extends ConsumerWidget {
  const _Entete({
    required this.enfant,
    required this.vue,
    required this.mode,
    required this.deuxPages,
    this.zoom = 1,
    this.onZoom,
    this.onMenu,
    this.onReprise,
    this.marquee = false,
    this.onMarquePage,
    super.key,
  });

  /// Voir [LectureCoran.enfant].
  final String? enfant;

  /// Vrai quand « Deux pages » est offert ([MushafPage.deuxPagesOffertes]).
  final bool deuxPages;

  /// Rappelle la reprise effacee ; `null` sans reprise ou quand elle est deja
  /// montree.
  final VoidCallback? onReprise;

  /// Vrai quand la page lue porte un marque-page (icone pleine).
  final bool marquee;

  /// Pose ou retire le marque-page de la page lue.
  final VoidCallback? onMarquePage;

  final PageMushafVM? vue;
  final ModeRenduCoran mode;

  /// Le grossissement courant, ecrit entre les deux boutons de taille.
  final double zoom;

  /// Le reglage de taille, dans l'en-tete quand la zone de lecture prend tout
  /// le bas de l'ecran ; `null` : pas de reglage.
  final void Function(double delta)? onZoom;

  /// Le menu du lecteur (aller a, a propos) ; `null` sans mise en page de
  /// Medine, ou les commandes du bas le portent.
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final Sourate? sourate = vue == null || vue!.sections.isEmpty
        ? null
        : vue!.sections.first.sourate;
    final List<String> ou = <String>[
      t.commun.formats.pageSur(
        page: '${vue?.numero ?? 1}',
        total: '${vue?.nombrePages ?? pagesMushafMedine}',
      ),
      if (vue?.juzNumero != null) t.eleve.coran.juz(juz: '${vue!.juzNumero}'),
      // Les rendus a versets : la reference passe ici, plus devant chaque
      // verset.
      if (mode != ModeRenduCoran.mushaf) ?plageVersets(vue),
    ];

    final Widget titre = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          sourate?.nom ?? t.eleve.coran.titre,
          style: palette.inkStrong.applyTo(
            textes.titleMedium ?? const TextStyle(),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        SousTitreDeLecture(
          enfant: enfant,
          lieux: <String>[
            for (int n = ou.length; n > 0; n--)
              ou
                  .take(n)
                  .join(enfant == null ? ' . ' : SousTitreDeLecture.entre),
          ],
        ),
      ],
    );
    if (onZoom == null &&
        onMenu == null &&
        onReprise == null &&
        onMarquePage == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: <Widget>[
          titre,
          _ChoixMode(mode: mode, deuxPages: deuxPages),
        ],
      );
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) =>
          _rangees(context, titre, contraintes.maxWidth),
    );
  }

  /// Le titre, le choix du rendu et les boutons, dans [largeur].
  ///
  /// Le choix passe d'abord : il recoit la place de ses sections, chacune sur
  /// une ligne. Le reglage de taille ne garde ses mots que s'il la leur laisse ;
  /// sinon il prend la forme de l'en-tete serre, deux icones autour de la valeur
  /// (a 768, les mots ne laissaient que 78 points au choix : « Lecture agrandie »
  /// s'y brisait sur six lignes). Quand meme les icones la lui prennent (petite
  /// tablette, texte agrandi), les boutons montent a cote du titre : le choix
  /// garde sa rangee, entiere.
  Widget _rangees(BuildContext context, Widget titre, double largeur) {
    final double sections = SelecteurSection.largeurEnLigne(
      context,
      _ChoixMode.sections(deuxPages: deuxPages),
    );
    // Trois disques (la reprise, le marque-page, le menu) et les ecarts de la
    // rangee. Le signet de la reprise parait et s'efface, le reglage de taille
    // suit le rendu : leur place compte toujours, pour que l'en-tete ne change
    // pas de forme quand ils passent.
    final double occupe =
        sections +
        3 * AppMetriques.of(context).cibleTactile +
        4 * AppSpacing.sm;
    final bool ensemble =
        occupe + _ReglageTaille.largeurEnIcones(context) <= largeur;
    final Widget choix = Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: sections),
        child: _ChoixMode(mode: mode, deuxPages: deuxPages),
      ),
    );
    final List<Widget> boutons = <Widget>[
      if (onReprise != null)
        BoutonIcone(
          key: MushafPage.signetRepriseKey,
          icone: AppIcons.historique,
          libelle: t.salle.coranEleve.retrouverReprise,
          onPress: onReprise!,
        ),
      if (onMarquePage != null)
        _BoutonMarquePage(marquee: marquee, onPress: onMarquePage!),
      if (onZoom != null)
        _ReglageTaille(
          zoom: zoom,
          onZoom: onZoom!,
          enMots: occupe + _ReglageTaille.largeurEnMots(context) <= largeur,
        ),
      if (onMenu != null)
        BoutonIcone(
          key: MushafPage.menuKey,
          icone: AppIcons.menu,
          libelle: t.tc.coran.navigation.ouvrir,
          onPress: onMenu!,
        ),
    ];
    Widget rangee(Widget debut) => Row(
      spacing: AppSpacing.sm,
      children: <Widget>[
        Expanded(child: debut),
        ...boutons,
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: ensemble
          ? <Widget>[titre, rangee(choix)]
          : <Widget>[rangee(titre), choix],
    );
  }
}

/// L'en-tete a texte agrandi : une ligne.
///
/// Le nom de la sourate, et un bouton qui deplie le choix du rendu (et, en page
/// du mushaf, la mention qui renvoie a la lecture agrandie ; en lecture
/// agrandie et en focus, le reglage de taille). La page n'est pas redite ici :
/// elle est au centre de la pagination. Le juz est au pied de chaque page du
/// mushaf ; en lecture agrandie et en focus, qui n'ont pas ce pied, il suit le
/// nom de la sourate. Taille plafonnee ([MushafPage.plafonner]).
class _EnteteCompact extends StatefulWidget {
  const _EnteteCompact({
    required this.enfant,
    required this.vue,
    required this.mode,
    required this.deuxPages,
    this.zoom = 1,
    this.onReduire,
    this.onAgrandir,
    this.onMenu,
    this.onReprise,
    this.marquee = false,
    this.onMarquePage,
    super.key,
  });

  /// Voir [LectureCoran.enfant].
  final String? enfant;
  final PageMushafVM? vue;
  final ModeRenduCoran mode;

  /// Voir [_Entete.deuxPages].
  final bool deuxPages;

  /// Voir [_Entete.onReprise].
  final VoidCallback? onReprise;

  /// Voir [_Entete.marquee].
  final bool marquee;

  /// Voir [_Entete.onMarquePage].
  final VoidCallback? onMarquePage;

  /// Le menu du lecteur, discret, dans l'en-tete : quand la pagination n'a plus
  /// de barre, c'est par lui que l'on va a une page, une sourate, ou aux
  /// credits de l'edition.
  final VoidCallback? onMenu;

  /// Le reglage de taille du texte (lecture agrandie et focus), **directement
  /// dans l'en-tete** : deux boutons ronds, jamais derriere « Mode de lecture
  /// ». `null` en page du mushaf, qui n'a pas de reglage.
  final VoidCallback? onReduire;

  /// Voir [onReduire].
  final VoidCallback? onAgrandir;

  /// Le grossissement courant, dit dans le panneau « Mode de lecture ».
  final double zoom;

  @override
  State<_EnteteCompact> createState() => _EnteteCompactEtat();
}

class _EnteteCompactEtat extends State<_EnteteCompact> {
  bool _deplie = false;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final Gabarit gabarit = AppGabarit.de(context);
    final PageMushafVM? vue = widget.vue;
    final Sourate? sourate = vue == null || vue.sections.isEmpty
        ? null
        : vue.sections.first.sourate;

    return Padding(
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: gabarit.gouttiere,
        vertical: AppSpacing.xs,
      ),
      child: MushafPage.plafonner(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      // Le nom de la sourate, sur une ligne, jamais coupe : au
                      // plus etroit il se reduit.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          sourate?.nom ?? t.eleve.coran.titre,
                          maxLines: 1,
                          softWrap: false,
                          style: palette.inkStrong.applyTo(
                            textes.titleMedium ?? const TextStyle(),
                          ),
                        ),
                      ),
                      SousTitreDeLecture(enfant: widget.enfant),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                if (widget.onReprise != null)
                  BoutonIcone(
                    key: MushafPage.signetRepriseKey,
                    icone: AppIcons.historique,
                    libelle: t.salle.coranEleve.retrouverReprise,
                    onPress: widget.onReprise!,
                  ),
                // Toujours la, dans les deux rendus : c'est lui qui dit que la
                // page est marquee.
                if (widget.onMarquePage != null)
                  _BoutonMarquePage(
                    marquee: widget.marquee,
                    onPress: widget.onMarquePage!,
                  ),
                if (widget.onMenu != null)
                  BoutonIcone(
                    key: MushafPage.menuKey,
                    icone: AppIcons.menu,
                    libelle: t.tc.coran.navigation.ouvrir,
                    onPress: widget.onMenu!,
                  ),
                // Un bouton qui replie, pas un bouton grise : il est toujours
                // actif, et son etat (deplie ou non) est annonce.
                Semantics(
                  expanded: _deplie,
                  child: BoutonIcone(
                    key: MushafPage.optionsKey,
                    icone: AppIcons.reglages,
                    libelle: t.tc.coran.modes.choisir,
                    onPress: () => setState(() => _deplie = !_deplie),
                  ),
                ),
              ],
            ),
            // En lecture agrandie, une seconde ligne : ou l'on est (juz,
            // versets) et la taille du texte. Le nom de la sourate garde la
            // premiere pour lui.
            if (widget.mode != ModeRenduCoran.mushaf)
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      <String>[
                        if (vue?.juzNumero != null)
                          t.eleve.coran.juz(juz: '${vue!.juzNumero}'),
                        ?plageVersets(vue),
                      ].join(' · '),
                      style: palette.inkMuted.applyTo(
                        AppTypography.tabulaire(
                          textes.bodySmall ?? const TextStyle(),
                        ),
                      ),
                    ),
                  ),
                  if (widget.onReduire != null &&
                      widget.onAgrandir != null) ...<Widget>[
                    BoutonIcone(
                      key: MushafPage.reduireKey,
                      icone: AppIcons.zoomMoins,
                      libelle: t.eleve.coran.reduire,
                      onPress: widget.onReduire!,
                    ),
                    BoutonIcone(
                      key: MushafPage.agrandirKey,
                      icone: AppIcons.zoomPlus,
                      libelle: t.eleve.coran.agrandir,
                      onPress: widget.onAgrandir!,
                    ),
                  ],
                ],
              ),
            if (_deplie) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              // Choisir referme le panneau : la page reprend toute la place.
              _ChoixMode(
                mode: widget.mode,
                deuxPages: widget.deuxPages,
                onChoisi: () => setState(() => _deplie = false),
              ),
              if (widget.mode != ModeRenduCoran.mushaf) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                // La valeur du reglage de taille, que les deux boutons de
                // l'en-tete font varier. Isolee : sans lettre, « 100 % » se
                // lisait « % 100 » en arabe.
                Text(
                  isolerSens(
                    t.tc.coran.zoom.valeur(
                      pourcent: (widget.zoom * 100).round(),
                    ),
                  ),
                  textAlign: TextAlign.center,
                  style: palette.inkMuted.applyTo(
                    AppTypography.tabulaire(
                      textes.labelMedium ?? const TextStyle(),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Le marque-page de l'en-tete : plein quand la page lue en porte un.
class _BoutonMarquePage extends StatelessWidget {
  const _BoutonMarquePage({required this.marquee, required this.onPress});

  final bool marquee;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) => BoutonIcone(
    key: MushafPage.marquePageKey,
    icone: AppIcons.signet,
    selectionne: marquee,
    rempliSiSelectionne: true,
    libelle: marquee
        ? t.tc.coran.marquePages.retirer
        : t.tc.coran.marquePages.poser,
    onPress: onPress,
  );
}

/// Les choix d'affichage du lecteur : une page, deux pages, la lecture
/// agrandie.
enum ChoixAffichageMushaf {
  /// Une page par ecran.
  unePage,

  /// Deux pages en vis-a-vis.
  deuxPages,

  /// La lecture agrandie.
  lectureAgrandie,
}

/// Le choix du rendu (directeur, PDF du 01/12, p. 12 : « l'affichage a deux
/// page doit reste, mais a combiner avec celui d'une page par ecran ») :
/// « Une page · Deux pages · Lecture agrandie ». « Deux pages » n'est offert
/// que la ou deux pages lisibles tiennent. Le choix est garde sur l'appareil,
/// pour la personne ([preferencesMushafProvider]) ; une page recue de la
/// classe s'affiche toujours en page du mushaf.
class _ChoixMode extends ConsumerWidget {
  const _ChoixMode({
    required this.mode,
    required this.deuxPages,
    this.onChoisi,
  });

  /// Vrai quand « Deux pages » est offert.
  final bool deuxPages;

  /// Appele apres un choix (le telephone referme son panneau).
  final VoidCallback? onChoisi;

  final ModeRenduCoran mode;

  /// Les choix offerts, dans l'ordre.
  static List<Segment<ChoixAffichageMushaf>> sections({
    required bool deuxPages,
  }) => <Segment<ChoixAffichageMushaf>>[
    Segment<ChoixAffichageMushaf>(
      valeur: ChoixAffichageMushaf.unePage,
      libelle: t.tc.coran.modes.unePage,
    ),
    if (deuxPages)
      Segment<ChoixAffichageMushaf>(
        valeur: ChoixAffichageMushaf.deuxPages,
        libelle: t.tc.coran.modes.deuxPages,
      ),
    Segment<ChoixAffichageMushaf>(
      valeur: ChoixAffichageMushaf.lectureAgrandie,
      libelle: t.tc.coran.modes.verset,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Les rendus offerts : un controle segmente (ou un menu quand les libelles
    // ne tiennent pas), jamais une rangee qui defile.
    if (modesRenduOfferts.length < 2) return const SizedBox.shrink();
    final AffichagePagesMushaf? affichage = ref.watch(
      preferencesMushafProvider.select((PreferencesMushaf p) => p.affichage),
    );
    final ChoixAffichageMushaf valeur =
        modeRenduOffert(mode) == ModeRenduCoran.versetAgrandi
        ? ChoixAffichageMushaf.lectureAgrandie
        : (deuxPages && affichage != AffichagePagesMushaf.unePage
              ? ChoixAffichageMushaf.deuxPages
              : ChoixAffichageMushaf.unePage);
    return SelecteurSection<ChoixAffichageMushaf>(
      key: MushafPage.choixModeKey,
      libelle: t.tc.coran.modes.choisir,
      valeur: valeur,
      sections: sections(deuxPages: deuxPages),
      onChange: (ChoixAffichageMushaf choix) {
        final ControleurLectureCoran lecture = ref.read(
          lectureCoranProvider.notifier,
        );
        switch (choix) {
          case ChoixAffichageMushaf.unePage:
            ref
                .read(preferencesMushafProvider.notifier)
                .choisirAffichage(AffichagePagesMushaf.unePage);
            lecture.changerMode(ModeRenduCoran.mushaf);
          case ChoixAffichageMushaf.deuxPages:
            ref
                .read(preferencesMushafProvider.notifier)
                .choisirAffichage(AffichagePagesMushaf.deuxPages);
            lecture.changerMode(ModeRenduCoran.mushaf);
          case ChoixAffichageMushaf.lectureAgrandie:
            lecture.changerMode(ModeRenduCoran.versetAgrandi);
        }
        onChoisi?.call();
      },
    );
  }
}

/// Les deux reprises : la sienne, et celle du groupe.
///
/// **Elles ne se confondent jamais.** La position personnelle appartient au
/// lecteur ; la position de groupe appartient a la seance. Les melanger
/// reviendrait a ecraser le marque-page d'un eleve avec la page du professeur,
/// ce que la migration `0007` interdit en toutes lettres.
class _Reprises extends StatelessWidget {
  const _Reprises({
    required this.personnelle,
    super.key,
    required this.groupe,
    required this.pageAffichee,
    required this.onReprendre,
    required this.onFermer,
  });

  final int? personnelle;
  final PositionLecture? groupe;
  final int pageAffichee;
  final void Function(int page) onReprendre;

  /// Ferme les languettes tout de suite (la croix).
  final VoidCallback onFermer;

  @override
  Widget build(BuildContext context) {
    final List<Widget> languettes = <Widget>[
      // La reprise ne se propose que si elle mene ailleurs : un bouton qui
      // ramene a la page deja ouverte est une promesse vide.
      if (personnelle case final int page when page != pageAffichee)
        LanguetteReprise(
          cle: MushafPage.languettePersonnelleKey,
          libelle: t.salle.coranEleve.revenirPage(page: page),
          libelleFermer: t.salle.coranEleve.fermerReprise(page: page),
          onPress: () => onReprendre(page),
          onFermer: onFermer,
        ),
      if (groupe != null && groupe!.page != pageAffichee)
        LanguetteReprise(
          cle: MushafPage.languetteClasseKey,
          libelle: t.salle.coranEleve.revenirPageClasse(page: groupe!.page),
          libelleFermer: t.salle.coranEleve.fermerReprise(page: groupe!.page),
          onPress: () => onReprendre(groupe!.page),
          onFermer: onFermer,
        ),
    ];
    if (languettes.isEmpty) {
      return const SizedBox.shrink();
    }

    // Pas une demi-page. » Elle se pose au bord de debut, a la largeur de son
    // texte.
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: languettes,
      ),
    );
  }
}

/// La provenance du texte, au pied de l'ecran.
///
/// **Elle n'est pas negociable et elle n'est pas dans un reglage** : la licence
/// Tanzil demande que la source soit clairement indiquee et que tanzil.net
/// soit joignable. Un credit relegue dans un ecran « a propos » ne serait lu
/// par personne.
class _Attribution extends StatelessWidget {
  const _Attribution({
    required this.compact,
    this.miseEnPage = false,
    super.key,
  });

  /// Vrai a texte agrandi : l'attribution reste entiere, mais tient sur deux
  /// lignes au plus, sans jamais passer sous la taille de base
  /// ([AttributionCoranCompacte]), sans marge verticale propre.
  final bool compact;

  /// Vrai quand la page est composee d'apres la mise en page de l'edition : le
  /// credit du jeu de donnees s'ajoute.
  final bool miseEnPage;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String credit = miseEnPage
        ? ' . ${t.tc.coran.mushaf.page15.creditMiseEnPage}'
        : '';

    if (compact) {
      return Padding(
        padding: EdgeInsetsDirectional.symmetric(
          horizontal: AppGabarit.de(context).gouttiere,
        ),
        child: AttributionCoranCompacte(
          texte:
              '${t.eleve.coran.edition} . ${t.eleve.coran.source} . '
              '${t.eleve.coran.sourceLien}$credit',
          style: palette.inkFaint.applyTo(
            textes.labelSmall ?? const TextStyle(),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Text(
        '${t.eleve.coran.edition} . ${t.eleve.coran.source} . '
        '${t.eleve.coran.sourceLien}$credit',
        textAlign: TextAlign.center,
        style: palette.inkFaint.applyTo(textes.labelSmall ?? const TextStyle()),
      ),
    );
  }
}

/// Les commandes du lecteur.
class _Commandes extends StatelessWidget {
  const _Commandes({
    required this.compact,
    required this.vue,
    required this.mode,
    required this.zoom,
    required this.onPage,
    required this.onZoom,
    required this.onNavigation,
    super.key,
  });

  /// Vrai a texte agrandi : une seule rangee, taille plafonnee.
  final bool compact;

  final PageMushafVM? vue;
  final ModeRenduCoran mode;
  final double zoom;
  final void Function(int page) onPage;
  final void Function(double delta) onZoom;
  final VoidCallback onNavigation;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final int? precedente = vue?.pagePrecedente;
    final int? suivante = vue?.pageSuivante;
    final Widget reglageTaille = Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: _ReglageTaille(zoom: zoom, onZoom: onZoom),
    );
    // Fleche, position, fleche ; aux bornes la fleche disparait. Le choix d'une
    // page ou d'une sourate reste dessous, un lien discret (a cote, en icone, a
    // texte agrandi).
    final Widget barre = BarrePrecedentSuivant(
      position: t.salle.seance.page(
        page: vue?.numero ?? 1,
        pages: vue?.nombrePages ?? pagesMushafMedine,
      ),
      positionSemantique: t.salle.seance.pageSemantique(
        page: vue?.numero ?? 1,
        pages: vue?.nombrePages ?? pagesMushafMedine,
      ),
      libellePrecedent: t.eleve.coran.pagePrecedente,
      libelleSuivant: t.eleve.coran.pageSuivante,
      onPrecedent: precedente == null ? null : () => onPage(precedente),
      onSuivant: suivante == null ? null : () => onPage(suivante),
    );

    if (compact) {
      // Une seule rangee, la pagination et l'acces a « Aller a une page » en
      // icone (nom lu et en infobulle). Taille plafonnee
      // ([MushafPage.plafonner]).
      return MushafPage.plafonner(
        Row(
          children: <Widget>[
            Expanded(child: barre),
            const SizedBox(width: AppSpacing.sm),
            BoutonIcone(
              icone: AppIcons.menu,
              libelle: t.tc.coran.navigation.ouvrir,
              onPress: onNavigation,
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (mode == ModeRenduCoran.mushaf)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              t.tc.coran.zoom.renvoiLectureAgrandie,
              textAlign: TextAlign.center,
              style: palette.inkFaint.applyTo(
                textes.labelSmall ?? const TextStyle(),
              ),
            ),
          )
        else
          reglageTaille,
        barre,
        const SizedBox(height: AppSpacing.sm),
        ActionPrincipale(
          libelle: t.tc.coran.navigation.ouvrir,
          niveau: NiveauAction.tertiaire,
          onPress: onNavigation,
        ),
      ],
    );
  }
}

/// Le reglage de taille du texte : Reduire, la valeur, Agrandir.
///
/// Un seul composant pour ses deux places : sous les versets a texte de base,
/// dans le panneau « Mode de lecture » a texte agrandi.
class _ReglageTaille extends StatelessWidget {
  const _ReglageTaille({
    required this.zoom,
    required this.onZoom,
    this.enMots = true,
  });

  final double zoom;
  final void Function(double delta) onZoom;

  /// Vrai : « Réduire le texte », « Agrandir le texte ». Faux : les deux icones
  /// de l'en-tete serre, quand les mots prendraient la place du choix du rendu.
  final bool enMots;

  static const double _pas = 0.2;

  /// Isolee : sans lettre, « 100 % » se lisait « % 100 » en arabe.
  static String _valeur(double zoom) =>
      isolerSens(t.tc.coran.zoom.valeur(pourcent: (zoom * 100).round()));

  /// La largeur du reglage en toutes lettres, au texte de l'usager. La valeur
  /// compte pour la plus longue : grossir le texte ne change pas la forme du
  /// reglage.
  static double largeurEnMots(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final TextScaler echelle = MediaQuery.textScalerOf(context);
    // Sans espace secable, la mesure du plus long mot est celle de la ligne.
    double ligne(String texte, TextStyle? style) => largeurMotLePlusLong(
      context,
      texte.replaceAll(' ', '\u00A0'),
      style,
      echelle,
    );
    final TextStyle action = AppTypography.graisse(
      textes.labelLarge ?? const TextStyle(),
      FontWeight.w600,
    );
    return ligne(t.eleve.coran.reduire, action) +
        ligne(_valeur(PositionLecture.zoomMax), textes.labelMedium) +
        ligne(t.eleve.coran.agrandir, action) +
        // Les marges des deux boutons, et les deux ecarts du `Wrap`.
        4 * AppSpacing.xl +
        2 * AppSpacing.sm;
  }

  /// La largeur du reglage en icones, sa valeur la plus longue comprise.
  static double largeurEnIcones(BuildContext context) =>
      2 * AppMetriques.of(context).cibleTactile +
      largeurMotLePlusLong(
        context,
        _valeur(PositionLecture.zoomMax).replaceAll(' ', '\u00A0'),
        Theme.of(context).textTheme.labelMedium,
        MediaQuery.textScalerOf(context),
      ) +
      2 * AppSpacing.xs;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final Widget valeur = Text(
      _valeur(zoom),
      style: palette.inkMuted.applyTo(
        AppTypography.tabulaire(textes.labelMedium ?? const TextStyle()),
      ),
    );

    if (!enMots) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.xs,
        children: <Widget>[
          BoutonIcone(
            key: MushafPage.reduireKey,
            icone: AppIcons.zoomMoins,
            libelle: t.eleve.coran.reduire,
            onPress: () => onZoom(-_pas),
          ),
          valeur,
          BoutonIcone(
            key: MushafPage.agrandirKey,
            icone: AppIcons.zoomPlus,
            libelle: t.eleve.coran.agrandir,
            onPress: () => onZoom(_pas),
          ),
        ],
      );
    }

    // `Wrap` et non `Row` : les trois libelles de la commande de taille ne
    // tiennent pas sur une ligne de 320 points, et un `Row` y deborderait au
    // lieu de passer a la ligne.
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: <Widget>[
        // Deux libelles plutot que deux icones : ils disent ce qui grossit
        // (le texte), la ou une loupe ne dit pas quoi.
        ActionPrincipale(
          libelle: t.eleve.coran.reduire,
          niveau: NiveauAction.tertiaire,
          pleineLargeur: false,
          onPress: () => onZoom(-_pas),
        ),
        valeur,
        ActionPrincipale(
          libelle: t.eleve.coran.agrandir,
          niveau: NiveauAction.tertiaire,
          pleineLargeur: false,
          onPress: () => onZoom(_pas),
        ),
      ],
    );
  }
}
