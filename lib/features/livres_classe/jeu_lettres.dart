import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/livres_classe/jeu_points_donnees.g.dart';
import '../../core/livres_classe/lettres_du_jeu.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/niveaux_du_jeu.dart';
import '../../core/livres_classe/partie_en_salle.dart';
import '../../core/livres_classe/partie_lettres.dart';
import '../../core/livres_classe/partie_points.dart';
import '../../core/son_du_jeu/lecteur_du_jeu.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/action_principale.dart';
import 'bouton_du_son.dart';
import 'choix_etape.dart';
import 'histoire_points.dart';
import 'moteur_points.dart';
import 'personnages_points.dart';
import 'phare_points.dart';
import 'plan_points.dart';
import 'reponse_du_jeu.dart';
import 'scene_points.dart';
import 'suivi_du_jeu.dart';
import 'voix_du_jeu.dart';

/// Ou en est la partie.
enum _Moment {
  /// On dit ce qu'il faut faire ; un bouton commence.
  debut,

  /// Un mot a lire, qui va s'en aller.
  lire,

  /// A l'eleve.
  jouer,

  /// Quelqu'un parle, rien ne se touche.
  attendre,

  /// Le phare, et ce qui reste a renforcer.
  fin,
}

/// Les deux autres jeux du chapitre 1 d'« Apprendre a lire » : « Ecoute et
/// touche », et « Dans l'ordre » (directeur, 31/12/2026). Le meme decor, les
/// memes personnages, le meme debut et la meme fin que « Les points ».
///
/// On peut sortir et revenir : tant que l'application est ouverte, la partie
/// reprend a la question ou l'on en etait. Rien n'est garde ailleurs.
class JeuLettres extends ConsumerStatefulWidget {
  /// Cree le jeu de [lecon].
  const JeuLettres({
    required this.age,
    required this.lecon,
    required this.palette,
    required this.marges,
    required this.dessins,
    required this.entete,
    required this.boutons,
    required this.onRetour,
    super.key,
    this.hasard,
    this.salle,
    this.etape,
  });

  /// Dans la salle : l'enseignant joue, et la classe regarde. `null` : la
  /// personne joue pour elle.
  final JeuDeLaSalle? salle;

  /// Les lettres de cette partie ; `null` : le jeu n'a pas d'etapes.
  final EtapeDuJeu? etape;

  /// L'age choisi dans le livre.
  final AgeLivre age;

  /// Le code de la lecon.
  final String lecon;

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

  /// Le retour au livre.
  final VoidCallback? onRetour;

  /// Le hasard, pour les essais.
  final math.Random? hasard;

  /// La cle du bouton qui commence, ou « J'ai lu ».
  static const Key commencerKey = ValueKey<String>('jeu-lettres-commencer');

  /// La cle de « Reecouter ».
  static const Key reecouterKey = ValueKey<String>('jeu-lettres-reecouter');

  /// La cle de la suite, a la fin.
  static const Key suivanteKey = cleSuivante;

  /// La cle de « Rejouer ».
  static const Key rejouerKey = cleRejouer;

  /// La cle de la reponse de rang [i].
  static Key cleChoix(int i) => ValueKey<String>('jeu-lettres-choix-$i');

  /// Oublie les parties commencees (essais).
  @visibleForTesting
  static void oublier() => _JeuLettresEtat._commencees.clear();

  @override
  ConsumerState<JeuLettres> createState() => _JeuLettresEtat();
}

