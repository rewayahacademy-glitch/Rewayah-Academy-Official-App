import 'package:flutter/material.dart';

import '../accessibilite/texte_sans_coupure.dart';
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../router/retour_bureau.dart';
import '../theme/app_color_pair.dart';
import '../theme/app_gabarit.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'badge_non_lu.dart';
import 'halo_compte.dart';
import 'offline_banner.dart';
import 'pressable.dart';

/// L'en-tete d'une page du tuteur : disque retour eventuel, titre, sous-titre,
/// actions a droite (maquettes V1, V2, V4, V8 ; manifeste visuel Tuteur V1
/// sections 3.3 et 3.4).
///
/// - Titre en DM Sans 700 : `headlineSmall` (28) sur telephone,
/// `headlineMedium` (32) au-dela ; annonce comme en-tete.
/// - Disque retour de 48, `surfaceOverlay`, fleche d'accent : seulement pour
/// une page de niveau 2 ou une tache focalisee ([onRetour]).
/// - Actions a droite, dans l'ordre donne : la bascule de theme
/// (`BasculeTheme`, tablette et bureau seulement) puis la cloche
/// ([ClocheNotifications]).
///
/// Ce n'est pas la coquille : `PageShell` reste le seul gabarit de page ;
/// l'en-tete se pose dans son corps ou dans son emplacement d'en-tete.
///
/// **En-tete compact** : a texte agrandi (au-dela de 130 %) ou sur une vue
/// basse, voir [EnteteCompact].
///
/// **Barre compacte du telephone** : sous 600, une page de niveau 2 ou plus
/// ([onRetour]) pose le retour et le titre sur une seule ligne.
class EntetePage extends StatelessWidget {
  /// Cree un en-tete.
  const EntetePage({
    required this.titre,
    super.key,
    this.sousTitre,
    this.ligneSousTitre,
    this.onRetour,
    this.actions = const <Widget>[],
    this.focusTitre,
    this.mentionHorsLigne = false,
  });

  /// Rend le titre focalisable par programme (hors parcours clavier) : une
  /// page y ramene le focus quand son contenu disparait.
  final FocusNode? focusTitre;

  /// Le titre de la page. Il ne souhaite pas la bienvenue.
  final String titre;

  /// Une ligne sous le titre, en encre attenuee.
  final String? sousTitre;

  /// Une ligne composee sous le titre, a la place de [sousTitre] : un fil
  /// d'Ariane dont un maillon mene ailleurs (« Foyer › Mariam »,
  /// maquette 06). `null` : [sousTitre].
  final Widget? ligneSousTitre;

  /// Le retour. Sans lui, pas de disque retour.
  final VoidCallback? onRetour;

  /// Les actions a droite du titre.
  final List<Widget> actions;

  /// Vrai sur une page qui dit elle-meme la coupure du reseau : « Vous etes hors
  /// ligne » se lit sous le titre et son sous-titre tant qu'elle dure
  /// ([HorsLigneSousLeTitre]), sans rien pousser.
  final bool mentionHorsLigne;

  /// La part minimale de la largeur de l'en-tete laissee au titre quand
  /// retour et actions sont sur sa ligne ; en dessous, ils passent
  /// au-dessus et le titre prend toute la largeur.
  static const double partMinTitre = 0.5;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool mobile = AppGabarit.de(context) == Gabarit.mobile;
    final TextStyle styleTitre =
        (mobile ? textes.headlineSmall : textes.headlineMedium) ??
        const TextStyle();
    final bool compact = EnteteCompact.actif(context);
    // La mise en page compacte (le sous-titre sous la rangee du titre et de
    // ses actions) sert le texte agrandi et le telephone. Sur une vue basse
    // seulement (un portable : 1366 x 650), elle posait le sous-titre sous
    // des actions de 52 : 8 points de plus que titre et sous-titre en
    // colonne (L4-07, mesure du Foyer). La, seules les tailles descendent.
    final bool miseEnPageCompacte =
        compact &&
        (MediaQuery.textScalerOf(context).scale(1) >
                EnteteCompact.echelleSeuil ||
            mobile);
    final TextScaler echelleTitre = compact
        ? EnteteCompact.echelleTitre(context, styleTitre)
        : MediaQuery.textScalerOf(context);
    final TextStyle styleSousTitre =
        (compact ? textes.bodyMedium : textes.bodyLarge) ?? const TextStyle();

