// Faux des ports Eleves, Familles et Corrections de comptes (V1-E-ELEVES-
// FAMILLES). Donnees en memoire ; `retenue` fige le chargement ;
// `erreurLecture` et `erreurGeste` simulent les pannes ; `gestes` garde ce
// que l'ecran a envoye.

import 'dart:async';

import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';

/// Faux des eleves.
class FauxEleves implements PortEleves {
  /// Cree le faux.
  FauxEleves({
    this.eleves = const <LigneEleve>[],
    this.dossiers = const <String, DossierEleve>{},
    this.retenue,
    this.erreurLecture,
  });

  /// Les lignes servies (filtrees par vue seulement).
  final List<LigneEleve> eleves;

  /// Dossiers par identifiant.
  final Map<String, DossierEleve> dossiers;

  /// Fige la lecture tant qu'elle n'est pas completee.
  final Completer<void>? retenue;

  /// Erreur levee par toute lecture.
  final Object? erreurLecture;

  /// Les appels recus : vue, recherche.
  final List<(VueEleves, String?)> appels = <(VueEleves, String?)>[];

  bool _dans(VueEleves v, LigneEleve e) => switch (v) {
    VueEleves.tous => e.phase != PhaseEleve.parti,
    VueEleves.sansClasse => e.phase == PhaseEleve.accepteSansClasse,
    VueEleves.enClasse => e.phase == PhaseEleve.enClasse,
    VueEleves.enPause => e.phase == PhaseEleve.enPause,
    VueEleves.suspendus => e.phase == PhaseEleve.suspendu,
    VueEleves.partis => e.phase == PhaseEleve.parti,
  };

  @override
  Future<PageCurseur<LigneEleve>> lister(
    VueEleves vue, {
    String? recherche,
    FiltreEleves filtre = const FiltreEleves(),
    TriEleves tri = TriEleves.nom,
    String? curseur,
    int taille = 50,
  }) async {
    appels.add((vue, recherche));
    await retenue?.future;
    if (erreurLecture != null) {
      Error.throwWithStackTrace(erreurLecture!, StackTrace.current);
    }
    final String q = (recherche ?? '').toLowerCase();
    final List<LigneEleve> l = eleves
        .where((e) => _dans(vue, e))
        .where(
          (e) =>
              q.length < 2 ||
              '${e.prenom} ${e.nom} ${e.matricule}'.toLowerCase().contains(q),
        )
        .toList();
    if (tri == TriEleves.famille) {
      l.sort(
        (a, b) => '${a.famille?.nom}${a.famille?.id}${a.nom}'.compareTo(
          '${b.famille?.nom}${b.famille?.id}${b.nom}',
        ),
      );
    }
    return PageCurseur<LigneEleve>(
      lignes: l,
      total: l.length,
      suivant: null,
      taille: taille,
    );
  }

  @override
  Future<DossierEleve?> dossier(String eleveId) async {
    await retenue?.future;
    if (erreurLecture != null) {
      Error.throwWithStackTrace(erreurLecture!, StackTrace.current);
    }
    return dossiers[eleveId];
  }

  @override
  Future<PageCurseur<LigneJournal>> journal(
    String type,
    String id, {
    String? curseur,
  }) async {
    await retenue?.future;
    if (erreurLecture != null) {
      Error.throwWithStackTrace(erreurLecture!, StackTrace.current);
    }
    final List<LigneJournal> l =
        dossiers[id]?.journal ?? const <LigneJournal>[];
    return PageCurseur<LigneJournal>(
      lignes: l,
      total: l.length,
      suivant: null,
      taille: 50,
    );
  }
}

/// Faux des familles.
class FauxFamilles implements PortFamilles {
  /// Cree le faux.
  FauxFamilles({
    this.familles = const <LigneFamille>[],
    this.arbres = const <String, Famille>{},
    this.retenue,
    this.erreurLecture,
  });

  /// Les lignes servies.
  final List<LigneFamille> familles;

  /// Les arbres par foyer.
  final Map<String, Famille> arbres;

  /// Fige la lecture.
  final Completer<void>? retenue;

  /// Erreur de lecture.
  final Object? erreurLecture;

  @override
  Future<PageCurseur<LigneFamille>> lister(
    VueFamilles vue, {
    String? recherche,
    bool mesDossiers = false,
    String? curseur,
    int taille = 50,
  }) async {
    await retenue?.future;
    if (erreurLecture != null) {
      Error.throwWithStackTrace(erreurLecture!, StackTrace.current);
    }
    final String q = (recherche ?? '').toLowerCase();
    final List<LigneFamille> l = familles
        .where((f) => q.length < 2 || f.nom.toLowerCase().contains(q))
        .toList();
    return PageCurseur<LigneFamille>(
      lignes: l,
      total: l.length,
      suivant: null,
      taille: taille,
    );
  }

  @override
  Future<Famille?> lire(String foyerId) async {
    await retenue?.future;
    if (erreurLecture != null) {
      Error.throwWithStackTrace(erreurLecture!, StackTrace.current);
    }
    return arbres[foyerId];
  }
}
