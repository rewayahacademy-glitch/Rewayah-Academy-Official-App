import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/age_eleve.dart';
import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/livres_classe_providers.dart';
import '../../core/livres_classe/place_livre.dart';
import '../../core/session/session_controleur.dart';
import '../../core/tc_bibliotheque/carnet_lecture.dart';
import '../../core/tc_bibliotheque/ma_lecture.dart';
import '../../core/theme/app_defilement.dart';
import '../../core/theme/app_delais.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/barre_precedent_suivant.dart';
import '../../core/widgets/bouton_icone.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/entete_page.dart' show DisqueRetour;
import '../../core/widgets/page_immersive.dart';
import '../tc_mushaf/fleches_page_mushaf.dart';
import 'acces_livres_classe.dart';
import 'feuille_a_dire.dart';
import 'feuilles_livre_classe.dart';
import 'libelles_livre_classe.dart';
import 'memoire_livres_classe.dart';
import 'mode_du_livre.dart';
import 'page_livre_classe.dart';

/// Le lecteur d'un livre de classe : on touche sa couverture, il s'ouvre a la
/// derniere page lue (directeur, 23/12/2026 : « normalement on clique sur une
/// couverture et c'est ouvert »), sur cet appareil ou un autre
/// ([carnetLectureProvider]). Un parent qui lit avec son enfant ouvre a la place
/// de l'enfant.
///
/// Il se tourne comme le Coran de l'application : de la droite vers la gauche,
/// au glisser et aux fleches sur un telephone ; avec une fleche de chaque cote
/// et les touches du clavier sur une tablette ou un ordinateur, ou deux pages
/// se montrent cote a cote quand elles tiennent ; au doigt aussi sur une
/// tablette.
///
/// **Le serveur dit qui a le droit de l'ouvrir** ([accesLivreClasseProvider]) ;
/// l'ecran l'explique, il ne decide pas. Sans reseau, un livre deja ouvert sur
/// cet appareil se relit.
class LecteurLivrePage extends ConsumerStatefulWidget {
  /// Cree le lecteur de [livre].
  const LecteurLivrePage({required this.livre, super.key, this.onRetour});

  /// Le livre.
  final LivreClasse livre;

  /// Le retour ; `null` : pas de fleche.
  final VoidCallback? onRetour;

  /// La cle de la fleche de retour.
  static const Key retourKey = ValueKey<String>('livre-classe-retour');

  /// La cle du bouton du mode : pour qui le livre est montre.
  static const Key reglagesKey = ValueKey<String>('livre-classe-reglages');

  /// La cle du choix du mode, ouvert sous l'en-tete.
  static const Key modeKey = ValueKey<String>('livre-classe-mode');

  /// La cle du bouton « Aller a ».
  static const Key allerAKey = ValueKey<String>('livre-classe-aller-a');

  /// La cle du titre et du lieu.
  static const Key enteteKey = ValueKey<String>('livre-classe-entete');

  /// La cle du choix des dessins, montre a la premiere ouverture.
  static const Key choixDessinsKey = ValueKey<String>('livre-classe-dessins');

  /// L'espace entre deux pages cote a cote.
  static const double entrePages = AppSpacing.md;

  @override
  ConsumerState<LecteurLivrePage> createState() => _LecteurLivrePageEtat();
}

class _LecteurLivrePageEtat extends ConsumerState<LecteurLivrePage> {
  /// Le mode de la page montree.
  ReglageLivre? _reglage;

  /// Le mode choisi, tant que sa page n'est pas lue : celle d'avant reste.
  ReglageLivre? _demande;

  /// Vrai quand le choix du mode est ouvert sous l'en-tete.
  bool _choixOuvert = false;

  /// L'endroit lu, garde en ouvrant le livre et en changeant de taille. Une page
  /// d'adulte porte plusieurs pages d'enfant : on revient a la sienne, pas a la
  /// premiere d'entre elles. Il s'oublie des qu'on tourne une page.
  ({PartieLivre partie, LieuLivre lieu})? _ancre;

  /// Vrai quand on sait qui montrer : la personne l'a choisi, ou son profil le
  /// dit.
  bool _choisi = true;
  bool _dejaOuvert = false;

  /// L'enfant avec qui un parent lit, ou `null` : on lit pour soi.
  LectureDe? _avec;

  /// Vrai quand la page montree peut se garder : on sait ce que le compte
  /// garde, ou l'on a tourne une page. Ouvrir un livre n'efface jamais une place
  /// qu'on n'a pas pu lire.
  bool _peutGarder = false;

  /// L'endroit quitte par « Aller a », et ses mots : on y revient d'un geste.
  ({PlaceLivre place, String lieu})? _avantLeSaut;

  late final ControleurCarnet _carnet = ref.read(
    carnetLectureProvider.notifier,
  );
  late final AppLifecycleListener _cycle;

  /// Le numero de la page montree, celui qui est ecrit en bas.
  int _page = 1;

  /// Ou aller quand la partie sera lue : le lieu d'avant, dans une autre taille.
  /// Il reste tant qu'elle ne l'est pas, meme si elle n'arrive pas : « Reessayer »
  /// y mene. D'ici la, aucune page ne se montre, et aucune ne se garde.
  ({PartieLivre partie, LieuLivre lieu})? _voulu;

