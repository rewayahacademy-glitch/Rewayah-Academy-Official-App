# Écrire aux élèves pendant la séance : constat et proposition (23/12/2026)

**Accepté le 23/12/2026 (pilote, à qui le directeur a dit « à toi de voir tout »)** : une phrase courte, à toute la classe, dans un seul
sens, vue par le parent qui observe, relue par la famille et la direction, gardée dans l'historique. Aucune réponse de l'élève par ce
canal. Le directeur voit le résultat avant toute mise en ligne. Code après la recharge du 24/12.

**Rien n'est codé.** Le directeur (23/12) : « le fait que le prof ne peut pas écrire aux élèves pendant la séance ».

## Ce qui existe

| | Ce que l'enseignant peut faire | Ce qui bloque pendant une séance |
| :-- | :-- | :-- |
| Messages | Écrire à la famille d'un enfant, ou à un élève adulte | Aucune entrée dans la salle : il faut réduire la salle. Et l'élève en cours ne le lit pas |
| « Appeler discrètement » | Un son et une phrase toute faite, chez un seul élève | Aucun mot à lui |
| Tableau, écrire sur la page | À la main, vu de toute la classe | Pas au téléphone, et rien ne se tape au clavier |

**Donc, au téléphone, il ne peut rien écrire du tout.**

## Ce que le serveur et les règles permettent

- Un enfant n'est jamais partie d'une conversation : tout ce qui le concerne passe par sa famille. C'est écrit dans la base.
- La charte le dit aussi : aucun message privé entre un enseignant et un enfant hors de la vue du tuteur ; aucun chat ouvert pour un
  mineur (décidé le 30/10).
- La direction ne lit pas les conversations entre un enseignant et une famille.

Une discussion libre dans la salle est donc exclue. Ce qui manque n'est pas un chat : c'est **une phrase à toute la classe**.

## Proposition : « Écrire à la classe »

1. **À toute la classe, jamais à un seul élève.** Pas de message privé, donc aucun secret possible avec un enfant.
2. **Dans un seul sens.** L'enseignant écrit ; les élèves lisent et répondent à la voix.
3. **Court** : une ou deux phrases, avec trois phrases prêtes d'un toucher (« Ouvrez la page 42. », « Répétez après moi. », « Coupez votre
   micro. »).
4. **Où** : dans « Plus » au téléphone, dans la barre à gauche sur ordinateur. Chez l'élève, la phrase se pose en haut, comme les autres
   phrases de la salle, et reste jusqu'à ce que l'enseignant la retire ou en écrive une autre.
5. **Tout le monde le voit** : le parent qui observe la lit en direct. Elle reste écrite sur la séance, où la famille, l'enseignant et la
   direction la relisent. L'élève absent aussi : il sait ce qui a été dit.
6. **Rien ne s'efface** : une phrase retirée de l'écran reste dans l'historique de la séance.

**Ce qu'il faut** : une petite table côté serveur (qui, quelle séance, quoi, quand), écrite par l'enseignant de la séance seulement, lue
par les participants, leur famille et la direction ; un message en direct ; une ligne dans l'historique.

**Pas proposé, et pourquoi** : répondre par écrit (c'est un chat, et des enfants y écriraient) ; écrire à un seul élève (privé). Pour un
élève adulte, la page Messages existe déjà.

## La chaîne complète, avant le code

**Le geste.** L'enseignant ouvre « Écrire à la classe », écrit (200 caractères au plus) ou touche une phrase prête, puis « Envoyer à la
classe ». Le bouton montre son attente. La phrase part **après** la réponse du serveur : ce que la classe voit est toujours ce qui est
gardé.

| Qui | Pendant la séance | Après |
| :-- | :-- | :-- |
| Enseignant de la séance (remplaçant compris) | Écrit, remplace, retire de l'écran. Voit la phrase telle que la classe la voit, et depuis quand | La relit dans l'historique de la séance. Ne peut ni la modifier ni l'effacer |
| Élève adulte | La phrase en haut de la salle, jusqu'à ce qu'elle soit retirée ou remplacée. Aucun champ pour répondre | La relit dans ses séances passées |
| Enfant | La même phrase, écrite plus grand. Aucun champ | Rien de plus ; sa famille la relit |
| Parent qui observe | La même phrase, en même temps | La relit dans l'historique de son enfant |
| Famille d'un élève de la classe, absent compris | Rien : ni notification ni courriel | La relit dans l'historique de son enfant |
| Contrôleur, direction | La même phrase s'ils sont dans la salle | La direction la relit sur la séance |
| Tout autre compte | Rien | Rien |

**Où elle reste.** Une ligne par phrase, sur la séance : qui, quand, le texte, quand elle a été retirée de l'écran. Aucune modification,
aucune suppression par une personne. Sa durée de conservation suit celle des messages (24 mois proposés, pas encore décidés).

**Les cas à tenir**

| Cas | Ce qui se passe |
| :-- | :-- |
| L'enseignant perd la connexion | L'envoi échoue, son texte reste dans le champ : « La phrase n'est pas partie. Réessayez. » Rien ne part plus tard tout seul |
| Un élève était coupé | À son retour, il lit la phrase encore à l'écran ; celles d'avant sont dans l'historique |
| Un élève arrive en retard | Il lit la phrase en cours |
| Double toucher | Une seule phrase |
| L'enseignant change en cours de séance | Le remplaçant peut remplacer ou retirer ; chaque phrase garde le nom de son auteur |
| La séance se termine | La phrase quitte l'écran, le champ se ferme |
| Une page du Coran est affichée | La phrase se pose au-dessus de la page, jamais sur le texte |
| Un élève récite | Elle s'affiche quand même (c'est l'enseignant qui l'a voulu), sans aucun son |

**Le serveur.** Une table fermée, lue et écrite par trois fonctions : écrire, retirer, relire. Seul l'enseignant de la séance, pendant
qu'elle est ouverte, peut écrire. Une réponse d'élève n'existe pas : aucune fonction ne l'accepte. Le nombre de caractères et le nombre
de phrases par séance sont des réglages de la direction, pas des nombres dans le code.

**La matrice des conversations.** Ligne à ajouter avec le code : « Phrase à la classe ; écrit : enseignant de la séance ; lit : élèves,
parent qui observe, familles de la classe, direction ; aucune réponse ; n'est pas une conversation : absente de Messages, sans nombre de
non lus ». Elle ne crée donc aucun fil entre un enseignant et un enfant.

**À vérifier avant de dire que c'est fait** : les sept lignes de rôles une par une, un enfant et un parent en même temps, l'élève coupé
puis revenu, le français, l'arabe et l'anglais, 390, 1280 et 1440.
