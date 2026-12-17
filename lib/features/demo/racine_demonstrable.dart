// Mode demonstration tuteur (P2-07) : entree « Essayer la demonstration ».
//
// Hors production, la racine de l'application reelle (`RacineReelle`) recoit
// un lanceur : un geste sur l'entree remplace la portee des providers par
// celle de la demonstration (donnees fictives, repere permanent). En
// production, `main.dart` passe `RacineReelle` seule a `runApp` (lot
// DEMO-PROD) : l'entree ne s'affiche pas et la bascule n'existe pas.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../../app.dart';
import '../../core/config/env.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/bloc_asynchrone.dart' show relanceBornee;
import '../../racine_reelle.dart';
import 'mode_demonstration.dart';
import 'repere_demonstration.dart';

/// Libelle de l'entree, traduit (`connexion.essayerDemo`, FR et AR). Un getter
/// et non une constante : la traduction se lit au moment du rendu.
String get libelleEntreeDemonstration => t.connexion.essayerDemo;

/// Le lanceur de la demonstration, ou `null` (production, tests ordinaires) :
/// l'entree ne s'affiche que s'il existe.
final Provider<VoidCallback?> lanceurDemoProvider = Provider<VoidCallback?>(
  (Ref ref) => null,
);

/// La racine de l'application qui sait basculer en demonstration.
class RacineDemonstrable extends StatefulWidget {
  /// Cree la racine.
  const RacineDemonstrable({
    super.key,
    this.environnement = Env.environnement,
    this.surchargesReelles = const <Override>[],
    this.surchargesDemoAnnexes = const <Override>[],
    this.themeMode,
  });

  /// L'environnement compile ; `production` ferme la bascule.
  final String environnement;

  /// Les surcharges de l'application reelle.
  final List<Override> surchargesReelles;

  /// Les surcharges ajoutees en demonstration seulement (tests : stockage en
  /// memoire, horloge muette).
  final List<Override> surchargesDemoAnnexes;

  /// Mode clair/sombre force (captures), ou `null`.
  final ThemeMode? themeMode;

  @override
  State<RacineDemonstrable> createState() => _RacineDemonstrableState();
}

class _RacineDemonstrableState extends State<RacineDemonstrable> {
  bool _demo = false;

  bool get _autorisee =>
      Env.demoCompilee && environnementAutoriseDemo(widget.environnement);

  void _lancer() {
    if (!_autorisee || _demo) return;
    setState(() => _demo = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_demo && _autorisee) {
      return ProviderScope(
        key: const ValueKey<String>('portee-demonstration'),
        retry: relanceBornee,
        overrides: <Override>[
          ...widget.surchargesDemoAnnexes,
          ...surchargesDemoTuteur(environnement: widget.environnement),
        ],
        child: TranslationProvider(
          child: RewayahApp(
            themeMode: widget.themeMode,
            builder: (BuildContext context, Widget? child) =>
                RepereDemonstration(child: child),
          ),
        ),
      );
    }
    // L'application reelle, et sa remise a zero, sont celles de la
    // production (`RacineReelle`) ; seul le lanceur s'ajoute ici.
    return RacineReelle(
      themeMode: widget.themeMode,
      surcharges: <Override>[
        ...widget.surchargesReelles,
        if (_autorisee) lanceurDemoProvider.overrideWithValue(_lancer),
      ],
    );
  }
}

/// L'entree « Essayer la demonstration » : rien si aucun lanceur n'est fourni.
class EntreeDemonstration extends ConsumerWidget {
  /// Cree l'entree.
  const EntreeDemonstration({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final VoidCallback? lancer = ref.watch(lanceurDemoProvider);
    if (lancer == null) return const SizedBox.shrink();
    return Align(
      child: ActionPrincipale(
        key: const ValueKey<String>('entree-demonstration'),
        libelle: libelleEntreeDemonstration,
        onPress: lancer,
        niveau: NiveauAction.tertiaire,
        pleineLargeur: false,
      ),
    );
  }
}
