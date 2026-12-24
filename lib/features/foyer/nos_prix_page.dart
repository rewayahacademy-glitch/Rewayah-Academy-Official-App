// « Nos prix, en toute transparence » : pour le tuteur et l'eleve adulte,
// atteinte depuis leurs finances.
//
// La repartition de chaque paiement d'un eleve, **en pourcentages seulement** :
// aucun montant de charge, aucune paie horaire. Les parts viennent du serveur
// (`politique_commerciale_famille`, table versionnee `repartitions_paiement`) ;
// aucune n'est ecrite ici. En tete, la base du calcul et le fait que l'academie
// n'est pas encore rentable ; sous chaque depense, le nom de ce qui est paye,
// sans montant ; sous l'enseignant, sa part pour un enfant et pour un adulte
// (directeur, 23 et 24/12/2026). Puis quatre paragraphes fixes : pourquoi pas
// les magasins d'applications, les taxes, les prix peuvent augmenter, pourquoi des
// pourcentages et non des montants.
//
// Etats : chargement, contenu, vide (aucune repartition publiee), erreur, hors
// ligne, et production sans source (`CapaciteIndisponible`).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/finance/politique_famille.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/texte_tout_lire.dart';
import 'finances_foyer.dart';
import 'ligne_membre.dart' show dateEcheance;

/// Une part en pour mille, dite en pourcentage au dixieme : 470 -> « 47 % »,
/// 11 -> « 1,1 % » (« 1٫1 ٪ » en arabe). Fonction pure.
String partEnPourcent(int pourMille) =>
    t.argent.transparence.part(valeur: _dixiemes(pourMille));

/// Le nombre seul, sans son signe : 459 -> « 45,9 ».
String _dixiemes(int pourMille) {
  final int dixieme = pourMille % 10;
  return dixieme == 0
      ? '${pourMille ~/ 10}'
      : '${pourMille ~/ 10}${t.argent.transparence.virgule}$dixieme';
}

/// Le libelle d'un poste de la repartition.
String libellePoste(PosteRepartition poste) {
  return switch (poste) {
    PosteRepartition.enseignant => t.argent.transparence.postes.enseignant,
    PosteRepartition.fraisCarteChange =>
      t.argent.transparence.postes.fraisCarteChange,
    PosteRepartition.fraisEnvoiPaie =>
      t.argent.transparence.postes.fraisEnvoiPaie,
    PosteRepartition.visioconference =>
      t.argent.transparence.postes.visioconference,
    PosteRepartition.applicationHebergement =>
      t.argent.transparence.postes.applicationHebergement,
    PosteRepartition.emails => t.argent.transparence.postes.emails,
    PosteRepartition.stockage => t.argent.transparence.postes.stockage,
    PosteRepartition.comptabilite => t.argent.transparence.postes.comptabilite,
    PosteRepartition.developpement =>
      t.argent.transparence.postes.developpement,
    PosteRepartition.administration =>
      t.argent.transparence.postes.administration,
    PosteRepartition.impotSocietes =>
      t.argent.transparence.postes.impotSocietes,
    PosteRepartition.benefice => t.argent.transparence.postes.benefice,
  };
}

/// Ce qui est paye sous un poste, sans montant ; `null` : rien a ajouter (le
/// benefice et l'impot n'ont que leur ligne ; l'enseignant sans part par public
/// rendue, ou avec une seule part pour tous).
String? detailPoste(PartPoste part, RepartitionPaiement repartition) {
  final int? enfant = repartition.partEnseignantEnfant;
  final int? adulte = repartition.partEnseignantAdulte;
  return switch (part.poste) {
    PosteRepartition.enseignant =>
      enfant == null || adulte == null || enfant == adulte
          ? null
          : t.argent.transparence.enseignantParPublic(
              enfant: _dixiemes(enfant),
              adulte: _dixiemes(adulte),
              moyenne: _dixiemes(part.pourMille),
            ),
    PosteRepartition.fraisCarteChange =>
      t.argent.transparence.details.fraisCarteChange,
    PosteRepartition.fraisEnvoiPaie =>
      t.argent.transparence.details.fraisEnvoiPaie,
    PosteRepartition.visioconference =>
      t.argent.transparence.details.visioconference,
    PosteRepartition.applicationHebergement =>
      t.argent.transparence.details.applicationHebergement,
    PosteRepartition.emails => t.argent.transparence.details.emails,
    PosteRepartition.stockage => t.argent.transparence.details.stockage,
    PosteRepartition.comptabilite => t.argent.transparence.details.comptabilite,
    PosteRepartition.developpement =>
      t.argent.transparence.details.developpement,
    PosteRepartition.administration =>
      t.argent.transparence.details.administration,
    PosteRepartition.impotSocietes || PosteRepartition.benefice => null,
  };
}

/// La page « Nos prix, en toute transparence ».
class NosPrixPage extends ConsumerWidget {
  /// Cree la page.
  const NosPrixPage({required this.onRetour, super.key});

  /// Le retour vers les finances d'ou elle a ete ouverte.
  final VoidCallback onRetour;

