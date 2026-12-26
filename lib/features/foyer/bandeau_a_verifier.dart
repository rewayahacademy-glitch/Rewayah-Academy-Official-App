// Un paiement recu d'une autre somme que celle demandee : la direction le
// verifie, et rien n'est a payer en attendant.
//
// Une seule facon de le dire a la famille et a l'eleve adulte, sur chaque ecran
// qui invitait a payer. Les sommes, la reference et la date viennent du serveur
// (`recharge_beneficiaires().aVerifier`, `ma_dette_famille().a_verifier`) ;
// rien n'est calcule ici. Regarder n'ecrit rien.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/port_dette_famille.dart';
import '../../core/capacites/port_recharge_foyer.dart';
import '../../core/finance/explication_recharge.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/status_pill.dart';
import 'ligne_membre.dart' show dateEcheance;

/// Le paiement a verifier de [profilId], ou `null`. Une relecture manquee ne
/// l'efface pas : la derniere reponse du serveur vaut encore. Jamais dans la
/// version des magasins, qui ne parle pas d'argent.
PaiementAVerifier? paiementAVerifierDe(WidgetRef ref, String profilId) =>
    VersionMagasin.active
    ? null
    : paiementAVerifier(
        ref.watch(beneficiairesRechargeProvider),
        profilId: profilId,
      );

/// Vrai quand un paiement d'un eleve de la famille est a verifier : la somme «
/// À payer ce mois » du foyer le compte encore, elle ne se montre pas.
bool foyerAVerifier(WidgetRef ref) =>
    !VersionMagasin.active &&
    (ref
            .watch(beneficiairesRechargeProvider)
            .value
            ?.any((BeneficiaireRecharge b) => b.aVerifier != null) ??
        false);

/// La reference et le jour, en une ligne discrete.
String ligneReferenceAVerifier(PaiementAVerifier p) => t
    .adulte
    .recharge
    .aVerifier
    .reference(reference: p.reference, date: dateEcheance(p.depuis));

/// La pastille « À vérifier », a la place de « À payer » ou « À régulariser ».
class PastilleAVerifier extends StatelessWidget {
  /// Cree la pastille.
  const PastilleAVerifier({super.key});

  @override
  Widget build(BuildContext context) => StatusPill(
    libelle: t.adulte.recharge.aVerifier.pastille,
    ton: TonEtat.avertissement,
  );
}

/// Le bandeau d'un paiement a verifier : ce qui est arrive, ce qu'il ne faut
/// pas faire, et de quoi parler du meme paiement avec la direction.
class BandeauAVerifier extends StatelessWidget {
  /// Le bandeau de [paiement] ; avec [prenom], il dit de qui il s'agit.
  const BandeauAVerifier({required this.paiement, this.prenom, super.key});

  /// La cle du bandeau de [profilId] (tests).
  static Key cle(String profilId) => ValueKey<String>('a-verifier-$profilId');

  /// Le paiement a verifier.
  final PaiementAVerifier paiement;

  /// Le prenom de l'eleve, quand l'ecran montre toute la famille.
  final String? prenom;

  @override
  Widget build(BuildContext context) {
    final String phrase = phraseAVerifier(paiement);
    final String? p = prenom;
    return BandeauAttention(
      titre: t.adulte.recharge.resultat.aVerifierTitre,
      message:
          '${p == null ? phrase : t.adulte.recharge.regularisationDe(prenom: p, message: phrase)}'
          '\n${ligneReferenceAVerifier(paiement)}',
    );
  }
}

/// Les frais de la famille, dans un paiement que la direction verifie.
class BandeauFraisAVerifier extends StatelessWidget {
  /// Cree le bandeau.
  const BandeauFraisAVerifier({super.key});

  /// La cle du bandeau (tests).
  static const Key cle = Key('foyer.frais-a-verifier');

  @override
  Widget build(BuildContext context) => BandeauAttention(
    key: cle,
    titre: t.adulte.recharge.aVerifier.fraisTitre,
    message: t.adulte.recharge.aVerifier.fraisPhrase,
  );
}

/// Tout ce que la direction verifie pour cette famille : un bandeau par
/// paiement, avec le prenom, puis les frais de famille. Rien quand il n'y a
/// rien, ou quand la source ne le dit pas encore.
class BandeauxAVerifierFoyer extends ConsumerWidget {
  /// Cree la liste ; [ecartBas] la separe de ce qui suit, quand elle existe.
  const BandeauxAVerifierFoyer({
    this.ecartBas = AppSpacing.xl,
    this.frais = true,
    this.sauf = const <String>{},
    super.key,
  });

  /// Faux quand l'ecran dit deja les frais de famille ailleurs.
  final bool frais;

  /// Les eleves dont l'ecran dit deja le paiement ailleurs.
  final Set<String> sauf;

  /// L'ecart sous le dernier bandeau.
  final double ecartBas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (VersionMagasin.active) return const SizedBox.shrink();
    final List<BeneficiaireRecharge> liste =
        ref.watch(beneficiairesRechargeProvider).value ??
        const <BeneficiaireRecharge>[];
    final bool avecFrais =
        frais && (ref.watch(detteFamilleProvider).value?.aVerifier ?? false);
    final List<Widget> bandeaux = <Widget>[
      for (final BeneficiaireRecharge b in liste)
        if (b.aVerifier case final PaiementAVerifier p
            when !sauf.contains(b.id))
          BandeauAVerifier(
            key: BandeauAVerifier.cle(b.id),
            paiement: p,
            prenom: b.prenom,
          ),
      if (avecFrais) const BandeauFraisAVerifier(),
    ];
    if (bandeaux.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: ecartBas),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.sm,
        children: bandeaux,
      ),
    );
  }
}
