import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/livres_classe/jeu_points_donnees.g.dart';
import '../../core/livres_classe/lettres_du_jeu.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/partie_en_salle.dart';
import '../../core/livres_classe/partie_points.dart';
import '../../core/tc_bibliotheque/contenu_arabe.dart' show contientArabe;
import '../../core/theme/app_mouvement.dart';
import 'moteur_points.dart';
import 'voix_du_jeu.dart';

/// Qui parle.
enum QuiPoints {
  /// Khadija, a gauche.
  khadija,

  /// Bilal, a droite.
  bilal,
}

/// Les moments du jeu, dans l'ordre.
enum MomentPoints {
  /// On regarde les lettres et leurs points, aussi longtemps qu'on veut.
  voir,

  /// Les points s'en vont : Bilal eternue, ou Khadija les enleve.
  histoire,

  /// Une lettre a la fois, la main montre (enfants, la premiere fois).
  guide,

  /// Tous les points a remettre, sans aide.
  seul,

  /// Ce qui est su, ce qui reste a renforcer.
  fin,
}

/// Une phrase de l'histoire.
@immutable
class RepliquePoints {
  /// Cree une phrase.
  const RepliquePoints(
    this.qui,
    this.texte, {
    required this.pose,
    this.touche = false,
    this.lettre,
    this.avant,
  });

  /// Ce que dit la voix avant le nom de [lettre] (« Bravo ! »).
  final String? avant;

  /// La meme, chez qui regarde : elle n'attend pas son toucher.
  RepliquePoints get sansToucher => touche
      ? RepliquePoints(qui, texte, pose: pose, lettre: lettre, avant: avant)
      : this;

  /// La lettre qu'elle nomme : une vraie voix humaine en dit le nom, jamais une
  /// voix fabriquee.
  final String? lettre;

  /// Celui qui la dit.
  final QuiPoints qui;

  /// Ce qu'il dit.
  final String texte;

  /// Comment il se tient.
  final DessinJeu pose;

  /// Vrai : elle attend un toucher. Faux : elle passe seule.
  final bool touche;
}

/// Ce que vaut une lettre a la fin de la partie.
typedef ResultatLettre = ({String lettre, bool sue});

/// L'histoire du jeu « Les points », reprise de la maquette que le directeur a
/// vue le 22/12/2026 : des lettres entieres, les points qui s'en vont, et
/// l'eleve qui les remet.
///
/// Trois manieres de la raconter, une par age : pour un enfant, Bilal eternue
/// et les points s'envolent ; pour un adolescent, Khadija les enleve et le met
/// au defi ; pour un adulte, on montre, on enleve, on remet. Ni chronometre, ni
/// classement : une erreur se corrige, et la lettre se note « A renforcer ».
///
/// Elle ne garde rien sur l'appareil ni sur le serveur.
class HistoirePoints extends ChangeNotifier {
  /// Cree l'histoire pour cet [age], jouee sur [moteur].
  HistoirePoints({
    required this.age,
    required this.moteur,
    this.annoncer,
    this.voix,
    this.surGeste,
    this.surFin,
    this.surBilan,
    math.Random? hasard,
  }) : _hasard = hasard ?? math.Random();

  /// L'age du lecteur : la taille qu'il a choisie dans le livre.
  final AgeLivre age;

  /// La scene.
  final MoteurPoints moteur;

  /// Dit au lecteur d'ecran ce qu'aucune phrase n'ecrit.
  final ValueChanged<String>? annoncer;

  /// Dit les phrases, et le nom des lettres ; `null` : tout se lit.
  final VoixDuJeu? voix;

  /// Chaque geste de la personne, quand la classe regarde ([refaire]).
  final ValueChanged<GesteDeJeu>? surGeste;

  /// Toutes les lettres ont leurs points.
  final VoidCallback? surFin;

  /// Le bilan est dit : la suite peut venir.
  final VoidCallback? surBilan;

  /// Combien de fois le recit a attendu : le meme nombre sur chaque appareil, au
  /// meme endroit du recit.
  int _pas = 0;

