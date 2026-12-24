import 'package:flutter/material.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/tc_bibliotheque/contenu_arabe.dart';
import '../../core/tc_bibliotheque/couverture_ressource.dart';
import '../../core/tc_bibliotheque/couvertures_livres.dart';
import '../../core/tc_bibliotheque/library_resource.dart';
import '../../core/tc_telechargement/port_etat_offline.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bouton_icone.dart';
import '../../core/widgets/status_pill.dart';
import 'libelles_bibliotheque.dart';
import 'vignette_ressource.dart';

/// La carte d'une ressource.
///
/// Elle porte **toujours** trois choses : la couverture, le titre humain, et
/// l'etat hors ligne nomme. L'etat est une `StatusPill`, donc une pastille **et
/// un mot** : jamais une couleur seule (invariant J7 du depot).
///
/// **Une carte qui ne peut pas s'ouvrir n'est pas pressable, et elle dit
/// pourquoi.** Elle n'est ni grisee ni retiree : la retirer ferait croire a une
/// perte de droit, la griser laisserait chercher le geste qui la reactiverait.
///
/// **Une seule disposition, en ligne.** Une grille de tuiles a ete ecartee pour
/// une raison mesurable : une couverture a un rapport fixe, donc une hauteur
/// qui suit la largeur de sa cellule ; posee dans une grille a hauteur bornee,
/// elle deborde des que la colonne s'elargit. La couverture grandit donc avec
/// le gabarit sans changer de disposition -- voir [largeurVignettePour].
class CarteRessource extends StatelessWidget {
  /// Cree une carte.
  const CarteRessource({
    required this.ressource,
    required this.etatOffline,
    super.key,
    this.onPress,
    this.raisonIndisponible,
    this.couvertureDeposee,
    this.pointDeReprise,
    this.onDetails,
    this.enCours = false,
  });

  /// Ouvre la page du document (son niveau, sa copie, hors ligne) ; `null`
  /// quand la carte y mene deja. Un petit bouton, a cote de la carte : la carte,
  /// elle, ouvre le document.
  final VoidCallback? onDetails;

  /// Le document est en train de s'ouvrir.
  final bool enCours;

  /// Le point de reprise d'un support range pendant la seance (« Reprise a la
  /// page 3 sur 12 »), ou `null`. Une ligne de texte, jamais une couleur seule.
  final String? pointDeReprise;

  /// La ressource presentee.
  final LibraryResource ressource;

  /// Son etat hors ligne, ou `null` : un document qui a son lecteur dans
  /// l'application garde ses pages lui-meme, la carte n'en dit rien.
  final EtatOffline? etatOffline;

  /// L'action au tap. `null` quand la ressource ne peut pas s'ouvrir.
  final VoidCallback? onPress;

  /// Pourquoi la ressource ne s'ouvre pas, en une phrase.
  final String? raisonIndisponible;

  /// La couverture deposee, quand l'appelant sait la charger.
  final Widget? couvertureDeposee;

  /// La largeur de la couverture selon le gabarit.
  ///
  /// Deux valeurs de l'echelle, pas un calcul : 64 sur telephone, 112 des que
  /// la colonne s'elargit. Une couverture de 64 points reste reconnaissable au
  /// pouce ; a 112 elle redevient une couverture de livre.
  static double largeurVignettePour(BuildContext context) =>
      AppGabarit.de(context) == Gabarit.mobile
      ? AppSpacing.respiration
      : AppPage.hauteurChoix;

