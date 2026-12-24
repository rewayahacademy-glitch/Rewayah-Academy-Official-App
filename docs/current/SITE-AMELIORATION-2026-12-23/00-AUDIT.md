# Le site public, vu par une famille qui hésite (23/12/2026)

Demande du directeur, 23/12/2026 : « Je veux juste qu'il l'améliore, qu'il voie ce qu'il peut améliorer à 100 %. Par exemple, actuellement,
les images sont pas bonnes. […] il y a certains textes, c'est difficile de les lire. Et le copywriting aussi, tout. »

**Comment j'ai regardé.** Le site construit en local (`main`, `1a0cddfc`), capturé avec ses vraies polices : les pages françaises à 390 et à 1440 (sauf
celle de la désinscription) ; en arabe et en anglais, les pages principales ; en espagnol et en portugais, la structure et les textes de l'accueil seulement. Le site en ligne, lu sans rien y
changer. Lighthouse au profil téléphone, axe sur 14 pages. Cinq académies concurrentes regardées. **Pas regardé** : un vrai téléphone, la Search Console,
le tableau de bord de Vercel (refusé).

Chaque ligne est un défaut. L'ordre est celui de la gravité pour une famille qui hésite. « Lot » renvoie au plan, en bas.

## A. Ce qui fait douter ou partir

| N° | Ce que la famille vit | Preuve | Lot |
| :-- | :--- | :--- | :-- |
| A1 | **Les mots se touchent.** Dans tout le texte courant (français, anglais, espagnol, portugais), l'espace entre deux mots vaut 0,17 fois la taille des lettres ; la police des titres en laisse 0,25. On lit « Unjour », « parmois ». C'est la première cause des textes difficiles à lire. | `captures/02-mots-colles.jpg`, mesuré dans le navigateur | 1 |
| A2 | **Le même dessin partout.** 38 images découpées dans une douzaine de rendus, presque tous la même porte violette en forme de livre. On la voit sur 20 des 23 pages illustrées, pages juridiques comprises. Une seule image montre un ordinateur : rien ne dit « cours en ligne ». Les découpes laissent des contours sombres, et les visages ont des yeux, contre la règle M-32. | `captures/01-meme-porte-partout.jpg` | 2 |
| A3 | **Le site ne ressemble pas à nos publications.** Une famille qui vient de Facebook quitte le style Silhouette (validé le 04/11) et arrive dans un autre univers. | `captures/11-nos-publications-et-le-site.jpg` | 2 |
| A4 | **L'anglais dit l'inverse.** L'accueil anglais annonce au parent : « You can no longer keep up the pace on your own » (vous n'arrivez plus à suivre). | `captures/06-anglais-contresens.jpg` | 1 |
| A5 | **La phrase du paiement passe sur le tapis violet**, en gris. En arabe, une ligne entière est illisible. | `captures/03-texte-sur-le-tapis.jpg` | 1 |
| A6 | **Des titres pâlissent** quand on descend, comme s'ils étaient désactivés. L'effet vient d'une demande du directeur (04/11 : « plus elle s'éloigne d'un élément, plus celui-ci s'atténue », « mais lisible ») : on garde l'effet, on relève le plancher. | `captures/04-titres-qui-palissent.jpg` | 1 |
| A7 | **Les titres arabes sont dans une police d'ornement** (koufi), dure à lire : « نحفظ » s'y lit presque « نغفظ ». Précision du 23/12 : elle avait été étendue aux titres après une remarque du directeur (06/11 : « la police originale est moche dans tous les textes qui sont gros »). On ne revient donc pas à la police d'interface : on prend le naskh des affiches qu'il a validées le 29/11. | `captures/05-titres-arabes-koufi.jpg` | 1 |
| A8 | **Une promesse fausse.** L'accueil et la description de la page Tarifs dans Google annoncent « le paiement d'avance ». Il n'est plus ouvert depuis le 18/12 (H22). Le simulateur garde un menu « Paiement » à un seul choix. L'accueil arabe parle encore de taxes. | `captures/12-menu-a-un-seul-choix.jpg` ; `pages.json` lignes 125 et 409 | 1 |
| A9 | **« Des centaines d'enseignants »**, au présent (Cours, Académie) : l'application ne le confirme pas, ce sont surtout des candidatures. Formule proposée, vraie et plus forte : « choisis parmi des centaines de candidatures ». | lecture de la base, chiffres donnés au pilote seulement | 1 |
| A10 | **On ne voit jamais l'application** où l'on demande de s'inscrire et de payer. | aucune capture de l'application dans tout le site | 3 |
| A11 | **Le prix ne dit pas de quels dollars il s'agit** là où on le lit. « 55 $ » se lit en dollars canadiens au Canada. « Dollars américains » n'apparaît qu'en bas de la page Tarifs. | `pages.json`, accueil et Tarifs | 1 |
| A12 | **Le meilleur argument de prix manque** : 13 séances par mois, soit 4,23 $ la séance d'une heure (5 $ pour 1 h 30 chez l'adulte). La décision des tarifs demandait ce prix par séance. | `tarifs.json`, `prix_seance_mineur` | 3 |
| A13 | **Les vrais avis arrivent trop tard.** Cinq avis publiés, 4,6 sur 5 : sur l'accueil, ils viennent après le prix et les fondateurs, sans leur moyenne. | accueil en ligne | 3 |
| A14 | **Combien de temps, et pour arriver où ?** Le site répète « une date limite » sans jamais donner la durée. Elle est pourtant décidée : 37 semaines prévues à 6-9 ans, 28 à 10-13 ans, 24 à 14-17 ans, 15 pour un adulte. | `pedagogie/REGLAGES.md` | 3 |

