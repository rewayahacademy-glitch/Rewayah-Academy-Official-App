// PROFILS P4 : les lignes du Compte partage, posees dans `PageCompte`. Chaque
// ligne se lit sur une capacite servie, jamais sur un role, et **une ligne qui
// ne marche pas n'est pas fournie** : aucune ligne grisee, aucune valeur « Non
// disponible ».

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/mode_accessibilite.dart';
import '../../core/capacites/port_identite_titulaire.dart';
import '../../core/capacites/port_support.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/marque/contact_academie.dart';
import '../../core/preferences/preferences_locales.dart';
import '../../core/push/port_push.dart';
import '../../core/push/reglages_push.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../notifications/reglages_push.dart';
import 'donnees_compte.dart' show valeurConnexion;

/// Le serveur autorise-t-il les notifications sur cet appareil pour ce compte ?
/// Une capacite absente ou une lecture qui echoue vaut « non » : la ligne n'est
/// pas fournie. Sans nouvelle tentative automatique, comme la lecture du prenom
/// du Compte.
final FutureProvider<bool> notificationsAutoriseesProvider =
    FutureProvider.autoDispose<bool>((Ref ref) async {
      if (!VersionMagasin.notificationsAppareil) return false;
      try {
        return (await ref.watch(reglagesPushProvider.future)).serveur.autorise;
      } on Object {
        return false;
      }
    }, retry: (int _, Object _) => null);

/// Le canal d'aide publie par l'academie, ou `null` (aucun canal, capacite
/// absente, lecture en echec). Sans nouvelle tentative automatique.
final FutureProvider<CanalSupport?> canalAideCompteProvider =
    FutureProvider.autoDispose<CanalSupport?>((Ref ref) async {
      try {
        return await ref.watch(portSupportProvider).canal();
      } on Object {
        return null;
      }
    }, retry: (int _, Object _) => null);

/// La langue de l'interface en ce moment : celle qui
/// s'affiche, meme quand la preference suit l'appareil (« Systeme »).
PreferenceLangue langueEffective(BuildContext context) =>
    switch (TranslationProvider.of(context).locale) {
      AppLocale.ar => PreferenceLangue.arabe,
      AppLocale.en => PreferenceLangue.anglais,
      AppLocale.fr => PreferenceLangue.francais,
      AppLocale.es => PreferenceLangue.espagnol,
      AppLocale.pt => PreferenceLangue.portugais,
    };

/// Le nom d'une langue du compte, ecrit dans cette langue.
String nomLangueCompte(PreferenceLangue langue) => switch (langue) {
  PreferenceLangue.arabe => t.commun.langue.arabe,
  PreferenceLangue.anglais => t.commun.langue.anglais,
  PreferenceLangue.espagnol => t.commun.langue.espagnol,
  PreferenceLangue.portugais => t.commun.langue.portugais,
  _ => t.commun.langue.francais,
};

/// « Langue » : la langue du compte, pour l'interface ET les e-mails. Ouvre le
/// choix entre les langues de l'application ([languesDuCompte]).
LigneRubrique ligneLangueCompte(BuildContext context) => LigneRubrique(
  icone: AppIcons.langue,
  libelle: t.compte.langue,
  legende: t.compte.page.langue.legende,
  valeur: nomLangueCompte(langueEffective(context)),
  onPress: () => unawaited(ouvrirLangueCompte(context)),
);

/// Ouvre le choix de la langue du compte.
Future<void> ouvrirLangueCompte(BuildContext context) =>
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.compte.langue,
      constructeur: (BuildContext _) => const FeuilleLangueCompte(),
    );

/// L'interface change tout de suite ; la langue des e-mails part au serveur. Un
/// refus du serveur est dit ici.
class FeuilleLangueCompte extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleLangueCompte({super.key});

  /// La cle du choix de la langue.
  static const Key choixKey = ValueKey<String>('langue-compte-choix');

  /// La cle du message de refus.
  static const Key refusKey = ValueKey<String>('langue-compte-refus');

  @override
  ConsumerState<FeuilleLangueCompte> createState() =>
      _FeuilleLangueCompteState();
}

