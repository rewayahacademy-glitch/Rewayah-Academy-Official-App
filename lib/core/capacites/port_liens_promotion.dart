// LIENS-PROMOTION (directeur, 22/12/2026 : « un outil pour créer des liens
// personnalisés pour permettre de suivre les promotions et savoir quelle source
// nous apporte le plus de trafic »). Le serveur compte et classe (migration
// 20261222600000) ; ici, les liens, ce qu'ils apportent et leur adresse.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../partage_offre/lien_offre.dart' show sitePublicParDefaut;
import 'capacite_indisponible.dart';
import 'liens_promotion_supabase.dart';

/// Où un lien est partagé. Les noms sont ceux du serveur.
enum SourceLien {
  /// WhatsApp : groupe, statut, discussion.
  whatsapp,

  /// Facebook.
  facebook,

  /// Instagram.
  instagram,

  /// TikTok.
  tiktok,

  /// X.
  x,

  /// YouTube.
  youtube,

  /// Un e-mail.
  courriel,

  /// Une affiche, un QR imprimé.
  affiche,

  /// Une personne qui partage autour d'elle.
  personne,

  /// Une mosquée, une école, une association.
  organisation,

  /// Autre.
  autre,
}

/// La page du site où mène un lien, et la fin de son adresse sur le site.
enum PageLien {
  /// L'accueil.
  accueil(''),

  /// La page des familles.
  familles('familles'),

  /// Les tarifs.
  tarifs('tarifs'),

  /// Comment se passe l'inscription.
  inscription('comment-ca-marche'),

  /// Le recrutement des enseignants.
  recrutement('recrutement');

  const PageLien(this.chemin);

  /// Le chemin après la langue.
  final String chemin;
}

/// La forme d'une fin d'adresse, la même que celle du serveur.
final RegExp formeFinLien = RegExp(r'^[a-z0-9-]{1,48}$');

/// Une fin d'adresse tirée d'un nom : « Mosquée de Lyon » donne
/// `mosquee-de-lyon`. Vide quand le nom n'a ni lettre latine ni chiffre.
String finLienDepuis(String nom) {
  const Map<String, String> sansAccent = <String, String>{
    'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ã': 'a', //
    'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'î': 'i', 'ï': 'i', 'í': 'i', 'ñ': 'n', 'ô': 'o', 'ö': 'o', 'ó': 'o',
    'õ': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ú': 'u', 'œ': 'oe', 'æ': 'ae',
  };
  final StringBuffer lu = StringBuffer();
  for (final String c in nom.toLowerCase().split('')) {
    lu.write(sansAccent[c] ?? c);
  }
  final String fin = lu
      .toString()
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  if (fin.length <= 48) return fin;
  return fin.substring(0, 48).replaceAll(RegExp(r'-+$'), '');
}

/// L'adresse à partager : courte pour l'accueil en français
/// (`rewayahacademy.com/l/whatsapp`), suivie de la langue et de la page
/// sinon (`/l/whatsapp/ar/tarifs`).
Uri adresseLien(
  String fin, {
  PageLien page = PageLien.accueil,
  String? langue,
}) {
  final String l = langue ?? 'fr';
  final bool courte = l == 'fr' && page == PageLien.accueil;
  final String suite = page.chemin.isEmpty ? '' : '/${page.chemin}';
  return Uri.parse('$sitePublicParDefaut/l/$fin${courte ? '' : '/$l$suite'}');
}

/// Un lien et ce qu'il a apporté sur la période lue.
@immutable
class LienPromotion {
  /// Cree le lien.
  const LienPromotion({
    required this.fin,
    this.nom,
    this.source,
    this.page = PageLien.accueil,
    this.langue = 'fr',
    this.promotion,
    this.range = false,
    this.visites = 0,
    this.clics = 0,
    this.inscriptions = 0,
    this.candidats = 0,
    this.eleves = 0,
    this.payes = 0,
  });

  /// La fin de l'adresse, unique.
  final String fin;

  /// Le nom donné par la direction ; nul pour un lien écrit à la main.
  final String? nom;

  /// Où il est partagé ; nulle pour un lien écrit à la main.
  final SourceLien? source;

  /// La page du site.
  final PageLien page;

