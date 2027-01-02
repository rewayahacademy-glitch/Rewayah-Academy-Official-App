import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/enums.dart' show StatutSeance;
import '../observabilite/journal_dev.dart';
import '../planning/service_planning.dart';
import '../point_seance/port_point_seance.dart';
import '../presence/service_presence.dart';
import '../tc_horloge/mon_horloge.dart';

/// L'eleve et le mois lus, au calendrier de la personne qui lit.
typedef CleMoisDeCours = ({String eleveId, int annee, int mois});

/// Un cours fini d'un eleve : la seance, sa presence, son point.
@immutable
class CoursFini {
  /// Cree le cours.
  const CoursFini({
    required this.seance,
    this.presence,
    this.presenceLue = true,
    this.point,
  });

  /// La seance.
  final Seance seance;

  /// La presence de l'eleve ; nulle sans ligne connue du serveur.
  final PresenceParticipant? presence;

  /// Faux quand la lecture de la presence a echoue : l'ecran dit qu'il ne sait
  /// pas, jamais une absence.
  final bool presenceLue;

  /// Le point de fin de seance ; nul sans point, ou quand le serveur ne l'ouvre
  /// pas a la personne (le compte d'un enfant de 6 a 9 ans).
  final SeancePassee? point;
}

/// Les cours finis d'un eleve pendant un mois.
@immutable
class MoisDeCours {
  /// Cree le mois.
  const MoisDeCours({required this.cours, this.premier, this.dernier});

  /// Lit la reponse de `public.historique_du_mois`. Un cours illisible est
  /// ecarte ; il n'emporte pas les autres.
  factory MoisDeCours.lire(Map<String, dynamic> json) {
    final List<Map<String, dynamic>> lignes = <Map<String, dynamic>>[
      for (final Object? c in json['cours'] as List<Object?>? ?? const [])
        if (c is Map<String, dynamic>) c,
    ];
    // Le point se lit comme dans l'historique des seances : un seul lecteur.
    final Map<String, SeancePassee> points = <String, SeancePassee>{
      for (final SeancePassee p
          in HistoriqueSeances.depuisLecture(<String, Object?>{
                'seances': <Object?>[for (final c in lignes) ?c['point']],
              })?.seances ??
              const <SeancePassee>[])
        p.seanceId: p,
    };
    return MoisDeCours(
      premier: DateTime.tryParse('${json['premiere']}'),
      dernier: DateTime.tryParse('${json['derniere']}'),
      cours: <CoursFini>[
        for (final Map<String, dynamic> c in lignes)
          if (c['seance'] case final Map<String, dynamic> s)
            if (Seance.lire(s) case final Seance seance)
              CoursFini(
                seance: seance,
                presence: switch (c['presence']) {
                  final Map<String, dynamic> p =>
                    PresenceParticipant.depuisJson(p),
                  _ => null,
                },
                point: points[seance.id],
              ),
      ],
    );
  }

  /// Les cours finis du mois, le plus ancien d'abord.
  final List<CoursFini> cours;

  /// Le debut du tout premier cours fini de l'eleve : le premier mois ou l'on
  /// peut revenir. Nul sans aucun cours fini.
  final DateTime? premier;

  /// Le debut de son dernier cours fini, quel que soit le mois lu.
  final DateTime? dernier;

  /// Vrai quand aucun cours n'a encore ete donne a l'eleve : aucun n'est fini,
  /// ou ceux de ce mois, son tout premier compris, n'ont pas eu lieu. Un premier
  /// cours d'un autre mois compte comme donne.
  bool get aucunCoursDonne {
    final DateTime? p = premier;
    if (p == null) return true;
    return cours.isNotEmpty &&
        cours.first.seance.debut.isAtSameMomentAs(p) &&
        cours.every(
          (CoursFini c) => switch (c.seance.statut) {
            // La regle du serveur (`point_seance_tenue`) ; un statut illisible
            // ne dit jamais « pas donne ».
            StatutSeance.terminee || StatutSeance.enCours || null => false,
            _ => true,
          },
        );
  }
}

/// Ce que le suivi lit, et il ne fait que lire. Le serveur decide de ce que
/// chacun voit : l'ecran ne filtre rien par foyer.
///
/// L'historique se lit un mois a la fois (DECISION-LISTES, §5 quinquies) : le
/// temps et la hauteur de la page suivent le mois montre, jamais le nombre de
/// cours de l'eleve.
abstract interface class ServiceSuivi {
  /// Les cours finis du mois [cle].
  Future<MoisDeCours> mois(CleMoisDeCours cle);

  /// Le nombre de cours finis de chaque eleve de la personne, compte par le
  /// serveur. Un eleve sans cours fini n'y est pas.
  Future<Map<String, int>> nombres();

  /// La derniere seance finie de [eleveId], annulee ou non tenue comprise ;
  /// nulle sans aucune.
  Future<Seance?> derniere(String eleveId);

  /// Le cours [seanceId] de l'eleve [eleveId], ou du premier eleve lisible ;
  /// nul quand la personne ne le lit pas.
  Future<CoursFini?> cours(String seanceId, {String? eleveId});
}