  /// Vrai pendant qu'on rattrape une partie commencee : rien ne se dit, rien ne
  /// dure.
  bool rattrape = false;

  /// La voix, sauf pendant qu'on rattrape.
  VoixDuJeu? get _parole => rattrape ? null : voix;

  /// Ce qui se dit en ce moment.
  Future<void>? _dit;

  final math.Random _hasard;

  /// Le moment.
  MomentPoints get moment => _moment;
  MomentPoints _moment = MomentPoints.voir;

  /// La phrase affichee ; `null` : personne ne parle.
  RepliquePoints? get replique => _replique;
  RepliquePoints? _replique;

  /// Ce que l'eleve doit faire ; `null` : rien.
  String? get consigne => _consigne;
  String? _consigne;

  /// A la fin : chaque lettre, sue ou a renforcer. Vide avant.
  List<ResultatLettre> get resultat => _resultat;
  List<ResultatLettre> _resultat = const <ResultatLettre>[];

  DessinJeu _bilal = DessinJeu.bilalCalme;
  DessinJeu _khadija = DessinJeu.khadijaCalme;

  bool _aLui = false;
  int _tour = 0;
  int _bravos = 0;
  final Map<int, int> _refus = <int, int>{};

  Completer<void>? _attente;

  /// Vrai quand ce qu'on attend passera sans toucher.
  bool _passeSeul = false;
  Timer? _neuf;
  Timer? _minuteur;
  Timer? _rappel;
  Timer? _efface;
  Timer? _rentre;
  bool _ferme = false;

  /// Vrai quand les points se prennent.
  bool get actif => _aLui;

  /// Vrai quand une phrase vient d'apparaitre : le second d'un double toucher
  /// etait pour ce qu'il y avait avant, a la meme place.
  bool get _tropTot => _neuf?.isActive ?? false;

  /// Comment se tient [qui].
  DessinJeu poseDe(QuiPoints qui) {
    if (_replique case final RepliquePoints r when r.qui == qui) return r.pose;
    return qui == QuiPoints.bilal ? _bilal : _khadija;
  }

  Traductions$livresClasse$jeuPoints$fr get _t => t.livresClasse.jeuPoints;

  /// Tout ce que cette histoire peut dire, pour le charger d'avance.
  Iterable<String> get phrases => <String>[
    _t.atchoum,
    ...switch (age) {
      AgeLivre.enfants => <String>[
        _t.enfant.voir,
        _t.enfant.envoles,
        _t.enfant.pareilles,
        _t.enfant.perdues,
        _t.enfant.remettre,
        _t.enfant.encore,
        _t.enfant.consigne,
        _t.enfant.bravo,
        _t.enfant.exactement,
        _t.enfant.oeil,
        _t.enfant.place,
        _t.enfant.sansPoint,
        _t.enfant.autre,
        for (final String l in moteur.partie.lettres)
          if (formesDesLettres[l] case final FormeLettre f when f.nombre > 0)
            _aPoser(l, f),
      ],
      AgeLivre.adolescents => <String>[
        _t.adolescent.voir,
        _t.adolescent.enlever,
        _t.adolescent.pareilles,
        _t.adolescent.perdues,
        _t.adolescent.remettre,
        _t.adolescent.consigne,
        _t.adolescent.place,
        _t.adolescent.sansPoint,
        _t.adolescent.autre,
      ],
      AgeLivre.adultes => <String>[
        _t.adulte.voir,
        _t.adulte.enlever,
        _t.adulte.pareilles,
        _t.adulte.perdues,
        _t.adulte.consigne,
        _t.adulte.place,
        _t.adulte.sansPoint,
        _t.adulte.autre,
      ],
    },
    for (int i = 0; i <= 3; i++) _bilan(i),
  ];

  // ───────── Les gestes de l'eleve ─────────

  /// L'histoire commence ; [premiere] : l'eleve decouvre le jeu.
  void commencer({bool premiere = true}) =>
      unawaited(_jouer(() => _raconter(premiere: premiere)));

