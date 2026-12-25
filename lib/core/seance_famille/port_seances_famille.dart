import 'dart:async';

import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Comme partout ailleurs : le type d'une famille de providers n'est pas exporte
// par l'entree principale de Riverpod 3, il vit dans `misc.dart`.
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../capacites/capacite_indisponible.dart';
import '../domain/enums.dart';
import '../i18n/strings.g.dart' show LocaleSettings;
import '../planning/service_planning.dart';
import '../reseau/sondage_regulier.dart';
import '../session/session_controleur.dart' show sessionProvider;
import '../suivi/service_suivi.dart' show serviceSuiviProvider;
import '../tc_horloge/mon_horloge.dart' show monHorlogeProvider;
import '../tc_horloge/port_horloge_seance.dart';
import '../tc_horloge/session_clock_vm.dart';
import '../theme/app_delais.dart';
import 'seance_famille.dart';

/// Les seances du foyer, vues par la famille (contrat K2).
///
/// Un seul point d'entree pour l'Accueil, la Classe, l'Historique et
/// l'observation : quatre lectures separees finiraient par afficher quatre
/// etats differents de la meme seance.
abstract interface class PortSeancesFamille {
  /// La prochaine seance d'un eleve : celle qui se tient, sinon la premiere
  /// dont la fin prevue n'est pas passee. **Une seance annulee a venir reste
  /// la prochaine** : la famille doit apprendre qu'elle n'aura pas lieu.
  Future<SeanceFamille?> prochaine(String eleveId);

  /// La derniere seance passee d'un eleve, annulee ou non tenue comprise.
  Future<SeanceFamille?> derniere(String eleveId);

  /// Les seances du foyer, la plus recente d'abord, filtrees par eleve et par
  /// periode (debut compris dans la periode).
  Future<List<SeanceFamille>> historique({
    String? eleveId,
    DateTimeRange? periode,
  });

  /// Une seance precise. [eleveId] departage deux enfants du foyer inscrits a
  /// la meme seance ; sans lui, la premiere ligne lue est rendue.
  Future<SeanceFamille?> seance(String seanceId, {String? eleveId});

  /// Le planning date d'une classe.
  ///
  /// Leve `CapaciteIndisponible` tant que le serveur ne rend pas d'occurrences
  /// datees avec heures rendues : le client n'a aucune bibliotheque de fuseaux
  /// et n'invente aucune occurrence.
  Future<List<SeanceFamille>> planning({
    required String groupeId,
    required String eleveId,
    required DateTimeRange periode,
  });

  /// L'instant serveur (`maintenant_serveur()`).
  ///
  /// Leve `CapaciteIndisponible` quand aucune horloge serveur n'est branchee :
  /// **jamais `DateTime.now()` a sa place.**
  Future<DateTime> maintenantServeurUtc();

  /// La seance, relue a la cadence de l'implementation.
  ///
  /// **Un seul flux par seance, aucun minuteur dans un widget.** Une seance
  /// introuvable emet `SeanceIntrouvable` ; une lecture en echec emet son
  /// erreur, et la lecture suivante a lieu comme prevu.
  Stream<SeanceFamille> suivre(String seanceId, {String? eleveId});
}

/// La seance demandee n'est pas (ou plus) visible par l'appelant.
///
/// Ne dit pas pourquoi : une seance d'un autre foyer et une seance supprimee
/// se ressemblent volontairement (aucune fuite).
class SeanceIntrouvable implements Exception {
  /// Cree l'exception.
  const SeanceIntrouvable(this.seanceId);

  /// La seance demandee.
  final String seanceId;

  @override
  String toString() => 'SeanceIntrouvable($seanceId)';
}

/// La cadence de relecture d'une seance suivie.
///
/// Trente secondes, comme l'adaptateur d'horloge : un statut qui change
/// (annulation, ouverture) se voit en moins d'une demi-minute, et une seance
/// suivie coute deux lectures par minute.
const Duration cadenceSeanceFamille = Duration(seconds: 30);

/// Les statuts qui disent qu'une seance est derriere nous, quelle que soit
/// l'heure. Les annulations n'y sont pas : une annulation a venir est encore
/// « la prochaine », pour que la famille l'apprenne.
const Set<StatutSeance> _statutsClos = <StatutSeance>{
  StatutSeance.terminee,
  StatutSeance.enseignantAbsent,
  StatutSeance.eleveAbsent,
  StatutSeance.incidentTechnique,
};

