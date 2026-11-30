/// GESTION-CLASSES OF-E0 (29/11/2026) : la liste « Entretiens à faire en
/// premier », côté direction, sur la lecture serveur
/// `public.entretiens_a_faire(p_limite, p_curseur)` (migration
/// `20261210198600_of_s1_entretiens.sql`, en production depuis le 29/11).
///
/// Le serveur décide de tout : la porte (direction active, son côté, ou
/// super-administrateur), le rang, ce que chaque candidat débloque, le
/// plafond de lignes. Le client décode et dit. Aucun rang ni aucun compte
/// n'est recalculé ici.
///
/// Le geste de planification n'est pas dans ce fichier : la ligne rend de
/// quoi ouvrir la planification qui existe (`FeuillePlanifierEntretien`),
/// jamais un second circuit.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../capacites/capacite_indisponible.dart';
import '../capacites/permission_insuffisante.dart';
import 'port_candidatures_direction.dart' show GenreLecteurInconnu;

/// Ce qui manque quand le serveur n'a pas la lecture.
const String dependanceEntretiensAFaire = 'OF-S1';

/// La taille de page demandée au serveur (le serveur la borne à 50).
const int limiteEntretiensAFaire = 10;

/// Ce que le serveur sait des heures des familles pour un segment.
enum CouvertureHeures {
  /// Toutes les heures données par les familles sont couvertes.
  toutes,

  /// Une partie seulement.
  unePartie,

  /// Aucune heure donnée : la donnée manque, ce n'est pas un refus.
  nonDonnees,

  /// Des heures données, aucune couverte.
  aucune;

  /// Lit la valeur du serveur ; une valeur inconnue vaut [nonDonnees]
  /// (une donnée absente est neutre, et dite).
  static CouvertureHeures depuis(Object? brut) => switch (brut) {
    'toutes' => CouvertureHeures.toutes,
    'une_partie' => CouvertureHeures.unePartie,
    'aucune' => CouvertureHeures.aucune,
    _ => CouvertureHeures.nonDonnees,
  };
}

/// Pourquoi la liste est vide (valeurs du serveur).
enum RaisonVideEntretiens {
  /// Personne n'attend de classe : aucune demande à débloquer.
  aucuneDemande,

  /// Aucun candidat n'est prêt pour l'entretien.
  aucunCandidatPret,

  /// Des candidats sont prêts, mais aucun ne couvre la demande.
  aucunCandidatNeCouvreLaDemande,

  /// Valeur que cette version ne connaît pas.
  inconnue;

  /// Lit la valeur du serveur.
  static RaisonVideEntretiens depuis(Object? brut) => switch (brut) {
    'aucune_demande' => RaisonVideEntretiens.aucuneDemande,
    'aucun_candidat_pret' => RaisonVideEntretiens.aucunCandidatPret,
    'aucun_candidat_ne_couvre_la_demande' =>
      RaisonVideEntretiens.aucunCandidatNeCouvreLaDemande,
    _ => RaisonVideEntretiens.inconnue,
  };
}

int _entier(Object? v) => v is num ? v.toInt() : 0;

/// Un segment qu'un candidat débloquerait : un côté, une tranche d'âge, une
/// langue de cours.
@immutable
class SegmentDebloque {
  /// Crée le segment.
  const SegmentDebloque({
    required this.cote,
    required this.tranche,
    required this.langue,
    required this.enAttente,
    required this.demandeLatente,
    required this.recrutes,
    required this.couverture,
  });

  /// Lit un segment de `debloque` ou `principal`.
  factory SegmentDebloque.depuisJson(Map<String, dynamic> j) {
    // Le code `cote:tranche:langue` porte les trois, au cas où une clé manque.
    final List<String> morceaux = ((j['segment'] as String?) ?? '').split(':');
    String morceau(String cle, int i) =>
        (j[cle] as String?) ?? (i < morceaux.length ? morceaux[i] : '');
    return SegmentDebloque(
      cote: morceau('cote', 0),
      tranche: morceau('tranche', 1),
      langue: morceau('langue', 2),
      enAttente: _entier(j['enAttente']),
      demandeLatente: _entier(j['demandeLatente']),
      recrutes: _entier(j['recrutes']),
      couverture: CouvertureHeures.depuis(j['couvertureHeures']),
    );
  }

  /// `garcons`, `filles`, `hommes` ou `femmes`.
  final String cote;

  /// `enfant_6_9`, `enfant_10_13`, `ado_14_17` ou `adulte_18_plus`.
  final String tranche;

  /// Le code de la langue de cours.
  final String langue;

  /// Les personnes qui attendent une classe dans ce segment.
  final int enAttente;

  /// Les personnes déjà placées dans leur seconde langue (demande latente).
  final int demandeLatente;

  /// Les enseignants recrutés qui ont encore de la place dans ce segment.
  final int recrutes;

  /// Ce que le serveur sait des heures des familles.
  final CouvertureHeures couverture;

  /// Les personnes que ce segment représente (en attente et latentes).
  int get personnes => enAttente + demandeLatente;
}

