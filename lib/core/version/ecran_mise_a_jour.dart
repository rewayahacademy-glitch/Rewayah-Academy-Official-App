// C6-CHARGEMENT (directeur, 03/12/2026 : « et la page de mise a jour » ;
// maquette « Praxis vous accueille », ecran « Mise a jour », confirmee le
// 20/11/2026 ; lot PE-F8).
//
// La mise a jour se propose (PE-D9, 19/11/2026) : l'avis « Une nouvelle
// version de l'application est prete » ne recharge rien tout seul. Quand la
// personne choisit « Mettre a jour » (ou au retour apres une vraie absence),
// l'ecran de mise a jour se pose en fondu par-dessus tout : la scene de
// Praxis, « Mise a jour de l'application » en bas, et Praxis qui dit « C'est
// parti. Je m'en occupe. » Puis la page se recharge. L'ouverture HTML qui
// suit (`web/index.html`) montre le meme ciel et le meme Praxis a la meme
// place, avec « Mise a jour de l'application » : le rechargement ne se voit
// pas comme une coupure.
//
// Jamais pendant une seance : l'avis ne se montre pas dans la salle ni
// pendant un appel ([BandeauNouvelleVersion]), et la mise a jour au retour
// l'exclut ([miseAJourAuRetour]). Et si le navigateur refuse tout de meme de
// recharger (sa question « Quitter le site ? », reponse « Rester »), aucune
// page ne part : sans `pagehide` [attenteDepartPage] apres le rechargement
// (12 s, plus que le pire cas du service worker), l'ecran se retire
// ([MiseAJourEnCours.annuler]) ; l'application reste utilisable, jamais
// figee derriere Praxis. Tant que l'ecran est pose, l'application dessous ne
// recoit ni toucher ni clavier : rien ne s'ouvre (une classe rejointe serait
// coupee par le rechargement encore en vol).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../agent/recharger_adresse.dart';
import '../i18n/strings.g.dart';
import '../theme/app_delais.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_palette.dart';
import '../vivant/entree/gestes_praxis.dart';
import '../vivant/entree/scene_entree.dart';
import '../vivant/entree/scene_pleine.dart';
import 'page_quittee.dart';

/// Le temps le plus long que l'ecran de mise a jour attend Praxis avant de
/// recharger : une phrase et son geste, jamais davantage.
const Duration attenteMiseAJourMax = Duration(seconds: 4);

/// Le temps laisse a la page pour partir apres le rechargement ; passe ce
/// delai sans `pagehide`, le rechargement a ete refuse ([AppDelais.departPage]).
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

  /// Retire l'ecran : le rechargement n'a pas eu lieu.
  void annuler() => state = false;
}

/// La couche de la mise a jour, posee une fois au-dessus de tous les ecrans
/// (`lib/app.dart`) : rien tant que la mise a jour n'est pas lancee.
class CoucheMiseAJour extends ConsumerWidget {
  /// Pose [child] ; [recharger] se fixe dans les tests.
  const CoucheMiseAJour({
    required this.child,
    this.recharger = rechargerAdresse,
    this.ecouterDepart = ecouterPageQuittee,
    super.key,
  });

  /// Les ecrans de l'application.
  final Widget child;

  /// Le rechargement de la page.
  final VoidCallback recharger;

  /// L'ecoute du depart de la page (`pagehide`) ; rend de quoi l'oublier.
  final void Function() Function(void Function()) ecouterDepart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool enCours = ref.watch(miseAJourEnCoursProvider);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // Ecran pose : l'application dessous ne recoit plus le clavier (le
        // toucher, l'ecran le prend : [AbsorbPointer]).
        ExcludeFocus(excluding: enCours, child: child),
        if (enCours)
          Positioned.fill(
            child: AbsorbPointer(
              child: EcranMiseAJourPraxis(
                recharger: recharger,
                ecouterDepart: ecouterDepart,
                surRefus: ref.read(miseAJourEnCoursProvider.notifier).annuler,
              ),
            ),
          ),
      ],
    );
  }
}

/// L'ecran de mise a jour : Praxis devant la porte, puis le rechargement.
class EcranMiseAJourPraxis extends StatefulWidget {
  /// Cree l'ecran ; [recharger] est appele une fois, quand Praxis a parle.
  const EcranMiseAJourPraxis({
    required this.recharger,
    this.ecouterDepart = ecouterPageQuittee,
    this.surRefus,
    super.key,
  });

  /// Le rechargement de la page.
  final VoidCallback recharger;

  /// L'ecoute du depart de la page (`pagehide`) ; rend de quoi l'oublier.
  final void Function() Function(void Function()) ecouterDepart;

  /// Appele quand la page n'est pas partie [attenteDepartPage] apres le
  /// rechargement : l'ecran se retire.
  final VoidCallback? surRefus;

  /// La cle de l'ecran.
  static const Key cle = ValueKey<String>('ecran-mise-a-jour');

  @override
  State<EcranMiseAJourPraxis> createState() => _EtatEcranMiseAJour();
}

class _EtatEcranMiseAJour extends State<EcranMiseAJourPraxis>
    with SingleTickerProviderStateMixin<EcranMiseAJourPraxis> {
  late final AnimationController _entree = AnimationController(
    vsync: this,
    duration: AppMouvement.descente,
  );
  Timer? _garde;
  Timer? _depart;
  bool _recharge = false;
  bool _partie = false;
  late final void Function() _oublierDepart;

  @override
  void initState() {
    super.initState();
    _oublierDepart = widget.ecouterDepart(() => _partie = true);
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
    if (_recharge) return;
    _recharge = true;
    _garde?.cancel();
    widget.recharger();
    // Rechargement refuse (question du navigateur, « Rester ») : rien ne
    // part, l'ecran se retire.
    _depart = Timer(attenteDepartPage, () {
      if (!_partie && mounted) widget.surRefus?.call();
    });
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
  Widget build(BuildContext context) => FadeTransition(
    key: EcranMiseAJourPraxis.cle,
    opacity: _entree,
    child: Material(
      color: AppPalette.of(context).surfaceCanvas.background,
      child: ScenePleinePraxis(
        libelle: t.chargementPraxis.scene,
        scene: _scene,
        pied: PiedScenePraxis(titre: t.chargementPraxis.miseAJourTitre),
      ),
    ),
  );
}