## B. Ce qui fatigue ou refroidit

| N° | Défaut | Preuve | Lot |
| :-- | :--- | :--- | :-- |
| B1 | Le texte parle comme une administration : « la direction compose la classe », « tuteur adulte autorisé », « à savoir avant de commander », « en matière secondaire ». La phrase des 14 jours revient trois fois sur l'accueil, trois sur Tarifs, trois sur Cours ; la règle de l'observation, trois fois sur l'accueil. | comptage sur les pages construites | 3 |
| B2 | Mise en page : une condition sur neuf lignes dans une colonne étroite ; un paragraphe juridique en très gros sur Tarifs ; de grands vides sur ordinateur. | `captures/08`, `captures/09` | 1, 3 |
| B3 | L'anglais, l'arabe, l'espagnol et le portugais suivent le français mot à mot (« An appointed teacher », « The management forms the class »). La règle 11 demande qu'ils soient écrits. | `pages.en.json`, `ui.en.json` | 4 |
| B4 | Le fil violet longe le texte à 8 px sur téléphone, et traverse la page entre les sections. | captures à 390 | 1 |
| B5 | Une question avant de payer ? WhatsApp n'est que sur Contact, et rien n'y mène depuis Tarifs ou l'accueil. | `pages.json` | 3 |
| B6 | Sur l'accueil arabe, au téléphone, l'image du haut coupe la mère. | capture 390 | 2 |

## C. Être trouvé

| N° | Défaut | Preuve | Lot |
| :-- | :--- | :--- | :-- |
| C1 | **Google montre l'accueil en anglais à une famille française** qui cherche « Rewayah Academy » : l'adresse `rewayahacademy.com` mène à une page qui choisit la langue par un script, et le robot de Google, réglé en anglais, a retenu l'anglais. | recherche Google France du 23/12 | 5 |
| C2 | Le partage sur WhatsApp ou Facebook montre la même image, en français, pour les cinq langues et toutes les pages. | `captures/10` | 5 |
| C3 | Aucune page ne répond aux recherches précises : cours pour adultes, pour femmes, en poular ou en malinké, apprendre à lire l'arabe, prix d'un cours. Quatre articles, aucun depuis le 13/11. | plan du site | 6 |
| C4 | Titres faibles (« À propos de Rewayah Academy »). Adresses en français pour les autres langues (`/en/comment-ca-marche`). | extraction des titres et des adresses | 5 |
| C5 | Les données pour les moteurs ne disent ni les cours, ni les prix, ni les fondateurs, ni les réseaux officiels. | code des pages | 5 |
| C6 | Presque aucun autre site ne parle de nous ; TikTok et X ne sont pas liés. | recherche Google | 7 |

## D. Technique

| N° | Défaut | Mesure | Lot |
| :-- | :--- | :--- | :-- |
| D1 | Vitesse au téléphone : bonne. Mes premières mesures (accueil 91, arabe 90, article 88) étaient faussées par une machine chargée ; refaites au calme, sur la même version : accueil 96, arabe 99 (image principale à 2,0 s). L'article reste à remesurer. | Lighthouse, profil téléphone, site servi en local | 2, 5 |
| D2 | La feuille de style pèse 61 Ko compressée, 81 % ne sert pas à la page, et elle bloque l'affichage. | Lighthouse | 5 |
| D3 | Accessibilité : un seul défaut, le nom du bouton de langue pour les lecteurs d'écran. | axe, 14 pages | 1 |
| D4 | Rien ne mesure l'audience : on ignore où les familles s'arrêtent. | Vercel : « Web Analytics is not enabled » | décision |

## Ce qui est bon, et que je ne touche pas

La sobriété, les couleurs de la marque, le logo, les photos des fondateurs, le simulateur de prix (il lit les vrais prix), les articles et leurs
sources, la page des avis et sa règle (jamais modifiés), l'absence de cookies. Face aux cinq concurrents regardés, le site est le plus soigné. Ils font mieux
sur trois points : ils montrent un enfant devant son cours, leurs avis dès le haut de page, et WhatsApp à portée de main.

## Le plan, dans l'ordre

1. **Lire sans effort, ne rien promettre de faux** : A1, A4 à A9, A11, B2 (colonne et pavé), B4, D3.
2. **Les images** : les rendus 3D laissent la place au style Silhouette, déjà validé, dessiné en vectoriel, sans visage.
3. **Convaincre** : textes de l'accueil, de Cours, de Familles et de Tarifs ; vraies captures de l'application ; avis plus haut ; durée et prix par séance.
4. **L'arabe et l'anglais écrits dans leur langue**, puis l'espagnol et le portugais.
5. **Être trouvé et bien partagé** : adresse d'entrée, images de partage, données, titres, vitesse.
6. **De nouvelles pages** pour les recherches des familles, sans remplissage.
7. **Présence extérieure** : une liste d'actions prêtes, que le pilote décide.

## Dit au pilote, hors de ma zone

- Une publication épinglée (« Comment ça marche ? ») dit encore « Rien n'est facturé avant son ouverture » : c'est faux depuis le 22/12.
- Vercel répond par moments « contrôle de sécurité » à une lecture automatique du site, une fois sur deux depuis ma machine. Je n'ai pas la preuve
  que Google ou une famille le voie ; la Search Console le dirait.
- L'offre gratuite de Vercel est réservée à un usage non commercial : à vérifier, le site vend des cours.
