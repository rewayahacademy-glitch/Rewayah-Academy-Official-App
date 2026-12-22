import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../agent/recharger_adresse.dart';
import '../fraicheur/avis_ephemere.dart';
import '../i18n/strings.g.dart';
import '../observabilite/journal_dev.dart';
import '../reseau/service_reseau.dart';
import '../theme/app_delais.dart';
import '../theme/app_spacing.dart';
import '../version/bandeau_nouvelle_version.dart';
import '../version/ecran_mise_a_jour.dart';
import '../version/nouvelle_version.dart';
import '../widgets/etat_systeme.dart';

/// Un ecran dont le code arrive a la demande (`import ... deferred as`).
///
/// Lot ouverture rapide : la salle, le Coran, les ecrans de la direction, de la
/// comptabilite, des candidatures, de la recherche et des communications ne
/// sont plus dans `main.dart.js` ; leur morceau se telecharge a la premiere
/// visite, puis reste en memoire. Pendant ce temps, la coquille de l'ecran
/// (navigation) reste a sa place et la zone du contenu reste vide ; passe
/// [AppDelais.chargementProlonge], la phrase « La connexion prend plus de temps
/// que prevu ».
///
/// Un echec se classe ([classerEchecMorceau]), il ne se dit plus « hors ligne »
/// quand le reseau marche. Prouve sur le banc : apres un deploiement, la page
/// ouverte demande ses anciens morceaux et recoit ceux de la nouvelle version
/// (ou `index.html`, par la reecriture de Vercel) ; dart2js les refuse (« ...
/// not loaded ») et chaque « Reessayer » rejouait le meme refus, jusqu'a la
/// deconnexion. Seul un rechargement de la page le resout.
///
/// [cle] nomme l'import differe (un par prefixe : dart2js verifie le chargement
/// prefixe par prefixe) ; une fois charge, l'ecran se construit des la premiere
/// image, sans repasser par l'etat vide.
///
/// Apres l'ouverture, [PrechargementMorceaux] charge en silence tous les
/// morceaux : la version ouverte se suffit jusqu'a son prochain rechargement,
/// un deploiement ne l'empeche plus d'ouvrir un ecran. Si un ecran ouvert avant
/// la fin du prechargement appartient encore a la version retiree
/// ([EchecMorceau.versionChangee]), la page se met a jour seule, a la meme
/// adresse (l'ecran de mise a jour avec Praxis) ; plus de grand bouton. Pendant
/// une seance, rien ne se recharge : une ligne en haut le dit, et la mise a
/// jour se fait a la fin de la seance.
///
/// Un import differe : son nom (la [PageDifferee.cle]) et son chargement.
typedef MorceauDiffere = (String cle, Future<void> Function() charger);

/// Pourquoi le morceau d'un ecran n'est pas arrive.
enum EchecMorceau {
  /// L'appareil est hors ligne : « Reessayer », et l'ecran revient seul au
  /// retour du reseau.
  horsLigne,

  /// En ligne, un premier chargement interrompu : « Reessayer ».
  ouverture,

  /// En ligne, interrompu de nouveau apres « Reessayer » : seul le
  /// rechargement de la page peut aider.
  repete,

  /// Le serveur a servi le morceau d'une autre version (deploiement) : seul
  /// le rechargement de la page l'ouvre.
  versionChangee,
}

/// Classe un echec de chargement de morceau. **Pure.**
///
/// [horsLigne] est l'etat du reseau lu au moment de l'echec ; [echecsEnLigne]
/// compte les echecs en ligne de cet ecran, celui-ci compris. dart2js dit
/// « ... not loaded » quand le fichier recu ne porte pas le code attendu
/// (`js_helper.dart`, `_loadAllHunks` et `_loadHunk`) : c'est la signature
/// d'un deploiement, ou d'une page `index.html` servie a la place du morceau.
EchecMorceau classerEchecMorceau(
  Object erreur, {
  required bool horsLigne,
  required int echecsEnLigne,
}) {
  if (horsLigne) return EchecMorceau.horsLigne;
  if (erreur.toString().contains('not loaded')) {
    return EchecMorceau.versionChangee;
  }
  return echecsEnLigne >= 2 ? EchecMorceau.repete : EchecMorceau.ouverture;
}

/// Vrai si la version servie n'est plus celle du demarrage, apres une
/// relecture ([SurveillanceVersion.verifier]).
Future<bool> versionReellementChangee(WidgetRef ref) async {
  try {
    await ref.read(nouvelleVersionProvider.notifier).verifier();
  } on Object {
    return false;
  }
  return ref.read(nouvelleVersionProvider);
}

