/// CY-E1 : ce que la direction lit et fait sur les demandes de creneaux.
///
/// Deux lectures des memes demandes : une par une
/// (`demandes_creneaux_direction`, les plus anciennes d'abord, curseur) et par
/// creneau compatible (`demandes_par_creneau_direction`). Rien n'est calcule
/// ici : l'etat du cycle, l'attente, le seuil, les enseignants possibles et les
/// places restantes viennent du serveur. Les gestes passent par [appelerGeste]
/// : capacite, motif, cle d'idempotence, reponse uniforme.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../communications/visibilite_onglet.dart';
import '../finance/montant.dart';
import '../fluidite/premier_contenu.dart';
import 'demandes_creneaux_supabase.dart';
import 'reponse_geste.dart';

/// L'etat d'une demande dans le cycle, lu du serveur.
enum EtatCycle {
  /// Envoyee, personne ne l'a encore prise.
  aTraiter('a_traiter'),

  /// Une personne de la direction la suit.
  priseEnCharge('prise_en_charge'),

  /// Un autre creneau a ete propose, la famille n'a pas encore repondu.
  contreProposee('contre_proposee'),

  /// Placee dans une classe.
  placee('placee'),

  /// Fermee (par la famille ou la direction), jamais effacee.
  fermee('fermee');

  const EtatCycle(this.sql);

  /// La valeur du serveur.
  final String sql;

  /// Lit la valeur du serveur ; inconnue : a traiter (le geste du serveur dira
  /// la verite).
  static EtatCycle depuisSql(Object? v) => EtatCycle.values.firstWhere(
    (EtatCycle e) => e.sql == v,
    orElse: () => EtatCycle.aTraiter,
  );
}

/// Le filtre d'etat de la lecture une par une (`p_etat`).
enum FiltreEtatDemandes {
  /// A traiter, toutes sources (la vue par defaut).
  aTraiter('a_traiter'),

  /// A traiter, avant la vitrine (« aucun horaire ne convenait ») : le serveur
  /// lit « a_traiter », l'ecran ne garde que cette origine.
  avantVitrine('a_traiter'),

  /// Prises en charge.
  priseEnCharge('prise_en_charge'),

  /// Un autre creneau propose.
  contreProposee('contre_proposee'),

  /// Toutes les demandes en cours.
  vivantes('vivantes'),

  /// Les cours individuels demandes, en cours.
  individuelles('individuelles'),

  /// Placees.
  placee('placee'),

  /// Fermees.
  fermee('fermee'),

  /// Toutes.
  toutes('toutes');

  const FiltreEtatDemandes(this.sql);

  /// La valeur envoyee au serveur.
  final String sql;
}

/// Un jour et une heure (jour ISO, 1 pour lundi).
@immutable
class JourHeure {
  /// Cree le jour et l'heure.
  const JourHeure({required this.jour, required this.heure, this.minute = 0});

  /// Le jour ISO.
  final int jour;

  /// L'heure, de 0 a 23.
  final int heure;

  /// Les minutes.
  final int minute;

  /// Lit une liste du serveur ; un element illisible est tu.
  static List<JourHeure> liste(Object? brut) => <JourHeure>[
    if (brut is List)
      for (final Object? x in brut)
        if (x is Map && x['jour'] is num && x['heure'] is num)
          JourHeure(
            jour: (x['jour'] as num).toInt(),
            heure: (x['heure'] as num).toInt(),
            minute: x['minute'] is num ? (x['minute'] as num).toInt() : 0,
          ),
  ];
}

/// Ce que la famille a lu en demandant un cours individuel.
@immutable
class CoursIndividuelDemande {
  /// Cree le cours demande.
  const CoursIndividuelDemande({
    required this.dureeMinutes,
    required this.seancesSemaine,
    required this.prix,
  });

  /// La duree d'une seance.
  final int dureeMinutes;

  /// Les seances par semaine.
  final int seancesSemaine;

  /// Le prix du mois montre a la famille : le cours ne coutera jamais plus.
  final Montant prix;

  static CoursIndividuelDemande? _lire(Object? j) =>
      j is Map &&
          j['duree_minutes'] is int &&
          j['seances_semaine'] is int &&
          j['prix_mineur'] is int &&
          j['devise'] is String
      ? CoursIndividuelDemande(
          dureeMinutes: j['duree_minutes'] as int,
          seancesSemaine: j['seances_semaine'] as int,
          prix: Montant(j['prix_mineur'] as int, j['devise'] as String),
        )
      : null;
}

