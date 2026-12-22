// Les contrats complets : ce qu'une personne a a signer, ce qu'elle a signe, et
// les papiers qu'elle peut demander. Le serveur remplit le texte avec les
// reglages du moment ; l'ecran le montre tel quel et rend l'empreinte de ce qui
// a ete lu, pour que l'on ne signe jamais autre chose.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `FutureProviderFamily` n'est pas exporte par l'entree principale.
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../documents/carte_membre.dart' show LangueCarte;
import '../documents/documents_attestes.dart' show DocumentAtteste;

/// Le contrat d'une personne, selon ce qu'elle est pour l'academie.
enum SorteContratComplet {
  /// L'enseignant independant.
  enseignant('teacher_service_contract'),

  /// La famille, ou l'eleve adulte qui paie pour lui-meme.
  famille('family_service_contract');

  const SorteContratComplet(this.valeurBase);

  /// Le nom que la base donne a cette sorte.
  final String valeurBase;

  /// La sorte de [v], ou `null`.
  static SorteContratComplet? depuis(Object? v) {
    for (final SorteContratComplet s in values) {
      if (s.valeurBase == v) return s;
    }
    return null;
  }
}

/// Un texte du contrat : le contrat lui-meme, ou l'une de ses annexes.
enum PieceContrat {
  /// Le contrat.
  contrat,

  /// Annexe 1, le code de conduite.
  conduite,

  /// Annexe 2, le cadre religieux et pedagogique.
  cadre,

  /// Annexe 3, les conditions de remuneration.
  remuneration,

  /// Annexe 4, les visites, les mesures et l'enregistrement.
  information;

  /// La piece de [v], ou `null` quand cette version ne la connait pas.
  static PieceContrat? depuis(Object? v) {
    for (final PieceContrat p in values) {
      if (p.name == v) return p;
    }
    return null;
  }
}

/// Un texte a lire, entier.
@immutable
class PieceLue {
  /// Cree la piece.
  const PieceLue({
    required this.piece,
    required this.version,
    required this.texte,
  });

  /// Laquelle.
  final PieceContrat piece;

  /// Sa version.
  final String version;

  /// Son texte, articles separes par une ligne vide.
  final String texte;

  static List<PieceLue> _liste(Object? v) => <PieceLue>[
    if (v is List)
      for (final Object? x in v)
        if (x case <Object?, Object?>{
          'version': final String version,
          'texte': final String texte,
        })
          if (PieceContrat.depuis(x['piece']) case final PieceContrat p)
            PieceLue(piece: p, version: version, texte: texte),
  ];
}

/// La fonction de la personne qui signe pour l'academie.
enum FonctionSignataire {
  /// Directeur.
  directeur('directeur'),

  /// Fondateur et directeur.
  fondateurDirecteur('fondateur_directeur'),

  /// Representant autorise.
  representant('representant');

  const FonctionSignataire(this.valeurBase);

  /// Le nom que la base donne a cette fonction.
  final String valeurBase;

  /// La fonction de [v], ou `null`.
  static FonctionSignataire? depuis(Object? v) {
    for (final FonctionSignataire f in values) {
      if (f.valeurBase == v) return f;
    }
    return null;
  }
}

/// La signature de l'academie : qui, a quel titre, quand.
@immutable
class SignatureAcademie {
  /// Cree la signature.
  const SignatureAcademie({
    required this.nom,
    required this.fonction,
    required this.le,
  });

  static SignatureAcademie? _depuis(Map<Object?, Object?> m) => switch ((
    m['academie_nom'],
    FonctionSignataire.depuis(m['academie_fonction']),
    DateTime.tryParse('${m['academie_signe_le']}'),
  )) {
    (final String nom, final FonctionSignataire f, final DateTime le) =>
      SignatureAcademie(nom: nom, fonction: f, le: le),
    _ => null,
  };

  /// Le nom ecrit au moment de signer.
  final String nom;

  /// Sa fonction.
  final FonctionSignataire fonction;

  /// Quand.
  final DateTime le;
}

