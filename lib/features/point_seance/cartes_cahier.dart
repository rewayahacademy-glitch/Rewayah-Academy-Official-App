// Le cahier de la seance, une carte par eleve (directeur, 25/12/2026, maquette
// validee) : ou il a commence, ou il s'est arrete, « A suivi » ou « A
// renforcer ». Tout est deja rempli d'apres la seance ; quand c'est juste, un
// toucher par eleve suffit. Puis on relit, et on envoie. Chaque geste est garde
// tout de suite sur l'appareil.

import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/coran/corpus_tanzil.dart' show premierVersetDeLaPage;
import '../../core/domain/enums.dart' show AppRole;
import '../../core/fraicheur/avis_ephemere.dart'
    show AvisEphemereControleur, avisEphemereProvider;
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/passage/passage.dart';
import '../../core/passage/suite_reperes.dart';
import '../../core/point_seance/brouillon_point.dart';
import '../../core/point_seance/coffre_cahiers.dart';
import '../../core/point_seance/envois_cahier.dart';
import '../../core/point_seance/passage_cahier.dart';
import '../../core/point_seance/phrase_point_envoye.dart';
import '../../core/point_seance/port_point_seance.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart';
import '../../core/suivi/texte_programme.dart';
import '../../core/tc_horloge/mon_horloge.dart' show chezMoi, heureChezMoi;
import '../../core/theme/app_delais.dart';
import '../../core/theme/app_elevation.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/version/garde_saisie.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_tile.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/selecteur_profils.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;
import '../../core/widgets/zone_saisie.dart';
import '../livres_classe/libelles_livre_classe.dart';
import '../passage/cadre_passage.dart' show CadreDuPassage;
import '../passage/mots_du_passage.dart';
import 'ancien_cahier_lu.dart';
import 'corps_et_bas_colle.dart';
import 'feuille_bien_la.dart';
import 'piece_passage.dart';
import 'piste_cartes.dart';

/// Le libelle d'une reponse.
String libelleReponsePoint(ReponsePoint r) => switch (r) {
  ReponsePoint.aSuivi => t.pointSeance.aSuivi,
  ReponsePoint.aRenforcer => t.pointSeance.aRenforcer,
  ReponsePoint.acquis => t.pointSeance.acquis,
  ReponsePoint.pasEcoute => t.pointSeance.pasEcoute,
};

/// Le libelle d'une remarque, lue par l'eleve et sa famille.
String libelleRemarquePoint(RemarquePoint r) => switch (r) {
  RemarquePoint.lecture => t.cahierEleve.remarques.lecture,
  RemarquePoint.prononciation => t.cahierEleve.remarques.prononciation,
  RemarquePoint.memorisation => t.cahierEleve.remarques.memorisation,
};

/// « A renforcer : lecture, prononciation. »
String phraseReponsePoint(ReponsePoint r, Set<RemarquePoint> remarques) =>
    r != ReponsePoint.aRenforcer || remarques.isEmpty
    ? libelleReponsePoint(r)
    : t.cahierEleve.aRenforcerQuoi(
        quoi: remarques.map(libelleRemarquePoint).join(', ').toLowerCase(),
      );

/// Le cahier de [point].
class CartesCahier extends ConsumerStatefulWidget {
  /// Cree le cahier.
  const CartesCahier({
    required this.point,
    required this.onRelire,
    required this.onFermer,
    super.key,
  });

  /// Le cahier, tel que le serveur le rend.
  final PointSeance point;

  /// Relit le cahier au serveur.
  final VoidCallback onRelire;

  /// Le cahier est parti : la page se ferme.
  final VoidCallback onFermer;

  /// Les cles des essais.
  static const Key cleConfirmer = ValueKey<String>('cahier-confirmer');

  /// Voir [cleConfirmer].
  static const Key cleEnvoyer = ValueKey<String>('point-seance-envoyer');

  /// Voir [cleConfirmer].
  static const Key cleRelire = ValueKey<String>('cahier-relire');

  /// Voir [cleConfirmer].
  static const Key clePourTous = ValueKey<String>('cahier-pour-tous');

  /// Le bandeau des reponses mises de cote.
  static const Key cleDeCote = ValueKey<String>('cahier-de-cote');

  /// Son lien : les revoir, ou revenir a ce qui est enregistre.
  static const Key cleEchanger = ValueKey<String>('cahier-de-cote-echanger');

  /// La carte de l'eleve [id].
  static Key cleCarte(String id) => ValueKey<String>('cahier-carte-$id');

  @override
  ConsumerState<CartesCahier> createState() => _EtatCartes();
}

class _EtatCartes extends ConsumerState<CartesCahier> {
  /// La direction qui a donne le cours n'a pas de paie qui attend.
  bool get _paieDite => ref.watch(sessionProvider).role != AppRole.admin;

  final Map<String, ReponsePoint> _reponses = <String, ReponsePoint>{};
  final Map<String, List<PassageCahier>> _passages =
      <String, List<PassageCahier>>{};
  final Map<String, Set<RemarquePoint>> _remarques =
      <String, Set<RemarquePoint>>{};
  final Set<String> _confirmes = <String>{};

  /// Les eleves devenus presents depuis que la page est ouverte ou gardee.
  final Set<String> _nouveaux = <String>{};

  /// Un eleve arrive apres coup, dont personne n'a encore vu la carte : rien ne
  /// part a sa place.
  bool _aConfirmer(String id) =>
      _nouveaux.contains(id) && !_confirmes.contains(id) && !_point.envoye;
  final Set<String> _ajoutes = <String>{};

  /// Ce que le brouillon garde quand on relisait tout.
  static const String _relectureIci = 'relecture';

  /// La carte ouverte ; `null` : on relit tout.
  String? _ici;

  final GlobalKey<EtatPiste> _piste = GlobalKey<EtatPiste>();

  /// Les cartes que « Meme passage » a remplies : l'enseignant n'y a rien fait.
  final Set<String> _remplies = <String>{};

  /// La carte dont le passage vient d'etre donne a la classe, tant que
  /// l'enseignant ne l'a pas retouchee.
  String? _modele;

  /// Les passages d'avant chaque changement, par eleve : « Annuler le
  /// changement ».
  final Map<String, List<List<PassageCahier>>> _avant =
      <String, List<List<PassageCahier>>>{};

  /// Les reponses mises de cote : celles d'ici, que le serveur a refusees, ou,
  /// quand la page les montre ([_miennes]), ce qui se changeait sur le point
  /// enregistre.
  BrouillonPoint? _autre;
  bool _miennes = false;

  /// Le serveur vient de dire que le delai est passe ; la page relue le dira
  /// aussi.
  bool _tropTard = false;

  /// Tant que le point est ouvert, aucune mise a jour ne recharge la page.
  final void Function() _rendreGarde = GardeSaisie.armer();

  Timer? _secondAppui;
  bool _sansGarder = false;

  late final TextEditingController _note;
  bool _envoi = false;
  String? _echec;

  PointSeance get _point => widget.point;
  bool get _modifiable => _point.peutEnvoyer;

  /// Les eleves qui ont une carte : les presents, puis ceux qu'on a ajoutes.
  List<ElevePoint> get _eleves => <ElevePoint>[
    ..._point.eleves,
    for (final ElevePoint e in _point.aAjouter)
      if (_ajoutes.contains(e.eleveId)) e,
  ];

  @override
  void initState() {
    super.initState();
    _note = TextEditingController();
    _reprendre();
    _note.addListener(_noteChangee);
    if (_point.envoye || _autre != null) _laisserPasserLeSecondAppui();
  }

