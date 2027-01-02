import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show ClipOp;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/livres_classe/bouches_donnees.g.dart';
import '../../core/livres_classe/jeu_points_donnees.g.dart';
import '../../core/livres_classe/lettres_du_jeu.dart' show lettresDeLaLecon;
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/partie_en_salle.dart';
import '../../core/livres_classe/partie_lettres.dart' show sansVoyelle;
import '../../core/livres_classe/partie_points.dart';
import '../../core/livres_classe/partie_une_lettre.dart';
import '../../core/son_du_jeu/lecteur_du_jeu.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/pressable.dart';
import 'bouton_du_son.dart';
import 'choix_etape.dart';
import 'histoire_points.dart';
import 'jeu_lettres.dart';
import 'moteur_points.dart';
import 'peintre_page_livre.dart';
import 'personnages_points.dart';
import 'plan_points.dart';
import 'reponse_du_jeu.dart';
import 'scene_points.dart';
import 'suivi_du_jeu.dart';
import 'trace_lettre.dart';
import 'voix_du_jeu.dart';

enum _Moment { debut, attendre, jouer, fin }

/// Une lettre, en six etapes : ses points, son nom et d'ou elle sort, toute
/// seule, dans un mot, ecrite du doigt, dans de vrais mots (directeur,
/// 02/01/2027). Le meme decor, les memes personnages que les autres jeux.
class JeuUneLettre extends ConsumerStatefulWidget {
  /// Cree le jeu de [lettre].
  const JeuUneLettre({
    required this.age,
    required this.lettre,
    required this.palette,
    required this.marges,
    required this.dessins,
    required this.entete,
    required this.boutons,
    required this.etape,
    super.key,
    this.hasard,
    this.salle,
  });

  /// Dans la salle : l'enseignant joue, et la classe regarde.
  final JeuDeLaSalle? salle;

  /// Sa place parmi les autres lettres.
  final EtapeDuJeu etape;

  /// L'age choisi dans le livre.
  final AgeLivre age;

  /// La lettre.
  final String lettre;

  /// Les couleurs de l'age.
  final AppPaletteJeu palette;

  /// Ce que le systeme garde autour de la scene.
  final EdgeInsets marges;

  /// Bilal et Khadija.
  final LivreLu dessins;

  /// La barre du haut, avec ce titre.
  final Widget Function(PlanPoints plan, String titre) entete;

  /// Les boutons, a leur place.
  final Widget Function(PlanPoints plan, List<ActionPrincipale> boutons)
  boutons;

  /// Le hasard, pour les essais.
  final math.Random? hasard;

  /// La cle de « Montre-moi ».
  static const Key montrerKey = ValueKey<String>('jeu-une-lettre-montrer');

  /// Oublie les parties commencees (essais).
  @visibleForTesting
  static void oublier() => _JeuUneLettreEtat._commencees.clear();

  @override
  ConsumerState<JeuUneLettre> createState() => _JeuUneLettreEtat();
}

