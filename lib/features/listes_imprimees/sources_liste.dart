// Les trois listes de la direction qui s'impriment : ce que chaque ligne montre,
// avec les mots de l'ecran d'ou elle vient, et comment lire la suite.
library;

import '../../core/candidature/modeles_candidatures_direction.dart';
import '../../core/capacites/port_paiements_saisis.dart';
import '../../core/documents/liste_imprimee.dart';
import '../../core/enseignants/modeles_enseignants.dart';
import '../../core/enseignants/port_enseignants.dart';
import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/modeles_equipe_direction.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/i18n/strings.g.dart';
import '../admin_candidatures/libelles_candidatures.dart'
    show etatAffiche, libellePays, libelleSalle;
import '../admin_classes/libelles_classes.dart';
import '../admin_eleves/libelles_eleves.dart';
import '../admin_enseignants/enseignants_page.dart' as enseignants;
import '../admin_equipe_direction/libelles_equipe_direction.dart';

String _genre(String? genre, {bool enfant = false}) {
  final g = t.listesImprimees.genre;
  return switch (genre) {
    'female' => enfant ? g.fille : g.femme,
    'male' => enfant ? g.garcon : g.homme,
    _ => '',
  };
}

String _date(DateTime? d) => d == null ? '' : dateInsecable(d.toLocal());

/// Les moyens de joindre, les memes pour les trois listes.
List<DonneeListe> _joindre({bool telephone = true}) => <DonneeListe>[
  DonneeListe(
    cle: DonneeListe.courriel,
    titre: t.listesImprimees.col.courriel,
    poids: 3,
    latine: true,
  ),
  if (telephone)
    DonneeListe(
      cle: DonneeListe.telephone,
      titre: t.listesImprimees.col.telephone,
      latine: true,
    ),
];

/// La liste des eleves, telle que l'ecran la montre. [page] lit cent eleves de
/// plus a partir d'un curseur.
SourceListe sourceEleves({
  required List<LigneEleve> lues,
  required int total,
  required Iterable<LigneEleve> cochees,
  required Future<PageCurseur<LigneEleve>> Function(String? curseur) page,
  String? precision,
}) {
  final c = t.listesImprimees.col;
  LigneListe ligne(LigneEleve e) => LigneListe(
    id: e.id,
    nom: nomComplet(e.prenom, e.nom),
    photoDe: e.photo ? e.id : null,
    valeurs: <String, String>{
      'matricule': e.matricule,
      'genre': _genre(e.genre, enfant: e.mineur),
      'age':
          ageApproche(e.anneeNaissance) ??
          (e.mineur ? t.ge.eleves.enfant : t.ge.eleves.adulte),
      'classe': e.classe?.libelle ?? '',
      'enseignant': e.classe?.enseignant ?? '',
      'situation': libelleSituation(situationDe(e)),
      'langue': nomLangueConnu(e.langue) ?? '',
      'pays': e.fuseauAConfirmer ? '' : paysEnLettres(e.fuseau) ?? '',
      'famille': e.famille?.nom ?? '',
      'inscrit_le': _date(e.entreLe),
    },
  );
  return SourceListe(
    type: TypeListe.eleves,
    titre: t.ge.eleves.titre,
    precision: precision,
    donnees: <DonneeListe>[
      DonneeListe(
        cle: 'matricule',
        titre: c.matricule,
        dOffice: true,
        latine: true,
      ),
      DonneeListe(cle: 'classe', titre: c.classe, dOffice: true),
      DonneeListe(cle: 'situation', titre: c.situation, dOffice: true),
      DonneeListe(cle: 'genre', titre: c.genre, poids: 1.2),
      DonneeListe(cle: 'age', titre: c.age, poids: 1.2),
      DonneeListe(cle: 'enseignant', titre: c.enseignant),
      DonneeListe(cle: 'langue', titre: c.langue, poids: 1.5),
      DonneeListe(cle: 'pays', titre: c.pays, poids: 1.5),
      DonneeListe(cle: 'famille', titre: c.famille),
      DonneeListe(cle: 'inscrit_le', titre: c.inscritLe, poids: 1.6),
      ..._joindre(),
    ],
    apercu: lues.map(ligne).toList(growable: false),
    total: total,
    choisis: cochees.map(ligne).toList(growable: false),
    lire: (int nombre) async {
      final List<LigneEleve> toutes = <LigneEleve>[];
      String? curseur;
      do {
        final PageCurseur<LigneEleve> p = await page(curseur);
        toutes.addAll(p.lignes);
        curseur = p.lignes.isEmpty ? null : p.suivant;
      } while (curseur != null && toutes.length < nombre);
      return toutes.take(nombre).map(ligne).toList(growable: false);
    },
  );
}

