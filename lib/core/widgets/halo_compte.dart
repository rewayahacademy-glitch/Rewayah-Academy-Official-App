// Etape 2a : le halo du cercle Compte de la barre flottante, et la feuille « En
// ce moment ».
//
// Le halo est une lumiere qui rayonne autour du cercle, comme une lampe (pas un
// anneau). Elle tourne quelques fois, puis reste en lueur fixe (WCAG 2.2.2) ;
// sous mouvement reduit, la lueur fixe d'emblee. Persistance : la lueur ne
// s'eteint jamais tant que la situation dure ; la rotation (ses quelques tours,
// jamais infinie) se rejoue a chaque ouverture de l'application, a chaque
// retour au premier plan et a chaque apparition d'un ecran. Un seul halo a la
// fois, le plus prioritaire l'emporte : Urgent, puis la salle ouverte, puis
// Nouveau. La salle ouverte : un halo vert qui respire, lu dans le calcul
// unique « salle rejoignable » (tuteur et enseignant).
//
// Jamais la couleur seule : la vitesse (rapide, un seul tour), la pastille
// d'icone de 18 sur le bord, et le nom lu (« Compte, une alerte urgente »).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../accessibilite/effacement_barre_basse.dart' show SansBarreBasse;
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_mouvement.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'action_principale.dart';
import 'app_bottom_sheet.dart';
import 'halo_lumiere.dart';
import 'lien_fleche.dart';
import 'offline_banner.dart' show PendantLaCoupure;

export 'halo_lumiere.dart' show NatureHalo;

/// L'etat du halo du cercle Compte : calcule une fois, hors du widget, par une
/// fonction pure de la source (`haloDepuisNotifications`), jamais deduit d'un
/// role.
@immutable
class EtatHaloCompte {
  /// Une alerte urgente : [titre] et [detail] sont ceux de la notification,
  /// deja rediges par le serveur ; [chemin] ouvre l'alerte.
  EtatHaloCompte.urgent({
    required this.titre,
    required this.chemin,
    this.detail,
  }) : _sorte = _SorteCercle.urgent,
       nombre = null,
       idsNonLus = const <String>{},
       action = t.nav.halo.ouvrirAlerte,
       agir = null;

  /// La salle est ouverte : [action] est le mot du bouton (« Rejoindre la
  /// salle avec Yasmine », « Rejoindre la salle ») et [agir] le geste de
  /// l'ecran qui sait entrer (le meme que son bouton) ; [chemin] est l'ecran
  /// de ce bouton, lu si le geste manque.
  ///
  /// C1-FENETRE : de T-20 a T-5, seule l'avant-salle est ouverte ; aucun
  /// halo de la salle ne s'allume (`halo_salle.dart` rend `null`). Ce halo
  /// dit toujours « la salle est ouverte ».
  EtatHaloCompte.salle({
    required this.action,
    required this.chemin,
    required void Function(BuildContext contexte) this.agir,
    this.detail,
  }) : _sorte = _SorteCercle.salle,
       titre = t.classe.entree.annonce.fenetreOuverte,
       nombre = null,
       idsNonLus = const <String>{};

  /// [nombre] nouveautes a lire ; [chemin] ouvre les notifications.
  EtatHaloCompte.nouveau({
    required int this.nombre,
    required this.chemin,
    this.idsNonLus = const <String>{},
  }) : _sorte = _SorteCercle.nouveau,
       titre = t.nav.halo.nouveauTitre(n: nombre, nombre: nombre),
       detail = null,
       action = t.nav.halo.lire,
       agir = null;

  // Le cercle Compte ne porte que trois sortes de lumiere : « a preparer » est
  // une lumiere d'ecran, impossible a construire ici.
  final _SorteCercle _sorte;

  /// Ce que le halo signale.
  NatureHalo get nature => _sorte.nature;

  /// Le titre de la feuille « En ce moment ».
  final String titre;

  /// La ligne sous le titre, ou `null`.
  final String? detail;

  /// Le mot du bouton plein de la feuille.
  final String action;

  /// Le chemin interne que le bouton plein ouvre.
  final String chemin;

