// Les paiements a verifier d'un eleve, dans la section « Paiement » de son
// dossier : ce qui est demande, recu, rendu, compte, ce qui reste, qui a clos,
// quand et pourquoi. La verite s'ecrit sur l'objet ; toutes les sommes viennent
// du serveur.
//
// Deux gestes : « Compter sur le solde » (la fiche de saisie qui existe deja,
// reference imposee) et « Clore avec un motif » (la feuille de confirmation du
// dossier). Rembourser se fait chez Stripe : aucun bouton ne le promet ici.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin/fiche_eleve_direction.dart';
import '../../core/capacites/port_paiements_saisis.dart' show ElevePourPaiement;
import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/finance/situation_paiement.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/texte_tout_lire.dart';
import '../admin_finance/paiements/paiements_page.dart'
    show ouvrirSaisiePaiement;
import '../compte/donnees_compte.dart' show dateLongue;
import 'dossier/feuille_confirmation.dart';

String _m(Montant m) => sansAncre(formaterMontant(m));

/// Ce qui s'est passe pour [p], une phrase par fait, la principale d'abord.
List<String> phrasesPaiementAVerifier(PaiementAVerifierFiche p) {
  final v = t.admin.ficheEleve.paiement.aVerifier;
  final String reference = p.reference;
  final Montant? recu = p.recu;
  final Montant? rendu = p.rendu;
  final Montant? compte = p.compte;
  final Montant? reste = p.reste;
  final DateTime? closLe = p.closLe;
  final String? par = switch (p.closPar) {
    final String nom => isolerSens(nom),
    null => null,
  };
  final bool traite = (rendu?.mineur ?? 0) > 0 || (compte?.mineur ?? 0) > 0;
  return <String>[
    if (closLe == null) ...<String>[
      recu == null
          ? v.ouvertSansSomme(
              reference: reference,
              depuis: dateLongue(p.depuis),
              demande: _m(p.demande),
            )
          : v.ouvert(
              reference: reference,
              depuis: dateLongue(p.depuis),
              recu: _m(recu),
              demande: _m(p.demande),
            ),
      if (traite && rendu != null && compte != null)
        reste == null
            ? v.traiteSansReste(rendu: _m(rendu), compte: _m(compte))
            : v.traite(rendu: _m(rendu), compte: _m(compte), reste: _m(reste)),
      if (p.rouvertLe case final DateTime le) v.rouvert(le: dateLongue(le)),
    ] else ...<String>[
      switch (p.issueLue) {
        'contestation_perdue' => v.closBanque(
          reference: reference,
          le: dateLongue(closLe),
        ),
        // Compte puis rendu : la date de cloture est celle du compte, pas celle
        // du remboursement.
        'rendu' when p.closComment == 'compte' => v.renduSansDate(
          reference: reference,
        ),
        'rendu' => v.rendu(reference: reference, le: dateLongue(closLe)),
        'compte' when par != null => v.compte(
          reference: reference,
          par: par,
          le: dateLongue(closLe),
        ),
        'compte' => v.compteSansNom(
          reference: reference,
          le: dateLongue(closLe),
        ),
        _ when par != null => v.motif(
          reference: reference,
          par: par,
          le: dateLongue(closLe),
          motif: isolerSens(p.closMotif ?? ''),
        ),
        _ => v.motifSansNom(
          reference: reference,
          le: dateLongue(closLe),
          motif: isolerSens(p.closMotif ?? ''),
        ),
      },
      if (p.issueLue == 'compte' &&
          rendu != null &&
          rendu.mineur > 0 &&
          compte != null)
        // Conteste ou perdu, l'argent compte a quitte le solde : « encore sur le
        // solde » serait faux.
        if (_soldeConteste(p) == null)
          v.compteRendu(rendu: _m(rendu), compte: _m(compte))
        else if (reste != null)
          v.traite(rendu: _m(rendu), compte: _m(compte), reste: _m(reste)),
      ..._apresMotif(p, traite: traite),
      ..._situation(p.situation),
    ],
    if (p.essai) v.essai,
    ?_contestation(p.contestation),
    ?_soldeConteste(p),
    if (p.ouvert) ?_sansCompter(p),
    if (p.doublePossible case final Montant m)
      switch (p.issueLue) {
        null when p.ouvert => v.doubleOuvert(montant: _m(m)),
        'rendu' => v.doublePossible(montant: _m(m)),
        _ => v.doubleAutre(montant: _m(m)),
      },
  ];
}

