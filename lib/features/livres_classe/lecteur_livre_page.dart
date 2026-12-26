import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/age_eleve.dart';
import '../../core/accessibilite/effacement_barre_basse.dart'
    show SansBarreBasse;
import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/lettres_du_jeu.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/livres_classe_providers.dart';
import '../../core/livres_classe/place_livre.dart';
import '../../core/session/session_controleur.dart';
import '../../core/tc_bibliotheque/carnet_lecture.dart';
import '../../core/tc_bibliotheque/ma_lecture.dart';
import '../../core/tc_bibliotheque/sous_les_yeux.dart';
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
import '../../core/widgets/entete_page.dart' show DisqueRetour;
import '../../core/widgets/page_immersive.dart';
import '../tc_mushaf/fleches_page_mushaf.dart';
import '../tc_mushaf/languette_reprise.dart';
import '../tc_mushaf/sous_titre_lecture.dart';
import 'acces_livres_classe.dart';
import 'endroit_du_lecteur.dart';
import 'etats_livre_classe.dart';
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
/// au glisser et aux fleches sur un telephone (couche, elles se posent sur les
/// marges de la page, dont le numero se lit en haut) ; avec une fleche de chaque
/// cote et les touches du clavier sur une tablette ou un ordinateur, ou deux
/// pages se montrent cote a cote quand elles tiennent ; au doigt aussi sur une
/// tablette.
///
/// **Le serveur dit qui a le droit de l'ouvrir** ([accesLivreClasseProvider]) ;
/// l'ecran l'explique, il ne decide pas. Sans reseau, un livre deja ouvert sur
/// cet appareil se relit.
class LecteurLivrePage extends ConsumerStatefulWidget {
  /// Cree le lecteur de [livre].
  const LecteurLivrePage({
    required this.livre,
    super.key,
    this.onRetour,
    this.onJouer,
    this.onEcouter,
  });

  /// Le livre.
  final LivreClasse livre;

  /// Le retour ; `null` : pas de fleche.
  final VoidCallback? onRetour;

  /// Ouvre le jeu d'une lecon, a la taille du livre ; `null` : ce livre n'en a
  /// pas. « Jouer » ne se montre que sur les pages qui ont un jeu : la partie
  /// « Les lettres » (`lettres_du_jeu.dart`), et les pages d'un livre dessine
  /// qui se joue ([LivreClasse.seJoue], sauf [LivreClasse.sansJeu]) : la lecon
  /// est alors le nom du geste, tel que le livre l'ecrit.
  final void Function(String lecon, AgeLivre age)? onJouer;

  /// Ouvre la sourate et le premier verset de la page, a ecouter et a repeter ;
  /// `null` : ce livre ne s'ecoute pas.
  final void Function(LieuLivre lieu, AgeLivre age)? onEcouter;

  /// La cle de la fleche de retour.
  static const Key retourKey = ValueKey<String>('livre-classe-retour');

  /// La cle du bouton du mode : pour qui le livre est montre.
  static const Key reglagesKey = ValueKey<String>('livre-classe-reglages');

  /// La cle du choix du mode, ouvert sous l'en-tete.
  static const Key modeKey = ValueKey<String>('livre-classe-mode');

  /// La cle du bouton « Aller a ».
  static const Key allerAKey = ValueKey<String>('livre-classe-aller-a');

  /// La cle de « Jouer ».
  static const Key jouerKey = ValueKey<String>('livre-classe-jouer');

  /// La cle de « Ecouter ».
  static const Key ecouterKey = ValueKey<String>('livre-classe-ecouter');

  /// La cle du titre et du lieu.
  static const Key enteteKey = ValueKey<String>('livre-classe-entete');

  /// La cle du choix des dessins, montre a la premiere ouverture.
  static const Key choixDessinsKey = ValueKey<String>('livre-classe-dessins');

  /// La cle de la languette « Revenir page N ».
  static const Key languetteKey = ValueKey<String>('livre-classe-languette');

  /// L'espace entre deux pages cote a cote.
  static const double entrePages = AppSpacing.md;

  @override
  ConsumerState<LecteurLivrePage> createState() => _LecteurLivrePageEtat();
}

