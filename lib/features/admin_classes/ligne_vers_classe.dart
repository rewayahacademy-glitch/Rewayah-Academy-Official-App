// GESTION-CLASSES, CL-E2 : une ligne de `lister_classes` rendue sous la forme
// que la fiche actuelle et ses feuilles connaissent (`ClasseListee`). Un pont
// jusqu'au dossier d'une classe (CL-E3) : il ne calcule rien de nouveau, il
// recopie ce que le serveur a dit. Les gestes de fusion et de transfert
// suivent la regle de `classes_admin_page` (classe ouverte avec des eleves) et
// de la capacite que le serveur exige ; le serveur reste la barriere.

import '../../core/admin/port_classes_admin.dart' show ClasseListee;
import '../../core/admin/service_groupes.dart'
    show GroupeAdmin, TypePublicGroupe;
import '../../core/capacites/port_enseignants_classe.dart' show GenreClasse;
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/planning/service_planning.dart' show Creneau;

/// La classe d'une ligne, pour la fiche et les feuilles d'action.
ClasseListee classeListeDeLigne(LigneClasse c, CapacitesDirection capacites) {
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
        minute: premier?.minute ?? 0,
        fuseau: c.fuseau,
      ),
      nombreMembres: c.effectif,
      actif: ouverte,
    ),
    // Le serveur numerote toujours (1, 2...) : « n° 1 » sur une classe seule
    // serait du bruit (meme regle que la liste).
    numeroDansFamille: (c.numero ?? 0) > 1 ? c.numero : null,
    genre: switch (c.genre) {
      'hommes' => GenreClasse.hommes,
      'femmes' => GenreClasse.femmes,
      'mixte' => GenreClasse.mixte,
      _ => GenreClasse.indetermine,
    },
    sansEnseignant: e == null,
    // CL-SANS-PROF : `changer_enseignant_classe` exige `classes.gerer`.
    peutAffecterEnseignant:
        ouverte && e == null && capacites.a(CapaciteDirection.classesGerer),
    // Une action n'existe que si une capacite l'ouvre (le serveur la garde
    // aussi) : `fusionner_classes` exige `classes.gerer`, `transferer_eleve`
    // exige `classes.transferer`.
    peutFusionner:
        ouverte &&
        c.effectif > 0 &&
        capacites.a(CapaciteDirection.classesGerer),
    peutTransferer:
        ouverte &&
        c.effectif > 0 &&
        capacites.a(CapaciteDirection.classesTransferer),
  );
}
