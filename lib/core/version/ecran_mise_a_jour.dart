// C6-CHARGEMENT (directeur, 03/12/2026 : « et la page de mise a jour » ;
// maquette « Praxis vous accueille », ecran « Mise a jour », confirmee le
// 20/11/2026 ; lot PE-F8).
//
// MISE-A-JOUR-SILENCIEUSE (directeur, 15/12/2026, remplace PE-D9) : aucun
// avis ne propose la mise a jour. Elle se lance seule au retour apres une
// vraie absence (`MiseAJourSilencieuse`), quand un ecran pas encore charge
// appartient a une version retiree (`PageDifferee`), ou quand la personne
// choisit « Mettre a jour maintenant » dans son Compte (`LigneMiseAJour`) :
// l'ecran de mise a jour se pose alors en fondu par-dessus tout : la scene de
// Praxis, « Mise a jour de l'application » en bas, et Praxis qui dit « C'est
// parti. Je m'en occupe. » Puis la page se recharge. L'ouverture HTML qui
// suit (`web/index.html`) montre le meme ciel et le meme Praxis a la meme
// place, avec « Mise a jour de l'application » : le rechargement ne se voit
// pas comme une coupure.
//
// Jamais pendant une seance : la mise a jour au retour l'exclut
// ([miseAJourAuRetour]), comme le rechargement d'un ecran differe. Sans `pagehide` [attenteDepartPage] apres
// le rechargement (12 s, plus que le pire cas du service worker), l'ecran
// reste (revue finale du 04/12/2026 : un rechargement lent est peut-etre
// encore en vol, rendre la main serait faux) : « Le chargement est lent… »
// et « Recharger », qui relance le rechargement. Hors ligne (reprise du
// pilote du 04/12/2026) : « Vous etes hors ligne », aucun bouton, ni marque
// ni rechargement ; le rechargement part quand le reseau revient. Le
// navigateur ne donne aucun signal fiable d'une navigation echouee : l'ecran
// ne se retire donc jamais de lui-meme. Tant qu'il est pose, l'application dessous ne recoit ni
// toucher ni clavier : rien ne s'ouvre (une classe rejointe serait coupee
// par le rechargement encore en vol).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../agent/recharger_adresse.dart';
import '../i18n/strings.g.dart';
import '../reseau/service_reseau.dart' show horsLigneProvider;
import '../theme/app_delais.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_palette.dart';
import '../vivant/entree/gestes_praxis.dart';
import '../vivant/entree/scene_entree.dart';
import '../vivant/entree/scene_pleine.dart';
import '../widgets/action_principale.dart';
import 'marque_mise_a_jour.dart';
import 'page_quittee.dart';

/// Le temps le plus long que l'ecran de mise a jour attend Praxis avant de
/// recharger : une phrase et son geste, jamais davantage.
const Duration attenteMiseAJourMax = Duration(seconds: 4);

/// Le temps laisse a la page pour partir apres le rechargement ; passe ce
/// delai sans `pagehide`, le chargement est lent : l'ecran le dit et propose
/// « Recharger » ([AppDelais.departPage]).
const Duration attenteDepartPage = AppDelais.departPage;

/// Vrai une fois la mise a jour lancee : l'ecran de mise a jour est pose et
/// la page va se recharger.
final NotifierProvider<MiseAJourEnCours, bool> miseAJourEnCoursProvider =
    NotifierProvider<MiseAJourEnCours, bool>(MiseAJourEnCours.new);

/// Porte le lancement de la mise a jour.
class MiseAJourEnCours extends Notifier<bool> {
  @override
  bool build() => false;

  /// Lance la mise a jour : l'ecran se pose, puis la page se recharge.
  void lancer() => state = true;
}

/// La couche de la mise a jour, posee une fois au-dessus de tous les ecrans
/// (`lib/app.dart`) : rien tant que la mise a jour n'est pas lancee.
class CoucheMiseAJour extends ConsumerWidget {
  /// Pose [child] ; [recharger] se fixe dans les tests.
  const CoucheMiseAJour({
    required this.child,
    this.recharger = rechargerAdresse,
    this.ecouterDepart = ecouterPageQuittee,
    this.poserMarque = poserMarqueMiseAJour,
    super.key,
  });

  /// Les ecrans de l'application.
  final Widget child;

  /// Le rechargement de la page.
  final VoidCallback recharger;

  /// L'ecoute du depart de la page (`pagehide`) ; rend de quoi l'oublier.
  final void Function() Function(void Function()) ecouterDepart;

  /// La pose de la marque de mise a jour ; se fixe dans les tests.
  final VoidCallback poserMarque;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool enCours = ref.watch(miseAJourEnCoursProvider);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // Ecran pose : l'application dessous ne recoit ni toucher ni clavier ;
        // l'ecran garde les siens (« Recharger », quand le chargement est
        // lent).
        AbsorbPointer(
          absorbing: enCours,
          child: ExcludeFocus(excluding: enCours, child: child),
        ),
        if (enCours)
          Positioned.fill(
            child: EcranMiseAJourPraxis(
              recharger: recharger,
              ecouterDepart: ecouterDepart,
              poserMarque: poserMarque,
            ),
          ),
      ],
    );
  }
}

