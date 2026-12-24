import 'package:flutter/foundation.dart';

import 'catalogue_classe.g.dart';
import 'livre_classe.dart';
import 'livre_lu.dart';

/// L'endroit ou la personne s'est arretee dans un livre : la page, tant que le
/// livre garde les memes pages, et le lieu (la lecon et la ligne, la sourate et
/// le verset), pour la retrouver quand elles ont change : une autre taille, ou
/// un livre remis en page depuis.
@immutable
class PlaceLivre {
  /// Cree une place.
  const PlaceLivre({
    required this.partie,
    required this.pages,
    required this.page,
    required this.lieu,
  });

  /// Relit une place gardee ([garde]) ; `null` si illisible.
  static PlaceLivre? depuis(String? garde) {
    final List<String> p = (garde ?? '').split('|');
    if (p.length != 6) return null;
    final PartieLivre? partie = PartieLivre.values
        .where((PartieLivre x) => x.name == p.first)
        .firstOrNull;
    final List<int?> n = <int?>[
      for (final String x in p.skip(2)) int.tryParse(x),
    ];
    if (partie == null || n.contains(null) || n.first! < 1) return null;
    // Les deux regles, a la fin de « Lire dans le Coran » jusqu'au 24/12/2026,
    // se lisent depuis dans « Les sourates courtes » : une place d'avant ne dit
    // pas encore l'empreinte de ses pages.
    final int? regle = partie == PartieLivre.lecture && !p[1].contains('@')
        ? _reglesDeplacees[n[1]]
        : null;
    return PlaceLivre(
      partie: regle == null ? partie : PartieLivre.sourates,
      pages: p[1],
      page: n[0]!,
      lieu: LieuLivre(regle ?? n[1]!, n[2]!, n[3]!),
    );
  }

  /// Le rang des deux regles dans l'ancienne table de « Lire dans le Coran »,
  /// et leur rang dans celle des « Sourates courtes » : les allongements longs,
  /// puis le noun sans voyelle et le tanwin.
  static const Map<int, int> _reglesDeplacees = <int, int>{16: 6, 17: 13};

  /// Ce qui dit que [page] vaut encore : le nom du fichier lu et le debut de
  /// son empreinte. Un livre dessine a les memes pages a tout age et pour
  /// chacun : un seul de ses fichiers repond pour tous.
  static String pagesDe(LivreClasse livre, VoletLivre volet) {
    final String nom = livre.dessine
        ? const ReglageLivre().fichier(livre, volet.partie)
        : volet.fichier;
    final String? empreinte = fichiersLivresClasse[nom]?.ressource?.empreinte;
    return empreinte == null ? nom : '$nom@${empreinte.substring(0, 8)}';
  }

  /// Vrai quand le numero de la page vaut encore dans [volet]. Une place gardee
  /// avant que l'empreinte soit retenue n'est sure que pour un livre dessine :
  /// aucun n'a change de pages depuis.
  bool memesPages(LivreClasse livre, VoletLivre volet) =>
      pages == pagesDe(livre, volet) || (livre.dessine && !pages.contains('@'));

  /// La page et le nombre de pages du livre, dans la taille ou on l'a lu ;
  /// `null` quand le livre a change de pages depuis : un numero faux ne se
  /// montre pas.
  ({int page, int total})? numero(LivreClasse livre) {
    for (final AgeLivre age in AgeLivre.values) {
      final PlanLivre plan = ReglageLivre(age: age).plan(livre);
      if (plan.ouverts.any(
        (VoletLivre v) => v.partie == partie && memesPages(livre, v),
      )) {
        return (page: page, total: plan.dernier);
      }
    }
    return null;
  }

  /// La partie du livre.
  final PartieLivre partie;

  /// Les pages ou l'on lisait ([pagesDe]).
  final String pages;

  /// Le numero de la page dans le livre.
  final int page;

  /// Le lieu, dans la partie.
  final LieuLivre lieu;

  /// La forme gardee.
  String get garde =>
      '${partie.name}|$pages|$page'
      '|${lieu.chapitre}|${lieu.debut}|${lieu.fin}';
}
