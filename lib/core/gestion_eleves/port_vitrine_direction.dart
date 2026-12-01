// GESTION-ELEVES, VT-D (VITRINE.md §4 et §6) : ce que la direction lit et fait
// sur la vitrine. La file des classes choisies par les familles, le placement
// en un clic, « ce que la famille voit » et l'interrupteur du placement direct.
// Le serveur decide de tout (la porte du placement, la projection de la
// vitrine) ; l'ecran montre ce qu'il rend et ne classe rien.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../offres/vitrine.dart' as vitrine;
import 'reponse_geste.dart';
import 'vitrine_direction_supabase.dart';

/// Un choix de classe d'une famille, en attente de placement.
@immutable
class ChoixClasse {
  /// Cree le choix.
  const ChoixClasse({
    required this.demandeId,
    required this.eleveId,
    required this.enfant,
    required this.classeId,
    required this.classeLibelle,
    required this.effectif,
    required this.seuilMax,
    this.prenom,
    this.nom,
    this.classeNumero,
    this.jours = const <int>[],
    this.heures = const <int>[],
    this.fuseau,
    this.dejaEnClasse = false,
    this.peutPlacer = false,
  });

  /// Lit une ligne de `choix_classe_vitrine`.
  factory ChoixClasse.depuisJson(Map<String, Object?> j) {
    Map<String, Object?> objet(Object? v) => v is Map
        ? <String, Object?>{
            for (final MapEntry<dynamic, dynamic> e in v.entries)
              e.key.toString(): e.value,
          }
        : const <String, Object?>{};
    List<int> entiers(Object? v) => <int>[
      if (v is List<dynamic>)
        for (final Object? n in v)
          if (n is num) n.toInt(),
    ];
    final Map<String, Object?> eleve = objet(j['eleve']);
    final Map<String, Object?> classe = objet(j['classe']);
    return ChoixClasse(
      demandeId: j['demande_id'] as String? ?? '',
      eleveId: eleve['id'] as String? ?? '',
      prenom: eleve['prenom'] as String?,
      nom: eleve['nom'] as String?,
      enfant: eleve['type_public'] != 'adulte',
      classeId: classe['id'] as String? ?? '',
      classeLibelle: classe['libelle'] as String? ?? '',
      classeNumero: (classe['numero'] as num?)?.toInt(),
      effectif: (classe['effectif'] as num?)?.toInt() ?? 0,
      seuilMax: (classe['seuil_max'] as num?)?.toInt() ?? 0,
      jours: entiers(j['jours']),
      heures: entiers(j['heures_locales']),
      fuseau: j['fuseau'] as String?,
      dejaEnClasse: j['deja_en_classe'] == true,
      peutPlacer: j['peut_placer'] == true,
    );
  }

  /// La demande de la famille.
  final String demandeId;

  /// L'eleve.
  final String eleveId;

  /// Son prenom (nul quand l'identite est masquee).
  final String? prenom;

  /// Son nom.
  final String? nom;

  /// Vrai pour un enfant.
  final bool enfant;

  /// La classe retenue par le choix.
  final String classeId;

  /// Son nom.
  final String classeLibelle;

  /// Son numero parmi les classes paralleles.
  final int? classeNumero;

  /// Le nombre de membres actuels.
  final int effectif;

  /// Le maximum de la classe.
  final int seuilMax;

  /// Les jours ISO du creneau choisi.
  final List<int> jours;

  /// Les heures locales de chaque jour.
  final List<int> heures;

  /// Le fuseau des heures.
  final String? fuseau;

  /// L'eleve est deja dans une classe (placee ailleurs depuis).
  final bool dejaEnClasse;

  /// La personne connectee peut placer (capacite lue par le serveur).
  final bool peutPlacer;

  /// Il reste au moins une place.
  bool get aDeLaPlace => effectif < seuilMax;
}

/// La file des choix de classe.
@immutable
class FileChoixClasse {
  /// Cree la file.
  const FileChoixClasse({
    required this.total,
    required this.lignes,
    required this.fin,
  });

