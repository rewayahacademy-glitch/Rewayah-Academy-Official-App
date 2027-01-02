import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/effacement_barre_basse.dart'
    show SansBarreBasse;
import '../../core/domain/enums.dart' show InterfaceMode;
import '../../core/i18n/strings.g.dart';
import '../../core/livres_classe/jeu_points_donnees.g.dart';
import '../../core/livres_classe/lettres_du_jeu.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/partie_en_salle.dart';
import '../../core/livres_classe/partie_points.dart';
import '../../core/son_du_jeu/lecteur_du_jeu.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/entete_page.dart' show DisqueRetour;
import '../../core/widgets/page_immersive.dart';
import '../../core/widgets/pressable.dart';
import '../tc_mushaf/police_mushaf.dart';
import 'acces_livres_classe.dart';
import 'bouton_du_son.dart';
import 'choix_etape.dart';
import 'etats_livre_classe.dart';
import 'histoire_points.dart';
import 'jeu_lettres.dart';
import 'jeu_une_lettre.dart';
import 'libelles_livre_classe.dart';
import 'memoire_livres_classe.dart';
import 'moteur_points.dart';
import 'personnages_points.dart';
import 'phare_points.dart';
import 'plan_points.dart';
import 'scene_points.dart';
import 'suivi_du_jeu.dart';
import 'voix_du_jeu.dart';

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
    this.jeu,
    this.onRetour,
    this.hasard,
    this.salle,
  });

  /// Dans la salle : l'enseignant joue, et la classe regarde la meme partie.
  /// `null` : la personne joue pour elle.
  final JeuDeLaSalle? salle;

  /// L'age choisi dans le livre : il change l'histoire, pas les lettres.
  final AgeLivre age;

  /// Le code de la lecon ; `null` ou inconnu : les premieres lettres.
  final String? lecon;

  /// Le jeu voulu ; `null` : celui de la lecon ([jeuDeLaLecon]).
  final JeuDuChapitre? jeu;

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

  /// L'etape ou l'on en etait, et ce qui etait a revoir ; `null` : pas encore lu.
  ({int etape, List<String> aRevoir})? _garde;

  /// Ses etapes ; un autre jeu que le sien ([JeuPointsPage.jeu]) n'en a pas.
  int get _nombre =>
      widget.jeu == null ? etapesDuJeu(widget.lecon).length : 0;

  /// L'etape de cette partie ; en seance, celle que l'enseignant a ouverte.
  int get _rang => (widget.salle?.partie.value?.etape ?? _garde?.etape ?? 0)
      .clamp(0, math.max(0, _nombre - 1));

  EtapeDuJeu? get _etape => _nombre == 0
      ? null
      : EtapeDuJeu(
          lecon: widget.lecon!,
          rang: _rang,
          apprises: _apprises,
          aRevoir: widget.salle == null
              ? _garde?.aRevoir ?? const <String>[]
              : const <String>[],
          onChoisir: widget.salle != null && widget.salle!.mener == null
              ? null
              : _choisirEtape,
          onFin: widget.salle == null ? _finirEtape : null,
        );

  void _choisirEtape(int etape) {
    final JeuDeLaSalle? salle = widget.salle;
    unawaited(
      ref
          .read(memoireLivresClasseProvider)
          .garderEtapeDuJeu(widget.lecon!, etape),
    );
    if (salle == null) {
      return setState(() => _garde = (etape: etape, aRevoir: _aRevoir));
    }
    final PartieEnSalle? partie = salle.partie.value;
    if (partie != null) {
      salle.mener?.call(
        partie.rejouee(SuiviDuJeu.nouvelleGraine(), etape: etape),
      );
    }
  }

  /// Ce qui a demande de l'aide a la derniere partie : l'etape d'apres le
  /// reprend.
  List<String> _aRevoir = const <String>[];

  /// Les lettres finies une par une, pour les reconnaitre dans le choix.
  Set<String> _apprises = const <String>{};

  /// La lettre de cette etape, quand elle est seule.
  String? get _lettreSeule {
    if (_nombre == 0) return null;
    final String e = etapesDuJeu(widget.lecon)[_rang];
    return e.length == 1 ? e : null;
  }

  void _finirEtape(List<String> recues) {
    final String? lettre = _lettreSeule;
    // D'une lettre a l'autre, ce qui reste a revoir s'ajoute : « Ecoute et
    // touche », au bout de la ligne, le reprend.
    final List<String> aRevoir = lettre == null
        ? recues
        : <String>{
            ...?_garde?.aRevoir.where((String l) => l != lettre),
            ...recues,
          }.toList();
    _aRevoir = aRevoir;
    if (lettre != null) {
      setState(() => _apprises = <String>{..._apprises, lettre});
      unawaited(
        ref.read(memoireLivresClasseProvider).garderLettreApprise(lettre),
      );
    }
    unawaited(
      ref
          .read(memoireLivresClasseProvider)
          .garderEtapeDuJeu(
            widget.lecon!,
            // Apres la derniere, les familles recommencent ; l'alphabet, lui,
            // finit sur toutes les lettres.
            etapesDuJeu(widget.lecon).last.isEmpty
                ? math.min(_rang + 1, _nombre - 1)
                : (_rang + 1) % _nombre,
            aRevoir,
          ),
    );
  }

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
    if (!mounted) return;
    setState(() => _dejaOuvert = ouvert);
    final ({int etape, List<String> aRevoir}) garde = _nombre == 0
        ? (etape: 0, aRevoir: const <String>[])
        : await ref.read(memoireLivresClasseProvider).etapeDuJeu(widget.lecon!);
    final Set<String> apprises = await ref
        .read(memoireLivresClasseProvider)
        .lettresApprises();
    if (!mounted) return;
    setState(() {
      _garde = garde;
      _apprises = apprises;
    });
    // L'enseignant rouvre le jeu la ou il l'avait laisse : la classe suit.
    final JeuDeLaSalle? salle = widget.salle;
    final PartieEnSalle? partie = salle?.partie.value;
    if (salle?.mener == null || partie == null) return;
    if (partie.manche == 0 &&
        partie.gestes.isEmpty &&
        garde.etape > 0 &&
        garde.etape < _nombre) {
      _choisirEtape(garde.etape);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<bool> acces = ref.watch(accesLivreClasseProvider(_livre));
    final AsyncValue<bool> police = ref.watch(policeMushafDisponibleProvider);
    // Dans la salle, l'eleve voit ce que l'enseignant montre : le droit est celui
    // de l'enseignant, comme pour la page du livre.
    final bool enSalle = widget.salle != null;
    final bool refuse = !enSalle && acces.value == false;
    final bool panne =
        (!enSalle && acces.hasError && !acces.isLoading && !_dejaOuvert) ||
        police.hasError ||
        police.value == false;
    final bool ouvert =
        (enSalle || (acces.value ?? _dejaOuvert)) &&
        police.value == true &&
        (enSalle || _garde != null);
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
          : (widget.jeu ?? jeuDeLaLecon(widget.lecon)) != JeuDuChapitre.points
          ? Builder(
              builder: (BuildContext context) {
                final ValueKey<String> cle = ValueKey<String>(
                  '${widget.lecon}-${widget.age.name}-$_rang',
                );
                Widget entete(PlanPoints plan, String titre) => _EnteteDuJeu(
                  plan: plan,
                  titre: titre,
                  lecon: widget.lecon,
                  etape: _etape != null,
                  palette: palette,
                  retour: _retour(),
                );
                Widget boutons(PlanPoints plan, List<ActionPrincipale> b) =>
                    _BoutonsDuJeu(plan: plan, boutons: b);
                if (_lettreSeule case final String lettre) {
                  return JeuUneLettre(
                    key: cle,
                    lettre: lettre,
                    etape: _etape!,
                    age: widget.age,
                    palette: palette,
                    marges: marges,
                    dessins: _dessins,
                    entete: entete,
                    boutons: boutons,
                    hasard: widget.hasard,
                    salle: widget.salle,
                  );
                }
                return JeuLettres(
                  key: cle,
                  etape: _etape,
                  age: widget.age,
                  lecon: widget.lecon!,
                  palette: palette,
                  marges: marges,
                  dessins: _dessins,
                  entete: entete,
                  boutons: boutons,
                  onRetour: widget.onRetour,
                  hasard: widget.hasard,
                  salle: widget.salle,
                );
              },
            )
          : _Jeu(
              key: ValueKey<String>(
                '${widget.lecon}-${widget.age.name}-$_rang',
              ),
              etape: _etape,
              age: widget.age,
              lecon: widget.lecon,
              palette: palette,
              marges: marges,
              retour: _retour(),
              onRetour: widget.onRetour,
              hasard: widget.hasard,
              salle: widget.salle,
            ),
    );
    if (refuse || panne) return page;
    final Widget joue = Theme(
      data: AppTheme.pour(
        InterfaceMode.standard,
        palette == AppPaletteJeu.nuit ? Brightness.dark : Brightness.light,
      ),
      child: page,
    );
    // La salle n'a pas la barre de l'application.
    if (enSalle) return joue;
    // La scene a ses couleurs, claires ou sombres : les boutons les suivent. Et
    // ses tailles : elles viennent de l'ecran, la meme chose pour tous. Khadija
    // et Bilal sont au bord du bas : la barre de l'application les couvrirait.
    return SansBarreBasse(child: joue);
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

