// C1-FENETRE (directeur, 03/12/2026) : l'avant-salle, de T-20 a T-5.
//
// « Elle doit ouvrir 5 minutes avant. [...] Mais les 20 minutes avant, on ne
// permet pas de rentrer dans la classe, mais tu dois permettre aux
// utilisateurs de tester leur camera et leur micro. Et pour le reste, pour
// attendre, ils peuvent attendre, ou bien tu leur donnes quelque chose a
// faire, comme Praxis, avec des anecdotes. »
//
// L'ecran s'affiche quand le serveur refuse le jeton parce que la salle n'est
// pas encore ouverte (`motif_refus_salle` : `pas_encore_ouverte`, avec l'heure
// d'ouverture du serveur). Il ne parle plus au serveur (consigne 29 du
// directeur, 03/12/2026) : UN calcul de l'heure d'ouverture, puis un minuteur
// local fait apparaitre « Rejoindre la salle », sans recharger. Rien ne se
// connecte a LiveKit avant ce geste : l'attente ne coute rien.
//
// Trois parties : l'heure d'ouverture ; l'essai de la camera et du micro
// (`essai_materiel.dart`, sur l'appareil seulement) ; Praxis et ses conseils
// courts, qui tournent. Une version finale de l'ecran est dessinee par le lot
// D3 : celle-ci reprend les composants existants, sans style nouveau.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/tc_horloge/cadence_seance.dart' show prochaineMinutePleine;
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/menu_actions.dart';
import '../accueil_famille/ancre_horloge_serveur.dart';
import '../candidature/praxis_candidat.dart';
import 'essai_materiel.dart';
import 'preparation_enseignant.dart' show seuilDeuxVolets;

/// Les conseils de Praxis, dans l'ordre ou ils tournent.
///
/// Des faits certains seulement (preparation du cours, et faits etablis sur
/// la memorisation et la revision), a valider par le directeur (PR C1).
///
/// [tutoiement] : l'eleve en Interface guidee est tutoye (mots-rewayah ;
/// revue du pilote, 04/12/2026, point 3).
///
/// [suitLeCours] faux (qui enseigne ou observe) : aucun conseil d'eleve
/// (revue finale du pilote, 04/12/2026, point 3 : les conseils dependent de
/// la capacite, jamais du role) ; seuls ceux qui valent pour lui.
List<String> conseilsAvantSalle({
  bool tutoiement = false,
  bool suitLeCours = true,
}) => suitLeCours
    ? _conseilsEleve(tutoiement: tutoiement)
    : <String>[
        t.avantSalle.conseils.calme,
        t.avantSalle.conseilsEncadrement.ecouteurs,
        t.avantSalle.conseilsEncadrement.lumiere,
        t.avantSalle.conseils.batterie,
      ];

List<String> _conseilsEleve({required bool tutoiement}) => <String>[
  if (tutoiement) ...<String>[
    t.avantSalle.tu.conseils.calme,
    t.avantSalle.tu.conseils.ecouteurs,
    t.avantSalle.tu.conseils.eau,
    t.avantSalle.tu.conseils.posture,
    t.avantSalle.tu.conseils.lumiere,
    t.avantSalle.tu.conseils.batterie,
    t.avantSalle.tu.conseils.page,
  ] else ...<String>[
    t.avantSalle.conseils.calme,
    t.avantSalle.conseils.ecouteurs,
    t.avantSalle.conseils.eau,
    t.avantSalle.conseils.posture,
    t.avantSalle.conseils.lumiere,
    t.avantSalle.conseils.batterie,
    t.avantSalle.conseils.page,
  ],
  t.avantSalle.conseils.chaqueJour,
  t.avantSalle.conseils.voixHaute,
  t.avantSalle.conseils.deMemoire,
  t.avantSalle.conseils.sommeil,
];

/// Ce que l'essai montre.
enum EtatEssai {
  /// Pas encore lance.
  repos,

  /// Camera et micro en cours d'ouverture.
  ouverture,

  /// Ouvert : l'apercu et le niveau.
  ouvert,

  /// Le navigateur refuse l'acces.
  refus,

  /// Aucun micro ne s'ouvre.
  aucunMicro,
}