class _FeuilleLangueCompteState extends ConsumerState<FeuilleLangueCompte> {
  bool _refus = false;

  Future<void> _choisir(PreferenceLangue langue) async {
    setState(() => _refus = false);
    final bool ok = await choisirLangueCompte(ref, langue);
    if (!mounted) return;
    setState(() => _refus = !ok);
  }

  @override
  Widget build(BuildContext context) {
    final PreferenceLangue actuelle = langueEffective(context);
    final AppPalette palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          t.compte.page.langue.legende,
          style: palette.inkMuted.applyTo(
            Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vMd,
        // Le meme choix en ligne que le theme (ControleSegmente) : la langue
        // choisie se voit, sans chevron qui promettrait une autre page.
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: t.compte.langue,
          child: ControleSegmente<PreferenceLangue>(
            key: FeuilleLangueCompte.choixKey,
            rectangle: true,
            valeur: actuelle,
            segments: <Segment<PreferenceLangue>>[
              for (final PreferenceLangue langue in languesDuCompte)
                Segment<PreferenceLangue>(
                  valeur: langue,
                  libelle: nomLangueCompte(langue),
                ),
            ],
            onChange: (PreferenceLangue langue) => unawaited(_choisir(langue)),
          ),
        ),
        if (_refus) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              t.compte.page.langue.refus,
              key: FeuilleLangueCompte.refusKey,
              style: palette.inkAlert.applyTo(
                Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// « Notifications » : les reglages des notifications de cet appareil, les
/// memes que depuis la page Notifications.
LigneRubrique ligneNotificationsCompte(BuildContext context) => LigneRubrique(
  icone: AppIcons.notifications,
  libelle: t.compte.tuteur.pagePreferences.notifications,
  legende: t.compte.tuteur.pagePreferences.notificationsDetail,
  onPress: () => unawaited(ouvrirReglagesPush(context)),
);

/// Les gestes de la ligne « Notifications sur ce telephone » du Compte. La meme
/// logique que la feuille des reglages ([GestesPush]), dans un etat a elle :
/// son retour se dit en haut de l'ecran (l'avis), jamais deux fois quand la
/// feuille est ouverte.
final NotifierProvider<GestesPush, GestePush> gestesPushCompteProvider =
    NotifierProvider.autoDispose<GestesPush, GestePush>(GestesPush.new);

/// La cle de la ligne « Notifications sur ce telephone », pour les tests.
const Key cleLigneAppareilPush = ValueKey<String>('compte-push-appareil');

/// Ce que recoit CET appareil, et le geste qui le change, sans ouvrir la
/// feuille.
/// - pas encore active : « Activer », la demande du systeme suit le toucher,
/// l'anneau d'attente tient la place du chevron, l'avis en haut dit la suite ;
/// la ligne relue dit ensuite « Activees » ;
/// - iPhone ou iPad hors de l'ecran d'accueil : « Installer », la page
/// /installer ;
/// - bloque par le navigateur : « Les rouvrir », la feuille qui dit comment ;
/// - active : « Activees », la feuille (essai, retrait, categories). Rien tant
/// que la lecture n'est pas faite, pour un compte sans push, ou un navigateur
/// sans push : une ligne qui ne marche pas n'est pas fournie.
LigneRubrique? ligneAppareilPushCompte(BuildContext context, WidgetRef ref) {
  final EtatReglagesPush? e = ref.watch(reglagesPushProvider).value;
  final GestePush geste = ref.watch(gestesPushCompteProvider);
  if (e == null || !e.serveur.autorise) return null;
  final l = t.push1.ligne;
  // Une tablette (le cote court de l'ecran atteint le seuil de la tablette,
  // `AppGabarit`) n'est pas un telephone.
  final bool mobile = ref.watch(installationProvider).mobile;
  final String libelle = !mobile
      ? l.ordinateur
      : MediaQuery.sizeOf(context).shortestSide >= AppGabarit.seuilTablette
      ? l.tablette
      : l.telephone;
  // L'icone suit l'appareil : un ecran d'ordinateur n'est pas un telephone.
  final AppIcon icone = mobile
      ? AppIcons.appareil
      : AppIcons.tabletteOuOrdinateur;
  LigneRubrique ligne(String legende, String valeur, VoidCallback geste) =>
      LigneRubrique(
        cle: cleLigneAppareilPush,
        icone: icone,
        libelle: libelle,
        legende: legende,
        valeur: valeur,
        onPress: geste,
      );
  if (e.actif) {
    return ligne(
      l.activeesLegende,
      l.activees,
      () => unawaited(ouvrirReglagesPush(context)),
    );
  }
  final String? cle = e.clePublique;
  return switch (e.appareil) {
    EtatAppareilPush.iosEcranAccueil => ligne(
      l.installerLegende,
      l.installer,
      () => unawaited(GoRouter.of(context).push<void>(Routes.installer)),
    ),
    EtatAppareilPush.refuse => ligne(
      l.bloqueesLegende,
      l.rouvrir,
      () => unawaited(ouvrirReglagesPush(context)),
    ),
    EtatAppareilPush.inactif ||
    EtatAppareilPush.actif when cle != null => LigneRubrique(
      cle: cleLigneAppareilPush,
      icone: icone,
      libelle: libelle,
      legende: l.inactiveLegende,
      valeur: l.activer,
      enCours: geste.enCours,
      onPress: () => unawaited(_activerDepuisCompte(context, cle)),
    ),
    _ => null,
  };
}

/// « Activer » depuis le Compte : la demande du systeme part avant toute
/// attente ; le retour se dit en haut de l'ecran. Le conteneur est lu avant
/// l'attente : la page peut avoir change quand la reponse arrive.
Future<void> _activerDepuisCompte(BuildContext context, String cle) async {
  final ProviderContainer conteneur = ProviderScope.containerOf(
    context,
    listen: false,
  );
  final AvisEphemereControleur avis = conteneur.read(
    avisEphemereProvider.notifier,
  );
  await conteneur.read(gestesPushCompteProvider.notifier).activer(cle);
  final GestePush g = conteneur.read(gestesPushCompteProvider);
  final String? retour = g.retour;
  if (retour == null) return;
  if (g.nature == NatureAvis.reussite) {
    avis.reussite(retour);
  } else {
    avis.echec(retour);
  }
}

/// « Accessibilite » : seulement les reglages qui agissent vraiment
/// (mouvement reduit, lu par `mode_accessibilite.dart` ; reduction des
/// effets, qui coupe les lumieres, `EffetsReduits` ; raccourcis de la salle,
/// lus par `salle_seance.dart`).
LigneRubrique ligneAccessibiliteCompte(BuildContext context) => LigneRubrique(
  icone: AppIcons.profil,
  libelle: t.compte.accessibilite,
  legende: t.compte.page.accessibiliteLegende,
  onPress: () => unawaited(
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.compte.accessibilite,
      constructeur: (BuildContext _) => const FeuilleAccessibiliteCompte(),
    ),
  ),
);

/// La phrase d'etat du mouvement reduit, qui nomme sa source (systeme,
/// `reduceMotion`, preference locale), lue dans `mode_accessibilite.dart`. Elle
/// ne force rien : elle dit seulement ce que l'appareil ou la personne a
/// demande, et que l'application REDUIT les animations (elle ne les supprime
/// pas : celles du cadre Flutter, comme `Switch.adaptive`, continuent tant que
/// la plateforme ne les coupe pas). Sans source, elle dit qu'aucune demande
/// n'est DETECTEE : Android ne transmet que l'echelle des transitions, pas
/// celle des animations.
String texteEtatMouvement(BuildContext context) {
  final List<SourceMouvement> sources = SourcesMouvement.de(context);
  if (sources.isEmpty) return t.compte.mouvementEtat.aucune;
  final bool preference = sources.contains(SourceMouvement.preference);
  final bool appareil = sources.any(
    (SourceMouvement s) => s != SourceMouvement.preference,
  );
  // L'appareil et la preference ensemble : une seule phrase, qui dit aussi
  // que couper la preference ne change rien tant que l'appareil le demande.
  if (preference && appareil) return t.compte.mouvementEtat.deuxSources;
  return switch (sources.single) {
    SourceMouvement.systeme => t.compte.mouvementEtat.systeme,
    SourceMouvement.reduceMotion => t.compte.mouvementEtat.reduceMotion,
    SourceMouvement.preference => t.compte.mouvementEtat.preference,
  };
}

/// La cle de la ligne d'etat du mouvement reduit, sur la feuille Accessibilite
/// et sur la page des reglages.
const Key cleEtatMouvement = ValueKey<String>('compte-etat-mouvement');

/// Les interrupteurs de l'accessibilite, et l'etat du mouvement reduit.
class FeuilleAccessibiliteCompte extends ConsumerWidget {
  /// Cree la feuille.
  const FeuilleAccessibiliteCompte({super.key});

  /// L'interrupteur du mouvement reduit.
  static const Key animationsKey = ValueKey<String>('compte-animations');

  /// L'interrupteur de la reduction des effets.
  static const Key effetsKey = ValueKey<String>('compte-effets');

  /// L'interrupteur des raccourcis de la salle.
  static const Key raccourcisKey = ValueKey<String>('reglage-raccourcis-salle');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PreferencesLocales preferences = ref.watch(
      preferencesLocalesProvider,
    );
    final PreferencesLocalesControleur controleur = ref.read(
      preferencesLocalesProvider.notifier,
    );
    return GroupeReglages(
      lignes: <LigneRubrique>[
        LigneRubrique(
          icone: AppIcons.journee,
          libelle: t.compte.animations,
          legende: t.compte.animationsDetail,
          controle: Switch.adaptive(
            key: animationsKey,
            value: preferences.animationsReduites,
            onChanged: controleur.animations,
          ),
        ),
        // D'ou vient le mouvement reduit, s'il y en a un.
        LigneRubrique(
          cle: cleEtatMouvement,
          icone: AppIcons.appareil,
          libelle: texteEtatMouvement(context),
        ),
        // Coupe les lumieres.
        LigneRubrique(
          icone: AppIcons.reglages,
          libelle: t.compte.effets,
          legende: t.compte.effetsDetail,
          controle: Switch.adaptive(
            key: effetsKey,
            value: preferences.effetsReduits,
            onChanged: controleur.effets,
          ),
        ),
        LigneRubrique(
          icone: AppIcons.reglages,
          libelle: t.raccourcisSalle.titre,
          legende: t.raccourcisSalle.detail,
          controle: Switch.adaptive(
            key: raccourcisKey,
            value: preferences.raccourcisSalle,
            onChanged: controleur.raccourcisSalle,
          ),
        ),
      ],
    );
  }
}

/// « Aide et contact » : le canal publie par l'academie, ecrit tel quel. Rien
/// tant qu'aucun canal n'est publie ou lisible : jamais « aucun canal ».
LigneRubrique? ligneAideCompte(WidgetRef ref) {
  final CanalSupport? valeur = ref.watch(canalAideCompteProvider).value;
  return valeur == null ? null : ligneCanalAide(ref, valeur);
}

/// La ligne du canal [valeur]. Toucher copie l'adresse et le dit ;
/// l'application n'a pas de quoi ouvrir la messagerie de l'appareil.
LigneRubrique ligneCanalAide(WidgetRef ref, CanalSupport valeur) {
  final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
  return LigneRubrique(
    icone: AppIcons.lecon,
    libelle: valeur.nature == NatureCanalSupport.courriel
        ? t.compte.tuteur.pageAide.canalCourriel
        : t.compte.tuteur.pageAide.canalLien,
    legende: valeur.adresse,
    onPress: () async {
      try {
        await Clipboard.setData(ClipboardData(text: valeur.adresse));
        avis.reussite(t.compte.tuteur.pageAide.adresseCopiee);
      } on Object {
        avis.echec(t.compte.tuteur.pageAide.copieEchec);
      }
    },
  );
}

/// Le WhatsApp de l'academie : toucher ouvre la conversation.
LigneRubrique ligneWhatsappAcademie(WidgetRef ref) => LigneRubrique(
  cle: cleLigneWhatsappAcademie,
  icone: AppIcons.whatsapp,
  libelle: t.compte.tuteur.pageAide.whatsapp,
  legende: ContactAcademie.whatsappIsole,
  onPress: () => unawaited(ref.read(ouvrirWhatsappAcademieProvider)()),
);

/// La cle de la ligne « WhatsApp de l'academie ».
const ValueKey<String> cleLigneWhatsappAcademie = ValueKey<String>(
  'compte-whatsapp-academie',
);

/// « Informations legales » : les textes juridiques, lisibles par tous.
LigneRubrique ligneInformationsLegales(BuildContext context) => LigneRubrique(
  icone: AppIcons.fichierPdf,
  libelle: t.compte.tuteur.aide.legal,
  legende: t.compte.tuteur.pageLegal.textes,
  onPress: () => unawaited(context.push(Routes.juridique)),
);

/// La cle de la ligne « Voir nos prix ».
const ValueKey<String> cleLigneNosPrix = ValueKey<String>('compte-nos-prix');

/// « Voir nos prix, en toute transparence » : la meme page que depuis le Foyer
/// et « Mes paiements ». `null` dans la version des magasins, qui ne montre
/// aucune page de prix (`portes_magasin.dart`).
LigneRubrique? ligneNosPrix({required VoidCallback onPress}) =>
    VersionMagasin.active
    ? null
    : LigneRubrique(
        cle: cleLigneNosPrix,
        icone: AppIcons.finance,
        libelle: t.argent.transparence.lien,
        onPress: onPress,
      );

/// La cle de la ligne « Informations personnelles ».
const ValueKey<String> cleLigneInformationsCompte = ValueKey<String>(
  'compte-informations',
);

/// La cle de la ligne « Methode de connexion ».
const ValueKey<String> cleLigneConnexionCompte = ValueKey<String>(
  'compte-connexion',
);

/// « Informations personnelles » : le titulaire du compte, tous roles. Ouvre la
/// page commune (`InformationsComptePage`) a l'adresse de l'espace.
LigneRubrique ligneInformationsCompte({required VoidCallback onPress}) =>
    LigneRubrique(
      cle: cleLigneInformationsCompte,
      icone: AppIcons.profil,
      libelle: t.compte.tuteur.informations.titre,
      onPress: onPress,
    );

/// « Methode de connexion » : le titulaire du compte, tous roles. La valeur
/// courte vient de la session (`methode`, `null` tant qu'elle n'est pas lue) ;
/// une methode inconnue n'est jamais inventee. Ouvre la page commune
/// (`SecuriteComptePage`).
LigneRubrique ligneConnexionCompte({
  required MethodeConnexion? methode,
  required VoidCallback onPress,
}) => LigneRubrique(
  cle: cleLigneConnexionCompte,
  icone: AppIcons.verrou,
  libelle: t.compte.tuteur.securite.methode,
  valeur: methode == null ? null : valeurConnexion(methode),
  onPress: onPress,
);