class _JeuUneLettreEtat extends ConsumerState<JeuUneLettre>
    with Enchainement<JeuUneLettre> {
  static final Map<String, PartieUneLettre> _commencees =
      <String, PartieUneLettre>{};

  late final VoixDuJeu _voix = VoixDuJeu(
    ref.read(lecteurDuJeuProvider)(),
    salle: widget.salle,
  );
  late PartieUneLettre _partie;
  SuiviDuJeu? _suivi;

  PlanPoints? _plan;
  double _agrandi = 1;
  MoteurPoints? _mer;

  _Moment _moment = _Moment.debut;
  RepliquePoints? _replique;
  String? _consigne;

  /// L'etape deja presentee.
  EtapeLettre? _presentee;

  /// Vrai pendant que la lettre s'ecrit toute seule.
  bool _demo = false;
  int _montrer = 0;
  int? _montree;
  int? _refusee;
  int _refus = 0;
  int _bravos = 0;
  int _tour = 0;
  bool _rattrape = false;
  bool _coupeAvant = false;
  Timer? _minuteur;
  Timer? _rappel;
  Completer<void>? _attente;

  bool get _regarde => _suivi?.regarde ?? false;
  bool get _tu => widget.age != AgeLivre.adultes;
  bool get _enfant => widget.age == AgeLivre.enfants;

  Traductions$livresClasse$uneLettre$fr get _t => t.livresClasse.uneLettre;

  String _dis(
    String Function(Traductions$livresClasse$uneLettre$tu$fr) tu,
    String Function(Traductions$livresClasse$uneLettre$vous$fr) vous,
  ) => _tu ? tu(_t.tu) : vous(_t.vous);

  String get _laVoila => _tu
      ? t.livresClasse.jeuLettres.tu.laVoila
      : t.livresClasse.jeuLettres.vous.laVoila;

  /// « Elle sort du milieu de la gorge. »
  String get _lieu => _t.lieux[lieuDe(widget.lettre).name] ?? '';

  bool get _seule => sansSuite.contains(widget.lettre);

  @override
  void initState() {
    super.initState();
    _voix.addListener(_surLeSon);
    final JeuDeLaSalle? salle = widget.salle;
    final PartieUneLettre? avant = salle == null
        ? _commencees[widget.lettre]
        : null;
    final bool reprise = avant != null && avant.enCours;
    _partie = reprise ? avant : _neuve();
    _replique = RepliquePoints(
      QuiPoints.khadija,
      reprise
          ? t.livresClasse.jeuLettres.reprise
          : _dis((x) => x.regarde, (x) => x.regarde),
      pose: DessinJeu.khadijaMontre,
    );
    if (salle != null) {
      _suivi = SuiviDuJeu(
        salle,
        refaire: _refaire,
        presser: _presser,
        rattraper: ({required bool enCours}) => _rattrape = enCours,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _suivi?.preparer();
      _coupeAvant = _voix.coupe;
      _voix.preparer(_phrases, <String>{
        widget.lettre,
        for (final QuestionDeLettre q in _partie.questions)
          if (q.entendue.isNotEmpty) q.entendue,
      });
      unawaited(_dire(_replique!.qui, _replique!.texte));
      _suivi?.suivre();
    });
  }

  /// Tout ce que cette lettre peut dire.
  List<String> get _phrases {
    final Traductions$livresClasse$jeuPoints$enfant$fr e =
        t.livresClasse.jeuPoints.enfant;
    return <String>[
      _dis((x) => x.regarde, (x) => x.regarde),
      _dis((x) => x.estCe, (x) => x.estCe),
      _dis((x) => x.trouve, (x) => x.trouve),
      _trouveDansLeMot,
      _dis((x) => x.voirTrait, (x) => x.voirTrait),
      _dis((x) => x.trace, (x) => x.trace),
      _dis((x) => x.traceDEncore, (x) => x.traceDEncore),
      _dis((x) => x.poserPoints, (x) => x.poserPoints),
      _dis((x) => x.dansLeMot, (x) => x.dansLeMot),
      _dis((x) => x.pasCa, (x) => x.pasCa),
      _dis((x) => x.fini, (x) => x.fini),
      _t.combien,
      _t.ou,
      if (_seule) _t.sansSuite else _t.change,
      _lieu,
      _laVoila,
      for (final PlaceDansLeMot p in PlaceDansLeMot.values) _placeEnMots(p),
      if (_enfant) ...<String>[e.bravo, e.exactement, e.oeil],
    ];
  }

  String get _trouveDansLeMot => _seule
      ? _dis((x) => x.trouveAttachee, (x) => x.trouveAttachee)
      : _dis((x) => x.trouveMilieu, (x) => x.trouveMilieu);

  String _placeEnMots(PlaceDansLeMot p) => switch (p) {
    PlaceDansLeMot.debut => _seule ? _t.touteSeule : _t.auDebut,
    PlaceDansLeMot.milieu => _t.auMilieu,
    PlaceDansLeMot.fin => _t.aLaFin,
    PlaceDansLeMot.attachee => _t.estAttachee,
  };

  PartieUneLettre _neuve() => switch (widget.salle?.partie.value) {
    final PartieEnSalle p => PartieUneLettre(
      widget.lettre,
      hasard: HasardPartage(p.graine),
    ),
    null => _commencees[widget.lettre] = PartieUneLettre(
      widget.lettre,
      hasard: widget.hasard,
    ),
  };

  @override
  void dispose() {
    _tour++;
    _suivi?.fermer();
    _minuteur?.cancel();
    _rappel?.cancel();
    _voix
      ..removeListener(_surLeSon)
      ..dispose();
    _mer?.dispose();
    super.dispose();
  }

  // ───────── La classe ─────────

  bool _refaire(GesteDeJeu g) {
    switch (g.nom) {
      case NomDuGeste.avancer:
        if (_moment != _Moment.debut) return false;
        _avancer();
      case NomDuGeste.toucher:
        if (_moment != _Moment.jouer) return false;
        if (g.valeurs case <int>[final int i]
            when i >= 0 && i < _partie.question!.choix.length) {
          _toucher(i);
        }
      case NomDuGeste.reecouter:
        if (_moment != _Moment.jouer) return false;
        _reecouter();
      case NomDuGeste.suite:
      case NomDuGeste.poser:
        break;
    }
    return true;
  }

  void _presser() {
    _minuteur?.cancel();
    final Completer<void>? c = _attente;
    if (c != null && !c.isCompleted) c.complete();
  }

  // ───────── La voix ─────────

  Future<void> _dire(QuiPoints qui, String texte) async =>
      _rattrape ? null : await _voix.dire(qui, texte);

  Future<void> _parler(QuiPoints qui, String texte, DessinJeu pose) {
    setState(() => _replique = RepliquePoints(qui, texte, pose: pose));
    return _dire(qui, texte);
  }

  void _surLeSon() {
    if (!mounted) return;
    setState(() {
      if (_moment == _Moment.jouer) _consigne = _consigneDe(_partie.question!);
    });
    final bool remis = _coupeAvant && !_voix.coupe;
    _coupeAvant = _voix.coupe;
    if (remis &&
        _moment == _Moment.jouer &&
        _partie.question!.genre == GenreQuestion.ouiNon) {
      unawaited(_nommer());
    }
  }

  /// Le nom se dit ; sans le son, il s'ecrit.
  Future<void> _nommer({bool toutDeSuite = false}) async {
    if (_rattrape) return;
    final QuestionDeLettre q = _partie.question!;
    final FinDuSon fin = await _voix.nommer(
      q.entendue,
      toutDeSuite: toutDeSuite,
    );
    if (fin != FinDuSon.absent || !mounted) return;
    if (_moment != _Moment.jouer || _partie.question != q) return;
    setState(() => _consigne = _sansSon(q.entendue));
  }

  String _sansSon(String lettre) => _dis(
    (x) => x.estCeSansSon(nom: nomDe(lettre)),
    (x) => x.estCeSansSon(nom: nomDe(lettre)),
  );

  void _reecouter() {
    if (_moment != _Moment.jouer) return;
    _suivi?.dire(const GesteDeJeu(NomDuGeste.reecouter));
    setState(() => _replique = null);
    unawaited(_nommer(toutDeSuite: true));
  }

  /// Un eleve qui ne touche rien entend la consigne, une fois.
  void _rappeler() {
    _rappel?.cancel();
    final QuestionDeLettre? q = _partie.question;
    _rappel = Timer(AppMouvement.jeuConsigne, () async {
      if (_rattrape || _moment != _Moment.jouer) return;
      if (_partie.question != q || _consigne == null) return;
      if (_voix.parle || _replique != null) return _rappeler();
      await _voix.dire(QuiPoints.khadija, _consigne!);
      if (!mounted || _moment != _Moment.jouer || _partie.question != q) return;
      if (q!.genre == GenreQuestion.ouiNon) await _nommer();
    });
  }

  // ───────── Le deroule ─────────

  void _avancer() {
    _suivi?.dire(const GesteDeJeu(NomDuGeste.avancer));
    // La premiere presentation vient d'etre lue : on l'a sous les yeux.
    if (_partie.question?.etape == EtapeLettre.points) {
      _presentee = EtapeLettre.points;
    }
    unawaited(_poser());
  }

  Future<bool> _laisser(Duration duree, [Future<void>? voix]) async {
    final int tour = _tour;
    final Completer<void> c = _attente = Completer<void>();
    void finir() {
      if (!c.isCompleted) c.complete();
    }

    _minuteur?.cancel();
    _minuteur = Timer(duree, () {
      if (voix == null || tour != _tour) return finir();
      unawaited(voix.whenComplete(finir));
    });
    await c.future;
    return mounted && tour == _tour;
  }

  Future<void> _poser() async {
    final int tour = ++_tour;
    final QuestionDeLettre? q = _partie.question;
    if (q == null) return _finir();
    setState(() {
      _montree = _refusee = null;
      _consigne = null;
      _moment = _Moment.attendre;
      _replique = null;
    });
    if (_presentee != q.etape) {
      _presentee = q.etape;
      if (!await _presenter(q.etape) || tour != _tour) return;
    }
    setState(() {
      _demo = false;
      _moment = _Moment.jouer;
      _replique = null;
      _consigne = _consigneDe(q);
    });
    _rappeler();
    if (q.genre == GenreQuestion.ouiNon) {
      await _nommer();
    } else {
      unawaited(_dire(QuiPoints.khadija, _consigne!));
    }
  }

  /// Ce qu'on montre avant de demander. Faux : on est parti.
  Future<bool> _presenter(EtapeLettre e) async {
    switch (e) {
      case EtapeLettre.points:
      case EtapeLettre.seule:
      case EtapeLettre.mots:
        return true;
      case EtapeLettre.son:
        final Future<void> dit =
            _parler(QuiPoints.khadija, _lieu, DessinJeu.khadijaMontre).then((
              _,
            ) async {
              if (!_rattrape) await _voix.nommer(widget.lettre);
            });
        return _laisser(AppMouvement.jeuParole, dit);
      case EtapeLettre.formes:
        final Future<void> dit = _parler(
          QuiPoints.bilal,
          _seule ? _t.sansSuite : _t.change,
          DessinJeu.bilalMontre,
        );
        return _laisser(AppMouvement.jeuParole, dit);
      case EtapeLettre.ecrire:
        final int traits =
            _partie.question!.choix.length - (_partie.forme.nombre > 0 ? 1 : 0);
        setState(() => _demo = true);
        final Future<void> dit = _parler(
          QuiPoints.khadija,
          _dis((x) => x.voirTrait, (x) => x.voirTrait),
          DessinJeu.khadijaMontre,
        );
        return _laisser(
          AppMouvement.jeuEnvol * traits + AppMouvement.jeuRefus,
          dit,
        );
    }
  }

  String _consigneDe(QuestionDeLettre q) => switch (q.genre) {
    GenreQuestion.nombre => _t.combien,
    GenreQuestion.zone => _t.ou,
    GenreQuestion.ouiNon =>
      _voix.coupe || _voix.sansBruit
          ? _sansSon(q.entendue)
          : _dis((x) => x.estCe, (x) => x.estCe),
    GenreQuestion.trouver =>
      q.etape == EtapeLettre.formes
          ? _trouveDansLeMot
          : _dis((x) => x.trouve, (x) => x.trouve),
    GenreQuestion.place => _placeEnMots(q.place!),
    GenreQuestion.tracer =>
      q.choix[_partie.entiere ? 0 : _partie.reponse] == 'points'
          ? _dis((x) => x.poserPoints, (x) => x.poserPoints)
          : _partie.trouves.isEmpty
          ? _dis((x) => x.trace, (x) => x.trace)
          : _dis((x) => x.traceDEncore, (x) => x.traceDEncore),
    GenreQuestion.dansLeMot => _dis((x) => x.dansLeMot, (x) => x.dansLeMot),
  };

  void _toucher(int i) {
    if (_moment != _Moment.jouer || _partie.trouves.contains(i)) return;
    final QuestionDeLettre q = _partie.question!;
    _suivi?.dire(GesteDeJeu(NomDuGeste.toucher, valeurs: <int>[i]));
    _rappel?.cancel();
    if (_partie.toucher(i)) {
      setState(() {
        _montree = _refusee = null;
        _replique = null;
        if (!_partie.entiere) _consigne = _consigneDe(q);
      });
      if (_partie.entiere) {
        unawaited(_reussir(q));
      } else {
        if (q.genre == GenreQuestion.tracer) {
          unawaited(_dire(QuiPoints.khadija, _consigne!));
        }
        _rappeler();
      }
      return;
    }
    final bool aide = _partie.erreurs >= 2 || q.choix.length == 2;
    setState(() {
      _refusee = i;
      _refus++;
      if (aide) _montree = _partie.reponse;
    });
    unawaited(_corriger(aide: aide, q: q));
  }

  /// Jamais « rate » : une phrase dit quoi faire.
  Future<void> _corriger({
    required bool aide,
    required QuestionDeLettre q,
  }) async {
    final int refus = _refus;
    final bool montre = aide && q.choix.length > 2;
    final Future<void> dit = montre
        ? _parler(QuiPoints.khadija, _laVoila, DessinJeu.khadijaMontre)
        : _parler(
            QuiPoints.bilal,
            _dis((x) => x.pasCa, (x) => x.pasCa),
            DessinJeu.bilalParle,
          );
    if (!await _laisser(AppMouvement.jeuJuste, dit)) return;
    if (refus != _refus || _moment != _Moment.jouer) return;
    setState(() => _replique = null);
    if (q.genre == GenreQuestion.ouiNon) await _nommer();
  }

  Future<void> _reussir(QuestionDeLettre q) async {
    final int tour = ++_tour;
    setState(() {
      _moment = _Moment.attendre;
      _consigne = null;
    });
    // Un mot de joie quand une etape est finie, pas a chaque toucher.
    final int apres = _partie.rang + 1;
    final bool finDEtape =
        apres >= _partie.questions.length ||
        _partie.questions[apres].etape != q.etape;
    Future<void>? dit;
    if (_enfant && finDEtape) {
      final int i = _bravos++ % 3;
      final Traductions$livresClasse$jeuPoints$enfant$fr e =
          t.livresClasse.jeuPoints.enfant;
      dit = _parler(
        i.isEven ? QuiPoints.khadija : QuiPoints.bilal,
        <String>[e.bravo, e.exactement, e.oeil][i],
        i.isEven ? DessinJeu.khadijaBravo : DessinJeu.bilalBravo,
      );
    }
    final Duration voir = finDEtape || q.genre == GenreQuestion.dansLeMot
        ? AppMouvement.jeuJuste
        : AppMouvement.jeuRefus;
    if (!await _laisser(voir, dit) || tour != _tour) return;
    _partie.suivante();
    await _poser();
  }

  Future<void> _finir() async {
    if (widget.salle == null) _commencees.remove(widget.lettre);
    widget.etape.onFin?.call(
      _toutSu ? const <String>[] : <String>[widget.lettre],
    );
    setState(() {
      _moment = _Moment.fin;
      _consigne = null;
    });
    await _parler(
      QuiPoints.khadija,
      _dis((x) => x.fini, (x) => x.fini),
      DessinJeu.khadijaBravo,
    );
    if (mounted && _moment == _Moment.fin && _toutSu) enchainer(widget.etape);
  }

  bool get _toutSu => EtapeLettre.values.every(_partie.sue);

  void _rejouer() {
    if (_suivi case final SuiviDuJeu s) return s.rejouer();
    resterIci();
    _partie = _neuve();
    _presentee = null;
    setState(() => _moment = _Moment.debut);
    unawaited(
      _parler(
        QuiPoints.khadija,
        _dis((x) => x.regarde, (x) => x.regarde),
        DessinJeu.khadijaMontre,
      ),
    );
  }

  // ───────── Ce qui se voit ─────────

  PlanPoints _planDe(Size taille) {
    final double agrandi = TexteQuiTient.agrandiDe(context);
    final PlanPoints? p = _plan;
    if (p != null &&
        p.taille == taille &&
        p.bas == widget.marges.bottom &&
        _agrandi == agrandi) {
      return p;
    }
    _agrandi = agrandi;
    final List<String> lettres = lettresDeLaLecon(null);
    final PlanPoints plan = _plan = PlanPoints(
      taille,
      formes: PartiePoints(lettres).formes,
      bas: widget.marges.bottom,
      texte: agrandi,
    );
    if (_enfant) {
      if (_mer case final MoteurPoints m) {
        m.plan = plan;
      } else {
        _mer = MoteurPoints(
          lettres,
          plan,
          berce: true,
          calme: AppMouvement.mouvementReduit(context),
        );
      }
    }
    return plan;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final PlanPoints plan = _planDe(c.biggest);
      return Listener(
        // Un iPad n'ouvre le son que dans un toucher.
        onPointerDown: (_) {
          _voix.reveiller();
          resterIci();
        },
        onPointerUp: (_) => _voix.reveiller(),
        child: Stack(
          clipBehavior: Clip.none,
          children: _enfants(context, plan),
        ),
      );
    },
  );

  DessinJeu _pose(QuiPoints qui) {
    if (_replique case final RepliquePoints r when r.qui == qui) return r.pose;
    final bool fin = _moment == _Moment.fin;
    return qui == QuiPoints.bilal
        ? (fin ? DessinJeu.bilalBravo : DessinJeu.bilalCalme)
        : (fin ? DessinJeu.khadijaBravo : DessinJeu.khadijaCalme);
  }

  List<Widget> _enfants(BuildContext context, PlanPoints plan) {
    final AppPaletteJeu palette = widget.palette;
    final RepliquePoints? r = _replique;
    final AppColorPair couleurs = r?.qui == QuiPoints.khadija
        ? palette.khadija
        : palette.bilal;
    final PlaceParole? parole = r == null
        ? null
        : PlaceParole(
            context,
            plan,
            r,
            paire: couleurs,
            consigne: _consigne != null,
            phare: false,
            seule: false,
          );
    final bool sousLeCiel =
        plan.forme == FormePoints.telephoneCouche ||
        plan.forme == FormePoints.large;
    return <Widget>[
      Positioned.fill(
        child: CustomPaint(
          size: Size.infinite,
          painter: DecorPoints(
            plan: plan,
            palette: palette,
            marges: widget.marges,
            titreADroite: Directionality.of(context) == TextDirection.rtl,
            moteur: _mer,
          ),
        ),
      ),
      for (final QuiPoints qui in QuiPoints.values)
        Positioned.fromRect(
          key: ValueKey<QuiPoints>(qui),
          rect: PlanPoints.cadreDe(
            qui == QuiPoints.khadija ? plan.khadija : plan.bilal,
          ),
          child: IgnorePointer(
            child: PortraitPoints(
              qui: qui,
              pose: _pose(qui),
              parle: r?.qui == qui,
              phrase: r,
              dessins: widget.dessins,
              palette: palette,
            ),
          ),
        ),
      if (_consigne != null && (parole == null || parole.laisseLaConsigne))
        Positioned.fromRect(
          rect: plan.texte,
          child: ConsignePoints(
            etiquette: switch ((_regarde, _tu)) {
              (true, true) => t.livresClasse.jeuPoints.regarde,
              (true, false) => t.livresClasse.jeuPoints.regardez,
              (false, true) => t.livresClasse.jeuPoints.aToi,
              (false, false) => t.livresClasse.jeuPoints.aVous,
            },
            texte: _consigne!,
            palette: palette,
            encre: sousLeCiel ? palette.ciel : palette.sol,
            corps: plan.corpsTexte,
          ),
        ),
      Positioned.fromRect(
        rect: plan.zone,
        child: _moment == _Moment.fin
            ? _Fin(partie: _partie, palette: palette)
            : _Scene(
                partie: _partie,
                debut: _moment == _Moment.debut,
                propose:
                    _moment != _Moment.debut && _consigne != null ||
                    (_moment == _Moment.attendre && _partie.entiere),
                demo: _demo,
                montrer: _montrer,
                montree: _montree,
                refusee: _refusee,
                refus: _refus,
                palette: palette,
                onToucher: _moment == _Moment.jouer && !_regarde
                    ? _toucher
                    : null,
              ),
      ),
      if (parole != null)
        Positioned.fromRect(
          rect: parole.boite,
          child: IgnorePointer(
            child: BullePoints(
              replique: r!,
              place: parole,
              paire: couleurs,
              libelleSuite: t.commun.continuer,
            ),
          ),
        ),
      if (!_regarde)
        if (_boutons(plan) case final List<ActionPrincipale> b
            when b.isNotEmpty)
          widget.boutons(plan, b),
      widget.entete(plan, _t.titre),
      if (!_regarde && widget.etape.suite == null)
        BoutonEtape(etape: widget.etape, plan: plan),
      BoutonDuSon(voix: _voix, plan: plan),
    ];
  }

  List<ActionPrincipale> _boutons(PlanPoints plan) {
    ActionPrincipale bouton(
      Key cle,
      String libelle,
      VoidCallback onPress, {
      NiveauAction niveau = NiveauAction.principale,
    }) => ActionPrincipale(
      key: cle,
      libelle: libelle,
      niveau: niveau,
      pilule: true,
      pleineLargeur: plan.boutonsEnColonne,
      margeHorizontaleReduite: plan.boutonsEnColonne,
      onPress: onPress,
    );
    final int? apres = widget.etape.suivante;
    return switch (_moment) {
      _Moment.debut => <ActionPrincipale>[
        bouton(
          JeuLettres.commencerKey,
          t.livresClasse.jeuLettres.jeSuisPret,
          _avancer,
        ),
      ],
      _Moment.jouer => switch (_partie.question!.genre) {
        GenreQuestion.ouiNon when !_voix.coupe => <ActionPrincipale>[
          bouton(
            JeuLettres.reecouterKey,
            t.livresClasse.jeuLettres.reecouter,
            _reecouter,
          ),
        ],
        // Au clavier, a la souris, ou pour une main qui n'y arrive pas encore.
        GenreQuestion.tracer => <ActionPrincipale>[
          bouton(
            JeuUneLettre.montrerKey,
            _t.montrer,
            () => setState(() => _montrer++),
            niveau: NiveauAction.secondaire,
          ),
        ],
        _ => const <ActionPrincipale>[],
      },
      _Moment.fin => boutonsDeFin(
        plan: plan,
        etape: widget.etape,
        onRejouer: _rejouer,
        aRenforcer: !_toutSu,
        compte: compte,
        libelleSuivant:
            apres != null && widget.etape.lettresDe(apres).length == 1
            ? _t.suivante
            : t.commun.continuer,
      ),
      _Moment.attendre => const <ActionPrincipale>[],
    };
  }
}

