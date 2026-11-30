// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS (CONTRAT-V1 §3.2,
// `compteurs_gestion_eleves`) : les nombres de la barre laterale, en un appel.
// Un compteur `null` n'est pas servi : la barre n'affiche rien pour lui.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../communications/visibilite_onglet.dart';
import 'compteurs_supabase.dart';
import 'page_curseur.dart';
import 'port_noms.dart';

/// Les compteurs de la gestion des eleves.
class CompteursGestion {
  /// Cree les compteurs.
  const CompteursGestion({
    this.aDecider,
    this.aCompleter,
    this.interrompues,
    this.sansClasse,
    this.enPause,
    this.suspendus,
    this.aSuivre,
    this.classesAOuvrir,
    this.seancesReportees,
    this.remplacementsNonPourvus,
    this.classesASurveiller,
    this.creneauxBrouillon,
    this.mesDossiers,
  });

  /// Lit la reponse du serveur.
  factory CompteursGestion.depuisJson(Object? json) {
    if (json is! Map) return const CompteursGestion();
    int? n(Object? bloc, String cle) =>
        bloc is Map ? (bloc[cle] as num?)?.toInt() : null;
    return CompteursGestion(
      aDecider: n(json['inscriptions'], 'aDecider'),
      aCompleter: n(json['inscriptions'], 'aCompleter'),
      interrompues: n(json['inscriptions'], 'interrompues'),
      sansClasse: n(json['eleves'], 'sansClasse'),
      enPause: n(json['eleves'], 'enPause'),
      suspendus: n(json['eleves'], 'suspendus'),
      aSuivre: n(json['eleves'], 'aSuivre'),
      classesAOuvrir: n(json['classes'], 'aOuvrir'),
      seancesReportees: n(json['classes'], 'seancesReportees'),
      remplacementsNonPourvus: n(json['classes'], 'remplacementsNonPourvus'),
      classesASurveiller: n(json['classes'], 'aSurveiller'),
      creneauxBrouillon: n(json['classes'], 'creneauxBrouillon'),
      mesDossiers: (json['mesDossiers'] as num?)?.toInt(),
    );
  }

  /// Demandes a decider.
  final int? aDecider;

  /// Demandes a completer.
  final int? aCompleter;

  /// Inscriptions interrompues.
  final int? interrompues;

  /// Eleves sans classe.
  final int? sansClasse;

  /// Eleves en pause.
  final int? enPause;

  /// Eleves suspendus.
  final int? suspendus;

  /// Eleves a suivre.
  final int? aSuivre;

  /// Classes a ouvrir.
  final int? classesAOuvrir;

  /// Seances reportees.
  final int? seancesReportees;

  /// Remplacements non pourvus (CL-S2).
  final int? remplacementsNonPourvus;

  /// Classes a surveiller : au moins un signal (CL-S2).
  final int? classesASurveiller;

  /// Creneaux vitrine en brouillon (CL-S2).
  final int? creneauxBrouillon;

  /// Les dossiers de la personne.
  final int? mesDossiers;

  /// Le compteur d'un sous-lien de la barre (adresse -> nombre), ou `null`.
  int? pourSousLien(String cle) => switch (cle) {
    'inscriptions.aDecider' => aDecider,
    'inscriptions.aCompleter' => aCompleter,
    'inscriptions.interrompues' => interrompues,
    'eleves.sansClasse' => sansClasse,
    'eleves.enPause' => enPause,
    'eleves.suspendus' => suspendus,
    'eleves.aSuivre' => aSuivre,
    'classes.aOuvrir' => classesAOuvrir,
    'classes.seancesReportees' => seancesReportees,
    'classes.aSurveiller' => classesASurveiller,
    // La barre : Seances = a reprogrammer + remplacements non pourvus ; un
    // total nul des deux cotes ne dit rien.
    'classes.seances' =>
      seancesReportees == null && remplacementsNonPourvus == null
          ? null
          : (seancesReportees ?? 0) + (remplacementsNonPourvus ?? 0),
    'classes.creneauxBrouillon' => creneauxBrouillon,
    _ => null,
  };
}

/// La lecture des compteurs.
abstract interface class PortCompteurs {
  /// Lit tous les compteurs, en un appel.
  Future<CompteursGestion> lire();
}

/// Le port employe par l'application.
final Provider<PortCompteurs> portCompteursProvider = Provider<PortCompteurs>(
  (Ref ref) => CompteursSupabase(Supabase.instance.client),
);

/// Les compteurs, relus toutes les 60 secondes tant que la barre est visible,
/// et apres chaque geste (`ref.invalidate`).
///
/// PERF-C (29/11/2026) : la relecture de la minute n'a lieu que si
/// l'application est vue ([relireApresSiVue]) ; onglet cache, elle attend son
/// retour (en production, le 29/11 : 638 lectures en 20 h pour un seul
/// compte).
final FutureProvider<CompteursGestion> compteursGestionProvider =
    FutureProvider<CompteursGestion>((Ref ref) async {
      final CompteursGestion lus = await ref
          .watch(portCompteursProvider)
          .lire();
      // Le minuteur ne part qu'apres une lecture reussie : une lecture en echec
      // ne relance rien en boucle.
      relireApresSiVue(ref, const Duration(seconds: 60));
      return lus;
    });

/// V1-NOMS-DOUBLES (29/11/2026) : le nombre de personnes dont le nom est a
/// verifier, pour la pastille de la barre ; `null` quand la personne n'a pas la
/// capacite `eleves.voir` ou que la lecture echoue (la barre n'affiche alors
/// rien). Une seule ligne demandee : seul le total sert.
final FutureProvider<int?> nombreNomsAVerifierProvider = FutureProvider<int?>((
  Ref ref,
) async {
  try {
    final PageCurseur<LigneNomAVerifier> page = await ref
        .watch(portNomsAVerifierProvider)
        .lister(taille: 1);
    return page.total;
  } on Object {
    return null;
  }
});
