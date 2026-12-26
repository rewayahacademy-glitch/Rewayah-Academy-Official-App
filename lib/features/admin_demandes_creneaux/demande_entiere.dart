/// CY-E2 (03/12/2026) : une demande de creneau en entier, pour la direction,
/// lue en UN appel (`public.demande_creneau_direction`, serveur CY-S2 ;
/// contrat : `docs/current/GESTION-CLASSES/progres/CY-S2.md`).
///
/// Directeur, 01/12/2026 : « quand je clique sur la notif [...] ça ne permet
/// pas de visualiser totalement ». La lecture rend la ligne de la file
/// ([LigneDemandeCreneau], meme calcul que la page) et ce qui lui manquait :
/// l'enfant (photo, age, genre, niveau), la famille (titulaire, contact,
/// fuseau), le creneau du meme public, l'historique et les gestes permis par
/// l'origine. Rien n'est calcule ici : le serveur dit ce qui est permis.
///
/// Consigne 29 du directeur (03/12/2026) : un seul appel par ouverture, aucune
/// relecture en boucle ; la page relit seulement apres un geste.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/gestion_eleves/port_demandes_creneaux.dart';

/// Le titulaire de la famille, et ses coordonnees quand le droit les ouvre.
@immutable
class TitulaireDemande {
  /// Cree le titulaire.
  const TitulaireDemande({
    this.id,
    this.prenom,
    this.nom,
    this.langue,
    this.courriel,
    this.whatsapp,
  });

  /// Son profil.
  final String? id;

  /// Son prenom, nul sous masquage.
  final String? prenom;

  /// Son nom, nul sous masquage.
  final String? nom;

  /// La langue dans laquelle la famille lit l'academie (code).
  final String? langue;

  /// Son courriel, seulement avec `eleves.voir_contact`.
  final String? courriel;

  /// Son numero WhatsApp, seulement avec `eleves.voir_contact`.
  final String? whatsapp;
}

/// Une demande du meme creneau compatible.
@immutable
class DemandeDuGroupe {
  /// Cree la demande.
  const DemandeDuGroupe({
    required this.id,
    this.eleveId,
    this.prenom,
    this.creeLe,
    this.etat,
  });

  /// L'identifiant.
  final String id;

  /// L'eleve.
  final String? eleveId;

  /// Son prenom, nul sous masquage.
  final String? prenom;

  /// Quand elle est arrivee.
  final DateTime? creeLe;

  /// Son etat dans le cycle.
  final EtatCycle? etat;
}

/// Le creneau compatible de la demande : les demandes vivantes du meme public,
/// de la meme langue et du meme creneau, face au seuil.
@immutable
class CreneauDuGroupe {
  /// Cree le creneau.
  const CreneauDuGroupe({
    required this.cle,
    required this.demandes,
    this.nbDemandes = 0,
    this.familles = 0,
    required this.seuil,
    this.tronquees = false,
    this.seuilAtteint = false,
    this.creerPossible = false,
  });

  /// La cle opaque du creneau.
  final String cle;

  /// Le nombre de demandes (toutes, meme au-dela des 50 rendues).
  final int nbDemandes;

  /// Le nombre de familles distinctes.
  final int familles;

  /// Le minimum d'ouverture, celui du serveur (reglage groupe.minimum_lancement).
  final int seuil;

  /// Les 50 plus anciennes demandes.
  final List<DemandeDuGroupe> demandes;

  /// Vrai quand il y en a plus de 50.
  final bool tronquees;

  /// Assez de demandes.
  final bool seuilAtteint;

  /// Le serveur permet « Creer la classe avec ces demandes » : seuil atteint
  /// et au moins deux familles (jamais une famille seule).
  final bool creerPossible;

