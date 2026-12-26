import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/appairage/code_local.dart';
import '../../core/appairage/profils_locaux.dart';
import '../../core/appairage/service_enfant.dart';
import '../../core/cache/secure/stockage_securise.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/etat_routeur_sur.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pin_pad.dart';
import '../../core/widgets/pressable.dart';
import '../connexion/ordre_entree.dart'
    show
        adresseConnexionDemandee,
        oublierAppareilDEleve,
        parametreModeConnexion;
import 'saisie_code_page.dart';

enum MomentConnexionEleve {
  /// On regarde ce que cet appareil connait deja.
  chargement,

  /// Aucun profil au depart : la saisie du code vit sur sa propre route
  /// (`/connexion/eleve/code`) et l'ecran y renvoie.
  saisieCode,

  /// Des profils existent : l'eleve choisit le sien.
  choixProfil,

  /// Plus aucun profil apres un retrait : l'ecran le dit et propose un code.
  vide,

  /// Premier usage d'un profil sur cet appareil : il choisit son code.
  creationCode,

  /// Il confirme le code qu'il vient de choisir.
  confirmationCode,

  /// Le profil a deja un code : il le saisit.
  saisieCodePersonnel,

  /// Code bon : la connexion s'ouvre (reseau).
  ouverture,
}

/// Largeur de la colonne du choix des profils : quatre cartes de 180 de large
/// tiennent sur une rangee (maquette `famille/eleve.html`).
const double _largeurChoix = 800;

/// Largeur de la colonne du code : le pave reste un pave, jamais etire.
const double _largeurCode = 480;

/// **Choix du profil, puis code personnel.** Sur un appareil deja connecte,
/// l'eleve voit les profils que cet appareil connait, touche le sien, puis
/// saisit son code. « Ajouter un profil sur cet appareil » mene a la saisie
/// d'un nouveau code : un deuxieme eleve peut ainsi utiliser la meme tablette
/// (C05 3.1 point 2).
///
/// Le code personnel se cree ici, juste apres la connexion de l'appareil, puis
/// la connexion s'ouvre aussitot (sans le redemander). **Il n'est jamais
/// transmis** : la comparaison est locale, et
/// `test/appairage/code_local_test.dart` relit cette source pour le verifier.
///
/// Les erreurs du pave sont toutes dites : code faux (sous les pastilles), deux
/// codes differents, appareil retire par le tuteur (le profil est alors oublie
/// sur cet appareil), pas de reseau, trop d'essais, echec general (C05 3.1
/// point 3). Pendant l'ouverture, le pave est fige et l'attente dite, bornee
/// par [delaiOuverture] : au-dela, le pave et le retour reviennent.
class EleveConnexionPage extends ConsumerStatefulWidget {
  /// Cree l'ecran de connexion de l'eleve.
  const EleveConnexionPage({super.key});

  /// La cle de la carte d'un profil.
  static Key carteKey(String profilId) =>
      ValueKey<String>('eleve-connexion-profil-$profilId');

  /// La cle de la colonne centree du choix et du code.
  static const Key colonneKey = ValueKey<String>('eleve-connexion-colonne');

  /// La cle de la carte « Ajouter un profil sur cet appareil ».
  static const Key ajouterKey = ValueKey<String>('eleve-connexion-ajouter');

  /// La cle du lien « Changer de profil » du code.
  static const Key changerProfilKey = ValueKey<String>(
    'eleve-connexion-changer-profil',
  );

  /// La cle du lien « Je suis le tuteur ».
  static const Key tuteurKey = ValueKey<String>('eleve-connexion-tuteur');

  /// La cle du message d'erreur du moment courant.
  static const Key messageKey = ValueKey<String>('eleve-connexion-message');

  /// Attente maximale de l'ouverture de la connexion (fonction Edge puis
  /// `verifyOTP`) : au-dela, le pave revient avec le message d'echec.
  static const Duration delaiOuverture = Duration(seconds: 20);

