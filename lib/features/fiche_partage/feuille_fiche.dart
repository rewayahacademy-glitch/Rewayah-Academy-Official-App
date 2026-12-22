// LOT 7 (inventaire 59 a 62) : la fiche d'un eleve sur une feuille A4, faite
// pour le papier. Une page blanche (l'encre se garde pour le texte), le logo
// violet en tete, le prenom en grand, la situation dans la bande lavande des
// affiches, puis des tableaux simples (jour et heure, seance et presence) a
// une taille qui se lit sur papier ; en bas, le billet a encoches et son QR,
// qui relie la feuille a l'academie, et le pied de page a medaillon.
//
// La feuille est une image : 595 x 842 points (A4 a 72 points par pouce),
// exportee a [FeuilleFiche.echelleExport] (environ 250 points par pouce). Elle
// ne suit ni le theme, ni la taille de texte de l'appareil, ni l'interface
// guidee ; elle suit la langue de l'application (sens de lecture, polices des
// affiches en arabe).
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/accessibilite/sens_du_contenu.dart';
import '../../core/fiche_partage/fiche_partage.dart';
import '../../core/i18n/isolation_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/partage_offre/lien_offre.dart' show lienLisible;
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/brand_logo.dart';
import 'decor_fiche.dart';
import 'decor_papier.dart';
import 'textes_fiche.dart';

/// Les styles d'une fiche : ceux du theme standard, passes par
/// [AppTypography.communication] (Naskh en arabe).
class StylesFiche {
  /// Les styles pour une fiche en arabe ou non ; [feuille] pour l'A4, dont
  /// le texte courant est d'un cran plus petit que celui de la story (12
  /// points sur papier, jamais moins : verificateur du 14/12, aucun texte de
  /// l'A4 sous 9 points).
  StylesFiche({required this.arabe, this.feuille = false});

  /// Vrai pour une fiche en arabe.
  final bool arabe;

  /// Vrai pour la feuille A4.
  final bool feuille;

  TextStyle _s(TextStyle? base) =>
      AppTypography.communication(base ?? const TextStyle(), arabe: arabe);

  static final TextTheme _t = AppTypography.standard;

  /// Les comptes du pied de page : toujours en Plus Jakarta 600, meme sur une
  /// fiche arabe (ils s'ecrivent en lettres latines), comme sur les affiches.
  late final TextStyle reseaux = AppTypography.graisse(
    _t.labelLarge ?? const TextStyle(),
    FontWeight.w600,
  );

  /// Le prenom, sur la feuille.
  late final TextStyle prenomFeuille = _s(_t.headlineLarge);

  /// Le prenom, sur la story.
  late final TextStyle prenomStory = _s(_t.headlineMedium);

  /// Le prenom long, sur la feuille.
  late final TextStyle prenomMoyen = _s(_t.headlineSmall);

  /// Le prenom tres long (60 signes), sur la feuille.
  late final TextStyle prenomPetit = _s(_t.titleMedium);

  /// Le mot de la situation.
  late final TextStyle situation = _s(_t.titleLarge);

  /// Le titre d'une section.
  late final TextStyle section = _s(feuille ? _t.titleSmall : _t.titleMedium);

  /// L'age, sous le prenom.
  late final TextStyle age = _s(_t.titleSmall);

  /// Le texte courant.
  ///
  /// Sur la feuille en arabe, un cran au-dessus (14 points) : le Naskh a 12
  /// points se lit plus petit que le latin a 12 (heures, en-tetes, resume).
  late final TextStyle corps = _s(
    feuille && !arabe ? _t.bodySmall : _t.bodyMedium,
  );

  /// Le texte courant, plus grand (story).
  late final TextStyle corpsGrand = _s(_t.bodyLarge);

  /// Un intitule fort (en-tete de tableau, libelle).
  late final TextStyle libelle = _s(
    feuille ? (arabe ? _t.bodyMedium : _t.labelMedium) : _t.labelLarge,
  );

