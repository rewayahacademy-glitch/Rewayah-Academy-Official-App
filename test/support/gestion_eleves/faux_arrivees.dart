import 'dart:async';

import 'package:rewayah_academy/core/admission/port_admissions_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_arrivees.dart';

/// Une ligne de test (aucun nom reel).
LigneArrivee ligneArriveeDeTest({
  String id = 'd1',
  String reference = 'CAND-00001',
  String nom = 'Famille Exemple',
  String vue = 'a_decider',
  String etape = 'recue',
  String issue = 'en_cours',
  int version = 1,
  PopulationAdmission type = PopulationAdmission.famille,
  List<ApprenantArrivee>? apprenants,
  String? courriel = 'famille@example.org',
  DateTime? recueLe,
}) => LigneArrivee(
  id: id,
  reference: reference,
  type: type,
  nom: nom,
  courriel: courriel,
  recueLe: recueLe ?? DateTime(2026, 11, 20, 10),
  etape: etape,
  issue: issue,
  vue: vue,
  version: version,
  apprenants:
      apprenants ??
      <ApprenantArrivee>[
        ApprenantArrivee(
          id: '$id-a1',
          detail: const ApprenantAdmission(
            prenom: 'Yasmine',
            titulaire: false,
            age: 9,
            genre: 'female',
            niveau: 'debutant',
            moments: <String>['soir'],
            langue: 'fr',
          ),
          photo: true,
        ),
      ],
);

/// Un faux des arrivees : des lignes en memoire, un etat de chargement
/// retenable, une erreur de lecture.
class FauxArrivees implements PortArrivees {
  /// Cree le faux.
  FauxArrivees(this.lignes);

  /// Les lignes servies, quelle que soit la vue.
  final List<LigneArrivee> lignes;

  /// Tant qu'il n'est pas complete, la lecture ne rend rien (etat chargement).
  Completer<void>? retenue;

  /// Une erreur a lever a la lecture.
  Exception? erreurLecture;

  /// Les lectures recues : (vue, recherche, curseur).
  final List<({VueArrivees vue, String? recherche, String? curseur})> lectures =
      <({VueArrivees vue, String? recherche, String? curseur})>[];

  @override
  Future<PageCurseur<LigneArrivee>> lister(
    VueArrivees vue, {
    String? recherche,
    FiltreArrivees filtre = const FiltreArrivees(),
    String? curseur,
    int taille = 50,
  }) async {
    lectures.add((vue: vue, recherche: recherche, curseur: curseur));
    if (retenue != null) await retenue!.future;
    if (erreurLecture != null) throw erreurLecture!;
    final String q = (recherche ?? '').toLowerCase();
    final List<LigneArrivee> filtrees = <LigneArrivee>[
      for (final LigneArrivee l in lignes)
        if ((vue == VueArrivees.toutes || l.vue == vue.code) &&
            (q.isEmpty ||
                l.nom.toLowerCase().contains(q) ||
                l.reference.toLowerCase().contains(q)) &&
            (filtre.type == null || l.type == filtre.type))
          l,
    ];
    final int debut = curseur == null ? 0 : int.parse(curseur);
    final int fin = (debut + taille).clamp(0, filtrees.length);
    return PageCurseur<LigneArrivee>(
      lignes: filtrees.sublist(debut, fin),
      total: filtrees.length,
      suivant: fin < filtrees.length ? '$fin' : null,
      taille: taille,
    );
  }
}

/// Une phase pour les tests.
const PhaseEleve phaseSansClasse = PhaseEleve.accepteSansClasse;