/// Clos avec un motif : ce que cet argent est devenu, que le motif ne dit pas.
/// Rien quand la banque l'a repris, sa phrase le dit.
List<String> _apresMotif(PaiementAVerifierFiche p, {required bool traite}) {
  final v = t.admin.ficheEleve.paiement.aVerifier;
  final Montant? reste = p.reste;
  if (p.issueLue != 'motif' || p.contestation?.statut == 'perdu') {
    return const <String>[];
  }
  return <String>[
    if (traite && p.rendu != null && p.compte != null && reste != null)
      v.traite(rendu: _m(p.rendu!), compte: _m(p.compte!), reste: _m(reste)),
    if (reste == null || reste.mineur > 0)
      reste == null || traite
          ? v.motifSansReste
          : v.motifReste(reste: _m(reste)),
  ];
}

/// Pourquoi ce paiement ouvert ne se compte pas, quand le serveur le dit.
/// `essai` a deja sa phrase.
String? _sansCompter(PaiementAVerifierFiche p) {
  final v = t.admin.ficheEleve.paiement.aVerifier;
  if (p.conteste) return v.compterConteste;
  if (p.contestation?.statut == 'perdu') return v.comptePerdu;
  return switch (p.refusCompte) {
    'contestation' => v.refus.contestation,
    'devise' => v.refus.autreDevise,
    'somme_inconnue' => v.compterInconnu,
    _ => null,
  };
}

/// Ce que l'eleve du dossier doit encore, une fois le paiement clos ; rien
/// quand le serveur ne le dit pas.
List<String> _situation(SituationPaiement s) {
  final v = t.admin.ficheEleve.paiement.aVerifier;
  return <String>[
    ?switch ((s.reste, s.avant, s.aJour)) {
      (final Montant m, final DateTime d, _) => v.resteEleveAvant(
        reste: _m(m),
        date: dateLongue(d),
      ),
      (final Montant m, null, _) => v.resteEleve(reste: _m(m)),
      (null, _, true) => v.aJourEleve,
      _ => null,
    },
    if (s.frais case final Montant f)
      t.adulte.recharge.situation.frais(frais: _m(f)),
  ];
}

String? _contestation(ContestationFiche? c) {
  if (c == null) return null;
  final v = t.admin.ficheEleve.paiement.aVerifier;
  final String depuis = dateLongue(c.ouverteLe);
  final String clos = dateLongue(c.closeLe ?? c.ouverteLe);
  return switch (c.statut) {
    'ouvert' => v.conteste(le: depuis, montant: _m(c.montant)),
    'perdu' => v.contestePerdu(le: clos, montant: _m(c.montant)),
    'gagne' => v.contesteGagne(le: clos),
    'enquete' => v.enquete(le: depuis, montant: _m(c.montant)),
    'enquete_close' => v.enqueteClose(le: clos),
    _ => null,
  };
}

/// Ce que la contestation a fait au solde : une somme deja comptee en sort des
/// l'ouverture, et n'y revient que si la banque donne raison a l'academie.
String? _soldeConteste(PaiementAVerifierFiche p) {
  final v = t.admin.ficheEleve.paiement.aVerifier;
  final bool perdu = p.contestation?.statut == 'perdu';
  if (!p.conteste && !perdu) return null;
  if ((p.compte?.mineur ?? 0) > 0) return v.sortiDuSolde;
  return perdu && p.compte != null ? v.soldeInchange : null;
}

/// Les paiements a verifier de l'eleve [eleveId], avec leurs gestes.
class PaiementsAVerifierFiche extends ConsumerWidget {
  /// Cree la liste.
  const PaiementsAVerifierFiche({
    required this.eleveId,
    required this.prenom,
    required this.paiements,
    required this.peutAgir,
    required this.onRelire,
    this.redevientAPayer = false,
    this.enfant = false,
    super.key,
  });

  /// L'eleve.
  final String eleveId;

  /// Son prenom, ou son nom d'affichage.
  final String prenom;

  /// Les paiements, ouverts d'abord.
  final List<PaiementAVerifierFiche> paiements;

  /// Faux hors ligne ou pendant un envoi : le geste ne part pas.
  final bool Function() peutAgir;

  /// Relit le dossier.
  final VoidCallback onRelire;

  /// Vrai quand quelque chose redevient a payer une fois le paiement clos.
  final bool redevientAPayer;

  /// Vrai pour un enfant, faux pour un adulte ou quand l'age est inconnu.
  final bool enfant;