/// Un point important d'un contrat.
typedef PointContrat = ({String titre, String texte});

List<PointContrat> _points(Object? v) => <PointContrat>[
  if (v is List)
    for (final Object? p in v)
      if (p case <Object?, Object?>{
        'titre': final String titre,
        'texte': final String texte,
      })
        (titre: titre, texte: texte),
];

/// Ce que la direction relit avant de signer : les points, puis les textes.
typedef ApercuContrat = ({List<PointContrat> points, List<PieceLue> pieces});

/// Lit la reponse de `contrat_apercu`.
ApercuContrat apercuDepuis(Object? brut) => (
  points: _points(brut is Map ? brut['points'] : null),
  pieces: piecesDepuis(brut),
);

/// Un contrat a signer, rempli pour la personne connectee.
@immutable
class ContratALire {
  /// Cree le contrat.
  const ContratALire({
    required this.version,
    required this.langue,
    required this.empreinte,
    required this.pieces,
    this.points = const <PointContrat>[],
    this.signerAvant,
    this.academie,
    this.nom,
    this.matricule,
    this.pays,
    this.eleves = const <String>[],
    this.demandeDebut = false,
    this.joursDebut,
  });

  static ContratALire? _depuis(Map<Object?, Object?> m) {
    final List<PieceLue> pieces = PieceLue._liste(m['pieces']);
    final Object? partie = m['partie'];
    final Object? chiffres = m['chiffres'];
    return switch ((m['version'], m['langue'], m['empreinte'])) {
      (final String version, final String langue, final String empreinte)
          when pieces.isNotEmpty =>
        ContratALire(
          version: version,
          langue: LangueCarte.values.firstWhere(
            (LangueCarte l) => l.name == langue,
            orElse: () => LangueCarte.fr,
          ),
          empreinte: empreinte,
          pieces: pieces,
          points: _points(m['points']),
          signerAvant: DateTime.tryParse('${m['signer_avant']}'),
          academie: SignatureAcademie._depuis(m),
          nom: partie is Map ? partie['nom'] as String? : null,
          matricule: partie is Map ? partie['matricule'] as String? : null,
          pays: partie is Map ? partie['pays'] as String? : null,
          eleves: <String>[
            if (partie is Map)
              if (partie['eleves'] case final List<Object?> l)
                for (final Object? e in l)
                  if (e case <Object?, Object?>{'prenom': final String p}) p,
          ],
          demandeDebut: m['delai_ouvert'] == true,
          joursDebut: chiffres is Map ? chiffres['retractation'] as int? : null,
        ),
      _ => null,
    };
  }

  /// La version en vigueur.
  final String version;

  /// La langue lue.
  final LangueCarte langue;

  /// L'empreinte de tout ce qui est montre : elle repart avec la signature.
  final String empreinte;

  /// Le contrat, puis ses annexes.
  final List<PieceLue> pieces;

  /// Les points importants, en quelques phrases.
  final List<PointContrat> points;

  /// Le jour avant lequel la direction attend la signature.
  final DateTime? signerAvant;

  /// La signature de l'academie, donnee en premier.
  final SignatureAcademie? academie;

  /// Le nom que porte le contrat ; `null` tant que l'enseignant n'a pas donne
  /// le sien en lettres latines.
  final String? nom;

  /// Le matricule.
  final String? matricule;

  /// Le code du pays de residence.
  final String? pays;

  /// Les prenoms des eleves inscrits (contrat de la famille).
  final List<String> eleves;

  /// Vrai quand la famille doit dire si les cours commencent pendant le delai
  /// pour changer d'avis.
  final bool demandeDebut;

  /// La duree de ce delai, en jours.
  final int? joursDebut;
}

/// Ou en est un contrat signe.
enum EtatContratSigne {
  /// Il lie les deux parties.
  enCours('en_cours'),

  /// Une version suivante a ete signee.
  remplace('remplace'),

  /// La collaboration ou l'inscription est finie.
  fini('fini');

  const EtatContratSigne(this.valeurBase);

