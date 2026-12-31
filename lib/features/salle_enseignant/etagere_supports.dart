// L'etagere des supports de la salle.
//
// Le support est generique : le Coran n'est qu'un support parmi d'autres. Ce
// fichier ne connait aucun support en particulier ; chacun arrive avec sa
// couverture et son geste d'ouverture.
//
// La fiche, « Afficher », la liste des pages et « Partager a partir d'un autre
// endroit » disparaissent. En tete, le dernier document de la classe et «
// Ouvrir » ; une couverture touchee ouvre le document pour l'enseignant seul,
// au centre de la salle ; « Partager » est accroche au document
// (`partage_support.dart`).
//
// Reutilisable tel quel dans « Ma classe » : aucune dependance a la seance.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/tc_bibliotheque/couverture_ressource.dart';
import '../../core/tc_bibliotheque/couvertures_livres.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bouton_icone.dart';
import '../../core/widgets/bouton_outil.dart';
import '../../core/widgets/champ_recherche.dart';
import '../../core/widgets/couverture_support.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/tete_panneau.dart';

/// Un support de la Bibliotheque de la salle.
@immutable
class SupportBibliotheque {
  const SupportBibliotheque({
    required this.id,
    required this.titre,
    required this.detail,
    required this.couverture,
    this.onOuvrir,
    this.pageArret,
    this.auDebut = false,
    this.aValider = false,
    this.repere,
    this.note,
    this.partage = false,
    this.reserve,
    this.onAllerA,
  });

  /// Aller a un autre endroit du document ouvert (sourate, verset, signet), sans
  /// tourner les pages une a une ; `null` : aucun bouton.
  final VoidCallback? onAllerA;

  /// La classe voit ce support en ce moment.
  final bool partage;

  /// La phrase a dire a la place de « La classe voit la page 7 » quand on n'en
  /// est pas sur (`PartageSupport.reserve`), ou `null`.
  final String? reserve;

  final String id;
  final String titre;

  /// La ligne sous la couverture quand aucune page n'est retenue (« Pas
  /// encore ouvert dans cette classe »).
  final String detail;
  final CouvertureRessource couverture;

  /// Ouvre le support pour l'enseignant seul, au centre de la salle, a la page
  /// ou la classe s'est arretee ; `null` quand le support ne s'ouvre pas encore
  /// dans la salle (une phrase le dit, la couverture ne se touche pas).
  final VoidCallback? onOuvrir;

  /// La page ou la classe s'est arretee (ou celle qu'elle voit), ou `null`.
  final int? pageArret;

  /// Ses pages ont change, et l'on ne sait pas, ou pas encore, ou la classe
  /// s'etait arretee : [pageArret] est la premiere page, et une phrase le dit.
  final bool auDebut;

  /// Ou la classe en est, a la page [page] : ce qu'elle voit, ou s'est arretee.
  String endroit(int page) => partage
      ? reserve ?? t.salle.etagere.classeVoit(page: page)
      : auDebut
      ? t.salle.etagere.auDebut
      : t.salle.etagere.reprise(page: page);

  /// Support de demonstration a valider par la direction : jamais presente
  /// comme officiel.
  final bool aValider;

  /// Le repere du support dans le parcours (« Etape 1 »), ecrit sur sa
  /// couverture, ou `null`.
  final String? repere;

  /// Une phrase a dire sous la couverture (« La page de ce support n'est pas
  /// encore retenue d'une seance a l'autre »), ou `null`. Une information,
  /// jamais une erreur.
  final String? note;

  /// Ouvert dans cette Classe (une page est retenue).
  bool get recent => pageArret != null;
}

/// Le dernier document de la classe, pour l'en-tete de l'etagere : celui que la
/// classe voit, sinon le premier dont une page est retenue, ou `null`.
SupportBibliotheque? dernierDocument(List<SupportBibliotheque> supports) {
  for (final SupportBibliotheque s in supports) {
    if (s.partage && s.pageArret != null && s.onOuvrir != null) return s;
  }
  for (final SupportBibliotheque s in supports) {
    if (s.pageArret != null && s.onOuvrir != null) return s;
  }
  return null;
}

