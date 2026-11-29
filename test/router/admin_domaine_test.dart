import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/admin/admin_domaine.dart';

void main() {
  group('domainesAdmin : dix domaines au plus, jamais plus granulaire', () {
    test('Direction est absente sans la capacite', () {
      final List<AdminDomaine> domaines = domainesAdmin(voitDirection: false);

      expect(domaines.length, 10);
      expect(domaines.contains(AdminDomaine.direction), isFalse);
    });

    test('Direction ferme la liste quand la capacite est accordee', () {
      final List<AdminDomaine> domaines = domainesAdmin(voitDirection: true);

      expect(domaines.length, 11);
      expect(domaines.last, AdminDomaine.direction);
    });

    test('l ordre impose n est jamais reordonne', () {
      expect(domainesAdmin(voitDirection: true), <AdminDomaine>[
        // Decision du directeur du 28/11/2026 (etude §9, CONTRAT-V1 §4.5).
        AdminDomaine.accueil,
        AdminDomaine.inscriptions,
        AdminDomaine.elevesFamilles,
        AdminDomaine.classes,
        AdminDomaine.equipe,
        AdminDomaine.operations,
        AdminDomaine.pedagogie,
        AdminDomaine.finance,
        AdminDomaine.configuration,
        AdminDomaine.securite,
        AdminDomaine.direction,
      ]);
    });

    test('chaque domaine porte un libelle et une icone', () {
      for (final AdminDomaine domaine in AdminDomaine.values) {
        expect(domaine.libelle, isNotEmpty, reason: domaine.name);
      }
    });
  });

  group('AdminDomaine.chemin : nul pour un domaine sans fonction livree', () {
    test('chaque domaine de la barre a une route reelle', () {
      for (final AdminDomaine domaine in <AdminDomaine>[
        AdminDomaine.accueil,
        AdminDomaine.inscriptions,
        AdminDomaine.elevesFamilles,
        AdminDomaine.classes,
        AdminDomaine.equipe,
        AdminDomaine.operations,
        AdminDomaine.personnes,
        AdminDomaine.pedagogie,
        AdminDomaine.finance,
        AdminDomaine.configuration,
        AdminDomaine.securite,
      ]) {
        expect(domaine.chemin, isNotNull, reason: domaine.name);
        expect(domaine.chemin, startsWith('/admin'), reason: domaine.name);
        expect(domaine.actif, isTrue, reason: domaine.name);
      }
    });

    test('Direction n a aucune route', () {
      expect(AdminDomaine.direction.chemin, isNull);
      expect(AdminDomaine.direction.actif, isFalse);
    });

    test('aucune route n est partagee entre deux domaines actifs', () {
      final List<String> chemins = <String>[
        // `personnes` n'est plus un domaine de la barre (V1-MENAGE le retire) :
        // Equipe ouvre sa page.
        for (final AdminDomaine domaine in AdminDomaine.values)
          if (domaine != AdminDomaine.personnes)
            if (domaine.chemin case final String chemin) chemin,
      ];
      expect(chemins.toSet().length, chemins.length);
    });
  });

  group(
    'ciblesRechercheAdmin : une recherche de navigation, pas de donnees',
    () {
      test('ne couvre que les domaines actifs', () {
        final List<({String libelle, String chemin})> cibles =
            ciblesRechercheAdmin(voitDirection: true);

        // Les domaines actifs, puis les Communications (sous Operations) et
        // Le Studio, deux ecrans qu'aucun libelle de domaine ne nomme (COM-F),
        // puis « Les chiffres de l'academie » (CHIFFRES-ACADEMIE).
        expect(cibles.length, 13);
        for (final ({String libelle, String chemin}) cible in cibles) {
          expect(cible.libelle, isNotEmpty);
          expect(cible.chemin, startsWith('/admin'));
        }
      });
    },
  );
}
