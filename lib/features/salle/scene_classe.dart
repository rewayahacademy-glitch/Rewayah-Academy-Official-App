// La scene de `/salle` en mode Classe, sortie de `salle_page.dart`.
//
// Les visages en grille ([GrilleVisages]), chacun dans LE cadre de la salle
// ([CadreVisage]) ; sa propre image est le dernier cadre, jamais un objet
// flottant ; « Ouvrir le Coran » se pose sous la grille, jamais sur un visage ;
// seul dans la salle, la scene d'attente.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/pause_seance/port_pause_seance.dart'
    show MotifPause, PauseSeance, StatutPause;
import '../../core/salle_attente/port_salle_attente.dart';
import '../../core/seance_annulee/motif_annulation.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/video/livekit_session_provider.dart';
import '../../core/video/video_session_provider.dart';
import '../../core/video/video_sobre.dart';
import '../../core/vivant/entree/praxis_pancarte.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/cadre_visage.dart';
import '../../core/widgets/grille_visages.dart';
import '../../core/widgets/porte_lumiere.dart';
import '../../core/widgets/scene_attente.dart';
import '../admin_planning/feuille_nouvelle_date.dart' show quandSeanceReportee;
import '../salle_seance/media_salle.dart';
import 'scene_pause.dart';
import 'vue_salle.dart';

/// La scene : les visages en grille, soi-meme en dernier, et ce qui
/// s'affiche quand on est seul.
///
/// MODES-AFFICHAGE §3 : l'enseignant d'abord (chez l'eleve, l'ordre de la
/// vue), l'eleve qui recite en premier, soi-meme en dernier ; l'ordre ne
/// change pas quand quelqu'un parle (l'anneau suffit).
class SceneClasse extends StatelessWidget {
  /// Cree la scene.
  const SceneClasse({
    required this.vue,
    super.key,
    this.attendu,
    this.recitant,
    this.menuPour,
    this.moiDejaEnCadre = false,
    this.tutoie = false,
    this.fond = false,
    this.sceneVideo = SceneVideo.ordinaire,
    this.eleveInterrompu = false,
    this.elevesPartis = const <String>[],
    this.apresLaFin = false,
    this.actionApresFin,
    this.pause,
    this.attente,
    this.attenteEnLecture = false,
    this.enseignantParti = false,
  });

  /// Vrai quand cet eleve a deja vu l'enseignant dans la salle et qu'il n'y est
  /// plus : la scene le dit, comme l'annonce de tete, jamais « en classe » ni «
  /// pas encore arrive ».
  final bool enseignantParti;

  /// Vrai tant que le serveur n'a pas encore dit qui est la (premiere lecture) :
  /// la scene n'affirme alors rien sur l'enseignant.
  final bool attenteEnLecture;

  /// L'etat d'attente de la seance, tel que le serveur le rend
  /// (`salle_etat_attente`), lu pour l'eleve et pour le tuteur qui observe tant
  /// que personne d'autre n'est la. La pancarte et la scene d'attente disent ce
  /// qui se passe vraiment (un remplacant recherche, un remplacant qui arrive,
  /// la seance reportee ou annulee et pourquoi) ; `null` (lecture pas encore
  /// faite, en echec, autre role) : la phrase d'avant.
  final EtatAttenteSalle? attente;

  /// La pause de la seance, telle que le serveur la rend. Quand elle est EN
  /// COURS, la scene de la classe cede la place a la scene de la pause (Praxis,
  /// le compte a rebours de la reprise servie).
  final PauseSeance? pause;

  /// Un eleve est entre puis sorti du direct (meme reponse que le panneau,
  /// `etatEleveEnSalle`) : la scene d'attente le dit.
  final bool eleveInterrompu;

  /// Les prenoms des eleves qui ont quitte la salle, quand il ne reste
  /// personne : la scene le dit, sans parler de coupure.
  final List<String> elevesPartis;

  /// Seul dans la salle, on ne dit plus « pas encore arrive » (la seance est
  /// finie, plus personne n'est attendu) : la scene dit la fin et porte
  /// l'action de sortie.
  final bool apresLaFin;

  /// Le seul geste de la scene apres la fin, seul dans la salle : l'enseignant
  /// ouvre le cahier de transmission, l'eleve quitte. Il remplace « Ouvrir le
  /// Coran » : on ne presente plus rien.
  final ({String libelle, VoidCallback onPress})? actionApresFin;

  /// Ce que la salle montre, pour LA politique video ([videoMontree]) : parole
  /// donnee, support a l'ecran.
  final SceneVideo sceneVideo;

  /// VISAGES : vrai quand cette scene est LA scene en mode Classe
  /// (`ModeScene.classe`) : le visuel de l'ouverture (le symbole et sa porte de
  /// lumiere, [PorteLumiere]) se pose en fond, a tres faible opacite, SOUS les
  /// visages. Faux (par defaut) quand la scene vit a cote d'un document ou du
  /// tableau : jamais de fond la.
  final bool fond;

  /// La cle du fond doux de la scene (tests, captures).
  static const Key cleFond = ValueKey<String>('scene-classe-fond');

  /// L'opacite du fond doux, theme clair : une image decorative, jamais un
  /// texte (aucune opacite sur du texte).
  static const double opaciteFondClair = 0.07;

  /// L'opacite du fond doux, theme sombre : le violet du symbole se lit
  /// moins sur la nuit de la page.
  static const double opaciteFondSombre = 0.12;

  /// L'eleve devant l'ecran est un enfant, les phrases d'attente lui disent «
  /// tu » (l'age est lu sur le serveur par la page, jamais devine ici).
  final bool tutoie;

