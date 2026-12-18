// NOS-ENSEIGNANTS (lot DRAPEAUX-ENSEIGNANTS, PR 2, directeur, 03/12/2026) : la
// page qui presente les enseignants de l'academie aux familles, aux eleves et a
// la direction (sans statut : directeur, 04/12/2026).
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
    show FutureProviderFamily, ProviderFamily, ProviderOrFamily;

import '../../core/domain/enums.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/i18n/pays_du_fuseau.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';

/// Une personne de la liste.
@immutable
class EnseignantVitrine {
  /// Cree une ligne.
  const EnseignantVitrine({
    required this.id,
    required this.prenom,
    this.initiale,
    this.genre,
    this.langues = const <String>[],
    this.aPhoto = false,
    this.photoCle,
    this.fuseau,
  });

  /// Lit une ligne du serveur.
  factory EnseignantVitrine.depuisJson(Map<String, Object?> j) =>
      EnseignantVitrine(
        id: '${j['id'] ?? ''}',
        prenom: '${j['prenom'] ?? ''}'.trim(),
        initiale: _texte(j['initiale']),
        genre: _texte(j['genre']),
        langues: _codes(j['langues']),
        aPhoto: j['photo'] is Map,
        photoCle: j['photo'] is Map
            ? _texte((j['photo']! as Map)['cle'])
            : null,
        fuseau: _texte(j['fuseau']),
      );

  /// L'identifiant de profil (la photo se lit par lui).
  final String id;

  /// Le prenom.
  final String prenom;

  /// L'initiale du nom de famille, ou `null` (le nom n'est jamais rendu).
  final String? initiale;

  /// `female`, `male` ou `null`.
  final String? genre;

  /// Les codes des langues (`francais`, `poular`...).
  final List<String> langues;

  /// Vrai quand une photo est posee (la photo elle-meme se lit par
  /// `photoPersonneProvider`, la regle de qui voit quoi restant au serveur).
  final bool aPhoto;

  /// La cle de la photo dans le seau `photos_enseignants` (jamais une URL
  /// signee), ou `null` sans photo. Le serveur la rend dans `photo.cle`.
  final String? photoCle;

  /// Le fuseau IANA, d'ou la liste tire le pays et son drapeau (directeur,
  /// 12/12/2026), ou `null`.
  final String? fuseau;

  /// Vrai pour une femme.
  bool get feminin => genre == 'female';

  /// « Aminata D. » : le prenom et l'initiale du nom, jamais le nom.
  String get nomAffiche {
    final String? i = initiale;
    return i == null || i.isEmpty ? prenom : '$prenom $i.';
  }
}

/// Le parcours coranique declare a la candidature (codes du questionnaire,
/// jamais une note ni un avis). H21 : la langue maternelle, les ages des
/// eleves et l'experience des debutants s'y ajoutent, pour la fiche ecrite a
/// la premiere personne ; le serveur ne rend que des codes connus.
@immutable
class ParcoursDeclare {
  /// Cree le parcours.
  const ParcoursDeclare({
    this.memorisation,
    this.lecture,
    this.riwayat = const <String>[],
    this.ijaza,
    this.langueMaternelle,
    this.publics = const <String>[],
    this.debutants,
  });

  /// Lit le parcours du serveur.
  factory ParcoursDeclare.depuisJson(Object? j) {
    if (j is! Map) return const ParcoursDeclare();
    return ParcoursDeclare(
      memorisation: _texte(j['memorisation']),
      lecture: _texte(j['lecture']),
      riwayat: _codes(j['riwayat']),
      ijaza: _texte(j['ijaza']),
      langueMaternelle: _texte(j['langue_maternelle']),
      publics: _codes(j['publics']),
      debutants: _texte(j['debutants']),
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

  /// `langueMaternelle` : un code de langue (`ar`, `ha`...), jamais « autre »
  /// ni un texte libre (le serveur les ecarte).
  final String? langueMaternelle;

  /// `publics` : les tranches d'age (`6_9`, `10_13`, `14_17`, `adultes`).
  final List<String> publics;

  /// `experienceDebutants` : `oui` ou `non`.
  final String? debutants;

  /// Vrai quand rien n'a ete declare.
  bool get vide =>
      memorisation == null &&
      lecture == null &&
      riwayat.isEmpty &&
      ijaza == null &&
      langueMaternelle == null &&
      publics.isEmpty &&
      debutants == null;
}

/// La fiche d'une personne : la ligne, plus le fuseau (le pays), la bio et le
/// parcours declare.
@immutable
class FicheEnseignantVitrine {
  /// Cree la fiche.
  const FicheEnseignantVitrine({
    required this.personne,
    this.fuseau,
    this.mot,
    this.bioEcrite = false,
    this.parcours = const ParcoursDeclare(),
  });

  /// Lit la fiche du serveur. Un serveur d'avant H21 ne rend pas
  /// `bio_ecrite` : un mot present y est alors une bio (l'ecran ne la remplace
  /// jamais par le texte de l'academie, quel que soit l'ordre de livraison).
  factory FicheEnseignantVitrine.depuisJson(Map<String, Object?> j) {
    final String? mot = _texte(j['mot']);
    return FicheEnseignantVitrine(
      personne: EnseignantVitrine.depuisJson(j),
      fuseau: _texte(j['fuseau']),
      mot: mot,
      bioEcrite: j.containsKey('bio_ecrite')
          ? j['bio_ecrite'] == true
          : mot != null,
      parcours: ParcoursDeclare.depuisJson(j['parcours']),
    );
  }

  /// La personne.
  final EnseignantVitrine personne;

  /// Le fuseau IANA, ou `null`.
  final String? fuseau;

  /// La bio, telle que la personne l'a ecrite, ou `null`.
  final String? mot;

  /// Vrai quand la personne a ecrit sa bio (le serveur le dit : H21). Faux :
  /// la fiche montre le texte de l'academie, ecrit a partir des reponses.
  final bool bioEcrite;

  /// Le parcours coranique declare.
  final ParcoursDeclare parcours;

  /// La bio a montrer, ou `null` quand la personne n'en a pas ecrit.
  String? get bio => bioEcrite ? mot : null;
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
const int taillePageVitrine = 50;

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

/// La personne connectee peut-elle ouvrir la fiche [id] ? Qui peut ouvrir la
/// page, et l'enseignant accepte pour sa propre fiche (H21 : « Voir ma
/// fiche », depuis sa bio). C'est la regle du serveur
/// (`nos_enseignants_fiche`, migration 20261220010000) ; la barriere reste le
/// serveur.
final ProviderFamily<bool, String> peutOuvrirFicheVitrineProvider =
    Provider.family<bool, String>(
      (Ref ref, String id) {
        if (ref.watch(peutOuvrirNosEnseignantsProvider)) return true;
        final SessionState s = ref.watch(sessionProvider);
        return s.observation == null &&
            s.role == AppRole.teacher &&
            (s.accountStatus == AccountStatus.active ||
                s.accountStatus == AccountStatus.provisionalActive) &&
            id.isNotEmpty &&
            s.profileId == id;
      },
      dependencies: <ProviderOrFamily>[
        sessionProvider,
        peutOuvrirNosEnseignantsProvider,
      ],
    );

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
