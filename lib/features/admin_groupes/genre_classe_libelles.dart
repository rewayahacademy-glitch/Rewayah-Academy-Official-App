/// Les libelles du genre d'une classe et de la proposition d'enseignant,
/// communs a la creation d'une classe (CLASSE-FORM-1, `groupes_page.dart`) et
/// a la creation depuis des demandes semblables (OFFRES-ADM-1,
/// `admin_regroupements`).
///
/// Sortis tels quels de `groupes_page.dart` : une seule source pour les
/// cartes de genre, les raisons d'indisponibilite et la mention « Premier
/// choix », jamais deux copies qui finiraient par diverger.
library;

import '../../core/admin/enseignants_classe.dart';
import '../../core/admin/service_groupes.dart' show TypePublicGroupe;
import '../../core/capacites/port_enseignants_classe.dart' show GenreClasse;
import '../../core/i18n/strings.g.dart';

/// Le genre de la classe dit selon le public (accord par contexte).
String libelleGenreClasse(GenreClasse genre, TypePublicGroupe type) {
  final f = t.admin.groupes.formulaire;
  final bool enfants = type == TypePublicGroupe.enfant;
  return switch (genre) {
    GenreClasse.hommes => enfants ? f.genreGarcons : f.genreHommes,
    GenreClasse.femmes => enfants ? f.genreFilles : f.genreFemmes,
    GenreClasse.indetermine => f.genreIndetermine,
    GenreClasse.mixte => f.genreMixte,
  };
}

/// Pour qui est la classe, dit sous son nom chez l'enseignant et chez la
/// famille (P6-AGE-GENRE-CLASSE) : « Filles », « Hommes », « Enfants · Mixte »,
/// « Adultes ». Le serveur ne porte aucune tranche d'age sur une classe : elle
/// n'est jamais dite. `null` quand le serveur ne dit rien de la classe : rien ne
/// s'affiche.
///
/// Un genre propre (garcons, filles, hommes, femmes) dit deja le public ; une
/// classe mixte ou sans genre determine dit son public quand il est connu.
/// [type] vient de `type_public` (`enfant`, `adulte`), [genre] de `genre` ou de
/// `groupe_genre` ; le resultat est a isoler en arabe (`isolerSens`).
String? libellePublicClasse(TypePublicGroupe? type, GenreClasse? genre) {
  final String? public = switch (type) {
    TypePublicGroupe.enfant => t.admin.groupes.typeEnfant,
    TypePublicGroupe.adulte => t.admin.groupes.typeAdulte,
    null => null,
  };
  switch (genre) {
    case GenreClasse.hommes || GenreClasse.femmes:
      return type == null ? public : libelleGenreClasse(genre!, type);
    case GenreClasse.mixte:
      final String mixte = t.admin.groupes.formulaire.genreMixte;
      return public == null ? mixte : '$public · $mixte';
    case GenreClasse.indetermine || null:
      return public;
  }
}

/// La meme chose depuis les valeurs SQL brutes d'une seance
/// (`groupe_type_public`, `groupe_genre`).
String? libellePublicClasseSql(String? type, String? genre) =>
    libellePublicClasse(
      type == null ? null : TypePublicGroupe.depuisSql(type),
      GenreClasse.depuisSql(genre),
    );

/// Quand choisir ce genre, et ce qu'il change (K-58).
///
/// La consequence annoncee est celle qui se produit : quand la source ne dit
/// le genre d'aucun enseignant ([genreConnu] faux, repli sur les comptes),
/// la liste n'ecarte personne, et la phrase le dit au lieu de promettre un
/// filtre qui n'a pas lieu (D1 : ne rien pretendre).
String detailGenreClasse(
  GenreClasse genre,
  TypePublicGroupe type, {
  required bool genreConnu,
}) {
  final f = t.admin.groupes.formulaire;
  final bool enfants = type == TypePublicGroupe.enfant;
  return switch ((genre, genreConnu)) {
    (GenreClasse.hommes, true) =>
      enfants ? f.genreGarconsDetail : f.genreHommesDetail,
    (GenreClasse.hommes, false) =>
      enfants ? f.genreGarconsDetailSansSource : f.genreHommesDetailSansSource,
    (GenreClasse.femmes, true) =>
      enfants ? f.genreFillesDetail : f.genreFemmesDetail,
    (GenreClasse.femmes, false) =>
      enfants ? f.genreFillesDetailSansSource : f.genreFemmesDetailSansSource,
    (GenreClasse.indetermine, _) => f.genreIndetermineDetail,
    // D1 (29/10/2026) : la mixite est un reglage explicite, pour quand les
    // enseignants d'un genre manquent ; tous les enseignants sont proposes.
    (GenreClasse.mixte, _) =>
      enfants ? f.genreMixteDetailEnfants : f.genreMixteDetailAdultes,
  };
}

