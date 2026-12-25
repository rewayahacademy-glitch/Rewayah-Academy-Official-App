import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/place_livre.dart';

/// Une page, et la taille ou son numero se compte : la page 60 des enfants est
/// la page 24 des adultes.
typedef PageComptee = ({int numero, ReglageLivre dans});

/// Ou la personne en est dans un livre ouvert, et la taille qui le lui montre.
///
/// Un numero de page ne dit rien sans la taille ou il est compte. Les pertes de
/// place relues le 25/12/2026 venaient toutes de la : le numero d'une taille lu
/// dans une autre, ou la page 1 montree faute de savoir. D'ou trois regles,
/// ecrites ici et nulle part ailleurs :
///
/// 1. **Seule la personne change d'endroit** : en ouvrant le livre, en tournant
///    une page, dans « Aller a ». Une taille choisie, un fichier qui arrive ou
///    qui manque n'y touchent pas.
/// 2. **Un numero va toujours avec sa taille.** D'une taille a l'autre, c'est la
///    ligne lue qui dit la page.
/// 3. **Ce qu'on ne sait pas ne se montre pas, et ne se garde pas.** Tant qu'un
///    fichier en route peut le dire, on l'attend.
class EndroitDuLecteur {
  /// Ouvre [livre] dans [reglage], a [place] ; sans place, au debut. [sur] :
  /// faux quand on n'a pas pu lire ce que le compte garde ; ouvrir le livre ne
  /// l'efface pas.
  EndroitDuLecteur({
    required this.livre,
    required ReglageLivre reglage,
    required this.fichier,
    required this.redemander,
    PlaceLivre? place,
    bool sur = true,
  }) : _reglage = reglage {
    _partie = plan.ouverts.first.partie;
    _page = (numero: plan.premier, dans: reglage);
    _incertain = !sur;
    if (place != null) _poser(place);
  }

  /// Le livre.
  final LivreClasse livre;

  /// L'etat d'un fichier : lu, en route, ou pas arrive. Le regarder le fait
  /// venir ; quand il change, [avancer] est a appeler.
  final AsyncValue<LivreLu> Function(String nom) fichier;

  /// Redemande un fichier qui n'est pas arrive.
  final void Function(String nom) redemander;

  ReglageLivre _reglage;
  ReglageLivre? _demande;

  // L'endroit : une page, sa ligne, ou les deux.
  late PartieLivre _partie;
  PageComptee? _page;
  LieuLivre? _ligne;

  /// Vrai quand le livre s'est ouvert au debut faute de savoir ou l'on en etait :
  /// rien ne se garde tant que la personne n'a pas tourne une page.
  bool _incertain = false;

  /// La page montree quand celle de l'endroit ne peut pas se savoir dans cette
  /// taille ([_approcher]). Elle ne change pas l'endroit, et ne se garde pas.
  PageComptee? _proche;

  /// La taille et les dessins montres.
  ReglageLivre get reglage => _reglage;

  /// Ceux que la personne vient de choisir, tant que leur page n'est pas la :
  /// celle d'avant reste a l'ecran.
  ReglageLivre? get demande => _demande;

  /// Les pages du livre, dans la taille montree.
  PlanLivre get plan => _reglage.plan(livre);

  /// La partie ou l'on est.
  PartieLivre get partie => _partie;

  /// La partie ou l'on est, dans la taille montree.
  VoletLivre get volet => _volet(_reglage);

  /// Le numero de la page montree ; `null` tant qu'on ne sait pas laquelle.
  int? get page => _numeroDans(_reglage) ?? _proche?.numero;

  /// La place a garder : la page montree, et sa ligne. `null` tant que la page
  /// n'est pas lue, ou qu'elle n'est que proche ([_proche]).
  PlaceLivre? get place {
    final VoletLivre volet = this.volet;
    if (_incertain || _lu(volet) == null) return null;
    final int? numero = _numeroDans(_reglage);
    final LieuLivre? ligne = _ligneSue;
    if (numero == null || ligne == null) return null;
    return PlaceLivre(
      partie: _partie,
      pages: PlaceLivre.pagesDe(livre, volet),
      page: numero,
      lieu: ligne,
    );
  }

  /// La personne va a la page [numero], comptee dans [dans] : une feuille ou un
  /// feuilletage peut repondre apres qu'une autre taille est arrivee. Faux quand
  /// elle y est deja.
  bool aller(int numero, {required ReglageLivre dans}) {
    final PlanLivre pages = dans.plan(livre);
    final int cible = pages.borner(numero);
    if (!_incertain && _numeroSansLigne(dans) == cible) return false;
    _partie = pages.voletDe(cible).partie;
    _page = (numero: cible, dans: dans);
    _ligne = null;
    _incertain = false;
    avancer();
    return true;
  }

  /// La personne revient a [place].
  void reprendre(PlaceLivre place) {
    _poser(place);
    avancer();
  }