  /// Les petites mentions.
  late final TextStyle mention = _s(_t.bodySmall);

  /// Les chiffres d'un tableau (heures, dates).
  ///
  /// En arabe, les chiffres latins des heures et des dates gardent la police
  /// du francais (ceux du Naskh se lisent plus petits), a la taille et a
  /// l'interligne du corps arabe ; le texte arabe d'une meme colonne passe
  /// au Naskh.
  late final TextStyle chiffres = arabe
      ? AppTypography.tabulaire(_t.bodyMedium!).copyWith(
          fontFamilyFallback: const <String>[
            AppFontFamily.arabeDocument,
            AppFontFamily.arabeInterface,
          ],
          height: corps.height,
        )
      : AppTypography.tabulaire(feuille ? _t.bodySmall! : _t.bodyMedium!);
}

/// La feuille A4 de la fiche.
class FeuilleFiche extends StatelessWidget {
  /// Cree la feuille.
  const FeuilleFiche({
    required this.fiche,
    required this.lien,
    this.photo,
    super.key,
  });

  /// La fiche.
  final FichePartage fiche;

  /// La photo de l'eleve, ou `null` : ses initiales dans l'arc.
  final ImageProvider? photo;

  /// La hauteur du portrait en arc, a cote du prenom.
  static const double hauteurAvatar = 112;

  /// Le lien du QR : l'accueil du site public dans la langue de la fiche.
  final Uri lien;

  /// La largeur d'une feuille A4, en points.
  static const double largeur = 595;

  /// La hauteur d'une feuille A4, en points.
  static const double hauteur = 842;

  /// Le bas de la silhouette : le haut du pied de page (largeur x 192 / 1080).
  static const double hauteurSilhouetteBas =
      largeur *
      (PiedMedaillon.depassement + PiedMedaillon.bande) /
      PiedMedaillon.largeurAffiche;

  /// La hauteur de la silhouette lointaine.
  static const double hauteurSilhouette = 300;

  /// L'echelle de l'export : 595 x 3,5 = 2083 pixels de large, environ 250
  /// points par pouce une fois imprime.
  static const double echelleExport = 3.5;

  /// La marge de la feuille.
  static const double marge = AppSpacing.section;

  /// La cle du prenom.
  static const Key clePrenom = ValueKey<String>('fiche-prenom');

  /// La cle de l'age.
  static const Key cleAge = ValueKey<String>('fiche-age');

  /// La cle du tableau des horaires.
  static const Key cleHoraire = ValueKey<String>('fiche-horaire');

  /// La cle du tableau des presences.
  static const Key clePresence = ValueKey<String>('fiche-presence');

  /// La cle de la ligne du paiement.
  static const Key clePaiement = ValueKey<String>('fiche-paiement');

  /// La cle du mot de l'enseignant.
  static const Key cleMot = ValueKey<String>('fiche-mot');

  /// La cle du milieu de la feuille (horaire, reperes, presence, mot).
  static const Key cleMilieu = ValueKey<String>('fiche-milieu');

  /// Le plus de seances listees sur la feuille.
  static const int seancesSurFeuille = 4;

