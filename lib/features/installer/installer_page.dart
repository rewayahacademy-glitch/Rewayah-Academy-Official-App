// H14-B (directeur, 18/12/2026 : « il faut ajouter un lien de téléchargement
// de l'app là où c'est visible surtout pour les candidats sans oublier les
// élèves/famille […] et pour ios je sais pas comment tu vas faire pour que le
// max ait l'app téléchargée ») : la page `/installer`.
//
// Il n'y a pas d'application de magasin (decision du 30/10) : « installer »
// veut dire ajouter Rewayah a l'ecran d'accueil. La page s'adapte a
// l'appareil, lu par `web/push_client.js` (`rewayahInstall`) :
//   - Chrome et Edge (Android, ordinateur) : « Installer l'application »
//     ouvre la demande du navigateur, au geste de la personne ;
//   - iPhone et iPad dans Safari : les quatre gestes du menu Partager, avec
//     les icones telles qu'on les voit ;
//   - iPhone et iPad ailleurs (Chrome, Gmail, WhatsApp...) : ouvrir la page
//     dans Safari, avec « Copier le lien de cette page » ;
//   - un autre navigateur : son menu (telephone), ou rien de necessaire
//     (ordinateur), avec le lien a ouvrir sur le telephone ;
//   - ouverte depuis l'ecran d'accueil : « vous etes dans l'application », et
//     l'etape suivante, les notifications.
//
// Ouverte sans connexion (`Routes.installer`, `deciderRedirection`) : sans
// session, elle ne lit rien du serveur. Regarder n'ecrit jamais : rien ne
// s'installe ni ne s'abonne sans le geste de la personne.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/push/port_push.dart';
import '../../core/push/reglages_push.dart';
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../accueil_famille/feuille_autre_appareil.dart' show adresseApplication;
import '../compte/carte_rubriques.dart';
import '../notifications/reglages_push.dart';

/// L'adresse complete de la page d'installation, d'apres la page ouverte
/// [base] (par defaut `Uri.base`) ; hors du web, l'adresse de production.
/// Pure, testee. Les courriels portent la meme :
/// `https://app.rewayahacademy.com/#/installer`.
String lienInstaller({Uri? base}) =>
    '${adresseApplication(base: base)}/#${Routes.installer}';

/// `/installer` : installer l'application sur l'ecran d'accueil.
class InstallerPage extends ConsumerWidget {
  /// Cree la page.
  const InstallerPage({super.key});

  /// Le bouton « Installer l'application ».
  static const Key cleInstaller = ValueKey<String>('installer-installer');

  /// Le bouton « Copier le lien de cette page ».
  static const Key cleCopier = ValueKey<String>('installer-copier');

  /// Le bouton « Recevoir les notifications sur cet appareil ».
  static const Key cleNotifications = ValueKey<String>(
    'installer-notifications',
  );

  /// Le bouton « Se connecter ».
  static const Key cleConnexion = ValueKey<String>('installer-connexion');

  /// Le lien « Aller à mon espace ».
  static const Key cleEspace = ValueKey<String>('installer-espace');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<EtatInstallation> lu = ref.watch(etatInstallationProvider);
    // Une lecture en echec ne bloque rien : le menu du navigateur reste le
    // chemin de tout appareil.
    final EtatInstallation? etat = lu.hasError
        ? EtatInstallation.autre
        : lu.value;
    final bool dansApplication =
        etat == EtatInstallation.ouverte || etat == EtatInstallation.sansObjet;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return PageShell(
      titre: t.installer.titre,
      onRetour: () => _retour(context),
      child: ColonneSousPage(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (etat != null && !dansApplication) ...<Widget>[
              Text(
                t.installer.intro,
                style: palette.inkMuted.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
              Ecart.vLg,
            ],
            switch (etat) {
              null => const Skeleton.liste(lignes: 3),
              EtatInstallation.ouverte || EtatInstallation.sansObjet =>
                const _DejaInstallee(phrase: _PhraseInstallee.ouverte),
              EtatInstallation.installee => const _DejaInstallee(
                phrase: _PhraseInstallee.installee,
              ),
              EtatInstallation.proposable => const _InstallationProposee(),
              EtatInstallation.iosSafari => const _EtapesSafari(),
              EtatInstallation.iosAutre => const _OuvrirDansSafari(),
              EtatInstallation.autre => _MenuDuNavigateur(
                mobile: ref.watch(installationProvider).mobile,
              ),
            },
          ],
        ),
      ),
    );
  }
}

