// GESTION-CLASSES, CL-E2 : les morceaux de la page Classes qui se montrent
// plusieurs fois (liste, grille, projection) : la jauge des places, les
// pastilles de signaux, la carte d'une classe, la grille adaptative.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/i18n/isolat_bidi.dart' show enTeteArabe;
import '../../core/i18n/strings.g.dart';
import '../../core/planning/service_planning.dart' show Creneau;
import '../../core/tc_horloge/creneau_chez_moi.dart';
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/status_pill.dart';
import 'libelles_classes.dart';

/// La jauge des places : l'effectif contre la capacite. Un trait, jamais la
/// seule information : le nombre « 3 / 5 » est dit a cote.
class JaugeEffectif extends StatelessWidget {
  /// Cree la jauge.
  const JaugeEffectif({
    required this.effectif,
    required this.capacite,
    this.largeur = AppSpacing.respiration - AppSpacing.xs,
    super.key,
  });

  /// Les eleves actifs.
  final int effectif;

  /// La capacite.
  final int capacite;

  /// La largeur du trait.
  final double largeur;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final double part = capacite <= 0
        ? 0
        : (effectif / capacite).clamp(0, 1).toDouble();
    return ExcludeSemantics(
      child: SizedBox(
        width: largeur,
        height: AppSpacing.xs,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surfaceSunken.background,
            borderRadius: AppRadius.arrondiFull,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: part,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.surfacePrimary.background,
                  borderRadius: AppRadius.arrondiFull,
                ),
                child: const SizedBox(height: AppSpacing.xs),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// « 3 / 5 », les chiffres toujours dans le meme sens (arabe compris).
class EffectifSur extends StatelessWidget {
  /// Cree le nombre.
  const EffectifSur({required this.classe, super.key});

  /// La ligne.
  final LigneClasse classe;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            TextSpan(text: '${classe.effectif}', style: textes.labelLarge),
            TextSpan(text: ' / ${classe.capacite}'),
          ],
        ),
        style: textes.bodyMedium,
      ),
    );
  }
}

/// Les signaux montres d'une ligne : [max] pastilles, puis « +n ».
class PastillesSignaux extends StatelessWidget {
  /// Cree les pastilles.
  const PastillesSignaux({required this.classe, this.max = 3, super.key});

  /// La ligne.
  final LigneClasse classe;

  /// Le nombre de pastilles montrees avant « +n ».
  final int max;

  @override
  Widget build(BuildContext context) {
    final List<SignalDit> tous = signauxDeClasse(classe);
    final List<SignalDit> vus = tous.take(max).toList();
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (final SignalDit s in vus)
          StatusPill(libelle: s.libelle, ton: s.ton),
        if (tous.length > vus.length)
          Text(
            '+${tous.length - vus.length}',
            style: Theme.of(context).textTheme.labelMedium,
          ),
      ],
    );
  }
}

/// La phase d'une classe, en pastille.
class PastillePhase extends StatelessWidget {
  /// Cree la pastille.
  const PastillePhase({required this.phase, super.key});

  /// La phase.
  final PhaseClasse phase;

  @override
  Widget build(BuildContext context) => StatusPill(
    libelle: libellePhaseClasse(phase),
    ton: tonPhaseClasse(phase),
  );
}

/// L'horaire d'une ligne, a l'heure de la personne, puis a celle de La
/// Mecque (B1, 13/11/2026) : une ligne par creneau. Une classe fermee n'en a
/// plus.
String horaireDeClasse(LigneClasse c, Map<String, FuseauVu?> fuseaux) => c
    .creneaux
    .map(
      (CreneauLigneClasse k) => enTeteArabe(
        libelleCreneauLu(fuseaux, (
          jour: k.jour.clamp(1, 7),
          heure: k.heure,
          fuseau: c.fuseau,
        ), minute: k.minute),
      ),
    )
    .join('\n');

/// Les fuseaux d'une liste de lignes, lus pour la personne : a appeler dans
/// `build`.
Map<String, FuseauVu?> fuseauxDesLignes(
  WidgetRef ref,
  Iterable<LigneClasse> lignes,
) => fuseauxDesCreneaux(ref, lignes.map((LigneClasse c) => c.fuseau));

/// Le creneau le plus proche d'une ligne, ou `null`.
Creneau? premierCreneau(LigneClasse c) => c.creneaux.isEmpty
    ? null
    : Creneau(
        jour: c.creneaux.first.jour,
        heure: c.creneaux.first.heure,
        minute: c.creneaux.first.minute,
        fuseau: c.fuseau,
      );