  /// Une autre partie, les memes lettres dans un autre ordre.
  void rejouer() {
    final List<String> avant = moteur.partie.lettres;
    final List<String> ordre = <String>[...avant];
    for (int i = 0; i < 12 && listEquals(ordre, avant); i++) {
      ordre.shuffle(_hasard);
    }
    _refus.clear();
    _resultat = const <ResultatLettre>[];
    moteur.recommencer(ordre);
    unawaited(_jouer(() => _raconter(premiere: false)));
  }

  /// « J'ai bien regarde. »
  void vu() {
    if (_moment != MomentPoints.voir || _tropTot || _attente == null) return;
    surGeste?.call(GesteDeJeu(NomDuGeste.avancer, pas: _pas));
    _reprendre();
  }

  /// Un toucher passe la phrase, quand ce n'est pas a l'eleve de jouer.
  void suite() {
    if (_aLui || _replique == null || _tropTot) return;
    if (_moment == MomentPoints.voir || _moment == MomentPoints.fin) return;
    final Completer<void>? c = _attente;
    if (c == null) return;
    if (_parole?.parle ?? false) {
      // Une phrase commencee va au bout : un enfant touche l'ecran sans vouloir
      // la couper. Un second toucher, un peu apres, la passe.
      if (identical(_presse, c)) {
        if (_insiste?.isActive ?? true) return;
        _parole?.taire();
      } else {
        _presse = c;
        _insiste = Timer(AppMouvement.jeuPasser, () {});
        unawaited(
          _dit?.whenComplete(() {
            if (!_ferme && identical(_attente, c)) _passer();
          }),
        );
        return;
      }
    }
    _passer();
  }

  /// La phrase qu'un toucher a demande de passer, et le temps d'insister.
  Completer<void>? _presse;
  Timer? _insiste;

  void _passer() {
    surGeste?.call(GesteDeJeu(NomDuGeste.suite, pas: _pas));
    _reprendre();
  }

  /// Refait le geste [g] de l'enseignant. Faux : le recit n'en est pas encore
  /// la.
  bool refaire(GesteDeJeu g) {
    final bool pose = g.nom == NomDuGeste.poser;
    // La phrase qu'il a passee est deja passee d'elle-meme ici.
    if (g.pas < _pas && !pose) return true;
    if (g.pas > _pas) return false;
    if (pose) {
      if (!_aLui) return false;
      if (g.valeurs case <int>[final int point, ...final List<int> ou]
          when point >= 0 && point < moteur.partie.total) {
        deposer(point, switch (ou) {
          <int>[final int lettre, final int zone]
              when lettre >= 0 &&
                  lettre < moteur.partie.lettres.length &&
                  zone >= 0 &&
                  zone < ZonePoints.values.length =>
            (lettre: lettre, zone: ZonePoints.values[zone]),
          _ => null,
        });
      }
      return true;
    }
    if (_attente == null || _aLui) return false;
    _reprendre();
    return true;
  }

  /// Ce qui passait tout seul passe tout de suite : l'enseignant est plus loin.
  void presser() {
    if (_passeSeul) _reprendre();
  }

  /// Un point est lache : sur une lettre, ou a cote (`null`).
  void deposer(int point, PosePoint? ou) {
    if (!_aLui) {
      moteur.suivrePartie();
      return;
    }
    _rendreLesRefuses();
    moteur.cacherMain();
    if (_moment == MomentPoints.guide) _remontrerPlusTard();
    final PartiePoints partie = moteur.partie;
    surGeste?.call(
      GesteDeJeu(
        NomDuGeste.poser,
        pas: _pas,
        valeurs: <int>[
          point,
          if (ou != null) ...<int>[ou.lettre, ou.zone.index],
        ],
      ),
    );
    if (ou == null) {
      partie.rendre(point);
      moteur.suivrePartie();
      return;
    }
    final VerdictLettre v = partie.poser(point, ou.lettre, ou.zone);
    moteur.suivrePartie();
    switch (v) {
      case VerdictLettre.juste:
        _juste(ou.lettre);
      case VerdictLettre.manque:
        // Le bon cote : on continue, sans un mot.
        _taire();
      case VerdictLettre.place:
      case VerdictLettre.deTrop:
      case VerdictLettre.sansPoint:
      case VerdictLettre.autre:
        _refuser(ou.lettre, v);
    }
  }

