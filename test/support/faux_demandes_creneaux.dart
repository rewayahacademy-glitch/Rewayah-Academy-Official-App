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

/// Le seuil d'ouverture rendu par le serveur : le reglage
/// `groupe.minimum_lancement` de production ; jamais une autre valeur dans les
/// donnees de test.
const int seuilDeTest = 4;

/// L'instant d'il y a [minutes], au format du serveur : la date de reception
/// et l'attente (`now() - created_at` cote serveur) disent la meme chose.
String ilYA(int minutes) => DateTime.now()
    .toUtc()
    .subtract(Duration(minutes: minutes))
    .toIso8601String();

/// L'attente d'une demande de test : 4000 minutes (delai depasse) ou 90.
int attenteDeTest({required bool depassee}) => depassee ? 4000 : 90;

class FauxDemandesCreneaux implements PortDemandesCreneaux {
  FauxDemandesCreneaux({this.file, this.groupes, this.panne = false});

  final Map<String, Object?>? file;
  final Map<String, Object?>? groupes;
  final bool panne;
  final List<String> appels = <String>[];

  /// L'erreur que leve la prise en charge (un refus, ou une panne dont le
  /// resultat est inconnu).
  Exception? erreurPrendre;

  /// Sans [file] impose, le faux tient la file comme le serveur : un geste
  /// change l'etat de la ligne, et le filtre et les compteurs suivent.
  late final List<Map<String, Object?>> _lignes = <Map<String, Object?>>[
    for (final Object? l in fileDemandesCreneaux()['lignes']! as List<Object?>)
      Map<String, Object?>.of(l! as Map<String, Object?>),
  ];

  @override
  Future<PageDemandesCreneaux> uneParUne({
    String etat = 'a_traiter',
    String? curseur,
    int taille = 50,
  }) async {
    appels.add('lire:$etat');
    if (panne) throw StateError('panne');
    if (file case final Map<String, Object?> f) {
      return PageDemandesCreneaux.depuisJson(f);
    }
    return PageDemandesCreneaux.depuisJson(
      fileDemandesCreneaux(
        etat: etat,
        lignes: <Object?>[
          for (final Map<String, Object?> l in _lignes)
            if (etat == 'toutes' || l['etat'] == etat) l,
        ],
        compteurs: <String, Object?>{
          'a_traiter': _lignes.where(_aTraiter).length,
          'avant_vitrine': _lignes
              .where(
                (Map<String, Object?> l) =>
                    _aTraiter(l) && l['origine'] == 'avant_vitrine',
              )
              .length,
          'prise_en_charge': _lignes
              .where((Map<String, Object?> l) => l['etat'] == 'prise_en_charge')
              .length,
          'toutes': _lignes.length,
        },
      ),
    );
  }

  static bool _aTraiter(Map<String, Object?> l) => l['etat'] == 'a_traiter';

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
    final int i = _lignes.indexWhere(
      (Map<String, Object?> l) => l['id'] == demande,
    );
    if (i >= 0) {
      final Map<String, Object?> l = _lignes[i];
      _lignes[i] = ligneDemandeCreneau(
        demande,
        prenom: (l['eleve']! as Map<String, Object?>)['prenom']! as String,
        etat: 'prise_en_charge',
        depassee: l['attente_depassee'] == true,
        origine: l['origine']! as String,
        prisLeMinutes: 0,
      );
    }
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

  /// Les enseignants du cours individuel ; une erreur se leve.
  Object enseignantsDuCours = const <EnseignantDuCours>[
    EnseignantDuCours(
      id: 'ens-1',
      nom: 'Maryam Fictive',
      identifiant: 'RA-26-0001',
      etat: EtatEnseignantCours.libre,
    ),
    EnseignantDuCours(
      id: 'ens-2',
      nom: 'Salma Fictive',
      identifiant: 'RA-26-0002',
      etat: EtatEnseignantCours.horsDisponibilites,
    ),
    EnseignantDuCours(
      id: 'ens-3',
      nom: 'Zaynab Fictive',
      identifiant: 'RA-26-0003',
      etat: EtatEnseignantCours.pris,
    ),
  ];

  /// Le refus de la creation du cours individuel, ou `null`.
  Exception? refusIndividuel;

  @override
  Future<List<EnseignantDuCours>> enseignantsCoursIndividuel(
    String demande,
  ) async => switch (enseignantsDuCours) {
    final List<EnseignantDuCours> l => l,
    final Object e => throw Exception('$e'),
  };

