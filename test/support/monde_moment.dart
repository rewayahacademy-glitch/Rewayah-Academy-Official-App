// « En ce moment » dans la vraie coquille de la direction, sur des ports
// fictifs : cinquante cours inventes, dont trois qui ont besoin de quelqu'un.
// Aucune personne reelle.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/app.dart';
import 'package:rewayah_academy/core/cours_direct/cours_direct.dart';
import 'package:rewayah_academy/core/gestion_eleves/capacites_direction.dart';
import 'package:rewayah_academy/core/gestion_eleves/modeles_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_classes.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_compteurs.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/router/app_router.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_horloge/creneau_chez_moi.dart';
import 'package:rewayah_academy/core/tc_horloge/fuseaux_interlocuteurs.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';

import '../features/cours_direct/faux_cours.dart' show FauxCoursDirect;
import 'demo/mode_demonstration.dart';
import 'gestion_eleves/faux_capacites.dart';
import 'gestion_eleves/faux_classes.dart';
import 'gestion_eleves/faux_compteurs.dart';

/// Lundi 4 janvier 2027, 18 h 16 a La Mecque.
final DateTime maintenantMoment = DateTime.utc(2027, 1, 4, 15, 16);

/// L'instant « minutes » avant maintenant.
DateTime ilYA(int minutes) =>
    maintenantMoment.subtract(Duration(minutes: minutes));

const List<String> _classes = <String>[
  'Al-Furqan', 'An-Nour', 'Al-Karam', 'Ash-Shukr', 'Al-Ihsan', 'Al-Wafa', //
  'Al-Yaqin', 'Al-Fath', 'As-Sabr', 'Ar-Rahma', 'Ar-Rayyan', 'Al-Falah',
];
const List<String> _profs = <String>[
  'Khadija', 'Idris', 'Salma', 'Nassim', 'Abdallah', 'Hafsa', 'Modibo', //
  'Aminata',
];
const List<String> _eleves = <String>[
  'Aya', 'Bilal', 'Sara', 'Omar', 'Lina', 'Ilyas', 'Nour', 'Adam', 'Moussa', //
  'Fanta', 'Yacine', 'Mariam', 'Hamza', 'Kenza',
];

/// Un eleve.
EleveDuCours eleveMoment(
  String id,
  String prenom, {
  EtatEleveDuCours etat = EtatEleveDuCours.present,
  MotifEleveDehors? motif,
  GenrePersonne genre = GenrePersonne.femme,
  int? depuis = 15,
  bool prevenu = false,
  int age = 8,
  String fuseau = 'Africa/Dakar',
}) => EleveDuCours(
  id: id,
  nom: '$prenom Exemple',
  prenom: prenom,
  etat: etat,
  motif: motif,
  genre: genre,
  depuis: depuis == null ? null : ilYA(depuis),
  prevenu: prevenu,
  age: age,
  fuseau: fuseau,
  foyer: (id: 'foyer-$id', nom: 'Famille Exemple'),
);

/// Un cours.
CoursDirect coursMoment(
  String id, {
  required String classe,
  String prof = 'Idris',
  GenrePersonne genre = GenrePersonne.homme,
  bool present = true,
  int commenceDepuis = 16,
  int reste = 44,
  int? sortiDepuis,
  List<EleveDuCours> eleves = const <EleveDuCours>[],
  ProblemeDuCours? probleme,
  CauseCommune? cause,
  List<FaitDuCours>? faits,
  bool recherche = false,
}) => CoursDirect(
  seanceId: id,
  classeId: 'c-$id',
  classe: classe,
  debut: ilYA(commenceDepuis),
  fin: maintenantMoment.add(Duration(minutes: reste)),
  maintenant: maintenantMoment,
  commence: commenceDepuis >= 0,
  tenuPar: (id: 'prof-$prof', nom: '$prof Exemple'),
  tenuPrenom: prof,
  tenuGenre: genre,
  tenuSortiLe: sortiDepuis == null ? null : ilYA(sortiDepuis),
  role: RoleDuCours.titulaire,
  present: present,
  depuis: present ? ilYA(commenceDepuis) : null,
  titulaire: (id: 'prof-$prof', nom: '$prof Exemple'),
  eleves: eleves,
  probleme: probleme,
  causeCommune: cause,
  recherche: recherche,
  peutRemplacer: true,
  regarderPermis: true,
  faits: faits,
  fuseau: 'Asia/Riyadh',
);

