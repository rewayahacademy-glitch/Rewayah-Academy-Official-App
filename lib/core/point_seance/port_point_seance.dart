// Le contrat du point de fin de seance et de l'historique des seances. Tout est
// decide par le serveur (migration 20261211294000) : qui est present, qui est
// tire, la page ou la classe s'est arretee, ce qui est acquis ou a renforcer,
// le delai de correction. L'ecran ne calcule rien.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import '../enseignant/modeles_enseignant.dart' show CahierEnRetard;
import '../enseignant/service_enseignant.dart'
    show cahiersEnRetardProvider, seancesEnseignantProvider;
import '../passage/passage.dart';
import '../presence/service_presence.dart' show CorrigePar;
import '../session/session_controleur.dart';
import '../session/session_state.dart';
import 'lectures_cahier.dart';
import 'passage_cahier.dart';

/// La reponse de l'enseignant pour un eleve present.
enum ReponsePoint {
  /// Le defaut d'un present : aucun toucher.
  aSuivi('a_suivi'),

  /// Le toucher de l'enseignant.
  aRenforcer('a_renforcer'),

  /// Reserve a l'eleve tire.
  acquis('acquis'),

  /// La sortie honnete pour l'eleve tire : « Pas eu le temps de l'ecouter ».
  pasEcoute('pas_ecoute');

  const ReponsePoint(this.code);

  /// Le code du serveur.
  final String code;

  /// La reponse de code [code], ou nulle.
  static ReponsePoint? depuis(Object? code) {
    for (final ReponsePoint r in values) {
      if (r.code == code) return r;
    }
    return null;
  }
}

/// La presence mesuree par le serveur.
enum PresencePoint {
  /// Present pour au moins la moitie du cours.
  presente,

  /// Present en partie.
  partielle,

  /// Aucune connexion.
  absente,

  /// Absence excusee par la direction.
  excusee,

  /// Pas encore connue : jamais une absence.
  inconnue;

  /// La presence de code [code].
  static PresencePoint depuis(Object? code) => switch (code) {
    'presente' => presente,
    'partielle' => partielle,
    'absente' => absente,
    'excusee' => excusee,
    _ => inconnue,
  };
}

/// Un eleve present, sur la page du point.
@immutable
class ElevePoint {
  /// Cree la ligne.
  const ElevePoint({
    required this.eleveId,
    required this.prenom,
    required this.tire,
    this.etape,
    this.reponse,
    this.passages = const <PassageCahier>[],
    this.remarques = const <RemarquePoint>{},
    this.dernier,
    this.propose,
    this.enPartie = false,
  });

  /// Lit la ligne du serveur, ou `null`.
  static ElevePoint? depuis(Object? e, {bool enPartie = false}) {
    if (e is! Map || e['student_id'] is! String) return null;
    return ElevePoint(
      eleveId: e['student_id'] as String,
      prenom: e['prenom'] as String? ?? '',
      etape: e['etape'] as String?,
      tire: e['tire'] == true,
      reponse: enPartie
          ? ReponsePoint.aSuivi
          : ReponsePoint.depuis(e['reponse']),
      passages: PassageCahier.liste(e['passages']),
      remarques: RemarquePoint.liste(e['remarques']),
      dernier: Passage.depuis(e['dernier']),
      propose: PropositionPassage.depuis(e['propose']),
      enPartie: enPartie,
    );
  }

  /// Ses passages, tels que le serveur les a.
  final List<PassageCahier> passages;

  /// Ce qui est a renforcer, tel que le serveur l'a.
  final Set<RemarquePoint> remarques;

  /// Ou il s'etait arrete la fois d'avant.
  final Passage? dernier;

  /// Ce que le serveur propose tant que rien n'est envoye.
  final PropositionPassage? propose;

  /// Arrive tard ou parti tot : sa carte vient si l'enseignant l'ajoute.
  final bool enPartie;

  /// L'eleve.
  final String eleveId;

  /// Son prenom.
  final String prenom;

  /// Le nom de son etape, ou nul.
  final String? etape;

  /// C'est l'eleve tire : il n'a pas de defaut.
  final bool tire;

