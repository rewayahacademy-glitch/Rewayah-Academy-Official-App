// « 55 $ a payer pour Maryam » : la meme phrase et le meme bouton sur
// l'accueil, sur la page de la classe et a l'entree de la salle, des
// l'affectation (directeur, 31/12/2026). Rien pour un enfant : le serveur ne lui
// rend rien, et aucun de ses ecrans ne pose ce bandeau.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/capacites/paiements_attendus.dart';
import '../../core/finance/explication_recharge.dart' show listeDeMois;
import '../../core/finance/format_montant.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/routes.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;
import '../compte/donnees_compte.dart' show dateLongue;

/// Ce que doit [eleveId], ou `null` : rien a payer, pas le payeur, pas encore
/// lu, ou version des magasins (aucun montant n'y est montre).
PaiementAttendu? paiementAttenduDe(WidgetRef ref, String? eleveId) =>
    eleveId == null || VersionMagasin.active
    ? null
    : ref.watch(paiementsAttendusProvider).value?[eleveId];

/// La phrase du bandeau : le mois, puis jusqu'a quand, ou ce qui rouvre
/// l'entree. [prenom] nul : l'adulte lui-meme.
String phrasePaiementAttendu(PaiementAttendu p, {String? prenom}) {
  final a = t.argent.attendu;
  final String mois = listeDeMois(p.mois);
  if (p.ferme) return a.ferme;
  final DateTime? limite = p.limite;
  if (limite == null) return a.mois(mois: mois);
  final DateTime chez = chezMoi(limite);
  final String date = dateLongue(chez);
  final String heure = heureChezMoi(limite);
  return prenom == null
      ? a.limiteSoi(mois: mois, date: date, heure: heure)
      : a.limite(mois: mois, date: date, heure: heure, prenom: prenom);
}

/// Le bandeau du paiement attendu ; rien quand rien n'est a payer.
class BandeauPaiementAttendu extends ConsumerWidget {
  /// Cree le bandeau de [eleveId] ; [prenom] nul pour l'adulte lui-meme.
  const BandeauPaiementAttendu({
    required this.eleveId,
    this.prenom,
    this.ecartApres,
    this.enSecond = false,
    super.key,
  });

  /// « Payer » au second rang : un autre bouton plein est déjà là (« Rejoindre
  /// la salle » à l'heure du cours, ou le paiement d'un autre enfant).
  final bool enSecond;

  /// L'eleve.
  final String? eleveId;

  /// Son prenom, pour la famille.
  final String? prenom;

  /// L'espace dessous, pose seulement quand le bandeau se montre.
  final Widget? ecartApres;

  /// Le bandeau.
  static const Key cle = Key('paiement.attendu');

  /// « Payer 55 $ ».
  static const Key payerKey = Key('paiement.attendu.payer');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PaiementAttendu? p = paiementAttenduDe(ref, eleveId);
    if (p == null) return const SizedBox.shrink();
    final a = t.argent.attendu;
    final String montant = formaterMontant(p.montant);
    final String? qui = prenom;
    final Widget bandeau = BandeauAttention(
      key: cle,
      titre: qui == null
          ? a.titreSoi(montant: montant)
          : a.titre(montant: montant, prenom: qui),
      message: phrasePaiementAttendu(p, prenom: qui),
      ton: p.ferme || p.limite != null ? TonEtat.avertissement : TonEtat.accent,
      boutonEnPied: ActionPrincipale(
        key: payerKey,
        libelle: t.adulte.recharge.payer(montant: montant),
        libelleSemantique: qui == null
            ? null
            : t.foyer.finances.rechargerPour(prenom: qui),
        niveau: enSecond ? NiveauAction.secondaire : NiveauAction.principale,
        affirmee: !enSecond,
        pleineLargeur: true,
        onPress: () {
          final GoRouter routeur = GoRouter.of(context);
          final String? chemin = cheminCourant(routeur);
          unawaited(
            routeur.push<void>(
              Routes.avecRetour(
                Routes.rechargePour(
                  <String>[p.eleveId],
                  // Chacun paie sans quitter son espace.
                  eleve: chemin?.startsWith('/eleve') ?? false,
                ),
                chemin,
              ),
            ),
          );
        },
      ),
    );
    final Widget? apres = ecartApres;
    return apres == null
        ? bandeau
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[bandeau, apres],
          );
  }
}

// « Payer » passe devant (directeur, 01/01/2027 : « sur l'accueil, on devrait
// lui imposer un bouton de paiement pour débloquer la suite ») : un écran où un
// paiement est dû n'a qu'un bouton plein. « Rejoindre la salle », à l'heure du
// cours, garde le sien : il ne lit rien ici.

/// Dit aux boutons de [child] qu'un paiement est dû sur cet écran.
class PaiementDabord extends InheritedWidget {
  /// Crée la portée ; [du] : un paiement est à faire.
  const PaiementDabord({required this.du, required super.child, super.key});

  /// Un paiement est dû.
  final bool du;

  /// Le niveau d'un bouton plein de la page : plein, ou second quand un
  /// paiement est dû.
  static NiveauAction niveau(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PaiementDabord>()?.du ?? false
      ? NiveauAction.secondaire
      : NiveauAction.principale;

  @override
  bool updateShouldNotify(PaiementDabord ancien) => ancien.du != du;
}
