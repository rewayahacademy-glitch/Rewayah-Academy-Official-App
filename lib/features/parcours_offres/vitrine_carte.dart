// VT-CARTES-E (directeur, 01/12/2026 : « sur les choix les détails différents
// d'un choix à l'autre. Tu as abandonné la maquette » ; « il faut donner tous
// les détails nécessaires y compris le prix ») : la carte d'une place, la meme
// pour la famille et pour la direction, qui suit la maquette validee
// (`docs/current/GESTION-CLASSES/maquettes/classes.html`, `carteV`) : le moment
// de la journee, la grande heure, « chez vous · toute l'annee », les jours,
// l'etat, puis **toujours** la langue, le public, les enseignants, la duree et
// le prix. Choisir la carte ne fait qu'ajouter « Choisie » et la bordure.
//
// Deux sortes seulement a l'ecran (directeur : « S'il doit y en avoir c'est
// entre les vraies salles avec enseignant et les échantillons ») : une classe
// ouverte dit « Classe ouverte, avec son enseignant » ; un creneau publie a la
// main et une cellule du moteur disent « Place disponible », meme carte.
//
// Toute la carte se touche (K-58). Aucun bouton de choix dans la carte :
// l'unique bouton « Choisir ce creneau » est celui de la page (PageParcours).
// La direction peut y poser une petite action ([action]) : retirer un creneau
// publie a la main.
//
// Rien n'est calcule ici : l'ordre, les jours, l'heure et les nombres viennent
// du serveur, le prix de `tarifs_publics()`. Un nombre que le serveur ne rend
// pas n'a pas de ligne.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/finance/montant.dart';
import '../../core/finance/tarifs_publics.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/offres/format_cours.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/offres/service_offres.dart';
import '../../core/offres/vitrine.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/status_pill.dart';
import '../cours_individuel/cartes_choix_cours.dart' show phrasesPrix;
import 'libelles_vitrine.dart';

/// Les lignes de detail d'une carte, dans l'ordre de la maquette : langue,
/// public, enseignants, duree, prix. Une ligne que le serveur ne permet pas
/// d'ecrire est absente. Pure, pour que la famille et la direction lisent les
/// memes lignes.
List<(AppIcon, String, String)> lignesCarteVitrine({
  required CarteVitrine carte,
  required List<LangueCours> langues,
  required String? tranche,
  required Montant? prix,
  ReglesAcademie? regles,
  bool adulte = false,
  PrixAccorde? accorde,
}) {
  final String? langue = nomLangueVitrine(carte.langue, langues);
  final bool feminin =
      carte.cote == CoteVitrine.filles || carte.cote == CoteVitrine.femmes;
  final String? public = phrasePublic(carte.cote);
  final String? ligneTranche = public == null
      ? (tranche == null ? null : majuscule(tranche))
      : tranche == null
      ? public
      : t.vitrine.publicDe(public: public, tranche: tranche);
  final String? enseignants = carte.sorte == SorteCarteVitrine.classe
      ? null
      : phraseEnseignants(carte.nbEnseignants, feminin: feminin);
  final int? duree = carte.creneaux.firstOrNull?.duree;
  return <(AppIcon, String, String)>[
    if (langue != null)
      (
        AppIcons.langue,
        'langue',
        carte.deuxiemeLangue
            ? t.placer.langue.carteSeconde(langue: langue)
            : t.vitrine.enLangue(langue: langue),
      ),
    (
      AppIcons.eleves,
      'public',
      classeEtTaille(
        ligneTranche,
        regles: regles,
        adulte: adulte,
        ouverte: carte.sorte == SorteCarteVitrine.classe,
      ),
    ),
    if (enseignants != null) (AppIcons.personne, 'enseignants', enseignants),
    if (duree != null)
      (
        AppIcons.horloge,
        'duree',
        LibellesGroupe.insecable(t.vitrine.duree(duree: duree)),
      ),
    if (prix != null) (AppIcons.paiements, 'prix', _texteDuPrix(prix, accorde)),
  ];
}