  /// **une personne, un cadre**. Vrai quand l'image de la personne devant
  /// l'ecran a deja son cadre ailleurs (la vignette de l'enseignant) : la scene
  /// ne la montre pas une seconde fois.
  final bool moiDejaEnCadre;

  final VueSalle vue;

  /// Le prenom de l'enseignant attendu, pour l'attente de l'eleve.
  final String? attendu;

  /// Point 2 : l'identite de l'eleve qui recite, mis en avant chez tous
  /// (premier cadre, marque « Recite »), ou `null`.
  final String? recitant;

  /// Le menu des gestes sur un cadre (enseignant, `can_moderate`), ou `null`.
  final Widget? Function(ParticipantSalle, {required bool recite})? menuPour;

  /// La hauteur d'une rangee de la bande de l'observateur (presentation
  /// lue, `_CorpsDocument`) : deux respirations.
  static const double _hauteurPlancher = AppSpacing.respiration * 2;

  /// L'ecart entre deux cadres : 16.
  static const double _ecart = AppSpacing.lg;

  /// Le nombre de colonnes de la bande de l'observateur pour [total]
  /// cadres dans [gabarit].
  static int _colonnes(int total, Gabarit gabarit) => switch (total) {
    2 => gabarit.estLarge ? 2 : 1,
    3 || 4 => 2,
    _ => gabarit.estLarge ? 3 : 2,
  };

  /// TB-RC (TB_RAPPORT §d n° 5 et 11) : la hauteur ou toutes les rangees de
  /// [total] cadres tiennent a leur plancher, sans defilement interne (la
  /// bande de la scene de l'observateur).
  static double hauteurEntiere(int total, Gabarit gabarit) {
    final int colonnes = _colonnes(total, gabarit);
    final int lignes = (total + colonnes - 1) ~/ colonnes;
    return lignes * _hauteurPlancher + (lignes - 1) * _ecart;
  }

  /// La premiere rangee a son plancher, et l'ecart qui la suit.
  static const double premiereRangee = _hauteurPlancher + _ecart;

  /// La cle de la zone de l'action sous la grille (tests, captures).
  static const Key cleAction = ValueKey<String>('scene-classe-action');

  /// La cle de son propre cadre quand on est seul dans la salle, camera allumee
  /// (tests, captures).
  static const Key cleMoiSeul = ValueKey<String>('scene-classe-moi-seul');

  /// La largeur maximale de son propre cadre quand on est seul : celle d'un
  /// cadre de la grille ([largeurMaxCadre]). En dessous, il prend toute la
  /// largeur du bloc d'attente.
  static const double largeurMoiSeul = largeurMaxCadre;