/// Une action discrete du document ouvert (« Cacher la page », « Ranger »),
/// posee juste sous lui.
@immutable
class ActionDocument {
  const ActionDocument({
    required this.icone,
    required this.libelle,
    required this.onPress,
    this.cle,
  });

  final AppIcon icone;
  final String libelle;
  final VoidCallback onPress;
  final Key? cle;
}

/// L'etat de la lecture de la Bibliotheque.
enum EtatEtagere { pret, chargement, erreur, horsLigne }

/// L'etagere, la fiche et la lecture seule, dans un panneau qui defile d'un
/// seul tenant.
class EtagereSupports extends StatefulWidget {
  const EtagereSupports({
    required this.supports,
    this.etat = EtatEtagere.pret,
    this.onReessayer,
    this.onFermer,
    this.entete = const <Widget>[],
    this.idOuvert,
    this.actionsOuvert = const <ActionDocument>[],
    this.cle,
    super.key,
  });

  /// Le document ouvert par l'enseignant, marque comme actif ; lui seul porte
  /// [actionsOuvert] sous lui. `null` : rien d'ouvert, aucune action, et la
  /// phrase d'aide reste.
  final String? idOuvert;

  /// Les actions du document ouvert, deux par rangee.
  final List<ActionDocument> actionsOuvert;

  final List<SupportBibliotheque> supports;
  final EtatEtagere etat;

  /// Relit la Bibliotheque apres une erreur.
  final VoidCallback? onReessayer;

  /// La croix « Fermer » et la languette du titre ; `null` : ni l'une ni
  /// l'autre (le tiroir du telephone porte deja son titre et « Reduire »).
  final VoidCallback? onFermer;

  /// Ce qui se pose en tete et defile avec l'etagere (le tiroir du
  /// telephone : le Tableau et « Ranger le support »).
  final List<Widget> entete;

  /// La cle de la liste qui defile (tests, captures).
  final Key? cle;

  /// Au-dela de ce nombre de supports, la recherche s'ouvre d'office.
  static const int seuilRecherche = 8;

  @override
  State<EtagereSupports> createState() => _EtatEtagere();
}

class _EtatEtagere extends State<EtagereSupports> {
  final TextEditingController _recherche = TextEditingController();
  final FocusNode _focusRecherche = FocusNode();
  bool _rechercheOuverte = false;

  @override
  void initState() {
    super.initState();
    // La recherche de la ligne du titre se referme quand elle perd le focus
    // sans texte : la croix du champ efface, celle du panneau ferme le
    // panneau, aucune troisieme croix.
    _focusRecherche.addListener(() {
      if (!_focusRecherche.hasFocus &&
          _rechercheOuverte &&
          _rechercheEnTete &&
          _recherche.text.isEmpty) {
        setState(() => _rechercheOuverte = false);
      }
    });
  }

  @override
  void dispose() {
    _focusRecherche.dispose();
    _recherche.dispose();
    super.dispose();
  }

  /// Chaque support une seule fois ; celui d'en tete ([dernier]) n'est pas
  /// repete sur les planches.
  List<SupportBibliotheque> _visibles(SupportBibliotheque? dernier) {
    final String cherche = _recherche.text.trim().toLowerCase();
    return <SupportBibliotheque>[
      for (final SupportBibliotheque s in widget.supports)
        if (!identical(s, dernier) &&
            (cherche.isEmpty || s.titre.toLowerCase().contains(cherche)))
          s,
    ];
  }

  /// La loupe est sur la ligne du titre : etagere prete, au plus huit
  /// supports (au-dela, le champ est ouvert d'office sous la ligne).
  bool get _rechercheEnTete =>
      widget.onFermer != null &&
      widget.etat == EtatEtagere.pret &&
      widget.supports.isNotEmpty &&
      widget.supports.length <= EtagereSupports.seuilRecherche;

  Widget _champ({bool autofocus = false}) => ChampRecherche(
    controleur: _recherche,
    // Sur la ligne du titre, le champ n'a que la place d'un mot.
    libelle: t.salle.etagere.rechercherCourt,
    aide: t.tc.bibliotheque.rechercheIndication,
    cleChamp: const ValueKey<String>('bibliotheque-recherche'),
    focusNode: _focusRecherche,
    autofocus: autofocus,
    compact: true,
    onChange: (String _) => setState(() {}),
  );

