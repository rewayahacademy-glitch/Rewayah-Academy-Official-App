/// CY-E1 : « Creer la classe avec ces demandes » (une feuille par fichier :
/// K-56, un seul bouton plein par fichier).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/admin/enseignants_classe.dart';
import '../../core/admin/service_groupes.dart' show TypePublicGroupe;
import '../../core/capacites/port_enseignants_classe.dart'
    show EnseignantPropose;
import '../../core/gestion_eleves/port_demandes_creneaux.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart'
    show fuseauxDesCreneaux;
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/menu_filtre.dart';
import 'dossier_creneau.dart' show phraseEnseignantsCreneau;
import 'feuilles_demande.dart';
import 'libelles_demandes_creneaux.dart';

// ---------------------------------------------------------------------------
// Creer la classe avec les demandes d'un creneau
// ---------------------------------------------------------------------------

/// Ouvre la feuille ; rend la phrase du retour, nulle si la personne renonce.
Future<String?> ouvrirCreerClasse(
  BuildContext context, {
  required GroupeCreneau groupe,
}) => AppBottomSheet.ouvrir<String>(
  context,
  titre: t.cy.creer.titre,
  constructeur: (BuildContext ctx) => FeuilleCreerClasse(
    groupe: groupe,
    onFini: (String r) => Navigator.of(ctx).pop(r),
  ),
);

/// La feuille « Creer la classe avec ces demandes ». L'enseignant est
/// facultatif : sans lui, la classe attend le sien (le serveur le dit).
class FeuilleCreerClasse extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleCreerClasse({
    required this.groupe,
    required this.onFini,
    super.key,
  });

  /// Le creneau et ses demandes.
  final GroupeCreneau groupe;

  /// Le geste est fait : la phrase du retour.
  final ValueChanged<String> onFini;

  @override
  ConsumerState<FeuilleCreerClasse> createState() => _EtatCreerClasse();
}

class _EtatCreerClasse extends ConsumerState<FeuilleCreerClasse> {
  final String _cle = const Uuid().v4();
  String? _enseignant;
  bool _enCours = false;
  String? _echecTexte;

  TypePublicGroupe get _type => widget.groupe.public.typePublic == 'adulte'
      ? TypePublicGroupe.adulte
      : TypePublicGroupe.enfant;

  Future<void> _envoyer() async {
    setState(() {
      _enCours = true;
      _echecTexte = null;
    });
    try {
      await ref
          .read(portDemandesCreneauxProvider)
          .creerClasse(
            <String>[
              for (final DemandeDuCreneau d in widget.groupe.demandes) d.id,
            ],
            enseignant: _enseignant,
            motif: t.cy.creer.motif,
            cle: _cle,
          );
      widget.onFini(t.cy.creer.fait);
    } on Object catch (e) {
      if (mounted) setState(() => _echecTexte = messageEchec(e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.cy.creer;
    final GroupeCreneau g = widget.groupe;
    fuseauxDesCreneaux(ref, <String>[?g.fuseauFamille]);
    final List<EnseignantPropose> enseignants =
        ref.watch(enseignantsPourClasseProvider(_type)).value ??
        const <EnseignantPropose>[];
    return Column(
      key: ValueKey<String>('cy-feuille-creer-${g.cle}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        contexteFeuille(context, k.contexte(nb: '${g.demandes.length}')),
        Ecart.vLg,
        LigneCleValeur(
          cle: t.cy.creneau.creneau,
          valeur: creneauDeuxHeures(g.creneauFamille, g.fuseauFamille, paris: g.creneauParis),
        ),
        Ecart.vLg,
        if (g.enseignantsPossibles > 0) ...<Widget>[
          contexteFeuille(
            context,
            g.candidatsARecevoir > 0
                ? phraseEnseignantsCreneau(
                    g.enseignantsActifs,
                    candidats: g.candidatsARecevoir,
                  )
                : k.possibles(n: g.enseignantsActifs),
          ),
          Ecart.vSm,
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: MenuFiltre<String>(
            key: ValueKey<String>('cy-creer-enseignant-${g.cle}'),
            libelle: k.enseignant,
            valeur: _enseignant,
            entrees: <EntreeFiltre<String>>[
              EntreeFiltre<String>(valeur: null, libelle: k.sansEnseignant),
              for (final EnseignantPropose e in enseignants)
                EntreeFiltre<String>(valeur: e.id, libelle: e.libelle),
            ],
            onChoix: (String? id) => setState(() => _enseignant = id),
          ),
        ),
        if (_enseignant == null) ...<Widget>[
          Ecart.vSm,
          contexteFeuille(context, k.sansEnseignantDetail),
        ],
        Ecart.vXxl,
        ActionPrincipale(
          key: ValueKey<String>('cy-envoyer-creer-${g.cle}'),
          libelle: k.envoyer,
          enCours: _enCours,
          onPress: _enCours ? null : () => unawaited(_envoyer()),
        ),
        if (_echecTexte case final String e)
          echecFeuille(context, e, 'cy-echec-creer-${g.cle}'),
      ],
    );
  }
}
