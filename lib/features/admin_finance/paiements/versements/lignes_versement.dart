// Ce que porte un versement, en lignes, et ce qu'il faut verifier avant de le
// valider ou de le payer. Les memes dans « A valider » et dans sa feuille.

import 'package:flutter/material.dart';

import '../../../../core/capacites/port_versement_ordres.dart';
import '../../../../core/i18n/isolation_bidi.dart';
import '../../../../core/i18n/pays_iso.dart';
import '../../../../core/i18n/strings.g.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/bandeau_attention.dart';
import '../../../../core/widgets/comptable/ligne_activite.dart'
    show dateComptable;
import '../../../../core/widgets/ligne_cle_valeur.dart';
import '../../../../core/widgets/texte_tout_lire.dart';
import '../../../paiements_recus/etat_coordonnees.dart' show libelleMoisPaie;
import '../feuille_valider_coordonnees.dart' show lienTitulaireDirection;
import 'phrases_versement.dart';

/// Ou en est un versement : la phrase, puis le motif ecrit avec elle.
class EtatVersement extends StatelessWidget {
  /// Cree la phrase.
  const EtatVersement(this.ordre, {super.key});

  /// Le versement.
  final OrdreVersement ordre;

  /// La cle de la phrase.
  static const Key clePhrase = ValueKey<String>('versement-etat');

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String? motif = motifEtatVersement(ordre);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          liveRegion: true,
          child: Text(
            phraseEtatVersement(ordre),
            key: clePhrase,
            style: palette.inkStrong.applyTo(
              textes.bodyLarge ?? const TextStyle(),
            ),
          ),
        ),
        if (motif != null) ...<Widget>[
          Ecart.vXs,
          TexteToutLire.portion(
            t.comptable.validation.motif(motif: motif),
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
      ],
    );
  }
}

/// Le mois, le prestataire, le compte (masque), et pourquoi un autre
/// prestataire que Wise.
class LignesVersement extends StatelessWidget {
  /// Cree les lignes.
  const LignesVersement(this.ordre, {super.key, this.compteAffiche = false});

  /// Le versement.
  final OrdreVersement ordre;

  /// Le compte entier est affiche plus bas : le masque ne le repete pas.
  final bool compteAffiche;

  @override
  Widget build(BuildContext context) {
    final OrdreVersement o = ordre;
    final a = t.admin.finance.paieWise;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        LigneCleValeur(cle: a.mois, valeur: libelleMoisPaie(o.mois)),
        LigneCleValeur(
          cle: t.comptable.encaissements.prestataire,
          valeur: nomPrestataire(o.voie),
        ),
        // Le compte d'un proche se dit toujours.
        if (o.titulaire case final String titulaire
            when !compteAffiche || o.lienTitulaire != null)
          LigneCleValeur(
            cle: a.titulaire,
            detailCle: switch (o.lienTitulaire) {
              null => null,
              final lien => a.compteTiers(lien: lienTitulaireDirection(lien)),
            },
            valeur: donneeDansLeSens(context, titulaire),
          ),
        if (o.numeroMasque case final String numero when !compteAffiche)
          LigneCleValeur(
            cle: a.numero,
            valeur: donneeDansLeSens(context, numero),
            chiffres: true,
          ),
        if (o.pays case final String pays when !compteAffiche)
          LigneCleValeur(cle: a.pays, valeur: nomDuPays(pays)),
        if (o.etat == EtatOrdreVersement.retourne)
          if (o.verseLe case final DateTime jour)
            LigneCleValeur(cle: a.date, valeur: dateComptable(jour)),
        if (o.reference case final String reference)
          LigneCleValeur(
            cle: a.reference,
            valeur: donneeDansLeSens(context, reference),
          ),
        if (o.motifAutreVoie case final String motif)
          TexteTitre(
            titre: t.admin.finance.versements.explication,
            texte: motif,
          ),
      ],
    );
  }
}

/// Un texte ecrit par une personne, sous son titre ; long, il se replie.
class TexteTitre extends StatelessWidget {
  /// Cree le bloc.
  const TexteTitre({required this.titre, required this.texte, super.key});

  /// Le titre.
  final String titre;

  /// Le texte.
  final String texte;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            titre,
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
          Ecart.vXs,
          TexteToutLire.portion(
            donneeDansLeSens(context, texte),
            style: palette.inkStrong.applyTo(
              textes.bodyLarge ?? const TextStyle(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Le fichier Wise ou figure deja ce mois, et le premier virement du meme mois.
/// Rien a verifier : rien.
class AVerifierVersement extends StatelessWidget {
  /// Cree les rappels d'un versement ; il n'y en a plus une fois l'argent
  /// parti, ou le versement refuse ou annule.
  AVerifierVersement.ordre(OrdreVersement ordre, {super.key})
    : fichierWiseLe = _aPayer(ordre) ? ordre.fichierWiseLe : null,
      precedent = _aPayer(ordre) ? ordre.precedent : null;

  /// Cree le rappel d'une personne a payer.
  const AVerifierVersement.fichier(this.fichierWiseLe, {super.key})
    : precedent = null;

  static bool _aPayer(OrdreVersement o) => switch (o.etat) {
    EtatOrdreVersement.aValider ||
    EtatOrdreVersement.valide ||
    EtatOrdreVersement.aConfirmer => true,
    _ => false,
  };

  /// Le dernier fichier Wise ou figure ce mois.
  final DateTime? fichierWiseLe;

  /// Le premier virement, revenu ou commence puis annule.
  final PrecedentVersement? precedent;

  /// La cle du rappel du fichier Wise.
  static const Key cleFichier = ValueKey<String>('versement-verifier-wise');

  /// La cle du rappel du premier virement.
  static const Key clePrecedent = ValueKey<String>('versement-precedent');

  @override
  Widget build(BuildContext context) {
    final p = t.admin.finance.versements.preparer;
    final ({String titre, String message})? avant = switch (precedent) {
      null => null,
      final PrecedentVersement x => phrasePrecedent(x),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (fichierWiseLe case final DateTime le) ...<Widget>[
          Ecart.vLg,
          BandeauAttention(
            key: cleFichier,
            titre: p.verifierWiseTitre,
            message: p.verifierWise(date: dateComptable(le)),
          ),
        ],
        if (avant != null) ...<Widget>[
          Ecart.vLg,
          BandeauAttention(
            key: clePrecedent,
            titre: avant.titre,
            message: avant.message,
          ),
        ],
      ],
    );
  }
}