  /// Le nom que la base donne a cet etat.
  final String valeurBase;
}

/// Un contrat signe.
@immutable
class ContratSigne {
  /// Cree le contrat.
  const ContratSigne({
    required this.id,
    required this.sorte,
    required this.version,
    required this.signeLe,
    this.langues = const <LangueCarte>[LangueCarte.fr],
    this.pieces = const <PieceContrat>[PieceContrat.contrat],
    this.nom,
    this.academie,
    this.etat = EtatContratSigne.enCours,
  });

  /// Lit la reponse du serveur ; `null` si elle est illisible.
  static ContratSigne? depuis(Object? brut) => switch (brut) {
    <Object?, Object?>{
      'id': final String id,
      'version': final String version,
      'signe_le': final String quand,
    } =>
      switch ((
        SorteContratComplet.depuis(brut['sorte']),
        DateTime.tryParse(quand),
      )) {
        (final SorteContratComplet sorte, final DateTime le) => ContratSigne(
          id: id,
          sorte: sorte,
          version: version,
          signeLe: le,
          langues: <LangueCarte>[
            if (brut['langues'] case final List<Object?> l)
              for (final LangueCarte x in LangueCarte.values)
                if (l.contains(x.name)) x,
          ],
          pieces: <PieceContrat>[
            if (brut['pieces'] case final List<Object?> l)
              for (final Object? p in l) ?PieceContrat.depuis(p),
          ],
          nom: brut['nom'] as String?,
          academie: SignatureAcademie._depuis(brut),
          etat: EtatContratSigne.values.firstWhere(
            (EtatContratSigne e) => e.valeurBase == brut['etat'],
            orElse: () => EtatContratSigne.enCours,
          ),
        ),
        _ => null,
      },
    _ => null,
  };

  /// L'identifiant.
  final String id;

  /// La sorte.
  final SorteContratComplet sorte;

  /// La version signee.
  final String version;

  /// Quand la personne a signe.
  final DateTime signeLe;

  /// Les langues gardees : celle qui a ete lue, et le francais.
  final List<LangueCarte> langues;

  /// Le contrat et ses annexes.
  final List<PieceContrat> pieces;

  /// Le nom signe.
  final String? nom;

  /// La signature de l'academie.
  final SignatureAcademie? academie;

  /// Ou il en est aujourd'hui.
  final EtatContratSigne etat;
}

/// Ce que la personne connectee voit de son contrat.
@immutable
class EtatContrat {
  /// Cree l'etat.
  const EtatContrat({this.sorte, this.aLire, this.signature});

  /// Lit la reponse de `contrat_lire`.
  factory EtatContrat.depuis(Object? brut) => brut is! Map
      ? const EtatContrat()
      : EtatContrat(
          sorte: SorteContratComplet.depuis(brut['sorte']),
          signature: ContratSigne.depuis(brut['signature']),
          aLire: brut['a_signer'] == true
              ? ContratALire._depuis(brut.cast<Object?, Object?>())
              : null,
        );

  /// La sorte de contrat de cette personne ; `null` : aucun.
  final SorteContratComplet? sorte;

  /// Ce qui attend sa signature.
  final ContratALire? aLire;

  /// Ce qu'elle a deja signe.
  final ContratSigne? signature;

  /// Vrai quand il n'y a rien a lire ni a relire.
  bool get estVide => aLire == null && signature == null;
}

/// Ce que l'enseignant donne pour ses papiers. Seul le nom est necessaire ; le
/// reste ne s'imprime que la ou il le choisit.
@immutable
class IdentitePapiers {
  /// Cree l'identite.
  const IdentitePapiers({
    this.nom,
    this.pays,
    this.naissance,
    this.nationalite,
    this.adresse,
    this.pieceFin,
  });

  /// Lit la reponse de `contrat_identite`.
  factory IdentitePapiers.depuis(Object? brut) => brut is! Map
      ? const IdentitePapiers()
      : IdentitePapiers(
          nom: brut['nom'] as String?,
          pays: brut['pays'] as String?,
          naissance: DateTime.tryParse('${brut['naissance']}'),
          nationalite: brut['nationalite'] as String?,
          adresse: brut['adresse'] as String?,
          pieceFin: brut['piece_fin'] as String?,
        );

