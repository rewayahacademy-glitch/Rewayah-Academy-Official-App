// Une relecture rate : l'ecran garde ce qu'il montre, ou il cede la place
// (pilote, 25/12/2026).

import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;

import '../i18n/strings.g.dart';
import '../tc_horloge/mon_horloge.dart' show heureChezMoi;
import '../theme/app_delais.dart';
import '../widgets/action_principale.dart';
import '../widgets/bloc_asynchrone.dart' show refusSansRelance;
import 'avis_flottant.dart';
import 'lectures_vivantes.dart' show tirageDePage;

/// Vrai quand l'erreur de [lecture] remplace l'ecran : rien n'a encore ete lu, ou
/// le serveur refuse cette page ([refusSansRelance]). Une panne (reseau, serveur
/// occupe) garde l'ecran deja juste ; s'il dure, [LectureAncienne] le dit.
bool erreurARemplacer(AsyncValue<Object?> lecture) {
  final Object? erreur = lecture.error;
  return erreur != null && (!lecture.hasValue || _refus(erreur));
}

/// Un refus rapporte par une lecture qui en suit une autre reste un refus ; une
/// panne, une panne.
bool _refus(Object erreur) => erreur is ProviderException
    ? _refus(erreur.exception)
    : refusSansRelance(erreur);

/// Vrai quand le serveur a refuse [lecture] (une panne n'est pas un refus).
bool lectureRefusee(AsyncValue<Object?> lecture) => switch (lecture.error) {
  final Object e => _refus(e),
  null => false,
};

/// Ce que [lecture] permet encore de montrer : sa derniere valeur, panne comprise ;
/// `null` apres un refus ([erreurARemplacer]).
T? valeurGardee<T>(AsyncValue<T?> lecture) =>
    erreurARemplacer(lecture) ? null : lecture.value;

/// [child] ; et quand sa relecture rate depuis plus de
/// [AppDelais.lectureAncienne], ou tout de suite apres un geste de la personne
/// (tirer la page, « Reessayer »), l'heure ou il a ete lu : une seance annulee
/// depuis ne reste pas affichee sans qu'on le dise.
///
/// La ligne se pose dans la couche des avis ([CoucheAvis]), par-dessus la page :
/// elle ne pousse rien. Sans cette couche (un ecran monte seul), rien.
class LectureAncienne extends StatefulWidget {
  /// Cree l'ensemble.
  const LectureAncienne({
    required this.valeurs,
    required this.onReessayer,
    required this.child,
    this.source,
    super.key,
  });

  /// Ce que [child] montre.
  final List<AsyncValue<Object?>> valeurs;

  /// Relit ; `null` : la ligne dit seulement l'heure.
  final VoidCallback? onReessayer;

  /// De qui ou de quoi parlent [valeurs] (un eleve, une classe), quand la meme
  /// place peut en changer : le suivi repart alors de zero.
  final Object? source;

  /// Le contenu.
  final Widget child;

  /// La cle de la ligne.
  static const Key cle = ValueKey<String>('lecture-ancienne');

  @override
  State<LectureAncienne> createState() => _EtatLecture();
}

/// Une lecture suivie : quand sa valeur est arrivee.
class _Suivie {
  _Suivie(this.vue, this.quand) : _lue = vue.hasValue, _valeur = vue.value;

  AsyncValue<Object?> vue;

  /// La derniere valeur arrivee, [_lue] faux tant qu'il n'y en a pas.
  bool _lue;
  Object? _valeur;

  /// L'heure d'arrivee de la valeur ; [exacte] faux : elle est arrivee avant.
  DateTime quand;
  bool exacte = false;

  /// Vrai si son chargement a ete vu a l'ecran : son arrivee l'est donc aussi.
  bool attendue = false;

  /// Vrai quand [v] ne peut pas etre la suite de cette lecture.
  bool autre(AsyncValue<Object?> v) =>
      _lue &&
      (v.isLoading || v.hasError) &&
      (!v.hasValue || !identical(_valeur, v.value));

