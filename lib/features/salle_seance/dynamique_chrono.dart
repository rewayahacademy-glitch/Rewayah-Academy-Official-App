// DYNAMIQUE-CHRONO-1 (directeur, 12/11/2026, seance reelle ; retours sur la
// salle, points 2, 3, 5 et 15 ; `docs/current/salle/PLAN-RETOURS-2026-11-12.md`,
// decision 1) : la « Dynamique chrono », la seule barre d'etat de la salle,
// facon Dynamic Island.
//
// - **Une place reservee, jamais posee sur le contenu** ([ZoneChrono]) : au
//   telephone et sur tablette sans colonne, une rangee de toute la largeur
//   au-dessus de la page ; sur ordinateur (et tablette avec colonne), la tete
//   de la colonne, dont la hauteur suit son contenu.
// - **Repliee, une ligne** : l'anneau, « Reste 37:51 » (le mot visible), et
//   des marques en points de couleur, chacune lue (« En retard », « Yasmine
//   recite », « Pause dans 21 min ») : [MarqueChrono].
// - **Un toucher la deplie** : chaque marque en clair (point ET mot, jamais la
//   couleur seule), et la commande de la pause de qui la conduit (capacite
//   `peutPiloter`). Elle se replie seule apres
//   [AppMouvement.dynamiqueChronoDepliee] ou au second toucher. Depliee, elle
//   peut recouvrir un instant le haut du contenu (un geste court de la
//   personne) ; repliee, jamais. Sur ordinateur ([enPlace]), elle se deplie
//   dans la tete de la colonne, sans rien recouvrir.
// - **La mention permanente** « Visite de controle possible. »
//   ([PermanentNotice], ADR-011) et le mot d'etat du lien (« En salle »,
//   « En ligne ») ne se replient jamais : [LigneEtatSalle], dans la meme
//   zone reservee, sur la meme rangee quand la largeur le permet.
// - **Les alertes** (DYNAMIQUE-CHRONO-2, directeur, 12/11/2026) : une alerte
//   passagere ([AlerteChrono], tenue par [PiloteDynamique]) deplie la barre,
//   part seule et laisse sa trace en marque ; au telephone, la ligne d'etat
//   (mot du lien, mention permanente) descend sous la barre depliee, jamais
//   cachee.
// - **La fin de la seance** (SALLE-DECOMPTE-BARRE, directeur, 16/12/2026 :
//   « Le decompte s'affiche a la place du compteur principal qui ne sert plus
//   a rien lorsque la seance est terminee. Donc toute la barre joue le role
//   de decompte ») : tant que la fin a quelque chose a dire
//   ([PorteeFinSeance]), la ligne du temps cede sa place au decompte
//   ([DecompteFinSeance]), sur une ligne, a la meme hauteur ; au telephone
//   et a la tablette, la barre s'etire a l'horizontale sur toute la largeur
//   utile, depuis son bord de debut ; sur ordinateur, elle garde sa place et
//   sa taille. Rien n'est pose sur la page.
//
// Elle reunit ce qui existait : l'ancienne ile de la salle (`DynamiqueChrono`,
// renommee ici), son chrono (`ChronoSalle`, qui calcule le temps et dessine la
// ligne) et sa capsule vivante (`ChronoVivant`, core). La salle reduite
// (`BarreSeanceEnDirect`) pose la meme ligne repliee (`ChronoSalle`).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/accessibilite/commandes_masquables.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/pause_seance/port_pause_seance.dart' show StatutPause;
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_elevation.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/chrono_vivant.dart';
import '../../core/widgets/ile_liquide.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/permanent_notice.dart' show PointEnregistrement;
import '../../core/widgets/pressable.dart';
import '../../core/widgets/status_pill.dart';
import '../salle/fin_seance_salle.dart' show DecompteFinSeance;
import '../salle/pilote_fin_seance.dart' show AfficheFinSeance, PorteeFinSeance;
import '../salle_enseignant/partage_support.dart' show EtatPartage;
import 'chrono_salle.dart';
import 'marque_chrono.dart';
import 'media_salle.dart';
import 'mention_seance.dart';
import 'pilote_dynamique.dart' show PiloteDynamique, groupeRecitation;
import 'temoin_micro.dart';
import 'vue_seance.dart';

/// La Dynamique chrono : la barre du temps et des marques de la salle.
class DynamiqueChrono extends StatefulWidget {
  const DynamiqueChrono({
    required this.vue,
    this.largeurMax = double.infinity,
    this.cle = const ValueKey<String>('pilule-etat-salle'),
    this.surface,
    this.avecChrono = false,
    this.onPause,
    this.onEtatChrono,
    this.microOuvert = false,
    this.marques,
    this.alerte,
    this.pilote,
    this.ligne,
    this.enPlace = false,
    this.finEnColonne = false,
    this.largeurDepliee,
    this.descenteDepliee = 0,
    super.key,
  });

  /// Dans la bande etroite d'un telephone couche : repliee, la barre n'a que
  /// ses chiffres ; depliee, elle passe par-dessus le contenu, large de ceci au
  /// plus. `null` partout ailleurs.
  final double? largeurDepliee;

  /// Depliee a cote de sa bande, elle descend d'autant : la mention permanente,
  /// au-dessus de la page, reste lisible.
  final double descenteDepliee;

  final VueSeance vue;

  /// La largeur que la barre ne depasse pas (repliee comme depliee).
  final double largeurMax;

  /// La cle de la barre repliee, a sa place reservee (tests, captures).
  final Key cle;

  /// La surface de la capsule ; `null` : la pilule translucide de la salle.
  final AppColorPair? surface;

  /// La barre porte le chrono quand la vue a ses bornes (hors Interface
  /// guidee : `vue.voitChrono`). Faux : les marques seules (anciens
  /// en-tetes).
  final bool avecChrono;

  /// N3, S2 : demarrer ou terminer la pause programmee, depuis la barre
  /// depliee. Rendue seulement si le serveur a donne `peut_piloter`.
  final VoidCallback? onPause;

  /// Le chrono change d'etat (cinq minutes avant la fin, fin prevue) ; la salle
  /// y branche le signal sonore de qui dirige la seance.
  final ValueChanged<EtatChronoVivant>? onEtatChrono;