  String _cloreAide(PaiementAVerifierFiche p) {
    final v = t.admin.ficheEleve.paiement.aVerifier;
    if (!p.ouvert) return v.cloreAideDouble;
    // Contestation perdue : le mois est deja a payer, clore n'y change rien.
    if (p.contestation?.statut == 'perdu') return v.cloreAideSansDette;
    // La somme que l'eleve doit, quand le serveur la donne ; sinon son etat.
    final bool redevient = switch (p.situation.aJour) {
      null => redevientAPayer,
      _ => p.situation.reste != null,
    };
    return redevient ? v.cloreAide : v.cloreAideSansDette;
  }

  /// La phrase du paiement [commandeId].
  static Key clePhrase(String commandeId) =>
      ValueKey<String>('a-verifier-phrase-$commandeId');

  /// « Compter sur le solde ».
  static Key cleCompter(String commandeId) =>
      ValueKey<String>('a-verifier-compter-$commandeId');

  /// « Clore avec un motif ».
  static Key cleClore(String commandeId) =>
      ValueKey<String>('a-verifier-clore-$commandeId');

  Future<void> _compter(
    BuildContext context,
    PaiementAVerifierFiche p,
    Montant reste,
  ) async {
    if (!peutAgir()) return;
    final bool change = await ouvrirSaisiePaiement(
      context,
      ElevePourPaiement(profilId: eleveId, prenom: prenom, resteAPayer: reste),
      reference: p.reference,
      doublePossible: p.doublePossible,
      precision: switch (p.sansGarantie) {
        true when enfant =>
          t.admin.ficheEleve.paiement.aVerifier.sansGarantieEnfant,
        true => t.admin.ficheEleve.paiement.aVerifier.sansGarantieEleve,
        false => null,
      },
    );
    if (change && context.mounted) onRelire();
  }

  Future<void> _clore(
    BuildContext context,
    WidgetRef ref,
    PaiementAVerifierFiche p,
  ) async {
    if (!peutAgir()) return;
    final PortFicheEleveDirection? port = ref.read(
      portFicheEleveDirectionProvider,
    );
    if (port == null) return;
    final v = t.admin.ficheEleve.paiement.aVerifier;
    bool parti = false;
    await FeuilleConfirmation.ouvrir(
      context,
      titre: v.clore,
      phrase: _cloreAide(p),
      libelleAction: v.clore,
      fait: v.cloreFait,
      onConfirmer: (String motif, String _) async {
        if (motif.length < 5 || motif.length > 500) {
          throw RefusLocal(v.refus.motif);
        }
        parti = true;
        try {
          await port.clorePaiementAVerifier(
            commandeId: p.commandeId,
            motif: motif,
          );
        } on RefusCloture catch (refus) {
          throw RefusLocal(switch (refus.motif) {
            MotifRefusCloture.droits => v.refus.droits,
            MotifRefusCloture.motif => v.refus.motif,
            MotifRefusCloture.introuvable => v.refus.introuvable,
            MotifRefusCloture.contestation => v.refus.clotureContestee,
          });
        }
      },
    );
    // Clos, deja clos ou sans reponse : le dossier dit ou en est ce paiement.
    if (parti && context.mounted) onRelire();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = t.admin.ficheEleve.paiement.aVerifier;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle style = palette.inkStrong.applyTo(
      Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SectionHeader(titre: v.titre),
        Ecart.vSm,
        // Un paiement, une carte : ses faits, puis ses gestes.
        for (final (int i, PaiementAVerifierFiche p)
            in paiements.indexed) ...<Widget>[
          if (i > 0) Ecart.vLg,
          CarteLignes(
            lignes: <Widget>[
              FondDeLigne(
                key: clePhrase(p.commandeId),
                couleur: palette.surfaceRaised.background,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    spacing: AppSpacing.xs,
                    children: <Widget>[
                      for (final String phrase in phrasesPaiementAVerifier(p))
                        TexteToutLire.portion(phrase, style: style),
                    ],
                  ),
                ),
              ),
              if (p.aCompter case final Montant reste)
                SettingRow(
                  key: cleCompter(p.commandeId),
                  title: v.compter,
                  description: v.compterAide(reste: _m(reste)),
                  lien: true,
                  onPress: () => _compter(context, p, reste),
                ),
              if (p.aClore)
                SettingRow(
                  key: cleClore(p.commandeId),
                  title: v.clore,
                  description: _cloreAide(p),
                  lien: true,
                  onPress: () => _clore(context, ref, p),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
