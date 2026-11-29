// « Supprimer ce compte » depuis les pages Eleves et Famille : le MEME geste
// que l'ancienne page Comptes (`supprimerComptes` : meme confirmation, memes
// refus, meme double verification `direction_supprimer_comptes`), jamais un
// second circuit. Depuis G3 bis (29/11/2026), les eleves et les tuteurs n'ont
// plus de liste dans Comptes : la suppression vit ici.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin/service_comptes.dart';
import '../../core/domain/enums.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/widgets/menu_actions.dart';
import '../admin_comptes/gestes_compte.dart';

/// Le compte a supprimer, avec ce que le geste lit : l'identifiant du profil
/// et le nom pour la confirmation. Le reste est neutre : le serveur decide.
CompteAdmin compteASupprimer({
  required String profilId,
  required String identifiant,
  required String prenom,
  required String nom,
  required AppRole role,
}) => CompteAdmin(
  profilId: profilId,
  identifiant: identifiant,
  prenom: prenom,
  nom: nom,
  role: role,
  etat: AccountStatus.active,
  inscritLe: DateTime.now(),
  accesJusquAu: null,
  foyerId: null,
  piece: EtatPiece.aucune,
  contrats: 0,
  aEnseignant: false,
  enfantsDuFoyer: 0,
);

/// L'entree destructive du menu d'une ligne.
EntreeAction entreeSupprimerCompte(VoidCallback onChoix) => EntreeAction(
  libelle: t.admin.comptes.retrait.actionLigne,
  destructif: true,
  onChoix: onChoix,
);

/// Demande, confirme, supprime ; rend le bilan a montrer, ou `null` si la
/// personne renonce.
Future<BilanSuppression?> supprimerUnCompte(
  BuildContext context,
  WidgetRef ref,
  CompteAdmin compte, {
  VoidCallback? onDebut,
}) => supprimerComptes(context, ref, <CompteAdmin>[compte], onDebut: onDebut);
