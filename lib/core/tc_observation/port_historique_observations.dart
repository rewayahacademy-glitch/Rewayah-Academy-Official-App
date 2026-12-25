import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../capacites/capacite_indisponible.dart';
import '../gestion_eleves/page_curseur.dart';
import 'guardian_session_visit.dart';

/// Les visites d'un observateur sur une seance, pour un enfant.
///
/// **Une seule source** : `guardian_session_visit`, lu sous RLS. L'historique
/// tuteur et la consultation admin groupent les memes lignes de la meme
/// facon ([grouperObservations]), sans second journal.
@immutable
class ObservationsSeance {
  /// Cree le groupe de visites.
  const ObservationsSeance({
    required this.seanceId,
    required this.visites,
    this.enfantId,
    this.groupeId,
    this.classe,
  });

  /// La seance observee.
  final String seanceId;

  /// L'enfant concerne. `null` pour une visite administrative.
  final String? enfantId;

  /// La classe de la seance, telle que la visite l'a journalisee.
  final String? groupeId;

  /// Le nom de cette classe, fermee depuis ou non ; `null` quand la lecture ne
  /// le rend pas.
  final String? classe;

  /// Les visites, dans l'ordre de leur rang.
  final List<GuardianSessionVisit> visites;

  /// Le nombre de visites.
  int get nombreVisites => visites.length;

  /// La premiere entree : la date de cette ligne.
  DateTime get premiereEntreeUtc => visites
      .map((GuardianSessionVisit v) => v.enteredAtUtc)
      .reduce((DateTime a, DateTime b) => a.isBefore(b) ? a : b);

  /// Vrai tant qu'une visite n'a pas de sortie enregistree.
  bool get ouverte => visites.any((GuardianSessionVisit v) => v.enCours);

  /// La duree totale, **ecrite par le serveur**.
  ///
  /// `null` des qu'une visite n'a pas de sortie ou pas de duree : l'ecran dit
  /// « Duree non confirmee », il ne recolle jamais deux horodatages.
  Duration? get dureeTotaleConfirmee {
    Duration total = Duration.zero;
    for (final GuardianSessionVisit visite in visites) {
      final Duration? duree = visite.durationSeconds;
      if (visite.leftAtUtc == null || duree == null) {
        return null;
      }
      total += duree;
    }
    return total;
  }
}

/// Groupe des lignes de `guardian_session_visit` par (seance, enfant).
///
/// **Une ligne incomplete est ecartee, jamais completee** : la lecture passe
/// par `GuardianSessionVisit.lire`, qui rend `null` plutot qu'une visite de
/// 1970. Les groupes sont rendus de la seance la plus recente a la plus
/// ancienne (premiere entree), les visites par rang.
List<ObservationsSeance> grouperObservations(
  Iterable<Map<String, dynamic>> lignes, {
  String? classe,
}) {
  final Map<(String, String?), List<GuardianSessionVisit>> parCle =
      <(String, String?), List<GuardianSessionVisit>>{};
  for (final Map<String, dynamic> ligne in lignes) {
    final GuardianSessionVisit? visite = GuardianSessionVisit.lire(ligne);
    if (visite == null) {
      continue;
    }
    parCle
        .putIfAbsent((
          visite.sessionId,
          visite.enfantConcerneId,
        ), () => <GuardianSessionVisit>[])
        .add(visite);
  }

  final List<ObservationsSeance> groupes = <ObservationsSeance>[
    for (final MapEntry<(String, String?), List<GuardianSessionVisit>> entree
        in parCle.entries)
      ObservationsSeance(
        seanceId: entree.key.$1,
        enfantId: entree.key.$2,
        groupeId: entree.value.first.groupeId,
        classe: classe,
        visites: List<GuardianSessionVisit>.unmodifiable(
          entree.value..sort(
            (GuardianSessionVisit a, GuardianSessionVisit b) =>
                a.visitNumber.compareTo(b.visitNumber),
          ),
        ),
      ),
  ];
  return groupes..sort(
    (ObservationsSeance a, ObservationsSeance b) =>
        b.premiereEntreeUtc.compareTo(a.premiereEntreeUtc),
  );
}

/// Ce que la page Observations demande : un enfant, et ses filtres.
typedef DemandeObservations = ({
  String enfantId,

  /// Une classe, ou toutes.
  String? groupeId,

  /// La premiere entree, au plus tot ; ou toujours.
  DateTime? depuis,

  /// Les seances dont une sortie manque, les autres, ou toutes.
  bool? ouvertes,
});

/// Une page de seances observees, et de quoi remplir les menus de filtre :
/// toutes les classes et tous les etats de l'enfant, comptes par le serveur.
@immutable
class PageObservations extends PageCurseur<ObservationsSeance> {
  /// Cree une page.
  const PageObservations({
    required super.lignes,
    required super.total,
    required super.suivant,
    required super.taille,
    required this.classes,
    required this.terminees,
    required this.ouvertes,
  });

  /// Lit la reponse de `mes_observations_page` (migration 20261226398945).
  factory PageObservations.depuisJson(Object? json) {
    final PageCurseur<ObservationsSeance?> page =
        PageCurseur<ObservationsSeance?>.depuisJson(json, (
          Map<String, Object?> ligne,
        ) {
          final Object? visites = ligne['visites'];
          return grouperObservations(<Map<String, dynamic>>[
            if (visites is List)
              for (final Object? v in visites)
                if (v is Map) Map<String, dynamic>.from(v),
          ], classe: ligne['classe'] as String?).firstOrNull;
        });
    Object? champ(String cle) => json is Map ? json[cle] : null;
    int nombre(String cle) => switch (champ(cle)) {
      final num n => n.toInt(),
      _ => 0,
    };
    final Object? classes = champ('classes');
    return PageObservations(
      lignes: List<ObservationsSeance>.unmodifiable(page.lignes.nonNulls),
      total: page.total,
      suivant: page.suivant,
      taille: page.taille,
      classes: <String, String>{
        if (classes is List)
          for (final Object? c in classes)
            if (c case {'groupe_id': final String id, 'nom': final String nom})
              id: nom,
      },
      terminees: nombre('terminees'),
      ouvertes: nombre('ouvertes'),
    );
  }

