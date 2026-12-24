// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS (CONTRAT-V1 §3.2, `lister_arrivees`) :
// les arrivees, c'est-a-dire les personnes qui ne sont pas encore dans
// l'effectif officiel. Les ecrans codent contre ce port ; le faux vit dans
// `test/support/gestion_eleves/faux_arrivees.dart`.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../admission/port_admissions_direction.dart';
import 'arrivees_supabase.dart';
import 'modeles_personnes.dart';
import 'page_curseur.dart';

/// Les files des arrivees (`p_vue`).
enum VueArrivees {
  /// A decider : recue, sans precisions ouvertes.
  aDecider('a_decider'),

  /// Des precisions sont demandees.
  aCompleter('a_completer'),

  /// Acceptees, dont au moins un apprenant est sans classe.
  acceptees('acceptees'),

  /// Refusees.
  refusees('refusees'),

  /// Retirees par la personne.
  retirees('retirees'),

  /// Comptes commences, sans demande.
  interrompues('interrompues'),

  /// Toutes.
  toutes('toutes');

  const VueArrivees(this.code);

  /// La valeur serveur.
  final String code;

  /// Lit un code d'adresse ; `aDecider` par defaut.
  static VueArrivees depuis(String? code) {
    for (final VueArrivees v in VueArrivees.values) {
      if (v.code == code) return v;
    }
    return VueArrivees.aDecider;
  }
}

/// Les filtres d'une liste d'arrivees (`p_filtre`).
class FiltreArrivees {
  /// Cree le filtre.
  const FiltreArrivees({this.type, this.mesDossiers = false});

  /// `famille` ou `eleve_adulte`.
  final PopulationAdmission? type;

  /// Seulement les dossiers dont la personne est responsable.
  final bool mesDossiers;

  /// Vrai quand aucun filtre n'est pose.
  bool get vide => type == null && !mesDossiers;

  /// Une copie ; [sansType] retire le type.
  FiltreArrivees avec({
    PopulationAdmission? type,
    bool sansType = false,
    bool? mesDossiers,
  }) => FiltreArrivees(
    type: sansType ? null : (type ?? this.type),
    mesDossiers: mesDossiers ?? this.mesDossiers,
  );

  /// Le JSON du serveur.
  Map<String, Object?> versJson() => <String, Object?>{
    if (type != null) 'type': type!.valeurSql,
    if (mesDossiers) 'mesDossiers': true,
  };

  @override
  bool operator ==(Object other) =>
      other is FiltreArrivees &&
      other.type == type &&
      other.mesDossiers == mesDossiers;

  @override
  int get hashCode => Object.hash(type, mesDossiers);
}

/// Un apprenant d'une arrivee : les reponses de la famille, plus le profil
/// d'eleve lie apres l'acceptation.
class ApprenantArrivee {
  /// Cree l'apprenant.
  const ApprenantArrivee({
    required this.id,
    required this.detail,
    this.eleveId,
    this.phase,
    this.photo = false,
  });

  /// Lit un apprenant.
  factory ApprenantArrivee.depuisJson(Map<String, Object?> j) {
    final Object? eleve = j['eleve'];
    return ApprenantArrivee(
      id: j['id'] as String? ?? '',
      detail: ApprenantAdmission.depuisJson(<String, dynamic>{...j}),
      eleveId: eleve is String
          ? eleve
          : (eleve is Map ? eleve['id'] as String? : null),
      phase: PhaseEleve.depuisCode(
        j['phase'] as String? ??
            (eleve is Map ? eleve['phase'] as String? : null),
      ),
      photo: j['photo'] == true,
    );
  }

  /// L'identifiant de `candidature_apprenants`.
  final String id;

  /// Les reponses de la famille (memes champs que l'ancienne liste).
  final ApprenantAdmission detail;

  /// Le profil d'eleve lie, apres l'acceptation.
  final String? eleveId;

  /// Sa phase, apres l'acceptation.
  final PhaseEleve? phase;

  /// Vrai si la photo est posee (bloque le placement d'un enfant sinon).
  final bool photo;

  /// Vrai quand l'apprenant est un enfant (il a un age, il n'est pas
  /// titulaire).
  bool get enfant => !detail.titulaire && detail.age != null;

  /// Vrai quand l'apprenant est un eleve sans classe, a placer.
  bool get aPlacer => eleveId != null && phase == PhaseEleve.accepteSansClasse;
}

/// Une ligne de la liste des arrivees.
class LigneArrivee {
  /// Cree la ligne.
  const LigneArrivee({
    required this.id,
    required this.reference,
    required this.type,
    required this.nom,
    required this.recueLe,
    required this.etape,
    required this.issue,
    required this.vue,
    required this.version,
    this.courriel,
    this.derniereActivite,
    this.langue,
    this.foyer,
    this.responsable,
    this.apprenants = const <ApprenantArrivee>[],
    this.decision,
  });