class _LecteurLivrePageEtat extends ConsumerState<LecteurLivrePage>
    with SousLesYeux<LecteurLivrePage> {
  /// Le livre ouvert : ce que l'on sait de la personne, et ce qui s'en garde.
  late final LectureOuverte _lecture;

  /// Ou l'on en est dans le livre ; `null` tant qu'on ne sait pas ou l'ouvrir.
  EndroitDuLecteur? _ici;

  /// La derniere place de la personne dans ce livre que l'ecran connaisse : celle
  /// ou il s'est ouvert, ou la derniere gardee.
  String? _connue;

  /// Vrai une fois le livre ouvert a la personne : ses pages se demandent.
  bool _ouvert = false;

  /// Vrai quand le choix du mode est ouvert sous l'en-tete.
  bool _choixOuvert = false;

  /// Vrai quand on sait qui montrer : la personne l'a choisi, ou son profil le
  /// dit.
  bool _choisi = true;
  bool _dejaOuvert = false;

  /// La taille a montrer quand le compte ne dit pas l'age.
  AgeLivre _repli = AgeLivre.enfants;

  /// L'endroit quitte par « Aller a », ou lu sur un autre appareil : on y revient
  /// d'un geste.
  PlaceLivre? _avantLeSaut;

  /// Celui que propose la languette, en haut de la page, le temps de la voir.
  PlaceLivre? _propose;
  Timer? _languette;

  /// Ou en est la personne, telle que le carnet le sait maintenant.
  PlaceLivre? get _place => PlaceLivre.depuis(_lecture.place?.endroit);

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
    _lecture = ref
        .read(carnetLectureProvider.notifier)
        .ouvrir(
          _livre.ressourceId,
          asseoir: () => montrer(_asseoir),
          proposer: (PlaceLecture lue) => montrer(() => _proposerAilleurs(lue)),
        );
    unawaited(_seSouvenir());
  }

  @override
  void surQuitte() {
    // La place part sans attendre.
    _garder();
    _lecture.envoyer();
  }

  @override
  void surRetrouve() => _lecture.rouvrir();

  @override
  void dispose() {
    _languette?.cancel();
    // La page qu'on vient de tourner est celle ou l'on s'arrete.
    final PlaceLivre? derniere = _prendre();
    _lecture.fermer(derniere == null ? null : _lue(derniere));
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
    await _lecture.prete;
    if (!mounted) return;
    final bool ouvert = await ref
        .read(memoireLivresClasseProvider)
        .dejaOuvert(_livre);
    if (!mounted) return;
    final LectureDe lecture = _lecture.lecture;
    final AgeLivre repli = lecture.age == null && lecture.mode == null
        ? await _tailleDuProfil()
        : _repli;
    if (!mounted) return;
    _dejaOuvert = ouvert;
    _repli = repli;
    _asseoir(ouvrir: true);
    _ouvrir(ref.read(accesLivreClasseProvider(_livre)).value);
  }

  /// Rien n'est tourne : le livre s'ouvre ou en est la personne, dans sa taille et
  /// avec ses dessins, tels qu'on les sait maintenant. Une reponse qui arrive
  /// apres y mene, et la page qu'on voyait reste a un geste.
  ///
  /// La premiere fois, l'age et la personne sont ceux du profil, sans rien
  /// redemander ; pour un adulte, la lecture et le sens sous l'arabe (un enfant
  /// apprend a lire l'arabe, il les demande).
  void _asseoir({bool ouvrir = false}) {
    if (!mounted || (_ici == null && !ouvrir)) return;
    final LectureDe lecture = _lecture.lecture;
    final ReglageLivre? garde = ReglageLivre.depuis(lecture.mode);
    final AgeLivre taille =
        AgeLivre.depuis(lecture.age) ??
        (lecture.id == null ? _repli : AgeLivre.enfants);
    final ReglageLivre reglage =
        garde ??
        ReglageLivre(
          age: taille,
          femme: lecture.femme ?? false,
          lecture: taille == AgeLivre.adultes,
        );
    final PlaceLivre? place = _place;
    PlaceLivre? quittee;
    setState(() {
      _choisi = garde != null || lecture.femme != null;
      if (_ouvert) {
        final EndroitDuLecteur ici = _ici!;
        if (reglage != (ici.demande ?? ici.reglage)) ici.choisir(reglage);
        if (place != null && place.garde != _connue) {
          quittee = ici.place;
          ici.reprendre(place);
        }
      } else {
        _ici = EndroitDuLecteur(
          livre: _livre,
          reglage: reglage,
          fichier: _fichier,
          redemander: _redemander,
          place: place,
        );
      }
      _connue = place?.garde;
    });
    if (quittee case final PlaceLivre place) _proposer(place);
  }

  /// Le compte dit tard si c'est un garcon ou une fille, une page est deja
  /// tournee : on ne le demande plus, les dessins sont les siens, et la page ne
  /// bouge pas.
  void _dessiner(bool? femme) {
    final EndroitDuLecteur? ici = _ici;
    if (femme == null || _choisi || ici == null) return;
    _changer(() {
      _choisi = true;
      ici.choisir((ici.demande ?? ici.reglage).avec(femme: femme));
    });
  }

  /// Une page est deja tournee, et celle-ci a ete lue ailleurs : elle se propose.
  void _proposerAilleurs(PlaceLecture lue) {
    final PlaceLivre? place = PlaceLivre.depuis(lue.endroit);
    if (!mounted || place == null) return;
    _connue = _place?.garde;
    _proposer(place);
  }

  /// « Revenir page N », en haut de la page ; elle s'efface seule, et « Aller a »
  /// la garde.
  void _proposer(PlaceLivre place) {
    setState(() => _avantLeSaut = _propose = place);
    _languette?.cancel();
    _languette = null;
    _minuter();
  }

  /// La languette s'efface apres un temps, qui commence quand la page est a
  /// l'ecran : elle ne s'en va pas sans avoir ete vue.
  void _minuter() {
    if (_propose == null || !_ouvert || _ici?.page == null) return;
    _languette ??= Timer(AppMouvement.ilePassage, _fermerLanguette);
  }

  void _fermerLanguette() {
    _languette?.cancel();
    if (mounted) setState(() => _propose = null);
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

  /// La taille de la personne connectee, d'apres l'age de son profil ; pas lu, la
  /// plus grande.
  Future<AgeLivre> _tailleDuProfil() async {
    AgeEleve age = ref.read(portAgeEleveProvider).ageDeLEleve();
    if (age == AgeEleve.inconnu) {
      try {
        final String? profil = ref.read(sessionProvider).profileId;
        if (profil != null) {
          age = await ref.read(ageEleveProvider(profil).future);
        }
      } on Object {
        // Age pas lu.
      }
    }
    return age == AgeEleve.adulte ? AgeLivre.adultes : AgeLivre.enfants;
  }

  /// Un fichier du livre est arrive, ou manque.
  void _avancer() {
    if (mounted) _changer(_ici!.avancer);
  }

  /// Applique [geste]. La page tournee qui se montre dans une autre taille s'y
  /// garde.
  void _changer(VoidCallback geste) {
    final EndroitDuLecteur ici = _ici!;
    final ReglageLivre avant = ici.reglage;
    setState(geste);
    _minuter();
    if (_aGarder || ici.reglage != avant) _retenirPlace();
  }

  /// La personne va a la page [page], comptee dans [dans] : on lit de nouveau,
  /// le choix du mode se referme. Faux quand elle y est deja.
  bool _allerA(int page, ReglageLivre dans) {
    if (!_ici!.aller(page, dans: dans)) return false;
    setState(() => _choixOuvert = false);
    _surPageTournee();
    return true;
  }

  /// Une page choisie dans la table, celle ou l'on est comprise : celle d'ou l'on
  /// part reste a un geste.
  void _sauterA(int page, ReglageLivre dans) {
    final PlaceLivre? avant = _ici!.place;
    if (_allerA(page, dans)) {
      _avantLeSaut = avant;
    } else {
      _surPageTournee();
    }
  }

  /// Revient a l'endroit quitte, ou lu ailleurs.
  void _revenir() {
    final PlaceLivre? place = _avantLeSaut;
    if (place == null) return;
    setState(() {
      _avantLeSaut = _ici!.place;
      _choixOuvert = false;
      _ici!.reprendre(place);
    });
    _fermerLanguette();
    _surPageTournee();
  }

  /// Le livre a [place], dans la taille montree.
  EndroitDuLecteur _livreA(PlaceLivre place) => EndroitDuLecteur(
    livre: _livre,
    reglage: _ici!.reglage,
    fichier: _fichier,
    redemander: _redemander,
    place: place,
  );

  /// [place] en mots : la lecon et ses lignes, la sourate et ses versets.
  String _enMots(PlaceLivre place) {
    final EndroitDuLecteur la = _livreA(place);
    final LivreLu? lu = _fichier(la.volet.fichier).value;
    final int? page = la.page;
    if (lu == null || page == null) return nomDuVolet(place.partie) ?? '';
    final String version = la.reglage.version(_livre);
    return lieuDeLaPage(
      ref,
      place.partie,
      lu,
      version,
      lu.page(version, page - la.volet.etat.premier + 1),
    );
  }

  /// La personne a tourne une page, ou l'a choisie.
  void _surPageTournee() {
    _lecture.tourner();
    _retenirPlace();
  }

  /// Le jeu de la lecon ouverte ; `null` : cette page n'en a pas.
  _Geste? _geste(EndroitDuLecteur ici, int page) {
    final void Function(String, AgeLivre)? jouer = widget.onJouer;
    final void Function(LieuLivre, AgeLivre)? ecouter = widget.onEcouter;
    final bool joue = _livre.seJoue || ici.partie == PartieLivre.lettres;
    if (ecouter == null && (jouer == null || !joue)) return null;
    final VoletLivre volet = ici.volet;
    final LivreLu? lu = _fichier(volet.fichier).value;
    if (lu == null) return null;
    final String version = ici.reglage.version(_livre);
    LieuLivre lieuDe(int page) =>
        lu.page(version, page - volet.etat.premier + 1).lieu;
    LieuLivre lieu = lieuDe(page);
    final AgeLivre age = ici.reglage.age;
    if (ecouter != null) {
      // La page qui ouvre le livre n'est dans aucune sourate : la premiere.
      if (lieu.chapitre == 0) lieu = lieuDe(page + 1);
      return _Geste(
        cle: LecteurLivrePage.ecouterKey,
        libelle: t.livresClasse.ecouter,
        detail: t.livresClasse.ecouterDetail(livre: titreLivreClasse(_livre)),
        onPress: () => ecouter(lieu, age),
      );
    }
    if (_livre.seJoue) {
      final String geste = lu.chapitres(version)[lieu.chapitre].titre;
      if (_livre.sansJeu.contains(geste)) return null;
      return _Geste(
        cle: LecteurLivrePage.jouerKey,
        libelle: t.livresClasse.jouer,
        detail: t.livresClasse.jouerLivre(livre: titreLivreClasse(_livre)),
        onPress: () => jouer!(geste, age),
      );
    }
    final String? lecon = lu.chapitres(version)[lieu.chapitre - 1].code;
    if (!lettresDuJeu.containsKey(lecon)) return null;
    return _Geste(
      cle: LecteurLivrePage.jouerKey,
      libelle: t.livresClasse.jouer,
      detail: t.livresClasse.jouerDetail,
      onPress: () => jouer!(lecon!, age),
    );
  }

  /// Garde la page restee sous les yeux ([AppDelais.pageLue]), ou celle ou l'on
  /// quitte le livre : pas celles qu'on ne fait que passer. Une page pas encore
  /// lue se gardera en arrivant ; d'ici la, ce qui etait garde reste. Sans page
  /// tournee, rien ne se garde ([LectureOuverte.garder]).
  void _retenirPlace() {
    _aGarder = true;
    _retenir?.cancel();
    _retenir = Timer(AppDelais.pageLue, _garder);
  }

  /// La page a garder, s'il y en a une ; `null` tant qu'elle n'est pas lue.
  PlaceLivre? _prendre() {
    _retenir?.cancel();
    return _aGarder ? _ici?.place : null;
  }

  void _garder() {
    final PlaceLivre? place = _prendre();
    if (place == null || !_lecture.garder(_lue(place))) return;
    _aGarder = false;
    _connue = place.garde;
  }

  PlaceLecture _lue(PlaceLivre place) => PlaceLecture(
    ressource: _livre.ressourceId,
    le: DateTime.now(),
    endroit: place.garde,
  );

  /// Un choix de la personne : il vaut la prochaine fois aussi. La page montree
  /// reste jusqu'a ce que la nouvelle soit lue : rien ne clignote.
  void _choisir(ReglageLivre reglage) {
    // La page qu'on lisait se garde avant d'en changer.
    _garder();
    _lecture.choisirMode(reglage.garde);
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
        avantLeSaut: switch (_avantLeSaut) {
          null => null,
          final PlaceLivre place => _enMots(place),
        },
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

  /// Au telephone, un livre ouvert prend tout l'ecran : sa fleche, en haut,
  /// ramene d'ou l'on vient, et la barre du bas revient. Sans fleche, la barre
  /// reste : elle est la seule sortie.
  @override
  Widget build(BuildContext context) {
    final Widget page = _page(context);
    return widget.onRetour == null ? page : SansBarreBasse(child: page);
  }

  Widget _page(BuildContext context) {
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
    final String? enfant = _lecture.enfant;
    ref.listen<bool?>(
      carnetLectureProvider.select((CarnetLecture c) => c.de(enfant).femme),
      (bool? _, bool? femme) => _dessiner(femme),
    );
    // La page ou ramene la languette, dans la taille montree ; pas celle qu'on
    // voit deja.
    final int? retour = switch (_propose) {
      final PlaceLivre place when page != null => _livreA(place).page,
      _ => null,
    };
    final bool couche = _telephoneCouche(context);
    final bool telephone = !AppGabarit.de(context).estLarge || couche;
    final _Geste? geste = ici == null || page == null
        ? null
        : _geste(ici, page);

    return PageImmersive(
      registre: RegistreImmersif.lecture,
      surface: AppPalette.of(context).surfaceCanvas,
      entete: _Entete(
        key: LecteurLivrePage.enteteKey,
        livre: _livre,
        reglage: ici?.reglage,
        demande: ici?.demande,
        page: page,
        enfant: enfant,
        // Telephone couche : pas de barre en bas, « Jouer » ou « Ecouter »
        // monte ici.
        geste: couche ? geste : null,
        onRetour: widget.onRetour,
        choixOuvert: _choixOuvert,
        onReglages: _basculerChoix,
        onAllerA: _ouvrirAllerA,
      ),
      child: refuse
          ? EtatLivreClasse(
              message: t.tc.bibliotheque.introuvable.message,
              invitation: t.tc.bibliotheque.introuvable.invitation,
            )
          : panne
          ? EtatLivreClasse(
              message: t.tc.bibliotheque.indisponible.message,
              invitation: t.tc.bibliotheque.indisponible.invitation,
              libelleAction: t.tc.bibliotheque.indisponible.action,
              onAction: () => ref.invalidate(accesLivreClasseProvider(_livre)),
            )
          : ici == null
          ? const AttenteLivreClasse()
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
              pages: _SousLaLanguette(
                languette: retour == null || retour == page
                    ? null
                    : LanguetteReprise(
                        cle: LecteurLivrePage.languetteKey,
                        libelle: t.salle.coranEleve.revenirPage(page: retour),
                        libelleFermer: t.salle.coranEleve.fermerReprise(
                          page: retour,
                        ),
                        onPress: _revenir,
                        onFermer: _fermerLanguette,
                      ),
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
                        geste: geste,
                      )
                    : _PagesEncadrees(
                        livre: _livre,
                        reglage: ici.reglage,
                        page: page,
                        onAller: _allerA,
                        geste: geste,
                      ),
              ),
            ),
    );
  }
}

