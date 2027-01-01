import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/signaler_manque.dart';
import '../../core/accessibilite/texte_sans_coupure.dart'
    show sansCoupureAuTrait;
import '../../core/appairage/lecteur_qr.dart';
import '../../core/appairage/profils_locaux.dart';
import '../../core/appairage/service_enfant.dart';
import '../../core/cache/secure/stockage_securise.dart';
import '../../core/fraicheur/lectures_vivantes.dart' show RelitAuTirage;
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/observabilite/journal_dev.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/etat_routeur_sur.dart';
import '../../core/router/routes.dart';
import '../../core/session/deconnexion.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/ecran_resultat.dart';
import '../../core/widgets/entete_page.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;
import '../../core/widgets/zone_saisie.dart' show ZoneSaisie;
import '../compte/donnees_compte.dart' show identiteTitulaireProvider;
import '../connexion/ordre_entree.dart'
    show
        adresseConnexionDemandee,
        eleveDuQrIci,
        retenirAppareilDEleve,
        retenirQrIci;

/// Le titre et la phrase d'un refus, dits simplement, jamais le texte brut du
/// serveur. Partages par la saisie et le scanner.
({String titre, String phrase}) libellesRefusAppairage(
  MotifRefusAppairage motif,
) {
  final r = t.eleveConnexion.refus;
  return switch (motif) {
    MotifRefusAppairage.inconnu => (titre: r.inconnuTitre, phrase: r.inconnu),
    MotifRefusAppairage.faux => (titre: r.inconnuTitre, phrase: r.faux),
    MotifRefusAppairage.bloque => (titre: r.bloqueTitre, phrase: r.bloque),
    MotifRefusAppairage.remplace => (
      titre: r.remplaceTitre,
      phrase: r.remplace,
    ),
    MotifRefusAppairage.expire => (titre: r.expireTitre, phrase: r.expire),
    MotifRefusAppairage.dejaUtilise => (
      titre: r.dejaUtiliseTitre,
      phrase: r.dejaUtilise,
    ),
    MotifRefusAppairage.revoque => (titre: r.revoqueTitre, phrase: r.revoque),
    MotifRefusAppairage.plafond => (titre: r.plafondTitre, phrase: r.plafond),
    MotifRefusAppairage.tropDEssais => (
      titre: r.tropDEssaisTitre,
      phrase: r.tropDEssais,
    ),
    MotifRefusAppairage.horsLigne => (
      titre: r.horsLigneTitre,
      phrase: r.horsLigne,
    ),
    MotifRefusAppairage.nonEnregistre => (
      titre: r.nonEnregistreTitre,
      phrase: r.nonEnregistre,
    ),
    MotifRefusAppairage.generique => (
      titre: r.generiqueTitre,
      phrase: r.generique,
    ),
  };
}

/// Connecte l'appareil avec [code] (deja normalise) ; la page passe ensuite au
/// code personnel sur `/connexion/eleve`, le profil en `extra` (jamais dans
/// l'adresse). Leve [AppairageRefuse].
///
/// Partage par la saisie et l'ecran du tuteur (« … va utiliser cet
/// appareil-ci ») : une seule facon de connecter un appareil.
Future<ProfilLocal> connecterDepuisEcran(
  WidgetRef ref,
  String code, {
  String? reference,
}) => connecterCetAppareil(
  service: ref.read(serviceEnfantProvider),
  coffre: ref.read(stockageSecuriseProvider),
  profils: profilsLocauxSiDisponibles(ref),
  code: code,
  reference: reference,
);

/// La memoire des profils de cet appareil, ou `null` si la base locale ne
/// s'ouvre pas (D7). Elle n'est qu'un confort : sa panne ne bloque jamais
/// l'appairage, dont le jeton est range dans le coffre.
ProfilsLocaux? profilsLocauxSiDisponibles(WidgetRef ref) {
  try {
    return ref.read(profilsLocauxProvider);
  } on Object catch (erreur) {
    journalDev('memoire des profils indisponible : $erreur');
    return null;
  }
}