    final TextStyle titreComplet = palette.inkStrong.applyTo(styleTitre);
    // La mention suit la derniere ligne ecrite : le sous-titre, sinon le titre.
    final bool sansSousTitre = ligneSousTitre == null && sousTitre == null;
    Widget suiviDeLaMention(Widget titre) => mentionHorsLigne && sansSousTitre
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[titre, const HorsLigneSousLeTitre()],
          )
        : titre;
    final Widget titreW = suiviDeLaMention(
      titreFocalisable(
        focusTitre,
        // Entre les mots, jamais dans un mot (« Centre de com / mande »,
        // « Cahier de trans / mission »).
        Semantics(
          header: true,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: echelleTitre),
            child: TexteSansCoupure(
              titre,
              key: EnteteCompact.titreKey,
              style: titreComplet,
              // « Classe Al- / Badr » a 320 en texte double ; en mode compact
              // seulement (texte agrandi, vue basse).
              nomsComposesEntiers: compact,
            ),
          ),
        ),
      ),
    );
    final List<Widget> sousTitreW = <Widget>[
      if (ligneSousTitre case final Widget ligne) ...<Widget>[
        Ecart.vXs,
        ligne,
      ] else if (sousTitre != null) ...<Widget>[
        Ecart.vXs,
        // Un texte suivi ne depasse pas la largeur de lecture (800), meme quand
        // l'en-tete n'a plus d'action a sa fin.
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppPage.largeurLecture),
            child: TexteSansCoupure(
              sousTitre!,
              key: EnteteCompact.sousTitreKey,
              style: palette.inkMuted.applyTo(styleSousTitre),
            ),
          ),
        ),
      ],
      if (mentionHorsLigne && !sansSousTitre) const HorsLigneSousLeTitre(),
    ];
    final Widget? retour = onRetour == null
        ? null
        : DisqueRetour(onPress: onRetour!);

    // EN-TETES AU TELEPHONE (directeur, 10/11/2026 ; arbitrages du pilote et
    // du garde-cap, 11/11) : sous 600, une page de niveau 2 ou plus (celle qui
    // porte un disque retour) a une barre compacte : retour et titre cote a
    // cote, le titre un palier au-dessus d'un titre de section (HIER-1,
    // `EnteteCompact.echelleBarre`, sans reduction), a la ligne entre ses mots,
    // deux lignes au plus. Un titre plus long est abrege en FIN DE MOT sur la
    // deuxieme ligne, suivi de « ... » : aucun mot coupe (COUPE-MOTS-1), le
    // titre entier lu par le lecteur d'ecran et en infobulle a la pression
    // longue. Au-dela de 130 % de texte, l'en-tete d'avant s'applique. Le
    // grand titre reste celui des pages racines des onglets (aucun retour), de
    // la tablette et du bureau.
    //
    // EXCEPTION ECRITE (garde-cap, 11/11/2026) : mot seul plus large que la
    // ligne (ou nom compose qui se couperait apres son trait d'union) : la
    // barre reste, avec la reduction BORNEE habituelle de l'application
    // (`TexteSansCoupure`), jamais l'ellipse ; HIER-1 toleré. Mesure d'un mot de
    // 23 lettres a 320 px : 23,8 au lieu de 24, donc encore au-dessus d'un
    // titre de section (22) ; le mot peut encore se couper (cas irrealiste) :
    // COUPE-MOTS-1 peut aussi ceder dans ce seul cas.
    // Gardes : `test/theme/hierarchie_titres_test.dart` et
    // `test/core/widgets/entete_barre_telephone_test.dart`.
    final bool barreEligible =
        mobile &&
        retour != null &&
        MediaQuery.textScalerOf(context).scale(1) <= EnteteCompact.echelleSeuil;

    Widget enteteActuel() {
      if (!miseEnPageCompacte) {
        // CPT-RC (revue CPT-R M3, ligne ui/comptable-v1), repris par
        // JONCTION-LIGNES-1 : quand retour et actions laissent au titre moins
        // de [partMinTitre] de la largeur (six actions de la coquille admin a
        // 800, Interface guidee), ils passent sur une rangee au-dessus et le
        // titre et son sous-titre prennent toute la largeur ; sinon, titre et
        // sous-titre etaient composes un mot par ligne.
        return LayoutBuilder(
          builder: (BuildContext contexte, BoxConstraints c) {
            final double aCote =
                c.maxWidth -
                (retour == null ? 0 : AppTouchTarget.standard + AppSpacing.md) -
                actions.length * (AppTouchTarget.standard + AppSpacing.xs);
            final bool auDessus =
                (retour != null || actions.isNotEmpty) &&
                c.maxWidth.isFinite &&
                aCote < c.maxWidth * partMinTitre;
            final Widget bloc = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[titreW, ...sousTitreW],
            );
            if (auDessus) {
              return Column(
                key: EnteteCompact.rangeeAuDessusKey,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      ?retour,
                      const Spacer(),
                      for (final Widget action in actions) ...<Widget>[
                        Ecart.hXs,
                        action,
                      ],
                    ],
                  ),
                  Ecart.vSm,
                  bloc,
                ],
              );
            }
            return Row(
              children: <Widget>[
                if (retour != null) ...<Widget>[retour, Ecart.hMd],
                Expanded(child: bloc),
                for (final Widget action in actions) ...<Widget>[
                  Ecart.hXs,
                  action,
                ],
              ],
            );
          },
        );
      }

      // En-tete compact : le sous-titre prend toute la largeur, sous la rangee
      // du titre. Quand le mot le plus long du titre ne tient pas a cote du
      // disque retour et des actions, ils passent sur une rangee au-dessus et
      // le titre prend lui aussi toute la largeur : sinon, le mot se serait
      // reduit sous la taille d'un titre de section agrandi.
      return LayoutBuilder(
        builder: (BuildContext contexte, BoxConstraints c) {
          final double aCote =
              c.maxWidth -
              (retour == null ? 0 : AppTouchTarget.standard + AppSpacing.md) -
              actions.length * (AppTouchTarget.standard + AppSpacing.xs);
          final double motLong = largeurMotLePlusLong(
            contexte,
            titre,
            titreComplet,
            echelleTitre,
          );
          // Avec le seul retour a cote (aucune action), passer au-dessus ne
          // sert que si le mot y garde sa taille. Plus large que toute la
          // colonne (« enseignants » a 320 en texte x2), il se reduit de toute
          // facon : il reste a cote du retour, et la rangee gagnee laisse une
          // publication au premier ecran de la Communaute. Avec des actions, le
          // titre passe sous leur rangee (R-05, R-09) : il y gagne toute leur
          // largeur.
          final bool auDessus =
              (retour != null || actions.isNotEmpty) &&
              motLong + AppSpacing.xs > aCote &&
              (actions.isNotEmpty || motLong <= c.maxWidth);
          if (!auDessus) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    if (retour != null) ...<Widget>[retour, Ecart.hMd],
                    Expanded(child: titreW),
                    for (final Widget action in actions) ...<Widget>[
                      Ecart.hXs,
                      action,
                    ],
                  ],
                ),
                ...sousTitreW,
              ],
            );
          }
          return Column(
            key: EnteteCompact.rangeeAuDessusKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  ?retour,
                  const Spacer(),
                  for (final Widget action in actions) ...<Widget>[
                    Ecart.hXs,
                    action,
                  ],
                ],
              ),
              Ecart.vSm,
              titreW,
              ...sousTitreW,
            ],
          );
        },
      );
    }

    if (!barreEligible) return enteteActuel();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          key: EnteteCompact.barreKey,
          children: <Widget>[
            retour,
            // 4 : la place du titre compte.
            Ecart.hXs,
            Expanded(
              child: suiviDeLaMention(
                titreFocalisable(
                  focusTitre,
                  Semantics(
                    header: true,
                    // Le titre entier, abrege ou non.
                    label: titre,
                    excludeSemantics: true,
                    child: _TitreBarre(
                      titre: titre,
                      style: titreComplet,
                      echelle: EnteteCompact.echelleBarre(context, styleTitre),
                    ),
                  ),
                ),
              ),
            ),
            for (final Widget action in actions) ...<Widget>[Ecart.hXs, action],
          ],
        ),
        ...sousTitreW,
      ],
    );
  }
}

