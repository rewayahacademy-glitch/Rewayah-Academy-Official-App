// H7 (17/12/2026, directeur : « les pages se chargent tres difficilement
// [...] surtout la page d'accueil ») : le premier contenu d'un ecran passe
// avant les compteurs de la barre.
//
// A l'ouverture du tableau de bord, la coquille et la page lancaient ensemble
// une trentaine de lectures (releve de production du 17/12 : 39 appels dans la
// premiere minute) ; les chiffres de la page attendaient derriere les
// compteurs de la barre, la cloche et les messages. Un ecran qui veut montrer
// son premier contenu d'abord le demande ([PremierContenu.demander]) pendant
// sa construction ; les lectures secondaires ([attendrePremierContenu])
// attendent qu'il le libere, une fois son premier contenu affiche (ou en
// echec), ou qu'il quitte l'ecran. Personne ne le demande : rien n'attend.
//
// Ce n'est pas un etat Riverpod : le demander pendant une construction ne
// reconstruit rien, et une lecture secondaire le lit sans s'y abonner.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Le passage du premier contenu d'un ecran avant les lectures secondaires.
class PremierContenu {
  Completer<void>? _attente;

  /// Vrai tant qu'un ecran attend son premier contenu.
  bool get prioritaire => _attente != null;

  /// Un ecran demande le passage : les lectures secondaires qui commencent
  /// attendent [liberer].
  void demander() => _attente ??= Completer<void>();

  /// Le premier contenu est affiche (ou en echec), ou l'ecran est parti :
  /// les lectures secondaires partent.
  void liberer() {
    final Completer<void>? attente = _attente;
    _attente = null;
    if (attente != null && !attente.isCompleted) attente.complete();
  }

  /// Termine quand plus aucun ecran n'attend son premier contenu.
  Future<void> get libre => _attente?.future ?? Future<void>.value();
}

/// Le passage du premier contenu, partage par l'application.
final Provider<PremierContenu> premierContenuProvider =
    Provider<PremierContenu>((Ref ref) {
      final PremierContenu passage = PremierContenu();
      ref.onDispose(passage.liberer);
      return passage;
    });

/// A attendre au debut d'une lecture secondaire (compteur de la barre,
/// cloche, messages non lus) : rend la main tout de suite si aucun ecran
/// n'attend son premier contenu.
///
/// La premiere attente laisse finir la construction en cours : l'ecran ouvert
/// dans la meme image que la coquille demande le passage pendant cette
/// construction, apres que la coquille a cree ses compteurs.
///
/// Une lecture relancee ou abandonnee pendant l'attente (`ref.mounted` faux)
/// ne part pas : [LectureRemplacee] est levee, et Riverpod ignore le resultat
/// d'une lecture remplacee. Seule la lecture courante appelle le serveur.
Future<void> attendrePremierContenu(Ref ref) async {
  await Future<void>.microtask(() {});
  if (ref.mounted) await ref.read(premierContenuProvider).libre;
  if (!ref.mounted) throw const LectureRemplacee();
}

/// Une lecture secondaire remplacee pendant qu'elle attendait le premier
/// contenu : elle n'appelle pas le serveur ([attendrePremierContenu]).
class LectureRemplacee implements Exception {
  /// Cree l'abandon.
  const LectureRemplacee();
}
