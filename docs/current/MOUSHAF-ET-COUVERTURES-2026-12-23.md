# Le Moushaf, l'ouverture des livres et leurs couvertures : proposition du 23/12/2026

**Statut : proposition, montrée au directeur le 23/12 au soir. Rien n'est validé, rien n'est dans l'application.** Le pilote fait coder ; ce document dit quoi, où, et ce que l'essai prouve ou non.

## La demande du directeur, mot pour mot (23/12/2026, 20 h 50 UTC, avec une vidéo de son téléphone et une image)

« Je te signale que les supports doivent être en ligne illico : le coran du petit, les invocations quotidiennes, l'alphabet et le reste. Je profite pour te demander de refaire les couvertures de tous ces supports à commencer par le
Moushaf actuel, je veux des échantillons. Aussi le Moushaf toujours, améliorer ses fonctionnalités (table des sourates et son comportement, les signets, la recherche de mots/verset/sourates, etc.) pour la bibliothèque générale et
pour ce que le prof partage... Diminuer aussi les cliques pour l'ouverture des supports, normalement on clique sur une couverture et c'est ouvert. Dans la vidéo tu verras que c'est bien les fonctionnalités mais pas encore au top. À
toi de voir quoi et comment faire ? Pour les couvertures j'aime bien les polices زخرفة comme sur l'image. J'attends tes propositions. NB/ chaque support doit être disponible en version texte en plus d' être gamigier, sauf le Moushaf
complet »

## L'essai à toucher

https://claude.ai/artifact/KrnPe7hBs54ECK88657uKV (privé). Au format d'un téléphone, avec le vrai texte et la vraie mise en page de l'application (`web/livres`), et trois points de vue en haut : chez moi, l'enseignant, l'élève. Le code
est dans `outils/moushaf-essai/` ; `voir.cjs` le joue comme un doigt et photographie chaque écran.

## Ce que montre la vidéo, et ce que l'essai propose

| Aujourd'hui (vidéo du 23/12) | Proposé (dans l'essai) | Où, dans l'application |
| :--- | :--- | :--- |
| Trois touchers pour lire : la carte, la page « Document » et ses mots techniques, « Ouvrir le mushaf » | **On touche la couverture, le livre est ouvert**, à la dernière page lue. La page « Document » ne se montre plus à une famille ni à un enseignant | `features/tc_catalogue/detail_ressource_page.dart`, `rendu_ressource.dart`, `routes_tc_b.dart` |
| « Aller à » s'ouvre toujours sur Al-Fatiha ; la moitié haute est prise par des phrases d'aide | **S'ouvre sur la sourate en cours**, marquée « Vous êtes ici, page 3 ». Une ligne par sourate (nom, versets, page, nom arabe). Une réglette de juz à droite, qu'on fait glisser. Aucune phrase d'aide | `core/coran/sommaire_sourates.dart` (la seule table : lecteur **et** salle), `features/tc_mushaf/navigation_coran_feuille.dart` |
| La recherche de « قل هو الله أحد » ne trouve rien | **Un seul champ** : page, juz, `2:255`, « baqara 255 », nom de sourate, mots du Coran en arabe sans voyelles ou écrits comme on les entend. Les mots trouvés sont surlignés ; on touche, la page s'ouvre, le verset est allumé | `navigation_coran_feuille.dart` ; règles et essais ci-dessous |
| Le marque-page se pose sans laisser de trace | **Un ruban sur la page**, au-dessus de la première ligne, jamais sur le texte ; l'icône pleine ; trois noms au choix (Ma leçon, À réviser, Ma mémorisation) ; un onglet « Signets » avec le lieu et la date. Appui long sur un verset : signet sur ce verset | `preferences_mushaf.dart`, `vue_page_mushaf.dart`, `menu_verset_mushaf.dart` |
| Le titre se casse en trois lignes en « Lecture agrandie » | Une ligne pour la sourate, une petite ligne pour le juz et la page ; toucher la page cache les barres ; une réglette en bas pour tourner loin | `mushaf_page.dart` |
| En classe | **La même feuille** s'ouvre depuis « La classe voit … ». Toucher un verset l'allume chez tous. « Livres » en un toucher dans la barre. L'élève qui regarde ailleurs lit « La classe est page 604 » et « Revenir » | `features/salle_enseignant/panneau_enseignant.dart`, `partage_support.dart`, `features/salle_seance/panneau_bibliotheque_salle.dart` |
| Un seul document dans la bibliothèque | Les sept livres de la session des supports, chacun **Lire** ou **Jouer** ; en classe, toujours les pages à lire | session « Supports vivants » |

