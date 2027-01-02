// Les livres de classe (directeur, 23/12/2026 : « creer les supports eux-memes
// pour que l'enseignant puisse les partager en classe comme le Moussaf actuel
// dans l'application [...] des pages normales, mais avec des caracteres adaptes
// aux differents ages » ; « les supports doivent etre en ligne illico : le
// coran du petit, les invocations quotidiennes, l'alphabet et le reste »).
//
// Cinq livres, un document de la Bibliotheque chacun. Le serveur dit qui voit
// quel livre (`library_resource`, comme pour tout document) ; les pages, elles,
// viennent du moteur des livres (`web/livres/classe-*.json`), comme le Coran :
// aucun fichier a deposer, gardees sur l'appareil.
//
// Un livre est une suite de **parties** (une par fichier). « Apprendre a lire »
// en a une par etape des bases, et ses pages se comptent du debut a la fin
// (commande du 13/11/2026, rappelee par le pilote le 23/12). Une partie pas
// encore relue compte dans la numerotation, mais n'a aucun fichier : ses pages
// ne s'ouvrent pas, et celles d'apres ne changeront pas de numero le jour ou
// elle s'ouvrira.

import 'package:flutter/foundation.dart';

import '../livres/ressource_livre.dart';
import 'catalogue_classe.g.dart';

/// La taille des caracteres, dite par l'age. Les lignes d'une lecon sont les
/// memes pour tous, avec le meme numero ; la page, elle, change.
enum AgeLivre {
  /// 6 a 13 ans : les plus grands caracteres.
  enfants,

  /// 14 a 17 ans.
  adolescents,

  /// Les adultes.
  adultes;

  /// La taille d'une tranche d'age du programme (`cohortes_age`) ; `null` si elle
  /// manque ou n'est pas connue.
  static AgeLivre? deCohorte(String? cohorte) => switch (cohorte) {
    'enfant_6_9' || 'enfant_10_13' => enfants,
    'ado_14_17' => adolescents,
    'adulte_18_plus' => adultes,
    _ => null,
  };

  /// Relit une valeur gardee ; `null` si absente ou inconnue.
  static AgeLivre? depuis(String? valeur) =>
      values.where((AgeLivre a) => a.name == valeur).firstOrNull;
}

/// Une partie d'un livre : un fichier par taille.
enum PartieLivre {
  /// Al-Fatiha et le juz 'Amma, en grands mots.
  coran,

  /// Etape 1 des bases : les lettres.
  lettres,

  /// Etape 2 des bases : les voyelles, jusqu'a la chadda.
  voyelles,

  /// Etape 3 des bases : lire dans le Coran. Les sourates courtes, l'etape 4,
  /// se lisent dans « Juz 'Amma en grands mots » (directeur, 02/01/2027).
  lecture,

  /// Un geste par page.
  ablutions,

  /// Un geste, un dessin, une parole.
  priere,

  /// Une parole de tous les jours par page.
  invocations,
}

/// Un livre de classe.
enum LivreClasse {
  /// Le Coran aux grands mots.
  coran('c1a55e00-0000-4000-8000-000000000001', <PartieLivre>[
    PartieLivre.coran,
  ], pageVivante: 'coran.html'),

  /// Apprendre a lire : une partie par etape des bases.
  apprendre('c1a55e00-0000-4000-8000-000000000002', <PartieLivre>[
    PartieLivre.lettres,
    PartieLivre.voyelles,
    PartieLivre.lecture,
  ]),

  /// Les ablutions.
  ablutions(
    'c1a55e00-0000-4000-8000-000000000003',
    <PartieLivre>[PartieLivre.ablutions],
    dessine: true,
    pageVivante: 'ablutions.html',
  ),

  /// La priere. Sa lecon jouee fait une unite et le salut ; le reste s'apprend
  /// dans le livre.
  priere(
    'c1a55e00-0000-4000-8000-000000000004',
    <PartieLivre>[PartieLivre.priere],
    dessine: true,
    pageVivante: 'priere.html',
    sansJeu: <String>{
      "Partie 1\u00a0: L'appel à la prière",
      "L'adhân",
      "L'adhân en entier",
      "Quand on l'entend",
      'Quand il est fini',
      "L'iqâma",
      "L'iqâma en entier",
      'Révision 1',
      'Partie 4\u00a0: Le tachahhoud',
      'Le tachahhoud',
      'Révision 4',
      'La dernière assise',
      'Révision 5',
      'Partie 6\u00a0: Après la prière',
      'Après la prière',
      'Révision 6',
      'Partie 7\u00a0: La prosternation de récitation',
      'La prosternation de récitation',
      'Révision 7',
      "Partie 8\u00a0: Le qunût et l'istikhâra",
      'Le qunût',
      "L'istikhâra",
      'Révision 8',
      'Les cinq prières',
    },
  ),

