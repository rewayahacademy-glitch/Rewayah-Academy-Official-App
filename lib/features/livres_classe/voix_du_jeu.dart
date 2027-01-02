import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/i18n/strings.g.dart' show AppLocale, LocaleSettings;
import '../../core/livres_classe/mots_des_livres.dart';
import '../../core/livres_classe/partie_en_salle.dart';
import '../../core/livres_classe/voix_du_jeu.g.dart';
import '../../core/son_du_jeu/lecteur_du_jeu.dart';
import '../../core/theme/app_mouvement.dart';
import 'histoire_points.dart' show QuiPoints;

/// La voix des jeux (directeur, 31/12/2026 : « aucun jeu n'embarque la voix des
/// deux personnages, tout est muet » ; 02/01/2027 : « surtout le risque de
/// chevauchement »).
///
/// Bilal et Khadija disent leurs phrases en francais, en anglais, en espagnol et
/// en portugais ; une vraie voix humaine dit le nom des lettres. En arabe, leurs
/// phrases se lisent : aucune voix fabriquee ne dit de l'arabe. Trois regles, pour tous les jeux :
///
/// 1. Jamais deux voix ensemble, et une phrase commencee va au bout : la
///    suivante attend son tour. Si plusieurs attendent, la derniere reste.
/// 2. En seance, l'enseignant passe avant : des qu'il parle, les personnages se
///    taisent, et la lettre a trouver se redit quand il a fini.
/// 3. Chez l'enseignant, micro ouvert, ils ne s'entendent pas : la classe les
///    entendrait deux fois.
class VoixDuJeu extends ChangeNotifier {
  /// Cree la voix sur [_lecteur] ; [salle] : la partie jouee devant une classe.
  VoixDuJeu(this._lecteur, {JeuDeLaSalle? salle})
    : _professeur = salle?.professeurParle,
      _micro = salle?.micOuvert {
    _professeur?.addListener(_surLeProfesseur);
    _micro?.addListener(_surLeMicro);
    _surLeProfesseur();
  }

  final LecteurDuJeu _lecteur;
  final ValueListenable<bool>? _professeur;
  final ValueListenable<bool>? _micro;
  bool _ferme = false;

  /// Ce qui se joue ; `null` : rien.
  Future<FinDuSon>? _enCours;

  /// Le dernier a avoir demande la parole.
  int _rang = 0;

  /// Ouvert tant que l'enseignant parle, et un instant apres.
  Completer<void>? _silence;
  Timer? _reprise;

  /// Garde d'un jeu a l'autre, tant que l'application est ouverte.
  static bool _coupe = false;

  /// Vrai : rien ne s'entend.
  bool get coupe => _coupe;

  /// Vrai quand cet appareil ne fait pas entendre les voix, que la classe
  /// entend : l'enseignant lit alors la lettre a trouver.
  bool get sansBruit => _micro?.value ?? false;

  /// Vrai pendant qu'une voix s'entend, ou qu'elle va s'entendre.
  bool get parle => _enCours != null;

  /// « Couper le son », ou le remettre.
  void basculer() {
    _coupe = !_coupe;
    if (_coupe) taire();
    notifyListeners();
  }

  /// A appeler dans un toucher.
  void reveiller() => _lecteur.reveiller();

  /// Charge d'avance les phrases [textes], dites par l'un ou par l'autre, et le
  /// nom des [lettres].
  void preparer(Iterable<String> textes, Iterable<String> lettres) {
    if (_coupe) return;
    unawaited(
      _lecteur.preparer(<Uri>[
        for (final String l in lettres)
          if (lettresDites[l] case final String son) adresseDuSon(son),
        for (final String t in textes)
          for (final QuiPoints q in QuiPoints.values)
            if (_sonDe('${q.name[0]}|$t') case final String son)
              adresseDuSon(son),
      ]),
    );
  }

