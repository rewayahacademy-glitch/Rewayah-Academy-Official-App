// L'espace de travail adaptatif des communications (`ResponsiveWorkspaceShell`,
// spec section 20, section 23 « Responsive »).
//
// UN seul composant, pas trois ecrans mobile, tablette et bureau. Il se pose
// DANS la coquille du role (NavShell, AdminShell) : la navigation reste celle
// du role, l'espace ne rend que ses panneaux. Il compte donc la largeur qu'il
// recoit (LayoutBuilder), pas celle de la fenetre, mais la classe sur la grille
// unique du depot, `AppGabarit.classe` (600 / 840 / 1200) : aucun seuil
// parallele. Ses colonnes laterales ont la largeur de la barre laterale
// permanente (`AppGabarit.largeurBarreLaterale`).
//
// Mesure dans la vraie coquille : a 768 (rail 80, gouttieres 2 x 24), l'espace
// recoit 640, classe « moyenne » : deux colonnes (maitre-detail) ; a 1440
// (barre laterale, gouttieres 2 x 32), il recoit 1120, classe « etendue » :
// trois colonnes ; a 390, une.
//
// L'arbre ne change pas de forme quand le contexte se ferme, se rouvre ou que
// le nombre de colonnes change : le contenu garde son etat (brouillon du champ,
// position de lecture).
//
// - Une colonne : une surface a la fois (liste OU contenu) ; le contexte
// s'ouvre en feuille temporaire (`AppBottomSheet`). C'est aussi une tablette
// debout au texte agrandi, et un petit telephone couche : deux colonnes y
// seraient ecrasees.
// - Deux colonnes : liste et contenu (maitre-detail) ; sans liste, contenu et
// contexte ; le contexte qui n'a pas de place s'ouvre en feuille.
// - Trois colonnes : liste, contenu, contexte.
//
// Le panneau de contexte se ferme et se rouvre. Un panneau absent ou ferme ne
// laisse AUCUNE colonne vide : le contenu prend la place.
//
// La liste s'elargit avec la place recue, de 256 a 336, donc au moins 320 a
// 1440 ; deux colonnes voisines sont separees par un ecart de 24
// (`ecartColonnes`) puis le filet, et le contenu pose apres un filet est en
// retrait de 16 (`retraitFilet`) : rien ne touche le filet. L'espace porte ces
// ecarts ; les ecrans n'en ajoutent pas. Le contexte ne prend une colonne que
// si le contenu garde au moins `largeurContenuMin` ; sinon il s'ouvre en
// feuille. Une liste plus large que cette part (360 pour les conversations) se
// resserre sur une tablette debout : le contenu garde plus de place qu'elle, et
// ses lignes le savent (`listeResserree`) pour montrer les noms en entier.
//
// Avec `barreDansEntete`, le retour a la liste et l'ouverture du contexte ne
// forment plus une rangee a part au-dessus du contenu ; l'en-tete du contenu
// les pose dans sa propre rangee ([RangeeEnteteEspace]), et ils defilent avec
// lui quand il defile.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../theme/app_gabarit.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import 'app_bottom_sheet.dart';
import 'bouton_icone.dart';
import 'page_immersive.dart';

/// La surface montree quand une seule colonne tient.
enum SurfaceMobile {
  /// La liste (fils, canaux, publications).
  liste,

  /// Le contenu (fil, canal, publication).
  principal,
}

/// Le nombre de colonnes qu'une largeur donnee peut tenir.
///
/// Fonction pure, testee seule, sur la classe de largeur d'`AppGabarit` :
/// compacte, une colonne ; moyenne, deux ; etendue et large, trois. Au plus
/// bas de chaque classe, le contenu garde au moins 328 (840 - 2 x 256).
///
/// A deux colonnes, un texte agrandi ([echelle]) demande d'autant plus de place :
/// une surface a la fois vaut mieux que deux colonnes ecrasees. Dans un ecran,
/// passer par [EspaceTravailAdaptatif.colonnesDe].
int colonnesPour(double largeur, [double echelle = 1]) =>
    switch (AppGabarit.classe(largeur)) {
      ClasseLargeur.compacte => 1,
      ClasseLargeur.moyenne =>
        largeur / math.max(1, echelle) < AppGabarit.seuilTablette ? 1 : 2,
      ClasseLargeur.etendue || ClasseLargeur.large => 3,
    };

