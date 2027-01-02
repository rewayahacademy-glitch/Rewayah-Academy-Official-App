// Le classement des enseignants d'une classe, en fonction pure : qui va avec
// la classe, qui est libre, qui est deja pris.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/enseignants_classe.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart'
    show Creneau;

import 'support_form_l2.dart';

const String _paris = 'Europe/Paris';
const String _casablanca = 'Africa/Casablanca';

Creneau _c(int jour, int heure, [String fuseau = _paris]) =>
    Creneau(jour: jour, heure: heure, fuseau: fuseau);

/// Deux enseignants, une enseignante, et une personne dont la source ne dit ni
/// le genre ni les disponibilites : la source dit le genre des autres, donc le
/// sien n'est pas renseigne.
final List<EnseignantPropose> _enseignants = <EnseignantPropose>[
  EnseignantPropose(
    id: 'h1',
    libelle: 'Bilal Haddou',
    identifiant: 'ENS-BH-101',
    genre: GenreEnseignant.homme,
    creneauxLibres: <Creneau>[_c(2, 17, _casablanca), _c(4, 18, _casablanca)],
    classesActives: 2,
    fuseauIana: _casablanca,
  ),
  EnseignantPropose(
    id: 'h2',
    libelle: 'Hamza Sow',
    identifiant: 'ENS-HS-102',
    genre: GenreEnseignant.homme,
    creneauxLibres: <Creneau>[_c(2, 17)],
    creneauxPris: <Creneau>[_c(3, 18)],
    classesActives: 1,
    fuseauIana: _paris,
  ),
  EnseignantPropose(
    id: 'f1',
    libelle: 'Fatima Diallo',
    identifiant: 'ENS-FD-103',
    genre: GenreEnseignant.femme,
    creneauxLibres: <Creneau>[_c(2, 17), _c(5, 10)],
    classesActives: 2,
    fuseauIana: _paris,
  ),
  const EnseignantPropose(
    id: 'x1',
    libelle: 'Nour Kane',
    identifiant: 'ENS-NK-104',
    classesActives: 0,
  ),
];

List<String> _ids(List<EnseignantClasse> l) => <String>[
  for (final EnseignantClasse e in l) e.enseignant.id,
];

EnseignantClasse _de(List<EnseignantClasse> l, String id) =>
    l.firstWhere((EnseignantClasse e) => e.enseignant.id == id);

// ---------------------------------------------------------------------------
// Montage de la vraie feuille.

