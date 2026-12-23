# Les supports vivants : Sayyid Bilal et Sayyida Khadija apprennent à lire à nos élèves

**Ordre du directeur, 22/12/2026.** Ce fichier est le cahier de la session chargée des supports. Il complète le plan du 18/12 (`LIRE-D-ABORD.md`,
branche `claude/keen-thompson-xqu4kj`, PR 1027, pas encore fusionnée), il ne le remplace pas.

## 1. Les mots du directeur (à relire avant chaque choix)

22/12/2026 :
> « Dans certaines vidéos, je pense 2 ou 3, je t'ai dit de transférer le style à la session qui s'occupe de support. […] on doit intégrer le support
> à partager dans les salles et ce que les élèves vont utiliser pour réviser et pour se rattraper. Donc la manière dont tu expliques dans certaines de ces
> vidéos, ça peut aider les gens pour les rattrapages, les révisions. Les 2 personnages qui expliquent comment lire les phrases, les lettres, mais sans
> prononcer en arabe qui n'est pas évident pour les robots IA. […] Tu lui dis d'exploiter, pas de siffler à 100 %. Il doit exploiter. Tu lui donnes un ordre
> d'exploiter et d'être […] plus créatif, car ça doit être plus créatif que nos vidéos actuelles qui vont être publiées, parce que ça doit être pédagogique
> aussi. Donc les voix, les animations, les interactions et comment ils expliquent. Oui, là aussi il faut garder de l'humour, s'adapter aux jeunes, aux
> adultes, aux enfants, ainsi de suite. »

Ses notes sur les vidéos : v37 « À exploiter aussi loin que possible. Propose ce style (améliorable et adaptable) à une session qui s'occupe déjà des
supports de l'académie » ; v38 « À exploiter à fond, surtout pour la session des supports intégrés » ; v36 « J'adooore, j'espère que y'en a plein qui sont
plus inspirées que ça » ; v28 « Sujet à exploiter, problème réel avec nos élèves actuels » ; v02 « à exploiter pour plus de vidéos et illustrer davantage
comme le chien et le cœur » ; v08 « Exploiter ».

