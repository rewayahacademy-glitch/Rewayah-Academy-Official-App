// Telephone couche, l'enseignant devant le tableau ou une page (directeur,
// 25/12/2026 : « le probleme c'est son affichage, tellement bordelique, tout
// s'affiche dans tous les sens sans aucun ordre logique »). Une bande etroite
// de chaque cote, rien sur le tableau : ici, celle de l'ecriture, et elle
// seule. Stylo, Surligneur, Gomme, le trait (couleur et epaisseur derriere un
// seul bouton), Annuler, Tout effacer. Les memes boutons, les memes cles et les
// memes gestes que la palette du tableau ([PaletteTableau]).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/tc_outils/annotation_layer.dart';
import '../../core/tc_outils/couleur_intention.dart';
import '../../core/tc_outils/etat_outils.dart';
import '../../core/tc_outils/libelles_outils.dart';
import '../../core/tc_outils/port_dock_hote.dart' show OutilDock;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bouton_couleur.dart';
import '../../core/widgets/bouton_icone.dart';
import '../../core/widgets/controle_segmente.dart';
import 'barre_outils_salle.dart';
import 'ecriture_seance.dart';
import 'vue_seance.dart';

/// La largeur d'une bande de cote : la cible, et sa marge.
const double largeurBandeCouchee = AppTouchTarget.standard + 2 * AppSpacing.xs;

/// Les cases d'une bande : autant de chaque cote, elles se repondent.
const int casesBandeCouchee = 6;

/// Vrai : six cases n'entrent pas dans [hauteur] (un telephone couche dans un
/// navigateur, sa barre d'adresse affichee). Chaque bande passe a cinq cases :
/// « Tout effacer » entre dans la carte du trait, la case du recitant s'en va.
/// Rien n'est coupe, aucune cible ne retrecit.
bool bandeCoucheeCourte(double hauteur) =>
    hauteur < 2 * AppSpacing.xs + casesBandeCouchee * AppTouchTarget.standard;

/// L'ecart entre les cases d'une bande haute de [hauteur] : le leur, ou moins
/// quand la hauteur manque. La cible, elle, ne retrecit jamais.
double ecartBandeCouchee(double hauteur) {
  final int cases = bandeCoucheeCourte(hauteur)
      ? casesBandeCouchee - 1
      : casesBandeCouchee;
  return ((hauteur - 2 * AppSpacing.xs - cases * AppTouchTarget.standard) /
          (cases - 1))
      .clamp(0, AppSpacing.sm);
}

/// Le fond d'une bande : la surface et le filet de la barre de l'appel.
class FondBandeCouchee extends StatelessWidget {
  /// Cree le fond.
  const FondBandeCouchee({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return DecoratedBox(
      decoration: palette.surfaceRaised.decoration(
        borderRadius: AppRadius.arrondiLg,
        side: palette.borderHairline.asBorderSide(),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: child,
      ),
    );
  }
}

/// La bande de l'ecriture.
class BandeEcriture extends ConsumerWidget {
  /// Cree la bande ; [hauteur] : la place qu'elle a.
  const BandeEcriture({
    required this.vue,
    required this.hauteur,
    required this.traitOuvert,
    required this.onTrait,
    this.enRangee = false,
    super.key = cle,
  });

  /// La cle de la bande.
  static const Key cle = ValueKey<String>('bande-ecriture');

  /// Le bouton de la couleur et de l'epaisseur.
  static const Key cleTrait = ValueKey<String>('bande-ecriture-trait');

  final VueSeance vue;

  /// La place des cases bout a bout : la hauteur d'une bande de cote, ou la
  /// largeur d'une rangee ([enRangee]).
  final double hauteur;

  /// Telephone debout : les memes outils, dans le meme ordre, en une rangee
  /// sous le tableau ou la page.
  final bool enRangee;

  /// La petite carte du trait est ouverte, et le bouton qui l'ouvre.
  final bool traitOuvert;
  final VoidCallback onTrait;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final EtatOutils etat = ref.watch(etatOutilsProvider);
    final ControleurOutils controleur = ref.read(etatOutilsProvider.notifier);
    final bool ecrit = etat.styletArme;