/// Ce qu'un enseignant a a l'horaire demande.
enum EtatEnseignantCours {
  /// Libre, dans les heures qu'il a declarees.
  libre,

  /// Rien de pris, mais il n'a pas declare ces heures.
  horsDisponibilites,

  /// Un autre cours au meme moment.
  pris,

  /// Ses heures de la semaine sont pleines.
  heuresPleines;

  static EtatEnseignantCours _lire(Object? code) => switch (code) {
    'libre' => libre,
    'pris' => pris,
    'heures_pleines' => heuresPleines,
    _ => horsDisponibilites,
  };
}

/// Un enseignant propose pour un cours individuel.
@immutable
class EnseignantDuCours {
  /// Cree l'enseignant.
  const EnseignantDuCours({
    required this.id,
    required this.nom,
    required this.identifiant,
    required this.etat,
  });

  /// L'identifiant technique, celui que le geste attend.
  final String id;

  /// Son nom.
  final String nom;

  /// Son matricule, qui departage deux homonymes.
  final String identifiant;

  /// Ce qu'il a a l'horaire demande.
  final EtatEnseignantCours etat;

  /// Lit la liste du serveur, dans son ordre. Leve si la forme est fausse.
  static List<EnseignantDuCours> depuisJson(Object? brut) {
    if (brut is! List) {
      throw const FormatException('enseignants du cours : reponse invalide');
    }
    return <EnseignantDuCours>[
      for (final Object? x in brut)
        if (x is Map && x['id'] is String && x['nom'] is String)
          EnseignantDuCours(
            id: x['id'] as String,
            nom: x['nom'] as String,
            identifiant: '${x['identifiant'] ?? ''}',
            etat: EtatEnseignantCours._lire(x['etat']),
          ),
    ];
  }
}

/// Le public d'une demande ou d'un creneau.
@immutable
class PublicDemande {
  /// Cree le public.
  const PublicDemande({this.typePublic, this.cote, this.tranche});

  /// `enfant` ou `adulte`.
  final String? typePublic;

  /// `filles`, `garcons`, `femmes`, `hommes`, `mixte`.
  final String? cote;

  /// Le code de la tranche d'age (`enfant_6_9`).
  final String? tranche;
}

/// Qui suit la demande, et depuis quand.
@immutable
class PriseEnCharge {
  /// Cree la prise en charge.
  const PriseEnCharge({required this.nom, required this.le, this.id});

  /// L'identifiant de la personne.
  final String? id;

  /// « Prenom N. ».
  final String nom;

  /// Depuis quand.
  final DateTime? le;
}

/// Une demande, une ligne de la file.
@immutable
class LigneDemandeCreneau {
  /// Cree la ligne.
  const LigneDemandeCreneau({
    required this.id,
    required this.origine,
    required this.etat,
    required this.eleveId,
    this.source,
    this.sourceMots,
    this.creeLe,
    this.attenteMinutes,
    this.attenteDepassee = false,
    this.prenom,
    this.nom,
    this.matricule,
    this.titulaire,
    this.public = const PublicDemande(),
    this.langue,
    this.fuseauFamille,
    this.creneauFamille = const <JourHeure>[],
    this.creneauParis = const <JourHeure>[],
    this.priseEnCharge,
    this.contreReponse,
    this.contreEcheance,
    this.raison,
    this.individuel,
    this.gestes = const <String>{},
  });

