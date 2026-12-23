// Ce que le Compte montre du contrat : une ligne, et un bandeau en tete tant
// qu'une signature est attendue. Un echec de lecture ne dit rien ici : la page
// du contrat, elle, le dit.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/contrats/contrats.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/router/routes.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;
import '../carte_membre/textes_carte.dart' show dateCarte;
import 'texte_contrat.dart';

/// La cle de la ligne « Mon contrat ».
const Key cleLigneContrat = ValueKey<String>('compte-contrat');

/// La cle du bandeau.
const Key cleAttenteContrat = ValueKey<String>('compte-contrat-attente');

/// Le contrat d'une famille porte ses prix : la version des magasins ne le
/// montre pas. Celui d'un enseignant ne vend rien : il reste ouvert.
bool contratFermeEnMagasin(SorteContratComplet? sorte) =>
    VersionMagasin.active && sorte == SorteContratComplet.famille;

EtatContrat? _etat(WidgetRef ref) {
  final AsyncValue<EtatContrat> lu = ref.watch(
    contratProvider(langueDeLecture()),
  );
  final EtatContrat? etat = lu.hasError ? null : lu.value;
  return contratFermeEnMagasin(etat?.sorte) ? null : etat;
}

void _ouvrir(BuildContext context) =>
    unawaited(GoRouter.of(context).push<void>(Routes.compteContrat));

/// La ligne « Mon contrat ». [toujours] : elle reste meme sans contrat complet,
/// pour qui a signe des accords avant (l'enseignant).
LigneRubrique? ligneMonContrat(
  BuildContext context,
  WidgetRef ref, {
  Key cle = cleLigneContrat,
  bool toujours = false,
}) {
  final EtatContrat? etat = _etat(ref);
  if (!toujours && (etat == null || etat.estVide)) return null;
  final l = t.contrats.ligne;
  return LigneRubrique(
    cle: cle,
    icone: AppIcons.document,
    libelle: t.contrats.titre,
    legende: switch (etat) {
      EtatContrat(aLire: final ContratALire c) => echeanceContrat(c),
      EtatContrat(signature: final ContratSigne s) => l.signe(
        date: dateCarte(t, s.signeLe.toLocal()),
      ),
      _ => l.detail,
    },
    onPress: () => _ouvrir(context),
  );
}

/// Le bandeau « Votre contrat vous attend » ; `null` quand rien n'est attendu.
Widget? attenteContrat(BuildContext context, WidgetRef ref) {
  final ContratALire? c = _etat(ref)?.aLire;
  if (c == null) return null;
  final a = t.contrats.attente;
  return BandeauAttention(
    key: cleAttenteContrat,
    ton: TonEtat.accent,
    titre: a.titre,
    message: switch (c.signerAvant) {
      final DateTime d => a.phrase(date: dateCarte(t, d)),
      null => a.phraseSansDate,
    },
    action: LienFleche(
      libelle: a.action,
      alignerEnDebut: true,
      onPress: () => _ouvrir(context),
    ),
  );
}