  @override
  Widget build(BuildContext context) => ListView(
    key: widget.cle,
    children: <Widget>[
      // Le titre d'un panneau s'ecrit en haut, avec sa croix ; ce qui s'y
      // ajoute (tiroir du telephone) vient apres.
      if (widget.onFermer case final VoidCallback fermer) ...<Widget>[
        _Languette(
          onFermer: fermer,
          // La recherche est sur la ligne du titre, a gauche de la croix ; elle
          // deplie son champ sur cette meme ligne.
          milieu: _rechercheEnTete && _rechercheOuverte
              ? _champ(autofocus: true)
              : null,
          actions: <Widget>[
            if (_rechercheEnTete && !_rechercheOuverte)
              BoutonIcone(
                key: const ValueKey<String>('bibliotheque-loupe'),
                icone: _rechercheOuverte ? AppIcons.fermer : AppIcons.recherche,
                libelle: _rechercheOuverte
                    ? t.salle.etagere.fermerRecherche
                    : t.salle.etagere.rechercher,
                infobulle: _rechercheOuverte
                    ? t.salle.etagere.fermerRecherche
                    : t.salle.etagere.rechercher,
                forme: FormeBoutonIcone.nue,
                onPress: () => setState(() {
                  _rechercheOuverte = !_rechercheOuverte;
                  if (!_rechercheOuverte) _recherche.clear();
                }),
              ),
          ],
        ),
        Ecart.vLg,
      ],
      ...widget.entete,
      ..._etagere(context),
    ],
  );

  List<Widget> _etagere(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final VoidCallback? reessayer = widget.onReessayer;
    switch (widget.etat) {
      case EtatEtagere.chargement:
        return <Widget>[
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) =>
                _Planches(largeur: c.maxWidth, livres: null),
          ),
        ];
      case EtatEtagere.erreur:
        return <Widget>[
          EmptyState(
            message: t.salle.etagere.erreurTitre,
            invitation: t.salle.etagere.erreurDetail,
            icone: AppIcons.horsLigne,
            libelleAction: reessayer == null ? null : t.commun.reessayer,
            onAction: reessayer,
            registre: reessayer == null
                ? RegistreVide.subi
                : RegistreVide.actionnable,
          ),
        ];
      case EtatEtagere.horsLigne:
        return <Widget>[
          EmptyState(
            message: t.salle.etagere.horsLigne,
            invitation: t.salle.etagere.horsLigneDetail,
            icone: AppIcons.horsLigne,
            registre: RegistreVide.subi,
          ),
        ];
      case EtatEtagere.pret:
        break;
    }
    if (widget.supports.isEmpty) {
      return <Widget>[
        EmptyState(
          message: t.salle.etagere.vide,
          invitation: t.salle.etagere.videDetail,
          icone: AppIcons.bibliotheque,
          registre: RegistreVide.subi,
        ),
      ];
    }
    final bool recherche =
        _rechercheOuverte ||
        widget.supports.length > EtagereSupports.seuilRecherche;
    SupportBibliotheque? ouvert;
    for (final SupportBibliotheque s in widget.supports) {
      if (s.id == widget.idOuvert && s.onOuvrir != null) ouvert = s;
    }
    final SupportBibliotheque? dernier =
        ouvert ?? dernierDocument(widget.supports);
    final List<SupportBibliotheque> visibles = _visibles(dernier);
    return <Widget>[
      if (dernier != null)
        if (dernier.onOuvrir case final VoidCallback ouvrir) ...<Widget>[
          _Dernier(
            support: dernier,
            onOuvrir: ouvrir,
            actif: ouvert != null,
            actions: ouvert == null
                ? const <ActionDocument>[]
                : widget.actionsOuvert,
          ),
          Ecart.vXl,
        ],
      // Plus de filtres « Cette classe » / « Tout » ; la loupe sur la meme
      // ligne que la phrase de tete, la recherche ne s'ouvre qu'a la demande
      // (ou d'office au-dela de huit supports).
      if (ouvert == null || !_rechercheEnTete)
        Row(
          children: <Widget>[
            Expanded(
              // La phrase d'aide ne reste que si rien n'est ouvert.
              child: ouvert != null
                  ? const SizedBox.shrink()
                  : Text(
                      t.salle.etagere.intro,
                      style: palette.inkMuted.applyTo(
                        textes.bodySmall ?? const TextStyle(),
                      ),
                    ),
            ),
            // Sans titre (tiroir du telephone), la loupe reste sur la ligne de
            // la phrase d'aide.
            if (!_rechercheEnTete &&
                widget.supports.length <= EtagereSupports.seuilRecherche)
              BoutonIcone(
                key: const ValueKey<String>('bibliotheque-loupe'),
                icone: _rechercheOuverte ? AppIcons.fermer : AppIcons.recherche,
                libelle: _rechercheOuverte
                    ? t.salle.etagere.fermerRecherche
                    : t.salle.etagere.rechercher,
                infobulle: _rechercheOuverte
                    ? t.salle.etagere.fermerRecherche
                    : t.salle.etagere.rechercher,
                forme: FormeBoutonIcone.nue,
                onPress: () => setState(() {
                  _rechercheOuverte = !_rechercheOuverte;
                  if (!_rechercheOuverte) _recherche.clear();
                }),
              ),
          ],
        ),
      if (recherche && !(_rechercheEnTete && _rechercheOuverte)) ...<Widget>[
        Ecart.vSm,
        ChampRecherche(
          controleur: _recherche,
          libelle: t.tc.bibliotheque.rechercheLibelle,
          aide: t.tc.bibliotheque.rechercheIndication,
          cleChamp: const ValueKey<String>('bibliotheque-recherche'),
          onChange: (String _) => setState(() {}),
        ),
      ],
      Ecart.vLg,
      // Le seul support est deja en tete : rien a ajouter dessous.
      if (visibles.isEmpty && _recherche.text.trim().isEmpty)
        const SizedBox.shrink()
      else if (visibles.isEmpty)
        Text(
          t.tc.bibliotheque.aucunResultat.message,
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        )
      else
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints c) => _Planches(
            largeur: c.maxWidth,
            livres: <Widget>[
              for (final SupportBibliotheque s in visibles) _Livre(support: s),
            ],
            legendes: <Widget>[
              for (final SupportBibliotheque s in visibles)
                _Legende(support: s),
            ],
          ),
        ),
    ];
  }
}

