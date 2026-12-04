// NOS-ENSEIGNANTS (lot DRAPEAUX-ENSEIGNANTS, PR 2, directeur, 03/12/2026) : la
// page qui presente les enseignants de l'academie et les candidats en cours aux
// familles, aux eleves et a la direction.
//
// Le serveur decide de tout (`nos_enseignants`, `nos_enseignants_filtres`,
// `nos_enseignants_fiche`, migration 20261210207500) : qui est sur la page, ce
// qui s'en montre, qui peut la lire. L'application ne fait que deux choses : elle
// traduit un fuseau en pays (table embarquee, `paysDuFuseau`), et, pour le filtre
// « Pays », elle envoie les fuseaux du pays choisi.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show FutureProviderFamily, ProviderOrFamily;

import '../../core/domain/enums.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/i18n/pays_du_fuseau.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';

/// Ce que dit la page d'une personne : enseignant de l'academie, ou candidat
/// en cours de recrutement.
enum StatutVitrine {
  /// Un enseignant recrute (compte enseignant actif).
  academie,

  /// Un candidat en cours (« En recrutement »).
  recrutement;

  /// Le statut d'un code serveur (`enseignant` ou `candidat`) ; un code
  /// inconnu se lit comme un candidat : on n'affirme jamais un recrutement.
  static StatutVitrine depuisCode(Object? code) =>
      code == 'enseignant' ? academie : recrutement;
}

/// Une personne de la liste.
@immutable
class EnseignantVitrine {
  /// Cree une ligne.
  const EnseignantVitrine({
    required this.id,
    required this.prenom,
    required this.statut,
    this.initiale,
    this.genre,
    this.langues = const <String>[],
    this.aPhoto = false,
  });

  /// Lit une ligne du serveur.
  factory EnseignantVitrine.depuisJson(Map<String, Object?> j) =>
      EnseignantVitrine(
        id: '${j['id'] ?? ''}',
        prenom: '${j['prenom'] ?? ''}'.trim(),
        initiale: _texte(j['initiale']),
        genre: _texte(j['genre']),
        statut: StatutVitrine.depuisCode(j['statut']),
        langues: _codes(j['langues']),
        aPhoto: j['photo'] is Map,
      );

  /// L'identifiant de profil (la photo se lit par lui).
  final String id;

  /// Le prenom.
  final String prenom;

  /// L'initiale du nom de famille, ou `null` (le nom n'est jamais rendu).
  final String? initiale;

  /// `female`, `male` ou `null`.
  final String? genre;

  /// Enseignant de l'academie ou en recrutement.
  final StatutVitrine statut;

  /// Les codes des langues (`francais`, `poular`...).
  final List<String> langues;

  /// Vrai quand une photo est posee (la photo elle-meme se lit par
  /// `photoPersonneProvider`, la regle de qui voit quoi restant au serveur).
  final bool aPhoto;

  /// Vrai pour une femme.
  bool get feminin => genre == 'female';

  /// « Aminata D. » : le prenom et l'initiale du nom, jamais le nom.
  String get nomAffiche {
    final String? i = initiale;
    return i == null || i.isEmpty ? prenom : '$prenom $i.';
  }
}

/// Le parcours coranique declare a la candidature (codes du questionnaire,
/// jamais une note ni un avis).
@immutable
class ParcoursDeclare {
  /// Cree le parcours.
  const ParcoursDeclare({
    this.memorisation,
    this.lecture,
    this.riwayat = const <String>[],
    this.ijaza,
  });

  /// Lit le parcours du serveur.
  factory ParcoursDeclare.depuisJson(Object? j) {
    if (j is! Map) return const ParcoursDeclare();
    return ParcoursDeclare(
      memorisation: _texte(j['memorisation']),
      lecture: _texte(j['lecture']),
      riwayat: _codes(j['riwayat']),
      ijaza: _texte(j['ijaza']),
    );
  }

  /// `niveauMemorisationDeclare` : `coran_entier`, `juz_12`...
  final String? memorisation;

  /// `niveauLectureTajwid`.
  final String? lecture;

  /// Les codes des riwayat (`hafs`, `warsh`...).
  final List<String> riwayat;

  /// `ijazaPresentable` : `oui`, `pret_test` ou `non`.
  final String? ijaza;

