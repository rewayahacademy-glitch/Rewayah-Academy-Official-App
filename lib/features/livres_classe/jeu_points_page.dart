import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/livres_classe/jeu_points_donnees.g.dart';
import '../../core/livres_classe/lettres_du_jeu.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/partie_points.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/entete_page.dart' show DisqueRetour;
import '../../core/widgets/page_immersive.dart';
import '../../core/widgets/pressable.dart';
import '../tc_mushaf/police_mushaf.dart';
import 'acces_livres_classe.dart';
import 'etats_livre_classe.dart';
import 'histoire_points.dart';
import 'libelles_livre_classe.dart';
import 'memoire_livres_classe.dart';
import 'moteur_points.dart';
import 'personnages_points.dart';
import 'phare_points.dart';
import 'plan_points.dart';
import 'scene_points.dart';

/// Le premier jeu de l'application : remettre les points des lettres d'une
/// lecon d'« Apprendre a lire » (directeur, 24/12/2026 : chaque support « en
/// texte et en version jouee »).
///
/// On l'ouvre depuis le livre, par « Jouer », dans la partie « Les lettres ».
/// Qui peut ouvrir le livre peut jouer : le serveur le dit, comme pour le
/// lecteur ([accesLivreClasseProvider]). Rien n'est garde de la partie.
class JeuPointsPage extends ConsumerStatefulWidget {
  /// Cree le jeu de la lecon [lecon] (« L2 »), a la taille [age].
  const JeuPointsPage({
    required this.age,
    super.key,
    this.lecon,
    this.onRetour,
    this.hasard,
  });

  /// L'age choisi dans le livre : il change l'histoire, pas les lettres.
  final AgeLivre age;

  /// Le code de la lecon ; `null` ou inconnu : les premieres lettres.
  final String? lecon;

  /// Le retour au livre.
  final VoidCallback? onRetour;

  /// Le tirage, pour les essais.
  @visibleForTesting
  final math.Random? hasard;

  /// La cle du retour.
  static const Key retourKey = ValueKey<String>('jeu-points-retour');

  /// La cle de « J'ai bien regarde ».
  static const Key vuKey = ValueKey<String>('jeu-points-vu');

  /// La cle de « Rejouer ».
  static const Key rejouerKey = ValueKey<String>('jeu-points-rejouer');

  /// La cle de « Revenir au livre », a la fin.
  static const Key fermerKey = ValueKey<String>('jeu-points-fermer');

  @override
  ConsumerState<JeuPointsPage> createState() => _JeuPointsPageEtat();
}

class _JeuPointsPageEtat extends ConsumerState<JeuPointsPage> {
  bool _dejaOuvert = false;

  static const LivreClasse _livre = LivreClasse.apprendre;

  AppPaletteJeu get _palette => switch (widget.age) {
    AgeLivre.enfants => AppPaletteJeu.mer,
    AgeLivre.adolescents => AppPaletteJeu.nuit,
    AgeLivre.adultes => AppPaletteJeu.jour,
  };

  @override
  void initState() {
    super.initState();
    unawaited(_seSouvenir());
  }