/// La languette du panneau, aux couleurs de la marque : le titre, l'ornement en
/// blanc sur le violet, et la croix qui referme le panneau.
///
/// La tete commune des panneaux de la salle ([TetePanneau]), la meme que celle
/// des Eleves ; la couleur de la marque reste (D-016).
class _Languette extends StatelessWidget {
  const _Languette({
    required this.onFermer,
    this.milieu,
    this.actions = const <Widget>[],
  });

  final VoidCallback onFermer;
  final Widget? milieu;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => TetePanneau(
    titre: t.tc.bibliotheque.titre,
    marque: true,
    milieu: milieu,
    actions: actions,
    onFermer: onFermer,
    clePastille: const ValueKey<String>('bibliotheque-languette'),
    cleFermer: const ValueKey<String>('bibliotheque-fermer'),
  );
}

/// Les planches de l'etagere : les livres par rangees, chaque rangee posee
/// sur sa planche, la legende de chaque livre sous la planche. [livres]
/// `null` : la forme de l'etagere qui se charge.
class _Planches extends StatelessWidget {
  const _Planches({
    required this.largeur,
    required this.livres,
    this.legendes = const <Widget>[],
  });

  final double largeur;
  final List<Widget>? livres;

  /// Une legende par livre, dans le meme ordre (la reprise, le detail).
  final List<Widget> legendes;