/// La seance famille d'une ligne de `mes_seances_v`, sans horloge serveur.
///
/// La Classe ([SeanceFamille.groupeId]) suit la seance jusqu'au billet : sans
/// elle, l'enfant qui entre depuis l'appareil du parent perd la page retenue et
/// le depassement regle de sa Classe.
SeanceFamille seanceFamilleDepuis(Seance seance) => SeanceFamille(
  seanceId: seance.id,
  eleveId: seance.eleveId,
  groupeId: seance.groupeId,
  debutUtc: seance.debut.toUtc(),
  finPrevueUtc: seance.fin.toUtc(),
  statutServeur: seance.statut,
  enseignant: EnseignantSeance(
    prenom: seance.enseignantPrenom,
    titre: seance.enseignantTitre,
    pays: seance.enseignantPays,
  ),
  minutesInterruption: seance.minutesInterruption,
  numero: seance.numero,
  classePublic: seance.classePublic,
  classeGenre: seance.classeGenre,
  motifAnnulation: seance.motifAnnulation,
);

/// La meme seance, avec la fenetre et les heures rendues par l'horloge
/// serveur (`horloge_seance()`).
///
/// La fenetre se deduit de `joinOpensAtUtc` rendu par le serveur, jamais d'une
/// constante client (`pre_vol.dart`, `billet_salle.dart`). Une horloge absente
/// ou incoherente (ouverture apres le debut) laisse la seance inchangee :
/// mieux vaut un horaire incertain qu'une salle annoncee ouverte a tort.
SeanceFamille avecHorlogeServeur(
  SeanceFamille seance,
  SessionClockVM? horloge,
) {
  if (horloge == null) {
    return seance;
  }
  final Duration ouverture = horloge.debutUtc.difference(
    horloge.joinOpensAtUtc,
  );
  if (ouverture.isNegative || horloge.graceApresFin.isNegative) {
    return seance;
  }
  return SeanceFamille(
    seanceId: seance.seanceId,
    eleveId: seance.eleveId,
    groupeId: seance.groupeId,
    debutUtc: seance.debutUtc,
    finPrevueUtc: seance.finPrevueUtc,
    statutServeur: seance.statutServeur,
    fenetre: FenetreSeance(
      debutUtc: horloge.debutUtc,
      finPrevueUtc: horloge.finPrevueUtc,
      fenetreAcces: ouverture,
      graceApresFin: horloge.graceApresFin,
    ),
    heureFoyer: horloge.horlogeUtilisateur,
    // `SessionClockVM` rend deja `null` quand les deux fuseaux coincident.
    heureGroupe: horloge.horlogeContrepartie,
    enseignant: seance.enseignant,
    minutesInterruption: seance.minutesInterruption,
    numero: seance.numero,
    classePublic: seance.classePublic,
    classeGenre: seance.classeGenre,
    motifAnnulation: seance.motifAnnulation,
  );
}

/// La prochaine seance de [eleveId] parmi [seances], a l'instant [referenceUtc].
///
/// Pure. Une seance que le serveur declare en cours l'emporte sur l'heure ;
/// sinon la premiere, par debut, dont la fin prevue n'est pas passee et dont
/// le statut n'est pas clos.
SeanceFamille? prochaineParmi(
  Iterable<SeanceFamille> seances, {
  required String eleveId,
  required DateTime referenceUtc,
}) {
  final List<SeanceFamille> retenues =
      seances
          .where(
            (SeanceFamille s) =>
                s.eleveId == eleveId && !_statutsClos.contains(s.statutServeur),
          )
          .toList()
        ..sort(
          (SeanceFamille a, SeanceFamille b) =>
              a.debutUtc.compareTo(b.debutUtc),
        );
  for (final SeanceFamille s in retenues) {
    if (s.statutServeur == StatutSeance.enCours) {
      return s;
    }
  }
  final DateTime reference = referenceUtc.toUtc();
  for (final SeanceFamille s in retenues) {
    if (reference.isBefore(s.finPrevueUtc)) {
      return s;
    }
  }
  return null;
}

/// La derniere seance passee de [eleveId] parmi [seances].
///
/// Pure. Passee : statut clos, ou fin prevue atteinte sans que le serveur la
/// declare encore en cours. Les annulations passees comptent : la famille voit
/// que la derniere seance n'a pas eu lieu.
SeanceFamille? derniereParmi(
  Iterable<SeanceFamille> seances, {
  required String eleveId,
  required DateTime referenceUtc,
}) {
  final DateTime reference = referenceUtc.toUtc();
  SeanceFamille? retenue;
  for (final SeanceFamille s in seances) {
    if (s.eleveId != eleveId) {
      continue;
    }
    final bool passee =
        _statutsClos.contains(s.statutServeur) ||
        (s.statutServeur != StatutSeance.enCours &&
            !reference.isBefore(s.finPrevueUtc));
    if (passee && (retenue == null || s.debutUtc.isAfter(retenue.debutUtc))) {
      retenue = s;
    }
  }
  return retenue;
}

