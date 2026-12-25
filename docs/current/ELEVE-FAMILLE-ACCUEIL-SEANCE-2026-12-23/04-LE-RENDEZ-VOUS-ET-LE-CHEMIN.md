# « Le rendez-vous » et « Le chemin » : l'accueil de l'élève et de la famille (24/12/2026)

Suite du constat de la PR #1072. Dessins 1, 2 et 5 retenus par le pilote le 24/12/2026.

## 0. Ce qui n'est pas prouvé, d'abord

- Rien n'a été essayé en production ni sur un vrai téléphone. Les images viennent de comptes fictifs.
- **« Ouvrir la page » chez le parent attend la PR de la Bibliothèque**, qui ouvre le lecteur du Coran au parent. Sans elle, l'application
  refuse cette page au parent et le ramène à l'accueil. Cette PR-là passe donc avant celle-ci.
- La page ouverte est celle de la dernière séance de l'élève. « La page de la classe » viendra de la Bibliothèque.

## 1. Ce que dit « Le rendez-vous »

| Ligne | Quand elle s'affiche |
| :-- | :-- |
| La classe et l'enseignant, l'heure en grand, « dans 4 min » | Toujours. Demain : « Demain à 18:00 » ; plus tard : « Lundi à 18:00 », « dans 4 jours » |
| « Heure de Paris », ou « Heure de cet appareil » | Toujours : le jour et l'heure viennent de la même source, le serveur |
| « Heure du cours : 17:00 Abidjan » | Quand la classe a une autre heure que la famille, et que La Mecque ne le dit pas déjà |
| « Séance en direct », sinon « C'est l'heure du cours » | Une fois l'heure passée ; « en direct » seulement si l'enseignant est là. Après l'heure de fin sans lui : « Temps prévu écoulé » |
| « Votre enseignant est en classe. » | Quand le serveur le dit |
| « La dernière fois, lundi 5 octobre : Karim a suivi » (parent) | Quand l'enseignant a envoyé son point. S'il a noté « à renforcer » : « Relire ce qui a été vu », jamais un reproche |
| « On reprend : page 602 », « Ouvrir la page » | Quand la page est connue. Le nom de la sourate seulement si la page n'en porte qu'une |
| « À revoir avant le cours », « Réviser » | Quand un passage est donné. « Réviser » ouvre la page du travail, chez l'adulte comme chez le parent. Une longue consigne se replie, puis « Lire la suite » |
| « Votre premier cours » et la première étape | Avant la première séance |

Une ligne sans fait ne s'affiche pas. Le parent ne lit jamais un autre enfant de la classe.

## 2. Ce que dit « Le chemin »

- Les 17 sourates des bases, un rond par sourate : validée, la prochaine, à venir. Avant les sourates : l'étape en cours sur le total.
- L'enfant lit « Tu as validé 5 sourates » et ouvre la prochaine. L'adulte et le parent lisent le nombre et la prochaine.
- Une étape se nomme par son texte, reconnu et traduit ; s'il n'est pas reconnu, par son code ; sinon le nom du serveur reste.
  `ma_progression` ne donne le code que de l'étape en cours. Celui des autres ne se déduit pas de leur rang : la direction peut échanger
  deux étapes ou en insérer une, et la carte dirait un mauvais nom (relecture de #1153). Une étape en cours renommée en français garde son
  ancien nom en anglais et en arabe tant que `programmeBases` n'est pas réécrit ; les autres montrent le nouveau français.
- Une sourate se nomme par son numéro, jamais par le nom brut du serveur.
- Le serveur dit ce qui est validé ; l'application ne calcule rien. Ni date, ni score, ni comparaison.

## 3. Ce qui bouge par rapport à l'application actuelle

| Élément | Avant | Maintenant |
| :-- | :-- | :-- |
| L'heure et le temps qui reste | Plusieurs lignes et un cadre | En grand, en tête de la carte |
| « Mon enseignant », la durée | Sur l'accueil de l'adulte | Le nom en tête de la carte ; la durée sur la page de la classe |
| « Dernière séance » (parent) | Une carte à part | Une ligne du rendez-vous |
| Ouvrir la classe (parent) | Toucher la carte | Toucher la carte, hors de ses boutons, ou « Voir la classe », qui le dit en clair |
| « Personnaliser le parcours » (adulte dont la fiche n'est pas finie) | Au-dessus de la carte de la séance | Sous les cartes : sa séance passe d'abord |
| « Le chemin » | N'existait pas | Une carte sous le rendez-vous |

Ne bougent pas : « Rejoindre », sa couleur et sa place ; la lumière violette de la carte de l'enfant à l'heure du cours ; la barre de navigation.

## 4. Quand ça se met à jour, et quand ça ne marche pas

La dernière fois, la page et le chemin se relisent quand une séance change, au retour dans l'application et quand on tire la page. Un point de fin de
séance qui n'écrit rien dans les séances n'est vu qu'au retour ou au geste.

Si la dernière séance, la page ou le chemin ne se lisent pas, leur ligne ou leur carte manque ; l'heure et « Rejoindre » restent. Aucune
migration : tout vient de lectures qui existent déjà.

Images : `docs/current/captures/E2E/CARTES-ELEVE-FAMILLE/`.
