// Les sept listes de personnes de la direction, montees avec trente personnes
// inventees, pour prouver le meme comportement partout.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/admin/service_comptes.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/candidature/modeles_candidatures_direction.dart';
import 'package:rewayah_academy/core/candidature/port_candidatures_direction.dart';
import 'package:rewayah_academy/core/capacites/port_retraits_comptes.dart';
import 'package:rewayah_academy/core/documents/liste_imprimee.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/enseignants/modeles_enseignants.dart';
import 'package:rewayah_academy/core/enseignants/port_enseignants.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_equipe_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_arrivees.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_conseils.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_contact_famille.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_equipe_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_placement.dart';
import 'package:rewayah_academy/features/admin_candidatures/candidatures_page.dart';
import 'package:rewayah_academy/features/admin_candidatures/ligne_candidature.dart'
    show cleCandidature;
import 'package:rewayah_academy/features/admin_classes/classes_page.dart';
import 'package:rewayah_academy/features/admin_comptes/comptes_page.dart';
import 'package:rewayah_academy/features/admin_eleves/eleves_page.dart';
import 'package:rewayah_academy/features/admin_enseignants/enseignants_page.dart';
import 'package:rewayah_academy/features/admin_equipe_direction/equipe_direction_page.dart';
import 'package:rewayah_academy/features/admin_familles/familles_page.dart';
import 'package:rewayah_academy/features/admin_inscriptions/inscriptions_page.dart';

import '../../fixtures/candidature/faux_candidatures_direction.dart';
import '../../support/gestion_eleves/faux_arrivees.dart';
import '../../support/gestion_eleves/faux_capacites.dart';
import '../../support/gestion_eleves/faux_classes.dart';
import '../../support/gestion_eleves/faux_compteurs.dart';
import '../../support/gestion_eleves/faux_conseils.dart';
import '../../support/gestion_eleves/faux_eleves_familles.dart';
import '../../support/gestion_eleves/faux_equipe_direction.dart';
import '../../support/gestion_eleves/faux_placement.dart';
import '../../support/monter_recrutement.dart';

/// Le nombre de personnes de chaque liste : assez pour defiler a 900 de haut.
const int combien = 30;

const List<String> _prenoms = <String>[
  'Amine', 'Salma', 'Yasmine', 'Ismael', 'Maryam', 'Hamza', //
  'Lina', 'Zaynab', 'Idriss', 'Nadia',
];
const List<String> _noms = <String>['Exemple', 'Modele', 'Essai'];

/// Le prenom et le nom (inventes) de la personne [i] ; jamais deux pareils.
String prenomDe(int i) => _prenoms[i % 10];

/// Son nom.
String nomDe(int i) => i < combien ? _noms[i ~/ 10] : 'Exemple ${i ~/ 10}';

/// Les deux.
String personne(int i) => '${prenomDe(i)} ${nomDe(i)}';

/// Ce que les gestes ont envoye, pour les essais.
class Releve {
  /// Les suppressions.
  final List<List<String>> retraits = <List<String>>[];

  /// Les listes et fiches preparees.
  final List<({TypeListe type, List<String> ids, FormeListe forme})> papiers =
      <({TypeListe type, List<String> ids, FormeListe forme})>[];

  /// Les e-mails aux familles.
  final FauxContactFamille courriels = FauxContactFamille();

  /// Le nombre de lectures de la liste des enseignants.
  int lecturesEnseignants = 0;

  /// Les placements.
  final FauxPlacement placements = FauxPlacement();
}

class _Retraits implements PortRetraitsComptes {
  _Retraits(this.releve);
  final Releve releve;

  @override
  Future<List<ResultatRetrait>> retirer(
    List<String> ids, {
    String? motif,
    bool anonymiserMaintenant = false,
  }) async {
    releve.retraits.add(ids);
    return <ResultatRetrait>[
      for (final String id in ids)
        ResultatRetrait(
          id: id,
          retire: true,
          anonymiserLe: DateTime(2027, 2, 3),
        ),
    ];
  }