  /// LE cadre vivant de [identite] hors de la grille (la vignette de l'eleve,
  /// la capsule de l'enseignant, la bande de cote) : le meme widget que dans la
  /// grille, nourri par le moteur (image, micro, parole). `null` : la personne
  /// n'est pas dans la salle.
  static Widget? cadreHorsGrille(
    VueSalle vue,
    String identite, {
    String? recitant,
    String? libelleNom,
    Widget? coin,
    bool detache = false,
    SceneVideo sceneVideo = SceneVideo.ordinaire,
  }) {
    for (final ParticipantSalle p in <ParticipantSalle>[
      ?vue.moi,
      ?vue.dominant,
      ...vue.autres,
    ]) {
      if (p.identite == identite) {
        return _CadreParticipant(
          key: ValueKey<String>('cadre-hors-grille-${p.identite}'),
          participant: p,
          moi: p.estLocal,
          recite: recitant != null && p.identite == recitant,
          // CAMARADES (12/11/2026), VIDEO-SOBRE (03/12/2026) : la regle de
          // la video, a un seul endroit ([videoMontree]).
          videoPermise: videoMontree(
            vue,
            p.identite,
            recitant: recitant,
            scene: sceneVideo,
          ),
          libelleNom: libelleNom,
          coin: coin,
          detache: detache,
        );
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    // Les distants dans l'ordre de lecture que la vue a decide : le role
    // attendu d'abord, les autres ensuite.
    final List<ParticipantSalle> ordre = <ParticipantSalle>[
      if (vue.dominant case final ParticipantSalle premier) premier,
      ...vue.autres,
    ];
    // Point 2 : l'eleve qui recite passe en premier, le reste garde son
    // ordre.
    final List<ParticipantSalle> distants = <ParticipantSalle>[
      ...ordre.where((ParticipantSalle p) => p.identite == recitant),
      ...ordre.where((ParticipantSalle p) => p.identite != recitant),
    ];

    // Sa propre image est le DERNIER cadre de la grille, et seulement quand la
    // camera publie (« elle disparait si sa camera est coupee ») ; jamais quand
    // elle a deja un cadre ailleurs.
    final ParticipantSalle? moi = switch (vue.moi) {
      final ParticipantSalle local when local.camera && !moiDejaEnCadre =>
        local,
      _ => null,
    };
    final ({String libelle, VoidCallback onPress})? action =
        ActionSousLaScene.de(context);

    // La pause en cours prend la scene. Le serveur seul dit qu'elle a commence
    // ; la reprise est son heure, jamais une heure de l'appareil.
    final DateTime? reprise = pause?.repriseUtc;
    if (pause?.statut == StatutPause.enCours && reprise != null) {
      return Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: ScenePause(
          repriseUtc: reprise,
          priere: pause!.motif == MotifPause.priere,
          tutoie: tutoie,
        ),
      );
    }

    // Aucun cadre ne touche le bord de l'ecran (16 de chaque cote) ni ne passe
    // sous les commandes (16 dessous ; telephone couche, la marge de la barre
    // suffit).
    final bool couchee = SceneCouchee.de(context);
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        couchee ? 0 : AppSpacing.lg,
      ),
      // Le relais garde la memoire de la scene (quelqu'un est-il deja venu ?)
      // et laisse Praxis baisser sa pancarte quand l'attente s'en va ; la
      // grille est la, entiere, des la premiere image.
      child: _RelaisPancarte(
        seul: distants.isEmpty,
        pancarte: fond && !apresLaFin,
        construireSeul: (GlobalKey cle, {required bool premier}) => _Seul(
          role: vue.role,
          attente: attente,
          attenteEnLecture: attenteEnLecture,
          enseignantParti: enseignantParti,
          eleveInterrompu: eleveInterrompu,
          elevesPartis: elevesPartis,
          apresLaFin: apresLaFin,
          attendu: attendu,
          tutoie: tutoie,
          action: apresLaFin ? actionApresFin : action,
          // Camera allumee, son propre cadre sous la scene d'attente.
          moi: moi,
          pancarte: fond,
          premier: premier,
          clePraxis: cle,
        ),
        grille: () => Stack(
          children: <Widget>[
            if (fond) const Positioned.fill(child: _FondDoux()),
            Positioned.fill(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: GrilleVisages(
                      ecart: couchee ? AppSpacing.sm : AppSpacing.lg,
                      coteMin: couchee ? SceneCouchee.coteMin : coteMinCadre,
                      pagesSurLeCote: couchee,
                      enFile: SceneCouchee.enFileDe(context),
                      cadres: <EntreeGrille>[
                        for (final ParticipantSalle p in distants)
                          EntreeGrille(
                            cle: ValueKey<String>(p.identite),
                            cadre: _CadreParticipant(
                              participant: p,
                              moi: p.estLocal,
                              recite: p.identite == recitant,
                              // CAMARADES : chez un eleve, un camarade est en
                              // video seulement pendant qu'il recite
                              // ([videoMontree]).
                              videoPermise: videoMontree(
                                vue,
                                p.identite,
                                recitant: recitant,
                                scene: sceneVideo,
                              ),
                              menu: menuPour?.call(
                                p,
                                recite: p.identite == recitant,
                              ),
                            ),
                          ),
                        if (moi case final ParticipantSalle local)
                          EntreeGrille(
                            cle: ValueKey<String>(local.identite),
                            // Couper sa camera retire son cadre tout de suite.
                            attendreAuDepart: false,
                            cadre: _CadreParticipant(
                              participant: local,
                              moi: true,
                            ),
                          ),
                      ],
                    ),
                  ),
                  // « Ouvrir le Coran » : sous la grille, centre, jamais sur un
                  // visage.
                  if (action != null && !couchee) ...<Widget>[
                    Ecart.vLg,
                    Center(
                      key: cleAction,
                      child: ActionSousLaScene.bouton(action),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Entre l'attente et la grille.
///
/// - Seul : l'attente, avec « premier arrive » tant que personne d'autre n'est
/// venu dans cette scene.
/// - Quelqu'un arrive : la grille est montee tout de suite, utilisable ; par
/// dessus, sans recevoir aucun geste et hors de la semantique, Praxis baisse sa
/// pancarte a l'endroit ou il etait et s'efface
/// ([AppMouvement.baissePancarte]). Rien ne se rejoue sous « Reduire les
/// animations ».
class _RelaisPancarte extends StatefulWidget {
  const _RelaisPancarte({
    required this.seul,
    required this.pancarte,
    required this.construireSeul,
    required this.grille,
  });

  final bool seul;

  /// La pancarte peut paraitre dans cette scene.
  final bool pancarte;

  final Widget Function(GlobalKey cle, {required bool premier}) construireSeul;
  final Widget Function() grille;

  @override
  State<_RelaisPancarte> createState() => _EtatRelaisPancarte();
}

class _EtatRelaisPancarte extends State<_RelaisPancarte>
    with SingleTickerProviderStateMixin {
  final GlobalKey _clePraxis = GlobalKey(debugLabel: 'praxis-pancarte');
  late final AnimationController _sortie = AnimationController(
    vsync: this,
    duration: AppMouvement.baissePancarte,
  );
  late bool _accompagne = !widget.seul;

  /// Praxis tel qu'il etait au depart de l'attente, et ou.
  PraxisPancarte? _partant;
  Offset _ou = Offset.zero;

  @override
  void didUpdateWidget(_RelaisPancarte ancien) {
    super.didUpdateWidget(ancien);
    if (widget.seul) return;
    if (ancien.seul) {
      // L'attente part : on releve Praxis avant qu'il soit retire.
      final Widget? praxis = _clePraxis.currentWidget;
      final RenderObject? boite = _clePraxis.currentContext?.findRenderObject();
      final RenderObject? ici = context.findRenderObject();
      if (praxis is PraxisPancarte &&
          boite is RenderBox &&
          boite.hasSize &&
          ici is RenderBox &&
          !AppMouvement.mouvementReduit(context)) {
        _partant = praxis;
        _ou = boite.localToGlobal(Offset.zero, ancestor: ici);
        _sortie.forward(from: 0);
      }
    }
    _accompagne = true;
  }

  @override
  void dispose() {
    _sortie.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.seul) {
      return widget.construireSeul(_clePraxis, premier: !_accompagne);
    }
    // La meme structure a chaque image : la grille n'est jamais remontee
    // quand Praxis a fini de partir.
    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        widget.grille(),
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: AnimatedBuilder(
                animation: _sortie,
                builder: (BuildContext context, Widget? _) {
                  final PraxisPancarte? p = _partant;
                  if (p == null || !_sortie.isAnimating) {
                    return const SizedBox.shrink();
                  }
                  return CustomSingleChildLayout(
                    delegate: _PoseAuPoint(_ou),
                    child: PraxisPancarte(
                      phrase: p.phrase,
                      precision: p.precision,
                      largeur: p.largeur,
                      presente: false,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Pose un enfant, a sa taille, a un point donne de la scene.
class _PoseAuPoint extends SingleChildLayoutDelegate {
  _PoseAuPoint(this.point);

  final Offset point;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) => point;

  @override
  bool shouldRelayout(_PoseAuPoint ancien) => ancien.point != point;
}

/// Le fond doux de la scene en mode Classe (VISAGES, point 8) : le visuel de
/// l'ouverture, le symbole de la marque et sa porte de lumiere
/// ([PorteLumiere], qui pose le logo par `BrandLogo`), centre, a tres faible
/// opacite, derriere la grille. Decoratif : exclu de la semantique, ne recoit
/// aucun geste. Immobile : rien a reduire sous « Reduire les animations ».
class _FondDoux extends StatelessWidget {
  const _FondDoux();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: RepaintBoundary(
        child: Opacity(
          key: SceneClasse.cleFond,
          opacity: AppPalette.of(context).estSombre
              ? SceneClasse.opaciteFondSombre
              : SceneClasse.opaciteFondClair,
          child: const Center(
            child: FractionallySizedBox(
              widthFactor: 0.8,
              heightFactor: 0.8,
              child: FittedBox(child: PorteLumiere()),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Le cadre d'un participant de la salle : [CadreVisage], nourri par le
/// moteur (son image) et par la parole en direct.
///
/// Lot salle 3, audit reseau (e) : un changement d'orateur seul ne
/// reconstruit pas la page ; c'est ce cadre, et lui seul, qui l'ecoute.
class _CadreParticipant extends ConsumerStatefulWidget {
  const _CadreParticipant({
    required this.participant,
    required this.moi,
    super.key,
    this.recite = false,
    this.menu,
    this.libelleNom,
    this.coin,
    this.detache = false,
    this.videoPermise = true,
  });

  final ParticipantSalle participant;

  /// CAMARADES : faux quand la regle de la salle ([videoMontree]) ne montre pas
  /// la camera de cette personne a qui regarde : le cadre garde sa photo, ou sa
  /// couleur et son initiale.
  final bool videoPermise;
  final bool moi;
  final bool recite;
  final Widget? menu;

  /// Voir [CadreVisage.libelleNom] et [CadreVisage.coin].
  final String? libelleNom;
  final Widget? coin;
  final bool detache;

  @override
  ConsumerState<_CadreParticipant> createState() => _CadreParticipantEtat();
}

class _CadreParticipantEtat extends ConsumerState<_CadreParticipant> {
  late bool _parle = widget.participant.parle;
  StreamSubscription<List<ParticipantSalle>>? _abonnement;

  @override
  void initState() {
    super.initState();
    try {
      _abonnement = ref
          .read(moteurSalleProvider)
          .participants
          .listen(_surParticipants);
    } on StateError {
      // Un moteur a flux unique (demonstration) : la parole reste celle de
      // la liste recue.
      _abonnement = null;
    }
  }

  void _surParticipants(List<ParticipantSalle> liste) {
    if (!mounted) return;
    for (final ParticipantSalle p in liste) {
      if (p.identite == widget.participant.identite) {
        if (p.parle != _parle) setState(() => _parle = p.parle);
        return;
      }
    }
  }

  @override
  void dispose() {
    unawaited(_abonnement?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ParticipantSalle p = widget.participant;
    // **L'ecran ne recoit pas une piste, il recoit un widget deja monte** :
    // aucun import de `livekit_client` ici.
    final VideoSessionProvider moteur = ref.watch(moteurSalleProvider);
    final Widget? image = widget.videoPermise
        ? moteur.renduVideo(p.identite)
        : null;
    return CadreVisage(
      nom: widget.moi ? t.salle.vousMeme : p.nom,
      prenom: p.prenomSeul,
      image: image,
      // La photo de chaque personne se lit par son id a la source unique ; le
      // serveur dit si l'appelant peut la voir.
      personneId: p.identite.isEmpty ? null : p.identite,
      microCoupe: !p.micro,
      parle: _parle,
      recite: widget.recite,
      menu: widget.menu,
      libelleNom: widget.libelleNom,
      coin: widget.coin,
      detache: widget.detache,
      // RA-STAFF : la direction est montree par l'icone de l'academie.
      staff: estStaff(p.role) || estDirection(p),
    );
  }
}

/// Seul dans la salle.
///
/// Lot salle 2 : l'attente etait un texte blanc sur gris clair, illisible. Elle
/// se pose sur sa propre surface teintee du theme (`surfaceSunken`, jamais du
/// blanc pur), avec l'ornement de la marque, un titre qui nomme qui l'on attend
/// et une phrase : ce qui se passe et quoi faire. Encre de la surface
/// (contraste > 4,5:1, clair et sombre). Le depart de l'enseignant ramene ici.
class _Seul extends StatelessWidget {
  const _Seul({
    required this.role,
    this.attente,
    this.attenteEnLecture = false,
    this.enseignantParti = false,
    this.eleveInterrompu = false,
    this.elevesPartis = const <String>[],
    this.apresLaFin = false,
    this.attendu,
    this.action,
    this.moi,
    this.tutoie = false,
    this.pancarte = false,
    this.premier = true,
    this.clePraxis,
  });

  /// Praxis tient la pancarte au centre de la scene, le symbole de la marque
  /// dessous. Vrai seulement pour LA scene du mode Classe (aucun document
  /// ouvert, [SceneClasse.fond]) et avant la fin prevue.
  final bool pancarte;

  /// Personne d'autre n'est encore venu dans cette scene : « Vous etes le
  /// premier arrive. » ne se dit qu'alors.
  final bool premier;

  /// La cle de Praxis, pour que le relais le retrouve quand l'attente part.
  final GlobalKey? clePraxis;

  /// La seance est finie ; la scene ne dit plus qui on attend.
  final bool apresLaFin;

  /// Voir [SceneClasse.attenteEnLecture].
  final bool attenteEnLecture;

  /// Voir [SceneClasse.enseignantParti].
  final bool enseignantParti;

  /// L'etat d'attente servi ([SceneClasse.attente]).
  final EtatAttenteSalle? attente;

  final bool tutoie;

  /// L'eleve est entre puis sorti du direct.
  final bool eleveInterrompu;

  /// Les prenoms des eleves partis ([SceneClasse.elevesPartis]).
  final List<String> elevesPartis;

  /// Soi-meme, camera allumee et sans cadre ailleurs, ou `null` : la scene
  /// d'attente seule.
  final ParticipantSalle? moi;

  final RoleSalle role;

  /// L'action de la scene (« Ouvrir le Coran »), posee sous la phrase
  /// d'attente, jamais dessus ; `null` ailleurs.
  final ({String libelle, VoidCallback onPress})? action;

  /// Le prenom de l'enseignant attendu (eleve), s'il est connu. Le titre Sayyid
  /// / Sayyida n'est pas lu dans `/salle` : le prenom seul, jamais « le
  /// professeur ».
  final String? attendu;

  /// La cle de l'attente (tests, captures).
  static const Key cle = ValueKey<String>('salle-attente');

  /// La largeur du cadre de soi sous l'attente : toute la largeur utile du
  /// bloc (les memes bords que la phrase), bornee comme un cadre de la
  /// grille, et jamais plus que ce que la hauteur restante permet en 4:3
  /// (le symbole, les deux phrases, les ecarts et l'action sont deja la).
  /// Plancher : le plus petit cadre de la grille ; s'il ne tient pas (petit
  /// telephone, texte agrandi), `null` : pas de cadre du tout, jamais un
  /// cadre coupe ni un bloc qui defile pour lui.
  double? _largeurMoiSeul(
    BuildContext context,
    BoxConstraints c,
    (String, String) phrase, {
    required bool avecAction,
  }) {
    final double utile = math.max(0, c.maxWidth - 2 * AppSpacing.xxl);
    final double cible = math.min(SceneClasse.largeurMoiSeul, utile);
    if (!c.maxHeight.isFinite) return cible;
    final double reste =
        c.maxHeight - _pris(context, c, phrase, avecAction: avecAction);
    if (reste < coteMinCadre) return null;
    return math.min(cible, (reste * 4 / 3).floorToDouble());
  }

  /// La hauteur que prend deja l'attente, sans son propre cadre : les
  /// marges, le symbole, les deux phrases, les ecarts et l'action.
  double _pris(
    BuildContext context,
    BoxConstraints c,
    (String, String) phrase, {
    required bool avecAction,
  }) {
    final TextTheme textes = Theme.of(context).textTheme;
    final double utile = math.max(0, c.maxWidth - 2 * AppSpacing.xxl);
    double hauteurDe(String texte, TextStyle? style) {
      final TextPainter mesure = TextPainter(
        text: TextSpan(text: texte, style: style),
        textAlign: TextAlign.center,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: utile);
      final double h = mesure.height;
      mesure.dispose();
      return h;
    }

    final double cote = math.min(
      SceneAttente.coteStandard,
      c.biggest.shortestSide / 2,
    );
    return 2 * AppSpacing.xxl +
        cote +
        AppSpacing.lg +
        hauteurDe(phrase.$1, textes.titleMedium) +
        AppSpacing.sm +
        hauteurDe(phrase.$2, textes.bodyMedium) +
        AppSpacing.lg +
        (avecAction
            ? AppSpacing.lg + AppMetriques.of(context).cibleTactile
            : 0);
  }

  /// La place libre au-dessus du symbole, dans la scene d'attente de [cote] :
  /// Praxis s'y tient, les pieds juste au-dessus du symbole, sur les ondes (qui
  /// ne sont qu'un decor).
  static double _auDessusDuSymbole(double cote) =>
      cote / 2 -
      math.max(BrandLogo.minimumSymbole, cote / 4) / 2 -
      AppSpacing.sm;

  /// La largeur de Praxis et celle de son propre cadre.
  ///
  /// Praxis prend d'abord la place qui reste une fois l'attente posee (son
  /// propre cadre compris) : rien de ce qui existe ne change. S'il n'y en a pas
  /// assez (telephone, camera allumee : le cadre prend toute la hauteur libre),
  /// arbitrage du lot : Praxis garde sa plus petite taille lisible et le cadre
  /// prend le reste, tant qu'il garde le plancher d'un cadre de la grille ;
  /// sinon, Praxis n'est pas pose et la scene reste celle d'avant. Rend
  /// (largeur de Praxis ou `null`, largeur du cadre).
  (double?, double?) _placerPraxis(
    BuildContext context,
    BoxConstraints c,
    (String, String) phrase,
    (String, String?) pancarte, {
    required bool avecAction,
    required double? largeurMoi,
  }) {
    final double utile = math.max(0, c.maxWidth - 2 * AppSpacing.xxl);
    final Size panneau = PraxisPancarte.panneau(
      context,
      pancarte.$1,
      pancarte.$2,
      largeurMax: math.min(PraxisPancarte.largeurPanneauMax, utile),
    );
    // Praxis au milieu de la scene, la pancarte d'un cote : la composition
    // peut deborder des marges du bloc, jamais du bloc.
    final double place = math.max(0, c.maxWidth - 2 * AppSpacing.lg);
    double largeurAuPlus = PraxisPancarte.largeurStandard;
    while (largeurAuPlus >= PraxisPancarte.largeurMinimale &&
        PraxisPancarte.largeurCentree(largeurAuPlus, panneau) > place) {
      largeurAuPlus -= AppSpacing.xs;
    }
    if (largeurAuPlus < PraxisPancarte.largeurMinimale) {
      return (null, largeurMoi);
    }
    if (!c.maxHeight.isFinite) return (largeurAuPlus, largeurMoi);
    // La hauteur de la composition croit avec la largeur de Praxis : le
    // panneau seul a largeur nulle, puis une pente fixe.
    final double h0 = PraxisPancarte.taillePour(0, panneau).height;
    final double pente =
        (PraxisPancarte.taillePour(
              PraxisPancarte.largeurStandard,
              panneau,
            ).height -
            h0) /
        PraxisPancarte.largeurStandard;
    final double cote = math.min(
      SceneAttente.coteStandard,
      c.biggest.shortestSide / 2,
    );
    final double libre = _auDessusDuSymbole(cote);
    final double sansCadre =
        c.maxHeight - _pris(context, c, phrase, avecAction: avecAction);
    final double cadre = largeurMoi == null ? 0 : largeurMoi * 3 / 4;
    final double largeur = math.min(
      largeurAuPlus,
      ((sansCadre - cadre + libre - h0) / pente).floorToDouble(),
    );
    if (largeur >= PraxisPancarte.largeurMinimale) {
      return (largeur, largeurMoi);
    }
    if (largeurMoi == null) return (null, null);
    final double depasse = math.max(
      0,
      PraxisPancarte.taillePour(
            PraxisPancarte.largeurMinimale,
            panneau,
          ).height -
          libre,
    );
    final double reduit = math.min(
      largeurMoi,
      ((sansCadre - depasse) * 4 / 3).floorToDouble(),
    );
    if (reduit < coteMinCadre) return (null, largeurMoi);
    return (PraxisPancarte.largeurMinimale, reduit);
  }

  /// Le titre et la phrase de la scene quand la seance n'aura pas lieu comme
  /// prevu (reportee, annulee, enseignant absent sans remplacant recherche) ;
  /// `null` : la phrase de l'attente.
  (String, String)? _phraseServie(EtatAttenteSalle? lue) {
    if (lue?.absenceADire ?? false) {
      final t0 = t.classe.enseignantEnClasse;
      return (t0.absentTitre, t0.absentSuite);
    }
    switch (lue?.situation) {
      case SituationAttente.reportee:
        final DateTime? nouvelle = lue?.nouvelleDebut;
        return (
          t.snt.salle.reporteeTitre,
          nouvelle == null
              ? t.snt.salle.reportee
              : t.h18.notifications.fixeeQuand(
                  quand: quandSeanceReportee(nouvelle),
                ),
        );
      case SituationAttente.annulee:
        return (
          t.salle.refusAnnulee,
          phraseMotifAnnulation(
            lue?.motif,
            pour: tutoie ? LecteurMotif.enfant : LecteurMotif.famille,
          ),
        );
      case SituationAttente.attenteTitulaire ||
          SituationAttente.remplacantCherche ||
          SituationAttente.remplacantArrive ||
          SituationAttente.terminee ||
          null:
        return null;
    }
  }

  /// La pancarte de Praxis selon l'etat servi ; `null` : celle d'avant (attente
  /// du titulaire, seance finie, rien de lu). Aucune promesse de delai : le
  /// serveur n'en rend aucun.
  (String, String?)? _pancarteServie(
    EtatAttenteSalle? lue, {
    required bool premier,
  }) {
    final SituationAttente? situation = lue?.situation;
    if (situation == null) return null;
    final String? phrase = switch (situation) {
      // Il est deja venu, puis sorti : « pas encore » serait faux.
      SituationAttente.remplacantCherche when lue?.enseignantVenu ?? false =>
        t.classe.enseignantEnClasse.remplacantCherche,
      SituationAttente.remplacantCherche =>
        t.h18.notifications.titulaireEnRetardFoyer,
      SituationAttente.remplacantArrive =>
        role == RoleSalle.tuteurObservateur
            ? t.h18.notifications.remplacantArriveFoyer
            : tutoie
            ? t.salle.pancarte.remplacantArriveTutoie
            : t.notifications.evenements.remplacantArrive,
      SituationAttente.reportee =>
        lue?.nouvelleDebut == null
            ? t.h18.famille.titre
            : t.h18.famille.titreFixee,
      SituationAttente.annulee => t.tuteur.accueil.motifAnnulee,
      SituationAttente.attenteTitulaire || SituationAttente.terminee => null,
    };
    if (phrase == null) return null;
    if (role == RoleSalle.tuteurObservateur) {
      return (phrase, t.salle.pancarte.observationDetail);
    }
    // « Premier arrive » ne se dit qu'en attendant un enseignant.
    final bool attendUnEnseignant =
        situation == SituationAttente.remplacantCherche ||
        situation == SituationAttente.remplacantArrive;
    if (premier && attendUnEnseignant) {
      return (
        tutoie
            ? t.salle.pancarte.premierArriveTutoie
            : t.salle.pancarte.premierArrive,
        phrase,
      );
    }
    return (phrase, null);
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String? nom = attendu?.trim();
    // L'etat servi ne vaut que pour l'eleve et le tuteur qui observe, et
    // seulement avant la fin prevue.
    final EtatAttenteSalle? lue =
        apresLaFin ||
            (role != RoleSalle.eleve && role != RoleSalle.tuteurObservateur)
        ? null
        : attente;

    // L'eleve entre : le serveur dit l'enseignant en classe avant que son image
    // n'arrive ici, ou n'a pas encore repondu. « Pas encore arrive » serait
    // faux dans le premier cas, et une supposition dans le second.
    final String? present = lue?.enseignantPresent ?? false
        ? phraseEnseignantEnClasse(lue, tutoie: tutoie, entreePossible: true)
        : null;
    final bool parti =
        role == RoleSalle.eleve &&
        !apresLaFin &&
        (enseignantParti ||
            ((lue?.enseignantVenu ?? false) &&
                lue?.enseignantPresent == false));
    final bool arrivee =
        role == RoleSalle.eleve &&
        !apresLaFin &&
        !parti &&
        (present != null || (lue == null && attenteEnLecture));

    // Qui manque depend de qui attend. Apres la fin prevue, plus personne n'est
    // attendu : la fin se dit, et le cahier de transmission attend
    // l'enseignant.
    final (String, String) phrase = apresLaFin
        ? switch (role) {
            RoleSalle.enseignant => (
              t.salle.apresFin.titreEnseignant,
              t.salle.apresFin.detailEnseignant,
            ),
            _ => (
              tutoie
                  ? t.salle.apresFin.titreEleveTutoie
                  : t.salle.apresFin.titreEleve,
              t.salle.apresFin.detailEleve,
            ),
          }
        : _phraseServie(lue) ??
              switch (role) {
                RoleSalle.eleve when parti => (
                  tutoie
                      ? t.salle.fermeture.sansEnseignantTitreTutoie
                      : t.salle.situations.enseignantPartiTitre,
                  tutoie
                      ? t.salle.situations.enseignantPartiTutoie
                      : t.salle.situations.enseignantParti,
                ),
                RoleSalle.eleve when arrivee => (
                  present ??
                      (tutoie
                          ? t.salle.arrivee.titreTutoie
                          : t.salle.arrivee.titre),
                  present == null
                      ? t.salle.arrivee.enLecture
                      : t.salle.arrivee.imageArrive,
                ),
                // Un remplacant est recherche ou arrive : l'eleve attend un
                // enseignant, plus forcement celui de la classe (le titre ne le
                // nomme plus).
                RoleSalle.eleve
                    when lue?.situation == SituationAttente.remplacantCherche ||
                        lue?.situation == SituationAttente.remplacantArrive =>
                  (
                    tutoie
                        ? t.salle.seulEnseignantTutoie
                        : t.salle.seulEnseignant,
                    tutoie
                        ? t.salle.seulEnseignantDetailTutoie
                        : t.salle.seulEnseignantDetail,
                  ),
                RoleSalle.eleve => (
                  nom == null || nom.isEmpty
                      ? (tutoie
                            ? t.salle.seulEnseignantTutoie
                            : t.salle.seulEnseignant)
                      : t.salle.attenteDe(deNom: deDevant(nom)),
                  tutoie
                      ? t.salle.seulEnseignantDetailTutoie
                      : t.salle.seulEnseignantDetail,
                ),
                RoleSalle.enseignant when eleveInterrompu => (
                  t.salle.seulEleveInterrompu,
                  t.salle.seulEleveInterrompuDetail,
                ),
                RoleSalle.enseignant when elevesPartis.isNotEmpty => (
                  switch (elevesPartis) {
                    [final String prenom] when prenom.isNotEmpty =>
                      t.salle.dynamique.departPrenom(prenom: prenom),
                    _ => t.salle.dynamique.presents(n: 0),
                  },
                  t.salle.seulEleveDetail,
                ),
                RoleSalle.enseignant => (
                  t.salle.seulEleve,
                  t.salle.seulEleveDetail,
                ),
                RoleSalle.candidat || RoleSalle.intervieweur => (
                  t.salle.seulEntretien,
                  t.salle.seulEntretienDetail,
                ),
                RoleSalle.tuteurObservateur ||
                RoleSalle.controleur ||
                RoleSalle.administrateurIncognito ||
                RoleSalle.administrateurVisible ||
                RoleSalle.inconnu => (
                  t.salle.seulObservation,
                  t.salle.seulObservationDetail,
                ),
              };

    // La phrase de la pancarte, celle de la spec de la salle. Chaque phrase dit
    // seulement ce que la salle sait : « premier arrive » tant que personne
    // d'autre n'est venu. Une situation sans phrase validee (l'eleve dont la
    // connexion est perdue, l'entretien, la direction, le controle) n'a pas de
    // pancarte : sa phrase actuelle est deja le titre de l'attente, l'ecrire
    // deux fois n'apprendrait rien.
    final (String, String?)? texteDePancarte =
        // L'absence se dit deja en titre ; « On attend votre enseignant » serait
        // faux.
        !pancarte || apresLaFin || arrivee || (lue?.absenceADire ?? false)
        ? null
        : _pancarteServie(lue, premier: premier) ??
              switch (role) {
                RoleSalle.eleve when premier && !parti => (
                  tutoie
                      ? t.salle.pancarte.premierArriveTutoie
                      : t.salle.pancarte.premierArrive,
                  tutoie
                      ? t.salle.pancarte.enseignantPasEncoreTutoie
                      : t.salle.pancarte.enseignantPasEncore,
                ),
                RoleSalle.eleve => (
                  tutoie
                      ? t.salle.pancarte.enseignantPasEncoreTutoie
                      : t.salle.pancarte.enseignantPasEncore,
                  null,
                ),
                RoleSalle.enseignant
                    when eleveInterrompu || elevesPartis.isNotEmpty =>
                  null,
                RoleSalle.enseignant => (
                  t.salle.pancarte.elevesPasEncore,
                  null,
                ),
                RoleSalle.tuteurObservateur => (
                  t.salle.pancarte.observation,
                  t.salle.pancarte.observationDetail,
                ),
                RoleSalle.candidat ||
                RoleSalle.intervieweur ||
                RoleSalle.controleur ||
                RoleSalle.administrateurIncognito ||
                RoleSalle.administrateurVisible ||
                RoleSalle.inconnu => null,
              };

    // La phrase d'attente defile plutot que de deborder quand le texte est
    // agrandi sur un petit ecran.
    return DecoratedBox(
      key: cle,
      decoration: palette.surfaceSunken.decoration(
        borderRadius: AppRadius.arrondiLg,
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints c) {
          final double? cadreSeul = moi == null
              ? null
              : _largeurMoiSeul(context, c, phrase, avecAction: action != null);
          final (
            double? largeurPraxis,
            double? largeurMoi,
          ) = texteDePancarte == null
              ? (null, cadreSeul)
              : _placerPraxis(
                  context,
                  c,
                  phrase,
                  texteDePancarte,
                  avecAction: action != null,
                  largeurMoi: cadreSeul,
                );
          final double cote = math.min(
            SceneAttente.coteStandard,
            c.biggest.shortestSide / 2,
          );
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (apresLaFin)
                    // La fin : un repos, plus d'ondes qui attendent quelqu'un.
                    ExcludeSemantics(
                      child: IconTheme(
                        data: IconThemeData(
                          color: palette.surfaceSunken.onBackground,
                          size: AppSpacing.section * 2,
                        ),
                        child: Icon(AppIcons.succes.repos),
                      ),
                    )
                  else if ((texteDePancarte, largeurPraxis) case (
                    final (String, String?) texte,
                    final double largeur,
                  ))
                    // Praxis et sa pancarte au centre de la scene, le symbole
                    // de la marque dessous ; la scene d'attente garde sa
                    // taille.
                    _PraxisSurLeSymbole(
                      cote: cote,
                      libre: _auDessusDuSymbole(cote),
                      praxis: PraxisPancarte(
                        key: clePraxis,
                        phrase: texte.$1,
                        precision: texte.$2,
                        largeur: largeur,
                      ),
                    )
                  else
                    SceneAttente(cote: cote),
                  Ecart.vLg,
                  Text(
                    phrase.$1,
                    textAlign: TextAlign.center,
                    style: palette.surfaceSunken.applyTo(
                      textes.titleMedium ?? const TextStyle(),
                    ),
                  ),
                  Ecart.vSm,
                  Text(
                    phrase.$2,
                    textAlign: TextAlign.center,
                    style: palette.surfaceSunken.applyTo(
                      textes.bodyMedium ?? const TextStyle(),
                    ),
                  ),
                  // Son propre cadre, centre, borne a 240, dans la mise en page
                  // (rien ne flotte) : on verifie son image avant l'arrivee des
                  // autres.
                  if ((moi, largeurMoi) case (
                    final ParticipantSalle local,
                    final double largeurMoi,
                  )) ...<Widget>[
                    Ecart.vLg,
                    SizedBox(
                      key: SceneClasse.cleMoiSeul,
                      // Le cadre prend toute la largeur du bloc d'attente (les
                      // memes bords que la phrase), borne comme un cadre de la
                      // grille ; 4:3.
                      //
                      // Et jamais plus haut que ce qui reste du bloc : sur un
                      // ecran large et bas, la hauteur commande et le cadre
                      // s'arrete a la marge du bas (il etait coupe a 1440 x
                      // 900, vu par le test « eleve sur ordinateur »).
                      width: largeurMoi,
                      child: AspectRatio(
                        aspectRatio: 4 / 3,
                        // Pose seul sur une surface de la meme couleur que
                        // son fond : son bord se dessine (WCAG 1.4.11), pour
                        // que « Vous » ne flotte jamais sans cadre tant que
                        // l'image n'est pas arrivee.
                        child: _CadreParticipant(
                          participant: local,
                          moi: true,
                          detache: true,
                        ),
                      ),
                    ),
                  ],
                  if (action
                      case final ({String libelle, VoidCallback onPress})
                          a) ...<Widget>[
                    Ecart.vLg,
                    ActionSousLaScene.bouton(a),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// La scene d'attente ([SceneAttente], a sa taille) et Praxis debout au-dessus
/// du symbole. Ce qui depasse de la place libre au-dessus du symbole ([libre])
/// agrandit le bloc vers le haut ; rien ne rapetisse.
class _PraxisSurLeSymbole extends StatelessWidget {
  const _PraxisSurLeSymbole({
    required this.cote,
    required this.libre,
    required this.praxis,
  });

  final double cote;
  final double libre;
  final PraxisPancarte praxis;

  @override
  Widget build(BuildContext context) {
    final Size panneau = PraxisPancarte.panneau(
      context,
      praxis.phrase,
      praxis.precision,
    );
    final Size taille = PraxisPancarte.taillePour(praxis.largeur, panneau);
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    // Le corps de Praxis au milieu, au-dessus du symbole ; la pancarte
    // deborde d'un cote (a droite, a gauche en arabe).
    final double decalage =
        taille.width / 2 -
        PraxisPancarte.centreDuCorps(praxis.largeur, panneau, rtl: rtl);
    final double depasse = math.max(0, taille.height - libre);
    return SizedBox(
      width: math.max(cote, taille.width),
      height: cote + depasse,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: <Widget>[
          SizedBox.square(
            dimension: cote,
            child: SceneAttente(cote: cote),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: EdgeInsets.only(top: math.max(0, libre - taille.height)),
              child: Transform.translate(
                offset: Offset(decalage, 0),
                child: praxis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
