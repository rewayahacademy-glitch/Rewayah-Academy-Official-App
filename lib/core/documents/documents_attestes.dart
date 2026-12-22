// Les documents que l'academie atteste, en plus de la carte de membre :
// l'exemplaire d'un engagement signe et le certificat d'inscription. Le serveur
// lit les faits, les scelle et rend un code ; l'ecran les dessine.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `FutureProviderFamily` n'est pas exporte par l'entree principale.
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import 'carte_membre.dart' show LangueCarte;

/// Un engagement que la personne a signe.
@immutable
class EngagementSigne {
  /// Cree l'engagement.
  const EngagementSigne({
    required this.sorte,
    required this.version,
    required this.signeLe,
    required this.langues,
  });

  /// La sorte, telle que la base la nomme (`teacher_nda`).
  final String sorte;

  /// La version signee.
  final String version;

  /// Quand.
  final DateTime signeLe;

  /// Les langues ou le texte de cette version est garde ; vide : il ne peut pas
  /// s'imprimer.
  final List<LangueCarte> langues;
}

/// Ce qui peut s'imprimer pour une personne.
@immutable
class DocumentsPersonne {
  /// Cree la liste.
  const DocumentsPersonne({
    this.engagements = const <EngagementSigne>[],
    this.certificat = false,
    this.classe,
  });

  /// Lit la reponse de `documents_personne`.
  factory DocumentsPersonne.depuis(Object? brut) {
    if (brut is! Map) return const DocumentsPersonne();
    final Object? c = brut['certificat'];
    return DocumentsPersonne(
      engagements: <EngagementSigne>[
        if (brut['engagements'] case final List<Object?> l)
          for (final Object? e in l)
            if (e case <Object?, Object?>{
              'sorte': final String sorte,
              'version': final String version,
              'signe_le': final String quand,
            })
              if (DateTime.tryParse(quand) case final DateTime d)
                EngagementSigne(
                  sorte: sorte,
                  version: version,
                  signeLe: d,
                  langues: _langues(e['langues']),
                ),
      ],
      certificat: c is Map,
      classe: c is Map ? c['classe'] as String? : null,
    );
  }

  /// Ses engagements, du plus recent au plus ancien.
  final List<EngagementSigne> engagements;

  /// Vrai si la direction peut lui creer un certificat d'inscription.
  final bool certificat;

  /// Sa classe ; sans elle, le certificat ne se cree pas.
  final String? classe;

  /// Vrai s'il y a quelque chose a montrer.
  bool get estVide => engagements.isEmpty && !certificat;
}

List<LangueCarte> _langues(Object? v) => <LangueCarte>[
  if (v is List)
    for (final LangueCarte l in LangueCarte.values)
      if (v.contains(l.name)) l,
];

/// Ce qu'un document atteste.
enum SorteAttestee {
  /// L'inscription d'un eleve.
  certificat,

  /// Le texte qu'une personne a signe.
  engagement,

  /// Un paiement.
  recu,

  /// La collaboration d'un enseignant independant.
  collaboration,

  /// Ses seances et ses heures, mois par mois.
  activite,

  /// Ce que l'academie lui a verse.
  versements,
}

/// Une ligne d'un recu : pour qui, combien, quels mois.
@immutable
class LigneRecu {
  /// Cree la ligne.
  const LigneRecu({
    required this.nom,
    required this.montantMineur,
    this.moisDebut,
    this.mois = 0,
  });

  /// Le prenom et le nom de l'eleve.
  final String nom;

  /// La somme, en unites mineures.
  final int montantMineur;

  /// Le premier mois paye, ou `null`.
  final DateTime? moisDebut;

  /// Le nombre de mois.
  final int mois;
}

/// Un document emis, pret a dessiner.
@immutable
class DocumentAtteste {
  /// Cree le document.
  const DocumentAtteste({
    required this.code,
    required this.emisLe,
    required this.imprime,
    this.expireLe,
    this.texte,
  });

