// V1-E-ELEVES-FAMILLES-B : la feuille de confirmation d'un geste du dossier
// (placer, retirer d'une classe). Elle dit ce que le geste fait avant de le
// faire (K-58), demande un motif (CONTRAT-V1 §1.4 : 3 a 500 signes, jamais
// absent), cree la cle d'idempotence a son ouverture (§4.1) et traduit les
// refus du serveur en une phrase (`ge.codes.*`). Un echec dit « non
// confirme », jamais « non envoye » (K-59).
library;

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../core/gestion_eleves/reponse_geste.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/champ_etiquete.dart';

/// LOT 5A (14/12/2026) : un geste arrete avant de partir au serveur (une
/// photo pas encore choisie, une langue pas choisie) : la phrase dit quoi
/// faire, rien n'a ete envoye.
class RefusLocal implements Exception {
  /// Cree le refus.
  const RefusLocal(this.phrase);

  /// Ce que la personne doit faire.
  final String phrase;

  @override
  String toString() => 'RefusLocal($phrase)';
}

/// La phrase d'un echec de geste : refus du serveur (traduit), droit
/// manquant, refus avant l'envoi, ou resultat non confirme.
String messageDeRefus(Object erreur) {
  if (erreur is RefusLocal) {
    return erreur.phrase;
  }
  if (erreur is GesteRefuse) {
    return phraseDuCode(t, erreur.code, erreur.params);
  }
  if (erreur is CapaciteManquante) {
    return t.ge.eleves.dossier.placement.droitManquant;
  }
  return t.ge.eleves.dossier.placement.nonConfirme;
}

/// La feuille de confirmation d'un geste avec motif.
class FeuilleConfirmation extends StatefulWidget {
  /// Cree la feuille.
  const FeuilleConfirmation({
    required this.phrase,
    required this.libelleAction,
    required this.fait,
    required this.onConfirmer,
    this.details = const <Widget>[],
    this.motifInitial = '',
    super.key,
  });

  /// Ce que le geste fait, avant de le faire.
  final String phrase;

  /// Le libelle du bouton.
  final String libelleAction;

  /// La phrase quand c'est fait.
  final String fait;

  /// Ce qui suit la phrase (les reserves d'une classe, par exemple).
  final List<Widget> details;

  /// Un motif deduit, modifiable (K-57 : deduit avant saisi).
  final String motifInitial;

  /// Le geste : recoit le motif et la cle d'idempotence ; leve
  /// [GesteRefuse] ou [CapaciteManquante].
  final Future<void> Function(String motif, String cle) onConfirmer;

  /// Le champ du motif (tests).
  static const Key cleMotif = ValueKey<String>('dossier-motif');

  /// Le bouton de confirmation (tests).
  static const Key cleConfirmer = ValueKey<String>('dossier-confirmer');

  /// La phrase « c'est fait » (tests).
  static const Key cleFait = ValueKey<String>('dossier-fait');

  /// L'echec (tests).
  static const Key cleErreur = ValueKey<String>('dossier-erreur');

  /// Ouvre la feuille ; rend vrai si le geste a abouti.
  static Future<bool?> ouvrir(
    BuildContext context, {
    required String titre,
    required String phrase,
    required String libelleAction,
    required String fait,
    required Future<void> Function(String motif, String cle) onConfirmer,
    List<Widget> details = const <Widget>[],
    String motifInitial = '',
  }) => AppBottomSheet.ouvrir<bool>(
    context,
    titre: titre,
    libelleFermer: t.ge.eleves.dossier.placement.fermer,
    constructeur: (BuildContext _) => FeuilleConfirmation(
      phrase: phrase,
      libelleAction: libelleAction,
      fait: fait,
      onConfirmer: onConfirmer,
      details: details,
      motifInitial: motifInitial,
    ),
  );

  @override
  State<FeuilleConfirmation> createState() => _EtatFeuille();
}

class _EtatFeuille extends State<FeuilleConfirmation> {
  late final TextEditingController _motif = TextEditingController(
    text: widget.motifInitial,
  );

  /// Une cle par intention, creee a l'ouverture (CONTRAT-V1 §4.1).
  final String _cle = const Uuid().v4();
  bool _envoi = false;
  bool _fait = false;
  String? _erreur;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _confirmer() async {
    final String motif = _motif.text.trim();
    if (motif.length < 3) {
      setState(() => _erreur = t.ge.comptes.etapes.motifManque);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await widget.onConfirmer(motif, _cle);
      if (mounted) setState(() => _fait = true);
    } on Object catch (e) {
      if (mounted) setState(() => _erreur = messageDeRefus(e));
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final k = t.ge.eleves.dossier.placement;
    if (_fait) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              widget.fait,
              key: FeuilleConfirmation.cleFait,
              style: textes.bodyMedium,
            ),
          ),
          Ecart.vXl,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              libelle: k.fermer,
              niveau: NiveauAction.secondaire,
              pleineLargeur: false,
              onPress: () => Navigator.of(context).pop(true),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(widget.phrase, style: textes.bodyMedium),
        for (final Widget d in widget.details) ...<Widget>[Ecart.vMd, d],
        Ecart.vLg,
        ChampEtiquete(
          cleChamp: FeuilleConfirmation.cleMotif,
          libelle: k.motifLibelle,
          controller: _motif,
          maxLines: 2,
          onChanged: (String _) => setState(() => _erreur = null),
        ),
        Ecart.vLg,
        if (_erreur case final String e) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              e,
              key: FeuilleConfirmation.cleErreur,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vMd,
        ],
        ActionPrincipale(
          key: FeuilleConfirmation.cleConfirmer,
          libelle: widget.libelleAction,
          enCours: _envoi,
          onPress: _confirmer,
        ),
      ],
    );
  }
}
