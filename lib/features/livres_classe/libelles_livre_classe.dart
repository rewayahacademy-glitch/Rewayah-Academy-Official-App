import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/service_coran.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/livres_classe_providers.dart';
import '../../core/livres_classe/place_livre.dart';
import '../../core/tc_bibliotheque/ma_lecture.dart';

/// Les mots des livres de classe, ecrits une fois pour le lecteur et la salle.

/// Vrai quand « Lecture et sens » se propose. En arabe, la parole se lit deja,
/// et son sens est dans ses mots : le choix ne se montre que s'il est mis
/// (une classe lue dans une autre langue), pour pouvoir l'enlever.
bool proposeLectureEtSens(ReglageLivre reglage) =>
    reglage.lecture || LocaleSettings.currentLocale != AppLocale.ar;

/// Le titre d'un livre.
String titreLivreClasse(LivreClasse livre) => switch (livre) {
  LivreClasse.coran => t.livresClasse.titres.coran,
  LivreClasse.apprendre => t.livresClasse.titres.apprendre,
  LivreClasse.ablutions => t.livresClasse.titres.ablutions,
  LivreClasse.priere => t.livresClasse.titres.priere,
  LivreClasse.invocations => t.livresClasse.titres.invocations,
};

/// Le nom d'une partie d'« Apprendre a lire » ; `null` pour un livre d'un seul
/// tenant : il n'a que son titre.
String? nomDuVolet(PartieLivre partie) => switch (partie) {
  PartieLivre.lettres => t.livresClasse.parties.lettres,
  PartieLivre.voyelles => t.livresClasse.parties.voyelles,
  PartieLivre.lecture => t.livresClasse.parties.lecture,
  PartieLivre.coran ||
  PartieLivre.ablutions ||
  PartieLivre.priere ||
  PartieLivre.invocations => null,
};

/// Le nom d'une taille.
String nomDeLaTaille(AgeLivre age) => switch (age) {
  AgeLivre.enfants => t.livresClasse.tailles.enfants,
  AgeLivre.adolescents => t.livresClasse.tailles.adolescents,
  AgeLivre.adultes => t.livresClasse.tailles.adultes,
};

/// La personne des dessins : un garcon, une fille, un homme ou une femme.
String nomDeLaPersonne(ReglageLivre reglage) => switch (reglage) {
  ReglageLivre(age: AgeLivre.adultes, femme: false) => t.livresClasse.homme,
  ReglageLivre(age: AgeLivre.adultes, femme: true) => t.livresClasse.femme,
  ReglageLivre(femme: false) => t.livresClasse.garcon,
  ReglageLivre(femme: true) => t.livresClasse.fille,
};

/// Le mode choisi, en mots : l'age, et pour un livre dessine la personne.
String nomDuMode(LivreClasse livre, ReglageLivre reglage) => livre.dessine
    ? t.livresClasse.ageEtPersonne(
        age: nomDeLaTaille(reglage.age),
        personne: nomDeLaPersonne(reglage),
      )
    : nomDeLaTaille(reglage.age);

/// La page des vingt-huit lettres ensemble, qui ouvre « Apprendre a lire » : un
/// tableau, sans lignes numerotees.
const String codeAlphabet = 'A';

/// La page des dix-sept sourates ensemble, un tableau elle aussi : elle n'est
/// plus que dans les passages donnes avec l'edition 1 d'« Apprendre a lire ».
const String codeSourates = 'S';

/// Le nom d'une seance d'un livre de lecture : « Lecon 3 », « Revision 2 »,
/// « Regle », et les deux pages d'ouverture : « Tout l'alphabet », « Les
/// dix-sept sourates ».
String nomDeLaSeance(String code) {
  final String numero = code.substring(1);
  return switch (code[0]) {
    'L' => t.livresClasse.lecon(numero: numero),
    'R' => t.livresClasse.revision(numero: numero),
    'A' => t.livresClasse.toutAlphabet,
    'S' => t.livresClasse.toutesSourates,
    _ => t.livresClasse.regle,
  };
}