  /// La page repart de ce que l'appareil garde pour ce point, sinon de ce que le
  /// serveur a.
  void _reprendre() {
    final EnvoiCahier? envoi = ref.read(envoisCahierProvider)[_point.seanceId];
    final BrouillonPoint? garde =
        ref.read(brouillonsPointProvider)[_point.seanceId] ??
        envoi?.versBrouillon();
    // Prepare comme neuf sur un cahier deja envoye d'ailleurs, ou le delai
    // passe : ce qui est au serveur fait foi, et le reste attend de cote. Une
    // correction, elle, se montre toujours.
    final bool repris =
        garde != null &&
        _modifiable &&
        (!_point.envoye ||
            garde.correction ||
            (envoi?.avant.isNotEmpty ?? false));
    if (repris) {
      _autre = garde.deCote;
      _miennes = garde.miennes;
    } else {
      _miennes = false;
      final BrouillonPoint? autre = garde == null || garde.miennes
          ? garde
          : garde.deCote ?? garde;
      // Encore en route, il n'est pas refuse.
      _autre = envoi == null && (autre?.repond ?? false) ? autre : null;
    }
    _montrer(repris ? garde : null);
    // Un cahier envoye s'ouvre sur la relecture ; sinon la ou l'on etait.
    final List<ElevePoint> eleves = _eleves;
    if (repris && garde.ici == _relectureIci && !garde.miennes) {
      _nouveaux.addAll(<String>[
        for (final ElevePoint e in eleves)
          if (!_confirmes.contains(e.eleveId)) e.eleveId,
      ]);
    }
    final ElevePoint? nouveau = _premierAConfirmer;
    _ici = nouveau != null
        ? nouveau.eleveId
        : _point.envoye || !_modifiable || _autre != null || eleves.isEmpty
        ? null
        : repris &&
              (garde.ici == _relectureIci || _confirmes.length >= eleves.length)
        ? null
        : eleves
              .firstWhere(
                (ElevePoint e) => e.eleveId == (repris ? garde.ici : null),
                orElse: () => eleves.first,
              )
              .eleveId;
  }

  /// Les gestes de [b] a la place de ceux de la page ; `null` : aucun.
  void _montrer(BrouillonPoint? b) {
    for (final Map<String, Object?> m in <Map<String, Object?>>[
      _reponses,
      _passages,
      _remarques,
      _avant,
    ]) {
      m.clear();
    }
    _confirmes.clear();
    _nouveaux.clear();
    _ajoutes.clear();
    _remplies.clear();
    _modele = null;
    _echec = null;
    if (b != null) {
      _reponses.addAll(b.reponses);
      _passages.addAll(b.passages);
      _remarques.addAll(b.remarques);
      _ajoutes.addAll(b.ajoutes);
      _confirmes.addAll(b.confirmes);
    }
    _sansGarder = true;
    _note.text = b?.note ?? _point.note ?? '';
    _sansGarder = false;
  }

  /// Le bouton qui vient d'apparaitre ne prend pas le second d'un double appui :
  /// il etait pour celui d'avant.
  void _laisserPasserLeSecondAppui() {
    _secondAppui?.cancel();
    _secondAppui = Timer(AppDelais.secondAppui, () {});
  }

  /// Une feuille vient de se fermer : la page n'entend rien, le temps d'un double
  /// appui. Le second traversait la feuille et notait un eleve hors de l'ecran.
  bool _sourde = false;
  Timer? _feuilleFermee;

  void _apresFeuille() {
    if (!mounted) return;
    _feuilleFermee?.cancel();
    setState(() => _sourde = true);
    _feuilleFermee = Timer(AppDelais.secondAppui, () {
      if (mounted) setState(() => _sourde = false);
    });
  }

  bool get _tropTot => _secondAppui?.isActive ?? false;

  /// Le point que le serveur a deja se relit : rien ne part sans l'avoir montre.
  bool get _attendLeServeur =>
      _autre != null &&
      !_point.envoye &&
      (ref.read(brouillonsPointProvider)[_point.seanceId]?.correction ?? false);

  /// Montre les reponses mises de cote a la place de celles de la page, qui
  /// prennent leur place : aucune des deux ne se perd.
  void _echanger() {
    if (_tropTot || _envoi) return;
    final BrouillonPoint autre = _autre!;
    setState(() {
      final BrouillonPoint ici = _brouillon(seul: true);
      _miennes = !_miennes;
      _autre = ici;
      _montrer(autre);
      // Revues, pas confirmees : elles ne sont pas enregistrees.
      _confirmes.clear();
      _ici = null;
    });
    _laisserPasserLeSecondAppui();
    _garder();
  }

  @override
  void didUpdateWidget(CartesCahier ancien) {
    super.didUpdateWidget(ancien);
    if (identical(ancien.point, widget.point)) return;
    // La carte d'un eleve qui n'est plus au cahier ne reste pas ouverte.
    final List<ElevePoint> eleves = _eleves;
    if (_ici != null && !eleves.any((ElevePoint e) => e.eleveId == _ici)) {
      _ici = eleves.isEmpty ? null : eleves.first.eleveId;
    }
    // La presence d'un eleve vient d'etre corrigee, d'ici ou par la direction :
    // sa carte s'ouvre, a confirmer.
    final Set<String> avant = <String>{
      for (final ElevePoint e in ancien.point.eleves) e.eleveId,
    };
    _nouveaux.addAll(<String>[
      for (final ElevePoint e in _point.eleves)
        if (!avant.contains(e.eleveId)) e.eleveId,
    ]);
    _ici ??= _premierAConfirmer?.eleveId;
  }

  @override
  void dispose() {
    _rendreGarde();
    _secondAppui?.cancel();
    _feuilleFermee?.cancel();
    _note.dispose();
    super.dispose();
  }

  // --- Ce qui se montre et s'envoie : ce que la personne a touche, sinon ce
  // que le serveur a, sinon ce qu'il propose.

  Map<String, ReponsePoint> get _toutesReponses => <String, ReponsePoint>{
    ...fusionnerReponses(_point, _reponses),
    for (final ElevePoint e in _point.aAjouter)
      if (_ajoutes.contains(e.eleveId))
        e.eleveId: _reponses[e.eleveId] ?? ReponsePoint.aSuivi,
  };

  List<PassageCahier> _passagesDe(ElevePoint e) =>
      _passages[e.eleveId] ??
      (_point.envoye || e.passages.isNotEmpty
          ? e.passages
          : <PassageCahier>[
              if (e.propose?.passage case final Passage p) PassageCahier(p),
            ]);

  Set<RemarquePoint> _remarquesDe(ElevePoint e) =>
      _toutesReponses[e.eleveId] == ReponsePoint.aRenforcer
      ? _remarques[e.eleveId] ?? e.remarques
      : const <RemarquePoint>{};

  /// Quelque chose differe de ce que le serveur a deja : sans changement, une
  /// correction n'est pas proposee, et le meme cahier ne repart pas.
  bool get _change =>
      _ajoutes.isNotEmpty ||
      _note.text.trim() != (_point.note ?? '').trim() ||
      _point.eleves.any(_differeDuServeur);

  bool _differeDuServeur(ElevePoint e) =>
      _differe(e, e.reponse, e.passages, e.remarques);

  bool _differe(
    ElevePoint e,
    ReponsePoint? reponse,
    List<PassageCahier> passages,
    Set<RemarquePoint> remarques,
  ) =>
      _toutesReponses[e.eleveId] != reponse ||
      !listEquals(passagesComplets(_passagesDe(e)), passages) ||
      !setEquals(_remarquesDe(e), remarques);

  /// Ce que la carte de [e] montre n'est ni au serveur, ni dans l'envoi
  /// [enRoute].
  bool _pasEnregistre(ElevePoint e, EnvoiCahier? enRoute) => enRoute != null
      ? _differe(
          e,
          enRoute.reponses[e.eleveId],
          enRoute.passages[e.eleveId] ?? const <PassageCahier>[],
          enRoute.remarques[e.eleveId] ?? const <RemarquePoint>{},
        )
      : _point.envoye && _differeDuServeur(e);