  /// Lit une ligne du serveur.
  factory LigneDemandeCreneau.depuisJson(Map<String, dynamic> j) {
    Map<String, dynamic> objet(Object? v) =>
        v is Map ? Map<String, dynamic>.from(v) : const <String, dynamic>{};
    final Map<String, dynamic> eleve = objet(j['eleve']);
    final Map<String, dynamic> titulaire = objet(
      objet(j['famille'])['titulaire'],
    );
    final Map<String, dynamic> public = objet(j['public']);
    final Map<String, dynamic> famille = objet(j['creneau_famille']);
    final Map<String, dynamic> prise = objet(j['pris_en_charge']);
    final Map<String, dynamic> contre = objet(j['contre_proposition']);
    final String nomTitulaire = <String>[
      if (titulaire['prenom'] case final String p when p.trim().isNotEmpty) p,
      if (titulaire['nom'] case final String n when n.trim().isNotEmpty) n,
    ].join(' ');
    return LigneDemandeCreneau(
      id: '${j['id']}',
      origine: j['origine'] == 'avant_vitrine'
          ? OrigineDemande.avantVitrine
          : OrigineDemande.demande,
      source: j['source'] as String?,
      sourceMots: j['source_mots'] as String?,
      etat: EtatCycle.depuisSql(j['etat']),
      creeLe: _date(j['cree_le']),
      attenteMinutes: j['attente_minutes'] is num
          ? (j['attente_minutes'] as num).toInt()
          : null,
      attenteDepassee: j['attente_depassee'] == true,
      eleveId: '${eleve['id'] ?? ''}',
      prenom: eleve['prenom'] as String?,
      nom: eleve['nom'] as String?,
      matricule: eleve['matricule'] as String?,
      titulaire: nomTitulaire.isEmpty ? null : nomTitulaire,
      public: PublicDemande(
        typePublic: public['type_public'] as String?,
        cote: public['cote'] as String?,
        tranche: public['tranche'] as String?,
      ),
      langue: j['langue'] as String?,
      fuseauFamille: famille['fuseau'] as String?,
      creneauFamille: JourHeure.liste(famille['creneaux']),
      creneauParis: JourHeure.liste(j['creneau_paris']),
      priseEnCharge: prise.isEmpty
          ? null
          : PriseEnCharge(
              id: objet(prise['par'])['id'] as String?,
              nom: '${objet(prise['par'])['nom'] ?? ''}'.trim(),
              le: _date(prise['le']),
            ),
      contreReponse: contre['reponse'] as String?,
      contreEcheance: _date(contre['echeance']),
      raison: j['raison'] as String?,
      individuel: CoursIndividuelDemande._lire(j['individuel']),
      gestes: <String>{
        if (j['gestes'] is List)
          for (final Object? g in j['gestes'] as List) '$g',
      },
    );
  }

  /// L'identifiant (une demande ou une demande d'avant la vitrine).
  final String id;

  /// D'ou vient la ligne.
  final OrigineDemande origine;

  /// `personnalisee`, `offre`, `classe` ou `avant_vitrine`.
  final String? source;

  /// La source dite en mots par le serveur.
  final String? sourceMots;

  /// L'etat du cycle.
  final EtatCycle etat;

  /// Quand la demande est arrivee.
  final DateTime? creeLe;

  /// L'attente, en minutes, comptee par le serveur.
  final int? attenteMinutes;

  /// Vrai quand l'attente depasse le seuil d'alerte (48 heures).
  final bool attenteDepassee;

  /// L'eleve.
  final String eleveId;

  /// Son prenom, nul quand l'identite est masquee.
  final String? prenom;

  /// Son nom.
  final String? nom;

  /// Son matricule.
  final String? matricule;

  /// Le titulaire de la famille, « Prenom Nom ».
  final String? titulaire;

  /// Le public.
  final PublicDemande public;

  /// Le code de la langue du cours.
  final String? langue;

  /// Le fuseau de la famille.
  final String? fuseauFamille;

  /// Le creneau demande, chez la famille.
  final List<JourHeure> creneauFamille;

  /// Le meme creneau, a l'heure de Paris.
  final List<JourHeure> creneauParis;

  /// Qui suit la demande.
  final PriseEnCharge? priseEnCharge;

  /// La reponse de la famille a un autre creneau propose.
  final String? contreReponse;

  /// L'echeance de cette reponse.
  final DateTime? contreEcheance;

  /// Ce que la famille a dit (avant la vitrine).
  final String? raison;

  /// Le cours individuel demande ; `null` pour une demande de classe.
  final CoursIndividuelDemande? individuel;

  /// Les gestes que le serveur permet sur la ligne.
  final Set<String> gestes;

  /// Un geste permis par le serveur.
  bool peut(String geste) => gestes.contains(geste);
}

/// D'ou vient une demande.
enum OrigineDemande {
  /// Une demande d'un jour et d'une heure.
  demande,

  /// « Aucun horaire ne convenait », avant la vitrine.
  avantVitrine,
}

/// Une page de la file une par une.
@immutable
class PageDemandesCreneaux {
  /// Cree la page.
  const PageDemandesCreneaux({
    required this.lignes,
    this.compteurs = const <String, int>{},
    this.alerteHeures = 48,
    this.curseurSuivant,
  });