class PageDifferee extends ConsumerStatefulWidget {
  /// Cree l'ecran differe.
  const PageDifferee({
    required this.cle,
    required this.charger,
    required this.construire,
    this.recharger = rechargerAdresse,
    this.mettreAJour,
    this.enSeance,
    super.key,
  });

  /// Le nom du morceau (celui du prefixe d'import).
  final String cle;

  /// `prefixe.loadLibrary`.
  final Future<void> Function() charger;

  /// L'ecran, construit une fois le morceau charge.
  final Widget Function() construire;

  /// Le rechargement de la page entiere (fixe dans les tests).
  final VoidCallback recharger;

  /// La mise a jour lancee quand l'ecran appartient a une version retiree ;
  /// nulle (en production) : l'ecran de mise a jour avec Praxis
  /// ([miseAJourEnCoursProvider]), qui recharge a la meme adresse.
  final VoidCallback? mettreAJour;

  /// Vrai quand recharger couperait une seance ; nul (en production) :
  /// [seanceEnCoursAilleurs] : un appel ou un cahier deja ouverts.
  final bool Function()? enSeance;

  static final Set<String> _charges = <String>{};

  /// Vrai si le morceau [cle] est deja charge (tests).
  @visibleForTesting
  static bool estCharge(String cle) => _charges.contains(cle);

  /// Charge le morceau [cle] d'avance : l'ecran se construira alors des sa
  /// premiere image. Sert aux tests, qui pompent une image apres la
  /// navigation et attendent l'ecran.
  static Future<void> precharger(
    String cle,
    Future<void> Function() charger,
  ) async {
    await charger();
    _charges.add(cle);
  }

  @override
  ConsumerState<PageDifferee> createState() => _PageDiffereeState();
}

class _PageDiffereeState extends ConsumerState<PageDifferee> {
  EchecMorceau? _echec;
  int _echecsEnLigne = 0;
  bool _prolonge = false;
  bool _enCours = false;
  Timer? _minuterie;

  /// L'ecoute de la fin de la seance, quand la mise a jour l'attend.
  Listenable? _ecoute;

  @override
  void initState() {
    super.initState();
    if (!PageDifferee._charges.contains(widget.cle)) {
      unawaited(_charger());
    }
  }

  @override
  void dispose() {
    _minuterie?.cancel();
    _ecoute?.removeListener(_apresSeance);
    super.dispose();
  }

  bool _seance() {
    final bool Function()? enSeance = widget.enSeance;
    if (enSeance != null) return enSeance();
    // L'ecran qui echoue n'est pas encore monte : seul un appel en cours
    // ailleurs ou un cahier deja ouvert retiennent la mise a jour. Jamais
    // l'adresse : si c'est la salle (ou le cahier) qui ne se charge pas,
    // attendre « la fin de la seance » laisserait la personne devant un
    // ecran vide, sans pouvoir entrer en classe.
    return seanceEnCoursAilleurs();
  }

  /// L'ecran appartient a une version retiree : la page se met a jour seule,
  /// a la meme adresse (le rechargement EST la mise a jour). En seance, rien
  /// ne se recharge : une ligne en haut le dit, et la mise a jour attend la
  /// fin de la seance.
  void _versionChangee() {
    if (!mounted) return;
    if (!_seance()) {
      _lancerMiseAJour();
      return;
    }
    ref.read(avisEphemereProvider.notifier).dire(t.miseAJour.apresSeance);
    if (_ecoute != null) return;
    final GoRouter? routeur = GoRouter.maybeOf(context);
    final Listenable ecoute = ecouteSeance(routeur?.routerDelegate);
    _ecoute = ecoute..addListener(_apresSeance);
  }

  void _apresSeance() {
    if (!mounted || _seance()) return;
    _ecoute?.removeListener(_apresSeance);
    _ecoute = null;
    if (_echec == EchecMorceau.versionChangee) _lancerMiseAJour();
  }

  void _lancerMiseAJour() {
    final VoidCallback? mettreAJour = widget.mettreAJour;
    if (mettreAJour != null) {
      mettreAJour();
    } else {
      ref.read(miseAJourEnCoursProvider.notifier).lancer();
    }
  }