/// Les trois cours de la maquette qui ont besoin de la direction.
List<CoursDirect> coursABesoin() => <CoursDirect>[
  coursMoment(
    'fajr',
    classe: 'Al-Fajr',
    present: false,
    sortiDepuis: 4,
    recherche: true,
    eleves: <EleveDuCours>[
      eleveMoment('aya', 'Aya', depuis: 18, age: 7),
      eleveMoment(
        'bilal',
        'Bilal',
        genre: GenrePersonne.homme,
        fuseau: 'Europe/Brussels',
      ),
      eleveMoment('sara', 'Sara', depuis: 16, fuseau: 'Europe/Zurich'),
      eleveMoment(
        'hamza',
        'Hamza',
        genre: GenrePersonne.homme,
        etat: EtatEleveDuCours.absent,
        depuis: null,
        prevenu: true,
        age: 7,
        fuseau: 'Europe/Paris',
      ),
    ],
    probleme: ProblemeDuCours(
      code: CodeProbleme.elevesSeuls,
      depuis: ilYA(4),
      prise: PriseEnMain.remplacantCherche,
      geste: GesteProbleme.remplacer,
      personnes: const <PersonneDuProbleme>[
        PersonneDuProbleme(id: 'aya', appel: 'Aya', genre: GenrePersonne.femme),
        PersonneDuProbleme(
          id: 'bilal',
          appel: 'Bilal',
          genre: GenrePersonne.homme,
        ),
        PersonneDuProbleme(
          id: 'sara',
          appel: 'Sara',
          genre: GenrePersonne.femme,
        ),
      ],
    ),
    faits: <FaitDuCours>[
      (quand: ilYA(3), nature: NatureFait.recherche, nom: ''),
      (quand: ilYA(4), nature: NatureFait.sortie, nom: 'Idris'),
      (quand: ilYA(15), nature: NatureFait.entree, nom: 'Bilal'),
      (quand: ilYA(16), nature: NatureFait.entree, nom: 'Sara'),
      (quand: ilYA(17), nature: NatureFait.entree, nom: 'Idris'),
      (quand: ilYA(18), nature: NatureFait.entree, nom: 'Aya'),
    ],
  ),
  coursMoment(
    'najm',
    classe: 'An-Najm',
    prof: 'Hafsa',
    genre: GenrePersonne.femme,
    eleves: <EleveDuCours>[
      eleveMoment('nour', 'Nour'),
      eleveMoment('adam', 'Adam', genre: GenrePersonne.homme),
      eleveMoment(
        'omar',
        'Omar',
        genre: GenrePersonne.homme,
        etat: EtatEleveDuCours.bloque,
        motif: MotifEleveDehors.compte,
        depuis: null,
      ),
    ],
    probleme: const ProblemeDuCours(
      code: CodeProbleme.eleveBloque,
      geste: GesteProbleme.reglerCompte,
      personnes: <PersonneDuProbleme>[
        PersonneDuProbleme(
          id: 'omar',
          appel: 'Omar',
          genre: GenrePersonne.homme,
          motif: MotifEleveDehors.compte,
        ),
      ],
    ),
  ),
  coursMoment(
    'yacine',
    classe: 'Yacine',
    prof: 'Salma',
    genre: GenrePersonne.femme,
    eleves: <EleveDuCours>[
      eleveMoment('yacine', 'Yacine', genre: GenrePersonne.homme),
    ],
    probleme: ProblemeDuCours(
      code: CodeProbleme.vaEtVient,
      depuis: ilYA(6),
      minutes: 10,
      geste: GesteProbleme.ecrire,
      personnes: const <PersonneDuProbleme>[
        PersonneDuProbleme(
          id: 'yacine',
          appel: 'Yacine',
          genre: GenrePersonne.homme,
          fois: 4,
        ),
      ],
    ),
  ),
];