  void _garder() {
    if (!_modifiable) return;
    unawaited(
      ref
          .read(brouillonsPointProvider.notifier)
          .garder(_point.seanceId, _brouillon()),
    );
  }

  /// Les gestes de la page ; [seul] : sans ceux mis de cote.
  BrouillonPoint _brouillon({bool seul = false}) => BrouillonPoint(
    correction: _point.envoye,
    reponses: Map<String, ReponsePoint>.of(_reponses),
    note: _note.text == (_point.note ?? '') ? null : _note.text,
    passages: Map<String, List<PassageCahier>>.of(_passages),
    remarques: Map<String, Set<RemarquePoint>>.of(_remarques),
    confirmes: Set<String>.of(_confirmes),
    ajoutes: Set<String>.of(_ajoutes),
    ici: _ici ?? _relectureIci,
    deCote: seul ? null : _autre,
    miennes: !seul && _miennes,
  );

  /// Une note changee suffit a proposer la correction.
  void _noteChangee() {
    if (_sansGarder) return;
    setState(() {});
    _garder();
  }

  void _changer(VoidCallback geste) {
    setState(() {
      _echec = null;
      geste();
    });
    _garder();
  }

  void _poserPassages(ElevePoint e, List<PassageCahier> passages) =>
      _changer(() {
        (_avant[e.eleveId] ??= <List<PassageCahier>>[]).add(_passagesDe(e));
        _passages[e.eleveId] = passages;
        _confirmes.remove(e.eleveId);
        _aLui(e.eleveId);
      });

  void _annulerPassages(ElevePoint e) => _changer(() {
    _passages[e.eleveId] = _avant[e.eleveId]!.removeLast();
    _confirmes.remove(e.eleveId);
    _aLui(e.eleveId);
  });

  /// L'enseignant vient de toucher la carte [id] : « Meme passage pour toute la
  /// classe » ne la remplit plus, et son « Annuler » ne la defait plus.
  void _aLui(String id) {
    _remplies.remove(id);
    if (_modele == id) _modele = null;
  }

  void _repondre(String eleve, ReponsePoint reponse) => _changer(() {
    _reponses[eleve] = reponse;
    _aLui(eleve);
  });

  void _remarquer(ElevePoint e, RemarquePoint r) => _changer(() {
    _aLui(e.eleveId);
    final Set<RemarquePoint> suite = Set<RemarquePoint>.of(_remarquesDe(e));
    suite.contains(r) ? suite.remove(r) : suite.add(r);
    _remarques[e.eleveId] = <RemarquePoint>{
      for (final RemarquePoint x in RemarquePoint.values)
        if (suite.contains(x)) x,
    };
  });

  int get _rang => _eleves.indexWhere((ElevePoint e) => e.eleveId == _ici);

  void _aller(int rang) {
    final List<ElevePoint> eleves = _eleves;
    if (rang < 0 || rang > eleves.length) return;
    _ouvrirCarte(() => rang == eleves.length ? null : eleves[rang].eleveId);
  }

  /// Change de carte : on arrive toujours en haut de la suivante.
  void _ouvrirCarte(String? Function() geste) {
    _piste.currentState?.remonter();
    _changer(() => _ici = geste());
  }

  /// Le premier passage de [e] sans fin.
  bool _sansFin(ElevePoint e) =>
      _passagesDe(e).any((PassageCahier p) => !p.passage.complet);

  /// Vrai quand un passage de [e] n'a pas de fin : on le dit, rien n'avance.
  bool _manqueFin(ElevePoint e) {
    if (!_sansFin(e)) return false;
    if (_ici != e.eleveId) _aller(_eleves.indexOf(e));
    ref
        .read(avisEphemereProvider.notifier)
        .echec(t.cahierEleve.manqueFin(prenom: e.prenom));
    return true;
  }

  void _confirmer() {
    final int rang = _rang;
    if (rang < 0 || _manqueFin(_eleves[rang])) return;
    final String ici = _eleves[rang].eleveId;
    _ouvrirCarte(() {
      _confirmes.add(ici);
      _aLui(ici);
      return _suivant(ici)?.eleveId;
    });
  }

  /// La prochaine carte a confirmer apres celle de [ici], puis celles d'avant ;
  /// `null` : il ne reste qu'a relire. Un cahier deja envoye est confirme.
  ElevePoint? _suivant(String ici) {
    if (_point.envoye) return null;
    final List<ElevePoint> eleves = _eleves;
    final int rang = eleves.indexWhere((ElevePoint e) => e.eleveId == ici);
    return <ElevePoint>[
      ...eleves.skip(rang + 1),
      ...eleves.take(rang),
    ].where((ElevePoint e) => !_confirmes.contains(e.eleveId)).firstOrNull;
  }

  /// Vrai quand l'enseignant a deja fait quelque chose sur la carte [id].
  bool _touchee(String id) =>
      !_remplies.contains(id) &&
      (_confirmes.contains(id) ||
          _passages.containsKey(id) ||
          _reponses.containsKey(id) ||
          _remarques.containsKey(id));

  /// Le passage de [modele] pour toute la classe : jamais la reponse, et jamais
  /// une carte que l'enseignant a deja touchee ; l'avis le dit et propose
  /// « Annuler ».
  void _pourTous(ElevePoint modele) {
    if (_manqueFin(modele)) return;
    final List<PassageCahier> passages = _passagesDe(modele);
    final List<String> gardent = <String>[
      for (final ElevePoint e in _eleves)
        if (e.eleveId != modele.eleveId && _touchee(e.eleveId)) e.prenom,
    ];
    final Map<String, List<PassageCahier>> passagesAvant =
        Map<String, List<PassageCahier>>.of(_passages);
    final Set<String> confirmesAvant = Set<String>.of(_confirmes);
    final Set<String> rempliesAvant = Set<String>.of(_remplies);
    _ouvrirCarte(() {
      _confirmes.add(modele.eleveId);
      _aLui(modele.eleveId);
      _modele = modele.eleveId;
      for (final ElevePoint e in _eleves) {
        if (e.eleveId == modele.eleveId || _touchee(e.eleveId)) continue;
        _passages[e.eleveId] = passages;
        _remplies.add(e.eleveId);
        if (_toutesReponses[e.eleveId] != null) _confirmes.add(e.eleveId);
      }
      return _eleves
          .where((ElevePoint e) => !_confirmes.contains(e.eleveId))
          .firstOrNull
          ?.eleveId;
    });
    ref
        .read(avisEphemereProvider.notifier)
        .reussite(
          <String>[
            t.cahierEleve.pourTousFait,
            if (gardent.length == 1)
              t.cahierEleve.garde(prenom: gardent.single)
            else if (gardent.isNotEmpty)
              t.cahierEleve.gardent(prenoms: gardent.join(', ')),
          ].join(' '),
          libelleAnnuler: t.commun.annuler,
          onAnnuler: () {
            if (!mounted || _envoi) return;
            _ouvrirCarte(() {
              // Une carte touchee depuis garde ce que l'enseignant y a fait.
              if (_modele == modele.eleveId &&
                  !confirmesAvant.contains(_modele)) {
                _confirmes.remove(_modele);
              }
              _modele = null;
              for (final String id in _remplies.toList()) {
                switch (passagesAvant[id]) {
                  case final List<PassageCahier> avant:
                    _passages[id] = avant;
                  case null:
                    _passages.remove(id);
                }
                if (!confirmesAvant.contains(id)) _confirmes.remove(id);
                if (!rempliesAvant.contains(id)) _remplies.remove(id);
              }
              return modele.eleveId;
            });
          },
        );
  }

  void _ajouterEleve(ElevePoint e) => _ouvrirCarte(() {
    _ajoutes.add(e.eleveId);
    return e.eleveId;
  });