  /// Lit une ligne.
  factory LigneArrivee.depuisJson(Map<String, Object?> j) {
    final Object? resp = j['responsable'];
    return LigneArrivee(
      id: j['id'] as String? ?? '',
      reference: j['reference'] as String? ?? '',
      type: j['type'] == 'eleve_adulte'
          ? PopulationAdmission.eleveAdulte
          : PopulationAdmission.famille,
      nom: j['nom'] as String? ?? '',
      courriel: j['courriel'] as String?,
      recueLe:
          DateTime.tryParse(j['recueLe'] as String? ?? '')?.toLocal() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      derniereActivite: DateTime.tryParse(
        j['derniereActivite'] as String? ?? '',
      )?.toLocal(),
      etape: j['etape'] as String? ?? 'recue',
      issue: j['issue'] as String? ?? 'en_cours',
      vue: j['vue'] as String? ?? 'a_decider',
      version: (j['version'] as num?)?.toInt() ?? 0,
      langue: j['langue'] as String?,
      foyer: j['foyer'] as String?,
      responsable: resp is Map ? resp['nom'] as String? : null,
      apprenants: <ApprenantArrivee>[
        if (j['apprenants'] is List)
          for (final Object? a in j['apprenants'] as List<dynamic>)
            if (a is Map)
              ApprenantArrivee.depuisJson(<String, Object?>{
                for (final MapEntry<dynamic, dynamic> e in a.entries)
                  e.key.toString(): e.value,
              }),
      ],
      decision: Decideur.depuisJson(j['decision']),
    );
  }

  /// L'identifiant de la demande.
  final String id;

  final String reference;

  /// Famille ou eleve adulte.
  final PopulationAdmission type;

  /// Le nom du titulaire.
  final String nom;

  /// Le courriel (nul sans `eleves.voir_contact`).
  final String? courriel;

  /// Reception.
  final DateTime recueLe;

  /// Derniere activite.
  final DateTime? derniereActivite;

  /// `recue`, `confirmee`...
  final String etape;

  /// `en_cours`, `refusee`, `retiree`.
  final String issue;

  /// La file ou la ligne se range.
  final String vue;

  /// La version attendue par le prochain geste.
  final int version;

  /// La langue.
  final String? langue;

  /// Le foyer, quand il existe.
  final String? foyer;

  /// Le nom du responsable du dossier.
  final String? responsable;

  /// Les apprenants.
  final List<ApprenantArrivee> apprenants;

  /// Qui a decide, et quand.
  final Decideur? decision;

  /// Vrai quand la demande attend une decision (accepter, refuser).
  bool get traitable => issue == 'en_cours' && etape != 'confirmee';

  /// Vrai quand la demande est acceptee.
  bool get acceptee => etape == 'confirmee' && issue == 'en_cours';

  /// Les reponses de [a] telles qu'elles se montrent : le choix du cours n'a
  /// plus d'objet sur une demande refusee ou retiree, ni pour un eleve deja en
  /// classe ou parti (la regle de la liste des eleves et du dossier).
  ApprenantAdmission reponsesDe(ApprenantArrivee a) =>
      issue == 'refusee' ||
          issue == 'retiree' ||
          a.phase == PhaseEleve.enClasse ||
          a.phase == PhaseEleve.parti
      ? a.detail.sansChoix()
      : a.detail;

  /// Les apprenants qui attendent une classe.
  List<ApprenantArrivee> get aPlacer => <ApprenantArrivee>[
    for (final ApprenantArrivee a in apprenants)
      if (a.aPlacer) a,
  ];

  /// La demande dans la forme des gestes existants (`PortAdmissionsDirection`).
  DemandeAdmission aDemande() => DemandeAdmission(
    id: id,
    reference: reference,
    nom: nom,
    courriel: courriel,
    recueLe: recueLe,
    derniereActivite: derniereActivite,
    version: version,
    etat: switch ((issue, etape, vue)) {
      ('refusee', _, _) => EtatDemandeAdmission.refusee,
      ('retiree', _, _) => EtatDemandeAdmission.retiree,
      (_, 'confirmee', _) => EtatDemandeAdmission.acceptee,
      (_, _, 'a_completer') => EtatDemandeAdmission.aCompleter,
      _ => EtatDemandeAdmission.aTraiter,
    },
    apprenants: <ApprenantAdmission>[
      for (final ApprenantArrivee a in apprenants) reponsesDe(a),
    ],
  );
}

/// Les arrivees, cote direction.
abstract interface class PortArrivees {
  /// Une page de la file [vue].
  Future<PageCurseur<LigneArrivee>> lister(
    VueArrivees vue, {
    String? recherche,
    FiltreArrivees filtre = const FiltreArrivees(),
    String? curseur,
    int taille = 50,
  });
}

/// Le port employe par l'application.
final Provider<PortArrivees> portArriveesProvider = Provider<PortArrivees>(
  (Ref ref) => ArriveesSupabase(Supabase.instance.client),
);