/// Le prix du mois ; pour une famille a qui la direction a accorde un prix, le
/// sien, jusqu'a quand, puis le prix public (les memes mots que la page du
/// choix).
String _texteDuPrix(Montant public, PrixAccorde? accorde) {
  final ({String prix, String? ensuite}) p = phrasesPrix(
    public,
    accorde: accorde,
    format: FormatCours.classe,
  );
  return <String>[p.prix, ?p.ensuite].join('\n');
}

/// L'etat d'une carte, dit : « Classe ouverte, avec son enseignant » pour une
/// vraie classe, « Place disponible » pour tout le reste.
String etatCarteVitrine(CarteVitrine carte) {
  if (carte.sorte != SorteCarteVitrine.classe) return t.vitrine.placeDisponible;
  final bool feminin =
      carte.cote == CoteVitrine.filles || carte.cote == CoteVitrine.femmes;
  return feminin ? t.vitrine.classeOuverteF : t.vitrine.classeOuverte;
}

/// La carte d'une place.
class CarteVitrineVue extends ConsumerWidget {
  /// Cree la carte.
  const CarteVitrineVue({
    required this.carte,
    required this.choisie,
    required this.onChoisir,
    this.tranche,
    this.adulte = false,
    this.accorde,
    this.action,
    this.ouvrirEnseignants,
    super.key,
  });

  /// Sur la carte **choisie**, la ligne « N enseignantes disponibles » devient
  /// un lien discret vers « Nos enseignants » ; `null` (la direction, une carte
  /// non choisie) : la ligne reste un texte.
  final VoidCallback? ouvrirEnseignants;

  /// La carte du serveur.
  final CarteVitrine carte;

  /// Vrai quand la famille l'a choisie : « Choisie » et la bordure.
  final bool choisie;

  /// Choisit la carte ; `null` : la carte se lit seulement (hors ligne,
  /// direction).
  final VoidCallback? onChoisir;

  /// La tranche d'age de l'eleve, ecrite par l'application.
  final String? tranche;

  /// Vrai pour un public adulte : le prix lu est celui d'un adulte.
  final bool adulte;

  /// Le prix accorde a l'eleve ; `null` chez la direction, ou sans accord.
  final PrixAccorde? accorde;

  /// Une petite action de la direction, en bas de la carte (retirer un
  /// creneau publie a la main) ; `null` chez la famille.
  final Widget? action;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final List<(AppIcon, String, String)> details = lignesCarteVitrine(
      carte: carte,
      langues: ref.watch(languesCoursProvider).value ?? const <LangueCours>[],
      tranche: tranche,
      prix: ref.watch(prixPublicsProvider).value?.pour(adulte: adulte),
      regles: ref.watch(reglesAcademieProvider).value,
      adulte: adulte,
      accorde: accorde,
    );
    final int heure = carte.creneaux.firstOrNull?.heure ?? 12;
    final IconThemeData encreDouce = palette.inkMuted.asIconTheme(
      size: AppSpacing.xl,
    );