/// Le retour : la page precedente si elle existe, sinon la racine, que la
/// garde envoie au bon endroit (connexion, attente, accueil).
void _retour(BuildContext context) {
  final GoRouter routeur = GoRouter.of(context);
  if (routeur.canPop()) {
    routeur.pop();
  } else {
    routeur.go(Routes.racine);
  }
}

/// Le seul bouton plein de la page (K-56). Son verbe suit l'appareil
/// (installer, copier le lien, se connecter, recevoir les notifications) :
/// une branche par etat, jamais deux a l'ecran, ce que
/// `verifierUnSeulBoutonPlein` prouve pour chaque etat
/// (`test/features/installer/installer_page_test.dart`).
class _BoutonPlein extends StatelessWidget {
  const _BoutonPlein({
    required this.libelle,
    required this.onPress,
    super.key,
    this.enCours = false,
  });

  final String libelle;
  final VoidCallback onPress;
  final bool enCours;

  @override
  Widget build(BuildContext context) =>
      ActionPrincipale(libelle: libelle, enCours: enCours, onPress: onPress);
}

TextStyle _corps(BuildContext context) =>
    Theme.of(context).textTheme.bodyMedium ?? const TextStyle();

TextStyle _attenue(BuildContext context) =>
    AppPalette.of(context).inkMuted
        .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle());

/// Chrome ou Edge : l'installation en un geste.
class _InstallationProposee extends ConsumerStatefulWidget {
  const _InstallationProposee();

  @override
  ConsumerState<_InstallationProposee> createState() =>
      _InstallationProposeeState();
}

class _InstallationProposeeState extends ConsumerState<_InstallationProposee> {
  bool _enCours = false;

  Future<void> _installer() async {
    if (_enCours) return;
    setState(() => _enCours = true);
    bool acceptee = false;
    try {
      acceptee = await ref.read(installationProvider).installer();
    } on Object {
      acceptee = false;
    }
    if (!mounted) return;
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    if (acceptee) {
      avis.reussite(t.installer.installee);
    } else {
      avis.echec(t.installer.refusee);
    }
    setState(() => _enCours = false);
    // L'etat change : installee, ou le menu du navigateur (l'annonce est
    // consommee par la demande).
    ref.invalidate(etatInstallationProvider);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Text(t.installer.proposable, style: _corps(context)),
      Ecart.vLg,
      _BoutonPlein(
        key: InstallerPage.cleInstaller,
        libelle: t.installer.installer,
        enCours: _enCours,
        onPress: () => unawaited(_installer()),
      ),
    ],
  );
}

/// iPhone et iPad dans Safari : les quatre gestes, avec leurs icones.
class _EtapesSafari extends StatelessWidget {
  const _EtapesSafari();

  @override
  Widget build(BuildContext context) {
    final ios = t.installer.ios;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(ios.phrase, style: _corps(context)),
        Ecart.vLg,
        GroupeReglages(
          lignes: <LigneRubrique>[
            LigneRubrique(
              icone: AppIcons.partagerSafari,
              libelle: ios.etape1,
              legende: ios.etape1Detail,
            ),
            LigneRubrique(
              icone: AppIcons.ecranAccueil,
              libelle: ios.etape2,
              legende: ios.etape2Detail,
            ),
            LigneRubrique(
              icone: AppIcons.succes,
              libelle: ios.etape3,
              legende: ios.etape3Detail,
            ),
            LigneRubrique(
              icone: AppIcons.appareil,
              libelle: ios.etape4,
              legende: ios.etape4Detail,
            ),
          ],
        ),
        Ecart.vLg,
        Text(ios.introuvable, style: _attenue(context)),
      ],
    );
  }
}

