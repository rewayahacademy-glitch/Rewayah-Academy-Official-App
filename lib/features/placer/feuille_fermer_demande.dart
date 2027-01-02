/// « Fermer la demande » : la direction dit pourquoi, la famille le lit.
library;

import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/selecteur_motif.dart';
import 'composants_placer.dart';

/// Ouvre la feuille ; rend la raison, ou `null` si la personne renonce.
Future<String?> ouvrirFermerDemande(BuildContext context) =>
    AppBottomSheet.ouvrir<String>(
      context,
      titre: t.cy.fermer.titre,
      constructeur: (BuildContext ctx) =>
          _FeuilleFermer(onFini: (String m) => Navigator.of(ctx).pop(m)),
    );

class _FeuilleFermer extends StatefulWidget {
  const _FeuilleFermer({required this.onFini});

  final ValueChanged<String> onFini;

  @override
  State<_FeuilleFermer> createState() => _EtatFermer();
}

class _EtatFermer extends State<_FeuilleFermer> {
  final TextEditingController _motif = TextEditingController();
  bool _tente = false;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  bool get _valide {
    final int n = _motif.text.trim().length;
    return n >= 3 && n <= 500;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      PhrasePlacer(t.cy.fermer.contexte),
      Ecart.vLg,
      SelecteurMotif(
        motifs: t.cy.fermer.motifs,
        controleur: _motif,
        libelleChamp: t.cy.fermer.motif,
        erreur: _tente && !_valide ? t.cy.motifRequis : null,
        onChange: (String _) => setState(() {}),
      ),
      Ecart.vXxl,
      ActionPrincipale(
        key: const ValueKey<String>('placer-fermer-envoyer'),
        libelle: t.cy.fermer.envoyer,
        onPress: () => _valide
            ? widget.onFini(_motif.text.trim())
            : setState(() => _tente = true),
      ),
    ],
  );
}
