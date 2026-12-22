// Des documents attestes d'exemple et un faux serveur.

import 'package:rewayah_academy/core/documents/carte_membre.dart';
import 'package:rewayah_academy/core/documents/documents_attestes.dart';

/// Un certificat d'exemple, tel que le serveur le rend.
Map<String, Object?> certificatJson({String langue = 'fr'}) =>
    <String, Object?>{
      'code': '7K2M9QXR4TBD',
      'emis_le': '2026-12-22T09:00:00Z',
      'expire_le': '2027-03-23T00:00:00Z',
      'imprime': <String, Object?>{
        'fait': 'eleve',
        'prenom': langue == 'ar' ? 'مريم' : 'Aïssatou',
        'nom': langue == 'ar' ? 'المثال' : 'Modèle',
        'genre': 'female',
        'matricule': 'RA-26-4817',
        'langue': langue,
        'membre_depuis': '2026-11-03',
        'classe': 'Classe Al-Fajr',
        'classe_depuis': '2026-11-10',
        'seances_semaine': 3,
        'minutes': 60,
        'individuel': false,
        'valable_jusqu_au': '2027-03-22',
      },
    };

/// Un exemplaire signe d'exemple ; [texte] : le texte signe.
Map<String, Object?> engagementJson({
  String langue = 'fr',
  String? signataire = 'Idris Modèle',
  String texte = 'Ce que nous faisons.\nUn texte d\'exemple.',
}) => <String, Object?>{
  'code': '3F8PXW2NQ6HT',
  'emis_le': '2026-12-22T09:00:00Z',
  'expire_le': null,
  'texte': texte,
  'imprime': <String, Object?>{
    'fait': 'enseignant',
    'prenom': 'Idris',
    'nom': 'Modèle',
    'genre': 'male',
    'matricule': 'RA-26-1203',
    'langue': langue,
    'sorte': 'teacher_nda',
    'version': '2026-10-jur',
    'signe_le': '2026-10-20T08:05:00Z',
    'signataire': signataire,
    'empreinte_texte': 'a1b2c3d4' * 8,
  },
};

/// Un recu d'exemple, pour [eleves] eleves.
Map<String, Object?> recuJson({String langue = 'fr', int eleves = 2}) =>
    <String, Object?>{
      'code': '5T8R3VWK2NQP',
      'emis_le': '2026-12-22T09:00:00Z',
      'expire_le': null,
      'imprime': <String, Object?>{
        'fait': 'tuteur',
        'prenom': langue == 'ar' ? 'أمينة' : 'Amina',
        'nom': langue == 'ar' ? 'المثال' : 'Modèle',
        'genre': 'female',
        'matricule': 'RA-26-1187',
        'langue': langue,
        'reference': 'RCH-2026-12-0042',
        'paye_le': '2026-12-20',
        'devise': 'USD',
        'total_mineur': 5500 * eleves,
        'frais_mineur': null,
        'lignes': <Object?>[
          for (int i = 0; i < eleves; i++)
            <String, Object?>{
              'prenom': langue == 'ar' ? 'مريم' : 'Élève ${i + 1}',
              'nom': langue == 'ar' ? 'المثال' : 'Modèle',
              'montant_mineur': 5500,
              'mois_debut': '2027-01-01',
              'nb_mois': i == 0 ? 1 : 3,
            },
        ],
      },
    };

/// Le serveur, faux.
class FauxPortAttestes implements PortDocumentsAttestes {
  /// Cree le serveur qui rend [documents].
  FauxPortAttestes(this.documents);

  /// Ce qui peut s'imprimer.
  final DocumentsPersonne documents;

  /// Les documents demandes : la sorte (ou « certificat ») et la langue.
  final List<(String, LangueCarte)> demandes = <(String, LangueCarte)>[];

  /// Ce que le serveur leve.
  Exception? refus;

  @override
  Future<DocumentsPersonne> lire(String? personneId) async => documents;

  @override
  Future<DocumentAtteste> engagement({
    required String personneId,
    required String sorte,
    required String version,
    required LangueCarte langue,
  }) async {
    if (refus case final Exception e) throw e;
    demandes.add((sorte, langue));
    return DocumentAtteste.depuis(engagementJson(langue: langue.name))!;
  }

  @override
  Future<DocumentAtteste> recu({
    required String paiementId,
    required LangueCarte langue,
  }) async {
    if (refus case final Exception e) throw e;
    demandes.add(('recu $paiementId', langue));
    return DocumentAtteste.depuis(recuJson(langue: langue.name))!;
  }

  @override
  Future<DocumentAtteste> certificat({
    required String eleveId,
    required LangueCarte langue,
  }) async {
    if (refus case final Exception e) throw e;
    demandes.add(('certificat', langue));
    return DocumentAtteste.depuis(certificatJson(langue: langue.name))!;
  }
}

/// Les nombres d'un contrat, comme le serveur les scelle.
const Map<String, Object?> chiffresContrat = <String, Object?>{
  'devise': 'USD',
  'part_enfant': 450,
  'part_adulte': 470,
  'part_absent': 500,
  'taux_enfant': 190,
  'taux_adulte': 157,
  'prix_enfant': 5500,
  'prix_adulte': 6500,
  'remise_2': 100,
  'remise_3': 150,
  'capacite_enfant': 5,
  'capacite_adulte': 6,
  'duree_enfant': 60,
  'duree_adulte': 90,
  'seances_semaine': 3,
  'jour_paie': 5,
};