  /// Le geste du bouton plein quand il n'est pas un chemin (entrer dans la
  /// salle, avec son billet), ou `null`.
  final void Function(BuildContext contexte)? agir;

  /// Le nombre de nouveautes, pour [NatureHalo.nouveau].
  final int? nombre;

  /// Le toucher du cercle a-t-il deux destinations reelles ? Seul ce cas ouvre
  /// la feuille « En ce moment » :
  ///
  /// - une alerte urgente reste allumee tant que la situation dure : le cercle
  /// mene a l'alerte ET au Compte, qui sinon serait inaccessible au telephone.
  /// La feuille : l'alerte d'abord, puis « Mon compte » ;
  /// - une ou plusieurs nouveautes : une seule destination (la page des
  /// notifications) ; le toucher les marque vues, le halo s'eteint, et le
  /// toucher suivant ouvre le Compte ;
  /// - la salle ouverte reste allumee toute la seance, comme l'alerte : le
  /// cercle mene a la salle ET au Compte. La feuille : « Rejoindre la salle »
  /// d'abord, puis « Mon compte ». On entre toujours en un toucher par la carte
  /// de la seance sur l'accueil.
  bool get plusieursDestinations =>
      _sorte == _SorteCercle.urgent || _sorte == _SorteCercle.salle;

  /// Les notifications non lues que ce halo signale, pour [NatureHalo.nouveau]
  /// : toucher le cercle les marque vues, et le halo « Nouveau » s'eteint
  /// jusqu'a la prochaine nouveaute. Urgent reste allume tant que la situation
  /// dure.
  final Set<String> idsNonLus;

  /// La lumiere de cet etat (seule exception au branding, 09/11).
  AppHaloColor get couleurs => nature.couleurs;

  /// L'icone de la pastille.
  IconData get icone => switch (_sorte) {
    _SorteCercle.urgent => AppIcons.avertissement.actif,
    _SorteCercle.salle => AppIcons.camera.actif,
    _SorteCercle.nouveau => AppIcons.notifications.actif,
  };

  /// Le mot court ecrit sous « Compte » dans la tuile du Mode Accessibilite.
  String get motCourt => switch (_sorte) {
    _SorteCercle.urgent => t.nav.halo.urgentMot,
    _SorteCercle.salle => t.tc.groupe.temps.salleOuverteCourt,
    _SorteCercle.nouveau => t.nav.halo.nouveauMot,
  };

  /// Le nom lu du cercle : [compte] (« Compte », « Profil »...) et l'etat.
  String nomAccessible(String compte) => switch (_sorte) {
    _SorteCercle.urgent => t.nav.halo.urgentNom(compte: compte),
    _SorteCercle.salle => t.nav.halo.salleNom(compte: compte),
    _SorteCercle.nouveau => t.nav.halo.nouveauNom(
      n: nombre ?? 0,
      compte: compte,
      nombre: nombre ?? 0,
    ),
  };

  /// La duree d'un tour de lumiere.
  Duration get dureeTour => nature.dureeTour;

  /// Le nombre de tours avant la lumiere fixe.
  int get tours => nature.tours;

  @override
  bool operator ==(Object other) =>
      other is EtatHaloCompte &&
      other.nature == nature &&
      other.titre == titre &&
      other.detail == detail &&
      other.chemin == chemin &&
      other.nombre == nombre;

  @override
  int get hashCode => Object.hash(nature, titre, detail, chemin, nombre);
}

/// Le nom lu du cercle Compte, partout ou il est : [compte] (« Compte »,
/// « Profil »...), et ce qu'il porte ; un evenement d'abord, sinon la coupure du
/// reseau.
String nomLuDuCompte(
  String compte, {
  required EtatHaloCompte? etat,
  required bool coupe,
}) =>
    etat?.nomAccessible(compte) ??
    (coupe
        ? t.com.messages.entete.avecAttention(
            entete: compte,
            attention: t.commun.etats.horsLigne.titre,
          )
        : compte);