    void choisir(OutilTrait outil) {
      // Devant une page, retoucher l'outil tenu le repose : la page se lit et
      // se tourne de nouveau. Le tableau, lui, ne sert qu'a ecrire.
      if (ecrit && etat.outilTrait == outil && !vue.tableauOuvert) {
        controleur.relacherOutil();
        return;
      }
      if (!ecrit) controleur.choisirOutil(OutilDock.stylet);
      controleur.choisirOutilTrait(outil);
    }

    Widget bouton({
      required String nom,
      required AppIcon icone,
      required String libelle,
      required VoidCallback onPress,
      bool? retenu,
    }) => BoutonIcone(
      key: ValueKey<String>('palette-tableau-$nom'),
      forme: FormeBoutonIcone.appel,
      icone: icone,
      tonAppel: retenu ?? false ? TonAppel.ouvert : TonAppel.actif,
      diametre: AppTouchTarget.standard,
      libelle: libelle,
      infobulle: libelle,
      selectionne: retenu,
      onPress: onPress,
    );

    final CouleurFranche? franche = etat.couleur;
    final List<Widget> boutons = <Widget>[
      for (final OutilTrait outil in vue.outilsEcriture)
        bouton(
          nom: outil.name,
          icone: switch (outil) {
            OutilTrait.stylet => AppIcons.stylet,
            OutilTrait.surligneur => AppIcons.surligneur,
            OutilTrait.gomme => AppIcons.gomme,
          },
          libelle: libelleOutilTrait(outil),
          retenu: ecrit && etat.outilTrait == outil,
          onPress: () => choisir(outil),
        ),
      BoutonCouleur(
        key: cleTrait,
        encre: franche == null
            ? CouleurIntention.encre(palette, etat.intention).encre
            : encreFranche(franche, sombre: palette.estSombre).encre,
        libelle:
            '${t.salle.seance.ecriture.couleur}, '
            '${t.salle.seance.ecriture.epaisseur}',
        retenue: traitOuvert,
        onPress: onTrait,
      ),
      bouton(
        nom: 'annuler',
        icone: AppIcons.annuler,
        libelle: t.tc.outils.trait.annuler,
        onPress: () => unawaited(annulerSurLaSurface(ref, vue)),
      ),
      if (enRangee || !bandeCoucheeCourte(hauteur))
        bouton(
          nom: 'effacer',
          icone: AppIcons.toutEffacer,
          libelle: t.salle.seance.ecriture.toutEffacer,
          onPress: () => unawaited(toutEffacerSurLaSurface(ref, vue)),
        ),
    ];
    return Semantics(
      container: true,
      label: t.salle.seance.ecriture.palette,
      child: FondBandeCouchee(
        child: Flex(
          direction: enRangee ? Axis.horizontal : Axis.vertical,
          mainAxisSize: MainAxisSize.min,
          spacing: ecartBandeCouchee(hauteur),
          children: boutons,
        ),
      ),
    );
  }
}

/// La petite carte du trait : les dix couleurs et les trois epaisseurs. Elle se
/// referme apres un choix ([onChoisi]).
class CarteTrait extends ConsumerWidget {
  /// Cree la carte.
  const CarteTrait({required this.onChoisi, this.onEffacer, super.key = cle});

  /// La cle de la carte.
  static const Key cle = ValueKey<String>('carte-trait');

  final VoidCallback onChoisi;

  /// « Tout effacer », quand la bande n'a pas la place de le porter
  /// ([bandeCoucheeCourte]).
  final VoidCallback? onEffacer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final EtatOutils etat = ref.watch(etatOutilsProvider);
    final ControleurOutils controleur = ref.read(etatOutilsProvider.notifier);
    // Choisir une couleur ou une epaisseur, c'est vouloir tracer : la gomme
    // cede la place au stylo.
    void armer() {
      if (!etat.styletArme) controleur.choisirOutil(OutilDock.stylet);
      if (etat.outilTrait == OutilTrait.gomme) {
        controleur.choisirOutilTrait(OutilTrait.stylet);
      }
      onChoisi();
    }

