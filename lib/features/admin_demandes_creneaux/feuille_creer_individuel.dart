/// « Creer le cours individuel » d'une demande : l'enseignant se choisit, tout
/// le reste vient de la demande (une feuille par fichier : K-56).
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
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/menu_filtre.dart';
import 'feuilles_demande.dart';
import 'libelles_demandes_creneaux.dart';

/// Ouvre la feuille ; rend la phrase du retour, nulle si la personne renonce.
Future<String?> ouvrirCreerIndividuel(
  BuildContext context, {
  required LigneDemandeCreneau ligne,
}) => AppBottomSheet.ouvrir<String>(
  context,
  titre: t.cy.individuel.creer,
  constructeur: (BuildContext ctx) => FeuilleCreerIndividuel(
    ligne: ligne,
    onFini: (String r) => Navigator.of(ctx).pop(r),
  ),
);

/// La feuille « Creer le cours individuel ». Un refus du serveur (enseignant
/// pris, prix, demande deja traitee) se dit dessous ; rien n'est ecrit.
class FeuilleCreerIndividuel extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleCreerIndividuel({
    required this.ligne,
    required this.onFini,
    super.key,
  });

  /// La demande.
  final LigneDemandeCreneau ligne;

  /// Le geste est fait : la phrase du retour.
  final ValueChanged<String> onFini;

  @override
  ConsumerState<FeuilleCreerIndividuel> createState() => _Etat();
}

class _Etat extends ConsumerState<FeuilleCreerIndividuel> {
  String _cle = const Uuid().v4();
  String? _enseignant;
  bool _enCours = false;
  String? _echec;

  Future<void> _envoyer(String enseignant) async {
    setState(() {
      _enCours = true;
      _echec = null;
    });
    try {
      await ref
          .read(portDemandesCreneauxProvider)
          .creerCoursIndividuel(
            widget.ligne.id,
            enseignant: enseignant,
            motif: t.cy.individuel.motif,
            cle: _cle,
          );
      widget.onFini(t.cy.individuel.succes);
    } on Object catch (e) {
      if (mounted) setState(() => _echec = messageEchec(e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.cy.individuel;
    final LigneDemandeCreneau l = widget.ligne;
    final String? choisi = _enseignant;
    final List<EnseignantPropose> enseignants =
        ref
            .watch(
              enseignantsPourClasseProvider(
                l.public.typePublic == 'adulte'
                    ? TypePublicGroupe.adulte
                    : TypePublicGroupe.enfant,
              ),
            )
            .value ??
        const <EnseignantPropose>[];
    return Column(
      key: const ValueKey<String>('cy-feuille-individuel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        contexteFeuille(context, k.contexte),
        Ecart.vLg,
        LigneCleValeur(
          cle: t.cy.creneau.creneau,
          valeur: creneauDeuxHeures(l.creneauParis, l.creneauFamille),
        ),
        Ecart.vLg,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: MenuFiltre<String>(
            key: const ValueKey<String>('cy-individuel-enseignant'),
            libelle: t.cy.creer.enseignant,
            valeur: choisi,
            entrees: <EntreeFiltre<String>>[
              EntreeFiltre<String>(valeur: null, libelle: k.choisir),
              for (final EnseignantPropose e in enseignants)
                EntreeFiltre<String>(valeur: e.id, libelle: e.libelle),
            ],
            // Un autre enseignant est un autre geste : une autre cle.
            onChoix: (String? id) => setState(() {
              _enseignant = id;
              _cle = const Uuid().v4();
              _echec = null;
            }),
          ),
        ),
        Ecart.vXxl,
        ActionPrincipale(
          key: const ValueKey<String>('cy-envoyer-individuel'),
          libelle: k.creer,
          enCours: _enCours,
          onPress: _enCours || choisi == null
              ? null
              : () => unawaited(_envoyer(choisi)),
        ),
        if (_echec case final String e)
          echecFeuille(context, e, 'cy-echec-individuel'),
      ],
    );
  }
}
