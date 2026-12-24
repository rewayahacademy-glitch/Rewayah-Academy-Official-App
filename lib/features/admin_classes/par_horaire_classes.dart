// CL-E2 : la vue « Par horaire » de la page Classes (l'ex Pilotage des
// horaires). Une carte par horaire et par public : les classes, leur
// remplissage, les demandes en attente, les enseignants libres ou manquants. Le
// serveur calcule tout (`lister_classes`, vue `par_horaire`) ; l'ecran lit.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/i18n/isolat_bidi.dart' show enTeteArabe;
import '../../core/i18n/strings.g.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart';
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/status_pill.dart';
import 'libelles_classes.dart';

/// Les horaires d'une page, en cartes.
class VueParHoraire extends ConsumerWidget {
  /// Cree la vue.
  const VueParHoraire({required this.page, super.key});

  /// La page lue.
  final PageHoraires page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Map<String, FuseauVu?> fuseaux = fuseauxDesCreneaux(
      ref,
      page.lignes.map((LigneHoraire h) => h.fuseau),
    );
    return GrilleCartes(
      // Deux cartes par rangee des la tablette couchee, au plus petit ordinateur
      // aussi (une seule y prenait 848 points).
      largeurMinimale: 400,
      suitTexte: false,
      children: <Widget>[
        for (final LigneHoraire h in page.lignes)
          _CarteHoraire(
            key: ValueKey<String>('horaire-${h.id}'),
            ligne: h,
            horaire: enTeteArabe(
              libelleCreneauLu(fuseaux, (
                jour: h.jour.clamp(1, 7),
                heure: h.heure,
                fuseau: h.fuseau,
              ), minute: h.minute),
            ),
          ),
      ],
    );
  }
}

class _CarteHoraire extends StatelessWidget {
  const _CarteHoraire({required this.ligne, required this.horaire, super.key});

  final LigneHoraire ligne;
  final String horaire;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final h = t.ge.classes.horaire;
    final p = t.admin.pilotage;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.md,
        children: <Widget>[
          Text(horaire, style: textes.titleSmall),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              StatusPill(
                libelle: libelleTypeClasse(ligne.type),
                ton: TonEtat.neutre,
              ),
              if (ligne.penurie)
                StatusPill(libelle: p.etatPenurie, ton: TonEtat.alerte),
            ],
          ),
          Wrap(
            spacing: AppSpacing.xl,
            runSpacing: AppSpacing.md,
            children: <Widget>[
              _Mesure(libelle: p.cleClasses, valeur: '${ligne.classes}'),
              _Mesure(
                libelle: h.eleves,
                valeur: '${ligne.effectif} / ${ligne.capacite}',
              ),
              _Mesure(
                libelle: h.sansEnseignant,
                valeur: '${ligne.classesSansEnseignant}',
              ),
              _Mesure(
                libelle: p.cleSousMinimum,
                valeur: '${ligne.classesSousMinimum}',
              ),
              _Mesure(
                libelle: h.demandes,
                valeur: '${ligne.demandesEnAttente}',
              ),
              _Mesure(libelle: h.libres, valeur: '${ligne.libres}'),
              _Mesure(libelle: h.manquants, valeur: '${ligne.manquants}'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Mesure extends StatelessWidget {
  const _Mesure({required this.libelle, required this.valeur});

  final String libelle;
  final String valeur;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(libelle, style: palette.inkMuted.applyTo(textes.bodySmall!)),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(valeur, style: textes.titleMedium),
        ),
      ],
    );
  }
}
