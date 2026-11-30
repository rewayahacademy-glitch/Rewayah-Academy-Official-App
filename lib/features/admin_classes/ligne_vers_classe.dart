// GESTION-CLASSES, CL-E2 : une ligne de `lister_classes` rendue sous la forme
// que la fiche actuelle et ses feuilles connaissent (`ClasseListee`). Un pont
// jusqu'au dossier d'une classe (CL-E3) : il ne calcule rien de nouveau, il
// recopie ce que le serveur a dit. Les deux gestes de fusion et de transfert
// suivent la regle que `classes_admin_page` appliquait : classe ouverte avec
// des eleves ; le serveur reste la barriere.

import '../../core/admin/port_classes_admin.dart' show ClasseListee;
import '../../core/admin/service_groupes.dart'
    show GroupeAdmin, TypePublicGroupe;
import '../../core/capacites/port_enseignants_classe.dart' show GenreClasse;
import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/planning/service_planning.dart' show Creneau;

/// La classe d'une ligne, pour la fiche et les feuilles d'action.
ClasseListee classeListeDeLigne(LigneClasse c) {
  final CreneauLigneClasse? premier = c.creneaux.isEmpty
      ? null
      : c.creneaux.first;
  final bool ouverte = !c.fermee;
  final EnseignantLigneClasse? e = c.enseignant;
  return ClasseListee(
    groupe: GroupeAdmin(
      id: c.id,
      libelle: c.libelle,
      type: TypePublicGroupe.depuisSql(c.type),
      seuilMax: c.capacite,
      teacherId: e?.id ?? '',
      teacherIdentifiant: '',
      teacherPrenom: e?.prenom,
      teacherNom: e?.nom,
      creneau: Creneau(
        jour: premier?.jour ?? 0,
        heure: premier?.heure ?? 0,
        fuseau: c.fuseau,
      ),
      nombreMembres: c.effectif,
      actif: ouverte,
    ),
    numeroDansFamille: c.numero,
    genre: switch (c.genre) {
      'hommes' => GenreClasse.hommes,
      'femmes' => GenreClasse.femmes,
      'mixte' => GenreClasse.mixte,
      _ => GenreClasse.indetermine,
    },
    sansEnseignant: e == null,
    peutAffecterEnseignant: ouverte && e == null,
    peutFusionner: ouverte && c.effectif > 0,
    peutTransferer: ouverte && c.effectif > 0,
  );
}