  /// La meme page faite de seances deja lues, avec les regles du serveur : la
  /// demonstration et les essais.
  factory PageObservations.enMemoire(
    Iterable<ObservationsSeance> toutes,
    DemandeObservations demande, {
    String? curseur,
    int taille = 20,
  }) {
    final List<ObservationsSeance> siennes = <ObservationsSeance>[
      for (final ObservationsSeance o in toutes)
        if (o.enfantId == demande.enfantId) o,
    ];
    final List<ObservationsSeance> retenues = <ObservationsSeance>[
      for (final ObservationsSeance o in siennes)
        if ((demande.groupeId ?? o.groupeId) == o.groupeId &&
            (demande.ouvertes ?? o.ouverte) == o.ouverte &&
            !(demande.depuis?.isAfter(o.premiereEntreeUtc) ?? false))
          o,
    ];
    final PageCurseur<ObservationsSeance> page =
        PageCurseur<ObservationsSeance>.enMemoire(
          retenues,
          curseur: curseur,
          taille: taille,
        );
    return PageObservations(
      lignes: page.lignes,
      total: page.total,
      suivant: page.suivant,
      taille: page.taille,
      classes: <String, String>{
        for (final ObservationsSeance o in siennes)
          if ((o.groupeId, o.classe) case (final String id, final String nom))
            id: nom,
      },
      terminees: siennes.where((ObservationsSeance o) => !o.ouverte).length,
      ouvertes: siennes.where((ObservationsSeance o) => o.ouverte).length,
    );
  }

  /// Les classes de l'enfant, par identifiant.
  final Map<String, String> classes;

  /// Les seances dont toutes les visites ont une sortie.
  final int terminees;

  /// Les seances dont une sortie n'est pas enregistree.
  final int ouvertes;
}

/// L'historique des observations de la personne connectee (contrat K4).
abstract interface class PortHistoriqueObservations {
  /// Les seances que l'appelant a observees (observateur = soi), la plus
  /// recente d'abord : la page qui suit [curseur].
  Future<PageObservations> page(DemandeObservations demande, {String? curseur});

  /// Les visites de l'appelant sur une seance, pour un enfant.
  Future<ObservationsSeance?> detail({
    required String seanceId,
    String? enfantId,
  });
}

/// Les filtres de la consultation admin des observations.
@immutable
class FiltreObservationsAdmin {
  /// Cree un filtre.
  const FiltreObservationsAdmin({
    this.tuteurId,
    this.eleveId,
    this.groupeId,
    this.periode,
    this.seulementOuvertes = false,
  });

  /// L'observateur.
  final String? tuteurId;

  /// L'enfant concerne.
  final String? eleveId;

  /// La classe.
  final String? groupeId;

  /// La periode (premiere entree).
  final DateTimeRange? periode;

  /// Seulement les visites sans sortie.
  final bool seulementOuvertes;
}

/// La consultation admin des observations (RLS admin, pagination par curseur).
abstract interface class PortHistoriqueObservationsAdmin {
  /// Une page de resultats et le curseur de la suivante (`null` : fin).
  Future<({List<ObservationsSeance> lignes, String? curseur})> rechercher(
    FiltreObservationsAdmin filtre, {
    String? curseur,
  });
}

/// L'historique tuteur tant que son adaptateur n'est pas livre.
///
/// D'ici la : indisponible, jamais une liste locale.
class HistoriqueObservationsIndisponible implements PortHistoriqueObservations {
  /// Cree l'implementation.
  const HistoriqueObservationsIndisponible();

  @override
  Future<PageObservations> page(
    DemandeObservations demande, {
    String? curseur,
  }) => Future<PageObservations>.error(const CapaciteIndisponible('LOT-E'));

  @override
  Future<ObservationsSeance?> detail({
    required String seanceId,
    String? enfantId,
  }) => Future<ObservationsSeance?>.error(const CapaciteIndisponible('LOT-E'));
}

/// La consultation admin tant que son adaptateur n'est pas livre (lot E).
///
/// Aucune recherche serveur dediee n'existe (DB-OBS-11) ; la lecture directe
/// sous RLS admin est possible et appartient au lot E.
class HistoriqueObservationsAdminIndisponible
    implements PortHistoriqueObservationsAdmin {
  /// Cree l'implementation.
  const HistoriqueObservationsAdminIndisponible();

  @override
  Future<({List<ObservationsSeance> lignes, String? curseur})> rechercher(
    FiltreObservationsAdmin filtre, {
    String? curseur,
  }) => Future<({List<ObservationsSeance> lignes, String? curseur})>.error(
    const CapaciteIndisponible('LOT-E'),
  );
}

/// L'historique tuteur employe par l'application.
final Provider<PortHistoriqueObservations> portHistoriqueObservationsProvider =
    Provider<PortHistoriqueObservations>(
      (Ref ref) => const HistoriqueObservationsIndisponible(),
    );

/// La consultation admin employee par l'application.
final Provider<PortHistoriqueObservationsAdmin>
portHistoriqueObservationsAdminProvider =
    Provider<PortHistoriqueObservationsAdmin>(
      (Ref ref) => const HistoriqueObservationsAdminIndisponible(),
    );