/// L'espace de travail adaptatif (`ResponsiveWorkspaceShell`).
///
/// [contexte] est un contenu a hauteur naturelle (une `Column`) : l'espace le
/// fait defiler lui-meme, en colonne comme en feuille. [principal] et [liste]
/// recoivent une hauteur bornee et gerent leur propre defilement (le fil
/// garde son champ visible au-dessus du clavier).
class EspaceTravailAdaptatif extends StatefulWidget {
  /// Cree l'espace.
  const EspaceTravailAdaptatif({
    required this.principal,
    super.key,
    this.liste,
    this.contexte,
    this.titreContexte,
    this.surfaceMobile = SurfaceMobile.principal,
    this.onRetourListe,
    this.contexteOuvertInitial = true,
    this.onContexteBascule,
    this.barreDansEntete = false,
    this.largeurListeVoulue,
  });

  /// Le contenu : toujours present.
  final Widget principal;

  /// La liste, ou `null` sans liste (aucune colonne n'est reservee).
  final Widget? liste;

  /// Le contexte (objet, participants, fichiers), ou `null` sans contexte.
  final Widget? contexte;

  /// Le titre du panneau de contexte ; par defaut « Contexte ».
  final String? titreContexte;

  /// La surface montree en une colonne. Sans [liste], toujours le contenu.
  final SurfaceMobile surfaceMobile;

  /// Le retour explicite du contenu vers la liste, en une colonne. Sans lui,
  /// aucun bouton de retour n'est rendu (le retour de la page suffit).
  final VoidCallback? onRetourListe;

  /// La largeur voulue pour la colonne de liste (360 pour les conversations), le
  /// contenu prenant le reste ; `null` : la largeur proportionnelle de
  /// [largeurListePour]. Sur une tablette debout, [partListeMax] la borne.
  final double? largeurListeVoulue;

  /// Le contexte est-il ouvert a l'arrivee (bureau) ?
  final bool contexteOuvertInitial;

  /// Previent l'appelant quand le panneau de contexte s'ouvre ou se ferme,
  /// pour qu'il le memorise s'il le souhaite.
  final ValueChanged<bool>? onContexteBascule;

  /// Vrai quand [principal] pose une [RangeeEnteteEspace] (un fil, un canal
  /// ouvert) : le retour et l'ouverture du contexte y vont, dans la rangee
  /// de son en-tete, au lieu d'une rangee a part qui prend de la hauteur au
  /// fil (R-02). Faux : la rangee a part, pour un contenu sans en-tete.
  final bool barreDansEntete;

  /// La largeur minimale de la colonne de liste : celle de la barre
  /// laterale permanente (256), la colonne de navigation du produit.
  static const double largeurListe = AppGabarit.largeurBarreLaterale;

  static const double largeurListeLarge =
      AppGabarit.largeurBarreLaterale + AppSpacing.section * 2;

  /// La part de la largeur recue que prend la liste, entre [largeurListe] et
  /// [largeurListeLarge] : 336 a 1440 (1120 recus), 326 dans la coquille
  /// admin (1088 recus).
  static const double partListe = 0.3;

  /// La part de la largeur recue qu'une liste de largeur voulue ne depasse pas :
  /// le contenu garde toujours plus de place qu'elle. Une tablette debout recoit
  /// 616 (744) a 706 (834) : une liste de 360 y laissait 232 a 322 au contenu,
  /// moins qu'un telephone.
  static const double partListeMax = 0.45;

  /// L'ecart entre deux colonnes, avant le filet.
  static const double ecartColonnes = AppSpacing.xxl;

  /// Le retrait du contenu pose apres un filet : il ne touche jamais le
  /// filet (R-10).
  static const double retraitFilet = AppSpacing.lg;

  /// La largeur que le contenu garde au moins a cote de ses voisines, celle d'un
  /// petit telephone : le contexte qui ne la laisse pas s'ouvre en feuille, la
  /// liste de largeur voulue se resserre.
  static const double largeurContenuMin =
      AppGabarit.largeurBarreLaterale + AppSpacing.respiration;

  /// La largeur de la liste pour une largeur recue [largeur].
  static double largeurListePour(double largeur) =>
      (largeur * partListe).clamp(largeurListe, largeurListeLarge);

  /// Le nombre de colonnes de l'ecran de [context] quand l'espace recoit
  /// [largeur], au texte de l'usager.
  ///
  /// Un telephone couche n'a pas la hauteur de deux colonnes resserrees : sa
  /// liste garde la largeur voulue ([listeVoulue]) si le contenu a sa place a
  /// cote ; sinon une surface a la fois, comme debout.
  static int colonnesDe(
    BuildContext context,
    double largeur, {
    double? listeVoulue,
  }) {
    final double echelle = math.max(
      1,
      MediaQuery.textScalerOf(context).scale(16) / 16,
    );
    final int colonnes = colonnesPour(largeur, echelle);
    final bool tropEtroit =
        colonnes == 2 &&
        listeVoulue != null &&
        PageImmersive.telephonePaysage(context) &&
        largeur - ecartColonnes - listeVoulue < largeurContenuMin * echelle;
    return tropEtroit ? 1 : colonnes;
  }