  @override
  Future<PageCurseur<RetraitCompte>> lister({
    EtatRetraits etat = EtatRetraits.enCours,
    String? curseur,
  }) => throw UnimplementedError();

  @override
  Future<List<ResultatRestauration>> restaurer(List<String> ids) =>
      throw UnimplementedError();

  @override
  Future<ResultatSuppressionEnfant> supprimerProfilEnfant(String eleveId) =>
      throw UnimplementedError();
}

class _Papiers implements PortListeImprimee {
  _Papiers(this.releve);
  final Releve releve;

  @override
  Future<Map<String, Map<String, String>>> preparer({
    required TypeListe type,
    required List<String> ids,
    required List<String> donnees,
    required FormeListe forme,
  }) async {
    releve.papiers.add((type: type, ids: ids, forme: forme));
    return const <String, Map<String, String>>{};
  }
}

class _Comptes implements ServiceComptes {
  _Comptes(this.lus);
  final List<CompteAdmin> lus;

  @override
  Future<List<CompteAdmin>> comptes() async => lus;
}

class _Enseignants implements PortEnseignants {
  _Enseignants(this.releve, this.lignes);
  final Releve releve;
  final List<LigneEnseignant> lignes;

  @override
  Future<PageEnseignants> lister({
    required FiltreEnseignants filtre,
    required TriEnseignants tri,
    required int page,
  }) async {
    releve.lecturesEnseignants++;
    return PageEnseignants(
      lignes: lignes.skip((page - 1) * 50).take(50).toList(),
      total: lignes.length,
      page: page,
      taillePage: 50,
      compteurs: CompteursEnseignants(
        parPhase: <PhaseEnseignant, int>{
          PhaseEnseignant.enPoste: lignes.length,
        },
      ),
    );
  }
}

/// Les eleves : un sur trois sans famille, un sur deux deja en classe.
List<LigneEleve> elevesACocher() => <LigneEleve>[
  for (int i = 0; i < combien; i++)
    LigneEleve(
      id: 'e$i',
      matricule: 'RA-27-${4000 + i}',
      prenom: prenomDe(i),
      nom: nomDe(i),
      genre: 'female',
      mineur: true,
      photo: false,
      phase: i.isOdd ? PhaseEleve.enClasse : PhaseEleve.accepteSansClasse,
      signaux: const <SignalEleve>[],
      classe: i.isOdd
          ? const ClasseCourte(id: 'c1', libelle: 'Lecture', numero: 1)
          : null,
      famille: i % 3 == 2
          ? null
          : MarqueFamille(id: 'f$i', nom: nomDe(i), membres: 1, couleur: 0),
      entreLe: DateTime(2026, 9, 1 + i % 28),
    ),
];

CompteAdmin _compte(int i, AppRole role) => CompteAdmin(
  profilId: 'p$i',
  identifiant: 'RA-27-${7000 + i}',
  prenom: prenomDe(i),
  nom: nomDe(i),
  role: role,
  etat: AccountStatus.active,
  inscritLe: DateTime(2026, 10),
  accesJusquAu: null,
  foyerId: null,
  piece: EtatPiece.aucune,
  contrats: 0,
  aEnseignant: false,
  enfantsDuFoyer: 0,
  detailsServis: true,
);

List<Override> _communes(Releve r, AppRole role, int nombre) => <Override>[
  portRetraitsComptesProvider.overrideWithValue(_Retraits(r)),
  portListeImprimeeProvider.overrideWithValue(_Papiers(r)),
  capacitesDirectionProvider.overrideWith(
    (Ref _) => FauxCapacites.toutes().lire(),
  ),
  portContactFamilleProvider.overrideWithValue(r.courriels),
  portPlacementProvider.overrideWithValue(r.placements),
  portConseilsProvider.overrideWithValue(
    FauxConseils(<Conseil>[conseilClasseDeTest()]),
  ),
  serviceComptesProvider.overrideWithValue(
    _Comptes(<CompteAdmin>[for (int i = 0; i < nombre; i++) _compte(i, role)]),
  ),
  portCompteursProvider.overrideWithValue(
    FauxCompteurs(const CompteursGestion()),
  ),
  portElevesProvider.overrideWithValue(FauxEleves(eleves: elevesACocher())),
  portEnseignantsProvider.overrideWithValue(
    _Enseignants(r, <LigneEnseignant>[
      for (int i = 0; i < nombre; i++)
        LigneEnseignant(
          dossier: ligneTest(id: 'c$i', nom: personne(i)),
          phase: PhaseEnseignant.enPoste,
          // Ce que le serveur rend pour un enseignant en poste : aucun geste
          // de lot, sauf pour les trois premiers.
          gestesGroupables: i < 3
              ? const <String>['mettre_en_pause']
              : const <String>[],
        ),
    ]),
  ),
];

