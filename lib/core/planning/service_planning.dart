import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Comme `Override` a l'etape 3 : le type d'une famille de providers n'est pas
// exporte par l'entree principale de Riverpod 3, il vit dans `misc.dart`.
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/enums.dart';
import '../i18n/strings.g.dart';
import '../seance_annulee/motif_annulation.dart';
import '../session/session_controleur.dart';
import '../tc_groupe/group_summary_vm.dart' show EnseignantVM, TitreEnseignant;
import 'fenetre_seances.dart';

/// Une case de la grille hebdomadaire.
///
/// Un motif, pas un instant : une recurrence porte un fuseau IANA et non une
/// heure absolue, sinon tous les cours se decalent au changement d'heure
/// (audit O3). Le jour suit la convention ISO, 1 pour lundi et 7 pour dimanche,
/// comme `extract(isodow)`.
@immutable
class Creneau {
  /// Cree une case.
  const Creneau({
    required this.jour,
    required this.heure,
    required this.fuseau,
    this.poseLe,
    this.minute = 0,
  });

  /// Lit une ligne de `weekly_availability`.
  factory Creneau.depuisJson(Map<String, dynamic> json) => Creneau(
    jour: (json['weekday'] as num).toInt(),
    heure: (json['hour_local'] as num).toInt(),
    // `weekly_availability.timezone_iana` est NOT NULL (0005) : aucun repli.
    fuseau: json['timezone_iana'] as String,
    poseLe: DateTime.tryParse(json['created_at'] as String? ?? '')?.toLocal(),
    // Un creneau pris d'une classe porte sa minute ; une ligne de
    // weekly_availability n'en a pas (0).
    minute: (json['minute_local'] as num?)?.toInt() ?? 0,
  );

  /// Jour ISO, 1 pour lundi.
  final int jour;

  /// Heure locale, de 0 a 23.
  final int heure;

  /// La minute de l'heure : 0, 15, 30 ou 45. 0 pour une heure pleine, et pour
  /// toute source qui ne la rend pas.
  final int minute;

  /// Le fuseau IANA dans lequel cette heure se lit.
  final String fuseau;

  /// Quand cette case a ete proposee. `null` quand la source ne le dit pas.
  ///
  /// C'est ce qui donne a `TUT-01` la date de la demande de son enfant : le
  /// foyer attend depuis le jour ou il a propose sa premiere heure, et c'est
  /// exactement l'anciennete sur laquelle `ENS-06` trie son feed. **Une seule
  /// source pour un meme fait** : deux calculs de « depuis quand ce foyer
  /// attend » finiraient par afficher deux dates.
  final DateTime? poseLe;

  /// Deux cases sont la meme case quand elles designent la meme heure.
  ///
  /// [poseLe] n'entre pas dans la comparaison, volontairement : la grille
  /// compare des cases, et une case reposee apres avoir ete retiree reste la
  /// meme case de la semaine.
  @override
  bool operator ==(Object other) =>
      other is Creneau &&
      other.jour == jour &&
      other.heure == heure &&
      other.minute == minute &&
      other.fuseau == fuseau;

  @override
  int get hashCode => Object.hash(jour, heure, minute, fuseau);
}

/// Le rang d'une seance lu au serveur : un entier strictement positif, sinon
/// `null` (jamais « Seance 0 »).
int? numeroDeSeance(Object? brut) {
  final int? n = brut is num ? brut.toInt() : null;
  return n != null && n > 0 ? n : null;
}

/// Une seance, telle que `mes_seances_v` l'expose aux trois roles.
///
/// Prenom et identifiant immuable des deux cotes, jamais de nom de famille.
@immutable
class Seance {
  /// Cree une seance.
  const Seance({
    required this.id,
    required this.debut,
    required this.fin,
    required this.statut,
    required this.eleveId,
    required this.elevePrenom,
    required this.eleveIdentifiant,
    required this.enseignantId,
    required this.enseignantPrenom,
    required this.enseignantIdentifiant,
    this.minutesInterruption = 0,
    this.enseignantPays,
    this.enseignantTitre,
    this.numero,
    this.classePublic,
    this.classeGenre,
    this.groupeId,
    this.classeNom,
    this.aCreer = false,
    this.motifAnnulation,
    this.remplacee = false,
    this.absenceAnnoncee = false,
  });

