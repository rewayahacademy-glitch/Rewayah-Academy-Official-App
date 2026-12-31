import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../gestion_eleves/page_curseur.dart';

/// Le type d'une anomalie pedagogique detectee.
enum TypeAnomalieQualite {
  /// Une seance de classe tenue qui attend encore le point de son enseignant :
  /// la regle de la paie et de « A terminer » (`private.seances_a_terminer`).
  rapportManquant('rapport_manquant'),

  /// Un blocage de progression actif depuis plus de sept jours.
  blocageSansSuivi('blocage_sans_suivi'),

  /// Une evaluation encore planifiee alors que sa date prevue est passee.
  evaluationEnRetard('evaluation_en_retard');

  const TypeAnomalieQualite(this.valeurSql);

  /// La valeur telle que la base l'attend.
  final String valeurSql;

  /// Lit un type depuis sa valeur SQL. Se replie sur `rapportManquant` : une
  /// valeur mal lue ne doit jamais disparaitre silencieusement de la liste.
  static TypeAnomalieQualite depuisSql(String? valeur) => switch (valeur) {
    'blocage_sans_suivi' => TypeAnomalieQualite.blocageSansSuivi,
    'evaluation_en_retard' => TypeAnomalieQualite.evaluationEnRetard,
    _ => TypeAnomalieQualite.rapportManquant,
  };
}

/// Le statut de controle d'une anomalie.
enum StatutControleQualite {
  /// Detectee, pas encore revue.
  ouvert('ouvert'),

  /// Revue par l'administration.
  traite('traite');

  const StatutControleQualite(this.valeurSql);

  /// La valeur telle que la base l'attend.
  final String valeurSql;

  /// Lit un statut depuis sa valeur SQL. Se replie sur `ouvert`.
  static StatutControleQualite depuisSql(String? valeur) => valeur == 'traite'
      ? StatutControleQualite.traite
      : StatutControleQualite.ouvert;
}

/// Les trois vues de la page.
enum VueQualite {
  /// Tout.
  toutes('toutes'),

  /// Ce que la direction n'a pas encore regarde.
  ouvertes('ouvertes'),

  /// Ce qu'elle a marque traite, meme rentre dans l'ordre depuis.
  traitees('traitees');

  const VueQualite(this.valeurSql);

  /// La valeur telle que `qualite_page` l'attend.
  final String valeurSql;
}

/// Une anomalie pedagogique, vue par l'administration.
///
/// **Calculee, jamais stockee** : `qualite_page` (migration 20261226398935)
/// recoupe les seances, les blocages et les evaluations a chaque lecture. Seul
/// le controle (« traite » ou non) est retenu, dans `controles_qualite`.
@immutable
class AnomalieQualite {
  /// Cree une ligne d'anomalie.
  const AnomalieQualite({
    required this.type,
    required this.refId,
    required this.studentId,
    required this.studentPrenom,
    required this.studentNom,
    required this.teacherId,
    required this.teacherPrenom,
    required this.teacherNom,
    required this.depuis,
    required this.controleStatut,
    required this.controleNote,
  });