  /// Lit la reponse de `choix_classe_vitrine`.
  factory FileChoixClasse.depuisJson(Object? brut) {
    if (brut is! Map) throw const FormatException('File illisible');
    final Object? lignes = brut['lignes'];
    final Object? page = brut['page'];
    return FileChoixClasse(
      total: (brut['total'] as num?)?.toInt() ?? 0,
      lignes: <ChoixClasse>[
        if (lignes is List<dynamic>)
          for (final Object? l in lignes)
            if (l is Map)
              ChoixClasse.depuisJson(<String, Object?>{
                for (final MapEntry<dynamic, dynamic> e in l.entries)
                  e.key.toString(): e.value,
              }),
      ],
      fin: page is Map ? page['fin'] != false : true,
    );
  }

  /// Le nombre de choix en attente.
  final int total;

  /// Les lignes lues.
  final List<ChoixClasse> lignes;

  /// Il n'y a plus rien apres.
  final bool fin;
}

/// Un creneau d'une carte, chez l'eleve.
@immutable
class CreneauCarte {
  /// Cree le creneau.
  const CreneauCarte({
    required this.jour,
    required this.heure,
    required this.minute,
    required this.duree,
    this.variable = false,
  });

  /// Le jour ISO (1 = lundi).
  final int jour;

  /// L'heure chez l'eleve.
  final int heure;

  /// Les minutes.
  final int minute;

  /// La duree en minutes.
  final int duree;

  /// L'heure change selon la saison.
  final bool variable;
}

/// Une carte de la vitrine, telle que la famille la voit.
@immutable
class CarteVitrine {
  /// Cree la carte.
  const CarteVitrine({
    required this.jeton,
    required this.etat,
    required this.conseillee,
    required this.creneaux,
    this.langue,
    this.cote,
    this.titrePublic,
    this.raisons = const <String>[],
  });

  /// Lit une carte de la projection (liste blanche de cles).
  factory CarteVitrine.depuisJson(Map<String, Object?> j) {
    final Object? enseignant = j['enseignant'];
    final Object? creneaux = j['creneaux'];
    final Object? raisons = j['raisons'];
    return CarteVitrine(
      jeton: j['carte'] as String? ?? '',
      etat: j['etat'] as String? ?? '',
      conseillee: j['conseillee'] == true,
      langue: j['langue'] as String?,
      cote: j['cote'] as String?,
      titrePublic: enseignant is Map
          ? enseignant['titre_public'] as String?
          : null,
      creneaux: <CreneauCarte>[
        if (creneaux is List<dynamic>)
          for (final Object? c in creneaux)
            if (c is Map)
              CreneauCarte(
                jour: (c['jour'] as num?)?.toInt() ?? 0,
                heure: (c['heure'] as num?)?.toInt() ?? 0,
                minute: (c['minute'] as num?)?.toInt() ?? 0,
                duree: (c['duree'] as num?)?.toInt() ?? 0,
                variable: c['varie_selon_saison'] == true,
              ),
      ],
      raisons: <String>[
        if (raisons is List<dynamic>)
          for (final Object? r in raisons)
            if (r is Map && r['code'] is String) r['code']! as String,
      ],
    );
  }

  /// Le jeton opaque de la carte.
  final String jeton;

  /// `place`, `ouvre_bientot`, `en_formation`.
  final String etat;

  /// Le moteur la conseille.
  final bool conseillee;

  /// Les creneaux.
  final List<CreneauCarte> creneaux;

  /// Le code de la langue.
  final String? langue;

  /// `hommes` ou `femmes`.
  final String? cote;

  /// Le titre public de l'enseignant, quand la classe en a un.
  final String? titrePublic;

  /// Les codes des raisons favorables lisibles par la famille.
  final List<String> raisons;
}

/// La vitrine d'un eleve : les cartes de la famille et ce qui manque.
@immutable
class ApercuVitrine {
  /// Cree l'apercu.
  const ApercuVitrine({
    required this.prenom,
    required this.enfant,
    required this.fuseau,
    required this.cartes,
    required this.prerequis,
    required this.suite,
    required this.fin,
    this.curseurSuivant,
  });