  /// Lit une ligne de `cours_du_moment_mes_classes()` dont la seance n'existe
  /// pas encore (`session_id` nul) : le cours du moment d'une Classe de
  /// l'eleve.
  ///
  /// Debut et fin viennent de l'horloge du serveur. L'identifiant est un repere
  /// local, unique par Classe, qui ne part jamais au serveur : le concierge
  /// cree la seance a l'appui sur « Rejoindre ».
  factory Seance.coursSansSeance(Map<String, dynamic> json) {
    final String groupe = json['groupe_id'] as String;
    return Seance(
      id: 'cours-sans-seance:$groupe',
      debut: _instant(json, 'debut_utc'),
      fin: _instant(json, 'fin_prevue_utc'),
      statut: StatutSeance.planifiee,
      eleveId: '',
      elevePrenom: '',
      eleveIdentifiant: '',
      enseignantId: json['teacher_id'] as String? ?? '',
      enseignantPrenom: json['teacher_first_name'] as String? ?? '',
      enseignantIdentifiant: '',
      groupeId: groupe,
      aCreer: true,
    );
  }

  /// Lit une ligne de la vue.
  ///
  /// **Parsing strict des bornes** : un `started_at` ou un `ended_at` absent ou
  /// illisible leve une `FormatException`, il ne devient jamais
  /// `DateTime.now()`. L'ancien repli fabriquait une seance « en cours » a
  /// l'instant de la lecture. Pour ecarter une ligne illisible d'une liste
  /// plutot que de faire echouer toute la lecture, voir [Seance.lire].
  factory Seance.depuisJson(Map<String, dynamic> json) => Seance(
    id: json['session_id'] as String,
    debut: _instant(json, 'started_at'),
    fin: _instant(json, 'ended_at'),
    statut: StatutSeance.depuisSql(json['status'] as String?),
    eleveId: json['student_id'] as String? ?? '',
    elevePrenom: json['student_first_name'] as String? ?? '',
    eleveIdentifiant: json['student_immutable_id'] as String? ?? '',
    // L'enseignant qui donne la seance : le remplacant quand il y en a un,
    // sinon l'enseignant prevu.
    enseignantId: _enseignant(json, 'id'),
    enseignantPrenom:
        _remplacee(json) &&
            json['remplacant_titre'] == TitreEnseignant.direction.valeurSql
        ? t.coursDirect.direction
        : _enseignant(json, 'first_name'),
    enseignantIdentifiant: _enseignant(json, 'immutable_id'),
    enseignantTitre: _remplacee(json)
        ? TitreEnseignant.depuisSql(json['remplacant_titre'] as String?)
        : null,
    minutesInterruption: (json['prayer_pause_minutes'] as num?)?.toInt() ?? 0,
    // Lu des que `mes_seances_v` l'expose, nul avant.
    enseignantPays: _remplacee(json)
        ? null
        : json['teacher_country'] as String?,
    groupeId: json['groupe_id'] as String?,
    classeNom: switch (json['groupe_libelle']) {
      final String nom when nom.trim().isNotEmpty => nom.trim(),
      _ => null,
    },
    numero: numeroDeSeance(json['seance_numero']),
    classePublic: json['groupe_type_public'] as String?,
    classeGenre: json['groupe_genre'] as String?,
    // Le motif d'une seance annulee (texte de la direction ou code), lu des que
    // `mes_seances_v` le porte (20261220400000), nul avant.
    motifAnnulation: MotifAnnulation.depuis(
      texte: json['motif_annulation'],
      code: json['motif_annulation_code'],
    ),
    remplacee: _remplacee(json),
    absenceAnnoncee: json['absence_annoncee'] == true,
  );