  /// Le premier point libre va sur cette lettre : le clavier, le lecteur
  /// d'ecran.
  void poserLeSuivant(int lettre, ZonePoints zone) {
    final int? point = moteur.partie.libre;
    if (point != null) deposer(point, (lettre: lettre, zone: zone));
  }

  // ───────── Le recit ─────────

  Future<void> _raconter({required bool premiere}) async {
    _moment = MomentPoints.voir;
    _aLui = false;
    _bilal = DessinJeu.bilalCalme;
    _khadija = DessinJeu.khadijaCalme;
    _consigne = null;
    moteur
      ..ranger(ArrangementPoints.rangee)
      ..nommer(tout: true);
    final (QuiPoints qui, String voir, DessinJeu pose) = switch (age) {
      AgeLivre.enfants => (
        QuiPoints.bilal,
        _t.enfant.voir,
        DessinJeu.bilalMontre,
      ),
      AgeLivre.adolescents => (
        QuiPoints.khadija,
        _t.adolescent.voir,
        DessinJeu.khadijaMontre,
      ),
      AgeLivre.adultes => (
        QuiPoints.bilal,
        _t.adulte.voir,
        DessinJeu.bilalMontre,
      ),
    };
    _afficher(RepliquePoints(qui, voir, pose: pose));
    await _attendre();
    _moment = MomentPoints.histoire;
    if (age == AgeLivre.enfants) {
      await _eternuer();
      if (premiere) {
        await _decouvrir();
        await _guider();
        await _eternuer();
      }
      await _dire(
        QuiPoints.khadija,
        _t.enfant.encore,
        pose: DessinJeu.khadijaMontre,
      );
    } else {
      await _enlever(premiere: premiere);
    }
    _laisserFaire();
  }

  /// Bilal eternue : les points s'envolent.
  Future<void> _eternuer() async {
    _afficher(
      RepliquePoints(QuiPoints.bilal, _t.atchoum, pose: DessinJeu.bilalAh),
    );
    await _attendre(AppMouvement.jeuInspire);
    _khadija = DessinJeu.khadijaSurprise;
    _afficher(
      RepliquePoints(QuiPoints.bilal, _t.atchoum, pose: DessinJeu.bilalAtchoum),
    );
    moteur.envoler(vent: true);
    await _attendre(AppMouvement.jeuEnvol);
    _khadija = DessinJeu.khadijaCalme;
  }

  /// Sans leurs points, les lettres se confondent.
  Future<void> _decouvrir() async {
    _bilal = DessinJeu.bilalGene;
    await _dire(
      QuiPoints.khadija,
      _t.enfant.envoles,
      pose: DessinJeu.khadijaSurprise,
    );
    await _comparer(
      QuiPoints.khadija,
      pareilles: _t.enfant.pareilles,
      perdues: _t.enfant.perdues,
      pose: DessinJeu.khadijaParle,
    );
    _bilal = DessinJeu.bilalCalme;
    moteur.ranger(ArrangementPoints.rangee);
    await _dire(
      QuiPoints.bilal,
      _t.enfant.remettre,
      pose: DessinJeu.bilalMontre,
    );
  }

  /// Le meme dessin : l'une sur l'autre. Sinon, on ne les reconnait plus.
  Future<void> _comparer(
    QuiPoints qui, {
    required String pareilles,
    required String perdues,
    required DessinJeu pose,
  }) async {
    final bool meme = memeCorps(moteur.partie.lettres);
    if (meme) moteur.ranger(ArrangementPoints.superposees);
    await _dire(qui, meme ? pareilles : perdues, pose: pose);
  }

