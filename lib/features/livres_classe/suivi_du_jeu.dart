import 'dart:async';
import 'dart:math' as math;

import '../../core/livres_classe/partie_en_salle.dart';

/// Tient un jeu d'accord avec la partie de la salle.
///
/// Chez l'enseignant, chaque geste part a la classe. Chez l'eleve, chaque geste
/// recu se refait quand son recit en est au meme point ; s'il est en retard, ce
/// qui passait tout seul passe tout de suite. Un jeu remonte (l'enseignant est
/// alle voir la classe, l'eleve vient d'entrer) refait d'abord toute la partie,
/// sans voix ni attente.
class SuiviDuJeu {
  /// Cree le suivi d'un jeu qui vient de s'ouvrir sur la partie de [salle].
  SuiviDuJeu(
    this.salle, {
    required this.refaire,
    required this.presser,
    required this.rattraper,
  }) : _cle = salle.partie.value?.cle;

  /// La partie, et le droit de la mener.
  final JeuDeLaSalle salle;

  /// Refait un geste ; faux : pas encore son moment.
  final bool Function(GesteDeJeu geste) refaire;

  /// Passe ce qui passait tout seul.
  final void Function() presser;

  /// On rattrape une partie commencee, ou l'on vient de la rejoindre.
  final void Function({required bool enCours}) rattraper;

  final String? _cle;
  int _faits = 0;
  bool _refait = false;
  Timer? _bientot;

  /// Vrai chez qui regarde.
  bool get regarde => salle.mener == null;

  /// Le temps entre deux essais de refaire un geste.
  static const Duration _pas = Duration(milliseconds: 16);

  /// A partir de combien de gestes de retard on n'attend plus les voix.
  static const int _loin = 3;

  /// La partie, tant que c'est celle de ce jeu.
  PartieEnSalle? get _partie {
    final PartieEnSalle? p = salle.partie.value;
    return p?.cle == _cle ? p : null;
  }

  /// A appeler juste avant que le recit commence.
  void preparer() => _peutEtreRattraper();

  /// A appeler quand le recit a commence.
  void suivre() {
    salle.partie.addListener(_avancer);
    _avancer();
  }

  void _peutEtreRattraper() {
    final int reste = (_partie?.gestes.length ?? 0) - _faits;
    // L'enseignant qui revient sur son jeu le retrouve comme il l'a laisse.
    rattraper(enCours: reste >= (regarde ? _loin : 1));
  }

  void _avancer() {
    if (_refait) return;
    _bientot?.cancel();
    final PartieEnSalle? partie = _partie;
    if (partie == null) return;
    _peutEtreRattraper();
    while (_faits < partie.gestes.length) {
      _refait = true;
      final bool fait = refaire(partie.gestes[_faits]);
      _refait = false;
      if (!fait) {
        presser();
        _bientot = Timer(_pas, _avancer);
        return;
      }
      _faits++;
    }
    _peutEtreRattraper();
  }

  /// La personne vient de faire [geste] : la classe le voit.
  void dire(GesteDeJeu geste) {
    final PartieEnSalle? partie = _partie;
    if (_refait || partie == null) return;
    _faits++;
    _refait = true;
    salle.mener?.call(partie.avec(geste));
    _refait = false;
  }

  /// Une autre partie, d'un tirage que [accepte] accepte.
  void rejouer({bool Function(int graine)? accepte}) {
    final PartieEnSalle? partie = _partie;
    if (partie == null) return;
    int graine = nouvelleGraine();
    for (int i = 0; i < 24 && !(accepte?.call(graine) ?? true); i++) {
      graine = nouvelleGraine();
    }
    salle.mener?.call(partie.rejouee(graine));
  }

  /// Le tirage d'une partie.
  static int nouvelleGraine() => math.Random().nextInt(1 << 30);

  /// Le jeu se ferme.
  void fermer() {
    _bientot?.cancel();
    salle.partie.removeListener(_avancer);
  }
}