/// De quoi ouvrir la planification qui existe, pour une candidature.
@immutable
class PlanificationEntretienLigne {
  /// Crée la planification.
  const PlanificationEntretienLigne({
    required this.candidatureId,
    required this.peutPlanifier,
    required this.creneauxOuverts,
  });

  /// Lit `planification`.
  factory PlanificationEntretienLigne.depuisJson(Map<String, dynamic> j) =>
      PlanificationEntretienLigne(
        candidatureId: (j['candidatureId'] as String?) ?? '',
        peutPlanifier: j['peutPlanifier'] == true,
        creneauxOuverts: j['creneauxOuverts'] == true,
      );

  /// L'identifiant de la candidature.
  final String candidatureId;

  /// Le serveur ouvre le geste « Planifier l'entretien » sur ce dossier.
  final bool peutPlanifier;

  /// Un créneau d'entretien est ouvert pour son côté et ses langues.
  final bool creneauxOuverts;
}

/// Une ligne de la liste : un candidat, son rang, ce qu'il débloque.
@immutable
class LigneEntretienAFaire {
  /// Crée la ligne.
  const LigneEntretienAFaire({
    required this.rang,
    required this.id,
    required this.reference,
    required this.genre,
    required this.nom,
    required this.langues,
    required this.principal,
    required this.debloque,
    required this.nbSegments,
    required this.personnesDebloquees,
    required this.ancienneteJours,
    required this.planification,
  });

  /// Lit une ligne de `lignes`.
  factory LigneEntretienAFaire.depuisJson(Map<String, dynamic> j) {
    final Map<String, dynamic> c = Map<String, dynamic>.from(
      (j['candidat'] as Map?) ?? const <String, dynamic>{},
    );
    final List<SegmentDebloque> segments = <SegmentDebloque>[
      for (final Object? s in (j['debloque'] as List<Object?>? ?? <Object?>[]))
        if (s is Map) SegmentDebloque.depuisJson(Map<String, dynamic>.from(s)),
    ];
    final String nomComplet = ((c['nomComplet'] as String?) ?? '').trim();
    final String latin = ((c['nomLatin'] as String?) ?? '').trim();
    return LigneEntretienAFaire(
      rang: _entier(j['rang']),
      id: (c['id'] as String?) ?? '',
      reference: (c['reference'] as String?) ?? '',
      genre: (c['genre'] as String?) ?? '',
      // Comme la liste des candidatures : le nom, sinon son écriture latine.
      nom: nomComplet.isNotEmpty ? nomComplet : latin,
      langues: <String>[
        for (final Object? l in (j['langues'] as List<Object?>? ?? <Object?>[]))
          if (l is String) l,
      ],
      principal: j['principal'] is Map
          ? SegmentDebloque.depuisJson(
              Map<String, dynamic>.from(j['principal'] as Map),
            )
          : (segments.isEmpty ? null : segments.first),
      debloque: segments,
      nbSegments: _entier(j['nbSegments']),
      personnesDebloquees: _entier(j['personnesDebloquees']),
      ancienneteJours: _entier(j['ancienneteJours']),
      planification: PlanificationEntretienLigne.depuisJson(
        Map<String, dynamic>.from(
          (j['planification'] as Map?) ?? const <String, dynamic>{},
        ),
      ),
    );
  }

  /// Le rang (à partir de 1), rendu par le serveur.
  final int rang;

  /// L'identifiant de la candidature.
  final String id;

  /// La référence de la candidature.
  final String reference;

  /// `male` ou `female`.
  final String genre;

  /// Le nom, tel que la direction le voit dans la liste des candidatures.
  final String nom;

  /// Les langues de cours que le candidat peut enseigner.
  final List<String> langues;

  /// Le meilleur segment du candidat.
  final SegmentDebloque? principal;

  /// Les segments qu'il débloque (cinq au plus).
  final List<SegmentDebloque> debloque;

  /// Le nombre total de segments qu'il peut ouvrir.
  final int nbSegments;

  /// Les personnes que ses segments sans enseignant libre représentent.
  final int personnesDebloquees;

  /// Les jours depuis lesquels la candidature attend.
  final int ancienneteJours;

  /// De quoi ouvrir la planification.
  final PlanificationEntretienLigne planification;

  /// Vrai pour une candidate.
  bool get estUneFemme => genre == 'female';
}

/// Les totaux de l'en-tête (rendus par le serveur, jamais recalculés).
@immutable
class TotauxEntretiens {
  /// Crée les totaux.
  const TotauxEntretiens({
    this.prets = 0,
    this.femmes = 0,
    this.hommes = 0,
    this.candidatsUtiles = 0,
    this.entretiensPlanifies = 0,
    this.creneauxLibres = 0,
    this.elevesEnAttente = 0,
    this.recrutes = 0,
  });

  /// Lit `totaux`.
  factory TotauxEntretiens.depuisJson(Map<String, dynamic> j) =>
      TotauxEntretiens(
        prets: _entier(j['prets']),
        femmes: _entier(j['femmes']),
        hommes: _entier(j['hommes']),
        candidatsUtiles: _entier(j['candidatsUtiles']),
        entretiensPlanifies: _entier(j['entretiensPlanifies']),
        creneauxLibres: _entier(j['creneauxLibres']),
        elevesEnAttente: _entier(j['elevesEnAttente']),
        recrutes: _entier(j['recrutes']),
      );