  @override
  Future<ReponseGeste> creerCoursIndividuel(
    String demande, {
    required String enseignant,
    required String motif,
    required String cle,
  }) async {
    appels.add('individuel:$demande:$enseignant');
    if (refusIndividuel case final Exception e) throw e;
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
  int prisLeMinutes = 30,
}) => <String, Object?>{
  'id': id,
  'origine': origine,
  'source': origine == 'demande' ? 'personnalisee' : 'avant_vitrine',
  'source_mots': origine == 'demande'
      ? 'Une place de la vitrine'
      : 'Aucun horaire ne convenait, avant la vitrine',
  'etat': etat,
  'cree_le': ilYA(attenteDeTest(depassee: depassee)),
  'attente_minutes': attenteDeTest(depassee: depassee),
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
  // La famille a Toronto (son fuseau, comme dans la demande en entier) :
  // 13:00 chez elle, 19:00 a Paris, le meme creneau que « c1 ».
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
  'pris_en_charge': etat == 'prise_en_charge'
      ? <String, Object?>{
          'par': <String, Object?>{'id': 'p1', 'nom': 'Khadija F.'},
          'le': ilYA(prisLeMinutes),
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
  List<Object?>? lignes,
  String etat = 'a_traiter',
  Map<String, Object?>? compteurs,
}) => <String, Object?>{
  'version': 1,
  'etat': etat,
  'compteurs':
      compteurs ??
      <String, Object?>{
        'a_traiter': 2,
        'avant_vitrine': 1,
        'prise_en_charge': 1,
        'toutes': 3,
      },
  'reglages': <String, Object?>{
    'seuil_ouverture': seuilDeTest,
    'alerte_heures': 48,
  },
  'lignes':
      lignes ??
      <Object?>[
        ligneDemandeCreneau('d1', depassee: true),
        ligneDemandeCreneau('d2', prenom: 'Bilal', etat: 'prise_en_charge'),
        ligneDemandeCreneau('d3', prenom: 'Idris', origine: 'avant_vitrine'),
      ],
  'page': <String, Object?>{'taille': 50, 'fin': true, 'curseur_suivant': null},
};

/// Un eleve d'un creneau, demande recue il y a [minutes].
Map<String, Object?> demandeDuCreneau(
  String id,
  String eleve,
  String prenom, {
  int minutes = 90,
}) => <String, Object?>{
  'id': id,
  'cree_le': ilYA(minutes),
  'eleve': <String, Object?>{'id': eleve, 'prenom': prenom},
};

/// Le creneau « c1 » : pret a ouvrir, quatre demandes de trois familles au
/// seuil du reglage ([seuilDeTest]), un enseignant libre, une place restante
/// sur cinq.
Map<String, Object?> creneauPretDeTest() => <String, Object?>{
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
  'nb_demandes': 4,
  'seuil': seuilDeTest,
  'taille_classe': 5,
  // Un enseignant actif et un candidat pret : le serveur les separe.
  'enseignants_possibles': 2,
  'enseignants_actifs': 1,
  'candidats_a_recevoir': 1,
  'places_restantes': 1,
  'pret_a_ouvrir': true,
  'seuil_atteint': true,
  'familles': 3,
  'creer_possible': true,
  'demandes': <Object?>[
    demandeDuCreneau('d1', 'e1', 'Yusuf', minutes: 4000),
    demandeDuCreneau('d4', 'e4', 'Zakaria', minutes: 60),
    demandeDuCreneau('d5', 'e5', 'Hamza', minutes: 50),
    demandeDuCreneau('d6', 'e6', 'Ilyes', minutes: 40),
  ],
};

Map<String, Object?> groupesCreneaux({List<Object?>? groupes}) =>
    <String, Object?>{
      'version': 1,
      'seuil': seuilDeTest,
      'total_groupes': groupes?.length ?? 1,
      'groupes': groupes ?? <Object?>[creneauPretDeTest()],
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
  int familles = 3,
  bool contact = true,
  bool aLaMinute = false,
  bool avecGroupe = true,
  bool depassee = false,
  List<Object?>? gestes,
}) {
  final Map<String, Object?> ligne = ligneDemandeCreneau(
    id,
    prenom: prenom,
    etat: etat,
    origine: origine,
    depassee: depassee,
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
    'places_restantes': 1,
    'a_la_minute': aLaMinute,
    'creneau_groupe': origine != 'demande' || !avecGroupe
        ? null
        : <String, Object?>{
            'cle': 'c1',
            // Au seuil du reglage (4) quand plusieurs familles ont demande.
            'nb_demandes': familles >= 2 ? seuilDeTest : 1,
            'familles': familles,
            'seuil': seuilDeTest,
            'seuil_atteint': familles >= 2,
            'creer_possible': creerPossible,
            'demandes_tronquees': false,
            'demandes': <Object?>[
              <String, Object?>{
                'id': id,
                'cree_le': ligne['cree_le'],
                'etat': etat,
                'eleve': <String, Object?>{'id': 'eleve-$id', 'prenom': prenom},
              },
              if (familles >= 2)
                for (final (String d, String e, String p, int m)
                    in const <(String, String, String, int)>[
                      ('d4', 'e4', 'Zakaria', 60),
                      ('d5', 'e5', 'Hamza', 50),
                      ('d6', 'e6', 'Ilyes', 40),
                    ])
                  <String, Object?>{
                    'id': d,
                    'cree_le': ilYA(m),
                    'etat': 'a_traiter',
                    'eleve': <String, Object?>{'id': e, 'prenom': p},
                  },
            ],
          },
    'historique': <Object?>[
      <String, Object?>{
        'geste': 'envoyee',
        'le': ligne['cree_le'],
        'par': null,
        'parAgent': false,
      },
      if (etat != 'a_traiter')
        <String, Object?>{
          'geste': 'prendre_en_charge',
          'le': ilYA(30),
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