String _titreDe(EtapeLettre e) {
  final Traductions$livresClasse$uneLettre$fr u = t.livresClasse.uneLettre;
  return switch (e) {
    EtapeLettre.points => u.points,
    EtapeLettre.son => u.son,
    EtapeLettre.seule => u.seule,
    EtapeLettre.formes => u.formes,
    EtapeLettre.ecrire => u.ecrire,
    EtapeLettre.mots => u.mots,
  };
}

/// Ce qu'on regarde et ce qu'on touche, a cette question.
class _Scene extends StatelessWidget {
  const _Scene({
    required this.partie,
    required this.debut,
    required this.propose,
    required this.demo,
    required this.montrer,
    required this.montree,
    required this.refusee,
    required this.refus,
    required this.palette,
    required this.onToucher,
  });

  final PartieUneLettre partie;
  final bool debut;
  final bool propose;
  final bool demo;
  final int montrer;
  final int? montree;
  final int? refusee;
  final int refus;
  final AppPaletteJeu palette;
  final ValueChanged<int>? onToucher;

  Color get _encre => palette.ciel.onBackground;
  QuestionDeLettre get _q => partie.question!;

  @override
  Widget build(BuildContext context) {
    final QuestionDeLettre? q = partie.question;
    if (q == null) return const SizedBox.shrink();
    return Column(
      children: <Widget>[
        Ecart.vSm,
        _Avance(etape: q.etape, encre: _encre),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: switch (q.genre) {
              GenreQuestion.nombre => _nombre(context),
              GenreQuestion.zone => _zone(context),
              GenreQuestion.ouiNon => _ouiNon(context),
              GenreQuestion.trouver => _trouver(context),
              GenreQuestion.place => _place(context),
              GenreQuestion.tracer => _tracer(context),
              GenreQuestion.dansLeMot => _MotATrouver(
                key: ValueKey<String>(q.mot),
                question: q,
                trouvee: partie.trouves.firstOrNull ?? montree,
                sens: partie.trouves.isNotEmpty,
                encre: _encre,
                accent: palette.point,
                onToucher: onToucher,
              ),
            },
          ),
        ),
      ],
    );
  }

  Widget _apparait(BuildContext context, Widget enfant) => AnimatedOpacity(
    opacity: propose ? 1 : 0,
    duration: AppMouvement.duree(context, AppMouvement.apparition),
    child: ExcludeSemantics(
      excluding: !propose,
      child: IgnorePointer(ignoring: !propose, child: enfant),
    ),
  );

  Widget _reponse(int i, {required String nom, Widget? dessin}) => ReponseDuJeu(
    key: JeuLettres.cleChoix(i),
    texte: _q.choix[i],
    nom: nom,
    nomVisible: false,
    rangee: false,
    montree: partie.trouves.contains(i) || montree == i,
    refus: refusee == i ? refus : 0,
    palette: palette,
    dessin: dessin,
    onPress: () => onToucher?.call(i),
  );

  Color _encreDe(int i) => partie.trouves.contains(i) || montree == i
      ? palette.khadija.onBackground
      : _encre;

  /// Des reponses en rangs, la premiere a droite, aussi grandes que la place.
  Widget _rangs(
    BuildContext context,
    List<Widget> enfants, {
    int? parRang,
    double rapport = 1,
    TextDirection sens = TextDirection.rtl,
  }) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      const double e = AppSpacing.md;
      final int colonnes = parRang ?? enfants.length;
      final int rangs = (enfants.length / colonnes).ceil();
      final double haut = math.min(
        (c.maxHeight - (rangs - 1) * e) / rangs,
        220,
      );
      final double large = math.min(
        (c.maxWidth - (colonnes - 1) * e) / colonnes,
        haut * 1.5,
      );
      return Center(
        child: SizedBox(
          width: large * colonnes + e * (colonnes - 1) + 1,
          child: Wrap(
            textDirection: sens,
            alignment: WrapAlignment.center,
            spacing: e,
            runSpacing: e,
            children: <Widget>[
              for (final Widget w in enfants)
                SizedBox(
                  width: large,
                  height: math.min(haut, large * 1.3 * rapport),
                  child: w,
                ),
            ],
          ),
        ),
      );
    },
  );

  // Ses points : combien, puis ou.

  Widget _nombre(BuildContext context) => Column(
    children: <Widget>[
      Expanded(
        flex: 6,
        child: GrandeLettre(
          lettre: partie.lettre,
          points: !propose || partie.entiere,
          couleur: palette.lettre,
        ),
      ),
      Ecart.vSm,
      Expanded(
        flex: 3,
        child: _apparait(
          context,
          _rangs(context, <Widget>[
            for (int i = 0; i < 4; i++)
              _reponse(
                i,
                nom: i == 0 ? t.livresClasse.uneLettre.aucun : '$i',
                dessin: i == 0
                    ? _Mot(t.livresClasse.uneLettre.aucun, _encreDe(i))
                    : CustomPaint(
                        size: Size.infinite,
                        painter: _PeintreNombre(i, _encreDe(i)),
                      ),
              ),
          ]),
        ),
      ),
    ],
  );

  Widget _zone(BuildContext context) {
    Widget bande(ZonePoints z) {
      final int i = z.index;
      final bool ici = partie.trouves.contains(i) || montree == i;
      return Expanded(
        flex: 2,
        child: Center(
          child: AspectRatio(
            aspectRatio: 3.2,
            child: _apparait(
              context,
              _reponse(
                i,
                nom: z == ZonePoints.dessus
                    ? t.livresClasse.uneLettre.dessus
                    : t.livresClasse.uneLettre.dessous,
                dessin: CustomPaint(
                  size: Size.infinite,
                  painter: _PeintreNombre(
                    partie.forme.nombre,
                    ici ? _encreDe(i) : _encre.withValues(alpha: 0.35),
                    dessous: z == ZonePoints.dessous,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: <Widget>[
        bande(ZonePoints.dessus),
        Ecart.vSm,
        Expanded(
          flex: 5,
          child: GrandeLettre(
            lettre: partie.lettre,
            points: partie.entiere,
            couleur: palette.lettre,
          ),
        ),
        Ecart.vSm,
        bande(ZonePoints.dessous),
      ],
    );
  }

  // Son nom, et d'ou elle sort.

  Widget _ouiNon(BuildContext context) => Column(
    children: <Widget>[
      Expanded(
        flex: 6,
        child: Row(
          children: <Widget>[
            Expanded(
              child: Semantics(
                label:
                    t.livresClasse.uneLettre.lieux[lieuDe(partie.lettre).name],
                child: _Bouche(lieu: lieuDe(partie.lettre)),
              ),
            ),
            Expanded(
              child: Column(
                children: <Widget>[
                  Expanded(
                    child: GrandeLettre(
                      lettre: partie.lettre,
                      points: true,
                      couleur: palette.lettre,
                    ),
                  ),
                  _Mot(nomDe(partie.lettre), palette.lettre),
                ],
              ),
            ),
          ],
        ),
      ),
      Ecart.vSm,
      Expanded(
        flex: 2,
        child: _apparait(
          context,
          _rangs(context, <Widget>[
            for (final (int i, String mot) in <String>[
              t.livresClasse.uneLettre.oui,
              t.livresClasse.uneLettre.non,
            ].indexed)
              _reponse(i, nom: mot, dessin: _Mot(mot, _encreDe(i))),
          ], sens: Directionality.of(context)),
        ),
      ),
    ],
  );

  // La trouver, seule ou au milieu d'un mot.

  Widget _trouver(BuildContext context) => Column(
    children: <Widget>[
      Expanded(
        flex: 3,
        child: _q.etape == EtapeLettre.formes
            ? _Etageres(partie: partie, encre: _encre, en: null)
            : GrandeLettre(
                lettre: partie.lettre,
                points: true,
                couleur: palette.lettre,
              ),
      ),
      Ecart.vMd,
      Expanded(
        flex: 6,
        child: _apparait(
          context,
          _rangs(context, <Widget>[
            for (int i = 0; i < _q.choix.length; i++)
              _reponse(i, nom: nomDe(sansVoyelle(_q.choix[i]))),
          ], parRang: 3),
        ),
      ),
    ],
  );

  // Sa forme, selon sa place.

  Widget _place(BuildContext context) => Column(
    children: <Widget>[
      Expanded(
        flex: 5,
        child: _Etageres(partie: partie, encre: _encre, en: _q.place),
      ),
      Ecart.vMd,
      Expanded(
        flex: 4,
        child: _apparait(
          context,
          _rangs(context, <Widget>[
            for (int i = 0; i < _q.choix.length; i++)
              _reponse(i, nom: _q.choix[i]),
          ]),
        ),
      ),
    ],
  );

  Widget _tracer(BuildContext context) {
    final int i = partie.entiere ? 0 : partie.reponse;
    // Qui ne peut pas tracer du doigt touche « Me montrer », juste dessous.
    return Semantics(
      image: true,
      label: t.livresClasse.uneLettre.tracer,
      child: TraceLettre(
        lettre: partie.lettre,
        faits: partie.trouves.length,
        demo: demo,
        montrer: montrer,
        palette: palette,
        onGeste: onToucher == null ? null : () => onToucher!(i),
      ),
    );
  }
}

/// Les six etapes, et le nom de celle-ci.
class _Avance extends StatelessWidget {
  const _Avance({required this.etape, required this.encre});

  final EtapeLettre etape;
  final Color encre;

  @override
  Widget build(BuildContext context) => Semantics(
    label:
        '${_titreDe(etape)}. '
        '${t.livresClasse.uneLettre.etapeDe(rang: etape.index + 1)}',
    child: ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final EtapeLettre e in EtapeLettre.values)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs / 2,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: encre.withValues(
                        alpha: e.index <= etape.index ? 1 : 0.28,
                      ),
                      borderRadius: AppRadius.arrondiFull,
                    ),
                    child: SizedBox(
                      width: e == etape ? AppSpacing.xxxl : AppSpacing.lg,
                      height: AppSpacing.xs,
                    ),
                  ),
                ),
            ],
          ),
          Ecart.vXs,
          Text(
            _titreDe(etape),
            style: AppTypography.nomDeLettre(taille: 20, couleur: encre),
          ),
        ],
      ),
    ),
  );
}

