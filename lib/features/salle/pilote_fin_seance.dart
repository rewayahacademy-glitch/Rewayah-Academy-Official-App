// Salle reduite (l'appel continue, la page de la salle est demontee) :
// l'enseignant passe sur la page de sa Classe, l'eleve revient en arriere.
//
// Il vit dans `SeanceVivante`, que le controleur de session tient le temps de
// l'appel, a cote de la veille de fermeture du moteur. La couche de la salle
// (`CoucheFinSeance`) et l'ile de la salle reduite (`BarreSeanceEnDirect`) ne
// font que l'afficher. La cloche sonne d'ici : quel que soit l'ecran.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core/observabilite/journal_dev.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/video/fermeture_salle.dart' show VeilleFermeture;
import 'fin_seance_salle.dart';

/// Ce que la fin de la seance montre a cet instant.
enum AfficheFinSeance {
  /// Rien.
  rien,

  /// « La seance est finie. » (la cloche vient de sonner).
  finie,

  /// L'avertissement des cinq minutes (celui qui conduit la seance).
  avertissement,

  /// Le compte a rebours de la derniere minute.
  compte,

  /// « La salle se ferme. »
  coupure,
}

/// L'attente entre deux relectures quand l'heure lue suit un saut de
/// l'horloge de l'appareil non encore corrige.
const Duration relectureHeureSautee = Duration(seconds: 5);

/// Ce que le serveur dit de la salle au moment de la quitter : [sortir], ou le
/// temps qui reste ([reste], `null` : il ne l'a pas dit, on redemandera).
typedef AvantDeSortir = ({bool sortir, Duration? reste});

/// La fin d'une seance, le temps de l'appel.
class PiloteFinSeance extends ChangeNotifier with WidgetsBindingObserver {
  /// [maintenant] : l'heure du serveur (celle du chrono) ; [heureServeurConnue]
  /// : vrai quand cette heure vient du serveur ; [cloche], [memoire], [sonnees]
  /// : la cloche et ses marques ; [fermer] : la sortie locale du moteur (celle
  /// que la veille de fermeture emploie quand le serveur dit la seance finie) ;
  /// [heureConfirmee] : faux tant qu'un saut de l'horloge de l'appareil n'a pas
  /// ete corrige par une relecture reussie de l'heure du serveur ;
  /// [avantDeSortir] : ce que le serveur dit de la salle, demande juste avant la
  /// sortie locale ; `null` (demonstration, tests) : la sortie suit l'heure.
  PiloteFinSeance({
    required this._seanceId,
    required DateTime Function() maintenant,
    required this._heureServeurConnue,
    required this._cloche,
    required this._memoire,
    required this._sonnees,
    this._fermer,
    this._avantDeSortir,
    bool Function()? heureConfirmee,
  }) : _horloge = maintenant,
       _heureConfirmee = heureConfirmee ?? _toujours {
    WidgetsBinding.instance.addObserver(this);
  }

  String _seanceId;
  final DateTime Function() _horloge;
  final bool Function() _heureServeurConnue;
  final bool Function() _heureConfirmee;

  static bool _toujours() => true;
  final JoueurCloche Function() _cloche;
  final MemoireCloches Function() _memoire;
  final Set<String> Function() _sonnees;
  final Future<void> Function()? _fermer;
  final Future<AvantDeSortir> Function(bool demander)? _avantDeSortir;

  /// Les reactions de l'ecran a la sortie locale (la page de la salle, quand
  /// elle est montee) : appelees apres la sortie du moteur.
  final Set<VoidCallback> _apresCoupure = <VoidCallback>{};

  FinDeSalle? _finServie;

  /// L'heure de fermeture que le serveur vient de dire, quand elle est plus
  /// tard que celle servie a l'entree : elle la remplace.
  DateTime? _coupureRepoussee;

  /// Pas de nouvelle question au serveur avant cet instant.
  DateTime? _prochaineQuestion;

  /// Les demandes de suite auxquelles le serveur n'a rien repondu d'utile, et
  /// quand lui redemander (`null` : plus du tout). Meme recul que la veille de
  /// fermeture ([VeilleFermeture.reculApres]).
  int _sansReponse = 0;
  DateTime? _prochaineDemande;

  FinDeSalle? get _fin {
    final FinDeSalle? servie = _finServie;
    final DateTime? repoussee = _coupureRepoussee;
    final DateTime? coupure = servie?.coupureUtc;
    if (servie == null || repoussee == null || coupure == null) return servie;
    if (!repoussee.isAfter(coupure)) return servie;
    return FinDeSalle(finPrevueUtc: servie.finPrevueUtc, coupureUtc: repoussee);
  }