  /// Le micro local est ouvert ; la barre garde son signe (icone et nom lu,
  /// jamais la couleur seule).
  final bool microOuvert;

  /// Les marques ; `null` : celles de la salle ([PorteeMediaSalle.marques]).
  final List<MarqueChrono>? marques;

  /// Une alerte passagere posee directement : elle part seule apres sa duree et
  /// laisse sa trace.
  final AlerteChrono? alerte;

  /// La file des alertes et ses marques ; `null` : celle de la salle.
  final PiloteDynamique? pilote;

  /// Le mot d'etat du lien et la mention permanente ([LigneEtatSalle]), poses
  /// apres la barre. Quand la barre se deplie par-dessus le contenu, cette
  /// ligne descend sous elle : la barre depliee ne la cache jamais.
  final Widget? ligne;

  /// Vrai (ordinateur, tete de la colonne) : la barre se deplie a sa place,
  /// dans le flux, et pousse ce qui suit ; faux (telephone, tablette) : elle
  /// garde sa hauteur repliee et se deplie un instant par-dessus le haut du
  /// contenu.
  final bool enPlace;

  /// Vrai (telephone couche, mode Classe) : la barre est dans une colonne
  /// etroite ; la phrase de la fin y passe a la ligne, a sa taille.
  final bool finEnColonne;

  /// Le toucher qui deplie et replie la barre (tests).
  static const Key cleDeplier = ChronoSalle.cleBasculer;

  /// La barre depliee (tests).
  static const Key cleDepliee = ValueKey<String>('dynamique-chrono-depliee');

  /// Le signe « micro ouvert » (tests).
  static const Key cleMicroOuvert = ValueKey<String>('pilule-etat-micro');

  /// L'alerte passagere (tests).
  static const Key cleAlerte = ValueKey<String>('dynamique-chrono-alerte');

  /// La barre depliee sur toute la largeur (tests).
  static const Key cleSurLaLargeur = ValueKey<String>(
    'dynamique-chrono-sur-la-largeur',
  );

  /// Le nombre qui roule d'une alerte (« +2 ») (tests).
  static const Key cleCompte = ValueKey<String>('dynamique-chrono-compte');

  @override
  State<DynamiqueChrono> createState() => _DynamiqueChronoEtat();
}

class _DynamiqueChronoEtat extends State<DynamiqueChrono> {
  bool _deplie = false;
  Timer? _replier;

  /// L'alerte posee directement, et celles deja montrees : une alerte
  /// reconstruite ne se rejoue pas.
  AlerteChrono? _alerte;
  final Set<String> _alertesVues = <String>{};
  final List<MarqueChrono> _traces = <MarqueChrono>[];
  Timer? _finAlerte;

  PiloteDynamique? _pilote;

  /// Le contenu (le chrono) passe de la barre repliee a la barre depliee
  /// sans etre recree : son etat et son signal sonore ne repartent pas de
  /// zero.
  final GlobalKey _cleContenu = GlobalKey(debugLabel: 'dynamique-chrono');
  final GlobalKey _cleRepliee = GlobalKey(debugLabel: 'dynamique-repliee');
  final GlobalKey _cleLigne = GlobalKey(debugLabel: 'dynamique-ligne');
  final LayerLink _lien = LayerLink();
  final OverlayPortalController _portail = OverlayPortalController();

  /// La taille de la barre repliee, et celle de la ligne d'etat, gardees
  /// pendant que la barre est depliee par-dessus : leurs places ne changent
  /// pas.
  Size? _tailleRepliee;
  Size? _tailleLigne;

  @override
  void initState() {
    super.initState();
    // Le portail reste ouvert : il ne montre quelque chose que pendant que
    // la barre est depliee par-dessus (sa structure ne change jamais, le
    // chrono passe de l'un a l'autre sans etre recree).
    _portail.show();
    _lireAlerte();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ecouter(widget.pilote ?? PorteeMediaSalle.de(context)?.pilote);
  }

  @override
  void didUpdateWidget(DynamiqueChrono ancien) {
    super.didUpdateWidget(ancien);
    _ecouter(widget.pilote ?? PorteeMediaSalle.de(context)?.pilote);
    _lireAlerte();
  }

  void _ecouter(PiloteDynamique? pilote) {
    if (identical(pilote, _pilote)) return;
    _pilote?.removeListener(_piloteChange);
    _pilote = pilote;
    pilote?.addListener(_piloteChange);
  }

  void _piloteChange() {
    if (!mounted) return;
    // Avant de se deplier par-dessus : la place repliee est mesuree.
    if (!_deplie) _mesurer();
    setState(() {});
  }

