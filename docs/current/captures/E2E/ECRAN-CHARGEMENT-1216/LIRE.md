# ECRAN-CHARGEMENT-1216 : l'écran d'ouverture (directeur, 16/12/2026)

## D'abord : ce qui est faux, inconnu ou non prouvé

- **Non prouvé en production.** Rien n'est fusionné. Ni staging, ni production, ni le directeur.
- **Interprétation à confirmer.** La page HTML (`web/index.html`) n'avait aucune animation de Praxis. « L'animation de Praxis qui sort du logo et arrive » a été lue comme la porte du logo, sa lumière et la route qui s'allumaient en fondu derrière Praxis dans l'écran Flutter qui prend le relais (`ScenePleinePraxis`, écran de démarrage et écran de mise à jour). Elles sont retirées de ces deux écrans seulement. **La page de connexion n'est pas touchée** (précision du directeur : « pas celle de la page de connexion qui marche bien ») : ses 32 captures Flutter sont identiques au pixel près avant et après (`connexion-inchangee/`).
- Les étincelles et les mots de Praxis dans l'écran de mise à jour s'envolent toujours vers la porte, qui ne se voit plus. Rien d'autre n'a été changé dans cette scène.
- La lumière de Praxis (son contre-jour) vient toujours de la porte devenue invisible. Le bloc centré le place plus près d'elle, et son dessin varie un peu plus d'une taille d'écran à l'autre : la tolérance de `praxis_svg_test` passe de 0,005 à 0,008 rayon (un tiers de point).
- Sous « Réduire les animations », le CSS ne fait aucun mouvement. Ce réglage n'a pas été capturé.
- `tool/e2e/chargement_bis.mjs` cite des phrases que la page n'avait déjà plus avant ce lot (« Ouverture de Rewayah… », « Préparation de l'affichage… »). Il n'a pas été mis à jour.

## Ce qui est supprimé

- Dans `ScenePleinePraxis` (`lib/core/vivant/entree/scene_pleine.dart`) : la porte du logo, sa lumière et la route qui s'allumaient derrière Praxis (`DecorPeintre` en fondu, contrôleur `_porte`).
- Dans la page : les phrases « Préparation de votre espace… » (aucun espace ne se prépare pendant la lecture du code) et « Vous y êtes presque, la mise à jour est presque terminée » (deux fois « presque »).

## Ce qui change

| Élément | Avant → après | Phrase du directeur |
| :--- | :--- | :--- |
| Praxis, logo, barre et phrase | Collés en bas de l'écran, les pieds de Praxis à 16 points du logo → un seul bloc centré dans la hauteur : Praxis, 32 points, le logo, 24 points, la barre et la phrase. La page HTML et l'écran Flutter font le même calcul (`placeOuverture`, `geo()`). Dans une fenêtre trop basse, la disposition d'avant revient. | « rien ne doit être sur le logo » ; plus de composition « toute coincée en bas » |
| Praxis | Immobile → le mouvement de repos de la salle (dessin de référence, `praxis_reference.dart` et `praxis_pancarte.dart`) : il respire (1,2 %, 2,99 s), ses mains suivent, il cligne (133 ms, toutes les 1,6 à 5,8 s, parfois deux fois) et rebondit un peu toutes les 3 s. Le dessin n'est pas redessiné : la page regroupe les éléments du SVG enregistré. | « Je veux juste une animation comme celle dans la salle » |
| Phrases | Voir ci-dessous | « les phrases que Praxis prononce doivent avoir du sens » |

Les phrases tournent ainsi : d'abord la phrase de l'état, pendant 2,5 s, puis les conseils de Praxis pour la classe, 5 s chacun. Le premier conseil change à chaque ouverture. Ce sont les conseils de l'avant-salle, mot pour mot (`t.avantSalle.conseils`), en français, en anglais et en arabe, et seulement ceux qui valent pour tous :

- Installez-vous dans un endroit calme, loin de la télévision et des bruits de la maison.
- Branchez votre appareil, ou vérifiez sa batterie, avant le début du cours.
- Réviser un peu chaque jour aide davantage que réviser longtemps en une seule fois.
- Réciter à voix haute ce que l'on révise aide à le retenir.
- Se réciter de mémoire, sans regarder, fait mieux retenir que relire.
- Le sommeil aide à fixer ce que l'on a appris dans la journée.

Phrase « presque » : « La mise à jour est presque terminée » (anglais : « The update is nearly done » ; arabe : « التحديث على وشك الانتهاء »).

Ce qui ne change pas :

- Une fois le code reçu, ou après « Mettre à jour », une seule phrase est affichée : celle de l'écran Flutter (« Ouverture de l'application », « Mise à jour de l'application »). Le passage à Flutter ne change donc aucun mot.
- Un conseil long descend sous la ligne sans déplacer le bloc.
- Quand le pied est en bas (fenêtre basse), aucun conseil n'est dit.
- Les états lent et échec, leurs textes par cause, l'accessibilité, la zone sûre, la mise à jour, le préchargement et la logique de chargement restent tels quels.

## Captures

Pour les refaire : `node tool/captures_ecran_chargement.mjs avant|apres`. La page est servie depuis `web/`, sans Flutter.

- `avant/` : `main` (b69e6e8f2), états normal, lent et échec, à 390×844 (×2), 1440×900 et 1280×800, en français et en arabe.
- `apres/` : les mêmes, plus l'état « conseil » (le premier conseil après la phrase de l'état).
- `flutter-relais/` : la première image de l'écran Flutter qui suit (390×844, 1440×900). Elle est identique à la page.
- `connexion-inchangee/` : la page de connexion avant et après, identique au pixel près (`test/capture/c6_connexion_mots_capture_test.dart`, 32 captures comparées).

## Tests

- `test/web/ouverture_praxis_vivant_test.dart` (nouveau) vérifie :
  - l'ordre du SVG que le script suppose ;
  - les temps du mouvement, comparés à ceux du dessin de référence ;
  - « Réduire les animations » ;
  - l'absence de porte dans `scene_pleine.dart` ;
  - les conseils, comparés à l'i18n ;
  - l'absence des anciennes phrases.
- `test/core/vivant/entree/ouverture_geometrie_test.dart` transcrit le nouveau calcul et vérifie :
  - 32 points sous Praxis et 24 au-dessus du pied ;
  - un bloc centré, ou descendu par le plancher.
- `test/widgets/logo_coquilles_test.dart` vérifie :
  - que la boîte de Praxis ne touche pas le logo ;
  - qu'aucun `DecorPeintre` ne reste dans l'écran de démarrage ;
  - que le pied suit le logo, toujours hors de la zone sûre ;
  - que le test « la porte du logo » de la connexion reste inchangé et vert.