/// L'horloge d'une seance, avec les heures pour lesquelles elle a ete demandee.
typedef _HorlogeLue = ({
  DateTime debutUtc,
  DateTime finUtc,
  Object pourQui,
  DateTime demandeeLe,
  Future<SessionClockVM?> horloge,
});

/// L'adaptateur reel, sur les sources existantes.
///
/// - Les seances : `mes_seances_v` par `ServicePlanning.seances()`, relue a
/// chaque appel (une ligne illisible est ecartee par `Seance.lire`).
/// - L'horloge serveur (`horloge_seance()`, `maintenant_serveur()`) :
/// **optionnelle**. Sans elle, [maintenantServeurUtc] leve
/// `CapaciteIndisponible` et chaque seance est rendue sans fenetre ni heure
/// rendue, donc en `horaireIncertain`. Jamais le double de demonstration a la
/// place.
/// - [horlogeAppareilUtc] ne sert qu'a **choisir** la prochaine et la derniere
/// seance quand l'horloge serveur manque ; il ne decide d'aucun etat affiche.
///
/// La presence ne passe pas par ici : un bloc qui l'affiche lit
/// `presenceSeanceProvider(seanceId)` et la table d'affichage unique de
/// `LignePresence`.
class SeancesFamilleDepuisPlanning implements PortSeancesFamille {
  /// Cree l'adaptateur.
  SeancesFamilleDepuisPlanning({
    required this._lireSeances,
    required this._horlogeAppareilUtc,
    this._lireHistorique,
    this._lireMaintenantServeur,
    this._lireHorloge,
    this._pourQui,
    this.cadence = cadenceSeanceFamille,
  });

  final Future<List<Seance>> Function() _lireSeances;
  final DateTime Function() _horlogeAppareilUtc;

  /// Les seances les plus recentes d'abord, au-dela de la fenetre de
  /// [_lireSeances] ; sans elle, la fenetre seule.
  final Future<List<Seance>> Function()? _lireHistorique;
  final Future<DateTime> Function()? _lireMaintenantServeur;
  final Future<SessionClockVM?> Function(String seanceId)? _lireHorloge;

  /// Pour qui l'horloge d'une seance est rendue : le compte, son fuseau et la
  /// langue (ses heures et ses dates en dependent). `null`, ou une lecture qui
  /// rend `null` : aucune horloge n'est gardee.
  final Object? Function()? _pourQui;

  /// La cadence de [suivre]. Decidee ici, jamais par un widget.
  final Duration cadence;

  /// Le passe recent et tout le futur.
  Future<List<SeanceFamille>> _toutes() async => <SeanceFamille>[
    for (final Seance s in await _lireSeances()) seanceFamilleDepuis(s),
  ];

  /// Les seances plus anciennes, sans celles de [deja].
  Future<List<SeanceFamille>> _plusAnciennes(List<SeanceFamille> deja) async {
    final Future<List<Seance>> Function()? lire = _lireHistorique;
    if (lire == null) return const <SeanceFamille>[];
    final Set<(String, String)> connues = <(String, String)>{
      for (final SeanceFamille s in deja) (s.seanceId, s.eleveId),
    };
    return <SeanceFamille>[
      for (final Seance s in await lire())
        if (!connues.contains((s.id, s.eleveId))) seanceFamilleDepuis(s),
    ];
  }

  Future<SeanceFamille> _avecHorloge(SeanceFamille seance) async {
    final Future<SessionClockVM?> Function(String)? lire = _lireHorloge;
    if (lire == null) {
      return seance;
    }
    try {
      return avecHorlogeServeur(seance, await _horlogeGardee(seance, lire));
    } on Object {
      // L'horloge manque : la seance se montre quand meme, sans fenetre.
      return seance;
    }
  }

  /// Les horloges lues, par seance : la prochaine et la derniere, relues a
  /// chaque signal, ne redemandent rien tant que la seance garde ses heures.
  final Map<String, _HorlogeLue> _horloges = <String, _HorlogeLue>{};