  /// Le nom en lettres latines, comme sur le passeport.
  final String? nom;

  /// Le pays de residence, deja connu de l'academie.
  final String? pays;

  /// La date de naissance.
  final DateTime? naissance;

  /// Le code du pays de nationalite.
  final String? nationalite;

  /// L'adresse.
  final String? adresse;

  /// Les derniers caracteres du passeport, quatre au plus.
  final String? pieceFin;

  /// Les champs facultatifs qui ont une valeur.
  Set<ChampPapier> get remplis => <ChampPapier>{
    if (pays != null) ChampPapier.pays,
    if (naissance != null) ChampPapier.naissance,
    if (nationalite != null) ChampPapier.nationalite,
    if (adresse != null) ChampPapier.adresse,
    if (pieceFin != null) ChampPapier.pieceFin,
  };
}

/// Une information que la personne peut ajouter a un papier.
enum ChampPapier {
  /// Le pays de residence.
  pays('pays'),

  /// La date de naissance.
  naissance('naissance'),

  /// La nationalite.
  nationalite('nationalite'),

  /// L'adresse.
  adresse('adresse'),

  /// La fin du numero de passeport.
  pieceFin('piece_fin');

  const ChampPapier(this.valeurBase);

  /// Le nom que la base donne a ce champ.
  final String valeurBase;
}

/// Un papier pour une demarche.
enum PapierDemarche {
  /// « Collabore avec l'academie depuis le… ».
  attestation,

  /// Les seances et les minutes tenues, mois par mois.
  activite,

  /// Les versements notes.
  versements,
}

/// Ce qu'une personne peut relire et imprimer.
@immutable
class ContratsPersonne {
  /// Cree la liste.
  const ContratsPersonne({
    this.contrats = const <ContratSigne>[],
    this.nom,
    this.attestation = false,
    this.activiteDepuis,
    this.versementsDepuis,
  });

  /// Lit la reponse de `contrats_personne`.
  factory ContratsPersonne.depuis(Object? brut) {
    if (brut is! Map) return const ContratsPersonne();
    final Object? p = brut['papiers'];
    return ContratsPersonne(
      contrats: <ContratSigne>[
        if (brut['contrats'] case final List<Object?> l)
          for (final Object? c in l) ?ContratSigne.depuis(c),
      ],
      nom: p is Map ? p['nom'] as String? : null,
      attestation: p is Map && p['attestation'] == true,
      activiteDepuis: p is Map
          ? DateTime.tryParse('${p['activite_depuis']}')
          : null,
      versementsDepuis: p is Map
          ? DateTime.tryParse('${p['versements_depuis']}')
          : null,
    );
  }

  /// Ses contrats, du plus recent au plus ancien.
  final List<ContratSigne> contrats;

  /// Son nom en lettres latines ; sans lui, aucun papier.
  final String? nom;

  /// Vrai quand une collaboration peut s'attester.
  final bool attestation;

  /// Le mois de la premiere seance tenue.
  final DateTime? activiteDepuis;

  /// Le mois du premier versement note.
  final DateTime? versementsDepuis;

  /// Les papiers qui ont quelque chose a dire.
  Set<PapierDemarche> get papiers => <PapierDemarche>{
    if (nom != null) ...<PapierDemarche>{
      if (attestation) PapierDemarche.attestation,
      if (activiteDepuis != null) PapierDemarche.activite,
      if (versementsDepuis != null) PapierDemarche.versements,
    },
  };
}

/// Pourquoi le serveur a refuse.
enum RefusContrat {
  /// Ce contrat n'est pas le sien.
  acces,

  /// Le nom ecrit n'est pas celui du contrat, ou n'est pas valable.
  nom,

  /// Un accord manque.
  accord,

  /// Le texte a change depuis la lecture.
  texteChange,

