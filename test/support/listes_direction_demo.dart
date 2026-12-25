// Les quatre listes de la direction (Eleves, Familles, Classes, Inscriptions)
// remplies de donnees inventees, pour les captures et les criteres du lot
// TABLETTE-ORDINATEUR-2. Aucune personne reelle : des prenoms courants, des
// noms de famille qui disent qu'ils sont inventes.
//
// De la variete, parce qu'une liste ou toutes les lignes se ressemblent ne
// montre ni ce qui passe a la ligne ni ce qui se coupe : chaque situation d'un
// eleve, un nom long, deux signaux, une classe fermee, une famille en dette.

import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart' show addTearDown;
import 'package:rewayah_academy/core/admission/port_admissions_direction.dart';
import 'package:rewayah_academy/core/documents/liste_imprimee.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_arrivees.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_eleves.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_noms.dart';
import 'package:rewayah_academy/core/identite/nom_a_verifier.dart';
import 'package:rewayah_academy/core/tc_horloge/creneau_chez_moi.dart'
    show PortFuseauVu, poserHorlogeCreneauxPourTest, portFuseauVuProvider;
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart'
    show FuseauVu;
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart'
    show MonHorloge, monHorlogeProvider, poserMonHorlogePourTest;

import 'gestion_eleves/faux_arrivees.dart';
import 'gestion_eleves/faux_capacites.dart';
import 'gestion_eleves/faux_classes.dart';
import 'gestion_eleves/faux_compteurs.dart';
import 'gestion_eleves/faux_eleves_familles.dart';
import 'gestion_eleves/faux_noms.dart';
import 'listes_imprimees.dart';

const List<String> _prenoms = <String>[
  'Amine',
  'Salma',
  'Yasmine',
  'Ismael',
  'Maryam',
  'Hamza',
  'Lina',
];

const List<String> _noms = <String>['Exemple', 'Test', 'Essai', 'Modele'];

// Les noms que le systeme donne aux classes, femmes puis hommes
// (`supabase/donnees/noms_classes.json`) : ce sont ceux que la direction lit.
const List<String> _classesFemmes = <String>[
  'Khadija',
  'Aïcha',
  'Fatima',
  'Maryam',
  'Assia',
  'Hajar',
  'Sarah',
  'Soumaya',
  'Hafsa',
];

const List<String> _classesHommes = <String>[
  'Ibrahim',
  'Ismaïl',
  'Souleymane',
  'Moussa',
  'Abou Bakr',
  'Youssouf',
  'Omar',
  'Bilal',
  'Hamza',
];

String _nomDeClasse(int i) => i.isEven
    ? _classesFemmes[(i ~/ 2) % _classesFemmes.length]
    : _classesHommes[(i ~/ 2) % _classesHommes.length];

/// Les eleves : les six situations, dans l'ordre ou elles reviennent.
List<LigneEleve> elevesDemo({int nombre = 18}) => <LigneEleve>[
  for (int i = 0; i < nombre; i++) _eleve(i),
];

LigneEleve _eleve(int i) {
  final SituationEleve situation = switch (i % 9) {
    1 => SituationEleve.aPlacer,
    3 => SituationEleve.demandes,
    5 => SituationEleve.bloques,
    7 => SituationEleve.enPause,
    8 => SituationEleve.partis,
    _ => SituationEleve.enClasse,
  };
  final String classe = _nomDeClasse(i);
  final bool aUneClasse = switch (situation) {
    SituationEleve.enClasse ||
    SituationEleve.bloques ||
    SituationEleve.enPause => true,
    _ => false,
  };
  final PhaseEleve phase = switch (situation) {
    SituationEleve.enClasse => PhaseEleve.enClasse,
    SituationEleve.bloques => PhaseEleve.suspendu,
    SituationEleve.enPause => PhaseEleve.enPause,
    SituationEleve.partis => PhaseEleve.parti,
    _ => PhaseEleve.accepteSansClasse,
  };
  // Le jour a un puis deux chiffres : « 9 sept. 2026 », « 12 sept. 2026 ».
  final DateTime depuis = DateTime(2026, 9, 5 + i);
  return LigneEleve(
    id: 'e$i',
    matricule: 'RA-26-${4000 + i * 37}',
    prenom: i == 4 ? 'Maryam-Khadija' : _prenoms[i % _prenoms.length],
    nom: i == 4 ? 'Exemple de Montagnac' : _noms[i % _noms.length],
    genre: i.isEven ? 'female' : 'male',
    mineur: i % 6 != 2,
    photo: true,
    phase: phase,
    situation: situation,
    etat: EtatEleve(
      phase: phase,
      depuis: depuis,
      jusqua: situation == SituationEleve.enPause
          ? DateTime(2027, 1, 10)
          : null,
      classe: aUneClasse ? classe : null,
    ),
    signaux: <SignalEleve>[
      if (i % 9 == 5) SignalEleve.paiementRetard,
      if (i % 7 == 3) SignalEleve.photoManquante,
      if (i % 7 == 6) SignalEleve.absencesRepetees,
    ],
    anneeNaissance: i % 6 == 2 ? 1990 : 2013 + i % 8,
    langue: i % 5 == 3 ? 'en' : 'fr',
    fuseau: i % 4 == 2 ? 'America/Toronto' : 'Europe/Paris',
    classe: aUneClasse ? ClasseCourte(id: 'c$i', libelle: classe) : null,
    famille: MarqueFamille(
      id: 'f${i % _noms.length}',
      nom: _noms[i % _noms.length],
      membres: 2 + i % 3,
      couleur: i % _noms.length,
    ),
    entreLe: depuis,
    relanceLe: situation == SituationEleve.aPlacer
        ? DateTime(2026, 12, 18)
        : null,
    demandeLe: situation == SituationEleve.demandes ? depuis : null,
  );
}

