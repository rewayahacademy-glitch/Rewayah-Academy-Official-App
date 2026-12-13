// CY-E1 : le faux port des demandes de creneaux et ses donnees (noms
// fictifs), partages par le test de la page et ses captures.

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rewayah_academy/core/admin/service_groupes.dart'
    show TypePublicGroupe;
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_conseils.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_demandes_creneaux.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/offres/offre_horaire.dart'
    show LangueCours;
import 'package:rewayah_academy/core/offres/service_offres.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/features/admin_demandes_creneaux/demande_entiere.dart';

import 'gestion_eleves/faux_conseils.dart';
import 'harnais.dart';

class FauxDemandesCreneaux implements PortDemandesCreneaux {
  FauxDemandesCreneaux({this.file, this.groupes, this.panne = false});

  final Map<String, Object?>? file;
  final Map<String, Object?>? groupes;
  final bool panne;
  final List<String> appels = <String>[];

  /// LOT 4 : l'erreur que leve la prise en charge (un refus, ou une panne
  /// dont le resultat est inconnu).
  Exception? erreurPrendre;

  @override
  Future<PageDemandesCreneaux> uneParUne({
    String etat = 'a_traiter',
    String? curseur,
    int taille = 50,
  }) async {
    appels.add('lire:$etat');
    if (panne) throw StateError('panne');
    return PageDemandesCreneaux.depuisJson(file ?? fileDemandesCreneaux());
  }

  @override
  Future<PageGroupesCreneaux> parCreneau({
    String? curseur,
    int taille = 50,
  }) async {
    if (panne) throw StateError('panne');
    return PageGroupesCreneaux.depuisJson(groupes ?? groupesCreneaux());
  }