/// La composition tablette et bureau des trois taches focalisees de l'appareil
/// eleve (saisie du code, scanner, choix du profil et code personnel) : un
/// panneau centre de 560 au plus, dont l'en-tete (disque retour 48 et titre)
/// est aligne sur le panneau, jamais laisse en haut a gauche de la page (REVUE
/// R-07).
///
/// Une seule composition pour les trois ecrans : la page n'a alors ni titre ni
/// retour propres (`PageShell` sans `titre` ni `onRetour`).
class PanneauAppareilEleve extends StatelessWidget {
  /// Cree le panneau.
  const PanneauAppareilEleve({
    required this.child,
    super.key,
    this.titre,
    this.onRetour,
  });

  /// La cle du panneau, pour les tests et les captures.
  static const Key panneauKey = ValueKey<String>('panneau-appareil-eleve');

  /// Le titre de la tache, au-dessus de la carte.
  final String? titre;

  /// Le retour ; sans lui, pas de disque retour.
  final VoidCallback? onRetour;

  /// Le contenu de la carte.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final String? titrePanneau = titre;
    final VoidCallback? retour = onRetour;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        key: panneauKey,
        constraints: const BoxConstraints(maxWidth: AppPage.largeurDialogue),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (titrePanneau != null)
              EntetePage(titre: titrePanneau, onRetour: retour)
            else if (retour != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: DisqueRetour(onPress: retour),
              ),
            if (titrePanneau != null || retour != null) Ecart.vXl,
            AppCard(child: child),
          ],
        ),
      ),
    );
  }
}

/// `/connexion/eleve/code` : la saisie du code d'appairage, sur l'appareil de
/// l'eleve (sans session).
///
/// Un QR qui a deja connecte cet appareil mene chez l'eleve.
///
/// L'ecran s'adresse a l'adulte qui prepare l'appareil (la feuille « Connecter
/// l'appareil d'un eleve » de la connexion le dit « reserve aux tuteurs »). Un
/// seul champ, en chiffres tabulaires, qui n'accepte que l'alphabet du serveur
/// ; les refus sont dits sous le champ ; le scanner est propose la ou la
/// plateforme sait lire un QR code.
///
/// Ouverte par le QR du tuteur ([reference]), elle dit pour qui est l'appareil :
/// il ne reste que le code a entrer. Un QR qui ne peut plus servir (expire, deja
/// utilise, remplace, trop d'essais) le dit a la place du champ, avec la sortie.
/// Un compte deja ouvert ici est nomme avant le champ, et ne se ferme qu'apres
/// le bon code.
///
/// Etats : vide (action active : l'appui dit sous le champ qu'un code compte
/// six caractères, l'annonce et rend le focus au champ), saisie, erreur sous le
/// champ (format ou refus du serveur), verification (action en cours, champ
/// fige, double envoi bloque), hors ligne (action non rendue, phrase sous le
/// champ), succes (passage au code personnel). Jamais de bouton grise.
class SaisieCodePage extends ConsumerStatefulWidget {
  /// Cree la page.
  const SaisieCodePage({super.key, this.reference});

  /// La reference portee par le QR du tuteur ; `null` : la saisie simple.
  final String? reference;

  /// L'attente maximale de l'etat de la demande : au-dela, le champ s'ouvre.
  static const Duration delaiDemande = Duration(seconds: 6);

  /// La cle du champ, pour les tests et les captures.
  static const Key champKey = ValueKey<String>('saisie-code-champ');

  @override
  ConsumerState<SaisieCodePage> createState() => _SaisieCodePageState();
}