  /// Lit la reponse du serveur.
  factory PageDemandesCreneaux.depuisJson(Object? brut) {
    final Map<String, dynamic> j = brut is Map
        ? Map<String, dynamic>.from(brut)
        : throw const FormatException('Demandes illisibles');
    final Object? c = j['compteurs'];
    final Object? r = j['reglages'];
    final Object? p = j['page'];
    return PageDemandesCreneaux(
      lignes: <LigneDemandeCreneau>[
        if (j['lignes'] is List)
          for (final Object? l in j['lignes'] as List)
            if (l is Map)
              LigneDemandeCreneau.depuisJson(Map<String, dynamic>.from(l)),
      ],
      compteurs: <String, int>{
        if (c is Map)
          for (final MapEntry<Object?, Object?> e in c.entries)
            if (e.value is num) '${e.key}': (e.value! as num).toInt(),
      },
      alerteHeures: r is Map && r['alerte_heures'] is num
          ? (r['alerte_heures'] as num).toInt()
          : 48,
      curseurSuivant: p is Map && p['fin'] != true
          ? p['curseur_suivant'] as String?
          : null,
    );
  }

  /// Les lignes, dans l'ordre du serveur.
  final List<LigneDemandeCreneau> lignes;

  /// Les compteurs par etat (`a_traiter`, `avant_vitrine`...).
  final Map<String, int> compteurs;

  /// Le seuil d'alerte d'attente, en heures.
  final int alerteHeures;

  /// Le curseur de la page suivante, nul a la fin.
  final String? curseurSuivant;
}

/// Une demande dans un creneau.
@immutable
class DemandeDuCreneau {
  /// Cree la demande.
  const DemandeDuCreneau({
    required this.id,
    required this.eleveId,
    this.prenom,
    this.creeLe,
  });

  /// L'identifiant.
  final String id;

  /// L'eleve.
  final String eleveId;

  /// Son prenom, nul quand masque.
  final String? prenom;

  /// Quand elle est arrivee.
  final DateTime? creeLe;
}

/// Les demandes vivantes d'un meme creneau compatible.
@immutable
class GroupeCreneau {
  /// Cree le groupe.
  const GroupeCreneau({
    required this.cle,
    required this.demandes,
    this.public = const PublicDemande(),
    this.langue,
    this.fuseauFamille,
    this.creneauFamille = const <JourHeure>[],
    this.creneauParis = const <JourHeure>[],
    this.nbDemandes = 0,
    required this.seuil,
    this.enseignantsPossibles = 0,
    int? enseignantsActifs,
    this.candidatsARecevoir = 0,
    this.placesRestantes = 0,
    this.pretAOuvrir = false,
    this.seuilAtteint = false,
    this.familles,
    this.creerPossible = false,
    this.tailleClasse,
  }) : enseignantsActifs = enseignantsActifs ?? enseignantsPossibles;

  /// Lit un groupe du serveur.
  factory GroupeCreneau.depuisJson(Map<String, dynamic> j) {
    final Object? famille = j['creneau_famille'];
    int entier(String cle) => j[cle] is num ? (j[cle] as num).toInt() : 0;
    return GroupeCreneau(
      cle: '${j['cle']}',
      public: PublicDemande(
        typePublic: j['type_public'] as String?,
        cote: j['cote'] as String?,
        tranche: j['tranche'] as String?,
      ),
      langue: j['langue'] as String?,
      fuseauFamille: famille is Map ? famille['fuseau'] as String? : null,
      creneauFamille: famille is Map
          ? JourHeure.liste(famille['creneaux'])
          : const <JourHeure>[],
      creneauParis: JourHeure.liste(j['creneau_paris']),
      nbDemandes: entier('nb_demandes'),
      seuil: entier('seuil'),
      enseignantsPossibles: entier('enseignants_possibles'),
      // Un serveur d'avant 20261226398000 ne rend pas les deux parts : le
      // nombre entier en tient lieu, comme avant.
      enseignantsActifs: j['enseignants_actifs'] is num
          ? entier('enseignants_actifs')
          : null,
      candidatsARecevoir: entier('candidats_a_recevoir'),
      placesRestantes: entier('places_restantes'),
      pretAOuvrir: j['pret_a_ouvrir'] == true,
      seuilAtteint: j['seuil_atteint'] == true,
      familles: j['familles'] is num ? (j['familles'] as num).toInt() : null,
      // CY-S2 : « Creer la classe » seulement avec le seuil ET au moins deux
      // familles. Un serveur d'avant CY-S2 ne rend pas la cle : le drapeau du
      // seuil, deja rendu, en tient lieu (jamais un calcul de l'ecran).
      creerPossible: j.containsKey('creer_possible')
          ? j['creer_possible'] == true
          : j['seuil_atteint'] == true,
      tailleClasse: j['taille_classe'] is num
          ? (j['taille_classe'] as num).toInt()
          : null,
      demandes: <DemandeDuCreneau>[
        if (j['demandes'] is List)
          for (final Object? d in j['demandes'] as List)
            if (d is Map)
              DemandeDuCreneau(
                id: '${d['id']}',
                eleveId:
                    '${d['eleve'] is Map ? (d['eleve'] as Map)['id'] : ''}',
                prenom: d['eleve'] is Map
                    ? (d['eleve'] as Map)['prenom'] as String?
                    : null,
                creeLe: _date(d['cree_le']),
              ),
      ],
    );
  }