  /// Vrai quand rien n'a ete declare.
  bool get vide =>
      memorisation == null &&
      lecture == null &&
      riwayat.isEmpty &&
      ijaza == null;
}

/// La fiche d'une personne : la ligne, plus le fuseau (le pays), le mot de
/// presentation et le parcours declare.
@immutable
class FicheEnseignantVitrine {
  /// Cree la fiche.
  const FicheEnseignantVitrine({
    required this.personne,
    this.fuseau,
    this.mot,
    this.parcours = const ParcoursDeclare(),
  });

  /// Lit la fiche du serveur.
  factory FicheEnseignantVitrine.depuisJson(Map<String, Object?> j) =>
      FicheEnseignantVitrine(
        personne: EnseignantVitrine.depuisJson(j),
        fuseau: _texte(j['fuseau']),
        mot: _texte(j['mot']),
        parcours: ParcoursDeclare.depuisJson(j['parcours']),
      );

  /// La personne.
  final EnseignantVitrine personne;

  /// Le fuseau IANA, ou `null`.
  final String? fuseau;

  /// Le mot de presentation, tel que la personne l'a ecrit.
  final String? mot;

  /// Le parcours coranique declare.
  final ParcoursDeclare parcours;
}

/// Les valeurs que les menus de filtre proposent : celles presentes dans la
/// page, pas une liste inventee.
@immutable
class ValeursFiltresVitrine {
  /// Cree les valeurs.
  const ValeursFiltresVitrine({
    this.total = 0,
    this.genres = const <String>[],
    this.langues = const <String>[],
    this.fuseaux = const <String>[],
  });

  /// Lit les valeurs du serveur.
  factory ValeursFiltresVitrine.depuisJson(Object? j) {
    if (j is! Map) return const ValeursFiltresVitrine();
    final Object? total = j['total'];
    return ValeursFiltresVitrine(
      total: total is num ? total.toInt() : 0,
      genres: _codes(j['genres']),
      langues: _codes(j['langues']),
      fuseaux: _codes(j['fuseaux']),
    );
  }

  /// Le nombre de personnes sur la page, sans filtre.
  final int total;

  /// Les genres presents.
  final List<String> genres;

  /// Les codes de langue presents.
  final List<String> langues;

  /// Les fuseaux presents.
  final List<String> fuseaux;

  /// Les pays presents (codes ISO), tires des fuseaux par la table embarquee :
  /// un fuseau partage ou generique ne donne aucun pays.
  List<String> get pays =>
      <String>{for (final String f in fuseaux) ?paysDuFuseau(f)}.toList();

  /// Les fuseaux du pays [code], ceux que le serveur filtrera.
  List<String> fuseauxDuPays(String code) => <String>[
    for (final String f in fuseaux)
      if (paysDuFuseau(f) == code) f,
  ];
}

/// Ce que la liste demande. Deux requetes egales partagent la meme lecture.
@immutable
class RequeteVitrine {
  /// Cree une requete.
  const RequeteVitrine({
    this.recherche = '',
    this.genre,
    this.langue,
    this.pays,
  });

  /// Le prenom cherche ; vide : aucune recherche.
  final String recherche;

  /// `female`, `male` ou `null`.
  final String? genre;

  /// Un code de langue, ou `null`.
  final String? langue;

  /// Un code de pays ISO, ou `null`.
  final String? pays;

  /// Vrai si un filtre ou une recherche reduit la liste.
  bool get reduite =>
      recherche.isNotEmpty || genre != null || langue != null || pays != null;

  @override
  bool operator ==(Object other) =>
      other is RequeteVitrine &&
      other.recherche == recherche &&
      other.genre == genre &&
      other.langue == langue &&
      other.pays == pays;

  @override
  int get hashCode => Object.hash(recherche, genre, langue, pays);
}

/// La lecture de la page.
abstract interface class PortNosEnseignants {
  /// Une page de la liste. [fuseaux] : ceux du pays choisi (ou `null`).
  /// [curseur] est opaque : celui de la page precedente, rendu tel quel.
  Future<PageCurseur<EnseignantVitrine>> lister({
    String? recherche,
    String? genre,
    String? langue,
    List<String>? fuseaux,
    String? curseur,
    int taille,
  });

