import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../core/auth/anti_robot.dart';
import '../../core/auth/navigateur_integre.dart';
import '../../core/auth/service_auth.dart';
import '../../core/config/env.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/marque/logo_google.dart';
import '../../core/mesure/entonnoir.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/source_session.dart'
    show sessionTermineeParLeServeur;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/controle_anti_robot.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/proposition_courriel.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;
import '../demo/mode_demonstration.dart';
import '../demo/racine_demonstrable.dart';
import '../inscription/brouillon_persistant.dart'
    show persistanceBrouillonProvider;
import '../inscription/invitation_en_cours.dart';
import '../inscription/questionnaire/envoi_garde.dart';
import '../inscription/questionnaire/questionnaire_inscription.dart'
    show questionnaireInscriptionProvider;
import '../juridique/textes_juridiques.dart';
import 'aide_entree.dart';
import 'coquille_entree.dart';
import 'coquille_praxis.dart';
import 'feuille_appareil_eleve.dart';
import 'invitation_compte.dart';
import 'lien_ailleurs.dart';
import 'recuperation_page.dart';
import 'saisie_code_courriel.dart';
import 'scenes_entree.dart';

/// L'environnement compile, lu par un provider pour que les tests le
/// surchargent. La garde reste [environnementAutoriseDemo], la meme que
/// `/demo/*` : ce provider ne fait que lui passer la valeur.
final Provider<String> environnementConnexionProvider = Provider<String>(
  (Ref ref) => Env.environnement,
);

/// Le chemin que prend le bouton principal. Le libelle et l'action sortent de
/// cette seule fonction, pour que le bouton ne mente jamais.
enum CheminConnexion {
  /// Mot de passe de demonstration saisi : connexion sans lien.
  motDePasse,

  /// Adresse fictive de demonstration, sans mot de passe : entree directe.
  demoDirecte,

  /// Tous les autres cas : un lien part par courriel.
  lien,
}

/// Le chemin pour un etat donne du formulaire. Pure, pour etre testee seule.
CheminConnexion cheminConnexion({
  required bool demo,
  required String courriel,
  required String motDePasse,
}) {
  if (!demo) {
    return CheminConnexion.lien;
  }
  if (motDePasse.isNotEmpty) {
    return CheminConnexion.motDePasse;
  }
  if (accesDemoDepuisCourriel(courriel) != null) {
    return CheminConnexion.demoDirecte;
  }
  return CheminConnexion.lien;
}

/// L4 (audit d'entree du 17/10/2026, E1-E2) : deux chemins distincts.
///
/// Le meme lien par courriel cree le compte ou connecte : c'est le serveur
/// qui decide. Mais le visiteur doit savoir lequel il prend. Le mode change
/// le titre, la phrase et le bouton ; en creation, les sorties reservees aux
/// comptes existants (appareil d'un eleve, lien expire) s'effacent.
enum ModeConnexion {
  /// « J'ai deja un compte ».
  connexion,

  /// « Creer un compte ».
  creation,
}

/// Le parametre d'adresse qui ouvre la connexion en mode creation
/// (`/connexion?mode=creer`), depuis le site public par exemple.
const String parametreModeCreation = 'creer';

/// Le mode lu dans l'adresse : creation pour `?mode=creer`, sinon connexion.
ModeConnexion modeDepuisAdresse(Uri adresse) =>
    adresse.queryParameters['mode'] == parametreModeCreation
    ? ModeConnexion.creation
    : ModeConnexion.connexion;

/// `TUT-00` : la connexion.
///
/// Un lien recu par courriel, ou Google. **Aucun mot de passe** en production :
/// ni a creer, ni a retenir, ni a reinitialiser. C'est aussi le seul ecran du
/// produit atteignable sans session.
///
/// L'etat « lien envoye » ne se ferme pas tout seul et ne compte pas a rebours :
/// rien ne se ferme sur minuterie dans ce produit
/// (`docs/archive/2026-09-pre-remise-a-plat/produit/parcours-utilisateurs.md`, regles communes).
///
/// ## Trois poids d'action, une seule bordure
///
/// L'ecran portait trois boutons a filet, dont le plus epais etait le bouton
/// principal **desactive** (3 points, contre 2 aux secondaires). Au premier
/// affichage, champ vide, la page se lisait donc comme trois boutons de meme
/// poids, et l'action a mener ne se distinguait pas des deux autres.
///
/// Elle se lit maintenant en trois rangs (`02-regles-ux.md` section 4) :
/// l'aplat plein pour le lien, le filet pour Google -- **le seul de l'ecran**,
/// et c'est ce qui le rend lisible -- et le texte seul pour l'entree eleve, qui
/// est un parcours different et non une autre facon de faire le meme.
///
/// **Le bouton principal n'est plus inerte au repos.** La fiche demande qu'il
/// ne soit « jamais grise sans raison dite » ; il l'etait, et la raison ne
/// s'affichait nulle part. La verification d'adresse existait deja dans
/// [_envoyerLien] mais ne pouvait jamais s'executer, le bouton etant mort avant
/// d'etre touche : ce chemin etait du code mort. Il parle desormais sous le
/// champ, au moment ou l'on appuie.
class ConnexionPage extends ConsumerStatefulWidget {
  /// Cree l'ecran de connexion.
  const ConnexionPage({
    super.key,
    this.demoAuth,
    this.urlRetour,
    this.mode = ModeConnexion.connexion,
  });

  /// Le chemin propose a l'ouverture ; le visiteur peut en changer.
  final ModeConnexion mode;

  /// Force le mode demonstration, sans lire [demoAuthActiveProvider].
  ///
  /// Reserve aux tests de widget et au Playground. En production, c'est la
  /// compilation qui decide, par `DEMO_AUTH`.
  final bool? demoAuth;

  /// L'URL d'arrivee a examiner, pour les tests ; par defaut [Uri.base].
  ///
  /// Quand le fournisseur ramene l'usager avec une erreur (lien expire, deja
  /// utilise, refuse), la connexion l'envoie a la recuperation avec le motif
  /// au lieu de le laisser sur un formulaire muet (C03 section 9).
  final Uri? urlRetour;

  /// La cle du bandeau « Restez sur cette page » (navigateur d'une
  /// application).
  static const Key cleIntegreAvant = ValueKey<String>(
    'connexion-integre-avant',
  );