  /// Un remplacant donne la seance (`remplacant_id`, 20261226340000).
  static bool _remplacee(Map<String, dynamic> json) =>
      json['remplacant_id'] is String;

  static String _enseignant(Map<String, dynamic> json, String champ) =>
      json['${_remplacee(json) ? 'remplacant' : 'teacher'}_$champ']
          as String? ??
      '';

  /// Lit une ligne de la vue, ou rend `null` si elle est illisible.
  ///
  /// Une ligne sans identifiant ou sans bornes lisibles est **ecartee**, jamais
  /// completee : une seance dont on ne sait pas quand elle a lieu ne peut ni
  /// s'afficher, ni decider d'un etat.
  static Seance? lire(Map<String, dynamic> json) {
    if (json['session_id'] is! String) {
      return null;
    }
    try {
      return Seance.depuisJson(json);
    } on FormatException {
      return null;
    }
  }

  static DateTime _instant(Map<String, dynamic> json, String cle) {
    final Object? valeur = json[cle];
    final DateTime? lu = valeur is String ? DateTime.tryParse(valeur) : null;
    if (lu == null) {
      throw FormatException('borne de seance illisible : $cle');
    }
    // Un instant vrai : les comparaisons et les comptes a rebours en ont
    // besoin. L'heure affichee passe par chezMoi, au fuseau du profil, jamais
    // par les champs de cette valeur.
    return lu.toLocal();
  }

  /// Identifiant de la seance.
  final String id;

  /// Debut, dans le fuseau de l'appareil.
  final DateTime debut;

  /// Fin prevue.
  final DateTime fin;

  /// L'etat tel que la base l'a decide. `null` quand il est illisible.
  final StatutSeance? statut;

  /// Identifiant du profil eleve.
  final String eleveId;

  /// Prenom de l'eleve.
  final String elevePrenom;

  /// Identifiant immuable de l'eleve, celui que l'enseignant voit.
  final String eleveIdentifiant;

  /// Identifiant du profil de l'enseignant qui donne la seance.
  final String enseignantId;

  /// Prenom de l'enseignant.
  final String enseignantPrenom;

  /// Identifiant immuable de l'enseignant.
  final String enseignantIdentifiant;

  /// Le titre du remplacant qui donne la seance ; `null` quand l'enseignant
  /// prevu la donne (son titre vient de sa classe) ou sans titre connu.
  final TitreEnseignant? enseignantTitre;

  /// Le remplacant qui donne la seance ; `null` sinon.
  EnseignantVM? get remplacant => switch (enseignantTitre) {
    null => null,
    final TitreEnseignant titre => EnseignantVM(
      enseignantId: enseignantId,
      titre: titre,
      nomAffichage: enseignantPrenom,
    ),
  };

  /// Minutes d'interruption consignees, prieres comprises.
  final int minutesInterruption;

  /// Le pays declare par l'enseignant (ENS-PAYS-1). `null` quand il n'est
  /// pas declare ou tant que la vue ne l'expose pas : rien ne s'affiche.
  final String? enseignantPays;

  /// Le rang de la seance dans sa classe (« Seance 14 »), calcule par le
  /// serveur. `null` : seance hors classe, annulee, ou vue pas encore a jour ;
  /// rien ne s'affiche, jamais « 0 ».
  final int? numero;

  /// Le public de la classe (`groupe_type_public` : `enfant`, `adulte`) et son
  /// genre (`groupe_genre` : `hommes`, `femmes`, `mixte`, `indetermine`),
  /// rendus par le serveur. `null` : seance hors classe ou vue pas encore a
  /// jour, rien ne s'affiche.
  final String? classePublic;

  /// Voir [classePublic].
  final String? classeGenre;

  /// La Classe ; `null` pour une seance hors classe.
  final String? groupeId;