class _Jeu extends ConsumerStatefulWidget {
  const _Jeu({
    required this.age,
    required this.lecon,
    required this.palette,
    required this.marges,
    required this.retour,
    required this.onRetour,
    required this.hasard,
    required this.salle,
    required this.etape,
    super.key,
  });

  final AgeLivre age;
  final String? lecon;
  final AppPaletteJeu palette;
  final EdgeInsets marges;
  final Widget retour;
  final VoidCallback? onRetour;
  final math.Random? hasard;
  final JeuDeLaSalle? salle;
  final EtapeDuJeu? etape;

  @override
  ConsumerState<_Jeu> createState() => _JeuEtat();
}

class _JeuEtat extends ConsumerState<_Jeu> {
  late final VoixDuJeu _voix = VoixDuJeu(
    ref.read(lecteurDuJeuProvider)(),
    salle: widget.salle,
  );

  MoteurPoints? _moteur;
  HistoirePoints? _histoire;
  PlanPoints? _plan;

  /// Le lien avec la classe, dans la salle.
  SuiviDuJeu? _suivi;

  /// Vrai chez l'eleve, qui regarde l'enseignant jouer.
  bool get _regarde => _suivi?.regarde ?? false;

  /// La taille de texte pour laquelle il est fait.
  double _texte = 1;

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
    _suivi?.fermer();
    _histoire?.dispose();
    _voix.dispose();
    _moteur?.dispose();
    super.dispose();
  }

  /// Le plan de cet ecran ; la premiere fois, la partie commence.
  PlanPoints _planDe(Size taille) {
    final double bas = widget.marges.bottom;
    final double texte = TexteQuiTient.agrandiDe(context);
    final PlanPoints? avant = _plan;
    if (avant != null &&
        avant.taille == taille &&
        avant.bas == bas &&
        _texte == texte) {
      return avant;
    }
    _texte = texte;
    final List<String> lettres = lettresDeLaLecon(
      widget.lecon,
      widget.etape?.rang,
    );
    final PlanPoints plan = _plan = PlanPoints(
      taille,
      formes: PartiePoints(lettres).formes,
      bas: bas,
      texte: texte,
    );
    if (_moteur case final MoteurPoints m) {
      m.plan = plan;
      return plan;
    }
    final PartieEnSalle? partie = widget.salle?.partie.value;
    final bool rejouee = partie != null && partie.manche > 0;
    final MoteurPoints moteur = _moteur = MoteurPoints(
      rejouee ? _ordre(lettres, partie.graine) : lettres,
      plan,
      berce: widget.age == AgeLivre.enfants,
      calme: AppMouvement.mouvementReduit(context),
      hasard: widget.hasard,
    );
    final HistoirePoints histoire = _histoire = HistoirePoints(
      age: widget.age,
      moteur: moteur,
      annoncer: (String phrase) => SemanticsService.sendAnnouncement(
        View.of(context),
        phrase,
        Directionality.of(context),
      ),
      voix: _voix,
      surGeste: (GesteDeJeu g) => _suivi?.dire(g),
      surFin: () => widget.etape?.onFin?.call(const <String>[]),
      hasard: widget.hasard,
    );
    if (widget.salle case final JeuDeLaSalle salle) {
      _suivi = SuiviDuJeu(
        salle,
        refaire: histoire.refaire,
        presser: histoire.presser,
        rattraper: ({required bool enCours}) => histoire.rattrape = enCours,
      );
    }
    _voix.preparer(histoire.phrases, lettres);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _suivi?.preparer();
      histoire.commencer(premiere: !rejouee);
      _suivi?.suivre();
    });
    return plan;
  }

  static List<String> _ordre(List<String> lettres, int graine) =>
      <String>[...lettres]..shuffle(HasardPartage(graine));

  /// « Rejouer » : dans la salle, la classe recommence avec l'enseignant.
  void _rejouer() {
    final SuiviDuJeu? suivi = _suivi;
    if (suivi == null) return _histoire!.rejouer();
    final List<String> lettres = lettresDeLaLecon(
      widget.lecon,
      widget.etape?.rang,
    );
    final List<String> avant = _moteur!.partie.lettres;
    suivi.rejouer(
      accepte: (int graine) => !listEquals(_ordre(lettres, graine), avant),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final PlanPoints plan = _planDe(c.biggest);
      return ListenableBuilder(
        listenable: _histoire!,
        // Un iPad n'ouvre le son que dans un toucher.
        builder: (BuildContext context, Widget? _) => Listener(
          onPointerDown: (_) => _voix.reveiller(),
          onPointerUp: (_) => _voix.reveiller(),
          child: Stack(
            clipBehavior: Clip.none,
            children: _enfants(context, plan, _histoire!),
          ),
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
    final bool regarde = _regarde;
    final RepliquePoints? r = regarde ? h.replique?.sansToucher : h.replique;
    final bool telephoneCouche = plan.forme == FormePoints.telephoneCouche;
    final Map<int, String> mentions = fin && !enfant
        ? _mentions(h)
        : const <int, String>{};
    final AppColorPair couleurs = r?.qui == QuiPoints.khadija
        ? palette.khadija
        : palette.bilal;
    final PlaceParole? parole = r == null
        ? null
        : PlaceParole(
            context,
            plan,
            r,
            paire: couleurs,
            consigne: h.consigne != null,
            phare: phare,
            seule: moteur.arrangement == ArrangementPoints.seule,
          );
    final bool consigne =
        h.consigne != null && (parole == null || parole.laisseLaConsigne);
    final bool sousLeCiel = telephoneCouche || plan.forme == FormePoints.large;
    final bool motsDerriere = h.actif && !(r?.touche ?? false);
    final Widget? bulle = parole == null
        ? null
        : Positioned.fromRect(
            key: const ValueKey<String>('jeu-points-parole'),
            rect: parole.boite,
            // Elle laisse passer le doigt, sauf quand elle attend : c'est alors
            // un bouton.
            child: IgnorePointer(
              ignoring: !r!.touche,
              child: BullePoints(
                replique: r,
                place: parole,
                paire: couleurs,
                libelleSuite: t.commun.continuer,
                onSuite: r.touche ? h.suite : null,
              ),
            ),
          );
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
                  titreADroite: Directionality.of(context) == TextDirection.rtl,
                  polices: _polices,
                )
              : RepaintBoundary(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: DecorPoints(
                      plan: plan,
                      palette: palette,
                      marges: widget.marges,
                      titreADroite:
                          Directionality.of(context) == TextDirection.rtl,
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
            etiquette: switch ((regarde, widget.age)) {
              (true, AgeLivre.adultes) => textes.regardez,
              (true, _) => textes.regarde,
              (false, AgeLivre.adultes) => textes.aVous,
              (false, _) => textes.aToi,
            },
            texte: h.consigne!,
            palette: palette,
            encre: sousLeCiel ? palette.ciel : palette.sol,
            corps: plan.corpsTexte,
          ),
        ),
      // De meme pour une phrase qui passe pendant qu'on joue : le point qu'on
      // porte reste dans la main.
      if (motsDerriere) ?bulle,
      Positioned.fill(
        key: const ValueKey<String>('jeu-points-scene'),
        child: Semantics(
          container: true,
          label: phare ? null : _lues(moteur, mentions),
          child: ScenePoints(
            moteur: moteur,
            palette: palette,
            dessins: _dessins,
            nom: nomDe,
            actif: h.actif && !regarde,
            onDepose: h.deposer,
            onToucher: regarde ? null : h.suite,
            mentions: mentions,
            polices: _polices,
          ),
        ),
      ),
      // Quand la scene joue toute seule, les mots passent devant : les points de
      // l'eternuement s'envolent derriere la bulle.
      if (!motsDerriere) ?bulle,
      if (h.actif && !regarde) ..._touches(plan, h, moteur, textes),
      if (h.moment == MomentPoints.voir && !regarde)
        _BoutonsDuJeu(
          plan: plan,
          boutons: <ActionPrincipale>[
            _principal(plan, JeuPointsPage.vuKey, switch (widget.age) {
              AgeLivre.enfants => textes.enfant.vu,
              AgeLivre.adolescents => textes.adolescent.vu,
              AgeLivre.adultes => textes.adulte.vu,
            }, h.vu),
          ],
        ),
      if (fin && !regarde)
        _BoutonsDuJeu(
          plan: plan,
          boutons: <ActionPrincipale>[
            if (widget.etape?.suivante
                case final int apres) ...<ActionPrincipale>[
              _principal(
                plan,
                JeuLettres.suivanteKey,
                t.livresClasse.jeuLettres.etapeSuivante,
                () => widget.etape?.onChoisir?.call(apres),
              ),
              ActionPrincipale(
                key: JeuPointsPage.rejouerKey,
                libelle: textes.rejouer,
                niveau: NiveauAction.secondaire,
                pilule: true,
                pleineLargeur: plan.boutonsEnColonne,
                margeHorizontaleReduite: plan.boutonsEnColonne,
                onPress: _rejouer,
              ),
            ] else
              _principal(
                plan,
                JeuPointsPage.rejouerKey,
                textes.rejouer,
                _rejouer,
              ),
            if (widget.onRetour != null && widget.etape?.suivante == null)
              ActionPrincipale(
                key: JeuPointsPage.fermerKey,
                libelle: textes.fermer,
                niveau: NiveauAction.secondaire,
                pilule: true,
                pleineLargeur: plan.boutonsEnColonne,
                margeHorizontaleReduite: plan.boutonsEnColonne,
                onPress: widget.onRetour,
              ),
          ],
        ),
      _EnteteDuJeu(
        plan: plan,
        titre: textes.titre,
        lecon: widget.lecon,
        etape: widget.etape != null && !regarde,
        palette: widget.palette,
        retour: widget.retour,
      ),
      if (widget.etape case final EtapeDuJeu e when !regarde)
        BoutonEtape(etape: e, plan: plan),
      BoutonDuSon(voix: _voix, plan: plan),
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

  /// Les lettres dont le nom se voit, pour le lecteur d'ecran ; avec leurs
  /// points quand on les voit aussi. Tant qu'il cherche, une lettre qui n'en a
  /// pas ne se dit pas plus qu'elle ne se voit.
  String? _lues(MoteurPoints moteur, Map<int, String> mentions) {
    final List<int> rangs = moteur.nommees.toList()..sort();
    if (rangs.isEmpty) return null;
    final PartiePoints partie = moteur.partie;
    final bool tout = moteur.entieres || _histoire!.moment == MomentPoints.fin;
    return <String>[
      for (final int i in rangs)
        <String>[
          tout || partie.finie(i)
              ? lueDe(partie.lettres[i])
              : nomDe(partie.lettres[i]),
          ?mentions[i],
        ].join(', '),
    ].join('. ');
  }

  /// « J'ai bien regarde », puis « Rejouer » : le seul bouton plein du jeu.
  static ActionPrincipale _principal(
    PlanPoints plan,
    Key cle,
    String libelle,
    VoidCallback onPress,
  ) => ActionPrincipale(
    key: cle,
    libelle: libelle,
    pilule: true,
    pleineLargeur: plan.boutonsEnColonne,
    margeHorizontaleReduite: plan.boutonsEnColonne,
    onPress: onPress,
  );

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

/// Les boutons d'un jeu, entre les deux personnages. Les memes dans les trois
/// jeux.
class _BoutonsDuJeu extends StatelessWidget {
  const _BoutonsDuJeu({required this.plan, required this.boutons});

  final PlanPoints plan;
  final List<ActionPrincipale> boutons;

  /// Les boutons, a la place de la reserve ([PlanPoints.boutons]) : elle est
  /// vide a ce moment-la. L'un sur l'autre entre Khadija et Bilal, au
  /// telephone ; ailleurs sur une ligne. Sur une tablette ou un ordinateur, on
  /// les lit de plus loin : ils grandissent.
  ///
  /// C'est leur texte qui se resserre quand la place manque, en largeur ou en
  /// hauteur : un bouton grandit avec lui, et le second depassait au bas d'une
  /// petite tablette. Aucun ne descend sous la hauteur d'un doigt.
  @override
  Widget build(BuildContext context) {
    final bool petit = plan.surTelephone;
    final MediaQueryData ecran = MediaQuery.of(context);
    final double texte = ecran.textScaler.scale(1).clamp(1, 1.4).toDouble();
    final bool colonne = plan.boutonsEnColonne;
    final double marges = 2 * (colonne ? AppSpacing.sm : AppSpacing.xl);
    final TextStyle style = AppTypography.graisse(
      Theme.of(context).textTheme.labelLarge ?? const TextStyle(),
      FontWeight.w700,
    );
    double mots = 0, haut = 0;
    for (final ActionPrincipale b in boutons) {
      final TextPainter mot = TextPainter(
        text: TextSpan(text: b.libelle, style: style),
        textDirection: Directionality.of(context),
        textScaler: TextScaler.noScaling,
        maxLines: 1,
      )..layout();
      mots = colonne ? math.max(mots, mot.width) : mots + mot.width;
      haut = math.max(haut, mot.height);
      mot.dispose();
    }
    final double place = colonne
        ? plan.boutons.width - marges
        : plan.boutons.width -
              boutons.length * marges -
              (boutons.length - 1) * AppSpacing.md;
    final int rangs = colonne ? boutons.length : 1;
    final double etage =
        (plan.boutons.height - (rangs - 1) * AppSpacing.sm) / rangs;
    return Positioned.fromRect(
      rect: plan.boutons,
      child: MediaQuery(
        data: ecran.copyWith(
          textScaler: TextScaler.linear(
            <double>[
              petit ? texte : texte * _grand,
              place * 0.98 / mots,
              // Une ligne agrandie s'arrondit au point, au-dessus et
              // au-dessous de ses lettres : deux de plus.
              (etage - 2 * AppSpacing.md - 2) / haut,
            ].reduce(math.min),
          ),
        ),
        child: Center(
          child: Flex(
            direction: colonne ? Axis.vertical : Axis.horizontal,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final (int i, ActionPrincipale b)
                  in boutons.indexed) ...<Widget>[
                if (i > 0) colonne ? Ecart.vSm : Ecart.hMd,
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
}

/// La barre du haut d'un jeu : le retour, son nom, sa lecon.
class _EnteteDuJeu extends StatelessWidget {
  const _EnteteDuJeu({
    required this.plan,
    required this.titre,
    required this.lecon,
    required this.etape,
    required this.palette,
    required this.retour,
  });

  final PlanPoints plan;
  final String titre;
  final String? lecon;

  /// Vrai quand le choix des lettres est en face, a cote du son.
  final bool etape;
  final AppPaletteJeu palette;
  final Widget retour;

  /// Le retour, le nom du jeu et la lecon.
  @override
  Widget build(BuildContext context) {
    final TextTheme styles = Theme.of(context).textTheme;
    final AppColorPair ciel = palette.ciel;
    final String? lecon = this.lecon;
    final bool avecTitre = plan.forme != FormePoints.telephoneCouche;
    // Une tablette, un ordinateur se lisent de plus loin.
    final bool petit = plan.surTelephone;
    final TextStyle grand = ciel.applyTo(
      (petit ? styles.titleMedium : styles.headlineSmall) ?? const TextStyle(),
    );
    final TextStyle moyen = ciel.applyTo(
      (petit ? styles.bodySmall : styles.titleMedium) ?? const TextStyle(),
    );
    // En arabe, une ligne garde la hauteur et l'assise des autres langues : le
    // titre ne monte pas au bord de l'ecran.
    StrutStyle ligne(TextStyle style) =>
        StrutStyle.fromTextStyle(style, forceStrutHeight: true);
    // En face, « Couper le son ».
    final double large = math.min(
      plan.titre,
      plan.taille.width - BoutonDuSon.place - (etape ? BoutonEtape.place : 0),
    );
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
            retour,
            if (avecTitre) ...<Widget>[
              Ecart.hMd,
              Expanded(
                child: IgnorePointer(
                  // Un texte tres agrandi se resserre : la barre ne deborde
                  // pas sur les lettres.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    // Une largeur finie, plus grande que tous les titres : sans
                    // elle, un texte arabe se mesure a un dixieme de point pres
                    // et « الدرس 2 » tombait sur deux lignes.
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: plan.taille.width * 4,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Semantics(
                            header: true,
                            child: Text(
                              titre,
                              style: grand,
                              strutStyle: ligne(grand),
                            ),
                          ),
                          if (lecon != null && lettresDuJeu.containsKey(lecon))
                            Text(
                              nomDeLaSeance(lecon),
                              style: moyen,
                              strutStyle: ligne(moyen),
                            ),
                        ],
                      ),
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
}
