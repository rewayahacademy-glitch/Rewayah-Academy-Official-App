import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/connexion/recuperation_page.dart'
    show
        MotifRecuperation,
        cheminRecuperation,
        cheminSaisieCode,
        lienOuvertDansUnAutreNavigateurDepuisUrlRetour,
        motifDepuisUrlRetour;
import '../agent/recharger_adresse.dart';
import '../domain/enums.dart';
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../observabilite/journal_dev.dart';
import '../reseau/service_reseau.dart';
import '../session/session_controleur.dart';
import '../session/session_state.dart';
import '../theme/app_delais.dart';
import '../theme/app_palette.dart';
import '../version/marque_mise_a_jour.dart';
import '../vivant/entree/gestes_praxis.dart';
import '../vivant/entree/scene_entree.dart';
import '../vivant/entree/scene_pleine.dart';
import '../widgets/action_principale.dart';
import '../widgets/etat_systeme.dart';
import '../widgets/page_shell.dart';
import '../widgets/porte_lumiere.dart';
import 'page_etat.dart';
import 'routes.dart';

// Les ecrans transverses du routeur (mandat Tuteur V1 section 8 ; contrat K5 ;
// mapping des routes, ligne 42). Aucun ne montre une donnee, aucun n'est une
// impasse : chacun ramene a une destination que la session autorise.

/// La destination autorisee de [session] : la racine du role d'un compte
/// actif, la connexion d'un visiteur, la racine sinon (que la redirection
/// renvoie a l'inscription, au portail d'attente ou a la page hors ligne).
///
/// Le visiteur va a la connexion : l'action de ces pages s'intitule « Se
/// connecter », et la racine `/` sans session y mene aussi.
String destinationAutorisee(SessionState session) {
  final AppRole? role = session.role;
  return switch (session.porte) {
    PorteAcces.actif when role != null => Routes.racinePour(role),
    PorteAcces.deconnecte => Routes.connexion,
    _ => Routes.racine,
  };
}

/// La page introuvable : un chemin qu'aucune route ne sert (`errorBuilder`),
/// ou un lien profond perime. Jamais l'exception brute de go_router.
class PageIntrouvable extends ConsumerWidget {
  /// Cree la page. [adresse] remplace l'adresse d'ouverture (tests).
  const PageIntrouvable({super.key, this.adresse});

  /// L'adresse lue pour reconnaitre un retour en echec ; `Uri.base` par defaut.
  final Uri? adresse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionState session = ref.watch(sessionProvider);
    final bool visiteur = session.porte == PorteAcces.deconnecte;
    // I1 (02/11/2026, UX-018) : un lien de connexion deja servi ou expire
    // revient avec `error_code` dans l'adresse (souvent dans le fragment, que
    // le routeur prend pour un chemin) : on dit ce qui s'est passe et quoi
    // faire, au lieu de « page introuvable ».
    final MotifRecuperation? motif = motifDepuisUrlRetour(adresse ?? Uri.base);
    if (motif != null) {
      // Chaque cause dit la sienne (K-59) : « deja servi ou expire » n'est dit
      // que pour `otp_expired`. Un lien ouvert dans un autre navigateur et tout
      // autre refus ont leur propre phrase.
      final bool autreNavigateur =
          lienOuvertDansUnAutreNavigateurDepuisUrlRetour(adresse ?? Uri.base);
      final bool supprime = motif == MotifRecuperation.compteSupprime;
      final String titre = supprime
          ? t.connexion.recuperation.compteSupprimeTitre
          : autreNavigateur
          ? t.i1.lien.autreNavigateurTitre
          : motif == MotifRecuperation.expire
          ? t.i1.lien.dejaServiTitre
          : t.i1.lien.refuseTitre;
      final String phrase = supprime
          ? t.connexion.recuperation.compteSupprimeDetail
          : autreNavigateur
          ? t.i1.lien.autreNavigateurDetail
          : motif == MotifRecuperation.expire
          ? t.i1.lien.dejaServiDetail
          : t.i1.lien.refuseDetail;
      return PageEtat(
        key: const ValueKey<String>('lien-deja-servi'),
        nature: NatureEtat.introuvable,
        titre: titre,
        phrase: phrase,
        libelleAction: visiteur
            ? (supprime
                  ? t.connexion.avoirCodeInvitation
                  : t.i1.lien.nouveauLien)
            : t.commun.etats.actions.retourAccueil,
        // Le visiteur va droit a la recuperation d'acces, qui envoie un
        // nouveau lien ; un compte connecte retourne a son accueil.
        onAction: () => GoRouter.of(context).go(
          visiteur
              ? (supprime ? cheminSaisieCode : cheminRecuperation(motif))
              : destinationAutorisee(session),
        ),
      );
    }
    return PageEtat(
      nature: NatureEtat.introuvable,
      illustration: const PorteLumiere(),
      libelleAction: visiteur
          ? t.commun.etats.actions.seConnecter
          : t.commun.etats.actions.retourAccueil,
      onAction: () => GoRouter.of(context).go(destinationAutorisee(session)),
    );
  }
}