  /// Le nom de la Classe au moment de la lecture, lu avec la seance : une
  /// Classe quittee ou close garde son nom.
  final String? classeNom;

  /// Vrai quand la seance n'existe pas encore en base ([id] n'est alors qu'un
  /// repere local) : « Rejoindre » passe par le concierge, qui la cree.
  final bool aCreer;

  /// Pourquoi la seance est annulee, quand le serveur le dit ; `null` pour une
  /// seance qui n'est pas annulee, ou sans motif.
  final MotifAnnulation? motifAnnulation;

  /// Vrai quand un remplacant donne la seance : [enseignantPrenom] est le sien.
  final bool remplacee;

  /// Vrai quand l'eleve a une absence annoncee ce jour-la et n'est pas entre.
  final bool absenceAnnoncee;

  /// La duree prevue.
  Duration get duree => fin.difference(debut);

  /// Vrai quand la seance est en cours a l'instant donne.
  bool enCoursA(DateTime maintenant) =>
      statut == StatutSeance.enCours ||
      (!maintenant.isBefore(debut) && maintenant.isBefore(fin));

  /// Le temps restant avant le debut. Zero quand il est passe.
  Duration avantDebut(DateTime maintenant) {
    final Duration reste = debut.difference(maintenant);
    return reste.isNegative ? Duration.zero : reste;
  }
}

/// Les disponibilites et les seances.
///
/// **Aucune duree n'est calculee ici.** La duree d'une seance vient de la base,
/// qui applique la regle de cet eleve : voir `ServiceRegles`.
abstract interface class ServicePlanning {
  /// Le fuseau dans lequel l'appelant pose et lit ses creneaux.
  ///
  /// Jamais celui de l'appareil : celui-la suit le voyageur, alors que le cours
  /// ne bouge pas.
  Future<String> monFuseau();

  /// Les creneaux poses pour un profil.
  Future<List<Creneau>> disponibilites(String profilId);

  /// Ajoute une case a la grille.
  Future<void> poser({required String profilId, required Creneau creneau});

  /// Retire une case. Une case se pose ou se retire, elle ne se deplace pas.
  Future<void> retirer({required String profilId, required Creneau creneau});

  /// Les seances de l'appelant, quel que soit son role : le passe recent et
  /// tout le futur ([debutFenetreSeances]). L'historique se lit par pages,
  /// dans `ServiceSuivi`.
  ///
  /// [eleveId] : quand il est donne, la requete porte `student_id = eleveId`
  /// (L2-04). `null` garde la lecture de tout le foyer (tuteur, accueil famille),
  /// bornee cote serveur par `mes_seances_v` (L1-04).
  Future<List<Seance>> seances({String? eleveId});
}

/// L'implementation reelle.
class ServicePlanningSupabase implements ServicePlanning {
  /// Cree le service.
  const ServicePlanningSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<String> monFuseau() async {
    final Object? reponse = await _client.rpc<Object?>('mon_fuseau');
    return reponse is String && reponse.isNotEmpty ? reponse : 'Europe/Paris';
  }

  @override
  Future<List<Creneau>> disponibilites(String profilId) async {
    final List<Map<String, dynamic>> lignes = await _client
        .from('weekly_availability')
        .select()
        .eq('profile_id', profilId)
        .order('weekday')
        .order('hour_local');
    return lignes.map(Creneau.depuisJson).toList();
  }

  @override
  Future<void> poser({
    required String profilId,
    required Creneau creneau,
  }) async {
    await _client.from('weekly_availability').insert(<String, dynamic>{
      'profile_id': profilId,
      'weekday': creneau.jour,
      'hour_local': creneau.heure,
      'timezone_iana': creneau.fuseau,
    });
  }

  @override
  Future<void> retirer({
    required String profilId,
    required Creneau creneau,
  }) async {
    await _client
        .from('weekly_availability')
        .delete()
        .eq('profile_id', profilId)
        .eq('weekday', creneau.jour)
        .eq('hour_local', creneau.heure);
  }

