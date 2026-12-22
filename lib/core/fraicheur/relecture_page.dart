// R3 (30/10/2026) : au telephone, rien ne se rafraichissait. Tirer pour
// rafraichir dans le composant de page commun (`PageShell`), et relire a
// chaque retour sur un onglet (changement d'onglet de la coquille, retour
// dans l'application).
//
// La relecture est celle de la veille de fraicheur (`veille_fraicheur.dart`) :
// toutes ses familles (classes, seances, notifications), et le geste y ajoute
// ce que l'ecran regarde : les lectures (`lecturesVivantes`), les flux
// (`fluxRelusAuTirage`) et les pages qui lisent elles-memes leurs donnees
// (`RelitAuTirage`). `test/core/fraicheur/anneau_relit_chaque_page_test.dart`
// refuse une page a anneau que rien de cela ne couvre.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;

import '../session/session_controleur.dart';
import '../video/pre_vol.dart' show preVolProvider;
import 'lectures_vivantes.dart';
import 'port_veille.dart' show FamilleLecture;
import 'veille_fraicheur.dart'
    show fluxRelusAuTirage, invaliderFamille, invaliderLecturesDuGeste;

/// L'intervalle minimal entre deux relectures automatiques (onglet, retour
/// dans l'application) : passer d'un onglet a l'autre en rafale ne relit pas
/// a chaque geste. Tirer pour rafraichir relit toujours.
const Duration intervalleRelectureAutomatique = Duration(seconds: 10);

/// Relit toutes les lectures veillees. Sans personne connectee, rien (R9 :
/// aucune lecture ne part sans session).
final Provider<void Function()> relectureGeneraleProvider =
    Provider<void Function()>(
      (Ref ref) => () {
        if (ref.read(sessionProvider).profileId == null) {
          return;
        }
        for (final FamilleLecture famille in FamilleLecture.values) {
          invaliderFamille(ref, famille);
        }
        // PE-D12 : et les lectures des accueils, que la veille ne suit pas.
        invaliderLecturesDuGeste(ref);
      },
    );

/// Le geste « tirer pour actualiser » : la relecture generale, puis tout ce que
/// l'ecran regarde ([lecturesVivantes]) et les pages qui lisent elles-memes
/// leurs donnees ([tirageDePage]). Le retour sur un onglet ou dans
/// l'application garde la relecture generale seule : la personne n'a rien
/// demande, une page longue a lire ne doit pas se recharger.
final Provider<void Function()> relectureDuGesteProvider =
    Provider<void Function()>(
      (Ref ref) => () {
        ref.read(relectureGeneraleProvider)();
        if (ref.read(sessionProvider).profileId == null) {
          return;
        }
        for (final void Function(Ref) relire in fluxRelusAuTirage) {
          relire(ref);
        }
        // Le test de la camera et du micro ne se relance jamais tout seul.
        lecturesVivantes.relire(
          ref.container,
          sauf: <ProviderBase<Object?>>{preVolProvider},
        );
        tirageDePage.signaler();
      },
    );

/// Ce que `PageShell` appelle quand on tire la page vers le bas, et ce que la
/// coquille appelle au changement d'onglet. Pose une fois par l'application
/// ([RelectureGenerale]) ; absent (une page testee seule), la page ne se
/// tire pas et rien ne change.
class RelecturePage extends InheritedWidget {
  /// Cree la relecture.
  const RelecturePage({
    required this.relire,
    required this.relireAuRetour,
    required super.child,
    super.key,
  });

  /// La relecture du geste « tirer pour rafraichir ».
  final Future<void> Function() relire;

  /// La relecture automatique (onglet, retour) : bornee par
  /// [intervalleRelectureAutomatique].
  final VoidCallback relireAuRetour;

  /// La relecture du geste, ou `null` hors de l'application.
  static Future<void> Function()? de(BuildContext context) =>
      context.getInheritedWidgetOfExactType<RelecturePage>()?.relire;

  /// La relecture automatique, ou `null` hors de l'application.
  static VoidCallback? auRetourDe(BuildContext context) =>
      context.getInheritedWidgetOfExactType<RelecturePage>()?.relireAuRetour;

  @override
  bool updateShouldNotify(RelecturePage ancien) => false;
}

/// Pose [RelecturePage] au-dessus de toutes les routes, et relit au retour
/// dans l'application. **Montee par `RewayahApp` seulement.**
class RelectureGenerale extends ConsumerStatefulWidget {
  /// Cree la relecture autour de [child].
  const RelectureGenerale({
    required this.child,
    this.horloge = DateTime.now,
    super.key,
  });

  /// Le contenu.
  final Widget child;

  /// L'instant courant, injectable pour les tests.
  final DateTime Function() horloge;

  @override
  ConsumerState<RelectureGenerale> createState() => _RelectureGeneraleState();
}

class _RelectureGeneraleState extends ConsumerState<RelectureGenerale> {
  AppLifecycleListener? _cycle;
  DateTime? _derniere;

  @override
  void initState() {
    super.initState();
    // PERF-C (29/11/2026) : « retour dans l'application » veut dire que
    // l'application redevient visible (`onShow` : autre onglet, application
    // en arriere-plan, ecran verrouille). Sur ordinateur, `onResume` partait
    // aussi a chaque clic revenu d'une autre fenetre, l'application restee
    // visible a l'ecran : tout etait relu (au plus toutes les 10 s) alors que
    // la veille temps reel tenait deja l'ecran a jour.
    _cycle = AppLifecycleListener(onShow: _relireAuRetour);
  }

  @override
  void dispose() {
    _cycle?.dispose();
    super.dispose();
  }

  Future<void> _relire() async {
    _derniere = widget.horloge();
    ref.read(relectureGeneraleProvider)();
  }

  /// Le geste de la personne : relit toujours, et tout ce qui est montre.
  Future<void> _tirer() async {
    _derniere = widget.horloge();
    ref.read(relectureDuGesteProvider)();
  }

  void _relireAuRetour() {
    final DateTime? derniere = _derniere;
    if (derniere != null &&
        widget.horloge().difference(derniere) <
            intervalleRelectureAutomatique) {
      return;
    }
    unawaited(_relire());
  }

  @override
  Widget build(BuildContext context) => RelecturePage(
    relire: _tirer,
    relireAuRetour: _relireAuRetour,
    child: widget.child,
  );
}