  /// Vrai dans une liste a cote du contenu et plus etroite que voulu, sur une
  /// tablette debout : ses lignes donnent alors toute leur largeur au nom.
  static bool listeResserree(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PlaceListe>()?.resserree ??
      false;

  /// La largeur de la colonne de contexte (256).
  static const double largeurContexte = AppGabarit.largeurBarreLaterale;

  /// A partir de cette largeur recue, liste et contenu tiennent cote a cote :
  /// le seuil tablette d'`AppGabarit`.
  static const double largeurDeuxColonnes = AppGabarit.seuilTablette;

  /// A partir de cette largeur recue, les trois colonnes tiennent : le seuil
  /// etendu d'`AppGabarit`.
  static const double largeurTroisColonnes = AppGabarit.seuilEtendu;

  /// Cle de la colonne qui porte le contenu, stable d'une disposition a
  /// l'autre (une ou plusieurs colonnes) pour que le contenu garde son etat.
  static const ValueKey<String> cleColonnePrincipale = ValueKey<String>(
    'espace-colonne-principale',
  );

  /// Cles, pour les tests.
  static const ValueKey<String> cleListe = ValueKey<String>('espace-liste');

  /// Cle de la colonne de contenu.
  static const ValueKey<String> clePrincipal = ValueKey<String>(
    'espace-principal',
  );

  /// Cle de la colonne de contexte.
  static const ValueKey<String> cleContexte = ValueKey<String>(
    'espace-contexte',
  );

  /// Cle du bouton qui ferme le contexte.
  static const ValueKey<String> cleFermerContexte = ValueKey<String>(
    'espace-fermer-contexte',
  );

  /// Cle du bouton qui ouvre le contexte.
  static const ValueKey<String> cleOuvrirContexte = ValueKey<String>(
    'espace-ouvrir-contexte',
  );

  /// Ce qui ouvre le contexte depuis l'en-tete du contenu (le meme geste que
  /// (i)), ou `null` quand le contexte est deja en vue ou hors d'un espace.
  static VoidCallback? ouvrirContexteDe(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_ActionsEspace>()
      ?.ouvrirContexte;

  /// Cle du bouton de retour a la liste.
  static const ValueKey<String> cleRetourListe = ValueKey<String>(
    'espace-retour-liste',
  );

  @override
  State<EspaceTravailAdaptatif> createState() => _EspaceTravailAdaptatifState();
}

/// Les ecarts entre colonnes, cles pour que la colonne principale garde sa
/// place quand ils apparaissent.
const Key _cleEcartListe = ValueKey<String>('espace-ecart-liste');
const Key _cleEcartContexte = ValueKey<String>('espace-ecart-contexte');

class _EspaceTravailAdaptatifState extends State<EspaceTravailAdaptatif> {
  late bool _contexteOuvert = widget.contexteOuvertInitial;

  String get _titreContexte =>
      widget.titreContexte ?? t.com.socle.composants.espace.panneauContexte;

  void _basculer(bool ouvert) {
    setState(() => _contexteOuvert = ouvert);
    widget.onContexteBascule?.call(ouvert);
  }

  Future<void> _ouvrirFeuille() async {
    final Widget? contexte = widget.contexte;
    if (contexte == null) return;
    await AppBottomSheet.ouvrir<void>(
      context,
      titre: _titreContexte,
      constructeur: (BuildContext _) => contexte,
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints contraintes) {
      final double largeur = contraintes.maxWidth;
      return _disposer(
        context,
        EspaceTravailAdaptatif.colonnesDe(
          context,
          largeur,
          listeVoulue: widget.largeurListeVoulue,
        ),
        largeur,
      );
    },
  );

  double _largeurListe(BuildContext context, double largeur) {
    final double? voulue = widget.largeurListeVoulue;
    if (voulue == null) return EspaceTravailAdaptatif.largeurListePour(largeur);
    // Un telephone couche ne la resserre pas (`colonnesDe`).
    if (PageImmersive.telephonePaysage(context)) return voulue;
    final double auPlus = math.min(
      largeur * EspaceTravailAdaptatif.partListeMax,
      largeur -
          EspaceTravailAdaptatif.ecartColonnes -
          EspaceTravailAdaptatif.largeurContenuMin,
    );
    return math.min(
      voulue,
      math.max(EspaceTravailAdaptatif.largeurListe, auPlus),
    );
  }

  Widget _disposer(BuildContext context, int colonnes, double largeur) {
    final Widget? liste = widget.liste;
    final Widget? contexte = widget.contexte;
    final AppPalette palette = AppPalette.of(context);

    // Une colonne, surface liste : la liste seule. Le contenu n'est pas
    // montre, il n'a pas d'etat a garder ici.
    if (colonnes == 1 &&
        liste != null &&
        widget.surfaceMobile == SurfaceMobile.liste) {
      return KeyedSubtree(key: EspaceTravailAdaptatif.cleListe, child: liste);
    }

    // Une colonne : le contenu seul, le contexte en feuille. Plusieurs : la
    // liste d'abord, puis le contexte s'il reste une colonne et qu'il est
    // ouvert ; sinon il passe en feuille.
    final bool uneColonne = colonnes == 1;
    final bool avecListe = !uneColonne && liste != null;
    final double largeurListe = _largeurListe(context, largeur);
    const double ecart = EspaceTravailAdaptatif.ecartColonnes;
    // Le contexte n'a une colonne que s'il en reste une ET que le contenu
    // garde sa largeur minimale a cote (R-10) ; sinon il passe en feuille.
    final double contenuAvecContexte =
        largeur -
        (avecListe ? largeurListe + ecart : 0) -
        EspaceTravailAdaptatif.largeurContexte -
        ecart;
    final int restantes =
        contenuAvecContexte >= EspaceTravailAdaptatif.largeurContenuMin
        ? colonnes - 1 - (avecListe ? 1 : 0)
        : 0;
    final bool contexteEnColonne =
        !uneColonne && contexte != null && _contexteOuvert && restantes >= 1;
    final bool boutonContexte = contexte != null && !contexteEnColonne;

    // Toujours la meme forme : Row > Expanded(cle stable) > filet > retrait
    // > Column [barre, Expanded(contenu)]. Seuls les freres cles (liste,
    // ecarts, contexte) apparaissent ou disparaissent.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (avecListe) ...<Widget>[
          SizedBox(
            key: EspaceTravailAdaptatif.cleListe,
            width: largeurListe,
            child: _PlaceListe(
              resserree:
                  largeurListe < (widget.largeurListeVoulue ?? largeurListe),
              child: liste,
            ),
          ),
          const SizedBox(key: _cleEcartListe, width: ecart),
        ],
        Expanded(
          key: EspaceTravailAdaptatif.cleColonnePrincipale,
          child: _filetDebut(
            palette,
            avecListe,
            Padding(
              // Apres le filet, le contenu ne le touche pas (R-10).
              padding: EdgeInsetsDirectional.only(
                start: avecListe ? EspaceTravailAdaptatif.retraitFilet : 0,
              ),
              child: _principalAvecBarre(
                retour: uneColonne && liste != null
                    ? widget.onRetourListe
                    : null,
                contexteEnFeuille: boutonContexte,
                // Le contexte ferme se rouvre en colonne s'il en a la place.
                rouvrirEnColonne:
                    !uneColonne && boutonContexte && restantes >= 1,
              ),
            ),
          ),
        ),
        if (contexteEnColonne) ...<Widget>[
          const SizedBox(key: _cleEcartContexte, width: ecart),
          SizedBox(
            key: EspaceTravailAdaptatif.cleContexte,
            width: EspaceTravailAdaptatif.largeurContexte,
            // Le contexte a son propre retrait (16) apres le filet.
            child: _filetDebut(palette, true, _colonneContexte(context)),
          ),
        ],
      ],
    );
  }

  /// Un filet fin au bord de debut d'une colonne, pour la detacher de sa
  /// voisine sans carte ni ombre. Le `DecoratedBox` est toujours la : seul
  /// son bord change, l'enfant garde sa place dans l'arbre.
  Widget _filetDebut(AppPalette palette, bool filet, Widget enfant) =>
      DecoratedBox(
        decoration: BoxDecoration(
          border: filet
              ? BorderDirectional(start: palette.borderHairline.asBorderSide())
              : null,
        ),
        child: enfant,
      );

  /// Le contenu, sous une barre qui n'existe que si elle porte un bouton
  /// (retour a la liste, ouverture du contexte) : jamais de bandeau vide,
  /// jamais un bouton pose sur le contenu. Le contenu reste toujours le
  /// second enfant de la meme `Column` : il garde son etat quand la barre
  /// apparait ou disparait.
  Widget _principalAvecBarre({
    required VoidCallback? retour,
    required bool contexteEnFeuille,
    bool rouvrirEnColonne = false,
  }) {
    final VoidCallback? ouvrirContexte = contexteEnFeuille
        ? (rouvrirEnColonne ? () => _basculer(true) : _ouvrirFeuille)
        : null;
    final bool dansEntete = widget.barreDansEntete;
    final bool avecBarre =
        !dansEntete && (retour != null || ouvrirContexte != null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (avecBarre)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Row(
              children: <Widget>[
                if (retour != null) _boutonRetour(retour),
                const Spacer(),
                if (ouvrirContexte != null) _boutonContexte(ouvrirContexte),
              ],
            ),
          )
        else
          const SizedBox.shrink(),
        Expanded(
          child: KeyedSubtree(
            key: EspaceTravailAdaptatif.clePrincipal,
            // Toujours la : seul son contenu change, le principal garde sa
            // place dans l'arbre.
            child: _ActionsEspace(
              retour: dansEntete ? retour : null,
              ouvrirContexte: dansEntete ? ouvrirContexte : null,
              child: widget.principal,
            ),
          ),
        ),
      ],
    );
  }

  Widget _colonneContexte(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final x = t.com.socle.composants.espace;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: AppSpacing.lg,
            end: AppSpacing.sm,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    _titreContexte,
                    style: palette.surfaceCanvas.applyTo(
                      textes.titleSmall ?? const TextStyle(),
                    ),
                  ),
                ),
              ),
              BoutonIcone(
                key: EspaceTravailAdaptatif.cleFermerContexte,
                icone: AppIcons.fermer,
                libelle: x.fermerPanneau,
                infobulle: x.fermerPanneau,
                onPress: () => _basculer(false),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: widget.contexte,
          ),
        ),
      ],
    );
  }
}