/// Le titre de la barre compacte du telephone. La largeur qui lui reste est
/// **mesuree** (apres le disque retour et les actions rendues, pas estimee :
/// certaines actions de la coquille ne sont pas dessinees) : le titre entier
/// quand il tient sur deux lignes au plus ; sinon ses premiers mots entiers,
/// suivis de « … » (fin de mot, aucun mot coupe : COUPE-MOTS-1), avec le titre
/// entier en infobulle a la pression longue. Un mot seul plus large que la
/// ligne se reduit comme partout dans l'application (`TexteSansCoupure`).
class _TitreBarre extends StatelessWidget {
  const _TitreBarre({
    required this.titre,
    required this.style,
    required this.echelle,
  });

  final String titre;
  final TextStyle style;
  final TextScaler echelle;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext contexte, BoxConstraints c) {
        final String? texte = _titreDeBarre(
          contexte,
          titre,
          style,
          echelle,
          c.maxWidth,
        );
        if (texte == null) {
          // Cas extreme : le mot le plus long ne tient pas (ou un nom compose
          // se couperait au trait d'union) : la reduction bornee habituelle.
          return MediaQuery(
            data: MediaQuery.of(contexte).copyWith(textScaler: echelle),
            child: TexteSansCoupure(
              titre,
              key: EnteteCompact.titreKey,
              style: style,
              nomsComposesEntiers: true,
            ),
          );
        }
        final Widget rendu = Text(
          texte,
          key: EnteteCompact.titreKey,
          style: style,
          // La taille de la barre : un palier au-dessus d'un titre de section,
          // jamais reduite.
          textScaler: echelle,
        );
        // Abrege : le titre entier se lit a la pression longue, comme il se
        // lit au lecteur d'ecran.
        return texte == titre
            ? rendu
            : Tooltip(
                message: titre,
                triggerMode: TooltipTriggerMode.longPress,
                child: rendu,
              );
      },
    );
  }
}