18/12/2026 (l'ancienne session `session_0163KjrxjWdbWRFvKVovSidS`, à lire en entier) : un Coran de l'enfant en très grandes lignes, l'alphabet, la salat et
les invocations quotidiennes, illustrés ; lisibles sur tout appareil, pour tous, légers ; le son pour que l'absent « lise et écoute en même temps » ;
« partagés en direct dans la salle comme on partage actuellement le Coran. Ça veut dire pas à travers le flux vidéo, mais à travers du code » ;
« penser à comment on va découper ces supports en petites leçons […] au micro-learning » ; « ne m'écris rien dans une page adaptée à une IA. Moi, je suis une
personne. »

## 2. Ce qu'on attend

Des **petites leçons vivantes** où les deux personnages apprennent à lire : une lettre, une voyelle, un mot, un bout de phrase. Une seule notion par leçon.
Trois usages pour la même leçon : **montrée en classe** par l'enseignant, **révisée** à la maison, **rattrapée** seul après une absence.

Ce qui les rend meilleures que les vidéos publiées : une vidéo se regarde, une leçon **se fait**. Des pistes à dépasser, pas à cocher :
- l'élève répond (« À toi ! »), et les personnages réagissent à sa réponse, juste ou non, sans jamais se moquer de lui ;
- Khadija ou Bilal se trompe exprès, et c'est l'élève qui corrige ;
- on touche la lettre, on la trace du doigt, on trie, on cherche l'intruse, on la retrouve dans une vraie ligne du Coran ;
- la leçon s'ouvre par une question sur la précédente, et finit par une chose que l'élève sait faire maintenant ;
- la bouche et la langue se dessinent pour montrer d'où sort une lettre, puisque la voix de synthèse ne la dit pas ;
- une petite histoire court de leçon en leçon : on revient pour eux.

**Trois tons, un seul contenu** : l'enfant (6 à 9, 10 à 13 ans) joue ; l'adolescent (14 à 17) est mis au défi, jamais traité en bébé ; l'adulte est respecté,
on va droit au but et on relie à sa prière. L'humour reste chez les trois.

## 3. Ce qui ne se discute pas

1. **La voix de synthèse ne prononce jamais l'arabe** : ni verset, ni invocation, ni une lettre qui n'existe pas en français (ح خ ع غ ق ص ض ط ظ ث ذ ه…).
   Elle peut dire un son que le français possède déjà (b, m, ba, bab : voir v36). Le vrai son vient d'une voix humaine : celle du directeur, pas encore
   enregistrée. Prévoir sa place dans chaque leçon (« Écoute ») et dire la vérité tant qu'elle est vide. Jamais la voix clonée du directeur.
2. Le texte du Coran n'est jamais retapé : celui de l'application (UthmanicHafs). Nour al-Bayân est protégé : aucune page reprise.
3. L'ordre des leçons suit le programme (`docs/current/pedagogie/PROGRAMME-SEANCE-PAR-SEANCE.md`, étape 1 puis 2). Mots de Rewayah : `mots-rewayah`.
4. Le partage en salle passe par l'état partagé qui existe déjà (comme le Coran), jamais par le flux vidéo ; léger sur un petit téléphone.
5. Aucun prophète, ange ou compagnon représenté. Une source religieuse se vérifie, elle ne se cite pas de mémoire.
6. Jamais `main`, jamais de voix ni de vidéo dans le dépôt GitHub (public). Les fichiers lourds : dépôt privé Hugging Face `rewayah/voix-rewayah`, dossier
   `supports-2026-12/`.

## 4. À lire, dans cet ordre

1. Ce fichier, puis l'ancienne session (messages et bilans) et ses documents : `git fetch origin claude/keen-thompson-xqu4kj`, dossier
   `docs/current/SUPPORTS-BIBLIOTHEQUE/`. Ses pages : https://claude.ai/artifact/MNrcxGSdSrpGjgnSgLrUbf (plan) et
   https://claude.ai/artifact/DT7a3JWbhNdSXD2Mrn4acu (le Studio, maquettes).
2. Les compétences `videos-rewayah` (les deux personnages, les voix, l'usine), `programme-rewayah`, `mots-rewayah`, `marque-rewayah`.
3. Les vidéos 37, 38, 36, 28, 2 et 8 : leurs textes dans `outils/video/studio/src/pubs/serie2/textes/`, les images finies dans le dépôt privé
   (`serie-2026-12/videos-2026-12-22/`), les briques d'animation dans `studio/src/pubs/serie2/images.tsx` et `Acteur.tsx`.
4. `docs/current/pedagogie/` : `LIRE-D-ABORD.md`, `PROGRAMME-SEANCE-PAR-SEANCE.md`, `CONTENUS-ATTENDUS.md`, `EVALUATIONS.md` (les neuf règles).

## 5. La première chose à montrer

Pas un document : **une même leçon, faite pour de vrai, en trois versions** (enfant, adolescent, adulte), que le directeur ouvre sur son téléphone et essaie
du doigt. Par exemple les trois sœurs ب ت ث, d'où viennent les vidéos 36 et 37. Avec la page, cinq lignes simples : ce qui change par rapport aux vidéos, ce
qu'il doit essayer, ce qu'il doit choisir. Le raccord dans l'application vient après son choix, en suivant les règles du dépôt.

## 6. Pour ne pas se marcher dessus

La session « Vidéos Rewayah » (`session_0163KjrubVMZ1afAXDxf41G2`, branche `claude/peaceful-babbage-kw51qm`) continue les vidéos publiques et les
publications. Elle garde `outils/video/studio/src/pubs/serie2/textes/` et `serie-voix/publication/`. Les supports ont leur propre dossier
(`outils/video/studio/src/supports/` ou à côté) ; une brique commune se copie ou s'ajoute, elle ne se modifie pas sans prévenir.

## 7. La suite, donnée en direct par le directeur le 22/12/2026 (ses mots ; dictés : « la salade » est la salat)

**Après la première page.** « J'aime bien l'idée. Il faut juste pousser à fond. Et si nécessaire, créer un moteur commun pour les autres supports. Car la
salade, les invocations quotidiennes de la salade, et le wudu, comment on fait l'ablution, tout ça doit être illustré. […] ça aussi va être dessiné. Et on va
apporter les paroles d'un vrai lecteur. Demande-toi bien ce qui reste, ce qui manque de ce que tu as fait là. Et surtout, fluidifier les dialogues. Oui, pense
au chevauchement d'action. Par exemple, le personnage est en train de parler et l'utilisateur fait une action en même temps. […] Et j'aime aussi l'interaction
entre les deux frères. Et tu peux ajouter encore plus pour que ça soit agréable à les écouter tous les deux. […] pense aussi à ajouter des chansons pour
enfants et ados. Ça peut servir. »

**Les références et l'intégration.** « Pour les références, l'alphabet, la référence c'est نور البيان et قاعدة النورانية. Tu utilises des recherches, des
études sur l'apprentissage pour les débutants. […] penser à l'intégration entre l'élève et le professeur. […] Quand le prof donne un devoir ou bien […] l'élève
manque une leçon, ça doit bien communiquer. En un clic ou deux, il voit ce qu'il a raté et il travaille et ça communique entre les deux rôles. […]
L'application est construite sur ce noyau, c'est très important. Pour la référence de la salade, il faut chercher la référence de Cheikh Ibn Baz et le cheikh de
sa carrière. Oui, de Ahl Sunnah. […] pour les débutants, on ne leur donne pas […] toutes les invocations. Par exemple, pendant le ruku, il y a plusieurs choses
à lire, mais la plupart du temps, c'est le premier qui est répété 3 fois ou 5 fois […]. Donc, tu cherches à simplifier pour les débutants. Partout, c'est
nécessaire. […] On doit aussi avoir le mushaf du petit […] avec seulement quelques lignes par page, mais avec des mots hyper grands. Et surtout, on ajoute ce
qu'on peut ajouter pour des enfants, des ados, pour attirer leur attention. Ce mushaf, il ne regroupe pas tout le Coran. Il regroupe seulement […] la Fatiha
plus Juz'u Amma. »

**Les vêtements, la prière, les voix.** « Pour les personnages masculins, les habits ne doivent pas toucher […] la cheville […]. En tout cas, ne doit pas
descendre trop bas, selon la sunna. Donc tu rectifies cela. La prière aussi se fait selon la manière de Ahl Sunnah, pas d'autre manière. Donc tu fais cela. Et
les mouvements doivent être fluides, les postures correctes, ainsi de suite. Et donne-moi des extraits de voix que tu as trouvés, des audios que tu as
trouvés. »

**Écrit par lui sur la page.** Sur la stratégie : « J'adore, il faut juste pousser à fond cette gamification que tu as commencé, surtout utiliser un guide comme
une main qui montre au début, et gérer aussi les retours pour ne pas que la personne attend longtemps sans savoir ce qui s'est passé. Et faire en sorte que
l'intégration des sons du lecteur soit hyper réactif, au bon moment, la bonne prononciation. Il faut aussi viser des objectifs claire que la personne doit
atteindre, sinon ça devient un simple jeu de passe temps. » Sur la leçon adulte : « Toujours ajouter les sons du lecteur sans attendre la fin du parcours.
Améliorer les dessins des illustrations (lèvres, langue, dents etc.). Illustrer le plus la partie enfant et ado avec des dessins qui peuvent être associés aux
lettres, mots, noms, etc. »

**Après avoir fini la leçon des lettres** (le 22/12 au soir, écrit dans la session des vidéos, qui l'a transmis mot pour mot ; dictés : « bas » est « ba »,
« charger » est « glisser », « les abolitions » sont les ablutions). « J'ai fini avec les lettres. C'est bien, mais la voix, l'audio que tu as choisi, elle
n'est pas claire. Elle est très étouffée, on ne peut pas apprendre avec ça. Donc moi, je vais aller sur YouTube et chercher une voix très claire qui est libre
de droit. En plus, les personnages ne doivent pas parler en même temps que la lettre. Quand la lettre parle, quand le son passe, les personnages doivent
attendre. Par exemple, je clique sur bas, l'audio doit finir de dire bas avant le commentaire des personnages. Sinon, ça ne sert à rien. Et fais attention aussi
lorsque tu demandes de charger chaque chose sur la lettre qui lui correspond. Ça chevauche un peu. Parfois, ça se mélange. Par exemple, la troisième lettre avec
les 3 points, elles disparaissent. Je ne sais pas aussi si on peut changer la forme des points. Actuellement, ce sont des carrés. Et adopter des vrais points
arrondis. Je ne sais pas si c'est faisable. Et il faut aussi revoir le scénario pour qu'on puisse suivre le jeu, l'avancée, la maîtrise, la reconnaissance, tout
ça logiquement, adapté à chaque âge. Il faut un vrai scénario, quoi. Je vais revoir les abolitions et les autres documents. »

**Après les ablutions** (le 22/12 à 19 h 50 UTC, écrit dans la session des vidéos, qui l'a transmis mot pour mot ; dicté : « l'abolition » est l'ablution).
« Ok, sur l'abolition aussi, c'est bien. Il faut juste améliorer les interactions entre mon doigt et les gestes et le dialogue, parfois, le chevauchement entre
les paroles. C'est un peu bizarre. En plus, n'oublie pas que l'élève doit pouvoir lire et relire plusieurs fois les invocations. Le bismillah au début et la
dernière invocation à la fin. Il doit pouvoir les relire plusieurs fois. Actuellement, quand tu touches une fois, ça lit une fois et ça disparaît. Alors que
l'objectif, c'est pas que les actions, c'est les invocations. Donc, il doit pouvoir les répéter plusieurs fois, comme on fait avec les lettres, l'alphabet, pour
qu'il puisse les apprendre et les mémoriser. »

**Après avoir tout revu** (le 22/12 à 20 h 19 UTC, même chemin ; dictés : « le courant » est le Coran, « l'interaction » se lit au pluriel). « J'ai fini de
revoir le support. C'est bien, il faut juste pousser la perfection, le professionnalisme des interactions avant, pendant et après chaque action. Interaction
personne, élément, personne. La page elle-même, l'application après, parce qu'on n'oublie pas que sur l'application ça va être un peu différent, vu que ce n'est
pas le même langage et tout. Ensuite, pour le courant des petits, le courant avec le texte hyper grand, tu dois proposer aussi le texte lui-même, comment il
s'affiche page par page. Le Coran lui-même, le juz Amma plus la Fatiha. Oui, la lecture, c'est pour les élèves, pas pour l'enseignant. Oui, la voix de Minshawi,
elle est bonne, elle est bien choisie. C'est les autres voix qui ne sont pas bonnes. À changer si nécessaire. Là aussi, les interactions ne sont pas encore
mûres. Il faut permettre aux gens, en plus de la gamification, de désactiver les personnages et de lire seulement le texte, comme un Coran normal, mais hyper
agrandi. On doit pouvoir aussi passer d'un verset à l'autre, sans forcément attendre de finir tout le parcours du jeu sur le même verset. On doit aussi pouvoir
répéter le même verset plusieurs fois. En tout cas, il faut penser pour tous les scénarios, pas que comme pour un jeu, mais pour un outil d'apprentissage, pour un
élève jeune, et pour quelqu'un qui aura vraiment besoin de ces supports. » Des deux personnages, il dit : « les voix sont bien, sont bonnes ».

Ce qui en a été fait, et ce qui ne l'est pas : `LECONS-VIVANTES-ETAT.md`. Les interactions, en mots et en mesures : `INTERACTIONS-SUPPORTS.md`. Le scénario : `SCENARIO-LETTRES.md`. Les sources : `REFERENCES-LECONS-VIVANTES.md`.

## 8. Le cap du 23/12/2026 : d'abord les supports eux-mêmes (ses mots)

« Sans oublier la session des supports vivants. L'objectif, ce n'est pas de tout rendre des jeux. C'est d'abord les supports eux-mêmes. On doit créer les supports eux-mêmes pour que
l'enseignant puisse les partager en classe comme le Moussaf actuel dans l'application. Donc, ceux-là ne seront pas gamifiés, ce seront des pages normales, mais avec des caractères adaptés
aux différents âges. Et maintenant, côté enfant, c'est support, ou bien côté élève, c'est là qu'on va développer la gamification à l'extrême pour permettre une révision autonome après, ou
bien rattrapage des cours ratés. »

Dit au pilote, à qui il confie le même jour l'arbitrage de toutes les sessions ; lu à la source. **Ce cap prévaut sur l'ordre des paragraphes 1 à 7** : les leçons jouées restent, mais attendent.
L'ordre du travail et où l'on en est : `LIRE-D-ABORD.md`.
