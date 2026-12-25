// Les cahiers de fin de seance en route vers le serveur (directeur, 25/12/2026 :
// « Ca doit marcher pour tout le monde, a tout moment »). Un cahier confirme
// est d'abord ecrit dans le coffre de l'appareil, puis envoye. Reseau coupe :
// il y reste et part seul au retour, au reveil de l'application, ou a sa
// reouverture. Son identifiant ne change jamais d'un essai a l'autre : le
// serveur ne le compte qu'une fois.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../communications/visibilite_onglet.dart';
import '../domain/enums.dart' show AppRole;
import '../fraicheur/avis_ephemere.dart'
    show AvisEphemereControleur, avisEphemereProvider;
import '../i18n/strings.g.dart';
import '../observabilite/journal_dev.dart';
import '../reseau/service_reseau.dart' show horsLigneProvider;
import '../session/session_controleur.dart';
import '../session/session_state.dart';
import '../theme/app_delais.dart';
import 'brouillon_point.dart';
import 'coffre_cahiers.dart';
import 'lectures_cahier.dart';
import 'passage_cahier.dart';
import 'port_point_seance.dart';

/// Un cahier confirme, garde jusqu'a ce que le serveur l'ait recu.
@immutable
class EnvoiCahier {
  /// Cree l'envoi.
  const EnvoiCahier({
    required this.id,
    required this.seanceId,
    required this.correction,
    required this.reponses,
    this.note,
    this.page,
    this.incertain = false,
    this.passages = const <String, List<PassageCahier>>{},
    this.remarques = const <String, Set<RemarquePoint>>{},
    this.ajoutes = const <String>{},
  });

  /// Les passages, par eleve.
  final Map<String, List<PassageCahier>> passages;

  /// Ce qui est a renforcer, par eleve.
  final Map<String, Set<RemarquePoint>> remarques;

  /// Les presents en partie dont la carte est dans l'envoi.
  final Set<String> ajoutes;

  /// Tire une fois, a la confirmation ; le meme a chaque essai.
  final String id;

  /// La seance.
  final String seanceId;

  /// Corrige un point deja envoye.
  final bool correction;

  /// Les reponses.
  final Map<String, ReponsePoint> reponses;

  /// La note libre.
  final String? note;

  /// La page d'arret.
  final int? page;

  /// Un envoi d'avant, de cet appareil, est peut-etre arrive sans que sa
  /// reponse revienne : le serveur dit alors « deja envoye » a bon droit, et
  /// celui-ci le corrige.
  final bool incertain;

  /// Relit un envoi du coffre, ou `null`.
  static EnvoiCahier? depuisJson(String seanceId, Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    final Object? reponses = json['reponses'];
    return EnvoiCahier(
      id: json['id'] as String,
      seanceId: seanceId,
      correction: json['correction'] == true,
      incertain: json['incertain'] == true,
      reponses: <String, ReponsePoint>{
        if (reponses is Map)
          for (final MapEntry<Object?, Object?> e in reponses.entries)
            '${e.key}': ?ReponsePoint.depuis(e.value),
      },
      note: json['note'] as String?,
      page: (json['page'] as num?)?.toInt(),
      passages: passagesParEleve(json['passages']),
      remarques: remarquesParEleve(json['remarques']),
      ajoutes: <String>{
        if (json['ajoutes'] case final List<Object?> noms)
          for (final Object? n in noms) '$n',
      },
    );
  }

  /// L'envoi, pour le coffre.
  Map<String, Object?> versJson() => <String, Object?>{
    'id': id,
    'correction': correction,
    if (incertain) 'incertain': true,
    'reponses': <String, String>{
      for (final MapEntry<String, ReponsePoint> e in reponses.entries)
        e.key: e.value.code,
    },
    'note': ?note,
    'page': ?page,
    'passages': passagesEnJson(passages),
    'remarques': remarquesEnJson(remarques),
    'ajoutes': <String>[...ajoutes],
  };

  /// Ce que l'enseignant retrouve en rouvrant la page avant le depart.
  BrouillonPoint versBrouillon() => BrouillonPoint(
    correction: correction,
    reponses: reponses,
    note: note ?? '',
    page: page == null ? '' : '$page',
    passages: passages,
    remarques: remarques,
    ajoutes: ajoutes,
    confirmes: <String>{...reponses.keys},
  );
}

/// Ce qu'il advient d'un cahier confirme.
sealed class SortEnvoi {
  const SortEnvoi();
}

/// Le serveur l'a recu.
class EnvoiRecu extends SortEnvoi {
  /// Cree le sort.
  const EnvoiRecu(this.point);

  /// Le point, relu par le serveur.
  final PointSeance? point;
}

/// Garde sur l'appareil, il partira seul.
class EnvoiGarde extends SortEnvoi {
  /// Cree le sort.
  const EnvoiGarde();
}