  @override
  Widget build(BuildContext context) {
    final bool arabe = Directionality.of(context) == TextDirection.rtl;
    final StylesFiche s = StylesFiche(arabe: arabe, feuille: true);
    final k = t.fichePartage.feuille;
    const AppColorPair papier = AppPaletteFiche.papier;
    final TextStyle encre = papier.applyTo(s.corps);
    final TextStyle profond = AppPaletteFiche.encreProfonde.applyTo(s.section);
    final String? precision = precisionSituation(fiche.situation);
    final int? age = fiche.age;

    final Widget entete = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const BrandLogo(
          variante: VarianteLogo.horizontal,
          hauteur: BrandLogo.minimumHorizontal,
        ),
        const Spacer(),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(
              k.entete,
              style: AppPaletteFiche.encreProfonde.applyTo(s.section),
            ),
            Text(
              k.situationAu(date: dateLongue(fiche.emiseLe)),
              style: papier.applyTo(s.mention),
            ),
          ],
        ),
      ],
    );

    final Widget identite = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TitreAjuste(
          fiche.prenom,
          key: clePrenom,
          // Sur une ligne, de 36 a 18 points ; au-dela, 18 points sur
          // plusieurs lignes : un prenom de 60 signes laisse la place au
          // reste de la feuille.
          lignes: 1,
          styles: <TextStyle>[
            papier.applyTo(s.prenomFeuille),
            papier.applyTo(s.prenomStory),
            papier.applyTo(s.prenomMoyen),
            papier.applyTo(s.situation),
            papier.applyTo(s.prenomPetit),
          ],
        ),
        if (age != null)
          Text(
            LibellesGroupe.valeurSeule(k.age(n: age.toString())),
            key: cleAge,
            style: AppPaletteFiche.encreProfonde.applyTo(s.age),
          ),
        Ecart.vMd,
        // La precision a cote de la bande, sur la meme ligne
        // (dessous si elle n'y tient pas).
        Wrap(
          spacing: AppSpacing.xl,
          runSpacing: AppSpacing.md,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            BandeSituation(
              texte: libelleSituation(fiche.situation),
              style: s.situation,
            ),
            if (precision != null) Text(precision, style: encre),
          ],
        ),
      ],
    );

    // A partir de trois creneaux, deux paires de colonnes (jour, heure) : la
    // liste tient en moitie moins de lignes, a la meme taille.
    final bool deuxColonnes = fiche.horaires.length >= 3;
    final List<List<String>> creneaux = <List<String>>[
      for (final HoraireFiche h in fiche.horaires)
        <String>[partiesHoraire(h).jour, partiesHoraire(h).heure],
    ];
    final Widget horaire = _Bloc(
      titre: k.horaire.titre,
      style: profond,
      child: fiche.horaires.isEmpty
          ? Text(k.horaire.aucun, style: encre)
          : TableauFiche(
              key: cleHoraire,
              styles: s,
              entetes: <String>[
                k.horaire.jour,
                k.horaire.heure,
                if (deuxColonnes) ...<String>[k.horaire.jour, k.horaire.heure],
              ],
              lignes: deuxColonnes
                  ? <List<String>>[
                      for (int i = 0; i < creneaux.length; i += 2)
                        <String>[
                          ...creneaux[i],
                          ...(i + 1 < creneaux.length
                              ? creneaux[i + 1]
                              : const <String>['', '']),
                        ],
                    ]
                  : creneaux,
              pied: noteFuseau(fiche.horaires.first.fuseau),
              serre: deuxColonnes,
            ),
    );

    // Classe, niveau et paiement : l'intitule au-dessus de sa valeur, pour
    // qu'un nom tres long passe a la ligne entre ses mots, a taille fixe.
    final TextStyle intitule = AppPaletteFiche.encreProfonde.applyTo(s.libelle);
    Widget repere(String libelle, String valeur, {Key? cle}) => Column(
      key: cle,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(libelle, style: intitule),
        Text(valeur, style: encre),
      ],
    );
    String libre(String valeur) =>
        donneeDansLeSens(context, insecableAuTrait(valeur));
    final Widget reperes = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.md,
      children: <Widget>[
        if (fiche.classe case final String c) repere(k.classe, libre(c)),
        repere(
          k.niveau,
          fiche.niveau == null ? k.niveauInconnu : libre(fiche.niveau!),
        ),
        if (fiche.paiement case final PaiementFichePartage p)
          repere(k.paiement.titre, libellePaiement(p), cle: clePaiement),
      ],
    );

    // Les [n] dernieres seances : la page en liste autant qu'il en tient (au
    // plus [seancesSurFeuille]), jamais en rapetissant le texte.
    Widget presence(int n) => _Bloc(
      titre: k.presence.titre,
      style: profond,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(resumePresence(fiche), style: encre),
          if (n > 0) ...<Widget>[
            Ecart.vSm,
            TableauFiche(
              key: clePresence,
              styles: s,
              entetes: <String>[k.presence.seance, k.presence.etat],
              lignes: <List<String>>[
                for (final SeanceFichePartage seance
                    in fiche.dernieresSeances.take(n))
                  <String>[
                    dateSeance(seance.debut),
                    libellePresence(seance.presence, feminin: fiche.feminin),
                  ],
              ],
            ),
          ],
        ],
      ),
    );

    final String? mot = fiche.motEnseignant;
    // Le mot, entier, ou replie a [lignes] lignes dans le pire des cas.
    Widget blocMot(String mot, int? lignes) => _Bloc(
      titre: k.mot,
      style: profond,
      child: DecoratedBox(
        key: cleMot,
        decoration: AppPaletteFiche.lavande.decoration(
          borderRadius: AppRadius.arrondiSm,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          // Le mot garde le sens de son propre texte (un mot en francais
          // sur une fiche en arabe se lit de gauche a droite, son point a la
          // fin) ; replie, ses points de suspension viennent a sa fin.
          child: Text(
            mot,
            textDirection: sensDuContenu(context, mot),
            maxLines: lignes,
            overflow: lignes == null ? null : TextOverflow.ellipsis,
            style: AppPaletteFiche.lavande.applyTo(s.corps),
          ),
        ),
      ),
    );

    // Deux rangees de deux colonnes : horaire et reperes, puis presence et
    // mot de l'enseignant ; le mot a cote de la presence laisse la hauteur
    // aux seances.
    Widget milieu(int n, {int? lignesMot}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: horaire),
            Ecart.hXxl,
            Expanded(child: reperes),
          ],
        ),
        Ecart.vLg,
        if (mot == null)
          presence(n)
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: presence(n)),
              Ecart.hXxl,
              Expanded(child: blocMot(mot, lignesMot)),
            ],
          ),
      ],
    );
    final int plus = fiche.dernieresSeances.length < seancesSurFeuille
        ? fiche.dernieresSeances.length
        : seancesSurFeuille;
    // De la plus complete a la plus courte : le mot entier et autant de
    // seances qu'il en tient ; seulement si le mot lui-meme deborde, le mot
    // replie a moins de lignes (et de nouveau autant de seances qu'il en
    // tient).
    final List<Widget> mises = <Widget>[
      for (final int? lignes in <int?>[
        null,
        if (mot != null) ...<int>[8, 6, 4, 2, 1],
      ])
        for (int n = plus; n >= 0; n--) milieu(n, lignesMot: lignes),
    ];

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: DefaultTextStyle(
        style: encre,
        child: SizedBox(
          width: largeur,
          height: hauteur,
          child: DecoratedBox(
            decoration: papier.decoration(),
            child: Stack(
              children: <Widget>[
                // La silhouette lointaine, sous le texte, au-dessus du pied.
                const PositionedDirectional(
                  start: 0,
                  end: 0,
                  bottom: hauteurSilhouetteBas,
                  height: hauteurSilhouette,
                  child: SilhouetteMosquee(
                    teinte: AppPaletteFiche.silhouettePapier,
                  ),
                ),
                // La frise des portes, dans la marge du haut : rien ne bouge
                // dessous.
                const PositionedDirectional(
                  start: 0,
                  end: 0,
                  top: 0,
                  child: FrisePortes(hauteur: AppSpacing.lg, marge: marge),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          marge,
                          AppSpacing.xxl,
                          marge,
                          AppSpacing.md,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            entete,
                            Ecart.vLg,
                            // Le portrait dans l'arc du logo, a la fin de la
                            // ligne du prenom (a gauche en arabe) : le prenom
                            // prend la largeur restante, jamais dessous.
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(child: identite),
                                Ecart.hXl,
                                AvatarArc(
                                  prenom: fiche.prenom,
                                  personneId: fiche.personneId,
                                  photo: photo,
                                  hauteur: hauteurAvatar,
                                  lisere: AppPaletteFiche.encreViolette
                                      .asBorderSide()
                                      .color,
                                ),
                              ],
                            ),
                            Ecart.vMd,
                            // Un filet neutre entre la carte d'identite et
                            // les tableaux, sur toute la largeur.
                            Divider(
                              height: 1,
                              thickness: 1,
                              color: AppPaletteFiche.trait.asBorderSide().color,
                            ),
                            Ecart.vMd,
                            // Aucune reduction : la premiere mise en page qui
                            // tient, de la plus complete (quatre seances) a la
                            // plus courte (le seul resume de la presence).
                            Expanded(
                              child: PremierQuiTient(
                                key: cleMilieu,
                                children: mises,
                              ),
                            ),
                            Ecart.vMd,
                            BilletQr(
                              lien: lien,
                              coteQr: 64,
                              child: TexteBillet(styles: s, lien: lien),
                            ),
                          ],
                        ),
                      ),
                    ),
                    PiedMedaillon(
                      fond: papier,
                      mention: k.mention,
                      styleReseaux: s.reseaux,
                      styleMention: s.mention,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Les mises en page possibles d'un meme contenu, de la plus complete a la
/// plus courte : seule la premiere qui tient dans la hauteur donnee est
/// dessinee, a sa taille (jamais reduite). Si aucune ne tient, la derniere est
/// dessinee et coupee au bord ; [RenderPremierQuiTient.tient] le dit.
class PremierQuiTient extends MultiChildRenderObjectWidget {
  /// Cree le choix.
  const PremierQuiTient({required super.children, super.key});

  @override
  RenderPremierQuiTient createRenderObject(BuildContext context) =>
      RenderPremierQuiTient();

  @override
  MultiChildRenderObjectElement createElement() =>
      _ElementPremierQuiTient(this);
}

class _ElementPremierQuiTient extends MultiChildRenderObjectElement {
  _ElementPremierQuiTient(super.widget);

  // Les tests ne voient que la mise en page dessinee.
  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    final int choisi = (renderObject as RenderPremierQuiTient).choisi;
    int i = 0;
    for (final Element e in children) {
      if (i++ == choisi) visitor(e);
    }
  }
}

