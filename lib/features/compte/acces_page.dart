import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/port_acces_foyer.dart';
import '../../core/capacites/port_recharge_foyer.dart' show PaiementAVerifier;
import '../../core/finance/explication_recharge.dart' show phraseAVerifier;
import '../../core/finance/finances_profil.dart';
import '../../core/finance/pause_finances.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pastille_financiere.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../acces_finance/acces_finance.dart';
import '../foyer/bandeau_a_verifier.dart';
import 'carte_rubriques.dart';
import 'donnees_compte.dart';

/// L'acces de chaque profil eleve du foyer (`/tuteur/compte/acces`).
///
/// **Jamais « abonnement »** : un acces date n'est pas un paiement recurrent
/// (mandat section 5). Seule l'echeance reelle (`access_until`) est dite ; «
/// Termine » est un calcul d'affichage, jamais un statut serveur, et aucun
/// motif n'est invente. Le titulaire n'a pas d'echeance propre.
///
/// Une ligne par profil eleve : c'est la place reservee au futur solde par
/// enfant, rien n'est construit.
///
/// Sans finance lue, la ligne reste celle de l'echeance.
class AccesComptePage extends ConsumerWidget {
  /// Cree la page.
  const AccesComptePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    // Lue a cote de l'acces, jamais a sa place : une finance absente ou en
    // echec laisse la ligne de l'echeance (port neutre en production).
    final FinancesFoyer? finances = ref.watch(financesFoyerProvider).value;
    FinancesProfil? financeDe(String eleveId) {
      for (final FinancesProfil p in finances?.profils ?? <FinancesProfil>[]) {
        if (p.profilId == eleveId) return p;
      }
      return null;
    }

    return PageShell(
      titre: t.compte.tuteur.pageAcces.titre,
      sousTitre: t.compte.tuteur.pageAcces.sousTitre,
      onRetour: () => retourBureau(context, repli: Routes.tuteurCompte),
      child: ColonneSousPage(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            BlocAsynchrone<List<AccesBeneficiaire>>(
              valeur: ref.watch(accesFoyerProvider),
              squelette: const Skeleton.liste(lignes: 2),
              onReessayer: () => ref.invalidate(accesFoyerProvider),
              vide: EtatSysteme(
                nature: NatureEtat.aucunResultat,
                titre: t.compte.tuteur.pageAcces.aucunTitre,
                phrase: t.compte.tuteur.pageAcces.aucunePhrase,
              ),
              construire: (List<AccesBeneficiaire> acces) => GroupeReglages(
                lignes: <LigneRubrique>[
                  for (final AccesBeneficiaire a in acces)
                    _ligne(
                      a,
                      financeDe(a.eleveId),
                      aVerifier: finances == null
                          ? null
                          : paiementAVerifierDe(ref, a.eleveId),
                    ),
                ],
              ),
            ),
            Ecart.vLg,
            Text(
              t.compte.tuteur.pageAcces.titulaire,
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// [aVerifier] : le paiement que la direction verifie passe avant le manque,
  /// que les finances comptent encore.
  static LigneRubrique _ligne(
    AccesBeneficiaire a,
    FinancesProfil? finance, {
    PaiementAVerifier? aVerifier,
  }) {
    final String? essai = libelleEssai(a);
    final bool regulariser = aRegulariser(finance);
    // La place rendue par la source : liberee, elle passe avant le manque ;
    // reactivee, elle se dit tant qu'aucun manque n'est rendu.
    // Suspendue pour ce paiement, elle ne demande pas de le refaire.
    final bool verifie = aVerifier != null && a.place != EtatPlace.liberee;
    final bool liberee = a.place.ferme && !verifie;
    final String? place = phrasePlace(a, prenom: a.prenom);
    // Un mois en pause se dit avant l'echeance ; une place liberee ou un manque
    // passent avant.
    final String? pause = messagePauseFinances(finance);
    return LigneRubrique(
      icone: AppIcons.profil,
      libelle: a.prenom,
      legende: verifie
          ? phraseAVerifier(aVerifier)
          : liberee
          ? place
          : regulariser
          ? messageRegularisation(finance!)
          : pause ?? place ?? _echeance(a),
      controle: verifie
          ? const PastilleAVerifier()
          : liberee
          ? StatusPill(
              libelle: VersionMagasin.active
                  ? t.magasin.acces.pastille
                  : t.argent.acces.pastilleSuspendu,
              ton: TonEtat.avertissement,
            )
          : regulariser
          ? const PastilleFinanciere(etat: EtatFinancier.aRegulariser)
          : finance?.etat == EtatFinancier.pause
          ? const PastilleFinanciere(etat: EtatFinancier.pause)
          : a.place == EtatPlace.reactivee
          ? StatusPill(
              libelle: t.argent.acces.pastilleReactive,
              ton: TonEtat.succes,
            )
          : essai != null
          ? StatusPill(
              libelle: essai,
              ton: PastilleFinanciere.tonDe(EtatFinancier.essai),
            )
          : StatusPill(
              libelle: a.etatAffiche == EtatAccesAffiche.expire
                  ? t.compte.tuteur.pageAcces.pastilleExpire
                  : t.compte.tuteur.pageAcces.pastilleActif,
              ton: a.etatAffiche == EtatAccesAffiche.expire
                  ? TonEtat.alerte
                  : TonEtat.succes,
            ),
    );
  }

  static String _echeance(AccesBeneficiaire acces) {
    final DateTime? fin = acces.finAcces;
    if (fin == null) {
      return t.compte.tuteur.pageAcces.sansEcheance;
    }
    return acces.etatAffiche == EtatAccesAffiche.expire
        ? t.compte.tuteur.pageAcces.expire(date: dateLongue(fin))
        : t.compte.tuteur.pageAcces.jusqua(date: dateLongue(fin));
  }
}