  /// Va a [place]. Quand sa partie s'est fermee depuis, rien ne bouge, et rien
  /// ne se garde a sa place.
  void _poser(PlaceLivre place) {
    _incertain = !plan.ouverts.any((VoletLivre v) => v.partie == place.partie);
    if (_incertain) return;
    _partie = place.partie;
    _page = null;
    _ligne = place.lieu;
    // Son numero vaut encore dans la taille ou on l'a compte, tant que le livre
    // garde ses pages, ou qu'on sait ou elles sont passees.
    for (final AgeLivre age in AgeLivre.values) {
      final ReglageLivre dans = reglage.avec(age: age);
      final VoletLivre compte = _volet(dans);
      final int? numero = place.pageDans(livre, compte);
      if (numero == null) continue;
      _page = (
        numero: numero.clamp(compte.etat.premier, compte.etat.dernier),
        dans: dans,
      );
      // La page d'une ancienne edition a sa ligne d'alors : la page lue dira
      // celle d'aujourd'hui.
      if (place.pages != PlaceLivre.pagesDe(livre, compte)) _ligne = null;
    }
  }

  /// La personne choisit [reglage] : l'endroit ne change pas. De deux choix
  /// rapproches, le dernier reste. Un fichier qui n'etait pas arrive se
  /// redemande.
  void choisir(ReglageLivre reglage) {
    _demande = reglage;
    _redemander(_volet(reglage));
    if (_page case (numero: _, :final ReglageLivre dans) when _ligne == null) {
      _redemander(_volet(dans));
    }
    avancer();
  }

  /// Un fichier est arrive, ou manque : la taille choisie remplace celle d'avant
  /// des que sa page est la, ou qu'on sait qu'elle ne viendra pas.
  void avancer() {
    final ReglageLivre? choisi = _demande;
    if (choisi != null && !_enRoute(_volet(choisi))) {
      _demande = null;
      _reglage = choisi;
    }
    // Quand elle porte ici un numero sans qu'on lise sa ligne, autant l'y
    // compter : la page montree dira cette ligne.
    if (_numeroSansLigne(_reglage) case final int numero) {
      _page = (numero: numero, dans: _reglage);
    }
    // Le fichier de la page montree se suit toujours : sa ligne se garde des
    // qu'elle est lue.
    fichier(volet.fichier);
    _approcher();
  }

  /// La page d'ou l'on vient n'est pas arrivee : sa ligne ne se sait pas. La page
  /// montree est alors celle qui tombe a la meme hauteur de la partie, jamais la
  /// premiere.
  void _approcher() {
    _proche = null;
    final PageComptee? la = _page;
    if (la == null || _ligne != null || page != null) return;
    final VoletLivre avant = _volet(la.dans), ici = volet;
    if (_lu(ici) == null || _enRoute(avant)) return;
    final double part =
        (la.numero - avant.etat.premier) / (avant.etat.pages - 1);
    _proche = (
      numero: ici.etat.premier + (part * (ici.etat.pages - 1)).round(),
      dans: _reglage,
    );
  }

  /// Le numero de l'endroit dans [r] ; `null` tant qu'on ne le sait pas.
  int? _numeroDans(ReglageLivre r) {
    if (_numeroSansLigne(r) case final int numero) return numero;
    final VoletLivre volet = _volet(r);
    final LivreLu? lu = _lu(volet);
    final LieuLivre? ligne = lu == null ? null : _ligneSue;
    if (lu == null || ligne == null) return null;
    return volet.etat.premier + lu.pageDe(ligne, r.version(livre)) - 1;
  }

  /// Le meme, quand il se sait sans lire de ligne : [r] a les memes pages, ou
  /// c'est la premiere d'une partie, qui l'est dans toutes les tailles. Une ligne
  /// gardee en sait plus : elle peut etre au milieu de cette page.
  int? _numeroSansLigne(ReglageLivre r) {
    final PageComptee? page = _page;
    if (page == null) return null;
    if (livre.dessine || page.dans.age == r.age) return page.numero;
    final bool premiere =
        _ligne == null && page.numero == _volet(page.dans).etat.premier;
    return premiere ? _volet(r).etat.premier : null;
  }

  /// La ligne de l'endroit : celle qu'on a gardee, ou celle de sa page une fois
  /// lue.
  LieuLivre? get _ligneSue {
    if (_ligne case final LieuLivre ligne) return ligne;
    final (:int numero, :ReglageLivre dans) = _page!;
    final VoletLivre volet = _volet(dans);
    return _lu(volet)
        ?.page(dans.version(livre), numero - volet.etat.premier + 1)
        .lieu;
  }

  void _redemander(VoletLivre volet) {
    final AsyncValue<LivreLu> etat = fichier(volet.fichier);
    if (etat.hasError && !etat.isLoading) redemander(volet.fichier);
  }

  bool _enRoute(VoletLivre volet) =>
      _lu(volet) == null && fichier(volet.fichier).isLoading;

  LivreLu? _lu(VoletLivre volet) => fichier(volet.fichier).value;

  VoletLivre _volet(ReglageLivre r) =>
      r.plan(livre).volets.firstWhere((VoletLivre v) => v.partie == _partie);
}