  @override
  void dispose() {
    final PiloteDynamique? pilote = _pilote;
    if (pilote != null && pilote.parDessus.value) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        try {
          pilote.parDessus.value = false;
        } on Object {
          // Pilote deja libere avec la salle.
        }
      });
    }
    if (pilote != null && _alertesSuspendues) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        try {
          pilote.suspendre(false);
        } on Object {
          // Pilote deja libere avec la salle.
        }
      });
    }
    _pilote?.removeListener(_piloteChange);
    _replier?.cancel();
    _finAlerte?.cancel();
    super.dispose();
  }

  void _lireAlerte() {
    final AlerteChrono? a = widget.alerte;
    if (a == null || _alertesVues.contains(a.id)) return;
    _alertesVues.add(a.id);
    _alerte = a;
    _finAlerte?.cancel();
    _finAlerte = Timer(
      a.duree ?? AppMouvement.alerteChrono,
      () => _fermerAlerte(a),
    );
  }

  void _fermerAlerte(AlerteChrono a) {
    if (!mounted || !identical(_alerte, a)) return;
    _finAlerte?.cancel();
    setState(() {
      _alerte = null;
      if (a.trace case final MarqueChrono trace) _traces.add(trace);
    });
  }

  /// Mesure la place repliee apres l'image (hors fin de seance) : quand la
  /// barre s'etire pour le decompte, elle sait si la ligne d'etat partageait
  /// sa rangee.
  bool _mesureDemandee = false;
  void _mesurerApresImage() {
    if (_mesureDemandee) return;
    _mesureDemandee = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      _mesureDemandee = false;
      if (mounted) _mesurer();
    });
  }

  /// Vrai pendant que la barre dit la fin (etiree) : sa taille ne remplace
  /// pas celle de la barre repliee.
  bool _enFin = false;

  /// Les alertes mises en attente pendant que la fin presse (avertissement,
  /// compte, coupure) ; leur temps ne court pas, elles se montrent apres.
  bool _alertesSuspendues = false;
  void _suspendreAlertes(PiloteDynamique? pilote, bool oui) {
    if (oui == _alertesSuspendues) return;
    _alertesSuspendues = oui;
    final AlerteChrono? locale = _alerte;
    if (oui) {
      _finAlerte?.cancel();
    } else if (locale != null) {
      _finAlerte?.cancel();
      _finAlerte = Timer(
        locale.duree ?? AppMouvement.alerteChrono,
        () => _fermerAlerte(locale),
      );
    }
    if (pilote == null) return;
    // Un notifier ne change pas pendant une construction.
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted || !identical(_pilote, pilote)) return;
      pilote.suspendre(_alertesSuspendues);
    });
  }

  void _mesurer() {
    if (_enFin) return;
    final RenderObject? r = _cleRepliee.currentContext?.findRenderObject();
    if (r is RenderBox && r.hasSize) _tailleRepliee = r.size;
    final RenderObject? l = _cleLigne.currentContext?.findRenderObject();
    if (l is RenderBox && l.hasSize) _tailleLigne = l.size;
  }

  void _basculer() {
    _replier?.cancel();
    if (_deplie) {
      setState(() => _deplie = false);
      return;
    }
    _mesurer();
    setState(() => _deplie = true);
    _replier = Timer(AppMouvement.dynamiqueChronoDepliee, () {
      if (mounted) setState(() => _deplie = false);
    });
  }

  /// DYNAMIQUE-CHRONO-2 : un toucher sert d'abord au pilote (couper la
  /// sonnerie, effacer l'appel recu, replier une alerte, rouvrir la pause
  /// proposee) ; sinon il deplie ou replie la barre.
  void _toucher() {
    if (_pilote?.toucher() ?? false) return;
    _basculer();
  }

  /// Les marques sans chrono, touchables quand [toucher] existe (cible de 48
  /// au moins ; le libelle est lu).
  Widget _touchable({
    required VoidCallback? toucher,
    required String libelle,
    required Widget child,
  }) {
    if (toucher == null) return child;
    return Pressable(
      key: DynamiqueChrono.cleDeplier,
      onPress: toucher,
      libelleSemantique: libelle,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.titreEcran),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: 1,
          heightFactor: 1,
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final VueSeance vue = widget.vue;
    final AppPalette palette = AppPalette.of(context);
    final PiloteDynamique? pilote = _pilote;
    // SALLE-DECOMPTE-BARRE : pendant la fin de la seance, la barre la dit.
    // Ce qui presse (avertissement, compte, coupure) ne cede la place a
    // rien : les alertes attendent dans le pilote, leur temps ne court pas,
    // et elles se montrent apres. « La seance est finie » peut durer (la
    // cloche muette) : une alerte, ou le toucher de la barre (marques,
    // pause), passe a son tour, puis la fin revient.
    final AfficheFinSeance afficheFin = PorteeFinSeance.afficheDe(context);
    // Dans la bande etroite, la fin a deja ete dite en haut de la page ; le
    // temps reprend sa case.
    final bool finAffichee =
        afficheFin != AfficheFinSeance.rien && widget.largeurDepliee == null;
    final bool finPresse = switch (afficheFin) {
      AfficheFinSeance.avertissement ||
      AfficheFinSeance.compte ||
      AfficheFinSeance.coupure => true,
      _ => false,
    };
    if (finAffichee && !_enFin) {
      // Un depli au toucher d'avant la fin ne la recouvre pas.
      _replier?.cancel();
      _deplie = false;
    }
    _enFin = finAffichee;
    _suspendreAlertes(pilote, finPresse);
    final AlerteChrono? alerte = finPresse ? null : pilote?.alerte ?? _alerte;
    final bool deplieAuToucher = _deplie && !finPresse;
    final bool deplie = alerte != null || deplieAuToucher;
    final bool fin = finAffichee && !deplie;
    final bool alerteSeuleEnPlace =
        widget.enPlace && alerte != null && !deplieAuToucher;
    final bool enPlace = widget.enPlace;
    // Depliee par-dessus le contenu, la capsule devient opaque et cernee
    // (la surface relevee, son filet et une ombre douce) : la page ne se lit
    // jamais au travers.
    final bool parDessus = deplie && !enPlace;
    // Au telephone, la barre etiree pour la fin passe sur le haut de la page ;
    // elle est opaque et cernee, comme depliee par-dessus (rien de la page ne
    // se lit au travers).
    final bool finParDessus = fin && !enPlace;
    // La capsule video et la vignette s'effacent tant que la barre est depliee
    // par-dessus (apres l'image : un notifier ne se change pas pendant une
    // construction).
    if (pilote != null && pilote.parDessus.value != parDessus) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (!mounted || !identical(_pilote, pilote)) return;
        pilote.parDessus.value = parDessus;
      });
    }
    final AppColorPair fond = parDessus || finParDessus
        ? palette.surfaceRaised
        : widget.surface ?? palette.piluleSalle;
    final TextStyle style = fond.applyTo(
      Theme.of(context).textTheme.labelMedium ?? const TextStyle(),
    );
    final List<MarqueChrono> marques = <MarqueChrono>[
      ...?(widget.marques ?? PorteeMediaSalle.de(context)?.marques),
      ..._traces,
      ...?pilote?.marques,
      // Au telephone et sur tablette, l'etat du partage du document (« La
      // classe voit la page 42 ») est une marque de l'ile, plus une pilule
      // posee sur la page ; son geste vit dans le tiroir « Plus ». Sur
      // ordinateur ([enPlace]), la colonne etroite ne porte pas la phrase ; la
      // ligne du geste la dit.
      if (!widget.enPlace && vue.partageSupport != null)
        MarqueChrono.evenement(
          libelle: vue.partageSupport!.phrase,
          ton: switch (vue.partageSupport!.etat) {
            EtatPartage.partage => TonEtat.accent,
            EtatPartage.echec => TonEtat.avertissement,
            _ => TonEtat.neutre,
          },
        ),
    ];
    final bool avecChrono = widget.avecChrono && vue.voitChrono;
    final Widget? micro = widget.microOuvert
        ? Semantics(
            key: DynamiqueChrono.cleMicroOuvert,
            container: true,
            label: t.salle.microOuvert,
            // L'anneau et les barres de voix, pas une icone seule.
            child: ExcludeSemantics(
              child: TemoinMicro(couleur: fond.onBackground),
            ),
          )
        : null;
    final Widget? ligneEtat = widget.ligne;
    if (!avecChrono &&
        marques.isEmpty &&
        micro == null &&
        alerte == null &&
        !fin) {
      // Rien a dire dans la barre : la ligne d'etat seule (elle ne se replie
      // jamais), sans capsule vide.
      return ligneEtat == null
          ? const SizedBox.shrink()
          : KeyedSubtree(key: _cleLigne, child: ligneEtat);
    }
    // Une alerte posee sans pilote ne se replie pas d'un toucher (elle part
    // seule) ; avec le pilote, le toucher la replie et laisse sa marque.
    final VoidCallback? toucher = pilote != null
        ? _toucher
        : alerte == null
        ? _basculer
        : null;

    final Widget contenu = KeyedSubtree(
      key: _cleContenu,
      child: avecChrono
          ? ChronoSalle(
              bornes: vue.chrono!,
              connexion: vue.connexion,
              pause: vue.pause,
              onPause: widget.onPause,
              echecPause: vue.echecPause,
              style: style,
              garderCouleur: true,
              surfaceCapsule: fond,
              dansUnePilule: true,
              sobre: !vue.conduitLaSeance,
              sonne: vue.conduitLaSeance,
              onEtat: widget.onEtatChrono,
              marques: marques,
              // L'alerte seule ne deplie pas les marques en clair : elle
              // dit son evenement, la ligne garde ses points.
              deplie: deplieAuToucher || (alerte != null && pilote == null),
              onBasculer: toucher,
              libelleBasculer: deplie
                  ? t.salle.ile.replierEtat
                  : t.salle.ile.deplierEtat,
              signes: <Widget>[?micro],
              bref: widget.largeurDepliee != null,
            )
          // Sans chrono (Interface guidee, bornes inconnues) : les marques en
          // clair, une ile vide ne dirait rien.
          : _touchable(
              toucher: pilote == null ? null : toucher,
              libelle: t.salle.ile.deplierEtat,
              child: Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  for (final MarqueChrono m in marques)
                    Semantics(
                      container: true,
                      label: m.annonce,
                      child: ExcludeSemantics(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            SizedBox.square(
                              dimension: StatusPill.diametrePastille,
                              child: DecoratedBox(
                                decoration: palette.pastilleDe(m.ton),
                              ),
                            ),
                            Ecart.hSm,
                            Flexible(child: Text(m.libelle, style: style)),
                          ],
                        ),
                      ),
                    ),
                  ?micro,
                ],
              ),
            ),
    );

    // La bande etroite d'un telephone couche, au repos.
    final bool serree = widget.largeurDepliee != null && !deplie && !fin;

    Widget capsule(
      Widget enfant, {
      Key? cle,
      bool cernee = false,
      bool ombre = true,
    }) => IleLiquide(
      key: cle,
      decoration: cernee
          ? AppElevation.avecFilet(
              surface: fond,
              filet: palette.borderStrong,
              ombre: palette.ombre,
              arrondi: AppRadius.arrondiLg,
              // La barre etiree de la fin reste dans sa rangee : son
              // filet suffit, sans ombre portee (elle serait coupee au
              // bas de la rangee).
              ombres: ombre ? AppElevation.niveau2(palette.ombre) : null,
            )
          : fond.decoration(borderRadius: AppRadius.arrondiLg),
      alignement: AlignmentDirectional.topStart,
      padding: EdgeInsetsDirectional.only(
        start: serree ? AppSpacing.xs : AppSpacing.md,
        end: serree ? AppSpacing.xs : AppSpacing.md,
        top: avecChrono ? 0 : AppSpacing.md,
        // Dans la colonne de l'ordinateur, une alerte de passage seule (sans
        // depli au toucher) n'ajoute pas la marge du bas : la colonne n'en a
        // pas la place (+1 debordait de 7 pt a 1280 x 800).
        bottom: avecChrono && (!deplie || alerteSeuleEnPlace)
            ? 0
            : AppSpacing.md,
      ),
      child: enfant,
    );

    Widget? blocAlerte({bool sansMarge = false}) {
      final AlerteChrono? a = alerte;
      if (a == null) return null;
      final TextStyle titre = fond.applyTo(
        Theme.of(context).textTheme.titleSmall ?? const TextStyle(),
      );
      final int? compte = a.compte;
      // Un depart se compte en negatif (« −1 », signe moins U+2212, chiffres de
      // gauche a droite meme en arabe).
      final String? nombre = compte == null
          ? null
          : compte < 0
          ? '\u2212${-compte}'
          : '+$compte';
      void choisir(ActionAlerteChrono action) {
        action.onPress();
        if (pilote != null) {
          pilote.choisir(a.id);
        } else {
          _fermerAlerte(a);
        }
      }

      return Padding(
        key: DynamiqueChrono.cleAlerte,
        padding: EdgeInsets.only(
          top: sansMarge
              ? 0
              : widget.enPlace
              ? AppSpacing.sm
              : AppSpacing.md,
        ),
        // Lue une fois, a son arrivee : une alerte neuve est un noeud neuf.
        child: Semantics(
          key: ValueKey<String>('alerte-${a.id}'),
          container: true,
          liveRegion: true,
          child: _ImpulsionUnique(
            // Un signal qui demande un geste (le tour de reciter) s'annonce par
            // une impulsion, une seule.
            active: a.groupe == groupeRecitation && a.actions.isNotEmpty,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xs,
              children: <Widget>[
                // Le nombre et le titre se lisent ensemble (« +2 eleves entrent
                // dans la salle ») : les chiffres roulants seuls seraient lus
                // caractere par caractere.
                Semantics(
                  label: nombre == null ? null : '$nombre ${a.titre}',
                  child: ExcludeSemantics(
                    excluding: compte != null,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        if (nombre != null) ...<Widget>[
                          ChiffresRoulants(
                            key: DynamiqueChrono.cleCompte,
                            texte: nombre,
                            style: titre,
                          ),
                          Ecart.hSm,
                        ],
                        Flexible(
                          child: Text(
                            a.titre,
                            style: titre,
                            // Dans la colonne de l'ordinateur, une ligne (la
                            // place de la tete est comptee ; le lecteur d'ecran
                            // lit la phrase entiere).
                            maxLines: widget.enPlace ? 1 : null,
                            overflow: widget.enPlace
                                ? TextOverflow.ellipsis
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // La phrase de detail (« 3 eleves dans la salle ») au telephone
                // et a la tablette ; dans la colonne de l'ordinateur, le
                // panneau Eleves le dit deja (pastille).
                if (a.detail case final String detail
                    when !widget.enPlace || a.actions.isNotEmpty)
                  Text(detail, style: style),
                if (a.actions.isNotEmpty)
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      for (final ActionAlerteChrono action in a.actions)
                        action.principale
                            ? ActionPrincipale(
                                libelle: action.libelle,
                                compacte: true,
                                pleineLargeur: false,
                                onPress: () => choisir(action),
                              )
                            : LienFleche(
                                libelle: action.libelle,
                                fleche: false,
                                onPress: () => choisir(action),
                              ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
    }

    // Depliee : l'alerte (s'il y en a une) puis le contenu.
    Widget depliee() => Column(
      key: DynamiqueChrono.cleDepliee,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[?blocAlerte(), contenu],
    );

    // Dans la colonne de l'ordinateur, une alerte de passage sans bouton (« +1
    // », « −1 ») s'ecrit A LA PLACE de la ligne du temps, le temps de son
    // passage, dans la meme hauteur : la colonne des commandes ne bouge pas et
    // ne deborde jamais. Le temps revient seul.
    final AlerteChrono? passage = alerte;
    final bool aLaPlace =
        alerteSeuleEnPlace &&
        avecChrono &&
        passage != null &&
        passage.actions.isEmpty;
    Widget aLaPlaceDuTemps() => Stack(
      key: DynamiqueChrono.cleDepliee,
      children: <Widget>[
        Opacity(opacity: 0, child: ExcludeSemantics(child: contenu)),
        Positioned.fill(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: blocAlerte(sansMarge: true),
          ),
        ),
      ],
    );

    final double largeur = widget.largeurMax;

    // Le decompte s'ecrit a la place de la ligne du temps, dans sa hauteur ; le
    // chrono reste dessous, invisible (son etat et son signal sonore ne
    // repartent pas de zero).
    final bool telephone =
        MediaQuery.sizeOf(context).width < AppGabarit.seuilEtendu;
    if (!fin && !deplie && !enPlace) _mesurerApresImage();
    double? largeurFin;
    // Sur ordinateur, la barre de la fin prend la largeur de sa colonne
    // (jamais plus : elle n'est pas posee sur la page) et la phrase peut
    // passer sur deux lignes.
    if (fin && enPlace && largeur.isFinite) {
      largeurFin = math.max(0, largeur - 2 * AppSpacing.md);
    }
    // La ligne d'etat qui partageait la rangee de la barre au repos : pendant
    // la fin, la barre prend toute la rangee et la ligne passe sous elle, posee
    // par-dessus (comme sous la barre depliee) ; la rangee garde sa hauteur,
    // rien ne descend, la ligne n'est jamais cachee.
    bool ligneSousFin = false;
    double? hauteurRangee;
    if (fin && !enPlace && largeur.isFinite) {
      final Size? repliee = _tailleRepliee;
      final Size? ligne = _tailleLigne;
      ligneSousFin =
          telephone &&
          ligneEtat != null &&
          repliee != null &&
          ligne != null &&
          repliee.width + AppSpacing.lg + ligne.width <= largeur;
      if (ligneSousFin) {
        hauteurRangee = math.max(repliee.height, ligne.height);
      }
      // Toute la largeur utile, a tous les ecrans : la meme pour qui etait la
      // et pour qui entre, ou recharge, apres l'heure (sans barre au repos a
      // mesurer, elle ne gardait que la largeur de sa phrase).
      largeurFin = math.max(0, largeur - 2 * AppSpacing.md);
    }
    // Au telephone, la hauteur est celle de la barre au repos, mesuree avant
    // la fin : la barre ne grandit jamais vers le bas (le chrono cache peut
    // changer de hauteur entre le temps restant et le depassement).
    final double? hauteurFin = fin && !enPlace && avecChrono
        ? _tailleRepliee?.height
        : null;
    Widget decompteALaPlace() {
      final Widget decompte = DecompteFinSeance(
        surface: fond,
        ajustee: !enPlace && !widget.finEnColonne,
      );
      final Widget sousLeDecompte = Opacity(
        opacity: 0,
        child: IgnorePointer(child: ExcludeSemantics(child: contenu)),
      );
      final Widget pile;
      if (enPlace || widget.finEnColonne) {
        // Ordinateur, ou colonne etroite : la ligne du temps donne la hauteur minimale ; la
        // phrase sur deux lignes peut l'agrandir, dans la colonne.
        pile = Stack(
          alignment: AlignmentDirectional.centerStart,
          children: <Widget>[
            sousLeDecompte,
            if (widget.finEnColonne)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: decompte,
              )
            else
              decompte,
          ],
        );
      } else if (hauteurFin != null) {
        pile = SizedBox(
          height: hauteurFin,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: OverflowBox(
                  alignment: AlignmentDirectional.centerStart,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: sousLeDecompte,
                ),
              ),
              Positioned.fill(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: decompte,
                ),
              ),
            ],
          ),
        );
      } else {
        pile = Stack(
          alignment: AlignmentDirectional.centerStart,
          children: <Widget>[
            sousLeDecompte,
            // Avec le chrono, la ligne du temps donne la hauteur : la barre
            // ne grandit jamais vers le bas.
            if (avecChrono)
              Positioned.fill(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: decompte,
                ),
              )
            else
              decompte,
          ],
        );
      }
      final Widget mise = largeurFin == null
          ? pile
          : SizedBox(width: largeurFin, child: pile);
      // « La seance est finie » : le toucher de la barre sert comme au repos
      // (couper la sonnerie, rouvrir la pause proposee, deplier les marques).
      if (finPresse || toucher == null) return mise;
      return Pressable(
        onPress: toucher,
        respecterCibleTactile: false,
        libelleSemantique: t.salle.ile.deplierEtat,
        child: mise,
      );
    }

    // Telephone et tablette (et colonne trop serree) : la place reste celle
    // de la barre repliee ; la barre depliee passe un instant par-dessus le
    // haut du contenu, et la ligne d'etat descend sous elle (elle reste
    // lisible). Le coin de debut de la barre (a droite en arabe) reste en
    // place. Le portail existe toujours (la structure ne change pas quand la
    // place change) ; il ne montre rien hors de ce cas.
    final Alignment ancre = AlignmentDirectional.topStart.resolve(
      Directionality.of(context),
    );
    final Size? place = _tailleRepliee;
    final Widget? ligneGardee = ligneEtat == null
        ? null
        : KeyedSubtree(key: _cleLigne, child: ligneEtat);
    final Widget barre = CompositedTransformTarget(
      link: _lien,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: largeur),
        child: enPlace
            ? capsule(
                fin
                    ? decompteALaPlace()
                    : aLaPlace
                    ? aLaPlaceDuTemps()
                    : deplie
                    ? depliee()
                    : contenu,
                cle: widget.cle,
              )
            : fin
            // Au telephone : la meme capsule, a sa place, etiree a
            // l'horizontale ; l'ile liquide fait le mouvement (sa largeur
            // seulement, depuis son bord de debut).
            ? KeyedSubtree(
                key: _cleRepliee,
                child: capsule(
                  decompteALaPlace(),
                  cle: widget.cle,
                  cernee: true,
                  ombre: false,
                ),
              )
            : deplie
            ? SizedBox(
                key: widget.cle,
                width: place?.width,
                height: place?.height ?? AppSpacing.titreEcran,
              )
            : KeyedSubtree(
                key: _cleRepliee,
                child: capsule(contenu, cle: widget.cle),
              ),
      ),
    );
    // SALLE-L14-L15 (PDF du 01/12 p. 2 : « sur mobile elle doit se deplier
    // horizontalement pour prendre toute la largeur de l'ecran et afficher les
    // infos non permanentes ») : au telephone et a la tablette, une alerte
    // (sans depli au toucher) deplie la barre sur toute la largeur, avec la
    // meme marge des deux cotes ; le detail au toucher garde sa largeur.
    double? pleine;
    if (parDessus &&
        alerte != null &&
        !deplieAuToucher &&
        widget.largeurDepliee == null &&
        MediaQuery.sizeOf(context).width < AppGabarit.seuilEtendu) {
      final RenderObject? rendu = context.findRenderObject();
      if (rendu is RenderBox && rendu.hasSize && rendu.attached) {
        final double ecran = MediaQuery.sizeOf(context).width;
        final double x = rendu.localToGlobal(Offset.zero).dx;
        final double marge = Directionality.of(context) == TextDirection.rtl
            ? ecran - x - rendu.size.width
            : x;
        final double l = ecran - 2 * math.max(0, marge);
        if (l > 0) pleine = l;
      }
    }
    return OverlayPortal(
      controller: _portail,
      overlayChildBuilder: (BuildContext _) => ligneSousFin
          // La ligne d'etat sous la barre etiree.
          ? Align(
              alignment: AlignmentDirectional.topStart,
              child: CompositedTransformFollower(
                link: _lien,
                showWhenUnlinked: false,
                targetAnchor: AlignmentDirectional.bottomStart.resolve(
                  Directionality.of(context),
                ),
                followerAnchor: ancre,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: largeur),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: DecoratedBox(
                        decoration: palette.surfaceRaised.decoration(
                          borderRadius: AppRadius.arrondiLg,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.xs,
                          ),
                          child: ligneGardee,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          : !parDessus
          ? const SizedBox.shrink()
          : Align(
              alignment: AlignmentDirectional.topStart,
              child: CompositedTransformFollower(
                link: _lien,
                showWhenUnlinked: false,
                // La bande etroite d'un telephone couche : a cote d'elle, au
                // bord de la page ; le micro, dessous, reste libre.
                targetAnchor: widget.largeurDepliee == null
                    ? ancre
                    : AlignmentDirectional.topEnd.resolve(
                        Directionality.of(context),
                      ),
                offset: widget.largeurDepliee == null
                    ? Offset.zero
                    : Offset(
                        Directionality.of(context) == TextDirection.rtl
                            ? -AppSpacing.md
                            : AppSpacing.md,
                        widget.descenteDepliee,
                      ),
                followerAnchor: ancre,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth:
                        widget.largeurDepliee ?? math.max(largeur, pleine ?? 0),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SizedBox(
                          key: pleine == null
                              ? null
                              : DynamiqueChrono.cleSurLaLargeur,
                          width: pleine,
                          child: capsule(depliee(), cernee: true),
                        ),
                        if (ligneGardee != null)
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.xs),
                            child: DecoratedBox(
                              decoration: palette.surfaceRaised.decoration(
                                borderRadius: AppRadius.arrondiLg,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.xs,
                                ),
                                child: ligneGardee,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      child: ligneGardee == null
          // Des la tablette, l'ile garde la largeur de ce qu'elle dit, comme
          // devant sa ligne d'etat : sans elle, elle recevait la largeur de
          // toute sa zone et couvrait le haut de la page pour « Reste 37:58 ».
          ? enPlace || !AppGabarit.de(context).estLarge
                ? barre
                : Align(
                    alignment: AlignmentDirectional.topStart,
                    heightFactor: 1,
                    child: barre,
                  )
          : ligneSousFin
          ? SizedBox(
              height: hauteurRangee,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: barre,
              ),
            )
          : Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                barre,
                if (parDessus)
                  SizedBox(
                    width: _tailleLigne?.width,
                    height: _tailleLigne?.height,
                  )
                else
                  ligneGardee,
              ],
            ),
    );
  }
}