  Future<void> _charger() async {
    if (_enCours) return;
    _enCours = true;
    _minuterie?.cancel();
    _minuterie = Timer(AppDelais.chargementProlonge, () {
      if (mounted) {
        setState(() => _prolonge = true);
      }
    });
    try {
      await widget.charger();
      PageDifferee._charges.add(widget.cle);
    } on Object catch (erreur) {
      journalDev('Chargement du morceau ${widget.cle} impossible : $erreur');
      final bool horsLigne = ref.read(horsLigneProvider).value ?? false;
      if (!horsLigne) _echecsEnLigne++;
      EchecMorceau echec = classerEchecMorceau(
        erreur,
        horsLigne: horsLigne,
        echecsEnLigne: _echecsEnLigne,
      );
      // CHARGEMENT : « Une nouvelle version est prete » ne se dit que si une
      // nouvelle version est reellement servie. La signature « not loaded » ne
      // fait que la soupconner : la version servie est relue ; si elle n'a pas
      // change (ou ne se lit pas), l'echec se dit comme un echec ordinaire,
      // avec « Recharger ».
      if (echec == EchecMorceau.versionChangee &&
          !await versionReellementChangee(ref)) {
        echec = EchecMorceau.repete;
      }
      _echec = echec;
    }
    _enCours = false;
    _minuterie?.cancel();
    if (mounted) {
      setState(() {});
      if (_echec == EchecMorceau.versionChangee) _versionChangee();
    }
  }

  void _reessayer() {
    setState(() {
      _echec = null;
      _prolonge = false;
    });
    unawaited(_charger());
  }

  Widget _etat(EtatSysteme etat) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: etat,
    ),
  );

  @override
  Widget build(BuildContext context) {
    // Le retour du reseau relance seul un ecran en echec.
    ref.listen<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? avant,
      AsyncValue<bool> maintenant,
    ) {
      final bool etaitHorsLigne = avant?.value ?? false;
      final bool horsLigne = maintenant.value ?? false;
      if (etaitHorsLigne && !horsLigne && _echec != null) {
        _reessayer();
      } else if (horsLigne &&
          _echec != null &&
          _echec != EchecMorceau.horsLigne) {
        // Un echec lu avant que l'etat du reseau soit connu : il se dit hors
        // ligne des que le reseau le dit.
        setState(() => _echec = EchecMorceau.horsLigne);
      }
    });
    if (PageDifferee._charges.contains(widget.cle)) {
      return widget.construire();
    }
    final textes = t.commun.etats.recharge1;
    switch (_echec) {
      case EchecMorceau.horsLigne:
        return _etat(
          EtatSysteme(
            nature: NatureEtat.horsLigne,
            portee: PorteeEtat.page,
            libelleAction: t.commun.etats.actions.reessayer,
            onAction: _reessayer,
          ),
        );
      case EchecMorceau.ouverture:
        return _etat(
          EtatSysteme(
            nature: NatureEtat.echecServeur,
            portee: PorteeEtat.page,
            titre: textes.ouvertureTitre,
            phrase: textes.ouverturePhrase,
            libelleAction: t.commun.etats.actions.reessayer,
            onAction: _reessayer,
          ),
        );
      case EchecMorceau.repete:
        return _etat(
          EtatSysteme(
            nature: NatureEtat.echecServeur,
            portee: PorteeEtat.page,
            titre: textes.ouvertureTitre,
            phrase: textes.repetePhrase,
            libelleAction: t.miseAJour.recharger,
            onAction: widget.recharger,
          ),
        );
      case EchecMorceau.versionChangee:
        // La mise a jour est lancee (ou attend la fin de la seance) : rien a
        // toucher ici, la page reste calme sous l'ecran de mise a jour.
        return const SizedBox.expand();
      case null:
        break;
    }
    if (_prolonge) {
      return _etat(
        EtatSysteme(
          nature: NatureEtat.chargementProlonge,
          portee: PorteeEtat.page,
          onAction: _reessayer,
        ),
      );
    }
    return const SizedBox.expand();
  }
}

/// Le temps laisse a l'ouverture avant de precharger les morceaux : la
/// premiere image, les premieres lectures et le premier ecran passent avant.
const Duration attentePrechargement = Duration(seconds: 8);

/// Charge en silence, un par un et seulement quand l'application est au repos,
/// chaque morceau differe de l'application ([morceaux]), une fois, peu apres
/// l'ouverture. La version ouverte se suffit alors jusqu'a son prochain
/// rechargement : un deploiement ne l'empeche plus d'ouvrir un ecran qu'elle
/// n'avait pas encore ouvert ([EchecMorceau.versionChangee]).
///
/// Jamais pendant la premiere image ([attentePrechargement]), jamais pendant
/// une seance ([enSeance], relu a chaque changement de [ecoute]) : le
/// prechargement s'arrete et reprend a la fin de la seance. Hors ligne, il
/// attend le reseau. Un echec ne se dit pas : l'ecran se chargera a sa premiere
/// visite, comme avant. Ne dessine rien.
class PrechargementMorceaux extends ConsumerStatefulWidget {
  /// Pose [child].
  const PrechargementMorceaux({
    required this.morceaux,
    required this.child,
    super.key,
    this.enSeance = _jamais,
    this.ecoute,
    this.actif = kIsWeb,
    this.attente = attentePrechargement,
  });