/// Le halo autour d'un cercle de [diametre] : la lumiere qui tourne puis la
/// lueur fixe, la pastille d'etat sur le bord (cote fin, a gauche en arabe), et
/// le retournement unique de [child] vers l'icone d'etat. Sans [etat], [child]
/// seul, et l'icone « hors ligne » tant que le reseau est coupe.
///
/// Purement visuel : le nom lu est porte par le bouton qui l'entoure. Le halo
/// ne retarde jamais un toucher : il ne recoit aucun geste.
class HaloCompte extends StatefulWidget {
  /// Cree le halo.
  const HaloCompte({
    required this.etat,
    required this.diametre,
    required this.child,
    this.apparition,
    this.avecPastille = true,
    super.key,
  });

  /// Faux quand le conteneur pose lui-meme la pastille au premier plan (le
  /// cercle Compte de la barre, `CercleSelectionnable.pastille`).
  final bool avecPastille;

  /// Ce qui fait rejouer la rotation quand il change : l'ecran affiche (la
  /// destination ouverte). La rotation se rejoue aussi a chaque retour de
  /// l'application au premier plan, et a la construction du halo (ouverture
  /// de l'application, barre qui revient apres une tache focalisee).
  final Object? apparition;

  /// La cle de la pastille d'etat (tests).
  static const Key pastilleKey = ValueKey<String>('halo-compte-pastille');

  /// La cle de la pastille de l'engrenage (tests).
  static const Key pastilleReglagesKey = ValueKey<String>(
    'halo-compte-pastille-reglages',
  );

  /// La cle de la lumiere qui tourne (tests) : celle de [HaloLumiere].
  static const Key lumiereKey = HaloLumiere.lumiereKey;

  /// La cle de la lueur fixe (tests) : celle de [HaloLumiere].
  static const Key lueurKey = HaloLumiere.lueurKey;

  /// Diametre de la pastille d'etat, cerclage compris.
  ///
  /// C7-BUGS 3 : a 18, le cerclage de 2 laissait un disque de 14 pour une icone
  /// de 12, un seul point de couleur autour : la bordure touchait la cloche. A
  /// 22, trois points de couleur entourent l'icone.
  static const double diametrePastille = 22;

  /// Le debord de la pastille hors de la boite du cercle : son centre se pose
  /// sur le bord du cercle (comme un badge), au lieu de couvrir le visage et
  /// le contour de la photo.
  static const double debordPastille = AppSpacing.xs;

  /// Le cerclage de la pastille, de la couleur de la surface : il la detache
  /// de la photo.
  static const double epaisseurCerclage = 2;

  /// Portee de la lumiere au-dela du bord du cercle : bornee, elle ne deborde
  /// pas sur l'onglet voisin (8 d'ecart et le bord de la pilule).
  static const double portee = HaloLumiere.portee;

  /// L'etat signale, ou `null` : aucun halo.
  final EtatHaloCompte? etat;

  /// Le diametre du cercle entoure.
  final double diametre;

  /// Le cercle (la photo ou l'initiale).
  final Widget child;

  @override
  State<HaloCompte> createState() => _EtatHaloCompte();
}

