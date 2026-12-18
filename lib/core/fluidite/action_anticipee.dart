// FLUIDITE-1 : l'outil « afficher d'avance, revenir en arriere si echec »
// (`docs/current/DECISION-FLUIDITE-2026-11-07.md` §1 et §3).
//
// UN SEUL OUTIL, dans `lib/core`, pour toutes les actions INSTANTANEES : un
// ecran n'invente pas sa propre mecanique d'affichage anticipe.
//
// Ce que fait l'outil :
// - l'ecran montre le resultat tout de suite (etat [EtatAnticipe.enCours]) ;
// - l'action part vers le serveur avec une cle d'idempotence FIXE, la meme a
//   chaque essai : un nouvel essai ne peut pas faire deux fois la chose ;
// - reponse : [EtatAnticipe.confirme] ;
// - echec : [EtatAnticipe.echec], et « Reessayer » rejoue la meme cle.
//   Precision du garde-cap (07/11) : un CONTENU saisi (un message) reste
//   visible en echec, avec « Reessayer », et le texte n'est jamais perdu ; un
//   ETAT (coche, lu, reglage) revient en arriere : c'est le role de
//   [ActionAnticipee.annuler].
//
// Ce que l'outil ne fait JAMAIS :
// - decider. Le serveur reste seul juge (`00`, invariants) : une action
//   instantanee est seulement AFFICHEE d'avance, jamais decidee dans Flutter ;
// - porter une action SENSIBLE. Payer, recharger, rembourser ; se connecter,
//   s'inscrire, un code ou une invitation ; creer un compte ou un profil ;
//   supprimer, retirer, cloturer ; tout changement de role ou de droit : ces
//   actions attendent la reponse du serveur, avec une belle attente
//   (`ActionPrincipale.enCours`). L'outil ne s'emploie que sur appel
//   explicite, qui declare [NatureAction.instantanee] ; une action declaree
//   [NatureAction.sensible] est refusee des la construction. En cas de doute,
//   l'action est sensible (decision, §1).

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../capacites/capacite_indisponible.dart';
import '../dossier/echec_depot.dart';
import '../fraicheur/avis_ephemere.dart';
import '../i18n/strings.g.dart';

/// La famille d'une action (decision FLUIDITE §1).
enum NatureAction {
  /// Affichee d'avance, revient en arriere si le serveur refuse : un message,
  /// marquer comme lu, cocher, un reglage, un filtre, un onglet.
  instantanee,

  /// Attend le serveur, avec une belle attente : l'argent, le compte, les
  /// droits, une suppression. **Refusee par [ActionAnticipee].**
  sensible,
}

/// L'etat d'une action affichee d'avance.
enum EtatAnticipe {
  /// Affichee, le serveur n'a pas encore repondu.
  enCours,

  /// Le serveur a repondu.
  confirme,

  /// Le serveur a refuse ou n'a pas repondu : « Reessayer » est propose.
  echec,
}

/// Une action instantanee, affichee d'avance (FLUIDITE-1).
///
/// L'ecran cree l'action, l'affiche aussitot dans l'etat [etat], puis appelle
/// [tenter]. Il ecoute l'action (`ChangeNotifier`) pour se redessiner a chaque
/// changement d'etat, et propose « Reessayer » ([tenter] a nouveau) tant que
/// l'etat est [EtatAnticipe.echec]. La meme [cle] part a chaque essai.
class ActionAnticipee extends ChangeNotifier {
  /// Cree l'action, deja affichee ([EtatAnticipe.enCours]).
  ///
  /// [nature] doit valoir [NatureAction.instantanee] : une action sensible
  /// leve une [ArgumentError] (elle attend le serveur, elle ne s'affiche pas
  /// d'avance).
  ActionAnticipee({
    required NatureAction nature,
    required this.cle,
    required this.envoi,
    this.annuler,
  }) {
    if (nature != NatureAction.instantanee) {
      throw ArgumentError.value(
        nature,
        'nature',
        'une action sensible attend la reponse du serveur ; elle ne '
            's\'affiche jamais d\'avance (DECISION-FLUIDITE §1)',
      );
    }
  }

  /// La cle d'idempotence, fixe pour toute la vie de l'action : chaque essai
  /// la rejoue.
  final String cle;

  /// L'appel au serveur, sous [cle]. Un retour normal confirme ; une erreur,
  /// quelle qu'elle soit, est un echec.
  final Future<void> Function(String cle) envoi;

  /// Remet l'etat d'avant, a chaque echec, pour une action qui change un
  /// ETAT (coche, lu, reglage). Nul pour un CONTENU saisi, qui reste visible
  /// en echec avec « Reessayer ».
  final VoidCallback? annuler;

  EtatAnticipe _etat = EtatAnticipe.enCours;
  bool _enVol = false;
  bool _liberee = false;

  /// L'etat a afficher.
  EtatAnticipe get etat => _etat;

  /// Envoie l'action (premier essai ou « Reessayer »), sous la meme [cle].
  ///
  /// Rend vrai si le serveur a confirme. Un essai deja en vol n'en lance pas
  /// un second (un double appui ne fait qu'un envoi) : il rend faux tout de
  /// suite, sans rien changer.
  ///
  /// [siConfirme] et [siEchec] s'executent a l'issue de CET essai, avant que
  /// l'etat ne change a l'ecran, meme si l'ecran a ete quitte entre-temps :
  /// c'est la place d'un effet de bord qui ne doit pas dependre de l'ecran
  /// (le brouillon d'un message, par exemple).
  Future<bool> tenter({VoidCallback? siConfirme, VoidCallback? siEchec}) async {
    if (_enVol) return false;
    _enVol = true;
    _changer(EtatAnticipe.enCours);
    try {
      await envoi(cle);
    } on Object {
      _enVol = false;
      annuler?.call();
      siEchec?.call();
      _changer(EtatAnticipe.echec);
      return false;
    }
    _enVol = false;
    siConfirme?.call();
    _changer(EtatAnticipe.confirme);
    return true;
  }

  void _changer(EtatAnticipe etat) {
    _etat = etat;
    // L'ecran a pu partir pendant l'envoi : l'action est alors liberee, et
    // personne n'ecoute plus.
    if (!_liberee) notifyListeners();
  }

  @override
  void dispose() {
    _liberee = true;
    super.dispose();
  }
}

// H11-SUITE (directeur, 18/12/2026 : « tout geste courant se voit tout de
// suite ») : la bascule (un interrupteur de reglage) posee tout de suite, et
// remise en arriere si le serveur ne confirme pas.
//
// DECISION-FLUIDITE-2026-11-07 §1 : un reglage est une action INSTANTANEE.
// L'outil commun reste `ActionAnticipee` (plus haut dans ce fichier) : ce widget ne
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
