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
List<String> conseilsAvantSalle() => <String>[
  t.avantSalle.conseils.calme,
  t.avantSalle.conseils.ecouteurs,
  t.avantSalle.conseils.eau,
  t.avantSalle.conseils.posture,
  t.avantSalle.conseils.lumiere,
  t.avantSalle.conseils.batterie,
  t.avantSalle.conseils.page,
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
/// retarder. L'ecart se lit par l'ancre serveur ([AncreHorlogeServeur],
/// comme les cartes de seance) ; tant qu'il n'est pas mesure, « Rejoindre la
/// salle » ne s'affiche pas. Sans horloge serveur lisible (lecture en echec),
/// l'heure de l'appareil sert, et c'est le serveur qui refuse ou accorde.
class AvantSalleAncree extends ConsumerStatefulWidget {
  /// Cree l'avant-salle ancree.
  const AvantSalleAncree({
    required this.ouvertureUtc,
    required this.testerMateriel,
    required this.onRejoindre,
    required this.onRetour,
    super.key,
    this.horlogeAppareil = DateTime.now,
  });

  /// L'heure d'ouverture, donnee par le serveur.
  final DateTime ouvertureUtc;

  /// Voir [AvantSalle.testerMateriel].
  final bool testerMateriel;

  /// Voir [AvantSalle.onRejoindre].
  final VoidCallback onRejoindre;

  /// Voir [AvantSalle.onRetour].
  final VoidCallback onRetour;

  /// L'horloge de l'appareil, pour mesurer un ecoulement seulement.
  final DateTime Function() horlogeAppareil;

  @override
  ConsumerState<AvantSalleAncree> createState() => _EtatAvantSalleAncree();
}

class _EtatAvantSalleAncree extends ConsumerState<AvantSalleAncree>
    with AncreHorlogeServeur<AvantSalleAncree> {
  @override
  DateTime Function() get horlogeAppareil => widget.horlogeAppareil;

  @override
  Widget build(BuildContext context) {
    final bool mesure = !ref.watch(ancreServeurProvider).isLoading;
    final DateTime? serveur = maintenantServeur();
    final Duration ecart = serveur == null
        ? Duration.zero
        : serveur.difference(widget.horlogeAppareil().toUtc());
    return AvantSalle(
      ouvertureUtc: widget.ouvertureUtc,
      testerMateriel: widget.testerMateriel,
      onRejoindre: widget.onRejoindre,
      onRetour: widget.onRetour,
      horloge: widget.horlogeAppareil,
      // L'ecart a la seconde pres : un recalcul a chaque battement ne doit
      // pas rearmer les minuteurs pour quelques microsecondes.
      ecartServeur: Duration(seconds: ecart.inSeconds),
      heureSure: mesure,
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
    this.ecartServeur = Duration.zero,
    this.heureSure = true,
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

  /// L'heure de l'appareil (les tests la fixent). Elle ne sert qu'a mesurer
  /// un ecoulement : l'instant compare a [ouvertureUtc] est celui du serveur,
  /// `horloge() + ecartServeur`.
  final DateTime Function() horloge;

  /// Revue adverse (03/12/2026, point 1) : l'ecart entre l'heure du serveur et
  /// celle de l'appareil, mesure par l'ancre serveur
  /// (`AncreHorlogeServeur`, comme les cartes). [ouvertureUtc] est une heure
  /// du serveur : un appareil en avance de 3 minutes dirait « ouverte » trop
  /// tot, un appareil en retard ferait rater le debut.
  final Duration ecartServeur;

  /// Faux tant que l'ecart n'est pas (re)mesure : « Rejoindre la salle » ne
  /// s'affiche pas, meme si l'heure semble passee. Apres un refus
  /// `pas_encore_ouverte` recu alors que l'ecran se croyait ouvert, la salle
  /// remesure l'ecart avant de reproposer le bouton : aucune boucle de
  /// demandes de jeton.
  final bool heureSure;

  /// Toutes les combien les conseils tournent.
  static const Duration rythmeConseils = Duration(seconds: 15);

  /// Toutes les combien « dans N min » se recompte.
  static const Duration rythmeMinutes = Duration(seconds: 20);

  @override
  ConsumerState<AvantSalle> createState() => EtatAvantSalle();
}

/// L'etat de l'avant-salle (public pour les tests).
class EtatAvantSalle extends ConsumerState<AvantSalle> {
  Timer? _ouvertureMinuteur;
  Timer? _minutes;
  Timer? _conseils;
  bool _ouverte = false;
  int _conseil = 0;

  EtatEssai _essai = EtatEssai.repos;
  PistesEssai? _pistes;
  List<AppareilEssai> _appareils = const <AppareilEssai>[];

  /// L'ouverture de l'essai en cours, attendue avant d'entrer : des pistes
  /// qui arriveraient apres l'entree garderaient la camera allumee.
  Future<void>? _ouvertureEssai;

  /// Au retour au premier plan, l'heure est relue : un appareil mis en veille
  /// peut avoir laisse passer l'ouverture sans que le minuteur ait tire.
  late final AppLifecycleListener _cycle;

  @override
  void initState() {
    super.initState();
    _cycle = AppLifecycleListener(
      onResume: () {
        if (mounted) setState(_armer);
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
        oldWidget.ecartServeur != widget.ecartServeur) {
      _armer();
    }
  }

  /// L'instant du serveur : l'heure de l'appareil, corrigee de l'ecart mesure.
  DateTime _maintenant() => widget.horloge().toUtc().add(widget.ecartServeur);

  /// La salle est ouverte ET l'heure est sure : le bouton peut s'afficher.
  bool get _ouverteSure => _ouverte && widget.heureSure;

  /// Un seul minuteur jusqu'a l'ouverture ; un second recompte les minutes.
  void _armer() {
    _ouvertureMinuteur?.cancel();
    _minutes?.cancel();
    final Duration reste = widget.ouvertureUtc.difference(_maintenant());
    _ouverte = reste <= Duration.zero;
    if (_ouverte) return;
    _ouvertureMinuteur = Timer(reste, () {
      _minutes?.cancel();
      if (mounted) setState(() => _ouverte = true);
    });
    _minutes = Timer.periodic(AvantSalle.rythmeMinutes, (Timer m) {
      if (!mounted) return;
      // L'heure est relue a chaque recompte : un saut d'horloge (veille,
      // reglage) ouvre la classe sans attendre le premier minuteur.
      final Duration reste = widget.ouvertureUtc.difference(_maintenant());
      if (reste <= Duration.zero) {
        m.cancel();
        _ouvertureMinuteur?.cancel();
        setState(() => _ouverte = true);
      } else {
        setState(() {});
      }
    });
  }

  void _conseilSuivant() {
    _conseil = (_conseil + 1) % conseilsAvantSalle().length;
  }

  Future<void> _ouvrirEssai({String? cameraId, String? microId}) {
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
    _minutes?.cancel();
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
                    widget.testerMateriel
                        ? t.avantSalle.intro
                        : t.avantSalle.introSansEssai,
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
          if (!_ouverteSure) ...<Widget>[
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
              t.avantSalle.horsLigne,
              key: const ValueKey<String>('avant-salle-hors-ligne'),
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ],
          if (_ouverteSure) ...<Widget>[
            Ecart.vLg,
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: IntrinsicWidth(
                child: ActionPrincipale(
                  key: const ValueKey<String>('avant-salle-rejoindre'),
                  libelle: t.avantSalle.rejoindre,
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
        t.avantSalle.essaiTitre,
        style: palette.inkStrong.applyTo(
          textes.titleSmall ?? const TextStyle(),
        ),
      ),
      Ecart.vMd,
    ];
    switch (_essai) {
      case EtatEssai.repos:
        lignes.addAll(<Widget>[
          Text(t.avantSalle.essaiRien, style: corps),
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: IntrinsicWidth(
              child: ActionPrincipale(
                key: const ValueKey<String>('avant-salle-essayer'),
                libelle: t.avantSalle.essayer,
                // Un seul bouton plein a l'ecran (K-56), et c'est « Rejoindre
                // la salle » : l'essai reste une action secondaire.
                niveau: NiveauAction.secondaire,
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
              _essai == EtatEssai.refus
                  ? t.avantSalle.essaiRefus
                  : t.avantSalle.essaiAucunMicro,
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
                color: palette.surfaceSunken.background,
                child:
                    apercu ??
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Text(
                          t.avantSalle.cameraAucune,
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
          Ecart.vLg,
          Text(t.avantSalle.microTitre, style: corps),
          Ecart.vSm,
          _NiveauMicro(niveau: pistes!.niveau),
          Ecart.vXs,
          Text(t.avantSalle.microParlez, style: discret),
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

  /// Praxis et ses conseils, qui tournent.
  Widget _praxis(TextTheme textes, AppPalette palette) {
    final List<String> conseils = conseilsAvantSalle();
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
  const _NiveauMicro({required this.niveau});

  final ValueListenable<double> niveau;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Semantics(
      label: t.avantSalle.microTitre,
      child: ClipRRect(
        borderRadius: AppRadius.arrondiXs,
        child: SizedBox(
          height: AppSpacing.sm,
          child: ColoredBox(
            color: palette.surfaceSunken.background,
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