/// Le mot d'etat du lien (« En salle », « En ligne », « Reconnexion... ») et la
/// mention permanente « Visite de controle possible. » : dans la zone reservee
/// de la Dynamique chrono, jamais repliees, jamais sur la page. La mention
/// n'est jamais rendue au controleur (la vue n'en a pas).
class LigneEtatSalle extends StatelessWidget {
  const LigneEtatSalle({required this.vue, this.largeurReservee, super.key});

  final VueSeance vue;

  /// La ligne tient dans une place reservee de cette largeur : deux mots a
  /// l'ecran (« Reseau faible »), la phrase entiere au lecteur d'ecran, sans
  /// jamais reduire le texte. Quand la mention ne tient pas a cote, les deux mots
  /// la remplacent le temps de le dire ; une visite en cours, elle, reste
  /// ecrite, et le reseau n'a que son point.
  final double? largeurReservee;

  /// La cle de la ligne (tests de geometrie).
  static const Key cle = ValueKey<String>('ligne-etat-salle');

  /// La cle du mot d'etat (tests).
  static const Key cleMot = ValueKey<String>('ligne-etat-salle-mot');

  /// Le mot d'etat : « En salle » quand la presence est confirmee, sinon
  /// l'etat de la connexion (« En ligne », « Reconnexion… », image coupee).
  static String motDe(BuildContext context, VueSeance vue) {
    final bool enSalle =
        (PorteeMediaSalle.de(context)?.presenceEnSalle ?? false) &&
        vue.connexion.etablie &&
        // Une situation de reseau passe avant « En salle ».
        !vue.reseauADire;
    return enSalle ? t.presence.presente : vue.texteConnexion;
  }