  /// Le creneau tel que la feuille « Creer la classe » le lit.
  GroupeCreneau versGroupe(
    LigneDemandeCreneau ligne, {
    int enseignants = 0,
    int? actifs,
    int candidats = 0,
    int places = 0,
  }) => GroupeCreneau(
    cle: cle,
    public: ligne.public,
    langue: ligne.langue,
    fuseauFamille: ligne.fuseauFamille,
    creneauFamille: ligne.creneauFamille,
    creneauParis: ligne.creneauParis,
    nbDemandes: nbDemandes,
    seuil: seuil,
    enseignantsPossibles: enseignants,
    enseignantsActifs: actifs,
    candidatsARecevoir: candidats,
    placesRestantes: places,
    seuilAtteint: seuilAtteint,
    familles: familles,
    creerPossible: creerPossible,
    demandes: <DemandeDuCreneau>[
      for (final DemandeDuGroupe d in demandes)
        DemandeDuCreneau(
          id: d.id,
          eleveId: d.eleveId ?? '',
          prenom: d.prenom,
          creeLe: d.creeLe,
        ),
    ],
  );
}

/// Ce qui a deja ete fait sur la demande, du plus ancien au plus recent.
@immutable
class EvenementDemande {
  /// Cree l'evenement.
  const EvenementDemande({
    required this.geste,
    this.le,
    this.par,
    this.parAgent = false,
    this.creneau = const <JourHeure>[],
    this.reponse,
    this.motif,
  });

  /// Le geste (`envoyee`, `prendre_en_charge`, `contre_proposer`...).
  final String geste;

  /// Quand.
  final DateTime? le;

  /// Qui, « Prenom N. », nul sous masquage ou pour la famille.
  final String? par;

  /// Vrai quand un agent l'a fait.
  final bool parAgent;

  /// Le creneau propose, chez la famille (une proposition seulement).
  final List<JourHeure> creneau;

  /// La reponse de la famille (`acceptee`, `refusee`).
  final String? reponse;

  /// Le motif ecrit par la direction (fermer, inviter), lu par la direction
  /// seulement.
  final String? motif;
}

/// Le creneau d'une contre-proposition, rendu par le serveur : jours, heures
/// et minutes, a l'heure de [fuseau].
List<JourHeure> creneauDeProposition(Object? brut) {
  if (brut is! Map) return const <JourHeure>[];
  final Object? jours = brut['jours'];
  final Object? heures = brut['heures_locales'];
  final Object? minutes = brut['minutes_locales'];
  if (jours is! List || heures is! List || jours.length != heures.length) {
    return const <JourHeure>[];
  }
  final int minuteSeule = brut['minute'] is num
      ? (brut['minute'] as num).toInt()
      : 0;
  return <JourHeure>[
    for (int i = 0; i < jours.length; i++)
      if (jours[i] is num && heures[i] is num)
        JourHeure(
          jour: (jours[i] as num).toInt(),
          heure: (heures[i] as num).toInt(),
          minute: minutes is List && i < minutes.length && minutes[i] is num
              ? (minutes[i] as num).toInt()
              : minuteSeule,
        ),
  ];
}

/// Une demande de creneau en entier.
@immutable
class DemandeEntiere {
  /// Cree la demande.
  const DemandeEntiere({
    required this.ligne,
    this.genre,
    this.cohorte,
    this.niveau,
    this.photo = false,
    this.age,
    this.langueCours,
    this.titulaire,
    this.fuseauFamille,
    this.contactPermis = false,
    this.aLaMinute = false,
    this.groupe,
    this.historique = const <EvenementDemande>[],
    this.gestes = const <String>{},
    this.dossierEleve,
    this.dossierFamille,
    this.proposition = const <JourHeure>[],
    this.propositionFuseau,
    this.enseignantsDisponibles = 0,
    int? enseignantsActifs,
    this.candidatsARecevoir = 0,
    this.placesRestantes = 0,
    this.alerteHeures = 48,
  }) : enseignantsActifs = enseignantsActifs ?? enseignantsDisponibles;