  /// Les invocations de tous les jours.
  invocations('c1a55e00-0000-4000-8000-000000000005', <PartieLivre>[
    PartieLivre.invocations,
  ], dessine: true);

  const LivreClasse(
    this.ressourceId,
    this.parties, {
    this.dessine = false,
    this.pageVivante,
    this.sansJeu = const <String>{},
  });

  /// Son document dans la Bibliotheque (`library_resource.id`), le meme en
  /// base et ici : c'est lui qui dit si la personne a le droit de le voir.
  final String ressourceId;

  /// Ses parties, dans l'ordre.
  final List<PartieLivre> parties;

  /// Vrai pour un livre dessine : ses dessins existent pour un garcon et une
  /// fille, un homme et une femme.
  final bool dessine;

  /// Le fichier de sa page vivante, sous `web/supports/`
  /// (`lib/core/pages_vivantes`) : le Coran s'y ecoute, un livre dessine s'y
  /// joue ; `null` : il n'en a pas encore.
  final String? pageVivante;

  /// Les chapitres que sa lecon jouee ne fait pas, tels que le livre les ecrit en
  /// francais (`momentsDesPages`), dans toutes les langues : « Jouer » ne s'y
  /// montre pas.
  final Set<String> sansJeu;

  /// Sa page vivante s'ecoute, se repete et se recite de memoire.
  bool get sEcoute => pageVivante != null && !dessine;

  /// Sa page vivante est une lecon jouee, geste apres geste.
  bool get seJoue => pageVivante != null && dessine;

  /// Le livre du document [ressourceId], ou `null` : un document d'une autre
  /// nature.
  static LivreClasse? deRessource(String ressourceId) => values
      .where((LivreClasse l) => l.ressourceId == ressourceId.toLowerCase())
      .firstOrNull;
}

/// Un fichier du catalogue : une partie, dans une taille.
@immutable
class FichierLivre {
  /// Cree l'entree. Sans [ressource], la partie n'est pas encore ouverte.
  const FichierLivre({
    required this.premier,
    required this.pages,
    this.ressource,
  });

  /// Le numero de sa premiere page dans le livre.
  final int premier;

  /// Son nombre de pages.
  final int pages;

  /// Le fichier, ou `null` : une partie pas encore ouverte.
  final RessourceLivre? ressource;

  /// Le numero de sa derniere page.
  int get dernier => premier + pages - 1;
}

/// Une partie d'un livre, dans une taille.
typedef VoletLivre = ({PartieLivre partie, String fichier, FichierLivre etat});

/// Les pages d'un livre dans une taille : ses parties, bout a bout. Les pages
/// se nomment par le numero ecrit en bas ; celles d'une partie fermee se
/// sautent.
@immutable
class PlanLivre {
  /// Cree le plan des [volets], dans l'ordre du livre.
  const PlanLivre(this.volets);

  /// Toutes les parties, ouvertes ou non.
  final List<VoletLivre> volets;

  /// Les parties ouvertes.
  Iterable<VoletLivre> get ouverts =>
      volets.where((VoletLivre v) => v.etat.ressource != null);

  /// Le nombre de pages qui s'ouvrent.
  int get pages =>
      ouverts.fold<int>(0, (int n, VoletLivre v) => n + v.etat.pages);

  /// Le numero de la premiere page ouverte.
  int get premier => ouverts.first.etat.premier;

  /// Le numero de la derniere page ouverte.
  int get dernier => ouverts.last.etat.dernier;

  /// La partie ouverte qui porte la page [numero].
  VoletLivre voletDe(int numero) => ouverts.firstWhere(
    (VoletLivre v) => numero <= v.etat.dernier,
    orElse: () => ouverts.last,
  );

