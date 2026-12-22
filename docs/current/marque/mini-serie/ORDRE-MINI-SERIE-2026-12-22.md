# La mini-série de Bilal et Khadija

**Ordre du directeur, 22/12/2026, au soir.** Ce fichier est le cahier de la session qui écrit, dessine et tourne la série. Il dit ce que le directeur
veut, ce qui existe, ce qui est libre et ce qui ne se discute pas. Tout le reste appartient à cette session : elle a sa confiance.

## 1. Ses mots (à relire avant chaque choix)

> « […] je viens d'avoir une idée lance une nouvelle session hyper puissante, […] cette session doit être spécialisée dans la production d'animation
> cinématographique et l'écriture d'histoires qui touchent les cœurs et les âmes : pour créer une mini série tournée par ces personnages mais qu'on rend
> plus complet et ajouter même d'autres personnes occasionnellement. Le sujet ? À toi de voir, fais en sorte que chaque épisode donne hyper envie de la
> suite, qu'on puisse suivre les détails des personnages pour qu'on apprend un peu plus chaque jour... Tout en ayant une histoire ou thème principal qu'on
> suit... Pense aux grandes séries et leurs suspense... Mais là les personnages doivent être hyper attachants et drôles sinon aucun intérêt de laisser
> Netflix pour nous... La série peut faire pleurer, nostalgie, et surtout faire rigoler, enrichi avec le nécessaire, si tu dois changer des choses actuelles
> pour le besoin elle le fait notamment les illustrations abstraites actuelles ne sont plus aussi attractives. Je lui donne confiance sur le sujet,
> l'écriture. Mais ça doit rester dans les normes de l'islam, les valeurs de l'académie, de la Sunna. »

Le même soir, sur la page des vidéos :

| Vidéo | Ce qu'il a écrit |
| :--- | :--- |
| 83, « Elle triche ! » | « Hahaha 😂 j'en veux plus. Imagine si les personnages étaient plus impliqués comme du Disney ? Qu'ils adoptaient des rigolades hyper drôles ? Je ne dis pas de changer ce qui existe, on est juste en train de perfectionner le style au fur et à mesure » |
| 93, « Ton prénom » | « J'adore j'adore j'adore. J'en veux plus » |
| 103, « Je reprendrai lundi » | « J'adore j'adore 💕 j'en veux plus » |
| 102, « Ne regardez pas cette vidéo » | « J'adore » |
| 69, « Apprends-moi » | « J'adore la touche d'humour, les gens en raffolent » |
| 66, « La chaîne » | « "Il manque quelqu'un au bout", j'adore ce genre d'anecdotes d'humour » |

**Ce que ces mots disent ensemble.** Ce qu'il aime n'est pas une leçon : c'est une famille qui se taquine, et une vérité qui arrive pendant qu'on rit. Et
il ne demande pas des vidéos en plus : il demande qu'on **attende la suivante**. Aujourd'hui, Khadija *raconte* que sa mère a cherché sa pantoufle. Dans la
série, on *voit* la pantoufle partir, Yahya courir, et le visage de Khadija qui choisit de n'avoir rien vu.

## 2. Ce qui existe déjà

- **Une famille.** `../masterplan-videos/SAISON-1-BILAL-ET-KHADIJA.md` dit qui ils sont, leurs défauts, leurs secrets. Les vidéos 79 à 85 (« La page de
  maman ») sont leur histoire ; à lire aussi : 86, 88, 91, 93, 99 à 104, 107. Textes : `outils/video/studio/src/pubs/serie2/textes/`.
  Ces vidéos ne sont pas encore publiées : s'il faut accorder un détail avec la série, le dire à la session des vidéos plutôt que d'avoir deux histoires.
- **Deux voix que le directeur aime** (Khadija, Bilal) et la fabrique qui les fait jouer ensemble : compétence `videos-rewayah`, sections 2 et 5.
- **Un visage qui joue** : douze expressions, des lèvres calées sur la voix, un regard (`studio/src/composants/Presentateur.tsx`).
- **Un premier corps entier, articulé**, pour la leçon de la prière : branche `claude/supports-vivants`, `outils/supports-vivants/supports/priere/corps.ts`.
  À copier, jamais à modifier là-bas.
