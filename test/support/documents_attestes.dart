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