  /// Lit la reponse du serveur.
  factory DemandeEntiere.depuisJson(Map<String, dynamic> j) {
    Map<String, dynamic> objet(Object? v) =>
        v is Map ? Map<String, dynamic>.from(v) : const <String, dynamic>{};
    int? entier(Object? v) => v is num ? v.toInt() : null;
    final Map<String, dynamic> eleve = objet(j['eleve']);
    final Map<String, dynamic> famille = objet(j['famille']);
    final Map<String, dynamic> tit = objet(famille['titulaire']);
    final Map<String, dynamic> groupe = objet(j['creneau_groupe']);
    final Map<String, dynamic> liens = objet(j['liens']);
    final Map<String, dynamic> contre = objet(j['contre_proposition']);
    String? texte(Object? v) =>
        v is String && v.trim().isNotEmpty ? v.trim() : null;
    return DemandeEntiere(
      ligne: LigneDemandeCreneau.depuisJson(j),
      genre: texte(eleve['genre']),
      cohorte: texte(eleve['cohorte']),
      niveau: texte(eleve['niveau']),
      photo: eleve['photo'] == true,
      age: entier(eleve['age']),
      langueCours: texte(eleve['langue_cours']),
      titulaire: tit.isEmpty
          ? null
          : TitulaireDemande(
              id: texte(tit['id']),
              prenom: texte(tit['prenom']),
              nom: texte(tit['nom']),
              langue: texte(tit['langue']),
              courriel: texte(tit['courriel']),
              whatsapp: texte(tit['whatsapp']),
            ),
      fuseauFamille: texte(famille['fuseau']),
      contactPermis: famille['contact_permis'] == true,
      aLaMinute: j['a_la_minute'] == true,
      alerteHeures: entier(j['alerte_heures']) ?? 48,
      groupe: groupe.isEmpty
          ? null
          : CreneauDuGroupe(
              cle: '${groupe['cle'] ?? ''}',
              nbDemandes: entier(groupe['nb_demandes']) ?? 0,
              familles: entier(groupe['familles']) ?? 0,
              // Le minimum d'ouverture rendu par le serveur (groupe.minimum_lancement),
              // jamais une valeur de l'ecran.
              seuil: entier(groupe['seuil']) ?? 0,
              tronquees: groupe['demandes_tronquees'] == true,
              seuilAtteint: groupe['seuil_atteint'] == true,
              creerPossible: groupe['creer_possible'] == true,
              demandes: <DemandeDuGroupe>[
                if (groupe['demandes'] is List)
                  for (final Object? d in groupe['demandes'] as List)
                    if (d is Map)
                      DemandeDuGroupe(
                        id: '${d['id']}',
                        eleveId: objet(d['eleve'])['id'] as String?,
                        prenom: objet(d['eleve'])['prenom'] as String?,
                        creeLe: d['cree_le'] is String
                            ? DateTime.tryParse(d['cree_le'] as String)
                            : null,
                        etat: d['etat'] == null
                            ? null
                            : EtatCycle.depuisSql(d['etat']),
                      ),
              ],
            ),
      historique: <EvenementDemande>[
        if (j['historique'] is List)
          for (final Object? h in j['historique'] as List)
            if (h is Map && h['geste'] is String)
              EvenementDemande(
                geste: h['geste'] as String,
                le: h['le'] is String
                    ? DateTime.tryParse(h['le'] as String)
                    : null,
                par: texte(h['par']),
                parAgent: h['parAgent'] == true,
                creneau: creneauDeProposition(h['creneau']),
                reponse: texte(h['reponse']),
                motif: texte(h['motif']),
              ),
      ],
      gestes: <String>{
        if (j['gestes'] is List)
          for (final Object? g in j['gestes'] as List) '$g',
      },
      dossierEleve: texte(liens['dossier_eleve']),
      dossierFamille: texte(liens['dossier_famille']),
      proposition: creneauDeProposition(contre),
      propositionFuseau: texte(contre['fuseau']),
      enseignantsDisponibles: entier(j['enseignants_disponibles']) ?? 0,
      enseignantsActifs: entier(j['enseignants_actifs']),
      candidatsARecevoir: entier(j['candidats_a_recevoir']) ?? 0,
      placesRestantes: entier(j['places_restantes']) ?? 0,
    );
  }

