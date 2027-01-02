// Le faux serveur de `lister_classes` (CL-S2) pour les tests de la page
// Classes. Il imite ce que le serveur fait (vue, recherche, filtres, curseur,
// compteurs, facettes, vue par horaire) : la page, elle, ne calcule rien.
// Donnees de test seulement.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rewayah_academy/core/admin/port_classes_admin.dart'
    show ClasseListee;
import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show GroupeAdmin, groupesProvider;
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart'
    show GenreClasse;
import 'package:rewayah_academy/core/gestion_eleves/modeles_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_classes.dart';

/// Une ligne de classe de test.
LigneClasse ligneClasse(
  String id,
  String libelle, {
  PhaseClasse phase = PhaseClasse.active,
  List<String> signaux = const <String>[],
  String type = 'enfant',
  String genre = 'femmes',
  int effectif = 2,
  int capacite = 5,
  int numero = 1,
  String? langue = 'Français',
  String? enseignant = 'Idrissa Kone',
  String? enseignantId,
  String? enseignantPays,
  List<CreneauLigneClasse> creneaux = const <CreneauLigneClasse>[
    CreneauLigneClasse(jour: 3, heure: 18, duree: 60),
  ],
  String fuseau = 'Europe/Paris',
  Map<String, int?> mesures = const <String, int?>{},
  String? motifFin,
  DateTime? prochain,
  List<EleveLigneClasse> eleves = const <EleveLigneClasse>[],
}) => LigneClasse(
  id: id,
  libelle: libelle,
  numero: numero,
  phase: phase,
  signaux: signaux,
  aSurveiller: signaux.any((String s) => s != 'pleine' && s != 'places_libres'),
  type: type,
  genre: genre,
  mixte: genre == 'mixte',
  langue: langue == null
      ? null
      : LangueClasse(code: langue.toLowerCase(), nom: langue),
  effectif: effectif,
  capacite: capacite,
  fuseau: fuseau,
  creneaux: creneaux,
  enseignant: enseignant == null
      ? null
      : EnseignantLigneClasse(
          id: enseignantId ?? 't-$id',
          prenom: enseignant.split(' ').first,
          nom: enseignant.split(' ').last,
          pays: enseignantPays,
        ),
  mesures: mesures,
  motifFin: motifFin,
  eleves: eleves,
  prochainCours: prochain == null
      ? null
      : (
          id: 's-$id',
          debut: prochain,
          fin: prochain.add(const Duration(hours: 1)),
        ),
);

/// Une classe a partir d'un groupe de l'ancienne liste (les tests de gestes
/// montent la meme classe dans la nouvelle page).
LigneClasse ligneDeGroupe(GroupeAdmin g, {int numero = 1}) => ligneClasse(
  g.id,
  g.libelle,
  phase: !g.actif
      ? PhaseClasse.fermee
      : g.teacherId.isEmpty
      ? PhaseClasse.sansEnseignant
      : PhaseClasse.active,
  type: g.type.valeurSql,
  effectif: g.nombreMembres,
  capacite: g.seuilMax,
  numero: numero,
  enseignant: g.teacherId.isEmpty
      ? null
      : '${g.teacherPrenom ?? ''} ${g.teacherNom ?? ''}'.trim(),
  enseignantId: g.teacherId,
  creneaux: <CreneauLigneClasse>[
    CreneauLigneClasse(jour: g.creneau.jour, heure: g.creneau.heure, duree: 60),
  ],
  fuseau: g.creneau.fuseau,
);

/// Le port des classes de test.
class FauxClasses implements PortClasses {
  /// Cree le faux avec des [lignes], ou une [source] relue a chaque appel.
  FauxClasses({List<LigneClasse> lignes = const <LigneClasse>[], this.source})
    : lignes = <LigneClasse>[...lignes];

  /// Les classes du faux serveur.
  final List<LigneClasse> lignes;

  /// Ce que le faux relit a chaque appel, quand il en est une.
  final Future<List<LigneClasse>> Function()? source;

  /// Une erreur a lever a chaque appel (nulle : aucune).
  Object? erreur;

  /// Un appel qui attend ce `Completer` avant de repondre (etat chargement).
  Completer<void>? attente;

  /// Les requetes recues, dans l'ordre.
  final List<
    ({
      VueClasses vue,
      String? recherche,
      FiltreListeClasses filtre,
      TriClasses tri,
      String? curseur,
      int taille,
    })
  >
  appels =
      <
        ({
          VueClasses vue,
          String? recherche,
          FiltreListeClasses filtre,
          TriClasses tri,
          String? curseur,
          int taille,
        })
      >[];

  Future<List<LigneClasse>> _toutes() async =>
      source != null ? await source!() : lignes;

