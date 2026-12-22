# Les leçons vivantes : comment en faire une

Sayyid Bilal et Sayyida Khadija apprennent une lettre à l'élève, et c'est **l'élève qui fait** : il pose les points, pousse la langue, corrige,
trie, écrit du doigt, retrouve la lettre dans un vrai mot du Coran. Une leçon, trois tons (enfant, adolescent, adulte), les mêmes huit moments :
on se souvient, les points, la bouche, on corrige, on trie, on écrit, dans le Coran, c'est su.

Une leçon a **deux visages** et les mêmes étapes : la **planche**, que l'enseignant partage en classe (les lettres seules, sans un son), et la
**leçon**, que l'élève ouvre chez lui à l'endroit exact où la classe s'est arrêtée.

- La stratégie, maillon par maillon : `docs/current/SUPPORTS-BIBLIOTHEQUE/DU-COURS-A-LA-MAISON.md`.
- Où on en est, ce que le directeur a choisi, ce qu'il attend : `docs/current/SUPPORTS-BIBLIOTHEQUE/LECONS-VIVANTES-ETAT.md`.
- L'ordre du directeur : `docs/current/SUPPORTS-BIBLIOTHEQUE/ORDRE-SUPPORTS-VIVANTS-2026-12-22.md`.

## Ce qu'il y a ici

| Dossier | Rôle |
| :--- | :--- |
| `lecons/<leçon>/repliques.py` | Le texte de la leçon, scène par scène et ton par ton. Il écrit `repliques.json`. |
| `lecons/<leçon>/mesures.json` | Des nombres seulement : où commence chaque réplique, chaque mot, la forme des lèvres. Écrit par `voix/rassembler.py`. |
| `moteur/lecon.ts` | La leçon de l'élève : les huit étapes. `demande` = les étapes à faire et le mode : `reviser` (on interroge d'abord) ou `rattraper` (on explique d'abord). |
| `moteur/planche.ts` | La planche de l'enseignant : les mêmes étapes, sans voix, sans personnages, sans bruit. Un geste = un mot envoyé à chaque écran. |
| `moteur/demo.tsx` | La démonstration que le directeur joue : en classe, fin du cours, à la maison, cours suivant. |
| `moteur/gestes.ts` | Les gestes : cartes à toucher, trait à suivre, mot du Coran à fouiller, tableau des 28 lettres. |
| `moteur/scene.ts`, `bouche.ts` | Le décor, les lettres et leurs points qui se déplacent ; la bouche en coupe. |
| `moteur/troupe.tsx`, `Presentateur.tsx`, `visages.ts` | Les deux personnages (dessin recopié des vidéos, plus la langue) et leur bulle. |
| `moteur/voix.ts` | Le son : un fichier par ton, recalé sur chaque appareil ; sans son, la leçon continue avec le texte. |
| `page/` | La page que le directeur ouvre, et son assemblage. |
| `voix/` | La fabrication des voix ; `sons.py` vérifie les sons qu'une machine rate. |
| `essais/robot.js` | Un élève-robot joue une leçon du début à la fin, dans un ton et un mode, et dit où elle bloque. À lancer avant de montrer une page. |

## Refaire la page

```
npm ci
bash voix/ranger.sh reprendre e1-l02 sortie   # reprend les voix du dépôt Hugging Face PRIVÉ (supports-2026-12/e1-l02/)
node page/construire.mjs e1-l02 sortie        # sortie/ n'est jamais versionné
```

## Faire les voix d'une leçon

```
export ATELIER=/un/dossier/hors/du/depot
bash voix/atelier.sh preparer e1-l02          # copie l'usine des vidéos, sans la modifier
bash voix/atelier.sh voix e1-l02 3            # trois prises par scène, d'un seul souffle (environ 11 min par prise)
bash voix/atelier.sh mesurer e1-l02           # choisit la meilleure prise de chaque réplique, cale les mots et les lèvres
python voix/rassembler.py e1-l02 sortie       # un fichier de voix par ton, un de bruits, et mesures.json
bash voix/ranger.sh garder e1-l02 sortie      # tout ranger dans le dépôt privé
```

## Les règles qui ne se discutent pas

1. **La voix de synthèse ne dit jamais l'arabe.** Une lettre se nomme par son dessin et par un mot français ou anglais (b comme bateau, t comme
   tête, le début de *three*). Le vrai son vient de la voix du directeur ; tant qu'il manque, la carte « Écoute » le dit.
2. **Le Coran ne se retape pas** : `construire.mjs` lit les versets dans `web/livres/`, la police est celle de l'application, telle quelle. Les
   lettres sont du texte ; le corps sans point est le caractère U+066E de la même police, et les points sont posés aux places mesurées.
3. **Aucune voix, aucune vidéo dans ce dépôt** : il est public.
4. **On ne se moque jamais de l'élève.** Ce sont Bilal et Khadija qui se trompent. Une erreur revient deux lettres plus loin, sans le dire. Ni
   note, ni points à gagner, ni classement ; à la fin : « acquis », ou « à renforcer ».
5. Les mots de Rewayah : compétence `mots-rewayah`. Pas de musique, pas de cloche.

## Vérifié avant d'écrire (22/12/2026)

- ب : les deux lèvres fermées. ت : le bout de la langue contre la racine des deux dents du haut. ث : le bout de la langue au bord des dents du
  haut. Source : الروضة الندية شرح متن الجزرية, p. 22-23 (quranpedia.net, livre 498).
- La Fatiha contient ب quatre fois, ت trois fois, ث jamais : compté sur le texte de l'application, et recompté à chaque construction.
- « Rendre solide » : premier mot de 14:27, racine ث ب ت ; traduction publiée sur quranenc.com (french_montada).
- Celui qui éternue dit الْحَمْدُ لِلَّهِ, on lui répond يَرْحَمُكَ اللَّهُ : Sahih al-Bukhari 6224. Écrit en arabe dans la bulle, dit en français.
