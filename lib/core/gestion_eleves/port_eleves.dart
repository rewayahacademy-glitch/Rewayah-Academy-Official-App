// V1-E-ELEVES-FAMILLES : ports de lecture Eleves et Familles (CONTRAT-V1 §4.3).
// Les ecrans codent contre ces interfaces ; le provider rend l'adaptateur
// Supabase ; les tests le remplacent par le faux (test/support).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'eleves_supabase.dart';
import 'familles_supabase.dart';
import 'modeles_eleves_familles.dart';
import 'modeles_personnes.dart';
import 'page_curseur.dart';
import 'reponse_geste.dart';

/// Les vues de la liste Eleves (`lister_eleves.p_vue`).
enum VueEleves {
  /// Toutes les phases sauf parti.
  tous('tous'),

  /// Acceptes sans classe (les deux listes suivantes reunies ; garde pour
  /// les anciennes adresses).
  sansClasse('sans_classe'),

  /// A placer : sans classe, aucune demande d'horaire vivante (LOT 3).
  aPlacer('a_placer'),

  /// Demandes : sans classe, une demande d'horaire vivante (LOT 3).
  demandes('demandes'),

  /// En classe.
  enClasse('en_classe'),

  /// En pause.
  enPause('en_pause'),

  /// Suspendus.
  suspendus('suspendus'),

  /// Partis.
  partis('partis');

  const VueEleves(this.valeurSql);

  /// La valeur serveur.
  final String valeurSql;
}

/// Le tri de la liste Eleves.
enum TriEleves {
  /// Nom puis prenom.
  nom('nom'),

  /// Entree la plus recente d'abord.
  entree('entree'),

  /// Nom du titulaire : regroupement par famille.
  famille('famille');

  const TriEleves(this.valeurSql);

  /// La valeur serveur.
  final String valeurSql;
}

/// Les filtres de la liste Eleves.
class FiltreEleves {
  /// Cree un filtre.
  const FiltreEleves({
    this.mineur,
    this.genre,
    this.signal,
    this.classe,
    this.foyer,
    this.mesDossiers = false,
    this.fuseauAConfirmer = false,
    this.responsable,
  });

  /// Relit un filtre ecrit par [versJson] (vues enregistrees, ligne 86).
  factory FiltreEleves.depuisJson(Map<String, Object?> j) => FiltreEleves(
    mineur: switch (j['type']) {
      'minor' => true,
      'autonomous' => false,
      _ => null,
    },
    genre: j['genre'] as String?,
    signal: j['signal'] as String?,
    classe: j['classe'] as String?,
    foyer: j['foyer'] as String?,
    mesDossiers: j['mesDossiers'] == true,
    fuseauAConfirmer: j['fuseauAConfirmer'] == true,
    responsable: j['responsable'] as String?,
  );

  /// « Qui s'en occupe » (LOT 3B, ligne 86) : l'identifiant d'un membre de
  /// l'equipe, ou [aucunResponsable] pour les familles que personne ne suit.
  final String? responsable;

  /// La valeur du filtre « personne ne s'en occupe ».
  static const String aucunResponsable = 'aucun';

  /// Seulement les familles dont le fuseau est a confirmer (ligne 73).
  final bool fuseauAConfirmer;

  /// Vrai : enfants ; faux : adultes ; nul : tous.
  final bool? mineur;

  /// `female` ou `male`.
  final String? genre;

  /// Code d'un signal.
  final String? signal;

  /// Identifiant d'une classe.
  final String? classe;

  /// Identifiant d'un foyer.
  final String? foyer;

  /// Seulement mes dossiers.
  final bool mesDossiers;

  /// Aucun filtre actif.
  bool get vide =>
      mineur == null &&
      genre == null &&
      signal == null &&
      classe == null &&
      foyer == null &&
      !mesDossiers &&
      !fuseauAConfirmer &&
      responsable == null;