  PageController? _feuillets;
  ProviderSubscription<AsyncValue<LivreLu>>? _lecture;
  Timer? _retenir;

  LivreClasse get _livre => widget.livre;

  PlanLivre get _plan => _reglage!.plan(_livre);

  VoletLivre get _volet => _plan.voletDe(_page);

  @override
  void initState() {
    super.initState();
    // L'application passe derriere : la place part sans attendre.
    _cycle = AppLifecycleListener(onHide: _carnet.envoyer);
    unawaited(_seSouvenir());
  }

  @override
  void dispose() {
    _cycle.dispose();
    _carnet.envoyer();
    _retenir?.cancel();
    _lecture?.close();
    _feuillets?.dispose();
    super.dispose();
  }

  /// Ce que l'on sait de la personne, puis le livre.
  Future<void> _seSouvenir() async {
    await _carnet.pour(null);
    if (!mounted) return;
    final String? lecteur = ref.read(lecteurProvider);
    final CarnetLecture carnet = ref.read(carnetLectureProvider);
    final LectureDe lecture = carnet.de(lecteur);
    final ReglageLivre? garde = ReglageLivre.depuis(lecture.mode);
    final PlaceLivre? place = PlaceLivre.depuis(
      lecture.places[_livre.ressourceId]?.endroit,
    );
    final bool ouvert = await ref
        .read(memoireLivresClasseProvider)
        .dejaOuvert(_livre);
    final ReglageLivre reglage = garde ?? await _reglageDeDepart(lecture);
    if (!mounted) return;
    setState(() {
      _avec = lecteur == null ? null : lecture;
      _reglage = reglage;
      _choisi = garde != null || lecture.femme != null;
      _dejaOuvert = ouvert;
      _peutGarder = carnet.sur || place != null;
      _page = _plan.premier;
      if (place != null) _reprendre(place);
    });
    // Un livre qui n'etait pas arrive se redemande en l'ouvrant.
    if (_lire(_volet.fichier) case final Future<LivreLu?> lecture) {
      unawaited(lecture);
    }
    _feuilleter();
    if (_voulu == null) _retenirPlace();
  }

  /// Se met a [place]. Quand le livre a change de pages, ou dans une autre
  /// taille, l'endroit se retrouve une fois la partie lue ([_feuilleter]).
  void _reprendre(PlaceLivre place) {
    final PlanLivre plan = _plan;
    final VoletLivre? volet = plan.ouverts
        .where((VoletLivre v) => v.partie == place.partie)
        .firstOrNull;
    if (volet == null) return;
    final int? page = place.pageDans(_livre, volet);
    if (page != null) {
      _page = plan.borner(page);
      // La page d'une ancienne edition a son endroit d'alors : la page lue dira
      // celui d'aujourd'hui.
      if (place.pages == PlaceLivre.pagesDe(_livre, volet)) {
        _ancre = (partie: place.partie, lieu: place.lieu);
      }
    } else {
      _page = volet.etat.premier;
      _voulu = (partie: place.partie, lieu: place.lieu);
    }
  }

  /// La premiere fois : l'age et la personne que dit le profil, sans rien
  /// redemander ; pour un adulte, la lecture et le sens sous l'arabe (un enfant
  /// apprend a lire l'arabe, il les demande).
  Future<ReglageLivre> _reglageDeDepart(LectureDe lecture) async {
    final AgeLivre? connu = AgeLivre.depuis(lecture.age);
    AgeEleve age = connu == null && lecture.id == null
        ? ref.read(portAgeEleveProvider).ageDeLEleve()
        : AgeEleve.mineur;
    if (age == AgeEleve.inconnu) {
      try {
        final String? profil = ref.read(sessionProvider).profileId;
        if (profil != null) {
          age = await ref.read(ageEleveProvider(profil).future);
        }
      } on Object {
        // Age pas lu : la plus grande taille.
      }
    }
    final AgeLivre taille =
        connu ?? (age == AgeEleve.adulte ? AgeLivre.adultes : AgeLivre.enfants);
    return ReglageLivre(
      age: taille,
      femme: lecture.femme ?? false,
      lecture: taille == AgeLivre.adultes,
    );
  }

  /// Pose le feuilletage du reglage courant ; dans une autre taille, attend la
  /// partie et y retrouve le lieu, des la premiere fois ou apres « Reessayer ».
  void _feuilleter() {
    _lecture?.close();
    _lecture = null;
    _feuillets?.dispose();
    _feuillets = PageController(initialPage: _plan.rang(_page));
    final ({PartieLivre partie, LieuLivre lieu})? voulu = _voulu;
    if (voulu == null) return;
    final VoletLivre volet = _plan.ouverts.firstWhere(
      (VoletLivre v) => v.partie == voulu.partie,
    );
    _lecture = ref.listenManual<AsyncValue<LivreLu>>(
      livreLuProvider(volet.fichier),
      (AsyncValue<LivreLu>? _, AsyncValue<LivreLu> suivant) {
        final LivreLu? lu = suivant.value;
        if (lu == null || _voulu != voulu || !mounted) return;
        setState(() {
          _voulu = null;
          _ancre = voulu;
          _page =
              volet.etat.premier +
              lu.pageDe(voulu.lieu, _reglage!.version(_livre)) -
              1;
        });
        _placer();
        _retenirPlace();
      },
      fireImmediately: true,
    );
  }