class _SaisieCodePageState extends ConsumerState<SaisieCodePage>
    with RelitAuTirage {
  final TextEditingController _champ = TextEditingController();
  final FocusNode _focusChamp = FocusNode(debugLabel: 'code-appairage');
  bool _enCours = false;
  String? _erreur;
  int _generation = 0;

  /// Ce que le serveur dit de la demande du QR ; `null` tant qu'il n'a rien dit.
  DemandeAppareil? _demande;

  /// Le QR a deja connecte CET appareil : l'eleve qui y est.
  ProfilLocal? _dejaIci;

  /// Vrai quand la page peut s'afficher : demande lue, ou lecture sans reponse.
  late bool _prete = widget.reference == null;

  /// Vrai quand la personne a choisi de fermer le compte ouvert ici.
  bool _compteDit = false;

  @override
  void initState() {
    super.initState();
    relireAuTirage();
  }

  /// L'etat de la demande, a l'ouverture et quand la page se tire ; le code deja
  /// tape reste.
  @override
  void relireAuTirage() {
    if (widget.reference case final String reference) {
      unawaited(_lireDemande(reference));
    }
  }

  Future<void> _lireDemande(String reference) async {
    final DemandeAppareil? demande = await _demandeDuServeur(reference);
    final ProfilLocal? ici = await _eleveDejaIci(demande?.refus);
    if (!mounted) {
      return;
    }
    setState(() {
      _demande = demande;
      _dejaIci = ici;
      _prete = true;
    });
  }

  /// Ce que le serveur dit de la demande. `null` sans reponse : on ne sait rien
  /// d'elle, le champ s'ouvre, et la verification du code dira ce qu'il en est.
  Future<DemandeAppareil?> _demandeDuServeur(String reference) async {
    try {
      return await ref
          .read(serviceEnfantProvider)
          .demande(reference)
          .timeout(SaisieCodePage.delaiDemande);
    } on Object {
      return null;
    }
  }

  /// L'eleve que ce QR a connecte sur cet appareil, s'il y est encore : un
  /// profil retire, ou un QR qui a servi ailleurs, rend `null`.
  Future<ProfilLocal?> _eleveDejaIci(MotifRefusAppairage? refus) async {
    final String? reference = widget.reference;
    if (refus != MotifRefusAppairage.dejaUtilise || reference == null) {
      return null;
    }
    final String? id = eleveDuQrIci(reference);
    if (id == null) return null;
    try {
      for (final ProfilLocal p
          in await ref.read(profilsLocauxProvider).lister()) {
        if (p.id == id) return p;
      }
    } on Object {
      // La memoire des profils est un confort : sans elle, le QR est utilise.
    }
    return null;
  }

  @override
  void dispose() {
    // Le code quitte la memoire avec l'ecran.
    _champ.clear();
    _champ.dispose();
    _focusChamp.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    if (_enCours) {
      return;
    }
    final String? code = FormatCodeAppairage.normaliser(_champ.text);
    if (code == null) {
      // Code incomplet : la phrase sous le champ, annoncee, et le focus au
      // champ.
      final String message = t.eleveConnexion.refus.format;
      setState(() => _erreur = message);
      signalerManque(context, message, champ: _focusChamp);
      return;
    }
    final int generation = ++_generation;
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      final ProfilLocal profil = await connecterDepuisEcran(
        ref,
        code,
        reference: widget.reference,
      );
      if (widget.reference case final String reference) {
        retenirQrIci(reference, profil.id);
      }
      if (!mounted || generation != _generation) {
        return;
      }
      _champ.clear();
      if (_compteOuvert && !await _fermerLeCompte()) {
        return;
      }
      if (!mounted) {
        return;
      }
      GoRouter.of(context).go(Routes.connexionEleve, extra: profil);
    } on AppairageRefuse catch (refus) {
      if (!mounted || generation != _generation) {
        return;
      }
      _dire(refus);
    } on Object {
      // Filet : tout autre echec est dit sous le champ, jamais tu.
      if (!mounted || generation != _generation) {
        return;
      }
      setState(
        () =>
            _erreur = libellesRefusAppairage(MotifRefusAppairage.generique)
                .phrase,
      );
    } finally {
      if (mounted) {
        setState(() => _enCours = false);
      }
    }
  }

  /// Un refus se dit sous le champ, sauf quand la demande du QR ne peut plus
  /// servir : la page le dit alors a la place du champ.
  void _dire(AppairageRefuse refus) {
    final bool finie =
        widget.reference != null &&
        const <MotifRefusAppairage>{
          MotifRefusAppairage.inconnu,
          MotifRefusAppairage.expire,
          MotifRefusAppairage.dejaUtilise,
          MotifRefusAppairage.remplace,
          MotifRefusAppairage.bloque,
        }.contains(refus.motif);
    setState(() {
      if (finie) {
        _demande = DemandeAppareil(refus: refus.motif);
      } else {
        _erreur = refus.dernierEssai
            ? t.eleveConnexion.refus.fauxDernier
            : libellesRefusAppairage(refus.motif).phrase;
      }
    });
    if (refus.motif == MotifRefusAppairage.faux) {
      // Le champ se vide et reprend la main : on retape, sans effacer.
      _champ.clear();
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted) _focusChamp.requestFocus();
      });
    }
  }

  /// Vrai quand une personne est connectee sur cet appareil : la page n'est
  /// alors ouverte que par un QR ([deciderRedirection]).
  bool get _compteOuvert {
    try {
      return ref.read(sessionProvider).connecte;
    } on Object {
      return false;
    }
  }

  /// L'appareil est deja celui de l'eleve : le compte qui y etait ouvert se
  /// ferme. Faux quand il est reste ouvert ; la page le dit.
  Future<bool> _fermerLeCompte() async {
    retenirAppareilDEleve();
    bool ferme;
    try {
      ferme = await seDeconnecter(context, ref);
    } on Object {
      ferme = false;
    }
    if (!ferme && mounted) {
      setState(() => _erreur = t.appareils.emetteur.ici.sortieEchec);
    }
    return ferme;
  }

  /// La sortie d'une page qu'un compte ouvert ne quitte pas pour la connexion.
  void _versAccueil() => GoRouter.of(context).go(Routes.racine);

  /// Le retour : au choix des profils quand on en vient (`?depuis=profils`,
  /// appareil partage), sinon a la connexion. Sans profil, `/connexion/eleve`
  /// renverrait ici : ce serait une impasse.
  void _retour() {
    if (_compteOuvert) {
      _versAccueil();
      return;
    }
    String? depuis;
    try {
      depuis = parametreRouteurSur(context, 'depuis');
    } on Object {
      depuis = null;
    }
    GoRouter.of(context).go(
      depuis == 'profils' ? Routes.connexionEleve : adresseConnexionDemandee,
    );
  }

  /// Ce qui se montre avant le champ : l'attente, un QR qui ne sert plus, un
  /// compte deja ouvert ici. `null` : le champ.
  Widget? _aLaPlaceDuChamp() {
    SessionState? session;
    try {
      session = ref.watch(sessionProvider);
    } on Object {
      session = null;
    }
    if (!_prete || session?.porte == PorteAcces.chargement) {
      return const Skeleton.texte(lignes: 4);
    }
    final bool compteOuvert = session?.connecte ?? false;
    final MotifRefusAppairage? refus = _demande?.refus;
    final ProfilLocal? ici = _dejaIci;
    // Le QR vient de connecter cet appareil, et on le filme encore : l'eleve y
    // est. Un autre compte ouvert ici garde la phrase du QR utilise.
    if (ici != null && (!compteOuvert || session?.profileId == ici.id)) {
      return Semantics(
        liveRegion: true,
        child: EcranResultat(
          icone: AppIcons.succes,
          ton: TonEtat.succes,
          titre: t.eleveConnexion.refus.dejaIciTitre,
          phrase: t.eleveConnexion.refus.dejaIci(
            dePrenom: deDevant(ici.prenom),
          ),
          libelleAction: t.commun.continuer,
          onAction: compteOuvert
              ? _versAccueil
              : () => GoRouter.of(context).go(Routes.connexionEleve),
        ),
      );
    }
    if (refus != null) {
      final ({String titre, String phrase}) l = libellesRefusAppairage(refus);
      return Semantics(
        liveRegion: true,
        child: EcranResultat(
          icone: AppIcons.attente,
          ton: TonEtat.avertissement,
          titre: l.titre,
          phrase: l.phrase,
          libelleAction: compteOuvert
              ? t.eleveConnexion.ouvert.garder
              : t.eleveConnexion.profils.videAction,
          onAction: compteOuvert
              ? _versAccueil
              : () => GoRouter.of(context).go(Routes.connexionEleveCode),
        ),
      );
    }
    if (!compteOuvert || _compteDit || _enCours || _erreur != null) {
      return null;
    }
    final o = t.eleveConnexion.ouvert;
    final String prenom = _demande?.prenom ?? '';
    final String dePrenom = prenom.isEmpty
        ? t.eleveConnexion.saisie.eleve
        : deDevant(prenom);
    final String? compte = ref
        .watch(_compteOuvertProvider(session!.profileId!))
        .value;
    return EcranResultat(
      icone: AppIcons.profil,
      ton: TonEtat.avertissement,
      titre: o.titre,
      phrase: compte == null
          ? o.phraseSansCompte(dePrenom: dePrenom)
          : o.phrase(compte: compte, dePrenom: dePrenom),
      libelleAction: o.continuer(dePrenom: dePrenom),
      onAction: () => setState(() => _compteDit = true),
      libelleSecondaire: o.garder,
      onSecondaire: _versAccueil,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<bool> reseau = ref.watch(horsLigneProvider);
    final bool horsLigne = reseau.hasValue && reseau.requireValue;
    final bool scanner = ref.watch(lecteurQrDisponibleProvider);
    final bool mobile = AppGabarit.de(context) == Gabarit.mobile;

    // Hors ligne, la verification ne peut pas aboutir : l'action n'est pas
    // rendue, la phrase sous le champ dit quand elle le pourra. Code
    // incomplet : l'action reste active et dit ce qui manque.
    final Widget? action = horsLigne
        ? null
        : ActionPrincipale(
            libelle: t.eleveConnexion.saisie.valider,
            enCours: _enCours,
            fleche: true,
            onPress: () => unawaited(_valider()),
          );

    final Widget? place = _aLaPlaceDuChamp();
    if (place != null) {
      return PageShell(
        titre: t.eleveConnexion.saisie.titre,
        onRetour: _retour,
        child: place,
      );
    }

    final String prenom = _demande?.prenom ?? '';
    final Widget formulaire = _Formulaire(
      phrase: widget.reference == null || prenom.isEmpty
          ? t.eleveConnexion.saisie.phrase
          : t.eleveConnexion.saisie.phraseQr(dePrenom: deDevant(prenom)),
      champ: _champ,
      focusChamp: _focusChamp,
      enCours: _enCours,
      erreur: _erreur,
      horsLigne: horsLigne,
      onChange: () => setState(() => _erreur = null),
      onValider: horsLigne ? null : () => unawaited(_valider()),
      actionDansLeCorps: mobile ? null : action,
      // Le QR vient d'etre filme : le scanner n'apprendrait rien de plus.
      scanner: scanner && !_enCours && widget.reference == null
          ? () => GoRouter.of(context).go(Routes.connexionEleveScanner)
          : null,
    );

    // Telephone : l'action est ancree en bas. Tablette et bureau : le panneau
    // centre commun, qui porte son en-tete et son action, jamais une feuille
    // mobile etiree.
    if (mobile) {
      return PageShell(
        titre: t.eleveConnexion.saisie.titre,
        onRetour: _retour,
        actions: action,
        child: formulaire,
      );
    }
    return PageShell(
      child: PanneauAppareilEleve(
        titre: t.eleveConnexion.saisie.titre,
        onRetour: _retour,
        child: formulaire,
      ),
    );
  }
}

