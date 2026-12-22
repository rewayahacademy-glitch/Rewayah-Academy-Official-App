// Elision francaise de « de » et « que ».
//
// Les noms de Classe transcrits de l'arabe commencent presque tous par « Al- »
// ou « An- » (`enseignant_demo.dart`) : « de Al-Badr » se lit mal, la grammaire
// francaise demande « d'Al-Badr ». De meme devant un prenom : « Accès d'Aïcha
// », « Ce qu'Aya doit atteindre ». Ces fonctions ne connaissent aucun nom par
// coeur : elles regardent seulement les premieres lettres, pour rester
// correctes devant n'importe quel nom, present ou futur.
//
// Un libelle qui met « de » devant un nom porte un parametre `{deNom}`
// (`{dePrenom}`, `{deClasse}`...) que l'appelant remplit avec [deDevant] ; de
// meme `{queNom}` avec [queDevant].
//
// Une seule regle : voyelle, accentuee ou non, et « y » prononce « i ». Jamais
// devant h : les prenoms transcrits de l'arabe ont un h aspire (« de Hamza », «
// de Hana »), comme le faisaient deja les dossiers (textes_dossier.dart).
//
// Hors du francais, le nom est rendu seul : la langue porte sa propre
// construction dans sa phrase (chaque texte est traduit, un test le verifie).

import 'strings.g.dart';

/// Les voyelles qui appellent l'elision (h exclu, voir l'en-tete).
const String _voyelles = 'aeiouàâäéèêëïîôöùûü';

/// Compose « de {nom} » ou « d'{nom} » selon que [nom] commence par un son de
/// voyelle (a, e, i, o, u, leurs formes accentuees ; « y » devant une
/// consonne). Jamais devant h.
///
/// « y » suivi d'une voyelle est une consonne : « de Youssef », « de Yasmine »,
/// « de Yahya ». Suivi d'une consonne, il se prononce « i » et elide : «
/// d'Yvette ».
///
/// Hors du francais, [nom] seul (la traduction place le nom ou sa grammaire le
/// demande).
String deDevant(String nom) => _elide('de', 'd', nom);

/// Compose « que {nom} » ou « qu'{nom} » (LIB-OBJ-1 : « Ce qu'Aya doit
/// atteindre »), selon la meme regle que [deDevant].
String queDevant(String nom) => _elide('que', 'qu', nom);

/// Vrai quand [nom] commence par un son de voyelle, au sens de [deDevant].
bool commenceParVoyelle(String nom) {
  if (nom.isEmpty) {
    return false;
  }
  final String minuscule = nom.toLowerCase();
  final String premiere = minuscule[0];
  return premiere == 'y'
      ? minuscule.length > 1 && !_voyelles.contains(minuscule[1])
      : _voyelles.contains(premiere);
}

String _elide(String mot, String elide, String nom) {
  if (LocaleSettings.currentLocale != AppLocale.fr) return nom;
  return commenceParVoyelle(nom) ? "$elide'$nom" : '$mot $nom';
}