/// La file : au plus un envoi par seance, le plus recent.
class EnvoisCahier extends Notifier<Map<String, EnvoiCahier>> {
  @override
  Map<String, EnvoiCahier> build() {
    final String? profil = ref.watch(
      sessionProvider.select((SessionState s) => s.profileId),
    );
    _enCours.clear();
    final RayonGarde? rayon = _rayon = profil == null
        ? null
        : RayonGarde(
            ref.watch(coffreCahiersProvider),
            profil,
            RayonCahier.envois,
          );
    pret = rayon == null ? Future<void>.value() : _reprendre(rayon);
    return const <String, EnvoiCahier>{};
  }

  RayonGarde? _rayon;

  /// Combien de cahiers attendent encore.
  int get enAttente => state.length;

  /// La file gardee sur l'appareil est relue.
  late Future<void> pret;

  /// Un seul essai a la fois par seance.
  final Map<String, Future<SortEnvoi>> _enCours = <String, Future<SortEnvoi>>{};

  Future<void> _reprendre(RayonGarde rayon) async {
    final Map<String, Object?> lu = await rayon.lire();
    if (!ref.mounted || !identical(rayon, _rayon) || lu.isEmpty) return;
    state = <String, EnvoiCahier>{
      for (final MapEntry<String, Object?> e in lu.entries)
        e.key: ?EnvoiCahier.depuisJson(e.key, e.value),
      ...state,
    };
  }

  Future<void> _poser(Map<String, EnvoiCahier> suite) async {
    final RayonGarde? rayon = _rayon;
    state = suite;
    if (rayon == null) return;
    await rayon.ecrire(<String, Object?>{
      for (final MapEntry<String, EnvoiCahier> e in suite.entries)
        e.key: e.value.versJson(),
    });
  }

  /// Confirme le cahier de [seanceId] : il est garde, puis part. Leve
  /// [EchecPointSeance] quand le serveur le refuse ; il quitte alors la file.
  Future<SortEnvoi> confirmer(
    String seanceId, {
    required Map<String, ReponsePoint> reponses,
    required bool correction,
    String? note,
    int? page,
    Map<String, List<PassageCahier>> passages =
        const <String, List<PassageCahier>>{},
    Map<String, Set<RemarquePoint>> remarques =
        const <String, Set<RemarquePoint>>{},
    Set<String> ajoutes = const <String>{},
  }) async {
    await pret;
    // Un essai precedent encore en vol se termine d'abord.
    try {
      await _enCours[seanceId];
    } on EchecPointSeance {
      // Il a dit son refus a qui l'attendait.
    }
    final EnvoiCahier? avant = state[seanceId];
    final EnvoiCahier envoi = EnvoiCahier(
      id: const Uuid().v4(),
      seanceId: seanceId,
      correction: correction,
      reponses: Map<String, ReponsePoint>.of(reponses),
      note: note,
      page: page,
      passages: passages,
      remarques: remarques,
      ajoutes: ajoutes,
      incertain: avant != null,
    );
    await _poser(<String, EnvoiCahier>{...state, seanceId: envoi});
    return _essayer(envoi);
  }

  Future<SortEnvoi> _essayer(EnvoiCahier envoi) =>
      _enCours[envoi.seanceId] ??= _envoyer(envoi).whenComplete(() {
        // Rien a rendre : `remove` rendrait cet essai, qui s'attendrait
        // lui-meme.
        _enCours.remove(envoi.seanceId);
      });

  Future<SortEnvoi> _envoyer(EnvoiCahier envoi) async {
    final PortPointSeance? port = ref.read(portPointSeanceProvider);
    if (port == null) return const EnvoiGarde();
    Future<PointSeance?> essai({required bool correction}) => port
        .envoyer(
          envoi.seanceId,
          envoi.reponses,
          note: envoi.note,
          pageArret: envoi.page,
          envoiId: envoi.id,
          correction: correction,
          passages: envoi.passages,
          remarques: envoi.remarques,
        )
        .timeout(AppDelais.envoiMax);
    try {
      PointSeance? recu;
      try {
        recu = await essai(correction: envoi.correction);
      } on EchecPointSeance catch (e) {
        if (e.refus != RefusPoint.dejaEnvoye || !envoi.incertain) rethrow;
        recu = await essai(correction: true);
      }
      // La page gardee pour le hors ligne dirait encore « a envoyer ».
      await ref.read(lecturesCahierProvider).retenir(envoi.seanceId, null);
      await _retirer(envoi);
      return EnvoiRecu(recu);
    } on EchecPointSeance catch (e) {
      if (e.refus == RefusPoint.reseau) return const EnvoiGarde();
      await _retirer(envoi);
      rethrow;
    } on Object catch (erreur) {
      journalDev('cahier garde, envoi rate : ${erreur.runtimeType}');
      return const EnvoiGarde();
    }
  }

  Future<void> _retirer(EnvoiCahier envoi) async {
    if (!ref.mounted || state[envoi.seanceId]?.id != envoi.id) return;
    await _poser(<String, EnvoiCahier>{...state}..remove(envoi.seanceId));
  }