/// La page « acces refuse » : une route connue d'un autre role, demandee par
/// URL. Elle ne dit pas ce qu'il y a derriere ; elle ramene a la racine du
/// role.
class PageAccesRefuse extends ConsumerWidget {
  /// Cree la page.
  const PageAccesRefuse({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionState session = ref.watch(sessionProvider);
    return PageEtat(
      nature: NatureEtat.accesRefuse,
      onAction: () => GoRouter.of(context).go(destinationAutorisee(session)),
    );
  }
}

/// La page hors ligne du demarrage : la session existe, mais le serveur n'a
/// pas repondu a la lecture du profil. **Rien n'est ouvert** tant qu'il n'a
/// pas repondu (X21) ; la lecture est relancee a la demande, et d'elle-meme
/// au retour du reseau.
class PageHorsLigne extends ConsumerStatefulWidget {
  /// Cree la page.
  const PageHorsLigne({super.key});

  @override
  ConsumerState<PageHorsLigne> createState() => _PageHorsLigneState();
}

class _PageHorsLigneState extends ConsumerState<PageHorsLigne> {
  bool _enCours = false;

  Future<void> _reessayer() async {
    if (_enCours) {
      return;
    }
    setState(() => _enCours = true);
    try {
      // Redemande un jeton : la source relit alors le profil.
      await ref.read(sourceSessionProvider).rafraichir();
    } on Object catch (erreur) {
      journalDev('Relecture de session impossible, reste hors ligne : $erreur');
    } finally {
      if (mounted) {
        setState(() => _enCours = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? avant,
      AsyncValue<bool> apres,
    ) {
      if (avant?.value == true && apres.value == false) {
        unawaited(_reessayer());
      }
    });
    // Le bandeau de `PageShell` dit l'absence de reseau ; le titre dit ce qui
    // manque, sans le redire (EA-HL-DOUBLE-1).
    return PageEtat(
      nature: NatureEtat.horsLigne,
      icone: AppIcons.attente,
      titre: t.commun.etats.horsLigneDemarrageTitre,
      phrase: t.commun.etats.horsLigneDemarrage,
      libelleAction: t.commun.etats.actions.reessayer,
      onAction: () => unawaited(_reessayer()),
      actionEnCours: _enCours,
    );
  }
}

/// L'ecran de `/`, pendant la resolution de la session : la scene de Praxis
/// (maquette « Praxis vous accueille », ecran « Chargement », confirmee le
/// 20/11/2026 ; lot C6-CHARGEMENT, directeur, 03/12/2026).
///
/// Sa premiere image est celle de l'ouverture HTML de `web/index.html` : le
/// meme ciel, le meme Praxis a la meme place, la meme phrase sous le logo
/// (« Ouverture de l'application »). L'ouverture HTML s'efface en fondu
/// par-dessus ([ScenePleinePraxis]) ; ni porte ni route ne s'allument derriere
/// Praxis (ECRAN-CHARGEMENT-1216, directeur, 16/12/2026).
/// Aucun eclair, aucun saut (PDF du directeur, 01/12 : « on dirait quelque
/// chose qui se detache d'un mur »).
///
/// Passe [AppDelais.chargementProlonge], Praxis le dit, et le pied dit
/// « Ouverture plus longue que d'habitude » (« Vous etes hors ligne » si
/// l'appareil se dit hors ligne), avec « Reessayer ».
/// Remplace l'ecran du logo violet (lot ouverture rapide, 29/10/2026), qui
/// n'existe plus.
class EcranDemarrage extends ConsumerStatefulWidget {
  /// Cree l'ecran.
  const EcranDemarrage({
    this.recharger = rechargerSansLienConnexion,
    this.miseAJour,
    super.key,
  });

  /// Vrai si ce demarrage suit « Mettre a jour » ; `null` : lu dans la marque
  /// posee avant le rechargement ([marqueMiseAJour]). Se fixe dans les tests
  /// et les captures.
  final bool? miseAJour;