/// Le texte que la barre compacte montre pour [titre] : le titre entier quand il
/// tient dans [largeur] sur deux lignes au plus ; sinon ses premiers mots, la
/// coupe tombant **en fin de mot** sur la deuxieme ligne, suivie de « … »
/// (aucun mot n'est coupe : COUPE-MOTS-1). `null` : un mot seul est plus large
/// que la ligne (ou le premier mot et « … » ne tiennent pas, ou un nom compose
/// se couperait apres son trait d'union), la page garde l'en-tete d'avant.
String? _titreDeBarre(
  BuildContext context,
  String titre,
  TextStyle style,
  TextScaler echelle,
  double largeur,
) {
  if (!largeur.isFinite || largeur <= 0) return null;
  if (_tientSurDeuxLignes(context, titre, style, echelle, largeur)) {
    return titre;
  }
  // Un nom compose (« Classe An-Nour ») qui se couperait apres son trait
  // d'union : abreger perdrait son mot le plus utile (« Classe… »), l'en-tete
  // d'avant montre le titre entier.
  if (!identical(
    sansCoupureAuTrait(
      titre,
      DefaultTextStyle.of(context).style.merge(style),
      Directionality.of(context),
      echelle,
      largeur,
    ),
    titre,
  )) {
    return null;
  }
  // Les fins de mot, lues sur le titre d'origine : les espaces (dont les
  // insecables de la typographie francaise) sont gardees telles quelles.
  final List<int> fins = <int>[
    for (final RegExpMatch m in RegExp('[^ \u00A0]+').allMatches(titre)) m.end,
  ];
  for (int i = fins.length - 2; i >= 0; i--) {
    final String candidat = '${titre.substring(0, fins[i])}\u2026';
    if (_tientSurDeuxLignes(context, candidat, style, echelle, largeur)) {
      return candidat;
    }
  }
  return null;
}

