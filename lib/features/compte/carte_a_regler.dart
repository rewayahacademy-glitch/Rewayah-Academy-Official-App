import 'dart:async';

// « À régler » en tête du Compte du tuteur.
//
// **Aucun calcul dans Flutter** (FI6) : l'etat de chaque profil, le manque et
// la dette viennent du serveur, par les lectures du Foyer
// (`financesFoyerProvider`, `detteFamilleProvider`). La carte ne decide rien :
// elle reprend ce que le Foyer sait deja et mene a la recharge, qui est la
// seule page de paiement (aucun second circuit).
//
// Etats : chargement (une ligne en squelette), contenu (la dette, les profils a
// regulariser et « Recharger »), vide (« Aucun paiement a regler », les
// finances sont lues et rien n'est a payer), erreur et hors ligne (une phrase et «
// Reessayer »). Sans source (`CapaciteIndisponible`, production tant que les
// finances ne sont pas branchees) ou pour un compte qui n'a pas ce droit
// (`PermissionInsuffisante`, le second adulte), la carte n'existe pas : ce
// n'est ni une dette ni un echec.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/permission_insuffisante.dart';
import '../../core/capacites/port_dette_famille.dart';
import '../../core/capacites/port_recharge_foyer.dart';
import '../../core/finance/dette_famille.dart';
import '../../core/finance/finances_profil.dart';
import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/pastille_financiere.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../foyer/bandeau_a_verifier.dart';
import '../foyer/finances_foyer.dart';

/// La carte « À régler » du Compte du tuteur, ou rien.
class CarteAReglerCompte extends ConsumerWidget {
  /// Cree la carte.
  const CarteAReglerCompte({super.key});

  /// La carte rendue.
  static const Key cle = Key('compte.aRegler');

  /// « Recharger », seul bouton plein de la carte.
  static const Key rechargerKey = Key('compte.aRegler.recharger');

  /// La ligne de la dette de la famille.
  static const Key detteKey = Key('compte.aRegler.dette');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<FinancesFoyer> finances = ref.watch(financesFoyerProvider);
    final AsyncValue<DetteFamille> dette = ref.watch(detteFamilleProvider);

    final Object? erreurFinances = finances.hasError ? finances.error : null;
    // Sans source ou sans droit : la carte n'existe pas.
    if (erreurFinances is CapaciteIndisponible ||
        erreurFinances is PermissionInsuffisante) {
      return const SizedBox.shrink();
    }
    final Widget corps;
    if (erreurFinances != null) {
      void relire() {
        ref
          ..invalidate(financesFoyerProvider)
          ..invalidate(detteFamilleProvider);
      }

      corps = (ref.watch(horsLigneProvider).value ?? false)
          ? EtatSansDonnees(
              quoi: t.foyer.finances.sansDonnees,
              onAction: relire,
            )
          : EtatSysteme(
              nature: NatureEtat.echecServeur,
              titre: t.foyer.finances.indisponibleTitre,
              onAction: relire,
            );
    } else if (!finances.hasValue) {
      corps = const Skeleton.liste(lignes: 1);
    } else {
      // Un acces ferme sans facture n'est pas toujours a payer (il peut etre
      // offert) : la source le dit ([aPayer]), la ligne l'attend.
      final Map<FinancesProfil, bool?> fermes = <FinancesProfil, bool?>{
        for (final FinancesProfil p in finances.requireValue.profils)
          if (aRecharger(p)) p: aPayer(ref, p),
      };
      final List<FinancesProfil> aRegler = <FinancesProfil>[
        for (final MapEntry<FinancesProfil, bool?> e in fermes.entries)
          if (e.value ?? false) e.key,
      ];
      // La dette ne se lit qu'une fois ouverte ; une lecture en echec ou sans
      // source ne fait pas tomber la carte (le Foyer la dit en entier).
      final DetteFamille? ouverte = dette.hasValue && dette.requireValue.ouverte
          ? dette.requireValue
          : null;
      corps = fermes.containsValue(null)
          ? const Skeleton.liste(lignes: 1)
          : _Contenu(
              profils: aRegler,
              dette: ouverte,
              aVerifier: <BeneficiaireRecharge>[
                for (final BeneficiaireRecharge b
                    in ref.watch(beneficiairesRechargeProvider).value ??
                        const <BeneficiaireRecharge>[])
                  if (b.aVerifier != null) b,
              ],
              fraisAVerifier: dette.value?.aVerifier ?? false,
            );
    }
    return Padding(
      padding: EdgeInsets.zero,
      child: AppCard(key: cle, marge: AppSpacing.lg, child: corps),
    );
  }
}

class _Contenu extends StatelessWidget {
  const _Contenu({
    required this.profils,
    required this.dette,
    required this.aVerifier,
    required this.fraisAVerifier,
  });

