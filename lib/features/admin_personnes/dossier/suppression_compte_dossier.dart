// G3 bis (directeur, 29/11/2026 : plus aucune surcouche) : la suppression d'un
// compte d'eleve reste atteignable, depuis le dossier de l'eleve, menu « ... »
// de l'en-tete. Rien n'est recree : c'est le geste de « Comptes »
// (`supprimerComptes`) avec sa confirmation (qui dit ce qui disparait) et sa
// double verification. Le menu n'existe que pour qui a `comptes.supprimer` ;
// le serveur reste la barriere.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/admin/fiche_eleve_direction.dart';
import '../../../core/admin/service_comptes.dart';
import '../../../core/domain/enums.dart';
import '../../../core/gestion_eleves/capacites_direction.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/router/routes_gestion_eleves.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/menu_actions.dart';
import '../../admin_comptes/gestes_compte.dart';

/// Le menu « ... » du dossier : « Supprimer ce compte ».
class MenuSuppressionDossier extends ConsumerStatefulWidget {
  /// Cree le menu.
  const MenuSuppressionDossier({required this.fiche, super.key});

  /// La fiche de l'eleve.
  final FicheEleveDirection fiche;

  /// Le declencheur « ... » (tests).
  static const Key cle = ValueKey<String>('dossier-menu-suppression');

  @override
  ConsumerState<MenuSuppressionDossier> createState() => _EtatSuppression();
}

class _EtatSuppression extends ConsumerState<MenuSuppressionDossier> {
  BilanSuppression? _bilan;

  /// Le compte tel que le geste existant l'attend : seuls l'identifiant, le
  /// nom et le role servent a la confirmation et a la requete.
  CompteAdmin get _compte => CompteAdmin(
    profilId: widget.fiche.id,
    identifiant: widget.fiche.matricule,
    prenom: widget.fiche.prenom,
    nom: widget.fiche.nom,
    role: AppRole.student,
    etat: AccountStatus.depuisSql(widget.fiche.etatCompte),
    inscritLe: widget.fiche.inscritLe ?? DateTime.now(),
    accesJusquAu: widget.fiche.accesJusquAu,
    foyerId: widget.fiche.foyerId,
    piece: EtatPiece.aucune,
    contrats: 0,
    aEnseignant: false,
    enfantsDuFoyer: 0,
  );

  Future<void> _supprimer() async {
    final CompteAdmin c = _compte;
    final BilanSuppression? bilan = await supprimerComptes(
      context,
      ref,
      <CompteAdmin>[c],
    );
    if (bilan == null || !mounted) return;
    if (bilan.supprimes > 0) {
      // Le compte n'existe plus : retour a la liste des eleves.
      ref.invalidate(ficheEleveDirectionProvider(widget.fiche.id));
      GoRouter.of(context).go(RoutesGestionEleves.eleves);
      return;
    }
    setState(() => _bilan = bilan);
  }

  @override
  Widget build(BuildContext context) {
    final CapacitesDirection caps =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    if (!caps.a(CapaciteDirection.comptesSupprimer)) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        MenuActions(
          key: MenuSuppressionDossier.cle,
          points: true,
          objet: widget.fiche.libelle.isEmpty
              ? widget.fiche.matricule
              : widget.fiche.libelle,
          actions: <EntreeAction>[
            EntreeAction(
              libelle: t.admin.comptes.retrait.actionLigne,
              destructif: true,
              onChoix: _supprimer,
            ),
          ],
        ),
        if (_bilan case final BilanSuppression b) ...<Widget>[
          Ecart.vSm,
          VueBilanSuppression(
            bilan: b,
            onFermer: () => setState(() => _bilan = null),
          ),
        ],
      ],
    );
  }
}