  bool _enseignant = false;
  bool _actif = false;

  Timer? _minuteur;
  DateTime _instant = DateTime.now().toUtc();
  PhaseFinSalle _phase = PhaseFinSalle.avant;
  PhaseFinSalle? _phaseVue;
  DateTime? _finieJusqua;
  DateTime? _avertissementJusqua;
  bool _clocheMuette = false;
  bool _finieAnnoncee = false;

  /// Vrai quand la salle a ete tenue avant la fin prevue : la cloche sonne
  /// alors meme en retard (application en arriere-plan, minuteur endormi),
  /// tant que la salle n'est pas coupee.
  bool _entreAvantFin = false;
  bool _coupureDemandee = false;
  bool _libere = false;

  /// La seance suivie.
  String get seanceId => _seanceId;

  /// La fin servie, ou `null`.
  FinDeSalle? get fin => _fin;

  /// Vrai chez celui qui conduit la seance (capacite, jamais le role).
  bool get enseignant => _enseignant;

  /// Vrai quand la salle est tenue (page de la salle ouverte, ou appel tenu
  /// salle reduite).
  bool get actif => _actif;

  /// L'instant de la derniere evaluation (heure du serveur).
  DateTime get instant => _instant;

  /// La phase a cet instant.
  PhaseFinSalle get phase => _phase;

  /// Vrai quand l'appareil a refuse le son de la cloche.
  bool get clocheMuette => _clocheMuette;

  /// L'heure de la coupure servie, ou `null`.
  DateTime? get coupure => _fin?.coupureUtc;

  /// Ce qui est a montrer ([AfficheFinSeance.rien] hors de la salle).
  AfficheFinSeance get affiche {
    if (_fin == null || !_actif) return AfficheFinSeance.rien;
    switch (_phase) {
      case PhaseFinSalle.avant:
        return AfficheFinSeance.rien;
      case PhaseFinSalle.coupure:
        return AfficheFinSeance.coupure;
      case PhaseFinSalle.compteARebours:
        return AfficheFinSeance.compte;
      case PhaseFinSalle.avertissement:
        if (_enseignant &&
            coupure != null &&
            _avertissementJusqua != null &&
            _instant.isBefore(_avertissementJusqua!)) {
          return AfficheFinSeance.avertissement;
        }
        return _finieVisible ? AfficheFinSeance.finie : AfficheFinSeance.rien;
      case PhaseFinSalle.finie:
        return _finieVisible ? AfficheFinSeance.finie : AfficheFinSeance.rien;
    }
  }

  bool get _finieVisible {
    if (!_finieAnnoncee) return false;
    final DateTime? jusqua = _finieJusqua;
    return jusqua == null ? _clocheMuette : _instant.isBefore(jusqua);
  }

  /// Les secondes du compte a rebours.
  int get secondes {
    final DateTime? c = coupure;
    return c == null ? 0 : secondesAvantCoupure(c, _instant);
  }

  /// Revue finale du 04/12 (point 5) : au telephone, la phrase de la fin ne
  /// reste que sa duree normale, meme quand le son a ete refuse.
  bool dureeCourte = false;

  /// Ce que l'ecran de la salle (ou l'ile) dit de la salle : seance, fin,
  /// conduite, et si la salle est tenue. Rien n'est relu si rien ne change.
  void configurer({
    required String seanceId,
    required FinDeSalle? fin,
    required bool enseignant,
    required bool actif,
  }) {
    if (_libere) return;
    final bool autreSeance = seanceId != _seanceId;
    if (!autreSeance &&
        fin == _finServie &&
        enseignant == _enseignant &&
        actif == _actif) {
      return;
    }
    if (autreSeance) {
      _seanceId = seanceId;
      _finieAnnoncee = false;
      _entreAvantFin = false;
      _coupureDemandee = false;
      _coupureRepoussee = null;
      _prochaineQuestion = null;
      _sansReponse = 0;
      _prochaineDemande = null;
      _phaseVue = null;
      _clocheMuette = false;
      _finieJusqua = null;
      _avertissementJusqua = null;
    }
    _finServie = fin;
    _enseignant = enseignant;
    _actif = actif;
    evaluer();
  }

  /// Ajoute une reaction de l'ecran a la sortie locale.
  void ajouterApresCoupure(VoidCallback reaction) =>
      _apresCoupure.add(reaction);