  Future<SessionClockVM?> _horlogeGardee(
    SeanceFamille seance,
    Future<SessionClockVM?> Function(String) lire,
  ) {
    final Object? pourQui = _pourQui?.call();
    if (pourQui == null) return lire(seance.seanceId);
    final DateTime maintenant = _horlogeAppareilUtc();
    final _HorlogeLue? lue = _horloges[seance.seanceId];
    if (lue != null &&
        lue.pourQui == pourQui &&
        lue.debutUtc == seance.debutUtc &&
        lue.finUtc == seance.finPrevueUtc &&
        maintenant.difference(lue.demandeeLe).abs() <
            AppDelais.horlogeSeanceGardee) {
      return lue.horloge;
    }
    final Future<SessionClockVM?> horloge = lire(seance.seanceId);
    final _HorlogeLue neuve = (
      debutUtc: seance.debutUtc,
      finUtc: seance.finPrevueUtc,
      pourQui: pourQui,
      demandeeLe: maintenant,
      horloge: horloge,
    );
    _horloges[seance.seanceId] = neuve;
    void oublier() {
      if (_horloges[seance.seanceId] == neuve) {
        _horloges.remove(seance.seanceId);
      }
    }

    // Rien n'est garde d'un echec ni d'une reponse vide.
    horloge.then((SessionClockVM? h) {
      if (h == null) oublier();
    }, onError: (Object _) => oublier());
    return horloge;
  }

  /// La reference de choix : l'horloge serveur si elle repond, sinon celle de
  /// l'appareil. Elle ne sert qu'a choisir une ligne, jamais a dire un etat.
  Future<DateTime> _reference() async {
    if (_lireMaintenantServeur != null) {
      try {
        return (await maintenantServeurUtc()).toUtc();
      } on Object {
        // Le choix de la prochaine seance ne doit pas tomber avec l'horloge :
        // l'etat affiche, lui, restera `horaireIncertain`.
      }
    }
    return _horlogeAppareilUtc().toUtc();
  }

  @override
  Future<SeanceFamille?> prochaine(String eleveId) async {
    // Ensemble, pour ne pas attendre l'heure apres les seances.
    final Future<DateTime> reference = _reference();
    final SeanceFamille? retenue = prochaineParmi(
      await _toutes(),
      eleveId: eleveId,
      referenceUtc: await reference,
    );
    return retenue == null ? null : _avecHorloge(retenue);
  }

  @override
  Future<SeanceFamille?> derniere(String eleveId) async {
    final Future<DateTime> heure = _reference();
    final List<SeanceFamille> recentes = await _toutes();
    final DateTime reference = await heure;
    // Un eleve en pause depuis longtemps garde sa derniere seance.
    final SeanceFamille? retenue =
        derniereParmi(recentes, eleveId: eleveId, referenceUtc: reference) ??
        derniereParmi(
          await _plusAnciennes(recentes),
          eleveId: eleveId,
          referenceUtc: reference,
        );
    return retenue == null ? null : _avecHorloge(retenue);
  }

  @override
  Future<List<SeanceFamille>> historique({
    String? eleveId,
    DateTimeRange? periode,
  }) async {
    final DateTime? debut = periode?.start.toUtc();
    final DateTime? fin = periode?.end.toUtc();
    // ponytail: aucune horloge par ligne d'historique (une requete par seance
    // ferait N appels) ; une seance passee se lit par son statut. Plafond :
    // une ligne sans statut clos reste `horaireIncertain` ; relever alors
    // l'horloge de la seule seance ouverte en detail, via [seance].
    final List<SeanceFamille> recentes = await _toutes();
    return <SeanceFamille>[...recentes, ...await _plusAnciennes(recentes)]
        .where(
          (SeanceFamille s) =>
              (eleveId == null || s.eleveId == eleveId) &&
              (debut == null || !s.debutUtc.isBefore(debut)) &&
              (fin == null || !s.debutUtc.isAfter(fin)),
        )
        .toList()
      ..sort(
        (SeanceFamille a, SeanceFamille b) => b.debutUtc.compareTo(a.debutUtc),
      );
  }

  @override
  Future<SeanceFamille?> seance(String seanceId, {String? eleveId}) async {
    SeanceFamille? dans(List<SeanceFamille> lues) {
      for (final SeanceFamille s in lues) {
        if (s.seanceId == seanceId &&
            (eleveId == null || s.eleveId == eleveId)) {
          return s;
        }
      }
      return null;
    }

    final List<SeanceFamille> recentes = await _toutes();
    final SeanceFamille? trouvee =
        dans(recentes) ?? dans(await _plusAnciennes(recentes));
    return trouvee == null ? null : _avecHorloge(trouvee);
  }