  /// Une lettre a la fois, en grand : la consigne dit combien et ou, la main
  /// montre, l'enfant le fait.
  Future<void> _guider() async {
    final PartiePoints partie = moteur.partie;
    _moment = MomentPoints.guide;
    for (int i = 0; i < partie.lettres.length; i++) {
      final FormeLettre f = partie.formes[i];
      final String nom = nomDe(partie.lettres[i]);
      moteur
        ..ranger(ArrangementPoints.seule, devant: i)
        ..soleil = 0.18 * (i + 1);
      final QuiPoints qui = i.isEven ? QuiPoints.khadija : QuiPoints.bilal;
      final DessinJeu joie = i.isEven
          ? DessinJeu.khadijaBravo
          : DessinJeu.bilalBravo;
      if (f.nombre == 0) {
        moteur.nommer(lettre: i);
        await _dire(
          qui,
          _t.sansPoint(nom: nom),
          pose: _calmeDe(qui),
          lettre: partie.lettres[i],
          avant: _t.enfant.sansPoint,
        );
        continue;
      }
      _taire();
      _consigne = _aPoser(partie.lettres[i], f);
      unawaited(_parole?.dire(qui, _consigne!));
      _aLui = true;
      notifyListeners();
      moteur.montrer(i);
      _remontrerPlusTard();
      await _attendre();
      _rappel?.cancel();
      _consigne = null;
      _aLui = false;
      moteur
        ..cacherMain()
        ..nommer(lettre: i);
      await _dire(
        qui,
        _t.cest(
          bravo: i.isEven ? _t.enfant.bravo : _t.enfant.exactement,
          nom: nom,
        ),
        pose: joie,
        seul: AppMouvement.jeuJuste,
        lettre: partie.lettres[i],
        avant: i.isEven ? _t.enfant.bravo : _t.enfant.exactement,
      );
    }
    _moment = MomentPoints.histoire;
    moteur.ranger(ArrangementPoints.rangee);
  }

  /// Adolescents et adultes : on enleve les points, sans eternuement.
  Future<void> _enlever({required bool premiere}) async {
    final bool ado = age == AgeLivre.adolescents;
    final QuiPoints meneur = ado ? QuiPoints.khadija : QuiPoints.bilal;
    final QuiPoints autre = ado ? QuiPoints.bilal : QuiPoints.khadija;
    moteur.envoler(vent: false);
    await _dire(
      meneur,
      ado ? _t.adolescent.enlever : _t.adulte.enlever,
      pose: ado ? DessinJeu.khadijaParle : DessinJeu.bilalParle,
      seul: premiere ? null : AppMouvement.jeuParole,
    );
    if (!premiere) return;
    await _comparer(
      autre,
      pareilles: ado ? _t.adolescent.pareilles : _t.adulte.pareilles,
      perdues: ado ? _t.adolescent.perdues : _t.adulte.perdues,
      pose: ado ? DessinJeu.bilalGene : DessinJeu.khadijaParle,
    );
    moteur.ranger(ArrangementPoints.rangee);
    if (ado) {
      await _dire(
        QuiPoints.khadija,
        _t.adolescent.remettre,
        pose: DessinJeu.khadijaMontre,
      );
    }
  }

  /// A l'eleve de jouer.
  void _laisserFaire() {
    _moment = MomentPoints.seul;
    // Ce qu'il a rate pendant qu'on lui montrait ne compte pas.
    _refus.clear();
    moteur
      ..ranger(ArrangementPoints.rangee)
      ..soleil = 0.78;
    // En arabe, le nom ecrit la lettre avec ses points (« جيم ») : il donnerait
    // la reponse. Il revient avec elle.
    for (final (int i, String l) in moteur.partie.lettres.indexed) {
      if (!contientArabe(nomDe(l))) moteur.nommer(lettre: i);
    }
    _bilal = DessinJeu.bilalCalme;
    _khadija = DessinJeu.khadijaCalme;
    _replique = null;
    _consigne = switch (age) {
      AgeLivre.enfants => _t.enfant.consigne,
      AgeLivre.adolescents => _t.adolescent.consigne,
      AgeLivre.adultes => _t.adulte.consigne,
    };
    unawaited(_parole?.dire(QuiPoints.khadija, _consigne!));
    _aLui = true;
    notifyListeners();
  }