  /// Le JSON du parametre `p_filtre`.
  Map<String, Object?> versJson() => <String, Object?>{
    if (mineur != null) 'type': mineur! ? 'minor' : 'autonomous',
    if (genre != null) 'genre': genre,
    if (signal != null) 'signal': signal,
    if (classe != null) 'classe': classe,
    if (foyer != null) 'foyer': foyer,
    if (mesDossiers) 'mesDossiers': true,
    if (fuseauAConfirmer) 'fuseauAConfirmer': true,
    if (responsable != null) 'responsable': responsable,
  };
}

/// Les vues de la liste Familles.
enum VueFamilles {
  /// Actives et actives avec signal.
  actives('actives'),

  /// A suivre.
  aSuivre('a_suivre'),

  /// En demande.
  enDemande('en_demande'),

  /// Parties.
  parties('parties'),

  /// Refusees.
  refusees('refusees'),

  /// Inscriptions interrompues.
  interrompues('interrompues'),

  /// Toutes.
  toutes('toutes');

  const VueFamilles(this.valeurSql);

  /// La valeur serveur.
  final String valeurSql;
}

/// Lecture des eleves.
abstract interface class PortEleves {
  /// Une page d'eleves (`lister_eleves`).
  Future<PageCurseur<LigneEleve>> lister(
    VueEleves vue, {
    String? recherche,
    FiltreEleves filtre = const FiltreEleves(),
    TriEleves tri = TriEleves.nom,
    String? curseur,
    int taille = 50,
  });

  /// Le dossier d'un eleve (`dossier_eleve`) ; nul s'il n'existe pas.
  Future<DossierEleve?> dossier(String eleveId);

  /// Une page du journal d'une cible (`journal_gestes`).
  Future<PageCurseur<LigneJournal>> journal(
    String type,
    String id, {
    String? curseur,
  });

  /// Mes vues enregistrees de la liste Eleves (`mes_vues_liste`, LOT 3B
  /// ligne 86).
  Future<List<VueEnregistree>> mesVues();

  /// Enregistre (ou remplace, meme nom) la vue courante
  /// (`enregistrer_vue_liste`) ; leve [GesteRefuse] (`nom_invalide`,
  /// `trop_de_vues`).
  Future<ReponseGeste> enregistrerVue(String nom, Map<String, Object?> requete);

  /// Retire une de mes vues (`retirer_vue_liste`).
  Future<ReponseGeste> retirerVue(String id);
}

/// Une vue enregistree : un nom et ce qu'elle remet en place (onglet, filtres,
/// tri ; jamais la recherche).
class VueEnregistree {
  /// Cree.
  const VueEnregistree({
    required this.id,
    required this.nom,
    required this.requete,
  });

  /// Lit une vue du serveur.
  factory VueEnregistree.depuisJson(Map<String, dynamic> j) => VueEnregistree(
    id: '${j['id'] ?? ''}',
    nom: '${j['nom'] ?? ''}',
    requete: j['requete'] is Map
        ? Map<String, Object?>.from(j['requete'] as Map)
        : const <String, Object?>{},
  );

  /// L'identifiant.
  final String id;

  /// Le nom choisi.
  final String nom;

  /// `{vue, tri, filtre}`.
  final Map<String, Object?> requete;
}

/// Lecture des familles.
abstract interface class PortFamilles {
  /// Une page de familles (`lister_familles`).
  Future<PageCurseur<LigneFamille>> lister(
    VueFamilles vue, {
    String? recherche,
    bool mesDossiers = false,
    SignalEleve? signal,
    String? curseur,
    int taille = 50,
  });

  /// L'arbre d'une famille (`lire_famille`) ; nul si le foyer n'existe pas.
  Future<Famille?> lire(String foyerId);
}

/// Le port des eleves : l'adaptateur Supabase en production.
final Provider<PortEleves> portElevesProvider = Provider<PortEleves>(
  (Ref ref) => ElevesSupabase(Supabase.instance.client),
);

/// Le port des familles.
final Provider<PortFamilles> portFamillesProvider = Provider<PortFamilles>(
  (Ref ref) => FamillesSupabase(Supabase.instance.client),
);