  @override
  ConsumerState<EleveConnexionPage> createState() => _EleveConnexionPageState();
}

class _EleveConnexionPageState extends ConsumerState<EleveConnexionPage> {
  MomentConnexionEleve _moment = MomentConnexionEleve.chargement;
  List<ProfilLocal> _profils = const <ProfilLocal>[];
  ProfilLocal? _choisi;
  String? _premierEssai;
  bool _erreurCode = false;
  String? _message;
  bool _aideOubli = false;

  @override
  void initState() {
    super.initState();
    unawaited(_charger());
  }

  GoRouter? get _routeur => GoRouter.maybeOf(context);

  /// Le profil que la saisie ou le scanner vient de connecter, passe en
  /// `extra` (jamais dans l'adresse). Absent hors de ce parcours.
  ProfilLocal? _profilQuiArrive() {
    try {
      final Object? extra = etatRouteurSur(context)?.extra;
      return extra is ProfilLocal ? extra : null;
    } on Object {
      return null;
    }
  }

  /// La saisie d'un code, dont le retour revient ici quand des profils
  /// existent (`?depuis=profils`, parametre non sensible).
  void _versSaisie({bool depuisProfils = false}) {
    _routeur?.go(
      depuisProfils
          ? Uri(
              path: Routes.connexionEleveCode,
              queryParameters: <String, String>{'depuis': 'profils'},
            ).toString()
          : Routes.connexionEleveCode,
    );
  }

  /// Les profils par prenom, dans un sens explicite (la base locale n'en
  /// garantit aucun).
  static List<ProfilLocal> _trier(List<ProfilLocal> profils) =>
      <ProfilLocal>[...profils]..sort((ProfilLocal a, ProfilLocal b) {
        final int parPrenom = a.prenom.toLowerCase().compareTo(
          b.prenom.toLowerCase(),
        );
        return parPrenom != 0 ? parPrenom : a.id.compareTo(b.id);
      });

  /// Ce que cet appareil connait deja, quand il sait le dire.
  ///
  /// **Un echec ici ne bloque pas l'entree** : la memoire des profils est un
  /// confort, pas une condition. Sans elle, on demande un code, ce qui est
  /// l'etat d'un appareil jamais connecte (sur le web, la base locale depend
  /// de deux fichiers servis a la racine ; leur absence laissait l'ecran sur
  /// un chargement sans fin).
  Future<void> _charger() async {
    List<ProfilLocal> profils = const <ProfilLocal>[];
    try {
      profils = await ref.read(profilsLocauxProvider).lister();
    } on Object {
      profils = const <ProfilLocal>[];
    }
    if (!mounted) {
      return;
    }

    // Arrivee depuis la saisie ou le scanner (`connecterCetAppareil`) : le
    // jeton est deja range, on passe droit au code personnel de ce profil,
    // meme si la base locale n'a pas pu le retenir.
    final ProfilLocal? arrive = _profilQuiArrive();
    if (arrive != null) {
      if (!profils.any((ProfilLocal p) => p.id == arrive.id)) {
        profils = <ProfilLocal>[...profils, arrive];
      }
      setState(() => _profils = _trier(profils));
      await _choisirProfil(arrive, arrive: true);
      return;
    }

    setState(() {
      _profils = _trier(profils);
      _moment = profils.isEmpty
          ? MomentConnexionEleve.saisieCode
          : MomentConnexionEleve.choixProfil;
    });
    if (profils.isEmpty) {
      oublierAppareilDEleve();
      _versSaisie();
    }
  }

