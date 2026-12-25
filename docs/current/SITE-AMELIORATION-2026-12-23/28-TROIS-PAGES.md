# Trois pages de plus : les adultes, la durée, le poular

25/12/2026, sur l'accord du pilote. Trois réponses à des questions que les gens posent vraiment à Google (plan : fiche `25`, textes français relus par le pilote : fiche `27`, demande #1162).

| Page | Adresse | Ce qu'on y trouve |
| :--- | :--- | :--- |
| Apprendre le Coran à l'âge adulte | `/adultes` | Le chemin d'un adulte qui part de zéro, semaine par semaine ; sa classe ; ce qu'il faut savoir avant de s'inscrire ; son prix |
| Combien de temps faut-il pour apprendre à lire le Coran ? | `/articles/combien-de-temps-pour-lire-le-coran` | Un article signé par l'académie : les semaines de chaque étape, par âge, dans un tableau |
| Le Coran, expliqué en poular | `/poular` | Des cours expliqués en poular, et non une traduction du Coran ; quel mot toucher dans l'application |

Les trois existent dans les cinq langues, chacune écrite dans sa langue.

## D'abord, ce qui n'est pas prouvé

- **La page des adultes dit que l'application annonce une classe mixte avant l'envoi de la demande.** C'est vrai d'une classe déjà ouverte. Pour un horaire dont la classe n'est pas encore ouverte,
  l'application ne le dit pas encore : elle est corrigée d'abord, **les trois pages ne passent en ligne qu'après**.
- **Les durées sont prévues, pas constatées** ; les pages le disent. Les totaux sont décidés (14/10) ; la répartition entre les étapes est un arbitrage (12/11).
- « Poular, pulaar, peul, fulfulde : une même langue » n'a été relu par aucun enseignant.
- Personne dont c'est la langue n'a relu l'arabe, l'anglais, l'espagnol ni le portugais. Aucun vrai téléphone, pas de Safari.

## Ce qui bouge par rapport au site actuel

| Où | Aujourd'hui | Après | Pourquoi |
| :--- | :--- | :--- | :--- |
| Trois adresses | Rien | Les trois pages, dans les cinq langues | Accord du pilote, 25/12 |
| Accueil, « Toute la famille dans un seul compte » | Un lien | Un second lien, « Apprendre à l'âge adulte », sous la phrase « Et vous ? » | On arrive sur la page |
| Cours, « Enfants et adultes » | Aucun lien | « Apprendre à l'âge adulte » | De même |
| Cours, « Combien de temps pour les bases ? » | Aucun lien | « Combien de temps, étape par étape » | De même |
| Cours, « Trois séances par semaine » | Deux liens | Un troisième, « Le Coran, expliqué en poular » | De même |
| Articles | « Mon enfant est fatigué » en grand | Le nouvel article en grand, l'autre en carte, comme à chaque parution | Le plus récent d'abord |
| `rewayahacademy.com/adultes` et `/poular`, sans la langue | L'application répond qu'elle ne connaît pas l'adresse | La page, dans la langue du navigateur | Une adresse qu'on dit à voix haute (fiche `21`) |
| Le poular, en anglais et en arabe (Cours, et la fiche des tarifs) | « Pular (Fula) », « الفولانية (البولارية) » | « Pulaar (Fula) », « الفولانية (البولار) » | Le mot que l'application montre à celui qui s'inscrit |
| L'académie, en arabe : la phrase en grand | Interligne d'une langue latine | L'interligne des autres titres arabes : 11 points de haut de plus au téléphone, 25 à l'ordinateur | Sur deux lignes, comme sur la page des adultes, les lettres se touchaient |

Le menu, le pied de page et tout le reste ne bougent pas.

## Ce qui a changé dans les textes depuis la relecture du pilote

1. Adultes : « Selon l'horaire, une classe d'adultes peut réunir des hommes et des femmes : l'application vous le dit avant l'envoi de votre demande. » Le pilote proposait « avant votre choix » ;
   pour un horaire pas encore ouvert, l'application le dira plus tard, juste avant l'envoi.
2. Durée : « Qui manque une séance la rattrape seul », au lieu de « Une séance manquée se rattrape ». L'enseignant ne refait pas le cours ; la première phrase pouvait le laisser croire.
3. Poular : « Elle vous demande aussi une deuxième langue, si vous le voulez. Cette langue ne sert que si aucun enseignant n'est disponible en poular. » L'application pose vraiment cette question.
4. Durée : la dernière colonne du tableau s'appelle « Adultes », et l'article commence par « Un article de Rewayah Academy ».

## Ce qu'on y voit

![Les adultes, au téléphone, cinq langues](captures/trois-pages/1-adultes-telephone.webp)

![Le tableau des semaines, au téléphone, cinq langues](captures/trois-pages/2-tableau-telephone.webp)

![Le poular, au téléphone, cinq langues](captures/trois-pages/3-poular-telephone.webp)

![À l'ordinateur : les adultes, la durée, et le poular en arabe](captures/trois-pages/4-ordinateur.webp)

Quatre écrans de l'application, et leurs films (fiche `17`) : l'accueil d'un élève adulte, sa salle, la question du niveau, la langue des explications. Vrais écrans, prénoms inventés, aucun visage,
aucune page du Coran. Tournés sur l'application du 25/12, 10 h UTC.

## D'où viennent les nombres

- Prix, tailles de classe, minimum pour ouvrir : lus dans la base (`tarifs_publics()`), jamais écrits à la main.
- Semaines, dates limites, séances : `site-public/content/programme.json`, comparé au tableau 1 bis de `docs/current/pedagogie/REGLAGES.md`.
- Écrits en toutes lettres, donc comparés aux réglages par `site-public/tests/test_pages_recherche.py` : la durée d'une séance, la révision par semaine, les six heures et demie, le calcul « par
  cœur ». Le jour où l'un change, l'essai tombe et nomme la phrase.

## Ce qui a été essayé

- Toute la suite du site, avec la vraie base puis sans : 379 essais.
- Les trois pages dans les cinq langues, à 320, 360, 390 et 1280 de large : rien ne déborde, les âges du tableau ne se touchent pas.
- Les films dans la vraie page, en français, en arabe et en portugais, téléphone et ordinateur : ils jouent, un seul geste à la fois, s'arrêtent quand on passe ; 110 contrôles sur 110.

## Le jour de la mise en ligne

Mettre la date de l'article au jour même, dans les cinq fichiers `content/pages*.json` (`date`) : elle se lit sous le titre et Google la lit aussi.