class _Mot extends StatelessWidget {
  const _Mot(this.texte, this.couleur);

  final String texte;
  final Color couleur;

  @override
  Widget build(BuildContext context) => Center(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: Text(
          texte.replaceFirst(' ', '\n'),
          textAlign: TextAlign.center,
          style: AppTypography.nomDeLettre(taille: 22, couleur: couleur),
        ),
      ),
    ),
  );
}

/// Un, deux ou trois points, ranges comme sur une lettre.
class _PeintreNombre extends CustomPainter {
  _PeintreNombre(this.nombre, this.couleur, {this.dessous = false});

  final int nombre;
  final Color couleur;
  final bool dessous;

  @override
  bool shouldRepaint(_PeintreNombre ancien) =>
      ancien.nombre != nombre || ancien.couleur != couleur;

  @override
  void paint(Canvas canvas, Size size) {
    final double r = math.min(size.width, size.height) * 0.14;
    final Offset m = size.center(Offset.zero);
    final double e = r * 1.4;
    final double sens = dessous ? 1 : -1;
    final Paint p = Paint()..color = couleur;
    final List<Offset> places = switch (nombre) {
      1 => <Offset>[Offset.zero],
      2 => <Offset>[Offset(e, 0), Offset(-e, 0)],
      _ => <Offset>[
        Offset(e, -sens * r * 1.2),
        Offset(-e, -sens * r * 1.2),
        Offset(0, sens * r * 1.2),
      ],
    };
    for (final Offset o in places) {
      canvas.drawCircle(m + o, r, p);
    }
  }
}