  /// Vrai quand la page [numero] s'ouvre.
  bool contient(int numero) => ouverts.any(
    (VoletLivre v) => numero >= v.etat.premier && numero <= v.etat.dernier,
  );

  /// La page ouverte la plus proche de [numero], en avancant.
  int borner(int numero) {
    if (numero < premier) return premier;
    if (numero > dernier) return dernier;
    final FichierLivre f = voletDe(numero).etat;
    return numero < f.premier ? f.premier : numero;
  }

  /// La page d'apres, ou `null` au bout du livre.
  int? apres(int numero) => numero >= dernier ? null : borner(numero + 1);

  /// La page d'avant, ou `null` au debut du livre.
  int? avant(int numero) {
    if (numero <= premier) return null;
    int voulu = premier;
    for (final VoletLivre v in ouverts) {
      if (v.etat.premier >= numero) break;
      voulu = numero - 1 < v.etat.dernier ? numero - 1 : v.etat.dernier;
    }
    return voulu;
  }

  /// Le rang de la page [numero] parmi les pages ouvertes, depuis zero.
  int rang(int numero) {
    final int cible = borner(numero);
    int n = 0;
    for (final VoletLivre v in ouverts) {
      if (cible <= v.etat.dernier) return n + cible - v.etat.premier;
      n += v.etat.pages;
    }
    return n - 1;
  }

  /// Le numero de la page de rang [rang].
  int numero(int rang) {
    int reste = rang;
    for (final VoletLivre v in ouverts) {
      if (reste < v.etat.pages) return v.etat.premier + reste;
      reste -= v.etat.pages;
    }
    return dernier;
  }
}

/// Comment on montre un livre : la taille, et pour un livre dessine la personne
/// des dessins, et la lecture en lettres latines avec le sens.
@immutable
class ReglageLivre {
  /// Cree un reglage.
  const ReglageLivre({
    this.age = AgeLivre.enfants,
    this.femme = false,
    this.lecture = false,
  });

  /// Relit un reglage garde ([garde]) ; `null` si illisible.
  static ReglageLivre? depuis(String? garde) {
    final List<String> p = (garde ?? '').split('|');
    final AgeLivre? age = AgeLivre.depuis(p.first);
    if (age == null || p.length != 3) return null;
    return ReglageLivre(age: age, femme: p[1] == '1', lecture: p[2] == '1');
  }

  /// L'age d'un jeu ou d'une page vivante ouverts sans passer par un livre : celui
  /// du dernier [mode] choisi, sinon celui du [profil].
  static AgeLivre ageDe({String? mode, String? profil}) =>
      depuis(mode)?.age ?? AgeLivre.depuis(profil) ?? AgeLivre.enfants;

  /// La taille.
  final AgeLivre age;

  /// Les dessins d'une fille ou d'une femme.
  final bool femme;

  /// La parole en lettres latines, et son sens, sous l'arabe.
  final bool lecture;

  /// La forme gardee sur l'appareil.
  String get garde => '${age.name}|${femme ? 1 : 0}|${lecture ? 1 : 0}';

  /// Le nom du fichier de [partie] dans [livre] : une cle du catalogue.
  String fichier(LivreClasse livre, PartieLivre partie) => livre.dessine
      ? '${partie.name}-${age.name}-${femme ? 'f' : 'h'}'
      : '${partie.name}-${age.name}';

  /// La version du texte dans ce fichier ; vide pour un livre de lecture, qui
  /// n'en a qu'une.
  String version(LivreClasse livre) =>
      livre.dessine ? 'fr${lecture ? '-lecture' : ''}' : '';

  /// Les pages de [livre] dans ce reglage.
  PlanLivre plan(LivreClasse livre) => PlanLivre(<VoletLivre>[
    for (final PartieLivre p in livre.parties)
      (
        partie: p,
        fichier: fichier(livre, p),
        etat: fichiersLivresClasse[fichier(livre, p)]!,
      ),
  ]);

  /// Une copie modifiee.
  ReglageLivre avec({AgeLivre? age, bool? femme, bool? lecture}) =>
      ReglageLivre(
        age: age ?? this.age,
        femme: femme ?? this.femme,
        lecture: lecture ?? this.lecture,
      );

  @override
  bool operator ==(Object other) =>
      other is ReglageLivre && other.garde == garde;

  @override
  int get hashCode => garde.hashCode;
}
