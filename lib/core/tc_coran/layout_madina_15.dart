import 'package:flutter/foundation.dart';

import '../livres/catalogue_madina15.g.dart';
import '../livres/chargeur_livres.dart';
import '../livres/livre_tranches.dart';
import '../theme/app_typography.dart' show AppFontFamily;
import 'port_layout_mushaf.dart';

/// La famille de police du texte de la mise en page de Medine (MUSHAF-15L).
///
/// **Un choix par constante, jamais deux endroits.** KFGQPC UthmanicHafs v3.0
/// porte tous les codepoints du texte officiel et ses signes de pause ;
/// `UthmanTahaNaskh`, qui sert le reste de l'application, n'en porte pas 16
/// (alef wasla, tanwin ouvert, petites lettres) ni aucun signe de pause.
///
/// L'entree `pubspec.yaml` qui declare cette famille est decrite dans
/// `docs/current/coran/PUBSPEC_MUSHAF_15L.md` (decision du directeur du
/// 11/10/2026). Tant qu'elle n'y est pas, Flutter retombe sur la police de
/// secours : la composition reste juste, les glyphes manquants sont ceux de la
/// police de secours. Les tests et les captures chargent le fichier de police
/// avec `FontLoader` sous ce meme nom.
abstract final class FamilleMushaf15L {
  /// Le nom de la famille declaree dans `pubspec.yaml`.
  static const String nom = AppFontFamily.arabeMushaf;

  /// Le fichier de police, pour `FontLoader` dans les tests et les captures.
  static const String fichier = 'assets/fonts/UthmanicHafs-v-3.0.ttf';
}

/// Le nombre de lignes d'une page ordinaire du Mushaf de Medine.
const int lignesPageMadina15 = 15;

/// Le nombre de lignes des deux premieres pages (Al-Fatiha, debut d'Al-Baqara).
const int lignesPagesDebutMadina15 = 8;

/// La proportion du cadre de texte, largeur divisee par hauteur.
const double ratioCadreMadina15 = 0.7;

/// Le sommaire du livre « madina15 » : les noms arabes des 114 sourates tels
/// que le KFGQPC les ecrit, et la basmala imprimee (le texte du verset 1:1,
/// sans numero), pour la ligne qui ouvre chaque sourate sauf Al-Fatiha et
/// At-Tawba.
@immutable
class SommaireMadina15 {
  /// Cree le sommaire.
  const SommaireMadina15({required this.noms, required this.basmala});

  /// Lit le JSON du sommaire.
  factory SommaireMadina15.depuisJson(Map<String, Object?> json) =>
      SommaireMadina15(
        noms: List<String>.unmodifiable(
          (json['sourates']! as List<Object?>).cast<String>(),
        ),
        basmala: json['basmala']! as String,
      );

  /// Les noms des sourates, du rang 1 (indice 0) au rang 114.
  final List<String> noms;

  /// La basmala imprimee.
  final String basmala;
}

/// Une tranche du livre « madina15 » : les pages au format du generateur,
/// a partir de [premierePage].
@immutable
class TrancheMadina15 {
  /// Cree la tranche.
  const TrancheMadina15({required this.premierePage, required this.pages});

  /// Lit le JSON d'une tranche.
  factory TrancheMadina15.depuisJson(
    Map<String, Object?> json,
    int premierePage,
  ) => TrancheMadina15(
    premierePage: premierePage,
    pages: List<String>.unmodifiable(
      (json['donnees']! as List<Object?>).cast<String>(),
    ),
  );

  /// Le numero de sa premiere page.
  final int premierePage;

  /// Ses pages, au format de `tool/generer_layout_madina_15.dart`.
  final List<String> pages;
}

/// La mise en page du Mushaf de Medine : 604 pages de 15 lignes (8 pour les
/// pages 1 et 2), d'apres le texte KFGQPC UthmanicHafs v3.0 et ses sauts de
/// ligne (paquet `@quran.ws/text` 0.1.0, valides contre `hafsData_v2-0.csv`
/// du KFGQPC). Voir `docs/current/coran/DONNEES-MUSHAF-MADINA-15.md`.
///
/// Une source **reelle** : elle ne devine ni ne rearrange rien, elle lit ce que
/// le generateur (`tool/generer_layout_madina_15.dart`) a ecrit.
///
/// LIVRES-2 (30/11/2026) : ces donnees ne sont plus compilees dans le code
/// (4,04 Mo de JavaScript, arabe echappe). C'est le livre « madina15 » du
/// moteur des livres : des fichiers statiques versionnes (`web/livres/`), lus
/// par tranche de vingt pages a la demande, gardes sur l'appareil, et
/// analyses page par page.
class LayoutMadina15 implements PortLayoutMushaf {
  /// Cree la source sur [chargeur].
  LayoutMadina15({required ChargeurLivres chargeur, LivreTranches? livre})
    : _lecteur = LecteurLivre<SommaireMadina15, TrancheMadina15>(
        livre: livre ?? livreMadina15,
        chargeur: chargeur,
        lireSommaire: SommaireMadina15.depuisJson,
        lireTranche: TrancheMadina15.depuisJson,
      );

  final LecteurLivre<SommaireMadina15, TrancheMadina15> _lecteur;
  final Map<int, LayoutPage> _cache = <int, LayoutPage>{};

  /// Le livre lu.
  LivreTranches get livre => _lecteur.livre;

  @override
  Future<DisponibiliteLayout> disponibilite() async =>
      DisponibiliteLayout.fidele;