/// L'implementation reelle.
class ServiceSuiviSupabase implements ServiceSuivi {
  /// Cree le service.
  const ServiceSuiviSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<MoisDeCours> mois(CleMoisDeCours cle) async => MoisDeCours.lire(
    await _client.rpc<Map<String, dynamic>>(
      'historique_du_mois',
      params: <String, dynamic>{
        'p_eleve_id': cle.eleveId,
        'p_debut': _debut(cle.annee, cle.mois).toUtc().toIso8601String(),
        'p_fin': _debut(cle.annee, cle.mois + 1).toUtc().toIso8601String(),
      },
    ),
  );

  /// Le premier instant du mois, a l'heure que l'ecran montre ([chezMoi]) :
  /// chaque cours lu tombe dans le mois affiche. En voyage, l'ecran montre
  /// l'heure de l'appareil, pas celle de la ville choisie.
  static DateTime _debut(int annee, int mois) {
    final DateTime appareil = DateTime(annee, mois);
    final DateTime ville = instantChezMoi(annee, mois, 1);
    final DateTime vue = chezMoi(ville);
    return vue.day == 1 && vue.hour == 0 && vue.month == appareil.month
        ? ville
        : appareil;
  }

  @override
  Future<Map<String, int>> nombres() async {
    final Map<String, dynamic> lus = await _client.rpc<Map<String, dynamic>>(
      'historique_par_eleve',
    );
    return <String, int>{
      for (final MapEntry<String, dynamic> e in lus.entries)
        if (e.value case final num n) e.key: n.toInt(),
    };
  }

  @override
  Future<Seance?> derniere(String eleveId) async {
    final List<Map<String, dynamic>> lignes = await _client
        .from('mes_seances_v')
        .select()
        .eq('student_id', eleveId)
        .lte('ended_at', DateTime.now().toUtc().toIso8601String())
        .order('started_at', ascending: false)
        .limit(1);
    return lignes.isEmpty ? null : Seance.lire(lignes.first);
  }

  @override
  Future<CoursFini?> cours(String seanceId, {String? eleveId}) async {
    // Les deux lectures ensemble ; une presence illisible n'emporte pas le
    // cours.
    final Future<List<PresenceParticipant>?> lecture = _presences(seanceId);
    final List<Seance> seances = <Seance>[
      for (final Map<String, dynamic> l
          in await _client
              .from('mes_seances_v')
              .select()
              .eq('session_id', seanceId))
        ?Seance.lire(l),
    ];
    final List<PresenceParticipant>? presences = await lecture;
    if (seances.isEmpty) return null;
    final Seance seance = seances.firstWhere(
      (Seance s) => s.eleveId == eleveId,
      orElse: () => seances.first,
    );
    return CoursFini(
      seance: seance,
      presence: presences
          ?.where((PresenceParticipant p) => p.profilId == seance.eleveId)
          .firstOrNull,
      presenceLue: presences != null,
    );
  }

  Future<List<PresenceParticipant>?> _presences(String seanceId) async {
    try {
      return <PresenceParticipant>[
        for (final Map<String, dynamic> l
            in await _client
                .from('presence_seance_v')
                .select()
                .eq('session_id', seanceId))
          PresenceParticipant.depuisJson(l),
      ];
    } catch (erreur) {
      journalDev('presence de la seance indisponible : $erreur');
      return null;
    }
  }
}

/// Le service de suivi employe par l'application.
final Provider<ServiceSuivi> serviceSuiviProvider = Provider<ServiceSuivi>(
  (Ref ref) => ServiceSuiviSupabase(Supabase.instance.client),
);

/// Un mois de cours d'un eleve. Relu quand le compte change, et quand le fuseau
/// de la personne arrive ou change : il decide des bornes du mois.
final FutureProviderFamily<MoisDeCours, CleMoisDeCours> moisDeCoursProvider =
    FutureProvider.family<MoisDeCours, CleMoisDeCours>((
      Ref ref,
      CleMoisDeCours cle,
    ) {
      ref
        ..watch(profilCourantProvider)
        ..watch(
          monHorlogeProvider.select(
            (AsyncValue<MonHorloge?> h) => h.value?.moi?.fuseau,
          ),
        );
      return ref.watch(serviceSuiviProvider).mois(cle);
    });

/// Le nombre de cours finis de chaque eleve de la personne connectee.
final FutureProvider<Map<String, int>> nombresDeCoursProvider =
    FutureProvider<Map<String, int>>((Ref ref) {
      ref.watch(profilCourantProvider);
      return ref.watch(serviceSuiviProvider).nombres();
    });

/// Un cours precis : l'identifiant de la seance, et l'eleve demande.
final FutureProviderFamily<CoursFini?, (String, String?)> coursDuSuiviProvider =
    FutureProvider.family<CoursFini?, (String, String?)>((
      Ref ref,
      (String, String?) cle,
    ) {
      ref.watch(profilCourantProvider);
      return ref.watch(serviceSuiviProvider).cours(cle.$1, eleveId: cle.$2);
    });