  /// [arrive] : le code du parent vient d'etre donne sur cet appareil.
  Future<void> _choisirProfil(ProfilLocal profil, {bool arrive = false}) async {
    final StockageSecurise coffre = ref.read(stockageSecuriseProvider);
    String? empreinte;
    try {
      empreinte = await coffre.empreintePin(profil.id);
    } on Object catch (erreur) {
      // Un nouveau code personnel ne se choisit qu'apres un code du parent :
      // sinon un frere entrerait a la place de l'eleve.
      if (!arrive) {
        if (erreur is CodePersonnelIllisible) {
          await _oublier(
            profil,
            message: t.eleveConnexion.profils.jetonAbsent(
              dePrenom: deDevant(profil.prenom),
            ),
          );
        } else if (mounted) {
          _versChoix(message: t.eleveConnexion.pin.echec);
        }
        return;
      }
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _choisi = profil;
      _erreurCode = false;
      _premierEssai = null;
      _message = null;
      _aideOubli = false;
      _moment = empreinte == null
          ? MomentConnexionEleve.creationCode
          : MomentConnexionEleve.saisieCodePersonnel;
    });
  }

  /// Retour au choix des profils (ou a la connexion s'il n'y en a plus).
  void _versChoix({String? message}) {
    setState(() {
      _choisi = null;
      _premierEssai = null;
      _erreurCode = false;
      _aideOubli = false;
      _message = message;
      _moment = _profils.isEmpty
          ? MomentConnexionEleve.vide
          : MomentConnexionEleve.choixProfil;
    });
  }

  void _retour() {
    switch (_moment) {
      case MomentConnexionEleve.creationCode:
      case MomentConnexionEleve.confirmationCode:
      case MomentConnexionEleve.saisieCodePersonnel:
        _versChoix();
      case MomentConnexionEleve.ouverture:
        // L'ouverture est en vol : on ne quitte pas au milieu.
        break;
      case MomentConnexionEleve.chargement:
      case MomentConnexionEleve.saisieCode:
      case MomentConnexionEleve.choixProfil:
      case MomentConnexionEleve.vide:
        _versTuteur();
    }
  }

  /// La connexion du tuteur, demandee expressement : sur l'appareil d'un
  /// eleve, `/connexion` seule ramenerait ici. La page qu'un adulte voulait
  /// ouvrir (`retour`) le suit.
  void _versTuteur() {
    String? retour;
    try {
      retour = parametreRouteurSur(context, 'retour');
    } on Object {
      retour = null;
    }
    final String? destination = cheminRetourValide(retour);
    _routeur?.go(
      destination == null
          ? adresseConnexionDemandee
          : Uri(
              path: Routes.connexion,
              queryParameters: <String, String>{
                'mode': parametreModeConnexion,
                'retour': destination,
              },
            ).toString(),
    );
  }

  Future<void> _creerCode(String saisie) async {
    final ProfilLocal? profil = _choisi;
    if (profil == null) {
      return;
    }
    if (_moment == MomentConnexionEleve.creationCode) {
      setState(() {
        _premierEssai = saisie;
        _message = null;
        _moment = MomentConnexionEleve.confirmationCode;
      });
      return;
    }
    if (_premierEssai != saisie) {
      setState(() {
        _premierEssai = null;
        _message = t.eleveConnexion.pin.different;
        _moment = MomentConnexionEleve.creationCode;
      });
      return;
    }

    // `sceller` produit un sel et une empreinte : le code lui-meme n'est ecrit
    // nulle part, pas meme dans le coffre.
    try {
      await ref
          .read(stockageSecuriseProvider)
          .enregistrerEmpreintePin(profil.id, CodeLocal.sceller(saisie));
    } on Object {
      if (mounted) {
        setState(() {
          _premierEssai = null;
          _message = t.eleveConnexion.pin.echec;
          _moment = MomentConnexionEleve.creationCode;
        });
      }
      return;
    }
    _premierEssai = null;
    // Le code vient d'etre choisi deux fois : la connexion s'ouvre aussitot,
    // sans le redemander.
    await _ouvrir(profil);
  }

  Future<void> _verifierCode(String saisie) async {
    final ProfilLocal? profil = _choisi;
    if (profil == null) {
      return;
    }
    final StockageSecurise coffre = ref.read(stockageSecuriseProvider);
    final String? scelle;
    try {
      scelle = await coffre.empreintePin(profil.id);
    } on Object {
      if (mounted) {
        setState(() => _message = t.eleveConnexion.pin.echec);
      }
      return;
    }

    // La comparaison est LOCALE : aucun appel reseau ne recoit la saisie.
    if (!CodeLocal.correspond(saisie, scelle)) {
      if (mounted) {
        setState(() {
          _erreurCode = true;
          _message = null;
        });
      }
      return;
    }
    await _ouvrir(profil);
  }

  /// Ouvre la connexion par le jeton d'appareil de [profil].
  Future<void> _ouvrir(ProfilLocal profil) async {
    final StockageSecurise coffre = ref.read(stockageSecuriseProvider);
    if (!mounted) {
      return;
    }
    setState(() {
      _erreurCode = false;
      _message = null;
      _moment = MomentConnexionEleve.ouverture;
    });

    // La lecture du coffre peut echouer : le pave revient, avec le message
    // d'echec, au lieu de rester fige sur « Connexion en cours ».
    final String? jeton;
    try {
      jeton = await coffre.jetonAppareil(profil.id);
    } on Object {
      if (mounted) {
        setState(() {
          _moment = MomentConnexionEleve.saisieCodePersonnel;
          _message = t.eleveConnexion.pin.echec;
        });
      }
      return;
    }
    if (jeton == null) {
      // Le jeton n'est plus sur cet appareil (coffre vide, sauvegarde
      // restauree) : rien ne dit que le tuteur l'a retire, l'ecran ne
      // l'affirme donc pas.
      await _oublier(
        profil,
        message: t.eleveConnexion.profils.jetonAbsent(
          dePrenom: deDevant(profil.prenom),
        ),
      );
      return;
    }
    try {
      // Borne : sans reponse du serveur, le pave revient avec le message
      // d'echec au lieu d'une attente sans issue.
      await ref
          .read(serviceEnfantProvider)
          .ouvrirSession(jeton)
          .timeout(EleveConnexionPage.delaiOuverture);
      // Succes : le routeur quitte `/connexion` des que la session est la.
    } on Object catch (erreur) {
      final MotifRefusAppairage motif = MotifRefusAppairage.depuis(erreur);
      if (motif == MotifRefusAppairage.revoque) {
        await _oublier(
          profil,
          message: t.eleveConnexion.profils.retire(prenom: profil.prenom),
        );
        return;
      }
      if (!mounted) {
        return;
      }
      final p = t.eleveConnexion.pin;
      setState(() {
        _moment = MomentConnexionEleve.saisieCodePersonnel;
        _message = switch (motif) {
          MotifRefusAppairage.horsLigne => p.horsLigne,
          MotifRefusAppairage.tropDEssais => p.tropDEssais,
          _ => p.echec,
        };
      });
    }
  }

  /// [profil] ne peut plus se connecter depuis cet appareil (le serveur dit
  /// l'appareil retire, ou son jeton n'est plus dans le coffre) : le profil,
  /// son jeton et l'empreinte de son code quittent cet appareil, et l'ecran
  /// dit [message], propre a chaque cause.
  Future<void> _oublier(ProfilLocal profil, {required String message}) async {
    final StockageSecurise coffre = ref.read(stockageSecuriseProvider);
    try {
      await ref.read(profilsLocauxProvider).oublier(profil.id);
      await coffre.oublierAppareil(profil.id);
      await coffre.effacerEmpreintePin(profil.id);
    } on Object {
      // Au pire, le profil reapparaitra et le serveur refusera encore.
    }
    if (!mounted) {
      return;
    }
    _profils = _profils.where((ProfilLocal p) => p.id != profil.id).toList();
    if (_profils.isEmpty) oublierAppareilDEleve();
    _versChoix(message: message);
  }

  @override
  Widget build(BuildContext context) {
    final ProfilLocal? choisi = _choisi;
    final String? titre = switch (_moment) {
      MomentConnexionEleve.choixProfil => t.eleveConnexion.choisirProfil,
      MomentConnexionEleve.creationCode ||
      MomentConnexionEleve.confirmationCode ||
      MomentConnexionEleve.saisieCodePersonnel ||
      MomentConnexionEleve.ouverture =>
        choisi == null
            ? null
            : t.eleveConnexion.pin.bonjour(prenom: choisi.prenom),
      _ => null,
    };

    final Widget contenu = switch (_moment) {
      MomentConnexionEleve.chargement || MomentConnexionEleve.saisieCode =>
        Center(child: Text(t.commun.chargement)),
      MomentConnexionEleve.choixProfil => _ChoixProfil(
        titre: t.eleveConnexion.choisirProfil,
        profils: _profils,
        message: _message,
        onProfil: (ProfilLocal p) => unawaited(_choisirProfil(p)),
        onAjouter: () => _versSaisie(depuisProfils: true),
        onTuteur: _versTuteur,
      ),
      MomentConnexionEleve.vide => EtatSysteme(
        nature: NatureEtat.aucunResultat,
        titre: t.eleveConnexion.profils.videTitre,
        phrase: _message ?? t.eleveConnexion.profils.vide,
        libelleAction: t.eleveConnexion.profils.videAction,
        onAction: _versSaisie,
      ),
      MomentConnexionEleve.creationCode ||
      MomentConnexionEleve.confirmationCode ||
      MomentConnexionEleve.saisieCodePersonnel ||
      MomentConnexionEleve.ouverture => _Pave(
        titre: titre,
        profil: choisi,
        moment: _moment,
        enErreur: _erreurCode,
        message: _message,
        aideOubli: _aideOubli,
        onComplet: (String code) => unawaited(
          _moment == MomentConnexionEleve.saisieCodePersonnel
              ? _verifierCode(code)
              : _creerCode(code),
        ),
        onChangerProfil: _versChoix,
        onOubli: () => setState(() => _aideOubli = !_aideOubli),
        // Le nouveau code d'appairage efface l'ancien code personnel
        // (`connecterCetAppareil`) : l'eleve en choisit un nouveau.
        onNouveauCode: () => _versSaisie(depuisProfils: true),
      ),
    };

    // Le choix du profil et le code se posent **sans carte**, centres, sur
    // toutes les largeurs : un grand titre, des cibles larges, un seul geste a
    // la fois (comme Duolingo ABC et Khan Academy Kids). Le chargement, l'etat
    // vide et les deux autres ecrans de l'appareil (saisie, scanner) gardent
    // leur composition d'avant.
    final bool ecranLibre = switch (_moment) {
      MomentConnexionEleve.choixProfil ||
      MomentConnexionEleve.creationCode ||
      MomentConnexionEleve.confirmationCode ||
      MomentConnexionEleve.saisieCodePersonnel ||
      MomentConnexionEleve.ouverture => true,
      _ => false,
    };
    if (ecranLibre) {
      final bool choix = _moment == MomentConnexionEleve.choixProfil;
      return PageShell(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            key: EleveConnexionPage.colonneKey,
            constraints: BoxConstraints(
              maxWidth: choix ? _largeurChoix : _largeurCode,
            ),
            child: contenu,
          ),
        ),
      );
    }

    // Telephone : a meme la page. Tablette et bureau : le panneau centre
    // commun aux trois taches de l'appareil eleve (saisie, scanner, ici), dont
    // le disque retour et le titre sont alignes sur le panneau (REVUE R-07).
    final bool mobile = AppGabarit.de(context) == Gabarit.mobile;
    final VoidCallback? retour = _moment == MomentConnexionEleve.ouverture
        ? null
        : _retour;
    if (mobile) {
      return PageShell(titre: titre, onRetour: retour, child: contenu);
    }
    return PageShell(
      child: PanneauAppareilEleve(
        titre: titre,
        onRetour: retour,
        child: contenu,
      ),
    );
  }
}