  /// Les candidats prêts qui n'attendent plus que l'entretien.
  final int prets;

  /// Dont des femmes (dans la portée du lecteur).
  final int femmes;

  /// Dont des hommes (dans la portée du lecteur).
  final int hommes;

  /// Ceux dont le serveur range les lignes (qui couvrent une demande).
  final int candidatsUtiles;

  /// Les entretiens planifiés.
  final int entretiensPlanifies;

  /// Les créneaux d'entretien libres.
  final int creneauxLibres;

  /// Les personnes qui attendent une classe.
  final int elevesEnAttente;

  /// Les enseignants recrutés.
  final int recrutes;
}

/// Une page de la liste : les totaux et jusqu'à 10 lignes.
@immutable
class PageEntretiensAFaire {
  /// Crée la page.
  const PageEntretiensAFaire({
    required this.totaux,
    required this.lignes,
    required this.suivant,
    required this.limite,
    required this.vide,
    required this.raisonVide,
    required this.curseurPerime,
  });

  /// Lit la réponse du serveur.
  factory PageEntretiensAFaire.depuisJson(Map<String, dynamic> j) =>
      PageEntretiensAFaire(
        totaux: TotauxEntretiens.depuisJson(
          Map<String, dynamic>.from(
            (j['totaux'] as Map?) ?? const <String, dynamic>{},
          ),
        ),
        lignes: <LigneEntretienAFaire>[
          for (final Object? l
              in (j['lignes'] as List<Object?>? ?? <Object?>[]))
            if (l is Map)
              LigneEntretienAFaire.depuisJson(Map<String, dynamic>.from(l)),
        ],
        suivant: j['suivant'] as String?,
        limite: _entier(j['limite']),
        vide: j['vide'] == true,
        raisonVide: j['raisonVide'] == null
            ? null
            : RaisonVideEntretiens.depuis(j['raisonVide']),
        curseurPerime: j['erreur'] == 'curseur_perime',
      );

  /// Les totaux de l'en-tête.
  final TotauxEntretiens totaux;

  /// Les lignes de cette page.
  final List<LigneEntretienAFaire> lignes;

  /// Le curseur de la page suivante, ou `null` : c'est la fin.
  final String? suivant;

  /// La taille de page appliquée par le serveur.
  final int limite;

  /// Aucune ligne à ranger.
  final bool vide;

  /// Pourquoi, quand [vide].
  final RaisonVideEntretiens? raisonVide;

  /// Le curseur envoyé n'est plus dans la liste : reprendre au début.
  final bool curseurPerime;
}

/// Le port de lecture.
// ignore: one_member_abstracts
abstract interface class PortEntretiensAFaire {
  /// Lit une page. [curseur] : le `suivant` de la page précédente.
  Future<PageEntretiensAFaire> lire({int limite, String? curseur});
}

/// L'adaptateur Supabase : la RPC `entretiens_a_faire`.
class EntretiensAFaireSupabase implements PortEntretiensAFaire {
  /// Crée l'adaptateur.
  const EntretiensAFaireSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<PageEntretiensAFaire> lire({
    int limite = limiteEntretiensAFaire,
    String? curseur,
  }) async {
    final Object? brut;
    try {
      brut = await _client.rpc<Object?>(
        'entretiens_a_faire',
        params: <String, dynamic>{'p_limite': limite, 'p_curseur': curseur},
      );
    } on PostgrestException catch (e) {
      if (e.code == '42501') {
        if (e.message.contains('genre du lecteur inconnu')) {
          throw const GenreLecteurInconnu();
        }
        throw const PermissionInsuffisante('entretiens_a_faire');
      }
      if (e.code == 'PGRST202' || e.code == '42883') {
        throw const CapaciteIndisponible(dependanceEntretiensAFaire);
      }
      rethrow;
    }
    if (brut is! Map) {
      throw const FormatException('entretiens_a_faire : réponse inattendue');
    }
    return PageEntretiensAFaire.depuisJson(Map<String, dynamic>.from(brut));
  }
}

/// Le port ; absent avant le branchement (capacité indisponible).
final Provider<PortEntretiensAFaire?> portEntretiensAFaireProvider =
    Provider<PortEntretiensAFaire?>((Ref _) => null);

/// La première page de la liste (la direction la relit à l'ouverture et sur
/// « Réessayer » ; les pages suivantes se lisent par le port).
final FutureProvider<PageEntretiensAFaire> premierePageEntretiensProvider =
    FutureProvider.autoDispose<PageEntretiensAFaire>((Ref ref) {
      final PortEntretiensAFaire? port = ref.watch(
        portEntretiensAFaireProvider,
      );
      if (port == null) {
        return Future<PageEntretiensAFaire>.error(
          const CapaciteIndisponible(dependanceEntretiensAFaire),
        );
      }
      return port.lire();
    });