/// L'avant-salle, a l'heure du SERVEUR (revue adverse, 03/12/2026, point 1).
///
/// [ouvertureUtc] est une heure du serveur ; l'appareil peut avancer ou
/// retarder. L'ecart est celui de l'ancre mesuree
/// ([ancreServeurMesureeProvider] : l'heure du serveur ET l'instant de
/// l'appareil a sa reception, FERMETURE-15 A) ; la salle relit l'ancre en
/// ouvrant l'avant-salle. Tant qu'elle n'est pas mesuree, « Rejoindre la
/// salle » ne s'affiche pas. Sans horloge serveur lisible, l'appareil ne
/// decide jamais : « Demander a entrer », et le serveur accorde ou refuse
/// (revue du pilote, 04/12/2026, point 4).
class AvantSalleAncree extends ConsumerWidget {
  /// Cree l'avant-salle ancree.
  const AvantSalleAncree({
    required this.ouvertureUtc,
    required this.testerMateriel,
    required this.onRejoindre,
    required this.onRetour,
    super.key,
    this.tutoiement = false,
    this.suitLeCours = true,
  });

  /// L'heure d'ouverture, donnee par le serveur.
  final DateTime ouvertureUtc;

  /// Voir [AvantSalle.testerMateriel].
  final bool testerMateriel;

  /// Voir [AvantSalle.onRejoindre].
  final VoidCallback onRejoindre;

  /// Voir [AvantSalle.onRetour].
  final VoidCallback onRetour;

  /// Voir [AvantSalle.tutoiement].
  final bool tutoiement;

  /// Voir [AvantSalle.suitLeCours].
  final bool suitLeCours;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Au retour du reseau, l'heure du serveur est relue (revue du pilote,
    // 04/12/2026, point 4) : une ancre perdue hors ligne revient seule.
    ref.listen<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? avant,
      AsyncValue<bool> apres,
    ) {
      if ((avant?.value ?? false) && apres.value == false) {
        ref.invalidate(ancreServeurMesureeProvider);
      }
    });
    final AsyncValue<AncreServeur?> lue = ref.watch(
      ancreServeurMesureeProvider,
    );
    final bool mesure = !lue.isLoading;
    final AncreServeur? ancre = mesure ? lue.value : null;
    return AvantSalle(
      ouvertureUtc: ouvertureUtc,
      testerMateriel: testerMateriel,
      onRejoindre: onRejoindre,
      onRetour: onRetour,
      horloge: ref.watch(horlogeAppareilProvider),
      ancre: ancre,
      heureSure: ancre != null,
      heureInconnue: mesure && ancre == null,
      tutoiement: tutoiement,
      suitLeCours: suitLeCours,
    );
  }
}

/// L'avant-salle.
class AvantSalle extends ConsumerStatefulWidget {
  /// Cree l'avant-salle.
  const AvantSalle({
    required this.ouvertureUtc,
    required this.testerMateriel,
    required this.onRejoindre,
    required this.onRetour,
    super.key,
    this.horloge = DateTime.now,
    this.ancre,
    this.heureSure = true,
    this.heureInconnue = false,
    this.tutoiement = false,
    this.suitLeCours = true,
  });

  /// L'heure d'ouverture de la salle, donnee par le serveur.
  final DateTime ouvertureUtc;

  /// Faux pour qui entre muet (tuteur qui observe, controle, direction) :
  /// aucune camera ni micro a essayer, aucune permission demandee.
  final bool testerMateriel;

  /// « Rejoindre la salle », a l'ouverture. L'essai est deja ferme.
  final VoidCallback onRejoindre;

  /// Revenir a l'ecran d'ou l'on vient.
  final VoidCallback onRetour;

  /// L'heure de l'appareil (les tests la fixent). Elle n'est jamais comparee
  /// a [ouvertureUtc] : l'instant compare est celui du serveur,
  /// `ancre.a(horloge())`.
  final DateTime Function() horloge;

  /// L'ancre du serveur (revue du pilote, 04/12/2026, point 1 : une seule
  /// voie, `ancre.a()`, comme la Journee, Mes classes et le halo ; jamais un
  /// ecart ajoute a l'horloge). [ouvertureUtc] est une heure du serveur : un
  /// appareil en avance de 3 minutes dirait « ouverte » trop tot, un
  /// appareil en retard ferait rater le debut. `null` : l'heure de
  /// l'appareil, et [heureSure] est faux (aucun bouton n'en depend).
  final AncreServeur? ancre;