/// Ce que la page ouverte permet en plus de se lire : « Jouer » (les points de
/// ses lettres), « Ecouter » (ses versets, et les repeter).
class _Geste extends StatelessWidget {
  const _Geste({
    required this.cle,
    required this.libelle,
    required this.detail,
    required this.onPress,
  });

  final Key cle;
  final String libelle;
  final String detail;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) => ActionPrincipale(
    key: cle,
    libelle: libelle,
    libelleSemantique: detail,
    compacte: true,
    pilule: true,
    pleineLargeur: false,
    onPress: onPress,
  );
}

/// Les pages, et par-dessus leur haut la languette « Revenir page N », quand il y
/// en a une, au milieu comme dans le Coran : elle ne les pousse pas.
class _SousLaLanguette extends StatelessWidget {
  const _SousLaLanguette({required this.pages, required this.languette});

  final Widget pages;
  final Widget? languette;

  @override
  Widget build(BuildContext context) => Stack(
    children: <Widget>[
      Positioned.fill(child: pages),
      PositionedDirectional(
        top: AppSpacing.sm,
        start: AppSpacing.lg,
        end: AppSpacing.lg,
        child: AnimatedSwitcher(
          duration: AppMouvement.duree(context, AppMouvement.apparition),
          layoutBuilder: (Widget? ici, List<Widget> avant) => Stack(
            alignment: Alignment.topCenter,
            children: <Widget>[...avant, ?ici],
          ),
          child: languette,
        ),
      ),
    ],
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
    required this.enfant,
    this.onRetour,
    this.geste,
    super.key,
  });

  final _Geste? geste;
  final LivreClasse livre;

  /// L'enfant avec qui un parent lit, ou `null`.
  final String? enfant;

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
    final List<String> lieux = lu == null
        ? const <String>['']
        : lieuxDeLaPage(
            ref,
            volet!.partie,
            lu,
            version,
            lu.page(version, page! - volet.etat.premier + 1),
          );
    // Telephone couche : aucune rangee sous la page, son numero se dit ici.
    final String? numero =
        page == null || r == null || !_telephoneCouche(context)
        ? null
        : t.commun.formats.pageSur(page: page, total: r.plan(livre).dernier);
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
              Semantics(
                header: true,
                child: _Titre(
                  titreLivreClasse(livre),
                  style: palette.inkStrong.applyTo(
                    textes.titleMedium ?? const TextStyle(),
                  ),
                ),
              ),
              SousTitreDeLecture(
                enfant: enfant,
                lieux: numero == null
                    ? lieux
                    : <String>[
                        for (final String l in lieux)
                          if (l.isNotEmpty)
                            '$numero${SousTitreDeLecture.entre}$l',
                        numero,
                      ],
                annonce: numero != null,
              ),
            ],
          ),
        ),
        if (geste case final _Geste geste) ...<Widget>[Ecart.hSm, geste],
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