  /// La largeur visee d'un livre, a 100 % de texte.
  static const double largeurLivre = AppSpacing.respiration * 2 - AppSpacing.lg;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    // Texte agrandi : les livres grandissent, jusqu'a une fois et demie.
    final double echelle = MediaQuery.textScalerOf(context)
        .scale(AppSpacing.lg)
        .clamp(AppSpacing.lg, AppSpacing.lg * 1.5);
    final double vise = largeurLivre * echelle / AppSpacing.lg;
    const double ecart = AppSpacing.lg;
    final int parRangee = math.max(
      1,
      ((largeur + ecart) / (vise + ecart)).floor(),
    );
    final double livre = (largeur - ecart * (parRangee - 1)) / parRangee;
    final List<Widget> tous =
        livres ??
        <Widget>[
          for (int i = 0; i < parRangee; i++)
            Skeleton(hauteur: livre / CouvertureSupport.rapport),
        ];
    final List<Widget> rangees = <Widget>[];
    for (int i = 0; i < tous.length; i += parRangee) {
      final List<Widget> rangee = tous.sublist(
        i,
        math.min(i + parRangee, tous.length),
      );
      rangees.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: ecart,
              children: <Widget>[
                for (final Widget l in rangee) SizedBox(width: livre, child: l),
              ],
            ),
            // La planche : un filet epais et sa tranche, dans les jetons.
            DecoratedBox(
              decoration: palette.surfaceSunken.decoration(
                borderRadius: AppRadius.arrondiXs,
                side: palette.borderHairline.asBorderSide(),
              ),
              child: const SizedBox(height: AppSpacing.sm),
            ),
            if (legendes.length == tous.length) ...<Widget>[
              Ecart.vSm,
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: ecart,
                children: <Widget>[
                  for (final Widget l in legendes.sublist(
                    i,
                    math.min(i + parRangee, legendes.length),
                  ))
                    SizedBox(width: livre, child: l),
                ],
              ),
            ],
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xxl,
      children: rangees,
    );
  }
}

/// Un livre de l'etagere : sa couverture, qui se touche tout entiere et
/// ouvre le document pour l'enseignant seul (L16). Un support qui ne s'ouvre
/// pas encore n'est pas touchable : sa legende le dit.
class _Livre extends StatelessWidget {
  const _Livre({required this.support});

  final SupportBibliotheque support;

  @override
  Widget build(BuildContext context) {
    final Widget couverture = CouvertureSupport(
      key: ValueKey<String>('bibliotheque-support-${support.id}'),
      titre: support.titre,
      couverture: support.couverture,
      livre: CouvertureLivre.de(id: support.id, type: support.couverture.type),
      mention: support.aValider ? t.salle.etagere.aValider : null,
      repere: support.repere,
    );
    final VoidCallback? ouvrir = support.onOuvrir;
    if (ouvrir == null) return couverture;
    return Pressable(
      key: ValueKey<String>('bibliotheque-deplier-${support.id}'),
      onPress: ouvrir,
      libelleSemantique:
          '${t.salle.etagere.ouvrirPourSoi(titre: support.titre)}, '
          '${support.detail}',
      arrondiFocus: AppRadius.arrondiXs,
      child: ExcludeSemantics(child: couverture),
    );
  }
}

/// La legende d'un livre, sous sa planche : la page ou la classe s'est
/// arretee (sinon le detail), la note du support, et la mention de la
/// direction quand le support est a valider. Rien n'est perdu de l'ancienne
/// fiche.
class _Legende extends StatelessWidget {
  const _Legende({required this.support});

  final SupportBibliotheque support;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle style = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.xs,
      children: <Widget>[
        // Une couverture porte le titre en petits caracteres : il s'ecrit ici a
        // la taille des textes de la personne.
        Text(
          support.titre,
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Text(switch (support.pageArret) {
          final int page => support.endroit(page),
          null =>
            support.onOuvrir == null
                ? t.salle.etagere.nonOuvrable
                : support.detail,
        }, style: style),
        if (support.note case final String note)
          Text(
            note,
            key: ValueKey<String>('bibliotheque-note-${support.id}'),
            style: style,
          ),
        if (support.aValider)
          Text(
            t.salle.etagere.aValiderDetail,
            style: palette.inkWarning.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
      ],
    );
  }
}

/// Le dernier document de la classe, en tete de l'etagere : « Reprendre : Coran
/// », la page ou la classe s'est arretee ; marque « En cours » quand la classe
/// le voit. Il se touche tout entier.
class _Dernier extends StatelessWidget {
  const _Dernier({
    required this.support,
    required this.onOuvrir,
    this.actif = false,
    this.actions = const <ActionDocument>[],
  });