/// [n] cours qui se passent bien.
List<CoursDirect> coursTranquilles(int n) => <CoursDirect>[
  for (int i = 0; i < n; i++)
    coursMoment(
      'b$i',
      classe: i % 3 == 1
          ? _eleves[i % _eleves.length]
          : _classes[i % _classes.length],
      prof: _profs[(i * 5 + 3) % _profs.length],
      genre: GenrePersonne.inconnu,
      reste: const <int>[17, 31, 38, 44, 12, 8, 24][(i * 3) % 7],
      eleves: <EleveDuCours>[
        for (int k = 0; k < (i % 3 == 1 ? 1 : 2 + i % 4); k++)
          eleveMoment('b$i-$k', _eleves[(i * 3 + k * 5) % _eleves.length]),
      ],
    ),
];

/// Un cours aux prenoms longs, avec une classe de six.
CoursDirect coursLong(String id, {ProblemeDuCours? probleme}) => coursMoment(
  id,
  classe: 'Al-Mouminoun',
  prof: 'Abdourahmane',
  genre: GenrePersonne.homme,
  probleme: probleme,
  present: probleme?.code != CodeProbleme.elevesSeuls,
  eleves: <EleveDuCours>[
    for (final (int i, String p) in const <String>[
      'Mouhammadou', 'Fatoumata-Binta', 'Abdoulkarim', 'Khadidiatou', //
      'Aminata', 'Souleymane',
    ].indexed)
      eleveMoment('$id-$i', p),
  ],
);

/// Les six classes de la maquette « Toutes les classes ».
List<LigneClasse> classesDeLaMaquette() {
  LigneClasse c(
    String id,
    String nom,
    String? prof,
    List<String> eleves,
    List<(int, int)> creneaux,
    DateTime prochain, {
    int capacite = 5,
    String? prof2,
    List<String> signaux = const <String>[],
  }) => ligneClasse(
    'c-$id',
    nom,
    phase: prof == null ? PhaseClasse.sansEnseignant : PhaseClasse.active,
    signaux: signaux,
    enseignant: prof == null ? null : '$prof ${prof2 ?? 'Exemple'}',
    enseignantId: 'prof-$prof',
    effectif: eleves.length,
    capacite: capacite,
    fuseau: 'Asia/Riyadh',
    creneaux: <CreneauLigneClasse>[
      for (final (int j, int h) in creneaux)
        CreneauLigneClasse(jour: j, heure: h, duree: 60),
    ],
    eleves: <EleveLigneClasse>[
      for (final String e in eleves.take(6)) (id: e.toLowerCase(), prenom: e),
    ],
    prochain: prochain,
  );
  final DateTime dans44 = maintenantMoment.add(const Duration(minutes: 44));
  return <LigneClasse>[
    c(
      'fajr',
      'Al-Fajr',
      'Idris',
      <String>['Aya', 'Bilal', 'Sara', 'Hamza'],
      <(int, int)>[(1, 18), (3, 18)],
      ilYA(16),
    ),
    c(
      'yacine',
      'Yacine',
      'Salma',
      <String>['Yacine'],
      <(int, int)>[(1, 18), (5, 18)],
      ilYA(16),
    ),
    c(
      'najm',
      'An-Najm',
      'Hafsa',
      <String>['Nour', 'Adam', 'Omar'],
      <(int, int)>[(1, 18), (4, 18)],
      ilYA(16),
    ),
    c(
      'badr',
      'Al-Badr',
      'Modibo',
      <String>['Ilyas', 'Assia', 'Moussa', 'Fanta', 'Salim'],
      <(int, int)>[(1, 19), (6, 19)],
      dans44,
    ),
    c(
      'rahma',
      'Ar-Rahma',
      null,
      <String>['Ousmane', 'Mariam'],
      <(int, int)>[(5, 21), (6, 21), (7, 21)],
      DateTime.utc(2027, 1, 8, 18),
      capacite: 6,
      signaux: const <String>['sans_enseignant'],
    ),
    c(
      'khadija',
      'Khadija',
      'Aminata',
      <String>['Khadija'],
      <(int, int)>[(6, 15)],
      DateTime.utc(2027, 1, 9, 12),
      capacite: 6,
    ),
  ];
}

/// Un cours qui commence dans dix minutes.
CoursDirect coursBientot(String id, String classe) => coursMoment(
  id,
  classe: classe,
  commenceDepuis: -10,
  reste: 70,
  present: false,
  eleves: <EleveDuCours>[
    eleveMoment('$id-1', 'Kenza', etat: EtatEleveDuCours.absent, depuis: null),
  ],
);