  bool _vueOk(LigneClasse c, VueClasses v) {
    final bool ouverte = !c.fermee;
    return switch (v) {
      VueClasses.ouvertes => ouverte,
      VueClasses.aSurveiller => ouverte && c.aSurveiller,
      VueClasses.sansEnseignant =>
        ouverte && c.phase == PhaseClasse.sansEnseignant,
      VueClasses.placesLibres => ouverte && c.effectif < c.capacite,
      VueClasses.sousMinimum => ouverte && c.signaux.contains('sous_minimum'),
      VueClasses.fermees => c.fermee,
      VueClasses.toutes || VueClasses.parHoraire => true,
    };
  }

  bool _filtreOk(LigneClasse c, String? recherche, FiltreListeClasses f) {
    if (recherche != null) {
      final String q = recherche.toLowerCase();
      final String chaine = '${c.libelle} ${c.enseignant?.complet ?? ''}'
          .toLowerCase();
      if (!chaine.contains(q)) return false;
    }
    if (f.type != null && c.type != f.type) return false;
    if (f.genre != null && c.genre != f.genre) return false;
    if (f.langue != null && c.langue?.code != f.langue) return false;
    if (f.jour != null &&
        !c.creneaux.any((CreneauLigneClasse k) => k.jour == f.jour)) {
      return false;
    }
    if (f.heure != null &&
        !c.creneaux.any((CreneauLigneClasse k) => k.heure == f.heure)) {
      return false;
    }
    if (f.fuseau != null && c.fuseau != f.fuseau) return false;
    if (f.enseignant != null && c.enseignant?.id != f.enseignant) return false;
    if (f.remplissage == 'pleine' && c.effectif < c.capacite) return false;
    if (f.remplissage == 'avec_places' && c.effectif >= c.capacite) {
      return false;
    }
    return true;
  }

  Future<void> _attendre() async {
    final Completer<void>? a = attente;
    if (a != null) await a.future;
    final Object? e = erreur;
    if (e != null) {
      // ignore: only_throw_errors
      throw e;
    }
  }

  @override
  Future<PageListeClasses> lister(
    VueClasses vue, {
    String? recherche,
    FiltreListeClasses filtre = const FiltreListeClasses(),
    TriClasses tri = TriClasses.nom,
    String? curseur,
    int taille = 50,
  }) async {
    appels.add((
      vue: vue,
      recherche: recherche,
      filtre: filtre,
      tri: tri,
      curseur: curseur,
      taille: taille,
    ));
    await _attendre();
    final List<LigneClasse> toutes = await _toutes();
    final List<LigneClasse> apres = <LigneClasse>[
      for (final LigneClasse c in toutes)
        if (_filtreOk(c, recherche, filtre)) c,
    ];
    final List<LigneClasse> vues = <LigneClasse>[
      for (final LigneClasse c in apres)
        if (_vueOk(c, vue)) c,
    ];
    final int debut = curseur == null ? 0 : int.parse(curseur);
    final int fin = (debut + taille).clamp(0, vues.length);
    int n(VueClasses v) => apres.where((LigneClasse c) => _vueOk(c, v)).length;
    return PageListeClasses(
      lignes: vues.sublist(debut.clamp(0, vues.length), fin),
      total: vues.length,
      suivant: fin < vues.length ? '$fin' : null,
      taille: taille,
      compteurs: CompteursVuesClasses(
        ouvertes: n(VueClasses.ouvertes),
        sansEnseignant: n(VueClasses.sansEnseignant),
        placesLibres: n(VueClasses.placesLibres),
        sousMinimum: n(VueClasses.sousMinimum),
        aSurveiller: n(VueClasses.aSurveiller),
        fermees: n(VueClasses.fermees),
        toutes: n(VueClasses.toutes),
      ),
      facettes: FacettesClasses(
        jours: <int>{
          for (final LigneClasse c in toutes)
            for (final CreneauLigneClasse k in c.creneaux) k.jour,
        }.toList()..sort(),
        heures: <int>{
          for (final LigneClasse c in toutes)
            for (final CreneauLigneClasse k in c.creneaux) k.heure,
        }.toList()..sort(),
        fuseaux: <String>{for (final LigneClasse c in toutes) c.fuseau}
            .toList(),
        genres: <String>{for (final LigneClasse c in toutes) c.genre}.toList(),
        langues: <FacetteLangue>[
          for (final LangueClasse l in <String, LangueClasse>{
            for (final LigneClasse c in toutes)
              if (c.langue != null) c.langue!.code: c.langue!,
          }.values)
            (code: l.code, nom: l.nom),
        ],
        enseignants: <FacetteEnseignant>[
          for (final EnseignantLigneClasse e in <String, EnseignantLigneClasse>{
            for (final LigneClasse c in toutes)
              if (c.enseignant != null) c.enseignant!.id: c.enseignant!,
          }.values)
            (id: e.id, libelle: e.complet),
        ],
      ),
    );
  }

