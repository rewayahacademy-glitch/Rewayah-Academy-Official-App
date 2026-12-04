import '../../core/offres/port_vitrine.dart';
import '../../core/offres/vitrine.dart';

/// La vitrine de demonstration (VT-STOCK-E) : des places en stock, rangees
/// comme le moteur du serveur les range (le triplet et l'heure choisis
/// d'abord, puis les plus proches), deux pages, un choix qui aboutit. Prenoms
/// inventes, aucune donnee reelle ; les nombres d'enseignants sont des valeurs
/// de demonstration.
class VitrineDemo implements PortVitrine {
  /// Cree la demonstration.
  VitrineDemo({
    this.sansCarte = false,
    this.fille = false,
    this.genreInconnu = false,
    this.photoManquante = false,
  });

  /// Vrai : aucune place pour cet eleve.
  final bool sansCarte;

  /// Vrai : l'eleve est une fille (classe de filles, heures d'ete).
  final bool fille;

  /// Vrai : la photo manque (prerequis `PHOTO_ENFANT_MANQUANTE`).
  bool photoManquante;

  /// Vrai : le genre manque (prerequis `GENRE_INCONNU`), jusqu'a ce que le
  /// parcours le pose.
  bool genreInconnu;

  /// Les choix recus, pour les tests.
  final List<String> choix = <String>[];

  /// Les genres poses, pour les tests.
  final List<String> genres = <String>[];

  /// Le curseur de la seconde page.
  static const String curseurSuite = 'demo-suite';

  @override
  Future<PageVitrine> lire({
    required String eleveId,
    String? fuseau,
    VoeuVitrine? voeu,
    String? curseur,
  }) async {
    final SujetVitrine sujet = SujetVitrine(
      prenom: fille ? 'Mariam' : 'Bocar',
      typePublic: 'enfant',
      fuseau: fuseau ?? 'Europe/Paris',
      modeVoeu: voeu == null ? ModeVoeuVitrine.inconnu : ModeVoeuVitrine.simule,
      voeu: voeu?.creneaux ?? const <CreneauVoeu>[],
      prerequis: <PrerequisVitrine>[
        if (genreInconnu) PrerequisVitrine.ficheACompleter,
        if (photoManquante) PrerequisVitrine.photoManquante,
      ],
    );
    if (sansCarte) {
      return PageVitrine(
        sujet: sujet,
        cartes: const <CarteVitrine>[],
        suite: SuiteVitrine.aucunCreneauPublie,
      );
    }
    final List<int> jours = <int>{
      for (final CreneauVoeu c in voeu?.creneaux ?? const <CreneauVoeu>[])
        c.jour,
    }.toList()..sort();
    final List<int> triplet = jours.length == 3 ? jours : const <int>[2, 4, 6];
    final int voulue = voeu?.creneaux.firstOrNull?.heure ?? 17;
    // La regle de nuit du moteur : aucune place avant 6 h ni apres 22 h.
    final int heure = voulue.clamp(6, 22);
    final CoteVitrine cote = fille ? CoteVitrine.filles : CoteVitrine.garcons;
    CarteVitrine cellule(
      String id,
      List<int> j,
      int h,
      int n, {
      bool ouvre = false,
    }) => CarteVitrine(
      jeton: 'demo-$id',
      sorte: SorteCarteVitrine.cellule,
      etat: EtatCarteVitrine.place,
      langue: 'francais',
      cote: cote,
      nbEnseignants: n,
      ouvrePlusVite: ouvre,
      creneaux: <CreneauVitrine>[
        for (final int x in j)
          CreneauVitrine(jour: x, heure: h, duree: 60, varieSelonSaison: fille),
      ],
    );
    final List<int> voisin = <int>[
      triplet[0],
      triplet[1],
      triplet[2] == 7 ? 1 : triplet[2] + 1,
    ]..sort();
    if (curseur == curseurSuite) {
      return PageVitrine(
        sujet: sujet,
        suite: SuiteVitrine.autres,
        cartes: <CarteVitrine>[
          cellule('d', voisin, heure, 7),
          cellule('e', triplet, heure == 22 ? 20 : heure + 2, 5),
        ],
      );
    }
    return PageVitrine(
      sujet: sujet,
      suite: SuiteVitrine.autres,
      curseurSuivant: curseurSuite,
      cartes: <CarteVitrine>[
        cellule('a', triplet, heure, 12),
        // VT-DEMANDE-RANG : d'autres familles ont deja demande ce creneau ;
        // le voeu (a) reste devant.
        cellule('b', triplet, heure == 22 ? 21 : heure + 1, 9, ouvre: true),
        cellule('c', triplet, heure == 6 ? 7 : heure - 1, 8),
      ],
    );
  }

  @override
  Future<ChoixVitrine> choisir({
    required String eleveId,
    required String carte,
    required String fuseau,
    required String cle,
  }) async {
    choix.add(carte);
    photoManquante = false;
    return const ChoixVitrine.reussi();
  }

  @override
  Future<void> renseignerGenre({
    required String eleveId,
    required String genre,
    required String cle,
  }) async {
    genres.add(genre);
    genreInconnu = false;
  }
}