/// Les signaux, envoyes a la main.
class FauxSignaux implements PortSignauxCours {
  final List<StreamController<SignalCours>> _abonnes =
      <StreamController<SignalCours>>[];

  /// Le canal repond « vivant » a l'abonnement ; faux : coupe.
  bool vivant = true;

  /// Envoie [s] a tous.
  void envoyer(SignalCours s) {
    for (final StreamController<SignalCours> c in _abonnes) {
      if (!c.isClosed) c.add(s);
    }
  }

  @override
  Stream<SignalCours> ecouter() {
    late final StreamController<SignalCours> c;
    c = StreamController<SignalCours>(
      onListen: () =>
          c.add(vivant ? const SignauxVivants() : const SignauxCoupes()),
      onCancel: () => _abonnes.remove(c),
    );
    _abonnes.add(c);
    return c.stream;
  }
}

const Map<String, Map<String, Object?>> _fuseaux =
    <String, Map<String, Object?>>{
      'Europe/Paris': <String, Object?>{
        'fuseau': 'Europe/Paris',
        'decalage_secondes': 3600,
        'prochain_changement': '2027-03-28T01:00:00Z',
        'decalage_apres': 7200,
        'changement_suivant': '2027-10-31T01:00:00Z',
      },
      'Asia/Riyadh': <String, Object?>{
        'fuseau': 'Asia/Riyadh',
        'decalage_secondes': 10800,
        'prochain_changement': null,
      },
    };

class _PortFuseaux implements PortFuseauVu {
  @override
  Future<FuseauVu?> lire(String fuseau) async =>
      FuseauVu.lire(_fuseaux[fuseau]);
}

/// Monte la coquille de la direction sur la page Classes.
Future<GoRouter> monterMoment(
  WidgetTester tester, {
  required List<CoursDirect> cours,
  required double largeur,
  double hauteur = 900,
  FauxCoursDirect? port,
  FauxSignaux? signaux,
  FauxClasses? classes,
  bool horsLigne = false,
  double echelle = 1,
  String fuseau = 'Asia/Riyadh',
  ThemeMode mode = ThemeMode.light,
  String chemin = Routes.adminOperationsGroupes,
  List<Override> plus = const <Override>[],
}) async {
  tester.view.physicalSize = Size(largeur, hauteur);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = echelle;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final MonHorloge lecture = MonHorloge.lire(<String, Object?>{
    'maintenant': maintenantMoment.toIso8601String(),
    'moi': _fuseaux[fuseau],
    'academie': _fuseaux['Asia/Riyadh'],
  });
  poserMonHorlogePourTest(lecture);
  poserHorlogeCreneauxPourTest(() => maintenantMoment);
  addTearDown(() => poserMonHorlogePourTest(null));
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...surchargesDemoAdmin(environnement: 'staging'),
        monHorlogeProvider.overrideWith((Ref ref) async => lecture),
        portFuseauVuProvider.overrideWithValue(_PortFuseaux()),
        portClassesProvider.overrideWithValue(classes ?? FauxClasses()),
        portCompteursProvider.overrideWithValue(
          FauxCompteurs(const CompteursGestion()),
        ),
        capacitesDirectionProvider.overrideWith(
          (Ref _) => FauxCapacites.toutes().lire(),
        ),
        portCoursDirectProvider.overrideWithValue(
          port ?? FauxCoursDirect(cours: cours),
        ),
        portSignauxCoursProvider.overrideWithValue(signaux ?? FauxSignaux()),
        if (horsLigne)
          horsLigneProvider.overrideWith((Ref _) => Stream<bool>.value(true)),
        ...plus,
      ],
      child: TranslationProvider(
        child: RewayahApp(
          themeMode: mode,
          builder: (BuildContext context, Widget? child) => child!,
        ),
      ),
    ),
  );
  await laisserMoment(tester);
  final GoRouter routeur = ProviderScope.containerOf(
    tester.element(find.byType(RewayahApp)),
  ).read(routeurProvider);
  routeur.go(chemin);
  await laisserMoment(tester);
  return routeur;
}

/// Laisse passer les futurs en memoire et les animations courtes.
Future<void> laisserMoment(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Demonte : les relectures s'arretent avant la fin de l'essai.
Future<void> demonterMoment(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  for (int i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}
