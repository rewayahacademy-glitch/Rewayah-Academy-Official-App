// Qui doit encore payer dans la classe, pour la direction (directeur,
// 31/12/2026). Un toucher ouvre le dossier de l'eleve, ou se trouvent les gestes
// de son paiement.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/capacites/paiements_attendus.dart';
import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/status_pill.dart';

/// Le paiement des eleves de la classe [classeId] ; rien sans eleve.
class PaiementsClasse extends ConsumerWidget {
  /// Cree le bloc.
  const PaiementsClasse({required this.classeId, super.key});

  /// La classe.
  final String classeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = t.admin.groupes.paiements;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<PaiementEleveClasse>> lecture = ref.watch(
      paiementsClasseProvider(classeId),
    );
    final List<PaiementEleveClasse>? eleves = lecture.value;
    if (lecture.hasError && eleves == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(p.titre, style: textes.titleMedium),
          Ecart.vSm,
          Text(p.illisible, style: textes.bodyMedium),
          LienFleche(
            libelle: t.commun.reessayer,
            alignerEnDebut: true,
            onPress: () => ref.invalidate(paiementsClasseProvider(classeId)),
          ),
          Ecart.vXl,
        ],
      );
    }
    if (eleves == null || eleves.isEmpty) return const SizedBox.shrink();
    final int dus = eleves.where((PaiementEleveClasse e) => e.etat.du).length;
    // « Tous les eleves sont a jour » ne se dit que si c'est vrai de chacun.
    final String phrase = dus > 0
        ? p.combien(n: dus, total: '${eleves.length}')
        : eleves.every((PaiementEleveClasse e) => e.eteint)
        ? p.eteint
        : eleves.any(
            (PaiementEleveClasse e) => e.etat == EtatPaiementEleve.pasEncore,
          )
        ? p.pasEncorePhrase
        : p.personne;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(p.titre, style: textes.titleMedium),
        ),
        Ecart.vXs,
        Text(
          phrase,
          key: const ValueKey<String>('classe-paiements-phrase'),
          style: AppPalette.of(context).inkMuted
              .applyTo(textes.bodyMedium ?? const TextStyle()),
        ),
        Ecart.vMd,
        GroupeReglages(
          lignes: <LigneRubrique>[
            for (final PaiementEleveClasse e in eleves)
              LigneRubrique(
                cle: ValueKey<String>('classe-paiement-${e.eleveId}'),
                libelle: e.prenom,
                pastille: StatusPill(
                  libelle: switch (e.etat) {
                    EtatPaiementEleve.aPayer => p.aPayer(
                      montant: formaterMontant(e.montant),
                    ),
                    EtatPaiementEleve.enRetard => p.ferme(
                      montant: formaterMontant(e.montant),
                    ),
                    EtatPaiementEleve.paye => p.paye,
                    EtatPaiementEleve.exonere when e.resteAuDossier => p.reste(
                      montant: formaterMontant(e.montant),
                    ),
                    EtatPaiementEleve.exonere => p.rien,
                    EtatPaiementEleve.pasEncore => p.pasEncore,
                    EtatPaiementEleve.enConfirmation => p.enConfirmation,
                  },
                  ton: switch (e.etat) {
                    EtatPaiementEleve.aPayer => TonEtat.avertissement,
                    EtatPaiementEleve.enRetard => TonEtat.alerte,
                    EtatPaiementEleve.paye => TonEtat.succes,
                    _ => TonEtat.neutre,
                  },
                ),
                onPress: () => unawaited(
                  GoRouter.of(context)
                      .push<void>(RoutesGestionEleves.elevePour(e.eleveId)),
                ),
              ),
          ],
        ),
        Ecart.vXl,
      ],
    );
  }
}

/// « 40 \$ pas encore payés », a l'affectation : une information, l'enseignant
/// s'affecte sans attendre le paiement (directeur, 01/01/2027).
class PaiementsPasEncoreRecus extends ConsumerWidget {
  /// Cree la phrase.
  const PaiementsPasEncoreRecus({required this.classeId, super.key});

  /// La classe.
  final String classeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<PaiementEleveClasse> dus = <PaiementEleveClasse>[
      for (final PaiementEleveClasse e
          in ref.watch(paiementsClasseProvider(classeId)).value ??
              const <PaiementEleveClasse>[])
        if (e.etat.du) e,
    ];
    if (dus.isEmpty) return const SizedBox.shrink();
    final Montant total = Montant(
      dus.fold(0, (int s, PaiementEleveClasse e) => s + e.montant.mineur),
      dus.first.montant.devise,
    );
    return Text(
      t.admin.groupes.paiements.pasEncorePayes(montant: formaterMontant(total)),
      key: const ValueKey<String>('affecter-pas-encore-payes'),
      style: AppPalette.of(context).inkMuted
          .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
    );
  }
}