/// Les familles : une en dette, une avec un signal, un nom long.
List<LigneFamille> famillesDemo({int nombre = 18}) => <LigneFamille>[
  for (int i = 0; i < nombre; i++)
    LigneFamille(
      id: 'f$i',
      nom: i == 3
          ? 'Exemple de Montagnac'
          : '${_noms[i % _noms.length]} ${i + 1}',
      etat: i == 1
          ? EtatFamille.activeSignal
          : i % 8 == 6
          ? EtatFamille.demandeEnvoyee
          : EtatFamille.active,
      titulairePrenom: _prenoms[i % _prenoms.length],
      titulaireNom: _noms[i % _noms.length],
      secondAdulte: i.isEven,
      eleves: 1 + i % 4,
      elevesActifs: 1 + i % 3,
      elevesEnClasse: i % 3,
      signaux: <SignalEleve>[if (i == 1) SignalEleve.paiementRetard],
      titulaireId: 't$i',
      dette: i == 1,
      couleur: i % _noms.length,
      responsable: i % 5 == 0 ? 'Lina Modele' : null,
    ),
];

/// Les classes : pleines, sous le minimum, sans enseignant, et celles qui ont un
/// enseignant sans avoir encore eu de seance (« Pas encore commencee » : la
/// phase de toute classe neuve, `20261210200000_cl_s2_phase_signaux.sql`).
List<LigneClasse> classesDemo({int nombre = 18}) => <LigneClasse>[
  for (int i = 0; i < nombre; i++)
    ligneClasse(
      'c$i',
      _nomDeClasse(i),
      numero: i == 11 ? 2 : 1,
      phase: i % 6 == 2
          ? PhaseClasse.sansEnseignant
          : i % 6 == 5
          ? PhaseClasse.pasEncoreCommencee
          : PhaseClasse.active,
      enseignant: i % 6 == 2
          ? null
          : '${_prenoms[(i + 3) % _prenoms.length]} '
                '${_noms[(i + 1) % _noms.length]}',
      type: i % 5 == 0 ? 'adulte' : 'enfant',
      genre: i.isEven ? 'femmes' : 'hommes',
      effectif: i % 6,
      langue: i % 7 == 3 ? null : 'Français',
      signaux: <String>[
        if (i % 6 < 4) 'sous_minimum',
        if (i % 7 == 3) 'langue_a_poser',
        if (i % 6 == 5) 'pleine',
      ],
      creneaux: <CreneauLigneClasse>[
        CreneauLigneClasse(jour: 1 + i % 7, heure: 17 + i % 4, duree: 60),
      ],
    ),
];

/// Les demandes d'inscription a decider.
List<LigneArrivee> arriveesDemo({int nombre = 34}) => <LigneArrivee>[
  for (int i = 0; i < nombre; i++)
    ligneArriveeDeTest(
      id: 'd$i',
      reference: 'CAND-${(i + 1).toString().padLeft(5, '0')}',
      nom: i % 5 == 4
          ? '${_prenoms[i % _prenoms.length]} ${_noms[i % _noms.length]}'
          : 'Famille ${_noms[i % _noms.length]} ${i + 1}',
      vue: 'a_decider',
      type: i % 5 == 4
          ? PopulationAdmission.eleveAdulte
          : PopulationAdmission.famille,
      courriel: 'demande$i@example.org',
      recueLe: DateTime(2026, 11, 28 - (i % 20), 10),
      apprenants: <ApprenantArrivee>[
        for (int k = 0; k < 1 + (i % 5 == 4 ? 0 : i % 3); k++)
          ApprenantArrivee(
            id: 'd$i-a$k',
            detail: ApprenantAdmission(
              prenom: _prenoms[(i + k) % _prenoms.length],
              titulaire: i % 5 == 4,
              age: 6 + (i + k) % 10,
              genre: 'female',
              niveau: 'debutant',
              moments: const <String>['soir'],
              langue: 'fr',
            ),
            photo: true,
          ),
      ],
    ),
];