  @override
  Future<ReponseGeste> prendreEnCharge(
    String demande, {
    required String cle,
  }) async {
    appels.add('prendre:$demande');
    if (erreurPrendre case final Exception e) throw e;
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> contreProposer(
    String demande, {
    required List<int> jours,
    required int heure,
    required String? fuseau,
    required String motif,
    required String cle,
    int minute = 0,
  }) async {
    appels.add(
      'proposer:$demande:${jours.join(',')}:$heure'
      '${minute == 0 ? '' : ':$minute'}',
    );
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> fermer(
    String demande, {
    required String motif,
    required String cle,
  }) async {
    appels.add('fermer:$demande:$motif');
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> inviterVitrine(
    String demande, {
    required String motif,
    required String cle,
  }) async {
    appels.add('inviter:$demande');
    return const ReponseGeste(ok: true, code: 'fait');
  }

  @override
  Future<ReponseGeste> creerClasse(
    List<String> demandes, {
    required String? enseignant,
    required String motif,
    required String cle,
  }) async {
    appels.add('creer:${demandes.join(',')}:$enseignant');
    return const ReponseGeste(ok: true, code: 'fait');
  }
}

class FauxEnseignantsCreneaux implements PortEnseignantsClasse {
  @override
  Future<List<EnseignantPropose>> pourClasse({
    required TypePublicGroupe public,
  }) async => const <EnseignantPropose>[
    EnseignantPropose(
      id: 'ens-1',
      libelle: 'Maryam Fictive',
      identifiant: 'RA-26-0001',
      classesActives: 1,
    ),
  ];
}

Map<String, Object?> ligneDemandeCreneau(
  String id, {
  String prenom = 'Yusuf',
  String etat = 'a_traiter',
  bool depassee = false,
  String origine = 'demande',
}) => <String, Object?>{
  'id': id,
  'origine': origine,
  'source': origine == 'demande' ? 'personnalisee' : 'avant_vitrine',
  'source_mots': origine == 'demande'
      ? 'Une place de la vitrine'
      : 'Aucun horaire ne convenait, avant la vitrine',
  'etat': etat,
  'cree_le': '2026-11-28T03:47:00.000000Z',
  'attente_minutes': depassee ? 4000 : 90,
  'attente_depassee': depassee,
  'eleve': <String, Object?>{
    'id': 'eleve-$id',
    'prenom': prenom,
    'nom': 'Exemple',
    'cohorte': 'enfant_6_9',
  },
  'famille': <String, Object?>{
    'titulaire': <String, Object?>{'prenom': 'Amina', 'nom': 'Exemple'},
  },
  'public': <String, Object?>{
    'type_public': 'enfant',
    'cote': 'garcons',
    'tranche': 'enfant_6_9',
  },
  'langue': 'francais',
  'creneau_famille': <String, Object?>{
    'fuseau': 'Europe/Paris',
    'creneaux': <Object?>[
      <String, Object?>{'jour': 2, 'heure': 19},
      <String, Object?>{'jour': 4, 'heure': 19},
      <String, Object?>{'jour': 6, 'heure': 19},
    ],
  },
  'creneau_paris': <Object?>[
    <String, Object?>{'jour': 2, 'heure': 19, 'minute': 0},
    <String, Object?>{'jour': 4, 'heure': 19, 'minute': 0},
    <String, Object?>{'jour': 6, 'heure': 19, 'minute': 0},
  ],
  'pris_en_charge': etat == 'prise_en_charge'
      ? <String, Object?>{
          'par': <String, Object?>{'id': 'p1', 'nom': 'Khadija F.'},
          'le': '2026-11-29T10:00:00.000000Z',
        }
      : null,
  'gestes': etat == 'a_traiter' && origine == 'demande'
      ? <Object?>[
          'prendre_en_charge',
          'contre_proposer',
          'fermer_demande',
          'creer_classe_depuis_demandes',
        ]
      : origine == 'avant_vitrine'
      ? <Object?>['inviter_vitrine', 'fermer_demande']
      : <Object?>[],
};

Map<String, Object?> fileDemandesCreneaux({
  List<Map<String, Object?>>? lignes,
}) => <String, Object?>{
  'version': 1,
  'etat': 'a_traiter',
  'compteurs': <String, Object?>{
    'a_traiter': 2,
    'avant_vitrine': 1,
    'toutes': 3,
  },
  'reglages': <String, Object?>{'seuil_ouverture': 2, 'alerte_heures': 48},
  'lignes':
      lignes ??
      <Object?>[
        ligneDemandeCreneau('d1', depassee: true),
        ligneDemandeCreneau('d2', prenom: 'Bilal', etat: 'prise_en_charge'),
        ligneDemandeCreneau('d3', prenom: 'Idris', origine: 'avant_vitrine'),
      ],
  'page': <String, Object?>{'taille': 50, 'fin': true, 'curseur_suivant': null},
};

Map<String, Object?> groupesCreneaux({List<Object?>? groupes}) =>
    <String, Object?>{
      'version': 1,
      'seuil': 2,
      'total_groupes': groupes?.length ?? 1,
      'groupes':
          groupes ??
          <Object?>[
            <String, Object?>{
              'cle': 'c1',
              'type_public': 'enfant',
              'cote': 'garcons',
              'tranche': 'enfant_6_9',
              'langue': 'francais',
              'creneau_famille': <String, Object?>{
                'fuseau': 'America/Toronto',
                'creneaux': <Object?>[
                  <String, Object?>{'jour': 2, 'heure': 13},
                  <String, Object?>{'jour': 4, 'heure': 13},
                  <String, Object?>{'jour': 6, 'heure': 13},
                ],
              },
              'creneau_paris': <Object?>[
                <String, Object?>{'jour': 2, 'heure': 19, 'minute': 0},
                <String, Object?>{'jour': 4, 'heure': 19, 'minute': 0},
                <String, Object?>{'jour': 6, 'heure': 19, 'minute': 0},
              ],
              'nb_demandes': 2,
              'seuil': 2,
              'taille_classe': 5,
              'enseignants_possibles': 1,
              'places_restantes': 3,
              'pret_a_ouvrir': true,
              'seuil_atteint': true,
              'familles': 2,
              'creer_possible': true,
              'demandes': <Object?>[
                <String, Object?>{
                  'id': 'd1',
                  'cree_le': '2026-11-28T03:47:00.000000Z',
                  'eleve': <String, Object?>{'id': 'e1', 'prenom': 'Yusuf'},
                },
                <String, Object?>{
                  'id': 'd4',
                  'cree_le': '2026-11-29T08:00:00.000000Z',
                  'eleve': <String, Object?>{'id': 'e4', 'prenom': 'Zakaria'},
                },
              ],
            },
          ],
      'page': <String, Object?>{'taille': 50, 'fin': true},
    };

List<Override> surchargesDemandesCreneaux(
  FauxDemandesCreneaux port, {
  FauxDemandeEntiere? entiere,
  FauxConseils? conseils,
}) => <Override>[
  portConseilsProvider.overrideWithValue(
    conseils ?? FauxConseils(const <Conseil>[]),
  ),
  portDemandesCreneauxProvider.overrideWithValue(port),
  portDemandeEntiereProvider.overrideWithValue(entiere ?? FauxDemandeEntiere()),
  portEnseignantsClasseProvider.overrideWithValue(FauxEnseignantsCreneaux()),
  serviceReseauProvider.overrideWithValue(
    FauxServiceReseau(horsLigneRendu: false),
  ),
  languesCoursProvider.overrideWith(
    (_) => Future<List<LangueCours>>.value(const <LangueCours>[
      LangueCours(code: 'francais', nom: 'Français'),
    ]),
  ),
];

/// CY-E2 : le faux port de la demande en entier. Sans [demandes], chaque
/// identifiant rend [demandeEntiereJson] ; un identifiant absent de
/// [demandes] (quand elle est donnee) rend `null` (introuvable).
class FauxDemandeEntiere implements PortDemandeEntiere {
  FauxDemandeEntiere({this.demandes, this.erreur});

  final Map<String, Map<String, Object?>>? demandes;
  final Exception? erreur;
  final List<String> lectures = <String>[];

  @override
  Future<DemandeEntiere?> lire(String demande) async {
    lectures.add(demande);
    if (erreur case final Exception e) throw e;
    final Map<String, Object?>? j = demandes == null
        ? demandeEntiereJson(demande)
        : demandes![demande];
    return j == null ? null : DemandeEntiere.depuisJson(j);
  }
}

/// La reponse de `demande_creneau_direction` pour [id] (noms fictifs).
Map<String, Object?> demandeEntiereJson(
  String id, {
  String prenom = 'Yusuf',
  String etat = 'a_traiter',
  String origine = 'demande',
  bool creerPossible = true,
  int familles = 2,
  bool contact = true,
  bool aLaMinute = false,
  bool avecGroupe = true,
  List<Object?>? gestes,
}) {
  final Map<String, Object?> ligne = ligneDemandeCreneau(
    id,
    prenom: prenom,
    etat: etat,
    origine: origine,
  );
  return <String, Object?>{
    ...ligne,
    'version': 1,
    'eleve': <String, Object?>{
      ...(ligne['eleve']! as Map<String, Object?>),
      'matricule': 'RA-26-4817',
      'genre': 'male',
      'niveau': 'lecture_lente',
      'photo': false,
      'annee_naissance': 2018,
      'age': 8,
      'langue_cours': 'francais',
    },
    'famille': <String, Object?>{
      'fuseau': 'America/Toronto',
      'titulaire': <String, Object?>{
        'id': 't1',
        'prenom': 'Amina',
        'nom': 'Exemple',
        'langue': 'francais',
        'courriel': contact ? 'famille@example.org' : null,
        'whatsapp': contact ? '+1 555 0100' : null,
      },
      'contact_permis': contact,
    },
    'enseignants_disponibles': 1,
    'places_restantes': 3,
    'a_la_minute': aLaMinute,
    'creneau_groupe': origine != 'demande' || !avecGroupe
        ? null
        : <String, Object?>{
            'cle': 'c1',
            'nb_demandes': familles >= 2 ? 2 : 1,
            'familles': familles,
            'seuil': 2,
            'seuil_atteint': familles >= 2,
            'creer_possible': creerPossible,
            'demandes_tronquees': false,
            'demandes': <Object?>[
              <String, Object?>{
                'id': id,
                'cree_le': '2026-11-28T03:47:00.000000Z',
                'etat': etat,
                'eleve': <String, Object?>{'id': 'eleve-$id', 'prenom': prenom},
              },
              if (familles >= 2)
                <String, Object?>{
                  'id': 'd4',
                  'cree_le': '2026-11-29T08:00:00.000000Z',
                  'etat': 'a_traiter',
                  'eleve': <String, Object?>{'id': 'e4', 'prenom': 'Zakaria'},
                },
            ],
          },
    'historique': <Object?>[
      <String, Object?>{
        'geste': 'envoyee',
        'le': '2026-11-28T03:47:00.000000Z',
        'par': null,
        'parAgent': false,
      },
      if (etat != 'a_traiter')
        <String, Object?>{
          'geste': 'prendre_en_charge',
          'le': '2026-11-29T10:00:00.000000Z',
          'par': 'Khadija F.',
          'parAgent': false,
        },
    ],
    'gestes':
        gestes ??
        (origine == 'avant_vitrine'
            ? <Object?>['inviter_vitrine', 'fermer_demande']
            : <Object?>[
                if (etat == 'a_traiter') 'prendre_en_charge',
                'contre_proposer',
                'fermer_demande',
                if (creerPossible) 'creer_classe_depuis_demandes',
              ]),
    'liens': <String, Object?>{
      'dossier_eleve': 'eleve-$id',
      'dossier_famille': 'foyer-1',
    },
  };
}