  /// Tous les points sont remis.
  Future<void> _finir() async {
    _aLui = false;
    _consigne = null;
    moteur
      ..nommer(tout: true)
      ..soleil = 1;
    await _attendre(AppMouvement.jeuJuste);
    final PartiePoints partie = moteur.partie;
    _resultat = <ResultatLettre>[
      for (int i = 0; i < partie.lettres.length; i++)
        (lettre: partie.lettres[i], sue: partie.sue(i)),
    ];
    _moment = MomentPoints.fin;
    surFin?.call();
    if (age == AgeLivre.enfants) moteur.ranger(ArrangementPoints.parties);
    _bilal = DessinJeu.bilalBravo;
    _khadija = DessinJeu.khadijaBravo;
    _afficher(
      RepliquePoints(
        age == AgeLivre.adolescents ? QuiPoints.khadija : QuiPoints.bilal,
        _bilan(_resultat.where((ResultatLettre r) => r.sue).length),
        pose: age == AgeLivre.adolescents
            ? DessinJeu.khadijaBravo
            : DessinJeu.bilalBravo,
      ),
    );
    await _dit;
    if (!_ferme && _moment == MomentPoints.fin) surBilan?.call();
  }

  /// Ce qui est vrai a la fin : tout est la, ou combien le sont, et ce qu'une
  /// autre partie donnera. Ni note, ni « c'est rate ».
  String _bilan(int sues) => switch (age) {
    AgeLivre.enfants => switch (sues) {
      0 => _t.enfant.finAucune,
      1 => _t.enfant.finUne,
      2 => _t.enfant.finDeux,
      _ => '${_t.enfant.fin} ${_t.enfant.finTout}',
    },
    AgeLivre.adolescents => switch (sues) {
      0 => _t.adolescent.finAucune,
      1 => _t.adolescent.finUne,
      2 => _t.adolescent.finDeux,
      _ => '${_t.adolescent.fin} ${_t.adolescent.finTout}',
    },
    AgeLivre.adultes => switch (sues) {
      0 => _t.adulte.finAucune,
      1 => _t.adulte.finUne,
      2 => _t.adulte.finDeux,
      _ => '${_t.adulte.fin} ${_t.adulte.finTout}',
    },
  };

  // ───────── Juste, ou pas encore ─────────

  void _juste(int lettre) {
    final LettrePoints l = moteur.lettres[lettre];
    if (!moteur.calme) l.bondir(0.6);
    moteur.eclabousser(l.place);
    if (_moment == MomentPoints.guide) {
      _reprendre();
      return;
    }
    moteur.nommer(lettre: lettre);
    if (age == AgeLivre.enfants) {
      final int i = _bravos++ % 3;
      final QuiPoints qui = i.isEven ? QuiPoints.khadija : QuiPoints.bilal;
      _reagir(
        qui,
        <String>[_t.enfant.bravo, _t.enfant.exactement, _t.enfant.oeil][i],
        i.isEven ? DessinJeu.khadijaBravo : DessinJeu.bilalBravo,
        pour: AppMouvement.jeuJuste,
      );
      // « Bravo ! », puis le nom de la lettre, si rien d'autre ne s'est dit.
      final Future<void>? bravo = _dit;
      unawaited(
        bravo?.whenComplete(() {
          if (_aLui && !_ferme && identical(bravo, _dit)) {
            unawaited(_parole?.nommer(moteur.partie.lettres[lettre]));
          }
        }),
      );
    } else {
      _taire();
      unawaited(_parole?.nommer(moteur.partie.lettres[lettre]));
      // Personne ne parle : a l'ecran, les points changent de couleur ; le
      // lecteur d'ecran, lui, le dit.
      annoncer?.call(
        _t.lus.juste(lettre: lueDe(moteur.partie.lettres[lettre])),
      );
      // Au clavier, une lettre faite n'a plus de place ou poser.
      notifyListeners();
    }
    if (moteur.partie.terminee) unawaited(_jouer(_finir));
  }