/// Un contrat complet, ou l'une de ses annexes ([piece]), signe des deux cotes.
Map<String, Object?> contratJson({
  String langue = 'fr',
  bool famille = false,
  String piece = 'contrat',
  String nom = 'Idris Modèle',
  String texte = '1. Les deux parties\nUn texte d\'exemple.',
  Map<String, Object?>? parties,
  String etat = 'en_cours',
}) => <String, Object?>{
  'code': '9KTM4WQX2RBC',
  'emis_le': '2026-12-22T09:00:00Z',
  'expire_le': null,
  'texte': texte,
  'imprime': <String, Object?>{
    'fait': famille ? 'tuteur' : 'enseignant',
    'prenom': nom.split(' ').first,
    'nom': nom.split(' ').skip(1).join(' '),
    'nom_complet': nom,
    'genre': 'male',
    'matricule': 'RA-26-1203',
    'langue': langue,
    'piece': piece,
    'sorte': piece == 'remuneration'
        ? 'teacher_pay_conditions'
        : piece == 'conduite'
        ? 'teacher_conduct_code'
        : famille
        ? 'family_service_contract'
        : 'teacher_service_contract',
    'version': '2026-12-22',
    'signe_le': '2026-12-22T08:05:00Z',
    'date_effet': '2026-12-22',
    'signataire': nom,
    'academie_signataire': 'Yunus Exemple',
    'academie_fonction': 'fondateur_directeur',
    'academie_signe_le': '2026-12-20T16:40:00Z',
    'etat_contrat': etat,
    'empreinte_texte': 'a1b2c3d4' * 8,
    'parties':
        parties ??
        (famille
            ? <String, Object?>{
                'pays': 'FR',
                'eleves': <Object?>[
                  <String, Object?>{
                    'prenom': 'Mariam',
                    'matricule': 'RA-26-4817',
                    'mineur': true,
                  },
                  <String, Object?>{
                    'prenom': 'Sulayman',
                    'matricule': 'RA-26-4818',
                    'mineur': true,
                  },
                ],
              }
            : <String, Object?>{'pays': 'EG'}),
    'chiffres': piece == 'contrat' || piece == 'remuneration'
        ? chiffresContrat
        : null,
  },
};

Map<String, Object?> _demarche(
  String code,
  String langue,
  Map<String, Object?> faits,
) => <String, Object?>{
  'code': code,
  'emis_le': '2026-12-22T09:00:00Z',
  'expire_le': null,
  'imprime': <String, Object?>{
    'fait': 'enseignant',
    'prenom': 'Idris',
    'nom': 'Modèle',
    'nom_complet': 'Idris Modèle',
    'genre': 'male',
    'matricule': 'RA-26-1203',
    'langue': langue,
    'parties': <String, Object?>{'pays': 'EG', 'naissance': '1994-03-12'},
    ...faits,
  },
};

/// Une attestation de collaboration.
Map<String, Object?> collaborationJson({String langue = 'fr'}) =>
    _demarche('4C7HJ2MXK9TR', langue, <String, Object?>{
      'sorte': 'attestation_collaboration',
      'depuis': '2026-10-20',
      'classes': 3,
      'du': '2026-10-20',
      'au': '2026-12-22',
      'seances': 61,
      'minutes': 3725,
      'contrat_signe_le': '2026-12-22',
      'contrat_version': '2026-12-22',
      'valable_jusqu_au': '2027-03-22',
    });

/// Un releve d'activite de [mois] mois.
Map<String, Object?> activiteJson({String langue = 'fr', int mois = 3}) =>
    _demarche('8W3RQK5TX2HN', langue, <String, Object?>{
      'sorte': 'releve_activite',
      'du': '2026-10-01',
      'au': '2026-12-31',
      'arrete_le': '2026-12-22',
      'lignes': <Object?>[
        for (int i = 0; i < mois; i++)
          <String, Object?>{
            'mois': DateTime.utc(
              2026,
              10 + i,
            ).toIso8601String().substring(0, 10),
            'seances': 12 + i,
            'minutes': 725 + 31 * i,
          },
      ],
      'seances': 12 * mois,
      'minutes': 725 * mois,
    });

/// Un releve de [n] versements.
Map<String, Object?> versementsJson({String langue = 'fr', int n = 3}) =>
    _demarche('2N6TBX9WK4QM', langue, <String, Object?>{
      'sorte': 'releve_versements',
      'du': '2026-10-01',
      'au': '2027-12-31',
      'arrete_le': '2026-12-22',
      'lignes': <Object?>[
        for (int i = 0; i < n; i++)
          <String, Object?>{
            'verse_le': DateTime.utc(
              2026,
              11 + i,
              4,
            ).toIso8601String().substring(0, 10),
            'mois': DateTime.utc(
              2026,
              10 + i,
            ).toIso8601String().substring(0, 10),
            'montant_mineur': 14250 + 1015 * i,
            'devise': 'USD',
            'moyen': i.isEven ? 'virement_bancaire' : 'mobile_money',
            'reference': 'WISE-20${100 + i}',
          },
      ],
      'totaux': <Object?>[
        <String, Object?>{'devise': 'USD', 'montant_mineur': 1425000},
      ],
    });