  /// Pose le feuilletage a la page courante, si elle a change d'ailleurs.
  void _placer() {
    final PageController? f = _feuillets;
    if (f == null) return;
    final int rang = _plan.rang(_page);
    if (!f.hasClients) {
      f.dispose();
      setState(() => _feuillets = PageController(initialPage: rang));
    } else if (f.page?.round() != rang) {
      f.jumpToPage(rang);
    }
  }

  void _allerA(int page) {
    final int cible = _plan.borner(page);
    if (cible == _page && _voulu == null) return;
    setState(() => _tourner(cible));
    _placer();
    _retenirPlace();
  }

  /// Une page choisie dans la table : celle d'ou l'on part reste a un geste.
  void _sauterA(int page) {
    if (_plan.borner(page) != _page) _avantLeSaut = _ici;
    _allerA(page);
  }

  /// Revient a l'endroit quitte par « Aller a ».
  void _revenir() {
    final PlaceLivre? place = _avantLeSaut?.place;
    if (place == null) return;
    setState(() {
      _avantLeSaut = _ici;
      _tourner(_page);
      _reprendre(place);
    });
    // Le livre a change de pages depuis : on y revient une fois la partie lue.
    if (_voulu != null) return _feuilleter();
    _placer();
    _retenirPlace();
  }

  /// La page montree, et ou elle est, en mots.
  ({PlaceLivre place, String lieu})? get _ici {
    final PlaceLivre? place = _placeIci;
    if (place == null) return null;
    final LivreLu lu = ref.read(livreLuProvider(_volet.fichier)).value!;
    final String version = _reglage!.version(_livre);
    return (
      place: place,
      lieu: lieuDeLaPage(
        ref,
        place.partie,
        lu,
        version,
        lu.page(version, _page - _volet.etat.premier + 1),
      ),
    );
  }

  /// Une autre page : on lit de nouveau, le choix du mode se referme.
  void _tourner(int page) {
    _page = page;
    _voulu = null;
    _ancre = null;
    _choixOuvert = false;
    _peutGarder = true;
  }

  /// La page glissee : le feuilletage y est deja.
  void _glisse(int rang) {
    final int page = _plan.numero(rang);
    if (page == _page) return;
    setState(() => _tourner(page));
    _retenirPlace();
  }

  /// Ou l'on est, dans la partie ouverte ; `null` tant qu'elle n'est pas lue.
  LieuLivre? get _lieu {
    final VoletLivre volet = _volet;
    return ref
        .read(livreLuProvider(volet.fichier))
        .value
        ?.page(_reglage!.version(_livre), _page - volet.etat.premier + 1)
        .lieu;
  }

  /// L'endroit ou l'on est : celui qu'on cherche encore, celui qu'on lisait, ou
  /// celui de la page montree ; `null` tant que rien ne le dit.
  ({PartieLivre partie, LieuLivre lieu})? get _endroit {
    final ({PartieLivre partie, LieuLivre lieu})? garde = _voulu ?? _ancre;
    if (garde != null) return garde;
    final LieuLivre? lieu = _lieu;
    return lieu == null ? null : (partie: _volet.partie, lieu: lieu);
  }

  /// Vrai quand on saurait retrouver l'endroit dans une autre taille. La premiere
  /// page d'une partie l'est dans toutes.
  bool get _endroitConnu => _endroit != null || _page == _volet.etat.premier;

  /// La place de la page montree ; `null` tant qu'elle n'est pas lue.
  PlaceLivre? get _placeIci {
    final LieuLivre? lu = _voulu == null ? _lieu : null;
    if (lu == null) return null;
    final VoletLivre volet = _volet;
    return PlaceLivre(
      partie: volet.partie,
      pages: PlaceLivre.pagesDe(_livre, volet),
      page: _page,
      lieu: _ancre?.lieu ?? lu,
    );
  }

  /// Garde la page restee sous les yeux ([AppDelais.pageLue]) : pas celles
  /// qu'on ne fait que passer, ni celle d'une partie pas arrivee ; ce qui etait
  /// garde reste.
  void _retenirPlace() {
    _retenir?.cancel();
    if (!_peutGarder) return;
    _retenir = Timer(AppDelais.pageLue, () {
      if (!mounted || _voulu != null) return;
      final PlaceLivre? place = _placeIci;
      // La page n'est pas encore a l'ecran : elle n'est pas lue.
      if (place == null) return _retenirPlace();
      _carnet.noter(
        PlaceLecture(
          ressource: _livre.ressourceId,
          le: DateTime.now(),
          endroit: place.garde,
        ),
        lecteur: _avec?.id,
      );
    });
  }

  void _choisir(ReglageLivre reglage) => unawaited(_regler(reglage));

