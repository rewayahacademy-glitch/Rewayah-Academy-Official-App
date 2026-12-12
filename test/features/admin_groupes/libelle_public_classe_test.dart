// P6-AGE-GENRE-CLASSE : pour qui est la classe, dit sous son nom.
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/service_groupes.dart';
import 'package:rewayah_academy/core/capacites/port_enseignants_classe.dart';
import 'package:rewayah_academy/core/enseignant/modeles_enseignant.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/features/admin_groupes/genre_classe_libelles.dart';

void main() {
  tearDown(() async => LocaleSettings.setLocale(AppLocale.fr));

  group('libellePublicClasse', () {
    test('un genre propre dit deja le public', () async {
      await LocaleSettings.setLocale(AppLocale.fr);
      expect(
        libellePublicClasse(TypePublicGroupe.enfant, GenreClasse.femmes),
        'Filles',
      );
      expect(
        libellePublicClasse(TypePublicGroupe.enfant, GenreClasse.hommes),
        'Garçons',
      );
      expect(
        libellePublicClasse(TypePublicGroupe.adulte, GenreClasse.femmes),
        'Femmes',
      );
      expect(
        libellePublicClasse(TypePublicGroupe.adulte, GenreClasse.hommes),
        'Hommes',
      );
    });

    test('mixte et indetermine disent le public', () async {
      await LocaleSettings.setLocale(AppLocale.fr);
      expect(
        libellePublicClasse(TypePublicGroupe.enfant, GenreClasse.mixte),
        'Enfants · Mixte',
      );
      expect(
        libellePublicClasse(TypePublicGroupe.adulte, GenreClasse.indetermine),
        'Adultes',
      );
      expect(libellePublicClasse(TypePublicGroupe.adulte, null), 'Adultes');
    });

    test('rien de connu : rien', () {
      expect(libellePublicClasse(null, null), isNull);
      expect(libellePublicClasse(null, GenreClasse.indetermine), isNull);
      expect(libellePublicClasseSql(null, null), isNull);
    });

    test('en et ar suivent la langue', () async {
      await LocaleSettings.setLocale(AppLocale.en);
      expect(libellePublicClasseSql('enfant', 'femmes'), 'Girls');
      await LocaleSettings.setLocale(AppLocale.ar);
      expect(libellePublicClasseSql('adulte', 'hommes'), 'رجال');
    });

    test('valeurs SQL : inconnue = pas de genre', () async {
      await LocaleSettings.setLocale(AppLocale.fr);
      expect(GenreClasse.depuisSql('mixte'), GenreClasse.mixte);
      expect(GenreClasse.depuisSql('autre'), isNull);
      expect(libellePublicClasseSql('adulte', 'autre'), 'Adultes');
    });
  });

  group('lecture des lignes du serveur', () {
    test('SeanceEnseignant lit groupe_genre', () {
      final Map<String, dynamic> ligne = <String, dynamic>{
        'session_id': 's1',
        'started_at': '2026-12-14T17:00:00Z',
        'ended_at': '2026-12-14T17:45:00Z',
        'status': 'planned',
        'type_public': 'enfant',
        'groupe_genre': 'femmes',
      };
      expect(
        SeanceEnseignant.depuisJson(ligne).groupeGenre,
        GenreClasse.femmes,
      );
      ligne.remove('groupe_genre');
      expect(SeanceEnseignant.depuisJson(ligne).groupeGenre, isNull);
    });

    test('GroupeEnseignant lit genre', () {
      final GroupeEnseignant g = GroupeEnseignant.depuisJson(
        const <String, dynamic>{
          'groupe_id': 'g1',
          'libelle': 'An-Nour',
          'type_public': 'adulte',
          'genre': 'mixte',
        },
      );
      expect(g.genre, GenreClasse.mixte);
    });

    test(
      'Seance (famille) porte le public et le genre jusqu a l affichage',
      () {
        final Seance s = Seance.depuisJson(const <String, dynamic>{
          'session_id': 's1',
          'started_at': '2026-12-14T17:00:00Z',
          'ended_at': '2026-12-14T17:45:00Z',
          'status': 'planned',
          'groupe_type_public': 'enfant',
          'groupe_genre': 'hommes',
        });
        final f = seanceFamilleDepuis(s);
        expect(f.classePublic, 'enfant');
        expect(f.classeGenre, 'hommes');
      },
    );
  });
}
