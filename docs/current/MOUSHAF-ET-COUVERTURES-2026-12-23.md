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

**Le style est choisi : « Le jardin »** (le directeur, sur la page de maquettes, 23/12, 22 h 00 UTC). Juste avant, il avait demandé, relayé par le pilote : « c'est bien mais tu dois ajouter une traduction pour chaque nom en petits caractères sauf si l'app est
en arabe, là pas besoin. Utilise des couleurs différentes pour chaque livre. » Puis, à 22 h 05 : « Pour le style que j'ai choisi pour les couvertures il faut juste augmenter un peu la lisibilité des noms. » **Tout est fait.**

- **Les six images : `outils/couvertures/images/`** (1500 sur 2000, webp, 146 à 182 Ko), une par livre (« Apprendre à lire » réunit les trois livres de lecture : décision du pilote, 22 h 21), la même dans toutes les langues et dans les deux thèmes. Chacune garde une bande vide sous le titre arabe.
- **Le nom traduit est un texte que l'application pose dans cette bande** (décision du pilote) : la place, la taille, la couleur, les mots et les cas où il ne faut pas le poser sont dans `outils/couvertures/POUR-L-APPLICATION.md`. C'est le seul code
  que ces couvertures demandent ; l'application sait déjà montrer une image déposée avec un document.
- **Une couleur par livre**, prise dans la table des couvertures de l'application. Le violet reste au Coran : profond pour le Coran complet, clair pour les grands mots.
- Format 3 sur 4, le cadre exact de la bibliothèque (`VignetteRessource.rapport`) : une image plus haute y serait coupée en haut et en bas.
- Jamais de page du Coran, de personne ni d'animal sur une couverture. Aucun logo sur celle du Coran.
- **Les six noms sont approuvés par le directeur**, un par un, sans remarque, le 23/12/2026 à 23 h 19 UTC (collection `noms` de la page de maquettes) : titre arabe, français, anglais, espagnol, portugais et petite ligne arabe. **Ne plus les redemander.** Aucune personne
  qui parle espagnol ou portugais ne les a relus.
- **Choix fermés, à rendre dans l'application** (pilote, 23/12, 23 h 31 ; le directeur : « tout ce qui est confirmé comme choix doit être rendu ») : couvertures « Le jardin », six livres ; pages intérieures en bandes pour le Coran, en tableau pour les lettres, en bandes avec
  un encadré pour les invocations (la session Supports refait les livres). Plus aucune maquette sans ordre du pilote.
- La police de son image ressemble à « خط الثلث المزخرف », partagée sur un forum sans licence écrite : elle n'est pas utilisée. Celle des couvertures, « Zakhrfa », vient du complexe du roi Fahd à Médine : usage, copie et diffusion libres,
  vente et modification interdites.
- Pour refaire une image : `outils/couvertures/LISEZ-MOI.md`.

## La page de maquettes

https://claude.ai/artifact/QQLi96Ni3nwZV9itQMjUFc : le catalogue avec les nouvelles couvertures (élève, famille, enseignant ; téléphone et ordinateur), une couverture dans les cinq langues, un livre à lire, le même en jeu, le livre partagé
en classe. Ce qui est vrai et ce qui est dessiné, et comment la refaire : `outils/maquettes-livres/LISEZ-MOI.md`. **Depuis le 24/12, 0 h 22 UTC, elle montre les pages définitives** (lettres en tableau, Coran et invocations en bandes) et les noms approuvés
partout ; ce sont les images données à la fabrique du film des parents. Les invocations sont écrites en Uthman Taha Naskh, jamais avec la
police du Mushaf, qui enlève les deux points du ي final (« الَّذِي ») : corrigé par la session Supports le 24/12, 1 h 16 UTC (`08bc07d7a`), images reprises ici.

## Pas encore vérifié

Un vrai téléphone ; une vraie salle avec deux appareils ; un écran d'ordinateur (l'essai garde le format du téléphone) ; la vitesse de la recherche sur un téléphone lent ; les grands textes à 200 %.
