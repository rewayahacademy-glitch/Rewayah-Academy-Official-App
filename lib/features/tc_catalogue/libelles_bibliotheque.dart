import '../../core/apprendre/document_planche.dart' show TypeDocumentPlanche;
import '../../core/apprendre/documents_apprendre.dart' show typeDocumentDe;
import '../../core/i18n/strings.g.dart';
import '../../core/tc_bibliotheque/library_resource.dart';
import '../../core/tc_bibliotheque/vue_catalogue.dart';
import '../../core/tc_telechargement/port_etat_offline.dart';

/// Le titre d'une section du catalogue.
String libelleSection(IdSectionCatalogue id) => switch (id) {
  IdSectionCatalogue.continuer => t.tc.bibliotheque.sections.continuer,
  IdSectionCatalogue.pourCeGroupe => t.tc.bibliotheque.sections.pourCeGroupe,
  IdSectionCatalogue.recents => t.tc.bibliotheque.sections.recents,
  IdSectionCatalogue.tousLesSupports =>
    t.tc.bibliotheque.sections.tousLesSupports,
  IdSectionCatalogue.resultats => t.tc.bibliotheque.sections.resultats,
};

/// Le libelle d'un etat hors ligne.
String libelleOffline(EtatOffline etat) => switch (etat) {
  EtatOffline.aTelecharger => t.tc.bibliotheque.offline.aTelecharger,
  EtatOffline.enCours => t.tc.bibliotheque.offline.enCours,
  EtatOffline.enCache => t.tc.bibliotheque.offline.enCache,
  EtatOffline.telecharge => t.tc.bibliotheque.offline.telecharge,
  EtatOffline.indisponible => t.tc.bibliotheque.offline.indisponible,
};

/// Le libelle d'un type de ressource.
String libelleTypeRessource(TypeRessource type) => switch (type) {
  TypeRessource.quran => t.tc.bibliotheque.type.quran,
  TypeRessource.texteStructure => t.tc.bibliotheque.type.texteStructure,
  TypeRessource.pdf => t.tc.bibliotheque.type.pdf,
  TypeRessource.image => t.tc.bibliotheque.type.image,
  TypeRessource.lecon => t.tc.bibliotheque.type.lecon,
  TypeRessource.audio => t.tc.bibliotheque.type.audio,
  TypeRessource.video => t.tc.bibliotheque.type.video,
  TypeRessource.lienExterne => t.tc.bibliotheque.type.lienExterne,
};

/// Ce qui se dit sous le titre d'un document, seulement quand cela aide a
/// choisir : un audio, une video, un lien qui sort de l'application, et la
/// categorie quand elle ne repete pas le type (« Coran · coran »). « Leçon »,
/// « Texte » ou « PDF » ne disent rien a personne (pilote, 24/12/2026).
String? enPlusDe(LibraryResource r) {
  final String type = libelleTypeRessource(r.resourceType);
  final String categorie = r.category.trim();
  final String mots = <String>[
    if (typeDocumentDe(r.resourceType) != TypeDocumentPlanche.document) type,
    if (categorie.isNotEmpty && categorie.toLowerCase() != type.toLowerCase())
      categorie,
  ].join(' · ');
  return mots.isEmpty ? null : mots;
}
