import 'package:flutter/material.dart';

import '../i18n/isolat_bidi.dart';
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../theme/app_elevation.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'action_principale.dart';
import 'bouton_icone.dart';

/// Le retour local d'une action : court, pose pres de ce qui a change.
///
/// **Jamais une boite de dialogue de succes** : une boite demande un geste pour
/// dire qu'un geste a reussi (`docs/archive/2026-09-pre-remise-a-plat/design/02-regles-ux.md` section 7). Et
/// jamais au centre de l'ecran : il se pose sous la zone qui vient de changer,
/// et il n'empeche jamais de continuer.
///
/// Le motif de mouvement est celui de `04-systeme-mouvement.md` section 3 :
/// apparition en 200 ms avec une translation de 12 vers le haut. **Il ne
/// disparait jamais tout seul** (directeur, 13/12/2026 : « une notice
/// importante glissee clandestinement » ; WCAG 2.2 critere 2.2.1 et 4.1.3) :
/// il reste jusqu'a ce que la personne le ferme, ou jusqu'au message suivant,
/// et il est amene dans la partie visible de l'ecran a son apparition. Sous
/// reduction du mouvement, la translation vaut zero et il ne reste que le
/// fondu.
///
/// L'annulation est **preferee a une confirmation** pour tout ce qui est
/// reversible : confirmer coute un geste a chaque fois, annuler n'en coute un
/// que lorsqu'on s'est trompe (`02-regles-ux.md` section 5).
class LocalFeedback extends StatefulWidget {
  /// Cree un retour local.
  const LocalFeedback({
    required this.message,
    super.key,
    this.libelleAnnuler,
    this.onAnnuler,
    this.persistant = false,
  });

  /// Le message. `null` n'affiche rien.
  ///
  /// Changer ce message rejoue l'apparition : c'est ainsi qu'un ecran signale
  /// deux creneaux poses coup sur coup sans avoir a piloter d'animation.
  final String? message;

  /// Le libelle du bouton d'annulation.
  final String? libelleAnnuler;

  /// L'annulation. Sans elle, aucun bouton n'est rendu.
  final VoidCallback? onAnnuler;

  /// Conserve pour compatibilite : sans effet, tout retour reste desormais
  /// affiche jusqu'a sa fermeture (13/12/2026).
  final bool persistant;

  @override
  State<LocalFeedback> createState() => _LocalFeedbackState();
}

class _LocalFeedbackState extends State<LocalFeedback> {
  // Une cle par message : l'ancien bandeau sort encore pendant que le nouveau
  // entre, deux cles identiques seraient refusees.
  GlobalKey _cleBandeau = GlobalKey();
  String? _affiche;

  @override
  void initState() {
    super.initState();
    _prendre(widget.message);
  }

  @override
  void didUpdateWidget(LocalFeedback ancien) {
    super.didUpdateWidget(ancien);
    if (widget.message != ancien.message) {
      _prendre(widget.message);
    }
  }

  void _prendre(String? message) {
    _affiche = message;
    _cleBandeau = GlobalKey();
    if (message == null) {
      return;
    }
    final GlobalKey cle = _cleBandeau;
    // Amene le retour dans la vue, sans prendre le focus clavier.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? contexte = cle.currentContext;
      if (!mounted || contexte == null || !contexte.mounted) {
        return;
      }
      Scrollable.ensureVisible(
        contexte,
        alignment: 0,
        duration: AppMouvement.duree(contexte, AppMouvement.apparition),
        curve: AppMouvement.entree,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final String? message = _affiche;

    return AnimatedSwitcher(
      // Les durees ne passent pas par `AppMouvement.duree` : sous reduction du
      // mouvement, le retour local est « inchange, sans translation »
      // (`04-systeme-mouvement.md` section 5). C'est la seule ligne du tableau
      // qui garde ses durees pleines ; seule la translation ci-dessous tombe a
      // zero.
      duration: AppMouvement.apparition,
      reverseDuration: AppMouvement.micro,
      switchInCurve: AppMouvement.entree,
      switchOutCurve: AppMouvement.sortie,
      transitionBuilder: (Widget enfant, Animation<double> avancement) {
        final double translation = AppMouvement.translation(
          context,
          AppMouvement.translationRetourLocal,
        );
        // Le decalage est en pixels et non en fraction de hauteur : c'est ce
        // que dit le motif, et un bandeau de deux lignes ne doit pas entrer de
        // deux fois plus loin qu'un bandeau d'une ligne. D'ou l'AnimatedBuilder
        // plutot qu'un SlideTransition.
        return FadeTransition(
          opacity: avancement,
          child: AnimatedBuilder(
            animation: avancement,
            builder: (BuildContext _, Widget? corps) => Transform.translate(
              offset: Offset(0, (1 - avancement.value) * translation),
              child: corps,
            ),
            child: enfant,
          ),
        );
      },
      child: message == null
          ? const SizedBox.shrink()
          : _Bandeau(
              cle: _cleBandeau,
              // La cle porte le message : sans elle, deux retours successifs
              // seraient vus comme le meme widget et l'apparition ne
              // rejouerait pas.
              key: ValueKey<String>(message),
              message: message,
              onFermer: () => setState(() => _affiche = null),
              libelleAnnuler: widget.libelleAnnuler,
              onAnnuler: widget.onAnnuler,
            ),
    );
  }
}

class _Bandeau extends StatelessWidget {
  const _Bandeau({
    required this.message,
    required this.libelleAnnuler,
    required this.onAnnuler,
    required this.onFermer,
    required this.cle,
    super.key,
  });

  final GlobalKey cle;
  final VoidCallback onFermer;
  final String message;
  final String? libelleAnnuler;
  final VoidCallback? onAnnuler;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);

    return Semantics(
      key: cle,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        decoration: AppElevation.avecFilet(
          // Registre doux : un retour local informe, il n'agit pas. L'aplat
          // sature reste reserve a l'action principale.
          surface: palette.washAccent,
          filet: palette.borderHairline,
          ombre: palette.ombre,
          arrondi: AppRadius.arrondiSm,
          // Il flotte au dessus du contenu : niveau 2.
          ombres: AppElevation.niveau2(palette.ombre),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              // DUREE-INSECABLE-4 : le message du rappel discret (« Deja
              // appele. A nouveau dans 30 s ») garde son point a sa place
              // dans une interface de droite a gauche : isolat partage
              // FSI ... PDI ([isolerDansInterface]).
              child: Text(
                isolerDansInterface(message, Directionality.of(context)),
                style: palette.washAccent.applyTo(
                  Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
                ),
              ),
            ),
            if (libelleAnnuler != null && onAnnuler != null) ...<Widget>[
              Ecart.hMd,
              ActionPrincipale(
                libelle: libelleAnnuler!,
                onPress: onAnnuler,
                niveau: NiveauAction.tertiaire,
                pleineLargeur: false,
              ),
            ],
            Ecart.hSm,
            BoutonIcone(
              icone: AppIcons.fermer,
              libelle: t.commun.fermerLeMessage,
              onPress: onFermer,
              forme: FormeBoutonIcone.nue,
            ),
          ],
        ),
      ),
    );
  }
}