  Future<void> _seSouvenir() async {
    final bool ouvert = await ref
        .read(memoireLivresClasseProvider)
        .dejaOuvert(_livre);
    if (mounted) setState(() => _dejaOuvert = ouvert);
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<bool> acces = ref.watch(accesLivreClasseProvider(_livre));
    final AsyncValue<bool> police = ref.watch(policeMushafDisponibleProvider);
    final bool refuse = acces.value == false;
    final bool panne =
        (acces.hasError && !acces.isLoading && !_dejaOuvert) ||
        police.hasError ||
        police.value == false;
    final bool ouvert = (acces.value ?? _dejaOuvert) && police.value == true;
    final AppPaletteJeu palette = _palette;
    final AppColorPair surface = refuse || panne
        ? AppPalette.of(context).surfaceCanvas
        : palette.ciel;
    final EdgeInsets marges = MediaQuery.paddingOf(context);
    final Widget page = PageImmersive(
      registre: RegistreImmersif.lecture,
      surface: surface,
      entete: refuse || panne
          ? Align(alignment: AlignmentDirectional.centerStart, child: _retour())
          : null,
      child: refuse
          ? EtatLivreClasse(
              message: t.tc.bibliotheque.introuvable.message,
              invitation: t.tc.bibliotheque.introuvable.invitation,
            )
          : panne
          ? EtatLivreClasse(
              message: t.tc.bibliotheque.indisponible.message,
              invitation: t.tc.bibliotheque.indisponible.invitation,
              libelleAction: t.tc.bibliotheque.indisponible.action,
              onAction: () => ref
                ..invalidate(accesLivreClasseProvider(_livre))
                ..invalidate(policeMushafDisponibleProvider),
            )
          : !ouvert
          ? Center(
              child: Semantics(
                label: t.eleve.coran.chargement,
                child: SizedBox.square(
                  dimension: AppSpacing.xxxl,
                  child: CircularProgressIndicator(
                    color: palette.accent.background,
                  ),
                ),
              ),
            )
          : _Jeu(
              key: ValueKey<String>('${widget.lecon}-${widget.age.name}'),
              age: widget.age,
              lecon: widget.lecon,
              palette: palette,
              marges: marges,
              retour: _retour(),
              onRetour: widget.onRetour,
              hasard: widget.hasard,
            ),
    );
    if (refuse || panne) return page;
    // La scene a ses couleurs, claires ou sombres : les boutons les suivent.
    return Theme(
      data: AppTheme.pour(
        AppMetriques.of(context).mode,
        palette == AppPaletteJeu.nuit ? Brightness.dark : Brightness.light,
      ),
      child: page,
    );
  }

  Widget _retour() => widget.onRetour == null
      ? const SizedBox.shrink()
      : DisqueRetour(
          key: JeuPointsPage.retourKey,
          libelleSemantique: t.livresClasse.jeuPoints.fermer,
          onPress: widget.onRetour!,
        );
}

/// Bilal, Khadija et la main, lus une fois.
final LivreLu _dessins = LivreLu.depuisJson(
  jsonDecode(dessinsDuJeu) as Map<String, Object?>,
);

class _Jeu extends StatefulWidget {
  const _Jeu({
    required this.age,
    required this.lecon,
    required this.palette,
    required this.marges,
    required this.retour,
    required this.onRetour,
    required this.hasard,
    super.key,
  });

  final AgeLivre age;
  final String? lecon;
  final AppPaletteJeu palette;
  final EdgeInsets marges;
  final Widget retour;
  final VoidCallback? onRetour;
  final math.Random? hasard;

  @override
  State<_Jeu> createState() => _JeuEtat();
}

class _JeuEtat extends State<_Jeu> {
  MoteurPoints? _moteur;
  HistoirePoints? _histoire;
  PlanPoints? _plan;

  /// Combien de polices sont arrivees depuis l'ouverture : le nom d'une lettre
  /// se mesure, il se recompose avec sa vraie police.
  int _polices = 0;

