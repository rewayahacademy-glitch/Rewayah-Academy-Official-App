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
    required this.le,
    this.note,
    this.page,
    this.avant = const <String>[],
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

  /// Quand la personne l'a confirme.
  final DateTime le;

  /// Les envois que celui-ci remplace et dont la reponse n'est jamais revenue.
  /// « Deja envoye » : si le serveur en reconnait un, il est d'ici, et celui-ci
  /// le corrige.
  final List<String> avant;

  /// Confirme il y a trop longtemps pour partir sans la personne.
  bool get ancien => DateTime.now().difference(le) > AppDelais.departSeulMax;

  /// Relit un envoi du coffre, ou `null`.
  static EnvoiCahier? depuisJson(String seanceId, Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    final Object? reponses = json['reponses'];
    return EnvoiCahier(
      id: json['id'] as String,
      seanceId: seanceId,
      correction: json['correction'] == true,
      // Sans date, il ne part pas seul.
      le: DateTime.tryParse('${json['le']}') ?? DateTime.utc(2000),
      avant: <String>[
        if (json['avant'] case final List<Object?> ids)
          for (final Object? a in ids) '$a',
      ],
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
    'le': le.toUtc().toIso8601String(),
    if (avant.isNotEmpty) 'avant': avant,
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

/// Pas encore recu : il partira seul.
class EnvoiGarde extends SortEnvoi {
  /// Cree le sort.
  const EnvoiGarde({this.surAppareil = true});

  /// Faux : l'appareil n'a pas pu l'ecrire. Il part encore seul, mais
  /// seulement tant que l'application reste ouverte.
  final bool surAppareil;
}

/// La file : au plus un envoi par seance, le plus recent. Rien ne part, rien ne
/// se note au nom d'une personne qui n'est plus celle qui l'a confirme.
class EnvoisCahier extends Notifier<Map<String, EnvoiCahier>> {
  @override
  Map<String, EnvoiCahier> build() {
    final String? profil = ref.watch(
      sessionProvider.select((SessionState s) => s.profileId),
    );
    _profil = profil;
    _enCours.clear();
    _finis.clear();
    final RayonGarde? rayon = _rayon = profil == null
        ? null
        : RayonGarde(
            ref.watch(coffreCahiersProvider),
            profil,
            RayonCahier.envois,
            surEcriture: ref.read(pasGardesProvider.notifier).noter,
          );
    pret = _relire(rayon);
    return const <String, EnvoiCahier>{};
  }

  String? _profil;

  /// Le rayon de la personne connectee : il change avec elle.
  RayonGarde? _rayon;

  /// Les envois recus, refuses ou remplaces : une lecture tardive du coffre ne
  /// les ramene pas.
  final Set<String> _finis = <String>{};

  /// Combien de cahiers attendent encore.
  int get enAttente => state.length;

  /// La file gardee sur l'appareil est relue, ou le coffre se tait.
  late Future<void> pret;

  /// Un seul essai a la fois par seance.
  final Map<String, Future<SortEnvoi>> _enCours = <String, Future<SortEnvoi>>{};

  /// La personne qui a confirme est encore celle qui est connectee. La session
  /// se lit elle-meme : ce controleur peut ne pas etre encore reconstruit.
  bool _encore(RayonGarde? rayon) =>
      ref.mounted &&
      identical(rayon, _rayon) &&
      ref.read(sessionProvider).profileId == _profil;

  Future<void> _relire(RayonGarde? rayon) => rayon == null
      ? Future<void>.value()
      : _reprendre(rayon).timeout(AppDelais.coffreAppareil, onTimeout: () {});

  /// Reprend ce que le coffre garde et que cette memoire ignore : un autre
  /// onglet a pu y poser un cahier.
  Future<void> relire() => _relire(_rayon);

  Future<void> _reprendre(RayonGarde rayon) async {
    final Map<String, Object?> lu = await rayon.lire();
    if (!_encore(rayon)) return;
    final Map<String, EnvoiCahier> neufs = <String, EnvoiCahier>{};
    for (final MapEntry<String, Object?> e in lu.entries) {
      final EnvoiCahier? envoi = EnvoiCahier.depuisJson(e.key, e.value);
      if (envoi == null || _finis.contains(envoi.id)) continue;
      final EnvoiCahier? ici = state[e.key];
      if (ici == null || envoi.le.isAfter(ici.le)) neufs[e.key] = envoi;
    }
    if (neufs.isNotEmpty) {
      state = <String, EnvoiCahier>{...state, ...neufs};
    }
  }

  /// Confirme le cahier de [seanceId] : il part, et s'ecrit sur l'appareil en
  /// meme temps ; un coffre muet ne retarde jamais l'envoi. Leve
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
    final RayonGarde? rayon = _rayon;
    await pret;
    // Lu avant l'attente : un essai en vol qui arrive quitte la file.
    final EnvoiCahier? avant = state[seanceId];
    // Celui d'avant est arrive pendant l'attente : celui-ci le corrige.
    final bool arrive = await _enVolArrive(seanceId);
    if (!_encore(rayon)) throw const EchecPointSeance(RefusPoint.reseau);
    final EnvoiCahier envoi = EnvoiCahier(
      id: const Uuid().v4(),
      seanceId: seanceId,
      correction: correction || arrive,
      reponses: Map<String, ReponsePoint>.of(reponses),
      le: DateTime.now(),
      note: note,
      page: page,
      passages: passages,
      remarques: remarques,
      ajoutes: ajoutes,
      avant: <String>[
        if (avant != null && !arrive) ...<String>[...avant.avant, avant.id],
      ],
    );
    if (avant != null) _finis.add(avant.id);
    state = <String, EnvoiCahier>{...state, seanceId: envoi};
    final Future<bool> ecrit =
        rayon?.ecrire(seanceId, envoi.versJson()) ?? Future<bool>.value(false);
    final BrouillonsPoint brouillons = ref.read(
      brouillonsPointProvider.notifier,
    );
    final SortEnvoi sort = await _essayer(envoi);
    if (sort is EnvoiGarde && !await ecrit) {
      return const EnvoiGarde(surAppareil: false);
    }
    if (_encore(rayon)) {
      brouillons.reprisPar(
        seanceId,
        envoi.versBrouillon(),
        recu: sort is EnvoiRecu,
      );
    }
    return sort;
  }

  /// Attend l'essai en vol de [seanceId] ; vrai si le serveur l'a recu.
  Future<bool> _enVolArrive(String seanceId) async {
    try {
      return await _enCours[seanceId] is EnvoiRecu;
    } on EchecPointSeance {
      // Il a dit son refus a qui l'attendait.
      return false;
    }
  }

  /// Envoie [envoi] ; un envoi qu'il remplace est deja arrive : il le corrige.
  Future<PointSeance?> _remettre(
    EnvoiCahier envoi,
    Future<PointSeance?> Function(String id, {required bool correction}) essai,
  ) async {
    try {
      return await essai(envoi.id, correction: envoi.correction);
    } on EchecPointSeance catch (e) {
      if (e.refus != RefusPoint.dejaEnvoye ||
          !await _unDAvantEstArrive(envoi, essai)) {
        rethrow;
      }
      return await essai(envoi.id, correction: true);
    }
  }

  Future<SortEnvoi> _essayer(EnvoiCahier envoi, {bool seul = false}) {
    final Future<SortEnvoi>? enVol = _enCours[envoi.seanceId];
    if (enVol != null) return enVol;
    late final Future<SortEnvoi> essai;
    // Un corps sans valeur : rendre `remove` rendrait cet essai, qui
    // s'attendrait lui-meme.
    return _enCours[envoi.seanceId] = essai = _envoyer(envoi, seul: seul)
        .whenComplete(() {
          if (identical(_enCours[envoi.seanceId], essai)) {
            _enCours.remove(envoi.seanceId);
          }
        });
  }

  Future<SortEnvoi> _envoyer(EnvoiCahier envoi, {required bool seul}) async {
    final RayonGarde? rayon = _rayon;
    final PortPointSeance? port = ref.read(portPointSeanceProvider);
    if (port == null) return const EnvoiGarde();
    Future<PointSeance?> essai(String id, {required bool correction}) {
      // Le compte a change entre deux essais : rien ne part sous l'autre.
      if (!_encore(rayon)) throw const EchecPointSeance(RefusPoint.reseau);
      return port
          .envoyer(
            envoi.seanceId,
            envoi.reponses,
            note: envoi.note,
            pageArret: envoi.page,
            envoiId: id,
            correction: correction,
            passages: envoi.passages,
            remarques: envoi.remarques,
          )
          .timeout(AppDelais.envoiMax);
    }

    try {
      final PointSeance? recu = await _remettre(envoi, essai);
      if (!_encore(rayon)) {
        // Recu pour la personne d'avant : seul son rayon l'oublie.
        _effacer(rayon, envoi);
        return EnvoiRecu(recu);
      }
      // La page gardee pour le hors ligne dirait encore « a envoyer ».
      unawaited(ref.read(lecturesCahierProvider).retenir(envoi.seanceId, null));
      if (seul) {
        ref
            .read(brouillonsPointProvider.notifier)
            .reprisPar(envoi.seanceId, envoi.versBrouillon(), recu: true);
      }
      _retirer(rayon, envoi);
      return EnvoiRecu(recu);
    } on EchecPointSeance catch (e) {
      if (e.refus == RefusPoint.reseau) return const EnvoiGarde();
      if (!_encore(rayon)) return const EnvoiGarde();
      bool rendu = true;
      // Refuse : les gestes reviennent a la personne avant que l'envoi
      // s'efface. Ce qu'elle a repris depuis l'emporte. Quand le serveur a deja
      // un point, ou n'en prend plus, ils attendent de cote.
      final BrouillonsPoint brouillons = ref.read(
        brouillonsPointProvider.notifier,
      );
      if (e.refus == RefusPoint.dejaEnvoye ||
          e.refus == RefusPoint.dejaClose ||
          e.refus == RefusPoint.delaiDepasse) {
        rendu = await brouillons.mettreDeCote(
          envoi.seanceId,
          envoi.versBrouillon(),
          correction: envoi.correction || e.refus == RefusPoint.dejaEnvoye,
        );
      } else if (seul) {
        rendu = await brouillons.garder(
          envoi.seanceId,
          ref.read(brouillonsPointProvider)[envoi.seanceId] ??
              envoi.versBrouillon(),
        );
      }
      if (!_encore(rayon)) return const EnvoiGarde();
      _retirer(rayon, envoi, coffre: rendu);
      rethrow;
    } on Object catch (erreur) {
      journalDev('cahier garde, envoi rate : ${erreur.runtimeType}');
      return const EnvoiGarde();
    }
  }

  /// Le serveur reconnait un envoi que [envoi] remplace : le meme identifiant
  /// rejoue ne s'ecrit pas deux fois, il se confirme.
  Future<bool> _unDAvantEstArrive(
    EnvoiCahier envoi,
    Future<PointSeance?> Function(String id, {required bool correction}) essai,
  ) async {
    for (final String id in envoi.avant.reversed) {
      try {
        await essai(id, correction: false);
        return true;
      } on EchecPointSeance catch (e) {
        if (e.refus != RefusPoint.dejaEnvoye) rethrow;
      }
    }
    return false;
  }

  void _retirer(RayonGarde? rayon, EnvoiCahier envoi, {bool coffre = true}) {
    _finis.add(envoi.id);
    if (state[envoi.seanceId]?.id != envoi.id) return;
    state = <String, EnvoiCahier>{...state}..remove(envoi.seanceId);
    if (coffre) _effacer(rayon, envoi);
  }

  /// Efface [envoi] de l'appareil, et lui seul : la version plus recente d'un
  /// autre onglet est reprise ici.
  void _effacer(RayonGarde? rayon, EnvoiCahier envoi) {
    if (rayon == null) return;
    unawaited(
      rayon
          .effacerSi(
            envoi.seanceId,
            (Object? garde) =>
                EnvoiCahier.depuisJson(envoi.seanceId, garde)?.id == envoi.id,
          )
          .then((bool efface) async {
            if (!efface && _encore(rayon)) await _relire(rayon);
          }),
    );
  }

  /// Un essai pour chaque cahier garde, sauf les [EnvoiCahier.ancien]s, que la
  /// personne envoie elle-meme. Rend ce qui est parti et ce que le serveur a
  /// refuse ; s'arrete si le compte change.
  Future<({List<String> partis, List<(String, RefusPoint)> refuses})>
  reessayer() async {
    final RayonGarde? rayon = _rayon;
    await _relire(rayon);
    final List<String> partis = <String>[];
    final List<(String, RefusPoint)> refuses = <(String, RefusPoint)>[];
    for (final EnvoiCahier envoi
        in _encore(rayon) ? state.values.toList() : const <EnvoiCahier>[]) {
      if (!_encore(rayon)) break;
      if (envoi.ancien || state[envoi.seanceId]?.id != envoi.id) continue;
      // L'appareil n'avait pas pu l'ecrire : il a pu retrouver de la place.
      if (ref.read(pasGardesProvider).contains((
        RayonCahier.envois,
        envoi.seanceId,
      ))) {
        unawaited(rayon?.ecrire(envoi.seanceId, envoi.versJson()));
      }
      try {
        final SortEnvoi sort = await _essayer(envoi, seul: true);
        if (_encore(rayon) && sort is EnvoiRecu) partis.add(envoi.seanceId);
      } on EchecPointSeance catch (e) {
        if (_encore(rayon)) refuses.add((envoi.seanceId, e.refus));
      }
    }
    return (partis: partis, refuses: refuses);
  }

  /// La personne se deconnecte : plus rien ne s'ecrit sur l'appareil.
  Future<void> fermer() async => _rayon?.fermer();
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

/// L'avis « Ecrire le point » de cette seance : confirme, il ne le reclame
/// plus.
String cleAvisCahier(String seanceId) => 'cahier-$seanceId';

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

bool _aPartir(Ref ref) =>
    ref.read(envoisCahierProvider).values.any((EnvoiCahier e) => !e.ancien);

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
      await file.relire();
      if (!ref.mounted || !_aPartir(ref)) return;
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
      if (_aPartir(ref)) {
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
