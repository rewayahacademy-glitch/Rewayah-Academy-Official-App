import 'dart:async';

import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_conseils.dart';

/// Un conseil de classe pour les tests.
Conseil conseilClasseDeTest({
  String id = 'c1',
  String libelle = 'Classe du soir',
  int rang = 1,
  int score = 87,
  bool conforme = true,
  int places = 3,
  List<RaisonConseil> raisons = const <RaisonConseil>[
    RaisonConseil(code: 'meme_langue', sens: 'plus', poids: 20),
  ],
}) => Conseil(
  rang: rang,
  score: score,
  conforme: conforme,
  raisons: raisons,
  cible: CibleClasse(
    id: id,
    libelle: libelle,
    numero: 1,
    places: places,
    enseignant: 'Enseignante Exemple',
    creneaux: const <({int jour, int heure})>[(jour: 2, heure: 18)],
  ),
);

/// Un faux des conseils.
class FauxConseils implements PortConseils {
  /// Cree le faux.
  FauxConseils(this.classes);

  /// Les classes conseillees, quel que soit l'eleve.
  final List<Conseil> classes;

  /// Tant qu'il n'est pas complete, la lecture ne rend rien.
  Completer<void>? retenue;

  /// Une erreur a lever a la lecture.
  Exception? erreurLecture;

  PageCurseur<Conseil> get _page => PageCurseur<Conseil>(
    lignes: classes,
    total: classes.length,
    suivant: null,
    taille: 20,
  );

  @override
  Future<PageCurseur<Conseil>> classesConseillees({
    String? eleve,
    String? apprenant,
    String? curseur,
    int taille = 20,
    bool transfert = false,
  }) async {
    if (retenue != null) await retenue!.future;
    if (erreurLecture != null) throw erreurLecture!;
    return _page;
  }

  /// Les enseignants possibles d'un creneau.
  EnseignantsDuCreneau enseignantsCreneau = const EnseignantsDuCreneau(
    lignes: <EnseignantPossible>[],
  );

  /// Les enseignants possibles d'un creneau de femmes ou de filles, quand
  /// ils different (le moteur filtre par genre : jamais un homme propose a une
  /// classe de filles). `null` : [enseignantsCreneau] pour tous.
  EnseignantsDuCreneau? enseignantsCreneauFemmes;

  /// Le dernier projet lu.
  Map<String, Object?>? dernierProjet;

  @override
  Future<EnseignantsDuCreneau> enseignantsPourCreneau(
    Map<String, Object?> projet, {
    int taille = 20,
  }) async {
    dernierProjet = projet;
    if (erreurLecture != null) throw erreurLecture!;
    final EnseignantsDuCreneau? femmes = enseignantsCreneauFemmes;
    if (femmes != null && projet['genre_public'] == 'femmes') return femmes;
    return enseignantsCreneau;
  }
}
