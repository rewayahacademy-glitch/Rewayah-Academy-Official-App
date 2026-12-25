import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/age_eleve.dart';
import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/lignes_page.dart';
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
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/barre_precedent_suivant.dart';
import '../../core/widgets/bouton_icone.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/entete_page.dart' show DisqueRetour;
import '../../core/widgets/page_immersive.dart';
import '../tc_mushaf/fleches_page_mushaf.dart';
import 'acces_livres_classe.dart';
import 'endroit_du_lecteur.dart';
import 'feuille_a_dire.dart';
import 'feuilles_livre_classe.dart';
import 'libelles_livre_classe.dart';
import 'memoire_livres_classe.dart';
import 'mode_du_livre.dart';
import 'page_livre_classe.dart';
import 'regard_page.dart';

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
/// On touche une ligne pour la suivre des yeux ; « Reciter » cache les mots, et
/// un appui montre un verset ou une parole ([RegardPage]). Rien ne s'en garde.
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

  /// La cle de « Reciter », puis « Montrer ».
  static const Key reciterKey = ValueKey<String>('livre-classe-reciter');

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
  /// Ou l'on en est dans le livre ; `null` tant que l'appareil n'a pas dit ce
  /// qu'il a retenu.
  EndroitDuLecteur? _ici;

  /// Vrai une fois le livre ouvert a la personne : ses pages se demandent.
  bool _ouvert = false;

  /// Vrai quand le choix du mode est ouvert sous l'en-tete.
  bool _choixOuvert = false;

  /// Vrai quand on sait qui montrer : la personne l'a choisi, ou son profil le
  /// dit.
  bool _choisi = true;
  bool _dejaOuvert = false;

  /// L'enfant avec qui un parent lit, ou `null` : on lit pour soi.
  LectureDe? _avec;

  /// Une ligne a la fois, les mots caches, ou les pages telles quelles.
  RegardPage _regard = const RegardPage();

  /// L'endroit quitte par « Aller a », et ses mots : on y revient d'un geste.
  ({PlaceLivre place, String lieu})? _avantLeSaut;

  late final ControleurCarnet _carnet = ref.read(
    carnetLectureProvider.notifier,
  );
  late final AppLifecycleListener _cycle;

  /// Les fichiers regardes jusqu'ici, tous suivis ([_fichier]).
  final Map<String, ProviderSubscription<AsyncValue<LivreLu>>> _fichiers =
      <String, ProviderSubscription<AsyncValue<LivreLu>>>{};

  /// Vrai quand la page ou l'on est n'est pas encore gardee.
  bool _aGarder = false;
  Timer? _retenir;

  LivreClasse get _livre => widget.livre;

  @override
  void initState() {
    super.initState();
    // L'application passe derriere : la place part sans attendre.
    _cycle = AppLifecycleListener(
      onHide: () {
        if (_aGarder) _garder();
        _carnet.envoyer();
      },
    );
    unawaited(_seSouvenir());
  }

  @override
  void dispose() {
    _cycle.dispose();
    _retenir?.cancel();
    // La page qu'on vient de tourner est celle ou l'on s'arrete.
    _carnet.fermer(_aGarder ? _placeLue : null, lecteur: _avec?.id);
    for (final ProviderSubscription<AsyncValue<LivreLu>> f
        in _fichiers.values) {
      f.close();
    }
    super.dispose();
  }

  /// Un fichier du livre. Des qu'on l'a regarde, on le suit : en arrivant, ou en
  /// manquant, il fait avancer. Aucune attente ne garde une reponse d'avant. En
  /// partant, on n'en regarde plus de nouveau.
  AsyncValue<LivreLu> _fichier(String nom) => context.mounted
      ? (_fichiers[nom] ??= ref.listenManual<AsyncValue<LivreLu>>(
          livreLuProvider(nom),
          (AsyncValue<LivreLu>? _, AsyncValue<LivreLu> _) => _avancer(),
        )).read()
      : _fichiers[nom]?.read() ?? const AsyncLoading<LivreLu>();

  void _redemander(String nom) => ref.invalidate(livreLuProvider(nom));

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
      _choisi = garde != null || lecture.femme != null;
      _dejaOuvert = ouvert;
      _ici = EndroitDuLecteur(
        livre: _livre,
        reglage: reglage,
        fichier: _fichier,
        redemander: _redemander,
        place: place,
        sur: carnet.sur,
      );
      // Ouvrir un livre le dit lu aujourd'hui, avec ses pages d'aujourd'hui.
      _aGarder = true;
    });
    _ouvrir(ref.read(accesLivreClasseProvider(_livre)).value);
  }

  /// Le livre s'ouvre, une fois que le serveur a dit oui, ou qu'il l'avait dit
  /// ici : pas avant, un livre refuse ne se telecharge pas. Un fichier qui
  /// n'etait pas arrive se redemande.
  void _ouvrir(bool? acces) {
    final EndroitDuLecteur? ici = _ici;
    if (_ouvert || ici == null || !(acces ?? _dejaOuvert)) return;
    _changer(() {
      _ouvert = true;
      ici.choisir(ici.reglage);
    });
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

  /// Un fichier du livre est arrive, ou manque.
  void _avancer() {
    if (mounted) _changer(_ici!.avancer);
  }

  /// Applique [geste]. Une page montree dans une autre taille se garde aussi.
  void _changer(VoidCallback geste) {
    final EndroitDuLecteur ici = _ici!;
    final ReglageLivre avant = ici.reglage;
    setState(() {
      geste();
      if (ici.reglage != avant) _regard = _regard.tourner();
    });
    if (_aGarder || ici.reglage != avant) _retenirPlace();
  }

  /// La personne va a la page [page], comptee dans [dans] : on lit de nouveau,
  /// le choix du mode se referme. Faux quand elle y est deja.
  bool _allerA(int page, ReglageLivre dans) {
    if (!_ici!.aller(page, dans: dans)) return false;
    setState(() {
      _choixOuvert = false;
      _regard = _regard.tourner();
    });
    _retenirPlace();
    return true;
  }

  /// Une page choisie dans la table : celle d'ou l'on part reste a un geste.
  void _sauterA(int page, ReglageLivre dans) {
    final ({PlaceLivre place, String lieu})? avant = _iciEnMots;
    if (_allerA(page, dans)) _avantLeSaut = avant;
  }

  /// Revient a l'endroit quitte par « Aller a ».
  void _revenir() {
    final PlaceLivre? place = _avantLeSaut?.place;
    if (place == null) return;
    setState(() {
      _avantLeSaut = _iciEnMots;
      _choixOuvert = false;
      _regard = _regard.tourner();
      _ici!.reprendre(place);
    });
    _retenirPlace();
  }

  /// La page montree, et ou elle est, en mots ; `null` tant qu'elle n'est pas
  /// lue.
  ({PlaceLivre place, String lieu})? get _iciEnMots {
    final EndroitDuLecteur ici = _ici!;
    final PlaceLivre? place = ici.place;
    if (place == null) return null;
    final LivreLu lu = _fichier(ici.volet.fichier).value!;
    final String version = ici.reglage.version(_livre);
    return (
      place: place,
      lieu: lieuDeLaPage(
        ref,
        place.partie,
        lu,
        version,
        lu.page(version, place.page - ici.volet.etat.premier + 1),
      ),
    );
  }

  /// Garde la page restee sous les yeux ([AppDelais.pageLue]), ou celle ou l'on
  /// quitte le livre : pas celles qu'on ne fait que passer. Une page pas encore
  /// lue se gardera en arrivant ; d'ici la, ce qui etait garde reste.
  void _retenirPlace() {
    _aGarder = true;
    _retenir?.cancel();
    _retenir = Timer(AppDelais.pageLue, _garder);
  }

  void _garder() {
    _retenir?.cancel();
    final PlaceLecture? place = _placeLue;
    if (place == null) return;
    _aGarder = false;
    _carnet.noter(place, lecteur: _avec?.id);
  }

  /// La page sous les yeux, a garder ; `null` tant qu'elle n'est pas lue.
  PlaceLecture? get _placeLue => switch (_ici?.place) {
    final PlaceLivre place => PlaceLecture(
      ressource: _livre.ressourceId,
      le: DateTime.now(),
      endroit: place.garde,
    ),
    null => null,
  };

  /// Un choix de la personne : il vaut la prochaine fois aussi. La page montree
  /// reste jusqu'a ce que la nouvelle soit lue : rien ne clignote.
  void _choisir(ReglageLivre reglage) {
    // La page qu'on lisait se garde avant d'en changer.
    if (_aGarder) _garder();
    _carnet.choisirMode(reglage.garde, lecteur: _avec?.id);
    _changer(() {
      _choisi = true;
      _ici!.choisir(reglage);
    });
  }

  /// Ouvre ou ferme le choix du mode. Les autres tailles de la partie ouverte se
  /// lisent d'avance : la page change des l'appui.
  void _basculerChoix() {
    setState(() => _choixOuvert = !_choixOuvert);
    if (!_choixOuvert) return;
    final EndroitDuLecteur ici = _ici!;
    for (final AgeLivre age in AgeLivre.values) {
      _fichier(ici.reglage.avec(age: age).fichier(_livre, ici.partie));
    }
  }

  void _regarder(RegardPage Function(RegardPage avant) geste) =>
      setState(() => _regard = geste(_regard));

  /// Ce que la page [numero] donne a lire ; `null` tant qu'elle n'est pas lue.
  PageALire? _aLire(int numero) {
    final EndroitDuLecteur ici = _ici!;
    final VoletLivre volet = ici.plan.voletDe(numero);
    final LivreLu? lu = _fichier(volet.fichier).value;
    if (lu == null) return null;
    final String version = ici.reglage.version(_livre);
    return PageALire.de(
      _livre,
      lu,
      version,
      lu.page(version, numero - volet.etat.premier + 1),
    );
  }

  /// « Reciter », ou « Montrer » ; `null` quand rien ne se recite dans [pages],
  /// celles qu'on a sous les yeux.
  Widget? _reciter(List<int> pages) =>
      _regard.recite ||
          pages.any((int n) => _aLire(n)?.passages.isNotEmpty ?? false)
      ? _Reciter(
          recite: _regard.recite,
          onPress: () => _regarder((RegardPage r) => r.basculer()),
        )
      : null;

  /// Au clavier : la ligne, le verset ou la parole d'apres dans [pages], ou
  /// celle d'avant.
  void _suivante(List<int> pages, {bool enArriere = false}) => _regarder(
    (RegardPage r) => r.avancer(<RangDePage>[
      for (final int n in pages)
        if (_aLire(n) case final PageALire a)
          for (int i = 0; i < (r.recite ? a.passages : a.lignes).length; i++)
            (page: n, rang: i),
    ], enArriere: enArriere),
  );

  /// « Aller a » : la feuille peut rester ouverte pendant qu'une autre taille
  /// arrive ; elle dit la page dans la sienne.
  void _ouvrirAllerA() {
    final EndroitDuLecteur ici = _ici!;
    final ReglageLivre reglage = ici.reglage;
    final int? page = ici.page;
    unawaited(
      FeuilleAllerALivre.ouvrir(
        context,
        livre: _livre,
        reglage: reglage,
        pageEnCours: page,
        onChoisir: (int choisie) => _sauterA(choisie, reglage),
        avantLeSaut: _avantLeSaut?.lieu,
        onRevenir: _revenir,
        onADire:
            page != null &&
                aUneFeuilleADire(_livre) &&
                ref.read(feuilleEnseignantPermiseProvider)
            ? () => unawaited(
                FeuilleADire.ouvrir(
                  context,
                  livre: _livre,
                  reglage: reglage,
                  numero: page,
                ),
              )
            : null,
      ),
    );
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
      _ouvrir(ouvert);
    });
    final AsyncValue<bool> acces = ref.watch(accesLivreClasseProvider(_livre));
    final bool refuse = acces.value == false;
    final bool panne = acces.hasError && !acces.isLoading && !_dejaOuvert;
    final EndroitDuLecteur? ici = _ouvert && !refuse && !panne ? _ici : null;
    final int? page = ici?.page;
    final bool couche = _telephoneCouche(context);
    final bool telephone = !AppGabarit.de(context).estLarge || couche;

    return PageImmersive(
      registre: RegistreImmersif.lecture,
      surface: AppPalette.of(context).surfaceCanvas,
      entete: _Entete(
        key: LecteurLivrePage.enteteKey,
        livre: _livre,
        reglage: ici?.reglage,
        demande: ici?.demande,
        page: page,
        avec: _avec?.prenom,
        recite: _regard.recite,
        // Telephone couche : pas de barre en bas, l'action monte ici.
        action: couche && page != null ? _reciter(<int>[page]) : null,
        onRetour: widget.onRetour,
        choixOuvert: _choixOuvert,
        onReglages: _basculerChoix,
        onAllerA: _ouvrirAllerA,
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
          : ici == null
          ? const _Attente()
          : _ChoixPuisPages(
              enAttente: page == null,
              choix: _choixOuvert
                  ? BandeDuMode(
                      key: LecteurLivrePage.modeKey,
                      livre: _livre,
                      reglage: ici.demande ?? ici.reglage,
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
                            reglage: ici.reglage,
                            onChange: _choisir,
                            aChoisir: true,
                          ),
                        ),
                      ),
                    )
                  : null,
              pages: page == null
                  ? _Cherchee(
                      fichier: ici.volet.fichier,
                      onReessayer: () =>
                          _changer(() => ici.choisir(ici.reglage)),
                    )
                  : telephone
                  ? _Feuilletage(
                      // Un livre dessine a les memes pages a tout age : le
                      // feuilletage ne repart pas a sa premiere page.
                      key: ValueKey<String>(
                        'feuillets-'
                        '${_livre.dessine ? _livre.name : ici.reglage.age.name}',
                      ),
                      livre: _livre,
                      reglage: ici.reglage,
                      page: page,
                      onAller: _allerA,
                      regard: _regard,
                      onRegard: _regarder,
                      action: _reciter(<int>[page]),
                    )
                  : _PagesEncadrees(
                      livre: _livre,
                      reglage: ici.reglage,
                      page: page,
                      onAller: _allerA,
                      regard: _regard,
                      onRegard: _regarder,
                      onSuivante: _suivante,
                      action: _reciter,
                    ),
            ),
    );
  }
}

