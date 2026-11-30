import '../../core/offres/port_vitrine.dart';
import '../../core/offres/vitrine.dart';

/// La vitrine de demonstration : quatre cartes (les donnees de la maquette
/// `classes.html`, prenoms inventes), un choix qui aboutit. Aucune donnee
/// reelle. **Les nombres d'enseignants et de langues sont des valeurs de
/// demonstration** : le serveur de production ne les rend pas encore (OF-S4,
/// OF-E2).
class VitrineDemo implements PortVitrine {
  /// Cree la demonstration.
  VitrineDemo({this.sansCarte = false, this.fille = false});

  /// Vrai : la vitrine est vide (« Les creneaux ouvrent bientot »).
  final bool sansCarte;

  /// Vrai : l'eleve est une fille d'un foyer a l'heure d'ete (le cas « Une
  /// fille » de la maquette) : les heures changent en ete, la classe est de
  /// filles.
  final bool fille;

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
      prenom: fille ? 'Rokia' : 'Bocar',
      typePublic: 'enfant',
      fuseau: fuseau ?? 'Europe/Paris',
      modeVoeu: voeu == null ? ModeVoeuVitrine.demande : ModeVoeuVitrine.simule,
      voeu:
          voeu?.creneaux ??
          const <CreneauVoeu>[CreneauVoeu(jour: 3, heure: 17)],
      prerequis: const <PrerequisVitrine>[],
    );
    if (sansCarte) {
      return PageVitrine(
        sujet: sujet,
        cartes: const <CarteVitrine>[],
        suite: SuiteVitrine.aucunCreneauPublie,
      );
    }
    final CoteVitrine cote = fille ? CoteVitrine.filles : CoteVitrine.garcons;
    return PageVitrine(
      sujet: sujet,
      suite: SuiteVitrine.voeuPersonnalisePossible,
      cartes: fille
          ? <CarteVitrine>[
              CarteVitrine(
                jeton: 'demo-1',
                etat: EtatCarteVitrine.enFormation,
                conseillee: true,
                langue: 'francais',
                cote: cote,
                nbEnseignants: 3,
                nbLangues: 2,
                langues: const <String>['english', 'francais'],
                creneaux: const <CreneauVitrine>[
                  CreneauVitrine(
                    jour: 1,
                    heure: 18,
                    duree: 60,
                    varieSelonSaison: true,
                  ),
                  CreneauVitrine(
                    jour: 3,
                    heure: 18,
                    duree: 60,
                    varieSelonSaison: true,
                  ),
                  CreneauVitrine(
                    jour: 5,
                    heure: 18,
                    duree: 60,
                    varieSelonSaison: true,
                  ),
                ],
                raisons: const <RaisonVitrine>[
                  RaisonVitrine(code: 'HORAIRE_IDENTIQUE'),
                ],
              ),
              CarteVitrine(
                jeton: 'demo-2',
                etat: EtatCarteVitrine.enFormation,
                langue: 'francais',
                cote: cote,
                nbEnseignants: 4,
                creneaux: const <CreneauVitrine>[
                  CreneauVitrine(
                    jour: 3,
                    heure: 10,
                    duree: 60,
                    varieSelonSaison: true,
                  ),
                  CreneauVitrine(
                    jour: 6,
                    heure: 10,
                    duree: 60,
                    varieSelonSaison: true,
                  ),
                  CreneauVitrine(
                    jour: 7,
                    heure: 10,
                    duree: 60,
                    varieSelonSaison: true,
                  ),
                ],
              ),
              CarteVitrine(
                jeton: 'demo-3',
                etat: EtatCarteVitrine.enFormation,
                langue: 'francais',
                cote: cote,
                nbEnseignants: 2,
                nbLangues: 2,
                langues: const <String>['english', 'francais'],
                creneaux: const <CreneauVitrine>[
                  CreneauVitrine(
                    jour: 2,
                    heure: 20,
                    minute: 30,
                    duree: 60,
                    varieSelonSaison: true,
                  ),
                  CreneauVitrine(
                    jour: 4,
                    heure: 20,
                    minute: 30,
                    duree: 60,
                    varieSelonSaison: true,
                  ),
                  CreneauVitrine(
                    jour: 6,
                    heure: 20,
                    minute: 30,
                    duree: 60,
                    varieSelonSaison: true,
                  ),
                ],
              ),
            ]
          : <CarteVitrine>[
              CarteVitrine(
                jeton: 'demo-1',
                etat: EtatCarteVitrine.place,
                conseillee: true,
                langue: 'poular',
                cote: cote,
                nbLangues: 2,
                langues: const <String>['francais', 'poular'],
                creneaux: const <CreneauVitrine>[
                  CreneauVitrine(jour: 3, heure: 17, duree: 60),
                  CreneauVitrine(jour: 6, heure: 17, duree: 60),
                ],
                raisons: const <RaisonVitrine>[
                  RaisonVitrine(code: 'HORAIRE_IDENTIQUE'),
                ],
              ),
              CarteVitrine(
                jeton: 'demo-2',
                etat: EtatCarteVitrine.enFormation,
                langue: 'poular',
                cote: cote,
                nbEnseignants: 12,
                nbLangues: 3,
                langues: const <String>['english', 'francais', 'poular'],
                creneaux: const <CreneauVitrine>[
                  CreneauVitrine(jour: 2, heure: 17, duree: 60),
                  CreneauVitrine(jour: 4, heure: 17, duree: 60),
                  CreneauVitrine(jour: 6, heure: 17, duree: 60),
                ],
              ),
              CarteVitrine(
                jeton: 'demo-3',
                etat: EtatCarteVitrine.ouvreBientot,
                langue: 'poular',
                cote: cote,
                nbEnseignants: 6,
                nbLangues: 2,
                langues: const <String>['francais', 'poular'],
                creneaux: const <CreneauVitrine>[
                  CreneauVitrine(jour: 1, heure: 15, duree: 60),
                  CreneauVitrine(jour: 3, heure: 15, duree: 60),
                  CreneauVitrine(jour: 5, heure: 15, duree: 60),
                ],
              ),
              CarteVitrine(
                jeton: 'demo-4',
                etat: EtatCarteVitrine.enFormation,
                langue: 'francais',
                cote: cote,
                nbEnseignants: 21,
                nbLangues: 3,
                langues: const <String>['english', 'francais', 'poular'],
                creneaux: const <CreneauVitrine>[
                  CreneauVitrine(jour: 3, heure: 10, duree: 60),
                  CreneauVitrine(jour: 6, heure: 10, duree: 60),
                  CreneauVitrine(jour: 7, heure: 10, duree: 60),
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