  /// Lit la projection (`vitrine_pour_eleve` et `apercu_vitrine_eleve`).
  factory ApercuVitrine.depuisJson(Object? brut) {
    if (brut is! Map) throw const FormatException('Vitrine illisible');
    final Object? sujet = brut['sujet'];
    final Object? cartes = brut['cartes'];
    final Object? suite = brut['suite'];
    final Object? page = brut['page'];
    final Object? prerequis = sujet is Map ? sujet['prerequis'] : null;
    return ApercuVitrine(
      prenom: sujet is Map ? sujet['prenom'] as String? ?? '' : '',
      enfant: sujet is Map && sujet['type_public'] != 'adulte',
      fuseau: sujet is Map ? sujet['fuseau'] as String? ?? '' : '',
      cartes: <CarteVitrine>[
        if (cartes is List<dynamic>)
          for (final Object? c in cartes)
            if (c is Map)
              CarteVitrine.depuisJson(<String, Object?>{
                for (final MapEntry<dynamic, dynamic> e in c.entries)
                  e.key.toString(): e.value,
              }),
      ],
      prerequis: <String>[
        if (prerequis is List<dynamic>)
          for (final Object? p in prerequis)
            if (p is Map && p['code'] is String) p['code']! as String,
      ],
      suite: suite is Map ? suite['code'] as String? ?? '' : '',
      fin: page is Map ? page['fin'] != false : true,
      curseurSuivant: page is Map ? page['curseur_suivant'] as String? : null,
    );
  }

  /// Le prenom de l'eleve.
  final String prenom;

  /// Vrai pour un enfant.
  final bool enfant;

  /// Le fuseau des heures des cartes.
  final String fuseau;

  /// Les cartes, dans l'ordre du serveur.
  final List<CarteVitrine> cartes;

  /// Les prerequis dits a la famille (`PHOTO_ENFANT_MANQUANTE`...).
  final List<String> prerequis;

  /// `AUCUN_CRENEAU_PUBLIE` ou `VOEU_PERSONNALISE_POSSIBLE`.
  final String suite;

  /// Il n'y a plus de carte apres.
  final bool fin;

  /// La page suivante.
  final String? curseurSuivant;
}

/// Les reglages de la vitrine.
@immutable
class ReglagesVitrine {
  /// Cree les reglages.
  const ReglagesVitrine({
    required this.placementDirectFamille,
    required this.placementDirectBranche,
    required this.cartesMax,
  });

  /// Lit `lire_reglages_vitrine`.
  factory ReglagesVitrine.depuisJson(Object? brut) {
    if (brut is! Map) throw const FormatException('Reglages illisibles');
    return ReglagesVitrine(
      placementDirectFamille: brut['placementDirectFamille'] == true,
      placementDirectBranche: brut['placementDirectBranche'] == true,
      cartesMax: (brut['cartesMax'] as num?)?.toInt() ?? 24,
    );
  }

  /// La famille est placee d'un clic, sans la direction.
  final bool placementDirectFamille;

  /// Le serveur sait le faire. Faux tant que le placement direct n'est pas
  /// branche : le reglage ne peut pas etre allume.
  final bool placementDirectBranche;

  /// Le nombre de cartes au plus par page.
  final int cartesMax;
}

/// VT-CARTES-E (directeur, 01/12/2026 : « Les vitrines doivent être visibles
/// sinon on navigue à l'aveugle ») : le profil d'une famille, choisi par la
/// direction pour voir la vitrine comme elle la voit. Rien n'est ecrit.
@immutable
class ProfilVitrine {
  /// Cree un profil.
  const ProfilVitrine({
    required this.cohorte,
    required this.genre,
    required this.langue,
    required this.fuseau,
  });

  /// Le code de la tranche d'age (`enfant_6_9`, `adulte_18_plus`).
  final String cohorte;

  /// `female` ou `male`.
  final String genre;

  /// Le code de la langue du cours.
  final String langue;

  /// Le fuseau de la famille (IANA).
  final String fuseau;

  /// Vrai pour une tranche d'adultes (le prix lu est celui d'un adulte).
  bool get adulte => cohorte.startsWith('adulte');

  /// Le meme profil, un champ change.
  ProfilVitrine copie({
    String? cohorte,
    String? genre,
    String? langue,
    String? fuseau,
  }) => ProfilVitrine(
    cohorte: cohorte ?? this.cohorte,
    genre: genre ?? this.genre,
    langue: langue ?? this.langue,
    fuseau: fuseau ?? this.fuseau,
  );

  @override
  bool operator ==(Object other) =>
      other is ProfilVitrine &&
      other.cohorte == cohorte &&
      other.genre == genre &&
      other.langue == langue &&
      other.fuseau == fuseau;

  @override
  int get hashCode => Object.hash(cohorte, genre, langue, fuseau);
}

