import '../../core/coran/noms_sourates.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/mots_des_livres.dart';
import '../../core/passage/passage.dart';
import '../../core/passage/reperes_livres.g.dart';
import '../../core/passage/suite_reperes.dart';
import '../livres_classe/libelles_livre_classe.dart';

/// Comment un passage se dit a une personne, dans sa langue : jamais « 78:6 »,
/// jamais « L12 ». Les cartes de l'enseignant, l'accueil de l'eleve et celui de
/// la famille disent tous les memes mots.
extension MotsDuPassage on Passage {
  /// Le passage en entier : « Sourate An-Naba', versets 6 a 16 », « Lecon 12,
  /// lignes 3 a 6 », « Les mains, jusqu'a Le visage ».
  String get enMots {
    final Borne fin = this.fin ?? debut;
    final (String lieu, String plage) = (lieuEnMots, plageEnMots);
    if (_croise(fin)) return plage;
    return switch (_nature) {
      _Nature.coran =>
        debut == fin
            ? t.tc.parcours.plage.versetUnique(
                sourate: _nomDeSourate(debut),
                premier: debut.rang,
              )
            : t.tc.parcours.plage.versets(
                sourate: _nomDeSourate(debut),
                premier: debut.rang,
                dernier: fin.rang,
              ),
      _ when lieu.isEmpty => enTeteDePhrase(plage),
      _ when plage.isEmpty => lieu,
      _ => '$lieu, $plage',
    };
  }

  /// Ou il se lit : « Sourate An-Naba' », « Lecon 12 ». Un passage
  /// qui va d'une lecon a l'autre se lit dans son livre : son titre. Vide pour
  /// un document.
  String get lieuEnMots {
    if (!_croise(fin ?? debut)) return _lieu(debut);
    return switch (_livre) {
      final LivreClasse livre => titreLivreClasse(livre),
      null => t.eleve.coran.titre,
    };
  }

  /// Son etendue : « versets 6 a 16 », « ligne 3 ». Vide quand il prend un petit
  /// texte, une page ou un geste entier.
  String get plageEnMots {
    final Borne fin = this.fin ?? debut;
    if (_croise(fin)) {
      if (_nature == _Nature.coran) {
        return t.tc.parcours.plage.versetsCroisee(
          sourateDebut: _nomDeSourate(debut),
          versetDebut: debut.rang,
          sourateFin: _nomDeSourate(fin),
          versetFin: fin.rang,
        );
      }
      return t.passage.jusqua(debut: _entier(debut), fin: _entier(fin));
    }
    if (_seul(debut)) return '';
    final int a = _numero(debut), b = _numero(fin);
    return switch (_unite(debut)) {
      _Unite.verset =>
        a == b ? t.passage.verset(n: a) : t.passage.versets(debut: a, fin: b),
      _Unite.ligne =>
        a == b ? t.passage.ligne(n: a) : t.passage.lignes(debut: a, fin: b),
      _Unite.page =>
        a == b ? t.passage.page(n: a) : t.passage.pages(debut: a, fin: b),
    };
  }

  /// Un endroit de ce support : « verset 6 », « ligne 3 », « Les mains ».
  String borneEnMots(Borne borne) {
    if (_seul(borne)) return _lieu(borne);
    final int n = _numero(borne);
    return switch (_unite(borne)) {
      _Unite.verset => t.passage.verset(n: n),
      _Unite.ligne => t.passage.ligne(n: n),
      _Unite.page => t.passage.page(n: n),
    };
  }

  /// Un bout de ce passage : comme [borneEnMots], avec son lieu quand le passage
  /// va d'un lieu a l'autre : « Sourate An-Naba', verset 40 ».
  String boutEnMots(Borne bout) =>
      _croise(fin ?? debut) ? _entier(bout) : borneEnMots(bout);

  /// Vrai quand on choisit des versets ; faux : des lignes, des pages.
  bool get enVersets => _unite(debut) == _Unite.verset;

