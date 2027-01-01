// L'avant-salle, de T-20 a T-5.
//
// « Elle doit ouvrir 5 minutes avant. [...] Mais les 20 minutes avant, on ne
// permet pas de rentrer dans la classe, mais tu dois permettre aux utilisateurs
// de tester leur camera et leur micro. Et pour le reste, pour attendre, ils
// peuvent attendre, ou bien tu leur donnes quelque chose a faire, comme Praxis,
// avec des anecdotes. »
//
// L'ecran s'affiche quand le serveur refuse le jeton parce que la salle n'est
// pas encore ouverte (`motif_refus_salle` : `pas_encore_ouverte`, avec l'heure
// d'ouverture du serveur). Il ne parle plus au serveur : UN calcul de l'heure
// d'ouverture, puis un minuteur local fait apparaitre « Rejoindre la salle »,
// sans recharger. Rien ne se connecte a LiveKit avant ce geste : l'attente ne
// coute rien.
//
// Trois parties : l'heure d'ouverture ; l'essai de la camera et du micro
// (`essai_materiel.dart`, sur l'appareil seulement) ; Praxis et ses conseils
// courts, qui tournent.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/isolat_bidi.dart' show phraseAvecValeur;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/observabilite/journal_dev.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart' show LibellesGroupe;
import '../../core/tc_horloge/cadence_seance.dart' show prochaineMinutePleine;
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_delais.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/video/diagnostic_transport.dart' show signalerEssaiNonRendu;
import '../../core/video/video_session_provider.dart' show ChoixCamera;
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/menu_actions.dart';
import '../accueil_famille/ancre_horloge_serveur.dart';
import '../candidature/praxis_candidat.dart';
import 'essai_materiel.dart';
import 'noms_appareils.dart';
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

/// Ou en est le son d'essai du haut-parleur.
enum _EtatSon {
  /// Pas encore joue.
  repos,

  /// Joue : la phrase demande si on l'entend.
  joue,

  /// L'appareil n'a pas pu le jouer.
  echec,
}

/// Ou en est l'entree quand l'avant-salle sert d'attente : une personne qui
/// touche « Rejoindre » ne change pas d'ecran, elle garde son image et son
/// micro devant elle, et une phrase dit ce qu'on attend.
enum EtapeEntree {
  /// Le materiel se verifie.
  materiel,

  /// Le serveur ouvre la salle (le jeton est demande).
  ouverture,

  /// La connexion a la salle se fait.
  connexion,
}

/// Ce que la personne veut ouvrir en entrant : l'etat affiche de ses deux
/// interrupteurs.
typedef ReglagesEntree = ({bool micro, bool camera});