class _DonneesChoix extends ContainerBoxParentData<RenderBox> {}

/// Le rendu de [PremierQuiTient].
class RenderPremierQuiTient extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _DonneesChoix>,
        RenderBoxContainerDefaultsMixin<RenderBox, _DonneesChoix> {
  /// L'indice de la mise en page dessinee.
  int choisi = 0;

  /// Vrai quand la mise en page dessinee tient dans la hauteur donnee.
  bool tient = true;

  RenderBox? _choisi;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _DonneesChoix) child.parentData = _DonneesChoix();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final BoxConstraints largeur = BoxConstraints.tightFor(width: size.width);
    _choisi = null;
    tient = false;
    int i = 0;
    for (RenderBox? c = firstChild; c != null; c = childAfter(c), i++) {
      c.layout(largeur, parentUsesSize: true);
      if (_choisi == null && c.size.height <= size.height) {
        _choisi = c;
        choisi = i;
        tient = true;
      }
    }
    if (_choisi == null && lastChild != null) {
      _choisi = lastChild;
      choisi = i - 1;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final RenderBox? c = _choisi;
    if (c == null) return;
    if (tient) {
      context.paintChild(c, offset);
    } else {
      context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        (PaintingContext p, Offset o) => p.paintChild(c, o),
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _choisi?.hitTest(result, position: position) ?? false;

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    final RenderBox? c = _choisi;
    if (c != null) visitor(c);
  }
}