/// « Reciter » cache les mots ; « Montrer » les rend tous.
class _Reciter extends StatelessWidget {
  const _Reciter({required this.recite, required this.onPress});

  final bool recite;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) => ActionPrincipale(
    key: LecteurLivrePage.reciterKey,
    libelle: recite ? t.livresClasse.montrer : t.livresClasse.reciter,
    libelleSemantique: recite
        ? t.livresClasse.montrerDetail
        : t.livresClasse.reciterDetail,
    niveau: NiveauAction.secondaire,
    compacte: true,
    pilule: true,
    pleineLargeur: false,
    onPress: onPress,
  );
}

/// Un telephone couche : bas, et plus large que haut.
bool _telephoneCouche(BuildContext context) =>
    PageImmersive.telephonePaysage(context);

/// Le choix ouvert, puis les pages, qui prennent la place qui reste.
///
/// Quand elle ne suffit plus (petit telephone, tres grand texte), les pages
/// gardent de quoi se voir et l'ensemble defile : le choix ne reste pas colle
/// au-dessus d'une page ecrasee. **Un seul defilement** (directeur, 01/11/2026) :
/// sur un telephone couche, ou la page prend la largeur et defile, elle a toute
/// sa hauteur sous un choix, et c'est l'ensemble qui defile. Sans choix, rien ne
/// bouge.
class _ChoixPuisPages extends StatelessWidget {
  const _ChoixPuisPages({
    required this.choix,
    required this.pages,
    required this.enAttente,
  });

