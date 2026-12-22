// Des contrats d'exemple et deux faux serveurs. Les noms sont inventes.

import 'package:rewayah_academy/core/contrats/contrats.dart';
import 'package:rewayah_academy/core/documents/carte_membre.dart';
import 'package:rewayah_academy/core/documents/documents_attestes.dart';

import 'documents_attestes.dart';

const String _texteFr =
    'Ce contrat lie l\'académie et un enseignant indépendant.\n\n'
    '1. Votre mission\n'
    'Vous enseignez le Coran en ligne. Vos tâches sont :\n'
    '- donner les séances des classes que vous avez acceptées ;\n'
    '- remplir le point de fin de séance.\n\n'
    '2. Votre statut d\'indépendant\n'
    'Vous êtes un enseignant indépendant, prestataire de services.';
const String _texteAr =
    'يربط هذا العقد بين الأكاديمية ومعلّم مستقل.\n\n'
    '1. عملك\n'
    'تعلّم القرآن عبر الإنترنت. ومهامك هي:\n'
    '- أن تقدّم حصص الفصول التي قبلتها؛\n'
    '- أن تكتب ملخّص نهاية الحصة.\n\n'
    '2. صفتك: معلّم مستقل\n'
    'أنت معلّم مستقل تقدّم خدمة.';

/// La reponse de `contrat_lire` quand un contrat attend.
Map<String, Object?> contratALireJson({
  String langue = 'fr',
  bool famille = false,
  String? nom = 'Idris Modele',
  bool delaiOuvert = true,
  String empreinte = 'e1',
  List<Object?>? points,
  String? texte,
}) {
  final String corps = texte ?? (langue == 'ar' ? _texteAr : _texteFr);
  return <String, Object?>{
    'sorte': famille ? 'family_service_contract' : 'teacher_service_contract',
    'a_signer': true,
    'signature': null,
    'version': '2026-12-22',
    'langue': langue,
    'empreinte': '$empreinte-$langue',
    'points':
        points ??
        <Object?>[
          <String, Object?>{
            'titre': langue == 'ar' ? 'أنت مستقل' : 'Vous êtes indépendant',
            'texte': langue == 'ar'
                ? 'تختار الساعات التي تعرضها.'
                : 'Vous choisissez les heures que vous proposez.',
          },
          <String, Object?>{
            'titre': langue == 'ar' ? 'لك أن تغادر' : 'Vous pouvez partir',
            'texte': langue == 'ar'
                ? 'إشعار قبل 14 يومًا من الطرفين.'
                : '14 jours de préavis, des deux côtés.',
          },
        ],
    'pieces': <Object?>[
      for (final String p
          in famille
              ? <String>['contrat']
              : <String>[
                  'contrat',
                  'conduite',
                  'cadre',
                  'remuneration',
                  'information',
                ])
        <String, Object?>{
          'piece': p,
          'sorte': 's-$p',
          'version': p == 'cadre' ? '2026-11-07' : '2026-12-22',
          'texte': corps,
        },
    ],
    'signer_avant': '2027-01-05',
    'academie_nom': 'Sami Exemple',
    'academie_fonction': 'fondateur_directeur',
    'academie_signe_le': '2026-12-22T10:00:00Z',
    'partie': <String, Object?>{
      'nom': famille ? (nom == null ? null : 'Amina Exemple') : nom,
      'matricule': famille ? 'RA-26-1187' : 'RA-26-1203',
      'pays': 'GN',
      'eleves': famille
          ? <Object?>[
              <String, Object?>{'prenom': 'Nour', 'matricule': 'RA-26-4817'},
              <String, Object?>{'prenom': 'Bilal', 'matricule': 'RA-26-4818'},
            ]
          : null,
    },
    'chiffres': const <String, Object?>{'retractation': 14},
    'delai_ouvert': famille && delaiOuvert,
  };
}

/// Un contrat signe, tel que le serveur le rend.
Map<String, Object?> contratSigneJson({
  String id = 'c1',
  bool famille = false,
  String version = '2026-12-22',
  String signeLe = '2026-12-23T08:05:00Z',
  String etat = 'en_cours',
  List<String> langues = const <String>['ar', 'fr'],
}) => <String, Object?>{
  'id': id,
  'sorte': famille ? 'family_service_contract' : 'teacher_service_contract',
  'version': version,
  'langue': langues.first,
  'nom': famille ? 'Amina Exemple' : 'Idris Modele',
  'signe_le': signeLe,
  'etat': etat,
  'langues': langues,
  'pieces': famille
      ? const <String>['contrat']
      : const <String>[
          'contrat',
          'conduite',
          'cadre',
          'remuneration',
          'information',
        ],
  'academie_nom': 'Sami Exemple',
  'academie_fonction': 'fondateur_directeur',
  'academie_signe_le': '2026-12-22T10:00:00Z',
};

