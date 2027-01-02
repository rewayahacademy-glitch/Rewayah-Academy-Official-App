/// Les textes du programme publie, dans la langue de l'application.
///
/// La base ne porte que le francais (`programme_niveaux`). L'anglais et l'arabe
/// vivent dans `programmeBases`, a cote du francais qui a servi de source. Un
/// texte de la base se rend dans la langue lue s'il est encore ce francais-la ;
/// modifie par la direction, il s'affiche dans son nouveau francais.
///
/// Une seule exception, le nom d'une etape dont le serveur donne le code
/// ([nomEtape]) : renommee en francais, elle garde en anglais et en arabe le nom
/// ecrit pour ce code, tant que `programmeBases` n'est pas reecrit.
library;

import '../i18n/strings.g.dart';

/// Tous les textes du programme portes par [p], toujours dans le meme ordre.
List<String> _textes(Traductions$programmeBases$fr p) {
  return <String>[
    p.niveau,
    p.bases1.nom,
    p.bases1.description,
    ...p.bases1.objectifs,
    p.bases1.matierePrincipale,
    p.bases2.nom,
    p.bases2.description,
    ...p.bases2.objectifs,
    p.bases2.matierePrincipale,
    p.bases3.nom,
    p.bases3.description,
    ...p.bases3.objectifs,
    p.bases3.matierePrincipale,
    p.bases3.matiereSecondaireEnfant,
    p.bases3.matiereSecondaire,
    p.bases4.nom,
    p.bases4.description,
    ...p.bases4.objectifs,
    p.bases4.matierePrincipale,
    p.bases4.matiereSecondaireEnfant,
    p.bases4.matiereSecondaire,
  ];
}

/// Le texte sans ce que la mise en page y ajoute : l'espace insecable et
/// l'apostrophe courbe.
String _nu(String texte) =>
    texte.trim().replaceAll('\u00a0', ' ').replaceAll('\u2019', "'");

/// Le francais du programme : il reste dans l'application quelle que soit la
/// langue chargee (`famillesToujoursEnFrancais`,
/// `tool/i18n/alleger_traductions.dart`).
final List<String> _sources = <String>[
  for (final String s in _textes(Traductions$programmeBases$fr.internal(t)))
    _nu(s),
];

/// [francais], un texte du programme tel que la base le donne, dans la langue
/// de l'application ; [francais] lui-meme si la langue est le francais ou si
/// ce texte n'est pas celui qui a servi de source.
String texteProgramme(String francais) {
  if (LocaleSettings.currentLocale == AppLocale.fr) return francais;
  final int i = _sources.indexOf(_nu(francais));
  return i < 0 ? francais : _textes(t.programmeBases)[i];
}

/// Le nom d'une etape dans la langue de l'application. Son texte d'abord : il dit
/// de quelle etape il s'agit, meme si la direction en a change l'ordre. S'il
/// n'est pas reconnu, son [code] (`BASES-1` a `BASES-4`) ; sinon [francais], le
/// nom que le serveur donne.
String nomEtape(String? code, String francais) {
  if (LocaleSettings.currentLocale == AppLocale.fr) return francais;
  if (_sources.contains(_nu(francais))) return texteProgramme(francais);
  final p = t.programmeBases;
  return switch (code) {
    'BASES-1' => p.bases1.nom,
    'BASES-2' => p.bases2.nom,
    'BASES-3' => p.bases3.nom,
    'BASES-4' => p.bases4.nom,
    _ => francais,
  };
}