/// Une carte de la vitrine vue par la direction : **la meme carte que la
/// famille** (meme lecture, meme liste blanche), et d'ou elle vient.
@immutable
class CarteVitrineDirection {
  /// Cree la carte.
  const CarteVitrineDirection({required this.carte, this.offre, this.groupe});

  /// La carte, lue comme chez la famille.
  final vitrine.CarteVitrine carte;

  /// L'identifiant du creneau publie a la main, ou `null` (classe, cellule).
  final String? offre;

  /// L'identifiant de la classe, ou `null`.
  final String? groupe;
}

/// Une page de la vitrine d'un profil, vue par la direction.
@immutable
class PageVitrineDirection {
  /// Cree une page.
  const PageVitrineDirection({required this.cartes, this.curseurSuivant});

  /// Lit `vitrine_profil_direction` : les cartes de la famille, plus
  /// `offre` et `groupe`.
  factory PageVitrineDirection.depuisJson(Object? brut) {
    if (brut is! Map) throw const FormatException('Vitrine illisible');
    final Object? cartes = brut['cartes'];
    final Object? page = brut['page'];
    return PageVitrineDirection(
      cartes: <CarteVitrineDirection>[
        if (cartes is List<dynamic>)
          for (final Object? c in cartes)
            if (c is Map)
              CarteVitrineDirection(
                carte: vitrine.CarteVitrine.depuisJson(
                  c.cast<String, dynamic>(),
                ),
                offre: c['offre'] as String?,
                groupe: c['groupe'] as String?,
              ),
      ],
      curseurSuivant: page is Map && page['fin'] != true
          ? page['curseur_suivant'] as String?
          : null,
    );
  }

  /// Les cartes, dans l'ordre du serveur.
  final List<CarteVitrineDirection> cartes;

  /// Le curseur de la page suivante ; `null` a la fin.
  final String? curseurSuivant;
}

/// Ce que la direction lit et fait sur la vitrine.
abstract interface class PortVitrineDirection {
  /// La file des classes choisies par les familles, en attente.
  Future<FileChoixClasse> file({int decalage = 0, int taille = 50});

  /// Place l'eleve dans la classe que sa famille a choisie (un clic). Leve
  /// [GesteRefuse] quand la porte du placement refuse, [CapaciteManquante]
  /// sans la capacite.
  Future<ReponseGeste> placer(
    String demande, {
    required String motif,
    required String cle,
  });

  /// La vitrine de [eleve], comme sa famille la voit.
  Future<ApercuVitrine> apercu(String eleve, {String? curseur});

  /// La vitrine telle qu'une famille de [profil] la voit
  /// (`vitrine_profil_direction`), page par page.
  Future<PageVitrineDirection> vitrineProfil(
    ProfilVitrine profil, {
    String? curseur,
  });

  /// Les reglages de la vitrine.
  Future<ReglagesVitrine> reglages();

  /// Regle le placement direct par la famille (super administrateur).
  Future<ReponseGeste> reglerPlacementDirect(
    bool actif, {
    required String motif,
    required String cle,
  });
}

/// Le port employe par l'application.
final Provider<PortVitrineDirection> portVitrineDirectionProvider =
    Provider<PortVitrineDirection>(
      (Ref ref) => VitrineDirectionSupabase(Supabase.instance.client),
    );

/// La file des choix de classe (premiere page).
final fileChoixClasseProvider = FutureProvider.autoDispose<FileChoixClasse>(
  (Ref ref) => ref.watch(portVitrineDirectionProvider).file(),
);

/// Les reglages de la vitrine.
final reglagesVitrineProvider = FutureProvider.autoDispose<ReglagesVitrine>(
  (Ref ref) => ref.watch(portVitrineDirectionProvider).reglages(),
);

/// La vitrine d'un eleve (premiere page), vue par la direction.
final apercuVitrineProvider = FutureProvider.autoDispose
    .family<ApercuVitrine, String>(
      (Ref ref, String eleve) =>
          ref.watch(portVitrineDirectionProvider).apercu(eleve),
    );

/// Une page de la vitrine d'un profil (le curseur `null` : la premiere).
final vitrineProfilProvider = FutureProvider.autoDispose
    .family<PageVitrineDirection, (ProfilVitrine, String?)>(
      (Ref ref, (ProfilVitrine, String?) cle) => ref
          .watch(portVitrineDirectionProvider)
          .vitrineProfil(cle.$1, curseur: cle.$2),
    );