  /// La reponse en vigueur ; nulle pour l'eleve tire avant l'envoi.
  final ReponsePoint? reponse;
}

/// Un eleve de la seance qui ne figure pas au point (absent, present en
/// partie).
@immutable
class EleveHorsPoint {
  /// Cree la ligne.
  const EleveHorsPoint({
    required this.prenom,
    required this.presence,
    this.eleveId,
  });

  /// L'eleve.
  final String? eleveId;

  /// Son prenom.
  final String prenom;

  /// Sa presence mesuree.
  final PresencePoint presence;
}

/// La page du point de fin de seance, telle que le serveur la rend.
@immutable
class PointSeance {
  /// Cree la page.
  const PointSeance({
    required this.seanceId,
    required this.classe,
    required this.debut,
    required this.tenue,
    required this.envoye,
    required this.peutEnvoyer,
    required this.eleves,
    this.aAjouter = const <ElevePoint>[],
    this.horsPoint = const <EleveHorsPoint>[],
    this.envoyeLe,
    this.modifiableJusqua,
    this.note,
    this.pageArret,
    this.pageSalle = false,
    this.pageDepart,
    this.lecture,
  });

  /// La seance.
  final String seanceId;

  /// Le nom de la Classe.
  final String classe;

  /// Le debut de la seance.
  final DateTime debut;

  /// La seance est tenue : le point peut se faire.
  final bool tenue;

  /// Le point est deja envoye.
  final bool envoye;

  /// La personne connectee peut envoyer ou corriger (decide par le serveur).
  final bool peutEnvoyer;

  /// Les presents, l'eleve tire en tete.
  final List<ElevePoint> eleves;

  /// Les presents en partie que l'enseignant peut ajouter s'il les a ecoutes.
  final List<ElevePoint> aAjouter;

  /// Les absents et les presents en partie.
  final List<EleveHorsPoint> horsPoint;

  /// L'instant du premier envoi ; nul tant que le point n'est pas envoye.
  final DateTime? envoyeLe;

  /// La fin du delai de correction d'un point envoye.
  final DateTime? modifiableJusqua;

  /// La note facultative (enseignant et direction).
  final String? note;

  /// La page du Coran ou la classe s'est arretee : celle du point, ou, avant
  /// l'envoi, celle que la salle a notee pendant la seance ; nulle sinon.
  final int? pageArret;

  /// Vrai quand [pageArret] vient de la salle (pas encore du point).
  final bool pageSalle;

  /// La page d'arret du point precedent de la classe : le debut de ce qui a
  /// ete vu.
  final int? pageDepart;

  /// La reponse du serveur, telle quelle : ce que l'appareil garde pour
  /// rouvrir la page sans reseau.
  final Object? lecture;

  /// Lit la reponse du serveur ; nulle si elle n'a pas la forme attendue.
  static PointSeance? depuisLecture(Object? lecture) {
    if (lecture is! Map) return null;
    final DateTime? debut = DateTime.tryParse('${lecture['debut']}');
    final Object? id = lecture['session_id'];
    if (debut == null || id is! String) return null;
    return PointSeance(
      lecture: lecture,
      seanceId: id,
      classe: lecture['classe'] as String? ?? '',
      debut: debut.toLocal(),
      tenue: lecture['tenue'] == true,
      envoye: lecture['envoye'] == true,
      peutEnvoyer: lecture['peut_envoyer'] == true,
      envoyeLe: DateTime.tryParse('${lecture['envoye_le']}')?.toLocal(),
      modifiableJusqua: DateTime.tryParse('${lecture['modifiable_jusqua']}')
          ?.toLocal(),
      note: lecture['note'] as String?,
      pageArret: (lecture['page_arret'] as num?)?.toInt(),
      pageSalle: lecture['page_salle'] == true,
      pageDepart: (lecture['page_depart'] as num?)?.toInt(),
      eleves: <ElevePoint>[
        for (final Object? e in lecture['eleves'] as List<Object?>? ?? const [])
          ?ElevePoint.depuis(e),
      ],
      aAjouter: <ElevePoint>[
        for (final Object? e
            in lecture['a_ajouter'] as List<Object?>? ?? const [])
          ?ElevePoint.depuis(e, enPartie: true),
      ],
      horsPoint: <EleveHorsPoint>[
        for (final Object? e
            in lecture['hors_point'] as List<Object?>? ?? const [])
          if (e is Map)
            EleveHorsPoint(
              eleveId: e['student_id'] as String?,
              prenom: e['prenom'] as String? ?? '',
              presence: PresencePoint.depuis(e['presence']),
            ),
      ],
    );
  }
}