  /// La panne n'est pas un refus : a reessayer.
  panne,
}

/// Un refus du serveur, avec sa raison.
class ContratRefuse implements Exception {
  /// Cree le refus.
  const ContratRefuse(this.raison);

  /// La raison.
  final RefusContrat raison;

  @override
  String toString() => 'ContratRefuse(${raison.name})';
}

/// Les contrats, au serveur.
abstract interface class PortContrats {
  /// Ce que la personne connectee a a signer, dans [langue]. N'ecrit rien.
  Future<EtatContrat> lire(LangueCarte langue);

  /// Signe [contrat], tel qu'il a ete lu. [debutImmediat] : la reponse de la
  /// famille, quand la question est posee.
  Future<ContratSigne> signer({
    required ContratALire contrat,
    required String nom,
    required bool religion,
    bool? debutImmediat,
  });

  /// Le texte d'un contrat signe, tel qu'il a ete garde.
  Future<List<PieceLue>> relire(String contratId, LangueCarte langue);

  /// Ce que l'enseignant connecte a donne pour ses papiers.
  Future<IdentitePapiers> identite();

  /// L'enregistre ; un champ vide efface ce qui etait garde.
  Future<IdentitePapiers> enregistrerIdentite(IdentitePapiers identite);

  /// Ce que [personneId] peut relire et imprimer ; `null` : soi.
  Future<ContratsPersonne> personne(String? personneId);

  /// L'exemplaire d'un contrat ou d'une annexe.
  Future<DocumentAtteste> imprimer({
    required String contratId,
    required PieceContrat piece,
    required LangueCarte langue,
    Set<ChampPapier> champs = const <ChampPapier>{},
  });

  /// Un papier pour une demarche. [du] et [au] : des mois, pour les releves.
  Future<DocumentAtteste> papier({
    required String personneId,
    required PapierDemarche papier,
    required LangueCarte langue,
    DateTime? du,
    DateTime? au,
    Set<ChampPapier> champs = const <ChampPapier>{},
  });
}

/// Une version de contrat, vue par la direction.
@immutable
class VersionContratComplet {
  /// Cree la version.
  const VersionContratComplet({
    required this.sorte,
    required this.version,
    this.enVigueurLe,
    this.signerAvant,
    this.signataire,
    this.remplacee = false,
    this.signes = 0,
  });

  static VersionContratComplet? _depuis(Object? v) => switch (v) {
    <Object?, Object?>{'version': final String version} =>
      switch (SorteContratComplet.depuis(v['sorte'])) {
        final SorteContratComplet sorte => VersionContratComplet(
          sorte: sorte,
          version: version,
          enVigueurLe: DateTime.tryParse('${v['en_vigueur_le']}'),
          signerAvant: DateTime.tryParse('${v['signer_avant']}'),
          signataire: v['signataire_nom'] as String?,
          remplacee: v['etat'] == 'remplacee',
          signes: (v['signes'] as num?)?.toInt() ?? 0,
        ),
        null => null,
      },
    _ => null,
  };

  /// La sorte.
  final SorteContratComplet sorte;

  /// La version.
  final String version;

  /// Quand la direction l'a signee ; `null` : prete, demandee a personne.
  final DateTime? enVigueurLe;

  /// Le jour avant lequel les personnes concernees sont attendues.
  final DateTime? signerAvant;

  /// Qui a signe pour l'academie.
  final String? signataire;

  /// Vrai quand une version suivante a pris sa place.
  final bool remplacee;

  /// Combien de personnes l'ont signee.
  final int signes;
}

/// Une personne concernee par un contrat, vue par la direction.
@immutable
class PersonneContrat {
  /// Cree la personne.
  const PersonneContrat({
    required this.sorte,
    required this.profilId,
    required this.nom,
    this.matricule,
    this.version,
    this.signeLe,
    this.ancienVersion,
    this.ancienSigneLe,
    this.attendreDelai = false,
  });