    return Material(
      type: MaterialType.transparency,
      child: FondBandeCouchee(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Flexible(
                child: SizedBox(
                  width: largeurPaletteEcriture,
                  // Peu de hauteur et texte agrandi : la carte defile plutot que de
                  // deborder.
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Semantics(
                          container: true,
                          label: t.salle.seance.ecriture.couleur,
                          // Choix de formulaire, pas un filtre : les dix couleurs du
                          // trait, par rangees de cinq.
                          child: Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: pastillesCouleurSalle(
                              context,
                              etat,
                              controleur,
                              armer,
                            ),
                          ),
                        ),
                        Ecart.vMd,
                        ControleSegmente<EpaisseurTrait>(
                          dense: true,
                          segments: <Segment<EpaisseurTrait>>[
                            for (final EpaisseurTrait e
                                in EpaisseurTrait.values)
                              Segment<EpaisseurTrait>(
                                valeur: e,
                                libelle: libelleEpaisseur(e),
                              ),
                          ],
                          valeur: etat.epaisseur,
                          onChange: (EpaisseurTrait e) {
                            controleur.choisirEpaisseur(e);
                            armer();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (onEffacer case final VoidCallback effacer) ...<Widget>[
                Ecart.hSm,
                BoutonIcone(
                  key: const ValueKey<String>('palette-tableau-effacer'),
                  forme: FormeBoutonIcone.appel,
                  icone: AppIcons.toutEffacer,
                  tonAppel: TonAppel.actif,
                  diametre: AppTouchTarget.standard,
                  libelle: t.salle.seance.ecriture.toutEffacer,
                  infobulle: t.salle.seance.ecriture.toutEffacer,
                  onPress: effacer,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Les places de l'enseignant, son telephone couche devant le tableau ou une
/// page : une bande au debut, la page au milieu, une bande a la fin. Rien ne
/// change de place quand il prend un outil, ecrit ou ouvre un menu.
@immutable
class PlacesCouchees {
  /// Calcule les places dans [ecran], hors de [zoneSure] et sous la ligne
  /// permanente, haute de [mention].
  factory PlacesCouchees({
    required Size ecran,
    required EdgeInsets zoneSure,
    required TextDirection sens,
    required double mention,
  }) {
    final bool rtl = sens == TextDirection.rtl;
    final double debut = math.max(
      rtl ? zoneSure.right : zoneSure.left,
      AppSpacing.xs,
    );
    final double fin = math.max(
      rtl ? zoneSure.left : zoneSure.right,
      AppSpacing.xs,
    );
    return PlacesCouchees._(
      debut: debut,
      fin: fin,
      haut: zoneSure.top + mention,
      bas: math.max(zoneSure.bottom, AppSpacing.sm),
      ecran: ecran,
      hautSur: math.max(zoneSure.top, AppSpacing.xs),
      basSur: math.max(zoneSure.bottom, AppSpacing.xs),
    );
  }

  const PlacesCouchees._({
    required this.debut,
    required this.fin,
    required this.haut,
    required this.bas,
    required this.ecran,
    required this.hautSur,
    required this.basSur,
  });

  /// Les marges de l'ecran autour des deux bandes.
  final double debut;
  final double fin;
  final double haut;
  final double bas;
  final Size ecran;

  /// Les memes marges, au plus pres du bord.
  final double hautSur;
  final double basSur;

  /// De chaque cote, ce que la page laisse a sa bande.
  double get debutPage => debut + largeurBandeCouchee + AppSpacing.sm;
  double get finPage => fin + largeurBandeCouchee + AppSpacing.sm;

  double get hauteur => math.max(0, ecran.height - haut - bas);

  /// La hauteur manque : les bandes prennent celle de l'ecran, la ligne
  /// permanente n'est qu'au-dessus de la page.
  bool get courte => bandeCoucheeCourte(hauteur);
  double get hautBande => courte ? hautSur : haut;
  double get basBande => courte ? basSur : bas;
  double get hauteurBande => math.max(0, ecran.height - hautBande - basBande);

  /// La place de la page ou du tableau.
  Size get page =>
      Size(math.max(0, ecran.width - debutPage - finPage), hauteur);
}