  /// La carte de la repartition.
  static const Key repartitionCle = Key('prix.repartition');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PageShell(
      titre: t.argent.transparence.titre,
      onRetour: onRetour,
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppPage.largeurLecture),
          child: _Etats(lecture: ref.watch(politiqueActiveProvider)),
        ),
      ),
    );
  }
}

class _Etats extends ConsumerWidget {
  const _Etats({required this.lecture});

  final AsyncValue<PolitiqueFamille> lecture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Object? erreur = lecture.hasError ? lecture.error : null;
    if (erreur is CapaciteIndisponible) {
      return EtatSysteme(
        nature: NatureEtat.indisponible,
        portee: PorteeEtat.page,
        titre: t.argent.transparence.indisponibleTitre,
        phrase: t.argent.transparence.indisponiblePhrase,
        dependance: erreur.dependance,
      );
    }
    void relire() => ref.invalidate(politiqueActiveProvider);
    if (erreur != null) {
      return (ref.watch(horsLigneProvider).value ?? false)
          ? EtatSansDonnees(
              quoi: t.argent.transparence.sansDonnees,
              onAction: relire,
            )
          : EtatSysteme(
              nature: NatureEtat.echecServeur,
              titre: t.argent.transparence.erreurTitre,
              onAction: relire,
            );
    }
    if (!lecture.hasValue) return const Skeleton.liste(lignes: 6);
    final RepartitionPaiement? repartition = lecture.requireValue.repartition;
    if (repartition == null) {
      return EtatSysteme(
        nature: NatureEtat.aucunResultat,
        titre: t.argent.transparence.videTitre,
        phrase: t.argent.transparence.videPhrase,
      );
    }
    return _Contenu(repartition: repartition);
  }
}

class _Contenu extends StatelessWidget {
  const _Contenu({required this.repartition});

  final RepartitionPaiement repartition;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle corps = palette.inkStrong.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final TextStyle note = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    Widget titre(String texte) => Semantics(
      header: true,
      child: Text(
        texte,
        style: palette.inkStrong.applyTo(
          textes.titleMedium ?? const TextStyle(),
        ),
      ),
    );
    // La somme affichee est celle des parts rendues (l'adaptateur refuse une
    // repartition qui ne fait pas 1000) : jamais un « 100 % » ecrit en dur.
    final int somme = repartition.postes.fold<int>(
      0,
      (int s, PartPoste p) => s + p.pourMille,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          t.argent.transparence.base(
            total:
                repartition.baseElevesEnfants + repartition.baseElevesAdultes,
          ),
          style: corps,
        ),
        Ecart.vSm,
        Text(t.argent.transparence.intro, style: corps),
        Ecart.vXl,
        titre(t.argent.transparence.repartitionTitre),
        Text(
          t.argent.transparence.version(
            date: dateEcheance(repartition.dateEffet),
          ),
          style: note,
        ),
        Ecart.vSm,
        AppCard(
          key: NosPrixPage.repartitionCle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final PartPoste p in repartition.postes)
                _LignePoste(part: p, detail: detailPoste(p, repartition)),
              const Divider(),
              LigneCleValeur(
                cle: t.argent.transparence.total,
                valeur: partEnPourcent(somme),
                chiffres: true,
                valeurEnFin: true,
                valeurForte: true,
              ),
            ],
          ),
        ),
        Ecart.vSm,
        Text(t.argent.transparence.rangement, style: note),
        Ecart.vXs,
        TexteToutLire.portion(
          t.argent.transparence.estimation(
            enfants: repartition.baseElevesEnfants,
            adultes: repartition.baseElevesAdultes,
          ),
          style: note,
        ),
        Ecart.vXxl,
        titre(t.argent.transparence.magasinsTitre),
        Ecart.vXs,
        TexteToutLire.portion(
          t.argent.transparence.magasinsPhrase,
          style: corps,
        ),
        Ecart.vXxl,
        titre(t.argent.transparence.taxesTitre),
        Ecart.vXs,
        TexteToutLire.portion(t.argent.transparence.taxesPhrase, style: corps),
        Ecart.vXxl,
        titre(t.argent.transparence.hausseTitre),
        Ecart.vXs,
        TexteToutLire.portion(t.argent.transparence.haussePhrase, style: corps),
        Ecart.vXxl,
        titre(t.argent.transparence.montantsTitre),
        Ecart.vXs,
        TexteToutLire.portion(
          t.argent.transparence.montantsPhrase,
          style: corps,
        ),
      ],
    );
  }
}

/// Un poste : son nom, sa part au bord de fin, puis ce qui est paye, sur toute
/// la largeur de la carte.
class _LignePoste extends StatelessWidget {
  const _LignePoste({required this.part, required this.detail});

  final PartPoste part;

  final String? detail;

  @override
  Widget build(BuildContext context) {
    final String poste = libellePoste(part.poste);
    final String pourcent = partEnPourcent(part.pourMille);
    final String lu = t.argent.transparence.posteSemantique(
      poste: poste,
      part: pourcent,
    );
    final String? precision = detail;
    return Semantics(
      label: precision == null ? lu : '$lu. $precision',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          LigneCleValeur(
            cle: poste,
            valeur: pourcent,
            chiffres: true,
            valeurEnFin: true,
          ),
          if (precision != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                precision,
                style: AppPalette.of(context).inkMuted.applyTo(
                  Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