/// Le nom d'une sourate, tel que le corpus de l'application l'ecrit ; sans
/// lui, son numero.
String nomDeLaSourate(WidgetRef ref, int numero) =>
    ref
        .watch(souratesProvider)
        .value
        ?.where((Sourate s) => s.numero == numero)
        .firstOrNull
        ?.nom ??
    t.livresClasse.sourate(numero: numero);

/// Ou l'on est, en mots : la sourate et ses versets, la lecon et ses lignes,
/// ou le moment. Jamais « page 9 » a quelqu'un qui cherche sa lecon : la page
/// change avec la taille, la ligne non.
String lieuDeLaPage(
  WidgetRef ref,
  PartieLivre partie,
  LivreLu livre,
  String version,
  PageLue page,
) => lieuxDeLaPage(ref, partie, livre, version, page).first;

/// Le meme endroit, du plus complet au plus court : la partie, la lecon et ses
/// lignes ; la lecon et ses lignes ; la lecon seule. Ce qui ne tient pas dans
/// l'en-tete se lit en haut de la page. [etroit] : avec, en dernier, la seule
/// partie d'un livre dessine.
List<String> lieuxDeLaPage(
  WidgetRef ref,
  PartieLivre partie,
  LivreLu livre,
  String version,
  PageLue page, {
  bool etroit = false,
}) {
  final (String lieu, String court) = _lieu(ref, livre, version, page);
  final String? volet = nomDuVolet(partie);
  return <String>[
    if (volet != null && lieu.isNotEmpty)
      t.livresClasse.dansLaPartie(partie: volet, lieu: lieu),
    lieu,
    if (court != lieu) court,
    if (etroit) ?_partieDuMoment(livre, version, page, court),
  ];
}

final RegExp _deuxPoints = RegExp(r'\s?: ');

/// « Partie 7 », pour une page d'un livre dessine dont le moment est trop long
/// pour un petit telephone.
String? _partieDuMoment(
  LivreLu livre,
  String version,
  PageLue page,
  String court,
) {
  if (version.isEmpty) return null;
  final String? annonce = livre
      .chapitres(version)
      .take(page.lieu.chapitre + 1)
      .where((ChapitreLivre c) => c.titre.contains(_deuxPoints))
      .lastOrNull
      ?.titre
      .split(_deuxPoints)
      .first;
  return annonce == court ? null : annonce;
}

/// Ce qu'une lecon contient, dans la table du livre. Une sourate apprise en deux
/// lecons (Al-'Adiyat) dit ses versets : sans eux, les deux lignes auraient le
/// meme nom.
String detailDansLaTable(ChapitreLivre c, List<ChapitreLivre> table) {
  if (c.versets case (:final int premier, :final int dernier)
      when table.where((ChapitreLivre x) => x.titre == c.titre).length > 1) {
    return _versets(c.titre, premier, dernier);
  }
  return c.titre;
}

String _versets(String sourate, int debut, int fin) => debut == fin
    ? t.livresClasse.verset(sourate: sourate, numero: debut)
    : t.livresClasse.versets(sourate: sourate, debut: debut, fin: fin);