  void _policeArrivee() => setState(() => _polices++);

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_policeArrivee);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_policeArrivee);
    _histoire?.dispose();
    _moteur?.dispose();
    super.dispose();
  }

  /// Le plan de cet ecran ; la premiere fois, la partie commence.
  PlanPoints _planDe(Size taille) {
    final double bas = widget.marges.bottom;
    final PlanPoints? avant = _plan;
    if (avant != null && avant.taille == taille && avant.bas == bas) {
      return avant;
    }
    final List<String> lettres = lettresDeLaLecon(widget.lecon);
    final PlanPoints plan = _plan = PlanPoints(
      taille,
      formes: PartiePoints(lettres).formes,
      bas: bas,
      mention: widget.age != AgeLivre.enfants,
    );
    if (_moteur case final MoteurPoints m) {
      m.plan = plan;
      return plan;
    }
    final MoteurPoints moteur = _moteur = MoteurPoints(
      lettres,
      plan,
      berce: widget.age == AgeLivre.enfants,
      calme: AppMouvement.mouvementReduit(context),
      hasard: widget.hasard,
    );
    final HistoirePoints histoire = _histoire = HistoirePoints(
      age: widget.age,
      moteur: moteur,
      hasard: widget.hasard,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) histoire.commencer();
    });
    return plan;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final PlanPoints plan = _planDe(c.biggest);
      return ListenableBuilder(
        listenable: _histoire!,
        builder: (BuildContext context, Widget? _) => Stack(
          clipBehavior: Clip.none,
          children: _enfants(context, plan, _histoire!),
        ),
      );
    },
  );

  List<Widget> _enfants(
    BuildContext context,
    PlanPoints plan,
    HistoirePoints h,
  ) {
    final MoteurPoints moteur = _moteur!;
    final AppPaletteJeu palette = widget.palette;
    final Traductions$livresClasse$jeuPoints$fr textes =
        t.livresClasse.jeuPoints;
    final bool enfant = widget.age == AgeLivre.enfants;
    final bool fin = h.moment == MomentPoints.fin;
    final bool phare = fin && enfant;
    final RepliquePoints? r = h.replique;
    final bool telephoneCouche = plan.forme == FormePoints.telephoneCouche;
    final Map<int, String> mentions = fin && !enfant
        ? _mentions(h)
        : const <int, String>{};
    // Sur un grand ecran, la consigne a sa place en haut et y reste ; ailleurs,
    // elle laisse la sienne a celui qui parle.
    final bool consigne =
        h.consigne != null && (r == null || plan.bulleKhadija != null);
    final bool sousLeCiel = telephoneCouche || plan.forme == FormePoints.large;
    return <Widget>[
      Positioned.fill(
        child: AnimatedSwitcher(
          duration: AppMouvement.duree(context, AppMouvement.plafond),
          layoutBuilder: (Widget? la, List<Widget> avant) => Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: <Widget>[...avant, ?la],
          ),
          child: phare
              ? PharePoints(
                  key: const ValueKey<String>('jeu-points-phare'),
                  plan: plan,
                  marges: widget.marges,
                  resultat: h.resultat,
                  nom: nomDe,
                  aRenforcer: _aRenforcer,
                  polices: _polices,
                )
              : RepaintBoundary(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: DecorPoints(
                      plan: plan,
                      palette: palette,
                      marges: widget.marges,
                      moteur: moteur.berce ? moteur : null,
                    ),
                  ),
                ),
        ),
      ),
      for (final QuiPoints qui in <QuiPoints>[
        // Celui qui parle passe devant.
        if (r?.qui == QuiPoints.khadija) QuiPoints.bilal,
        QuiPoints.khadija,
        if (r?.qui != QuiPoints.khadija) QuiPoints.bilal,
      ])
        Positioned.fromRect(
          key: ValueKey<QuiPoints>(qui),
          rect: PlanPoints.cadreDe(
            qui == QuiPoints.khadija ? plan.khadija : plan.bilal,
          ),
          child: IgnorePointer(
            child: PortraitPoints(
              qui: qui,
              pose: h.poseDe(qui),
              parle: r?.qui == qui,
              phrase: r,
              dessins: _dessins,
              palette: palette,
            ),
          ),
        ),
      // Sous la scene : le point qu'on porte passe devant les mots.
      if (consigne)
        Positioned.fromRect(
          rect: plan.texte,
          child: ConsignePoints(
            etiquette: widget.age == AgeLivre.adultes
                ? textes.aVous
                : textes.aToi,
            texte: h.consigne!,
            palette: palette,
            encre: sousLeCiel ? palette.ciel : palette.sol,
            corps: plan.corpsTexte,
          ),
        ),
      Positioned.fill(
        child: Semantics(
          container: true,
          label: phare ? null : _lues(moteur, mentions),
          child: ScenePoints(
            moteur: moteur,
            palette: palette,
            dessins: _dessins,
            nom: nomDe,
            actif: h.actif,
            onDepose: h.deposer,
            onToucher: h.suite,
            mentions: mentions,
            polices: _polices,
          ),
        ),
      ),
      if (r != null)
        Positioned.fromRect(
          rect: _placeBulle(plan, r.qui),
          child: _bulle(plan, r, h, textes),
        ),
      if (h.actif) ..._touches(plan, h, moteur, textes),
      if (h.moment == MomentPoints.voir)
        _boutons(plan, <Widget>[
          ActionPrincipale(
            key: JeuPointsPage.vuKey,
            libelle: switch (widget.age) {
              AgeLivre.enfants => textes.enfant.vu,
              AgeLivre.adolescents => textes.adolescent.vu,
              AgeLivre.adultes => textes.adulte.vu,
            },
            pilule: true,
            pleineLargeur: false,
            onPress: h.vu,
          ),
        ]),
      if (fin)
        _boutons(plan, <Widget>[
          ActionPrincipale(
            key: JeuPointsPage.rejouerKey,
            libelle: textes.rejouer,
            pilule: true,
            pleineLargeur: false,
            onPress: h.rejouer,
          ),
          if (widget.onRetour != null)
            ActionPrincipale(
              key: JeuPointsPage.fermerKey,
              libelle: textes.fermer,
              niveau: NiveauAction.secondaire,
              pilule: true,
              pleineLargeur: false,
              onPress: widget.onRetour,
            ),
        ]),
      _entete(context, plan, textes),
    ];
  }

  /// Le mot des bilans de l'academie, le meme que dans l'historique.
  String get _aRenforcer => t.historique.compteRendu.etatARenforcer;

  /// Sous chaque lettre qui a demande de l'aide, a la fin d'une partie
  /// d'adolescent ou d'adulte : l'enfant, lui, le lit sur le phare.
  Map<int, String> _mentions(HistoirePoints h) => <int, String>{
    for (int i = 0; i < h.resultat.length; i++)
      if (!h.resultat[i].sue) i: _aRenforcer,
  };

  /// Les lettres dont le nom se voit, pour le lecteur d'ecran.
  String? _lues(MoteurPoints moteur, Map<int, String> mentions) {
    final List<int> rangs = moteur.nommees.toList()..sort();
    if (rangs.isEmpty) return null;
    return <String>[
      for (final int i in rangs)
        <String>[nomDe(moteur.partie.lettres[i]), ?mentions[i]].join(', '),
    ].join('. ');
  }

  Rect _placeBulle(PlanPoints plan, QuiPoints qui) =>
      (qui == QuiPoints.khadija ? plan.bulleKhadija : plan.bulleBilal) ??
      plan.texte;

  Widget _bulle(
    PlanPoints plan,
    RepliquePoints r,
    HistoirePoints h,
    Traductions$livresClasse$jeuPoints$fr textes,
  ) {
    final bool khadija = r.qui == QuiPoints.khadija;
    final Rect arche = khadija ? plan.khadija : plan.bilal;
    final Rect place = _placeBulle(plan, r.qui);
    // Du cote ou il se tient : la scene ne se retourne pas avec la langue.
    final double cote = (arche.center.dx - place.center.dx).sign;
    final (
      PointeBulle pointe,
      double vers,
      Alignment ou,
    ) = switch (plan.forme) {
      // Elle se colle du cote de celui qui parle : sa pointe tombe sur lui.
      FormePoints.telephone => (
        PointeBulle.bas,
        arche.center.dx - place.left,
        Alignment(cote, 1),
      ),
      FormePoints.telephoneCouche => (
        PointeBulle.aucune,
        0.0,
        Alignment.center,
      ),
      // Entre eux deux, contre celui qui parle : la pointe le touche presque.
      FormePoints.tabletteDebout => (
        khadija ? PointeBulle.gauche : PointeBulle.droite,
        arche.top + arche.height * 0.42 - place.top,
        Alignment(cote, 0),
      ),
      FormePoints.large => (
        PointeBulle.bas,
        arche.center.dx - place.left,
        Alignment.bottomCenter,
      ),
    };
    return BullePoints(
      replique: r,
      paire: khadija ? widget.palette.khadija : widget.palette.bilal,
      corps: plan.corpsBulle,
      pointe: pointe,
      vers: vers,
      alignement: ou,
      libelleSuite: t.commun.continuer,
      onSuite: r.touche ? h.suite : null,
    );
  }

  /// Les boutons, a la place de la reserve ([PlanPoints.boutons]) : elle est
  /// vide a ce moment-la. L'un sur l'autre entre Khadija et Bilal, au
  /// telephone ; ailleurs sur une ligne. Sur une tablette ou un ordinateur, on
  /// les lit de plus loin : ils grandissent.
  Widget _boutons(PlanPoints plan, List<Widget> boutons) {
    final bool petit =
        plan.forme == FormePoints.telephone ||
        plan.forme == FormePoints.telephoneCouche;
    final MediaQueryData ecran = MediaQuery.of(context);
    final double texte = ecran.textScaler.scale(1).clamp(1, 1.4).toDouble();
    return Positioned.fromRect(
      rect: plan.boutons,
      child: MediaQuery(
        data: ecran.copyWith(
          textScaler: TextScaler.linear(petit ? texte : texte * _grand),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Flex(
            direction: plan.boutonsEnColonne ? Axis.vertical : Axis.horizontal,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final (int i, Widget b) in boutons.indexed) ...<Widget>[
                if (i > 0) plan.boutonsEnColonne ? Ecart.vSm : Ecart.hMd,
                b,
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Ce que les boutons gagnent sur un grand ecran.
  static const double _grand = 1.3;

  /// Le retour, le nom du jeu et la lecon.
  Widget _entete(
    BuildContext context,
    PlanPoints plan,
    Traductions$livresClasse$jeuPoints$fr textes,
  ) {
    final TextTheme styles = Theme.of(context).textTheme;
    final AppColorPair ciel = widget.palette.ciel;
    final String? lecon = widget.lecon;
    final bool titre = plan.forme != FormePoints.telephoneCouche;
    // Une tablette, un ordinateur se lisent de plus loin.
    final bool petit = plan.forme == FormePoints.telephone;
    final TextStyle? grand = petit ? styles.titleMedium : styles.headlineSmall;
    final TextStyle? moyen = petit ? styles.bodySmall : styles.titleMedium;
    final double large = math.min(plan.titre, plan.taille.width);
    return Positioned.fromRect(
      // Le milieu du haut est a la consigne, sur un ecran large.
      rect: Directionality.of(context) == TextDirection.ltr
          ? Rect.fromLTWH(0, 0, large, plan.barre)
          : Rect.fromLTWH(plan.taille.width - large, 0, large, plan.barre),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            widget.retour,
            if (titre) ...<Widget>[
              Ecart.hMd,
              Expanded(
                child: IgnorePointer(
                  // Un texte tres agrandi se resserre : la barre ne deborde
                  // pas sur les lettres.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Semantics(
                          header: true,
                          child: Text(
                            textes.titre,
                            style: ciel.applyTo(grand ?? const TextStyle()),
                          ),
                        ),
                        if (lecon != null && lettresDuJeu.containsKey(lecon))
                          Text(
                            nomDeLaSeance(lecon),
                            style: ciel.applyTo(moyen ?? const TextStyle()),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Au clavier et au lecteur d'ecran : au-dessus et au-dessous de chaque
  /// lettre, une place ou poser le point suivant. Le doigt, lui, va a la scene.
  List<Widget> _touches(
    PlanPoints plan,
    HistoirePoints h,
    MoteurPoints moteur,
    Traductions$livresClasse$jeuPoints$fr textes,
  ) {
    final PartiePoints partie = moteur.partie;
    final bool guide = h.moment == MomentPoints.guide;
    final int n = partie.lettres.length;
    return <Widget>[
      for (int i = 0; i < n; i++)
        if (!partie.finie(i) && (!guide || i == moteur.devant))
          for (final ZonePoints z in ZonePoints.values)
            Positioned.fromRect(
              key: ValueKey<String>('jeu-points-${z.name}-$i'),
              rect: plan.zoneDe(
                partie.formes[i],
                guide ? plan.seule : plan.lettre(i, n),
                guide ? plan.emSeule : plan.em,
                z,
              ),
              child: _SansDoigt(
                child: Pressable(
                  onPress: () => h.poserLeSuivant(i, z),
                  libelleSemantique: z == ZonePoints.dessus
                      ? textes.zoneDessus(
                          rang: i + 1,
                          nom: nomDe(partie.lettres[i]),
                        )
                      : textes.zoneDessous(
                          rang: i + 1,
                          nom: nomDe(partie.lettres[i]),
                        ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
    ];
  }
}

/// Laisse passer le doigt et la souris ; garde le clavier et le lecteur
/// d'ecran.
class _SansDoigt extends SingleChildRenderObjectWidget {
  const _SansDoigt({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenduSansDoigt();
}

class _RenduSansDoigt extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;
}