  /// `null` : les pages seules.
  final Widget? choix;
  final Widget pages;

  /// Vrai quand une attente, ou une phrase, tient la place de la page.
  final bool enAttente;

  /// La hauteur des pages, au moins, sous un choix ouvert : la page et ses
  /// fleches ; sur un telephone couche, une phrase et son bouton.
  static const double _debout = AppSpacing.respiration * 5;
  static const double _couche = AppSpacing.respiration * 2;

  @override
  Widget build(BuildContext context) {
    final bool couche = _telephoneCouche(context);
    final double marges = 2 * AppGabarit.de(context).gouttiere;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) => CustomScrollView(
        primary: false,
        slivers: <Widget>[
          SliverToBoxAdapter(child: choix),
          SliverFillRemaining(
            hasScrollBody: false,
            child: SizedBox(
              height: choix == null
                  ? 0
                  : !couche
                  ? _debout
                  : enAttente
                  ? _couche
                  : (c.maxWidth - marges) / _Feuille.rapport,
              child: pages,
            ),
          ),
        ],
      ),
    );
  }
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
    required this.recite,
    this.avec,
    this.action,
    this.onRetour,
    super.key,
  });

  final LivreClasse livre;

  /// Le prenom de l'enfant avec qui un parent lit, ou `null`.
  final String? avec;

  /// Vrai quand les mots sont caches : l'en-tete le dit, a la place du lieu.
  final bool recite;

  /// « Reciter », sur un telephone couche.
  final Widget? action;

  /// `null` tant que le livre n'est pas ouvert : ni lieu, ni commandes.
  final ReglageLivre? reglage;

  /// Le mode choisi, tant que sa page n'est pas lue : l'en-tete le dit deja.
  final ReglageLivre? demande;

  /// `null` tant qu'on ne sait pas laquelle.
  final int? page;
  final bool choixOuvert;
  final VoidCallback? onRetour;
  final VoidCallback onReglages;
  final VoidCallback onAllerA;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final ReglageLivre? r = reglage;
    final int? page = this.page;
    final VoletLivre? volet = page == null
        ? null
        : r?.plan(livre).voletDe(page);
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
            lu.page(version, page! - volet.etat.premier + 1),
          );
    final String sousTitre = <String>[
      if (avec case final String prenom) t.eleve.accueil.avec(prenom: prenom),
      if (recite)
        livre.dessine
            ? t.livresClasse.reciterParoles
            : t.livresClasse.reciterVersets
      else if (lieu.isNotEmpty)
        lieu,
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
        if (action case final Widget action) ...<Widget>[Ecart.hSm, action],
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
    required RegardPage regard,
    ChangerLeRegard? onRegard,
    int? voisine,
  }) : child = PageLivreClasse(
         livre: livre,
         reglage: reglage,
         numero: numero,
         voisine: voisine,
         regard: regard,
         onRegard: onRegard,
       );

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