/// L'avant-salle, a l'heure du SERVEUR.
///
/// [ouvertureUtc] est une heure du serveur ; l'appareil peut avancer ou
/// retarder. L'ecart est celui de l'ancre mesuree ; la salle relit l'ancre en
/// ouvrant l'avant-salle. Tant qu'elle n'est pas mesuree, « Rejoindre la salle
/// » ne s'affiche pas. Sans horloge serveur lisible, l'appareil ne decide
/// jamais : « Demander a entrer », et le serveur accorde ou refuse.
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
    this.entree,
    this.nomClasse,
    this.onMicroChoisi,
    this.onReglages,
    this.debutUtc,
    this.preparation,
    this.heureEnDoute = false,
  });

  /// Vrai apres un refus « pas encore ouverte », jusqu'a la relecture de
  /// l'heure du serveur : celle qu'on avait etait fausse, aucun bouton n'en
  /// depend.
  final bool heureEnDoute;

  /// Voir [AvantSalle.onMicroChoisi].
  final ValueChanged<String?>? onMicroChoisi;

  /// Voir [AvantSalle.onReglages].
  final ValueChanged<ReglagesEntree?>? onReglages;

  /// Voir [AvantSalle.debutUtc].
  final DateTime? debutUtc;

  /// Voir [AvantSalle.preparation].
  final Widget? preparation;

  /// Voir [AvantSalle.entree].
  final EtapeEntree? entree;

  /// Voir [AvantSalle.nomClasse].
  final String? nomClasse;

  /// L'heure d'ouverture, donnee par le serveur.
  final DateTime ouvertureUtc;

  /// Voir [AvantSalle.testerMateriel].
  final bool testerMateriel;

  /// Voir [AvantSalle.onRejoindre].
  final ValueChanged<ChoixCamera?> onRejoindre;

  /// Voir [AvantSalle.onRetour].
  final VoidCallback onRetour;

  /// Voir [AvantSalle.tutoiement].
  final bool tutoiement;

  /// Voir [AvantSalle.suitLeCours].
  final bool suitLeCours;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Au retour du reseau, l'heure du serveur est relue : une ancre perdue hors
    // ligne revient seule.
    ref.listen<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? avant,
      AsyncValue<bool> apres,
    ) {
      if ((avant?.value ?? false) && apres.value == false) {
        ref.invalidate(ancreServeurMesureeProvider);
      }
    });
    // En entree, aucune heure n'est montree ni decidee ici ; l'ecran ne
    // remesure rien.
    if (entree != null) {
      return AvantSalle(
        ouvertureUtc: ouvertureUtc,
        testerMateriel: testerMateriel,
        onRejoindre: onRejoindre,
        onMicroChoisi: onMicroChoisi,
        onReglages: onReglages,
        debutUtc: debutUtc,
        preparation: preparation,
        onRetour: onRetour,
        horloge: ref.watch(horlogeAppareilProvider),
        tutoiement: tutoiement,
        suitLeCours: suitLeCours,
        entree: entree,
        nomClasse: nomClasse,
      );
    }
    final AsyncValue<AncreServeur?> lue = ref.watch(
      ancreServeurMesureeProvider,
    );
    // Une relecture ordinaire (retour au premier plan, serveur lent) garde
    // l'heure connue et le bouton a l'ecran. Seul un refus « pas encore
    // ouverte » met l'heure en doute : rien n'est propose avant la relecture.
    final bool mesure = !heureEnDoute && (!lue.isLoading || lue.hasValue);
    final AncreServeur? ancre = mesure ? lue.value : null;
    // La salle est deja ouverte ; aucune heure a comparer, « Rejoindre la salle
    // » est la seule entree.
    final bool dejaOuverte = ouvertureUtc == AvantSalle.ouverteMaintenant;
    return AvantSalle(
      ouvertureUtc: ouvertureUtc,
      testerMateriel: testerMateriel,
      onRejoindre: onRejoindre,
      onMicroChoisi: onMicroChoisi,
      onReglages: onReglages,
      debutUtc: debutUtc,
      preparation: preparation,
      onRetour: onRetour,
      horloge: ref.watch(horlogeAppareilProvider),
      ancre: ancre,
      heureSure: dejaOuverte || ancre != null,
      heureInconnue: !dejaOuverte && mesure && ancre == null,
      tutoiement: tutoiement,
      suitLeCours: suitLeCours,
      entree: entree,
      nomClasse: nomClasse,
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
    this.entree,
    this.nomClasse,
    this.onMicroChoisi,
    this.onReglages,
    this.debutUtc,
    this.preparation,
  });

  /// Le micro choisi pendant l'essai (`null` : aucun choix), juste avant
  /// [onRejoindre] : celui que la personne a entendu marcher est celui de la
  /// salle.
  final ValueChanged<String?>? onMicroChoisi;

  /// Ce que disent les deux interrupteurs au moment de « Rejoindre la salle »,
  /// juste avant [onRejoindre] ; `null` sans essai ouvert. Donne pour qui la
  /// salle suit ces reglages (l'enseignant) : la page le dit alors pres du
  /// bouton.
  final ValueChanged<ReglagesEntree?>? onReglages;

  /// Le debut du cours, pour qui enseigne : « Debut a 11:36, dans 4 min », a
  /// l'heure du serveur. `null` : rien n'est dit.
  final DateTime? debutUtc;

  /// Ce qu'il relit avant d'entrer (ou la Classe reprend, les eleves attendus),
  /// sous l'heure ; `null` : rien.
  final Widget? preparation;

  /// Le nom de la Classe de la seance, lu par la salle : montre sous le titre.
  /// `null` ou vide : rien n'est montre, jamais un nom invente.
  final String? nomClasse;

  /// Non nul : l'entree est en cours, l'ecran est l'attente. Une phrase dit ce
  /// qu'on attend ; ni heure, ni bouton, ni conseil. L'image et le niveau du
  /// micro restent.
  final EtapeEntree? entree;

  /// L'heure d'ouverture d'une salle deja ouverte : « Rejoindre la salle »
  /// s'affiche sans attendre l'heure du serveur. Si le serveur dit la salle pas
  /// encore ouverte, l'avant-salle revient avec la vraie heure.
  static final DateTime ouverteMaintenant = DateTime.fromMillisecondsSinceEpoch(
    0,
    isUtc: true,
  );

  /// Apres combien de temps l'attente dit qu'elle est plus longue que
  /// d'habitude.
  static const Duration attenteLongue = Duration(seconds: 8);

  /// Sur iOS, la camera et le micro de l'essai sont rendus avant la connexion a
  /// la salle et ne se rouvrent pas pendant l'entree.
  static bool get rendreEssaiAvantEntree =>
      defaultTargetPlatform == TargetPlatform.iOS;

  /// L'heure d'ouverture de la salle, donnee par le serveur.
  final DateTime ouvertureUtc;

  /// Faux pour qui entre muet (tuteur qui observe, controle, direction) :
  /// aucune camera ni micro a essayer, aucune permission demandee.
  final bool testerMateriel;

  /// « Rejoindre la salle », a l'ouverture. L'essai est deja ferme.
  final ValueChanged<ChoixCamera?> onRejoindre;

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

  /// Vrai quand l'heure du serveur ne se lit pas : l'horloge de l'appareil ne
  /// decide jamais de l'ouverture. Ni « dans N min », ni « Rejoindre la salle »
  /// ; une phrase vraie et « Demander a entrer », et le serveur accorde ou
  /// refuse.
  final bool heureInconnue;

  /// Vrai pour l'eleve en Interface guidee : les phrases qui s'adressent a lui
  /// le tutoient.
  final bool tutoiement;

  /// Vrai pour qui suit le cours (la capacite de la salle, jamais un role) :
  /// les conseils d'eleve de Praxis. Faux pour qui enseigne ou observe :
  /// l'introduction et les conseils qui valent pour lui. Il n'est jamais
  /// tutoye.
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

  /// Qui doit tester son materiel arrive devant son image et son micro, sans
  /// geste de plus : l'essai s'ouvre des l'arrivee.
  EtatEssai _essai = EtatEssai.repos;
  PistesEssai? _pistes;
  Timer? _lente;

  bool _attenteLongue = false;
  List<AppareilEssai> _appareils = const <AppareilEssai>[];

  /// Le micro a deja entendu la voix pendant cet essai : « On vous entend ».
  bool _entendu = false;

  /// Le son d'essai du haut-parleur.
  _EtatSon _son = _EtatSon.repos;

  /// Vrai des le premier appui sur l'entree : les appuis suivants sont ignores,
  /// l'entree ne part qu'une fois.
  bool _entree = false;

  /// Au retour au premier plan, l'heure est relue : un appareil mis en veille
  /// peut avoir laisse passer l'ouverture sans que le minuteur ait tire, et son
  /// heure a pu etre corrigee pendant la veille. L'ecart avec le serveur est
  /// donc remesure : l'ancre est relue, l'avant-salle se rearme avec le nouvel
  /// ecart.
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
    if (widget.testerMateriel) _essai = EtatEssai.ouverture;
    _armerAttenteLongue();
    _conseils = Timer.periodic(AvantSalle.rythmeConseils, (_) {
      if (mounted && widget.entree == null) setState(_conseilSuivant);
    });
    if (widget.testerMateriel) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted && _essai == EtatEssai.ouverture && _pistes == null) {
          unawaited(_ouvrirEssai());
        }
      });
    }
  }

  /// L'attente de l'entree dit qu'elle est plus longue que d'habitude, une
  /// fois, apres [AvantSalle.attenteLongue] (E04).
  void _armerAttenteLongue() {
    _lente?.cancel();
    if (widget.entree == null) {
      _attenteLongue = false;
      return;
    }
    _lente = Timer(AvantSalle.attenteLongue, () {
      if (mounted) setState(() => _attenteLongue = true);
    });
  }

  @override
  void didUpdateWidget(AvantSalle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.entree == null) != (widget.entree == null)) {
      _armerAttenteLongue();
    }
    // Une entree refusee (salle pas encore ouverte) ramene l'avant-salle ; le
    // bouton « Rejoindre la salle » redevient touchable, sans quoi il
    // tournerait sans fin.
    if (_entree &&
        ((oldWidget.entree != null && widget.entree == null) ||
            oldWidget.ouvertureUtc != widget.ouvertureUtc)) {
      _entree = false;
    }
    if (oldWidget.testerMateriel && !widget.testerMateriel && _pistes != null) {
      unawaited(_arreterEssai());
    }
    if (!oldWidget.testerMateriel &&
        widget.testerMateriel &&
        _essai == EtatEssai.repos &&
        !_entree) {
      // La session se lit apres l'arrivee : l'essai s'ouvre alors.
      _essai = EtatEssai.ouverture;
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted && _essai == EtatEssai.ouverture && _pistes == null) {
          unawaited(_ouvrirEssai());
        }
      });
    }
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

  /// Le niveau du bouton de l'essai : plein tant que « Rejoindre la salle »
  /// n'est pas a l'ecran (hors ligne, il n'y est pas), contour ensuite. Lu
  /// pendant la construction.
  NiveauAction get _niveauEssai =>
      _ouverteSure && !(ref.watch(horsLigneProvider).value ?? false)
      ? NiveauAction.secondaire
      : NiveauAction.principale;

  String get _microTitre =>
      widget.tutoiement ? t.avantSalle.tu.microTitre : t.avantSalle.microTitre;

  /// Un seul minuteur : a chaque minute pleine de l'heure du serveur (la grille
  /// commune a tous les ecrans, `prochaineMinutePleine`), et a l'ouverture.
  /// L'heure est relue a chaque reveil : « dans N min » se recompte, et un saut
  /// d'horloge (veille, reglage) ouvre la classe au meme reveil que la Journee,
  /// le halo et l'Accueil.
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

  /// La camera que la personne a choisie elle-meme (jamais celle que le
  /// navigateur a prise), reprise a l'entree en salle.
  String? _cameraChoisie;

  /// Le micro que la personne a choisi elle-meme, de meme.
  String? _microChoisi;

  Future<void> _ouvrirEssai({String? cameraId, String? microId}) {
    // L'entree est partie : l'essai ne rouvre plus la camera.
    if (_entree) return Future<void>.value();
    if (cameraId != null) _cameraChoisie = cameraId;
    if (microId != null) _microChoisi = microId;
    return _ouvrir(cameraId: cameraId, microId: microId);
  }

  /// La voix passe le seuil : le micro entend (une fois par essai).
  void _surNiveau() {
    final PistesEssai? p = _pistes;
    if (p == null || _entendu || !mounted) return;
    if (p.niveau.value > 0.12) setState(() => _entendu = true);
  }

  /// Le bip joue ; tant qu'il joue, le lien montre l'attente et un second appui
  /// ne le rejoue pas par-dessus.
  bool _sonEnCours = false;

  Future<void> _ecouterSon() async {
    if (_sonEnCours) return;
    setState(() => _sonEnCours = true);
    try {
      await ref.read(sonDeTestProvider).jouer();
      if (mounted) setState(() => _son = _EtatSon.joue);
    } on Object catch (e) {
      journalDev('essai : son du haut-parleur : $e');
      if (mounted) setState(() => _son = _EtatSon.echec);
    }
    if (mounted) setState(() => _sonEnCours = false);
  }

  Future<void> _ouvrir({String? cameraId, String? microId}) async {
    final PistesEssai? avant = _pistes;
    avant?.niveau.removeListener(_surNiveau);
    setState(() {
      _essai = EtatEssai.ouverture;
      _pistes = null;
      _entendu = false;
    });
    await avant?.fermer();
    final EssaiMateriel essai = ref.read(essaiMaterielProvider);
    try {
      final PistesEssai pistes = await essai.ouvrir(
        cameraId: cameraId ?? avant?.cameraId,
        microId: microId ?? avant?.microId,
      );
      // « Rejoindre » touche pendant l'ouverture : l'essai ne se garde pas
      // pendant l'entree.
      if (!mounted || (_entree && AvantSalle.rendreEssaiAvantEntree)) {
        await pistes.fermer();
        if (mounted) setState(() => _essai = EtatEssai.repos);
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
      pistes.niveau.addListener(_surNiveau);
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
    pistes?.niveau.removeListener(_surNiveau);
    setState(() {
      _pistes = null;
      _essai = EtatEssai.repos;
      _entendu = false;
    });
    await pistes?.fermer();
  }

  /// Ce que la salle ouvrira : l'etat affiche des deux interrupteurs. `null`
  /// quand aucun essai n'est ouvert (refuse, en echec, arrete) : on entre micro
  /// et camera fermes.
  ReglagesEntree? _reglages() {
    final PistesEssai? pistes = _pistes;
    if (pistes is! PistesReglables) return null;
    return (
      micro: !(pistes as PistesReglables).microCoupe,
      camera: pistes?.apercu() != null,
    );
  }

  /// « Vous entrerez micro et camera ouverts. », pres du bouton, pour qui la
  /// salle suivra ces reglages ; `null` pendant l'ouverture de l'essai.
  String? _phraseEntree() {
    if (widget.onReglages == null || _essai == EtatEssai.ouverture) return null;
    final ReglagesEntree? r = _reglages();
    return switch ((r?.micro ?? false, r?.camera ?? false)) {
      (true, true) => t.avantSalle.entrerez.deuxOuverts,
      (true, false) => t.avantSalle.entrerez.microSeul,
      (false, true) => t.avantSalle.entrerez.cameraSeule,
      (false, false) => t.avantSalle.entrerez.deuxFermes,
    };
  }

  Future<void> _rejoindre() async {
    if (_entree) return;
    setState(() => _entree = true);
    // Lu avant tout : sur iOS, l'essai est rendu avant l'entree.
    final ReglagesEntree? reglages = _reglages();
    // SALLE-UX-1216 (16/12/2026, eleve sur iPhone : jeton rendu cinq fois par
    // le serveur, connexion jamais etablie) : sur iOS, la camera et le micro
    // de l'essai sont rendus AVANT l'entree, et l'entree attend qu'ils le
    // soient ; l'essai restait ouvert pendant toute l'entree (SALLE-1C) et
    // n'etait ferme, sans attente, qu'au depart de l'ecran. Ailleurs,
    // SALLE-1C est garde ([AvantSalle.rendreEssaiAvantEntree]).
    // CHANGER-CAMERA : la camera choisie ici est celle de la salle.
    final String? id = _cameraChoisie;
    if (_pistes != null && AvantSalle.rendreEssaiAvantEntree) {
      // Une piste que le navigateur refuse de rendre n'arrete pas l'entree :
      // sans quoi « Rejoindre » tournerait sans fin.
      // Une piste qui ne repond pas du tout non plus : l'attente est bornee.
      try {
        await _arreterEssai().timeout(
          AppDelais.essaiRenduMax,
          onTimeout: () => signalerEssaiNonRendu(
            attenteMs: AppDelais.essaiRenduMax.inMilliseconds,
          ),
        );
      } on Object catch (e) {
        journalDev('essai : camera ou micro non rendus avant l entree : $e');
      }
    }
    if (!mounted) return;
    widget.onMicroChoisi?.call(_microChoisi);
    widget.onReglages?.call(reglages);
    widget.onRejoindre(
      id == null
          ? null
          : id == cameraAvantId || id == cameraArriereId
          ? ChoixCamera(arriere: id == cameraArriereId)
          : ChoixCamera(id: id),
    );
  }

  @override
  void dispose() {
    _cycle.dispose();
    _ouvertureMinuteur?.cancel();
    _conseils?.cancel();
    _lente?.cancel();
    _pistes?.niveau.removeListener(_surNiveau);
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
        final bool enEntree = widget.entree != null;
        final double hauteur = MediaQuery.sizeOf(context).height;
        // Couche (ecran large et bas), l'attente tient en deux colonnes : la
        // phrase, l'heure et Praxis d'un cote, l'image et le micro de l'autre,
        // visibles sans defiler.
        final bool enColonnes = contraintes.maxWidth >= 600 && hauteur < 600;
        // L'image garde la place de la phrase et du niveau du micro : elle ne
        // pousse jamais le niveau du micro hors de l'ecran. Ordinateur, hors
        // entree : l'essai prend toute la largeur sous la ligne de l'heure et
        // de Praxis, l'image a gauche, les reglages a droite (R-12) ; l'image
        // garde ce que la hauteur permet.
        final bool essaiLarge = bureau && !enEntree && !enColonnes;
        final double hauteurImage = math.max(
          140,
          enColonnes
              ? hauteur - 250
              : enEntree
              ? hauteur - 430
              : essaiLarge
              ? hauteur - 480
              : hauteur - 570,
        );
        // En entree, l'ecran est une seule colonne (la phrase, puis l'image et
        // le micro) ; aucune heure, aucun bouton, aucun conseil.
        final Widget heure = enEntree
            ? _statutEntree(textes, palette)
            : _heure(textes, palette, horsLigne);
        final Widget praxis = _praxis(textes, palette);
        final Widget? essai = widget.testerMateriel
            ? _essaiCarte(
                textes,
                palette,
                bureau,
                hauteurImage,
                deuxColonnes: essaiLarge,
              )
            : null;
        final Widget retour = Align(
          alignment: AlignmentDirectional.centerStart,
          child: LienFleche(
            key: const ValueKey<String>('avant-salle-retour'),
            libelle: t.avantSalle.retour,
            icone: AppIcons.retour,
            fleche: false,
            onPress: widget.onRetour,
          ),
        );
        final Widget titre = Semantics(
          header: true,
          child: Text(
            enEntree ? t.avantSalle.entree.titre : t.avantSalle.titre,
            style: palette.inkStrong.applyTo(
              textes.headlineSmall ?? const TextStyle(),
            ),
          ),
        );
        final String? classe = widget.nomClasse?.trim();
        final Widget? nomClasse = classe == null || classe.isEmpty
            ? null
            : Text(
                t.avantSalle.classeDe(nom: classe),
                key: const ValueKey<String>('avant-salle-classe'),
                style: palette.inkMuted.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              );
        // Sans essai, la phrase dit que la salle n'est pas encore ouverte :
        // elle se tait des que la salle est ouverte, ou que l'heure ne se lit
        // pas (la carte de l'heure dit alors ce qui est vrai).
        final bool avecIntro =
            !enEntree &&
            (widget.testerMateriel || (!_ouverte && widget.heureSure));
        final Widget intro = Text(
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
        );
        final double gouttiere = bureau
            ? AppPage.gouttiereDesktop
            : AppPage.gouttiereMobile;
        final EdgeInsets marges = EdgeInsets.symmetric(
          horizontal: gouttiere,
          vertical: AppSpacing.xxl,
        );
        if (enColonnes) {
          return SingleChildScrollView(
            padding: marges,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppPage.largeurMaxContenu,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          retour,
                          Ecart.vMd,
                          titre,
                          if (nomClasse != null) ...<Widget>[
                            Ecart.vXs,
                            nomClasse,
                          ],
                          if (avecIntro) ...<Widget>[Ecart.vSm, intro],
                          Ecart.vLg,
                          heure,
                          if (!enEntree) ...<Widget>[Ecart.vLg, praxis],
                        ],
                      ),
                    ),
                    if (essai != null) ...<Widget>[
                      Ecart.hLg,
                      Expanded(child: essai),
                    ],
                  ],
                ),
              ),
            ),
          );
        }
        final Widget corps = enEntree
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  heure,
                  if (essai != null) ...<Widget>[Ecart.vLg, essai],
                ],
              )
            : bureau
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Chaque carte a sa propre hauteur. Jamais d'`IntrinsicHeight`
                  // ici : les lignes de « Avant de rentrer » ne se mesurent pas
                  // ainsi, la carte devenait trop courte et « Rejoindre », hors
                  // d'elle, ne repondait plus au clic (25/12/2026).
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(child: heure),
                      Ecart.hLg,
                      Expanded(child: praxis),
                    ],
                  ),
                  if (essai != null) ...<Widget>[Ecart.vLg, essai],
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
          padding: marges,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: bureau && !enEntree
                    ? AppPage.largeurMaxContenu
                    : AppPage.largeurFormulaire,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  retour,
                  Ecart.vMd,
                  titre,
                  if (nomClasse != null) ...<Widget>[Ecart.vXs, nomClasse],
                  if (avecIntro) ...<Widget>[Ecart.vSm, intro],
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

  /// Ce qu'on attend, en une phrase. Jamais un ecran muet : la phrase change
  /// avec l'etape, et dit quand l'attente est plus longue que d'habitude.
  Widget _statutEntree(TextTheme textes, AppPalette palette) {
    final EtapeEntree etape = widget.entree ?? EtapeEntree.materiel;
    final bool tu = widget.tutoiement;
    final String phrase = switch (etape) {
      EtapeEntree.materiel =>
        tu ? t.avantSalle.entree.tu.materiel : t.avantSalle.entree.materiel,
      EtapeEntree.ouverture =>
        tu ? t.avantSalle.entree.tu.ouverture : t.avantSalle.entree.ouverture,
      EtapeEntree.connexion =>
        tu ? t.avantSalle.entree.tu.connexion : t.avantSalle.entree.connexion,
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          MergeSemantics(
            child: Semantics(
              liveRegion: true,
              child: Row(
                children: <Widget>[
                  // L-17 : Praxis accompagne l'attente et « dit » la phrase
                  // de l'etape, une a la fois (l'etape vient du moteur, jamais
                  // d'une supposition). Le Praxis unique de `core/vivant/`,
                  // pose apres un moment (aucune image produite pour rien).
                  AvatarPraxisCandidat(
                    sujet: phrase,
                    taille: AppSpacing.section,
                  ),
                  Ecart.hMd,
                  Expanded(
                    child: Text(
                      phrase,
                      key: const ValueKey<String>('avant-salle-statut'),
                      style: palette.inkStrong.applyTo(
                        textes.titleMedium ?? const TextStyle(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_attenteLongue) ...<Widget>[
            Ecart.vXs,
            Text(
              t.avantSalle.entree.lente,
              key: const ValueKey<String>('avant-salle-lente'),
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Ou en est le cours, a l'heure du serveur ; `null` sans heure sure.
  String? _phraseDebut() {
    final DateTime? debut = widget.debutUtc;
    if (debut == null || !widget.heureSure || widget.heureInconnue) return null;
    final Duration reste = debut.difference(_maintenant());
    if (reste <= -const Duration(minutes: 1)) {
      return phraseAvecValeur(
        (String d) => t.enseignant.journee.commenceDepuis(duree: d),
        LibellesGroupe.dureeLisible(-reste),
      );
    }
    final String heure = heureChezMoi(debut);
    if (reste <= Duration.zero) return t.avantSalle.debutA(heure: heure);
    return phraseAvecValeur(
      (String d) => t.avantSalle.debutDans(heure: heure, duree: d),
      LibellesGroupe.dureeLisible(
        Duration(minutes: (reste.inSeconds / 60).ceil()),
      ),
    );
  }

  /// L'heure d'ouverture, puis « Rejoindre la salle » a l'ouverture.
  Widget _heure(TextTheme textes, AppPalette palette, bool horsLigne) {
    final bool telephone =
        MediaQuery.sizeOf(context).width < AppGabarit.seuilTablette;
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
          if (_phraseDebut() case final String debut) ...<Widget>[
            Ecart.vXs,
            Text(
              debut,
              key: const ValueKey<String>('avant-salle-debut'),
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ],
          if (widget.preparation case final Widget preparation) ...<Widget>[
            Ecart.vLg,
            preparation,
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
            // Aucune phrase sur l'heure du serveur ; l'essai reste l'action de
            // l'instant, l'entree reste possible.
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
            if (_phraseEntree() case final String phrase) ...<Widget>[
              Semantics(
                liveRegion: true,
                child: Text(
                  phrase,
                  key: const ValueKey<String>('avant-salle-entrerez'),
                  style: palette.inkStrong.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                ),
              ),
              Ecart.vMd,
            ],
            // L'action de l'ecran est le bouton plein du parcours (`affirmee`,
            // comme « Continuer »), sur toute la largeur de sa carte au
            // telephone ; plus large, la carte garde sa largeur de lecture et
            // le bouton sa place.
            Builder(
              builder: (BuildContext _) {
                final Widget rejoindre = ActionPrincipale(
                  key: const ValueKey<String>('avant-salle-rejoindre'),
                  libelle: t.avantSalle.rejoindre,
                  affirmee: true,
                  enCours: _entree,
                  onPress: () => unawaited(_rejoindre()),
                  pleineLargeur: telephone,
                );
                return telephone
                    ? rejoindre
                    : Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: IntrinsicWidth(child: rejoindre),
                      );
              },
            ),
          ],
        ],
      ),
    );
  }

  /// L'essai de la camera et du micro, sur l'appareil seulement.
  Widget _essaiCarte(
    TextTheme textes,
    AppPalette palette,
    bool bureau,
    double hauteurImage, {
    bool deuxColonnes = false,
  }) {
    final PistesEssai? pistes = _pistes;
    final Widget? apercu = pistes?.apercu();
    // R-12 : les deux interrupteurs (camera, micro), seulement quand les
    // pistes les offrent ; en entree, il n'y a plus rien a regler.
    final PistesReglables? reglable = pistes is PistesReglables
        ? pistes as PistesReglables
        : null;
    final bool cameraCoupee = reglable?.cameraCoupee ?? false;
    final bool microCoupe = reglable?.microCoupe ?? false;
    final bool cameraRefusee =
        apercu == null && !cameraCoupee && (pistes?.cameraRefusee ?? false);
    List<AppareilEssai> cameras = <AppareilEssai>[
      for (final AppareilEssai a in _appareils)
        if (a.camera) a,
    ];
    // Safari iOS n'enumere souvent qu'une camera ; sur un telephone ou une
    // tablette, le cote avant / arriere reste offert.
    final bool mobile =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android;
    // L'appareil ouvert se lit par son vrai nom, avant la liste des cotes.
    final String? nomOuvert = _nomChoisi(
      cameras,
      nomsAppareils(cameras, camera: true),
      pistes?.cameraId,
    );
    if (mobile && cameras.length < 2 && pistes != null) {
      cameras = <AppareilEssai>[
        AppareilEssai(
          id: cameraAvantId,
          libelle: t.avantSalle.appareils.cameraAvant,
          camera: true,
        ),
        AppareilEssai(
          id: cameraArriereId,
          libelle: t.avantSalle.appareils.cameraArriere,
          camera: true,
        ),
      ];
    }
    // Un haut-parleur ou un ecouteur est une sortie, pas un micro : « Changer
    // de micro » ne les propose plus.
    final List<AppareilEssai> micros = <AppareilEssai>[
      for (final AppareilEssai a in _appareils)
        if (!a.camera && !estSortieAudio(a.libelle)) a,
    ];
    // « Camera avant », « Haut-parleur », jamais « camera 1, facing front ».
    final List<String> nomsCameras =
        cameras.any((AppareilEssai a) => a.id == cameraAvantId)
        ? <String>[for (final AppareilEssai a in cameras) a.libelle]
        : nomsAppareils(cameras, camera: true);
    final List<String> nomsMicros = nomsAppareils(micros, camera: false);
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
          // En entree, aucun bouton : la salle s'ouvre, il n'y a plus rien a
          // choisir ici.
          if (widget.entree == null) ...<Widget>[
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
          ],
        ]);
      case EtatEssai.ouverture:
        // Le meme cadre que l'image : rien ne bouge quand elle arrive (le
        // niveau du micro et le conseil de Praxis restent a leur place).
        lignes.add(
          _cadreImage(
            palette,
            bureau,
            hauteurImage,
            Semantics(
              liveRegion: true,
              child: Text(
                t.avantSalle.essaiOuverture,
                key: const ValueKey<String>('avant-salle-ouverture'),
                textAlign: TextAlign.center,
                style: corps,
              ),
            ),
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
          if (widget.entree == null) ...<Widget>[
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
          ],
        ]);
      case EtatEssai.ouvert:
        final List<Widget> tout = <Widget>[
          _cadreImage(
            palette,
            bureau,
            hauteurImage,
            apercu != null
                ? Semantics(
                    label: widget.tutoiement
                        ? t.avantSalle.apercuTutoie
                        : t.avantSalle.apercu,
                    image: true,
                    child: apercu,
                  )
                : Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: cameraCoupee
                        // R-12 : « mon avatar si elle est fermee » : la
                        // camera fermee ICI se dit, elle n'est pas une panne.
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              ExcludeSemantics(
                                child: IconTheme(
                                  data: palette.inkMuted.asIconTheme(
                                    size: AppSpacing.section,
                                  ),
                                  child: Icon(AppIcons.cameraCoupee.repos),
                                ),
                              ),
                              Ecart.vSm,
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  widget.tutoiement
                                      ? t.avantSalle.tu.cameraCoupee
                                      : t.avantSalle.cameraCoupee,
                                  key: const ValueKey<String>(
                                    'avant-salle-camera-coupee',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: corps,
                                ),
                              ),
                            ],
                          )
                        : cameraRefusee
                        // Revue du 04/12/2026, point 4 : la camera refusee,
                        // micro accorde, se nomme ; elle se repare dans les
                        // reglages du site.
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
          if (cameraRefusee && widget.entree == null) ...<Widget>[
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
          const _Coupure(),
          if (reglable != null && widget.entree == null) ...<Widget>[
            Ecart.vMd,
            _Interrupteur(
              key: const ValueKey<String>('avant-salle-interrupteur-camera'),
              libelle: t.avantSalle.reglages.camera,
              etat: cameraCoupee
                  ? t.avantSalle.reglages.fermee
                  : t.avantSalle.reglages.ouverte,
              detail:
                  _nomChoisi(cameras, nomsCameras, _cameraChoisie) ?? nomOuvert,
              actif: !cameraCoupee,
              onChange: (bool v) async {
                await reglable.reglerCamera(actif: v);
                if (mounted) setState(() {});
              },
            ),
          ],
          if (cameras.length > 1 && widget.entree == null) ...<Widget>[
            Ecart.vSm,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: MenuActions(
                key: const ValueKey<String>('avant-salle-changer-camera'),
                libelle: t.avantSalle.changerCamera,
                etiquette: true,
                actions: <EntreeAction>[
                  for (int i = 0; i < cameras.length; i++)
                    EntreeAction(
                      // Une coche sur l'appareil choisi.
                      icone:
                          cameras[i].id == (_cameraChoisie ?? pistes?.cameraId)
                          ? AppIcons.succes
                          : null,
                      libelle: nomsCameras[i],
                      onChoix: () =>
                          unawaited(_ouvrirEssai(cameraId: cameras[i].id)),
                    ),
                ],
              ),
            ),
          ],
          Ecart.vLg,
          Text(_microTitre, style: corps),
          Ecart.vSm,
          _NiveauMicro(niveau: pistes!.niveau, titre: _microTitre),
          Ecart.vXs,
          Semantics(
            liveRegion: true,
            child: Text(
              microCoupe
                  ? (widget.tutoiement
                        ? t.avantSalle.tu.microCoupe
                        : t.avantSalle.microCoupe)
                  : _entendu
                  ? (widget.tutoiement
                        ? t.avantSalle.tu.microEntendu
                        : t.avantSalle.microEntendu)
                  : (widget.tutoiement
                        ? t.avantSalle.tu.microParlez
                        : t.avantSalle.microParlez),
              key: const ValueKey<String>('avant-salle-micro-phrase'),
              style: discret,
            ),
          ),
          // L'essai n'ouvre pas le micro dans la salle : l'eleve y entre muet,
          // et le serveur ne lui rend la parole qu'avec l'enseignant (D-008).
          if (widget.suitLeCours) ...<Widget>[
            Ecart.vXs,
            Text(
              widget.tutoiement
                  ? t.avantSalle.tu.microEleve
                  : t.avantSalle.microEleve,
              key: const ValueKey<String>('avant-salle-micro-eleve'),
              style: discret,
            ),
          ],
          if (reglable != null && widget.entree == null) ...<Widget>[
            Ecart.vMd,
            _Interrupteur(
              key: const ValueKey<String>('avant-salle-interrupteur-micro'),
              libelle: t.avantSalle.reglages.micro,
              etat: microCoupe
                  ? t.avantSalle.reglages.coupe
                  : t.avantSalle.reglages.ouvert,
              detail: _nomChoisi(micros, nomsMicros, pistes.microId),
              actif: !microCoupe,
              onChange: (bool v) async {
                await reglable.reglerMicro(actif: v);
                if (mounted) setState(() {});
              },
            ),
          ],
          if (micros.length > 1 && widget.entree == null) ...<Widget>[
            Ecart.vSm,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: MenuActions(
                key: const ValueKey<String>('avant-salle-changer-micro'),
                libelle: t.avantSalle.changerMicro,
                etiquette: true,
                actions: <EntreeAction>[
                  for (int i = 0; i < micros.length; i++)
                    EntreeAction(
                      icone: micros[i].id == pistes.microId
                          ? AppIcons.succes
                          : null,
                      libelle: nomsMicros[i],
                      onChoix: () =>
                          unawaited(_ouvrirEssai(microId: micros[i].id)),
                    ),
                ],
              ),
            ),
          ],
          // R-12 : « Haut-parleur : Ecouter un son ». Un bip court joue par
          // l'appareil sur sa sortie par defaut ; rien ne part sur le reseau.
          if (widget.entree == null) ...<Widget>[
            Ecart.vSm,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: const ValueKey<String>('avant-salle-son'),
                libelle: t.avantSalle.ecouterSon,
                icone: AppIcons.libelleAudio,
                fleche: false,
                enCours: _sonEnCours,
                onPress: () => unawaited(_ecouterSon()),
              ),
            ),
            if (_son != _EtatSon.repos)
              Semantics(
                liveRegion: true,
                child: Text(
                  _son == _EtatSon.echec
                      ? t.avantSalle.sonEchec
                      : (widget.tutoiement
                            ? t.avantSalle.tu.sonJoue
                            : t.avantSalle.sonJoue),
                  key: const ValueKey<String>('avant-salle-son-phrase'),
                  style: _son == _EtatSon.echec
                      ? palette.inkAlert.applyTo(
                          textes.bodySmall ?? const TextStyle(),
                        )
                      : discret,
                ),
              ),
          ],
          // Chaque choix d'appareil est sous ce qu'il change ; « Arreter
          // l'essai » ferme la carte, seul, en action secondaire, au debut de
          // la ligne.
          if (widget.entree == null) ...<Widget>[
            Ecart.vLg,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: IntrinsicWidth(
                child: ActionPrincipale(
                  key: const ValueKey<String>('avant-salle-arreter'),
                  libelle: t.avantSalle.arreter,
                  niveau: NiveauAction.secondaire,
                  onPress: () => unawaited(_arreterEssai()),
                  pleineLargeur: false,
                ),
              ),
            ),
          ],
        ];
        final int coupure = tout.indexWhere((Widget w) => w is _Coupure);
        if (deuxColonnes) {
          final List<Widget> droite = tout.sublist(coupure + 1);
          if (droite.isNotEmpty && droite.first is SizedBox) {
            droite.removeAt(0);
          }
          // Ordinateur : l'image a gauche ; la camera, le micro, le son et les
          // appareils a droite ; tout tient sans defiler.
          lignes.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: tout.sublist(0, coupure),
                  ),
                ),
                Ecart.hLg,
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: droite,
                  ),
                ),
              ],
            ),
          );
        } else {
          lignes.addAll(tout.where((Widget w) => w is! _Coupure));
        }
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: lignes,
      ),
    );
  }

  /// Le nom lisible de l'appareil ouvert : celui dont l'identifiant est [id],
  /// ou l'unique appareil de la liste ; `null` sinon (jamais un nom devine).
  String? _nomChoisi(List<AppareilEssai> liste, List<String> noms, String? id) {
    for (int i = 0; i < liste.length; i++) {
      if (id != null && liste[i].id == id) return noms[i];
    }
    return liste.length == 1 ? noms.first : null;
  }

  /// Le cadre de l'image : carre au telephone, 4/3 sur grand ecran (regle des
  /// cadres de la salle). Il ne s'etire jamais, et garde sa place quand
  /// l'image arrive ou part.
  Widget _cadreImage(
    AppPalette palette,
    bool bureau,
    double hauteurMax,
    Widget contenu,
  ) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: hauteurMax),
      child: AspectRatio(
        aspectRatio: bureau ? 4 / 3 : 1,
        child: ClipRRect(
          borderRadius: AppRadius.arrondiMd,
          child: ColoredBox(
            // Le fond de la page : en sombre, surfaceSunken se confond avec la
            // carte.
            color: palette.surfaceCanvas.background,
            child: Center(child: contenu),
          ),
        ),
      ),
    ),
  );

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
                // Revue adverse : le conseil change toutes les 15 s ; il n'est
                // PAS une region vivante, sinon le lecteur d'ecran le lirait en
                // boucle.
                //
                // Un seul conseil a la fois, et la carte garde la hauteur du
                // plus long : quand le conseil tourne, rien en dessous ne
                // bouge.
                IndexedStack(
                  index: _conseil % conseils.length,
                  children: <Widget>[
                    for (int i = 0; i < conseils.length; i++)
                      Text(
                        conseils[i],
                        key: i == _conseil % conseils.length
                            ? const ValueKey<String>('avant-salle-conseil')
                            : null,
                        style: palette.inkStrong.applyTo(
                          textes.bodyLarge ?? const TextStyle(),
                        ),
                      ),
                  ],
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

/// Le repere qui coupe la carte de l'essai en deux colonnes sur ordinateur ;
/// jamais dessine.
class _Coupure extends StatelessWidget {
  const _Coupure();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Un interrupteur de l'essai : le nom, son etat en toutes lettres, l'appareil
/// choisi s'il est connu, et l'interrupteur. Un seul geste, une cible de 48.
class _Interrupteur extends StatelessWidget {
  const _Interrupteur({
    required this.libelle,
    required this.etat,
    required this.actif,
    required this.onChange,
    super.key,
    this.detail,
  });

  final String libelle;
  final String etat;

  /// L'appareil choisi (« Camera avant »), ou `null`.
  final String? detail;
  final bool actif;
  final Future<void> Function(bool) onChange;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return MergeSemantics(
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '$libelle · $etat',
                  style: palette.inkStrong.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                ),
                if (detail != null && detail!.isNotEmpty)
                  Text(
                    detail!,
                    style: palette.inkMuted.applyTo(
                      textes.bodySmall ?? const TextStyle(),
                    ),
                  ),
              ],
            ),
          ),
          Ecart.hMd,
          Switch(value: actif, onChanged: (bool v) => unawaited(onChange(v))),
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
        // Un rail contraste (filet fort sur fond creux), plus haut : sur la
        // carte il disparaissait.
        child: SizedBox(
          height: AppSpacing.md,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.surfaceSunken.background,
              border: Border.fromBorderSide(
                palette.borderStrong.asBorderSide(),
              ),
              borderRadius: AppRadius.arrondiXs,
            ),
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