  /// La langue de la page.
  final String langue;

  /// La promotion à laquelle il appartient, écrite par la direction.
  final String? promotion;

  /// Rangé : il marche et compte toujours, la liste ne le montre plus.
  final bool range;

  /// Les visites du site, une par jour et par navigateur.
  final int visites;

  /// Les appuis sur « S'inscrire ».
  final int clics;

  /// Les comptes neufs, sans les candidats enseignants.
  final int inscriptions;

  /// Les candidats enseignants.
  final int candidats;

  /// Les élèves de ces familles.
  final int eleves;

  /// Les familles qui ont payé.
  final int payes;

  /// L'adresse à partager.
  Uri get adresse => adresseLien(fin, page: page, langue: langue);

  /// Ce qui se lit : le nom, sinon la fin de l'adresse.
  String get titre => nom ?? fin;
}

/// Les totaux de plusieurs liens.
@immutable
class TotalLiens {
  /// Additionne [liens].
  TotalLiens(Iterable<LienPromotion> liens)
    : visites = _somme(liens, (LienPromotion l) => l.visites),
      clics = _somme(liens, (LienPromotion l) => l.clics),
      inscriptions = _somme(liens, (LienPromotion l) => l.inscriptions),
      payes = _somme(liens, (LienPromotion l) => l.payes);

  static int _somme(
    Iterable<LienPromotion> liens,
    int Function(LienPromotion) valeur,
  ) => liens.fold(0, (int n, LienPromotion l) => n + valeur(l));

  /// Les visites.
  final int visites;

  /// Les appuis sur « S'inscrire ».
  final int clics;

  /// Les inscriptions.
  final int inscriptions;

  /// Les familles qui ont payé.
  final int payes;
}

/// Les liens, du meilleur au moins bon, et les inscriptions sans lien.
@immutable
class LecturePromotion {
  /// Cree la lecture.
  const LecturePromotion({required this.liens, this.sansLien = 0});

  /// Les liens, classés par le serveur.
  final List<LienPromotion> liens;

  /// Les inscriptions arrivées sans aucun lien.
  final int sansLien;
}

/// La fin d'adresse choisie appartient déjà à un autre lien.
class FinLienPrise implements Exception {
  /// Cree le refus.
  const FinLienPrise();
}

/// Les liens de promotion, tenus par la direction.
abstract interface class PortLiensPromotion {
  /// Les liens sur les [jours] derniers jours ; tout depuis le début si nul.
  Future<LecturePromotion> lire({int? jours});

  /// Crée un lien par nom (100 au plus) et rend leurs fins, dans l'ordre. Une
  /// fin déjà partagée à la main se nomme ainsi. Seul, un nom dont la fin est
  /// prise lève [FinLienPrise] ; dans une liste, sa fin est numérotée.
  Future<List<String>> creer(
    List<({String fin, String nom})> liens, {
    required SourceLien source,
    required PageLien page,
    required String langue,
    String? promotion,
  });

  /// Range un lien, ou le remet dans la liste.
  Future<void> ranger(String fin, {required bool ranger});
}

class _LiensIndisponibles implements PortLiensPromotion {
  const _LiensIndisponibles();

  Never _refuser() => throw const CapaciteIndisponible(dependanceLiens);

  @override
  Future<LecturePromotion> lire({int? jours}) async => _refuser();

  @override
  Future<List<String>> creer(
    List<({String fin, String nom})> liens, {
    required SourceLien source,
    required PageLien page,
    required String langue,
    String? promotion,
  }) async => _refuser();

  @override
  Future<void> ranger(String fin, {required bool ranger}) async => _refuser();
}

/// Les liens de l'application.
final Provider<PortLiensPromotion> portLiensPromotionProvider =
    Provider<PortLiensPromotion>((Ref ref) {
      try {
        return LiensPromotionSupabase(Supabase.instance.client);
      } on Object {
        return const _LiensIndisponibles();
      }
    });

/// Les liens sur une période, en jours (nul : depuis le début).
final liensPromotionProvider = FutureProvider.autoDispose
    .family<LecturePromotion, int?>(
      (Ref ref, int? jours) =>
          ref.watch(portLiensPromotionProvider).lire(jours: jours),
      retry: (int _, Object _) => null,
    );
