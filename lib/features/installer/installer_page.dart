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
//   - un autre navigateur au telephone : son menu ;
//   - un ordinateur (H14, pilote, 18/12 : « Sur ordinateur, /installer
//     montre un code QR du lien d'installation, au-dessus du lien en texte,
//     qui reste ») : la page sert d'abord le telephone, le QR code que
//     l'appareil photo ouvre (dans Safari sur iPhone) et le lien en texte ;
//     puis ce que l'ordinateur peut faire lui-meme ;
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
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/push/port_push.dart';
import '../../core/push/reglages_push.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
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

  /// Le QR code du lien, sur ordinateur.
  static const Key cleQr = ValueKey<String>('installer-qr');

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
    // Sur ordinateur, la page sert d'abord le telephone, quel que soit l'etat
    // de l'ordinateur (hors du web, rien).
    final bool versTelephone =
        !ref.watch(installationProvider).mobile &&
        etat != null &&
        etat != EtatInstallation.sansObjet;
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
            if (etat != null &&
                (versTelephone || !dansApplication)) ...<Widget>[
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
              final EtatInstallation e when versTelephone => _SurOrdinateur(
                etat: e,
              ),
              EtatInstallation.ouverte || EtatInstallation.sansObjet =>
                _DejaInstallee(phrase: t.installer.ouverte),
              EtatInstallation.installee => _DejaInstallee(
                phrase: t.installer.installee,
              ),
              EtatInstallation.proposable => const _InstallationProposee(),
              EtatInstallation.iosSafari => const _EtapesSafari(),
              EtatInstallation.iosAutre => const _OuvrirDansSafari(),
              EtatInstallation.autre => const _MenuDuNavigateur(),
            },
          ],
        ),
      ),
    );
  }
}

/// Le retour : la page precedente si elle existe, sinon la racine, que la
/// garde envoie au bon endroit (connexion, attente, accueil).
///
/// H19-G : le retour commun (la page fermee ne se rouvre pas).
void _retour(BuildContext context) =>
    retourBureau(context, repli: Routes.racine);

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

/// Chrome ou Edge : l'installation en un geste. Sur ordinateur
/// ([surOrdinateur]), la phrase et le bouton disent « cet ordinateur », pour
/// ne pas le confondre avec le telephone, servi au-dessus.
class _InstallationProposee extends ConsumerStatefulWidget {
  const _InstallationProposee({this.surOrdinateur = false});