/// iPhone et iPad hors de Safari : ouvrir la page dans Safari.
class _OuvrirDansSafari extends ConsumerWidget {
  const _OuvrirDansSafari();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final autre = t.installer.iosAutre;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(autre.phrase, style: _corps(context)),
        Ecart.vLg,
        // Le geste d'abord : il tient dans le premier ecran du telephone, les
        // etapes expliquent la suite.
        _BoutonPlein(
          key: InstallerPage.cleCopier,
          libelle: autre.copier,
          onPress: () => unawaited(_copier(ref)),
        ),
        Ecart.vLg,
        GroupeReglages(
          lignes: <LigneRubrique>[
            LigneRubrique(
              icone: AppIcons.copier,
              libelle: autre.etape1,
              legende: autre.etape1Detail,
            ),
            LigneRubrique(
              icone: AppIcons.safari,
              libelle: autre.etape2,
              legende: autre.etape2Detail,
            ),
            LigneRubrique(
              icone: AppIcons.partagerSafari,
              libelle: autre.etape3,
              legende: autre.etape3Detail,
            ),
          ],
        ),
        Ecart.vLg,
        Text(autre.raccourci, style: _attenue(context)),
      ],
    );
  }

  Future<void> _copier(WidgetRef ref) async {
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    try {
      await Clipboard.setData(ClipboardData(text: lienInstaller()));
      avis.reussite(t.installer.iosAutre.copie);
    } on Object {
      avis.echec(t.installer.iosAutre.copieEchec(lien: lienInstaller()));
    }
  }
}

/// Un autre navigateur : son menu au telephone ; a l'ordinateur, rien n'est
/// necessaire, et le lien s'ouvre sur le telephone.
class _MenuDuNavigateur extends StatelessWidget {
  const _MenuDuNavigateur({required this.mobile});

  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final menu = t.installer.menu;
    if (!mobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(menu.ordinateur, style: _corps(context)),
          Ecart.vLg,
          Text(menu.telephone, style: _attenue(context)),
          Ecart.vSm,
          // Une adresse se lit de gauche a droite, meme en arabe.
          Directionality(
            textDirection: TextDirection.ltr,
            child: SelectableText(
              lienInstaller(),
              style: AppPalette.of(context).inkStrong.applyTo(
                Theme.of(context).textTheme.bodyLarge ?? _corps(context),
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        GroupeReglages(
          lignes: <LigneRubrique>[
            LigneRubrique(
              icone: AppIcons.menuNavigateur,
              libelle: menu.etape1,
              legende: menu.etape1Detail,
            ),
            LigneRubrique(
              icone: AppIcons.ecranAccueil,
              libelle: menu.etape2,
              legende: menu.etape2Detail,
            ),
            LigneRubrique(
              icone: AppIcons.appareil,
              libelle: menu.etape3,
              legende: menu.etape3Detail,
            ),
          ],
        ),
        Ecart.vLg,
        Text(menu.integre, style: _attenue(context)),
      ],
    );
  }
}

enum _PhraseInstallee { ouverte, installee }

/// L'application est installee : la suite, les notifications.
class _DejaInstallee extends ConsumerWidget {
  const _DejaInstallee({required this.phrase});

  final _PhraseInstallee phrase;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool connecte =
        ref.watch(sessionProvider.select((s) => s.profileId)) != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(switch (phrase) {
          _PhraseInstallee.ouverte => t.installer.ouverte,
          _PhraseInstallee.installee => t.installer.installee,
        }, style: Theme.of(context).textTheme.titleSmall),
        Ecart.vLg,
        if (connecte)
          const _EtapeNotifications()
        else ...<Widget>[
          Text(t.installer.notifications.connexion, style: _corps(context)),
          Ecart.vLg,
          _BoutonPlein(
            key: InstallerPage.cleConnexion,
            libelle: t.commun.etats.actions.seConnecter,
            onPress: () => GoRouter.of(context).go(Routes.connexion),
          ),
        ],
      ],
    );
  }
}