  /// « Il etait bien la » : le serveur corrige la presence de [h], puis la page
  /// se relit avec sa carte.
  Future<void> _bienLa(EleveHorsPoint h) async {
    final PortPointSeance? port = ref.read(portPointSeanceProvider);
    if (_tropTot || _envoi || port == null) return;
    // Sans reponse, ou refuse : le serveur a pu changer entre-temps.
    bool aRelire = false;
    final bool fait = await demanderBienLa(
      context,
      prenom: h.prenom,
      corriger: (String motif) async {
        aRelire = true;
        await port.corrigerPresence(
          _point.seanceId,
          eleveId: h.eleveId!,
          motif: motif,
        );
      },
    );
    if (!mounted) return;
    _apresFeuille();
    if (!fait) {
      if (aRelire) widget.onRelire();
      return;
    }
    ref
        .read(avisEphemereProvider.notifier)
        .reussite(t.pointSeance.bienLa.fait(prenom: h.prenom));
    widget.onRelire();
  }

  String _phraseRefus(RefusPoint refus) => switch (refus) {
    // L'eleve a ecouter n'est pas sur la page : elle date d'avant, elle se relit.
    RefusPoint.eleveTireSansReponse => switch (_sansReponse) {
      final ElevePoint e => t.cahierEleve.manqueReponse(prenom: e.prenom),
      null => t.pointSeance.refusPresents,
    },
    RefusPoint.delaiDepasse => t.pointSeance.refusDelai,
    RefusPoint.seanceNonTenue => t.pointSeance.nonTenue,
    RefusPoint.presentsChanges => t.pointSeance.refusPresents,
    RefusPoint.aucunPresent => t.pointSeance.refusReseau,
    RefusPoint.pageHorsCoran => t.pointSeance.refusAutre,
    RefusPoint.refuse => t.pointSeance.refusAcces,
    RefusPoint.dejaEnvoye => t.pointSeance.refusDejaEnvoye,
    RefusPoint.dejaClose => t.pointSeance.clos,
    RefusPoint.presenceDecidee || RefusPoint.autre => t.pointSeance.refusAutre,
    RefusPoint.reseau => t.pointSeance.refusReseau,
  };

  /// Le premier eleve arrive apres coup et pas encore confirme.
  ElevePoint? get _premierAConfirmer =>
      _eleves.where((ElevePoint e) => _aConfirmer(e.eleveId)).firstOrNull;

  /// Le premier eleve sans reponse : celui qu'il fallait ecouter, ou un eleve
  /// arrive apres coup.
  ElevePoint? get _sansReponse {
    final Map<String, ReponsePoint> reponses = _toutesReponses;
    for (final ElevePoint e in _eleves) {
      if (reponses[e.eleveId] == null || _aConfirmer(e.eleveId)) return e;
    }
    return null;
  }