  void _refuser(int lettre, VerdictLettre v) {
    if (!moteur.calme) moteur.lettres[lettre].refuser();
    _rentre = Timer(AppMouvement.jeuRefus, _rendreLesRefuses);
    final int fois = _refus[lettre] = (_refus[lettre] ?? 0) + 1;
    if (_moment == MomentPoints.guide) {
      // La consigne dit deja quoi faire : la main le remontre.
      moteur.montrer(lettre, fois: 1);
      return;
    }
    moteur.partie.reprendre(lettre);
    final (QuiPoints qui, String texte) = _pasEncore(v);
    _reagir(
      qui,
      texte,
      qui == QuiPoints.khadija ? DessinJeu.khadijaParle : DessinJeu.bilalParle,
    );
    if (moteur.partie.formes[lettre].nombre == 0) {
      moteur.nommer(lettre: lettre);
    } else if (fois >= 2) {
      moteur
        ..nommer(lettre: lettre)
        ..montrer(lettre, fois: 1);
    }
  }

  (QuiPoints, String) _pasEncore(VerdictLettre v) => switch (age) {
    AgeLivre.enfants => switch (v) {
      VerdictLettre.sansPoint => (QuiPoints.khadija, _t.enfant.sansPoint),
      VerdictLettre.place => (QuiPoints.khadija, _t.enfant.place),
      _ => (QuiPoints.bilal, _t.enfant.autre),
    },
    AgeLivre.adolescents => switch (v) {
      VerdictLettre.sansPoint => (QuiPoints.khadija, _t.adolescent.sansPoint),
      VerdictLettre.place => (QuiPoints.bilal, _t.adolescent.place),
      _ => (QuiPoints.khadija, _t.adolescent.autre),
    },
    AgeLivre.adultes => switch (v) {
      VerdictLettre.sansPoint => (QuiPoints.bilal, _t.adulte.sansPoint),
      VerdictLettre.place => (QuiPoints.khadija, _t.adulte.place),
      _ => (QuiPoints.khadija, _t.adulte.autre),
    },
  };

  /// Les points mal poses rentrent dans la reserve.
  void _rendreLesRefuses() {
    _rentre?.cancel();
    _rentre = null;
    final PartiePoints partie = moteur.partie;
    bool bouge = false;
    for (int p = 0; p < partie.total; p++) {
      final PosePoint? pose = partie.pose(p);
      if (pose == null || partie.finie(pose.lettre)) continue;
      final FormeLettre f = partie.formes[pose.lettre];
      if (f.nombre > 0 && pose.zone == f.zone) continue;
      partie.rendre(p);
      bouge = true;
    }
    if (bouge) moteur.suivrePartie();
  }

  void _remontrerPlusTard() {
    _rappel?.cancel();
    _rappel = Timer(AppMouvement.jeuMainRevient, () {
      if (_moment != MomentPoints.guide || !_aLui) return;
      if (moteur.tenu == null) moteur.montrer(moteur.devant, fois: 1);
      _remontrerPlusTard();
    });
  }

  // ───────── Parler, attendre ─────────

  void _afficher(RepliquePoints r) {
    _efface?.cancel();
    if (r.texte != _replique?.texte) {
      _neuf?.cancel();
      _neuf = Timer(AppMouvement.jeuDoubleToucher, () {});
      _dit = switch (r.lettre) {
        final String l => _nommerApres(r.qui, r.avant, l),
        null => _parole?.dire(r.qui, r.texte),
      };
    }
    _replique = r;
    notifyListeners();
  }

  /// « Bravo ! », puis le nom de la lettre, dit par une vraie voix.
  Future<void>? _nommerApres(QuiPoints qui, String? avant, String lettre) {
    final VoixDuJeu? v = _parole;
    if (v == null || avant == null) return v?.nommer(lettre);
    return v.dire(qui, avant).then((_) async {
      // On est deja plus loin : la phrase d'apres garde son tour.
      if (_ferme || _replique?.lettre != lettre) return;
      await v.nommer(lettre);
    });
  }

  /// Une reponse a un geste : elle n'arrete pas le jeu.
  void _reagir(QuiPoints qui, String texte, DessinJeu pose, {Duration? pour}) {
    final RepliquePoints r = RepliquePoints(qui, texte, pose: pose);
    _afficher(r);
    if (pour == null) return;
    _efface = Timer(pour, () {
      if (identical(_replique, r)) _taire();
    });
  }