  /// Retire une reaction de l'ecran.
  void retirerApresCoupure(VoidCallback reaction) =>
      _apresCoupure.remove(reaction);

  DateTime _maintenant() {
    try {
      return _horloge().toUtc();
    } on Object {
      return DateTime.now().toUtc();
    }
  }

  bool _presentAvant() {
    try {
      return _memoire().presentAvantFin(_seanceId);
    } on Object {
      return false;
    }
  }

  bool _confirmee() {
    try {
      return _heureConfirmee();
    } on Object {
      return false;
    }
  }

  bool _serveurConnu() {
    try {
      return _heureServeurConnue();
    } on Object {
      return false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Retour d'arriere-plan (onglet cache, appareil en veille) : un minuteur
    // a pu dormir, tout se relit. Revue finale du 04/12 (point 4) :
    // l'avertissement expire pendant que l'onglet etait cache revient pour
    // toute sa duree si la salle est toujours dans ses cinq minutes.
    if (state != AppLifecycleState.resumed || _libere) return;
    final FinDeSalle? fin = _fin;
    if (fin != null && _actif && _enseignant) {
      final DateTime m = _maintenant();
      if (phaseFinSalle(fin, m) == PhaseFinSalle.avertissement &&
          !(_avertissementJusqua?.isAfter(m) ?? false)) {
        _avertissementJusqua = m.add(maintienAvertissementFin);
      }
    }
    evaluer();
  }

  /// Relit l'heure et la phase (l'heure du serveur vient d'arriver, un
  /// minuteur passe, l'ecran change).
  void evaluer() {
    if (_libere) return;
    _minuteur?.cancel();
    _minuteur = null;
    final FinDeSalle? fin = _fin;
    final DateTime maintenant = _maintenant();
    if (fin == null || !_actif) {
      _maj(maintenant, PhaseFinSalle.avant);
      return;
    }
    // Revue adverse finale du 04/12, second passage (point 4) : l'horloge de
    // l'appareil a saute en avant et aucune relecture de l'heure du serveur
    // n'a encore reussi. Rien ne part de l'heure sautee : ni la cloche (et
    // sa marque), ni « La seance est finie », ni l'avertissement, ni le
    // compte a rebours ; l'affichage reste ce qu'il etait, et tout se relit
    // dans cinq secondes (la relecture reussie relance aussi l'evaluation).
    if (!_confirmee()) {
      notifyListeners();
      _minuteur = Timer(relectureHeureSautee, evaluer);
      return;
    }
    final PhaseFinSalle phase = phaseFinSalle(fin, maintenant);
    final DateTime? coupure = fin.coupureUtc;
    final bool finPassee = !maintenant.isBefore(fin.finPrevueUtc);
    if (!finPassee && !_entreAvantFin) {
      _entreAvantFin = true;
      // Second passage (point 8) : la presence avant la fin survit a un
      // rechargement de la page ou a une reconnexion.
      try {
        _memoire().noterPresent(_seanceId, maintenant);
      } on Object catch (e) {
        journalDev('presence avant la fin non gardee : $e');
      }
    }

    // L'heure du serveur corrige celle d'un appareil en avance : la seance
    // n'est pas finie, la phrase s'efface et reviendra a la vraie heure.
    if (!finPassee && _finieAnnoncee) {
      _finieAnnoncee = false;
      _finieJusqua = null;
      _clocheMuette = false;
    }

    // Revue du pilote du 04/12/2026 (point 1) : la cloche sonne une fois a
    // la fin prevue QUELLE QUE SOIT la phase ; l'annonce ecrite aussi, au
    // passage de la fin prevue ou a l'entree dans une salle deja finie (sans
    // la cloche).
    if (finPassee && !_finieAnnoncee) {
      _finieAnnoncee = true;
      _finieJusqua = _jusquAuCompte(
        maintenant.add(AppMouvement.annonceGesteMaintien * 2),
        coupure,
      );
      // Qui etait la avant la fin l'entend, meme au retour au premier plan ou a
      // un minuteur reveille en retard, tant que la salle n'est pas coupee ;
      // qui entre apres, non.
      final bool aLHeure =
          maintenant.difference(fin.finPrevueUtc) <= retardClocheTolere;
      final bool pasCoupee = coupure == null || maintenant.isBefore(coupure);
      // A l'heure, elle sonne meme si la coupure tombe a la fin (depassement
      // de 0 min).
      if (aLHeure || ((_entreAvantFin || _presentAvant()) && pasCoupee)) {
        _sonner(coupure);
      }
    }
    // L'avertissement des cinq minutes, chez qui conduit seulement.
    if (_enseignant &&
        phase == PhaseFinSalle.avertissement &&
        _phaseVue != PhaseFinSalle.avertissement) {
      _avertissementJusqua = maintenant.add(maintienAvertissementFin);
    }
    _phaseVue = phase;
    _maj(maintenant, phase);

    // Point 4 : l'heure de la coupure est passee depuis la marge et la salle
    // est encore la (reseau coupe, serveur muet) : elle se quitte
    // d'elle-meme, une fois. Revue adverse (B) : seulement avec l'heure du
    // serveur.
    final bool heureServeur = _serveurConnu();
    DateTime? coupureLocale = heureServeur
        ? coupure?.add(margeCoupureLocale)
        : null;
    if (_prochaineQuestion case final DateTime question
        when coupureLocale?.isBefore(question) ?? false) {
      coupureLocale = question;
    }
    if (coupureLocale != null &&
        !maintenant.isBefore(coupureLocale) &&
        !_coupureDemandee) {
      _coupureDemandee = true;
      unawaited(_sortir());
    }

    // Le prochain moment ou quelque chose change.
    final List<DateTime> prochains = <DateTime>[
      fin.finPrevueUtc,
      if (coupure != null) ...<DateTime>[
        coupure.subtract(avanceAvertissementFin),
        coupure.subtract(dureeCompteARebours),
        coupure,
      ],
      ?coupureLocale,
      ?_finieJusqua,
      ?_avertissementJusqua,
      // E : le temps restant de l'avertissement change a la minute.
      if (coupure != null &&
          _enseignant &&
          phase == PhaseFinSalle.avertissement &&
          _avertissementJusqua != null)
        ?prochaineMinuteAvantCoupure(coupure, maintenant),
    ].where((DateTime d) => d.isAfter(maintenant)).toList()..sort();
    Duration? attente = prochains.isEmpty
        ? null
        : prochains.first.difference(maintenant);
    if (phase == PhaseFinSalle.compteARebours && coupure != null) {
      // Chaque seconde : jusqu'a la seconde ronde suivante.
      final Duration reste = coupure.difference(maintenant);
      final Duration fraction = reste - Duration(seconds: reste.inSeconds);
      final Duration seconde = fraction > Duration.zero
          ? fraction
          : const Duration(seconds: 1);
      if (attente == null || seconde < attente) attente = seconde;
    }
    // Coupure passee sans heure du serveur : la sortie locale attend cette
    // heure ; elle se relit de temps en temps (l'ecran qui la recoit relance
    // aussi l'evaluation).
    if (coupure != null &&
        !heureServeur &&
        !_coupureDemandee &&
        !maintenant.isBefore(coupure)) {
      const Duration relecture = Duration(seconds: 5);
      if (attente == null || relecture < attente) attente = relecture;
    }
    if (attente != null) _minuteur = Timer(attente, evaluer);
  }

  Future<void> _sortir() async {
    // Jamais une sortie sur la seule heure de cet appareil : le serveur peut
    // avoir donne plus de temps depuis l'entree.
    if (_avantDeSortir
        case final Future<AvantDeSortir> Function(bool demander) lire) {
      final String seance = _seanceId;
      final DateTime? prochaine = _prochaineDemande;
      final bool demander =
          _sansReponse == 0 ||
          (prochaine != null && !_maintenant().isBefore(prochaine));
      final AvantDeSortir dit = await lire(demander);
      if (_libere || seance != _seanceId) return;
      if (!dit.sortir) {
        final Duration? reste = dit.reste;
        if (reste != null) {
          _coupureRepoussee = _maintenant().add(reste);
          _sansReponse = 0;
          _prochaineDemande = null;
        } else {
          // Le lien se regarde ici, sans rien demander ; le serveur, lui, de
          // moins en moins souvent, puis plus du tout.
          if (demander) {
            _sansReponse++;
            final Duration? recul = VeilleFermeture.reculApres(
              _sansReponse,
              VeilleFermeture.ecartSansReponse,
            );
            _prochaineDemande = recul == null ? null : _maintenant().add(recul);
          }
          _prochaineQuestion = _maintenant().add(
            VeilleFermeture.ecartSansReponse,
          );
        }
        _coupureDemandee = false;
        evaluer();
        return;
      }
    }
    try {
      await _fermer?.call();
    } on Object catch (e) {
      journalDev('sortie locale de la salle impossible : $e');
    }
    if (_libere) return;
    for (final VoidCallback r in _apresCoupure.toList()) {
      r();
    }
  }

  void _maj(DateTime maintenant, PhaseFinSalle phase) {
    _instant = maintenant;
    _phase = phase;
    notifyListeners();
  }

  /// La phrase de la fin reste jusqu'a [jusqua] ; cloche muette, jusqu'au
  /// compte a rebours (sans heure de coupure : toujours), sauf au telephone
  /// ([dureeCourte]) : sa duree normale.
  DateTime? _jusquAuCompte(DateTime jusqua, DateTime? coupure) {
    if (!_clocheMuette || dureeCourte) return jusqua;
    return coupure?.subtract(dureeCompteARebours);
  }

  void _sonner(DateTime? coupure) {
    final MemoireCloches memoire = _memoire();
    // J : la marque de l'appareil survit a un rechargement de la page.
    if (memoire.dejaSonnee(_seanceId) || !_sonnees().add(_seanceId)) {
      return;
    }
    memoire.noter(_seanceId, _maintenant());
    final DateTime jusqua = _finieJusqua ?? _maintenant();
    unawaited(
      // Un refus du navigateur peut aussi arriver en exception : la cloche
      // est alors muette, jamais oubliee.
      _jouer().then((bool jouee) {
        if (jouee || _libere) return;
        // Son refuse : la phrase dit « Entendre la cloche » ; elle reste
        // jusqu'au compte a rebours, sauf au telephone (sa duree normale).
        _clocheMuette = true;
        _finieJusqua = dureeCourte
            ? jusqua
            : coupure?.subtract(dureeCompteARebours);
        evaluer();
      }),
    );
  }

  /// Revue finale du 04/12 (point 5) : « Entendre la cloche », touche par la
  /// personne (ce toucher est le geste que le navigateur attend).
  Future<void> entendreCloche() async {
    final bool jouee = await _jouer();
    if (!jouee || _libere) return;
    _clocheMuette = false;
    // La cloche entendue, la phrase ne reste plus que sa duree normale.
    final DateTime normale = _maintenant().add(
      AppMouvement.annonceGesteMaintien * 2,
    );
    final DateTime? avant = _finieJusqua;
    _finieJusqua = avant != null && avant.isBefore(normale) ? avant : normale;
    evaluer();
  }

  /// Joue la cloche ; une exception vaut un son refuse.
  Future<bool> _jouer() async {
    try {
      return await _cloche().sonner();
    } on Object catch (e) {
      journalDev('cloche de fin de seance refusee : $e');
      return false;
    }
  }

  /// L'appel est fini : plus rien ne sonne ni ne se relit.
  void liberer() {
    if (_libere) return;
    _libere = true;
    _minuteur?.cancel();
    _apresCoupure.clear();
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void dispose() {
    liberer();
    super.dispose();
  }
}

/// SALLE-DECOMPTE-BARRE (directeur, 16/12/2026 : « Pourquoi ne pas utiliser
/// la meme barre ? ») : le pilote de la fin, donne par la couche de la salle
/// ([CoucheFinSeance]) a la barre du haut ([DecompteFinSeance]), qui seule
/// dit la fin. Un changement du pilote redessine qui le lit.
class PorteeFinSeance extends InheritedNotifier<PiloteFinSeance> {
  const PorteeFinSeance({
    required PiloteFinSeance pilote,
    required super.child,
    super.key,
  }) : super(notifier: pilote);

  static PiloteFinSeance? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PorteeFinSeance>()?.notifier;

  /// Ce que la fin montre a cet instant ([AfficheFinSeance.rien] hors de la
  /// salle).
  static AfficheFinSeance afficheDe(BuildContext context) =>
      de(context)?.affiche ?? AfficheFinSeance.rien;

  /// Vrai quand la fin a quelque chose a dire : la barre du haut reste
  /// alors visible, meme commandes masquees (une information qui expire ne
  /// se cache pas).
  static bool aDire(BuildContext context) =>
      afficheDe(context) != AfficheFinSeance.rien;

  /// Vrai pendant le compte (moins d'une minute) et la coupure : ce qui
  /// expire ne se cache pas, meme sous une feuille ou le profil ouvert.
  static bool presse(BuildContext context) => switch (afficheDe(context)) {
    AfficheFinSeance.compte || AfficheFinSeance.coupure => true,
    _ => false,
  };
}