/// Une liste a cocher.
class ListeACocher {
  /// Cree la description.
  const ListeACocher({
    required this.nom,
    required this.chemin,
    required this.ecran,
    required this.cleLigne,
    required this.plus,
    this.avant,
    this.role = AppRole.teacher,
    this.nombre = combien,
  });

  /// Le nombre de comptes et d'enseignants servis.
  final int nombre;

  /// Le role des comptes servis.
  final AppRole role;

  /// Son nom, dans les essais.
  final String nom;

  /// Son adresse.
  final String chemin;

  /// Sa page.
  final Widget Function(GoRouterState) ecran;

  /// La cle de la ligne de la personne [i].
  final Key Function(int i) cleLigne;

  /// Ses surcharges.
  final List<Override> Function() plus;

  /// Un geste a faire une fois la page ouverte (une vue a choisir).
  final Future<void> Function(WidgetTester)? avant;

  /// Monte la liste.
  Future<Releve> monter(
    WidgetTester tester,
    Size taille, {
    TextDirection? direction,
    double echelle = 1,
  }) async {
    final Releve r = Releve();
    await monterRecrutement(
      tester,
      chemin: chemin,
      ecran: ecran,
      autres: const <String>[
        '/temoin/candidature',
        '/admin/eleves/:eleveId',
        '/admin/familles/:foyerId',
        '/admin/inscriptions/:reference',
        '/admin/equipe-direction/:id',
      ],
      surcharges: <Override>[..._communes(r, role, nombre), ...plus()],
      largeur: taille.width,
      hauteur: taille.height,
      direction: direction,
      echelle: echelle,
    );
    await avant?.call(tester);
    return r;
  }
}

/// Les candidatures, [nombre] en tout, cinquante par page.
ListeACocher candidaturesACocher([int nombre = combien]) => ListeACocher(
  nom: 'candidatures',
  nombre: nombre,
  chemin: '/admin/personnes/candidatures',
  ecran: (_) => CandidaturesPage(ouvrirCandidature: (LigneCandidature _) {}),
  cleLigne: (int i) => cleCandidature('c$i'),
  plus: () => <Override>[
    portCandidaturesDirectionProvider.overrideWithValue(
      FauxCandidaturesDirection(
        lignes: <LigneCandidature>[
          for (int i = 0; i < nombre; i++)
            ligneTest(id: 'c$i', nom: personne(i)),
        ],
        capacitesRendues: capacitesGestes,
      ),
    ),
  ],
);