/// Une personne connectee, dans l'application installee : recevoir les
/// notifications sur ce telephone, au geste (la feuille des reglages fait le
/// meme geste, `gestesPushProvider`).
class _EtapeNotifications extends ConsumerWidget {
  const _EtapeNotifications();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // L'echo du geste, en haut de l'ecran ; la verite reste la phrase de
    // l'appareil, relue apres le geste.
    ref.listen<GestePush>(gestesPushProvider, (GestePush? avant, GestePush g) {
      final String? retour = g.retour;
      if (retour == null || g.essai == avant?.essai) return;
      final AvisEphemereControleur avis = ref.read(
        avisEphemereProvider.notifier,
      );
      if (g.nature == NatureAvis.reussite) {
        avis.reussite(retour);
      } else {
        avis.echec(retour);
      }
    });
    final AsyncValue<EtatReglagesPush> lu = ref.watch(reglagesPushProvider);
    final GestePush geste = ref.watch(gestesPushProvider);
    final EtatReglagesPush? e = lu.value;
    final Widget versEspace = LienFleche(
      key: InstallerPage.cleEspace,
      libelle: t.installer.notifications.versEspace,
      onPress: () => GoRouter.of(context).go(Routes.racine),
    );
    // Chargement : la phrase attend. Echec de lecture, compte sans push
    // (enfant, compte en attente) : rien a proposer ici, le Compte et la page
    // Notifications gardent leurs reglages.
    if (e == null) {
      return lu.isLoading && !lu.hasError
          ? const Skeleton.texte(lignes: 2)
          : versEspace;
    }
    if (!e.serveur.autorise) return versEspace;
    final String? cle = e.clePublique;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(phraseAppareil(e), style: _corps(context)),
        Ecart.vLg,
        if (!e.actif && cle != null) ...<Widget>[
          _BoutonPlein(
            key: InstallerPage.cleNotifications,
            libelle: t.push1.reglages.activer,
            enCours: geste.enCours,
            onPress: () =>
                unawaited(ref.read(gestesPushProvider.notifier).activer(cle)),
          ),
          Ecart.vLg,
        ],
        versEspace,
      ],
    );
  }
}

/// H14-C (pilote, 18/12/2026 : « une ligne discrète, jamais un bandeau de
/// couleur sur un côté, cachée en mode application ») : le lien « Installer
/// l'application sur ce téléphone », posé là où chacun revient le plus
/// souvent (dossier du candidat, accueil de la famille et de l'élève adulte,
/// journée de l'enseignant). Il mène à `/installer`, qui dit le pourquoi et
/// les gestes de cet appareil.
///
/// Rendu seulement sur un téléphone ou une tablette, quand l'application n'y
/// est pas encore installée ; rien sur ordinateur, rien dans l'application
/// ouverte depuis l'écran d'accueil, rien tant que l'appareil n'est pas lu
/// ou si sa lecture échoue (aucun lien qui mènerait à rien d'utile).
class LienInstallerApplication extends ConsumerWidget {
  /// Crée le lien. [ecartAvant] et [ecartApres] : l'espace autour, rendu
  /// seulement avec le lien.
  const LienInstallerApplication({this.ecartAvant, this.ecartApres, super.key});

  /// L'espace au-dessus du lien, s'il est rendu.
  final Widget? ecartAvant;

  /// L'espace au-dessous du lien, s'il est rendu.
  final Widget? ecartApres;

  /// La clé du lien.
  static const Key cle = ValueKey<String>('installer-lien');

  /// Vrai : le lien a sa place sur cet appareil, dans cet état.
  static bool aSaPlace(EtatInstallation? etat, {required bool mobile}) =>
      mobile &&
      switch (etat) {
        EtatInstallation.proposable ||
        EtatInstallation.iosSafari ||
        EtatInstallation.iosAutre ||
        EtatInstallation.autre => true,
        EtatInstallation.ouverte ||
        EtatInstallation.installee ||
        EtatInstallation.sansObjet ||
        null => false,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool mobile = ref.watch(installationProvider).mobile;
    if (!mobile) return const SizedBox.shrink();
    final EtatInstallation? etat = ref.watch(etatInstallationProvider).value;
    if (!aSaPlace(etat, mobile: mobile)) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ?ecartAvant,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: LienFleche(
            key: cle,
            icone: AppIcons.telecharger,
            // Une tablette (le cote court de l'ecran atteint le seuil de la
            // tablette, `AppGabarit`) n'est pas un telephone.
            libelle:
                MediaQuery.sizeOf(context).shortestSide >=
                    AppGabarit.seuilTablette
                ? t.installer.lienTablette
                : t.installer.lien,
            alignerEnDebut: true,
            onPress: () =>
                unawaited(GoRouter.of(context).push<void>(Routes.installer)),
          ),
        ),
        ?ecartApres,
      ],
    );
  }
}
