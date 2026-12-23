/// La famille retire elle-meme une demande en attente : la direction n'y
/// travaille plus, le creneau ne la compte plus, un mois deja paye pour elle
/// est rendu. Le serveur decide (`retirer_demande_horaire`) ; il refuse une
/// demande deja traitee.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/offres/contre_proposition_famille.dart';
import '../../core/offres/port_suivi_demandes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/confirm_destructive.dart';
import '../../core/widgets/lien_fleche.dart';

/// « Retirer la demande », au pied d'une demande en attente.
class RetraitDemande extends ConsumerStatefulWidget {
  /// Cree le lien.
  const RetraitDemande({required this.demande, super.key});

  /// La demande, encore en attente.
  final SuiviDemande demande;

  /// La cle du lien d'une demande.
  static Key lienKey(String demandeId) =>
      ValueKey<String>('demande-retirer-$demandeId');

  @override
  ConsumerState<RetraitDemande> createState() => _RetraitDemandeEtat();
}

class _RetraitDemandeEtat extends ConsumerState<RetraitDemande> {
  bool _enCours = false;
  String? _echec;

  Future<void> _retirer() async {
    final mots = t.suiviDemandes.retrait;
    final SuiviDemande d = widget.demande;
    final String dePrenom = deDevant(d.prenom);
    final bool confirme = await ConfirmDestructive.demander(
      context,
      question: mots.question(dePrenom: dePrenom),
      consequence: VersionMagasin.active
          ? t.magasin.retraitDemande
          : mots.consequence,
      libelleConfirmer: mots.confirmer,
      libelleAnnuler: mots.garder,
    );
    if (!confirme || !mounted) return;
    setState(() {
      _enCours = true;
      _echec = null;
    });
    try {
      await ref.read(portContrePropositionProvider).retirer(d.eleveId);
      ref
          .read(avisEphemereProvider.notifier)
          .dire(mots.fait(dePrenom: dePrenom));
      ref.invalidate(suiviDemandesProvider);
    } on Object {
      if (mounted) setState(() => _echec = mots.echec);
      // Deja traitee, ou reponse perdue : la page relit la verite.
      ref.invalidate(suiviDemandesProvider);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      if (_echec case final String phrase) ...<Widget>[
        Text(
          phrase,
          style: AppPalette.of(context).inkStrong.applyTo(
            Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vSm,
      ],
      LienFleche(
        key: RetraitDemande.lienKey(widget.demande.demandeId),
        libelle: t.suiviDemandes.retrait.lien,
        fleche: false,
        alignerEnDebut: true,
        enCours: _enCours,
        onPress: _enCours ? null : () => unawaited(_retirer()),
      ),
    ],
  );
}