/// L'endroit, entier puis court : « Lecon 10, lignes 10 a 13 », « Lecon 10 ».
(String, String) _lieu(
  WidgetRef ref,
  LivreLu livre,
  String version,
  PageLue page,
) {
  final LieuLivre l = page.lieu;
  final List<ChapitreLivre> table = livre.chapitres(version);
  if (livre.coran) {
    // La page qui ouvre le livre n'est dans aucune sourate : elle n'a que son
    // numero.
    if (l.chapitre == 0) return ('', '');
    final String sourate = nomDeLaSourate(ref, l.chapitre);
    return (_versets(sourate, l.debut, l.fin), sourate);
  }
  if (table.isEmpty) return ('', '');
  final ChapitreLivre? ici = l.debut > 0
      ? table.elementAtOrNull(l.chapitre - 1)
      : table.elementAtOrNull(l.chapitre);
  final String? code = ici?.code;
  // Une annonce, un petit texte : « Chapitre 7 : L'ecriture… », « Partie 2 : Des
  // bras aux pieds » (l'espace y est parfois insecable) ; son titre est ecrit en
  // grand sur la page.
  if (code == null) {
    final String titre = ici?.titre ?? '';
    return (titre, titre.split(_deuxPoints).first);
  }
  // Une lecon qui apprend une sourate se dit comme dans le Coran : la sourate,
  // avec le nom que la page ecrit, et ses versets.
  if (ici?.versets case (:final int premier, dernier: _)) {
    return (
      _versets(ici!.titre, premier + l.debut - 1, premier + l.fin - 1),
      ici.titre,
    );
  }
  final String nom = nomDeLaSeance(code);
  if (code == codeAlphabet || code == codeSourates) return (nom, nom);
  return (
    l.debut == l.fin
        ? t.livresClasse.ligne(partie: nom, numero: l.debut)
        : t.livresClasse.lignes(partie: nom, debut: l.debut, fin: l.fin),
    nom,
  );
}

/// La page d'une place gardee (« Page 12 sur 139 ») ; `null` quand le livre a
/// change de pages depuis, ou quand on ne la sait pas : un numero faux ne se
/// montre pas.
String? pageEnMots(WidgetRef ref, PlaceLecture? place) =>
    switch (place == null ? null : numeroDeLaPlace(ref, place)) {
      null => null,
      (:final int page, :final int total) => t.commun.formats.pageSur(
        page: page,
        total: total,
      ),
    };

/// La page d'une place gardee, et le nombre de pages de son document.
({int page, int total})? numeroDeLaPlace(WidgetRef ref, PlaceLecture place) {
  final LivreClasse? livre = LivreClasse.deRessource(place.ressource);
  if (livre != null) return PlaceLivre.depuis(place.endroit)?.numero(livre);
  if ((place.sourate, place.verset) case (
    final int sourate,
    final int verset,
  )) {
    final int? page =
        place.page ??
        ref
            .watch(pageDuVersetProvider((sourate: sourate, verset: verset)))
            .value;
    return page == null ? null : (page: page, total: pagesMushafMedine);
  }
  return null;
}

/// L'endroit d'une place gardee, en mots : la lecon et ses lignes, la sourate et
/// ses versets, le moment ; `null` quand on ne le sait pas. Le livre se lit pour
/// le dire : il est alors pret a s'ouvrir.
String? endroitEnMots(WidgetRef ref, PlaceLecture place) {
  if ((place.sourate, place.verset) case (
    final int sourate,
    final int verset,
  )) {
    return _versets(nomDeLaSourate(ref, sourate), verset, verset);
  }
  final LivreClasse? livre = LivreClasse.deRessource(place.ressource);
  final PlaceLivre? p = PlaceLivre.depuis(place.endroit);
  if (livre == null || p == null) return null;
  final LieuLivre l = p.lieu;
  if (livre == LivreClasse.coran) {
    // La page qui ouvre le livre n'est dans aucune sourate.
    if (l.chapitre == 0) return null;
    return _versets(nomDeLaSourate(ref, l.chapitre), l.debut, l.fin);
  }
  // Une table d'avant ne range plus les memes lecons : la partie, sans plus.
  final int? page = p.numero(livre)?.page;
  final LivreLu? lu = page == null
      ? null
      : ref.watch(livreLuProvider(p.pages.split('@').first)).value;
  if (lu == null || page == null) return nomDuVolet(p.partie);
  final String version = const ReglageLivre().version(livre);
  return lieuDeLaPage(
    ref,
    p.partie,
    lu,
    version,
    // Un livre dessine se lit a la page : son moment d'avant avait un autre
    // rang, si le plan a change depuis.
    livre.dessine
        ? lu.page(version, page)
        : PageLue(ordres: const <OrdreDessin>[], lieu: l),
  );
}
