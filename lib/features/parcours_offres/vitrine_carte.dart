// VT-STOCK-E (directeur, 01/12/2026) : la carte d'une place. Toute la carte se
// touche (K-58) : le toucher la choisit et l'ouvre sur place (langue, public,
// enseignants disponibles, duree). L'etat choisi se voit sur toute la carte
// (`AppCard.selectionnee`) et par le mot « Choisie », jamais par la couleur
// seule. Aucun bouton dans la carte : l'unique bouton « Choisir ce creneau »
// est celui de la page (PageParcours).
//
// Rien n'est calcule ici : l'ordre, les jours, l'heure et les nombres viennent
// du serveur. Un nombre que le serveur ne rend pas n'a pas de ligne.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/offres/service_offres.dart';
import '../../core/offres/vitrine.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/status_pill.dart';
import 'libelles_vitrine.dart';

/// La carte d'une place.
class CarteVitrineVue extends ConsumerWidget {
  /// Cree la carte.
  const CarteVitrineVue({
    required this.carte,
    required this.choisie,
    required this.onChoisir,
    this.tranche,
    super.key,
  });

  /// La carte du serveur.
  final CarteVitrine carte;

  /// Vrai quand la famille l'a choisie : elle est alors ouverte.
  final bool choisie;

  /// Choisit la carte ; `null` : la carte se lit seulement (hors ligne).
  final VoidCallback? onChoisir;

  /// La tranche d'age de l'eleve, ecrite par l'application.
  final String? tranche;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final List<LangueCours> lues =
        ref.watch(languesCoursProvider).value ?? const <LangueCours>[];
    final String? langue = nomLangueVitrine(carte.langue, lues);
    final bool feminin =
        carte.cote == CoteVitrine.filles || carte.cote == CoteVitrine.femmes;
    final String? public = phrasePublic(carte.cote);
    final String? enseignants = phraseEnseignants(
      carte.nbEnseignants,
      feminin: feminin,
    );
    final int? duree = carte.creneaux.firstOrNull?.duree;
    final List<String> classe = <String>[
      if (langue != null) t.vitrine.enLangue(langue: langue),
      if (public != null)
        tranche == null
            ? public
            : t.vitrine.publicDe(public: public, tranche: tranche!),
    ];
    final List<(IconData, String)> details = <(IconData, String)>[
      if (classe.isNotEmpty) (AppIcons.langue.repos, classe.join(' · ')),
      if (enseignants != null) (AppIcons.personne.repos, enseignants),
      if (duree != null)
        (
          AppIcons.horloge.repos,
          LibellesGroupe.insecable(t.vitrine.duree(duree: duree)),
        ),
    ];

    return AppCard(
      key: ValueKey<String>('carte-${carte.jeton}'),
      onPress: onChoisir,
      selectionnee: choisie,
      libelleSemantique: creneauDeCarte(carte),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              StatusPill(
                libelle: t.vitrine.placeDisponible,
                ton: TonEtat.succes,
              ),
              // CY-E1 : moins d'une classe de places restantes (le serveur
              // le dit).
              if (carte.dernieresPlaces)
                StatusPill(
                  key: const ValueKey<String>('carte-dernieres-places'),
                  libelle: t.cy.vitrine.dernieresPlaces,
                  ton: TonEtat.avertissement,
                ),
              if (choisie)
                StatusPill(
                  key: const ValueKey<String>('carte-choisie'),
                  libelle: t.vitrine.placeChoisie,
                  ton: TonEtat.accent,
                  marqueur: Icon(AppIcons.succes.repos, size: AppSpacing.lg),
                ),
            ],
          ),
          Ecart.vMd,
          Text(
            heuresDeCarte(carte.creneaux),
            style: textes.displayLarge?.copyWith(
              fontSize: AppTypography.tailleHeureCarte,
              height: 1,
            ),
          ),
          Ecart.vXs,
          TexteSansCoupure(
            joursDeCarte(carte.creneaux),
            style: textes.titleMedium,
          ),
          Text(
            carte.creneaux.any((CreneauVitrine c) => c.varieSelonSaison)
                ? t.vitrine.heureSaison
                : t.vitrine.heureToutAnnee,
            style: palette.inkMuted.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
          if (choisie && details.isNotEmpty) ...<Widget>[
            Ecart.vMd,
            for (final (IconData icone, String texte) in details)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Row(
                  children: <Widget>[
                    ExcludeSemantics(
                      child: Icon(
                        icone,
                        size: AppSpacing.lg,
                        color: palette.inkMuted.asIconTheme().color,
                      ),
                    ),
                    Ecart.hSm,
                    Expanded(
                      child: TexteSansCoupure(texte, style: textes.bodyMedium),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Les cartes, en grille : une colonne au telephone, deux des 600 points,
/// trois des 960 ; jamais une colonne de telephone etiree. L'ordre est celui
/// du serveur.
class GrilleVitrine extends StatelessWidget {
  /// Cree la grille.
  const GrilleVitrine({
    required this.cartes,
    required this.choisie,
    required this.onChoisir,
    this.tranche,
    super.key,
  });

  /// Les cartes, dans l'ordre du serveur.
  final List<CarteVitrine> cartes;

  /// Le jeton de la carte choisie.
  final String? choisie;

  /// Choisit une carte ; `null` : lecture seule.
  final void Function(CarteVitrine carte)? onChoisir;

  /// La tranche d'age de l'eleve.
  final String? tranche;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final int colonnes = c.maxWidth < 600
          ? 1
          : c.maxWidth < 960
          ? 2
          : 3;
      const double ecart = AppSpacing.lg;
      final double largeur = (c.maxWidth - ecart * (colonnes - 1)) / colonnes;
      return Wrap(
        spacing: ecart,
        runSpacing: ecart,
        children: <Widget>[
          for (final CarteVitrine carte in cartes)
            SizedBox(
              width: largeur,
              child: CarteVitrineVue(
                carte: carte,
                choisie: choisie == carte.jeton,
                tranche: tranche,
                onChoisir: onChoisir == null ? null : () => onChoisir!(carte),
              ),
            ),
        ],
      );
    },
  );
}
