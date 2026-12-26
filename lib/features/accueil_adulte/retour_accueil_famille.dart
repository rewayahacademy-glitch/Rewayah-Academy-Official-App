// Le tuteur qui suit aussi des cours entre dans son espace d'eleve depuis
// l'Accueil famille ; il doit pouvoir en revenir sans second compte. Ce fichier
// dit quand le retour se montre ; la carte est posee par `AccueilAdultePage`,
// qui ne lit pas la session (ses tests la montent sans) : le routeur lui donne
// le rappel (`routes_accueil_adulte.dart`).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/appairage/service_appairage.dart';
import '../../core/dossier/etat_dossier.dart';
import '../../core/session/atterrissage_adulte.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';

/// Vrai quand le compte a un Accueil famille a retrouver : il tient un foyer et
/// s'est inscrit pour sa famille, ou s'est inscrit « Moi » et a ajoute un
/// enfant depuis (ses messages, ses cours et ses paiements se lisent la-bas,
/// jamais dans l'espace de l'adulte). Un compte « Moi » sans enfant n'a rien a y
/// retrouver. Une lecture en cours, ou un usage inconnu, ne montre rien : jamais
/// un retour qui apparait puis disparait. Un widget lit une capacite, jamais le
/// role.
final Provider<bool> retourAccueilFamilleProvider = Provider<bool>((Ref ref) {
  final SessionState session = ref.watch(sessionProvider);
  final String? profil = session.profileId;
  if (!session.aUnFoyer || profil == null) return false;
  final UsageTitulaire? usage = ref.watch(usageTitulaireProvider(profil)).value;
  if (usage != UsageTitulaire.moi) return usage != null;
  // Les profils du foyer ne se lisent que pour lui. Son propre profil d'eleve
  // porte l'identifiant de son compte.
  final List<EleveDuFoyer>? profils = ref.watch(elevesDuFoyerProvider).value;
  return profils?.any((EleveDuFoyer e) => e.id != profil) ?? false;
});

/// La cle de la carte « Revenir a l'accueil de votre famille ».
const Key retourAccueilFamilleKey = Key('adulte.accueil.retourFamille');