/// La carte d'une classe (vue « Grille ») : nom, public, phase, horaire,
/// enseignant, places, langue, signaux. Toucher la carte ouvre la classe.
class CarteClasse extends StatelessWidget {
  /// Cree la carte.
  const CarteClasse({
    required this.classe,
    required this.horaire,
    required this.onOuvrir,
    super.key,
  });

  /// La ligne.
  final LigneClasse classe;

  /// L'horaire deja mis en mots.
  final String horaire;

  /// Ouvre la classe.
  final VoidCallback onOuvrir;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final String? ens = nomEnseignantClasse(classe);
    final String nom = nomDeClasse(classe);
    return AppCard(
      onPress: onOuvrir,
      lien: true,
      libelleSemantique: t.ge.classes.ouvrirLigne(nom: nom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.sm,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.md,
            children: <Widget>[
              Expanded(
                child: AvatarNom.enLigne(
                  prenom: classe.libelle,
                  nom: nom,
                  diametre: AppAvatar.petit,
                  roleWidget: Text(
                    libellePublicClasse(classe),
                    style: palette.inkMuted.applyTo(textes.bodySmall!),
                  ),
                ),
              ),
              PastillePhase(phase: classe.phase),
            ],
          ),
          if (classe.fermee)
            Text(
              classe.motifFin ?? '',
              style: palette.inkMuted.applyTo(textes.bodyMedium!),
            )
          else ...<Widget>[
            Text(horaire, style: textes.titleSmall),
            Row(
              spacing: AppSpacing.md,
              children: <Widget>[
                Expanded(
                  child: ens == null
                      ? Text(
                          t.ge.classes.sansEnseignant,
                          style: textes.bodyMedium,
                        )
                      : EnseignantDeLaClasse(
                          classe: classe,
                          style: textes.bodyMedium,
                        ),
                ),
                EffectifSur(classe: classe),
              ],
            ),
            JaugeEffectif(
              effectif: classe.effectif,
              capacite: classe.capacite,
              largeur: double.infinity,
            ),
            Text(
              classe.langue?.nom ?? t.ge.classes.signal.langueAPoser,
              style: palette.inkMuted.applyTo(textes.bodyMedium!),
            ),
          ],
          if (signauxDeClasse(classe).isNotEmpty)
            PastillesSignaux(classe: classe),
        ],
      ),
    );
  }
}

/// Des cartes en grille a hauteur libre : une colonne au telephone, deux vers
/// 1000, trois, puis quatre quand la place le permet. La page defile, la grille
/// n'a aucune hauteur fixe.
class GrilleAdaptative extends StatelessWidget {
  /// Cree la grille.
  const GrilleAdaptative({
    required this.cartes,
    this.largeurCarte = 360,
    this.colonnesMax = 4,
    super.key,
  });

  /// Les cartes.
  final List<Widget> cartes;

  /// La largeur minimale d'une carte.
  final double largeurCarte;

  /// Le nombre maximal de colonnes.
  final int colonnesMax;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final int colonnes = c.maxWidth.isFinite
          ? ((c.maxWidth + AppSpacing.lg) / (largeurCarte + AppSpacing.lg))
                .floor()
                .clamp(1, colonnesMax)
          : 1;
      final List<Widget> rangees = <Widget>[];
      for (int i = 0; i < cartes.length; i += colonnes) {
        rangees.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.lg,
            children: <Widget>[
              for (int j = i; j < i + colonnes; j++)
                Expanded(
                  child: j < cartes.length
                      ? cartes[j]
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        );
      }
      return PileCartes(children: rangees);
    },
  );
}

/// « Heures chez vous, puis heure de La Mecque » : ce que dit l'horaire d'une
/// classe, sous la liste (une phrase qui passe a la ligne, jamais coupee).
class MentionHeures extends StatelessWidget {
  /// Cree la mention.
  const MentionHeures({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
    child: Text(
      t.ge.classes.mention,
      style: AppPalette.of(context).inkMuted
          .applyTo(Theme.of(context).textTheme.bodySmall!),
    ),
  );
}

/// Le nom de l'enseignant d'une classe. DRAPEAUX (decision du directeur du
/// 03/12/2026, 21 h 40) : plus de pays ni de drapeau sous le nom dans une
/// liste ; le bloc ne lit donc plus `groupes_admin()` pour un pays.
class EnseignantDeLaClasse extends StatelessWidget {
  /// Cree le bloc.
  const EnseignantDeLaClasse({required this.classe, this.style, super.key});

  /// La classe.
  final LigneClasse classe;

  /// Le style du nom.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final String? nom = nomEnseignantClasse(classe);
    if (classe.enseignant == null || nom == null) {
      return const SizedBox.shrink();
    }
    return Text(nom, style: style);
  }
}