/// La reponse de `contrats_direction` : l'enseignant pret, la famille en
/// vigueur.
Map<String, Object?> contratsDirectionJson({int familles = 3}) =>
    <String, Object?>{
      'delai_signature_jours': 14,
      'versions': <Object?>[
        const <String, Object?>{
          'sorte': 'teacher_service_contract',
          'version': '2026-12-22',
          'etat': 'prete',
          'en_vigueur_le': null,
          'signes': 0,
        },
        const <String, Object?>{
          'sorte': 'family_service_contract',
          'version': '2026-12-22',
          'etat': 'en_vigueur',
          'en_vigueur_le': '2026-12-22T10:00:00Z',
          'signer_avant': '2027-01-05',
          'signataire_nom': 'Sami Exemple',
          'signataire_fonction': 'fondateur_directeur',
          'signes': 1,
        },
      ],
      'personnes': <Object?>[
        const <String, Object?>{
          'sorte': 'teacher_service_contract',
          'profil_id': 'p1',
          'nom': 'Idris Modele',
          'matricule': 'RA-26-1203',
          'ancien_version': '2026-10-jur',
          'ancien_signe_le': '2026-10-20T08:05:00Z',
        },
        const <String, Object?>{
          'sorte': 'teacher_service_contract',
          'profil_id': 'p2',
          'nom': 'Salma Modele',
          'matricule': 'RA-26-1204',
        },
        for (int i = 1; i < familles; i++)
          <String, Object?>{
            'sorte': 'family_service_contract',
            'profil_id': 'f$i',
            'nom': 'Famille Exemple $i',
            'matricule': 'RA-26-${2000 + i}',
          },
        const <String, Object?>{
          'sorte': 'family_service_contract',
          'profil_id': 'f0',
          'nom': 'Amina Exemple',
          'matricule': 'RA-26-1187',
          'contrat_id': 'c9',
          'version': '2026-12-22',
          'signe_le': '2026-12-23T08:05:00Z',
          'attendre_delai': true,
        },
      ],
    };

/// Le serveur des contrats, faux.
class FauxPortContrats implements PortContrats {
  /// Cree le serveur ; [lu] rend la reponse de `contrat_lire` par langue.
  FauxPortContrats({
    this.lu,
    this.documents = const ContratsPersonne(),
    this.donnees = const IdentitePapiers(),
  });

  /// La reponse de `contrat_lire`.
  Object? Function(LangueCarte langue)? lu;

  /// Ce qui se relit et s'imprime.
  ContratsPersonne documents;

  /// L'identite gardee.
  IdentitePapiers donnees;

  /// Ce que la prochaine demande leve.
  Exception? refus;

  /// Ce que la signature leve ; la lecture, elle, repond.
  Exception? refusSignature;

  /// Les signatures recues.
  final List<
    ({ContratALire contrat, String nom, bool religion, bool? debutImmediat})
  >
  signatures = [];

  /// Les papiers et exemplaires demandes.
  final List<
    ({
      String quoi,
      LangueCarte langue,
      DateTime? du,
      DateTime? au,
      Set<ChampPapier> champs,
    })
  >
  demandes = [];

  @override
  Future<EtatContrat> lire(LangueCarte langue) async {
    if (refus case final Exception e) throw e;
    return EtatContrat.depuis(lu?.call(langue));
  }

  @override
  Future<ContratSigne> signer({
    required ContratALire contrat,
    required String nom,
    required bool religion,
    bool? debutImmediat,
  }) async {
    if (refusSignature case final Exception e) throw e;
    signatures.add((
      contrat: contrat,
      nom: nom,
      religion: religion,
      debutImmediat: debutImmediat,
    ));
    return ContratSigne.depuis(
      contratSigneJson(langues: <String>[contrat.langue.name]),
    )!;
  }

  @override
  Future<List<PieceLue>> relire(String contratId, LangueCarte langue) async =>
      piecesDepuis(contratALireJson(langue: langue.name));

  @override
  Future<IdentitePapiers> identite() async => donnees;

  @override
  Future<IdentitePapiers> enregistrerIdentite(IdentitePapiers identite) async {
    if (refus case final Exception e) throw e;
    return donnees = identite;
  }

  @override
  Future<ContratsPersonne> personne(String? personneId) async => documents;

  @override
  Future<DocumentAtteste> imprimer({
    required String contratId,
    required PieceContrat piece,
    required LangueCarte langue,
    Set<ChampPapier> champs = const <ChampPapier>{},
  }) async => _emettre('$contratId ${piece.name}', langue, champs: champs);

  @override
  Future<DocumentAtteste> papier({
    required String personneId,
    required PapierDemarche papier,
    required LangueCarte langue,
    DateTime? du,
    DateTime? au,
    Set<ChampPapier> champs = const <ChampPapier>{},
  }) async => _emettre(papier.name, langue, du: du, au: au, champs: champs);

  DocumentAtteste _emettre(
    String quoi,
    LangueCarte langue, {
    required Set<ChampPapier> champs,
    DateTime? du,
    DateTime? au,
  }) {
    if (refus case final Exception e) throw e;
    demandes.add((quoi: quoi, langue: langue, du: du, au: au, champs: champs));
    return DocumentAtteste.depuis(engagementJson(langue: langue.name))!;
  }
}

/// Le serveur cote direction, faux.
class FauxPortContratsDirection implements PortContratsDirection {
  /// Cree le serveur.
  FauxPortContratsDirection([Map<String, Object?>? json])
    : json = json ?? contratsDirectionJson();

  /// La reponse de `contrats_direction`.
  Map<String, Object?> json;

  /// Ce que la prochaine demande leve.
  Exception? refus;

  /// La reponse de `contrat_apercu` ; un exemple court sinon.
  Object? Function(LangueCarte langue)? apercuJson;

  /// Les mises en vigueur recues.
  final List<(SorteContratComplet, String, FonctionSignataire)> gestes = [];

  @override
  Future<ContratsDirection> lire() async {
    if (refus case final Exception e) throw e;
    return ContratsDirection.depuis(json);
  }

  @override
  Future<ApercuContrat> apercu(
    SorteContratComplet sorte,
    String version,
    LangueCarte langue,
  ) async => apercuDepuis(
    apercuJson?.call(langue) ?? contratALireJson(langue: langue.name),
  );

  @override
  Future<ContratsDirection> mettreEnVigueur({
    required VersionContratComplet version,
    required String nom,
    required FonctionSignataire fonction,
  }) async {
    if (refus case final Exception e) throw e;
    gestes.add((version.sorte, nom, fonction));
    return ContratsDirection.depuis(<String, Object?>{...json, 'prevenus': 2});
  }
}