  /// La cle opaque du creneau.
  final String cle;

  /// Le public.
  final PublicDemande public;

  /// La langue.
  final String? langue;

  /// Le fuseau de la famille de la premiere demande.
  final String? fuseauFamille;

  /// Le creneau chez cette famille.
  final List<JourHeure> creneauFamille;

  /// Le creneau a l'heure de Paris.
  final List<JourHeure> creneauParis;

  /// Le nombre de demandes.
  final int nbDemandes;

  /// Le minimum d'ouverture, celui du serveur (reglage groupe.minimum_lancement).
  final int seuil;

  /// Ceux qui tiennent ce creneau, enseignants actifs et candidats prets
  /// ensemble : le nombre de la vitrine et des places, jamais montre seul.
  final int enseignantsPossibles;

  /// Les enseignants actifs, libres sur ce creneau.
  final int enseignantsActifs;

  /// Les candidats prets qui le tiendraient, a recevoir en entretien.
  final int candidatsARecevoir;

  /// Les places restantes.
  final int placesRestantes;

  /// Assez de demandes et au moins un enseignant ou un candidat pret.
  final bool pretAOuvrir;

  /// Assez de demandes et au moins un enseignant actif : « Prete a ouvrir ».
  bool get pretAvecActif => pretAOuvrir && enseignantsActifs > 0;

  /// Assez de demandes.
  final bool seuilAtteint;

  /// CY-S2 : le nombre de familles distinctes du creneau (nul avant CY-S2).
  final int? familles;

  /// CY-S2 : le serveur permet « Creer la classe avec ces demandes » (seuil
  /// atteint et au moins deux familles ; jamais pour une famille seule).
  final bool creerPossible;

  /// Les demandes, les plus anciennes d'abord.
  final List<DemandeDuCreneau> demandes;

  /// Le maximum d'eleves d'une classe de ce public, lu par le serveur dans les
  /// reglages (`groupe.capacite_enfant`, `_adulte`, `_debutant`) ; nul pour un
  /// serveur qui ne le rend pas.
  final int? tailleClasse;
}

/// Une page des creneaux.
@immutable
class PageGroupesCreneaux {
  /// Cree la page.
  const PageGroupesCreneaux({
    required this.groupes,
    this.total = 0,
    this.curseurSuivant,
  });

  /// Lit la reponse du serveur.
  factory PageGroupesCreneaux.depuisJson(Object? brut) {
    final Map<String, dynamic> j = brut is Map
        ? Map<String, dynamic>.from(brut)
        : throw const FormatException('Creneaux illisibles');
    final Object? p = j['page'];
    return PageGroupesCreneaux(
      groupes: <GroupeCreneau>[
        if (j['groupes'] is List)
          for (final Object? g in j['groupes'] as List)
            if (g is Map)
              GroupeCreneau.depuisJson(Map<String, dynamic>.from(g)),
      ],
      total: j['total_groupes'] is num
          ? (j['total_groupes'] as num).toInt()
          : 0,
      curseurSuivant: p is Map && p['fin'] != true
          ? p['curseur_suivant'] as String?
          : null,
    );
  }

  /// Les groupes, dans l'ordre du serveur (prets d'abord).
  final List<GroupeCreneau> groupes;

  /// Le nombre de creneaux.
  final int total;

  /// Le curseur de la page suivante, nul a la fin.
  final String? curseurSuivant;
}

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// Ce que la direction lit et fait sur les demandes de creneaux. Chaque geste
/// leve [GesteRefuse] sur un refus du serveur, [CapaciteManquante] sans la
/// capacite.
abstract interface class PortDemandesCreneaux {
  /// Une page de la file, une demande par ligne.
  Future<PageDemandesCreneaux> uneParUne({
    String etat = 'a_traiter',
    String? curseur,
    int taille = 50,
  });