/// Vrai quand [titre], a [style] et [echelle], tient dans [largeur] sur deux
/// lignes au plus, entre ses mots : aucun mot plus large que la ligne, et le
/// nom compose (« Al-Badr ») ne se coupe pas apres son trait d'union. Aucune
/// reduction : la barre compacte garde la taille du titre.
bool _tientSurDeuxLignes(
  BuildContext context,
  String titre,
  TextStyle style,
  TextScaler echelle,
  double largeur,
) {
  if (!largeur.isFinite || largeur <= 0) return false;
  if (largeurMotLePlusLong(context, titre, style, echelle) > largeur) {
    return false;
  }
  final TextStyle complet = DefaultTextStyle.of(context).style.merge(style);
  final TextDirection sens = Directionality.of(context);
  // Un nom compose (« Al-Badr ») qui se couperait apres son trait d'union
  // demanderait un joint invisible dans le texte : la barre garde alors le
  // titre tel quel et laisse l'en-tete d'avant (mots entiers) le servir.
  final String rendu = sansCoupureAuTrait(
    titre,
    complet,
    sens,
    echelle,
    largeur,
  );
  if (!identical(rendu, titre)) return false;
  final TextPainter p = TextPainter(
    text: TextSpan(text: rendu, style: complet),
    textDirection: sens,
    textScaler: echelle,
    maxLines: 2,
  )..layout(maxWidth: largeur);
  final bool depasse = p.didExceedMaxLines;
  p.dispose();
  return !depasse;
}

/// L'en-tete compact, selon l'echelle HIER-1 (SUPERPOS-1, decide par
/// delegation le 05/10).
///
/// A texte agrandi (au-dela de [echelleSeuil]) ou sur une vue basse (sous
/// [hauteurSeuil], telephone en paysage), un titre d'ecran agrandi en
/// proportion prenait le tiers ou la moitie d'un telephone (320 en texte
/// double : « Classe Al-Badr · Jeudi 24 septembre » sur quatre lignes de
/// 56, « Dossiers a valider » et son sous-titre sur la moitie de l'ecran).
/// En mode compact :
///
/// - le titre grandit avec le texte, mais seulement jusqu'a rester **un
///   palier** ([palier]) au-dessus d'un titre de section (`titleLarge`) lui
///   aussi agrandi : la hierarchie HIER-1 tient a la taille rendue (titre
///   d'ecran > titre de section > corps), sans le surplus qui ne sert pas la
///   lecture. Jamais sous la taille du theme ;
/// - le sous-titre descend d'un rang du corps (`bodyMedium`), toujours
///   agrandi a l'echelle de l'appareil, et prend toute la largeur sous la
///   rangee du titre ;
/// - quand le mot le plus long du titre ne tient pas a cote du disque retour
///   et des actions, ceux-ci passent sur une rangee au-dessus et le titre
///   prend toute la largeur (sinon le mot se reduirait sous un titre de
///   section agrandi) ;
/// - un nom compose du titre (« Al-Badr ») ne passe pas a la ligne apres son
///   trait d'union (`TexteSansCoupure.nomsComposesEntiers`).
///
/// Le clavier ne compte pas : la structure ne bascule pas a son ouverture
/// (meme regle que `PageShell`).
abstract final class EnteteCompact {
  /// L'echelle de texte au-dela de laquelle l'en-tete est compact.
  static const double echelleSeuil = 1.3;

  /// La hauteur de vue sous laquelle l'en-tete est compact.
  static const double hauteurSeuil = 800;

  static const double palier = 2;

  /// Le titre de l'en-tete (tests, captures).
  static const Key titreKey = ValueKey<String>('entete-page-titre');