  /// [qui] dit [texte]. Se termine quand il a fini, ou quand une autre phrase a
  /// pris sa place ; sans voix pour cette phrase, quand la precedente est finie.
  /// Pendant que l'enseignant parle, elle ne se dit pas : elle se lit.
  Future<void> dire(QuiPoints qui, String texte) {
    final String phrase = '${qui.name[0]}|$texte';
    final String? son = _sonDe(phrase);
    assert(() {
      if (son == null && LocaleSettings.currentLocale != AppLocale.ar) {
        sansVoix.add(phrase);
      }
      return true;
    }(), 'jamais faux');
    return _jouer(son);
  }

  /// Le fichier d'une phrase, dans la langue de la personne.
  static String? _sonDe(String phrase) =>
      phrasesDuJeu[phrase] ??
      motsDesLivres(LocaleSettings.currentLocale.languageCode)?.voix[phrase];

  /// Pour les essais : les phrases dites jusqu'ici qui n'ont pas de voix. Hors
  /// de l'arabe, il n'y en a aucune (directeur, 02/01/2027 : « on n'entend pas ce
  /// qu'ils disent »).
  @visibleForTesting
  static final Set<String> sansVoix = <String>{};

  /// Le nom de [lettre], dit par Rima Bitar ; il attend que l'enseignant ait
  /// fini. [toutDeSuite] : ce qui se disait s'arrete (« Reecouter »).
  Future<FinDuSon> nommer(String lettre, {bool toutDeSuite = false}) =>
      _jouer(lettresDites[lettre], attend: true, toutDeSuite: toutDeSuite);

  Future<FinDuSon> _jouer(
    String? son, {
    bool attend = false,
    bool toutDeSuite = false,
  }) async {
    if (toutDeSuite) taire();
    final int rang = ++_rang;
    // Celui qui parle finit sa phrase.
    while (_enCours != null && rang == _rang) {
      await _enCours;
    }
    if (rang != _rang) return FinDuSon.coupe;
    if (_silence case final Completer<void> c when son != null) {
      if (!attend) return FinDuSon.coupe;
      await c.future;
      if (rang != _rang) return FinDuSon.coupe;
    }
    if (son == null || _coupe || _ferme) return FinDuSon.absent;
    final Future<FinDuSon> joue = _enCours = _lecteur.jouer(
      adresseDuSon(son),
      muet: sansBruit,
    );
    final FinDuSon fin;
    try {
      fin = await joue;
    } finally {
      if (identical(_enCours, joue)) _enCours = null;
    }
    // L'enseignant a parle par-dessus la lettre : elle se redit apres lui.
    return attend && fin == FinDuSon.coupe && rang == _rang && _silence != null
        ? _jouer(son, attend: true)
        : fin;
  }

  /// Personne ne parle plus, et personne n'attend son tour.
  void taire() {
    _rang++;
    _enCours = null;
    _lecteur.taire();
  }

  void _surLeProfesseur() {
    _reprise?.cancel();
    if (_professeur?.value ?? false) {
      if (_silence != null) return;
      _silence = Completer<void>();
      // Ce qui attendait son tour attend toujours : la lettre a trouver.
      _enCours = null;
      _lecteur.taire();
      return;
    }
    if (_silence == null) return;
    // Il reprend souvent son souffle : on ne parle pas dans ses pauses.
    _reprise = Timer(AppMouvement.jeuApresLeProfesseur, _finDuSilence);
  }

  void _finDuSilence() {
    final Completer<void>? c = _silence;
    _silence = null;
    c?.complete();
    if (!_ferme && c != null) notifyListeners();
  }

  void _surLeMicro() {
    _lecteur.assourdir(muet: sansBruit);
    notifyListeners();
  }

  @override
  void dispose() {
    _ferme = true;
    _professeur?.removeListener(_surLeProfesseur);
    _micro?.removeListener(_surLeMicro);
    _reprise?.cancel();
    _rang++;
    _finDuSilence();
    _lecteur.fermer();
    super.dispose();
  }

  /// Remet le son (essais).
  @visibleForTesting
  static void oublier() => _coupe = false;
}