class _EtatHaloCompte extends State<HaloCompte>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  AnimationController? _retournement;
  bool _reduit = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    // Retour au premier plan : la personne regarde, la lumiere tourne.
    if (etat == AppLifecycleState.resumed) _rejouer();
  }

  void _rejouer() {
    if (!mounted) return;
    setState(() {
      _arreter();
      if (!_reduit) _demarrer(widget.etat);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool reduit = AppMouvement.mouvementReduit(context);
    if (reduit != _reduit) {
      _reduit = reduit;
      if (reduit) _arreter();
    }
    if (_retournement == null && !_reduit) _demarrer(widget.etat);
  }

  @override
  void didUpdateWidget(HaloCompte ancien) {
    super.didUpdateWidget(ancien);
    // Un nouvel etat (ou une autre nature) rejoue la lumiere ; le meme etat,
    // reconstruit, ne la relance pas.
    // Un autre ecran qui apparait rejoue aussi la rotation (jamais infinie).
    if (ancien.etat?.nature != widget.etat?.nature ||
        ancien.apparition != widget.apparition) {
      _arreter();
      if (!_reduit) _demarrer(widget.etat);
    }
  }

  void _demarrer(EtatHaloCompte? etat) {
    if (etat == null) return;
    _retournement = AnimationController(
      vsync: this,
      duration: AppMouvement.retournementHalo,
    )..forward();
  }

  void _arreter() {
    _retournement?.dispose();
    _retournement = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _arreter();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final EtatHaloCompte? etat = widget.etat;
    if (etat == null && !widget.avecPastille) return widget.child;
    final double d = widget.diametre;
    final AnimationController? retournement = _retournement;
    return SizedBox.square(
      dimension: d,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: <Widget>[
          // La lumiere : elle tourne, puis la lueur fixe la remplace
          // (HaloLumiere, un seul composant du core, arbitre par ecran).
          if (etat != null)
            HaloLumiere(
              nature: etat.nature,
              taille: Size.square(d),
              apparition: widget.apparition,
            ),
          if (etat == null || retournement == null)
            widget.child
          else
            AnimatedBuilder(
              animation: retournement,
              builder: (BuildContext _, Widget? photo) =>
                  _retourne(etat, retournement.value, photo!, d),
              child: widget.child,
            ),
          if (widget.avecPastille)
            PositionedDirectional(
              end: -HaloCompte.debordPastille,
              bottom: -HaloCompte.debordPastille,
              child: etat == null
                  ? const PastilleHaloCompte.coupure()
                  : PastilleHaloCompte(etat: etat),
            ),
        ],
      ),
    );
  }

  /// Le retournement unique : la photo se tourne vers l'icone d'etat, puis
  /// revient.
  static Widget _retourne(
    EtatHaloCompte etat,
    double t,
    Widget photo,
    double diametre,
  ) {
    final double angle = math.sin(math.pi * t) * math.pi;
    final bool dos = angle > math.pi / 2;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.001)
        ..rotateY(dos ? angle - math.pi : angle),
      child: dos ? _Dos(etat: etat, diametre: diametre) : photo,
    );
  }
}

/// Le dos du cercle pendant le retournement : l'icone d'etat.
class _Dos extends StatelessWidget {
  const _Dos({required this.etat, required this.diametre});

  final EtatHaloCompte etat;
  final double diametre;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: etat.couleurs.pastille.decoration(
      borderRadius: BorderRadius.circular(diametre / 2),
    ),
    child: SizedBox.square(
      dimension: diametre,
      child: Center(
        child: IconTheme(
          data: IconThemeData(
            color: etat.couleurs.pastille.onBackground,
            size: diametre / 2,
          ),
          child: Icon(etat.icone),
        ),
      ),
    ),
  );
}

/// La pastille d'etat de 18, sur le bord du cercle, comme un badge.
class _Pastille extends StatelessWidget {
  const _Pastille({
    required this.etat,
    required this.cerclage,
    this.horsLigne = false,
  });

  /// L'etat signale ; `null` : l'engrenage des reglages, sur une pastille
  /// neutre.
  final EtatHaloCompte? etat;
  final AppColorPair cerclage;

  final bool horsLigne;

  @override
  Widget build(BuildContext context) {
    final EtatHaloCompte? e = etat;
    // L'engrenage a la meme pastille pleine qu'un evenement : un disque
    // plein (ici neutre, `surfaceInverse`) et l'icone pleine de 16.
    final AppColorPair fond = e == null
        ? AppPalette.of(context).surfaceInverse
        : e.couleurs.pastille;
    return DecoratedBox(
      key: e == null ? HaloCompte.pastilleReglagesKey : HaloCompte.pastilleKey,
      decoration: BoxDecoration(
        color: fond.background,
        shape: BoxShape.circle,
        border: Border.fromBorderSide(
          BorderSide(
            color: cerclage.background,
            width: HaloCompte.epaisseurCerclage,
          ),
        ),
      ),
      child: SizedBox.square(
        dimension: HaloCompte.diametrePastille,
        child: Center(
          child: IconTheme(
            data: IconThemeData(color: fond.onBackground, size: AppSpacing.md),
            child: Icon(
              e != null
                  ? e.icone
                  : horsLigne
                  ? AppIcons.horsLigne.actif
                  : AppIcons.reglages.actif,
            ),
          ),
        ),
      ),
    );
  }
}