  /// Prend [v]. L'heure ne change que si une valeur nouvelle est arrivee,
  /// chargement fini ; jamais au depart d'une relecture ni a son echec.
  void suivre(AsyncValue<Object?> v, {required bool visible}) {
    vue = v;
    if (v.isLoading) {
      attendue = visible;
      return;
    }
    if (v.hasError || !v.hasValue) return;
    // La meme valeur redonnee n'est pas une lecture : hors ligne, une relecture
    // ratee revient sans son erreur (`lectureHorsLigne`).
    if (_lue && identical(_valeur, v.value)) return;
    _lue = true;
    _valeur = v.value;
    quand = DateTime.now();
    exacte = attendue;
    attendue = false;
  }
}

class _EtatLecture extends State<LectureAncienne> {
  DateTime _montee = DateTime.now();
  List<_Suivie> _suivies = <_Suivie>[];
  LecturesAnciennes? _couche;
  bool _visible = true;
  Timer? _depuis;
  bool _ancienne = false;
  bool _fermee = false;

  /// Ce qui etait lu quand la personne a demande une relecture ; `null` : elle
  /// n'attend rien.
  List<AsyncValue<Object?>>? _auGeste;

  static bool _gardee(AsyncValue<Object?> v) =>
      v.hasError && !erreurARemplacer(v);

  @override
  void initState() {
    super.initState();
    tirageDePage.addListener(_geste);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _couche = PorteeAvis.lecturesDe(context);
    _visible = TickerMode.valuesOf(context).enabled;
    if (!_visible) {
      for (final _Suivie s in _suivies) {
        s.attendue = false;
      }
    }
    _suivre();
  }