  final SupportBibliotheque support;
  final VoidCallback onOuvrir;

  /// Le document ouvert : marque par un aplat doux, ses actions dessous.
  final bool actif;
  final List<ActionDocument> actions;

  /// La cle du dernier document.
  static const Key cle = ValueKey<String>('bibliotheque-dernier');

  /// La cle de « Aller a » (tiroir du telephone).
  static const Key cleAllerA = ValueKey<String>('bibliotheque-aller-a');

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final int page = support.pageArret ?? 1;
    // Plus de bouton « Ouvrir » ni de titre habille en bouton ; toucher le
    // document l'ouvre et le partage, une seule action.
    final Widget document = Pressable(
      key: ValueKey<String>('bibliotheque-ouvrir-${support.id}'),
      onPress: onOuvrir,
      libelleSemantique: t.salle.etagere.ouvrirSemantique(
        titre: support.titre,
        page: page,
      ),
      arrondiFocus: AppRadius.arrondiXs,
      child: ExcludeSemantics(child: _corps(context, palette, textes, page)),
    );
    if (!actif) {
      final VoidCallback? allerA = support.onAllerA;
      if (allerA == null) return document;
      return Row(
        spacing: AppSpacing.sm,
        children: <Widget>[
          Expanded(child: document),
          BoutonIcone(
            key: cleAllerA,
            icone: AppIcons.menu,
            libelle: t.tc.coran.navigation.ouvrir,
            infobulle: t.tc.coran.navigation.titre,
            forme: FormeBoutonIcone.disque,
            onPress: allerA,
          ),
        ],
      );
    }
    // Le document ouvert est un aplat doux (pas une barre sur un cote) ; ses
    // actions, deux par rangee, occupent la largeur de la colonne du nom, du
    // bord de la couverture au bord de la ligne.
    return DecoratedBox(
      key: const ValueKey<String>('bibliotheque-ouvert'),
      decoration: palette.washAccent.decoration(
        borderRadius: AppRadius.arrondiMd,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            document,
            for (int i = 0; i < actions.length; i += 2)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Row(
                  spacing: AppSpacing.sm,
                  children: <Widget>[
                    for (final ActionDocument a in actions.skip(i).take(2))
                      Expanded(
                        child: BoutonOutil(
                          key: a.cle,
                          icone: a.icone,
                          libelle: a.libelle,
                          forme: FormeBoutonOutil.pilule,
                          onPress: a.onPress,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _corps(
    BuildContext context,
    AppPalette palette,
    TextTheme textes,
    int page,
  ) {
    return Row(
      key: cle,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.lg,
      children: <Widget>[
        SizedBox(
          width: _Planches.largeurLivre * 0.6,
          child: ExcludeSemantics(
            child: CouvertureSupport(
              key: ValueKey<String>('bibliotheque-support-${support.id}'),
              titre: support.titre,
              couverture: support.couverture,
              livre: CouvertureLivre.de(
                id: support.id,
                type: support.couverture.type,
              ),
              mention: support.aValider ? t.salle.etagere.aValider : null,
              repere: support.repere,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.xs,
            children: <Widget>[
              if (support.partage)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: StatusPill(
                    key: const ValueKey<String>('bibliotheque-en-cours'),
                    libelle: t.salle.etagere.enCours,
                    ton: TonEtat.accent,
                  ),
                ),
              Text(
                actif
                    ? support.titre
                    : t.salle.etagere.dernierTitre(titre: support.titre),
                style: palette.inkStrong.applyTo(
                  textes.titleSmall ?? const TextStyle(),
                ),
              ),
              Text(
                support.endroit(page),
                style: palette.inkMuted.applyTo(
                  textes.bodySmall ?? const TextStyle(),
                ),
              ),
              // Rien de la legende n'est perdu en tete.
              if (support.note case final String note)
                Text(
                  note,
                  key: ValueKey<String>('bibliotheque-note-${support.id}'),
                  style: palette.inkMuted.applyTo(
                    textes.bodySmall ?? const TextStyle(),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