final LivreLu _bouches = LivreLu.depuisJson(
  jsonDecode(dessinsDesBouches) as Map<String, Object?>,
);

/// La bouche en coupe ; un point d'or dit d'ou sort la lettre.
class _Bouche extends StatefulWidget {
  const _Bouche({required this.lieu});

  final LieuDeLettre lieu;

  @override
  State<_Bouche> createState() => _BoucheEtat();
}

class _BoucheEtat extends State<_Bouche> {
  final TextesPageLivre _textes = TextesPageLivre();

  @override
  void dispose() {
    _textes.liberer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: AspectRatio(
      aspectRatio: 1,
      child: ClipPath(
        clipper: const _Arche(),
        child: ColoredBox(
          color: AppPaletteJeu.lavande.background,
          child: CustomPaint(
            size: Size.infinite,
            painter: PeintrePageLivre(
              livre: _bouches,
              page: _bouches.page('', widget.lieu.index + 1),
              textes: _textes,
            ),
          ),
        ),
      ),
    ),
  );
}

class _Arche extends CustomClipper<Path> {
  const _Arche();

  @override
  Path getClip(Size size) => Path()
    ..addRRect(
      RRect.fromRectAndCorners(
        Offset.zero & size,
        topLeft: Radius.circular(size.width / 2),
        topRight: Radius.circular(size.width / 2),
      ),
    );

