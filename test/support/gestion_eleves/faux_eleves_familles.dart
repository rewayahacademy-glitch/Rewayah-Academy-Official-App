// Faux des ports Eleves, Familles et Corrections de comptes (V1-E-ELEVES-
// FAMILLES). Donnees en memoire ; `retenue` fige le chargement ;
// `erreurLecture` et `erreurGeste` simulent les pannes ; `gestes` garde ce
// que l'ecran a envoye.

import 'dart:async';

import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_contact_famille.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_corrections_comptes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';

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

  /// Les filtres recus, dans l'ordre des appels.
  final List<FiltreEleves> filtres = <FiltreEleves>[];

  bool _dans(VueEleves v, LigneEleve e) => switch (v) {
    VueEleves.tous => e.phase != PhaseEleve.parti,
    VueEleves.sansClasse => e.phase == PhaseEleve.accepteSansClasse,
    VueEleves.aPlacer =>
      e.phase == PhaseEleve.accepteSansClasse && e.demandeLe == null,
    VueEleves.demandes =>
      e.phase == PhaseEleve.accepteSansClasse && e.demandeLe != null,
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
    filtres.add(filtre);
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
        .where(
          (e) => switch (filtre.responsable) {
            null => true,
            FiltreEleves.aucunResponsable => e.responsableId == null,
            final String r => e.responsableId == r,
          },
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

  /// Les vues enregistrees, en memoire.
  final List<VueEnregistree> vues = <VueEnregistree>[];

  int _nVues = 0;

  @override
  Future<List<VueEnregistree>> mesVues() async => List<VueEnregistree>.of(vues);

  @override
  Future<ReponseGeste> enregistrerVue(
    String nom,
    Map<String, Object?> requete,
  ) async {
    final String n = nom.trim();
    if (n.isEmpty || n.length > 60) {
      throw const GesteRefuse('nom_invalide');
    }
    final Map<String, Object?> r = Map<String, Object?>.of(requete)
      ..remove('q')
      ..remove('recherche');
    final int i = vues.indexWhere((v) => v.nom == n);
    if (i >= 0) {
      vues[i] = VueEnregistree(id: vues[i].id, nom: n, requete: r);
      return ReponseGeste(
        ok: true,
        code: 'remplacee',
        donnees: <String, Object?>{'id': vues[i].id},
      );
    }
    if (vues.length >= 20) throw const GesteRefuse('trop_de_vues');
    final String id = 'vue-${++_nVues}';
    vues.add(VueEnregistree(id: id, nom: n, requete: r));
    return ReponseGeste(
      ok: true,
      code: 'enregistree',
      donnees: <String, Object?>{'id': id},
    );
  }

  /// Le serveur n'a pas encore repondu au retrait d'une vue.
  Completer<void>? retraitEnAttente;

  /// Nombre d'appels a `retirerVue`.
  int retraits = 0;

  @override
  Future<ReponseGeste> retirerVue(String id) async {
    retraits++;
    await retraitEnAttente?.future;
    final int avant = vues.length;
    vues.removeWhere((v) => v.id == id);
    if (vues.length == avant) throw const GesteRefuse('introuvable');
    return const ReponseGeste(ok: true, code: 'retiree');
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

  /// Le signal demande a chaque lecture (nul : aucun).
  final List<SignalEleve?> signauxDemandes = <SignalEleve?>[];

  @override
  Future<PageCurseur<LigneFamille>> lister(
    VueFamilles vue, {
    String? recherche,
    bool mesDossiers = false,
    SignalEleve? signal,
    String? curseur,
    int taille = 50,
  }) async {
    signauxDemandes.add(signal);
    await retenue?.future;
    if (erreurLecture != null) {
      Error.throwWithStackTrace(erreurLecture!, StackTrace.current);
    }
    final String q = (recherche ?? '').toLowerCase();
    final List<LigneFamille> l = familles
        .where((f) => q.length < 2 || f.nom.toLowerCase().contains(q))
        .where((f) => signal == null || f.signaux.contains(signal))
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

/// Faux de l'e-mail a une famille.
class FauxContactFamille implements PortContactFamille {
  /// Cree le faux.
  FauxContactFamille({this.codeRefus, this.erreur, this.retenue});

  /// Si non nul, l'envoi est refuse avec ce code.
  final String? codeRefus;

  /// Si non nulle, l'envoi echoue avec elle (reponse non confirmee).
  final Object? erreur;

  /// Fige l'envoi.
  final Completer<void>? retenue;

  /// Ce qui se passe avant de repondre, par foyer (attendre, refuser).
  Future<void> Function(String foyer)? avant;

  /// Les envois recus : foyer, sujet, message, cle.
  final List<({String foyer, String sujet, String message, String cle})>
  envois = <({String foyer, String sujet, String message, String cle})>[];

  @override
  Future<ReponseGeste> ecrire(
    String foyer, {
    required String sujet,
    required String message,
    required String cle,
  }) async {
    envois.add((foyer: foyer, sujet: sujet, message: message, cle: cle));
    await retenue?.future;
    await avant?.call(foyer);
    if (erreur != null) {
      Error.throwWithStackTrace(erreur!, StackTrace.current);
    }
    if (codeRefus != null) {
      throw GesteRefuse(codeRefus!);
    }
    return const ReponseGeste(ok: true, code: 'fait');
  }
}

/// Un geste recu par le faux des corrections.
typedef GesteRecu = ({String nom, Map<String, Object?> params});

/// Faux des corrections de comptes.
class FauxCorrectionsComptes implements PortCorrectionsComptes {
  /// Cree le faux.
  FauxCorrectionsComptes({
    this.apercuRendu = const ApercuCorrection(effets: <String, Object?>{}),
    this.erreurGeste,
    this.codeRefus,
  });

  /// L'apercu rendu.
  final ApercuCorrection apercuRendu;

  /// Exception levee par tout geste (ex. `CapaciteManquante`).
  final Object? erreurGeste;

  /// Si non nul, tout geste est refuse avec ce code.
  final String? codeRefus;

  /// Les gestes recus, dans l'ordre.
  final List<GesteRecu> gestes = <GesteRecu>[];

  /// Les apercus demandes : geste, profil, parametres.
  final List<({String geste, String profil, Map<String, Object?> params})>
  apercus = <({String geste, String profil, Map<String, Object?> params})>[];

  Future<ReponseGeste> _g(String nom, Map<String, Object?> p) async {
    gestes.add((nom: nom, params: p));
    if (erreurGeste != null) {
      Error.throwWithStackTrace(erreurGeste!, StackTrace.current);
    }
    if (codeRefus != null) throw GesteRefuse(codeRefus!);
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ApercuCorrection> apercu(
    GesteCorrection geste,
    String profil,
    Map<String, Object?> parametres,
  ) async {
    apercus.add((geste: geste.nomSql, profil: profil, params: parametres));
    return apercuRendu;
  }

  @override
  Future<ReponseGeste> changerEleveEnTuteur(
    String profil, {
    required String motif,
    required String cle,
  }) => _g('changer_eleve_en_tuteur', <String, Object?>{
    'profil': profil,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> retirerProfilEleve(
    String profil, {
    required String motif,
    required String cle,
  }) => _g('retirer_profil_eleve', <String, Object?>{
    'profil': profil,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> retablirProfilEleve(
    String profil, {
    required String motif,
    required String cle,
  }) => _g('retablir_profil_eleve', <String, Object?>{
    'profil': profil,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> corrigerIdentite(
    String profil, {
    String? prenom,
    String? nom,
    String? genre,
    int? anneeNaissance,
    required String motif,
    required String cle,
  }) => _g('corriger_identite', <String, Object?>{
    'profil': profil,
    'prenom': prenom,
    'nom': nom,
    'genre': genre,
    'anneeNaissance': anneeNaissance,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> ajouterEnfant(
    String foyer, {
    required String prenom,
    String? nom,
    required String genre,
    required int anneeNaissance,
    String? niveau,
    required String motif,
    required String cle,
  }) => _g('ajouter_enfant_famille', <String, Object?>{
    'foyer': foyer,
    'prenom': prenom,
    'nom': nom,
    'genre': genre,
    'anneeNaissance': anneeNaissance,
    'niveau': niveau,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> rattacherEnfant(
    String eleve,
    String foyer, {
    required String motif,
    required String cle,
  }) => _g('rattacher_enfant_famille', <String, Object?>{
    'eleve': eleve,
    'foyer': foyer,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> changerType(
    String eleve,
    TypeEleve type, {
    int? anneeNaissance,
    required String preuve,
    required String motif,
    required String cle,
  }) => _g('changer_type_eleve', <String, Object?>{
    'eleve': eleve,
    'type': type.valeurSql,
    'anneeNaissance': anneeNaissance,
    'preuve': preuve,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> ajouterProfilEleveAdulte(
    String profil, {
    required String langueCours,
    String? niveau,
    required String motif,
    required String cle,
  }) => _g('ajouter_profil_eleve_adulte', <String, Object?>{
    'profil': profil,
    'langueCours': langueCours,
    'niveau': niveau,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> retirerProfilDouble(
    String double,
    String garde, {
    required String motif,
    required String cle,
  }) => _g('retirer_profil_double', <String, Object?>{
    'double': double,
    'garde': garde,
    'motif': motif,
    'cle': cle,
  });

  @override
  Future<ReponseGeste> retablirProfilDouble(
    String double, {
    required String motif,
    required String cle,
  }) => _g('retablir_profil_double', <String, Object?>{
    'double': double,
    'motif': motif,
    'cle': cle,
  });
}