  static PersonneContrat? _depuis(Object? v) => switch (v) {
    <Object?, Object?>{'profil_id': final String id, 'nom': final String nom} =>
      switch (SorteContratComplet.depuis(v['sorte'])) {
        final SorteContratComplet sorte => PersonneContrat(
          sorte: sorte,
          profilId: id,
          nom: nom,
          matricule: v['matricule'] as String?,
          version: v['version'] as String?,
          signeLe: DateTime.tryParse('${v['signe_le']}'),
          ancienVersion: v['ancien_version'] as String?,
          ancienSigneLe: DateTime.tryParse('${v['ancien_signe_le']}'),
          attendreDelai: v['attendre_delai'] == true,
        ),
        null => null,
      },
    _ => null,
  };

  /// La sorte de contrat attendue.
  final SorteContratComplet sorte;

  /// La personne.
  final String profilId;

  /// Son nom.
  final String nom;

  /// Son matricule.
  final String? matricule;

  /// La version complete qu'elle a signee ; `null` : aucune.
  final String? version;

  /// Quand.
  final DateTime? signeLe;

  /// La version de l'ancien accord, signe avant les contrats complets.
  final String? ancienVersion;

  /// Quand.
  final DateTime? ancienSigneLe;

  /// Vrai quand la famille veut attendre la fin du delai pour changer d'avis.
  final bool attendreDelai;
}

/// Tout ce que la direction voit des contrats.
@immutable
class ContratsDirection {
  /// Cree la vue.
  const ContratsDirection({
    this.versions = const <VersionContratComplet>[],
    this.personnes = const <PersonneContrat>[],
    this.delaiJours,
    this.prevenus,
  });

  /// Lit la reponse de `contrats_direction`.
  factory ContratsDirection.depuis(Object? brut) => brut is! Map
      ? const ContratsDirection()
      : ContratsDirection(
          versions: <VersionContratComplet>[
            if (brut['versions'] case final List<Object?> l)
              for (final Object? v in l) ?VersionContratComplet._depuis(v),
          ],
          personnes: <PersonneContrat>[
            if (brut['personnes'] case final List<Object?> l)
              for (final Object? p in l) ?PersonneContrat._depuis(p),
          ],
          delaiJours: (brut['delai_signature_jours'] as num?)?.toInt(),
          prevenus: (brut['prevenus'] as num?)?.toInt(),
        );

  /// Les versions, de la plus recente a la plus ancienne par sorte.
  final List<VersionContratComplet> versions;

  /// Les personnes concernees, celles qui n'ont pas signe d'abord.
  final List<PersonneContrat> personnes;

  /// Le delai laisse pour signer, en jours.
  final int? delaiJours;

  /// Combien de personnes viennent d'etre prevenues, juste apres une mise en
  /// vigueur.
  final int? prevenus;

  /// La version en vigueur d'une sorte, sinon celle qui est prete.
  VersionContratComplet? versionDe(SorteContratComplet sorte) {
    VersionContratComplet? prete;
    for (final VersionContratComplet v in versions) {
      if (v.sorte != sorte || v.remplacee) continue;
      if (v.enVigueurLe == null) {
        prete ??= v;
      } else {
        // Une version prete plus recente que celle en vigueur attend d'abord
        // la direction.
        return prete ?? v;
      }
    }
    return prete;
  }

  /// Les personnes d'une sorte.
  List<PersonneContrat> personnesDe(SorteContratComplet sorte) =>
      <PersonneContrat>[
        for (final PersonneContrat p in personnes)
          if (p.sorte == sorte) p,
      ];
}

/// Les contrats, cote direction.
abstract interface class PortContratsDirection {
  /// Les versions et qui a signe. N'ecrit rien.
  Future<ContratsDirection> lire();

  /// Une version, remplie avec les reglages du moment.
  Future<ApercuContrat> apercu(
    SorteContratComplet sorte,
    String version,
    LangueCarte langue,
  );

  /// Signe pour l'academie : la version devient demandee.
  Future<ContratsDirection> mettreEnVigueur({
    required VersionContratComplet version,
    required String nom,
    required FonctionSignataire fonction,
  });
}

