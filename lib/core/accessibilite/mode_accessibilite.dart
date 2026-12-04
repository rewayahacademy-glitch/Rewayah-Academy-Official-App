// MA-1b : socle du Mode Accessibilite.
//
// Une seule source de verite pour les ecrans :
// - la presentation vient de l'`InterfaceMode` existant du profil eleve
//   (`InterfaceMode.enfant`, valeur SQL `child`, jamais renommee), avec une
//   surcharge de demonstration ; aucune ecriture serveur (BR-1) ;
// - le mouvement reduit combine la preference locale « Reduire les
//   animations », `MediaQuery.disableAnimations` (Android, web) et
//   `AccessibilityFeatures.reduceMotion` (iOS). Il est pose UNE fois sous
//   `MaterialApp.builder` par [ReglageMouvement] : `Mouvement.duree`,
//   `AppMouvement.duree` et tout lecteur de `MediaQuery.disableAnimations` le
//   suivent sans toucher un seul ecran (UX_REVIEW_06, constat V1, MA12) ;
// - le facteur de texte n'est jamais plafonne (MA15) : il reste celui de
//   l'appareil, lu par `MediaQuery.textScalerOf`.

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `ProviderOrFamily` n'est pas exporte par l'entree principale de Riverpod 3.
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../domain/enums.dart';
import '../preferences/preferences_locales.dart';
import '../session/session_controleur.dart';
import '../session/session_state.dart';

/// Surcharge de demonstration de la presentation : `null` (defaut) suit le
/// profil de la session. Seule la demonstration la surcharge.
final Provider<InterfaceMode?> surchargePresentationProvider =
    Provider<InterfaceMode?>(
      (Ref _) => null,
      // Surchargeable dans un ProviderScope imbrique (demonstration).
      dependencies: const <ProviderOrFamily>[],
    );

/// L'etat d'accessibilite lu par les ecrans.
@immutable
class EtatAccessibilite {
  /// Cree l'etat.
  const EtatAccessibilite({
    required this.presentation,
    required this.animationsReduites,
  });

  /// La presentation de l'eleve (`InterfaceMode` existant).
  final InterfaceMode presentation;

  /// La preference locale « Reduire les animations ».
  final bool animationsReduites;

  /// Vrai quand le Mode Accessibilite est actif.
  bool get modeActif => presentation == InterfaceMode.enfant;

  @override
  bool operator ==(Object other) =>
      other is EtatAccessibilite &&
      other.presentation == presentation &&
      other.animationsReduites == animationsReduites;

  @override
  int get hashCode => Object.hash(presentation, animationsReduites);
}

/// Le fournisseur unique de l'etat d'accessibilite.
final Provider<EtatAccessibilite> accessibiliteProvider =
    Provider<EtatAccessibilite>((Ref ref) {
      final InterfaceMode presentation =
          ref.watch(surchargePresentationProvider) ??
          ref.watch(
            sessionProvider.select((SessionState s) => s.interfaceMode),
          );
      final bool animationsReduites = ref.watch(
        preferencesLocalesProvider.select(
          (PreferencesLocales p) => p.animationsReduites,
        ),
      );
      return EtatAccessibilite(
        presentation: presentation,
        animationsReduites: animationsReduites,
      );
    }, dependencies: <ProviderOrFamily>[surchargePresentationProvider]);

/// Vrai quand le Mode Accessibilite est actif.
final Provider<bool> modeAccessibiliteActifProvider = Provider<bool>(
  (Ref ref) => ref.watch(
    accessibiliteProvider.select((EtatAccessibilite e) => e.modeActif),
  ),
  dependencies: <ProviderOrFamily>[accessibiliteProvider],
);

/// La regle de combinaison, pure pour etre testee : il suffit d'une source.
bool mouvementReduitCombine({
  required bool systeme,
  required bool reduceMotion,
  required bool preference,
}) => systeme || reduceMotion || preference;

/// D'ou vient la demande de mouvement reduit (FLUIDITE-0, 03/12/2026) : la
/// page Accessibilite du Compte nomme la source, pour savoir si un appareil
/// sans transition le demande lui-meme.
enum SourceMouvement {
  /// `MediaQuery.disableAnimations` de la plateforme. Android : le moteur ne
  /// lit que l'echelle des transitions (`TRANSITION_ANIMATION_SCALE` a 0,
  /// que pose « Supprimer les animations ») ; l'echelle des animations
  /// (`ANIMATOR_DURATION_SCALE`) n'est pas transmise, donc pas detectee.
  /// Web : `prefers-reduced-motion` du navigateur (qui pose aussi
  /// `reduceMotion`).
  systeme,

  /// `AccessibilityFeatures.reduceMotion` seul : iOS (telephone et tablette),
  /// reglage Accessibilite > Mouvement du systeme. Les phrases disent « votre
  /// appareil » dans les trois langues ; en arabe, elles n'emploient pas
  /// « تقليل الحركة », deja libelle de l'interrupteur de l'application.
  reduceMotion,

  /// La preference locale « Reduire les animations » de l'application.
  preference,
}