  /// Faux tant que l'ecart n'est pas (re)mesure : « Rejoindre la salle » ne
  /// s'affiche pas, meme si l'heure semble passee. Apres un refus
  /// `pas_encore_ouverte` recu alors que l'ecran se croyait ouvert, la salle
  /// remesure l'ecart avant de reproposer le bouton : aucune boucle de
  /// demandes de jeton.
  final bool heureSure;

  /// Vrai quand l'heure du serveur ne se lit pas (revue du pilote, 04/12/2026,
  /// point 4) : l'horloge de l'appareil ne decide jamais de l'ouverture. Ni
  /// « dans N min », ni « Rejoindre la salle » ; une phrase vraie et
  /// « Demander a entrer », et le serveur accorde ou refuse.
  final bool heureInconnue;

  /// Vrai pour l'eleve en Interface guidee : les phrases qui s'adressent a
  /// lui le tutoient (mots-rewayah ; revue du pilote, 04/12/2026, point 3).
  final bool tutoiement;

  /// Vrai pour qui suit le cours (la capacite de la salle, jamais un role) :
  /// les conseils d'eleve de Praxis. Faux pour qui enseigne ou observe :
  /// l'introduction et les conseils qui valent pour lui (revue finale du
  /// pilote, 04/12/2026, point 3). Il n'est jamais tutoye.
  final bool suitLeCours;

  /// Toutes les combien les conseils tournent.
  static const Duration rythmeConseils = Duration(seconds: 15);

  @override
  ConsumerState<AvantSalle> createState() => EtatAvantSalle();
}

/// L'etat de l'avant-salle (public pour les tests).
class EtatAvantSalle extends ConsumerState<AvantSalle> {
  Timer? _ouvertureMinuteur;
  Timer? _conseils;
  bool _ouverte = false;
  int _conseil = 0;

  EtatEssai _essai = EtatEssai.repos;
  PistesEssai? _pistes;
  List<AppareilEssai> _appareils = const <AppareilEssai>[];

  /// L'ouverture de l'essai en cours, attendue avant d'entrer : des pistes
  /// qui arriveraient apres l'entree garderaient la camera allumee.
  Future<void>? _ouvertureEssai;

  /// Vrai des le premier appui sur l'entree : les appuis suivants sont
  /// ignores, l'entree ne part qu'une fois (revue du 04/12/2026, point 1).
  bool _entree = false;

  /// Au retour au premier plan, l'heure est relue : un appareil mis en veille
  /// peut avoir laisse passer l'ouverture sans que le minuteur ait tire, et
  /// son heure a pu etre corrigee pendant la veille. L'ecart avec le serveur
  /// est donc remesure (revue du pilote, 04/12/2026, point 3) : l'ancre est
  /// relue, l'avant-salle se rearme avec le nouvel ecart.
  late final AppLifecycleListener _cycle;

  @override
  void initState() {
    super.initState();
    _cycle = AppLifecycleListener(
      onResume: () {
        if (!mounted) return;
        ref.invalidate(ancreServeurMesureeProvider);
        setState(_armer);
      },
    );
    _armer();
    _conseils = Timer.periodic(AvantSalle.rythmeConseils, (_) {
      if (mounted) setState(_conseilSuivant);
    });
  }