  /// Le mot d'etat en deux mots : l'image coupee tant qu'elle l'est.
  static String motCourtDe(VueSeance vue) => !vue.connexion.etablie
      ? t.salle.seance.reconnexion
      : vue.videoSuspendue
      ? t.salle.reseau.imageCoupee
      : t.salle.reseau.faible;

  static Size _mesurer(
    BuildContext context,
    String texte,
    TextStyle? style, [
    double largeur = double.infinity,
  ]) {
    final TextPainter p = TextPainter(
      text: TextSpan(
        text: texte,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: math.max(0, largeur));
    final Size taille = p.size;
    p.dispose();
    return taille;
  }

  /// Le point d'une mention et son ecart ; celui d'une pilule reduite.
  static const double _point = PointEnregistrement.diametre + AppSpacing.sm;
  static const double _pointSeul =
      StatusPill.diametrePastille + 2 * AppSpacing.sm + AppSpacing.md;

  /// La hauteur reservee dans [largeur], au texte choisi : la pilule, ou ce que
  /// la ligne ecrit (la mention, la notice d'une visite avec le point du
  /// reseau). Elle ne depend pas du reseau : rien ne bouge quand il tombe.
  static double hauteurReservee(
    BuildContext context,
    VueSeance vue,
    double largeur,
  ) {
    final TextTheme textes = Theme.of(context).textTheme;
    final String? notice = vue.texteNotice;
    return <double>[
      _mesurer(context, t.salle.reseau.faible, textes.labelMedium).height +
          2 * AppSpacing.xs,
      _mesurer(
        context,
        notice ?? t.salle.bandeauPermanent,
        textes.bodySmall,
        largeur - _point - (notice == null ? 0 : _pointSeul),
      ).height,
    ].reduce(math.max).ceilToDouble();
  }

  /// Les deux mots et la mention tiennent-ils cote a cote dans [largeur] ?
  static bool _tiennent(BuildContext context, VueSeance vue, double largeur) {
    final TextTheme textes = Theme.of(context).textTheme;
    final double mot =
        _mesurer(context, motCourtDe(vue), textes.labelMedium).width +
        StatusPill.diametrePastille +
        AppSpacing.sm +
        2 * AppSpacing.md;
    final double mention =
        _mesurer(
          context,
          vue.texteNotice ?? t.salle.bandeauPermanent,
          textes.bodySmall,
        ).width +
        _point;
    return mot.ceil() + AppSpacing.md + mention.ceil() <= largeur;
  }

  /// La ligne a-t-elle quelque chose a dire ? Sinon elle n'est pas posee.
  static bool aDire(VueSeance vue) =>
      !(vue.connexion.etablie && !vue.reseauADire) || _mentionADire(vue);

  /// Pendant la pause, la mention n'a rien a dire ; une visite en cours, elle,
  /// n'est jamais cachee.
  static bool _mentionADire(VueSeance vue) =>
      vue.texteMention != null &&
      (vue.pause?.statut != StatutPause.enCours || vue.texteNotice != null);

  @override
  Widget build(BuildContext context) {
    final String mot = motDe(context, vue);
    // Quand le lien tient et que rien n'est a dire, ni point vert ni « En ligne
    // » ; la ligne ne parle que d'une situation (reconnexion, image coupee).
    final bool nominal = vue.connexion.etablie && !vue.reseauADire;
    final bool mention = _mentionADire(vue);
    final double? largeur = largeurReservee;
    final bool courte = largeur != null;
    final bool serre =
        courte && !nominal && mention && !_tiennent(context, vue, largeur);
    final bool visite = vue.texteNotice != null;
    final String court = courte ? motCourtDe(vue) : mot;
    final Widget pilule = Semantics(
      container: true,
      liveRegion: true,
      // Le mot d'etat est LA pastille du produit (`StatusPill`), la meme que
      // partout ailleurs ; plus de point et de texte poses a la main.
      // La mention que les deux mots remplacent se lit toujours.
      label: !courte
          ? null
          : serre && !visite
          ? '$mot ${vue.texteMention}'
          : mot,
      excludeSemantics: courte,
      child: FonduLiquide(
        cle: court,
        child: StatusPill(
          key: cleMot,
          libelle: court,
          // Seule une situation a dire (reconnexion, reseau faible, image
          // coupee) s'affiche : toujours a surveiller.
          ton: TonEtat.avertissement,
          pointSeul: serre && visite,
        ),
      ),
    );
    if (serre) {
      return Row(
        key: cle,
        children: <Widget>[
          if (visite) pilule else Flexible(child: pilule),
          if (visite) ...<Widget>[
            Ecart.hMd,
            Flexible(child: MentionSeance(vue: vue, lienSousLaLigne: false)),
          ],
        ],
      );
    }
    return Wrap(
      key: cle,
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        if (!nominal) pilule,
        if (mention) MentionSeance(vue: vue, lienSousLaLigne: false),
      ],
    );
  }
}