  @override
  Future<List<Seance>> seances({String? eleveId}) async {
    // Lecture de tout le foyer quand [eleveId] est nul (tuteur, accueil famille,
    // borne serveur L1-04). Un eleve passe son propre profil (L2-04).
    final String depuis = debutFenetreSeances(DateTime.now()).toIso8601String();
    final List<Map<String, dynamic>> lignes = await lireParPages((
      int de,
      int a,
    ) {
      var requete = _client
          .from('mes_seances_v')
          .select()
          .gte('started_at', depuis);
      if (eleveId != null) {
        requete = requete.eq('student_id', eleveId);
      }
      return requete
          .order('started_at', ascending: true)
          .order('session_id', ascending: true)
          .order('student_id', ascending: true)
          .range(de, a);
    });
    return lignes.map(Seance.lire).nonNulls.toList();
  }
}

/// Le service de planning employe par l'application.
final Provider<ServicePlanning> servicePlanningProvider =
    Provider<ServicePlanning>(
      (Ref ref) => ServicePlanningSupabase(Supabase.instance.client),
    );

/// Le fuseau de l'appelant.
final FutureProvider<String> monFuseauProvider = FutureProvider<String>(
  (Ref ref) => ref.watch(servicePlanningProvider).monFuseau(),
);

/// Les creneaux poses pour un profil donne.
final FutureProviderFamily<List<Creneau>, String> disponibilitesProvider =
    FutureProvider.family<List<Creneau>, String>(
      (Ref ref, String profilId) =>
          ref.watch(servicePlanningProvider).disponibilites(profilId),
    );

/// Le profil de la session courante, ou `null` si la session n'est pas lisible.
///
/// Une session illisible (Supabase non initialise, par exemple dans un test qui
/// ne surcharge pas la session) rend `null` au lieu de casser l'ecran. `null`
/// garde la lecture du foyer, bornee par la vue cote serveur (L1-04).
final Provider<String?> profilCourantProvider = Provider<String?>((Ref ref) {
  try {
    return ref.watch(sessionProvider).profileId;
  } on Object {
    return null;
  }
});

/// Les seances de l'appelant.
///
/// **Aucune retentative silencieuse**. Riverpod relance par defaut dix fois, de
/// 200 ms a 6,4 s, toute erreur qui n'etend pas `Error` : une vraie panne
/// (`SocketException`, `PostgrestException`) laissait l'accueil eleve sur son
/// squelette pendant pres de 40 s avant de dire que les cours manquent. Le
/// bouton « Reessayer » de l'ecran est la retentative explicite, comme pour
/// `dossiersEnAttenteProvider` (`service_validation.dart`).
final FutureProvider<List<Seance>> seancesProvider =
    FutureProvider<List<Seance>>((Ref ref) {
      // L'accueil eleve lit les seances de l'eleve connecte (L2-04). Sans
      // profil, la lecture reste celle du foyer, bornee par L1-04.
      final String? eleveId = ref.watch(profilCourantProvider);
      return ref.watch(servicePlanningProvider).seances(eleveId: eleveId);
    }, retry: (int retryCount, Object error) => null);

/// Le remplacant qui donne la seance, avec son titre ; `null` quand l'enseignant
/// de la classe la donne, quand la seance n'est pas lue, ou sans titre connu.
/// Toute surface d'une famille qui nomme l'enseignant d'**une** seance passe par
/// ici : le nom de la classe est celui de l'enseignant habituel.
final remplacantDeSeanceProvider = Provider.autoDispose
    .family<EnseignantVM?, String?>((Ref ref, String? seanceId) {
      if (seanceId == null) return null;
      for (final Seance s
          in ref.watch(seancesProvider).value ?? const <Seance>[]) {
        if (s.id == seanceId) return s.remplacant;
      }
      return null;
    });