/// Les sept listes, et « par famille ».
final List<ListeACocher> listesACocher = <ListeACocher>[
  ListeACocher(
    nom: 'eleves',
    chemin: '/admin/eleves',
    ecran: (_) => const ElevesPage(),
    cleLigne: (int i) => ElevesPage.cleLigne('e$i'),
    plus: () => const <Override>[],
  ),
  ListeACocher(
    nom: 'eleves par famille',
    chemin: '/admin/eleves',
    ecran: (_) => const ElevesPage(),
    cleLigne: (int i) => ElevesPage.cleLigne('e$i'),
    plus: () => const <Override>[],
    avant: (WidgetTester tester) async {
      final Finder f = find.byKey(ElevesPage.cleParFamille);
      await tester.ensureVisible(f);
      await tester.tap(f);
      await laisser(tester);
    },
  ),
  ListeACocher(
    nom: 'familles',
    chemin: '/admin/familles',
    ecran: (_) => const FamillesPage(),
    cleLigne: (int i) => FamillesPage.cleLigne('f$i'),
    plus: () => <Override>[
      portFamillesProvider.overrideWithValue(
        FauxFamilles(
          familles: <LigneFamille>[
            for (int i = 0; i < combien; i++)
              LigneFamille(
                id: 'f$i',
                nom: personne(i),
                etat: EtatFamille.active,
                titulairePrenom: prenomDe(i),
                titulaireNom: nomDe(i),
                secondAdulte: false,
                eleves: 1,
                elevesActifs: 1,
                signaux: const <SignalEleve>[],
                // La huitieme : aucun titulaire rendu.
                titulaireId: i == 7 ? null : 'tit$i',
                dette: false,
                couleur: 0,
              ),
          ],
        ),
      ),
    ],
  ),
  ListeACocher(
    nom: 'enseignants',
    chemin: '/admin/personnes/enseignants',
    ecran: (_) => EnseignantsPage(ouvrirCandidature: (LigneCandidature _) {}),
    cleLigne: (int i) => cleEnseignant('c$i'),
    plus: () => <Override>[
      portCandidaturesDirectionProvider.overrideWithValue(
        FauxCandidaturesDirection(
          lignes: const <LigneCandidature>[],
          capacitesRendues: capacitesGestes,
        ),
      ),
    ],
  ),
  ListeACocher(
    nom: 'equipe',
    chemin: '/admin/equipe-direction',
    ecran: (_) => const EquipeDirectionPage(),
    cleLigne: (int i) => ValueKey<String>('equipe-collaborateur-q$i'),
    plus: () => <Override>[
      portEquipeDirectionProvider.overrideWithValue(
        FauxEquipeDirection(
          collaborateurs: <Collaborateur>[
            for (int i = 0; i < combien; i++)
              collaborateurPourTest('q$i', prenomDe(i), nomDe(i)),
          ],
        ),
      ),
    ],
  ),
  ListeACocher(
    nom: 'comptes',
    chemin: '/admin/comptes',
    ecran: (_) =>
        const ComptesPage(requete: <String, String>{'vue': 'enseignants'}),
    cleLigne: (int i) => ValueKey<String>('p$i'),
    plus: () => const <Override>[],
  ),
  ListeACocher(
    nom: 'comptes de la direction',
    chemin: '/admin/comptes',
    ecran: (_) =>
        const ComptesPage(requete: <String, String>{'vue': 'direction'}),
    cleLigne: (int i) => ValueKey<String>('p$i'),
    plus: () => <Override>[
      // La liste de l'equipe ne porte pas ces comptes.
      portEquipeDirectionProvider.overrideWithValue(
        FauxEquipeDirection(collaborateurs: <Collaborateur>[]),
      ),
    ],
    role: AppRole.associe,
  ),
  candidaturesACocher(),
  ListeACocher(
    nom: 'inscriptions',
    chemin: '/admin/inscriptions',
    ecran: (_) => const InscriptionsPage(),
    cleLigne: (int i) => InscriptionsPage.cleLigne('CAND-$i'),
    plus: () => <Override>[
      portArriveesProvider.overrideWithValue(
        FauxArrivees(<LigneArrivee>[
          for (int i = 0; i < combien; i++)
            ligneArriveeDeTest(
              id: 'd$i',
              reference: 'CAND-$i',
              nom: personne(i),
            ),
        ]),
      ),
    ],
  ),
];

/// Les classes : « Exporter » porte la liste filtree, sans case.
final ListeACocher classesAExporter = ListeACocher(
  nom: 'classes',
  chemin: '/admin/classes',
  ecran: (_) => const ClassesPage(),
  cleLigne: (int i) => ClassesPage.cleLigne('k$i'),
  plus: () => <Override>[
    portClassesProvider.overrideWithValue(
      FauxClasses(
        lignes: <LigneClasse>[
          for (int i = 0; i < combien; i++) ligneClasse('k$i', personne(i)),
        ],
      ),
    ),
    groupesProvider.overrideWith((Ref _) async => const <GroupeAdmin>[]),
  ],
);
