// « Choisir un creneau », la vitrine des places en stock, en un parcours
// ordonne. Chaque etape est une page du gabarit des parcours (`PageParcours` :
// une question, une action, retour, progression, croix) :
//
// (genre, s'il manque) -> trois jours, un par un -> l'heure (un seul champ) ->
// la recherche (pendant que le serveur range) -> les places (toucher une carte
// la choisit et l'ouvre) -> « Voir d'autres places » (les places reelles
// suivantes) -> (photo, si elle manque) -> verifier et envoyer -> demande
// envoyee (la suite en cinq etapes).
//
// Retour revient d'un pas, reponses gardees ; la croix ramene a l'Accueil, qui
// dit « Reprendre » ; tout vit dans `brouillonsVitrineProvider`, hors de
// l'ecran. Aucune navigation ne remplace la pile a l'interieur du parcours. Ce
// fichier ne trie, ne filtre et ne calcule rien : l'ordre et les places
// viennent du serveur (`vitrine_pour_eleve`), le choix ecrit une demande
// (`choisir_carte_vitrine`), la direction place ensuite.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/appairage/service_appairage.dart';
import '../../core/attente_classe/modele_attente.dart';
import '../../core/calendrier/libelles_calendrier.dart' show moisEnMots;
import '../../core/communications/visibilite_onglet.dart';
import '../../core/domain/enums.dart' show CameraPolicy, InterfaceMode;
import '../../core/finance/format_montant.dart';
import '../../core/finance/tarifs_publics.dart';
import '../../core/foyer/selection_eleve.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/icons/app_icons.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/mesure/entonnoir.dart';
import '../../core/offres/format_cours.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/offres/port_vitrine.dart';
import '../../core/offres/service_offres.dart';
import '../../core/offres/vitrine.dart';
import '../../core/photos/photo_personne.dart' show photoPersonneProvider;
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/champ_heure.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/page_etape.dart';
import '../../core/widgets/page_parcours.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../attente_classe/suivi_attente_page.dart' show CheminsAttente;
import '../cours_individuel/cartes_choix_cours.dart';
import '../foyer/photo_eleve.dart';
import '../nos_enseignants/ligne_nos_enseignants.dart';
import 'brouillon_vitrine.dart';
import 'libelles_vitrine.dart';
import 'vitrine_carte.dart';
import 'vitrine_recherche.dart';

/// Le parcours « Choisir un creneau » d'un eleve.
class ChoisirClassePage extends ConsumerStatefulWidget {
  /// Cree le parcours de [eleveId]. [fuseau] est celui que la famille a
  /// confirme ; [tranche] la tranche d'age ecrite par l'application
  /// ([libelleTranche]) ; [onQuitter] ramene a l'Accueil sans rien perdre.
  const ChoisirClassePage({
    required this.eleveId,
    this.soi = false,
    required this.fuseau,
    required this.prenom,
    required this.onQuitter,
    this.langue,
    this.tranche,
    this.onChoisi,
    super.key,
  });

  /// L'eleve.
  final String eleveId;

  /// Vrai quand l'eleve est la personne qui regarde (un adulte qui s'inscrit
  /// lui-meme) : le parcours lui parle a la deuxieme personne.
  final bool soi;

  /// Le fuseau d'affichage confirme.
  final String fuseau;

  /// Le prenom, avant la lecture du serveur.
  final String prenom;

  /// Le code de la langue du cours, si la fiche le sait.
  final String? langue;

  /// La tranche d'age, ecrite par l'application.
  final String? tranche;

  /// Quitter : l'Accueil, le brouillon reste.
  final VoidCallback onQuitter;

  /// Appele quand la demande est envoyee.
  final VoidCallback? onChoisi;

  @override
  ConsumerState<ChoisirClassePage> createState() => _ChoisirClassePageState();
}

class _ChoisirClassePageState extends ConsumerState<ChoisirClassePage> {
  late final BrouillonVitrine _vide = BrouillonVitrine();
  bool _envoi = false;
  String? _erreur;

  /// Ce que le serveur sait de l'eleve, lu a la derniere construction : sert
  /// a amorcer le brouillon (jours et heure deja connus).
  SujetVitrine? _sujet;
  SuiviAttente? _suivi;

  BrouillonsVitrine get _brouillons =>
      ref.read(brouillonsVitrineProvider.notifier);

  BrouillonVitrine get _b => _brouillons.de(widget.eleveId);

  CleVitrine get _cleBase =>
      CleVitrine(eleveId: widget.eleveId, fuseau: widget.fuseau);

  // CY-E1 : la vitrine se relit quand la page revient (retour sur la page,
  // application de nouveau vue) et toutes les 60 secondes tant qu'elle est
  // ouverte et vue. Le serveur recalcule les places a chaque lecture.
  Timer? _relecture;
  StreamSubscription<bool>? _retourVue;

  void _relireVitrine() {
    if (!mounted) return;
    ref
      ..invalidate(vitrineProvider)
      ..invalidate(vitrineSuiteProvider);
  }