  Future<void> _envoyer() async {
    if (_envoi || _tropTot || _attendLeServeur) return;
    if (ref.read(portPointSeanceProvider) == null) return;
    if (_point.envoye && !_change) return;
    if (_eleves.any(_manqueFin)) return;
    // Lu avant l'attente : le cahier recu ne doit plus etre reclame, meme si la
    // personne a deja quitte la page.
    final ProviderContainer portee = ProviderScope.containerOf(
      context,
      listen: false,
    );
    final String seanceId = _point.seanceId;
    // La page peut dater d'avant un depart fait sans elle.
    final bool correction =
        _point.envoye ||
        (ref.read(brouillonsPointProvider)[seanceId]?.correction ?? false);
    final GoRouter routeur = GoRouter.of(context);
    final VoidCallback fermer = widget.onFermer;
    final String note = _note.text.trim();
    final Map<String, List<PassageCahier>> passages =
        <String, List<PassageCahier>>{
          for (final ElevePoint e in _eleves)
            e.eleveId: passagesComplets(_passagesDe(e)),
        };
    setState(() {
      _envoi = true;
      _echec = null;
    });
    try {
      final SortEnvoi sort = await portee
          .read(envoisCahierProvider.notifier)
          .confirmer(
            seanceId,
            reponses: _toutesReponses,
            correction: correction,
            note: note.isEmpty ? null : note,
            // Sans aucun passage, la page que la salle a notee reste.
            page:
                passages.values.every((List<PassageCahier> p) => p.isEmpty) &&
                    _point.eleves.every((ElevePoint e) => e.passages.isEmpty)
                ? _point.pageArret
                : null,
            passages: passages,
            remarques: <String, Set<RemarquePoint>>{
              for (final ElevePoint e in _eleves) e.eleveId: _remarquesDe(e),
            },
            ajoutes: Set<String>.of(_ajoutes),
          );
      // Il reste des gestes que l'envoi ne porte pas, ou que l'appareil n'a pas
      // pu garder : la page reste ouverte avec eux.
      final bool reste = portee
          .read(brouillonsPointProvider)
          .containsKey(seanceId);
      portee.invalidate(pointSeanceProvider(seanceId));
      relireApresPoint(portee.invalidate);
      final AvisEphemereControleur avis = portee.read(
        avisEphemereProvider.notifier,
      )..oublier(cleAvisCahier(seanceId));
      switch (sort) {
        case EnvoiGarde(surAppareil: false):
          avis.echec(t.pointSeance.pasGardeEnvoi);
        case EnvoiGarde():
          avis.reussite(t.pointSeance.enRoute);
        case EnvoiRecu() when correction:
          avis.reussite(t.pointSeance.corrige);
        case EnvoiRecu(:final PointSeance? point):
          avis.reussite(
            phrasePointEnvoye(point?.envoyeLe, maintenant: DateTime.now()),
          );
      }
      // La page se ferme, sauf si la personne est deja ailleurs.
      if (!reste &&
          cheminAffiche(routeur) == Routes.pointSeancePour(seanceId)) {
        fermer();
      }
    } on EchecPointSeance catch (e) {
      // Deja envoye, ou trop tard : ce que le serveur a fait foi. Les reponses
      // d'ici sont de cote, la page le dit (`_deCote`) ; l'avis du haut n'est
      // qu'un echo, qui reste quand la page se relit.
      if (e.refus == RefusPoint.dejaEnvoye ||
          e.refus == RefusPoint.dejaClose ||
          e.refus == RefusPoint.delaiDepasse) {
        portee.read(avisEphemereProvider.notifier).echec(_phraseRefus(e.refus));
        portee.invalidate(pointSeanceProvider(seanceId));
        relireApresPoint(portee.invalidate);
        if (mounted && e.refus == RefusPoint.delaiDepasse) {
          setState(() => _tropTard = true);
        }
        return;
      }
      if (!mounted) return;
      setState(() => _echec = _phraseRefus(e.refus));
      if (e.refus == RefusPoint.presentsChanges ||
          e.refus == RefusPoint.eleveTireSansReponse) {
        widget.onRelire();
      }
    } on Object {
      if (mounted) setState(() => _echec = t.pointSeance.refusReseau);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final EnvoiCahier? enRoute = ref.watch(
      envoisCahierProvider.select(
        (Map<String, EnvoiCahier> e) => e[_point.seanceId],
      ),
    );
    // Refuses pendant que la page est ouverte, avec ou sans la personne : la
    // page revient a ce que le serveur a.
    ref.listen<BrouillonPoint?>(
      brouillonsPointProvider.select(
        (Map<String, BrouillonPoint> b) => b[_point.seanceId]?.deCote,
      ),
      (BrouillonPoint? _, BrouillonPoint? autre) {
        if (autre == null || identical(autre, _autre)) return;
        setState(_reprendre);
        _laisserPasserLeSecondAppui();
      },
    );
    final Set<PlaceCoffre> pasGardes = ref.watch(pasGardesProvider);
    final String? attente = _envoi
        ? null
        : enRoute != null
        ? pasGardes.contains((RayonCahier.envois, _point.seanceId))
              ? t.pointSeance.pasGardeEnvoi
              : enRoute.ancien
              ? t.pointSeance.ancien
              : t.pointSeance.enRoute
        : pasGardes.contains((RayonCahier.brouillons, _point.seanceId))
        ? t.pointSeance.pasGarde
        : null;
    final int rang = _rang;
    final List<ElevePoint> eleves = _eleves;
    return AbsorbPointer(
      absorbing: _sourde,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (attente != null) ...<Widget>[
            BandeauAttention(
              key: const ValueKey<String>('point-seance-en-route'),
              ton: TonEtat.avertissement,
              titre: enRoute == null
                  ? t.pointSeance.pasGardeTitre
                  : t.enseignant.cahier.enFileTitre,
              message: attente,
            ),
            Ecart.vXl,
          ],
          if (_autre != null) ...<Widget>[_deCote(), Ecart.vXl],
          if (_modifiable) ...<Widget>[
            SelecteurProfils(
              profils: <ProfilSelectionnable>[
                for (final ElevePoint e in _eleves)
                  ProfilSelectionnable(
                    id: e.eleveId,
                    prenom: e.prenom,
                    etat: _confirme(e.eleveId)
                        ? t.cahierEleve.etats.confirme
                        : t.cahierEleve.etats.aConfirmer,
                    point: _confirme(e.eleveId)
                        ? PointStatut.succes
                        : PointStatut.neutre,
                  ),
              ],
              selectionId: _ici,
              onSelection: (String id) =>
                  _aller(_eleves.indexWhere((ElevePoint e) => e.eleveId == id)),
            ),
            Ecart.vLg,
          ],
          // Une carte a la fois, qui suit le doigt. La page seule defile, et le
          // bouton reste a portee.
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints place) =>
                CorpsEtBasColle(
                  couvre: !_enGrand(context, place.maxWidth),
                  corps: PisteCartes(
                    key: _piste,
                    rang: rang < 0 ? eleves.length : rang,
                    // Apres la derniere carte, on relit tout.
                    nombre: _modifiable && eleves.isNotEmpty
                        ? eleves.length + 1
                        : 1,
                    cle: (int i) => !_modifiable || i >= eleves.length
                        ? const ValueKey<String>('cahier-relecture')
                        : CartesCahier.cleCarte(eleves[i].eleveId),
                    carte: (BuildContext context, int i) =>
                        !_modifiable || i >= eleves.length
                        ? _Borne(
                            largeur: AppPage.largeurReglages,
                            child: _relecture(context, enRoute),
                          )
                        : _carte(context, eleves[i]),
                    onRang: _aller,
                  ),
                  bas: rang < 0
                      ? const SizedBox.shrink()
                      : _bas(context, eleves[rang]),
                ),
          ),
        ],
      ),
    );
  }

  bool _confirme(String id) =>
      _confirmes.contains(id) || (_point.envoye && !_miennes);

  /// Les reponses d'ici que le serveur n'a pas : la page le dit, et mene des unes
  /// aux autres.
  Widget _deCote() => BandeauAttention(
    key: CartesCahier.cleDeCote,
    titre: _miennes ? t.pointSeance.deCote.miennes : t.pointSeance.deCote.titre,
    message:
        !_modifiable && !_miennes && (_point.envoye || _point.closeLe != null)
        // Le bandeau du point, juste dessous, dit deja pourquoi.
        ? ''
        : _point.closeLe != null
        ? t.pointSeance.clos
        : !_modifiable || _tropTard
        ? t.pointSeance.refusDelai
        : _miennes
        ? t.pointSeance.deCote.remplace
        : t.pointSeance.deCote.dejaEnvoye,
    action: _attendLeServeur
        ? null
        : LienFleche(
            key: CartesCahier.cleEchanger,
            libelle: _miennes
                ? t.pointSeance.deCote.revenir
                : t.pointSeance.deCote.revoir,
            alignerEnDebut: true,
            onPress: _echanger,
          ),
  );

  /// Le bouton de la carte, colle au bas de l'ecran tant qu'elle depasse.
  Widget _bas(BuildContext context, ElevePoint e) {
    final ElevePoint? suivant = _suivant(e.eleveId);
    // Un seul eleve : rien a relire, sa carte s'envoie.
    final bool seul = _eleves.length == 1 && !_point.envoye;
    final Color page = Theme.of(context).scaffoldBackgroundColor;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints place) {
        // En grand, sous la colonne des commandes : la page reste entiere.
        final bool grand = _enGrand(context, place.maxWidth);
        final Widget bouton = _toutesReponses[e.eleveId] == null
            ? _action(
                const ValueKey<String>('point-seance-manque-tire'),
                t.cahierEleve.manqueReponse(prenom: e.prenom),
                () => unawaited(_montrerReponses()),
                pleine: grand,
              )
            : seul
            ? _action(
                CartesCahier.cleEnvoyer,
                t.cahierEleve.envoyer,
                _envoyer,
                pleine: grand,
              )
            : _action(
                CartesCahier.cleConfirmer,
                suivant == null
                    ? t.cahierEleve.confirmerRelire
                    : t.cahierEleve.confirmerPuis(prenom: suivant.prenom),
                _confirmer,
                pleine: grand,
              );
        // A cote de la page, il prend toute sa colonne.
        if (grand) {
          final double marge = _CarteEleve.margeDe(context);
          return Align(
            heightFactor: 1,
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: marge,
                vertical: AppSpacing.md,
              ),
              child: SizedBox(
                width: CadreDuPassage.commandes,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: AppRadius.arrondiMd,
                    boxShadow: AppElevation.niveau2(
                      AppPalette.of(context).ombre,
                    ),
                  ),
                  child: bouton,
                ),
              ),
            ),
          );
        }
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const <double>[0, 0.35],
              colors: <Color>[page.withValues(alpha: 0), page],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: bouton,
          ),
        );
      },
    );
  }

  /// Vrai quand la page tient a cote de ses commandes.
  static bool _enGrand(BuildContext context, double largeur) =>
      CadreDuPassage.enColonnes(largeur - 2 * _CarteEleve.margeDe(context));

  /// La reponse attendue de l'eleve ouvert vient a l'ecran.
  Future<void> _montrerReponses() async {
    final BuildContext? la = _reponsesIci.currentContext;
    if (la == null) return;
    await Scrollable.ensureVisible(
      la,
      alignment: 0.3,
      duration: AppMouvement.duree(context, AppMouvement.descente),
    );
  }

  final GlobalKey _reponsesIci = GlobalKey();

  Widget _carte(BuildContext context, ElevePoint e) {
    final List<PassageCahier> passages = _passagesDe(e);
    final bool seul = _eleves.length == 1 && !_point.envoye;
    final TextStyle doux = AppPalette.of(context).inkMuted
        .applyTo(Theme.of(context).textTheme.bodyMedium!);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints place) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _CarteEleve(
            eleve: e,
            passages: passages,
            pageMontree: _point.pageArret,
            reponse: _toutesReponses[e.eleveId],
            remarques: _remarquesDe(e),
            cleReponses: e.eleveId == _ici ? _reponsesIci : null,
            onPassages: (List<PassageCahier> p) => _poserPassages(e, p),
            onFeuilleFermee: _apresFeuille,
            onAnnuler: (_avant[e.eleveId] ?? const <Object>[]).isEmpty
                ? null
                : () => _annulerPassages(e),
            onReponse: (ReponsePoint r) => _repondre(e.eleveId, r),
            onRemarque: (RemarquePoint r) => _remarquer(e, r),
            onPourTous:
                _eleves.length > 1 && !_point.envoye && passages.isNotEmpty
                ? () => _pourTous(e)
                : null,
            // En grand, la reponse est a cote de la page : rien a aller
            // chercher sous elle.
            grand:
                passages.isNotEmpty &&
                piecePassage(passages.last.passage) != null &&
                _enGrand(context, place.maxWidth),
          ),
          // La page s'est relue sur la carte d'un nouvel eleve : pourquoi se dit ici.
          if (!seul && _aConfirmer(e.eleveId))
            LocalFeedback(
              message: _echec,
              nature: NatureAvis.echec,
              persistant: true,
            ),
          if (seul) ...<Widget>[
            Ecart.vLg,
            LocalFeedback(
              message: _echec,
              nature: NatureAvis.echec,
              persistant: true,
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: CartesCahier.cleRelire,
                libelle: t.cahierEleve.relire,
                alignerEnDebut: true,
                onPress: () => _aller(1),
              ),
            ),
            if (_paieDite) Text(t.cahierEleve.paieAttend, style: doux),
          ],
          ..._partiels(doux),
        ],
      ),
    );
  }

  /// Ceux dont la carte vient si l'enseignant les a ecoutes.
  List<Widget> _partiels(TextStyle doux) {
    final List<ElevePoint> partiels = <ElevePoint>[
      for (final ElevePoint x in _point.aAjouter)
        if (!_ajoutes.contains(x.eleveId)) x,
    ];
    return <Widget>[
      if (partiels.isNotEmpty) ...<Widget>[
        Ecart.vXl,
        Text(t.cahierEleve.enPartie, style: doux),
        for (final ElevePoint x in partiels)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: ValueKey<String>('cahier-ajouter-${x.eleveId}'),
              libelle: t.cahierEleve.ajouterCarte(dePrenom: deDevant(x.prenom)),
              alignerEnDebut: true,
              onPress: () => _ajouterEleve(x),
            ),
          ),
      ],
    ];
  }

  /// L'enseignant peut dire que [h] etait bien la : la direction n'a pas decide,
  /// et le point se change encore.
  bool _corrigeable(EleveHorsPoint h) =>
      _modifiable &&
      h.eleveId != null &&
      h.presence != PresencePoint.excusee &&
      h.presence != PresencePoint.presente;

  /// Ce que la ligne de [h] dit. Personne n'etait present : aucune lecon ne
  /// l'attend.
  String _dire(EleveHorsPoint h) => switch (h.presence) {
    PresencePoint.presente => t.pointSeance.bienLa.fait(prenom: h.prenom),
    PresencePoint.absente || PresencePoint.excusee =>
      _eleves.isEmpty ? t.pointSeance.absent : t.cahierEleve.absentRecoit,
    PresencePoint.partielle =>
      _eleves.isEmpty ? t.pointSeance.enPartie : t.cahierEleve.enPartieRecoit,
    PresencePoint.inconnue => t.cahierEleve.presenceInconnue,
  };

  /// Rouvre la presence de [h] ; nul quand le serveur ne le permet pas.
  VoidCallback? _corriger(EleveHorsPoint h) {
    if (!_corrigeable(h)) return null;
    return () => unawaited(_bienLa(h));
  }

  /// Ouvre la carte de [e] ; apres le delai, la ligne se lit seulement.
  VoidCallback? _ouvrir(ElevePoint e) {
    if (!_modifiable) return null;
    return () {
      if (_tropTot) return;
      _aller(_eleves.indexWhere((ElevePoint x) => x.eleveId == e.eleveId));
    };
  }

  /// Le bouton plein de l'ecran, le seul : confirmer, ou envoyer.
  Widget _action(
    Key cle,
    String libelle,
    VoidCallback geste, {
    bool pleine = false,
  }) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: ActionPrincipale(
      key: cle,
      libelle: libelle,
      enCours: _envoi,
      pleineLargeur: pleine ? true : null,
      onPress: geste,
    ),
  );

  Widget _relecture(BuildContext context, EnvoiCahier? enRoute) {
    final DateTime? jusqua = _point.modifiableJusqua;
    final Map<String, ReponsePoint> reponses = _toutesReponses;
    final ElevePoint? sansReponse = _sansReponse;
    final TextStyle doux = AppPalette.of(context).inkMuted
        .applyTo(Theme.of(context).textTheme.bodyMedium!);
    final DateTime? close = _point.closeLe;
    final bool personne = _eleves.isEmpty;
    final List<EleveHorsPoint> hors = <EleveHorsPoint>[
      for (final EleveHorsPoint h in _point.horsPoint)
        if (!_eleves.any((ElevePoint e) => e.eleveId == h.eleveId)) h,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (close != null) ...<Widget>[
          BandeauAttention(
            key: const ValueKey<String>('point-seance-clos'),
            ton: TonEtat.succes,
            titre: phrasePointEnvoye(close, maintenant: DateTime.now()),
            message: t.pointSeance.clos,
          ),
          Ecart.vXl,
          if (_point.ancien case final Map<String, Object?> a)
            AncienCahierLu(ancien: a),
        ] else if (_point.envoye && !_miennes) ...<Widget>[
          BandeauAttention(
            key: const ValueKey<String>('point-seance-envoye'),
            ton: TonEtat.succes,
            titre: phrasePointEnvoye(
              _point.envoyeLe,
              maintenant: DateTime.now(),
            ),
            message: _modifiable && jusqua != null
                ? t.pointSeance.envoyeCorrigible(
                    numero: '${chezMoi(jusqua).day}',
                    mois: t.commun.dates.mois[chezMoi(jusqua).month - 1],
                    heure: heureChezMoi(jusqua),
                  )
                : t.pointSeance.envoyeFige,
          ),
          Ecart.vXl,
        ] else if (!_modifiable && !_miennes) ...<Widget>[
          Text(
            t.pointSeance.pasEncoreEnvoye,
            key: const ValueKey<String>('point-seance-pas-envoye'),
          ),
          Ecart.vXl,
        ],
        if (personne) ...<Widget>[
          Text(
            t.pointSeance.personne,
            key: const ValueKey<String>('point-seance-personne'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (_modifiable && !_point.envoye) ...<Widget>[
            Ecart.vSm,
            Text(t.pointSeance.personneAide),
          ],
          if (hors.isNotEmpty) Ecart.vXl,
        ] else ...<Widget>[
          SectionHeader(
            titre: close == null
                ? t.cahierEleve.relire
                : t.pointSeance.presentsTitre,
          ),
          Ecart.vMd,
        ],
        if (!personne || hors.isNotEmpty)
          GroupeReglages(
            lignes: <LigneRubrique>[
              for (final ElevePoint e in _eleves)
                LigneRubrique(
                  cle: ValueKey<String>('cahier-ligne-${e.eleveId}'),
                  meneur: AvatarTile(prenom: e.prenom),
                  libelle: e.prenom,
                  // Close par l'ancien cahier : ce qu'il disait, jamais une
                  // reponse que personne n'a donnee.
                  legende: close != null
                      ? ditDeLEleve(_point.ancien, e.eleveId) ??
                            t.pointSeance.bienLa.fait(prenom: e.prenom)
                      : _aConfirmer(e.eleveId)
                      ? t.cahierEleve.etats.aConfirmer
                      : _resume(
                          e,
                          reponses[e.eleveId],
                          pasEnregistre: _pasEnregistre(e, enRoute),
                        ),
                  onPress: _ouvrir(e),
                ),
              for (final EleveHorsPoint h in hors)
                LigneRubrique(
                  cle: ValueKey<String>('point-hors-${h.eleveId}'),
                  meneur: AvatarTile(prenom: h.prenom),
                  libelle: h.prenom,
                  legende: <String>[
                    _dire(h),
                    ?ditDeLEleve(_point.ancien, h.eleveId),
                  ].join('\n'),
                  onPress: _corriger(h),
                ),
            ],
          ),
        if (hors.any(_corrigeable)) ...<Widget>[
          Ecart.vMd,
          Text(t.pointSeance.bienLa.invitation, style: doux),
        ],
        // Sans carte ouverte, c'est ici qu'on en ajoute une.
        if (_modifiable && (personne || _point.envoye)) ..._partiels(doux),
        if (_modifiable) ...<Widget>[
          Ecart.vXl,
          ZoneSaisie(
            controleur: _note,
            cleChamp: const ValueKey<String>('point-seance-note'),
            libelle: t.pointSeance.noteLibelle,
            aide: t.pointSeance.noteAide,
            minLignes: 2,
            maxLignes: 4,
          ),
          LocalFeedback(
            message: _echec,
            nature: NatureAvis.echec,
            persistant: true,
          ),
          Ecart.vLg,
          if (sansReponse != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: const ValueKey<String>('point-seance-manque-tire'),
                libelle: t.cahierEleve.manqueReponse(
                  prenom: sansReponse.prenom,
                ),
                alignerEnDebut: true,
                onPress: () => _aller(_eleves.indexOf(sansReponse)),
              ),
            )
          else if ((!_point.envoye || _change) && !_attendLeServeur)
            _action(
              CartesCahier.cleEnvoyer,
              _point.envoye ? t.pointSeance.corriger : t.cahierEleve.envoyer,
              _envoyer,
            ),
          if (!_point.envoye && _paieDite) ...<Widget>[
            Ecart.vMd,
            // Guide de l'enseignant, partie 5 (P7) : dit avant l'envoi.
            Text(
              personne ? t.pointSeance.paieSeance : t.cahierEleve.paieAttend,
              style: doux,
            ),
          ],
        ] else if (_note.text.isNotEmpty) ...<Widget>[
          Ecart.vLg,
          Text(t.historiqueSeances.noteDe(note: _note.text)),
        ],
      ],
    );
  }

  /// « Sourate An-Naba', versets 6 a 16. A suivi. »
  String _resume(
    ElevePoint e,
    ReponsePoint? reponse, {
    required bool pasEnregistre,
  }) => <String>[
    for (final PassageCahier p in passagesComplets(_passagesDe(e)))
      p.revision
          ? t.cahierEleve.revisionDe(quoi: passageEnEntier(p.passage))
          : passageEnEntier(p.passage),
    if (_sansFin(e))
      t.cahierEleve.finManque
    else if (_passagesDe(e).isEmpty)
      t.cahierEleve.sansPassage,
    if (reponse != null) phraseReponsePoint(reponse, _remarquesDe(e)),
    if (pasEnregistre) t.cahierEleve.pasEnregistre,
  ].join('\n');
}