/// Le bouton de retour a la liste, en rangee a part ou dans l'en-tete.
Widget _boutonRetour(VoidCallback retour) {
  final x = t.com.socle.composants.espace;
  return BoutonIcone(
    key: EspaceTravailAdaptatif.cleRetourListe,
    icone: AppIcons.retour,
    libelle: x.retourListe,
    infobulle: x.retourListe,
    onPress: retour,
  );
}

/// Le bouton (i) qui ouvre le panneau de contexte.
Widget _boutonContexte(VoidCallback ouvrir) {
  final x = t.com.socle.composants.espace;
  return BoutonIcone(
    key: EspaceTravailAdaptatif.cleOuvrirContexte,
    icone: AppIcons.info,
    libelle: x.ouvrirPanneau,
    infobulle: x.ouvrirPanneau,
    onPress: ouvrir,
  );
}

/// Dit a la liste si elle est plus etroite que voulu.
class _PlaceListe extends InheritedWidget {
  const _PlaceListe({required this.resserree, required super.child});

  final bool resserree;

  @override
  bool updateShouldNotify(_PlaceListe ancien) => resserree != ancien.resserree;
}

/// Les actions que l'espace confie a l'en-tete du contenu.
class _ActionsEspace extends InheritedWidget {
  const _ActionsEspace({
    required this.retour,
    required this.ouvrirContexte,
    required super.child,
  });

  final VoidCallback? retour;
  final VoidCallback? ouvrirContexte;

  @override
  bool updateShouldNotify(_ActionsEspace ancien) =>
      retour != ancien.retour || ouvrirContexte != ancien.ouvrirContexte;
}

/// La rangee de l'en-tete d'un contenu de l'espace (R-02) : le retour a la
/// liste au debut, l'en-tete, puis (i) au bout, quand l'espace les confie a
/// l'en-tete (`barreDansEntete`). Hors d'un espace, ou sans action a poser,
/// l'en-tete seul.
class RangeeEnteteEspace extends StatelessWidget {
  /// Cree la rangee autour de [child].
  const RangeeEnteteEspace({required this.child, super.key});

  /// L'en-tete du contenu.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final _ActionsEspace? actions = context
        .dependOnInheritedWidgetOfExactType<_ActionsEspace>();
    final VoidCallback? retour = actions?.retour;
    final VoidCallback? ouvrir = actions?.ouvrirContexte;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (retour != null) ...<Widget>[_boutonRetour(retour), Ecart.hSm],
        Expanded(child: child),
        if (ouvrir != null) ...<Widget>[Ecart.hSm, _boutonContexte(ouvrir)],
      ],
    );
  }
}