/// Pourquoi un enseignant ne peut pas prendre une classe de ce genre (D4).
String raisonGenreClasse(GenreClasse genre, TypePublicGroupe type) {
  final f = t.admin.groupes.formulaire;
  final bool enfants = type == TypePublicGroupe.enfant;
  return switch (genre) {
    GenreClasse.hommes => enfants ? f.raisonGarcons : f.raisonHommes,
    GenreClasse.femmes => enfants ? f.raisonFilles : f.raisonFemmes,
    // Un genre non determine accepte tout le monde (D2) : aucune raison
    // d'indisponibilite n'existe, et aucune phrase hors sujet ne s'affiche.
    GenreClasse.indetermine || GenreClasse.mixte => throw StateError(
      'Aucun enseignant n est incompatible avec une classe sans genre ou '
      'mixte (D2, D1).',
    ),
  };
}

/// Le message qui dit pourquoi l'enseignant choisi ne peut pas prendre la
/// classe, et quoi faire : une phrase complete par cause, avec son nom (pas
/// d'accord a deviner, K-41).
String manqueEnseignantClasse(
  EnseignantClasse choisi,
  GenreClasse genre,
  TypePublicGroupe type,
) {
  final f = t.admin.groupes.formulaire;
  final String nom = choisi.enseignant.libelle;
  final bool enfants = type == TypePublicGroupe.enfant;
  // D3 revue (CAND-Q15, 21/10) : un genre non renseigne ferme toute classe,
  // quel que soit son public.
  if (choisi.genreInconnu) return f.manqueEnseignantGenreInconnu(nom: nom);
  if (choisi.genreCompatible == false) {
    return switch (genre) {
      GenreClasse.hommes =>
        enfants
            ? f.manqueEnseignantGarcons(nom: nom)
            : f.manqueEnseignantHommes(nom: nom),
      GenreClasse.femmes =>
        enfants
            ? f.manqueEnseignantFilles(nom: nom)
            : f.manqueEnseignantFemmes(nom: nom),
      GenreClasse.indetermine || GenreClasse.mixte => throw StateError(
        'Aucun enseignant n est incompatible avec une classe sans genre ou '
        'mixte (D2, D1).',
      ),
    };
  }
  return f.manqueEnseignantPris(nom: nom);
}

/// « 2 classes en cours », « aucune classe en cours ».
String chargeEnseignant(int classes) => classes == 0
    ? t.admin.groupes.formulaire.aucuneClasse
    : t.admin.groupes.formulaire.classesEnCours(n: classes);

/// La raison pour laquelle cet enseignant ne se choisit pas, ou nul.
String? raisonEnseignant(
  EnseignantClasse l,
  GenreClasse? genre,
  TypePublicGroupe type,
) {
  if (l.genreInconnu) return t.admin.groupes.formulaire.raisonGenreInconnu;
  if (l.genreCompatible == false && genre != null) {
    return raisonGenreClasse(genre, type);
  }
  if (l.pris) return t.admin.groupes.formulaire.raisonPris;
  return null;
}

/// La mention sous le nom : « le plus adapte » et sa raison (D5), ou
/// « pas libre a ce creneau » pour un enseignant qui reste choisissable.
String? mentionEnseignant(EnseignantClasse l, {required bool avecCreneau}) {
  final f = t.admin.groupes.formulaire;
  final String charge = chargeEnseignant(l.enseignant.classesActives);
  if (l.plusAdapte) {
    return avecCreneau
        ? f.plusAdapteCreneau(charge: charge)
        : f.plusAdapteSansCreneau(
            libres: f.creneauxLibres(
              n: l.enseignant.creneauxLibres?.length ?? 0,
            ),
            charge: charge,
          );
  }
  if (avecCreneau && l.choisissable && l.libre == false) return f.pasLibre;
  return null;
}