  @override
  void didUpdateWidget(AvantSalle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ouvertureUtc != widget.ouvertureUtc ||
        !identical(oldWidget.ancre, widget.ancre)) {
      _armer();
    }
  }

  /// L'instant du serveur, lu par `ancre.a()` a chaque lecture.
  DateTime _maintenant() =>
      (widget.ancre?.a(widget.horloge()) ?? widget.horloge()).toUtc();

  /// La salle est ouverte ET l'heure est sure : le bouton peut s'afficher.
  bool get _ouverteSure => _ouverte && widget.heureSure;

  /// Le niveau du bouton de l'essai (revue du pilote, 04/12/2026) : plein
  /// tant que « Rejoindre la salle » n'est pas a l'ecran (hors ligne, il
  /// n'y est pas), contour ensuite. Lu pendant la construction.
  NiveauAction get _niveauEssai =>
      _ouverteSure && !(ref.watch(horsLigneProvider).value ?? false)
      ? NiveauAction.secondaire
      : NiveauAction.principale;

  String get _microTitre =>
      widget.tutoiement ? t.avantSalle.tu.microTitre : t.avantSalle.microTitre;

  /// Un seul minuteur : a chaque minute pleine de l'heure du serveur (la
  /// grille commune a tous les ecrans, `prochaineMinutePleine`), et a
  /// l'ouverture. L'heure est relue a chaque reveil : « dans N min » se
  /// recompte, et un saut d'horloge (veille, reglage) ouvre la classe au meme
  /// reveil que la Journee, le halo et l'Accueil (arbitrage du pilote,
  /// 04/12/2026, point 1).
  void _armer() {
    _ouvertureMinuteur?.cancel();
    final DateTime m = _maintenant();
    final Duration reste = widget.ouvertureUtc.difference(m);
    _ouverte = reste <= Duration.zero;
    if (_ouverte) return;
    final Duration minute = prochaineMinutePleine(m).difference(m);
    // L'ouverture d'abord : son minuteur ouvre la classe (comme avant) ; un
    // reveil de minute relit l'heure.
    final bool ouverture = reste <= minute;
    _ouvertureMinuteur = Timer(ouverture ? reste : minute, () {
      if (!mounted) return;
      setState(ouverture ? () => _ouverte = true : _armer);
    });
  }

  void _conseilSuivant() {
    _conseil = (_conseil + 1) % _listeConseils().length;
  }

  Future<void> _ouvrirEssai({String? cameraId, String? microId}) {
    // L'entree est partie : l'essai ne rouvre plus la camera.
    if (_entree) return Future<void>.value();
    final Future<void> ouverture = _ouvrir(
      cameraId: cameraId,
      microId: microId,
    );
    _ouvertureEssai = ouverture;
    return ouverture;
  }

  Future<void> _ouvrir({String? cameraId, String? microId}) async {
    final PistesEssai? avant = _pistes;
    setState(() {
      _essai = EtatEssai.ouverture;
      _pistes = null;
    });
    await avant?.fermer();
    final EssaiMateriel essai = ref.read(essaiMaterielProvider);
    try {
      final PistesEssai pistes = await essai.ouvrir(
        cameraId: cameraId ?? avant?.cameraId,
        microId: microId ?? avant?.microId,
      );
      if (!mounted) {
        await pistes.fermer();
        return;
      }
      // Les noms des appareils ne sont lisibles qu'apres l'accord.
      List<AppareilEssai> appareils = const <AppareilEssai>[];
      try {
        appareils = await essai.appareils();
      } on Object {
        appareils = const <AppareilEssai>[];
      }
      if (!mounted) {
        await pistes.fermer();
        return;
      }
      setState(() {
        _pistes = pistes;
        _appareils = appareils;
        _essai = EtatEssai.ouvert;
      });
    } on EssaiImpossible catch (echec) {
      if (!mounted) return;
      setState(
        () => _essai = echec.cause == EchecEssai.refus
            ? EtatEssai.refus
            : EtatEssai.aucunMicro,
      );
    }
  }

  Future<void> _arreterEssai() async {
    final PistesEssai? pistes = _pistes;
    setState(() {
      _pistes = null;
      _essai = EtatEssai.repos;
    });
    await pistes?.fermer();
  }

  Future<void> _rejoindre() async {
    if (_entree) return;
    setState(() => _entree = true);
    // La camera et le micro de l'essai se liberent AVANT l'entree : la
    // salle les rouvre elle-meme.
    await _ouvertureEssai;
    final PistesEssai? pistes = _pistes;
    if (mounted) {
      setState(() {
        _pistes = null;
        _essai = EtatEssai.repos;
      });
    }
    await pistes?.fermer();
    if (mounted) widget.onRejoindre();
  }

  @override
  void dispose() {
    _cycle.dispose();
    _ouvertureMinuteur?.cancel();
    _conseils?.cancel();
    unawaited(_pistes?.fermer());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final double facteur = MediaQuery.textScalerOf(context).scale(1);
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        final bool bureau = contraintes.maxWidth / facteur >= seuilDeuxVolets;
        final Widget heure = _heure(textes, palette, horsLigne);
        final Widget praxis = _praxis(textes, palette);
        final Widget? essai = widget.testerMateriel
            ? _essaiCarte(textes, palette, bureau)
            : null;
        final Widget corps = bureau
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        heure,
                        if (essai != null) ...<Widget>[Ecart.vLg, essai],
                      ],
                    ),
                  ),
                  Ecart.hLg,
                  Expanded(child: praxis),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  heure,
                  if (essai != null) ...<Widget>[Ecart.vLg, essai],
                  Ecart.vLg,
                  praxis,
                ],
              );
        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: bureau
                ? AppPage.gouttiereDesktop
                : AppPage.gouttiereMobile,
            vertical: AppSpacing.xxl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: bureau
                    ? AppPage.largeurMaxContenu
                    : AppPage.largeurFormulaire,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: LienFleche(
                      key: const ValueKey<String>('avant-salle-retour'),
                      libelle: t.avantSalle.retour,
                      icone: AppIcons.retour,
                      fleche: false,
                      onPress: widget.onRetour,
                    ),
                  ),
                  Ecart.vMd,
                  Semantics(
                    header: true,
                    child: Text(
                      t.avantSalle.titre,
                      style: palette.inkStrong.applyTo(
                        textes.headlineSmall ?? const TextStyle(),
                      ),
                    ),
                  ),
                  Ecart.vSm,
                  Text(
                    !widget.testerMateriel
                        ? t.avantSalle.introSansEssai
                        : !widget.suitLeCours
                        ? t.avantSalle.introEncadrement
                        : (widget.tutoiement
                              ? t.avantSalle.tu.intro
                              : t.avantSalle.intro),
                    style: palette.inkMuted.applyTo(
                      textes.bodyMedium ?? const TextStyle(),
                    ),
                  ),
                  Ecart.vXxl,
                  corps,
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// L'heure d'ouverture, puis « Rejoindre la salle » a l'ouverture.
  Widget _heure(TextTheme textes, AppPalette palette, bool horsLigne) {
    final String heure = heureChezMoi(widget.ouvertureUtc);
    final int minutes =
        (widget.ouvertureUtc.difference(_maintenant()).inSeconds / 60).ceil();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              _ouverteSure
                  ? t.avantSalle.ouverte
                  : t.avantSalle.ouvreA(heure: heure),
              key: const ValueKey<String>('avant-salle-heure'),
              style: palette.inkStrong.applyTo(
                textes.titleMedium ?? const TextStyle(),
              ),
            ),
          ),
          // L'ecart n'est pas mesure : aucun compte des minutes, il serait
          // celui de l'appareil.
          if (!_ouverteSure && widget.heureSure) ...<Widget>[
            Ecart.vXs,
            Text(
              minutes <= 1
                  ? t.avantSalle.dansUneMinute
                  : t.avantSalle.dansMinutes(n: minutes),
              key: const ValueKey<String>('avant-salle-minutes'),
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ],
          if (horsLigne) ...<Widget>[
            Ecart.vSm,
            Text(
              widget.tutoiement
                  ? t.avantSalle.tu.horsLigne
                  : t.avantSalle.horsLigne,
              key: const ValueKey<String>('avant-salle-hors-ligne'),
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ],
          // Hors ligne, une seule cause (revue du pilote, 04/12/2026, point
          // 4) : ni « heure illisible » ni « Demander a entrer ».
          if (widget.heureInconnue && !horsLigne) ...<Widget>[
            Ecart.vSm,
            Text(
              widget.tutoiement
                  ? t.avantSalle.tu.heureInconnue
                  : t.avantSalle.heureInconnue,
              key: const ValueKey<String>('avant-salle-heure-inconnue'),
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
            Ecart.vLg,
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: IntrinsicWidth(
                child: ActionPrincipale(
                  key: const ValueKey<String>('avant-salle-demander'),
                  libelle: t.avantSalle.demanderEntree,
                  // Un seul bouton plein (K-56) : l'essai reste l'action de
                  // l'instant tant que l'heure du serveur ne se lit pas.
                  niveau: NiveauAction.secondaire,
                  enCours: _entree,
                  onPress: () => unawaited(_rejoindre()),
                  pleineLargeur: false,
                ),
              ),
            ),
          ],
          if (_ouverteSure && !horsLigne) ...<Widget>[
            Ecart.vLg,
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: IntrinsicWidth(
                child: ActionPrincipale(
                  key: const ValueKey<String>('avant-salle-rejoindre'),
                  libelle: t.avantSalle.rejoindre,
                  enCours: _entree,
                  onPress: () => unawaited(_rejoindre()),
                  pleineLargeur: false,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// L'essai de la camera et du micro, sur l'appareil seulement.
  Widget _essaiCarte(TextTheme textes, AppPalette palette, bool bureau) {
    final PistesEssai? pistes = _pistes;
    final Widget? apercu = pistes?.apercu();
    final bool cameraRefusee =
        apercu == null && (pistes?.cameraRefusee ?? false);
    final List<AppareilEssai> cameras = <AppareilEssai>[
      for (final AppareilEssai a in _appareils)
        if (a.camera) a,
    ];
    final List<AppareilEssai> micros = <AppareilEssai>[
      for (final AppareilEssai a in _appareils)
        if (!a.camera) a,
    ];
    final TextStyle corps = palette.inkStrong.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final TextStyle discret = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );

    final List<Widget> lignes = <Widget>[
      Text(
        widget.tutoiement
            ? t.avantSalle.tu.essaiTitre
            : t.avantSalle.essaiTitre,
        style: palette.inkStrong.applyTo(
          textes.titleSmall ?? const TextStyle(),
        ),
      ),
      Ecart.vMd,
    ];
    switch (_essai) {
      case EtatEssai.repos:
        lignes.addAll(<Widget>[
          Text(
            widget.tutoiement
                ? t.avantSalle.tu.essaiRien
                : t.avantSalle.essaiRien,
            style: corps,
          ),
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: IntrinsicWidth(
              child: ActionPrincipale(
                key: const ValueKey<String>('avant-salle-essayer'),
                libelle: t.avantSalle.essayer,
                // Un seul bouton plein a l'ecran (K-56) : l'action de
                // l'instant. Avant T-5, l'essai ; des T-5, « Rejoindre la
                // salle », et l'essai passe en contour.
                niveau: _niveauEssai,
                onPress: () => unawaited(_ouvrirEssai()),
                pleineLargeur: false,
              ),
            ),
          ),
        ]);
      case EtatEssai.ouverture:
        lignes.add(
          Semantics(
            liveRegion: true,
            child: Text(t.avantSalle.essaiOuverture, style: corps),
          ),
        );
      case EtatEssai.refus || EtatEssai.aucunMicro:
        lignes.addAll(<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              switch ((_essai == EtatEssai.refus, widget.tutoiement)) {
                (true, true) => t.avantSalle.tu.essaiRefus,
                (true, false) => t.avantSalle.essaiRefus,
                (false, true) => t.avantSalle.tu.essaiAucunMicro,
                (false, false) => t.avantSalle.essaiAucunMicro,
              },
              key: const ValueKey<String>('avant-salle-essai-echec'),
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: IntrinsicWidth(
              child: ActionPrincipale(
                libelle: t.avantSalle.reessayer,
                niveau: NiveauAction.secondaire,
                onPress: () => unawaited(_ouvrirEssai()),
                pleineLargeur: false,
              ),
            ),
          ),
        ]);
      case EtatEssai.ouvert:
        lignes.addAll(<Widget>[
          // Un cadre qui ne s'etire jamais : carre au telephone, 4/3 sur
          // grand ecran (regle des cadres de la salle).
          AspectRatio(
            aspectRatio: bureau ? 4 / 3 : 1,
            child: ClipRRect(
              borderRadius: AppRadius.arrondiMd,
              child: ColoredBox(
                // Le fond de la page : en sombre, surfaceSunken se
                // confond avec la carte (captures du 04/12/2026).
                color: palette.surfaceCanvas.background,
                child:
                    apercu ??
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: cameraRefusee
                            // Revue du 04/12/2026, point 4 : la camera
                            // refusee, micro accorde, se nomme ; elle se
                            // repare dans les reglages du site.
                            ? Semantics(
                                liveRegion: true,
                                child: Text(
                                  widget.tutoiement
                                      ? t.avantSalle.tu.cameraRefusee
                                      : t.avantSalle.cameraRefusee,
                                  key: const ValueKey<String>(
                                    'avant-salle-camera-refusee',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: corps,
                                ),
                              )
                            : Text(
                                widget.tutoiement
                                    ? t.avantSalle.tu.cameraAucune
                                    : t.avantSalle.cameraAucune,
                                key: const ValueKey<String>(
                                  'avant-salle-sans-camera',
                                ),
                                textAlign: TextAlign.center,
                                style: corps,
                              ),
                      ),
                    ),
              ),
            ),
          ),
          if (cameraRefusee) ...<Widget>[
            Ecart.vLg,
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: IntrinsicWidth(
                child: ActionPrincipale(
                  key: const ValueKey<String>('avant-salle-camera-reessayer'),
                  libelle: t.avantSalle.reessayer,
                  niveau: NiveauAction.secondaire,
                  onPress: () => unawaited(_ouvrirEssai()),
                  pleineLargeur: false,
                ),
              ),
            ),
          ],
          Ecart.vLg,
          Text(_microTitre, style: corps),
          Ecart.vSm,
          _NiveauMicro(niveau: pistes!.niveau, titre: _microTitre),
          Ecart.vXs,
          Text(
            widget.tutoiement
                ? t.avantSalle.tu.microParlez
                : t.avantSalle.microParlez,
            style: discret,
          ),
          Ecart.vLg,
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              if (cameras.length > 1)
                MenuActions(
                  libelle: t.avantSalle.changerCamera,
                  etiquette: true,
                  actions: <EntreeAction>[
                    for (int i = 0; i < cameras.length; i++)
                      EntreeAction(
                        libelle: cameras[i].libelle.isEmpty
                            ? t.avantSalle.cameraNumero(n: i + 1)
                            : cameras[i].libelle,
                        onChoix: () =>
                            unawaited(_ouvrirEssai(cameraId: cameras[i].id)),
                      ),
                  ],
                ),
              if (micros.length > 1)
                MenuActions(
                  libelle: t.avantSalle.changerMicro,
                  etiquette: true,
                  actions: <EntreeAction>[
                    for (int i = 0; i < micros.length; i++)
                      EntreeAction(
                        libelle: micros[i].libelle.isEmpty
                            ? t.avantSalle.microNumero(n: i + 1)
                            : micros[i].libelle,
                        onChoix: () =>
                            unawaited(_ouvrirEssai(microId: micros[i].id)),
                      ),
                  ],
                ),
              LienFleche(
                key: const ValueKey<String>('avant-salle-arreter'),
                libelle: t.avantSalle.arreter,
                fleche: false,
                onPress: () => unawaited(_arreterEssai()),
              ),
            ],
          ),
        ]);
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: lignes,
      ),
    );
  }

  List<String> _listeConseils() => conseilsAvantSalle(
    tutoiement: widget.tutoiement && widget.suitLeCours,
    suitLeCours: widget.suitLeCours,
  );

  /// Praxis et ses conseils, qui tournent.
  Widget _praxis(TextTheme textes, AppPalette palette) {
    final List<String> conseils = _listeConseils();
    final String conseil = conseils[_conseil % conseils.length];
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AvatarPraxisCandidat(sujet: conseil, taille: AppSpacing.respiration),
          Ecart.hLg,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  t.avantSalle.conseilTitre,
                  style: palette.inkMuted.applyTo(
                    textes.bodySmall ?? const TextStyle(),
                  ),
                ),
                Ecart.vXs,
                // Revue adverse (03/12/2026, point 6) : le conseil change
                // toutes les 15 s ; il n'est PAS une region vivante, sinon
                // le lecteur d'ecran le lirait en boucle.
                Text(
                  conseil,
                  key: const ValueKey<String>('avant-salle-conseil'),
                  style: palette.inkStrong.applyTo(
                    textes.bodyLarge ?? const TextStyle(),
                  ),
                ),
                Ecart.vSm,
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: LienFleche(
                    key: const ValueKey<String>('avant-salle-conseil-suivant'),
                    libelle: t.avantSalle.conseilSuivant,
                    onPress: () => setState(_conseilSuivant),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// La barre du niveau du micro : elle bouge quand le micro entend.
class _NiveauMicro extends StatelessWidget {
  const _NiveauMicro({required this.niveau, required this.titre});

  final ValueListenable<double> niveau;

  /// « Niveau de votre micro », ou tutoye.
  final String titre;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Semantics(
      label: titre,
      child: ClipRRect(
        borderRadius: AppRadius.arrondiXs,
        child: SizedBox(
          height: AppSpacing.sm,
          child: ColoredBox(
            color: palette.surfaceCanvas.background,
            child: ValueListenableBuilder<double>(
              valueListenable: niveau,
              builder: (BuildContext context, double valeur, Widget? _) =>
                  FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: valeur.clamp(0, 1),
                    child: ColoredBox(color: palette.surfacePrimary.background),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}