/// Le texte du billet : le nom de l'academie, la phrase et le lien lisible.
class TexteBillet extends StatelessWidget {
  /// Cree le texte.
  const TexteBillet({required this.styles, required this.lien, super.key});

  /// Les styles.
  final StylesFiche styles;

  /// Le lien.
  final Uri lien;

  @override
  Widget build(BuildContext context) {
    final k = t.fichePartage.feuille.billet;
    const AppColorPair lavande = AppPaletteFiche.lavande;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(k.titre, style: lavande.applyTo(styles.section)),
        Text(k.phrase, style: lavande.applyTo(styles.corps)),
        Ecart.vXs,
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              lienLisible(lien),
              maxLines: 1,
              style: AppPaletteFiche.encreProfonde.applyTo(
                AppTypography.graisse(
                  AppTypography.standard.bodyMedium!,
                  FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Un bloc : son titre, puis son contenu.
class _Bloc extends StatelessWidget {
  const _Bloc({required this.titre, required this.style, required this.child});

  final String titre;
  final TextStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      // Le petit arc du logo devant le titre, a la hauteur d'une majuscule.
      Row(
        children: <Widget>[
          RepereArc(
            couleur: AppPaletteFiche.encreViolette.asBorderSide().color,
            hauteur: (style.fontSize ?? AppSpacing.lg) * 0.7,
          ),
          Ecart.hSm,
          Flexible(child: Text(titre, style: style)),
        ],
      ),
      Ecart.vSm,
      child,
    ],
  );
}

/// Un tableau simple, lisible sur papier : une ligne d'en-tete sur fond
/// lavande entier (jamais un filet d'un seul cote), puis des lignes separees
/// par un filet neutre tres fin (un separateur, pas une levre : decision du
/// 03/12, §1).
class TableauFiche extends StatelessWidget {
  /// Cree le tableau.
  const TableauFiche({
    required this.styles,
    required this.entetes,
    required this.lignes,
    this.pied,
    this.serre = false,
    super.key,
  });

  /// Vrai pour des cellules moins espacees (horaire sur deux paires de
  /// colonnes : « Wednesday » tient entier dans une demi-page).
  final bool serre;

  /// Une phrase sous le tableau (le fuseau des heures), ou `null`.
  final String? pied;

  /// Les styles.
  final StylesFiche styles;

  /// Les intitules des colonnes.
  final List<String> entetes;

  /// Les lignes, autant de cellules que de colonnes.
  final List<List<String>> lignes;

  @override
  Widget build(BuildContext context) {
    const AppColorPair papier = AppPaletteFiche.papier;
    Widget cellule(String texte, TextStyle style) => Padding(
      padding: EdgeInsets.symmetric(
        horizontal: serre ? AppSpacing.xs : AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Text(texte, style: style),
    );
    final Widget tableau = Table(
      columnWidths: <int, TableColumnWidth>{
        // Les colonnes paires (seance, jour) prennent le reste ; les impaires
        // (presence, heure) la largeur de leur plus long mot. Aucun mot n'est
        // coupe.
        for (int j = 0; j < entetes.length; j++)
          j: j.isEven ? const FlexColumnWidth() : const IntrinsicColumnWidth(),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.top,
      children: <TableRow>[
        TableRow(
          decoration: AppPaletteFiche.lavande.decoration(
            borderRadius: AppRadius.arrondiXs,
          ),
          children: <Widget>[
            for (final String e in entetes)
              cellule(e, AppPaletteFiche.lavande.applyTo(styles.libelle)),
          ],
        ),
        for (int i = 0; i < lignes.length; i++)
          TableRow(
            decoration: i == lignes.length - 1
                ? null
                : BoxDecoration(
                    border: Border(
                      bottom: AppPaletteFiche.trait.asBorderSide(width: 0.5),
                    ),
                  ),
            children: <Widget>[
              for (int j = 0; j < lignes[i].length; j++)
                cellule(
                  lignes[i][j],
                  papier.applyTo(j.isEven ? styles.corps : styles.chiffres),
                ),
            ],
          ),
      ],
    );
    final String? note = pied;
    if (note == null) return tableau;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        tableau,
        Ecart.vXs,
        Text(
          note,
          style: AppPaletteFiche.encreProfonde.applyTo(styles.mention),
        ),
      ],
    );
  }
}