  /// Lit une ligne rendue par `qualite_page`.
  factory AnomalieQualite.depuisJson(Map<String, dynamic> json) =>
      AnomalieQualite(
        type: TypeAnomalieQualite.depuisSql(json['type_anomalie'] as String?),
        refId: json['ref_id'] as String,
        studentId: json['student_id'] as String?,
        studentPrenom: json['student_prenom'] as String?,
        studentNom: json['student_nom'] as String?,
        teacherId: json['teacher_id'] as String?,
        teacherPrenom: json['teacher_prenom'] as String?,
        teacherNom: json['teacher_nom'] as String?,
        depuis:
            DateTime.tryParse(json['depuis'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
        controleStatut: StatutControleQualite.depuisSql(
          json['controle_statut'] as String?,
        ),
        controleNote: json['controle_note'] as String?,
      );

  /// Le type d'anomalie.
  final TypeAnomalieQualite type;

  /// L'identifiant de la ligne source (seance, exception ou evaluation).
  final String refId;

  /// L'eleve concerne, nul pour un rapport manquant (l'anomalie porte sur
  /// l'enseignant qui devait rediger le rapport).
  final String? studentId;

  /// Le prenom de cet eleve. Nul aussi quand l'identite est masquee.
  final String? studentPrenom;

  /// Le nom de cet eleve.
  final String? studentNom;

  /// L'enseignant concerne, non nul seulement pour un rapport manquant.
  final String? teacherId;

  /// Le prenom de cet enseignant. Nul aussi quand l'identite est masquee.
  final String? teacherPrenom;

  /// Le nom de cet enseignant.
  final String? teacherNom;

  /// Depuis quand l'anomalie existe (date de la seance, de la pose du
  /// blocage, ou date prevue de l'evaluation).
  final DateTime depuis;

  /// Le statut de controle.
  final StatutControleQualite controleStatut;

  /// La note laissee lors du dernier traitement.
  final String? controleNote;

  /// Ce qui s'affiche pour nommer la personne concernee : l'eleve pour un
  /// blocage ou une evaluation, l'enseignant pour un rapport manquant.
  String get personneLibelle {
    final String? identifiant = studentId ?? teacherId;
    final String complet = <String?>[
      studentPrenom ?? teacherPrenom,
      studentNom ?? teacherNom,
    ].whereType<String>().join(' ').trim();
    return complet.isEmpty ? (identifiant ?? '') : complet;
  }

  /// Le nombre de jours entiers ecoules depuis [depuis].
  int joursDepuis(DateTime maintenant) => maintenant.difference(depuis).inDays;

  /// La meme anomalie, marquee traitee.
  AnomalieQualite traitee() => AnomalieQualite(
    type: type,
    refId: refId,
    studentId: studentId,
    studentPrenom: studentPrenom,
    studentNom: studentNom,
    teacherId: teacherId,
    teacherPrenom: teacherPrenom,
    teacherNom: teacherNom,
    depuis: depuis,
    controleStatut: StatutControleQualite.traite,
    controleNote: controleNote,
  );
}

/// Une page de la liste, et le nombre de lignes de chaque vue.
@immutable
class PageQualite extends PageCurseur<AnomalieQualite> {
  /// Cree une page.
  const PageQualite({
    required super.lignes,
    required super.total,
    required super.suivant,
    required super.taille,
    required this.comptes,
  });

  /// Lit la reponse de `qualite_page`.
  factory PageQualite.depuisJson(Object? json) {
    final PageCurseur<AnomalieQualite> page =
        PageCurseur<AnomalieQualite>.depuisJson(
          json,
          AnomalieQualite.depuisJson,
        );
    final Object? comptes = json is Map ? json['comptes'] : null;
    return PageQualite(
      lignes: page.lignes,
      total: page.total,
      suivant: page.suivant,
      taille: page.taille,
      comptes: <VueQualite, int>{
        if (comptes is Map)
          for (final VueQualite v in VueQualite.values)
            if (comptes[v.valeurSql] case final num n) v: n.toInt(),
      },
    );
  }

  /// Le nombre de lignes de chaque vue, compte par le serveur.
  final Map<VueQualite, int> comptes;

  /// La meme page une fois [a] marquee traitee, ses nombres compris. Une page que
  /// le geste ne touche pas (une autre page, ou celle que le serveur a rendue
  /// depuis) garde les siens : il les compte deja.
  PageQualite apresTraitement(AnomalieQualite a) {
    bool est(AnomalieQualite l) => l.type == a.type && l.refId == a.refId;
    final bool ouverte = lignes.any(
      (AnomalieQualite l) =>
          est(l) && l.controleStatut == StatutControleQualite.ouvert,
    );
    if (!ouverte) return this;
    return PageQualite(
      lignes: <AnomalieQualite>[
        for (final AnomalieQualite l in lignes) est(l) ? l.traitee() : l,
      ],
      total: total,
      suivant: suivant,
      taille: taille,
      comptes: <VueQualite, int>{
        for (final MapEntry<VueQualite, int>(:VueQualite key, :int value)
            in comptes.entries)
          key: switch (key) {
            VueQualite.toutes => value,
            VueQualite.ouvertes => value - 1,
            VueQualite.traitees => value + 1,
          },
      },
    );
  }
}

/// Le contrôle qualité pédagogique par l'administration.
abstract interface class ServiceQualite {
  /// La page de [vue] qui suit [curseur], groupe par groupe, la plus recente
  /// d'abord dans chacun.
  Future<PageQualite> page(VueQualite vue, {String? curseur});

  /// Marque une anomalie comme traitee. Idempotent : re-traiter met a jour
  /// la note plutot que dupliquer.
  Future<void> traiter({
    required TypeAnomalieQualite type,
    required String refId,
    String? note,
  });
}

/// L'implementation reelle.
class ServiceQualiteSupabase implements ServiceQualite {
  /// Cree le service.
  const ServiceQualiteSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<PageQualite> page(VueQualite vue, {String? curseur}) async =>
      PageQualite.depuisJson(
        await _client.rpc<Object?>(
          'qualite_page',
          params: <String, Object?>{
            'p_vue': vue.valeurSql,
            'p_curseur': curseur,
          },
        ),
      );

  @override
  Future<void> traiter({
    required TypeAnomalieQualite type,
    required String refId,
    String? note,
  }) => _client.rpc<void>(
    'traiter_anomalie_qualite',
    params: <String, dynamic>{
      'p_type_anomalie': type.valeurSql,
      'p_ref_id': refId,
      'p_note': note,
    },
  );
}

/// Le service de qualite employe par l'application.
final Provider<ServiceQualite> serviceQualiteProvider =
    Provider<ServiceQualite>(
      (Ref ref) => ServiceQualiteSupabase(Supabase.instance.client),
    );

/// Une page de l'ecran Admin > Pedagogie > Qualite. Oubliee des qu'elle n'est
/// plus montree : la page d'avant se relit au lieu de mentir.
final FutureProviderFamily<PageQualite, ({VueQualite vue, String? curseur})>
pageQualiteProvider = FutureProvider.autoDispose
    .family<PageQualite, ({VueQualite vue, String? curseur})>(
      (Ref ref, ({VueQualite vue, String? curseur}) cle) =>
          ref.watch(serviceQualiteProvider).page(cle.vue, curseur: cle.curseur),
    );