  /// Les morceaux de l'application (`morceauxDifferesApplication`).
  final List<MorceauDiffere> morceaux;

  /// L'application.
  final Widget child;

  /// Vrai pendant une seance : rien ne se charge.
  final bool Function() enSeance;

  /// Ce qui change quand une seance commence ou finit.
  final Listenable? ecoute;

  /// Faux hors web : le code est deja tout entier dans l'application.
  final bool actif;

  /// L'attente apres l'ouverture.
  final Duration attente;

  static bool _jamais() => false;

  static bool _lance = false;

  /// Vrai une fois le prechargement lance (une fois par ouverture).
  @visibleForTesting
  static bool get lance => _lance;

  /// Remet le prechargement a zero (tests).
  @visibleForTesting
  static void oublier() => _lance = false;

  @override
  ConsumerState<PrechargementMorceaux> createState() =>
      _EtatPrechargementMorceaux();
}

class _EtatPrechargementMorceaux extends ConsumerState<PrechargementMorceaux> {
  Timer? _attente;
  int _suivant = 0;
  bool _enVol = false;
  bool _fini = false;

  /// Vrai pour l'exemplaire qui a lance le prechargement (un par ouverture).
  bool _mien = false;

  @override
  void initState() {
    super.initState();
    if (!widget.actif || PrechargementMorceaux._lance) return;
    PrechargementMorceaux._lance = true;
    _mien = true;
    widget.ecoute?.addListener(_reprendre);
    _attente = Timer(widget.attente, _reprendre);
  }

  /// La personne s'est connectee, ou a change d'espace : d'autres morceaux.
  @override
  void didUpdateWidget(PrechargementMorceaux ancien) {
    super.didUpdateWidget(ancien);
    if (!widget.actif || !_mien) return;
    if (listEquals(_cles(ancien.morceaux), _cles(widget.morceaux))) return;
    _suivant = 0;
    if (_fini) {
      _fini = false;
      widget.ecoute?.addListener(_reprendre);
    }
    // Le nouvel accueil passe avant : la meme attente qu'a l'ouverture.
    _attente?.cancel();
    _attente = Timer(widget.attente, _reprendre);
  }

  static List<String> _cles(List<MorceauDiffere> m) => <String>[
    for (final MorceauDiffere x in m) x.$1,
  ];

  @override
  void dispose() {
    _attente?.cancel();
    widget.ecoute?.removeListener(_reprendre);
    _fini = true;
    super.dispose();
  }

  bool get _horsLigne => ref.read(horsLigneProvider).value ?? false;

  /// Charge le morceau suivant quand l'application est au repos ; s'arrete
  /// en seance ou hors ligne (la fin de la seance et le retour du reseau le
  /// relancent).
  void _reprendre() {
    if (_fini || _enVol || !mounted) return;
    if (_attente?.isActive ?? false) return;
    if (widget.enSeance() || _horsLigne) return;
    while (_suivant < widget.morceaux.length &&
        PageDifferee._charges.contains(widget.morceaux[_suivant].$1)) {
      _suivant++;
    }
    if (_suivant >= widget.morceaux.length) {
      _fini = true;
      widget.ecoute?.removeListener(_reprendre);
      return;
    }
    final MorceauDiffere morceau = widget.morceaux[_suivant++];
    _enVol = true;
    // Au repos seulement : la tache attend que l'application n'ait plus
    // d'image a dessiner.
    unawaited(
      SchedulerBinding.instance
          .scheduleTask<void>(() {}, Priority.idle)
          .then<void>(
            (void _) => PageDifferee.precharger(morceau.$1, morceau.$2),
          )
          .onError<Object>((Object erreur, StackTrace _) {
            // Silencieux : l'ecran se chargera a sa premiere visite.
            journalDev('Prechargement de ${morceau.$1} : $erreur');
          })
          .whenComplete(() {
            _enVol = false;
            _reprendre();
          }),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Le retour du reseau relance le prechargement.
    ref.listen<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? _,
      AsyncValue<bool> reseau,
    ) {
      if (!(reseau.value ?? false)) _reprendre();
    });
    return widget.child;
  }
}