/// La pastille d'etat posee dans un coin de la tuile Compte du Mode
/// Accessibilite (aucune lumiere qui tourne : une lueur fixe sur le
/// contour, decision du directeur du 09/11).
class PastilleHaloCompte extends StatelessWidget {
  /// Cree la pastille.
  const PastilleHaloCompte({required EtatHaloCompte this.etat, super.key})
    : _engrenage = false;

  /// Sans evenement, l'engrenage des reglages, en permanence, dit que le cercle
  /// abrite aussi le compte et les reglages. Un evenement prend sa place ;
  /// aucune alternance automatique.
  const PastilleHaloCompte.reglages({super.key})
    : etat = null,
      _engrenage = true;

  /// Pour un compte sans engrenage (la colonne de la tablette et de
  /// l'ordinateur, la tuile du Mode Accessibilite, la barre du haut de la
  /// direction) : l'icone « hors ligne » tant que le reseau est coupe, sinon
  /// rien.
  const PastilleHaloCompte.coupure({super.key})
    : etat = null,
      _engrenage = false;

  /// L'etat signale, ou `null`.
  final EtatHaloCompte? etat;

  /// Sans etat ni coupure, l'engrenage.
  final bool _engrenage;

  @override
  Widget build(BuildContext context) {
    final AppColorPair cerclage = AppPalette.of(context).surfaceRaised;
    if (etat != null) return _Pastille(etat: etat, cerclage: cerclage);
    return PendantLaCoupure(
      builder: (BuildContext _, bool coupe) => coupe || _engrenage
          ? _Pastille(etat: null, cerclage: cerclage, horsLigne: coupe)
          : const SizedBox.shrink(),
    );
  }
}

/// La feuille « En ce moment », ouverte au toucher du cercle Compte quand un
/// halo est actif : l'action (ouvrir l'alerte, lire) en seul bouton plein
/// (K-56), et dessous « Mon compte ». Sans halo, le toucher ouvre directement
/// le Compte. La feuille est courte et ne defile pas ; Echap la ferme et rend
/// le focus au cercle (`AppBottomSheet`).
Future<void> ouvrirFeuilleEnCeMoment(
  BuildContext context, {
  required EtatHaloCompte etat,
  required String cheminCompte,
  required void Function(String chemin) onAller,
}) async {
  final String? aller = await AppBottomSheet.ouvrir<String>(
    context,
    titre: t.nav.halo.enCeMoment,
    constructeur: (BuildContext contexte) => _CorpsEnCeMoment(etat: etat),
    actions: (BuildContext contexte) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ActionPrincipale(
          libelle: etat.action,
          onPress: () =>
              Navigator.of(contexte)
                  .pop(etat.agir == null ? etat.chemin : _agirIci),
        ),
        Ecart.vMd,
        LienFleche(
          libelle: t.nav.halo.monCompte,
          onPress: () => Navigator.of(contexte).pop(cheminCompte),
        ),
      ],
    ),
  );
  if (aller == _agirIci) {
    // Le geste de l'ecran qui sait entrer, apres la fermeture de la feuille.
    if (context.mounted) etat.agir?.call(context);
  } else if (aller != null) {
    onAller(aller);
  }
}

