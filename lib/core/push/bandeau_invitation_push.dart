import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../router/routes.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_elevation.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../widgets/action_principale.dart';
import '../widgets/lien_fleche.dart';
import 'invitation_push.dart';
import 'port_push.dart';

/// Vrai tant que « La salle est ouverte » est a l'ecran : la demande des
/// notifications attend son tour.
final ValueNotifier<bool> avisSalleAffiche = ValueNotifier<bool>(false);

/// La fenetre de la demande des notifications : une phrase qui dit pourquoi
/// maintenant, puis le geste qui convient a l'appareil (« Activer », «
/// Installer l'application », « Compris ») et « Plus tard ». Rien tant qu'il
/// n'y a rien a demander, ni sur la salle, ni sur la page d'installation (qui
/// fait deja ce chemin).
class BandeauInvitationPush extends ConsumerWidget {
  /// Cree la fenetre. [routeur] : la page ouverte (la fenetre se tait sur la
  /// salle et sur /installer) et le chemin de l'installation ; nul dans les
  /// tests qui montent la fenetre seule.
  const BandeauInvitationPush({this.routeur, super.key});

  /// Le routeur de l'application.
  final GoRouter? routeur;

  /// La cle du bouton plein (« Activer », « Installer l'application »,
  /// « Compris »), pour les tests.
  static const ValueKey<String> cleActiver = ValueKey<String>(
    'invitation-push-activer',
  );

  /// La cle du lien « Plus tard », pour les tests.
  static const ValueKey<String> clePlusTard = ValueKey<String>(
    'invitation-push-plus-tard',
  );

  /// La page ouverte se passe de la fenetre : la salle (on ne coupe pas une
  /// seance) et la page d'installation (elle montre deja le chemin).
  static bool pageSansInvitation(GoRouter routeur) {
    final RouteMatchList pile = routeur.routerDelegate.currentConfiguration;
    final String dessus = Uri.parse(
      pile.lastOrNull?.matchedLocation ?? pile.uri.path,
    ).path;
    return <String>[
      dessus,
      pile.uri.path,
    ].any((String c) => c.startsWith(Routes.salle) || c == Routes.installer);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(veilleInvitationPushProvider);
    final EtatInvitationPush etat = ref.watch(invitationPushProvider);
    if (!etat.visible) return const SizedBox.shrink();
    final GoRouter? r = routeur;
    if (r == null) return _Fenetre(etat: etat, routeur: null);
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        r.routerDelegate,
        avisSalleAffiche,
      ]),
      builder: (BuildContext _, Widget? _) =>
          avisSalleAffiche.value || pageSansInvitation(r)
          ? const SizedBox.shrink()
          : _Fenetre(etat: etat, routeur: r),
    );
  }
}

class _Fenetre extends ConsumerWidget {
  const _Fenetre({required this.etat, required this.routeur});

  final EtatInvitationPush etat;
  final GoRouter? routeur;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final InvitationPush invitation = ref.read(invitationPushProvider.notifier);
    final AppPalette palette = AppPalette.of(context);
    final i = t.push1.invitation;
    final (
      String titre,
      String phrase,
      String bouton,
      VoidCallback geste,
    ) = switch (etat.forme) {
      FormeInvitationPush.activer => (
        i.titre,
        _phraseMoment(etat.moment),
        i.activer,
        () => unawaited(invitation.activer()),
      ),
      FormeInvitationPush.installer => (
        i.titre,
        i.installer.phrase,
        i.installer.bouton,
        () {
          // Le chemin est montre : la question de ces moments ne revient
          // pas sous cette forme ; l'application installee pose la sienne.
          invitation.plusTard();
          final GoRouter? r = routeur;
          if (r != null) unawaited(r.push<void>(Routes.installer));
        },
      ),
      FormeInvitationPush.bloquee => (
        i.bloquee.titre,
        etat.ios ? i.bloquee.phraseIos : i.bloquee.phrase,
        i.bloquee.compris,
        invitation.plusTard,
      ),
    };
    // PE-D8 : une carte flottante posee par-dessus l'ecran (`CoucheAvis` de
    // `RewayahApp`), aux couleurs de l'application, plus un bandeau jaune qui
    // pousse la page. Elle se ferme par son geste ou par « Plus tard ».
    final AppColorPair paire = palette.surfaceRaised;
    final TextTheme textes = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: AppElevation.avecFilet(
          surface: paire,
          filet: palette.borderHairline,
          ombre: palette.ombre,
          arrondi: AppRadius.arrondiMd,
          ombres: AppElevation.niveau2(palette.ombre),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  IconTheme(
                    data: IconThemeData(
                      color: paire.onBackground,
                      size: AppSpacing.xl,
                    ),
                    child: Icon(AppIcons.notifications.repos),
                  ),
                  Ecart.hSm,
                  Expanded(
                    child: Text(
                      titre,
                      style: paire.applyTo(
                        textes.titleSmall ?? const TextStyle(),
                      ),
                    ),
                  ),
                ],
              ),
              Ecart.vXs,
              Text(
                phrase,
                style: paire.applyTo(textes.bodySmall ?? const TextStyle()),
              ),
              Ecart.vMd,
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  children: <Widget>[
                    // « Compris » ferme deja : pas de « Plus tard » a cote.
                    if (etat.forme != FormeInvitationPush.bloquee)
                      LienFleche(
                        key: BandeauInvitationPush.clePlusTard,
                        libelle: i.plusTard,
                        fleche: false,
                        encre: paire.applyTo,
                        onPress: invitation.plusTard,
                      ),
                    ActionPrincipale(
                      key: BandeauInvitationPush.cleActiver,
                      libelle: bouton,
                      pleineLargeur: false,
                      compacte: true,
                      enCours: etat.enCours,
                      onPress: geste,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Pourquoi maintenant : la phrase du moment.
  static String _phraseMoment(MomentPush moment) {
    final i = t.push1.invitation;
    return switch (moment) {
      MomentPush.premiereConnexion => i.phrase,
      MomentPush.equipe => i.moments.equipe,
      MomentPush.premiereClasse => i.moments.premiereClasse,
      MomentPush.classeEnfant => i.moments.classeEnfant,
      MomentPush.classe => i.moments.classe,
      MomentPush.candidature => i.moments.candidature,
    };
  }
}
