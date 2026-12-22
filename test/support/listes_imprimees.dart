// Des personnes d'exemple et un faux serveur pour les listes imprimees.

import 'dart:ui' as ui;

import 'package:rewayah_academy/core/documents/carte_membre.dart'
    show EspaceCarte;
import 'package:rewayah_academy/core/documents/liste_imprimee.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_eleves_familles.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_personnes.dart';
import 'package:rewayah_academy/features/listes_imprimees/dessin_liste.dart';

/// Ce que l'ecran a demande au serveur.
typedef DemandeListe = ({
  TypeListe type,
  List<String> ids,
  List<String> donnees,
  FormeListe forme,
});

/// Le serveur, faux.
class FauxPortListe implements PortListeImprimee {
  /// Les demandes recues.
  final List<DemandeListe> demandes = <DemandeListe>[];

  /// Les moyens de joindre rendus.
  Map<String, Map<String, String>> joindre = <String, Map<String, String>>{};

  /// Ce que le serveur leve.
  Exception? refus;

  @override
  Future<Map<String, Map<String, String>>> preparer({
    required TypeListe type,
    required List<String> ids,
    required List<String> donnees,
    required FormeListe forme,
  }) async {
    if (refus case final Exception e) throw e;
    demandes.add((type: type, ids: ids, donnees: donnees, forme: forme));
    return joindre;
  }
}

/// L'eleve d'exemple [i].
LigneEleve eleveExemple(int i) => LigneEleve(
  id: 'e$i',
  matricule: 'RA-26-${i.toString().padLeft(4, '0')}',
  prenom: 'Élève',
  nom: 'Exemple $i',
  genre: i.isEven ? 'female' : 'male',
  mineur: true,
  photo: false,
  phase: PhaseEleve.enClasse,
  signaux: const <SignalEleve>[],
);

const List<String> _prenoms = <String>[
  'Aïssatou',
  'Bilal',
  'مريم',
  'Fatoumata Binta',
  'Idris',
  'Nour',
  'عبد الرحمن',
];

/// Les donnees d'exemple.
const List<DonneeListe> donneesExemple = <DonneeListe>[
  DonneeListe(
    cle: 'matricule',
    titre: 'Matricule',
    dOffice: true,
    latine: true,
  ),
  DonneeListe(cle: 'classe', titre: 'Classe', dOffice: true),
  DonneeListe(cle: 'situation', titre: 'Situation'),
  DonneeListe(cle: 'pays', titre: 'Pays', poids: 1.5),
  DonneeListe(cle: 'inscrit_le', titre: 'Inscrit le', poids: 1.6),
  DonneeListe(cle: 'telephone', titre: 'Téléphone', latine: true),
];

/// [n] personnes d'exemple.
List<LigneListe> personnesExemple(int n) => <LigneListe>[
  for (int i = 0; i < n; i++)
    LigneListe(
      id: 'p$i',
      nom: '${_prenoms[i % _prenoms.length]} Modèle',
      photoDe: 'p$i',
      valeurs: <String, String>{
        'matricule': 'RA-26-${(1200 + i * 7).toString().padLeft(4, '0')}',
        'classe': i % 5 == 3
            ? ''
            : i.isEven
            ? 'Classe Al-Fajr'
            : 'Classe An-Nur, débutants du samedi matin',
        'situation': 'En classe',
        'pays': i.isEven ? 'France' : 'Guinée',
        'inscrit_le': '12 déc. 2026',
      },
    ),
];

/// Une source de [total] personnes, dont [cochees] cochees.
SourceListe sourceExemple({required int total, int cochees = 0}) => SourceListe(
  type: TypeListe.eleves,
  titre: 'Élèves',
  donnees: donneesExemple,
  apercu: personnesExemple(total),
  total: total,
  choisis: personnesExemple(cochees),
  lire: (int n) async => personnesExemple(n),
);

/// Un dessin d'exemple.
DessinListe dessinExemple({
  required int donnees,
  required int personnes,
  bool fiches = false,
  bool photos = false,
  bool arabe = false,
  Map<String, ui.Image> images = const <String, ui.Image>{},
}) => DessinListe(
  titre: arabe ? 'الطلاب' : 'Élèves',
  precision: arabe ? '20 شخصًا' : '$personnes personnes · En classe',
  donnees: donneesExemple.take(donnees).toList(),
  lignes: personnesExemple(personnes),
  date: '22 décembre 2026',
  arabe: arabe,
  espace: EspaceCarte.eleve,
  avecPhotos: photos,
  photos: images,
  fiches: fiches,
  interne: true,
  gravure: '22.12.2026',
  infos: arabe
      ? const <(String, String)>[
          ('أُعدّت في', '22 ديسمبر 2026، 15:42'),
          ('أعدّها', 'اسم المدير'),
          ('الخلاصة', 'بنت: 12، ولد: 8 · في فصل: 5، بلا فصل: 15'),
        ]
      : <(String, String)>[
          const ('Fait le', '22 décembre 2026 à 15:42'),
          const ('Par', 'Prénom Nom'),
          if (fiches)
            const ('Liste', 'Élèves · En classe')
          else
            const (
              'En résumé',
              'Fille : 12, Garçon : 8 · En classe : 5, Sans classe : 15',
            ),
        ],
);
