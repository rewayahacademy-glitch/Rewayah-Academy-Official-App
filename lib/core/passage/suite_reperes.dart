import '../coran/versets_des_sourates.dart';
import '../livres_classe/livre_classe.dart';
import 'passage.dart';
import 'reperes_livres.g.dart';

/// Le Coran, dans la Bibliotheque (`library_resource.id`), le meme en base et
/// ici.
const String supportCoran = 'c0a4a000-0000-4000-8000-0000000c0a4a';

/// L'edition de [livre] dont parle un passage ecrit aujourd'hui ; `null` pour le
/// juz 'Amma en grands mots, qui a les reperes du Coran.
int? editionDuJour(LivreClasse livre) => reperesDesLivres[livre]?.keys.last;

/// Les endroits d'un support, dans l'ordre : lesquels existent, lequel vient
/// avant l'autre, jusqu'ou va un passage.
class SuiteDeReperes {
  /// Cree une suite : chaque endroit, et combien de rangs il compte.
  const SuiteDeReperes(this.reperes);

  /// Les [pages] d'un document.
  SuiteDeReperes.pages(int pages) : this(<(String?, int)>[(null, pages)]);

  /// La suite de [support], dans [edition] (celle du jour sans elle). `null` :
  /// un document ou un son, qu'il faut ouvrir pour savoir ce qu'il compte, ou
  /// une edition inconnue de cette version de l'application.
  static SuiteDeReperes? de(String support, {int? edition}) {
    if (support == supportCoran) return coran;
    final LivreClasse? livre = LivreClasse.deRessource(support);
    if (livre == LivreClasse.coran) return juzAmma;
    final Map<int, List<Repere>>? editions = reperesDesLivres[livre];
    final List<Repere>? voulue = edition == null
        ? editions?.values.last
        : editions?[edition];
    return voulue == null ? null : SuiteDeReperes(voulue);
  }

  /// Le Coran : 114 sourates, 6236 versets.
  static final SuiteDeReperes coran = SuiteDeReperes(<(String?, int)>[
    for (int i = 0; i < versetsDesSourates.length; i++)
      ('${i + 1}', versetsDesSourates[i]),
  ]);

  /// « Juz 'Amma en grands mots » : Al-Fatiha, puis d'An-Naba' a An-Nas.
  static final SuiteDeReperes juzAmma = SuiteDeReperes(<(String?, int)>[
    coran.reperes.first,
    ...coran.reperes.skip(77),
  ]);

  /// Chaque endroit, et combien de rangs il compte, dans l'ordre.
  final List<(String? ou, int rangs)> reperes;

  /// Combien de versets, de lignes ou de pages en tout.
  int get longueur => reperes.fold(0, (int n, (String?, int) r) => n + r.$2);

  /// La place de [borne], comptee depuis le debut du support ; `null` si elle
  /// n'existe pas.
  int? place(Borne borne) {
    int avant = 0;
    for (final (String? ou, int rangs) in reperes) {
      if (ou == borne.ou) {
        return borne.rang >= 1 && borne.rang <= rangs
            ? avant + borne.rang - 1
            : null;
      }
      avant += rangs;
    }
    return null;
  }

  /// L'endroit de [place] ; `null` hors du support.
  Borne? a(int place) {
    if (place < 0) return null;
    int reste = place;
    for (final (String? ou, int rangs) in reperes) {
      if (reste < rangs) return Borne(reste + 1, ou: ou);
      reste -= rangs;
    }
    return null;
  }

  /// Vrai quand les bouts de [p] existent, dans le bon ordre.
  bool accepte(Passage p) {
    final int? debut = place(p.debut);
    if (debut == null) return false;
    final Borne? derniere = p.fin;
    if (derniere == null) return true;
    final int? fin = place(derniere);
    return fin != null && debut <= fin;
  }

  /// Vrai quand [borne] est dans [p], ses bouts compris. Sans fin, [p] ne tient
  /// que son debut.
  bool dedans(Passage p, Borne borne) {
    final int? ici = place(borne);
    final int? debut = place(p.debut), fin = place(p.fin ?? p.debut);
    return ici != null &&
        debut != null &&
        fin != null &&
        ici >= debut &&
        ici <= fin;
  }

  /// [p], son [bout] glisse jusqu'a [la]. Un bout ne traverse jamais l'autre :
  /// il s'arrete sur lui.
  Passage glisser(Passage p, Bout bout, Borne la) {
    final int? ici = place(la);
    if (ici == null) return p;
    switch (bout) {
      case Bout.debut:
        final int? fin = p.fin == null ? null : place(p.fin!);
        return p.avec(debut: fin != null && ici > fin ? p.fin : la);
      case Bout.fin:
        final int? debut = place(p.debut);
        return p.avec(fin: debut != null && ici < debut ? p.debut : la);
    }
  }

  /// Le bout de [p] le plus proche de [la] : celui qu'un toucher deplace.
  Bout boutProche(Passage p, Borne la) {
    final int? ici = place(la), debut = place(p.debut);
    final int? fin = p.fin == null ? null : place(p.fin!);
    if (ici == null || debut == null || fin == null) return Bout.fin;
    return ici - debut < fin - ici ? Bout.debut : Bout.fin;
  }

  /// [p] apres un toucher sur [la] : le bout le plus proche y vient. Un passage
  /// qui n'a pas de fin en prend une ; touche avant son debut, il commence la.
  /// Touche sur son debut, il s'y arrete : un seul verset. Sur sa fin, rien ne
  /// change : on la confirme.
  Passage toucher(Passage p, Borne la) {
    final int? ici = place(la), debut = place(p.debut);
    if (ici == null) return p;
    if (p.fin == null && debut != null && ici < debut) {
      return p.avec(debut: la, fin: p.debut);
    }
    if (la == p.debut) return p.avec(fin: la);
    return glisser(p, boutProche(p, la), la);
  }
}