/// La zone reservee de la Dynamique chrono : la barre, puis le mot d'etat et
/// la mention permanente, sur la meme rangee quand la largeur le permet,
/// sinon sur une seconde ligne fine. Elle a sa place dans la mise en page :
/// rien ne passe dessous, elle ne passe sur rien (repliee).
class ZoneChrono extends StatelessWidget {
  const ZoneChrono({
    required this.vue,
    required this.largeur,
    this.onPause,
    this.onEtatChrono,
    this.microOuvert = false,
    this.enPlace = false,
    this.finEnColonne = false,
    this.avecChrono = true,
    this.avecLigneEtat = true,
    this.ligneReservee = false,
    this.cleBarre = const ValueKey<String>('ligne-etat-telephone'),
    this.largeurDepliee,
    this.descenteDepliee = 0,
    super.key,
  });

  /// Voir [DynamiqueChrono.largeurDepliee].
  final double? largeurDepliee;

  /// Depliee a cote de sa bande, elle descend d'autant : la mention permanente,
  /// au-dessus de la page, reste lisible.
  final double descenteDepliee;

  /// Faux : le mot d'etat et la mention sont poses ailleurs, dans une autre
  /// rangee reservee (colonne de l'ordinateur trop serree).
  final bool avecLigneEtat;