  /// Ouvre ou ferme le choix du mode. Les autres tailles de la partie ouverte se
  /// lisent d'avance : la page change des l'appui.
  void _basculerChoix() {
    setState(() => _choixOuvert = !_choixOuvert);
    if (!_choixOuvert) return;
    for (final AgeLivre age in AgeLivre.values) {
      ref.read(
        livreLuProvider(
          _reglage!.avec(age: age).fichier(_livre, _volet.partie),
        ),
      );
    }
  }

  /// Le fichier [nom], tout de suite quand il est lu ; `null` s'il n'arrive pas.
  /// Un fichier qui n'etait pas arrive se redemande.
  FutureOr<LivreLu?> _lire(String nom) {
    if (ref.read(livreLuProvider(nom)) case AsyncValue<LivreLu>(
      hasError: true,
      isLoading: false,
    )) {
      ref.invalidate(livreLuProvider(nom));
    }
    final LivreLu? lu = ref.read(livreLuProvider(nom)).value;
    if (lu != null) return lu;
    return ref
        .read(livreLuProvider(nom).future)
        .then<LivreLu?>((LivreLu x) => x, onError: (Object _) => null);
  }

  /// Un choix de la personne : il vaut la prochaine fois aussi. La page montree
  /// reste jusqu'a ce que la nouvelle soit lue : rien ne clignote. De deux choix
  /// rapproches, le dernier reste. Si elle change de partie en attendant, c'est
  /// celle ou elle est qui compte.
  Future<void> _regler(ReglageLivre reglage) async {
    setState(() {
      _demande = reglage;
      _choisi = true;
    });
    _carnet.choisirMode(reglage.garde, lecteur: _avec?.id);
    LivreLu? lu;
    PartieLivre? partie;
    while (partie != _volet.partie) {
      partie = _volet.partie;
      // La page d'ou l'on vient dit l'endroit ; la nouvelle, son numero.
      for (final String nom in <String>[
        if (!_endroitConnu) _volet.fichier,
        reglage.fichier(_livre, partie),
      ]) {
        final FutureOr<LivreLu?> lecture = _lire(nom);
        lu = lecture is Future<LivreLu?> ? await lecture : lecture;
        if (!mounted || _demande != reglage) return;
      }
    }
    _montrer(reglage, lu);
  }

  /// Montre [reglage] au meme endroit. Un livre dessine a les memes pages a tout
  /// age ; ailleurs, on garde la ligne, pas le numero de la page. Une partie qui
  /// n'est pas arrivee ([lu] est `null`) le dit, et garde l'endroit a retrouver.
  void _montrer(ReglageLivre reglage, LivreLu? lu) {
    final PartieLivre partie = _volet.partie;
    final bool autresPages = reglage.age != _reglage!.age && !_livre.dessine;
    final ({PartieLivre partie, LieuLivre lieu})? ici = _endroit;
    final bool connu = _endroitConnu;
    setState(() {
      _demande = null;
      _reglage = reglage;
      if (!autresPages) return;
      final int premier = _plan.volets
          .firstWhere((VoletLivre v) => v.partie == partie)
          .etat
          .premier;
      _page = premier;
      _voulu = lu == null ? ici : null;
      _ancre = ici;
      if (ici == null || lu == null) return;
      _page = premier + lu.pageDe(ici.lieu, reglage.version(_livre)) - 1;
    });
    if (autresPages || _voulu != null) _feuilleter();
    if (connu) _retenirPlace();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<bool>>(accesLivreClasseProvider(_livre), (
      AsyncValue<bool>? _,
      AsyncValue<bool> reponse,
    ) {
      final bool? ouvert = reponse.value;
      if (ouvert == null || reponse.isLoading) return;
      _dejaOuvert = ouvert;
      unawaited(
        ref
            .read(memoireLivresClasseProvider)
            .garderOuvert(_livre, ouvert: ouvert),
      );
    });
    final AsyncValue<bool> acces = ref.watch(accesLivreClasseProvider(_livre));
    final ReglageLivre? reglage = _reglage;
    final bool refuse = acces.value == false;
    final bool panne = acces.hasError && !acces.isLoading && !_dejaOuvert;
    final bool ouvert = acces.value ?? _dejaOuvert;
    final bool telephone =
        !AppGabarit.de(context).estLarge || _telephoneCouche(context);

    return PageImmersive(
      registre: RegistreImmersif.lecture,
      surface: AppPalette.of(context).surfaceCanvas,
      entete: _Entete(
        key: LecteurLivrePage.enteteKey,
        livre: _livre,
        reglage: ouvert && !refuse ? reglage : null,
        demande: _demande,
        page: _page,
        avec: _avec?.prenom,
        onRetour: widget.onRetour,
        choixOuvert: _choixOuvert,
        onReglages: _basculerChoix,
        onAllerA: () => unawaited(
          FeuilleAllerALivre.ouvrir(
            context,
            livre: _livre,
            reglage: _reglage!,
            pageEnCours: _page,
            onChoisir: _sauterA,
            avantLeSaut: _avantLeSaut?.lieu,
            onRevenir: _revenir,
            onADire:
                aUneFeuilleADire(_livre) &&
                    ref.read(feuilleEnseignantPermiseProvider)
                ? () => unawaited(
                    FeuilleADire.ouvrir(
                      context,
                      livre: _livre,
                      reglage: _reglage!,
                      numero: _page,
                    ),
                  )
                : null,
          ),
        ),
      ),
      child: refuse
          ? _Etat(
              message: t.tc.bibliotheque.introuvable.message,
              invitation: t.tc.bibliotheque.introuvable.invitation,
            )
          : panne
          ? _Etat(
              message: t.tc.bibliotheque.indisponible.message,
              invitation: t.tc.bibliotheque.indisponible.invitation,
              libelleAction: t.tc.bibliotheque.indisponible.action,
              onAction: () => ref.invalidate(accesLivreClasseProvider(_livre)),
            )
          : reglage == null || !ouvert
          ? const _Attente()
          : _ChoixPuisPages(
              choix: _choixOuvert
                  ? BandeDuMode(
                      key: LecteurLivrePage.modeKey,
                      livre: _livre,
                      reglage: _demande ?? reglage,
                      onChange: _choisir,
                    )
                  : _livre.dessine && !_choisi
                  ? Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AppPage.largeurEtatVide,
                        ),
                        child: Padding(
                          padding: EdgeInsetsDirectional.only(
                            start: AppGabarit.de(context).gouttiere,
                            end: AppGabarit.de(context).gouttiere,
                            bottom: AppSpacing.md,
                          ),
                          child: ChoixDessins(
                            key: LecteurLivrePage.choixDessinsKey,
                            reglage: reglage,
                            onChange: _choisir,
                            aChoisir: true,
                          ),
                        ),
                      ),
                    )
                  : null,
              pages: _voulu != null
                  ? _Cherchee(fichier: _volet.fichier)
                  : telephone
                  ? _Feuilletage(
                      livre: _livre,
                      reglage: reglage,
                      controleur: _feuillets!,
                      page: _page,
                      onGlisse: _glisse,
                      onAller: _allerA,
                    )
                  : _PagesEncadrees(
                      livre: _livre,
                      reglage: reglage,
                      page: _page,
                      onAller: _allerA,
                    ),
            ),
    );
  }
}