/// La carte d'un eleve.
/// Sur ordinateur, [child] s'arrete a [largeur] : rien ne s'etire.
class _Borne extends StatelessWidget {
  const _Borne({required this.largeur, required this.child});

  final double largeur;
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.topStart,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: largeur),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

class _CarteEleve extends ConsumerWidget {
  const _CarteEleve({
    required this.eleve,
    required this.passages,
    required this.pageMontree,
    required this.reponse,
    required this.remarques,
    required this.onPassages,
    required this.onFeuilleFermee,
    required this.onReponse,
    required this.onRemarque,
    required this.onPourTous,
    required this.grand,
    this.onAnnuler,
    this.cleReponses,
  });

  /// Vrai : la reponse est a cote de la page, sous les commandes.
  final bool grand;

  /// Revient au passage d'avant ; `null` : rien n'a change.
  final VoidCallback? onAnnuler;

  /// La place des reponses, pour y mener.
  final Key? cleReponses;

  /// Ce que la carte laisse a ses bords.
  static double margeDe(BuildContext context) =>
      MediaQuery.sizeOf(context).width < AppGabarit.seuilTablette
      ? AppSpacing.xl
      : AppSpacing.xxl;

  final ElevePoint eleve;
  final List<PassageCahier> passages;

  /// La page du Coran que la salle a notee, ou `null`.
  final int? pageMontree;
  final ReponsePoint? reponse;
  final Set<RemarquePoint> remarques;
  final ValueChanged<List<PassageCahier>> onPassages;