/// Le toucher d'un halo, partout ou il apparait (cercle Compte de la barre du
/// bas et du rail, menu du pied du panneau). Consigne 34 du pilote
/// (C7-BUGS 3, directeur, 01/12/2026 : le halo « ne mene nulle part ») :
///
/// - une seule destination (une ou plusieurs nouveautes, qui menent toutes a
///   la page des notifications) : on y va tout droit, sans feuille
///   ([allerAuHalo]). Arbitrage du pilote du 03/12 : « 2 nouveautes a lire »
///   ne passe plus par une feuille d'une seule ligne ;
/// - deux destinations ([EtatHaloCompte.plusieursDestinations] : l'alerte
///   urgente ou la salle ouverte, et le Compte) : la feuille « En ce
///   moment », l'alerte ou la salle d'abord.
void toucherHalo(
  BuildContext context, {
  required EtatHaloCompte etat,
  required String cheminCompte,
  required void Function(String chemin) onAller,
}) {
  if (!etat.plusieursDestinations) {
    allerAuHalo(context, etat: etat, onAller: onAller);
    return;
  }
  unawaited(
    ouvrirFeuilleEnCeMoment(
      context,
      etat: etat,
      cheminCompte: cheminCompte,
      onAller: onAller,
    ),
  );
}

/// Va tout droit a ce que le halo signale : son geste ([EtatHaloCompte.agir],
/// entrer dans la salle), sinon son chemin. Le menu du pied de la colonne
/// (ordinateur) l'emploie directement : le Compte y est deja une entree du
/// menu, la feuille n'y ajouterait rien.
void allerAuHalo(
  BuildContext context, {
  required EtatHaloCompte etat,
  required void Function(String chemin) onAller,
}) {
  final void Function(BuildContext contexte)? agir = etat.agir;
  if (agir != null) {
    agir(context);
  } else {
    onAller(etat.chemin);
  }
}

/// Ce que la feuille rend quand son bouton est un geste et non un chemin (un
/// chemin interne commence toujours par « / »).
const String _agirIci = 'agir';

class _CorpsEnCeMoment extends StatelessWidget {
  const _CorpsEnCeMoment({required this.etat});

  final EtatHaloCompte etat;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String? detail = etat.detail;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ExcludeSemantics(
          child: _Dos(etat: etat, diametre: AppSpacing.section),
        ),
        Ecart.hMd,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                etat.titre,
                style: palette.inkStrong.applyTo(
                  AppTypography.graisse(
                    textes.titleMedium ?? const TextStyle(),
                    FontWeight.w700,
                  ),
                ),
              ),
              if (detail != null && detail.isNotEmpty) ...<Widget>[
                Ecart.vXs,
                Text(
                  detail,
                  style: palette.inkMuted.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Les lumieres que le cercle Compte peut porter : urgent, salle ouverte,
/// nouveau. « A preparer » n'en fait pas partie (lumiere d'ecran).
enum _SorteCercle {
  urgent(NatureHalo.urgent),
  salle(NatureHalo.salle),
  nouveau(NatureHalo.nouveau);

  const _SorteCercle(this.nature);

  final NatureHalo nature;
}

/// La salle ouverte, dite a la page quand la barre du bas s'efface.
///
/// Un livre ou un jeu prend tout le telephone : le rond du Compte, qui porte la
/// lumiere verte, n'y est plus. `NavShell` transmet son halo, et la fleche de
/// retour de la page (`DisqueRetour`, seul chemin vers ce rond) s'allume a sa
/// place : rien ne se pousse, rien ne se couvre. Nulle part ailleurs : sur une
/// page qui garde sa barre, le rond suffit.
class SalleOuverteSurLaPage extends InheritedWidget {
  /// Transmet [halo] a la page.
  const SalleOuverteSurLaPage({
    required this.halo,
    required super.child,
    super.key,
  });

  /// Le halo du cercle Compte, ou `null`.
  final EtatHaloCompte? halo;

  /// Le halo de la salle ouverte, pour une page sans barre du bas ; `null` : la
  /// salle est fermee, la barre est la, ou il n'y a pas de barre ici.
  static EtatHaloCompte? de(BuildContext context) {
    if (context.findAncestorWidgetOfExactType<SansBarreBasse>() == null) {
      return null;
    }
    final EtatHaloCompte? halo = context
        .dependOnInheritedWidgetOfExactType<SalleOuverteSurLaPage>()
        ?.halo;
    return halo?.nature == NatureHalo.salle ? halo : null;
  }

  @override
  bool updateShouldNotify(SalleOuverteSurLaPage ancien) => halo != ancien.halo;
}