  /// La ligne de la file (meme calcul que la page).
  final LigneDemandeCreneau ligne;

  /// `male` ou `female`.
  final String? genre;

  /// La tranche d'age (`enfant_6_9`).
  final String? cohorte;

  /// Le niveau declare par la famille (`lecture_lente`...).
  final String? niveau;

  /// Vrai quand l'eleve a une photo.
  final bool photo;

  /// Son age, compte par le serveur depuis l'annee de naissance.
  final int? age;

  /// La langue du cours inscrite au profil (code).
  final String? langueCours;

  /// Le titulaire de la famille.
  final TitulaireDemande? titulaire;

  /// Le fuseau du foyer.
  final String? fuseauFamille;

  /// Vrai quand la personne a le droit de voir les coordonnees.
  final bool contactPermis;

  /// Le delai prevu avant l'alerte d'attente, en heures.
  final int alerteHeures;

  /// Vrai quand le creneau tombe a la minute (aucun regroupement encore).
  final bool aLaMinute;

  /// Le creneau compatible ; nul sans regroupement possible.
  final CreneauDuGroupe? groupe;

  /// L'historique.
  final List<EvenementDemande> historique;

  /// Les gestes permis par le serveur.
  final Set<String> gestes;

  /// L'eleve dont le dossier s'ouvre (droit `eleves.voir`).
  final String? dossierEleve;

  /// Le foyer dont la page s'ouvre (droit `eleves.voir`).
  final String? dossierFamille;

  /// Le creneau propose a la famille, s'il y en a un.
  final List<JourHeure> proposition;

  /// Le fuseau de ce creneau propose.
  final String? propositionFuseau;

  /// Les enseignants libres sur le creneau demande (un nombre).
  final int enseignantsDisponibles;

  /// Les enseignants actifs parmi eux (le nombre entier pour un serveur qui ne
  /// les separe pas).
  final int enseignantsActifs;

  /// Les candidats prets parmi eux, a recevoir en entretien.
  final int candidatsARecevoir;

  /// Seuls des candidats tiennent ce creneau : la suite est un entretien.
  bool get attendUnEntretien =>
      enseignantsActifs <= 0 && candidatsARecevoir > 0;

  /// Les places restantes sur ce creneau.
  final int placesRestantes;

  /// Un geste permis par le serveur.
  bool peut(String geste) => gestes.contains(geste);
}

/// La lecture d'une demande en entier.
abstract interface class PortDemandeEntiere {
  /// La demande [demande], ou `null` si elle n'existe pas (ou plus).
  Future<DemandeEntiere?> lire(String demande);
}

/// L'adaptateur Supabase : un seul appel.
class DemandeEntiereSupabase implements PortDemandeEntiere {
  /// Cree l'adaptateur.
  const DemandeEntiereSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<DemandeEntiere?> lire(String demande) async {
    final Object? brut = await _client.rpc<Object?>(
      'demande_creneau_direction',
      params: <String, Object?>{'p_demande': demande},
    );
    return brut is Map
        ? DemandeEntiere.depuisJson(Map<String, dynamic>.from(brut))
        : null;
  }
}

/// Le port employe par l'application.
final Provider<PortDemandeEntiere> portDemandeEntiereProvider =
    Provider<PortDemandeEntiere>(
      (Ref ref) => DemandeEntiereSupabase(Supabase.instance.client),
    );

/// Une demande en entier ; relue seulement sur demande (apres un geste).
final FutureProviderFamily<DemandeEntiere?, String> demandeEntiereProvider =
    FutureProvider.autoDispose.family<DemandeEntiere?, String>(
      (Ref ref, String demande) =>
          ref.watch(portDemandeEntiereProvider).lire(demande),
    );