/// Un telephone couche : bas, et plus large que haut.
bool _telephoneCouche(BuildContext context) =>
    PageImmersive.telephonePaysage(context);

/// Le choix ouvert, puis les pages, qui prennent la place qui reste.
///
/// Quand elle ne suffit plus (petit telephone, tres grand texte), les pages
/// gardent de quoi se voir et l'ensemble defile : le choix ne reste pas colle
/// au-dessus d'une page ecrasee. Ferme, rien ne defile, rien ne bouge.
class _ChoixPuisPages extends StatelessWidget {
  const _ChoixPuisPages({required this.choix, required this.pages});

  /// `null` : les pages seules.
  final Widget? choix;
  final Widget pages;

  /// La hauteur des pages, au moins, sous un choix ouvert : la page et ses
  /// fleches ; sur un telephone couche, ou la page defile deja, un peu d'elle.
  static const double _debout = AppSpacing.respiration * 5;
  static const double _couche = AppSpacing.respiration * 2;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    primary: false,
    slivers: <Widget>[
      SliverToBoxAdapter(child: choix),
      SliverFillRemaining(
        hasScrollBody: false,
        child: SizedBox(
          height: choix == null
              ? 0
              : _telephoneCouche(context)
              ? _couche
              : _debout,
          child: pages,
        ),
      ),
    ],
  );
}

/// L'en-tete : le retour, le titre et l'endroit, le mode, « Aller a ».
class _Entete extends ConsumerWidget {
  const _Entete({
    required this.livre,
    required this.reglage,
    required this.demande,
    required this.page,
    required this.choixOuvert,
    required this.onReglages,
    required this.onAllerA,
    this.avec,
    this.onRetour,
    super.key,
  });

  final LivreClasse livre;

  /// Le prenom de l'enfant avec qui un parent lit, ou `null`.
  final String? avec;

  /// `null` tant que le livre n'est pas ouvert : ni lieu, ni commandes.
  final ReglageLivre? reglage;

