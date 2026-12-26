# L'heure du serveur, branchée (25/12/2026)

Image : l'accueil du parent pendant le cours, comptes d'essai, vraies polices. Enseignant en classe : avant, après.
Enseignant pas encore là : avant, après. Le ruban en coin est celui des essais.

Jusqu'ici, `portSeancesFamilleProvider` ne lisait jamais l'heure du serveur : tout ce qui en dépend restait éteint en
production, alors que les essais, qui remplacent ce port, le montraient allumé.

## Ce qui s'allume

| Où | Avant | Après |
| :--- | :--- | :--- |
| Accueil et page Classe du parent | « Lundi 21 septembre à 15:50 », « Heure de cet appareil » | « Dans 12 min », « Demain à… », puis l'heure seule et « Séance en direct » (enseignant en classe) ou « C'est l'heure du cours » ; « Heure de Paris » ; l'heure de la classe quand son fuseau diffère |
| Attente avant la salle | « Demander à entrer » à toute heure | le temps qui reste, puis « Rejoindre la salle » à cinq minutes du début |
| Enseignant : Aujourd'hui, Classes, remplacements, halo vert | tout suit l'heure de l'appareil : une heure de retard, et le bouton dit « Préparer » à l'heure du cours | tout suit l'heure du serveur : « Rejoindre la salle » paraît à la vraie heure |
| Salle : chrono, cloche, avertissements, pause | heure de l'appareil ; aucun temps restant pendant la pause | heure du serveur ; le temps restant de la pause |
| Salle : sortie automatique à la fermeture | jamais | cinq secondes après l'heure de fermeture, et seulement si le serveur dit la salle fermée ou si le lien est perdu |

## Quand l'heure du serveur manque, tarde ou diffère

| | Ne répond pas | Répond en retard | Diffère de l'appareil |
| :--- | :--- | :--- | :--- |
| Accueil, Classe | l'écran d'avant, après 5 s au plus par lecture | au-delà de 5 s, comme si elle manquait, puis relue (5 s, 10 s, jusqu'à 2 min) | l'heure du serveur s'affiche |
| Attente avant la salle | « Demander à entrer » reste, le serveur décide | l'heure connue et le bouton restent pendant la relecture ; après un refus « pas encore ouverte », aucun bouton avant la nouvelle heure | « Rejoindre » paraît à l'heure du serveur |
| Enseignant, halo | heure de l'appareil, comme avant | idem | heure du serveur |
| Chrono, cloche | heure de l'appareil, comme avant | l'heure lue retarde au plus du temps de la réponse, elle n'avance jamais | heure du serveur ; un saut de l'horloge de l'appareil suspend tout jusqu'à la relecture |
| Sortie automatique | aucune | elle vient plus tard, jamais plus tôt | aucune sortie avant l'heure de fermeture du serveur |

## À l'heure de fermeture

Aujourd'hui, l'application affiche « La salle se ferme. » à l'heure de l'appareil, demande au serveur de relire la
règle, et ne sort jamais d'elle-même : seul le serveur coupe (à cette demande, ou à son passage de chaque minute). Un
appareil en avance l'affiche donc trop tôt, sans sortir personne. Si le lien est perdu à ce moment, la personne reste sur
l'écran de reconnexion.

| À l'heure de fermeture, le serveur… | Aujourd'hui | Avec ce lot |
| :--- | :--- | :--- |
| donne encore du temps | on reste | on reste ; l'affichage se cale sur ce temps |
| dit la salle fermée pour de bon | on sort | on sort |
| se tait, le lien avec la salle tient | on reste, le serveur coupe | pareil ; la question est reposée après 30 s, 1, 2, 4 puis 5 min, huit fois au plus ; le lien, lui, est regardé toutes les 30 s |
| se tait, le lien est perdu | bloqué sur la reconnexion | l'écran de fin s'ouvre |

Le silence du serveur ne fait donc sortir personne d'un cours en train de se faire. Seule la dernière ligne change, pour
une personne qui n'est déjà plus reliée à la salle.

## Ce que ce lot coûte au serveur

À l'ouverture de l'accueil : une lecture de l'heure, et une lecture de l'horloge par séance montrée. L'horloge d'une séance
dont les heures n'ont pas changé n'est pas redemandée pendant dix minutes, même quand un signal fait relire toutes les
familles d'une classe à la fois. Un autre compte, un autre fuseau ou une autre langue la font relire.

## Limites connues

- La cloche déjà sonnée trop tôt par un appareil en avance, avant que l'heure du serveur soit lue, ne sonne pas une seconde fois à la vraie heure.
  La phrase « La séance est finie », elle, revient.
- Un réglage de la classe changé par la direction (ouverture, dépassement) se voit sur l'accueil du parent après dix minutes au
  plus, ou à la réouverture de l'application.
- Le jour écrit en haut d'Aujourd'hui suit l'heure du serveur, dans le fuseau du profil, sinon celui de l'appareil. Un appareil réglé sur un mauvais fuseau,
  sans fuseau au profil, montre encore de mauvaises heures.
- Si le serveur traîne, l'accueil du parent peut attendre 5 s pour l'heure, puis 5 s pour la fenêtre de la séance ; jamais plus de 20 s.
- Une lecture commencée juste avant une mise en veille peut arriver au réveil : l'heure retarderait alors de la durée de la veille
  (plausible, non prouvé).
- Séance avancée pendant l'attente : l'avant-salle garde l'heure d'ouverture reçue au refus ; il faut revenir en arrière. Rare.
- Sans enseignant dans la salle, le temps restant dit par le serveur est le délai de grâce des micros (120 s) : après une
  prolongation, un faux compte à rebours peut s'afficher. Personne ne sort.
- Horloge du téléphone corrigée en avant de plus de 2 s, page de l'enseignant ouverte : l'heure suit ce saut jusqu'à la
  prochaine relecture.
- Après un refus « pas encore ouverte », si la relecture de l'heure échoue, l'ancienne heure et « Rejoindre la salle »
  reviennent ; un appui redonne un refus.