  /// La cle du bandeau « Saisissez le code ici » (navigateur d'une
  /// application).
  static const Key cleIntegreApres = ValueKey<String>(
    'connexion-integre-apres',
  );

  @override
  ConsumerState<ConnexionPage> createState() => _ConnexionPageState();
}

class _ConnexionPageState extends ConsumerState<ConnexionPage> {
  final TextEditingController _courriel = TextEditingController();
  final TextEditingController _motDePasse = TextEditingController();
  bool _envoi = false;
  bool _envoye = false;
  String? _erreur;
  bool _renvoi = false;
  bool _renvoye = false;
  String? _erreurRenvoi;
  late ModeConnexion _mode = widget.mode;

  /// ENTREE-PRAXIS : ce que Praxis joue quand un envoi echoue (la cause
  /// reelle : adresse, attente, reseau, invitation, serveur), ou nul.
  SituationEntree? _praxisErreur;

  /// ENTREE-PRAXIS : le dernier bouton du premier ecran (Google). La scene
  /// de Praxis prend la place que laisse le formulaire jusqu'a lui ; le reste
  /// (appareil d'un eleve, liens du bas) vient en faisant defiler la page.
  final GlobalKey _pli = GlobalKey(debugLabel: 'entree-praxis-pli');

  /// ENTREE-PRAXIS : la fenetre de Google vient d'etre demandee. H11 : le
  /// bouton de Google attend tant qu'elle l'est ([_Saisie.googleEnCours]).
  bool _googleDemande = false;

  /// H11 : au retour sur la page sans session (fenetre de Google fermee,
  /// page rendue par le bouton « Retour » du navigateur), le bouton de Google
  /// redevient pressable au lieu de rester en attente.
  late final AppLifecycleListener _cycle;

  /// ENTREE-PRAXIS : la derniere erreur vient de Google, pas de l'envoi du
  /// lien (le bouton principal ne dit alors pas « Réessayer »).
  bool _echecGoogle = false;

  /// ENTREE-PRAXIS : l'appareil est hors connexion, ou vient d'en revenir.
  SituationEntree? _praxisReseau;

  /// ENTREE-PRAXIS : la situation de la page, que la scene de Praxis suit.
  /// Elle ne decide de rien : elle lit l'etat de l'ecran.
  SituationEntree get _situation {
    if (_praxisReseau == SituationEntree.horsLigne) {
      return SituationEntree.horsLigne;
    }
    if (_envoi || _renvoi) return SituationEntree.envoi;
    if (_envoye) {
      return _erreurRenvoi != null
          ? (_praxisErreur ?? SituationEntree.serveur)
          : SituationEntree.envoye;
    }
    if (_erreur != null) return _praxisErreur ?? SituationEntree.serveur;
    if (_googleDemande) return SituationEntree.googleOuverte;
    if (_praxisReseau != null) return _praxisReseau!;
    if (_courriel.text.isNotEmpty) return SituationEntree.saisie;
    return sessionTermineeParLeServeur.value
        ? SituationEntree.session
        : SituationEntree.arrivee;
  }

  /// La scene d'un envoi manque, d'apres sa cause.
  static SituationEntree _praxisPour(Object erreur) =>
      switch (issueEchecEnvoi(erreur)) {
        IssueEnvoiLien.tropTot => SituationEntree.tropEssais,
        IssueEnvoiLien.horsLigne => SituationEntree.horsLigne,
        IssueEnvoiLien.inscriptionFermee => SituationEntree.sansInvitation,
        _ => SituationEntree.serveur,
      };

  /// FN-111 : le lien de connexion a ete ouvert ailleurs que la ou il a ete
  /// demande. Lu une fois, a l'ouverture : l'adresse d'arrivee ne change pas.
  bool _lienAilleurs = false;

  /// INVITATION-COMPTE : l'invitation portee par le lien de l'e-mail, s'il y
  /// en a une ; les inscriptions etant fermees, le serveur cree d'abord le
  /// compte de l'adresse invitee, et seulement elle.
  InvitationDansAdresse? _invitation;

  /// PE-A2 (20/11/2026) : la personne arrive par le lien d'invitation d'un
  /// candidat enseignant ; la page le dit en haut et n'offre qu'une action.
  bool _candidat = false;

  /// INVITATION-ENSEIGNANT-REPARE (14/11/2026) : sans code dans l'adresse, le
  /// visiteur saisit le sien ici : avant la connexion, aucun autre ecran ne
  /// l'accepte (la route du code est reservee aux comptes connectes).
  final TextEditingController _code = TextEditingController();
  bool _codeOuvert = false;

  /// L'invitation prise en compte : celle de l'adresse, sinon le code saisi
  /// (type equipe : le serveur dit lui-meme enseignant ou comptable).
  InvitationDansAdresse? get _invitationRetenue {
    final InvitationDansAdresse? dansAdresse = _invitation;
    if (dansAdresse != null) return dansAdresse;
    if (_mode != ModeConnexion.creation) return null;
    final String code = _code.text.trim().isNotEmpty
        ? _code.text.trim()
        : (_codeRetenu ?? '');
    if (code.isEmpty) return null;
    return InvitationDansAdresse(type: TypeInvitationCompte.equipe, code: code);
  }

  /// Le code d'un lien d'invitation ouvert plus tot sur cet appareil (retenu
  /// des l'ouverture de l'application, meme si l'adresse a change depuis :
  /// session deja ouverte, retour a la connexion simple).
  String? get _codeRetenu => lireInvitationEnCours()?.code;

  /// La phrase d'un envoi manque. Le lien d'une invitation de foyer dont le
  /// compte n'a pas pu etre cree (code deja utilise, echec de la creation :
  /// l'instance refuse alors l'inscription) dit quoi faire : demander un
  /// renvoi a la personne qui invite (seconde lecture, 07/11/2026).
  String _phraseEchec(Object erreur) {
    final IssueEnvoiLien issue = issueEchecEnvoi(erreur);
    // Une invitation dont l'adresse reste tenue par un compte supprime (la
    // liberation n'a pas abouti) : le serveur refuse l'envoi (`user_banned`).
    if (erreur is AuthException && erreur.code == 'user_banned') {
      // Le champ du code est ouvert juste dessous (ADRESSE-LIBEREE).
      _codeOuvert = true;
      return t.connexion.erreurCompteSupprime;
    }
    if (issue == IssueEnvoiLien.inscriptionFermee) {
      final TypeInvitationCompte? type = _invitationRetenue?.type;
      if (type == TypeInvitationCompte.foyer) {
        return t.connexion.invitationFoyer.creationImpossible;
      }
      // Equipe ou candidat : la creation du compte a echoue (code echu, deja
      // utilise, autre adresse) ; on le dit, avec quoi faire (K-59).
      if (type != null) return t.connexion.invitationCreationImpossible;
    }
    return phraseEchecEnvoi(issue);
  }