/// Une seance tenue qui attend son point.
@immutable
class PointAFaire {
  /// Cree la ligne.
  const PointAFaire({
    required this.seanceId,
    required this.classe,
    required this.debut,
    this.groupeId,
  });

  /// La seance.
  final String seanceId;

  /// La Classe, ou nul.
  final String? groupeId;

  /// Le nom de la Classe.
  final String classe;

  /// Le debut de la seance.
  final DateTime debut;
}

/// Ou en est le point de fin de seance d'une seance.
enum EtatPoint {
  /// La seance n'attend aucun point (commencee avant la date de depart de la
  /// regle) : son cahier garde la regle d'avant.
  horsRegle,

  /// Des eleves etaient presents et le point manque : il retient la paie.
  aEcrire,

  /// Le point est envoye.
  envoye,

  /// Personne n'etait present : pas de point a faire, le cahier reste du.
  sansPresent,

  /// La regle s'applique, mais le serveur n'a pas encore rendu l'etat de cette
  /// seance (cours qui vient de finir, lecture en echec).
  inconnu;

  /// L'etat de code [code] du serveur ; un code inconnu reste [inconnu].
  static EtatPoint depuis(Object? code) => switch (code) {
    'a_ecrire' => aEcrire,
    'envoye' => envoye,
    'sans_present' => sansPresent,
    _ => inconnu,
  };
}

/// L'etat du point de chaque seance recente de l'enseignant, et la date de
/// depart de la regle, telle que le reglage la porte.
@immutable
class EtatsPoints {
  /// Cree la lecture.
  const EtatsPoints({
    this.debut,
    this.seances = const <String, EtatPoint>{},
    this.lue = true,
  });

  /// La lecture a echoue ou n'est pas arrivee : la regle est inconnue.
  static const EtatsPoints illisible = EtatsPoints(lue: false);

  /// Une seance commencee avant n'attend aucun point ; nul : aucune regle.
  final DateTime? debut;

  /// L'etat des seances tenues, par identifiant.
  final Map<String, EtatPoint> seances;

  /// Faux quand la regle n'a pas pu etre lue.
  final bool lue;

  /// L'etat de la seance [seanceId], commencee a [debutSeance].
  EtatPoint pour(String seanceId, DateTime debutSeance) {
    final EtatPoint? connu = seances[seanceId];
    if (connu != null) return connu;
    if (!lue) return EtatPoint.inconnu;
    final DateTime? d = debut;
    return d == null || debutSeance.isBefore(d)
        ? EtatPoint.horsRegle
        : EtatPoint.inconnu;
  }

  /// Le meme etat, ou les seances de [recus] ont leur point.
  EtatsPoints avec(Set<String> recus) => recus.isEmpty
      ? this
      : EtatsPoints(
          debut: debut,
          lue: lue,
          seances: <String, EtatPoint>{
            ...seances,
            for (final String s in recus) s: EtatPoint.envoye,
          },
        );

  /// Lit la reponse de `mes_etats_points_seance()`.
  static EtatsPoints depuisLecture(Object? lecture) {
    if (lecture is! Map) return illisible;
    final Object? seances = lecture['seances'];
    return EtatsPoints(
      debut: DateTime.tryParse('${lecture['debut']}'),
      seances: <String, EtatPoint>{
        if (seances is Map)
          for (final MapEntry<Object?, Object?> e in seances.entries)
            '${e.key}': EtatPoint.depuis(e.value),
      },
    );
  }
}