  /// La ligne d'etat garde sa place, meme quand elle n'a rien a dire : une
  /// coupure du reseau ne pousse pas ce qui est dessous.
  final bool ligneReservee;

  final VueSeance vue;

  /// La largeur disponible (marges exclues).
  final double largeur;
  final VoidCallback? onPause;
  final ValueChanged<EtatChronoVivant>? onEtatChrono;
  final bool microOuvert;
  final bool enPlace;

  /// Voir [DynamiqueChrono.finEnColonne].
  final bool finEnColonne;
  final bool avecChrono;

  /// La cle de la barre elle-meme.
  final Key cleBarre;

  /// La cle de la zone (tests de geometrie).
  static const Key cle = ValueKey<String>('zone-chrono');

  /// SALLE-ELEVE (directeur, 12/12/2026 : « interdit dans toute
  /// l'application » : un bandeau etire sur toute la largeur) : des 840
  /// points, la zone ne depasse pas cette largeur, a sa place.
  static const double plafondOrdinateur = 480;

  @override
  Widget build(BuildContext context) {
    final double l = MediaQuery.sizeOf(context).width >= AppGabarit.seuilEtendu
        ? math.min(largeur, plafondOrdinateur)
        : largeur;
    // La fin de la seance se dit dans cette barre, plus dans une couche posee
    // par-dessus la salle. Quand l'ile part avec les commandes, sa place (et
    // elle seule) les ramene ([ZoneCommandes]).
    return ZoneCommandes(
      child: SizedBox(
        key: cle,
        width: l,
        // La barre pose elle-meme la ligne d'etat apres elle, pour la faire
        // descendre sous elle quand elle se deplie par-dessus (la mention reste
        // lisible).
        child: DynamiqueChrono(
          vue: vue,
          largeurMax: l,
          cle: cleBarre,
          avecChrono: avecChrono,
          onPause: onPause,
          onEtatChrono: onEtatChrono,
          microOuvert: microOuvert,
          enPlace: enPlace,
          finEnColonne: finEnColonne,
          largeurDepliee: largeurDepliee,
          descenteDepliee: descenteDepliee,
          ligne: avecLigneEtat && ligneReservee
              ? SizedBox(
                  width: l,
                  height: LigneEtatSalle.hauteurReservee(context, vue, l),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: LigneEtatSalle(vue: vue, largeurReservee: l),
                  ),
                )
              : avecLigneEtat && LigneEtatSalle.aDire(vue)
              ? LigneEtatSalle(vue: vue)
              : null,
        ),
      ),
    );
  }
}