/// Les noms a verifier : deux eleves et un parent, pour que le filtre du meme
/// nom soit rendu (il se tait quand la file est vide).
const List<LigneNomAVerifier> _nomsAVerifier = <LigneNomAVerifier>[
  LigneNomAVerifier(
    id: 'e2',
    role: 'student',
    prenom: 'Yasmine',
    nom: 'Essai',
    motifs: <MotifNom>[MotifNom.motRepeteDansPrenom],
  ),
  LigneNomAVerifier(
    id: 'e9',
    role: 'student',
    prenom: 'Yasmine',
    nom: 'Test',
    motifs: <MotifNom>[MotifNom.motRepeteDansPrenom],
  ),
  LigneNomAVerifier(
    id: 't2',
    role: 'guardian',
    prenom: 'Yasmine',
    nom: 'Essai',
    motifs: <MotifNom>[MotifNom.motRepeteDansPrenom],
  ),
];

const Map<String, Object?> _paris = <String, Object?>{
  'fuseau': 'Europe/Paris',
  'decalage_secondes': 3600,
  'prochain_changement': '2027-03-28T01:00:00Z',
  'decalage_apres': 7200,
  'changement_suivant': '2027-10-31T01:00:00Z',
};

const Map<String, Object?> _riyad = <String, Object?>{
  'fuseau': 'Asia/Riyadh',
  'decalage_secondes': 10800,
  'prochain_changement': null,
};

class _FuseauxDemo implements PortFuseauVu {
  @override
  Future<FuseauVu?> lire(String fuseau) async => FuseauVu.lire(
    <String, Map<String, Object?>>{
      'Europe/Paris': _paris,
      'Asia/Riyadh': _riyad,
    }[fuseau],
  );
}

/// L'heure de la personne (Paris) et celle de La Mecque, comme le serveur les
/// rend : une classe dit « Mercredi 19:00 » puis « Heure de La Mecque : 21:00 ».
/// Sans elles, la liste ecrivait un horaire plus court que celui de
/// l'application, et ses lignes tenaient mieux qu'en vrai.
List<Override> horlogesDemo() {
  final DateTime maintenant = DateTime.utc(2026, 11, 29, 14, 20);
  final MonHorloge lecture = MonHorloge.lire(<String, Object?>{
    'maintenant': maintenant.toIso8601String(),
    'moi': _paris,
    'academie': _riyad,
  });
  poserMonHorlogePourTest(lecture);
  poserHorlogeCreneauxPourTest(() => maintenant);
  addTearDown(() {
    poserMonHorlogePourTest(null);
    poserHorlogeCreneauxPourTest(null);
  });
  return <Override>[
    monHorlogeProvider.overrideWith((Ref _) async => lecture),
    portFuseauVuProvider.overrideWithValue(_FuseauxDemo()),
  ];
}

/// Les lectures des quatre pages, remplies ; une page dans un autre etat (vide,
/// en erreur, en attente) donne sa propre lecture.
List<Override> surchargesListesDirection({
  PortEleves? eleves,
  PortFamilles? familles,
  PortClasses? classes,
  PortArrivees? arrivees,
}) => <Override>[
  ...horlogesDemo(),
  capacitesDirectionProvider.overrideWith(
    (Ref _) => FauxCapacites.toutes().lire(),
  ),
  portCompteursProvider.overrideWithValue(
    FauxCompteurs(
      const CompteursGestion(
        aDecider: 34,
        aCompleter: 4,
        interrompues: 12,
        sansClasse: 20,
        situations: SituationsEleves(
          tous: 132,
          aPlacer: 11,
          demandes: 9,
          bloques: 2,
          enClasse: 96,
          enPause: 6,
          partis: 8,
        ),
      ),
    ),
  ),
  portArriveesProvider.overrideWithValue(
    arrivees ?? FauxArrivees(arriveesDemo()),
  ),
  portElevesProvider.overrideWithValue(
    eleves ?? FauxEleves(eleves: elevesDemo()),
  ),
  portFamillesProvider.overrideWithValue(
    familles ?? FauxFamilles(familles: famillesDemo()),
  ),
  portClassesProvider.overrideWithValue(
    classes ?? FauxClasses(lignes: classesDemo()),
  ),
  portNomsAVerifierProvider.overrideWithValue(
    FauxNomsAVerifier(_nomsAVerifier),
  ),
  // « Imprimer la liste » : le lien que l'application montre en production.
  portListeImprimeeProvider.overrideWithValue(FauxPortListe()),
];
