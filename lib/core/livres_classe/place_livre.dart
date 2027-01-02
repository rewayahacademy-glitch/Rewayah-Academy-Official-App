import 'package:flutter/foundation.dart';

import 'catalogue_classe.g.dart';
import 'livre_classe.dart';
import 'livre_lu.dart';

/// Les editions d'avant d'un livre dessine, par partie, de la premiere a la
/// derniere ([pagesDAvant]).
typedef EditionsDAvant =
    Map<PartieLivre, List<({Set<String> empreintes, List<int> pages})>>;

/// Ou se lit aujourd'hui la page [page] d'une edition d'avant de [partie] : un
/// livre dessine dont le plan a change a garde ses pages, pas leur numero.
/// [empreinte] : les premiers signes de celle du fichier lu alors, ou `null`
/// quand on ne la retenait pas encore : c'est alors la premiere edition.
/// `null` : cette page n'est pas d'une edition d'avant, son numero n'a pas a
/// etre traduit.
int? pageDAvant(
  PartieLivre partie,
  String? empreinte,
  int page, {
  EditionsDAvant editions = pagesDAvant,
}) {
  for (final ({Set<String> empreintes, List<int> pages}) avant
      in editions[partie] ??
          const <({Set<String> empreintes, List<int> pages})>[]) {
    final bool sienne =
        empreinte == null ||
        avant.empreintes.any((String e) => e.startsWith(empreinte));
    if (!sienne) continue;
    return page < 1 || page > avant.pages.length ? null : avant.pages[page - 1];
  }
  return null;
}

/// Un endroit d'un livre : la partie, et le lieu dans cette partie.
typedef EndroitLivre = ({PartieLivre partie, LieuLivre lieu});

/// L'ancien plan d'« Apprendre a lire » dont viennent ces [empreintes], entieres
/// ou par leurs premiers signes ; `null` : elles sont d'aujourd'hui, ou d'un
/// autre livre.
PlanDAvant? planDAvant(Iterable<String> empreintes) => plansDAvant
    .where(
      (PlanDAvant p) => empreintes.any(
        (String e) => p.empreintes.any((String x) => x.startsWith(e)),
      ),
    )
    .firstOrNull;

/// Ou retrouver une place gardee dans l'ancien [plan] d'« Apprendre a lire », a
/// l'endroit [lieu] de la partie nommee [partie] : la meme ligne quand la lecon
/// est la meme, sinon la premiere page de celle qui enseigne la meme chose,
/// jamais plus loin que ce que l'eleve a deja lu. Sans cela, le livre ouvrirait,
/// sans le dire, la lecon qui porte aujourd'hui le meme rang. `null` : cet
/// endroit n'est pas de ce plan.
EndroitLivre? dansLePlanDuJour(
  PlanDAvant plan,
  String partie,
  LieuLivre lieu,
) => switch (plan.places[partie]?[lieu.chapitre]) {
  null => null,
  (final PartieLivre la, final int rang, final bool memesLignes) => (
    partie: la,
    lieu: memesLignes
        ? LieuLivre(rang, lieu.debut, lieu.fin)
        : LieuLivre(rang, 1, 1),
  ),
};

/// La partie de ce nom ; `null` : elle n'existe pas, ou plus.
PartieLivre? partieNommee(String nom) =>
    PartieLivre.values.where((PartieLivre x) => x.name == nom).firstOrNull;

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
    final List<int?> n = <int?>[
      for (final String x in p.skip(2)) int.tryParse(x),
    ];
    if (n.contains(null) || n.first! < 1) return null;
    final LieuLivre lieu = LieuLivre(n[1]!, n[2]!, n[3]!);
    // Une place gardee avant que l'empreinte soit retenue est du premier plan.
    final String? empreinte = p[1].split('@').elementAtOrNull(1);
    final PlanDAvant? plan = empreinte == null
        ? plansDAvant.first
        : planDAvant(<String>[empreinte]);
    final EndroitLivre? la = plan == null
        ? null
        : dansLePlanDuJour(plan, p.first, lieu);
    final PartieLivre? partie = la?.partie ?? partieNommee(p.first);
    if (partie == null) return null;
    return PlaceLivre(
      partie: partie,
      pages: p[1],
      page: n[0]!,
      lieu: la?.lieu ?? lieu,
    );
  }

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

  /// Le numero de cette page dans [volet], aujourd'hui ; `null` quand le livre a
  /// change de pages depuis, et que seul le [lieu] la retrouve. Un livre dessine
  /// dont le plan a change dit ou est passee chaque page ([pageDAvant]). Une
  /// place gardee avant que l'empreinte soit retenue (le 24/12/2026 au matin)
  /// est de sa premiere edition : sure pour un livre dessine seulement.
  int? pageDans(
    LivreClasse livre,
    VoletLivre volet, {
    EditionsDAvant editions = pagesDAvant,
  }) {
    if (pages == pagesDe(livre, volet)) return page;
    if (!livre.dessine) return null;
    final int arobase = pages.indexOf('@');
    final int? traduite = pageDAvant(
      partie,
      arobase < 0 ? null : pages.substring(arobase + 1),
      page,
      editions: editions,
    );
    if (traduite != null) return traduite;
    return arobase < 0 && !editions.containsKey(partie) ? page : null;
  }

  /// La page et le nombre de pages du livre, dans la taille ou on l'a lu ;
  /// `null` quand le livre a change de pages depuis : un numero faux ne se
  /// montre pas.
  ({int page, int total})? numero(
    LivreClasse livre, {
    EditionsDAvant editions = pagesDAvant,
  }) {
    for (final AgeLivre age in AgeLivre.values) {
      final PlanLivre plan = ReglageLivre(age: age).plan(livre);
      for (final VoletLivre volet in plan.ouverts) {
        if (volet.partie != partie) continue;
        final int? ici = pageDans(livre, volet, editions: editions);
        if (ici != null) return (page: ici, total: plan.dernier);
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
