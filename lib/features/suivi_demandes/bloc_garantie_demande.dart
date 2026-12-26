/// VT-PAIEMENT : le premier mois d'une demande de creneau, dans la carte de la
/// demande.
///
/// Ce que dit le bloc, toujours en une phrase vraie, depuis l'etat du serveur :
///
/// - **a payer** : le montant du serveur, pourquoi payer, ce qui se passe si
/// aucune Classe ne commence, et « Payer le premier mois », qui ouvre la
/// recharge existante avec l'eleve deja coche (un seul chemin de paiement ;
/// l'attente animee du paiement y vit deja) ;
/// - **paye, en attente de Classe** : la date limite et le remboursement entier
/// ;
/// - **paye pour la Classe**, **a rembourser** (avec la raison), **rembourse**.
///
/// Etats : chargement (une ligne de `Skeleton`), contenu, vide (rien : la
/// demande n'a pas de premier mois a payer), erreur (phrase et « Reessayer »),
/// hors ligne (phrase et « Reessayer »).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/capacites/port_recharge_foyer.dart' show PaiementAVerifier;
import '../../core/finance/format_montant.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/offres/port_garantie_demande.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_demandes_creneaux/libelles_demandes_creneaux.dart'
    show dateDansPhrase;
import '../foyer/bandeau_a_verifier.dart';

/// Le libelle court de l'etat, pour la pastille.
String etatGarantie(EtatGarantie e) {
  final g = t.suiviDemandes.garantie;
  return switch (e) {
    EtatGarantie.aPayer => g.etatAPayer,
    EtatGarantie.enReserve => g.etatEnReserve,
    EtatGarantie.affectee => g.etatAffectee,
    EtatGarantie.aRembourser => g.etatARembourser,
    EtatGarantie.remboursee => g.etatRemboursee,
  };
}

/// La phrase de ce qui se passera, ou de ce qui s'est passe.
String phraseGarantie(GarantieDemande x) {
  final g = t.suiviDemandes.garantie;
  return switch (x.etat) {
    EtatGarantie.aPayer => g.aPayer,
    EtatGarantie.enReserve => switch (x.echeance) {
      final DateTime fin => g.enReserve(date: dateDansPhrase(fin)),
      null => g.enReserveSansDate,
    },
    EtatGarantie.affectee => g.affectee,
    EtatGarantie.aRembourser => g.aRembourser,
    EtatGarantie.remboursee => g.remboursee,
  };
}

/// La raison d'un mois a rendre, `null` sans raison rendue.
String? motifGarantie(MotifGarantie? m) {
  final g = t.suiviDemandes.garantie;
  return switch (m) {
    MotifGarantie.retraitFamille => g.motifRetrait,
    MotifGarantie.fermeeDirection => g.motifFermee,
    MotifGarantie.delaiDepasse => g.motifDelai,
    MotifGarantie.doublePaiement => g.motifDouble,
    null => null,
  };
}

TonEtat _ton(EtatGarantie e) => switch (e) {
  EtatGarantie.aPayer => TonEtat.accent,
  EtatGarantie.enReserve || EtatGarantie.affectee => TonEtat.succes,
  EtatGarantie.aRembourser => TonEtat.avertissement,
  EtatGarantie.remboursee => TonEtat.neutre,
};

/// Le premier mois de la demande [demandeId] de [prenom].
class BlocGarantieDemande extends ConsumerWidget {
  /// Cree le bloc.
  const BlocGarantieDemande({
    required this.demandeId,
    required this.eleveId,
    required this.prenom,
    super.key,
  });

  /// La demande.
  final String demandeId;

  /// L'eleve de la demande (coche d'avance dans la recharge).
  final String eleveId;

  /// Son prenom, pour le libelle lu par les lecteurs d'ecran.
  final String prenom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<GarantieDemande>> lues = ref.watch(
      garantiesDemandeProvider,
    );
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle corps = palette.inkStrong.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final TextStyle discret = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final g = t.suiviDemandes.garantie;