  /// Le mode choisi, tant que sa page n'est pas lue : l'en-tete le dit deja.
  final ReglageLivre? demande;
  final int page;
  final bool choixOuvert;
  final VoidCallback? onRetour;
  final VoidCallback onReglages;
  final VoidCallback onAllerA;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final ReglageLivre? r = reglage;
    final VoletLivre? volet = r?.plan(livre).voletDe(page);
    final LivreLu? lu = volet == null
        ? null
        : ref.watch(livreLuProvider(volet.fichier)).value;
    final String version = r?.version(livre) ?? '';
    final String lieu = lu == null
        ? ''
        : lieuDeLaPage(
            ref,
            volet!.partie,
            lu,
            version,
            lu.page(version, page - volet.etat.premier + 1),
          );
    final String sousTitre = <String>[
      if (avec case final String prenom) t.eleve.accueil.avec(prenom: prenom),
      if (lieu.isNotEmpty) lieu,
    ].join(' · ');
    return Row(
      children: <Widget>[
        if (onRetour != null) ...<Widget>[
          DisqueRetour(key: LecteurLivrePage.retourKey, onPress: onRetour!),
          Ecart.hSm,
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // Deux lignes au plus, aucun mot coupe : l'en-tete reste au-dessus
              // de la page, il ne lui prend pas l'ecran en tres grand texte.
              Semantics(
                header: true,
                child: TexteSansCoupure(
                  titreLivreClasse(livre),
                  maxLignes: 2,
                  style: palette.inkStrong.applyTo(
                    textes.titleMedium ?? const TextStyle(),
                  ),
                ),
              ),
              if (sousTitre.isNotEmpty)
                TexteSansCoupure(
                  sousTitre,
                  maxLignes: 2,
                  style: palette.inkMuted.applyTo(
                    AppTypography.tabulaire(
                      textes.bodySmall ?? const TextStyle(),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (r != null) ...<Widget>[
          Ecart.hSm,
          BoutonDuMode(
            key: LecteurLivrePage.reglagesKey,
            livre: livre,
            reglage: demande ?? r,
            ouvert: choixOuvert,
            onPress: onReglages,
          ),
          Ecart.hSm,
          BoutonIcone(
            key: LecteurLivrePage.allerAKey,
            icone: AppIcons.liste,
            libelle: t.tc.coran.navigation.titre,
            onPress: onAllerA,
          ),
        ],
      ],
    );
  }
}

/// Une page, posee comme une feuille : un filet, un petit arrondi.
class _Feuille extends StatelessWidget {
  const _Feuille({required this.child});

  /// La page [numero] de [livre].
  _Feuille.page({
    required LivreClasse livre,
    required ReglageLivre reglage,
    required int numero,
  }) : child = PageLivreClasse(livre: livre, reglage: reglage, numero: numero);

  final Widget child;

  /// Largeur sur hauteur, la meme pour tous les livres.
  static const double rapport = 1000 / 1700;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Center(
      child: AspectRatio(
        aspectRatio: rapport,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border.fromBorderSide(palette.contourCarte.asBorderSide()),
            borderRadius: AppRadius.arrondiXs,
          ),
          child: ClipRRect(borderRadius: AppRadius.arrondiXs, child: child),
        ),
      ),
    );
  }
}

/// Sur une tablette, on tourne aussi au doigt : l'ouverture (une page, ou deux)
/// suit le doigt, et la suivante arrive de la gauche.
class _OuverturesAuDoigt extends StatefulWidget {
  const _OuverturesAuDoigt({
    required this.debuts,
    required this.debut,
    required this.ouverture,
    required this.onAller,
    super.key,
  });

  /// La premiere page de chaque ouverture, dans l'ordre du livre.
  final List<int> debuts;

  /// Celle de l'ouverture montree.
  final int debut;
  final Widget Function(int debut) ouverture;
  final ValueChanged<int> onAller;

  @override
  State<_OuverturesAuDoigt> createState() => _OuverturesAuDoigtEtat();
}

class _OuverturesAuDoigtEtat extends State<_OuverturesAuDoigt> {
  late final PageController _feuillets;

  /// L'ouverture ou le feuilletage est, ou va.
  late int _but;

  /// Le tour qu'une fleche a lance ; `null` une fois fini.
  Future<void>? _tour;

  /// La largeur d'une ouverture a l'ecran.
  double? _largeur;

  /// Vrai pendant que [_rejoindre] prend la main : le tour qu'il interrompt
  /// finit alors, et cette fin n'est pas un geste du doigt.
  bool _prendLaMain = false;

  int get _rang => widget.debuts.indexOf(widget.debut);

  @override
  void initState() {
    super.initState();
    _but = _rang;
    _feuillets = PageController(initialPage: _but);
  }