/// L'adresse que `creer-profil-enfant` donne a un eleve sans courriel.
final RegExp _adresseTechnique = RegExp(r'^(eleve-[0-9a-f-]{36}@.*)?$');

/// Le compte ouvert sur cet appareil, comme la personne le reconnait : le prenom
/// d'un eleve connu ici, sinon l'adresse e-mail. `null` : ni l'un ni l'autre.
final FutureProviderFamily<String?, String> _compteOuvertProvider =
    FutureProvider.autoDispose.family<String?, String>((
      Ref ref,
      String profil,
    ) async {
      try {
        for (final ProfilLocal p
            in await ref.watch(profilsLocauxProvider).lister()) {
          if (p.id == profil && p.prenom.isNotEmpty) return p.prenom;
        }
      } on Object {
        // La memoire des profils est un confort.
      }
      try {
        final String? courriel = (await ref.watch(
          identiteTitulaireProvider.future,
        )).courriel;
        // L'adresse technique d'un eleve ne dit rien a personne.
        return courriel == null || _adresseTechnique.hasMatch(courriel)
            ? null
            : courriel;
      } on Object {
        return null;
      }
    }, retry: (int _, Object _) => null);

class _Formulaire extends StatelessWidget {
  const _Formulaire({
    required this.phrase,
    required this.champ,
    required this.focusChamp,
    required this.enCours,
    required this.erreur,
    required this.horsLigne,
    required this.onChange,
    required this.onValider,
    required this.actionDansLeCorps,
    required this.scanner,
  });