/// Le message d'erreur du moment, annonce des qu'il apparait.
class _Message extends StatelessWidget {
  const _Message(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      texte,
      key: EleveConnexionPage.messageKey,
      textAlign: TextAlign.center,
      style: AppPalette.of(context).inkAlert
          .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
    ),
  );
}

/// Le choix du profil (maquette `famille/eleve.html`, « Qui apprend
/// aujourd'hui ? ») : un titre centre, une phrase, des cartes larges (les
/// profils, puis « Ajouter un profil » en pointille), et en dessous le seul
/// autre chemin, « Je suis le tuteur ». Une rangee de quatre sur bureau, deux
/// sur telephone, une seule a 150 % de texte et plus.
class _ChoixProfil extends StatelessWidget {
  const _ChoixProfil({
    required this.titre,
    required this.profils,
    required this.message,
    required this.onProfil,
    required this.onAjouter,
    required this.onTuteur,
  });

  final String titre;
  final List<ProfilLocal> profils;
  final String? message;
  final void Function(ProfilLocal profil) onProfil;
  final VoidCallback onAjouter;
  final VoidCallback onTuteur;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool pile =
        MediaQuery.textScalerOf(context).scale(1) >=
        AppGabarit.seuilTexteColonne;

    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints contraintes) {
        // Quatre cartes d'au moins 150 de large sur une rangee ; deux sur
        // telephone ; une seule quand le texte est tres agrandi.
        final int place = pile
            ? 1
            : (contraintes.maxWidth / 170).floor().clamp(2, 4);
        final int colonnes = math.min(place, profils.length + 1);
        final List<Widget> cartes = <Widget>[
          for (final ProfilLocal p in profils)
            _CarteProfil(profil: p, onPress: () => onProfil(p)),
          _CarteAjouter(onPress: onAjouter),
        ];
        final List<Widget> rangees = <Widget>[];
        for (int i = 0; i < cartes.length; i += colonnes) {
          rangees.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                // Une rangee incomplete reste centree : jamais une carte
                // collee a un bord avec du vide a cote.
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  for (int j = 0; j < colonnes; j++) ...<Widget>[
                    if (j > 0) Ecart.hLg,
                    Expanded(
                      child: i + j < cartes.length
                          ? cartes[i + j]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                titre,
                textAlign: TextAlign.center,
                style: palette.inkStrong.applyTo(
                  textes.headlineMedium ?? const TextStyle(),
                ),
              ),
            ),
            Ecart.vSm,
            Text(
              t.eleveConnexion.profils.phrase,
              textAlign: TextAlign.center,
              style: palette.inkMuted.applyTo(
                textes.bodyLarge ?? const TextStyle(),
              ),
            ),
            Ecart.vXxl,
            for (int i = 0; i < rangees.length; i++) ...<Widget>[
              if (i > 0) Ecart.vLg,
              rangees[i],
            ],
            if (message != null) ...<Widget>[Ecart.vXl, _Message(message!)],
            Ecart.vXxl,
            Align(
              child: IntrinsicWidth(
                child: ActionPrincipale(
                  key: EleveConnexionPage.tuteurKey,
                  libelle: t.eleveConnexion.profils.tuteur,
                  niveau: NiveauAction.tertiaire,
                  fleche: true,
                  pleineLargeur: false,
                  onPress: onTuteur,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// « Ajouter un profil sur cet appareil » : une carte au contour en
/// pointille, sœur des cartes de profil (meme hauteur, meme cible), avec la
/// legende qui dit d'ou vient le code.
class _CarteAjouter extends StatelessWidget {
  const _CarteAjouter({required this.onPress});

  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final AppMetriques metriques = AppMetriques.of(context);
    return Pressable.selon(
      key: EleveConnexionPage.ajouterKey,
      onPress: onPress,
      libelleSemantique:
          '${t.eleveConnexion.profils.ajouter}. '
          '${t.eleveConnexion.profils.ajouterLegende}',
      respecterCibleTactile: false,
      arrondiFocus: AppRadius.arrondiMd,
      constructeur: (BuildContext contexte, EtatPression etat) => CustomPaint(
        foregroundPainter: _ContourPointille(
          couleur: palette.borderStrong.asBorderSide(width: 2).color,
        ),
        child: Container(
          constraints: BoxConstraints(minHeight: metriques.cibleTactile),
          padding: const EdgeInsets.all(AppSpacing.lg),
          alignment: Alignment.center,
          child: ExcludeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                IconTheme(
                  data: palette.inkMuted.asIconTheme(size: AppSpacing.xxxl),
                  child: Icon(AppIcons.ajouter.repos),
                ),
                Ecart.vSm,
                Text(
                  t.eleveConnexion.profils.ajouter,
                  textAlign: TextAlign.center,
                  style: palette.inkStrong.applyTo(
                    textes.titleSmall ?? const TextStyle(),
                  ),
                ),
                Ecart.vXs,
                Text(
                  t.eleveConnexion.profils.ajouterLegende,
                  textAlign: TextAlign.center,
                  style: palette.inkMuted.applyTo(
                    textes.bodySmall ?? const TextStyle(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Le contour en pointille d'une carte (rayon des cartes, trait de 2).
class _ContourPointille extends CustomPainter {
  const _ContourPointille({required this.couleur});

  final Color couleur;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint trait = Paint()
      ..color = couleur
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final Path contour = Path()
      ..addRRect(AppRadius.arrondiMd.toRRect(Offset.zero & size).deflate(1));
    const double plein = 6;
    const double vide = 5;
    for (final ui.PathMetric mesure in contour.computeMetrics()) {
      double position = 0;
      while (position < mesure.length) {
        canvas.drawPath(
          mesure.extractPath(
            position,
            math.min(position + plein, mesure.length),
          ),
          trait,
        );
        position += plein + vide;
      }
    }
  }

  @override
  bool shouldRepaint(_ContourPointille ancien) => ancien.couleur != couleur;
}

/// La carte d'un profil : l'initiale (ou la photo), le prenom, une grande
/// cible.
class _CarteProfil extends StatelessWidget {
  const _CarteProfil({required this.profil, required this.onPress});

  final ProfilLocal profil;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: EleveConnexionPage.carteKey(profil.id),
      onPress: onPress,
      libelleSemantique: t.eleveConnexion.profils.profilLibelle(
        quePrenom: queDevant(profil.prenom),
      ),
      // Avatar centre, prenom centre dessous sur le meme axe.
      child: Center(
        child: AvatarNom.vertical(
          prenom: profil.prenom,
          diametre: AppAvatar.grand,
          // La couleur du profil, choisie par le tuteur, en fond et en anneau
          // du cercle.
          personneId: profil.id,
          couleurDuProfil: profil.id,
          styleNom: Theme.of(context).textTheme.titleLarge,
        ),
      ),
    );
  }
}

class _Pave extends StatelessWidget {
  const _Pave({
    required this.titre,
    required this.profil,
    required this.moment,
    required this.enErreur,
    required this.message,
    required this.aideOubli,
    required this.onComplet,
    required this.onChangerProfil,
    required this.onOubli,
    required this.onNouveauCode,
  });

  /// « Bonjour Mariam » : le seul nom de l'ecran, sous le portrait.
  final String? titre;
  final ProfilLocal? profil;
  final MomentConnexionEleve moment;
  final bool enErreur;
  final String? message;
  final bool aideOubli;
  final void Function(String code) onComplet;
  final VoidCallback onChangerProfil;
  final VoidCallback onOubli;
  final VoidCallback onNouveauCode;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final p = t.eleveConnexion.pin;
    final bool ouverture = moment == MomentConnexionEleve.ouverture;
    final String? consigne = switch (moment) {
      MomentConnexionEleve.creationCode => p.creer,
      MomentConnexionEleve.confirmationCode => p.confirmer,
      _ => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // « Changer de profil » en haut, au bord de debut, a la place du disque
        // retour et du lien du bas : un seul chemin pour revenir. Il disparait
        // pendant l'ouverture, qu'on ne quitte pas en vol.
        if (!ouverture)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: IntrinsicWidth(
              child: ActionPrincipale(
                key: EleveConnexionPage.changerProfilKey,
                libelle: p.changerProfil,
                niveau: NiveauAction.tertiaire,
                pleineLargeur: false,
                prefixe: Icon(AppIcons.retour.repos),
                onPress: onChangerProfil,
              ),
            ),
          ),
        Ecart.vMd,
        // Avatar centre, « Bonjour Mariam » centre dessous, sur le meme axe :
        // le seul nom de l'ecran.
        if (profil != null)
          Center(
            child: Semantics(
              header: true,
              child: AvatarNom.vertical(
                prenom: profil!.prenom,
                nom: titre,
                diametre: AppAvatar.grand,
                // La photo (source de `PhotoEleve`) et la couleur du profil,
                // comme sur la carte du choix.
                personneId: profil!.id,
                couleurDuProfil: profil!.id,
                styleNom: palette.inkStrong.applyTo(
                  textes.headlineMedium ?? const TextStyle(),
                ),
              ),
            ),
          ),
        // En saisie, le pave porte deja sa consigne parlee (« Entre ton
        // code ») : la repeter au-dessus faisait doublon (planche contre E3).
        if (consigne != null) ...<Widget>[
          Ecart.vSm,
          Text(
            consigne,
            textAlign: TextAlign.center,
            style: palette.inkStrong.applyTo(
              textes.titleMedium ?? const TextStyle(),
            ),
          ),
        ],
        // La phrase reste au second ecran (« Entre-le encore une fois ») : la
        // grille ne change pas de place entre les deux.
        if (moment == MomentConnexionEleve.creationCode ||
            moment == MomentConnexionEleve.confirmationCode) ...<Widget>[
          Ecart.vXs,
          Text(
            p.creerPhrase,
            textAlign: TextAlign.center,
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
        if (message != null) ...<Widget>[Ecart.vMd, _Message(message!)],
        Ecart.vLg,
        if (ouverture)
          Semantics(
            liveRegion: true,
            child: Column(
              children: <Widget>[
                const SizedBox.square(
                  dimension: AppSpacing.xxxl,
                  child: CircularProgressIndicator(),
                ),
                Ecart.vMd,
                Text(p.ouverture, textAlign: TextAlign.center),
              ],
            ),
          )
        else
          // Une cle par moment : la confirmation repart d'un pave vide.
          PinPad(
            key: ValueKey<MomentConnexionEleve>(moment),
            onCodeComplet: onComplet,
            enErreur: enErreur,
            longueur: CodeLocal.longueur,
            // 76 de cote ; 64 sur une fenetre de moins de 840 de haut (un
            // ordinateur de 800) : les quatre rangees tiennent sans defiler.
            coteMax: MediaQuery.sizeOf(context).height < 840 ? 64 : 76,
          ),
        if (!ouverture &&
            moment == MomentConnexionEleve.saisieCodePersonnel) ...<Widget>[
          Ecart.vXl,
          ActionPrincipale(
            libelle: p.oublie,
            niveau: NiveauAction.tertiaire,
            onPress: onOubli,
          ),
          if (aideOubli) ...<Widget>[
            Semantics(
              liveRegion: true,
              child: Text(
                p.oubliePhrase,
                textAlign: TextAlign.center,
                style: palette.inkMuted.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
            ),
            Ecart.vSm,
            ActionPrincipale(
              libelle: p.oublieAction,
              niveau: NiveauAction.secondaire,
              onPress: onNouveauCode,
            ),
            Ecart.vSm,
          ],
        ],
      ],
    );
  }
}