  final bool surOrdinateur;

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
      avis.reussite(
        widget.surOrdinateur
            ? t.installer.installeeOrdinateur
            : t.installer.installee,
      );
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
      Text(
        widget.surOrdinateur
            ? t.installer.proposableOrdinateur
            : t.installer.proposable,
        style: _corps(context),
      ),
      Ecart.vLg,
      _BoutonPlein(
        key: InstallerPage.cleInstaller,
        libelle: widget.surOrdinateur
            ? t.installer.installerOrdinateur
            : t.installer.installer,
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

/// Un autre navigateur, au telephone ou sur la tablette : son menu.
class _MenuDuNavigateur extends StatelessWidget {
  const _MenuDuNavigateur();

  @override
  Widget build(BuildContext context) {
    final menu = t.installer.menu;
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

/// Sur ordinateur : le telephone d'abord (le QR code et le lien en texte),
/// puis ce que l'ordinateur peut faire lui-meme, selon son etat.
class _SurOrdinateur extends StatelessWidget {
  const _SurOrdinateur({required this.etat});

  final EtatInstallation etat;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      const _VersLeTelephone(),
      Ecart.vXl,
      switch (etat) {
        // Le seul bouton plein, en bas (K-56) : l'installation sur cet
        // ordinateur, au geste.
        EtatInstallation.proposable => const _InstallationProposee(
          surOrdinateur: true,
        ),
        EtatInstallation.ouverte => _DejaInstallee(
          phrase: t.installer.ouverteOrdinateur,
        ),
        EtatInstallation.installee => _DejaInstallee(
          phrase: t.installer.installeeOrdinateur,
        ),
        EtatInstallation.iosSafari ||
        EtatInstallation.iosAutre ||
        EtatInstallation.autre ||
        EtatInstallation.sansObjet => Text(
          t.installer.menu.ordinateur,
          style: _attenue(context),
        ),
      },
    ],
  );
}

/// Le telephone, depuis l'ordinateur : viser le QR code avec l'appareil photo
/// (sur iPhone, il ouvre le lien dans Safari, le seul navigateur qui ajoute
/// l'application a l'ecran d'accueil), ou ouvrir le lien en texte, qui reste.
class _VersLeTelephone extends StatelessWidget {
  const _VersLeTelephone();

  @override
  Widget build(BuildContext context) {
    final String lien = lienInstaller();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(t.installer.qr.phrase, style: _corps(context)),
        Ecart.vLg,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _QrInstallation(key: InstallerPage.cleQr, lien: lien),
        ),
        Ecart.vLg,
        Text(t.installer.menu.telephone, style: _attenue(context)),
        Ecart.vSm,
        // Une adresse se lit de gauche a droite, meme en arabe ; elle reste
        // posee au bord de debut de la page (a droite en arabe), sous le code.
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SelectableText(
              lien,
              style: AppPalette.of(context).inkStrong.applyTo(
                Theme.of(context).textTheme.bodyLarge ?? _corps(context),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Le QR code du lien d'installation, sur le modele du QR d'appairage
/// (`EmetteurQr`) : noir sur blanc dans les deux themes (`contenuQr`, un QR
/// inverse se lit mal), marge de silence de quatre modules, filet du theme.
/// Le lien n'est pas un secret : il reste ecrit et selectionnable dessous.
class _QrInstallation extends StatelessWidget {
  const _QrInstallation({required this.lien, super.key});

  final String lien;

  /// Le cote du carre blanc, marge comprise : le minimum du QR d'appairage,
  /// lisible a bout de bras devant un ecran d'ordinateur.
  static const double _cote = 200;

  /// La marge de silence recommandee : quatre modules de chaque cote.
  static const int _modulesSilence = 4;

  @override
  Widget build(BuildContext context) {
    final QrValidationResult lu = QrValidator.validate(
      data: lien,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
    );
    final QrCode? code = lu.qrCode;
    // Une adresse trop longue pour un QR : le lien en texte suffit.
    if (!lu.isValid || code == null) return const SizedBox.shrink();
    final AppPalette palette = AppPalette.of(context);
    final AppColorPair couleurs = palette.contenuQr;
    // La marge suit la taille du code (sa version depend de l'adresse).
    final double marge =
        _cote * _modulesSilence / (code.moduleCount + 2 * _modulesSilence);
    return Semantics(
      image: true,
      label: t.installer.qr.libelle,
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: _cote,
          child: DecoratedBox(
            decoration: couleurs.decoration(
              borderRadius: AppRadius.arrondiSm,
              side: palette.borderHairline.asBorderSide(),
            ),
            child: Padding(
              padding: EdgeInsets.all(marge),
              child: QrImageView.withQr(
                qr: code,
                padding: EdgeInsets.zero,
                size: _cote - 2 * marge,
                backgroundColor: couleurs.background,
                eyeStyle: QrEyeStyle(
                  eyeShape: QrEyeShape.square,
                  color: couleurs.onBackground,
                ),
                dataModuleStyle: QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: couleurs.onBackground,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// L'application est installee : la suite, les notifications.
class _DejaInstallee extends ConsumerWidget {
  const _DejaInstallee({required this.phrase});

  /// Ce qui est vrai de cet appareil (installee, ou ouverte depuis son
  /// icone ; « ce telephone » ou « cet ordinateur »).
  final String phrase;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool connecte =
        ref.watch(sessionProvider.select((s) => s.profileId)) != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(phrase, style: Theme.of(context).textTheme.titleSmall),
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
/// Rendu sur un téléphone ou une tablette, quand l'application n'y est pas
/// encore installée ; rien dans l'application ouverte depuis l'écran
/// d'accueil, rien tant que l'appareil n'est pas lu ou si sa lecture échoue
/// (aucun lien qui mènerait à rien d'utile).
///
/// Sur ordinateur, rien, sauf [aussiSurOrdinateur] (H14, pilote, 18/12 :
/// « sur l'accueil du candidat seulement, garde une ligne discrète
/// « Installer l'application sur votre téléphone » qui ouvre /installer » ;
/// « pour la famille, l'élève et l'enseignant, sur ordinateur, ne mets rien de
/// plus ») : la ligne dit « votre téléphone », et `/installer` montre sur
/// ordinateur le QR code du lien.
class LienInstallerApplication extends ConsumerWidget {
  /// Crée le lien. [ecartAvant] et [ecartApres] : l'espace autour, rendu
  /// seulement avec le lien.
  const LienInstallerApplication({
    this.ecartAvant,
    this.ecartApres,
    this.aussiSurOrdinateur = false,
    super.key,
  });

  /// Vrai : la ligne est aussi rendue sur ordinateur (le dossier du candidat
  /// seulement).
  final bool aussiSurOrdinateur;

  /// L'espace au-dessus du lien, s'il est rendu.
  final Widget? ecartAvant;

  /// L'espace au-dessous du lien, s'il est rendu.
  final Widget? ecartApres;

  /// La clé du lien.
  static const Key cle = ValueKey<String>('installer-lien');

  /// Vrai : le lien a sa place sur cet appareil, dans cet état. Sur
  /// ordinateur, seulement [aussiSurOrdinateur], une fois l'appareil lu
  /// (`/installer` y sert le téléphone dans tous les états).
  static bool aSaPlace(
    EtatInstallation? etat, {
    required bool mobile,
    bool aussiSurOrdinateur = false,
  }) => !mobile
      ? aussiSurOrdinateur && etat != null && etat != EtatInstallation.sansObjet
      : switch (etat) {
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
    if (!mobile && !aussiSurOrdinateur) return const SizedBox.shrink();
    final EtatInstallation? etat = ref.watch(etatInstallationProvider).value;
    if (!aSaPlace(
      etat,
      mobile: mobile,
      aussiSurOrdinateur: aussiSurOrdinateur,
    )) {
      return const SizedBox.shrink();
    }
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
            libelle: !mobile
                ? t.installer.lienOrdinateur
                : MediaQuery.sizeOf(context).shortestSide >=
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