  /// La barre compacte du telephone : retour et titre sur une ligne (tests,
  /// captures).
  static const Key barreKey = ValueKey<String>('entete-page-barre');

  /// La forme a rangee au-dessus du titre (tests, captures).
  static const Key rangeeAuDessusKey = ValueKey<String>(
    'entete-page-rangee-au-dessus',
  );

  /// Le sous-titre de l'en-tete (tests, captures).
  static const Key sousTitreKey = ValueKey<String>('entete-page-sous-titre');

  /// Vrai quand l'en-tete de [context] doit etre compact.
  static bool actif(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) > echelleSeuil ||
      MediaQuery.sizeOf(context).height < hauteurSeuil;

  /// L'echelle du titre [style] dans la barre compacte du telephone : la taille
  /// d'un titre de section (`titleLarge`, a l'echelle de l'appareil) plus un
  /// [palier] (24 en echelle standard, 30 en Interface guidee), donc
  /// strictement plus grand qu'un titre de section. Contrairement a
  /// [echelleTitre], elle peut descendre sous la taille du theme : c'est la
  /// raison d'etre de la barre.
  static TextScaler echelleBarre(BuildContext context, TextStyle style) {
    final TextScaler appareil = MediaQuery.textScalerOf(context);
    final double taille = style.fontSize ?? 0;
    final double section =
        Theme.of(context).textTheme.titleLarge?.fontSize ?? 0;
    if (taille <= 0 || section <= 0) return appareil;
    return TextScaler.linear((appareil.scale(section) + palier) / taille);
  }

  /// L'echelle du titre [style] en mode compact : celle qui le pose un
  /// [palier] au-dessus d'un titre de section agrandi, jamais plus grande
  /// que celle de l'appareil, jamais sous 1.
  static TextScaler echelleTitre(BuildContext context, TextStyle style) {
    final TextScaler appareil = MediaQuery.textScalerOf(context);
    final double taille = style.fontSize ?? 0;
    final double section =
        Theme.of(context).textTheme.titleLarge?.fontSize ?? 0;
    if (taille <= 0) return appareil;
    final double vise = appareil.scale(section) + palier;
    if (appareil.scale(taille) <= vise) return appareil;
    final double facteur = vise / taille;
    return TextScaler.linear(facteur < 1 ? 1 : facteur);
  }
}

/// Enveloppe [titre] dans un [Focus] hors parcours clavier quand [noeud] est
/// donne ; sinon le rend tel quel (aucune semantique ajoutee).
Widget titreFocalisable(FocusNode? noeud, Widget titre) => noeud == null
    ? titre
    : Focus(focusNode: noeud, skipTraversal: true, child: titre);

/// Le disque retour de 48 : surface des superpositions, filet de carte, fleche
/// d'accent miroitee en arabe. Lu « Retour ».
///
/// Le disque affiche s'inscrit dans [FlecheDePage] ; le glissement depuis le
/// bord, la touche Echap (sur ordinateur) et la touche retour du systeme font
/// alors exactement ce que fait ce disque, quelle que soit la page.
class DisqueRetour extends StatefulWidget {
  /// Cree le disque.
  const DisqueRetour({
    required this.onPress,
    super.key,
    this.libelleSemantique,
  });

  /// Le retour.
  final VoidCallback onPress;

  /// Ce qu'annonce le disque ; « Retour » par defaut (« Fermer la piece »
  /// dans la visionneuse plein ecran).
  final String? libelleSemantique;

  @override
  State<DisqueRetour> createState() => _DisqueRetourState();
}

class _DisqueRetourState extends State<DisqueRetour> {
  late final FlecheInscrite _inscrite;

  @override
  void initState() {
    super.initState();
    _inscrite = FlecheDePage.inscrire(
      contexte: () => context,
      fleche: () => widget.onPress,
    );
  }