    return AppCard(
      key: ValueKey<String>('carte-${carte.jeton}'),
      onPress: onChoisir,
      selectionnee: choisie,
      libelleSemantique: creneauDeCarte(carte),
      actions: action,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Semantics(
                label: libelleMoment(heure),
                child: IconTheme(
                  data: encreDouce,
                  child: Icon(iconeMoment(heure).repos),
                ),
              ),
              // « Dernieres places » et « Choisie » ensemble debordaient de la
              // carte au telephone (119 points a 320, texte x1) ; elles passent
              // a la ligne, « Choisie » reste au bout de la ligne.
              if (carte.dernieresPlaces || choisie) ...<Widget>[
                Ecart.hSm,
                Expanded(
                  child: Wrap(
                    alignment: carte.dernieresPlaces
                        ? WrapAlignment.spaceBetween
                        : WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: <Widget>[
                      // CY-E1 : moins d'une classe de places restantes (le
                      // serveur le dit) ; la seule ligne ajoutee a la carte
                      // de #791.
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
                          marqueur: Icon(
                            AppIcons.succes.repos,
                            size: AppSpacing.lg,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          Ecart.vSm,
          TexteSansCoupure(
            heuresDeCarte(carte.creneaux),
            style: (textes.displayLarge ?? const TextStyle()).copyWith(
              fontSize: AppTypography.tailleHeureCarte,
              height: 1,
            ),
          ),
          Ecart.vXs,
          Text(
            carte.creneaux.any((CreneauVitrine c) => c.varieSelonSaison)
                ? t.vitrine.heureSaison
                : t.vitrine.heureToutAnnee,
            style: palette.inkMuted.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
          Ecart.vSm,
          TexteSansCoupure(
            joursDeCarte(carte.creneaux),
            style: textes.titleMedium,
          ),
          Ecart.vMd,
          // La ligne d'etat de la maquette (`carteV`) : l'etat, puis « Ce
          // creneau ouvre plus vite » quand le serveur le dit (d'autres
          // familles ont deja demande ce creneau ; jamais leur nombre, R11).
          // Meme carte pour toute place, un badge de plus.
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              StatusPill(
                key: ValueKey<String>('carte-etat-${carte.jeton}'),
                libelle: etatCarteVitrine(carte),
                ton: TonEtat.succes,
              ),
              if (carte.ouvrePlusVite)
                StatusPill(
                  key: ValueKey<String>('carte-ouvre-plus-vite-${carte.jeton}'),
                  libelle: t.vtDemandeRang.ouvrePlusVite,
                  ton: TonEtat.accent,
                ),
            ],
          ),
          if (details.isNotEmpty) ...<Widget>[
            Ecart.vSm,
            for (final (AppIcon icone, String quoi, String texte) in details)
              Padding(
                key: ValueKey<String>('carte-$quoi-${carte.jeton}'),
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Row(
                  // Le prix de la famille tient sur plusieurs lignes : son
                  // icone reste a cote de la premiere.
                  crossAxisAlignment: texte.contains('\n')
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.center,
                  children: <Widget>[
                    ExcludeSemantics(
                      child: Icon(
                        icone.repos,
                        size: AppSpacing.lg,
                        color: palette.inkMuted.asIconTheme().color,
                      ),
                    ),
                    Ecart.hSm,
                    Expanded(
                      child:
                          quoi == 'enseignants' &&
                              choisie &&
                              ouvrirEnseignants != null
                          ? LienFleche(
                              key: ValueKey<String>(
                                'carte-lien-enseignants-${carte.jeton}',
                              ),
                              libelle: texte,
                              onPress: ouvrirEnseignants,
                              annonceLien: true,
                              alignerEnDebut: true,
                            )
                          : TexteSansCoupure(texte, style: textes.bodyMedium),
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
    this.adulte = false,
    this.accorde,
    this.actionDe,
    this.ouvrirEnseignants,
    super.key,
  });

  /// Ouvre « Nos enseignants » depuis la carte choisie (famille seulement).
  final void Function(CarteVitrine carte)? ouvrirEnseignants;

  /// Les cartes, dans l'ordre du serveur.
  final List<CarteVitrine> cartes;

  /// Le jeton de la carte choisie.
  final String? choisie;

  /// Choisit une carte ; `null` : lecture seule.
  final void Function(CarteVitrine carte)? onChoisir;

  /// La tranche d'age de l'eleve.
  final String? tranche;

  /// Vrai pour un public adulte (le prix lu).
  final bool adulte;

  /// Le prix accorde a l'eleve ; `null` chez la direction, ou sans accord.
  final PrixAccorde? accorde;

  /// La petite action de la direction sur une carte, ou `null`.
  final Widget? Function(CarteVitrine carte)? actionDe;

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
                adulte: adulte,
                accorde: accorde,
                action: actionDe?.call(carte),
                ouvrirEnseignants: ouvrirEnseignants == null
                    ? null
                    : () => ouvrirEnseignants!(carte),
                onChoisir: onChoisir == null ? null : () => onChoisir!(carte),
              ),
            ),
        ],
      );
    },
  );
}