class _JeuLettresEtat extends ConsumerState<JeuLettres>
    with Enchainement<JeuLettres> {
  /// Les parties commencees, une par lecon et par etape.
  static final Map<String, PartieLettres> _commencees =
      <String, PartieLettres>{};

  late final VoixDuJeu _voix = VoixDuJeu(
    ref.read(lecteurDuJeuProvider)(),
    salle: widget.salle,
  );
  late PartieLettres _partie;

  PlanPoints? _plan;
  double _agrandi = 1;

  /// La mer d'un enfant bouge ; ses lettres a lui restent dehors.
  MoteurPoints? _mer;

  _Moment _moment = _Moment.debut;
  RepliquePoints? _replique;
  String? _consigne;
  final Set<int> _pris = <int>{};

  /// La reponse qu'on montre, apres deux erreurs, ou la bonne une fois trouvee.
  int? _montree;

  /// La derniere erreur, et combien il y en a eu : elle fait non de la tete.
  int? _refusee;
  int _refus = 0;
  int _bravos = 0;
  bool _dejaDitMemoire = false;
  int _tour = 0;
  Timer? _minuteur;

  /// Le son etait-il coupe.
  bool _coupeAvant = false;

  /// Un eleve qui ne touche rien : la consigne se dit ([_rappeler]).
  Timer? _rappel;

  /// Ce qui passe tout seul ([_laisser]).
  Completer<void>? _attente;

  /// Le lien avec la classe, dans la salle.
  SuiviDuJeu? _suivi;

  /// Vrai pendant qu'on rattrape une partie commencee : rien ne se dit, rien ne
  /// dure.
  bool _rattrape = false;

  /// Vrai chez l'eleve, qui regarde l'enseignant jouer.
  bool get _regarde => _suivi?.regarde ?? false;

  bool get _tu => widget.age != AgeLivre.adultes;
  bool get _enfant => widget.age == AgeLivre.enfants;
  bool get _ecoute => _partie.jeu == JeuDuChapitre.ecouter;

  /// Un petit signe a trouver : il se montre et se decrit, il ne se dit pas.
  bool get _signe => _partie.jeu == JeuDuChapitre.signe;

  /// Une seule reponse parmi trois, en grand.
  bool get _uneSeule => _ecoute || _signe;
  bool get _toutSu => _partie.bilan.every((b) => b.sue);
  bool get _formes => widget.lecon == leconDesFormes;
  bool get _phrases => _partie.question?.lie == ' ' && !_formes;

  Traductions$livresClasse$jeuLettres$fr get _t => t.livresClasse.jeuLettres;

  /// Une phrase, dite comme on parle a cet age.
  String _dis(
    String Function(Traductions$livresClasse$jeuLettres$tu$fr) tu,
    String Function(Traductions$livresClasse$jeuLettres$vous$fr) vous,
  ) => _tu ? tu(_t.tu) : vous(_t.vous);

  @override
  void initState() {
    super.initState();
    _voix.addListener(_surLeSon);
    final JeuDeLaSalle? salle = widget.salle;
    final PartieLettres? avant = salle == null
        ? _commencees[_cleDePartie]
        : null;
    final bool reprise = avant != null && avant.enCours;
    _partie = reprise ? avant : _neuve();
    _replique = RepliquePoints(
      QuiPoints.khadija,
      reprise ? _t.reprise : _intro(),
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
      _charger();
      unawaited(_dire(_replique!.qui, _replique!.texte));
      _suivi?.suivre();
    });
  }

  /// Ce que cette partie peut dire se charge en s'ouvrant.
  void _charger() {
    final Traductions$livresClasse$jeuPoints$enfant$fr e =
        t.livresClasse.jeuPoints.enfant;
    _voix.preparer(
      <String>[
        _intro(),
        _t.ressemblent,
        _t.etranger,
        _t.reprise,
        for (final (
              String Function(Traductions$livresClasse$jeuLettres$tu$fr) tu,
              String Function(Traductions$livresClasse$jeuLettres$vous$fr) vous,
            )
            in _phrasesDites)
          _dis(tu, vous),
        if (_enfant) ...<String>[
          e.bravo,
          e.exactement,
          e.oeil,
          e.finAucune,
          e.finUne,
          e.finDeux,
          e.finTout,
        ],
      ],
      <String>{
        if (_ecoute)
          for (int i = 0; i < _partie.questions.length; i++)
            _partie.questions[i].lettre,
      },
    );
  }

  static final List<
    (
      String Function(Traductions$livresClasse$jeuLettres$tu$fr),
      String Function(Traductions$livresClasse$jeuLettres$vous$fr),
    )
  >
  _phrasesDites =
      <
        (
          String Function(Traductions$livresClasse$jeuLettres$tu$fr),
          String Function(Traductions$livresClasse$jeuLettres$vous$fr),
        )
      >[
        ((x) => x.consigneEcouter, (x) => x.consigneEcouter),
        ((x) => x.consigneMot, (x) => x.consigneMot),
        ((x) => x.consignePhrase, (x) => x.consignePhrase),
        ((x) => x.consigneLire, (x) => x.consigneLire),
        ((x) => x.pasElle, (x) => x.pasElle),
        ((x) => x.pasElleSansSon, (x) => x.pasElleSansSon),
        ((x) => x.laVoila, (x) => x.laVoila),
        ((x) => x.proches, (x) => x.proches),
        ((x) => x.memoire, (x) => x.memoire),
        ((x) => x.suivante, (x) => x.suivante),
        ((x) => x.suivant, (x) => x.suivant),
        ((x) => x.finAucune, (x) => x.finAucune),
        ((x) => x.finUne, (x) => x.finUne),
        ((x) => x.finDeux, (x) => x.finDeux),
        ((x) => x.finTout, (x) => x.finTout),
      ];

  /// Refait le geste [g] de l'enseignant. Faux : la partie n'en est pas encore
  /// la.
  bool _refaire(GesteDeJeu g) {
    switch (g.nom) {
      case NomDuGeste.avancer:
        if (_moment != _Moment.debut && _moment != _Moment.lire) return false;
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

  /// Ce qui passait tout seul passe tout de suite : l'enseignant est plus loin.
  void _presser() {
    _minuteur?.cancel();
    final Completer<void>? c = _attente;
    if (c != null && !c.isCompleted) c.complete();
  }

  /// Le bouton : on commence, ou le mot est lu.
  void _avancer() {
    _suivi?.dire(const GesteDeJeu(NomDuGeste.avancer));
    unawaited(_moment == _Moment.lire ? _aLui() : _poser());
  }

  Future<void> _dire(QuiPoints qui, String texte) async =>
      _rattrape ? null : await _voix.dire(qui, texte);

  /// Le son vient d'etre coupe, ou remis : la question s'ecrit, ou se redit.
  void _surLeSon() {
    if (!mounted) return;
    setState(() => _replique = _moment == _Moment.jouer ? null : _replique);
    if (!_ecoute || _moment != _Moment.jouer) {
      _coupeAvant = _voix.coupe;
      return;
    }
    setState(
      () => _consigne = _voix.coupe || _voix.sansBruit
          ? _sansSon(_partie.question!.lettre)
          : _dis((x) => x.consigneEcouter, (x) => x.consigneEcouter),
    );
    // Remis, le son redit la lettre ; le micro, ou l'enseignant qui se tait,
    // n'y changent rien.
    if (_coupeAvant && !_voix.coupe) unawaited(_nommer());
    _coupeAvant = _voix.coupe;
  }

  String get _cleDePartie => '${widget.lecon} ${widget.etape?.rang}';

  PartieLettres _neuve() => switch (widget.salle?.partie.value) {
    // Devant la classe : le meme tirage sur chaque appareil.
    final PartieEnSalle p => PartieLettres(
      widget.lecon,
      hasard: HasardPartage(p.graine),
      etape: widget.etape?.rang,
    ),
    null => _commencees[_cleDePartie] = PartieLettres(
      widget.lecon,
      hasard: widget.hasard,
      etape: widget.etape?.rang,
      aRevoir: widget.etape?.aRevoir ?? const <String>[],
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

  String _intro() => _ecoute
      ? _dis((x) => x.ecouter, (x) => x.ecouter)
      : _signe
      ? _duSigne
      : _formes
      ? _dis((x) => x.formes, (x) => x.formes)
      : _phrases
      ? _dis((x) => x.phrase, (x) => x.phrase)
      : _dis((x) => x.mot, (x) => x.mot);

  /// « Quelle lettre porte un petit trait au-dessus ? » : ce qu'on voit, jamais
  /// un son arabe qu'aucune vraie voix n'a dit.
  String get _duSigne => _t.signes[signesDuJeu[widget.lecon]!.name]!;

  // ───────── Le deroule ─────────

  /// Attend au moins [duree], et que la phrase soit finie. Faux : on est parti, ou
  /// l'on a touche autre chose.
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

  Future<void> _parler(QuiPoints qui, String texte, DessinJeu pose) {
    setState(() => _replique = RepliquePoints(qui, texte, pose: pose));
    return _dire(qui, texte);
  }

  /// La question d'apres, ou la fin.
  Future<void> _poser({int? mancheAvant}) async {
    final int tour = ++_tour;
    final QuestionLettres? q = _partie.question;
    if (q == null) return _finir();
    setState(() {
      _pris.clear();
      // Une partie reprise au milieu d'un mot : ce qui y est deja.
      for (final String m in q.morceaux.take(_partie.place)) {
        for (int i = 0; i < q.choix.length; i++) {
          if (q.choix[i] == m && _pris.add(i)) break;
        }
      }
      _montree = _refusee = null;
      _consigne = null;
      _moment = _Moment.attendre;
    });
    if (mancheAvant != null &&
        q.manche != mancheAvant &&
        (_ecoute || (_signe && q.manche == 2))) {
      final Future<void> dit = _parler(
        QuiPoints.bilal,
        q.manche == 1 || _signe
            ? _t.ressemblent
            : _dis((x) => x.proches, (x) => x.proches),
        DessinJeu.bilalMontre,
      );
      if (!await _laisser(AppMouvement.jeuParole, dit)) return;
    }
    if (tour != _tour) return;
    if (!q.modele) {
      final bool dire = !_phrases && !_dejaDitMemoire;
      setState(() {
        _moment = _Moment.lire;
        _replique = null;
        _consigne = _dis((x) => x.consigneLire, (x) => x.consigneLire);
      });
      if (dire) {
        _dejaDitMemoire = true;
        await _parler(
          QuiPoints.khadija,
          _dis((x) => x.memoire, (x) => x.memoire),
          DessinJeu.khadijaMontre,
        );
      } else {
        unawaited(_dire(QuiPoints.khadija, _consigne!));
      }
      return;
    }
    await _aLui();
  }

  /// A l'eleve : la consigne, et la lettre qui se dit.
  Future<void> _aLui() async {
    _rappeler();
    setState(() {
      _moment = _Moment.jouer;
      _replique = null;
      _consigne = _ecoute && _voix.sansBruit
          ? _sansSon(_partie.question!.lettre)
          : _ecoute
          ? _dis((x) => x.consigneEcouter, (x) => x.consigneEcouter)
          : _signe
          ? _duSigne
          : _phrases
          ? _dis((x) => x.consignePhrase, (x) => x.consignePhrase)
          : _dis((x) => x.consigneMot, (x) => x.consigneMot);
    });
    if (_ecoute) await _nommer();
  }

  /// Un eleve qui ne sait pas encore lire entend la consigne : une fois, s'il ne
  /// touche rien. La lettre se redit apres elle.
  void _rappeler() {
    _rappel?.cancel();
    final QuestionLettres? q = _partie.question;
    _rappel = Timer(AppMouvement.jeuConsigne, () async {
      if (_rattrape || _moment != _Moment.jouer) return;
      if (_partie.question != q) return;
      if (_voix.parle || _replique != null) return _rappeler();
      final String? texte = _consigne;
      if (texte == null) return;
      await _voix.dire(QuiPoints.khadija, texte);
      if (!mounted || _moment != _Moment.jouer || _partie.question != q) return;
      if (_ecoute) await _nommer();
    });
  }

  /// Le nom de la lettre se dit. Sans le son, il s'ecrit : le jeu continue.
  Future<void> _nommer({bool toutDeSuite = false}) async {
    final int tour = _tour;
    final String lettre = _partie.question!.lettre;
    if (_rattrape) return;
    final FinDuSon fin = await _voix.nommer(lettre, toutDeSuite: toutDeSuite);
    // Coupee par « Reecouter » ou par une phrase, elle n'est pas absente.
    if (fin != FinDuSon.absent) return;
    if (!mounted || tour != _tour || _moment != _Moment.jouer) return;
    if (_partie.question?.lettre != lettre) return;
    setState(() => _consigne = _sansSon(lettre));
  }

  String _sansSon(String lettre) {
    final String nom = nomDe(lettre);
    return _dis((x) => x.sansSon(nom: nom), (x) => x.sansSon(nom: nom));
  }

  /// « Reecouter » : c'est aussi ce qui redemande un son qui n'etait pas arrive.
  void _reecouter() {
    if (_moment != _Moment.jouer) return;
    _suivi?.dire(const GesteDeJeu(NomDuGeste.reecouter));
    setState(() => _replique = null);
    unawaited(_nommer(toutDeSuite: true));
  }

  void _toucher(int i) {
    if (_moment != _Moment.jouer || _pris.contains(i)) return;
    _suivi?.dire(GesteDeJeu(NomDuGeste.toucher, valeurs: <int>[i]));
    _rappel?.cancel();
    final QuestionLettres q = _partie.question!;
    if (_partie.toucher(q.choix[i])) {
      setState(() {
        _pris.add(i);
        _montree = _refusee = null;
        _replique = null;
        if (_uneSeule) _montree = i;
      });
      if (_partie.entiere) {
        unawaited(_reussir(q));
      } else {
        _rappeler();
      }
      return;
    }
    final bool aide = _partie.erreurs >= 2;
    setState(() {
      _refusee = i;
      _refus++;
      if (aide) {
        final String bon = q.morceaux[_partie.place];
        for (int k = 0; k < q.choix.length; k++) {
          if (q.choix[k] == bon && !_pris.contains(k)) _montree = k;
        }
      }
    });
    unawaited(
      _corriger(aide: aide, etranger: !q.morceaux.contains(q.choix[i])),
    );
  }

  /// Jamais « rate » : une phrase dit quoi faire, puis la lettre se redit.
  Future<void> _corriger({required bool aide, required bool etranger}) async {
    final int refus = _refus;
    final Future<void> dit = aide
        ? _parler(
            QuiPoints.khadija,
            _dis((x) => x.laVoila, (x) => x.laVoila),
            DessinJeu.khadijaMontre,
          )
        : _parler(
            QuiPoints.bilal,
            _uneSeule
                ? (_signe || _voix.coupe
                      ? _dis((x) => x.pasElleSansSon, (x) => x.pasElleSansSon)
                      : _dis((x) => x.pasElle, (x) => x.pasElle))
                : etranger
                ? _t.etranger
                : _phrases
                ? _dis((x) => x.suivant, (x) => x.suivant)
                : _dis((x) => x.suivante, (x) => x.suivante),
            DessinJeu.bilalParle,
          );
    if (!await _laisser(AppMouvement.jeuJuste, dit)) return;
    if (refus != _refus || _moment != _Moment.jouer) return;
    // La consigne revient : c'est elle qui nomme la lettre, sans le son.
    setState(() => _replique = null);
    if (_ecoute && !aide) await _nommer();
  }

  Future<void> _reussir(QuestionLettres q) async {
    final int tour = ++_tour;
    _moment = _Moment.attendre;
    _consigne = null;
    Future<void>? dit;
    if (_enfant) {
      final int i = _bravos++ % 3;
      final Traductions$livresClasse$jeuPoints$enfant$fr e =
          t.livresClasse.jeuPoints.enfant;
      dit = _parler(
        i.isEven ? QuiPoints.khadija : QuiPoints.bilal,
        <String>[e.bravo, e.exactement, e.oeil][i],
        i.isEven ? DessinJeu.khadijaBravo : DessinJeu.bilalBravo,
      );
    } else if (_ecoute) {
      dit = _rattrape ? null : _voix.nommer(q.lettre);
    }
    if (!await _laisser(AppMouvement.jeuJuste, dit)) return;
    if (tour != _tour) return;
    _partie.suivante();
    await _poser(mancheAvant: q.manche);
  }

  Future<void> _finir() async {
    if (widget.salle == null) _commencees.remove(_cleDePartie);
    widget.etape?.onFin?.call(_partie.lettresARevoir);
    final int sues = _partie.bilan.where((b) => b.sue).length;
    final Traductions$livresClasse$jeuPoints$enfant$fr e =
        t.livresClasse.jeuPoints.enfant;
    final String texte = _enfant
        ? <String>[e.finAucune, e.finUne, e.finDeux, e.finTout][sues]
        : _tu
        ? <String>[
            _t.tu.finAucune,
            _t.tu.finUne,
            _t.tu.finDeux,
            _t.tu.finTout,
          ][sues]
        : <String>[
            _t.vous.finAucune,
            _t.vous.finUne,
            _t.vous.finDeux,
            _t.vous.finTout,
          ][sues];
    final bool ado = widget.age == AgeLivre.adolescents;
    setState(() {
      _moment = _Moment.fin;
      _consigne = null;
    });
    await _parler(
      ado ? QuiPoints.khadija : QuiPoints.bilal,
      texte,
      ado ? DessinJeu.khadijaBravo : DessinJeu.bilalBravo,
    );
    if (mounted && _moment == _Moment.fin && _toutSu) enchainer(widget.etape);
  }

  void _rejouer() {
    // Dans la salle, la classe recommence avec l'enseignant.
    if (_suivi case final SuiviDuJeu s) return s.rejouer();
    resterIci();
    _partie = _neuve();
    _dejaDitMemoire = false;
    unawaited(_poser());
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
    final bool fin = _moment == _Moment.fin;
    final bool phare = fin && _enfant;
    final RepliquePoints? r = _replique;
    final QuestionLettres? q = _partie.question;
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
            phare: phare,
            seule: false,
          );
    final bool sousLeCiel =
        plan.forme == FormePoints.telephoneCouche ||
        plan.forme == FormePoints.large;
    final bool ltr = Directionality.of(context) == TextDirection.ltr;
    return <Widget>[
      Positioned.fill(
        child: phare
            ? PharePoints(
                plan: plan,
                marges: widget.marges,
                resultat: <ResultatLettre>[
                  for (final b in _partie.bilan)
                    (lettre: _dansLeBilan(b.montre), sue: b.sue),
                ],
                nom: _nomDuBilan,
                aRenforcer: _aRenforcer,
                titreADroite: !ltr,
              )
            : CustomPaint(
                size: Size.infinite,
                painter: DecorPoints(
                  plan: plan,
                  palette: palette,
                  marges: widget.marges,
                  titreADroite: !ltr,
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
      if (!phare)
        Positioned.fromRect(
          rect: plan.zone,
          child: fin
              ? _Bilan(
                  bilan: _partie.bilan,
                  aRenforcer: _aRenforcer,
                  nom: _nomDuBilan,
                  encre: palette.ciel,
                )
              : q == null
              ? const SizedBox.shrink()
              : _Table(
                  question: q,
                  avance: _partie.avance,
                  libelleAvance: _t.avance(
                    rang: math.min(_partie.rang + 1, _partie.total),
                    total: _partie.total,
                  ),
                  uneSeule: _uneSeule,
                  nommee: _ecoute,
                  place: _partie.place,
                  lisible: _moment != _Moment.jouer || q.modele,
                  propose: _moment != _Moment.debut && _moment != _Moment.lire,
                  pris: _pris,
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
        if (_boutons() case final List<ActionPrincipale> b when b.isNotEmpty)
          widget.boutons(plan, b),
      widget.entete(plan, _titre),
      if (widget.etape case final EtapeDuJeu e
          when !_regarde && e.suite == null)
        BoutonEtape(etape: e, plan: plan),
      BoutonDuSon(voix: _voix, plan: plan),
    ];
  }

  String get _titre => _signe
      ? t.livresClasse.niveaux.mondes[NiveauDuJeu.deLaLecon(widget.lecon)!
            .monde
            .name]!
      : !_ecoute
      ? _t.titreAssembler
      : _tu
      ? _t.titreEcouter
      : _t.titreEcouterVous;

  List<ActionPrincipale> _boutons() {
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
      pleineLargeur: _plan!.boutonsEnColonne,
      margeHorizontaleReduite: _plan!.boutonsEnColonne,
      onPress: onPress,
    );
    return switch (_moment) {
      _Moment.debut => <ActionPrincipale>[
        bouton(JeuLettres.commencerKey, _t.jeSuisPret, _avancer),
      ],
      _Moment.lire => <ActionPrincipale>[
        bouton(JeuLettres.commencerKey, _t.jaiLu, _avancer),
      ],
      _Moment.jouer when _ecoute && !_voix.coupe => <ActionPrincipale>[
        bouton(JeuLettres.reecouterKey, _t.reecouter, _reecouter),
      ],
      _Moment.fin => boutonsDeFin(
        plan: _plan!,
        etape: widget.etape,
        onRejouer: _rejouer,
        aRenforcer: !_toutSu,
        compte: compte,
        libelleSuivant: _t.etapeSuivante,
        onFermer: widget.onRetour,
      ),
      _ => const <ActionPrincipale>[],
    };
  }

  String get _aRenforcer => t.historique.compteRendu.etatARenforcer;

  String _dansLeBilan(String montre) => _ecoute ? sansVoyelle(montre) : montre;

  String _nomDuBilan(String montre) =>
      _ecoute ? nomDe(sansVoyelle(montre)) : '';
}

/// Ce qu'on cherche, et les reponses.
class _Table extends StatelessWidget {
  const _Table({
    required this.question,
    required this.avance,
    required this.libelleAvance,
    required this.uneSeule,
    required this.nommee,
    required this.place,
    required this.lisible,
    required this.propose,
    required this.pris,
    required this.montree,
    required this.refusee,
    required this.refus,
    required this.palette,
    required this.onToucher,
  });

  final QuestionLettres question;
  final double avance;
  final String libelleAvance;

  /// Une seule reponse a toucher : pas de mot au-dessus.
  final bool uneSeule;

  /// Vrai quand la voix dit le nom des reponses : il s'ecrit sous la bonne.
  final bool nommee;

  /// Combien de morceaux sont deja a leur place.
  final int place;

  /// Vrai quand le mot entier se lit.
  final bool lisible;

  /// Vrai quand les reponses se montrent.
  final bool propose;
  final Set<int> pris;
  final int? montree;
  final int? refusee;
  final int refus;
  final AppPaletteJeu palette;
  final ValueChanged<int>? onToucher;

  @override
  Widget build(BuildContext context) {
    final Color encre = palette.ciel.onBackground;
    final Widget choix = AnimatedOpacity(
      opacity: propose ? 1 : 0,
      duration: AppMouvement.duree(context, AppMouvement.apparition),
      child: ExcludeSemantics(
        excluding: !propose,
        child: IgnorePointer(ignoring: !propose, child: _choix(context)),
      ),
    );
    return Column(
      children: <Widget>[
        Ecart.vSm,
        Semantics(
          label: libelleAvance,
          child: SizedBox(
            width: AppSpacing.section * 4,
            height: AppSpacing.xs,
            child: ClipRRect(
              borderRadius: AppRadius.arrondiFull,
              child: LinearProgressIndicator(
                value: avance,
                color: encre,
                backgroundColor: encre.withValues(alpha: 0.22),
              ),
            ),
          ),
        ),
        if (!uneSeule) Expanded(flex: 6, child: _mot(encre)),
        Expanded(
          flex: 5,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: uneSeule && !propose
                ? const SizedBox.shrink()
                : Center(child: choix),
          ),
        ),
      ],
    );
  }

  /// Le mot : ce qui est trouve est ecrit fort, le reste attend. De memoire, le
  /// reste ne s'ecrit pas, il a sa place.
  Widget _mot(Color encre) {
    final List<String> m = question.morceaux;
    final bool tout = !propose;
    final String fait = m.take(place).join(question.lie);
    // Une couleur pleine : la ou deux lettres se tiennent, une encre transparente
    // ferait une tache.
    final Color attend = tout
        ? encre
        : lisible
        ? Color.lerp(palette.ciel.background, encre, 0.42)!
        : encre.withValues(alpha: 0);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadius.arrondiLg,
          border: Border.all(
            color: encre.withValues(alpha: lisible || tout ? 0 : 0.4),
            width: 2,
          ),
        ),
        child: SizedBox.expand(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: FittedBox(
              child: Semantics(
                label: lisible || tout ? question.entier : fait,
                textDirection: TextDirection.rtl,
                child: ExcludeSemantics(
                  child: Text.rich(
                    TextSpan(
                      children: <InlineSpan>[
                        TextSpan(
                          text: tout ? question.entier : fait,
                          style: TextStyle(color: encre),
                        ),
                        if (!tout && place < m.length)
                          TextSpan(
                            text:
                                (place > 0 ? question.lie : '') +
                                m.skip(place).join(question.lie),
                            style: TextStyle(color: attend),
                          ),
                      ],
                    ),
                    textDirection: TextDirection.rtl,
                    textScaler: TextScaler.noScaling,
                    maxLines: 1,
                    style: arabeDuJeu(120, encre, question.entier),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _choix(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final int n = question.choix.length;
      // Cote a cote, ou deux par deux quand un mot serait trop petit.
      final bool mots =
          question.lie == ' ' && !question.choix.first.contains('\u200d');
      final int parRang = mots && n > 2 && c.maxWidth < 520 ? 2 : n;
      final int rangs = (n / parRang).ceil();
      const double e = AppSpacing.md;
      final double large = math.min(
        (c.maxWidth - (parRang - 1) * e) / parRang,
        mots ? 300 : 240,
      );
      final double haut = math.min(
        (c.maxHeight - (rangs - 1) * e) / rangs,
        uneSeule ? large * 1.35 : large * 1.05,
      );
      return Wrap(
        textDirection: TextDirection.rtl,
        alignment: WrapAlignment.center,
        runAlignment: WrapAlignment.center,
        spacing: e,
        runSpacing: e,
        children: <Widget>[
          for (int i = 0; i < n; i++)
            SizedBox(
              width: large,
              height: haut,
              child: ReponseDuJeu(
                key: JeuLettres.cleChoix(i),
                texte: question.choix[i],
                nom: nommee
                    ? nomDe(sansVoyelle(question.choix[i]))
                    : question.choix[i],
                nomVisible: nommee && pris.contains(i),
                rangee: !uneSeule && pris.contains(i),
                montree: montree == i,
                refus: refusee == i ? refus : 0,
                palette: palette,
                onPress: () => onToucher?.call(i),
              ),
            ),
        ],
      );
    },
  );
}

/// La fin d'un adolescent ou d'un adulte : une ligne par manche, et le mot des
/// bilans de l'academie quand elle a demande de l'aide.
class _Bilan extends StatelessWidget {
  const _Bilan({
    required this.bilan,
    required this.aRenforcer,
    required this.nom,
    required this.encre,
  });

  final List<({String montre, bool sue})> bilan;
  final String aRenforcer;
  final String Function(String montre) nom;
  final AppColorPair encre;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      // Une phrase prend sa ligne ; des lettres et des mots, cote a cote.
      final bool lignes =
          c.maxHeight > c.maxWidth * 0.5 &&
          bilan.any((b) => b.montre.length > 9);
      return Flex(
        direction: lignes ? Axis.vertical : Axis.horizontal,
        textDirection: TextDirection.rtl,
        children: <Widget>[for (final b in bilan) Expanded(child: _une(b))],
      );
    },
  );

  Widget _une(({String montre, bool sue}) b) => Padding(
    padding: const EdgeInsets.all(AppSpacing.sm),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 170),
            child: FittedBox(
              child: Text(
                b.montre,
                textDirection: TextDirection.rtl,
                textScaler: TextScaler.noScaling,
                style: arabeDuJeu(100, encre.onBackground, b.montre),
              ),
            ),
          ),
        ),
        for (final String s in <String>[
          if (nom(b.montre).isNotEmpty) nom(b.montre),
          if (!b.sue) aRenforcer,
        ])
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              s,
              maxLines: 1,
              style: AppTypography.nomDeLettre(
                taille: 20,
                couleur: encre.onBackground,
              ),
            ),
          ),
      ],
    ),
  );
}