/// Ce qui flotte en haut de la salle (capsule video de l'enseignant, vignette)
/// n'est pas rendu tant que la Dynamique chrono est depliee par-dessus le
/// contenu ; il revient quand elle se replie. Son etat est garde (la video ne
/// se recree pas).
class CacheSousDynamique extends StatelessWidget {
  /// Cree le cache autour de [child].
  const CacheSousDynamique({required this.child, this.actif = true, super.key});

  /// Ce qui s'efface pendant le depliage.
  final Widget child;

  /// Faux : rien ne s'efface (ce qui est pose hors de la barre, dans une
  /// bande de cote).
  final bool actif;

  @override
  Widget build(BuildContext context) {
    final PiloteDynamique? pilote = PorteeMediaSalle.de(context)?.pilote;
    if (pilote == null || !actif) return child;
    return ValueListenableBuilder<bool>(
      valueListenable: pilote.parDessus,
      builder: (BuildContext _, bool cache, Widget? enfant) =>
          Offstage(offstage: cache, child: enfant),
      child: child,
    );
  }
}

/// SALLE-ELEVE (directeur, 12/12/2026 : « pas des effets continus, pour
/// permettre la concentration ; ca doit juste servir a signaler ») : une seule
/// impulsion, d'environ une seconde, a l'arrivee de [child] ; puis plus rien.
/// Sous « reduire les animations », aucune impulsion.
class _ImpulsionUnique extends StatelessWidget {
  const _ImpulsionUnique({required this.active, required this.child});

  final bool active;
  final Widget child;

  /// La cle de l'impulsion (tests).
  static const Key cle = ValueKey<String>('impulsion-signal');

  @override
  Widget build(BuildContext context) {
    final Duration duree = AppMouvement.duree(
      context,
      AppMouvement.impulsionSignal,
    );
    if (!active || duree == Duration.zero) return child;
    return TweenAnimationBuilder<double>(
      key: cle,
      tween: Tween<double>(begin: 0, end: 1),
      duration: duree,
      child: child,
      builder: (BuildContext _, double t, Widget? enfant) => Transform.scale(
        scale: 1 + 0.06 * math.sin(math.pi * t),
        alignment: AlignmentDirectional.centerStart,
        child: enfant,
      ),
    );
  }
}
