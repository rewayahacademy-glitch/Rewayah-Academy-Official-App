# Premier chargement de l'application (22/12/2026)

Mesuré sur la construction de production (`flutter build web --release`), compressé (gzip 9).

| Ce qui se télécharge | Avant (en ligne le 22/12) | Après |
| :--- | ---: | ---: |
| Code à l'ouverture (`main.dart.js`) | 3,65 Mo (13,5 M caractères) | 3,04 Mo (10,7 M caractères) |
| Ensuite, en silence, chez une famille | toutes les pages, 1,53 Mo | les siennes, 0,35 Mo |
| Ensuite, chez un enseignant | toutes les pages, 1,53 Mo | les siennes, 0,48 Mo |
| Chez la direction | toutes les pages | toutes les pages |

Non mesuré : le temps gagné sur un vrai téléphone.

## Ce qui pesait

1. **Chaque texte deux fois.** `flat_map: true` (slang) écrit une table de tous les textes à côté des accesseurs. Elle
   servait à lire 900 textes par un code du serveur. `tool/generer_textes_par_code.dart` écrit une table de ces seules
   familles, qui renvoie aux accesseurs sans recopier un texte.
2. **La salle entière par un lien.** `routes_tc_g.dart` importait la porte d'observation, qui importe la salle. Le
   routeur avait beau différer la salle, ce lien la ramenait.
3. **La page Élèves de la direction par un fournisseur.** La veille de fraîcheur importait la page pour invalider sa
   lecture. La lecture vit maintenant dans `requete_eleves.dart` (de même `requete_familles.dart`, `vue_studio.dart`).
4. **Vingt pages secondaires** importées directement par le routeur : cahier, fiche de classe, Studio, parcours,
   candidature, revenus...
5. **Le préchargement ne regardait pas le rôle** : `morceauxAPrecharger(role)`, dans le routeur, rend les pages de
   l'espace ouvert. Un écran oublié dans la liste s'ouvre quand même, chargé à sa première visite.

## Pour ne pas revenir en arrière

- `test/tool/premier_chargement_test.dart` suit les imports depuis `main.dart` et nomme le trajet qui ramène une page.
- `test/tool/textes_par_code_test.dart` : la table légère est à jour, et aucune lecture par code ne vise une autre famille.

## Ce qui reste possible

- Textes du français (1,1 M caractères) : un découpage par espace demande de changer chaque accesseur. Pas fait.
- Traductions de Flutter pour quatre-vingts langues (0,29 M) et client LiveKit (0,2 M) dans le premier fichier.
- Durée de cache et en-têtes de protection : `web/vercel.json`, sur ordre explicite du directeur.