  /// Demande la creation du compte de l'adresse saisie, si le lien porte une
  /// invitation. Ne leve jamais : le lien part ensuite dans tous les cas.
  Future<void> _ouvrirCompteInvite() async {
    final InvitationDansAdresse? invitation = _invitationRetenue;
    if (invitation == null) return;
    if (_invitation == null && _code.text.trim().isNotEmpty) {
      // Le code saisi suit le meme chemin que celui du lien : il reste retenu
      // sur cet appareil pour l'inscription qui suit le lien de connexion.
      retenirInvitationEnCours(code: invitation.code, candidature: false);
    }
    await ref
        .read(portInvitationCompteProvider)
        .ouvrir(invitation, _courriel.text);
  }

  @override
  void initState() {
    super.initState();
    // H11 : ecoute du retour sur la page (voir [_cycle]).
    _cycle = AppLifecycleListener(
      onResume: () {
        if (_googleDemande && mounted) setState(() => _googleDemande = false);
      },
    );
    // INSCRIPTION-MESURE : la page d'entree est vue (sans donnee personnelle).
    ref.read(portEntonnoirProvider).noter(EtapesEntonnoir.accueilVue);
    _controle = ref.read(fabriqueControleurAntiRobotProvider)();
    final Uri retour = widget.urlRetour ?? Uri.base;
    // I1 (UX-013) : le lien de l'invitation d'un enseignant
    // (`?mode=creer&invitation=1&code=...`) pose la marque de l'invitation en
    // cours, que l'inscription reprend au retour du lien de connexion.
    retenirInvitationDepuisAdresse(retour);
    // INVITATION-COMPTE (07/11/2026) : le code d'une invitation, lu une fois.
    _invitation = invitationDansAdresse(retour);
    // PE-A2 : le lien du candidat ouvre la creation, sans autre chemin.
    _candidat = arriveeCandidatDansAdresse(retour);
    if (_candidat) _mode = ModeConnexion.creation;
    // Arrivee depuis un echec « compte supprime » (ou lien d'invitation sans
    // code) : le champ du code est deja ouvert.
    _codeOuvert =
        _invitation == null &&
        ({
              ...retour.queryParameters,
              ...?Uri.tryParse(retour.fragment)?.queryParameters,
            }['invitation'] ==
            '1');
    _lienAilleurs = lienOuvertAilleursIci(retour);
    // INSCRIPTIONS-P2 (R-03) : un envoi de moins d'une heure, garde sur
    // l'appareil, rouvre l'etat « envoye » et son champ du code apres un
    // rechargement de l'onglet (navigateur d'une application). Jamais quand
    // la page arrive par un lien d'invitation ou un retour en echec : ils
    // disent autre chose.
    if (ref.read(persistanceBrouillonProvider) &&
        _invitation == null &&
        !_candidat &&
        !_lienAilleurs &&
        motifDepuisUrlRetour(retour) == null &&
        !inscriptionFermeeDepuisUrlRetour(retour)) {
      final String? retenu = envoiQuestionnaireRetenu(clef: clefEnvoiConnexion);
      if (retenu != null) {
        _courriel.text = retenu;
        _envoye = true;
      }
    }
    // Google refuse un nouveau compte quand les inscriptions sont fermees :
    // la phrase se dit ici, la recuperation d'acces n'y peut rien.
    if (inscriptionFermeeDepuisUrlRetour(retour)) {
      _erreur = t.connexion.inscriptionFermee;
      return;
    }
    final MotifRecuperation? motif = motifDepuisUrlRetour(retour);
    if (motif != null) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted) {
          GoRouter.of(context).go(cheminRecuperation(motif));
        }
      });
    }
  }

  /// Le controle anti-robot de l'ecran (ANTI-ROBOT, 03/11/2026) : pose
  /// seulement quand une cle publique est reglee.
  late final ControleurAntiRobot _controle;

  @override
  void dispose() {
    _cycle.dispose();
    _courriel.dispose();
    _code.dispose();
    _motDePasse.dispose();
    _controle.dispose();
    super.dispose();
  }

  /// La cle publique du controle, ou nul : aucun controle (reglage vide),
  /// l'ecran se comporte comme avant.
  String? get _cleControle => ref.read(cleTurnstileProvider).value;

  /// Le jeton du controle pour un envoi. Nul et vrai : aucun controle pose.
  /// Nul et faux : un controle est pose et n'a pas abouti.
  /// PE-A5 : une cle nulle est relue avant l'envoi ([cleTurnstilePourEnvoi]).
  Future<({String? jeton, bool ok})> _jetonControle() async {
    if (await cleTurnstilePourEnvoi(ref) == null) {
      return (jeton: null, ok: true);
    }
    final String? jeton = await _controle.jetonPourEnvoi();
    return (jeton: jeton, ok: jeton != null);
  }

  /// Apres un envoi : le jeton est use, un autre est demande. PE-A5 : sans
  /// jeton (verification en echec), rien n'est relance : l'echec reste dit
  /// sous le bouton, avec ses issues.
  void _apresEnvoi() {
    if (_cleControle != null && _controle.etat == EtatAntiRobot.pret) {
      _controle.apresEnvoi();
    }
  }

  /// Vrai quand l'ecran propose le champ de mot de passe de demonstration.
  ///
  /// Deux verrous, tous deux hors production : le drapeau de compilation
  /// (`AUTH_PAR_MOT_DE_PASSE`) et la garde d'environnement de `/demo/*`.
  ///
  /// `read` et non `watch` : c'est une decision de compilation, elle ne change
  /// pas sous les pieds d'un ecran deja monte.
  bool get _demo =>
      widget.demoAuth ??
      // NETTOYAGE-1 : la constante d'abord, pour que dart2js retire la
      // demonstration du paquet de production.
      (Env.demoCompilee &&
          ref.read(demoAuthActiveProvider) &&
          environnementAutoriseDemo(ref.read(environnementConnexionProvider)));

  /// Le chemin decide de l'action ; le libelle de [_Saisie] lit la meme fonction.
  Future<void> _soumettre() {
    final CheminConnexion chemin = cheminConnexion(
      demo: _demo,
      courriel: _courriel.text,
      motDePasse: _motDePasse.text,
    );
    return chemin == CheminConnexion.lien
        ? _envoyerLien()
        : _ouvrirDemonstration();
  }

  Future<void> _envoyerLien() async {
    if (!courrielPlausible(_courriel.text)) {
      setState(() {
        _erreur = t.connexion.erreurCourriel;
        _praxisErreur = SituationEntree.adresse;
      });
      return;
    }
    ref.read(portEntonnoirProvider).noter(EtapesEntonnoir.modeCourriel);
    setState(() {
      _envoi = true;
      _erreur = null;
      _echecGoogle = false;
      _praxisReseau = null;
    });
    try {
      final ({String? jeton, bool ok}) controle = await _jetonControle();
      // PE-A5 : l'echec et ses issues se disent sous le bouton (controle).
      if (!controle.ok) return;
      await _ouvrirCompteInvite();
      await ref
          .read(serviceAuthProvider)
          .envoyerLienCourriel(_courriel.text, jetonControle: controle.jeton);
      ref.read(portEntonnoirProvider).noter(EtapesEntonnoir.courrielEnvoye);
      _retenirEnvoi();
      if (mounted) {
        setState(() {
          _envoye = true;
          _renvoye = false;
          _erreurRenvoi = null;
        });
      }
    } on Object catch (erreur) {
      if (mounted) {
        setState(() {
          _erreur = _phraseEchec(erreur);
          _praxisErreur = _praxisPour(erreur);
        });
      }
    } finally {
      _apresEnvoi();
      if (mounted) {
        setState(() => _envoi = false);
      }
    }
  }

  /// Garde l'envoi sur l'appareil pendant [dureeEnvoiGarde] (R-03).
  void _retenirEnvoi() {
    if (ref.read(persistanceBrouillonProvider)) {
      retenirEnvoiQuestionnaire(_courriel.text, clef: clefEnvoiConnexion);
    }
  }

  /// « Renvoyer le lien » : la meme demande, dite differemment une fois
  /// partie (le message le plus recent est le seul a suivre).
  Future<void> _renvoyerLien() async {
    if (_renvoi) {
      return;
    }
    setState(() {
      _renvoi = true;
      _erreurRenvoi = null;
    });
    try {
      final ({String? jeton, bool ok}) controle = await _jetonControle();
      if (!controle.ok) return;
      await _ouvrirCompteInvite();
      await ref
          .read(serviceAuthProvider)
          .envoyerLienCourriel(_courriel.text, jetonControle: controle.jeton);
      _retenirEnvoi();
      if (mounted) {
        setState(() => _renvoye = true);
      }
    } on Object catch (erreur) {
      if (mounted) {
        setState(() {
          _erreurRenvoi = _phraseEchec(erreur);
          _praxisErreur = _praxisPour(erreur);
        });
      }
    } finally {
      _apresEnvoi();
      if (mounted) {
        setState(() => _renvoi = false);
      }
    }
  }

  /// Le parcours de demonstration : une adresse fictive ouvre un role sans
  /// contacter Supabase ; toute autre adresse passe par le mot de passe.
  Future<void> _ouvrirDemonstration() async {
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      final AccesDemo? acces = accesDemoDepuisCourriel(_courriel.text);
      if (acces != null) {
        ref.read(sessionProvider.notifier).ouvrirDemo(acces);
      } else {
        final ({String? jeton, bool ok}) controle = await _jetonControle();
        if (!controle.ok) {
          if (mounted) setState(() => _erreur = t.connexion.controle.erreur);
          return;
        }
        await ref
            .read(serviceAuthProvider)
            .connexionMotDePasse(
              _courriel.text.trim(),
              _motDePasse.text,
              jetonControle: controle.jeton,
            );
        _apresEnvoi();
      }
    } on AuthException {
      if (mounted) {
        setState(() => _erreur = t.connexion.erreurMotDePasse);
      }
    } on Object {
      if (mounted) {
        setState(() => _erreur = t.connexion.erreurEnvoi);
      }
    } finally {
      if (mounted) {
        setState(() => _envoi = false);
      }
    }
  }

  Future<void> _google() async {
    // H11 : un second appui pendant la demande ne relance rien.
    if (_googleDemande) return;
    ref.read(portEntonnoirProvider).noter(EtapesEntonnoir.modeGoogle);
    setState(() {
      _erreur = null;
      _googleDemande = true;
    });
    try {
      await ref.read(serviceAuthProvider).connexionGoogle();
    } on AuthException catch (erreur) {
      _googleDemande = false;
      _echecGoogle = true;
      _praxisErreur =
          estInscriptionFermee(code: erreur.code, message: erreur.message)
          ? SituationEntree.sansInvitation
          : SituationEntree.serveur;
      // **Le message du fournisseur se montre, il ne se resume pas.** Cet
      // ecran a longtemps affiche « L'envoi n'a pas abouti » sur un refus
      // `invalid_client` : le bouton Google etait casse pour tout le monde, et
      // la seule phrase capable de le dire etait avalee ici.
      if (mounted) {
        setState(
          () => _erreur =
              estInscriptionFermee(code: erreur.code, message: erreur.message)
              ? t.connexion.inscriptionFermee
              : erreur.message,
        );
      }
    } on Object {
      _googleDemande = false;
      _echecGoogle = true;
      _praxisErreur = SituationEntree.serveur;
      if (mounted) {
        setState(() => _erreur = t.connexion.erreurEnvoi);
      }
    }
  }

  /// « Un probleme pour vous connecter ? » : la recuperation s'ouvre avec le
  /// courriel deja saisi ici (FORM-L10), s'il y en a un.
  void _versRecuperation() {
    final String courriel = _courriel.text.trim();
    GoRouter.of(context).go(
      Routes.connexionRecuperation,
      extra: courriel.isEmpty ? null : courriel,
    );
  }

  Future<void> _entreeEleve() async {
    final bool saisir = await ouvrirFeuilleAppareilEleve(context);
    if (saisir && mounted) {
      GoRouter.of(context).go(Routes.connexionEleve);
    }
  }

  @override
  Widget build(BuildContext context) {
    // INSCRIPTION-FACEBOOK (revue du pilote, 04/12/2026, point 4) : dans le
    // navigateur d'une application (Facebook, Instagram), Google est refuse
    // et le lien du courriel s'ouvre ailleurs : tout passe par le code.
    final bool integre = ref.watch(navigateurIntegreProvider);
    final String? cle = ref.watch(cleTurnstileProvider).value;
    Widget? controle(bool enCours) => cle == null
        ? null
        : ControleAntiRobot(
            cle: cle,
            controleur: _controle,
            envoiEnCours: enCours,
            googlePropose: !_envoye && !_demo && !integre,
          );
    // ENTREE-PRAXIS : la porte s'eteint quand l'appareil perd la connexion,
    // et se rallume quand elle revient.
    ref.listen<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? avant,
      AsyncValue<bool> apres,
    ) {
      final bool hors = apres.hasValue && (apres.value ?? false);
      final bool etait = _praxisReseau == SituationEntree.horsLigne;
      if (hors == etait) return;
      setState(
        () => _praxisReseau = hors
            ? SituationEntree.horsLigne
            : SituationEntree.retourLigne,
      );
    });
    return CoquillePraxis(
      situation: _situation,
      pli: _pli,
      texteSaisi: _courriel.text,
      adresseComplete: courrielPlausible(_courriel.text),
      formulaire: (bool bureau) => _envoye
          ? _LienEnvoye(
              pli: _pli,
              integre: integre,
              controle: controle(_renvoi),
              courriel: _courriel.text.trim(),
              renvoi: _renvoi,
              renvoye: _renvoye,
              erreurRenvoi: _erreurRenvoi,
              onRenvoyer: () => unawaited(_renvoyerLien()),
              onChangerAdresse: () => setState(() {
                oublierEnvoiQuestionnaire(clef: clefEnvoiConnexion);
                _envoye = false;
                _renvoye = false;
                _erreurRenvoi = null;
              }),
              onProbleme: _versRecuperation,
            )
          : _Saisie(
              bureau: bureau,
              pli: _pli,
              integre: integre,
              lienAilleurs: _lienAilleurs,
              controle: controle(_envoi),
              courriel: _courriel,
              motDePasse: _motDePasse,
              demo: _demo,
              mode: _mode,
              candidat: _candidat,
              // ONBOARDING-BOUCLE (14/11/2026) : un questionnaire deja rempli
              // sur cet appareil se dit, au lieu de passer sous silence.
              reponsesGardees:
                  ref.watch(questionnaireInscriptionProvider).complet &&
                  _invitation == null,
              onRevoirReponses: () => GoRouter.of(context).go(Routes.commencer),
              codeDansAdresse: _invitation?.code ?? _codeRetenu,
              code: _code,
              codeOuvert: _codeOuvert,
              onOuvrirCode: () => setState(() => _codeOuvert = true),
              onMode: (ModeConnexion m) {
                // Admission, lot B : creer un compte commence par le
                // questionnaire (fiche du 29/10, « compte en dernier »).
                if (m == ModeConnexion.creation &&
                    !ref.read(questionnaireInscriptionProvider).complet) {
                  GoRouter.of(context).go(Routes.commencer);
                  return;
                }
                setState(() {
                  _mode = m;
                  _erreur = null;
                });
              },
              erreur: _erreur,
              reessayer:
                  _erreur != null &&
                  !_echecGoogle &&
                  (_praxisErreur == SituationEntree.serveur ||
                      _praxisErreur == SituationEntree.horsLigne),
              envoi: _envoi,
              googleEnCours: _googleDemande,
              onChanged: () => setState(() {}),
              onSoumettre: () => unawaited(_soumettre()),
              onGoogle: () => unawaited(_google()),
              onEleve: () => unawaited(_entreeEleve()),
              onProbleme: _versRecuperation,
            ),
      // CONNEXION-UX (directeur, 03/11/2026) : tout ce qui n'est pas le
      // titre, le champ et les boutons descend ici, en petits liens.
      pied: <Widget>[
        // CONNEXION-ALIGN (04/11/2026) : petits liens, ecarts courts, en un
        // seul bloc a la largeur du champ ; « Informations legales » et
        // « Confidentialite » sur une ligne.
        Ecart.vLg,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!_envoye &&
                !_demo &&
                _mode == ModeConnexion.connexion) ...<Widget>[
              // Une sortie discrete : la recuperation d'acces (lien expire ou
              // jamais recu).
              LienPied(
                cibleReduite: true,
                accent: true,
                cle: const ValueKey<String>('connexion-probleme'),
                libelle: t.connexion.probleme,
                onPress: _versRecuperation,
              ),
              LienPied(
                cibleReduite: true,
                accent: true,
                cle: const ValueKey<String>('connexion-appareil-eleve-aide'),
                libelle: t.connexion.appareilEleveAide,
                onPress: () => unawaited(_entreeEleve()),
              ),
            ],
            // AUDIT-FAMILLE-1 (22/11/2026) : une sortie pour qui n'arrive pas
            // a entrer, avec l'adresse d'aide lue sur le serveur.
            const AideEntree(),
            Ecart.vSm,
            // Sur une ligne quand elle tient ; a texte agrandi, le second lien
            // passe dessous plutot que de deborder.
            Wrap(
              spacing: AppSpacing.lg,
              alignment: WrapAlignment.center,
              children: <Widget>[
                LienPied(
                  cibleReduite: true,
                  libelle: t.juridique.titre,
                  onPress: () => GoRouter.of(context).push(Routes.juridique),
                ),
                // Le consentement (pilote, 03/11/2026, voie a) : la page de
                // confidentialite, ou ira la phrase sur la verification de
                // securite une fois validee par le directeur.
                LienPied(
                  cibleReduite: true,
                  cle: const ValueKey<String>('connexion-confidentialite'),
                  libelle: t.juridique.confidentialite.titre,
                  onPress: () =>
                      GoRouter.of(context)
                          .push(TexteJuridique.confidentialite.chemin),
                ),
              ],
            ),
          ],
        ),
        // Hors production seulement : sans lanceur, rien. La constante retire
        // le bouton du paquet de production (NETTOYAGE-1).
        if (Env.demoCompilee) const EntreeDemonstration(),
      ],
    );
  }
}

