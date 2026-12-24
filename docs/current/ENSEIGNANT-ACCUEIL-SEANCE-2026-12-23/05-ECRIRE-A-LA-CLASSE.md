# « Écrire à la classe » (23/12/2026)

Directeur, 23/12 : « le fait que le prof ne peut pas écrire aux élèves pendant la séance ». Principe accepté par le pilote le même jour ;
la chaîne écrite avant le code est dans la PR 1071. **Validée le 24/12/2026** : le directeur a demandé
au pilote d'arbitrer.

## 0. Ce qui n'est pas prouvé, d'abord

- La migration n'est pas installée. Tant qu'elle ne l'est pas, l'enseignant n'a pas le bouton et personne ne voit rien de nouveau.
- Rien n'a été essayé en production ni sur un vrai téléphone. Joué dans la vraie application et une vraie salle, sur une copie locale.
- Le parent qui observe, le contrôleur, le remplaçant, l'arabe et l'anglais : vérifiés par le scénario du serveur ou par des tests, pas
  vus à l'écran.
- Salle réduite : la phrase ne s'y voit pas ; on la lit en rouvrant la salle.
- Les phrases prêtes sont dans la langue de l'application de l'enseignant, pas dans celle de la classe. Il peut les réécrire avant d'envoyer.
- Durée de garde : comme l'historique des séances, rien ne s'efface (pilote, 24/12, à la place des 24 mois du 23/12).

## 1. Ce que chacun voit

| Qui | Pendant la séance | Après |
| :-- | :-- | :-- |
| Enseignant (remplaçant compris) | « Écrire à la classe » dans « Plus » au téléphone, dans la barre à gauche sur ordinateur. La phrase en haut, depuis quand, « Retirer » | La relit dans l'historique de l'élève |
| Élève adulte | La phrase en haut de la salle ; aucun champ | La relit dans son suivi |
| Enfant, même sur le compte de son parent | La même phrase, plus grande | Sa famille la relit |
| Parent qui observe, contrôleur | La même phrase | Le parent la relit |
| Famille de l'élève absent | Rien : ni notification ni courriel | La relit |
| Direction | La phrase si elle est dans la salle | La relit dans l'historique de l'élève |
| Un autre compte | Refusé | Refusé |

Dans l'historique : « L'enseignant a écrit 2 phrases à la classe ». On touche la ligne, toutes les phrases s'ouvrent.

## 2. Mesuré en vraie salle (copie locale)

| | Téléphone | Ordinateur |
| :-- | :-- | :-- |
| L'élève lit la phrase | 2,1 s | 2,6 s |
| L'enfant sur le compte de son parent | 2,9 s | 3,4 s |
| Elle quitte l'écran après « Retirer » | 2,0 s | 2,6 s |

Le canal de la salle porte seulement un signal « à relire », jamais le texte. Sans ce signal, chacun relit toutes les 15 secondes.

## 3. Ce qui bouge par rapport à l'application actuelle

| Élément | Avant | Maintenant |
| :-- | :-- | :-- |
| Haut de la salle | La salle commence en haut | Inchangé sans phrase. Avec une phrase, une bande au-dessus ; la salle descend d'autant. Jamais sur une page du Coran |
| « Plus » (téléphone) | Bibliothèque, caméra, tableau | Une ligne « Écrire à la classe » en plus |
| Barre de gauche (ordinateur) | « Élèves » | « Écrire à la classe » sous « Élèves » |
| Historique des séances | Présence, point, page | Une ligne en plus, seulement si l'enseignant a écrit |
| Règles de la direction | | Une section : longueur d'une phrase (200), phrases par séance (30) |

## 4. Quand ça ne marche pas

| Cas | Ce qui se passe |
| :-- | :-- |
| L'envoi échoue | « La phrase n'est pas partie. Réessayez. » Le texte reste ; le second essai n'écrit pas deux phrases |
| Vide ou trop longue | Dit sous le champ, rien ne part |
| Trop de phrases dans la séance | « Vous avez déjà envoyé toutes les phrases permises pour cette séance. » |
| L'élève était coupé | Il lit la phrase en cours à son retour |
| La séance finit | La phrase quitte l'écran |
| Texte très agrandi | Deux lignes, puis « Lire la suite » |

## 5. La migration

`20261226370600_ecrire_a_la_classe.sql` : une table fermée, trois fonctions, deux réglages, et l'historique des séances qui rend aussi les
phrases (son empreinte est vérifiée avant ; c'est celle de la production au 23/12). DELETE 0, DROP 0, TRUNCATE 0, INSERT 2 (les réglages, une
phrase), UPDATE 3 (retirer une phrase de l'écran). Scénario : `supabase/tests/scenarios_ecrire_a_la_classe.sql`, 31 cas.

Matrice des conversations : ce n'est pas une conversation (aucune réponse, aucun fil, aucun non lu) ; elle n'y a pas de ligne.

Images : `docs/current/captures/E2E/ECRIRE-A-LA-CLASSE/`.

## Reste à faire, dans la prochaine migration du lot

- Le serveur accepte une phrase faite de seuls retours à la ligne ou tabulations : il n'enlève que les espaces. L'application, elle,
  refuse déjà une phrase vide. À corriger au serveur (relecture du 24/12/2026).
- « Vu aujourd'hui » se décide au fuseau de la personne connectée : à vérifier pour un enseignant en voyage.
