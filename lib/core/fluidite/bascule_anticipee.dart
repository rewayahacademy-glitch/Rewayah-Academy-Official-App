// H11-SUITE (directeur, 18/12/2026 : « tout geste courant se voit tout de
// suite ») : la bascule (un interrupteur de reglage) posee tout de suite, et
// remise en arriere si le serveur ne confirme pas.
//
// DECISION-FLUIDITE-2026-11-07 §1 : un reglage est une action INSTANTANEE.
// L'outil commun reste `ActionAnticipee` (meme fichier voisin) : ce widget ne
// fait que le brancher sur un interrupteur, une fois, pour que chaque ecran ne
// recopie pas le meme etat « affiche d'avance / confirme / revenu ».
//
// Ce que fait la bascule :
// - au toucher, l'interrupteur ET tout ce que l'ecran construit avec la valeur
//   (la legende qui dit la consequence) changent tout de suite ;
// - l'ecriture part ensuite ; un second toucher pendant l'envoi est garde et
//   part a la fin de l'envoi en vol (jamais deux envois en meme temps) ;
// - echec : la valeur revient a la derniere valeur confirmee, et l'avis en
//   haut de l'ecran dit la cause vraie ([phraseChangementNonConfirme]), meme
//   si l'ecran a ete quitte entre-temps ;
// - la relecture du serveur fait foi des qu'elle change.
//
// Ce qu'elle ne fait JAMAIS : porter un geste SENSIBLE (argent, compte,
// droits, suppression). Ceux-la attendent le serveur, attente visible.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../capacites/capacite_indisponible.dart';
import '../dossier/echec_depot.dart';
import '../fraicheur/avis_ephemere.dart';
import '../i18n/strings.g.dart';
import 'action_anticipee.dart';

/// La phrase vraie d'un changement que le serveur n'a pas confirme (K-59,
/// D5 : « non confirme », jamais « non envoye ») : la cause lue dans
/// l'erreur, et ce que la personne peut faire. La connexion n'est nommee que
/// pour un echec du reseau ; un refus du serveur dit qu'un nouvel essai
/// donnerait le meme resultat.
String phraseChangementNonConfirme(Object erreur) {
  final c = t.commun.changementNonConfirme;
  if (erreur is CapaciteIndisponible) return c.indisponible;
  return switch (causeEchecDepot(erreur)) {
    CauseEchecDepot.reseau => c.reseau,
    CauseEchecDepot.indisponible => c.indisponible,
    CauseEchecDepot.session => c.session,
    CauseEchecDepot.refuse => c.refuse,
    _ => c.autre,
  };
}

/// Ce que l'ecran construit avec la valeur affichee : l'interrupteur
/// (`Switch.adaptive(value: affichee, onChanged: basculer)`) et ce qui en
/// depend. [basculer] est nul quand la bascule est inactive.
typedef ConstructeurBascule = Widget Function(
  BuildContext context,
  bool affichee,
  ValueChanged<bool>? basculer,
);

/// Un interrupteur de reglage pose tout de suite, remis en arriere si le
/// serveur ne confirme pas (H11-SUITE, DECISION-FLUIDITE §1).
class BasculeAnticipee extends ConsumerStatefulWidget {
  /// Cree la bascule.
  const BasculeAnticipee({
    required this.valeur,
    required this.ecrire,
    required this.construire,
    super.key,
    this.actif = true,
    this.phraseEchec = phraseChangementNonConfirme,
    this.siConfirme,
    this.siEchec,
  });

  /// La valeur relue du serveur : elle fait foi des qu'elle change.
  final bool valeur;

  /// L'ecriture au serveur. Un retour normal confirme ; toute erreur est un
  /// echec, et la valeur revient.
  final Future<void> Function(bool valeur) ecrire;

  /// L'interrupteur et ce qui depend de sa valeur.
  final ConstructeurBascule construire;

  /// Faux : la bascule ne se presse pas (hors ligne, lecture seule).
  final bool actif;

  /// La phrase de l'avis en cas d'echec, selon l'erreur. Par defaut, la
  /// phrase commune par cause.
  final String Function(Object erreur) phraseEchec;

  /// Apres une confirmation : relire ce qui depend du reglage. Appele meme si
  /// l'ecran a ete quitte.
  final VoidCallback? siConfirme;

  /// Apres un echec, avec l'erreur : un ecran qui doit faire plus que l'avis
  /// (passer en acces refuse, par exemple). Appele meme si l'ecran a ete
  /// quitte ; l'avis part de toute facon.
  final void Function(Object erreur)? siEchec;

  @override
  ConsumerState<BasculeAnticipee> createState() => _BasculeAnticipeeEtat();
}

class _BasculeAnticipeeEtat extends ConsumerState<BasculeAnticipee> {
  /// La valeur montree d'avance ; nulle : la valeur relue.
  bool? _affichee;

  /// La derniere valeur que le serveur a confirmee depuis la derniere
  /// relecture ; nulle : la valeur relue.
  bool? _confirmee;

  ActionAnticipee? _action;
  int _essais = 0;

  bool get _valeur => _affichee ?? widget.valeur;

  bool get _enVol => _action?.etat == EtatAnticipe.enCours;

  @override
  void didUpdateWidget(covariant BasculeAnticipee ancien) {
    super.didUpdateWidget(ancien);
    // La relecture fait foi des qu'elle change, sauf pendant un envoi : la
    // valeur montree reste celle du geste en cours.
    if (widget.valeur != ancien.valeur) {
      _confirmee = null;
      if (!_enVol) _affichee = null;
    }
  }

  @override
  void dispose() {
    _action?.dispose();
    super.dispose();
  }

  void _basculer(bool valeur) {
    if (valeur == _valeur) return;
    setState(() => _affichee = valeur);
    // Un envoi deja en vol : la nouvelle valeur partira a son issue.
    if (_enVol) return;
    _envoyer(valeur);
  }

  void _envoyer(bool valeur) {
    // Tout ce qui sert apres l'envoi est lu maintenant : l'ecran peut etre
    // quitte avant la reponse.
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    final Future<void> Function(bool) ecrire = widget.ecrire;
    final String Function(Object) phrase = widget.phraseEchec;
    final VoidCallback? siConfirme = widget.siConfirme;
    final void Function(Object)? siEchec = widget.siEchec;
    Object? erreur;
    _action?.dispose();
    final ActionAnticipee action = ActionAnticipee(
      nature: NatureAction.instantanee,
      cle: 'bascule:$valeur:${_essais++}',
      envoi: (String _) async {
        try {
          await ecrire(valeur);
        } on Object catch (e) {
          erreur = e;
          rethrow;
        }
      },
    );
    _action = action;
    unawaited(
      action.tenter(
        siConfirme: () {
          siConfirme?.call();
          if (!mounted) return;
          _confirmee = valeur;
          final bool? suivante = _affichee;
          // Retouchee pendant l'envoi : la derniere valeur montree part.
          if (suivante != null && suivante != valeur) {
            _envoyer(suivante);
          }
        },
        siEchec: () {
          final Object e = erreur ?? StateError('bascule');
          avis.echec(phrase(e));
          siEchec?.call(e);
          if (!mounted) return;
          // Rien n'est affirme : la valeur revient a la derniere confirmee.
          setState(() => _affichee = _confirmee);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      widget.construire(context, _valeur, widget.actif ? _basculer : null);
}