class _Saisie extends StatelessWidget {
  const _Saisie({
    required this.bureau,
    required this.pli,
    required this.integre,
    required this.lienAilleurs,
    required this.controle,
    required this.courriel,
    required this.motDePasse,
    required this.demo,
    required this.mode,
    required this.candidat,
    required this.codeDansAdresse,
    required this.code,
    required this.codeOuvert,
    required this.onOuvrirCode,
    required this.onMode,
    required this.reponsesGardees,
    required this.onRevoirReponses,
    required this.erreur,
    this.reessayer = false,
    required this.envoi,
    this.googleEnCours = false,
    required this.onChanged,
    required this.onSoumettre,
    required this.onGoogle,
    required this.onEleve,
    required this.onProbleme,
  });

  /// Vrai dans le volet du formulaire sur ordinateur : boutons a la largeur
  /// de leur contenu, au bord de fin.
  final bool bureau;

  /// ENTREE-PRAXIS : la cle du dernier bouton du premier ecran.
  final GlobalKey pli;

  /// Vrai dans le navigateur d'une application (Facebook, Instagram) :
  /// bandeau « Restez sur cette page », ni Google ni « lien ».
  final bool integre;

  /// FN-111 : le lien de connexion a ete ouvert sur un autre appareil ou dans
  /// un autre navigateur ; la page le dit avant tout le reste.
  final bool lienAilleurs;