void main() {
  group('Classement des enseignants (fonction pure, D2 D4 D5)', () {
    test('la regle de genre : hommes, femmes, non determine, inconnu', () {
      expect(genreCompatible(GenreClasse.hommes, GenreEnseignant.homme), true);
      expect(genreCompatible(GenreClasse.hommes, GenreEnseignant.femme), false);
      expect(genreCompatible(GenreClasse.femmes, GenreEnseignant.femme), true);
      expect(genreCompatible(GenreClasse.femmes, GenreEnseignant.homme), false);
      expect(
        genreCompatible(GenreClasse.indetermine, GenreEnseignant.homme),
        true,
      );
      // Genre de l'enseignant inconnu, aucune conclusion.
      expect(genreCompatible(GenreClasse.femmes, null), isNull);
      // Genre de la classe pas encore choisi.
      expect(genreCompatible(null, GenreEnseignant.homme), isNull);
    });

    test('classe de femmes, mardi 17 h : l\'enseignante libre est la plus '
        'adaptee, les hommes restent visibles en fin de liste', () {
      final List<EnseignantClasse> l = classerEnseignants(
        _enseignants,
        genre: GenreClasse.femmes,
        creneau: _c(2, 17),
      );
      expect(_ids(l), <String>['f1', 'h2', 'h1', 'x1']);
      expect(_de(l, 'f1').plusAdapte, isTrue);
      expect(l.where((EnseignantClasse e) => e.plusAdapte), hasLength(1));
      expect(_de(l, 'h1').choisissable, isFalse);
      expect(_de(l, 'h1').genreCompatible, isFalse);
      // D3 revue : genre non renseigne, visible mais non choisissable ; la
      // regle de genre elle-meme ne conclut rien.
      expect(_de(l, 'x1').genreCompatible, isNull);
      expect(_de(l, 'x1').genreInconnu, isTrue);
      expect(_de(l, 'x1').choisissable, isFalse);
      expect(_de(l, 'x1').libre, isNull);
      expect(_de(l, 'f1').genreInconnu, isFalse);
    });

    test('classe d\'hommes, mardi 17 h : a creneau libre egal, le moins '
        'charge passe devant', () {
      final List<EnseignantClasse> l = classerEnseignants(
        _enseignants,
        genre: GenreClasse.hommes,
        creneau: _c(2, 17),
      );
      expect(_ids(l), <String>['h2', 'h1', 'f1', 'x1']);
      expect(_de(l, 'h2').plusAdapte, isTrue);
      expect(_de(l, 'f1').choisissable, isFalse);
      expect(_de(l, 'x1').choisissable, isFalse);
    });

    test('collision : deja en classe a ce creneau, non choisissable ; '
        'personne de libre, aucune mention inventee', () {
      final List<EnseignantClasse> l = classerEnseignants(
        _enseignants,
        genre: GenreClasse.hommes,
        creneau: _c(3, 18),
      );
      expect(_de(l, 'h2').pris, isTrue);
      expect(_de(l, 'h2').choisissable, isFalse);
      expect(_de(l, 'h1').libre, isFalse);
      expect(_ids(l), <String>['h1', 'x1', 'h2', 'f1']);
      expect(l.any((EnseignantClasse e) => e.plusAdapte), isFalse);
    });

    test('sans creneau choisi : libre a au moins un creneau, puis le moins '
        'charge', () {
      final List<EnseignantClasse> l = classerEnseignants(
        _enseignants,
        genre: GenreClasse.indetermine,
      );
      // h1 et f1 ont autant de classes : le nom les departage.
      expect(_ids(l), <String>['h2', 'h1', 'f1', 'x1']);
      expect(_de(l, 'h2').plusAdapte, isTrue);
      expect(
        l.every((EnseignantClasse e) => e.genreCompatible ?? false),
        isTrue,
      );
      // Meme une classe sans genre ne va pas a une personne au genre non
      // renseigne : le serveur la refuse.
      expect(_de(l, 'x1').choisissable, isFalse);
    });

    test('genre de classe pas encore choisi : un genre non renseigne ferme '
        'deja le choix', () {
      final List<EnseignantClasse> l = classerEnseignants(_enseignants);
      expect(_de(l, 'x1').genreInconnu, isTrue);
      expect(_de(l, 'x1').choisissable, isFalse);
      expect(
        l
            .where((EnseignantClasse e) => e.choisissable)
            .map((EnseignantClasse e) => e.enseignant.id),
        unorderedEquals(<String>['h1', 'h2', 'f1']),
      );
    });

    test('repli : la source ne dit le genre de personne, rien n\'est conclu '
        'et tous restent choisissables (le serveur tranche)', () {
      final List<EnseignantClasse> l = classerEnseignants(
        enseignantsDepuisComptes(comptesFormL2, <GroupeAdmin>[]),
        genre: GenreClasse.femmes,
        creneau: _c(2, 17),
      );
      expect(l, isNotEmpty);
      expect(l.every((EnseignantClasse e) => !e.genreInconnu), isTrue);
      expect(l.every((EnseignantClasse e) => e.choisissable), isTrue);
    });

    test('repli sur les comptes : charge et creneaux pris lus dans les '
        'classes, ni genre ni disponibilites devines', () {
      final List<EnseignantPropose> l = enseignantsDepuisComptes(
        comptesFormL2,
        <GroupeAdmin>[groupeFormL2()],
      );
      expect(l.map((EnseignantPropose e) => e.id), <String>[
        't-amina',
        't-yacine',
      ]);
      final EnseignantPropose amina = l.first;
      expect(amina.classesActives, 1);
      expect(amina.creneauxPris.single.jour, 2);
      expect(amina.genre, isNull);
      expect(amina.creneauxLibres, isNull);
      expect(amina.fuseauIana, isNull);
    });
  });
}