  @override
  bool shouldReclip(_Arche ancien) => false;
}

/// Les places du mot, et les formes deja trouvees.
class _Etageres extends StatelessWidget {
  const _Etageres({
    required this.partie,
    required this.encre,
    required this.en,
  });

  final PartieUneLettre partie;
  final Color encre;

  /// La place demandee.
  final PlaceDansLeMot? en;

  @override
  Widget build(BuildContext context) {
    final bool seule = sansSuite.contains(partie.lettre);
    final Traductions$livresClasse$uneLettre$fr u = t.livresClasse.uneLettre;
    final List<PlaceDansLeMot> faites = partie.rangees;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Row(
          textDirection: TextDirection.rtl,
          children: <Widget>[
            for (final PlaceDansLeMot p
                in seule
                    ? const <PlaceDansLeMot>[
                        PlaceDansLeMot.debut,
                        PlaceDansLeMot.attachee,
                      ]
                    : const <PlaceDansLeMot>[
                        PlaceDansLeMot.debut,
                        PlaceDansLeMot.milieu,
                        PlaceDansLeMot.fin,
                      ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  child: _une(p, faites.contains(p), switch (p) {
                    PlaceDansLeMot.debut => seule ? u.isolee : u.debut,
                    PlaceDansLeMot.milieu => u.milieu,
                    PlaceDansLeMot.fin => u.fin,
                    PlaceDansLeMot.attachee => u.attachee,
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _une(PlaceDansLeMot p, bool faite, String libelle) {
    final String forme = formeDe(partie.lettre, p);
    return Column(
      children: <Widget>[
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: AppRadius.arrondiLg,
              border: Border.all(
                color: encre.withValues(alpha: p == en ? 1 : 0.35),
                width: 2,
              ),
            ),
            child: SizedBox.expand(
              child: faite
                  ? FittedBox(
                      child: Text(
                        forme,
                        textDirection: TextDirection.rtl,
                        textScaler: TextScaler.noScaling,
                        style: arabeDuJeu(100, encre, forme, hauteur: 1.65),
                      ),
                    )
                  : null,
            ),
          ),
        ),
        Ecart.vXs,
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            libelle,
            style: AppTypography.nomDeLettre(taille: 18, couleur: encre),
          ),
        ),
      ],
    );
  }
}

/// Un vrai mot, entier : on y touche la lettre. Les lettres restent attachees :
/// la couleur se pose par-dessus, le mot n'est jamais coupe.
class _MotATrouver extends StatelessWidget {
  const _MotATrouver({
    required this.question,
    required this.trouvee,
    required this.sens,
    required this.encre,
    required this.accent,
    required this.onToucher,
    super.key,
  });

  final QuestionDeLettre question;
  final int? trouvee;
  final bool sens;
  final Color encre;
  final Color accent;
  final ValueChanged<int>? onToucher;

  @override
  Widget build(BuildContext context) {
    final String sien = t.livresClasse.uneLettre.sens[question.mot] ?? '';
    return Column(
      children: <Widget>[
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final _MotPose pose = _MotPose(question, c.biggest, encre);
              return Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: Semantics(
                      label: question.mot,
                      child: CustomPaint(
                        painter: _PeintreMot(
                          pose,
                          _MotPose(question, c.biggest, accent),
                          trouvee,
                        ),
                      ),
                    ),
                  ),
                  for (int i = 0; i < question.choix.length; i++)
                    Positioned.fromRect(
                      rect: pose.cibles[i],
                      child: Pressable(
                        key: JeuLettres.cleChoix(i),
                        onPress: () => onToucher?.call(i),
                        libelleSemantique: question.choix[i],
                        arrondiFocus: AppRadius.arrondiMd,
                        child: const SizedBox.expand(),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        SizedBox(
          height: AppSpacing.xxxl,
          child: sens && sien != question.mot
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    sien,
                    style: AppTypography.nomDeLettre(
                      taille: 26,
                      couleur: encre,
                    ),
                  ),
                )
              : null,
        ),
      ],
    );
  }
}

/// Un mot compose, et la boite de chacune de ses lettres.
class _MotPose {
  _MotPose(QuestionDeLettre q, this.place, Color couleur)
    : texte = TextPainter(
        text: TextSpan(text: q.motNu, style: arabeDuJeu(120, couleur, q.motNu)),
        textDirection: TextDirection.rtl,
        textScaler: TextScaler.noScaling,
        maxLines: 1,
      )..layout() {
    k = math.min(place.width * 0.92 / texte.width, place.height / texte.height);
    k = math.min(k, 2.4);
    coin = Offset(
      (place.width - texte.width * k) / 2,
      (place.height - texte.height * k) / 2,
    );
    int la = 0;
    for (final String l in q.choix) {
      final int ou = q.motNu.indexOf(l, la);
      la = ou + l.length;
      double g = double.infinity, d = 0;
      for (final TextBox b in texte.getBoxesForSelection(
        TextSelection(baseOffset: ou, extentOffset: la),
      )) {
        g = math.min(g, b.left);
        d = math.max(d, b.right);
      }
      if (d <= g) {
        g = 0;
        d = texte.width;
      }
      boites.add(Rect.fromLTRB(g, 0, d, texte.height));
      cibles.add(
        Rect.fromLTRB(
          coin.dx + g * k,
          coin.dy,
          coin.dx + d * k,
          coin.dy + texte.height * k,
        ),
      );
    }
  }