    return lues.when(
      skipLoadingOnRefresh: true,
      loading: () => const Padding(
        padding: EdgeInsetsDirectional.only(top: AppSpacing.lg),
        child: Skeleton.texte(lignes: 1),
      ),
      error: (Object _, StackTrace _) => Column(
        key: ValueKey<String>('garantie-erreur-$demandeId'),
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Ecart.vLg,
          Text(horsLigne ? g.horsLigne : g.erreur, style: corps),
          Ecart.vSm,
          ActionPrincipale(
            libelle: t.commun.reessayer,
            niveau: NiveauAction.tertiaire,
            onPress: () => ref.invalidate(garantiesDemandeProvider),
          ),
        ],
      ),
      data: (List<GarantieDemande> toutes) {
        final List<GarantieDemande> ici = <GarantieDemande>[
          for (final GarantieDemande x in toutes)
            if (x.demandeId == demandeId) x,
        ];
        // Vide : cette demande n'a pas de premier mois a payer ou paye.
        if (ici.isEmpty) return const SizedBox.shrink();
        return Column(
          key: ValueKey<String>('garantie-$demandeId'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final GarantieDemande x in ici) ...<Widget>[
              Ecart.vLg,
              _Ligne(
                garantie: x,
                prenom: prenom,
                corps: corps,
                discret: discret,
                aVerifier: x.etat == EtatGarantie.aPayer && x.peutPayer
                    ? paiementAVerifierDe(ref, eleveId)
                    : null,
                // H19-G (famille S2-08) : la recharge sait d'ou elle part.
                onPayer: () {
                  final GoRouter? routeur = GoRouter.maybeOf(context);
                  if (routeur == null) return;
                  unawaited(
                    routeur.push<void>(
                      Routes.avecRetour(
                        Routes.rechargePour(<String>[eleveId]),
                        cheminCourant(routeur),
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Ligne extends StatelessWidget {
  const _Ligne({
    required this.garantie,
    required this.prenom,
    required this.corps,
    required this.discret,
    required this.onPayer,
    this.aVerifier,
  });

  final GarantieDemande garantie;
  final String prenom;
  final TextStyle corps;
  final TextStyle discret;
  final VoidCallback onPayer;

  /// Le paiement de cet eleve que la direction verifie : le premier mois ne se
  /// paie pas une seconde fois.
  final PaiementAVerifier? aVerifier;

  @override
  Widget build(BuildContext context) {
    final g = t.suiviDemandes.garantie;
    final GarantieDemande x = garantie;
    final PaiementAVerifier? verifie = aVerifier;
    // Un retrait ou une fermeture se dit deja dans la carte de la demande :
    // seules les raisons propres a l'argent s'ajoutent ici.
    final String? motif =
        x.etat == EtatGarantie.aRembourser &&
            (x.motif == MotifGarantie.delaiDepasse ||
                x.motif == MotifGarantie.doublePaiement)
        ? motifGarantie(x.motif)
        : null;
    return Column(
      key: ValueKey<String>('garantie-${x.demandeId}-${x.etat.name}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: verifie != null
              ? const PastilleAVerifier()
              : StatusPill(libelle: etatGarantie(x.etat), ton: _ton(x.etat)),
        ),
        Ecart.vSm,
        LigneCleValeur(
          cle: g.titre,
          valeur: formaterMontant(x.montant),
          chiffres: true,
          valeurForte: true,
        ),
        Ecart.vSm,
        if (motif != null) ...<Widget>[Text(motif, style: corps), Ecart.vSm],
        if (verifie != null)
          BandeauAVerifier(
            key: BandeauAVerifier.cle(x.demandeId),
            paiement: verifie,
          )
        else
          Text(
            phraseGarantie(x),
            key: ValueKey<String>('garantie-phrase-${x.demandeId}'),
            style: corps,
          ),
        if (x.etat == EtatGarantie.aPayer && verifie == null) ...<Widget>[
          Ecart.vSm,
          Text(t.adulte.recharge.pourquoiPayer, style: discret),
          Ecart.vMd,
          if (x.peutPayer)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionPrincipale(
                key: ValueKey<String>('garantie-payer-${x.demandeId}'),
                libelle: g.payer,
                libelleSemantique: g.payerPour(prenom: prenom),
                affirmee: true,
                onPress: onPayer,
              ),
            )
          else
            Text(g.titulaireSeul, style: discret),
        ],
      ],
    );
  }
}