## La recherche : règles, et ce qui est prouvé

Le programme est dans `outils/moushaf-essai/chercher.js` (un seul fichier, sans dépendance), les essais dans `essai-recherche.cjs`. **212 façons d'écrire un nom de sourate sur 212** mettent la bonne sourate en tête (Yassine, Chouara, Bourouj,
al-Baqarah…) ; **60 phrases sur 61** mettent le bon verset en tête, en arabe et en lettres latines (« qoul houwa allah », « inna a3tayna », « rabbi zidni ilma »).

1. L'arabe se compare sans voyelles ni signes, avec trois écritures du mot : telle quelle, avec l'alif écrit (« مالك »), puis sans alif ni yâ.
2. Le latin se compare **au son** : chaque verset est écrit une fois comme il s'entend (l'article devant une lettre solaire, la hamza de liaison, les lettres d'ouverture « alif lam mim »), et la phrase tapée reçoit la même écriture.
3. Ordre : phrase exacte au début d'un verset, au début d'un mot, ailleurs ; puis les plus proches. Une phrase peut passer d'un verset au suivant. Sans résultat : une faute permise pour cinq lettres.
4. Tout se fait sur l'appareil, sans réseau et sans rien changer en base (le texte y est déjà). La liste d'attente se prépare par petites tranches, sinon l'écran se fige à la première lettre. L'index `verset.texte_recherche` de la base
   ne sait pas lire les lettres latines.

## Ce qu'il faut décider ou bâtir à part

- **Des signets qui suivent la personne sur tous ses appareils** : ils vivent aujourd'hui sur le téléphone seulement (50 au plus). Il faut une petite table en base. Sans elle, ne pas écrire qu'ils suivent la personne.
- **Un seul mot** : l'application dit « marque-page », le directeur dit « signet ». L'essai dit « signet ».
- Le verset allumé par l'enseignant passe par le même canal que la page partagée ; à vérifier dans la salle avec deux appareils.

## Les couvertures

Fabrique : `outils/couvertures/` (voir son `LISEZ-MOI.md`). Trois styles pour toute la collection. **Avis donné au directeur : « la reliure » pour les deux Corans, « le jardin » pour les six autres.** Il a répondu (vers 22 h UTC) : « c'est
bien mais tu dois ajouter une traduction pour chaque nom en petits caractères sauf si l'app est en arabe, là pas besoin. Utilise des couleurs différentes pour chaque livre. » **Fait dans les trois styles** : une couleur par livre, prise dans la
table des couvertures de l'application ; le violet reste au Coran. Il n'a pas encore choisi le style.

- **Une image par langue** (huit livres, cinq langues) : l'application doit choisir l'image selon la langue de la personne. C'est le seul code que ces couvertures demandent.
- **Format : 3 sur 4** (1500 sur 2000, webp, 2 Mo au plus). C'est le cadre exact de la bibliothèque (`VignetteRessource.rapport`) : une image plus haute y serait coupée en haut et en bas.
- L'application sait déjà montrer une image de couverture déposée avec un document ; il lui manque seulement le choix de la langue (ci-dessus).
- Jamais de page du Coran, de personne ni d'animal sur une couverture. Aucun logo sur celle du Coran.
- Les titres arabes sont ceux que propose la session des supports ; **le directeur doit les valider** avec le style, ainsi que leurs traductions.
- La police de son image ressemble à « خط الثلث المزخرف », partagée sur un forum sans licence écrite : elle n'est pas utilisée. Celle des couvertures, « Zakhrfa », vient du complexe du roi Fahd à Médine : usage, copie et diffusion libres,
  vente et modification interdites.

## La page de maquettes, à montrer au directeur (23/12, 22 h UTC)

https://claude.ai/artifact/QQLi96Ni3nwZV9itQMjUFc : le catalogue (élève, famille, enseignant ; téléphone et ordinateur), un livre à lire, le même en jeu, le livre partagé en classe, et quatre habillages de couvertures avec « Je choisis ce
style ». Son choix se lit dans le document `choix/couvertures` de cette page. Ce qui est vrai et ce qui est dessiné, et comment la refaire : `outils/maquettes-livres/LISEZ-MOI.md`.

## Pas encore vérifié

Un vrai téléphone ; une vraie salle avec deux appareils ; un écran d'ordinateur (l'essai garde le format du téléphone) ; la vitesse de la recherche sur un téléphone lent ; les grands textes à 200 %.