  /// Les valeurs des filtres.
  Future<ValeursFiltresVitrine> filtres();

  /// La fiche d'une personne, ou `null` si elle n'est pas (ou plus) sur la
  /// page.
  Future<FicheEnseignantVitrine?> fiche(String id);
}

/// Sans serveur : une page vide. Remplace dans `main.dart` par l'adaptateur
/// Supabase ; les tests posent leur faux.
class NosEnseignantsNeutres implements PortNosEnseignants {
  /// Cree le port neutre.
  const NosEnseignantsNeutres();

  @override
  Future<PageCurseur<EnseignantVitrine>> lister({
    String? recherche,
    String? genre,
    String? langue,
    List<String>? fuseaux,
    String? curseur,
    int taille = taillePageVitrine,
  }) async => const PageCurseur<EnseignantVitrine>.vide();

  @override
  Future<ValeursFiltresVitrine> filtres() async =>
      const ValeursFiltresVitrine();

  @override
  Future<FicheEnseignantVitrine?> fiche(String id) async => null;
}

/// La taille d'une page de la liste (le serveur borne a 50).
const int taillePageVitrine = 20;

/// Le port de la page.
final Provider<PortNosEnseignants> portNosEnseignantsProvider =
    Provider<PortNosEnseignants>((Ref ref) => const NosEnseignantsNeutres());

/// La personne connectee peut-elle ouvrir « Nos enseignants » ? Un tuteur, un
/// eleve ou la direction, hors session d'observation. C'est la regle du
/// serveur (`private.nos_enseignants_lecteur`), relue ici pour ne pas proposer
/// une ligne qui menerait a un refus ; la barriere reste le serveur.
///
/// Il declare sa dependance a la session, comme `espacesCompteProvider`, pour
/// suivre une session surchargee dans un `ProviderScope` imbrique
/// (demonstrations, tests) au lieu de lire la session racine.
final Provider<bool> peutOuvrirNosEnseignantsProvider = Provider<bool>((
  Ref ref,
) {
  final SessionState s = ref.watch(sessionProvider);
  return s.observation == null &&
      (s.role == AppRole.guardian ||
          s.role == AppRole.student ||
          s.role == AppRole.admin);
}, dependencies: <ProviderOrFamily>[sessionProvider]);

/// Les valeurs des filtres, lues une fois a l'ouverture.
final FutureProvider<ValeursFiltresVitrine> filtresVitrineProvider =
    FutureProvider.autoDispose<ValeursFiltresVitrine>(
      (Ref ref) => ref.watch(portNosEnseignantsProvider).filtres(),
    );

/// La premiere page d'une requete ; la suite se lit par curseur, dans la page.
final FutureProviderFamily<PageCurseur<EnseignantVitrine>, RequeteVitrine>
premierePageVitrineProvider = FutureProvider.autoDispose
    .family<PageCurseur<EnseignantVitrine>, RequeteVitrine>((
      Ref ref,
      RequeteVitrine requete,
    ) async {
      final PortNosEnseignants port = ref.watch(portNosEnseignantsProvider);
      List<String>? fuseaux;
      final String? pays = requete.pays;
      if (pays != null) {
        fuseaux = (await ref.watch(filtresVitrineProvider.future))
            .fuseauxDuPays(pays);
        // Un pays sans fuseau present : personne, sans appeler le serveur.
        if (fuseaux.isEmpty) return const PageCurseur<EnseignantVitrine>.vide();
      }
      return port.lister(
        recherche: requete.recherche.isEmpty ? null : requete.recherche,
        genre: requete.genre,
        langue: requete.langue,
        fuseaux: fuseaux,
      );
    });

/// La fiche d'une personne.
final FutureProviderFamily<FicheEnseignantVitrine?, String>
ficheVitrineProvider = FutureProvider.autoDispose
    .family<FicheEnseignantVitrine?, String>(
      (Ref ref, String id) => ref.watch(portNosEnseignantsProvider).fiche(id),
    );

String? _texte(Object? v) {
  final String? s = v is String ? v.trim() : null;
  return s == null || s.isEmpty ? null : s;
}

List<String> _codes(Object? v) => List<String>.unmodifiable(<String>[
  if (v is List)
    for (final Object? x in v)
      if (x is String && x.trim().isNotEmpty) x.trim(),
]);