  @override
  Widget build(BuildContext context) {
    final double largeur = largeurVignettePour(context);

    final Widget vignette = SizedBox(
      width: largeur,
      child: VignetteRessource(
        couverture: CouvertureRessource.pour(ressource),
        livre: CouvertureLivre.de(
          id: ressource.id,
          type: ressource.resourceType,
        ),
        image:
            couvertureDeposee ??
            (ressource.aVignette
                ? ImageVignetteDeposee(resourceId: ressource.id)
                : null),
        compacte: largeur <= AppSpacing.respiration,
      ),
    );

    final Widget carte = AppCard(
      onPress: onPress,
      libelleSemantique: libelleSemantique,
      // TB-RC (TB_RAPPORT §d n. 22) : le nom lu dit deja titre, type et
      // etat ; le texte peint se tait, la carte n'est pas lue deux fois.
      child: ExcludeSemantics(
        excluding: onPress != null,
        // Quand le mot le plus long du titre ne tient pas a cote de la
        // couverture (320 px texte x2, Interface guidee), le texte passe sous
        // la couverture au lieu de couper « Alphabet ».
        child: LayoutBuilder(
          builder: (BuildContext contexte, BoxConstraints c) {
            final TextTheme textes = Theme.of(contexte).textTheme;
            final double place = c.maxWidth - largeur - AppSpacing.lg;
            final bool aCote =
                largeurMotLePlusLong(
                  contexte,
                  ressource.title,
                  textes.titleMedium,
                  MediaQuery.textScalerOf(contexte),
                ) <=
                place;
            if (!aCote) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[vignette, Ecart.vMd, _texte(contexte)],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                vignette,
                Ecart.hLg,
                Expanded(child: _texte(contexte)),
              ],
            );
          },
        ),
      ),
    );
    final VoidCallback? details = onDetails;
    if (details == null) return carte;
    return Stack(
      // La carte recoit la hauteur de sa rangee (`GrilleCartes`), avec ou sans
      // ce bouton.
      fit: StackFit.passthrough,
      children: <Widget>[
        carte,
        PositionedDirectional(
          top: AppSpacing.xs,
          end: AppSpacing.xs,
          child: BoutonIcone(
            icone: AppIcons.info,
            forme: FormeBoutonIcone.nue,
            enCours: enCours,
            libelle: t.tc.bibliotheque.action.details(titre: ressource.title),
            infobulle: t.tc.bibliotheque.action.detailsCourt,
            onPress: details,
          ),
        ),
      ],
    );
  }

  /// La description a montrer, ou `null` quand il n'y en a pas.
  String? get _description {
    final String? d = ressource.description?.trim();
    return d == null || d.isEmpty ? null : d;
  }

  /// Ce que lisent les technologies d'assistance.
  ///
  /// Le titre, le type et l'etat, dans cet ordre : la pastille est marquee
  /// `excludeSemantics`, donc sans cette phrase l'etat hors ligne ne serait
  /// jamais annonce.
  String get libelleSemantique {
    final String? description = _description;
    final EtatOffline? etat = etatOffline;
    final String base =
        '${ressource.title}, ${libelleTypeRessource(ressource.resourceType)}'
        '${etat == null ? '' : ', ${libelleOffline(etat)}'}'
        '${description == null ? '' : '. $description'}';
    final String? reprise = pointDeReprise;
    final String avecReprise = reprise == null ? base : '$base. $reprise';
    final String? raison = raisonIndisponible;
    return raison == null ? avecReprise : '$avecReprise. $raison';
  }

  Widget _texte(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String sousTitre = <String>[
      libelleTypeRessource(ressource.resourceType),
      if (ressource.category.isNotEmpty) ressource.category,
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Le titre et le type passent a la ligne entre leurs mots, jamais
        // tronques (« Les regles du... », « Leçon · Taj... » a 320 px texte x2)
        // ; un mot trop long se reduit, borne.
        Padding(
          // La place du petit bouton de la page du document.
          padding: EdgeInsetsDirectional.only(
            end: onDetails == null ? 0 : AppSpacing.xxxl,
          ),
          child: dirigerContenuArabe(
            ressource.title,
            TexteSansCoupure(
              ressource.title,
              // Un titre arabe (contenu du document) se rend dans la police du
              // Coran ; l'arabe d'interface garde la sienne.
              style: styleContenuArabe(
                ressource.title,
                palette.surfaceRaised.applyTo(
                  textes.titleMedium ?? const TextStyle(),
                ),
              ),
            ),
          ),
        ),
        Ecart.vXs,
        TexteSansCoupure(
          sousTitre,
          style: palette.inkMuted.applyTo(
            textes.bodySmall ?? const TextStyle(),
          ),
        ),
        // La description courte du document : ce qu'on y trouve, avant de
        // l'ouvrir ; obligatoire pour un lien externe.
        if (_description != null) ...<Widget>[
          Ecart.vXs,
          dirigerContenuArabe(
            _description!,
            TexteSansCoupure(
              _description!,
              style: styleContenuArabe(
                _description!,
                palette.surfaceRaised.applyTo(
                  textes.bodySmall ?? const TextStyle(),
                ),
              ),
            ),
          ),
        ],
        if (pointDeReprise != null) ...<Widget>[
          Ecart.vSm,
          Text(
            pointDeReprise!,
            style: palette.inkStrong.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
        ],
        if (etatOffline case final EtatOffline etat) ...<Widget>[
          Ecart.vSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: StatusPill(libelle: libelleOffline(etat), ton: tonDe(etat)),
          ),
        ],
        if (raisonIndisponible != null) ...<Widget>[
          Ecart.vSm,
          Text(
            raisonIndisponible!,
            style: palette.inkWarning.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
        ],
      ],
    );
  }

  /// Le ton d'un etat hors ligne.
  ///
  /// **Aucun etat n'est une alerte.** Une ressource pas encore telechargee
  /// n'est pas un probleme : c'est l'etat normal de la plupart des supports.
  /// Reserver le rouge a ce qui est reellement casse est ce qui lui garde son
  /// pouvoir d'alerte.
  static TonEtat tonDe(EtatOffline etat) => switch (etat) {
    EtatOffline.telecharge => TonEtat.succes,
    EtatOffline.enCours => TonEtat.accent,
    EtatOffline.enCache ||
    EtatOffline.aTelecharger ||
    EtatOffline.indisponible => TonEtat.neutre,
  };
}
