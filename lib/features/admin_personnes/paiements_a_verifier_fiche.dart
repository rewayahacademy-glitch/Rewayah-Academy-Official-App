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
    ] else
      switch (p.closComment) {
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
    if (p.essai) v.essai,
    ?_contestation(p.contestation),
    if (p.enDouble case final Montant m) v.double(montant: _m(m)),
    if (p.doublePossible case final Montant m) v.doublePossible(montant: _m(m)),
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

/// Les paiements a verifier de l'eleve [eleveId], avec leurs gestes.
class PaiementsAVerifierFiche extends ConsumerWidget {
  /// Cree la liste.
  const PaiementsAVerifierFiche({
    required this.eleveId,
    required this.prenom,
    required this.paiements,
    required this.peutAgir,
    required this.onRelire,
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
      phrase: p.ouvert ? v.cloreAide : v.cloreAideDouble,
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
          if (i > 0) Ecart.vMd,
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
                  description: p.ouvert ? v.cloreAide : v.cloreAideDouble,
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
