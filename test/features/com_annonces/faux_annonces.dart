// Le double du port des annonces de Classe, en memoire, pour les tests du
// centre de notifications et de l'Espace Classe.

import 'package:rewayah_academy/core/communications/modeles_communication.dart';
import 'package:rewayah_academy/features/com_annonces/port_annonces.dart';

/// Les annonces en memoire, avec un compteur de lectures et un echec reglable.
class FauxAnnonces implements PortAnnonces {
  /// Cree le double.
  FauxAnnonces({
    this.parClasse = const <String, List<AnnonceClasse>>{},
    this.capacites = const <CapaciteAnnonces>{},
    this.erreur,
    this.echecLecture = false,
  });

  /// Les annonces, par Classe.
  Map<String, List<AnnonceClasse>> parClasse;

  /// Les capacites rendues pour chaque Classe.
  Set<CapaciteAnnonces> capacites;

  /// Leve a la lecture d'une Classe quand il est pose.
  Exception? erreur;

  /// Vrai : `marquerLue` leve.
  bool echecLecture;

  /// Le nombre de lectures d'une Classe.
  int lectures = 0;

  /// Le curseur de chaque page demandee ; nul : la premiere.
  final List<String?> curseurs = <String?>[];

  /// Les annonces dont la lecture a ete enregistree.
  final List<String> lues = <String>[];

  AnnonceClasse _vue(AnnonceClasse a) => lues.contains(a.id)
      ? AnnonceClasse(
          id: a.id,
          titre: a.titre,
          texte: a.texte,
          publieeLe: a.publieeLe,
          classe: a.classe,
          auteur: a.auteur,
          niveau: a.niveau,
          lue: true,
          generale: a.generale,
        )
      : a;

  @override
  Future<AnnoncesDeLaClasse> annoncesDeClasse(
    String classeId, {
    String? curseur,
  }) async {
    lectures++;
    curseurs.add(curseur);
    if (erreur case final Exception e) throw e;
    return AnnoncesDeLaClasse.enMemoire(
      <AnnonceClasse>[
        for (final AnnonceClasse a
            in parClasse[classeId] ?? const <AnnonceClasse>[])
          _vue(a),
      ],
      curseur: curseur,
      capacites: capacites,
    );
  }

  @override
  Future<AnnonceClasse?> annonce(String id) async {
    for (final List<AnnonceClasse> liste in parClasse.values) {
      for (final AnnonceClasse a in liste) {
        if (a.id == id) return _vue(a);
      }
    }
    return null;
  }

  @override
  Future<void> marquerLue(String annonceId) async {
    if (echecLecture) throw Exception('lecture refusee');
    lues.add(annonceId);
  }

  /// Les audiences ouvertes.
  List<CibleAnnonce> cibles = const <CibleAnnonce>[];

  /// Les annonces de l'Administration ; nul : deux listes vides.
  AnnoncesAdministration? administration;

  /// Leve a la lecture de l'Administration quand il est pose.
  Exception? erreurAdministration;

  /// Leve a la publication quand il est pose.
  Exception? erreurPublication;

  /// Attendu avant de rendre l'accuse d'une publication, quand il est pose.
  Future<void>? attente;

  /// Les publications recues : (brouillon, cle d'idempotence).
  final List<(BrouillonAnnonce, String)> publications =
      <(BrouillonAnnonce, String)>[];

  @override
  Future<List<CibleAnnonce>> ciblesPublication({String? classeId}) async =>
      classeId == null
      ? cibles
      : <CibleAnnonce>[
          for (final CibleAnnonce c in cibles)
            if (c.classeId == classeId || c.id == classeId) c,
        ];

  @override
  Future<AnnonceConfirmee> publier({
    required BrouillonAnnonce brouillon,
    required String cleIdempotence,
  }) async {
    publications.add((brouillon, cleIdempotence));
    if (attente case final Future<void> a) await a;
    if (erreurPublication case final Exception e) throw e;
    final DateTime? prevue = brouillon.programmeeLe;
    return AnnonceConfirmee(
      id: 'confirmee-${publications.length}',
      etat: prevue == null ? EtatAnnonce.publiee : EtatAnnonce.planifiee,
      le: prevue ?? DateTime.utc(2026, 10, 4, 9),
    );
  }

  @override
  Future<AnnoncesAdministration> annoncesAdministration() async {
    if (erreurAdministration case final Exception e) throw e;
    return administration ??
        const AnnoncesAdministration(
          publiees: <AnnonceAdministration>[],
          planifiees: <AnnonceAdministration>[],
        );
  }
}

/// Un texte long, qui depasse la carte a toutes les largeurs.
const String texteLong =
    'Chères familles, la Classe présentera sa récitation de fin de trimestre '
    'le samedi à 10 h, en visio. Chaque élève récitera la sourate travaillée '
    'ce trimestre. Merci de prévoir une connexion stable et un endroit calme. '
    'Les élèves qui le souhaitent peuvent répéter pendant la séance du '
    'mercredi précédent. Les familles peuvent assister en silence, micro '
    'coupé. Un compte rendu sera partagé après la séance. Fin du texte long.';

/// Une annonce de test.
AnnonceClasse annonceDeTest({
  String id = 'an1',
  String classeId = 'c1',
  String libelleClasse = 'Classe An-Nour',
  String titre = 'Récitation de fin de trimestre',
  String texte = texteLong,
  String? destination = '/tuteur/classes/c1',
  bool lue = false,
  NiveauAttention niveau = NiveauAttention.aLire,
  DateTime? publieeLe,
  bool generale = false,
}) => AnnonceClasse(
  id: id,
  titre: titre,
  texte: texte,
  publieeLe: publieeLe ?? DateTime.utc(2026, 10, 3, 16),
  generale: generale,
  auteur: const Participant(
    id: 'e1',
    nomAffiche: 'Enseignante',
    fonction: 'Enseignante de la Classe',
  ),
  classe: ObjetLie(
    type: TypeObjetLie.classe,
    id: classeId,
    libelle: libelleClasse,
    destination: destination,
  ),
  lue: lue,
  niveau: niveau,
);