  @override
  void didUpdateWidget(_OuverturesAuDoigt ancien) {
    super.didUpdateWidget(ancien);
    // Une fleche, une touche, « Aller a » : le feuilletage suit.
    if (widget.debut != ancien.debut) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) => _suivre());
    }
  }

  @override
  void dispose() {
    _feuillets.dispose();
    super.dispose();
  }

  /// Rejoint le numero demande, meme au milieu d'un tour : deux touchers
  /// rapproches tournent deux pages.
  void _suivre() {
    if (!mounted || !_feuillets.hasClients || _but == _rang) return;
    _but = _rang;
    final Duration duree = AppMouvement.duree(context, AppMouvement.navigation);
    _rejoindre((_but - _feuillets.page!).abs() > 1 ? Duration.zero : duree);
  }

  /// Va a l'ouverture [_but], en [duree].
  void _rejoindre(Duration duree) {
    _prendLaMain = true;
    if (duree == Duration.zero) {
      _feuillets.jumpToPage(_but);
    } else {
      final Future<void> tour = _tour = _feuillets.animateToPage(
        _but,
        duration: duree,
        curve: AppMouvement.entree,
      );
      unawaited(
        tour.whenComplete(() {
          if (_tour == tour) _tour = null;
        }),
      );
    }
    _prendLaMain = false;
  }

  /// La tablette pivote ou la fenetre change pendant un tour : il visait un
  /// endroit de l'ancienne largeur. L'ouverture demandee se montre tout de
  /// suite.
  bool _mesurer(ScrollMetricsNotification n) {
    final double largeur = n.metrics.viewportDimension;
    if (largeur == _largeur) return false;
    _largeur = largeur;
    if (_tour != null) _rejoindre(Duration.zero);
    return false;
  }

  /// Le doigt a change d'ouverture : le numero et les fleches le disent.
  void _dire(int rang) {
    if (_prendLaMain || rang == _rang) return;
    _but = rang;
    widget.onAller(widget.debuts[rang]);
  }

  @override
  Widget build(BuildContext context) {
    final TextDirection sens = Directionality.of(context);
    return AppDefilement.feuilletage(
      context,
      // Un doigt pose pendant le tour d'une fleche peut le ramener en arriere.
      child: NotificationListener<ScrollEndNotification>(
        onNotification: (ScrollEndNotification _) {
          _dire(_feuillets.page!.round());
          return false;
        },
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: _mesurer,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: PageView.builder(
              controller: _feuillets,
              allowImplicitScrolling: true,
              itemCount: widget.debuts.length,
              onPageChanged: _dire,
              itemBuilder: (BuildContext context, int rang) => Directionality(
                textDirection: sens,
                child: widget.ouverture(widget.debuts[rang]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sur un telephone : on glisse, ou l'on touche une fleche. La page suivante
/// arrive de la gauche, comme dans un livre arabe.
class _Feuilletage extends StatelessWidget {
  const _Feuilletage({
    required this.livre,
    required this.reglage,
    required this.controleur,
    required this.page,
    required this.onGlisse,
    required this.onAller,
  });

  final LivreClasse livre;
  final ReglageLivre reglage;
  final PageController controleur;
  final int page;
  final ValueChanged<int> onGlisse;
  final ValueChanged<int> onAller;

  @override
  Widget build(BuildContext context) {
    final TextDirection sens = Directionality.of(context);
    final PlanLivre plan = reglage.plan(livre);
    final int? apres = plan.apres(page);
    final int? avant = plan.avant(page);
    final VoidCallback? suivante = apres == null ? null : () => onAller(apres);
    final VoidCallback? precedente = avant == null
        ? null
        : () => onAller(avant);
    final bool couche = _telephoneCouche(context);
    final double gouttiere = AppGabarit.de(context).gouttiere;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: Semantics(
            customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
              CustomSemanticsAction(label: t.eleve.coran.pageSuivante):
                  ?suivante,
              CustomSemanticsAction(label: t.eleve.coran.pagePrecedente):
                  ?precedente,
            },
            child: AppDefilement.feuilletage(
              context,
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: PageView.builder(
                  // Un livre dessine a les memes pages a tout age : le
                  // feuilletage ne repart pas a sa premiere page.
                  key: ValueKey<String>(
                    'feuillets-${livre.dessine ? livre.name : reglage.age.name}',
                  ),
                  controller: controleur,
                  allowImplicitScrolling: true,
                  itemCount: plan.pages,
                  onPageChanged: onGlisse,
                  itemBuilder: (BuildContext context, int rang) {
                    final Widget feuille = Directionality(
                      textDirection: sens,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: couche ? gouttiere : AppSpacing.xs,
                        ),
                        child: _Feuille.page(
                          livre: livre,
                          reglage: reglage,
                          numero: plan.numero(rang),
                        ),
                      ),
                    );
                    // Telephone couche : la page prend la largeur, et defile.
                    return couche
                        ? SingleChildScrollView(child: feuille)
                        : feuille;
                  },
                ),
              ),
            ),
          ),
        ),
        if (!couche)
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: gouttiere,
              vertical: AppSpacing.xs,
            ),
            // Un livre arabe : « suivant » est a gauche, en toute langue.
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: BarrePrecedentSuivant(
                position: t.commun.formats.pageSur(
                  page: page,
                  total: plan.dernier,
                ),
                libellePrecedent: t.eleve.coran.pagePrecedente,
                libelleSuivant: t.eleve.coran.pageSuivante,
                onPrecedent: precedente,
                onSuivant: suivante,
              ),
            ),
          ),
      ],
    );
  }
}

/// Sur une tablette ou un ordinateur : une fleche de chaque cote, les touches
/// gauche et droite, le doigt sur une tablette, et deux pages quand elles
/// tiennent (la page impaire a droite).
class _PagesEncadrees extends StatelessWidget {
  const _PagesEncadrees({
    required this.livre,
    required this.reglage,
    required this.page,
    required this.onAller,
  });

  final LivreClasse livre;
  final ReglageLivre reglage;
  final int page;
  final ValueChanged<int> onAller;

  /// L'ouverture qui montre [numero]. A [deux] pages, l'impaire est a droite ;
  /// au bord d'une partie, l'autre moitie peut manquer.
  static ({int debut, int fin}) _bornes(
    PlanLivre plan,
    int numero, {
    required bool deux,
  }) {
    if (!deux) return (debut: numero, fin: numero);
    final int impaire = numero.isOdd ? numero : numero - 1;
    return (
      debut: plan.contient(impaire) ? impaire : impaire + 1,
      fin: plan.contient(impaire + 1) ? impaire + 1 : impaire,
    );
  }

  /// La premiere page de chaque ouverture, dans l'ordre du livre.
  static List<int> _debuts(PlanLivre plan, {required bool deux}) {
    final List<int> debuts = <int>[];
    for (
      int? n = plan.premier;
      n != null;
      n = plan.apres(_bornes(plan, n, deux: deux).fin)
    ) {
      debuts.add(n);
    }
    return debuts;
  }