  /// La page [numeroPage], ou `null` hors de 1 a 604. Leve `EchecLivre`
  /// quand sa tranche n'a pas pu etre lue : l'ecran le dit et propose
  /// « Reessayer », il ne compose jamais une page approchee a la place.
  @override
  Future<LayoutPage?> layoutDe(int numeroPage) async {
    if (numeroPage < 1 || numeroPage > livre.nombrePages) return null;
    final LayoutPage? deja = _cache[numeroPage];
    if (deja != null) return deja;
    final SommaireMadina15 sommaire = await _lecteur.sommaire();
    final TrancheMadina15? tranche = await _lecteur.tranche(numeroPage);
    if (tranche == null) return null;
    return _cache[numeroPage] = analyserPageMadina15(
      numeroPage,
      tranche.pages[numeroPage - tranche.premierePage],
      sommaire: sommaire,
    );
  }

  /// Le sommaire (noms des sourates, basmala).
  Future<SommaireMadina15> sommaire() => _lecteur.sommaire();

  /// Telecharge et garde tout le livre, sans le decoder.
  Future<bool> toutPrecharger() => _lecteur.toutPrecharger();
}

/// Analyse une page generee (format dans `tool/generer_layout_madina_15.dart`).
/// Avec [sommaire], la page porte les noms des sourates qu'elle montre et la
/// basmala ([LayoutPage.nomsSourates], [LayoutPage.basmala]).
@visibleForTesting
LayoutPage analyserPageMadina15(
  int numeroPage,
  String donnee, {
  SommaireMadina15? sommaire,
}) {
  final List<String> brut = donnee.split('\n');
  final List<String> entete = brut.first.split(';');
  final List<int> quarts = entete.length > 3 && entete[3].isNotEmpty
      ? entete[3].split(',').map(int.parse).toList(growable: false)
      : const <int>[];
  final List<SectionLigne> lignes = <SectionLigne>[];
  for (int i = 1; i < brut.length; i++) {
    final String ligne = brut[i];
    final int numero = i;
    switch (ligne[0]) {
      case 'H':
        lignes.add(
          SectionLigne(
            numero: numero,
            segments: const <SegmentVersetLigne>[],
            centree: true,
            type: TypeLigneMushaf.enteteSourate,
            sourate: int.parse(ligne.substring(2)),
          ),
        );
      case 'B':
        lignes.add(
          SectionLigne(
            numero: numero,
            segments: const <SegmentVersetLigne>[],
            centree: true,
            type: TypeLigneMushaf.basmala,
            sourate: int.parse(ligne.substring(2)),
          ),
        );
      default:
        final int sep = ligne.indexOf(';', 2);
        final int flags = int.parse(ligne.substring(2, sep));
        lignes.add(
          SectionLigne(
            numero: numero,
            segments: <SegmentVersetLigne>[
              for (final String s in ligne.substring(sep + 1).split('¦'))
                _segment(s),
            ],
            // MUSHAF-L18 (diagnostic D4, correctif 3.1) : les pages 1 et 2
            // de l'edition ont des lignes courtes et centrees ; le fichier ne
            // marque que la page 1. Corrige a la lecture : les fichiers de
            // `web/livres/` et leur empreinte ne changent pas.
            centree: flags & 1 != 0 || numeroPage == 2,
            termineLaSourate: flags & 2 != 0,
          ),
        );
    }
  }
  final Set<int> sourates = <int>{
    for (final SectionLigne l in lignes) ...<int>[
      ?l.sourate,
      for (final SegmentVersetLigne s in l.segments) s.sourate,
    ],
  };
  return LayoutPage(
    numeroPage: numeroPage,
    lignes: List<SectionLigne>.unmodifiable(lignes),
    nombreLignes: numeroPage <= 2
        ? lignesPagesDebutMadina15
        : lignesPageMadina15,
    ratioLargeurSurHauteur: ratioCadreMadina15,
    juz: int.parse(entete[0]),
    hizb: int.parse(entete[1]),
    rubDansHizb: int.parse(entete[2]),
    quartsDebutes: quarts,
    nomsSourates: sommaire == null
        ? const <int, String>{}
        : Map<int, String>.unmodifiable(<int, String>{
            for (final int s in sourates) s: sommaire.noms[s - 1],
          }),
    basmala: sommaire?.basmala,
  );
}

SegmentVersetLigne _segment(String s) {
  final int a = s.indexOf(':');
  final int b = s.indexOf(':', a + 1);
  final int c = s.indexOf(':', b + 1);
  final int f = int.parse(s.substring(b + 1, c));
  return SegmentVersetLigne(
    sourate: int.parse(s.substring(0, a)),
    ayah: int.parse(s.substring(a + 1, b)),
    texte: s.substring(c + 1),
    debuteLAyah: f & 1 != 0,
    termineLAyah: f & 2 != 0,
  );
}

/// Les reperes imprimes de la page, en arabe quelle que soit la langue de
/// l'interface : c'est le texte de l'edition, pas un libelle d'ecran (il ne
/// passe donc pas par slang, qui exige une valeur differente par langue).
abstract final class ReperesMadina15 {
  /// Le titre d'une sourate : `سُورَةُ البَقَرَة`.
  static String sourate(String nom) => 'سُورَةُ $nom';

  /// Le repere du juz, en chiffres arabes deja ecrits.
  static String juz(String chiffres) => 'الجزء $chiffres';

  /// Le repere du quart de hizb [quart] (1 a 240), qui commence sur la page :
  /// le hizb, son quart, sa moitie ou ses trois quarts.
  static String quartDeHizb(int quart, String chiffresHizb) =>
      switch ((quart - 1) % 4) {
        0 => 'الحزب $chiffresHizb',
        1 => 'ربع الحزب $chiffresHizb',
        2 => 'نصف الحزب $chiffresHizb',
        _ => 'ثلاثة أرباع الحزب $chiffresHizb',
      };
}
