// V1-NOMS-DOUBLES (directeur, 29/11/2026) : les personnes dont le nom a un mot
// repete ou le nom de famille dans le prenom (`noms_a_verifier`, capacite
// `eleves.voir`), et le geste qui les corrige. Une detection n'est jamais une
// correction : « Mohamed Mohamed » existe. La direction decide, avec un motif.
//
// Le geste est `corriger_nom` : il CONFIRME le nom (rien ne change) ou le
// CORRIGE par `corriger_identite` (K3, GE-COMPTES) ; motif obligatoire, journal
// avec l'ancien et le nouveau nom, la personne est prevenue. La liste ne rend
// que des eleves et des tuteurs : aucun geste ne couvre les enseignants, donc
// aucune ligne sans action.
//
// Le motif `nom_suppose` (demande ancienne) : le nom du titulaire a ete donne a
// l'enfant sans que la famille le confirme. Ce n'est pas un motif de saisie :
// il n'existe que dans cette lecture ([LigneNomAVerifier.nomSuppose]).
//
// Les ecrans codent contre ce port ; le faux vit dans
// `test/support/gestion_eleves/faux_noms.dart`.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../identite/lien_titulaire.dart';
import '../identite/nom_a_verifier.dart';
import 'noms_supabase.dart';
import 'page_curseur.dart';
import 'reponse_geste.dart';

/// Une personne dont le nom est a verifier.
@immutable
class LigneNomAVerifier {
  /// Cree une ligne.
  const LigneNomAVerifier({
    required this.id,
    required this.role,
    required this.motifs,
    this.nomSuppose = false,
    this.lienTitulaire,
    this.lienPrecision,
    this.matricule,
    this.prenom,
    this.nom,
    this.foyer,
  });

  /// Lit une ligne du serveur.
  factory LigneNomAVerifier.depuisJson(Map<String, Object?> json) {
    final Object? motifs = json['motifs'];
    final Object? lien = json['lien'];
    return LigneNomAVerifier(
      nomSuppose: motifs is List && motifs.contains('nom_suppose'),
      lienTitulaire: lien is Map ? LienTitulaire.depuisSql(lien['lien']) : null,
      lienPrecision: lien is Map ? lien['precision'] as String? : null,
      id: json['id'] as String? ?? '',
      matricule: json['matricule'] as String?,
      prenom: json['prenom'] as String?,
      nom: json['nom'] as String?,
      role: json['role'] as String? ?? '',
      motifs: <MotifNom>[
        if (motifs is List)
          for (final Object? m in motifs)
            if (MotifNom.depuis(m) != null) MotifNom.depuis(m)!,
      ],
      foyer: json['foyer'] as String?,
    );
  }

  /// L'identifiant du profil.
  final String id;

  /// Le matricule.
  final String? matricule;

  /// Le prenom ; `null` si l'identite est masquee.
  final String? prenom;

  /// Le nom ; `null` si l'identite est masquee.
  final String? nom;

  /// `student` ou `guardian`.
  final String role;

  /// Pourquoi la personne est listee.
  final List<MotifNom> motifs;

  /// Vrai quand le nom du titulaire a ete donne a l'enfant sans confirmation
  /// de la famille (demande ancienne) : la direction le confirme ou le corrige.
  final bool nomSuppose;

  /// Le lien du titulaire avec l'enfant, quand la famille l'a donne.
  final LienTitulaire? lienTitulaire;

  /// Le lien ecrit par la famille quand [lienTitulaire] vaut `autre`.
  final String? lienPrecision;

  /// L'identifiant de la famille, quand il y en a une.
  final String? foyer;

  /// Le premier constat a montrer (avec la proposition de correction), ou
  /// `null` quand l'identite est masquee.
  ConstatNom? get constat =>
      prenom == null || nom == null ? null : premierConstat(prenom!, nom!);
}

/// Les noms a verifier, cote direction.
abstract interface class PortNomsAVerifier {
  /// Une page de la liste.
  Future<PageCurseur<LigneNomAVerifier>> lister({
    String? curseur,
    int taille = 50,
  });

  /// Confirme ou corrige le prenom et le nom d'un compte : les memes valeurs
  /// qu'avant confirment, d'autres corrigent. [motif] : de 3 a 500 signes.
  /// [cle] : la cle d'idempotence, la meme pour rejouer un envoi incertain.
  /// Leve [GesteRefuse] ou [CapaciteManquante].
  Future<ReponseGeste> corriger({
    required String profil,
    required String prenom,
    required String nom,
    required String motif,
    required String cle,
  });
}

/// Le port employe par l'application.
final Provider<PortNomsAVerifier> portNomsAVerifierProvider =
    Provider<PortNomsAVerifier>(
      (Ref ref) => NomsAVerifierSupabase(Supabase.instance.client),
    );

/// Les pages lues au plus pour la liste complete : 20 pages de 100.
const int _pagesMaxNoms = 20;

/// Toutes les personnes dont le nom est a verifier, par identifiant de profil
/// (V1-BRANCHER-NOMS, 29/11/2026). Elle sert a trois choses : la pastille
/// « Nom a verifier » des listes Eleves et Familles, la vue « Noms a verifier »
/// et la ligne du dossier. Le chiffre de la vue est le nombre de ses lignes :
/// les deux viennent de cette seule lecture.
///
/// En erreur quand la lecture echoue ou que la capacite `eleves.voir` manque :
/// les pastilles se taisent (`.value` nul), la vue dit l'echec avec
/// « Reessayer ». Relue a chaque ouverture, et apres chaque correction
/// (`ref.invalidate`).
final FutureProvider<Map<String, LigneNomAVerifier>>
nomsAVerifierParIdProvider =
    FutureProvider.autoDispose<Map<String, LigneNomAVerifier>>((Ref ref) async {
      final PortNomsAVerifier port = ref.watch(portNomsAVerifierProvider);
      final Map<String, LigneNomAVerifier> lues = <String, LigneNomAVerifier>{};
      String? curseur;
      for (int i = 0; i < _pagesMaxNoms; i++) {
        final PageCurseur<LigneNomAVerifier> page = await port.lister(
          curseur: curseur,
          taille: 100,
        );
        for (final LigneNomAVerifier l in page.lignes) {
          lues[l.id] = l;
        }
        curseur = page.suivant;
        if (curseur == null) break;
      }
      return lues;
    }, retry: (int _, Object _) => null);