  /// Une feuille de la carte s'est fermee, avec ou sans choix.
  final VoidCallback onFeuilleFermee;
  final ValueChanged<ReponsePoint> onReponse;
  final ValueChanged<RemarquePoint> onRemarque;
  final VoidCallback? onPourTous;

  /// Un passage de depart dans le Coran : le premier verset de la page montree
  /// en classe, sinon le debut du Coran.
  ///
  /// Rien n'attend : une page que personne n'affiche ne se compose pas (Riverpod
  /// 3), et la feuille restait ouverte (26/12/2026).
  Passage _depart() {
    final ({int sourate, int verset}) premier = premierVersetDeLaPage(
      pageMontree ?? 1,
    );
    return Passage(
      support: supportCoran,
      debut: Borne(premier.verset, ou: '${premier.sourate}'),
    );
  }

  /// Le document du passage : le Coran, ou un de nos livres, ouvert a son debut ;
  /// `null` quand la personne referme sans choisir.
  Future<Passage?> _choisirDocument(BuildContext context) =>
      AppBottomSheet.ouvrir<Passage>(
        context,
        titre: t.cahierEleve.quelDocument,
        constructeur: (BuildContext feuille) => GroupeReglages(
          lignes: <LigneRubrique>[
            LigneRubrique(
              cle: const ValueKey<String>('cahier-document-coran'),
              icone: AppIcons.coran,
              libelle: t.eleve.coran.titre,
              onPress: () => Navigator.of(feuille).pop(_depart()),
            ),
            for (final LivreClasse livre in LivreClasse.values)
              LigneRubrique(
                cle: ValueKey<String>('cahier-document-${livre.ressourceId}'),
                icone: AppIcons.livreOuvert,
                libelle: titreLivreClasse(livre),
                onPress: () => Navigator.of(feuille).pop(
                  Passage(
                    support: livre.ressourceId,
                    edition: editionDuJour(livre),
                    debut: SuiteDeReperes.de(livre.ressourceId)!.a(0)!,
                  ),
                ),
              ),
          ],
        ),
      ).whenComplete(onFeuilleFermee);

  /// Le passage [i] vient d'un autre document ; sans passage, c'est le premier.
  Future<void> _changerDocument(
    BuildContext context,
    WidgetRef ref, {
    int? i,
  }) async {
    final Passage? choisi = await _choisirDocument(context);
    if (choisi == null) return;
    if (i == null) {
      onPassages(<PassageCahier>[PassageCahier(choisi)]);
    } else if (choisi.support != passages[i].passage.support) {
      _remplacer(i, PassageCahier(choisi, revision: passages[i].revision));
    }
  }

  /// La suite de la lecon part juste apres sa fin.
  Passage? _suiteDeLaLecon() {
    final Passage? lecon = passages
        .where((PassageCahier p) => !p.revision)
        .lastOrNull
        ?.passage;
    final Borne? fin = lecon?.fin;
    if (lecon == null || fin == null) return null;
    final SuiteDeReperes? suite = SuiteDeReperes.de(
      lecon.support,
      edition: lecon.edition,
    );
    final int? place = suite?.place(fin);
    final Borne? apres = place == null ? null : suite!.a(place + 1);
    return apres == null
        ? null
        : Passage(support: lecon.support, edition: lecon.edition, debut: apres);
  }

  void _remplacer(int i, PassageCahier p) =>
      onPassages(<PassageCahier>[...passages]..[i] = p);

  Future<void> _ajouter(
    BuildContext context,
    WidgetRef ref, {
    required bool revision,
  }) async {
    final Passage? depart =
        (revision ? null : _suiteDeLaLecon()) ??
        await _choisirDocument(context);
    if (depart == null) return;
    onPassages(<PassageCahier>[
      ...passages,
      PassageCahier(depart, revision: revision),
    ]);
  }