  /// Une page des creneaux compatibles.
  Future<PageGroupesCreneaux> parCreneau({String? curseur, int taille = 50});

  /// Prendre une demande en charge (ouvrir la demande suffit).
  Future<ReponseGeste> prendreEnCharge(String demande, {required String cle});

  /// Proposer a la famille un autre creneau reel (jours ISO, heure, fuseau).
  /// CY-S2 : [minute] par pas de 15 (0 par defaut).
  Future<ReponseGeste> contreProposer(
    String demande, {
    required List<int> jours,
    required int heure,
    required String? fuseau,
    required String motif,
    required String cle,
    int minute = 0,
  });

  /// Fermer une demande avec une raison ecrite.
  Future<ReponseGeste> fermer(
    String demande, {
    required String motif,
    required String cle,
  });

  /// Inviter une famille d'avant la vitrine a choisir dans la vitrine.
  Future<ReponseGeste> inviterVitrine(
    String demande, {
    required String motif,
    required String cle,
  });

  /// Creer la classe avec les demandes d'un meme creneau.
  Future<ReponseGeste> creerClasse(
    List<String> demandes, {
    required String? enseignant,
    required String motif,
    required String cle,
  });

  /// Les enseignants que le cours de cette demande peut recevoir, et ce que
  /// chacun a a l'horaire demande ; les libres d'abord.
  Future<List<EnseignantDuCours>> enseignantsCoursIndividuel(String demande);

  /// Creer le cours individuel d'une demande, au prix montre a la famille : le
  /// cours, l'eleve place, la demande fermee, en un seul geste.
  Future<ReponseGeste> creerCoursIndividuel(
    String demande, {
    required String enseignant,
    required String motif,
    required String cle,
  });
}

/// Le port employe par l'application.
final Provider<PortDemandesCreneaux> portDemandesCreneauxProvider =
    Provider<PortDemandesCreneaux>(
      (Ref ref) => DemandesCreneauxSupabase(Supabase.instance.client),
    );

/// La premiere page de la file pour un filtre d'etat (valeur du serveur).
final FutureProviderFamily<PageDemandesCreneaux, String>
demandesCreneauxProvider = FutureProvider.autoDispose
    .family<PageDemandesCreneaux, String>(
      (Ref ref, String etat) =>
          ref.watch(portDemandesCreneauxProvider).uneParUne(etat: etat),
    );

/// Les enseignants proposes pour le cours d'une demande.
final FutureProviderFamily<List<EnseignantDuCours>, String>
enseignantsCoursIndividuelProvider = FutureProvider.autoDispose
    .family<List<EnseignantDuCours>, String>(
      (Ref ref, String demande) => ref
          .watch(portDemandesCreneauxProvider)
          .enseignantsCoursIndividuel(demande),
      // L'echec se dit tout de suite, avec « Reessayer ».
      retry: (int _, Object _) => null,
    );

/// Combien de cours individuels attendent, ou `null` si la lecture echoue : la
/// vue par creneau, qui ne les montre pas, y mene.
final FutureProvider<int?> nombreCoursIndividuelsDemandesProvider =
    FutureProvider.autoDispose<int?>((Ref ref) async {
      try {
        final PageDemandesCreneaux p = await ref
            .watch(portDemandesCreneauxProvider)
            .uneParUne(etat: FiltreEtatDemandes.individuelles.sql, taille: 1);
        return p.compteurs['individuelles'];
      } on Object {
        return null;
      }
    });

/// La premiere page des creneaux.
final FutureProvider<PageGroupesCreneaux> groupesCreneauxProvider =
    FutureProvider.autoDispose<PageGroupesCreneaux>(
      (Ref ref) => ref.watch(portDemandesCreneauxProvider).parCreneau(),
    );

/// Le compteur « a traiter » de la barre laterale, lu au serveur
/// (`compteurs.a_traiter`), relu chaque minute tant que l'application est vue.
/// `null` sans la capacite ou quand la lecture echoue : la barre n'affiche
/// rien.
final FutureProvider<int?> nombreDemandesCreneauxATraiterProvider =
    FutureProvider<int?>((Ref ref) async {
      final PortDemandesCreneaux port = ref.watch(portDemandesCreneauxProvider);
      // Le premier contenu de l'ecran passe d'abord.
      await attendrePremierContenu(ref);
      try {
        final PageDemandesCreneaux p = await port.uneParUne(taille: 1);
        relireApresSiVue(ref, const Duration(seconds: 60));
        return p.compteurs['a_traiter'];
      } on Object {
        return null;
      }
    });