/// Le titre : sur une ligne des qu'il y tient, un peu reduit s'il le faut
/// (« Apprendre a lire » au plus petit telephone) ; sinon deux lignes au plus,
/// aucun mot coupe : l'en-tete ne prend pas l'ecran a la page.
class _Titre extends StatelessWidget {
  const _Titre(this.titre, {required this.style});

  final String titre;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      // Qui agrandit son texte garde un titre agrandi, sur deux lignes.
      final bool reduit =
          MediaQuery.textScalerOf(context).scale(1) <= 1 &&
          largeurMotLePlusLong(
                context,
                titre.replaceAll(' ', '\u00A0'),
                style,
                const TextScaler.linear(echelleMinimaleLisible),
              ) <=
              c.maxWidth;
      return TexteSansCoupure(
        titre,
        maxLignes: reduit ? 1 : 2,
        plancher: reduit ? echelleMinimaleLisible : 1,
        style: style,
      );
    },
  );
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
  static const double rapport = AttenteLivreClasse.rapport;

  /// La marge blanche, de chaque cote, en part de la largeur : aucun texte n'y
  /// entre, dans aucun livre (l'essai des pages le verifie).
  static const double marge = 49 / 1000;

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
    required this.geste,
    super.key,
  });

  final _Geste? geste;
  final LivreClasse livre;
  final ReglageLivre reglage;
  final int page;
  final AllerAUnePage onAller;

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
    final Widget pages = Semantics(
      customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
        CustomSemanticsAction(label: t.eleve.coran.pageSuivante): ?suivante,
        CustomSemanticsAction(label: t.eleve.coran.pagePrecedente): ?precedente,
      },
      child: AppDefilement.feuilletage(
        context,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: PageView.builder(
            controller: _feuillets,
            allowImplicitScrolling: true,
            itemCount: plan.pages,
            onPageChanged: (int rang) {
              // La page demandee d'ailleurs, rejointe : personne ne l'a tournee.
              if (rang != _rang) onAller(plan.numero(rang), reglage);
            },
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
              return couche ? SingleChildScrollView(child: feuille) : feuille;
            },
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) =>
                FlechesSurLesMarges(
                  bande: couche
                      ? gouttiere +
                            (c.maxWidth - 2 * gouttiere) * _Feuille.marge
                      : null,
                  libellePrecedente: t.eleve.coran.pagePrecedente,
                  libelleSuivante: t.eleve.coran.pageSuivante,
                  onPrecedente: precedente,
                  onSuivante: suivante,
                  child: pages,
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
                action: widget.geste,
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
    required this.geste,
  });

  final _Geste? geste;
  final LivreClasse livre;
  final ReglageLivre reglage;
  final int page;
  final AllerAUnePage onAller;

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
        // « Jouer » demande une cible entiere : le pied s'ouvre un peu.
        final double pied = geste == null
            ? AppSpacing.xxxl
            : AppSpacing.titreEcran;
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
                  if (geste case final _Geste geste) ...<Widget>[
                    Ecart.hMd,
                    geste,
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
        : const AttenteLivreClasse();
  }
}
