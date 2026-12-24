# « Vérifier un document » : un seul geste

**Codée le 24/12/2026, pas encore en ligne, et pas vue sur un vrai téléphone.** Demande du directeur, capture de son téléphone à l'appui : « Les boutons en haut, la caméra en bas, c'est
mélangé, c'est une page très ancienne. Pourquoi ne pas moderniser cette page ? » Le pilote a dit oui aux planches le même jour, avec sept retouches, puis trois autres en lisant la demande #1122 ; toutes sont dans la page.

## L'idée

Une personne tient un papier et veut une chose : savoir s'il est vrai. La page n'a donc qu'**un cadre**, la porte de l'académie, toujours à la même place. On y voit d'abord ce qu'il faut
chercher (la bande « Vérifiez ce document », telle qu'elle est imprimée sur les papiers), puis la caméra, puis l'attente, puis la réponse. Chacun s'ouvre par-dessus le précédent, comme la
porte de l'accueil ; rien ne se cherche ailleurs sur la page.

![Au téléphone : le parcours](captures/verifier/verifier-1-parcours-390.webp)

![Au téléphone : quand ça ne va pas](captures/verifier/verifier-2-etats-390.webp)

![À l'ordinateur](captures/verifier/verifier-3-ordinateur-1280.webp)

![En arabe](captures/verifier/verifier-4-arabe.webp)

## Ce qui bouge par rapport à la page d'aujourd'hui

| Aujourd'hui | Maintenant | Pourquoi |
| :--- | :--- | :--- |
| Champ, bouton « Vérifier », bouton « Scanner », puis la caméra sous tout cela, coupée par le bas de l'écran | Le cadre en haut, le code juste dessous ; tout tient dans l'écran | « La caméra en bas, c'est mélangé » |
| Une caméra dans une carte à part | La caméra s'ouvre dans le cadre, au toucher de « Scanner le QR code », jamais toute seule | Un seul geste ; la permission se demande à ce moment-là |
| La réponse arrive plus bas que la caméra | La réponse prend la place de la caméra ; « Vérifier un autre document » vient **sous** elle | La réponse est la première chose lue (pilote, retouche 1) |
| Un mot « en cours » dans le bouton | Dans le cadre : le papier reste à sa place, le code lu se lève, un trait court le long de la porte, et la phrase, au milieu de la place libre, change à 1 puis 4 secondes | Jamais plus d'une seconde sans signe (retouche 2) |
| « Rewayah Academy a émis ce document » | « Rewayah Academy a délivré ce document à Maryam S. le 22 décembre 2026 » | Qui, quoi, quand, en une phrase |
| Les lignes à comparer, puis « Nous écrire » | Les lignes, puis « Si une ligne diffère du papier, ne l'acceptez pas. Nous écrire » | Retouche 3 |
| « Choisir une photo » seulement quand la caméra est ouverte | Toujours visible : beaucoup de papiers arrivent par messagerie | Le cas le plus courant après le papier en main |
| Un message, puis « réessayez » quand la connexion manque | La page garde le code, montre « Réessayer », et reprend seule quand la connexion revient | Dans la rue, le réseau va et vient |
| « Code inconnu » : tout retaper | Le code reste dans le champ, sous la réponse : on corrige la lettre fautive | Une erreur de recopie est le cas le plus courant |
| Un QR code d'ailleurs : « Aucun document ne porte ce code » | « Ce n'est pas le bon QR code. Celui de nos papiers mène à cette page. » | La phrase d'avant parlait d'un code que personne n'avait tapé |
| « 1 décembre 2026 », « à 17:58 » | « 1er décembre 2026 », « à 17 h 58 » ; dans chaque langue, l'heure s'écrit comme on l'y écrit | Le français, et l'usage de chaque langue |
| Une colonne de téléphone au milieu de l'écran d'ordinateur | Le code à gauche, le cadre à droite | Règle du directeur (21/11) |
| Rien, sur un ordinateur sans caméra | Un QR code qui ouvre la même page sur le téléphone | La personne a toujours une issue |

## Ce qui ne change pas

Les réponses du serveur (il n'en rend pas une de plus), l'adresse imprimée sur les papiers (`/fr/verifier.html?c=…`, qui s'ouvre directement sur la réponse), les lignes à comparer, les
cinq langues, et la page hors des moteurs de recherche.

## La caméra et la vie privée

- Elle ne s'ouvre qu'au toucher, sans micro. Elle s'arrête quand un code est lu, quand on la ferme, quand on tape un code, et dès que la page n'est plus à l'écran.
- Une photo choisie ou déposée se lit sur l'appareil. **Rien ne part que les douze signes du code** (25 octets, mesurés). La page le dit en une ligne sous le cadre.
- La lampe n'apparaît que si l'appareil en a une. La lampe et la croix font 52 points, avec un nom pour le lecteur d'écran.
- Du nom de famille, on ne voit que l'initiale. **À savoir** : sur un contrat, la ligne « Signé pour l'académie par » donne en entier le nom de la personne qui signe pour l'académie, comme
  avant (décision du 22/12). Un papier annulé ou remplacé ne donne aucun nom.

## Le poids, avant et après

| Page française, téléphone quatre fois plus lent, réseau lent | Avant | Après |
| :--- | ---: | ---: |
| Premier affichage | 236 à 256 ms | 216 à 260 ms |
| Page entière chargée | 891 ms | 735 ms |
| Tout ce qui se télécharge à l'arrivée | 119,8 Ko | 90,4 Ko |
| Dont la page elle-même | 8,7 Ko | 13,4 Ko |

La page pèse 4,7 Ko de plus : elle tient encore dans le premier envoi du serveur, donc dans un seul aller-retour. En échange, elle ne charge plus 34 Ko de police arabe pour le seul mot
« العربية » du pied de page. L'essai qui gardait la page sous 24 000 octets avant compression la garde maintenant **sous 14 000 octets après compression**, ce qui voyage vraiment (accepté par le pilote le 24/12).
En arabe, la police entière reste nécessaire : 120,1 Ko avant, 124,6 Ko après, même temps.

## Ce qui a été essayé

Dans un navigateur, avec une caméra simulée qui montre le vrai papier de démonstration, et un serveur simulé (aucune vraie vérification n'a été faite) :

- la vraie lecture du QR code, d'un toucher à la réponse ; la photo choisie ; la photo déposée à l'ordinateur ; le code tapé en minuscules, avec des espaces ;
- la caméra coupée dans les quatre cas ; deux touchers de suite n'en ouvrent qu'une ;
- les dix réponses, et caméra refusée, occupée, absente, photo sans QR code, lecteur qui ne se charge pas ;
- hors ligne puis retour du réseau ; panne puis « Réessayer » ; réponse lente ; code incomplet ;
- clavier ouvert à 390, 360 et 320 points : le champ et « Vérifier » restent visibles ;
- cinq langues, à 320, 360, 390, 844 (téléphone couché), 1024 et 1280 points, texte à 100, 150 et 200 % : rien ne déborde, rien n'est coupé ;
- au clavier seul : Tab mène à « Scanner », Entrée ouvre la caméra et le foyer va sur la croix, Entrée ou Échap la ferme et le foyer revient sur « Scanner » ; le code tapé se vérifie par Entrée, le
  foyer va sur la réponse quand elle arrive, puis sur « Scanner » quand on recommence ;
- mouvement réduit, et sans JavaScript.

**Pas essayé : un vrai téléphone, Safari, une vraie lampe.** Aucune personne dont c'est la langue n'a relu l'arabe, l'anglais, l'espagnol ni le portugais.

## Après #1122 : le navigateur d'une messagerie (branche `claude/site-ecrans-animes`)

Une personne qui touche un lien dans WhatsApp ou Facebook arrive parfois dans un navigateur qui n'ouvre pas la caméra. Avec un code dans l'adresse, la page ne cherchait pas la caméra ;
après « Vérifier un autre document », « Scanner » ne disait rien et tournait sans fin (relecture de #1122, reproduit de trois façons). Maintenant la page cherche la caméra à chaque arrivée,
et mène à « Choisir une photo » et au code à écrire. Le message disait « Aucune caméra sur cet appareil », faux sur un téléphone qui en a une ; il dit « La caméra n'est pas disponible
ici », vrai partout, dans les cinq langues.

## Pour le prochain agent

- Tout est dans `site-public/page_verifier.py` : les textes, la mise en page, le script. Les commentaires restent dans le dépôt, la page servie n'en porte pas.
- Les QR codes montrés sont des tracés (`CODES_CARRES`) ; un essai les relit avec le lecteur de la page. Une langue de plus demande son tracé.
- Une réponse n'a qu'une phrase (`etats`). Ce qui y est entre crochets ne se dit que si le serveur le donne : un papier sans nom, ou sans date, garde une phrase juste.
- L'heure s'écrit par le modèle `moment` de chaque langue, le jour par le navigateur.