  LivreClasse? get _livre => LivreClasse.deRessource(support);

  _Nature get _nature => switch (_livre) {
    LivreClasse.coran => _Nature.coran,
    LivreClasse.apprendre => _Nature.lire,
    LivreClasse.ablutions ||
    LivreClasse.priere ||
    LivreClasse.invocations => _Nature.dessine,
    null => support == supportCoran ? _Nature.coran : _Nature.document,
  };

  _Unite _unite(Borne b) => switch (_nature) {
    _Nature.coran => _Unite.verset,
    _Nature.lire when _sourateDe(b.ou) != null => _Unite.verset,
    _Nature.document => _Unite.page,
    _Nature.lire || _Nature.dessine => _Unite.ligne,
  };

  /// La sourate qu'apprenait la lecon [ou], et son premier verset : dans
  /// l'edition 1 d'« Apprendre a lire » seulement.
  (int sourate, int premier)? _sourateDe(String? ou) =>
      edition == 1 ? souratesDesLecons[ou] : null;

  /// Le numero que la personne lit : le verset, pour une lecon qui apprend une
  /// sourate.
  int _numero(Borne b) => switch (_sourateDe(b.ou)) {
    (_, final int premier) when _nature == _Nature.lire => premier + b.rang - 1,
    _ => b.rang,
  };

  /// Vrai quand les deux bouts n'ont pas le meme lieu.
  bool _croise(Borne fin) => _lieu(debut) != _lieu(fin);

  /// Vrai quand cet endroit se prend entier.
  bool _seul(Borne b) => switch (_nature) {
    _Nature.dessine => true,
    _Nature.lire =>
      b.ou == codeAlphabet ||
          b.ou == codeSourates ||
          titresDesTextes.containsKey(b.ou),
    _Nature.coran || _Nature.document => false,
  };

  /// Un endroit avec son lieu : « Lecon 12, ligne 3 ».
  String _entier(Borne b) =>
      _seul(b) ? _lieu(b) : '${_lieu(b)}, ${borneEnMots(b)}';

  String _lieu(Borne b) {
    final String ou = b.ou ?? '';
    return switch (_nature) {
      _Nature.coran => t.passage.sourate(nom: _nomDeSourate(b)),
      _Nature.lire => switch (_sourateDe(ou)) {
        (final int sourate, _) => t.passage.sourate(nom: nomDeSourate(sourate)),
        null => switch (titresDesTextes[ou]) {
          final String titre => t.passage.texte(titre: titre),
          null => ou.isEmpty ? '' : nomDeLaSeance(ou),
        },
      },
      _Nature.dessine => _moment(ou),
      _Nature.document => '',
    };
  }

  /// Le moment d'un geste ou d'une parole, tel que le livre l'ecrit.
  String _moment(String ou) {
    for (final PartieLivre partie in _livre!.parties) {
      final int i = codesDesPages[partie]?.indexOf(ou) ?? -1;
      if (i >= 0) {
        final String langue = LocaleSettings.currentLocale.languageCode;
        return (motsDesLivres(langue)?.moments ?? momentsDesPages)[partie]![i];
      }
    }
    return '';
  }

  static String _nomDeSourate(Borne b) {
    final int? n = int.tryParse(b.ou ?? '');
    return n != null && n >= 1 && n <= 114 ? nomDeSourate(n) : b.ou ?? '';
  }
}

/// Ce qui distingue chaque page d'un livre dessine, dans la langue de la
/// personne.
List<String> detailsDuLivre(PartieLivre partie) =>
    (motsDesLivres(LocaleSettings.currentLocale.languageCode)?.details ??
    detailsDesPages)[partie]!;

/// [s] en tete de phrase : « Verset 6 ».
String enTeteDePhrase(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

enum _Nature { coran, lire, dessine, document }

enum _Unite { verset, ligne, page }
