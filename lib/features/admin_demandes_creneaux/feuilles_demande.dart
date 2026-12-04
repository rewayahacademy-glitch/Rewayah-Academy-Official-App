/// CY-E1 : les feuilles des gestes sur une demande de creneau (proposer un
/// autre creneau, fermer, inviter a choisir dans la vitrine, creer la classe).
/// CY-E2 (03/12/2026) : « Voir la demande » est une page
/// (`demande_creneau_page.dart`) ; sa feuille est supprimee. Le patron des gestes de la direction (GE) : capacite lue par le
/// serveur, motif ecrit, cle d'idempotence gardee pour toutes les pressions
/// d'une feuille, refus dit en une phrase par son code ([phraseDuCode]), et
/// « non confirme » quand le serveur ne repond pas (K-59, D5).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/gestion_eleves/port_demandes_creneaux.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/selecteur_motif.dart';

/// Le message d'un geste qui n'aboutit pas : la phrase du code, le droit
/// manquant, ou « non confirme ».
String messageEchec(Object e) => switch (e) {
  GesteRefuse(:final String code, :final Map<String, Object?> params) =>
    phraseDuCode(t, code, params),
  CapaciteManquante() => t.cy.droitGeste,
  _ => t.cy.nonConfirme,
};

/// Le texte d'une feuille : la phrase de contexte (K-58).
Widget contexteFeuille(BuildContext context, String texte) => Text(
  texte,
  style: AppPalette.of(context).inkMuted
      .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
);

/// Le retour d'un echec, sous le bouton, lu par le lecteur d'ecran.
Widget echecFeuille(BuildContext context, String texte, String cle) => Padding(
  padding: const EdgeInsets.only(top: AppSpacing.md),
  child: Semantics(
    liveRegion: true,
    child: Text(
      texte,
      key: ValueKey<String>(cle),
      style: AppPalette.of(context).inkAlert
          .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
    ),
  ),
);

// ---------------------------------------------------------------------------
// Fermer, inviter : un motif ecrit
// ---------------------------------------------------------------------------

/// Le geste a motif d'une ligne.
enum GesteAMotifDemande {
  /// Fermer la demande (la famille lit la raison).
  fermer,

  /// Inviter la famille d'avant la vitrine a choisir dans la vitrine.
  inviter,
}

/// Ouvre la feuille a motif ; rend la phrase du retour, nulle si la personne
/// renonce.
Future<String?> ouvrirGesteAMotif(
  BuildContext context, {
  required LigneDemandeCreneau ligne,
  required GesteAMotifDemande geste,
}) => AppBottomSheet.ouvrir<String>(
  context,
  titre: switch (geste) {
    GesteAMotifDemande.fermer => t.cy.fermer.titre,
    GesteAMotifDemande.inviter => t.cy.inviter.titre,
  },
  constructeur: (BuildContext ctx) => FeuilleGesteAMotif(
    ligne: ligne,
    geste: geste,
    onFini: (String r) => Navigator.of(ctx).pop(r),
  ),
);

/// La feuille d'un geste a motif.
class FeuilleGesteAMotif extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleGesteAMotif({
    required this.ligne,
    required this.geste,
    required this.onFini,
    super.key,
  });

  /// La demande.
  final LigneDemandeCreneau ligne;

  /// Le geste.
  final GesteAMotifDemande geste;

  /// Le geste est fait : la phrase du retour.
  final ValueChanged<String> onFini;

  @override
  ConsumerState<FeuilleGesteAMotif> createState() => _EtatGesteAMotif();
}

class _EtatGesteAMotif extends ConsumerState<FeuilleGesteAMotif> {
  final String _cle = const Uuid().v4();
  final TextEditingController _motif = TextEditingController();
  bool _enCours = false;
  bool _tente = false;
  String? _echecTexte;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  bool get _motifValide {
    final int n = _motif.text.trim().length;
    return n >= 3 && n <= 500;
  }

  Future<void> _envoyer() async {
    if (!_motifValide) {
      setState(() => _tente = true);
      return;
    }
    setState(() {
      _enCours = true;
      _echecTexte = null;
    });
    final PortDemandesCreneaux port = ref.read(portDemandesCreneauxProvider);
    final String motif = _motif.text.trim();
    try {
      switch (widget.geste) {
        case GesteAMotifDemande.fermer:
          await port.fermer(widget.ligne.id, motif: motif, cle: _cle);
          widget.onFini(t.cy.fermer.fait);
        case GesteAMotifDemande.inviter:
          await port.inviterVitrine(widget.ligne.id, motif: motif, cle: _cle);
          widget.onFini(t.cy.inviter.fait);
      }
    } on Object catch (e) {
      if (mounted) setState(() => _echecTexte = messageEchec(e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool fermer = widget.geste == GesteAMotifDemande.fermer;
    final String id = widget.ligne.id;
    return Column(
      key: ValueKey<String>('cy-feuille-${widget.geste.name}-$id'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        contexteFeuille(
          context,
          fermer ? t.cy.fermer.contexte : t.cy.inviter.contexte,
        ),
        Ecart.vLg,
        SelecteurMotif(
          motifs: fermer ? t.cy.fermer.motifs : t.cy.inviter.motifs,
          controleur: _motif,
          libelleChamp: fermer ? t.cy.fermer.motif : t.cy.inviter.motif,
          lectureSeule: _enCours,
          erreur: _tente && !_motifValide ? t.cy.motifRequis : null,
          onChange: (String _) => setState(() {}),
        ),
        Ecart.vXxl,
        ActionPrincipale(
          key: ValueKey<String>('cy-envoyer-${widget.geste.name}-$id'),
          libelle: fermer ? t.cy.fermer.envoyer : t.cy.inviter.envoyer,
          niveau: fermer ? NiveauAction.destructive : NiveauAction.principale,
          enCours: _enCours,
          onPress: _enCours ? null : () => unawaited(_envoyer()),
        ),
        if (_echecTexte case final String e)
          echecFeuille(context, e, 'cy-echec-$id'),
      ],
    );
  }
}