  void _choisirAjout(BuildContext context, WidgetRef ref) => unawaited(
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.cahierEleve.ajouterPassage,
      constructeur: (BuildContext feuille) => GroupeReglages(
        lignes: <LigneRubrique>[
          LigneRubrique(
            cle: const ValueKey<String>('cahier-suite-lecon'),
            icone: AppIcons.livreOuvert,
            libelle: t.cahierEleve.suiteLecon,
            onPress: () {
              Navigator.of(feuille).pop();
              unawaited(_ajouter(context, ref, revision: false));
            },
          ),
          LigneRubrique(
            cle: const ValueKey<String>('cahier-revision'),
            icone: AppIcons.suivi,
            libelle: t.cahierEleve.revision,
            onPress: () {
              Navigator.of(feuille).pop();
              unawaited(_ajouter(context, ref, revision: true));
            },
          ),
        ],
      ),
    ).whenComplete(onFeuilleFermee),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle doux = AppPalette.of(context).inkMuted
        .applyTo(textes.bodyMedium!);
    final Passage? dernier = eleve.dernier;
    final List<ReponsePoint> choix = eleve.tire
        ? const <ReponsePoint>[ReponsePoint.acquis, ReponsePoint.aRenforcer]
        : const <ReponsePoint>[ReponsePoint.aSuivi, ReponsePoint.aRenforcer];
    final double marge = margeDe(context);
    Widget bord(Widget child) => Padding(
      padding: EdgeInsets.symmetric(horizontal: marge),
      child: child,
    );
    final Widget tete = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(eleve.prenom, style: textes.titleLarge),
        if (eleve.etape case final String etape)
          Text(texteProgramme(etape), style: doux),
        if (dernier != null)
          Text(
            t.cahierEleve.derniereFois(
              ou: dernier.boutEnMots(dernier.fin ?? dernier.debut),
            ),
            key: const ValueKey<String>('cahier-derniere-fois'),
            style: doux,
          ),
        if (eleve.tire) Text(t.cahierEleve.tire, style: doux),
      ],
    );
    final Widget reponses = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (passages.isEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              key: const ValueKey<String>('cahier-choisir-passage'),
              libelle: t.cahierEleve.choisirPassage,
              niveau: NiveauAction.secondaire,
              onPress: () => unawaited(_changerDocument(context, ref)),
            ),
          )
        else
          Wrap(
            spacing: AppSpacing.xl,
            children: <Widget>[
              if (onAnnuler case final VoidCallback annuler)
                LienFleche(
                  key: const ValueKey<String>('cahier-annuler-passage'),
                  libelle: t.cahierEleve.annulerPassage,
                  alignerEnDebut: true,
                  onPress: annuler,
                ),
              if (passages.length < 6)
                LienFleche(
                  key: const ValueKey<String>('cahier-ajouter-passage'),
                  libelle: t.cahierEleve.ajouterPassage,
                  alignerEnDebut: true,
                  onPress: () => _choisirAjout(context, ref),
                ),
              if (passages.length == 1)
                LienFleche(
                  key: const ValueKey<String>('cahier-changer-document'),
                  libelle: t.cahierEleve.changerDocument,
                  alignerEnDebut: true,
                  onPress: () =>
                      unawaited(_changerDocument(context, ref, i: 0)),
                ),
              // Sans fin, il ne se confirme pas : il se retire aussi.
              if (passages.length == 1 &&
                  !passages.single.revision &&
                  !passages.single.passage.complet)
                LienFleche(
                  key: const ValueKey<String>('cahier-retirer-seul'),
                  libelle: t.cahierEleve.retirer,
                  alignerEnDebut: true,
                  onPress: () => onPassages(const <PassageCahier>[]),
                ),
            ],
          ),
        SizedBox(key: cleReponses, height: AppSpacing.lg),
        _Borne(
          largeur: AppPage.largeurDialogue,
          child: Semantics(
            container: true,
            label: t.pointSeance.reponseDe(prenom: eleve.prenom),
            child: ControleSegmente<ReponsePoint?>(
              key: ValueKey<String>('point-seance-choix-${eleve.eleveId}'),
              segments: <Segment<ReponsePoint?>>[
                for (final ReponsePoint r in choix)
                  Segment<ReponsePoint?>(
                    valeur: r,
                    libelle: libelleReponsePoint(r),
                  ),
              ],
              valeur: choix.contains(reponse) ? reponse : null,
              onChange: (ReponsePoint? r) {
                if (r != null) onReponse(r);
              },
            ),
          ),
        ),
        if (eleve.tire) ...<Widget>[
          Ecart.vMd,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilterPill(
              key: const ValueKey<String>('point-seance-pas-eu-le-temps'),
              libelle: t.pointSeance.pasEcoute,
              retenue: reponse == ReponsePoint.pasEcoute,
              onPress: () => onReponse(ReponsePoint.pasEcoute),
            ),
          ),
        ],
        if (reponse == ReponsePoint.aRenforcer) ...<Widget>[
          Ecart.vLg,
          Text(t.cahierEleve.quoiRenforcer, style: doux),
          Ecart.vSm,
          // Des reponses, pas des filtres : toutes restent visibles.
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: RemarquePoint.values.map(_puce).toList(),
          ),
        ],
        if (onPourTous case final VoidCallback pourTous) ...<Widget>[
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              key: CartesCahier.clePourTous,
              libelle: t.cahierEleve.pourTous,
              niveau: NiveauAction.secondaire,
              onPress: pourTous,
            ),
          ),
        ],
      ],
    );
    // La page va jusqu'aux bords de la carte : ses ronds sont dans la marge.
    return AppCard(
      marge: 0,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: marge),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (!grand) ...<Widget>[bord(tete), Ecart.vLg],
            for (final (int i, PassageCahier p)
                in passages.indexed) ...<Widget>[
              if (i > 0 || p.revision) ...<Widget>[
                if (i > 0) Ecart.vXl,
                bord(
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        p.revision
                            ? t.cahierEleve.revision
                            : t.cahierEleve.suiteLecon,
                        style: textes.titleMedium,
                      ),
                      ActionPrincipale(
                        key: ValueKey<String>('cahier-retirer-$i'),
                        libelle: t.cahierEleve.retirer,
                        niveau: NiveauAction.tertiaire,
                        compacte: true,
                        pleineLargeur: false,
                        onPress: () => onPassages(
                          <PassageCahier>[...passages]..removeAt(i),
                        ),
                      ),
                    ],
                  ),
                ),
                Ecart.vMd,
              ],
              piecePassage(
                    p.passage,
                    key: ValueKey<String>('cahier-passage-${eleve.eleveId}-$i'),
                    onPassage: (Passage n) =>
                        _remplacer(i, PassageCahier(n, revision: p.revision)),
                    marge: marge,
                    enTete: grand && i == 0 ? tete : null,
                    aCote: grand && i == passages.length - 1 ? reponses : null,
                  ) ??
                  bord(
                    Text(
                      '${_nomDuSupport(p.passage.support)}\n${p.passage.enMots}',
                      style: textes.bodyLarge,
                    ),
                  ),
            ],
            if (!grand) bord(reponses),
          ],
        ),
      ),
    );
  }

  Widget _puce(RemarquePoint r) => FilterPill(
    key: ValueKey<String>('cahier-remarque-${r.name}'),
    libelle: libelleRemarquePoint(r),
    retenue: remarques.contains(r),
    onPress: () => onRemarque(r),
  );

  static String _nomDuSupport(String support) =>
      switch (LivreClasse.deRessource(support)) {
        final LivreClasse livre => titreLivreClasse(livre),
        null => t.cahierEleve.document,
      };
}