/// L'ecran de mise a jour : Praxis au-dessus du logo, puis le rechargement.
class EcranMiseAJourPraxis extends ConsumerStatefulWidget {
  /// Cree l'ecran ; [recharger] est appele une fois, quand Praxis a parle.
  const EcranMiseAJourPraxis({
    required this.recharger,
    this.ecouterDepart = ecouterPageQuittee,
    this.poserMarque = poserMarqueMiseAJour,
    super.key,
  });

  /// Le rechargement de la page.
  final VoidCallback recharger;

  /// L'ecoute du depart de la page (`pagehide`) ; rend de quoi l'oublier.
  final void Function() Function(void Function()) ecouterDepart;

  /// La pose de la marque de mise a jour, juste avant le rechargement.
  final VoidCallback poserMarque;

  /// La cle de l'ecran.
  static const Key cle = ValueKey<String>('ecran-mise-a-jour');

  /// La cle de « Recharger », quand le chargement est lent.
  static const Key cleRecharger = ValueKey<String>('mise-a-jour-recharger');

  @override
  ConsumerState<EcranMiseAJourPraxis> createState() => _EtatEcranMiseAJour();
}

class _EtatEcranMiseAJour extends ConsumerState<EcranMiseAJourPraxis>
    with SingleTickerProviderStateMixin<EcranMiseAJourPraxis> {
  late final AnimationController _entree = AnimationController(
    vsync: this,
    duration: AppMouvement.descente,
  );
  Timer? _garde;
  Timer? _depart;
  bool _recharge = false;
  bool _partie = false;

  /// Vrai quand la page n'est pas partie [attenteDepartPage] apres le
  /// rechargement : « Le chargement est lent… » et « Recharger ».
  bool _lent = false;

  /// Vrai quand le rechargement attend le retour du reseau : hors ligne,
  /// ni marque ni rechargement (reprise du pilote du 04/12/2026) ; il part
  /// tout seul quand le reseau revient.
  bool _attendReseau = false;
  late final void Function() _oublierDepart;

  bool get _horsLigne => ref.read(horsLigneProvider).value ?? false;

  @override
  void initState() {
    super.initState();
    _oublierDepart = widget.ecouterDepart(() => _partie = true);
    ref.listenManual<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? avant,
      AsyncValue<bool> apres,
    ) {
      if (_attendReseau && !(apres.value ?? false) && mounted) {
        setState(() {
          _attendReseau = false;
          _lent = false;
        });
        _lancerRechargement();
      }
    });
    // Quoi qu'il arrive a la scene, la page se recharge.
    _garde = Timer(attenteMiseAJourMax, _recharger);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMouvement.mouvementReduit(context)) {
      _entree.value = 1;
    } else if (!_entree.isAnimating && _entree.value == 0) {
      unawaited(_entree.forward());
    }
  }

  @override
  void dispose() {
    _garde?.cancel();
    _depart?.cancel();
    _oublierDepart();
    _entree.dispose();
    super.dispose();
  }

  void _recharger() {
    // La scene peut finir apres le retrait de l'ecran (tests, page partie).
    if (_recharge || !mounted) return;
    _recharge = true;
    _garde?.cancel();
    _lancerRechargement();
  }

  void _lancerRechargement() {
    // Hors ligne, recharger montrerait la page hors ligne du navigateur, ou
    // l'ancienne version, sous la marque « Mise a jour » : le rechargement
    // attend le reseau.
    if (_horsLigne) {
      _depart?.cancel();
      if (mounted) setState(() => _attendReseau = true);
      return;
    }
    // L'ouverture HTML qui suit dira « Mise a jour de l'application » des sa
    // premiere ligne (revue finale du 04/12/2026).
    widget.poserMarque();
    widget.recharger();
    // Toujours la sans `pagehide` : le chargement est lent (ou refuse, sans
    // signal pour le savoir). L'ecran reste et propose de recharger.
    _depart?.cancel();
    _depart = Timer(attenteDepartPage, () {
      if (!_partie && mounted) setState(() => _lent = true);
    });
  }

  void _rechargerEncore() {
    setState(() => _lent = false);
    _lancerRechargement();
  }

  Future<void> _scene(Theatre th, int g) async {
    final String phrase = t.chargementPraxis.ditMiseAJour;
    try {
      th.px
        ..poser(Expr.joie)
        ..faire(Geste.allume);
      await th.attendre(450, g);
      th.etincelle();
      await th.parler(phrase, g, tenir: 0.7);
    } finally {
      _recharger();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    // Une seule phrase vraie par cause : hors ligne (le rechargement attend
    // le reseau, ou le chargement lent alors que l'appareil se dit hors
    // ligne), « Vous etes hors ligne » et aucun bouton qui ne peut aboutir ;
    // sinon « Le chargement est lent… » et « Recharger ».
    final bool attente = _attendReseau || (_lent && horsLigne);
    return FadeTransition(
      key: EcranMiseAJourPraxis.cle,
      opacity: _entree,
      child: Material(
        color: AppPalette.of(context).surfaceCanvas.background,
        child: ScenePleinePraxis(
          libelle: t.chargementPraxis.scene,
          scene: _scene,
          pied: PiedScenePraxis(
            titre: attente
                ? t.commun.etats.horsLigne.titre
                : _lent
                ? t.chargementPraxis.miseAJourLente
                : t.chargementPraxis.miseAJourTitre,
            suite: _lent && !attente
                ? ActionPrincipale(
                    key: EcranMiseAJourPraxis.cleRecharger,
                    libelle: t.chargementPraxis.recharger,
                    onPress: _rechargerEncore,
                    pleineLargeur: false,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