  void _taire() {
    _efface?.cancel();
    if (_replique == null) return;
    _replique = null;
    notifyListeners();
  }

  /// Dit une phrase ; elle reste jusqu'au toucher, ou passe apres [seul].
  Future<void> _dire(
    QuiPoints qui,
    String texte, {
    required DessinJeu pose,
    Duration? seul,
    String? lettre,
    String? avant,
  }) {
    _afficher(
      RepliquePoints(
        qui,
        texte,
        pose: pose,
        touche: seul == null,
        lettre: lettre,
        avant: avant,
      ),
    );
    return _attendre(seul);
  }

  Future<void> _attendre([Duration? duree]) {
    _pas++;
    final Completer<void> c = _attente = Completer<void>();
    _passeSeul = duree != null;
    if (duree != null) {
      _minuteur = Timer(duree, () {
        // Une phrase qui se dit va jusqu'au bout.
        final Future<void>? dit = _dit;
        if (dit == null) return _reprendre();
        unawaited(
          dit.whenComplete(() {
            if (identical(_attente, c)) _reprendre();
          }),
        );
      });
    }
    return c.future;
  }

  void _reprendre() {
    _minuteur?.cancel();
    _passeSeul = false;
    final Completer<void>? c = _attente;
    _attente = null;
    c?.complete();
  }

  /// Joue un recit ; le precedent, s'il attendait encore, s'arrete la.
  Future<void> _jouer(Future<void> Function() recit) async {
    _couper();
    _pas = 0;
    final int tour = ++_tour;
    try {
      await recit();
    } on _Arretee {
      assert(_ferme || tour != _tour, 'un recit ne se coupe pas lui-meme');
    }
  }

  void _couper() {
    _minuteur?.cancel();
    _rappel?.cancel();
    _rentre?.cancel();
    final Completer<void>? c = _attente;
    _attente = null;
    c?.completeError(const _Arretee());
  }

  /// La consigne d'une lettre : combien de points, et ou.
  String _aPoser(String lettre, FormeLettre f) {
    if (lettre == 'ج') return _t.poser.ventre1;
    return switch ((f.zone, f.nombre)) {
      (ZonePoints.dessus, 1) => _t.poser.dessus1,
      (ZonePoints.dessus, 2) => _t.poser.dessus2,
      (ZonePoints.dessus, _) => _t.poser.dessus3,
      (ZonePoints.dessous, 1) => _t.poser.dessous1,
      (ZonePoints.dessous, _) => _t.poser.dessous2,
    };
  }

  static DessinJeu _calmeDe(QuiPoints qui) =>
      qui == QuiPoints.bilal ? DessinJeu.bilalParle : DessinJeu.khadijaParle;

  @override
  void dispose() {
    _ferme = true;
    voix?.taire();
    _couper();
    _neuf?.cancel();
    _efface?.cancel();
    _insiste?.cancel();
    super.dispose();
  }
}

/// Le nom d'une lettre, dans la langue de l'interface.
String nomDe(String lettre) => t.livresClasse.jeuPoints.lettres[lettre] ?? '';

/// Une lettre comme on la voit, pour le lecteur d'ecran : son nom, combien de
/// points, et ou.
String lueDe(String lettre) {
  final String nom = nomDe(lettre);
  final Traductions$livresClasse$jeuPoints$lus$fr lus =
      t.livresClasse.jeuPoints.lus;
  if (lettre == 'ج') return lus.ventre1(nom: nom);
  final FormeLettre f = formesDesLettres[lettre]!;
  return switch ((f.zone, f.nombre)) {
    (_, 0) => lus.aucun(nom: nom),
    (ZonePoints.dessus, 1) => lus.dessus1(nom: nom),
    (ZonePoints.dessus, 2) => lus.dessus2(nom: nom),
    (ZonePoints.dessus, _) => lus.dessus3(nom: nom),
    (ZonePoints.dessous, 1) => lus.dessous1(nom: nom),
    (ZonePoints.dessous, _) => lus.dessous2(nom: nom),
  };
}

/// Le recit a ete repris au debut, ou l'ecran est ferme.
class _Arretee implements Exception {
  const _Arretee();
}