/// La liste des enseignants, aux filtres et au tri de l'ecran. Leur photo vit
/// sur leur compte, que cette liste ne nomme pas : pas de photo ici.
SourceListe sourceEnseignants({
  required PageEnseignants lue,
  required FiltreEnseignants filtre,
  required TriEnseignants tri,
  required PortEnseignants port,
  Iterable<LigneEnseignant> cochees = const <LigneEnseignant>[],
  String? precision,
}) {
  final c = t.listesImprimees.col;
  LigneListe ligne(LigneEnseignant l) => LigneListe(
    id: l.id,
    nom: l.dossier.nomLatin ?? l.dossier.nomComplet,
    valeurs: <String, String>{
      'reference': l.dossier.reference,
      'situation': enseignants.libellePhase(l.phase),
      'genre': _genre(l.dossier.genre),
      'pays': libellePays(l.dossier.paysResidence) ?? '',
      'classes': '${l.classes.nombre}',
      'heures': '${l.classes.heuresSemaine}',
      'recu_le': _date(l.dossier.recueLe),
    },
  );
  return SourceListe(
    type: TypeListe.enseignants,
    titre: t.admin.listeEnseignants.titre,
    precision: precision,
    avecPhoto: false,
    donnees: <DonneeListe>[
      DonneeListe(
        cle: 'reference',
        titre: c.reference,
        dOffice: true,
        latine: true,
      ),
      DonneeListe(cle: 'situation', titre: c.situation, dOffice: true),
      DonneeListe(cle: 'pays', titre: c.pays, dOffice: true),
      DonneeListe(cle: 'genre', titre: c.genre, poids: 1.2),
      DonneeListe(cle: 'classes', titre: c.classes, poids: 1),
      DonneeListe(cle: 'heures', titre: c.heures, poids: 1.2),
      DonneeListe(cle: 'recu_le', titre: c.recuLe, poids: 1.6),
      ..._joindre(),
    ],
    apercu: lue.lignes.map(ligne).toList(growable: false),
    total: lue.total,
    choisis: cochees.map(ligne).toList(growable: false),
    lire: (int nombre) async {
      final List<LigneEnseignant> toutes = <LigneEnseignant>[];
      for (int i = 1; toutes.length < nombre; i++) {
        final PageEnseignants p = await port.lister(
          filtre: filtre,
          tri: tri,
          page: i,
        );
        toutes.addAll(p.lignes);
        if (p.lignes.isEmpty || toutes.length >= p.total) break;
      }
      return toutes.take(nombre).map(ligne).toList(growable: false);
    },
  );
}

/// L'equipe de la direction, lue en entier par l'ecran.
/// [cochees] : les
/// identifiants des personnes cochees.
SourceListe sourceEquipe(
  List<LigneCollaborateur> equipe, {
  Set<String> cochees = const <String>{},
}) {
  final c = t.listesImprimees.col;
  final List<LigneListe> lignes = <LigneListe>[
    for (final LigneCollaborateur p in equipe)
      LigneListe(
        id: p.id,
        nom: nomAffiche(p),
        photoDe: p.id,
        valeurs: <String, String>{
          'fonction': libelleRoleCollaborateur(p.role),
          'missions': p.missionsNoms.join(', '),
          'genre': _genre(p.genre),
          'depuis': _date(p.depuisLe),
        },
      ),
  ];
  return SourceListe(
    type: TypeListe.equipe,
    titre: t.ge.equipe.collaborateurs.titre,
    donnees: <DonneeListe>[
      DonneeListe(cle: 'fonction', titre: c.fonction, dOffice: true),
      DonneeListe(cle: 'missions', titre: c.missions, poids: 3, dOffice: true),
      DonneeListe(cle: 'depuis', titre: c.depuis, dOffice: true),
      DonneeListe(cle: 'genre', titre: c.genre, poids: 1.2),
      ..._joindre(telephone: false),
    ],
    apercu: lignes,
    total: lignes.length,
    choisis: <LigneListe>[
      for (final LigneListe l in lignes)
        if (cochees.contains(l.id)) l,
    ],
    lire: (int nombre) async => lignes.take(nombre).toList(growable: false),
  );
}