/// Les sources de mouvement reduit actives, brutes, avant la combinaison
/// que [ReglageMouvement] pose dans le `MediaQuery`. Posees une fois par
/// [ReglageMouvement] ; absentes (galerie, test de composant), [de] lit le
/// `MediaQuery` comme seule source systeme.
class SourcesMouvement extends InheritedWidget {
  /// Pose les sources.
  const SourcesMouvement({
    required this.systeme,
    required this.reduceMotion,
    required this.preference,
    required super.child,
    super.key,
  });

  /// `MediaQuery.disableAnimations` de la plateforme, avant combinaison.
  final bool systeme;

  /// `AccessibilityFeatures.reduceMotion` de la plateforme.
  final bool reduceMotion;

  /// La preference locale « Reduire les animations ».
  final bool preference;

  /// Les sources actives, dans l'ordre : systeme, reduceMotion, preference.
  /// Sur le web, `prefers-reduced-motion` pose `disableAnimations` et
  /// `reduceMotion` ensemble : une seule source, le systeme.
  List<SourceMouvement> get actives => sourcesMouvementActives(
    systeme: systeme,
    reduceMotion: reduceMotion,
    preference: preference,
  );

  /// Les sources actives sous [context].
  static List<SourceMouvement> de(BuildContext context) {
    final SourcesMouvement? posees = context
        .dependOnInheritedWidgetOfExactType<SourcesMouvement>();
    if (posees != null) return posees.actives;
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false
        ? const <SourceMouvement>[SourceMouvement.systeme]
        : const <SourceMouvement>[];
  }

  @override
  bool updateShouldNotify(SourcesMouvement ancien) =>
      systeme != ancien.systeme ||
      reduceMotion != ancien.reduceMotion ||
      preference != ancien.preference;
}

/// La regle de lecture des sources, pure pour etre testee : le systeme
/// englobe `reduceMotion` quand les deux sont vrais (le web les pose
/// ensemble) ; la preference locale se dit toujours a part.
List<SourceMouvement> sourcesMouvementActives({
  required bool systeme,
  required bool reduceMotion,
  required bool preference,
}) => <SourceMouvement>[
  if (systeme) SourceMouvement.systeme,
  if (reduceMotion && !systeme) SourceMouvement.reduceMotion,
  if (preference) SourceMouvement.preference,
];

/// Pose le mouvement reduit combine dans le `MediaQuery`, une seule fois
/// pour toute l'application (sous `MaterialApp.builder`).
class ReglageMouvement extends ConsumerStatefulWidget {
  /// Cree le reglage autour de [child].
  const ReglageMouvement({required this.child, super.key});

  /// Le contenu.
  final Widget child;

  @override
  ConsumerState<ReglageMouvement> createState() => _ReglageMouvementState();
}

class _ReglageMouvementState extends ConsumerState<ReglageMouvement>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // `reduceMotion` (iOS) n'est pas dans `MediaQueryData` : on se reconstruit
  // quand les fonctions d'accessibilite du systeme changent.
  @override
  void didChangeAccessibilityFeatures() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final bool preference = ref.watch(
      accessibiliteProvider.select(
        (EtatAccessibilite e) => e.animationsReduites,
      ),
    );
    // « Reduire les effets » (garde-cap, 11/11/2026) : sans lumieres
    // (`HaloLumiere`, `LumiereAutour`, l'arbitre n'a rien a faire tourner).
    final bool effetsReduits = ref.watch(
      preferencesLocalesProvider.select(
        (PreferencesLocales p) => p.effetsReduits,
      ),
    );
    final MediaQueryData? donnees = MediaQuery.maybeOf(context);
    if (donnees == null) {
      return EffetsReduits(
        actifs: effetsReduits,
        child: SourcesMouvement(
          systeme: false,
          reduceMotion: false,
          preference: preference,
          child: widget.child,
        ),
      );
    }
    final bool reduceMotion =
        View.maybeOf(context)
            ?.platformDispatcher
            .accessibilityFeatures
            .reduceMotion ??
        false;
    final bool reduit = mouvementReduitCombine(
      systeme: donnees.disableAnimations,
      reduceMotion: reduceMotion,
      preference: preference,
    );
    return EffetsReduits(
      actifs: effetsReduits,
      child: SourcesMouvement(
        systeme: donnees.disableAnimations,
        reduceMotion: reduceMotion,
        preference: preference,
        child: MediaQuery(
          data: donnees.copyWith(disableAnimations: reduit),
          child: widget.child,
        ),
      ),
    );
  }
}

/// « Reduire les effets » (Compte > Accessibilite) : vrai, aucune lumiere ne
/// se pose (`HaloLumiere`, donc `LumiereAutour` et le cercle Compte) ;
/// l'arbitre des lumieres n'a alors rien a faire tourner. Pose une fois par
/// [ReglageMouvement] ; absent (galerie, test de composant) : faux.
class EffetsReduits extends InheritedWidget {
  /// Pose le reglage.
  const EffetsReduits({required this.actifs, required super.child, super.key});

  /// Les effets sont reduits.
  final bool actifs;

  /// Les effets sont-ils reduits sous [context] ?
  static bool de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EffetsReduits>()?.actifs ??
      false;

  @override
  bool updateShouldNotify(EffetsReduits ancien) => actifs != ancien.actifs;
}