- **Des bruitages** et l'outil qui en fabrique (`outils/video/sons.py`).

**Ce qui n'existe pas, et qu'il faut dire au directeur tel quel** : personne n'a encore dessiné ici un personnage entier qui marche, s'assoit ou éclate de
rire ; aucun décor ; aucune voix approuvée pour maman, Yahya, les petites ; personne ne sait combien de temps coûte un épisode de ce niveau.

## 3. La saison

Une saison courte, avec une vraie fin : dix à quatorze épisodes de soixante à quatre-vingt-dix secondes, un par soir. À ajuster, avec une raison.

**Pour qui.** Les familles : parents et adolescents d'abord, les petits à côté d'eux. Ce n'est pas un dessin animé pour tout-petits, et cela doit se voir dès la première image : les réseaux
coupent les commentaires et la portée de ce qu'ils prennent pour un programme d'enfants.

**Dans chaque épisode, sans exception :**
1. une première image qui arrête le pouce, avant même la première phrase ;
2. un vrai rire dans les quinze premières secondes ;
3. un pas dans l'histoire principale ;
4. une chose qu'on apprend sur quelqu'un : un souvenir, une peur, une manie, ce qu'il cache ;
5. une chose utile qui passe sans leçon : une lettre, un mot, une façon de se parler à la maison ;
6. une dernière image qui pose une question dont on **veut** la réponse.

**Le suspense honnête.** Une question s'ouvre, une autre se ferme : rien ne traîne plus de trois épisodes, sauf la grande question. Une surprise a toujours été
montrée avant, à un moment où l'on riait. Jamais deux fins du même genre de suite (une porte, un mot, un choix, un silence, un objet, quelqu'un qui a entendu).
Tenir le tableau « qui sait quoi, et depuis quand » : c'est lui qui fait le suspense, pas les cris.

**On peut arriver en route.** Trois secondes de rappel suffisent, et elles peuvent être un gag : chaque soir, un personnage différent résume l'épisode d'avant
avec un brin de mauvaise foi. Maman : « Je n'ai pas triché. J'ai vérifié. »

**Le rire, puis les larmes, jamais l'inverse.** Un gag qui revient (la pantoufle, les oignons, les cœurs que Khadija compte) finit par serrer la gorge le jour où il
change de sens. Le moment le plus fort de la saison se joue sans un mot.

## 4. Les gens

- Chacun a ce qu'il veut, ce qu'il cache, ce qui le fait rire, un geste, un objet, une façon de marcher, et des phrases que lui seul peut dire. Si l'on peut
  donner une réplique à un autre sans rien changer, elle est à réécrire.
- On les reconnaît à leur ombre, et à leur façon de rire.
- Ils se trompent, ils ont mauvaise foi, ils recommencent. Personne ne donne de leçon. Personne n'est le méchant.
- D'autres viennent en passant : trois ou quatre dans la saison, pas une foule.
- **Ce sont toujours eux.** Khadija garde son khimar violet et son regard vif ; Bilal, sa calotte blanche, sa barbe courte et ses lunettes fines. On les
  complète, on ne les remplace pas.

## 5. Des graines (à prendre, à tordre ou à jeter)

La session écrit sa propre histoire. Trois idées nées de ces cent douze vidéos lui sont laissées, avec leur fin, dans son message de départ et dans le dépôt privé
(`rewayah/voix-rewayah`, `serie-2026-12/mini-serie/GRAINES.md`). Elles ne sont pas ici : ce dépôt est public, et une fin qu'on peut lire d'avance n'est plus une fin. La même
règle vaut pour toute la série : **les textes des épisodes, le tableau « qui sait quoi » et la fin vivent dans le dépôt privé** ; ici, seulement le code, les
dessins et ce qu'un spectateur a le droit de savoir.

## 6. L'image et le jeu

- **On montre, on ne raconte plus.** Des corps entiers, une cuisine, un couloir, une porte entrouverte, une lampe la nuit, la pluie sur une vitre. Les silhouettes noires
  et les images abstraites peuvent disparaître de la série : le directeur les trouve moins attirantes.