/// Les familles. [page] lit cent familles de plus a partir d'un curseur.
SourceListe sourceFamilles({
  required List<LigneFamille> lues,
  required int total,
  required Iterable<LigneFamille> cochees,
  required Future<PageCurseur<LigneFamille>> Function(String? curseur) page,
  String? precision,
}) {
  final c = t.ge.familles.col;
  LigneListe ligne(LigneFamille f) => LigneListe(
    id: f.id,
    nom: f.nom,
    photoDe: f.titulaireId,
    valeurs: <String, String>{
      'titulaire': nomComplet(f.titulairePrenom, f.titulaireNom),
      'eleves': '${f.eleves}',
      'situation': libelleEtatFamille(f.etat),
      'responsable': f.responsable ?? '',
    },
  );
  return SourceListe(
    type: TypeListe.familles,
    titre: t.ge.familles.titre,
    precision: precision,
    donnees: <DonneeListe>[
      DonneeListe(
        cle: 'titulaire',
        titre: c.titulaire,
        poids: 3,
        dOffice: true,
      ),
      DonneeListe(cle: 'eleves', titre: c.eleves, poids: 1, dOffice: true),
      DonneeListe(cle: 'situation', titre: c.etat, dOffice: true),
      DonneeListe(cle: 'responsable', titre: c.responsable),
      ..._joindre(),
    ],
    apercu: lues.map(ligne).toList(growable: false),
    total: total,
    choisis: cochees.map(ligne).toList(growable: false),
    lire: (int nombre) async {
      final List<LigneFamille> toutes = <LigneFamille>[];
      String? curseur;
      do {
        final PageCurseur<LigneFamille> p = await page(curseur);
        toutes.addAll(p.lignes);
        curseur = p.lignes.isEmpty ? null : p.suivant;
      } while (curseur != null && toutes.length < nombre);
      return toutes.take(nombre).map(ligne).toList(growable: false);
    },
  );
}

/// Les classes. [page] lit la page qui suit un curseur ; [horaire] dit les jours
/// et l'heure comme l'ecran.
SourceListe sourceClasses({
  required List<LigneClasse> lues,
  required int total,
  required Iterable<LigneClasse> cochees,
  required Future<PageListeClasses> Function(String? curseur) page,
  required String Function(LigneClasse) horaire,
  String? precision,
}) {
  final c = t.ge.classes.col;
  LigneListe ligne(LigneClasse k) => LigneListe(
    id: k.id,
    nom: nomDeClasse(k),
    valeurs: <String, String>{
      'horaire': k.fermee ? '' : horaire(k).replaceAll('\n', ', '),
      'enseignant': k.fermee
          ? ''
          : nomEnseignantClasse(k) ?? t.ge.classes.sansEnseignant,
      'eleves': k.fermee ? '' : '${k.effectif} / ${k.capacite}',
      'public': libellePublicClasse(k),
      'langue': k.langue?.nom ?? '',
      'signaux': signauxDeClasse(k).map((SignalDit s) => s.libelle).join(', '),
    },
  );
  return SourceListe(
    type: TypeListe.classes,
    titre: t.admin.groupes.titre,
    precision: precision,
    avecPhoto: false,
    donnees: <DonneeListe>[
      DonneeListe(cle: 'horaire', titre: c.horaire, poids: 3, dOffice: true),
      DonneeListe(cle: 'enseignant', titre: c.enseignant, dOffice: true),
      DonneeListe(cle: 'eleves', titre: c.eleves, poids: 1, dOffice: true),
      DonneeListe(cle: 'public', titre: c.public, poids: 1.2),
      DonneeListe(cle: 'langue', titre: c.langue, poids: 1.4),
      DonneeListe(cle: 'signaux', titre: c.signaux, poids: 3),
    ],
    apercu: lues.map(ligne).toList(growable: false),
    total: total,
    choisis: cochees.map(ligne).toList(growable: false),
    lire: (int nombre) async {
      final List<LigneClasse> toutes = <LigneClasse>[];
      String? curseur;
      do {
        final PageListeClasses p = await page(curseur);
        toutes.addAll(p.lignes);
        curseur = p.lignes.isEmpty ? null : p.suivant;
      } while (curseur != null && toutes.length < nombre);
      return toutes.take(nombre).map(ligne).toList(growable: false);
    },
  );
}

