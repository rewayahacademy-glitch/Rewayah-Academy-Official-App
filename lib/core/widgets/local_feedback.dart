import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../fraicheur/avis_ephemere.dart';
import '../fraicheur/avis_flottant.dart';
import '../i18n/isolat_bidi.dart';
import '../theme/app_elevation.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'action_principale.dart';

export '../fraicheur/avis_ephemere.dart' show NatureAvis;

/// Le retour local d'une action : court, pose pres de ce qui a change.
///
/// **Jamais une boite de dialogue de succes** : une boite demande un geste pour
/// dire qu'un geste a reussi (`docs/archive/2026-09-pre-remise-a-plat/design/02-regles-ux.md` section 7). Et
/// jamais au centre de l'ecran : il se pose sous la zone qui vient de changer,
/// et il n'empeche jamais de continuer.
///
/// Le motif de mouvement est celui de `04-systeme-mouvement.md` section 3 :
/// apparition en 200 ms avec une translation de 12 vers le haut, maintien de
/// 3 secondes, disparition en 160 ms. Sous reduction du mouvement, la
/// translation vaut zero et il ne reste que le fondu.
///
/// L'annulation est **preferee a une confirmation** pour tout ce qui est
/// reversible : confirmer coute un geste a chaque fois, annuler n'en coute un
/// que lorsqu'on s'est trompe (`02-regles-ux.md` section 5).
///
/// LOT 4 (CONTRAT-COMPORTEMENT-2026-12-13 §2, refonte de la PR #942) : il
/// cesse d'etre un canal a part. Sous la couche des avis (`PorteeAvis`, posee
/// par `CoucheAvis` dans l'application), son message part en avis en haut de
/// l'ecran, toujours dans la vue, selon sa [nature], **obligatoire** (le
/// compilateur force chaque ecran a la dire : un echec n'est jamais montre
/// avec la coche d'une reussite) : reussite six secondes, « Annuler » compris ;
/// echec jusqu'a sa fermeture ; information neutre. Rien n'est pose dans le
/// contenu. Sans la couche (tests isoles, galerie), le retour reste pose a sa
/// place, comme avant.
/// Un retour et sa nature, pour un ecran dont un meme geste peut reussir ou
/// echouer : la nature voyage avec la phrase, jamais devinee d'apres elle.
typedef RetourAvis = ({String message, NatureAvis nature});

class LocalFeedback extends StatefulWidget {
  /// Cree le retour d'un [RetourAvis] (`null` : rien).
  LocalFeedback.de(
    RetourAvis? retour, {
    Key? key,
    String? libelleAnnuler,
    VoidCallback? onAnnuler,
    bool persistant = false,
    bool surPlace = false,
  }) : this(
         key: key,
         message: retour?.message,
         nature: retour?.nature ?? NatureAvis.information,
         libelleAnnuler: libelleAnnuler,
         onAnnuler: onAnnuler,
         persistant: persistant,
         surPlace: surPlace,
       );

  /// Cree un retour local.
  const LocalFeedback({
    required this.message,
    required this.nature,
    super.key,
    this.libelleAnnuler,
    this.onAnnuler,
    this.persistant = false,
    this.surPlace = false,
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

  /// Vrai pour que le retour reste tant que le message ne change pas.
  ///
  /// Un seul cas dans le produit : le rapport mis en file hors ligne, qui
  /// reste affiche tant que la file n'est pas videe
  /// (`02-regles-ux.md` section 7).
  final bool persistant;

  /// Ce que dit le message, sans valeur par defaut : [NatureAvis.reussite]
  /// (coche, six secondes), [NatureAvis.echec] (icone d'echec, reste jusqu'a
  /// sa fermeture), [NatureAvis.information] (neutre, sans coche).
  final NatureAvis nature;

  /// Vrai pour garder le retour a sa place, meme sous la couche des avis : la
  /// salle de cours garde ses regles propres, rien n'y monte dans l'avis
  /// general (CONTRAT-COMPORTEMENT §2).
  final bool surPlace;

  @override
  State<LocalFeedback> createState() => _LocalFeedbackState();
}

class _LocalFeedbackState extends State<LocalFeedback> {
  Timer? _minuteur;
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

  @override
  void dispose() {
    _minuteur?.cancel();
    // Un avis qui reste (echec, persistant) part avec l'ecran qui l'a pose ;
    // une reussite garde ses six secondes.
    if (_reste) _retirer(_envoye);
    super.dispose();
  }

  /// Le message envoye a l'avis en haut, pour le retirer quand l'ecran le
  /// retire (un message persistant qui repasse a `null`, ou le retour qui
  /// quitte l'ecran).
  String? _envoye;
  ProviderContainer? _conteneur;

  /// Le dernier retour qui a pose un avis : seul lui peut le retirer (un
  /// retour recree avec le meme message ne doit pas effacer son successeur).
  static Object? _dernierEmetteur;

  bool get _versAvis => !widget.surPlace && PorteeAvis.presente(context);

  bool get _reste => widget.persistant || widget.nature == NatureAvis.echec;

  void _retirer(String? message) {
    final ProviderContainer? conteneur = _conteneur;
    if (message == null || conteneur == null) return;
    final Object moi = this;
    // Apres l'image : jamais pendant une construction ou un demontage.
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!identical(_dernierEmetteur, moi)) return;
      try {
        if (conteneur.read(avisEphemereProvider) == message) {
          conteneur.read(avisEphemereProvider.notifier).effacer();
        }
      } on Object {
        // Le conteneur est deja libere : plus rien a retirer.
      }
    });
  }

  void _prendre(String? message) {
    _minuteur?.cancel();
    final String? precedent = _envoye;
    _affiche = message;
    if (message == null) {
      _envoye = null;
      _retirer(precedent);
      return;
    }
    // Le message part dans l'avis en haut, apres l'image en cours (jamais
    // pendant une construction).
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted || _affiche != message || !_versAvis) return;
      final AvisEphemereControleur? avis = _avis();
      if (avis == null) return;
      _envoye = message;
      _dernierEmetteur = this;
      switch (widget.nature) {
        case NatureAvis.echec:
          avis.echec(message);
        case NatureAvis.information:
          avis.dire(message, persistant: widget.persistant);
        case NatureAvis.reussite:
          avis.reussite(
            message,
            libelleAnnuler: widget.libelleAnnuler,
            onAnnuler: widget.onAnnuler,
            persistant: widget.persistant,
          );
      }
    });
    if (_reste) {
      return;
    }
    _minuteur = Timer(AppMouvement.retourLocalMaintien, () {
      if (mounted) {
        setState(() => _affiche = null);
      }
    });
  }

  AvisEphemereControleur? _avis() {
    try {
      return (_conteneur = ProviderScope.containerOf(
        context,
        listen: false,
      )).read(avisEphemereProvider.notifier);
    } on Object {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Sous la couche des avis, rien dans le contenu (sauf la salle).
    final String? message = _versAvis ? null : _affiche;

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
              // La cle porte le message : sans elle, deux retours successifs
              // seraient vus comme le meme widget et l'apparition ne
              // rejouerait pas.
              key: ValueKey<String>(message),
              message: message,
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
    super.key,
  });

  final String message;
  final String? libelleAnnuler;
  final VoidCallback? onAnnuler;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);

    return Semantics(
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
          ],
        ),
      ),
    );
  }
}
