// H5-H6 (17/12/2026) : la garde des contextes du retour du navigateur
// (STU-3, FAM-6) : `contexteDe`, `retourChangeDeContexte`,
// `retourChangeDEnfant`.

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/navigation/retour_ferme_feuille.dart';
import 'package:rewayah_academy/core/router/routes.dart';

void main() {
  group('contextes', () {
    test('chaque page dit son contexte ; une page commune n en a pas', () {
      expect(contexteDe('/admin'), Routes.admin);
      expect(contexteDe('/admin/personnes/candidatures?restreint=1'), '/admin');
      expect(contexteDe('/enseignant/journee'), '/enseignant');
      expect(contexteDe('/tuteur?eleve=a1'), Routes.tuteurAccueil);
      expect(contexteDe('/eleve/adulte?retour=%2Ftuteur'), Routes.eleve);
      expect(contexteDe(Routes.comptable), Routes.comptable);
      expect(contexteDe(Routes.controleur), Routes.controleur);
      expect(contexteDe(Routes.compte), isNull);
      expect(contexteDe('/salle'), isNull);
      // Un prefixe n'est pas un contexte.
      expect(contexteDe('/administration'), isNull);
      expect(contexteDe('/eleves-du-site'), isNull);
    });

    test('le retour change de contexte entre deux espaces, jamais dans un '
        'espace ni vers une page commune', () {
      bool change(String depuis, String vers, [String? retenu]) =>
          retourChangeDeContexte(
            depuis: depuis,
            vers: vers,
            contexteRetenu: retenu,
          );
      expect(
        change('/admin/personnes/candidatures', '/enseignant/journee'),
        isTrue,
      );
      expect(change('/enseignant/journee', '/admin'), isTrue);
      expect(change('/eleve/adulte', '/tuteur'), isTrue);
      expect(change('/tuteur', '/eleve/adulte'), isTrue);
      expect(change('/admin/a', '/admin/b'), isFalse);
      expect(change('/tuteur/suivi', '/tuteur'), isFalse);
      expect(change('/admin', '/compte'), isFalse);
      // Une page commune est dans le contexte d'ou l'on y est venu.
      expect(change('/compte', '/enseignant/journee', '/admin'), isTrue);
      expect(change('/compte', '/admin', '/admin'), isFalse);
      expect(change('/compte', '/enseignant/journee'), isFalse);
    });

    test('le retour ne change pas l enfant choisi sur l accueil de la '
        'famille', () {
      bool change(String vers, String? choisi) =>
          retourChangeDEnfant(cible: Uri.parse(vers), choisi: choisi);
      expect(change('/tuteur?eleve=a1', 'a2'), isTrue);
      expect(change('/tuteur?eleve=a2', 'a2'), isFalse);
      expect(change('/tuteur', 'a2'), isFalse);
      expect(change('/tuteur?eleve=a1', null), isFalse);
      // L'adresse d'une page posee dessus ne choisit rien.
      expect(change('/tuteur/classe?eleve=a1', 'a2'), isFalse);
    });
  });
}