  @override
  Future<List<SeanceFamille>> planning({
    required String groupeId,
    required String eleveId,
    required DateTimeRange periode,
  }) => Future<List<SeanceFamille>>.error(
    const CapaciteIndisponible('DB-CRS-03'),
  );

  /// La lecture de l'heure en cours : les profils d'un foyer, lus ensemble, la
  /// partagent.
  Future<DateTime>? _heureEnVol;

  @override
  Future<DateTime> maintenantServeurUtc() =>
      _heureEnVol ??= _lireHeure().whenComplete(() => _heureEnVol = null);

  Future<DateTime> _lireHeure() async {
    final Future<DateTime> Function()? lire = _lireMaintenantServeur;
    if (lire == null) throw const CapaciteIndisponible('DB-TRV-07');
    return lire();
  }

  @override
  Stream<SeanceFamille> suivre(String seanceId, {String? eleveId}) {
    // Une minuterie annulable, et non une boucle `async*` qui attend : le
    // defaut a deja ete mesure sur la presence (`service_presence.dart`), ou un
    // `Future.delayed` continuait de courir apres la sortie d'ecran.
    final StreamController<SeanceFamille> sortie =
        StreamController<SeanceFamille>();
    SondageRegulier? sondage;

    Future<bool> lire() async {
      try {
        final SeanceFamille? lue = await seance(seanceId, eleveId: eleveId);
        if (sortie.isClosed) {
          return true;
        }
        if (lue == null) {
          sortie.addError(SeanceIntrouvable(seanceId));
        } else {
          sortie.add(lue);
        }
        return true;
      } on Object catch (erreur, pile) {
        if (!sortie.isClosed) {
          sortie.addError(erreur, pile);
        }
        return false;
      }
    }

    sortie
      ..onListen = () {
        // Decalage au hasard et recul apres echec, cadence moyenne inchangee
        // (`SondageRegulier`).
        sondage = SondageRegulier(cadence: cadence, lire: lire)..demarrer();
      }
      ..onCancel = () {
        sondage?.arreter();
        return sortie.close();
      };
    return sortie.stream;
  }
}

/// Le port des seances employe par l'application.
///
/// L'heure et la fenetre d'une seance viennent du serveur
/// ([portHorlogeSeanceProvider]), lues au moment de l'appel, et attendues au
/// plus [AppDelais.heureServeurMax] : une heure qui tarde vaut une heure
/// absente, elle ne retient ni l'accueil ni l'attente de la salle. Une reponse
/// tardive ne peut que retarder l'heure lue, jamais l'avancer.
final Provider<PortSeancesFamille> portSeancesFamilleProvider =
    Provider<PortSeancesFamille>((Ref ref) {
      final ServicePlanning planning = ref.watch(servicePlanningProvider);
      return SeancesFamilleDepuisPlanning(
        lireSeances: planning.seances,
        lireHistorique: () => ref.read(serviceSuiviProvider).seances(),
        horlogeAppareilUtc: () => DateTime.now().toUtc(),
        lireMaintenantServeur: () => ref
            .read(portHorlogeSeanceProvider)
            .maintenantServeurUtc()
            .timeout(AppDelais.heureServeurMax),
        lireHorloge: (String seanceId) => ref
            .read(portHorlogeSeanceProvider)
            .horlogeDe(groupeId: '', sessionId: seanceId)
            .timeout(AppDelais.heureServeurMax),
        pourQui: () {
          try {
            return (
              ref.read(sessionProvider).profileId,
              ref.read(monHorlogeProvider).value?.moi?.fuseau,
              LocaleSettings.currentLocale,
            );
          } on Object {
            return null;
          }
        },
      );
    });

/// La prochaine seance d'un eleve, par `eleveId`.
final FutureProviderFamily<SeanceFamille?, String> prochaineSeanceProvider =
    FutureProvider.family<SeanceFamille?, String>(
      (Ref ref, String eleveId) =>
          ref.watch(portSeancesFamilleProvider).prochaine(eleveId),
    );

/// La derniere seance passee d'un eleve, par `eleveId`.
final FutureProviderFamily<SeanceFamille?, String> derniereSeanceProvider =
    FutureProvider.family<SeanceFamille?, String>(
      (Ref ref, String eleveId) =>
          ref.watch(portSeancesFamilleProvider).derniere(eleveId),
    );