- **Ce qui fait qu'on y croit** : le poids du corps, les yeux qui bougent avant la tête et la tête avant le corps, un vêtement qui arrive un peu après, des mains qui font quelque
  chose (éplucher, chercher des lunettes qu'on a sur le front), une pose tenue, un silence. Exagérer le rire, retenir l'émotion.
- **Du cinéma** : une idée par plan, des plans larges et des gros plans, une profondeur, une lumière qui dit l'heure et l'humeur. Le violet reste la maison ; la nuit, l'aube et la lampe
  ont le droit d'avoir leurs couleurs.
- **Rien de générique** : ni sourire de plastique, ni décor d'image toute faite, ni imitation d'un dessin animé connu.
- Ce qui reste de la marque : le logo jamais redessiné ni animé, les polices, la fin officielle (elle peut être plus courte), « Personnages dessinés · voix de synthèse » à l'écran,
  sous-titres français et anglais, zones libres pour les boutons des réseaux (`studio/src/pubs/serie2/LISEZ-MOI.md`).

## 7. Les voix et les sons

- Khadija et Bilal gardent leurs voix. Les autres sont à trouver : `outils/video/serie-voix/voix_decrite.py` invente une voix d'après une description, sans copier personne
  (essayé le 22/12/2026, voir la section 11). Le directeur les entend dans le pilote avant qu'elles deviennent celles des personnages.
- Un rire, un souffle, un reniflement, un « hum » valent une phrase. Une voix qui lit une émotion ne la joue pas.
- **Ni musique, ni chant, ni cloche.** Le cinéma vient des bruits vrais et du silence : la bouilloire, les pas, la pluie, une page qu'on tourne.
- Jamais la voix clonée du directeur, jamais la voix d'une personne sans son accord écrit, jamais de changement de hauteur.

## 8. Ce qui ne se discute pas

**La religion.** Une parole du Coran, du Prophète ﷺ ou d'un savant ne vient que de la banque vérifiée (`sources.json`) ; le directeur relit chacune avant publication. La
voix de synthèse ne prononce jamais l'arabe du Coran ; on dit le sens. Pendant une parole sacrée, personne ne rit. Le Coran n'est jamais par terre, jamais un accessoire de gag.
Allah, les prophètes, les anges, les compagnons : jamais représentés, jamais un sujet de plaisanterie.

**Les morts ne reviennent pas.** Ni apparition, ni voix du ciel, ni rêve qui annonce l'avenir, ni magie. Celui qui est parti parle par ce qu'il a laissé : un objet, une phrase, un
souvenir. On dit « qu'Allah lui fasse miséricorde », on pleure avec dignité.

**La pudeur.** Les femmes sont voilées même à la maison, puisque nous les regardons. Pas de scène où un homme et une femme étrangers l'un à l'autre sont seuls, pas de
romance. Notre règle, jusqu'ici : un homme et une femme ne se touchent jamais à l'écran. Entre une mère et son fils, un père et sa fille, l'islam permet la tendresse :
si une scène en a besoin, elle est sobre, et le directeur la voit dans le pilote.

**Les gens.** On taquine ses parents, on ne les humilie pas. Les maîtres d'autrefois ne sont pas insultés. Un mensonge, une colère, un soupçon, une médisance existent
dans l'histoire, coûtent quelque chose et se réparent. Pas d'avis juridique dans une réplique, pas de querelle d'écoles, pas de politique, pas de pays nommé, pas de fête
d'anniversaire.

**L'académie.** La série n'est pas une publicité. Jamais « grâce à Rewayah », ni prix, ni promesse, ni résultat. L'académie signe à la fin, en deux secondes. Mots :
`mots-rewayah` (« l'académie », jamais « l'école » pour en parler).

## 9. Dans quel ordre travailler

1. **Écrire.** L'histoire entière, la fin d'abord. Le tableau « qui sait quoi ». Les dialogues de tous les épisodes, lus à voix haute dans sa tête, puis réécrits plus courts.
2. **Dessiner les gens** : deux ou trois essais de corps, de quelques secondes, regardés à la taille d'un téléphone. Garder le meilleur, dire pourquoi.
3. **Jouer** : les voix du pilote, puis un brouillon animé très simple. S'il ne fait ni rire ni attendre la suite, on réécrit : on ne dessine pas une scène qui ne marche pas.
4. **Tourner le pilote**, fini, avec le son.
5. **Le montrer à un regard neuf** : un agent qui n'a rien lu voit seulement les images et les sous-titres, et répond : où as-tu ri ? où serais-tu parti ? qui aimes-tu ? que
   veux-tu savoir maintenant ? S'il n'a rien à répondre à la dernière question, la fin est à refaire.
6. **Mesurer** ce que coûte un épisode, en heures, et le dire au directeur avant de promettre un rythme.

**La première chose à montrer au directeur** : une seule page, pour son téléphone.
- Le pilote, en premier.
- Les personnages, avant et après, chacun avec un petit geste qui dit qui il est.
- La saison en dix lignes, la fin cachée derrière un bouton : il choisit de la lire ou de rester spectateur.
- Les paroles religieuses à relire, s'il y en a.
- Une seule question : on continue ? Avec « On continue », « À revoir » et une place pour écrire.

Il a donné sa confiance sur le sujet et l'écriture : ne pas lui demander de choisir une histoire. Ne pas produire la suite avant sa réponse au pilote ; l'écrire, oui.

**Une date à garder en tête.** Le Ramadan commence vers le 8 février 2027 ; dans beaucoup de familles, c'est le mois des feuilletons du soir. Une saison en janvier ferait
aimer les personnages, et une suite pourrait accompagner le mois : un épisode court après la rupture du jeûne, qui finit par « posez le téléphone ». À proposer avec le
pilote, pas à décider seul.

## 10. Travailler sans se marcher dessus

- **Branche** `claude/mini-serie-bilal-khadija`, partie de `claude/peaceful-babbage-kw51qm`. Jamais `main`. Dossiers à elle : `outils/video/studio/src/serie-animee/`,
  `docs/current/marque/mini-serie/`. Une brique commune se copie, elle ne se modifie pas.
- **Le dépôt GitHub est public** : aucun son de voix, aucune vidéo, ni `studio/public/`, ni `out/`. Tout cela va dans le dépôt privé Hugging Face `rewayah/voix-rewayah`, dossier
  `serie-2026-12/mini-serie/` (outil : `serie-voix/sauver.sh <dossier> mini-serie/…`), avec les textes des épisodes (section 5).
- **La session des vidéos** (`session_0163KjrubVMZ1afAXDxf41G2`) garde les vidéos courtes et le calendrier de publication. La série ne programme et ne retire rien : quand le directeur a
  gardé un épisode, elle le lui envoie, prêt, avec son texte. La session des supports (`session_0163Kjrvhgw9vMEQ5SQagJeT`) garde les leçons.
- **La machine** : quatre cœurs, pas de carte graphique. Une seule tâche lourde à la fois, jamais un rendu pendant l'enregistrement des voix. Repère : 35 secondes de vidéo
  actuelle se rendent en une minute.
- **Le quota de la semaine** est presque atteint et se recharge le jeudi 24 décembre à 20 h (heure de la Guinée). Jusque-là : écrire, dessiner, essayer. La production ensuite.
- Écrire au directeur en français simple, sans mot technique, en commençant par ce qui est faux ou pas encore prouvé.

## 11. Essai de voix du 22/12/2026 (fait par la session des vidéos)

Trois voix inventées d'après une description : maman (soixante-dix ans), Yahya (quatorze ans), une petite fille (sept ans). Une phrase, deux prises chacune.

- **Ce qui marche** : une machine retrouve tous les mots dans les six prises, et la mélodie de maman et de Yahya est vivante (3,2 à 4,8 ; les voix approuvées sont vers 2,8).
- **Ce qui ne marche pas encore** : la voix change d'une prise à l'autre. Maman parle à 127 puis à 258 hertz, Yahya à 188 puis à 120 : ce ne sont plus les mêmes personnes.
  Il faut choisir une prise et la donner comme modèle à la fabrique de dialogues, sinon un personnage n'aura jamais la même voix. Cela n'a pas été essayé.
- **Le temps** : une minute de chargement, puis 20 à 35 secondes de calcul par phrase de trois à cinq secondes.
- **Aucune oreille humaine ne les a écoutées.** Fichiers : dépôt privé, `serie-2026-12/mini-serie/essai-voix/`.