  /// Un essai pour chaque cahier garde. Rend ce qui est parti et ce que le
  /// serveur a refuse ; un refus rend les gestes a l'enseignant (brouillon).
  Future<({List<String> partis, List<(String, RefusPoint)> refuses})>
  reessayer() async {
    await pret;
    final List<String> partis = <String>[];
    final List<(String, RefusPoint)> refuses = <(String, RefusPoint)>[];
    for (final EnvoiCahier envoi in state.values.toList()) {
      if (!ref.mounted) break;
      try {
        if (await _essayer(envoi) is EnvoiRecu) partis.add(envoi.seanceId);
      } on EchecPointSeance catch (e) {
        refuses.add((envoi.seanceId, e.refus));
        // Deja envoye d'un autre appareil : ce qui est la-bas fait foi.
        if (ref.mounted && e.refus != RefusPoint.dejaEnvoye) {
          ref
              .read(brouillonsPointProvider.notifier)
              .garder(envoi.seanceId, envoi.versBrouillon());
        }
      }
    }
    return (partis: partis, refuses: refuses);
  }
}

/// Les cahiers gardes, par seance.
final NotifierProvider<EnvoisCahier, Map<String, EnvoiCahier>>
envoisCahierProvider = NotifierProvider<EnvoisCahier, Map<String, EnvoiCahier>>(
  EnvoisCahier.new,
);

/// Vrai quand la file gardee sur l'appareil est relue.
final FutureProvider<bool> envoisPretsProvider = FutureProvider<bool>((
  Ref ref,
) async {
  ref.watch(sessionProvider.select((SessionState s) => s.profileId));
  ref.read(envoisCahierProvider);
  await ref.read(envoisCahierProvider.notifier).pret;
  return true;
});

/// Dit a la personne ce qu'un depart sans elle a donne.
typedef DireDepart = void Function(int partis, List<RefusPoint> refuses);

/// L'avis du depart, en haut de l'ecran.
final Provider<DireDepart> direDepartCahierProvider = Provider<DireDepart>(
  (Ref ref) => (int partis, List<RefusPoint> refuses) {
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    if (refuses.isEmpty) {
      avis.reussite(t.pointSeance.partis(n: partis));
    } else {
      avis.echec(
        refuses.every((RefusPoint r) => r == RefusPoint.dejaEnvoye)
            ? t.pointSeance.refusDejaEnvoye
            : t.pointSeance.departRefuse,
      );
    }
  },
);

/// Le depart sans geste : a l'ouverture, au retour du reseau, au reveil de
/// l'application, puis a intervalles tant qu'il reste un cahier. **Montee par
/// `RewayahApp` seulement.** Un seul essai a la fois ; hors ligne ou cachee,
/// elle n'essaie pas.
final Provider<void> veilleEnvoisCahierProvider = Provider<void>((Ref ref) {
  final (String?, AppRole?) personne = ref.watch(
    sessionProvider.select((SessionState s) => (s.profileId, s.role)),
  );
  if (personne.$1 == null || personne.$2 != AppRole.teacher) return;
  final PortVisibilite visibilite = ref.watch(portVisibiliteProvider);
  Timer? prochain;
  bool enCours = false;

  Future<void> partir() async {
    prochain?.cancel();
    prochain = null;
    if (enCours) return;
    enCours = true;
    try {
      final EnvoisCahier file = ref.read(envoisCahierProvider.notifier);
      await file.pret;
      if (!ref.mounted || ref.read(envoisCahierProvider).isEmpty) return;
      if (visibilite.visible && !(ref.read(horsLigneProvider).value ?? false)) {
        final ({List<String> partis, List<(String, RefusPoint)> refuses}) r =
            await file.reessayer();
        if (!ref.mounted) return;
        if (r.partis.isNotEmpty || r.refuses.isNotEmpty) {
          for (final String s in r.partis) {
            ref.invalidate(pointSeanceProvider(s));
          }
          for (final (String s, _) in r.refuses) {
            ref.invalidate(pointSeanceProvider(s));
          }
          relireApresPoint(ref.invalidate);
          ref.read(direDepartCahierProvider)(r.partis.length, <RefusPoint>[
            for (final (_, RefusPoint x) in r.refuses) x,
          ]);
        }
      }
      if (ref.read(envoisCahierProvider).isNotEmpty) {
        prochain = Timer(
          AppDelais.nouvelEssaiCahier,
          () => unawaited(partir()),
        );
      }
    } finally {
      enCours = false;
    }
  }

  unawaited(partir());
  final StreamSubscription<bool> vue = visibilite.changements().listen((
    bool v,
  ) {
    if (v) unawaited(partir());
  });
  ref
    ..listen<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? avant,
      AsyncValue<bool> apres,
    ) {
      if ((avant?.value ?? false) && !(apres.value ?? false)) {
        unawaited(partir());
      }
    })
    // Un cahier vient d'etre garde : la veille se remet en route.
    ..listen<int>(
      envoisCahierProvider.select((Map<String, EnvoiCahier> e) => e.length),
      (int? avant, int apres) {
        if (apres > 0 && prochain == null && !enCours) {
          prochain = Timer(
            AppDelais.nouvelEssaiCahier,
            () => unawaited(partir()),
          );
        }
      },
    )
    ..onDispose(() {
      prochain?.cancel();
      unawaited(vue.cancel());
    });
});