  /// Lit la reponse du serveur ; `null` si elle est illisible.
  static DocumentAtteste? depuis(Object? brut) => switch (brut) {
    <Object?, Object?>{
      'code': final String code,
      'emis_le': final String emis,
      'imprime': final Map<Object?, Object?> imprime,
    } =>
      switch (DateTime.tryParse(emis)) {
        final DateTime d => DocumentAtteste(
          code: code,
          emisLe: d,
          expireLe: DateTime.tryParse('${brut['expire_le']}'),
          imprime: imprime.map(
            (Object? k, Object? v) => MapEntry<String, Object?>('$k', v),
          ),
          texte: brut['texte'] as String?,
        ),
        null => null,
      },
    _ => null,
  };

  /// Le code de verification.
  final String code;

  /// Le jour ou il a ete emis.
  final DateTime emisLe;

  /// Jusqu'a quand il vaut ; `null` : sans limite.
  final DateTime? expireLe;

  /// Les faits imprimes, tels que le serveur les a scelles.
  final Map<String, Object?> imprime;

  /// Le texte exact de l'engagement signe.
  final String? texte;

  /// Ce qu'il atteste.
  SorteAttestee get sorte => texte != null
      ? SorteAttestee.engagement
      : switch (imprime['sorte']) {
          'attestation_collaboration' => SorteAttestee.collaboration,
          'releve_activite' => SorteAttestee.activite,
          'releve_versements' => SorteAttestee.versements,
          _ when imprime.containsKey('total_mineur') => SorteAttestee.recu,
          _ => SorteAttestee.certificat,
        };

  /// Les lignes d'un recu.
  List<LigneRecu> get lignesRecu => <LigneRecu>[
    if (imprime['lignes'] case final List<Object?> l)
      for (final Object? x in l)
        if (x case <Object?, Object?>{'montant_mineur': final num m})
          LigneRecu(
            nom: '${x['prenom'] ?? ''} ${x['nom'] ?? ''}'.trim(),
            montantMineur: m.toInt(),
            moisDebut: DateTime.tryParse('${x['mois_debut']}'),
            mois: switch (x['nb_mois']) {
              final num n => n.toInt(),
              _ => 0,
            },
          ),
  ];

  /// Un fait en toutes lettres ; vide s'il manque.
  String fait(String cle) => switch (imprime[cle]) {
    final Object v => '$v',
    null => '',
  };

  /// Un fait qui est un nombre.
  int nombre(String cle) => switch (imprime[cle]) {
    final num n => n.toInt(),
    _ => 0,
  };

  /// Un fait qui est une date.
  DateTime? date(String cle) => DateTime.tryParse(fait(cle));

  /// La langue du document.
  LangueCarte get langue => LangueCarte.values.firstWhere(
    (LangueCarte l) => l.name == fait('langue'),
    orElse: () => LangueCarte.fr,
  );

  /// Le prenom et le nom.
  String get nomComplet => '${fait('prenom')} ${fait('nom')}'.trim();

  /// `7K2M-9QXR-4TBD`.
  String get codeLisible => <String>[
    for (int i = 0; i + 4 <= code.length; i += 4) code.substring(i, i + 4),
  ].join('-');
}

/// Le serveur des documents attestes.
abstract interface class PortDocumentsAttestes {
  /// Ce qui peut s'imprimer pour [personneId] ; `null` : la personne connectee.
  Future<DocumentsPersonne> lire(String? personneId);

  /// L'exemplaire d'un engagement signe.
  Future<DocumentAtteste> engagement({
    required String personneId,
    required String sorte,
    required String version,
    required LangueCarte langue,
  });

  /// Le certificat d'inscription d'un eleve.
  Future<DocumentAtteste> certificat({
    required String eleveId,
    required LangueCarte langue,
  });

  /// Le recu du paiement auquel appartient [paiementId].
  Future<DocumentAtteste> recu({
    required String paiementId,
    required LangueCarte langue,
  });
}

/// Le port ; `null` tant que le serveur ne le sert pas.
final Provider<PortDocumentsAttestes?> portDocumentsAttestesProvider =
    Provider<PortDocumentsAttestes?>((Ref _) => null);

/// Ce qui peut s'imprimer pour une personne. Sans port, rien.
final FutureProviderFamily<DocumentsPersonne, String?>
documentsPersonneProvider = FutureProvider.autoDispose
    .family<DocumentsPersonne, String?>(
      (Ref ref, String? personneId) async =>
          await ref.watch(portDocumentsAttestesProvider)?.lire(personneId) ??
          const DocumentsPersonne(),
      retry: (int _, Object _) => null,
    );