/// Les candidatures, aux filtres et au tri de l'ecran. Le serveur les tient avec
/// les enseignants : une candidature est le dossier d'un enseignant.
SourceListe sourceCandidatures({
  required PageCandidatures lue,
  required Iterable<LigneCandidature> cochees,
  required Future<PageCandidatures> Function(int page) page,
}) {
  final c = t.listesImprimees.col;
  final colonnes = t.admin.candidatures.colonnes;
  LigneListe ligne(LigneCandidature l) => LigneListe(
    id: l.id,
    nom: l.nomLatin ?? l.nomComplet,
    valeurs: <String, String>{
      'reference': l.reference,
      'situation': etatAffiche(l)?.libelle ?? '',
      'salle': libelleSalle(l.etape) ?? '',
      'pays': libellePays(l.paysResidence) ?? '',
      'genre': _genre(l.genre),
      'recu_le': _date(l.recueLe),
    },
  );
  return SourceListe(
    type: TypeListe.enseignants,
    titre: t.admin.candidatures.titre,
    avecPhoto: false,
    donnees: <DonneeListe>[
      DonneeListe(
        cle: 'reference',
        titre: c.reference,
        dOffice: true,
        latine: true,
      ),
      DonneeListe(cle: 'situation', titre: colonnes.etat, dOffice: true),
      DonneeListe(cle: 'pays', titre: c.pays, dOffice: true),
      DonneeListe(cle: 'salle', titre: colonnes.salle),
      DonneeListe(cle: 'genre', titre: c.genre, poids: 1.2),
      DonneeListe(cle: 'recu_le', titre: c.recuLe, poids: 1.6),
      ..._joindre(),
    ],
    apercu: lue.lignes.map(ligne).toList(growable: false),
    total: lue.total,
    choisis: cochees.map(ligne).toList(growable: false),
    lire: (int nombre) async {
      final List<LigneCandidature> toutes = <LigneCandidature>[];
      for (int i = 1; toutes.length < nombre; i++) {
        final PageCandidatures p = await page(i);
        toutes.addAll(p.lignes);
        if (p.lignes.isEmpty || toutes.length >= p.total) break;
      }
      return toutes.take(nombre).map(ligne).toList(growable: false);
    },
  );
}

/// Les paiements des eleves, tels que l'onglet « Paiements » les montre. [reste]
/// dit ce qui reste a payer.
SourceListe sourcePaiements({
  required List<ElevePourPaiement> eleves,
  required Set<String> cochees,
  required String Function(ElevePourPaiement) reste,
}) {
  final List<LigneListe> lignes = <LigneListe>[
    for (final ElevePourPaiement e in eleves)
      LigneListe(
        id: e.profilId,
        nom: nomComplet(e.prenom, e.nom ?? ''),
        valeurs: <String, String>{
          'matricule': e.matricule ?? '',
          'reste': reste(e),
        },
      ),
  ];
  return SourceListe(
    type: TypeListe.paiements,
    titre: t.comptable.paiementsFamilles.titre,
    avecPhoto: false,
    donnees: <DonneeListe>[
      DonneeListe(
        cle: 'matricule',
        titre: t.listesImprimees.col.matricule,
        dOffice: true,
        latine: true,
      ),
      DonneeListe(
        cle: 'reste',
        titre: t.admin.finance.pai.resteAPayer,
        dOffice: true,
      ),
    ],
    apercu: lignes,
    total: lignes.length,
    choisis: <LigneListe>[
      for (final LigneListe l in lignes)
        if (cochees.contains(l.id)) l,
    ],
    lire: (int nombre) async => lignes.take(nombre).toList(growable: false),
  );
}