/// Pourquoi le serveur a refuse un envoi. Chaque cas a sa phrase, qui dit quoi
/// faire.
enum RefusPoint {
  /// L'eleve tire n'a pas de reponse.
  eleveTireSansReponse,

  /// Le delai de correction est passe.
  delaiDepasse,

  /// La seance n'est pas encore tenue.
  seanceNonTenue,

  /// La liste des presents a change depuis l'ouverture de la page.
  presentsChanges,

  /// Personne n'etait present.
  aucunPresent,

  /// La page d'arret n'est pas une page du Coran (1 a 604).
  pageHorsCoran,

  /// La personne connectee n'est pas l'enseignant de la seance.
  refuse,

  /// Un autre appareil a deja envoye ce point : rien n'est recouvert.
  dejaEnvoye,

  /// Le serveur a refuse pour une raison que l'application ne connait pas :
  /// reessayer seul ne servirait a rien.
  autre,

  /// Le serveur n'a pas repondu.
  reseau,
}

/// Un envoi refuse.
class EchecPointSeance implements Exception {
  /// Cree l'echec.
  const EchecPointSeance(this.refus);

  /// Le motif.
  final RefusPoint refus;

  @override
  String toString() => 'EchecPointSeance(${refus.name})';
}

/// Le travail que le serveur deduit du dernier point.
enum TravailPoint {
  /// Relire ce qui a ete vu.
  relire,

  /// Le travail cible, apres un « A renforcer ».
  cible;

  /// Le travail de code [code], ou nul.
  static TravailPoint? depuis(Object? code) => switch (code) {
    'relire' => relire,
    'cible' => cible,
    _ => null,
  };
}

/// Une seance passee d'un eleve, ecrite par le systeme.
@immutable
class SeancePassee {
  /// Cree la ligne.
  const SeancePassee({
    required this.seanceId,
    required this.debut,
    required this.presence,
    this.reponse,
    this.travail,
    this.tire = false,
    this.note,
    this.pageArret,
    this.phrases = const <String>[],
    this.retardMinutes,
    this.minutesConnectees,
    this.corrigePar,
    this.passages = const <PassageCahier>[],
    this.remarques = const <RemarquePoint>{},
    this.aRattraper,
  });

  /// Ses passages de ce cours, la lecon puis une revision.
  final List<PassageCahier> passages;

  /// Ce qui est a renforcer.
  final Set<RemarquePoint> remarques;

  /// La lecon de la classe, quand il n'a pas suivi ce cours en entier.
  final PassageCahier? aRattraper;

  /// Qui a corrige la presence a la main ; nul quand elle est mesuree.
  final CorrigePar? corrigePar;

  /// Les minutes de retard a l'entree (calcul serveur), nulles sans retard.
  final int? retardMinutes;

  /// Les minutes de connexion mesurees.
  final int? minutesConnectees;

  /// Ce que l'enseignant a ecrit a la classe ce jour-la, dans l'ordre.
  final List<String> phrases;

  /// La seance.
  final String seanceId;

  /// La page ou la classe s'est arretee ce jour-la, ou nulle.
  final int? pageArret;

  /// Son debut.
  final DateTime debut;

  /// La presence mesuree.
  final PresencePoint presence;

  /// La reponse du point ; nulle sans point, ou pour un absent.
  final ReponsePoint? reponse;

  /// Le travail qui en decoule.
  final TravailPoint? travail;

  /// L'eleve etait tire (enseignant et direction seulement).
  final bool tire;

  /// La note de l'enseignant (enseignant et direction seulement).
  final String? note;
}

/// L'historique des seances d'un eleve et ce que le serveur en deduit.
@immutable
class HistoriqueSeances {
  /// Cree l'historique.
  const HistoriqueSeances({
    required this.seances,
    this.etape,
    this.points = 0,
    this.acquis = 0,
    this.aRenforcer = false,
    this.aRenforcerDepuis,
    this.travail,
    this.deuxDeSuite = false,
  });

  /// Les seances, la plus recente d'abord.
  final List<SeancePassee> seances;

  /// Le nom de l'etape en cours.
  final String? etape;

  /// Le nombre de points de fin de seance sur l'etape en cours.
  final int points;