  /// Le rechargement de la page (« Recharger », quand l'ouverture dure) ;
  /// se fixe dans les tests.
  final VoidCallback recharger;

  /// La cle de la scene.
  static const Key cleScene = ValueKey<String>('demarrage-scene');

  /// La cle de « Recharger », quand l'ouverture est plus longue que
  /// d'habitude.
  static const Key cleRelancer = ValueKey<String>('demarrage-relancer');

  @override
  ConsumerState<EcranDemarrage> createState() => _EcranDemarrageState();
}

class _EcranDemarrageState extends ConsumerState<EcranDemarrage> {
  final GlobalKey<ScenePleinePraxisState> _scene =
      GlobalKey<ScenePleinePraxisState>();
  Timer? _minuterie;
  bool _prolonge = false;

  /// Ce demarrage suit « Mettre a jour » (marque posee avant le
  /// rechargement) : la meme phrase que l'ouverture HTML, « Mise a jour de
  /// l'application », jusqu'a la fin (revue finale du 04/12/2026).
  late final bool _miseAJour = widget.miseAJour ?? marqueMiseAJour();

  @override
  void initState() {
    super.initState();
    _minuterie = Timer(AppDelais.chargementProlonge, () {
      if (!mounted) return;
      setState(() => _prolonge = true);
      // Hors ligne, Praxis se tait : « Je m'en occupe, merci de
      // patienter » ferait attendre en vain (rien n'arrive sans reseau), et
      // le pied dit deja la seule cause, « Vous etes hors ligne » (reprise
      // du pilote du 04/12/2026).
      if (ref.read(horsLigneProvider).value ?? false) return;
      final String phrase = t.chargementPraxis.ditLent;
      unawaited(
        _scene.currentState?.jouer((Theatre th, int g) async {
          th.px
            ..poser(Expr.attente)
            ..faire(Geste.montre);
          await th.parler(phrase, g, tenir: 2);
          th.px
            ..faire(Geste.aucun)
            ..poser(Expr.sourire);
        }),
      );
    });
  }

  @override
  void dispose() {
    _minuterie?.cancel();
    super.dispose();
  }

  // La scene couvre tout l'ecran, comme l'ouverture HTML : aucune marge de
  // `MediaQuery` ici. La zone sure du bas ne compte que pour le pied, que la
  // scene pose a max(24, zone sure + 8) du bord, comme la page
  // (`bordPiedOuverture`, reprise du pilote du 04/12/2026).
  @override
  Widget build(BuildContext context) => MediaQuery.removePadding(
    context: context,
    removeLeft: true,
    removeTop: true,
    removeRight: true,
    removeBottom: true,
    child: _ecran(context),
  );

  Widget _ecran(BuildContext context) {
    // Lu des la premiere image, pas seulement a l'attente longue : l'etat du
    // reseau est connu quand la minuterie decide si Praxis parle.
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    return PageShell(
      fond: AppPalette.of(context).surfaceCanvas,
      bordABord: true,
      defilante: false,
      // Hors ligne, le pied dit deja « Vous etes hors ligne » : pas de bandeau
      // de l'application en plus (seconde reprise du pilote, 04/12/2026).
      bandeauHorsLigne: const SizedBox.shrink(),
      child: KeyedSubtree(
        key: EcranDemarrage.cleScene,
        child: ScenePleinePraxis(
          key: _scene,
          libelle: t.chargementPraxis.scene,
          pied: PiedScenePraxis(
            titre: _prolonge
                ? horsLigne
                      ? t.commun.etats.horsLigne.titre
                      : t.chargementPraxis.lent
                : _miseAJour
                ? t.chargementPraxis.miseAJourTitre
                : t.chargementPraxis.titre,
            // Revue finale du 04/12/2026 (arbitrage du pilote) : une seule
            // phrase pour cet etat, celle du pied, et Praxis qui parle ; la
            // carte qui accusait « la connexion » sans preuve est retiree, sa
            // relance reste a la meme place. La connexion n'est nommee que
            // si l'appareil se dit hors ligne.
            // Seconde reprise du pilote (04/12/2026) : la disposition et le mot
            // de l'ouverture HTML dans le meme etat : la phrase, puis
            // « Recharger » dessous (mots-rewayah), qui recharge la page sans
            // rejouer un lien de connexion deja consomme.
            suiteDessous: _prolonge,
            suite: _prolonge
                ? ActionPrincipale(
                    key: EcranDemarrage.cleRelancer,
                    libelle: t.chargementPraxis.recharger,
                    onPress: widget.recharger,
                    pleineLargeur: false,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