  final TextPainter texte;
  final Size place;
  late double k;
  late Offset coin;

  /// Dans le mot compose, puis a l'ecran.
  final List<Rect> boites = <Rect>[], cibles = <Rect>[];
}

class _PeintreMot extends CustomPainter {
  _PeintreMot(this.mot, this.fort, this.trouvee);

  final _MotPose mot, fort;
  final int? trouvee;

  @override
  bool shouldRepaint(_PeintreMot ancien) => true;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(mot.coin.dx, mot.coin.dy)
      ..scale(mot.k);
    final int? i = trouvee;
    if (i == null) {
      mot.texte.paint(canvas, Offset.zero);
    } else {
      final Rect b = mot.boites[i];
      canvas
        ..save()
        ..clipRect(b, clipOp: ClipOp.difference);
      mot.texte.paint(canvas, Offset.zero);
      canvas
        ..restore()
        ..save()
        ..clipRect(b);
      fort.texte.paint(canvas, Offset.zero);
      canvas.restore();
    }
    canvas.restore();
  }
}

/// La fin : la lettre, son nom, et les six etapes.
class _Fin extends StatelessWidget {
  const _Fin({required this.partie, required this.palette});

  final PartieUneLettre partie;
  final AppPaletteJeu palette;

  @override
  Widget build(BuildContext context) {
    final Color encre = palette.ciel.onBackground;
    return Column(
      children: <Widget>[
        Expanded(
          flex: 5,
          child: GrandeLettre(
            lettre: partie.lettre,
            points: true,
            couleur: palette.lettre,
          ),
        ),
        Text(
          nomDe(partie.lettre),
          style: AppTypography.nomDeLettre(
            taille: 32,
            couleur: palette.accent.background,
          ),
        ),
        Ecart.vMd,
        Expanded(
          flex: 5,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final EtapeLettre e in EtapeLettre.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Text(
                      partie.sue(e)
                          ? '${e.index + 1}. ${_titreDe(e)}'
                          : '${e.index + 1}. ${_titreDe(e)} : '
                                '${t.historique.compteRendu.etatARenforcer}',
                      style: AppTypography.nomDeLettre(
                        taille: 20,
                        couleur: partie.sue(e)
                            ? encre
                            : palette.accent.background,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