  /// Le nombre d'observations « Acquis » retenues par le serveur.
  final int acquis;

  /// Le dernier point de l'eleve dit « A renforcer ».
  final bool aRenforcer;

  /// Le cours ou ce « A renforcer » a ete note.
  final DateTime? aRenforcerDepuis;

  /// Le travail avant le prochain cours.
  final TravailPoint? travail;

  /// Deux « A renforcer » de suite (enseignant et direction seulement).
  final bool deuxDeSuite;

  /// Lit la reponse du serveur ; nulle si elle n'a pas la forme attendue.
  static HistoriqueSeances? depuisLecture(Object? lecture) {
    if (lecture is! Map) return null;
    final Object? s = lecture['synthese'];
    final Map<Object?, Object?> synthese = s is Map ? s : const {};
    return HistoriqueSeances(
      etape: synthese['etape'] as String?,
      points: (synthese['points'] as num?)?.toInt() ?? 0,
      acquis: (synthese['acquis'] as num?)?.toInt() ?? 0,
      aRenforcer: synthese['a_renforcer'] == true,
      aRenforcerDepuis: DateTime.tryParse('${synthese['a_renforcer_depuis']}')
          ?.toLocal(),
      travail: TravailPoint.depuis(synthese['travail']),
      deuxDeSuite: synthese['deux_de_suite'] == true,
      seances: <SeancePassee>[
        for (final Object? e
            in lecture['seances'] as List<Object?>? ?? const [])
          if (e is Map && DateTime.tryParse('${e['debut']}') != null)
            SeancePassee(
              seanceId: '${e['session_id']}',
              debut: DateTime.parse('${e['debut']}').toLocal(),
              presence: PresencePoint.depuis(e['presence']),
              reponse: ReponsePoint.depuis(e['reponse']),
              travail: TravailPoint.depuis(e['travail']),
              tire: e['tire'] == true,
              note: e['note'] as String?,
              pageArret: (e['page_arret'] as num?)?.toInt(),
              phrases: <String>[
                for (final Object? f
                    in e['phrases'] as List<Object?>? ?? const <Object?>[])
                  '$f',
              ],
              retardMinutes: (e['retard_minutes'] as num?)?.toInt(),
              minutesConnectees: (e['minutes_connectees'] as num?)?.toInt(),
              corrigePar: CorrigePar.depuis(e['corrige_par']),
              passages: passagesComplets(PassageCahier.liste(e['passages'])),
              remarques: RemarquePoint.liste(e['remarques']),
              aRattraper: PassageCahier.depuis(e['a_rattraper']),
            ),
      ],
    );
  }
}

/// Le point de fin de seance et l'historique des seances.
abstract interface class PortPointSeance {
  /// La page du point de [seanceId]. Une panne passagere leve
  /// [RefusPoint.reseau].
  Future<PointSeance?> lire(String seanceId);

  /// Envoie le point (ou le corrige pendant le delai), avec la page ou la
  /// classe s'est arretee ([pageArret], nulle hors du mushaf). Leve
  /// [EchecPointSeance] quand le serveur refuse. [envoiId], le meme a chaque
  /// nouvel essai : le serveur ne compte l'envoi qu'une fois. [correction] : la
  /// personne corrige un point qu'elle sait envoye. [passages] et [remarques],
  /// par eleve ; un eleve qui n'y est pas garde les siens.
  Future<PointSeance?> envoyer(
    String seanceId,
    Map<String, ReponsePoint> reponses, {
    String? note,
    int? pageArret,
    String? envoiId,
    bool correction = false,
    Map<String, List<PassageCahier>> passages =
        const <String, List<PassageCahier>>{},
    Map<String, Set<RemarquePoint>> remarques =
        const <String, Set<RemarquePoint>>{},
  });

  /// Les seances tenues de l'enseignant qui attendent leur point.
  Future<List<PointAFaire>> aFaire();

  /// La date de depart de la regle et l'etat du point des seances recentes.
  Future<EtatsPoints> etats();

  /// L'historique des seances de [eleveId].
  Future<HistoriqueSeances?> historique(String eleveId);
}