  @override
  void dispose() {
    _inscrite.retirer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final String nom = widget.libelleSemantique ?? t.commun.entete.retour;
    final EtatHaloCompte? salle = SalleOuverteSurLaPage.de(context);

    final Widget disque = SizedBox.square(
      dimension: AppTouchTarget.standard,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: palette.surfaceOverlay.background,
          border: Border.fromBorderSide(palette.contourCarte.asBorderSide()),
        ),
        child: Center(
          child: IconTheme(
            data: palette.inkAccent.asIconTheme(size: AppSpacing.xxl),
            child: Icon(AppIcons.retour.repos),
          ),
        ),
      ),
    );

    return Pressable(
      onPress: widget.onPress,
      libelleSemantique: salle?.nomAccessible(nom) ?? nom,
      arrondiFocus: AppRadius.arrondiFull,
      child: ExcludeSemantics(
        child: salle == null
            ? disque
            : HaloCompte(
                etat: salle,
                diametre: AppTouchTarget.standard,
                child: disque,
              ),
      ),
    );
  }
}

/// La cloche de l'en-tete, et son point de non-lus.
///
/// **Le point n'existe que pour de vrais non-lus** : [nonLues] vient du service
/// de notifications ; tant qu'aucune source n'existe, il vaut `null` et la
/// cloche n'a pas de point. Lue « Notifications » ou « Notifications, n non
/// lues ».
///
/// **Active sur sa propre page** ([actif]) : icone pleine a l'encre d'accent et
/// etat selectionne, le meme traitement qu'une destination active de la barre.
/// La personne voit ou elle est, la cloche ne se lit plus comme une entree vers
/// une page deja ouverte.
class ClocheNotifications extends StatelessWidget {
  /// Cree la cloche.
  const ClocheNotifications({
    required this.onPress,
    super.key,
    this.nonLues,
    this.libelleSemantique,
    this.actif = false,
    this.icone = AppIcons.notifications,
  });

  /// L'icone dessinee. Une seule cloche par en-tete : celle des notifications ;
  /// l'entree des alertes de la direction porte [AppIcons.avertissement].
  final AppIcon icone;

  /// L'ouverture des notifications (`/tuteur/notifications`).
  final VoidCallback? onPress;

  /// Le nombre de notifications non lues, tel que le service le rend.
  final int? nonLues;

  /// Ce que lit le lecteur d'ecran, quand la cloche dit autre chose que des
  /// notifications non lues : la cloche des alertes de la direction annonce ses
  /// alertes urgentes. Nul : le libelle des notifications.
  final String? libelleSemantique;

  /// La page des notifications est celle qui est ouverte.
  final bool actif;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final bool mobile = AppGabarit.de(context) == Gabarit.mobile;
    final int nombre = nonLues ?? 0;
    final String libelle =
        libelleSemantique ??
        switch (nombre) {
          <= 0 => t.commun.entete.notifications,
          1 => t.commun.entete.notificationsUneNonLue,
          _ => t.commun.entete.notificationsNonLues(nombre: nombre),
        };

    final AppInkColor encre = actif
        ? palette.inkAccent
        : (mobile ? palette.inkStrong : palette.inkMuted);

    return Pressable(
      onPress: onPress,
      libelleSemantique: libelle,
      // Annoncee selectionnee sur sa page seulement ; ailleurs, aucun etat
      // de selection (un bouton seul n'est pas un onglet).
      selectionne: actif ? true : null,
      arrondiFocus: AppRadius.arrondiFull,
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: AppTouchTarget.standard,
          child: Stack(
            children: <Widget>[
              // Trois signaux sur la page ouverte : fond doux, icone pleine a
              // l'encre d'accent, etat selectionne.
              if (actif)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.washAccent.background,
                    ),
                  ),
                ),
              Center(
                child: IconTheme(
                  data: encre.asIconTheme(size: AppSpacing.xxl),
                  child: Icon(icone.resoudre(selectionne: actif)),
                ),
              ),
              if (nombre > 0)
                PositionedDirectional(
                  top: AppSpacing.xs,
                  end: AppSpacing.xs,
                  child: PastilleNombre(
                    nombre: nombre,
                    bordure: palette.surfaceCanvas.background,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