  @override
  void initState() {
    super.initState();
    final PortVisibilite visibilite = ref.read(portVisibiliteProvider);
    // Deja lue a une visite precedente : relue a l'arrivee.
    if (ref.exists(vitrineProvider(_cleBase))) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _relireVitrine());
    }
    _relecture = Timer.periodic(const Duration(seconds: 60), (_) {
      if (visibilite.visible) _relireVitrine();
    });
    _retourVue = visibilite
        .changements()
        .where((bool vue) => vue)
        .listen((bool _) => _relireVitrine());
  }

  @override
  void dispose() {
    _relecture?.cancel();
    unawaited(_retourVue?.cancel());
    super.dispose();
  }

  /// Le cours individuel est propose quand son offre et sa demande sont
  /// ouvertes sur ce serveur.
  OffreIndividuelle? get _offre => ref.read(portFormatCoursProvider) == null
      ? null
      : ref.read(offreDesCoursProvider).value?.individuel;

  /// Le choix en cours : celui fait ici, sinon celui de l'inscription.
  bool _individuel(BrouillonVitrine b) =>
      _offre != null &&
      (b.format ??
              ref.read(formatsFoyerProvider).value?[widget.eleveId]?.format) ==
          FormatCours.individuel;

  /// Vrai quand personne n'a encore choisi entre la classe et le cours
  /// individuel : la question se pose avant les jours, sans rien retenir
  /// d'avance (pilote, 24/12/2026).
  bool _aDemander(BrouillonVitrine b) =>
      _offre != null &&
      b.format == null &&
      ref.read(formatsFoyerProvider).value?[widget.eleveId]?.aChoisi == false;

  /// Ce qui est touche sur cette question, avant « Continuer ».
  FormatCours? _touche;

  /// Les jours a choisir : trois pour une classe, ceux du reglage sinon.
  int _nbJours(BrouillonVitrine b) =>
      _individuel(b) ? _offre!.seancesParSemaine : 3;

  CleVitrine _cleVoeu(BrouillonVitrine b) => CleVitrine(
    eleveId: widget.eleveId,
    fuseau: widget.fuseau,
    voeu: b.voeu(widget.fuseau),
  );

  bool _genreInconnu(SujetVitrine s) =>
      s.prerequis.contains(PrerequisVitrine.ficheACompleter);

  /// La premiere etape, quand rien n'est commence.
  List<EtapeVitrine> _pileDeDepart(SujetVitrine s) => <EtapeVitrine>[
    if (_suivi != null)
      EtapeVitrine.envoyee
    else if (_genreInconnu(s))
      EtapeVitrine.genre
    else
      EtapeVitrine.jours,
  ];

  /// Le brouillon tel qu'il s'affiche : la pile de depart et les jours et
  /// l'heure que le serveur connait deja, tant que rien n'est commence.
  BrouillonVitrine _amorce(BrouillonVitrine b) {
    final SujetVitrine? s = _sujet;
    if (b.pile.isNotEmpty || s == null) return b;
    final List<int> jours = <int>{for (final CreneauVoeu c in s.voeu) c.jour}
        .toList();
    final bool connu = b.jours.isEmpty && jours.length == 3;
    return b.copie(
      pile: _pileDeDepart(s),
      jours: connu ? jours : null,
      heure: connu && b.heure == null ? s.voeu.first.heure : b.heure,
      minute: connu && b.heure == null ? s.voeu.first.minute : b.minute,
    );
  }

  void _changer(BrouillonVitrine Function(BrouillonVitrine b) f) {
    _brouillons.changer(widget.eleveId, (BrouillonVitrine b) => f(_amorce(b)));
    setState(() => _erreur = null);
  }

  void _aller(EtapeVitrine e) => _changer(
    (BrouillonVitrine b) => b.copie(pile: <EtapeVitrine>[...b.pile, e]),
  );

  void _remplacer(EtapeVitrine e) => _changer(
    (BrouillonVitrine b) =>
        b.copie(pile: <EtapeVitrine>[...b.pile.take(b.pile.length - 1), e]),
  );

  /// Retour : un pas en arriere, reponses gardees (les jours choisis aussi) ;
  /// a la premiere etape, l'Accueil.
  void _retour() {
    final BrouillonVitrine b = _amorce(_b);
    // Le genre, une fois confirme par le serveur, ne se redemande pas : le
    // pas d'avant est alors l'Accueil.
    final SujetVitrine? s = _sujet;
    final bool versGenreConnu =
        b.pile.length == 2 &&
        b.pile.first == EtapeVitrine.genre &&
        s != null &&
        !_genreInconnu(s);
    if (b.pile.length <= 1 ||
        b.courante == EtapeVitrine.envoyee ||
        versGenreConnu) {
      _quitter();
      return;
    }
    _changer(
      (BrouillonVitrine x) =>
          x.copie(pile: x.pile.sublist(0, x.pile.length - 1)),
    );
  }

  /// Quitter : l'Accueil ; la carte y dira « Reprendre » a cette etape. La
  /// recherche n'est pas une etape ou l'on reprend : on reprend a l'heure.
  void _quitter() {
    final BrouillonVitrine b = _amorce(_b);
    _brouillons.changer(
      widget.eleveId,
      (BrouillonVitrine _) => b.courante == EtapeVitrine.recherche
          ? b.copie(pile: b.pile.sublist(0, b.pile.length - 1))
          : b,
    );
    widget.onQuitter();
  }

  Future<void> _envoyerGenre(String genre) async {
    final PortVitrine? port = ref.read(portVitrineProvider);
    if (port == null || _envoi) return;
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      try {
        await port.renseignerGenre(
          eleveId: widget.eleveId,
          genre: genre,
          cle: _b.cle,
        );
      } on GenreNonConfirme catch (e) {
        // Deja connu du serveur (pose ailleurs entre-temps) : rien a redire,
        // le parcours continue.
        if (e.code != 'genre_deja_renseigne') rethrow;
      }
      if (!mounted) return;
      ref.invalidate(vitrineProvider);
      _changer(
        (BrouillonVitrine b) => b.copie(
          cle: const Uuid().v4(),
          pile: <EtapeVitrine>[...b.pile, EtapeVitrine.jours],
        ),
      );
    } on Object {
      if (mounted) setState(() => _erreur = t.vitrine.genreErreur);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  /// Un jour touche s'ajoute (dans l'ordre du choix) ou se retire ; jamais de
  /// passage automatique : « Continuer » avance.
  void _basculerJour(Set<String> valeurs) => _changer((BrouillonVitrine b) {
    final int n = _nbJours(b);
    final List<int> jours = <int>[
      for (final int j in b.jours)
        if (valeurs.contains('$j')) j,
      for (final String v in valeurs)
        if (!b.jours.contains(int.parse(v)) &&
            b.jours.where((int j) => valeurs.contains('$j')).length < n)
          int.parse(v),
    ].take(n).toList();
    return b.copie(jours: jours, choisie: null, curseurs: const <String>[]);
  });

  /// Apres le choix d'une place : la photo si elle manque, sinon verifier.
  void _apresChoix(SujetVitrine s, EleveDuFoyer? eleve) {
    final bool photo =
        s.prerequis.contains(PrerequisVitrine.photoManquante) &&
        eleve?.cleAvatar == null;
    _aller(photo ? EtapeVitrine.photo : EtapeVitrine.verifier);
  }

  /// Le suivi de la demande qui vient d'etre envoyee, relu au serveur.
  Future<SuiviAttente?> _lireSuivi() async {
    try {
      final List<SuiviAttente> suivis = await ref.refresh(
        suivisAttenteProvider.future,
      );
      return suivis
          .where((SuiviAttente x) => x.eleveId == widget.eleveId && !x.close)
          .firstOrNull;
    } on Object {
      return null;
    }
  }

  /// Retient le choix. Il se voit tout de suite ; la demande envoyee ensuite
  /// le porte de toute facon, un echec ici ne bloque donc rien.
  void _choisirFormat(FormatCours f) {
    _changer((BrouillonVitrine b) {
      final BrouillonVitrine c = b.copie(
        format: f,
        choisie: null,
        curseurs: const <String>[],
        cle: const Uuid().v4(),
        pile: const <EtapeVitrine>[EtapeVitrine.jours],
      );
      return c.copie(jours: c.jours.take(_nbJours(c)).toList());
    });
    final PortFormatCours? port = ref.read(portFormatCoursProvider);
    if (port == null) return;
    unawaited(
      port
          .choisir(eleveId: widget.eleveId, format: f)
          .then<void>((_) {
            if (mounted) ref.invalidate(formatsFoyerProvider);
          })
          .catchError((Object _) {}),
    );
  }

  /// Envoie la place choisie.
  Future<void> _envoyer(CarteVitrine carte, String prenom) async {
    final PortVitrine? port = ref.read(portVitrineProvider);
    if (port == null) return;
    await _envoyerChoix(
      () => port.choisir(
        eleveId: widget.eleveId,
        carte: carte.jeton,
        fuseau: widget.fuseau,
        cle: _b.cle,
      ),
      prenom,
    );
  }

  /// Envoie la demande individuelle.
  Future<void> _demander(VoeuVitrine voeu, String prenom) async {
    final PortFormatCours? port = ref.read(portFormatCoursProvider);
    final OffreIndividuelle? offre = _offre;
    if (port == null || offre == null) return;
    await _envoyerChoix(
      () => port.demander(
        eleveId: widget.eleveId,
        fuseau: widget.fuseau,
        cle: _b.cle,
        voeu: voeu,
        lue: (
          dureeMinutes: offre.dureeMinutes,
          seancesSemaine: offre.seancesParSemaine,
          prixMineur: VersionMagasin.active
              ? null
              : offre.prix.pour(adulte: _adulte).mineur,
          accorde:
              VersionMagasin.active || !ref.read(formatsFoyerProvider).hasValue
              ? null
              : (
                  mineur: _accorde?.individuel.mineur,
                  fin: _accorde?.dernierMois,
                ),
        ),
      ),
      prenom,
    );
  }

  bool get _adulte => _sujet?.typePublic == 'adulte';

  /// L'offre a change depuis la lecture : relire, dire ce qui a change, et
  /// laisser la famille confirmer. Un autre nombre de seances la ramene a ses
  /// jours.
  Future<String> _relireOffre() async {
    final OffreIndividuelle? avant = _offre;
    final PrixAccorde? accordAvant = _accorde;
    ref
      ..invalidate(offreDesCoursProvider)
      ..invalidate(formatsFoyerProvider);
    final OffreIndividuelle? apres = (await ref.read(
      offreDesCoursProvider.future,
    )).individuel;
    // Le prix accorde aussi : la phrase dit ce qui a change, jamais d'apres
    // l'ancienne lecture.
    await ref.read(formatsFoyerProvider.future);
    if (!mounted) return '';
    final int n = apres?.seancesParSemaine ?? 3;
    final bool memesSeances = apres != null && avant?.seancesParSemaine == n;
    _changer(
      (BrouillonVitrine b) => b.copie(
        cle: const Uuid().v4(),
        jours: b.jours.take(n).toList(),
        pile: memesSeances ? null : const <EtapeVitrine>[EtapeVitrine.jours],
      ),
    );
    if (memesSeances &&
        apres.dureeMinutes == avant?.dureeMinutes &&
        accordAvant == null &&
        _accorde == null &&
        !VersionMagasin.active) {
      return t.choixCours.prixChange(
        prix: formaterMontant(apres.prix.pour(adulte: _adulte)),
      );
    }
    // Le meme prix, mais pas jusqu'au meme mois : c'est cela qui a change.
    final PrixAccorde? accordApres = _accorde;
    if (memesSeances &&
        apres.dureeMinutes == avant?.dureeMinutes &&
        apres.prix.pour(adulte: _adulte) == avant?.prix.pour(adulte: _adulte) &&
        accordAvant != null &&
        accordApres != null &&
        accordApres.individuel == accordAvant.individuel &&
        accordApres.dernierMois != accordAvant.dernierMois &&
        !VersionMagasin.active) {
      return t.choixCours.accordRaccourci(
        mois: moisEnMots(accordApres.dernierMois),
      );
    }
    return t.choixCours.offreChangee;
  }

  Future<void> _envoyerChoix(
    Future<ChoixVitrine> Function() envoyer,
    String prenom,
  ) async {
    if (_envoi) return;
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      final ChoixVitrine choix = await envoyer();
      if (!mounted) return;
      if (choix.reussi) {
        // Une place est choisie (aucune donnee de l'eleve).
        ref.read(portEntonnoirProvider).noter(EtapesEntonnoir.creneauChoisi);
        ref
          ..invalidate(parcoursFoyerProvider)
          ..invalidate(formatsFoyerProvider);
        // La demande envoyee s'ouvre tout de suite sur son suivi ; la page «
        // Demande envoyee » ne sert que de repli.
        final SuiviAttente? suivi = await _lireSuivi();
        if (!mounted) return;
        _changer(
          (BrouillonVitrine b) => b.copie(
            cle: const Uuid().v4(),
            pile: const <EtapeVitrine>[EtapeVitrine.envoyee],
          ),
        );
        widget.onChoisi?.call();
        if (suivi != null) {
          final CheminsAttente chemins = widget.soi
              ? CheminsAttente.adulte
              : CheminsAttente.tuteur;
          unawaited(
            GoRouter.of(context)
                .pushReplacement(chemins.detail(suivi.demandeId)),
          );
        }
        return;
      }
      final RefusChoixVitrine refus = choix.refus!;
      String phrase = phraseRefus(refus, prenom, soi: widget.soi);
      switch (refus) {
        case RefusChoixVitrine.cartePerimee ||
            RefusChoixVitrine.placePrise ||
            RefusChoixVitrine.autre:
          // Les places ont change : retour aux places a jour.
          ref
            ..invalidate(vitrineProvider)
            ..invalidate(vitrineSuiteProvider);
          _changer(
            (BrouillonVitrine b) => b.copie(
              cle: const Uuid().v4(),
              choisie: null,
              curseurs: const <String>[],
              pile: <EtapeVitrine>[
                ...b.pile.takeWhile(
                  (EtapeVitrine e) =>
                      e != EtapeVitrine.autres &&
                      e != EtapeVitrine.photo &&
                      e != EtapeVitrine.verifier,
                ),
              ],
            ),
          );
        case RefusChoixVitrine.offreChangee:
          phrase = await _relireOffre();
          if (!mounted) return;
        case RefusChoixVitrine.photoManquante:
          _changer(
            (BrouillonVitrine b) => b.copie(
              cle: const Uuid().v4(),
              pile: <EtapeVitrine>[...b.pile, EtapeVitrine.photo],
            ),
          );
        default:
          _changer((BrouillonVitrine b) => b.copie(cle: const Uuid().v4()));
      }
      setState(() => _erreur = phrase);
    } on Object {
      // Pas de reponse definitive : la cle est gardee pour le nouvel essai.
      if (mounted) setState(() => _erreur = t.vitrine.erreurEnvoi);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final BrouillonVitrine brut =
        ref.watch(brouillonsVitrineProvider)[widget.eleveId] ?? _vide;
    final AsyncValue<PageVitrine> base = ref.watch(vitrineProvider(_cleBase));
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    // Lus par [_individuel] : le parcours suit le choix.
    ref
      ..watch(offreDesCoursProvider)
      ..watch(formatsFoyerProvider);
    _suivi = ref
        .watch(suivisAttenteProvider)
        .value
        ?.where((SuiviAttente s) => s.eleveId == widget.eleveId && !s.close)
        .firstOrNull;

    // Les choix du foyer et l'offre d'abord : sinon la page des jours
    // paraitrait, puis ferait place a la question.
    bool premiereLecture(AsyncValue<Object?> v) => v.isLoading && !v.hasValue;
    final bool choixALire =
        ref.read(portFormatCoursProvider) != null &&
        (premiereLecture(ref.read(formatsFoyerProvider)) ||
            premiereLecture(ref.read(offreDesCoursProvider)));
    if (!base.hasValue || choixALire) {
      return _pageEtat(
        base.hasError && !base.isLoading
            ? _etatErreur(base.error!, horsLigne, _cleBase)
            : const Skeleton.liste(lignes: 4),
      );
    }
    final SujetVitrine sujet = base.requireValue.sujet;
    _sujet = sujet;
    final BrouillonVitrine b = _amorce(brut);
    final String prenom = sujet.prenom.isEmpty ? widget.prenom : sujet.prenom;
    final bool soi = widget.soi;

    // Ce que le parcours ne regle pas sur place (un paiement, le compte) :
    // dit une fois, avec le geste quand il y en a un.
    final String? bloque = b.courante == EtapeVitrine.envoyee
        ? null
        : sujet.prerequis
              .map(
                (PrerequisVitrine p) =>
                    phrasePrerequisBloquant(p, prenom, soi: soi),
              )
              .whereType<String>()
              .firstOrNull;
    if (bloque != null) {
      return _pageEtat(
        _Bloque(
          texte: bloque,
          dette:
              !VersionMagasin.active &&
              sujet.prerequis.contains(PrerequisVitrine.familleEnDette),
          // H19-F (S1-05) : pour soi, ses paiements dans son espace d'eleve
          // (la fiche de la famille changeait d'espace, et la fleche s'y
          // bloquait).
          onPaiements: () => GoRouter.of(context).push(
            soi
                ? Routes.eleveFinances
                : Routes.ficheEleveSousPage(widget.eleveId, 'finances'),
          ),
        ),
      );
    }

    final EleveDuFoyer? eleve = ref
        .watch(elevesDuFoyerProvider)
        .value
        ?.where((EleveDuFoyer e) => e.id == widget.eleveId)
        .firstOrNull;
    final List<EtapeVitrine> numerotees = <EtapeVitrine>[
      if (b.pile.contains(EtapeVitrine.genre) || _genreInconnu(sujet))
        EtapeVitrine.genre,
      EtapeVitrine.jours,
      EtapeVitrine.heure,
      if (!_individuel(b)) EtapeVitrine.places,
      if (b.pile.contains(EtapeVitrine.photo) ||
          (sujet.prerequis.contains(PrerequisVitrine.photoManquante) &&
              eleve?.cleAvatar == null))
        EtapeVitrine.photo,
      EtapeVitrine.verifier,
    ];
    final int total = numerotees.length;
    int numero(EtapeVitrine e) => switch (e) {
      EtapeVitrine.recherche ||
      EtapeVitrine.autres => numerotees.indexOf(EtapeVitrine.places) + 1,
      EtapeVitrine.envoyee => total,
      EtapeVitrine.format => numerotees.indexOf(EtapeVitrine.jours) + 1,
      _ => numerotees.indexOf(e) + 1,
    };
    final EtapeVitrine courante = b.courante ?? EtapeVitrine.jours;
    final _Contexte ctx = _Contexte(
      b: b,
      sujet: sujet,
      prenom: prenom,
      soi: soi,
      numero: numero(courante).clamp(1, total),
      total: total,
      horsLigne: horsLigne,
      eleve: eleve,
    );

    final Widget page = KeyedSubtree(
      key: ValueKey<String>('vitrine-etape-${courante.name}'),
      child: switch (courante) {
        EtapeVitrine.genre => _pageGenre(ctx),
        EtapeVitrine.format => _pageFormat(ctx),
        EtapeVitrine.jours when _aDemander(b) => _pageChoix(ctx),
        EtapeVitrine.jours => _pageJours(ctx),
        EtapeVitrine.heure => _pageHeure(ctx),
        EtapeVitrine.recherche => _pageRecherche(ctx),
        EtapeVitrine.places => _pagePlaces(ctx),
        EtapeVitrine.autres => _pageAutres(ctx),
        EtapeVitrine.photo => _pagePhoto(ctx),
        EtapeVitrine.verifier => _pageVerifier(ctx),
        EtapeVitrine.envoyee => _pageEnvoyee(ctx),
      },
    );
    // Le retour du systeme (geste, touche) recule d'un pas, comme le disque.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool fait, Object? _) {
        if (!fait) _retour();
      },
      child: page,
    );
  }

  // --- Etats hors etape ------------------------------------------------------

  Widget _pageEtat(Widget corps) => PageShell(
    titre: t.vitrine.titre,
    onRetour: _quitter,
    actionsCoquille: false,
    child: corps,
  );

  Widget _etatErreur(Object erreur, bool horsLigne, CleVitrine cle) {
    void reessayer() => ref.invalidate(vitrineProvider(cle));
    if (erreur is VitrineIndisponible) {
      return EmptyState(
        key: const ValueKey<String>('vitrine-indisponible'),
        message: t.vitrine.indisponible,
        icone: AppIcons.creneaux,
        registre: RegistreVide.subi,
      );
    }
    return horsLigne
        ? EtatSansDonnees(
            key: const ValueKey<String>('vitrine-sans-donnees'),
            quoi: t.vitrine.sansDonnees,
            onAction: reessayer,
          )
        : EtatSysteme(
            key: const ValueKey<String>('vitrine-erreur'),
            nature: NatureEtat.echecServeur,
            phrase: t.vitrine.erreur,
            onAction: reessayer,
          );
  }

  Widget? _message() {
    final String? e = _erreur;
    return e == null ? null : _Message(texte: e);
  }

  // --- 1. Le genre, s'il manque ---------------------------------------------

  Widget _pageGenre(_Contexte c) {
    final bool adulte = c.sujet.typePublic == 'adulte';
    final String? genre = c.b.genre;
    return PageParcours(
      numero: c.numero,
      actionFixe: true,
      total: c.total,
      question: c.soi
          ? t.vitrine.genreQuestionSoi
          : t.vitrine.genreQuestion(prenom: c.prenom),
      explication: t.vitrine.genreRaison,
      libelleAction: t.commun.continuer,
      onAction: genre == null ? null : () => unawaited(_envoyerGenre(genre)),
      pourquoiInactif: t.vitrine.genreAttente,
      enCours: _envoi,
      onRetour: _retour,
      onQuitter: _quitter,
      souscription: _message(),
      enfant: ChoiceCardGroup(
        coteACote: true,
        choixEgaux: true,
        autoriserSaisieLibre: false,
        valeurInitiale: genre == null
            ? null
            : ReponseChoix(valeurs: <String>{genre}),
        options: <OptionChoix>[
          OptionChoix(
            valeur: 'female',
            libelle: adulte ? t.vitrine.genreFemme : t.vitrine.genreFille,
            cle: const ValueKey<String>('vitrine-genre-female'),
          ),
          OptionChoix(
            valeur: 'male',
            libelle: adulte ? t.vitrine.genreHomme : t.vitrine.genreGarcon,
            cle: const ValueKey<String>('vitrine-genre-male'),
          ),
        ],
        onChange: (ReponseChoix r) => _changer(
          (BrouillonVitrine b) => b.copie(genre: r.valeurs.firstOrNull),
        ),
      ),
    );
  }

  // --- 2. Les trois jours, un par un ----------------------------------------

  SujetCours _sujetCours(_Contexte c) => SujetCours(
    prenom: c.soi ? null : c.prenom,
    feminin: c.b.genre == 'female',
    adulte: c.sujet.typePublic == 'adulte',
    accorde: _accorde,
  );

  /// Le prix que la direction a accorde a l'eleve, s'il en a un.
  PrixAccorde? get _accorde =>
      ref.read(formatsFoyerProvider).value?[widget.eleveId]?.accorde;

  /// Pas encore choisi : les deux cours, la classe en premier, aucun retenu.
  Widget _pageChoix(_Contexte c) {
    final x = t.choixCours;
    void toucher(FormatCours f) => setState(() => _touche = f);
    final Widget classe = CarteEnClasse(
      sujet: _sujetCours(c),
      retenue: _touche == FormatCours.classe,
      onChoisir: () => toucher(FormatCours.classe),
    );
    final Widget individuel = CarteSurDemande(
      sujet: _sujetCours(c),
      retenue: _touche == FormatCours.individuel,
      onChoisir: () => toucher(FormatCours.individuel),
    );
    return PageParcours(
      numero: c.numero,
      actionFixe: true,
      total: c.total,
      question: c.soi
          ? x.titreMoi
          : x.titre(dePrenom: isolerSens(deDevant(c.prenom))),
      libelleAction: t.commun.continuer,
      onAction: switch (_touche) {
        null => null,
        FormatCours.classe => () => _choisirFormat(FormatCours.classe),
        // Ce qu'il faut savoir avant de demander, puis « Demander ».
        FormatCours.individuel => () => _aller(EtapeVitrine.format),
      },
      pourquoiInactif: x.aChoisir,
      onRetour: _retour,
      onQuitter: _quitter,
      enfant: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints place) =>
            place.maxWidth < 560 * MediaQuery.textScalerOf(context).scale(1)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[classe, Ecart.vMd, individuel],
              )
            : IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(child: classe),
                    Ecart.hMd,
                    Expanded(child: individuel),
                  ],
                ),
              ),
      ),
    );
  }

  /// « Changer » : la classe, ou le cours individuel sur demande.
  Widget _pageFormat(_Contexte c) {
    final x = t.choixCours;
    final bool individuel = _individuel(c.b);
    return PageParcours(
      numero: c.numero,
      actionFixe: true,
      total: c.total,
      question: c.soi
          ? x.titreMoi
          : x.titre(dePrenom: isolerSens(deDevant(c.prenom))),
      libelleAction: individuel ? x.rester : x.demander,
      onAction: () => _choisirFormat(
        individuel ? FormatCours.classe : FormatCours.individuel,
      ),
      onRetour: _retour,
      onQuitter: _quitter,
      enfant: individuel
          ? CarteEnClasse(sujet: _sujetCours(c), retenue: false)
          : FaitsCoursIndividuel(sujet: _sujetCours(c)),
    );
  }

  /// Le choix en cours, en tete des jours, et « Changer ». Rien tant que le
  /// cours individuel n'est pas propose ici.
  Widget _rappelFormat(_Contexte c) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xl),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Text(
            _individuel(c.b) ? t.choixCours.individuel : t.choixCours.enClasse,
            key: const ValueKey<String>('vitrine-format'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        LienFleche(
          key: const ValueKey<String>('vitrine-format-changer'),
          libelle: _individuel(c.b)
              ? t.choixCours.rester
              : t.choixCours.demander,
          onPress: () => _aller(EtapeVitrine.format),
        ),
      ],
    ),
  );

  Widget _pageJours(_Contexte c) {
    final List<int> jours = c.b.jours;
    final bool individuel = _individuel(c.b);
    final int attendus = _nbJours(c.b);
    final int reste = attendus - jours.length;
    final TextTheme textes = Theme.of(context).textTheme;
    return PageParcours(
      numero: c.numero,
      actionFixe: true,
      total: c.total,
      question: individuel
          ? t.choixCours.vosJoursQuestion(n: attendus)
          : t.vitrine.jours1,
      explication: individuel
          ? t.choixCours.vosJoursRaison
          : c.soi
          ? t.vitrine.joursRaisonSoi
          : t.vitrine.joursRaison(prenom: c.prenom),
      libelleAction: t.commun.continuer,
      onAction: reste == 0 ? () => _aller(EtapeVitrine.heure) : null,
      souscription: _message(),
      pourquoiInactif: t.vitrine.joursAttente(n: reste),
      onRetour: _retour,
      onQuitter: _quitter,
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_offre != null) _rappelFormat(c),
          if (jours.isNotEmpty) ...<Widget>[
            Semantics(
              liveRegion: true,
              child: TexteSansCoupure(
                <String>[
                  for (int i = 0; i < jours.length; i++) rangJour(i, jours[i]),
                ].join(' · '),
                key: const ValueKey<String>('vitrine-jours-choisis'),
                style: textes.titleMedium,
              ),
            ),
            Ecart.vXl,
          ],
          // Les sept jours restent visibles et modifiables : on touche un
          // jour pour le choisir, on le retouche pour le retirer.
          ChoiceCardGroup(
            key: ValueKey<String>('vitrine-jours-${jours.join('-')}'),
            compacte: true,
            selectionMultiple: true,
            indicationMultiple: false,
            autoriserSaisieLibre: false,
            valeurInitiale: ReponseChoix(
              valeurs: <String>{for (final int j in jours) '$j'},
            ),
            options: <OptionChoix>[
              for (int j = 1; j <= 7; j++)
                OptionChoix(
                  valeur: '$j',
                  libelle: libelleJourVitrine(j),
                  disponible: reste > 0 || jours.contains(j),
                  raisonIndisponible: individuel
                      ? t.choixCours.joursMax(n: attendus)
                      : t.vitrine.joursMax,
                  cle: ValueKey<String>('vitrine-jour-$j'),
                ),
            ],
            onChange: (ReponseChoix r) => _basculerJour(r.valeurs),
          ),
        ],
      ),
    );
  }

  // --- 3. L'heure, un seul champ --------------------------------------------

  Widget _pageHeure(_Contexte c) => PageParcours(
    numero: c.numero,
    actionFixe: true,
    total: c.total,
    question: t.vitrine.heureQuestion,
    explication: t.vitrine.heureRaison(
      deVille: deDevant(villeDuFuseauLibelle(widget.fuseau)),
    ),
    libelleAction: _individuel(c.b) ? t.commun.continuer : t.vitrine.chercher,
    onAction: c.b.heure == null
        ? null
        : _individuel(c.b)
        ? () => _apresChoix(c.sujet, c.eleve)
        : () => _changer(
            (BrouillonVitrine b) => b.copie(
              choisie: null,
              curseurs: const <String>[],
              pile: <EtapeVitrine>[...b.pile, EtapeVitrine.recherche],
            ),
          ),
    pourquoiInactif: t.vitrine.heureAttente,
    onRetour: _retour,
    onQuitter: _quitter,
    // Le meme champ, au quart d'heure ; le voeu part au serveur avec sa minute.
    enfant: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ChampHeure.minutes(
          libelle: t.vitrine.heureChamp,
          minutes: c.b.minutes,
          indice: t.horairesMinutes.indice,
          erreurIllisible: t.horairesMinutes.invalide,
          libelleMinutes: (int m) => libelleHeureVitrine(m ~/ 60, m % 60),
          onChangeMinutes: (int? m) => _changer(
            (BrouillonVitrine b) => b.copie(
              heure: m == null ? null : m ~/ 60,
              minute: m == null ? 0 : m % 60,
              choisie: null,
            ),
          ),
        ),
        // La liste des enseignants, visible au choix de l'horaire.
        const LienNosEnseignants(),
      ],
    ),
  );

  // --- 4. La recherche, pendant que le serveur range ------------------------

  Widget _corpsRecherche(_Contexte c, {required VoidCallback onTrouve}) {
    final List<LangueCours> lues =
        ref.watch(languesCoursProvider).value ?? const <LangueCours>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: TexteSansCoupure(
            c.soi
                ? t.vitrine.rechercheTitreSoi
                : t.vitrine.rechercheTitre(prenom: c.prenom),
            style:
                Theme.of(context).textTheme.headlineSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vXl,
        RechercheVitrine(
          cle: _cleVoeu(c.b),
          prenom: c.prenom,
          soi: c.soi,
          jours: c.b.jours,
          heure: libelleHeureVitrine(c.b.heure ?? 0, c.b.minute),
          langue: nomLangueVitrine(widget.langue, lues),
          tranche: widget.tranche,
          onTrouve: onTrouve,
        ),
      ],
    );
  }

  Widget _pageRecherche(_Contexte c) => PageEtape(
    numero: c.numero,
    total: c.total,
    colonneLarge: true,
    onRetour: _retour,
    onQuitter: _quitter,
    child: _corpsRecherche(
      c,
      onTrouve: () {
        if (_b.courante == EtapeVitrine.recherche) {
          _remplacer(EtapeVitrine.places);
        }
      },
    ),
  );

  // --- 5. Les places ----------------------------------------------------------

  /// La ligne « Filles de 6 a 9 ans, en francais · heures de Paris ». Elle ne
  /// dit que ce qui est vrai de tous les horaires de la page.
  String _sousTitre(List<CarteVitrine> cartes) {
    final List<LangueCours> lues =
        ref.watch(languesCoursProvider).value ?? const <LangueCours>[];
    final String? langue = nomLangueVitrine(
      langueCommune(cartes, widget.langue),
      lues,
    );
    final String? public = phrasePublic(coteCommun(cartes));
    final String? tranche = widget.tranche;
    final String premiere = public == null
        ? (tranche ?? '')
        : tranche == null
        ? public
        : t.vitrine.publicDe(public: public, tranche: tranche);
    return <String>[
      joindre(<String>[
        if (premiere.isNotEmpty) premiere,
        if (langue != null)
          premiere.isEmpty
              ? t.vitrine.enLangue(langue: langue)
              : minuscule(t.vitrine.enLangue(langue: langue)),
      ]),
      t.vitrine.heuresDe(
        deVille: deDevant(villeDuFuseauLibelle(widget.fuseau)),
      ),
    ].where((String x) => x.isNotEmpty).join(' · ');
  }

  /// Le genre de la classe d'une carte, quand la carte le connait (le filtre de
  /// « Nos enseignants »).
  static String? _genreDe(CarteVitrine? carte) => switch (carte?.cote) {
    CoteVitrine.filles || CoteVitrine.femmes => 'female',
    CoteVitrine.garcons || CoteVitrine.hommes => 'male',
    _ => null,
  };

  /// « Nos enseignants » par-dessus le parcours (push, jamais go : le retour
  /// depile et retrouve la carte choisie et le brouillon). Le genre de la
  /// classe est pose quand la carte le connait.
  void _ouvrirEnseignants(CarteVitrine carte) =>
      ouvrirNosEnseignants(context, genre: _genreDe(carte));

  Widget _pageListe(
    _Contexte c, {
    required String question,
    required List<CarteVitrine> cartes,
    required Widget? avant,
    required Widget? apres,
  }) {
    final TextTheme textes = Theme.of(context).textTheme;
    final CarteVitrine? choisie = c.b.choisie;
    final bool choisieVue =
        choisie != null &&
        cartes.any((CarteVitrine k) => k.jeton == choisie.jeton);
    return PageParcours(
      numero: c.numero,
      actionFixe: true,
      total: c.total,
      colonneLarge: true,
      question: question,
      explication: cartes.isEmpty ? null : _sousTitre(cartes),
      libelleAction: t.vitrine.choisir,
      onAction: choisieVue && !c.horsLigne
          ? () => _apresChoix(c.sujet, c.eleve)
          : null,
      pourquoiInactif: c.horsLigne
          ? t.vitrine.attenteReseau
          : t.vitrine.placesAttente,
      onRetour: _retour,
      onQuitter: _quitter,
      souscription: _message(),
      enfant: Column(
        key: const ValueKey<String>('vitrine-contenu'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // La liste, en haut des places, visible sans defiler ; une fois la
          // carte choisie, son propre lien (« N enseignantes disponibles ») la
          // remplace : jamais deux liens vers la meme liste.
          if (choisie == null) ...<Widget>[
            const LienNosEnseignants(),
            Ecart.vMd,
          ],
          if (avant != null) ...<Widget>[avant, Ecart.vLg],
          GrilleVitrine(
            cartes: cartes,
            choisie: choisie?.jeton,
            tranche: widget.tranche,
            adulte: c.sujet.typePublic == 'adulte',
            accorde: _accorde,
            onChoisir: (CarteVitrine k) =>
                _changer((BrouillonVitrine b) => b.copie(choisie: k)),
            ouvrirEnseignants: _ouvrirEnseignants,
          ),
          if (apres != null) ...<Widget>[Ecart.vLg, apres],
          if (cartes.isEmpty)
            Text(t.vitrine.autresAucune, style: textes.bodyMedium),
        ],
      ),
    );
  }

  Widget _pagePlaces(_Contexte c) {
    final CleVitrine cle = _cleVoeu(c.b);
    final AsyncValue<PageVitrine> lu = ref.watch(vitrineProvider(cle));
    if (!lu.hasValue || cle.voeu == null) {
      // Une lecture perdue (relance de l'application) : la recherche reprend.
      return PageEtape(
        numero: c.numero,
        total: c.total,
        colonneLarge: true,
        onRetour: _retour,
        onQuitter: _quitter,
        child: cle.voeu == null
            ? Text(t.vitrine.refus.creneauManquant)
            : _corpsRecherche(c, onTrouve: () => setState(() {})),
      );
    }
    final PageVitrine page = lu.requireValue;
    final List<CarteVitrine> cartes = page.cartes;
    final TextTheme textes = Theme.of(context).textTheme;
    if (cartes.isEmpty) {
      return PageParcours(
        numero: c.numero,
        actionFixe: true,
        total: c.total,
        question: c.soi
            ? t.vitrine.placesTitreSoi
            : t.vitrine.placesTitre(prenom: c.prenom),
        libelleAction: t.vitrine.choisir,
        onAction: null,
        pourquoiInactif: t.vitrine.videDetail,
        onRetour: _retour,
        onQuitter: _quitter,
        enfant: EmptyState(
          key: const ValueKey<String>('vitrine-vide'),
          message: t.vitrine.videTitre,
          icone: AppIcons.creneaux,
          registre: RegistreVide.subi,
        ),
      );
    }
    final int heure = c.b.heure ?? 0;
    final int minute = c.b.minute;
    final bool aLHeure = cartes.any(
      (CarteVitrine k) => k.creneaux.any(
        (CreneauVitrine x) => x.heure == heure && x.minute == minute,
      ),
    );
    final String? curseur = page.curseurSuivant;
    return _pageListe(
      c,
      question: c.soi
          ? t.vitrine.placesTitreSoi
          : t.vitrine.placesTitre(prenom: c.prenom),
      cartes: cartes,
      avant: aLHeure
          ? null
          : Text(
              t.vitrine.placesProches(
                heure: libelleHeureVitrine(heure, minute),
              ),
              key: const ValueKey<String>('vitrine-proches'),
              style: textes.titleSmall,
            ),
      apres: curseur == null
          ? null
          : LienFleche(
              key: const ValueKey<String>('vitrine-voir-autres'),
              libelle: t.vitrine.voirAutres,
              alignerEnDebut: true,
              onPress: () => _changer(
                (BrouillonVitrine b) => b.copie(
                  curseurs: <String>[curseur],
                  pile: <EtapeVitrine>[...b.pile, EtapeVitrine.autres],
                ),
              ),
            ),
    );
  }

  // --- 5 bis. D'autres places ------------------------------------------------

  Widget _pageAutres(_Contexte c) {
    final CleVitrine cle = _cleVoeu(c.b);
    final List<CarteVitrine> cartes = <CarteVitrine>[];
    bool enCours = false;
    bool echec = false;
    String? suivant;
    for (final String curseur in c.b.curseurs) {
      final AsyncValue<PageVitrine> p = ref.watch(
        vitrineSuiteProvider(CleSuiteVitrine(lecture: cle, curseur: curseur)),
      );
      if (p.hasValue) {
        cartes.addAll(p.requireValue.cartes);
        suivant = p.requireValue.curseurSuivant;
      } else if (p.hasError && !p.isLoading) {
        echec = true;
      } else {
        enCours = true;
      }
    }
    final TextTheme textes = Theme.of(context).textTheme;
    final String? prochain = suivant;
    final Widget? apres = enCours
        ? const Skeleton.liste(lignes: 2)
        : echec
        ? EtatSysteme(
            nature: NatureEtat.echecServeur,
            phrase: t.vitrine.erreur,
            onAction: () => ref.invalidate(vitrineSuiteProvider),
          )
        : prochain != null
        ? LienFleche(
            key: const ValueKey<String>('vitrine-voir-autres'),
            libelle: t.vitrine.voirAutres,
            alignerEnDebut: true,
            onPress: () => _changer(
              (BrouillonVitrine b) =>
                  b.copie(curseurs: <String>[...b.curseurs, prochain]),
            ),
          )
        : cartes.isEmpty
        ? null
        : Text(t.vitrine.autresFin, style: textes.bodyMedium);
    return _pageListe(
      c,
      question: c.soi
          ? t.vitrine.autresTitreSoi
          : t.vitrine.autresTitre(prenom: c.prenom),
      cartes: enCours && cartes.isEmpty ? const <CarteVitrine>[] : cartes,
      avant: Text(t.vitrine.autresDetail, style: textes.bodyMedium),
      apres: apres,
    );
  }

  // --- 6. La photo, si elle manque ------------------------------------------

  Widget _pagePhoto(_Contexte c) {
    final EleveDuFoyer? eleve = c.eleve;
    final AsyncValue<List<EleveDuFoyer>> liste = ref.watch(
      elevesDuFoyerProvider,
    );
    final bool lu = liste.hasValue || (c.soi && liste.hasError);
    // H19-F (S1-05) : pour soi, hors de la liste du foyer, la photo se pose
    // ici meme (sa propre photo), et la lecture de sa photo dit si elle est
    // posee. La fiche de la famille changeait d'espace sous le parcours.
    final bool posee =
        eleve?.cleAvatar != null ||
        (c.soi &&
            eleve == null &&
            ref.watch(photoPersonneProvider(widget.eleveId)).value != null);
    return PageParcours(
      numero: c.numero,
      actionFixe: true,
      total: c.total,
      question: c.soi
          ? t.vitrine.photoQuestionSoi
          : t.vitrine.photoQuestion(dePrenom: deDevant(c.prenom)),
      explication: t.vitrine.photoRaison,
      libelleAction: t.commun.continuer,
      onAction: posee ? () => _aller(EtapeVitrine.verifier) : null,
      pourquoiInactif: t.vitrine.photoAttente,
      onRetour: _retour,
      onQuitter: _quitter,
      souscription: _message(),
      enfant: eleve != null
          ? EditeurPhotoEleve(profil: ProfilEleveFoyer.depuis(eleve))
          : !lu
          ? const Skeleton.liste(lignes: 2)
          : c.soi
          ? EditeurPhotoEleve(
              profil: ProfilEleveFoyer(
                eleveId: widget.eleveId,
                prenom: c.prenom,
                nature: NatureProfilEleve.titulaire,
                mode: InterfaceMode.standard,
                camera: CameraPolicy.allowed,
              ),
            )
          // Un profil hors de la liste du foyer : sa fiche porte la photo.
          // On y va par-dessus le parcours, qui reste derriere.
          : LienFleche(
              libelle: c.soi
                  ? t.vitrine.prerequis.photoSoi
                  : t.vitrine.prerequis.photo(prenom: c.prenom),
              alignerEnDebut: true,
              onPress: () => GoRouter.of(
                context,
              ).push(Routes.ficheEleveSousPage(widget.eleveId, 'informations')),
            ),
    );
  }

  // --- 7. Verifier et envoyer ------------------------------------------------

  Widget _pageVerifierIndividuel(_Contexte c) {
    final x = t.choixCours;
    final OffreIndividuelle? o = _offre;
    final VoeuVitrine? voeu = c.b.voeu(widget.fuseau, attendus: _nbJours(c.b));
    final String? langue = nomLangueVitrine(
      widget.langue,
      ref.watch(languesCoursProvider).value ?? const <LangueCours>[],
    );
    return PageParcours(
      numero: c.numero,
      actionFixe: true,
      total: c.total,
      question: t.vitrine.verifierQuestion,
      explication: x.chercheDetail,
      libelleAction: t.vitrine.envoyer,
      onAction: voeu == null || o == null || c.horsLigne
          ? null
          : () => unawaited(_demander(voeu, c.prenom)),
      pourquoiInactif: c.horsLigne
          ? t.vitrine.attenteReseau
          : t.vitrine.heureAttente,
      enCours: _envoi,
      onRetour: _retour,
      onQuitter: _quitter,
      souscription: _message(),
      enfant: CarteLignes(
        key: const ValueKey<String>('vitrine-recap'),
        lignes: <Widget>[
          _Ligne(cle: t.vitrine.recapEleve, valeur: c.prenom),
          _Ligne(cle: x.recapFormat, valeur: x.recapIndividuel),
          if (voeu != null)
            _Ligne(
              cle: t.vitrine.recapCreneau,
              valeur: t.vitrine.creneauTexte(
                jours: <String>[
                  for (final CreneauVoeu v in voeu.creneaux)
                    libelleJourVitrine(v.jour),
                ].join(t.vitrine.virgule),
                heure: libelleHeureVitrine(c.b.heure!, c.b.minute),
              ),
            ),
          if (langue != null)
            _Ligne(cle: t.vitrine.recapLangue, valeur: langue),
          if (o != null)
            _Ligne(
              cle: x.recapSeances,
              valeur: x.seances(
                n: o.seancesParSemaine,
                minutes: o.dureeMinutes,
              ),
            ),
          if (o != null && !VersionMagasin.active)
            _Ligne(cle: x.recapPrix, valeur: _prixRecap(c, o)),
        ],
      ),
    );
  }

  /// Le prix que la famille paiera ; ensuite, le prix public s'il change.
  String _prixRecap(_Contexte c, OffreIndividuelle o) {
    final ({String prix, String? ensuite}) p = phrasesPrix(
      o.prix.pour(adulte: c.sujet.typePublic == 'adulte'),
      accorde: _accorde,
      format: FormatCours.individuel,
    );
    return <String>[p.prix, ?p.ensuite].join('\n');
  }

  Widget _pageVerifier(_Contexte c) {
    if (_individuel(c.b)) return _pageVerifierIndividuel(c);
    final CarteVitrine? carte = c.b.choisie;
    final List<LangueCours> lues =
        ref.watch(languesCoursProvider).value ?? const <LangueCours>[];
    final String? langue = nomLangueVitrine(
      carte?.langue ?? widget.langue,
      lues,
    );
    final String? public = phrasePublic(carte?.cote);
    final String? tranche = widget.tranche;
    final String? classe = public == null
        ? (tranche == null ? null : majuscule(tranche))
        : tranche == null
        ? public
        : t.vitrine.publicDe(public: public, tranche: tranche);
    return PageParcours(
      numero: c.numero,
      actionFixe: true,
      total: c.total,
      question: t.vitrine.verifierQuestion,
      explication: t.vitrine.verifierRaison,
      libelleAction: t.vitrine.envoyer,
      onAction: carte == null || c.horsLigne
          ? null
          : () => unawaited(_envoyer(carte, c.prenom)),
      pourquoiInactif: c.horsLigne
          ? t.vitrine.attenteReseau
          : t.vitrine.placesAttente,
      enCours: _envoi,
      onRetour: _retour,
      onQuitter: _quitter,
      souscription: _message(),
      enfant: CarteLignes(
        key: const ValueKey<String>('vitrine-recap'),
        lignes: <Widget>[
          _Ligne(cle: t.vitrine.recapEleve, valeur: c.prenom),
          if (carte != null)
            _Ligne(cle: t.vitrine.recapCreneau, valeur: creneauDeCarte(carte)),
          if (langue != null)
            _Ligne(cle: t.vitrine.recapLangue, valeur: langue),
          _Ligne(
            cle: t.vitrine.recapClasse,
            valeur: classeEtTaille(
              classe,
              regles: ref.watch(reglesAcademieProvider).value,
              adulte: c.sujet.typePublic == 'adulte',
              ouverte: carte?.sorte == SorteCarteVitrine.classe,
              peutEtreMixte: peutEtreMixte(
                carte,
                adulte: c.sujet.typePublic == 'adulte',
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- 8. Demande envoyee ------------------------------------------------------

  Widget _pageEnvoyee(_Contexte c) {
    final SuiviAttente? s = _suivi;
    bool fait(int n) =>
        s != null &&
        s.etapes.length >= n &&
        s.etape(n).etat == EtatEtapeAttente.fait;
    final List<(String, bool)> etapes = <(String, bool)>[
      (t.vitrine.suite.recue, true),
      if (_individuel(c.b))
        (t.choixCours.suiteCree, fait(4))
      else ...<(String, bool)>[
        (t.vitrine.suite.confirmee, fait(3)),
        (t.vitrine.suite.enseignant, fait(4)),
      ],
      if (!VersionMagasin.active) (t.vitrine.suite.mois, fait(5)),
      (t.vitrine.suite.pret, fait(5)),
    ];
    final int enCours = etapes.indexWhere(((String, bool) e) => !e.$2);
    final bool peutChanger = !fait(3);
    final CarteVitrine? carte = c.b.choisie;
    return PageParcours(
      numero: c.total,
      actionFixe: true,
      total: c.total,
      question: t.vitrine.envoyeeTitre,
      explication: t.vitrine.envoyeeDetail,
      libelleAction: t.vitrine.retourAccueil,
      onAction: widget.onQuitter,
      onRetour: _quitter,
      onQuitter: _quitter,
      enfant: Column(
        key: const ValueKey<String>('vitrine-envoyee'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (carte != null) ...<Widget>[
            CarteLignes(
              lignes: <Widget>[
                _Ligne(
                  cle: t.vitrine.recapCreneau,
                  valeur: creneauDeCarte(carte),
                ),
              ],
            ),
            Ecart.vLg,
          ],
          CarteLignes(
            key: const ValueKey<String>('vitrine-suite'),
            lignes: <Widget>[
              for (int i = 0; i < etapes.length; i++)
                _Ligne(
                  cle: etapes[i].$1,
                  valeur: etapes[i].$2
                      ? t.vitrine.suiteFait
                      : i == enCours
                      ? t.vitrine.suiteEnCours
                      : t.vitrine.suiteAVenir,
                  valeurForte: i == enCours,
                ),
            ],
          ),
          if (peutChanger) ...<Widget>[
            Ecart.vLg,
            LienFleche(
              key: const ValueKey<String>('vitrine-changer'),
              libelle: t.vitrine.changerChoix,
              alignerEnDebut: true,
              onPress: () => _changer(
                (BrouillonVitrine b) => b.copie(
                  pile: <EtapeVitrine>[
                    EtapeVitrine.jours,
                    EtapeVitrine.heure,
                    if (!_individuel(b)) EtapeVitrine.places,
                  ],
                ),
              ),
            ),
          ],
          // La liste, dans le suivi de la demande.
          LienNosEnseignants(genre: _genreDe(carte)),
        ],
      ),
    );
  }
}

/// Ce que chaque etape lit.
class _Contexte {
  const _Contexte({
    required this.b,
    required this.sujet,
    required this.prenom,
    required this.soi,
    required this.numero,
    required this.total,
    required this.horsLigne,
    required this.eleve,
  });

  final BrouillonVitrine b;
  final SujetVitrine sujet;
  final String prenom;

  /// Vrai quand l'eleve est la personne qui regarde.
  final bool soi;
  final int numero;
  final int total;
  final bool horsLigne;
  final EleveDuFoyer? eleve;
}

/// Une ligne cle et valeur d'une [CarteLignes], a la marge de la carte.
class _Ligne extends StatelessWidget {
  const _Ligne({
    required this.cle,
    required this.valeur,
    this.valeurForte = false,
  });

  final String cle;
  final String valeur;
  final bool valeurForte;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    child: LigneCleValeur(cle: cle, valeur: valeur, valeurForte: valeurForte),
  );
}

/// Un refus ou un echec, dit en une phrase au-dessus du bouton.
class _Message extends StatelessWidget {
  const _Message({required this.texte});

  final String texte;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Semantics(
      liveRegion: true,
      child: TexteSansCoupure(
        texte,
        key: const ValueKey<String>('vitrine-message'),
        style: palette.inkAlert.applyTo(
          Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
        ),
      ),
    );
  }
}

/// Ce que le parcours ne regle pas sur place, dit une fois, avec le geste.
class _Bloque extends StatelessWidget {
  const _Bloque({
    required this.texte,
    required this.dette,
    required this.onPaiements,
  });

  final String texte;
  final bool dette;
  final VoidCallback onPaiements;

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey<String>('vitrine-prerequis'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Semantics(
        liveRegion: true,
        child: Text(texte, style: Theme.of(context).textTheme.bodyLarge),
      ),
      if (dette) ...<Widget>[
        Ecart.vLg,
        ActionPrincipale(
          libelle: t.vitrine.prerequis.detteAction,
          niveau: NiveauAction.secondaire,
          pleineLargeur: false,
          onPress: onPaiements,
        ),
      ],
    ],
  );
}