  /// Le controle anti-robot, ou nul (aucun controle : l'ecran d'avant).
  final Widget? controle;
  final VoidCallback onProbleme;
  final TextEditingController courriel;
  final TextEditingController motDePasse;
  final bool demo;
  final ModeConnexion mode;

  /// PE-A2 : arrivee par le lien d'invitation d'un candidat enseignant.
  final bool candidat;

  /// Le code d'invitation que l'adresse porte deja, ou nul.
  final String? codeDansAdresse;

  /// Le champ du code saisi, quand l'adresse n'en porte pas.
  final TextEditingController code;
  final bool codeOuvert;
  final VoidCallback onOuvrirCode;
  final ValueChanged<ModeConnexion> onMode;

  /// Vrai quand le questionnaire est deja rempli sur cet appareil : en
  /// creation, l'ecran le dit et propose de revoir les reponses.
  final bool reponsesGardees;
  final VoidCallback onRevoirReponses;
  final String? erreur;

  /// ENTREE-PRAXIS (maquette) : l'envoi vient d'echouer pour une cause qui
  /// ne tient pas a l'adresse (serveur, reseau) : le bouton dit « Réessayer ».
  final bool reessayer;
  final bool envoi;

  /// H11 (directeur, 18/12/2026) : la connexion avec Google est demandee ; le
  /// bouton attend (anneau, inactif) jusqu'au depart de la page, ou jusqu'a
  /// l'echec.
  final bool googleEnCours;
  final VoidCallback onChanged;
  final VoidCallback onSoumettre;
  final VoidCallback onGoogle;
  final VoidCallback onEleve;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    // Lu au rendu : chaque frappe reconstruit l'ecran (onChanged).
    final CheminConnexion chemin = cheminConnexion(
      demo: demo,
      courriel: courriel.text,
      motDePasse: motDePasse.text,
    );
    final bool versLien = chemin == CheminConnexion.lien;
    final bool creation = mode == ModeConnexion.creation;
    // CONNEXION-UX (directeur, 03/11/2026) : l'entree de l'eleve devient
    // un bouton, a cote de Google (avant lui dans le sens de lecture) ;
    // la feuille qui s'ouvre explique le code. L4 : en creation, elle
    // s'efface (reservee aux comptes existants).
    final Widget? eleve = demo || creation
        ? null
        : ActionPrincipale(
            key: const ValueKey<String>('connexion-appareil-eleve'),
            libelle: t.connexion.appareilEleve,
            onPress: onEleve,
            niveau: NiveauAction.secondaire,
            // Le meme filet que Google, juste au-dessus.
            filetPale: true,
            pleineLargeur: true,
            margeHorizontaleReduite: true,
            libelleReduit: false,
            prefixe: Icon(AppIcons.enfant.repos, size: AppSpacing.xl),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Demande du directeur (01/11/2026) : une session coupee par le
        // serveur (deux connexions, un autre compte ouvert ici) se dit.
        ValueListenableBuilder<bool>(
          valueListenable: sessionTermineeParLeServeur,
          builder: (BuildContext _, bool terminee, Widget? _) => terminee
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(
                    bottom: AppSpacing.lg,
                  ),
                  // ENTREE-PRAXIS : l'encart lavande de la maquette, une
                  // information sans faute (et non un avertissement ambre).
                  child: BandeauAttention(
                    titre: t.connexion.sessionTermineeTitre,
                    message: t.connexion.sessionTermineePhrase,
                    ton: TonEtat.accent,
                  ),
                )
              : const SizedBox.shrink(),
        ),
        if (integre && versLien)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.lg),
            child: BandeauAttention(
              key: ConnexionPage.cleIntegreAvant,
              titre: t.connexion.integre.avantTitre,
              message: t.connexion.integre.avantPhraseConnexion,
            ),
          ),
        // FN-111 (31/10/2026) : sans ce bandeau, la personne arrivait ici
        // sans un mot, et croyait le lien casse.
        if (lienAilleurs)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.lg),
            child: BandeauAttention(
              key: const ValueKey<String>('connexion-lien-ailleurs'),
              titre: t.connexion.lienAilleursTitre,
              message: t.connexion.lienAilleursPhrase,
            ),
          ),
        Text(
          candidat
              ? t.connexion.candidat.titre
              : creation
              ? t.connexion.titreCreation
              : t.connexion.titre,
          key: const ValueKey<String>('connexion-titre'),
          style: textes.headlineMedium,
        ),
        // PE-A2 (20/11/2026) : la personne venue par l'invitation de
        // l'academie sait ou elle est et ce qu'elle doit faire. L'adresse
        // n'est pas preremplie : le serveur ne la rend pas (reponse uniforme
        // de `invitation-compte`), on ne l'invente pas.
        if (candidat) ...<Widget>[
          Ecart.vMd,
          Text(
            t.connexion.candidat.phrase,
            key: const ValueKey<String>('connexion-candidat-phrase'),
            style: palette.inkMuted.applyTo(
              textes.bodyLarge ?? const TextStyle(),
            ),
          ),
        ],
        // CONNEXION-UX (directeur, 03/11/2026) : la page est simple ; la
        // phrase d'introduction ne reste qu'en demonstration (hors
        // production), ou elle dit qu'aucun lien ne part.
        if (!versLien) ...<Widget>[
          Ecart.vMd,
          Text(
            t.connexion.introDemo,
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
        Ecart.vXl,
        // PE-A2 : une seule action pour le candidat invite ; ni « J'ai deja
        // un compte », ni questionnaire des familles.
        if (!candidat)
          // L4 : deux chemins distincts, choisis avant de saisir. Plus petits
          // (CONNEXION-UX) : le registre de legende. CONNEXION-ALIGN
          // (04/11/2026) : « petits » veut dire un texte plus petit, jamais plus
          // etroits ; les onglets ont la largeur du champ.
          Theme(
            data: Theme.of(context).copyWith(
              textTheme: textes.copyWith(labelLarge: textes.labelMedium),
            ),
            child: ControleSegmente<ModeConnexion>(
              key: const ValueKey<String>('connexion-mode'),
              dense: true,
              // ENTREE-PRAXIS : la piste a la forme du champ (coins de 16,
              // meme aplat creux), et non celle d'une pilule.
              rectangle: true,
              segments: <Segment<ModeConnexion>>[
                Segment<ModeConnexion>(
                  valeur: ModeConnexion.connexion,
                  libelle: t.connexion.modeConnexion,
                ),
                Segment<ModeConnexion>(
                  valeur: ModeConnexion.creation,
                  libelle: t.connexion.modeCreation,
                ),
              ],
              valeur: mode,
              onChange: onMode,
            ),
          ),
        if (creation && reponsesGardees) ...<Widget>[
          Ecart.vLg,
          Semantics(
            liveRegion: true,
            child: Text(
              t.inscription.questionnaire.acces.reponsesGardees,
              key: const ValueKey<String>('connexion-reponses-gardees'),
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
          LienEntree(
            cle: const ValueKey<String>('connexion-revoir-reponses'),
            libelle: t.connexion.revoirReponses,
            onPress: onRevoirReponses,
          ),
        ],
        Ecart.vXl,
        ChampEntree(
          cle: 'connexion-courriel',
          // ENTREE-PRAXIS : sur la carte, dans le theme de la page.
          surCarte: true,
          etiquette: t.connexion.courriel,
          indice: t.connexion.courrielIndice,
          controleur: courriel,
          erreur: erreur,
          onChanged: onChanged,
          onSoumettre: demo ? null : onSoumettre,
          clavier: TextInputType.emailAddress,
          autofill: const <String>[AutofillHints.email],
        ),
        // PE-A8 (retours terrain R25) : « Vouliez-vous dire gmail.com ? »,
        // une proposition qui s'accepte d'un toucher et ne bloque rien.
        PropositionCourriel(controleur: courriel, onAccepte: onChanged),
        // INVITATION-ENSEIGNANT-REPARE : le code d'invitation a une place. Pris
        // dans l'adresse, il se dit ; sinon un lien ouvre son champ.
        if (creation && codeDansAdresse != null) ...<Widget>[
          Ecart.vSm,
          Text(
            t.connexion.codeInvitationReconnu(
              code: codeDansAdresse!.trim().toUpperCase(),
            ),
            key: const ValueKey<String>('connexion-code-reconnu'),
            style: palette.inkMuted.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
        ] else if (creation && codeOuvert) ...<Widget>[
          Ecart.vMd,
          ChampEntree(
            cle: 'connexion-code-invitation',
            etiquette: t.connexion.codeInvitation,
            indice: t.connexion.codeInvitationIndice,
            controleur: code,
            erreur: null,
            onChanged: onChanged,
            onSoumettre: demo ? null : onSoumettre,
            clavier: TextInputType.text,
            autofill: const <String>[],
          ),
        ] else if (creation) ...<Widget>[
          Ecart.vSm,
          LienFleche(
            key: const ValueKey<String>('connexion-code-lien'),
            libelle: t.connexion.avoirCodeInvitation,
            onPress: onOuvrirCode,
            alignerEnDebut: true,
          ),
        ],
        if (demo) ...<Widget>[
          Ecart.vMd,
          ChampEntree(
            cle: 'connexion-mot-de-passe',
            etiquette: t.connexion.motDePasseDemo,
            indice: null,
            controleur: motDePasse,
            erreur: null,
            onChanged: onChanged,
            onSoumettre: onSoumettre,
            clavier: TextInputType.text,
            autofill: const <String>[AutofillHints.password],
            masque: true,
          ),
        ],
        // ANTI-ROBOT : le controle se pose juste sous le bouton principal, pas
        // entre le champ et lui (CAPTCHA-PLACE) ; il ne prend de place que
        // s'il se montre (CONNEXION-UX).
        Ecart.vLg,
        // CONNEXION-ALIGN (04/11/2026) : les boutons ont ensemble la largeur
        // du champ ([ActionsEntree]). Le parcours de demonstration n'ouvre pas
        // Google : un chemin reel vers un vrai compte.
        ActionsEntree(
          bureau: bureau,
          // ENTREE-PRAXIS : les boutons l'un sous l'autre (maquette).
          empile: true,
          sousPrincipale: controle,
          principale: ActionPrincipale(
            libelle: !versLien
                ? t.connexion.entrerDemo
                : reessayer
                ? t.commun.reessayer
                : integre
                ? t.connexion.integre.recevoirCode
                : creation
                ? t.connexion.envoyerLienCreation
                : t.connexion.envoyerLien,
            onPress: onSoumettre,
            enCours: envoi,
            // ENTREE-PRAXIS (maquette, pilote 20/11) : pendant l'envoi, le
            // bouton reste plein et violet et dit « Envoi du lien… ».
            libelleAttente: !versLien
                ? null
                : integre
                ? t.connexion.integre.envoiCode
                : t.connexion.envoiEnCours,
            // Sur la marque, l'aplat blanc a encre violette ; sur le volet
            // caramel, le violet a encre blanche (fiche, sections 3 et 4).
            affirmee: true,
            pleineLargeur: true,
            margeHorizontaleReduite: true,
            // Texte reduit seulement quand le bouton partage sa rangee
            // (ordinateur, ou creation sur telephone) ; seul en pleine
            // largeur sur telephone, il garde son texte (garde-cap, 04/11).
            libelleReduit: false,
          ),
          // Google refuse la connexion depuis le navigateur d'une
          // application : le bouton n'est pas rendu la ou il ne peut pas
          // aboutir.
          secondaire: demo
              ? null
              : integre
              ? (eleve == null ? null : KeyedSubtree(key: pli, child: eleve))
              : ActionPrincipale(
                  key: pli,
                  libelle: t.connexion.avecGoogle,
                  onPress: onGoogle,
                  // H11 : la connexion est sensible (DECISION-FLUIDITE §1) :
                  // le bouton attend, un second appui ne relance rien.
                  enCours: googleEnCours,
                  niveau: NiveauAction.secondaire,
                  // ENTREE-PRAXIS : le filet pale de la maquette.
                  filetPale: true,
                  pleineLargeur: true,
                  margeHorizontaleReduite: true,
                  // ENTREE-PRAXIS : les boutons sont empiles, chacun a la
                  // largeur du champ : le libelle garde son corps (maquette).
                  libelleReduit: false,
                  // Une marque tierce se montre, elle ne se decrit pas : le
                  // logo est ce que l'usager cherche des yeux avant de lire
                  // le libelle. Sur le violet du telephone, pose sur un disque
                  // blanc (pilote, 04/11/2026, comme le questionnaire).
                  prefixe: bureau
                      ? const LogoGoogle()
                      : const _LogoGoogleSurBlanc(),
                ),
          // Dans le navigateur d'une application, l'entree de l'eleve prend
          // la place de Google (sans action secondaire, [ActionsEntree] ne
          // pose pas la tierce).
          tierce: integre ? null : eleve,
        ),
      ],
    );
  }
}

class _LienEnvoye extends StatelessWidget {
  const _LienEnvoye({
    required this.pli,
    required this.integre,
    required this.controle,
    required this.courriel,
    required this.renvoi,
    required this.renvoye,
    required this.erreurRenvoi,
    required this.onRenvoyer,
    required this.onChangerAdresse,
    required this.onProbleme,
  });

  /// ENTREE-PRAXIS : la cle du dernier bouton du premier ecran.
  final GlobalKey pli;

  /// Vrai dans le navigateur d'une application : la regle, puis le code.
  final bool integre;

  /// Le controle anti-robot, ou nul (aucun controle : l'ecran d'avant).
  final Widget? controle;
  final String courriel;
  final bool renvoi;
  final bool renvoye;
  final String? erreurRenvoi;
  final VoidCallback onRenvoyer;
  final VoidCallback onChangerAdresse;
  final VoidCallback onProbleme;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          integre ? t.connexion.integre.codeEnvoye : t.connexion.lienEnvoye,
          style: textes.headlineMedium,
        ),
        Ecart.vMd,
        Semantics(
          liveRegion: true,
          child: Text(
            switch ((integre, renvoye)) {
              (true, true) => t.connexion.integre.renvoyeCode(
                courriel: courriel,
              ),
              (true, false) => t.connexion.integre.envoyeDetail(
                courriel: courriel,
              ),
              (false, true) => t.connexion.renvoye(courriel: courriel),
              (false, false) => t.connexion.lienEnvoyeDetail(
                courriel: courriel,
              ),
            },
            key: const ValueKey<String>('connexion-envoye-detail'),
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ),
        if (erreurRenvoi != null) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              erreurRenvoi!,
              key: const ValueKey<String>('connexion-erreur-renvoi'),
              // E2 : l'encre d'alerte du produit, pas celle de Material.
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
        // ONBOARDING-BOUCLE (14/11/2026) : le code du message, saisi dans ce
        // navigateur, ouvre la session meme si le lien s'ouvre ailleurs.
        if (integre) ...<Widget>[
          Ecart.vLg,
          BandeauAttention(
            key: ConnexionPage.cleIntegreApres,
            titre: t.connexion.integre.apresTitre,
            message: t.connexion.integre.apresPhraseConnexion,
          ),
        ],
        Ecart.vXl,
        SaisieCodeCourriel(
          courriel: courriel,
          surCarte: true,
          codeSeul: integre,
        ),
        Ecart.vXxl,
        // ALIGN-RENVOI (04/11/2026) : le bouton seul a la largeur du champ,
        // sur ordinateur comme sur telephone (meme regle que CONNEXION-ALIGN).
        KeyedSubtree(
          key: pli,
          child: ActionPrincipale(
            key: const ValueKey<String>('connexion-renvoyer'),
            libelle: integre
                ? t.connexion.integre.renvoyerCode
                : t.connexion.renvoyer,
            onPress: onRenvoyer,
            enCours: renvoi,
            niveau: NiveauAction.secondaire,
            pleineLargeur: true,
          ),
        ),
        // CAPTCHA-PLACE : la case se pose juste sous le bouton.
        ?controle,
        Ecart.vLg,
        LienEntree(
          libelle: t.connexion.changerAdresse,
          onPress: onChangerAdresse,
        ),
        LienEntree(libelle: t.connexion.probleme, onPress: onProbleme),
      ],
    );
  }
}

/// Le logo Google pose sur un disque blanc, sur la surface de marque du
/// telephone : sur le violet, ses couleurs officielles (bleu, rouge) se
/// fondaient dans le fond (pilote et garde-cap, 04/11/2026, meme traitement
/// que la fin du questionnaire). Le disque prend le blanc de la palette de la
/// marque (`surfacePrimary`) ; le logo reste tel quel. Sur le parchemin de
/// l'ordinateur, le logo se pose seul.
class _LogoGoogleSurBlanc extends StatelessWidget {
  const _LogoGoogleSurBlanc();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppPalette.of(context).surfacePrimary.background,
      shape: BoxShape.circle,
    ),
    child: const Padding(
      padding: EdgeInsets.all(AppSpacing.xs),
      child: LogoGoogle(taille: 18),
    ),
  );
}