  Widget _moitie(int numero) =>
      _Feuille.page(livre: livre, reglage: reglage, numero: numero);

  Widget _ouverture(PlanLivre plan, int numero, {required bool deux}) {
    final (:int debut, :int fin) = _bornes(plan, numero, deux: deux);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        textDirection: TextDirection.rtl,
        children: <Widget>[
          Expanded(
            child: deux && debut.isEven
                ? const SizedBox.shrink()
                : _moitie(debut),
          ),
          if (deux) ...<Widget>[
            const SizedBox(width: LecteurLivrePage.entrePages),
            Expanded(child: fin.isOdd ? const SizedBox.shrink() : _moitie(fin)),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final PlanLivre plan = reglage.plan(livre);
    final double cible = AppMetriques.of(context).cibleTactile;
    final AppPalette palette = AppPalette.of(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        const double pied = AppSpacing.xxxl;
        final double hauteur = c.maxHeight - pied;
        final double largeur = hauteur * _Feuille.rapport;
        final double place = c.maxWidth - 2 * (cible + AppSpacing.lg);
        final bool deux =
            plan.pages > 1 &&
            place >= 2 * largeur + LecteurLivrePage.entrePages;
        final (:int debut, :int fin) = _bornes(plan, page, deux: deux);
        final int? avant = plan.avant(debut);
        final int? apres = plan.apres(fin);
        final double bloc = deux
            ? 2 * largeur + LecteurLivrePage.entrePages
            : largeur > place
            ? place
            : largeur;
        return Column(
          children: <Widget>[
            Expanded(
              child: Center(
                child: SizedBox(
                  width: bloc + 2 * (cible + AppSpacing.lg),
                  child: PageAvecFlechesMushaf(
                    libellePrecedente: t.eleve.coran.pagePrecedente,
                    libelleSuivante: t.eleve.coran.pageSuivante,
                    onPrecedente: avant == null ? null : () => onAller(avant),
                    onSuivante: apres == null ? null : () => onAller(apres),
                    child: AnimatedSwitcher(
                      duration: AppMouvement.duree(
                        context,
                        AppMouvement.apparition,
                      ),
                      child: AppDefilement.tactile
                          ? _OuverturesAuDoigt(
                              key: ValueKey<String>('${reglage.garde}-$deux'),
                              debuts: _debuts(plan, deux: deux),
                              debut: debut,
                              ouverture: (int n) =>
                                  _ouverture(plan, n, deux: deux),
                              onAller: onAller,
                            )
                          : KeyedSubtree(
                              key: ValueKey<String>(
                                '${reglage.garde}-$debut-$deux',
                              ),
                              child: _ouverture(plan, debut, deux: deux),
                            ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: pied,
              child: Center(
                child: Text(
                  fin == debut
                      ? t.commun.formats.pageSur(
                          page: debut,
                          total: plan.dernier,
                        )
                      : t.livresClasse.pagesSur(
                          debut: debut,
                          fin: fin,
                          total: plan.dernier,
                        ),
                  style: palette.inkMuted.applyTo(
                    AppTypography.tabulaire(
                      Theme.of(context).textTheme.bodySmall ??
                          const TextStyle(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// L'endroit ou l'on lisait se cherche : la feuille attend sa partie, ou dit
/// qu'elle n'est pas arrivee. Ni fleche ni numero : on ne sait pas encore ou l'on
/// est.
class _Cherchee extends ConsumerWidget {
  const _Cherchee({required this.fichier});

  final String fichier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<LivreLu> lecture = ref.watch(livreLuProvider(fichier));
    return lecture.hasError && !lecture.isLoading
        ? _Feuille(child: PagePasArrivee(fichier: fichier))
        : const _Attente();
  }
}

/// Le livre arrive : une feuille, a sa place.
class _Attente extends StatelessWidget {
  const _Attente();

  @override
  Widget build(BuildContext context) => Center(
    child: AspectRatio(
      aspectRatio: _Feuille.rapport,
      child: DecoratedBox(
        key: PageLivreClasse.chargementKey,
        decoration: AppPalette.of(context).surfaceRaised
            .decoration(borderRadius: AppRadius.arrondiXs),
        child: Center(
          child: Semantics(
            label: t.eleve.coran.chargement,
            child: const SizedBox.square(
              dimension: AppSpacing.xxxl,
              child: CircularProgressIndicator(),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Pas ouvert, ou pas joignable : la phrase, et quoi faire.
class _Etat extends StatelessWidget {
  const _Etat({
    required this.message,
    required this.invitation,
    this.libelleAction,
    this.onAction,
  });

  final String message;
  final String invitation;
  final String? libelleAction;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: EdgeInsets.all(AppGabarit.de(context).gouttiere),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppPage.largeurEtatVide),
        child: EmptyState(
          message: message,
          invitation: invitation,
          icone: onAction == null ? AppIcons.verrou : AppIcons.attente,
          libelleAction: libelleAction,
          onAction: onAction,
          registre: onAction == null
              ? RegistreVide.subi
              : RegistreVide.actionnable,
        ),
      ),
    ),
  );
}