/// Le port : absent tant que `main.dart` ne le pose pas.
final Provider<PortPointSeance?> portPointSeanceProvider =
    Provider<PortPointSeance?>((Ref _) => null);

/// La page du point d'une seance.
final FutureProviderFamily<PointSeance?, String> pointSeanceProvider =
    FutureProvider.family<PointSeance?, String>((Ref ref, String seanceId) {
      final PortPointSeance? port = ref.watch(portPointSeanceProvider);
      if (port == null) return Future<PointSeance?>.value();
      return lirePointGarde(ref, port, seanceId);
    }, retry: (int _, Object _) => null);

/// Les seances dont le serveur a confirme le point pendant cette ouverture. Un
/// point recu ne redevient jamais a ecrire : la seance quitte « A terminer »
/// tout de suite, meme si la relecture rate.
class PointsRecus extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.watch(sessionProvider.select((SessionState s) => s.profileId));
    return const <String>{};
  }

  /// Le serveur a recu le point de [seanceId].
  void retenir(String seanceId) => state = <String>{...state, seanceId};
}

/// Les points recus.
final NotifierProvider<PointsRecus, Set<String>> pointsRecusProvider =
    NotifierProvider<PointsRecus, Set<String>>(PointsRecus.new);

/// Les points de [lecture] qui restent a ecrire, sans ceux de [recus].
List<PointAFaire> pointsRestants(
  AsyncValue<List<PointAFaire>> lecture,
  Set<String> recus,
) => <PointAFaire>[
  for (final PointAFaire p in lecture.value ?? const <PointAFaire>[])
    if (!recus.contains(p.seanceId)) p,
];

/// Les cahiers de [lecture] ; tant qu'elle date d'avant (relecture en cours ou
/// ratee), sans ceux des seances de [recus].
List<CahierEnRetard> cahiersRestants(
  AsyncValue<List<CahierEnRetard>> lecture,
  Set<String> recus,
) => <CahierEnRetard>[
  for (final CahierEnRetard c in lecture.value ?? const <CahierEnRetard>[])
    if (!(lecture.isLoading || lecture.hasError) || !recus.contains(c.seanceId))
      c,
];

/// Les points a faire de l'enseignant connecte ; vide sans port.
final FutureProvider<List<PointAFaire>> pointsAFaireProvider =
    FutureProvider<List<PointAFaire>>((Ref ref) {
      final PortPointSeance? port = ref.watch(portPointSeanceProvider);
      if (port == null) {
        return Future<List<PointAFaire>>.value(const <PointAFaire>[]);
      }
      return port.aFaire();
    }, retry: (int _, Object _) => null);

/// L'etat du point des seances recentes de l'enseignant ; sans port, aucune
/// regle (la demonstration garde le cahier).
final FutureProvider<EtatsPoints> etatsPointsProvider =
    FutureProvider<EtatsPoints>((Ref ref) {
      final PortPointSeance? port = ref.watch(portPointSeanceProvider);
      if (port == null) return Future<EtatsPoints>.value(const EtatsPoints());
      return port.etats();
    }, retry: (int _, Object _) => null);

/// Relit tout ce qui depend du point d'une seance : la liste « A terminer »,
/// l'etat du bouton de l'accueil, les cahiers dont le point tient lieu et les
/// seances. [invalider] est `ref.invalidate`.
void relireApresPoint(void Function(ProviderOrFamily) invalider) {
  for (final ProviderOrFamily p in <ProviderOrFamily>[
    pointsAFaireProvider,
    etatsPointsProvider,
    cahiersEnRetardProvider,
    seancesEnseignantProvider,
  ]) {
    invalider(p);
  }
}

/// L'historique des seances d'un eleve ; `null` sans port.
final FutureProviderFamily<HistoriqueSeances?, String>
historiqueSeancesProvider = FutureProvider.family<HistoriqueSeances?, String>((
  Ref ref,
  String eleveId,
) {
  final PortPointSeance? port = ref.watch(portPointSeanceProvider);
  if (port == null) return Future<HistoriqueSeances?>.value();
  return port.historique(eleveId);
}, retry: (int _, Object _) => null);
