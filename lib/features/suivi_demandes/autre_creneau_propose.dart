/// « Autre créneau proposé » : la direction a propose un autre creneau, la
/// famille repond la ou elle suit sa demande (suivi en cinq etapes, liste des
/// demandes). La reponse elle-meme est [BlocContreProposition].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/offres/port_suivi_demandes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/etat_systeme.dart';
import '../admin_demandes_creneaux/libelles_demandes_creneaux.dart'
    show dateDansPhrase;
import 'carte_contre_proposition.dart';

/// La demande [demandeId] quand elle attend une reponse de la famille, sinon
/// `null`.
SuiviDemande? demandeAvecAutreCreneau(WidgetRef ref, String demandeId) {
  if (ref.watch(portSuiviDemandesProvider) == null) return null;
  for (final SuiviDemande d
      in ref.watch(suiviDemandesProvider).value ?? const <SuiviDemande>[]) {
    if (d.demandeId == demandeId && d.contreProposition != null) return d;
  }
  return null;
}

/// « Autre créneau proposé. Répondez avant le 27 décembre. », pour l'accueil.
String ligneAutreCreneau(SuiviDemande d) {
  final ContrePropositionFamille c = d.contreProposition!;
  final DateTime? fin = c.echeance;
  return <String>[
    '${t.cy.famille.etatProposee}.',
    if (c.echeanceDepassee)
      t.cy.famille.echeanceDepassee
    else if (fin != null)
      t.cy.famille.echeance(date: dateDansPhrase(fin)),
  ].join(' ');
}

/// « Autre créneau refusé par Bilal le mercredi 23 décembre : mardi à 18:00. »,
/// ou `null` tant que la famille n'a pas repondu.
String? ligneAutreCreneauRepondu(SuiviDemande d) {
  final ContrePropositionFamille? c = d.autreCreneauRepondu;
  final ReponseAutreCreneau? r = c?.reponse;
  if (c == null || r == null) return null;
  final k = t.cy.famille;
  final String creneau = creneauPropose(c);
  return switch ((r.par, r.le)) {
    (final String par, final DateTime le) =>
      r.acceptee
          ? k.accepteePar(par: par, date: dateDansPhrase(le), creneau: creneau)
          : k.refuseePar(par: par, date: dateDansPhrase(le), creneau: creneau),
    _ =>
      r.acceptee
          ? k.accepteeCreneau(creneau: creneau)
          : k.refuseeCreneau(creneau: creneau),
  };
}

/// La demande [demandeId] a laquelle la famille a deja repondu, sinon `null`.
SuiviDemande? demandeAutreCreneauRepondu(WidgetRef ref, String demandeId) {
  if (ref.watch(portSuiviDemandesProvider) == null) return null;
  for (final SuiviDemande d
      in ref.watch(suiviDemandesProvider).value ?? const <SuiviDemande>[]) {
    if (d.demandeId == demandeId && d.autreCreneauRepondu != null) return d;
  }
  return null;
}

/// La reponse deja donnee, dite sur la demande ; rien avant.
class AutreCreneauRepondu extends ConsumerWidget {
  /// Cree la phrase de la demande [demandeId].
  const AutreCreneauRepondu({required this.demandeId, super.key});

  /// La demande suivie.
  final String demandeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SuiviDemande? d = demandeAutreCreneauRepondu(ref, demandeId);
    final String? ligne = d == null ? null : ligneAutreCreneauRepondu(d);
    if (ligne == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: TexteSansCoupure(
        ligne,
        key: ValueKey<String>('autre-creneau-repondu-$demandeId'),
        style: AppPalette.of(context).inkStrong.applyTo(
          Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
        ),
      ),
    );
  }
}

/// La carte qui porte le creneau propose et les deux reponses ; rien quand
/// aucune reponse n'est attendue.
class AutreCreneauPropose extends ConsumerWidget {
  /// Cree la carte de la demande [demandeId].
  const AutreCreneauPropose({required this.demandeId, super.key});

  /// La demande suivie.
  final String demandeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(portSuiviDemandesProvider) == null) {
      return const SizedBox.shrink();
    }
    final AsyncValue<List<SuiviDemande>> lues = ref.watch(
      suiviDemandesProvider,
    );
    // Un creneau propose a un delai : une lecture en echec se dit, jamais
    // « rien a repondre ».
    if (!lues.hasValue && lues.hasError) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: EtatSysteme(
          key: const ValueKey<String>('autre-creneau-erreur'),
          nature: NatureEtat.echecServeur,
          phrase: t.suiviDemandes.erreur,
          onAction: () => ref.invalidate(suiviDemandesProvider),
        ),
      );
    }
    final SuiviDemande? d = demandeAvecAutreCreneau(ref, demandeId);
    if (d == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: AppCard(
        key: ValueKey<String>('autre-creneau-$demandeId'),
        entete: Semantics(
          header: true,
          child: TexteSansCoupure(
            t.cy.famille.etatProposee,
            style: Theme.of(context).textTheme.titleMedium ?? const TextStyle(),
          ),
        ),
        child: BlocContreProposition(demande: d),
      ),
    );
  }
}