  @override
  Future<PageHoraires> listerParHoraire({
    FiltreListeClasses filtre = const FiltreListeClasses(),
    String? curseur,
    int taille = 50,
  }) async {
    appels.add((
      vue: VueClasses.parHoraire,
      recherche: null,
      filtre: filtre,
      tri: TriClasses.nom,
      curseur: curseur,
      taille: taille,
    ));
    await _attendre();
    final List<LigneClasse> ouvertes = <LigneClasse>[
      for (final LigneClasse c in await _toutes())
        if (!c.fermee && (filtre.type == null || c.type == filtre.type)) c,
    ];
    final Map<String, List<LigneClasse>> groupes =
        <String, List<LigneClasse>>{};
    for (final LigneClasse c in ouvertes) {
      for (final CreneauLigneClasse k in c.creneaux) {
        if (filtre.jour != null && k.jour != filtre.jour) continue;
        if (filtre.heure != null && k.heure != filtre.heure) continue;
        groupes
            .putIfAbsent(
              '${c.type}|${k.jour}|${k.heure}|${c.fuseau}',
              () => <LigneClasse>[],
            )
            .add(c);
      }
    }
    final List<LigneHoraire> lignes = <LigneHoraire>[
      for (final MapEntry<String, List<LigneClasse>> e in groupes.entries)
        LigneHoraire(
          id: e.key,
          jour: int.parse(e.key.split('|')[1]),
          heure: int.parse(e.key.split('|')[2]),
          fuseau: e.value.first.fuseau,
          type: e.value.first.type,
          classes: e.value.length,
          effectif: e.value.fold<int>(
            0,
            (int n, LigneClasse c) => n + c.effectif,
          ),
          capacite: e.value.fold<int>(
            0,
            (int n, LigneClasse c) => n + c.capacite,
          ),
          classesSousMinimum: e.value
              .where((LigneClasse c) => c.signaux.contains('sous_minimum'))
              .length,
          classesSansEnseignant: e.value
              .where((LigneClasse c) => c.phase == PhaseClasse.sansEnseignant)
              .length,
          demandesEnAttente: 1,
          penurie: e.value.any(
            (LigneClasse c) => c.phase == PhaseClasse.sansEnseignant,
          ),
          parGenre: const <GenreHoraire>[
            (genre: 'femmes', libres: 1, manquants: 0),
          ],
        ),
    ];
    return PageHoraires(
      lignes: lignes,
      total: lignes.length,
      suivant: null,
      resume: ResumeHoraires(classes: ouvertes.length),
    );
  }
}

/// Le port des classes qui relit `groupesProvider` (les tests de gestes de
/// l'ancienne liste montent la meme classe dans la page Classes) : le faux
/// serveur de `lister_classes` tient la liste que le faux service des groupes
/// rend.
Override portClassesDepuisGroupes() => portClassesProvider.overrideWith(
  (Ref ref) => FauxClasses(
    source: () async => <LigneClasse>[
      for (final GroupeAdmin g in await ref.read(groupesProvider.future))
        ligneDeGroupe(g),
    ],
  ),
);

/// Une classe de l'ancienne liste (les volumes de demonstration), rendue comme
/// le serveur de `lister_classes` la rendrait.
LigneClasse ligneDeClasseListee(ClasseListee c) {
  final GroupeAdmin g = c.groupe;
  final bool ouverte = g.actif;
  return LigneClasse(
    id: g.id,
    libelle: g.libelle,
    numero: c.numeroDansFamille,
    phase: !ouverte
        ? PhaseClasse.fermee
        : c.sansEnseignant
        ? PhaseClasse.sansEnseignant
        : PhaseClasse.active,
    signaux: <String>[
      if (ouverte && c.sansEnseignant) 'sans_enseignant',
      if (ouverte && g.nombreMembres >= g.seuilMax) 'pleine',
    ],
    aSurveiller: ouverte && c.sansEnseignant,
    type: g.type.valeurSql,
    genre: switch (c.genre) {
      GenreClasse.hommes => 'hommes',
      GenreClasse.femmes => 'femmes',
      GenreClasse.mixte => 'mixte',
      _ => 'indetermine',
    },
    mixte: c.genre == GenreClasse.mixte,
    effectif: g.nombreMembres,
    capacite: g.seuilMax,
    fuseau: g.creneau.fuseau,
    creneaux: <CreneauLigneClasse>[
      CreneauLigneClasse(
        jour: g.creneau.jour,
        heure: g.creneau.heure,
        duree: 60,
      ),
    ],
    enseignant: c.sansEnseignant
        ? null
        : EnseignantLigneClasse(
            id: g.teacherId,
            prenom: g.teacherPrenom,
            nom: g.teacherNom,
          ),
  );
}