  @override
  void didUpdateWidget(LectureAncienne ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.source != widget.source) _repartir();
    _suivre();
  }

  @override
  void dispose() {
    tirageDePage.removeListener(_geste);
    _depuis?.cancel();
    _couche?.retirer(this);
    super.dispose();
  }

  /// Autre source : rien de ce qui etait su ne vaut pour elle.
  void _repartir() {
    _suivies = <_Suivie>[];
    _montee = DateTime.now();
    _depuis?.cancel();
    _depuis = null;
    _ancienne = false;
    _fermee = false;
    _auGeste = null;
  }

  /// La personne demande une relecture : si elle rate, on le dit tout de suite.
  void _geste() {
    if (_visible) _auGeste = widget.valeurs;
  }

  void _reessayer() {
    _geste();
    widget.onReessayer?.call();
    _publier();
  }

  void _suivre() {
    final List<AsyncValue<Object?>> valeurs = widget.valeurs;
    // Une relecture garde sa valeur : une autre, ou plus aucune, sans lecture
    // finie, vient d'une autre source que la page n'a pas nommee.
    if (_suivies.length == valeurs.length &&
        _suivies.indexed.any(((int, _Suivie) s) => s.$2.autre(valeurs[s.$1]))) {
      _repartir();
    }
    if (_suivies.length != valeurs.length) {
      _suivies = <_Suivie>[
        for (final AsyncValue<Object?> v in valeurs)
          _Suivie(v, _montee)..attendue = v.isLoading && _visible,
      ];
    }
    for (int i = 0; i < valeurs.length; i++) {
      _suivies[i].suivre(valeurs[i], visible: _visible);
    }
    final bool charge = valeurs.any((AsyncValue<Object?> v) => v.isLoading);
    final bool repondu = !charge && _reponduAuGeste(valeurs);
    if (repondu) _auGeste = null;
    if (valeurs.any(_gardee)) {
      if (repondu) {
        _ancienne = true;
        _fermee = false;
      }
      _depuis ??= Timer(AppDelais.lectureAncienne, () {
        _ancienne = true;
        _publier();
      });
    } else if (!charge) {
      _depuis?.cancel();
      _depuis = null;
      _ancienne = false;
      _fermee = false;
    }
    _publier();
  }

  bool _reponduAuGeste(List<AsyncValue<Object?>> valeurs) {
    final List<AsyncValue<Object?>>? avant = _auGeste;
    if (avant == null) return false;
    if (avant.length != valeurs.length) return true;
    for (int i = 0; i < valeurs.length; i++) {
      if (!identical(avant[i], valeurs[i])) return true;
    }
    return false;
  }

  void _publier() {
    final LecturesAnciennes? couche = _couche;
    if (couche == null) return;
    final List<_Suivie> ratees = <_Suivie>[
      for (final _Suivie s in _suivies)
        if (_gardee(s.vue)) s,
    ];
    if (!_ancienne || _fermee || !_visible || ratees.isEmpty) {
      couche.retirer(this);
      return;
    }
    // Plusieurs lectures ratees : la plus ancienne.
    final _Suivie s = ratees.reduce(
      (_Suivie a, _Suivie b) => b.quand.isBefore(a.quand) ? b : a,
    );
    couche.poser(
      this,
      LigneAncienne(
        quand: s.quand,
        exacte: s.exacte,
        enCours:
            _auGeste != null &&
            widget.valeurs.any((AsyncValue<Object?> v) => v.isLoading),
        onReessayer: widget.onReessayer == null ? null : _reessayer,
        onFermer: () {
          _fermee = true;
          _publier();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Ce qu'une lecture ancienne fait dire a la couche des avis.
@immutable
class LigneAncienne {
  /// Cree la ligne.
  const LigneAncienne({
    required this.quand,
    required this.exacte,
    required this.enCours,
    required this.onReessayer,
    required this.onFermer,
  });

  /// L'heure de la lecture ; [exacte] faux : elle a eu lieu avant.
  final DateTime quand;

  /// Vrai quand [quand] est l'heure meme de la lecture.
  final bool exacte;

  /// Vrai pendant la relecture demandee par la personne.
  final bool enCours;

  /// Relit, ou `null`.
  final VoidCallback? onReessayer;

  /// La personne ferme la ligne.
  final VoidCallback onFermer;
}

/// Les lectures anciennes a l'ecran : une seule ligne pour toutes.
class LecturesAnciennes extends ChangeNotifier {
  final Map<Object, LigneAncienne> _lignes = <Object, LigneAncienne>{};
  bool _libere = false;
  bool _prevu = false;

  /// Les lignes posees.
  List<LigneAncienne> get lignes => _lignes.values.toList(growable: false);

  /// Pose la ligne de [par].
  void poser(Object par, LigneAncienne ligne) {
    _lignes[par] = ligne;
    _dire();
  }

  /// [par] n'a plus rien a dire.
  void retirer(Object par) {
    if (_lignes.remove(par) != null) _dire();
  }

  /// Pendant la construction d'une image, la couche se redessine apres elle.
  void _dire() {
    if (_libere || _prevu) return;
    final SchedulerBinding moteur = SchedulerBinding.instance;
    if (moteur.schedulerPhase == SchedulerPhase.idle) {
      notifyListeners();
      return;
    }
    _prevu = true;
    moteur
      ..addPostFrameCallback((Duration _) {
        _prevu = false;
        if (!_libere) notifyListeners();
      })
      ..scheduleFrame();
  }

  @override
  void dispose() {
    _libere = true;
    super.dispose();
  }
}

/// La ligne « Lu a », dans la couche des avis.
class AvisLectureAncienne extends StatelessWidget {
  /// Cree la ligne.
  const AvisLectureAncienne({required this.lectures, super.key});

  /// Les lectures anciennes a l'ecran.
  final LecturesAnciennes lectures;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: lectures,
    builder: (BuildContext _, Widget? _) {
      final List<LigneAncienne> lignes = lectures.lignes;
      return PassageAvis(child: lignes.isEmpty ? null : _avis(lignes));
    },
  );

  Widget _avis(List<LigneAncienne> lignes) {
    final LigneAncienne plusVieille = lignes.reduce(
      (LigneAncienne a, LigneAncienne b) => b.quand.isBefore(a.quand) ? b : a,
    );
    final String heure = heureChezMoi(plusVieille.quand);
    return AvisFlottant(
      key: LectureAncienne.cle,
      message: plusVieille.exacte
          ? t.reseau.luA(heure: heure)
          : t.reseau.luAvant(heure: heure),
      croix: true,
      actions: <Widget>[
        if (lignes.any((LigneAncienne l) => l.onReessayer != null))
          ActionPrincipale(
            libelle: t.commun.reessayer,
            niveau: NiveauAction.tertiaire,
            compacte: true,
            pleineLargeur: false,
            enCours: lignes.any((LigneAncienne l) => l.enCours),
            onPress: () {
              for (final LigneAncienne l in lignes) {
                l.onReessayer?.call();
              }
            },
          ),
      ],
      onFermer: () {
        for (final LigneAncienne l in lignes) {
          l.onFermer();
        }
      },
    );
  }
}