  final String phrase;
  final TextEditingController champ;
  final FocusNode focusChamp;
  final bool enCours;
  final String? erreur;
  final bool horsLigne;
  final VoidCallback onChange;
  final VoidCallback? onValider;
  final Widget? actionDansLeCorps;
  final VoidCallback? scanner;

  /// [erreur] telle qu'elle se rend sous le champ sans couper un mot apres son
  /// trait d'union. L'erreur d'un champ est posee par `InputDecorator`, sur la
  /// largeur du champ moins ses marges interieures et l'ecart du filet
  /// (`AppSpacing.xs` de chaque cote, champ rempli) : un gluon invisible n'est
  /// ajoute que si la ligne s'y coupait vraiment, a cette largeur ou un peu
  /// moins (arrondis). Sinon, le texte donne, tel quel.
  String _erreurEntiere(BuildContext context, String erreur, double largeur) {
    final ThemeData theme = Theme.of(context);
    final TextStyle style = (theme.textTheme.bodySmall ?? const TextStyle())
        .merge(theme.inputDecorationTheme.errorStyle);
    final TextDirection sens = Directionality.of(context);
    final TextScaler echelle = MediaQuery.textScalerOf(context);
    final double utile =
        largeur -
        (theme.inputDecorationTheme.contentPadding?.horizontal ?? 0) -
        AppSpacing.xs * 2;
    for (final double l in <double>[utile, utile - AppSpacing.sm]) {
      final String rendu = sansCoupureAuTrait(erreur, style, sens, echelle, l);
      if (!identical(rendu, erreur)) {
        return rendu;
      }
    }
    return erreur;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          phrase,
          style: palette.inkMuted.applyTo(
            textes.bodyLarge ?? const TextStyle(),
          ),
        ),
        Ecart.vXxl,
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints c) => TextField(
            key: SaisieCodePage.champKey,
            controller: champ,
            focusNode: focusChamp,
            // Champ de code : ni copier ni coller.
            enableInteractiveSelection: false,
            enabled: !enCours,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.visiblePassword,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            style: palette.inkStrong.applyTo(AppTypography.chiffre(taille: 28)),
            inputFormatters: <TextInputFormatter>[
              const MajusculesFormatter(),
              FilteringTextInputFormatter.allow(FormatCodeAppairage.caractere),
              LengthLimitingTextInputFormatter(FormatCodeAppairage.longueur),
            ],
            onChanged: (String _) => onChange(),
            onSubmitted: (String _) => onValider?.call(),
            decoration: InputDecoration(
              labelText: t.eleveConnexion.saisie.champ,
              helperText: erreur == null ? t.eleveConnexion.saisie.aide : null,
              helperMaxLines: ZoneSaisie.lignesAideMax,
              errorText: erreur == null
                  ? null
                  : _erreurEntiere(context, erreur!, c.maxWidth),
              errorMaxLines: ZoneSaisie.lignesAideMax,
            ),
          ),
        ),
        if (horsLigne) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              t.eleveConnexion.saisie.horsLigne,
              style: palette.inkMuted.applyTo(
                textes.bodySmall ?? const TextStyle(),
              ),
            ),
          ),
        ],
        if (actionDansLeCorps != null) ...<Widget>[
          Ecart.vXxl,
          actionDansLeCorps!,
        ],
        if (scanner != null) ...<Widget>[
          Ecart.vLg,
          // Une autre facon de se connecter n'est pas l'action principale :
          // une ligne de lien (K-56).
          LienFleche(
            libelle: t.eleveConnexion.saisie.scanner,
            icone: AppIcons.qr,
            onPress: scanner,
          ),
        ],
      ],
    );
  }
}

/// Met la saisie en majuscules : le code est affiche en majuscules chez le
/// tuteur, et la base le compare en majuscules.
class MajusculesFormatter extends TextInputFormatter {
  /// Cree le formateur.
  const MajusculesFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue _,
    TextEditingValue apres,
  ) => TextEditingValue(
    text: apres.text.toUpperCase(),
    selection: apres.selection,
  );
}