/// Va a une page, comptee dans une taille.
typedef AllerAUnePage = void Function(int page, ReglageLivre dans);

/// Sur un telephone : on glisse, ou l'on touche une fleche. La page suivante
/// arrive de la gauche, comme dans un livre arabe.
class _Feuilletage extends StatefulWidget {
  const _Feuilletage({
    required this.livre,
    required this.reglage,
    required this.page,
    required this.onAller,
    required this.regard,
    required this.onRegard,
    required this.action,
    super.key,
  });

  final LivreClasse livre;
  final ReglageLivre reglage;
  final int page;
  final AllerAUnePage onAller;
  final RegardPage regard;
  final ChangerLeRegard onRegard;

  /// Le geste de la page, a cote de son numero, ou `null`.
  final Widget? action;

  @override
  State<_Feuilletage> createState() => _FeuilletageEtat();
}

class _FeuilletageEtat extends State<_Feuilletage> {
  late final PageController _feuillets = PageController(initialPage: _rang);

  int get _rang => widget.reglage.plan(widget.livre).rang(widget.page);

  @override
  void didUpdateWidget(_Feuilletage ancien) {
    super.didUpdateWidget(ancien);
    // Une fleche, « Aller a » : le feuilletage suit. Au doigt, il y est deja.
    if (widget.page != ancien.page) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) => _suivre());
    }
  }

  @override
  void dispose() {
    _feuillets.dispose();
    super.dispose();
  }

  void _suivre() {
    if (!mounted || !_feuillets.hasClients) return;
    if (_feuillets.page!.round() != _rang) _feuillets.jumpToPage(_rang);
  }

  @override
  Widget build(BuildContext context) {
    final TextDirection sens = Directionality.of(context);
    final _Feuilletage(
      :LivreClasse livre,
      :ReglageLivre reglage,
      :int page,
      :AllerAUnePage onAller,
    ) = widget;
    final PlanLivre plan = reglage.plan(livre);
    final int? apres = plan.apres(page);
    final int? avant = plan.avant(page);
    final VoidCallback? suivante = apres == null
        ? null
        : () => onAller(apres, reglage);
    final VoidCallback? precedente = avant == null
        ? null
        : () => onAller(avant, reglage);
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
                  controller: _feuillets,
                  allowImplicitScrolling: true,
                  itemCount: plan.pages,
                  onPageChanged: (int rang) =>
                      onAller(plan.numero(rang), reglage),
                  itemBuilder: (BuildContext context, int rang) {
                    final int numero = plan.numero(rang);
                    final Widget feuille = Directionality(
                      textDirection: sens,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: couche ? gouttiere : AppSpacing.xs,
                        ),
                        child: _Feuille.page(
                          livre: livre,
                          reglage: reglage,
                          numero: numero,
                          regard: widget.regard,
                          onRegard: numero == page ? widget.onRegard : null,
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
                action: widget.action,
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
    required this.regard,
    required this.onRegard,
    required this.onSuivante,
    required this.action,
  });

  final LivreClasse livre;
  final ReglageLivre reglage;
  final int page;
  final AllerAUnePage onAller;
  final RegardPage regard;
  final ChangerLeRegard onRegard;

  /// Les touches haut et bas : la ligne d'apres dans les pages ouvertes, ou
  /// celle d'avant.
  final void Function(List<int> pages, {bool enArriere}) onSuivante;

  /// Le geste des pages ouvertes, a cote de leurs numeros, ou `null`.
  final Widget? Function(List<int> pages) action;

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

  Widget _moitie(int numero, {required int? voisine, required bool ouverte}) =>
      _Feuille.page(
        livre: livre,
        reglage: reglage,
        numero: numero,
        voisine: voisine,
        regard: regard,
        onRegard: ouverte ? onRegard : null,
      );

  Widget _ouverture(PlanLivre plan, int numero, {required bool deux}) {
    final (:int debut, :int fin) = _bornes(plan, numero, deux: deux);
    final bool ouverte = page >= debut && page <= fin;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        textDirection: TextDirection.rtl,
        children: <Widget>[
          Expanded(
            child: deux && debut.isEven
                ? const SizedBox.shrink()
                : _moitie(
                    debut,
                    voisine: fin == debut ? null : fin,
                    ouverte: ouverte,
                  ),
          ),
          if (deux) ...<Widget>[
            const SizedBox(width: LecteurLivrePage.entrePages),
            Expanded(
              child: fin.isOdd
                  ? const SizedBox.shrink()
                  : _moitie(
                      fin,
                      voisine: fin == debut ? null : debut,
                      ouverte: ouverte,
                    ),
            ),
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
        // Le geste de la page y tient, qu'elle en ait un ou non : la page ne
        // change pas de taille en la tournant.
        const double pied = AppSpacing.titreEcran;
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
        final List<int> pages = <int>[debut, if (fin != debut) fin];
        return Column(
          children: <Widget>[
            Expanded(
              child: Center(
                child: SizedBox(
                  width: bloc + 2 * (cible + AppSpacing.lg),
                  child: CallbackShortcuts(
                    bindings: <ShortcutActivator, VoidCallback>{
                      const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                          onSuivante(pages),
                      const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                          onSuivante(pages, enArriere: true),
                    },
                    child: PageAvecFlechesMushaf(
                      libellePrecedente: t.eleve.coran.pagePrecedente,
                      libelleSuivante: t.eleve.coran.pageSuivante,
                      onPrecedente: avant == null
                          ? null
                          : () => onAller(avant, reglage),
                      onSuivante: apres == null
                          ? null
                          : () => onAller(apres, reglage),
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
                                onAller: (int n) => onAller(n, reglage),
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
            ),
            SizedBox(
              height: pied,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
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
                  if (action(pages) case final Widget action) ...<Widget>[
                    Ecart.hMd,
                    action,
                  ],
                ],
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
  const _Cherchee({required this.fichier, required this.onReessayer});

  final String fichier;

  /// Redemande aussi la page d'ou l'on vient, quand elle seule dit la ligne.
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<LivreLu> lecture = ref.watch(livreLuProvider(fichier));
    return lecture.hasError && !lecture.isLoading
        ? _Feuille(
            child: PagePasArrivee(fichier: fichier, onReessayer: onReessayer),
          )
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
