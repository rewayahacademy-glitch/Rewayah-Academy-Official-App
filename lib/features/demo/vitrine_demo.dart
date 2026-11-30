import '../../core/offres/port_vitrine.dart';
import '../../core/offres/vitrine.dart';

/// La vitrine de demonstration : trois cartes, un choix qui aboutit. Aucune
/// donnee reelle.
class VitrineDemo implements PortVitrine {
  /// Cree la demonstration.
  VitrineDemo({this.sansCarte = false});

  /// Vrai : la vitrine est vide (« Les creneaux ouvrent bientot »).
  final bool sansCarte;

  /// Les choix recus, pour les tests.
  final List<String> choix = <String>[];

  @override
  Future<PageVitrine> lire({
    required String eleveId,
    String? fuseau,
    VoeuVitrine? voeu,
    String? curseur,
  }) async {
    final SujetVitrine sujet = SujetVitrine(
      prenom: 'Yasmine',
      typePublic: 'enfant',
      fuseau: fuseau ?? 'Europe/Paris',
      modeVoeu: voeu == null ? ModeVoeuVitrine.demande : ModeVoeuVitrine.simule,
      voeu:
          voeu?.creneaux ??
          const <CreneauVoeu>[CreneauVoeu(jour: 1, heure: 18)],
      prerequis: const <PrerequisVitrine>[],
    );
    if (sansCarte) {
      return PageVitrine(
        sujet: sujet,
        cartes: const <CarteVitrine>[],
        suite: SuiteVitrine.aucunCreneauPublie,
      );
    }
    return PageVitrine(
      sujet: sujet,
      suite: SuiteVitrine.voeuPersonnalisePossible,
      cartes: const <CarteVitrine>[
        CarteVitrine(
          jeton: 'demo-1',
          etat: EtatCarteVitrine.place,
          conseillee: true,
          langue: 'francais',
          cote: CoteVitrine.filles,
          titrePublic: 'sayyida',
          creneaux: <CreneauVitrine>[
            CreneauVitrine(jour: 1, heure: 18, duree: 60),
            CreneauVitrine(jour: 3, heure: 18, duree: 60),
          ],
          raisons: <RaisonVitrine>[RaisonVitrine(code: 'HORAIRE_IDENTIQUE')],
        ),
        CarteVitrine(
          jeton: 'demo-2',
          etat: EtatCarteVitrine.ouvreBientot,
          langue: 'francais',
          creneaux: <CreneauVitrine>[
            CreneauVitrine(
              jour: 2,
              heure: 17,
              duree: 60,
              varieSelonSaison: true,
            ),
            CreneauVitrine(
              jour: 4,
              heure: 17,
              duree: 60,
              varieSelonSaison: true,
            ),
          ],
          raisons: <RaisonVitrine>[RaisonVitrine(code: 'HORAIRE_PROCHE')],
        ),
        CarteVitrine(
          jeton: 'demo-3',
          etat: EtatCarteVitrine.enFormation,
          langue: 'francais',
          creneaux: <CreneauVitrine>[
            CreneauVitrine(jour: 6, heure: 10, duree: 60),
          ],
        ),
      ],
    );
  }

  @override
  Future<ChoixVitrine> choisir({
    required String eleveId,
    required String carte,
    required String fuseau,
    required String cle,
    VoeuVitrine? voeu,
  }) async {
    choix.add(carte);
    return const ChoixVitrine.reussi();
  }
}