  /// Les eleves dont la direction verifie un paiement : rien a payer pour eux.
  final List<BeneficiaireRecharge> aVerifier;

  /// Vrai quand des frais de famille sont dans un paiement a verifier.
  final bool fraisAVerifier;

  final List<FinancesProfil> profils;
  final DetteFamille? dette;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool aPayer = profils.isNotEmpty || dette != null;
    final bool enVerification = aVerifier.isNotEmpty || fraisAVerifier;
    // Dire « rien a regler » pendant une verification serait faux.
    final bool rien = !aPayer && !enVerification;
    final TextStyle titre = palette.inkStrong.applyTo(
      textes.titleMedium ?? const TextStyle(),
    );
    final TextStyle doux = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Semantics(
                header: true,
                child: Text(t.compte.aRegler.titre, style: titre),
              ),
            ),
            if (aPayer || enVerification) ...<Widget>[
              Ecart.hSm,
              if (aPayer)
                StatusPill(
                  libelle: t.compte.aRegler.pastille,
                  ton: TonEtat.avertissement,
                )
              else
                const PastilleAVerifier(),
            ],
          ],
        ),
        if (rien) ...<Widget>[
          Ecart.vSm,
          Text(t.compte.aRegler.rien, style: doux),
        ] else ...<Widget>[
          for (final BeneficiaireRecharge b in aVerifier) ...<Widget>[
            Ecart.vMd,
            BandeauAVerifier(
              key: BandeauAVerifier.cle(b.id),
              paiement: b.aVerifier!,
              prenom: b.prenom,
            ),
          ],
          if (fraisAVerifier) ...<Widget>[
            Ecart.vMd,
            const BandeauFraisAVerifier(),
          ],
          if (dette case final DetteFamille d) ...<Widget>[
            Ecart.vMd,
            _LigneDette(dette: d),
          ],
          for (final FinancesProfil p in profils) ...<Widget>[
            Ecart.vMd,
            if (dette != null || p != profils.first) ...<Widget>[
              const _Filet(),
              Ecart.vMd,
            ],
            _LigneProfil(profil: p),
          ],
          if (profils.isNotEmpty) ...<Widget>[
            Ecart.vLg,
            ActionPrincipale(
              key: CarteAReglerCompte.rechargerKey,
              libelle: profils.length == 1
                  ? t.foyer.finances.rechargerPour(prenom: profils.first.prenom)
                  : t.foyer.finances.rechargerPlusieurs,
              pleineLargeur: false,
              // H19-G (famille S2-08) : la recharge sait d'ou elle part.
              onPress: () {
                final GoRouter routeur = GoRouter.of(context);
                unawaited(
                  routeur.push<void>(
                    Routes.avecRetour(
                      Routes.rechargePour(<String>[
                        for (final FinancesProfil p in profils) p.profilId,
                      ]),
                      cheminCourant(routeur),
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ],
    );
  }
}

/// Une dette de la famille : le montant dit par le serveur, et le chemin vers
/// le Foyer, ou elle est expliquee en entier (motif, date, ce qu'elle bloque).
class _LigneDette extends StatelessWidget {
  const _LigneDette({required this.dette});

  final DetteFamille dette;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      key: CarteAReglerCompte.detteKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          t.foyer.dette.titre(montant: formaterMontant(dette.total!)),
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        LienFleche(
          libelle: t.foyer.finances.voirDetail,
          onPress: () => GoRouter.of(context).go(Routes.tuteurFoyer),
        ),
      ],
    );
  }
}

/// Un profil dont la periode est a financer : son prenom, son etat en mots
/// (jamais la couleur seule) et ce qui manque, tel que le serveur le rend.
class _LigneProfil extends StatelessWidget {
  const _LigneProfil({required this.profil});

  final FinancesProfil profil;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final Montant? manque = profil.manque;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  profil.prenom,
                  style: palette.inkStrong.applyTo(
                    textes.titleSmall ?? const TextStyle(),
                  ),
                ),
                if (manque != null) ...<Widget>[
                  Ecart.vXs,
                  Text(
                    t.foyer.finances.manque(montant: formaterMontant(manque)),
                    style: palette.inkMuted.applyTo(
                      textes.bodySmall ?? const TextStyle(),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Ecart.hSm,
          PastilleFinanciere(etat: profil.etat),
        ],
      ),
    );
  }
}

/// Le filet fin qui separe deux lignes de la carte.
class _Filet extends StatelessWidget {
  const _Filet();

  @override
  Widget build(BuildContext context) {
    final BorderSide trait = AppPalette.of(context).contourCarte.asBorderSide();
    return Divider(height: 1, thickness: trait.width, color: trait.color);
  }
}