/// Lit les pieces d'une reponse du serveur (`pieces` ou `textes`).
List<PieceLue> piecesDepuis(Object? brut) => brut is! Map
    ? const <PieceLue>[]
    : PieceLue._liste(brut['pieces'] ?? brut['textes']);

/// Le port ; `null` tant que le serveur ne le sert pas.
final Provider<PortContrats?> portContratsProvider = Provider<PortContrats?>(
  (Ref _) => null,
);

/// Le port de la direction ; `null` pour toute autre session.
final Provider<PortContratsDirection?> portContratsDirectionProvider =
    Provider<PortContratsDirection?>((Ref _) => null);

/// Le contrat de la personne connectee, dans une langue.
final FutureProviderFamily<EtatContrat, LangueCarte> contratProvider =
    FutureProvider.autoDispose.family<EtatContrat, LangueCarte>(
      (Ref ref, LangueCarte langue) async =>
          await ref.watch(portContratsProvider)?.lire(langue) ??
          const EtatContrat(),
      retry: (int _, Object _) => null,
    );

/// Ce qu'une personne peut relire et imprimer.
final FutureProviderFamily<ContratsPersonne, String?> contratsPersonneProvider =
    FutureProvider.autoDispose.family<ContratsPersonne, String?>(
      (Ref ref, String? personneId) async =>
          await ref.watch(portContratsProvider)?.personne(personneId) ??
          const ContratsPersonne(),
      retry: (int _, Object _) => null,
    );

/// Les contrats, vus par la direction.
final FutureProvider<ContratsDirection> contratsDirectionProvider =
    FutureProvider.autoDispose<ContratsDirection>(
      (Ref ref) async =>
          await ref.watch(portContratsDirectionProvider)?.lire() ??
          const ContratsDirection(),
      retry: (int _, Object _) => null,
    );

/// Les papiers que le dessin sait poser sur la page. Tant qu'un papier n'y est
/// pas, sa ligne ne se montre pas : elle ouvrirait un document mal rempli.
final Provider<Set<PapierDemarche>> papiersDessinesProvider =
    Provider<Set<PapierDemarche>>((Ref _) => const <PapierDemarche>{});

/// Vrai quand le dessin pose le bloc des parties : la personne peut alors
/// choisir ce qui s'y ajoute (pays, naissance, nationalite, adresse, fin du
/// passeport).
final Provider<bool> partiesDessineesProvider = Provider<bool>(
  (Ref _) => false,
);

/// Ce que l'enseignant connecte a donne pour ses papiers.
final FutureProvider<IdentitePapiers> identitePapiersProvider =
    FutureProvider.autoDispose<IdentitePapiers>(
      (Ref ref) async =>
          await ref.watch(portContratsProvider)?.identite() ??
          const IdentitePapiers(),
      retry: (int _, Object _) => null,
    );

/// Le texte garde d'un contrat signe, dans une langue.
final FutureProviderFamily<List<PieceLue>, (String, LangueCarte)>
texteSigneProvider = FutureProvider.autoDispose
    .family<List<PieceLue>, (String, LangueCarte)>(
      (Ref ref, (String, LangueCarte) cle) async =>
          await ref.watch(portContratsProvider)?.relire(cle.$1, cle.$2) ??
          const <PieceLue>[],
      retry: (int _, Object _) => null,
    );

/// Le texte d'une version, tel que la direction le relit avant de signer.
final FutureProviderFamily<
  ApercuContrat,
  (SorteContratComplet, String, LangueCarte)
>
apercuContratProvider = FutureProvider.autoDispose
    .family<ApercuContrat, (SorteContratComplet, String, LangueCarte)>(
      (Ref ref, (SorteContratComplet, String, LangueCarte) cle) async =>
          await ref
              .watch(portContratsDirectionProvider)
              ?.apercu(cle.$1, cle.$2, cle.$3) ??
          (points: const <PointContrat>[], pieces: const <PieceLue>[]),
      retry: (int _, Object _) => null,
    );
