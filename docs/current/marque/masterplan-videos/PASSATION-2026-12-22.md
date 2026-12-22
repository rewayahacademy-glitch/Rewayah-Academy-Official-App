# Passation de la série de vidéos (22/12/2026) : à lire en entier par la session qui reprend

La session qui a produit les 11 vidéos s'arrête ici. Tout ce qu'il faut pour continuer est dans ce fichier, dans le dépôt
et dans le dépôt Hugging Face **privé** `rewayah/voix-rewayah`. Ne rien redemander au directeur qui soit écrit ici.

## 00. État au 22/12/2026, après-midi (lire avant tout le reste)

**78 vidéos sont faites** (44 utiles, 34 d'inscription), dans les deux styles approuvés. **Aucune n'est publiée** : l'accord porte sur la
production. La suite dépend du directeur : il regarde, il choisit, on publie.

**Première chose à faire en ouvrant une session sur les vidéos** : lire ses choix. Page « Vos vidéos, à valider »,
https://claude.ai/artifact/Vimhks78oU8bAtEiAPQuoH (elle remplace la page de stratégie, à la même adresse) ; outil ArtifactData, collection
`avis`, un document par vidéo (`choix` : `garder` ou `revoir` ; `note`). Ce qui est « à revoir » passe avant toute nouvelle vidéo.

- **Ce que le directeur a dit le 22/12** : voix et ton de la vidéo 6 A et de la vidéo 11 approuvés (« J'aime bien la 6 A et la 11 »),
  bruits de transition à baisser (fait), puis : « c'est bon tu peux te lancer sur la production de toutes les vidéos. Quand tu auras fini
  les vidéos actuelles tu élargis, à mon réveil je veux au moins une cinquantaine de vidéos toutes plus pertinentes et percutantes que
  l'autre. Toujours pense à donner de la valeur et pour les pubs à s'inscrire traite les douleurs, les inquiétudes, les problèmes des
  prospects potentiels. […] Et surtout quand tout sera mûr tu écris une skill utilisable pour toutes les sessions futures ».
- **Troisième promotion** (registre de la marque, M-35) : « l'inscription actuelle, il s'agit de la troisième promotion. […] l'inscription
  pour 2027, c'est pour la troisième. […] il faut attirer les gens. Il faut savoir les convaincre. » Il n'est pas nécessaire de refaire
  les anciennes.
- **WhatsApp officiel** (M-34) : +44 20 4620 6465, « ajoute-le où c'est nécessaire » : fin de toutes les vidéos, texte des vidéos
  d'inscription, page de contact du site (cinq langues, visible seulement après fusion de cette branche).
- **Les vidéos de référence** (« les deux vieux experts ») sont dans le dépôt Hugging Face privé, `serie-2026-12/videos-reference/` : peins
  une scène, coupe le son, commence au sommet. Les leçons sont dans la compétence `videos-rewayah`, section 3.
- **Comment on fabrique** : compétence `.claude/skills/videos-rewayah` ; un fichier de texte par vidéo, `usine.sh` fait le reste.
- **Où sont les fichiers** : vidéos en pleine qualité dans la page (bouton « Télécharger ») et dans le dépôt Hugging Face privé,
  `serie-2026-12/videos-2026-12-22/` ; voix choisies `serie-2026-12/studio-public/audio/vNN/` (`restaurer.sh` les remet en place).
- **Bloqué** : les vidéos 9, 11 et 52 parlent du paiement et disent la vérité de l'application (premier mois payé avec la demande, rendu en
  entier si la classe n'ouvre pas). Le site dit encore « rien n'est facturé avant l'ouverture », conditions comprises
  (`STRATEGIE-2026-12-22.md` §0). Le corriger avant de les publier.
- **Non prouvé** : aucune oreille humaine n'a écouté ces voix ; deux points religieux attendent l'avis du directeur (vidéos 1 et 7).
- **Programmation** : Metricool est relié au compte de l'académie (Facebook, Instagram, TikTok). Rien n'y a été mis.

## 0. Suite donnée le 22/12/2026 (lire d'abord)

- Stratégie, textes, images prévues, contradictions trouvées : `STRATEGIE-2026-12-22.md`. Page du directeur :
  https://claude.ai/artifact/Vimhks78oU8bAtEiAPQuoH (devenue la page « Vos vidéos, à valider », source : `outils/video/serie-voix/page-videos/`).
- Nouveau moteur, nouveaux présentateurs, nouvelle chaîne de fabrication : `outils/video/studio/src/pubs/serie2/LISEZ-MOI.md`.
  Il remplace les §3 et §6 ci-dessous pour toute vidéo refaite ; les vidéos du 21/12 restent dans `src/pubs/serie/`.
- Premier envoi : la vidéo 6 en deux versions (à deux, un seul). **Réponse du directeur (22/12) : « J'aime bien les 2 styles
  surtout le dialogue, il faut juste que ça soit plus chaleureux entre les deux, avec une voix moins monotone, et plus
  naturelle c'est tout. »** Deuxième envoi le même jour : la vidéo 6 à deux, plus chaleureuse, avec deux paires de voix (A :
  nouvelles voix ; B : timbres du 21/12), et « Comment s'inscrire » dans le même ton. **Il a choisi A (22/12, matin) ; rien
  n'est publié.**
- La méthode des voix a changé : tout le dialogue d'un seul souffle (`dialogue.py`), plus de phrases lues une par une.
  La règle « Sayyid Bilal : ref_b, Sayyida Khadija : voix A » du §4 est abandonnée : ce sont les voix A de la vidéo 6 (voir la compétence).
- Dépôt Hugging Face privé, sous `serie-2026-12/` : `studio-public/audio/v06d`, `v06s`, `v11`, `bruits`,
  `studio-public/silhouette`, `videos-essai-2026-12-22`. `restaurer.sh` les remet en place.
- Appris ce jour-là : dans une session cloud, mettre une tâche en pause (`kill -STOP`) l'arrête pour de bon ; la voix de
  synthèse ajoute des bruits après le dernier mot (`caler2.py` les coupe) ; « sourate » se dit mal une fois sur deux
  (choisir la prise) ; « Même lui avait » s'entend « avec » dans la voix de Sayyid Bilal (écrire « Même lui, il avait »).

## 1. La demande du directeur, mot pour mot (22/12/2026)

> Ok, je suis, disons, presque satisfait. Maintenant, ce que je veux, que tu transfères tout à une nouvelle session Opus
> Max. Il devra faire les dernières retouches, voir le potentiel viral de chaque vidéo, l'accroche, le hook, et essayer
> d'instaurer un dialogue entre les deux personnages dans les vidéos pour voir si ça va être plus intéressant à
> regarder. Et surtout, il peut confier les animations, les dernières retouches des animations à Fable pour voir s'il
> peut proposer mieux, plus de fluidité, plus de professionnalisme et aussi le son, dans le son. Oui, faire en sorte
> aussi que les sujets soient plus profonds que ça. Actuellement, c'est un peu, disons, c'est pas profond quoi. C'est
> comme le disent les Arabes, c'est sathi. Le mawdou' sathi. Mais ça doit être profond et parler aux gens. Mais pas
> forcément compliqué. C'est pas compliqué le sujet. Quand on dit c'est profond. Donc, il doit prendre un seul sujet, le
> découper et en parler très bien, mais sans allonger trop la vidéo. Mais quand même, le sujet discuté, quand la
> personne voit ça, il doit avoir envie d'enregistrer et se dire « Ah oui, ça c'est important, ça je dois le garder ».
> Et il doit aussi revoir les vidéos promotionnelles. Oui, les vidéos promotionnelles, comment s'inscrire, attirer les
> gens, faire en sorte que les gens s'inscrivent d'ici début 2027. Donc ça aussi. Donc tu lui transfères tous les 11
> vidéos. Il va découper ça en vidéos promotionnelles, en vidéos de contenu viral. Et il va travailler toute la
> stratégie. Exemple, juste un exemple. Le type de CTA à ajouter sur chaque vidéo, sur chaque sujet, le hook, le
> personnage principal qui parle à l'autre, ou bien si c'est un seul personnage qui doit parler. Ajoute aussi des
> sous-titres en anglais. Il ne doit pas traduire, c'est en français actuel, il doit les écrire de zéro, comme un
> anglophone qui entend le sujet pour la première fois, pour que ça soit fluide à lire et pas robotique, ni compliqué,
> ni avec du jargon compliqué. Est-ce que tu m'as compris? Il faut tout transférer.

### Ce que cela veut dire, en tâches

1. **Stratégie d'abord, écrite et montrée au directeur avant de produire** : classer les 11 vidéos en deux familles,
   *contenu de valeur* (à partager, à enregistrer) et *promotion* (s'inscrire d'ici début 2027). Pour chacune : le
   sujet unique, l'accroche des 2 premières secondes, le type d'appel à l'action (enregistrer, partager, commenter,
   s'inscrire), un présentateur seul ou un dialogue Sayyid Bilal / Sayyida Khadija, la durée visée.
2. **Profondeur** : un seul sujet par vidéo, découpé et bien traité, simple, sans allonger. Critère : la personne veut
   l'enregistrer (« ça, je dois le garder »). Aujourd'hui les sujets sont jugés superficiels (« sathi »).
3. **Dialogue entre les deux personnages** : essayer sur au moins une vidéo et comparer avec la version à un seul
   présentateur ; le directeur juge.
4. **Animation et son** : peut être confié à des agents Fable (modèle `fable` de l'outil Agent) pour plus de fluidité,
   de finition, et un meilleur travail du son (bruitages, transitions ; **jamais de musique**).
5. **Vidéos promotionnelles** : revoir « Comment s'inscrire » et ce qui pousse à l'inscription.
6. **Sous-titres anglais** écrits de zéro (pas une traduction) : naturels, simples, sans jargon, comme pour un
   anglophone qui découvre le sujet. Les sous-titres français restent (la voix est en français).
7. Tout montrer au directeur avant publication. Rien n'est publié sans son accord.

## 2. Où sont les choses

| Quoi | Où |
| :--- | :--- |
| Les 11 vidéos du 21/12 (état « presque satisfait ») | HF privé `rewayah/voix-rewayah`, `serie-2026-12/videos-finales-2026-12-21/` |
| Studio Remotion (code) | `outils/video/studio/` ; série : `src/pubs/serie/` (`moteur.tsx` = moteur commun, `V01.tsx`…`V10.tsx`, `voix-vNN.ts` = temps des mots) ; `src/pubs/CommentSInscrire.tsx` ; enregistrement dans `src/Root.tsx` |
| Fichiers du studio non versionnés (voix, sons, logos) | HF privé, `serie-2026-12/studio-public/` → à remettre dans `outils/video/studio/public/` |
| Références des voix de synthèse | HF privé, `serie-2026-12/references-voix/` : `ref_b-sayyid-bilal.wav`, `jessica_ref24-sayyida-khadija.wav` (voix A choisie par le directeur), `siwis_ref24.wav` (voix B, refusée) |
| Outils de voix de la série | `outils/video/serie-voix/` : `voix3.py`, `file.sh`, `caler.py`, `ecoute.py`, `mots_v4.py`, `restaurer.sh` |
| Textes dits, phrase par phrase | `docs/current/marque/masterplan-videos/voix/v01.txt`…`v10.txt` (format `id|texte`) ; « Comment s'inscrire » : dans `CommentSInscrire.tsx` |
| Dossiers par vidéo, synthèse, page du directeur | `docs/current/marque/masterplan-videos/` (`00-SYNTHESE.md`, `V01.md`…, `POUR-LE-DIRECTEUR.md`) |
| Style graphique | compétence `style-silhouette-rewayah` (synchronisée sur le compte), compétences `marque-rewayah`, `mots-rewayah` ; outils généraux : `outils/video/README.md` |

**Remettre tout en place dans une session neuve** : `bash outils/video/serie-voix/restaurer.sh` (télécharge depuis le
dépôt privé, remplit `studio/public/` et `serie-voix/refs/`, installe le studio). Les outils lourds (Chatterbox,
Whisper, Piper non requis) sont dans `/opt/outils-video` (script de démarrage de l'environnement) ; sinon
`bash outils/video/installer.sh`.

## 3. Chaîne de fabrication (testée, 21/12)

- Voix d'une phrase : `cd outils/video/serie-voix && LEGER=1 EXAG=0.65 CFG=0.35 /opt/outils-video/.venv/bin/python voix3.py "Texte" sortie.wav refs/<ref>.wav fr`
- File de phrases : `REF=refs/jessica_ref24-sayyida-khadija.wav bash file.sh liste.txt:dossier` (deux à la fois, saute ce qui existe ; adapter le chemin de la référence par défaut si besoin).
- Écoute de contrôle (Whisper medium) : `/opt/outils-video/.venv/bin/python ecoute.py a.wav b.wav` ; refaire toute phrase mal dite. Pièges connus : « On » avalé en début de phrase, « vérifiez » entendu « bénéficiez », « Quel » entendu « Telle » ; on reformule plutôt que relancer dix fois.
- Calage des mots : `/opt/outils-video/.venv/bin/python caler.py <voix/vNN.txt> <dossier wav> <studio/public/audio/vNN> <studio/src/pubs/serie/voix-vNN.ts>` ; `normal()` remet Riwaya→Rewayah, Sayyide→Sayyid, « point comme »→« point com ».
- Vérifier : `cd outils/video/studio && npx tsc --noEmit -p .`
- Rendu : `npx remotion bundle src/index.ts --out-dir /tmp/b --log=error` puis `npx remotion render /tmp/b V04 out/v04.mp4 --concurrency=3` ; image fixe : `npx remotion still /tmp/b V04 x.png --frame=300 --scale=0.3` ; planche : `ffmpeg -i x.mp4 -vf "fps=1,scale=120:-1,tile=12x5" -frames:v 1 planche.png`.
- Mémoire : **jamais plus de 2 voix en même temps**, et pas de rendu pendant les voix (un arrêt brutal a eu lieu à 3 voix + un rendu). `ffmpeg` dans une boucle : `-nostdin`.

## 4. Décisions déjà prises (ne pas les redemander)

- **Thème « Hier »** (validé sur la vidéo 2 le 21/12) : fond violet plein #8652E6, sol #4E2983 en bas, aplats sans
  dégradés, sous-titres blancs avec le mot dit sur une puce lilas, petit symbole du logo en haut à gauche, mention en
  petit texte blanc en haut, présentateur dans l'**arche du logo** (#6538E4 pour Sayyid Bilal, #C9AEFF pour Sayyida
  Khadija), fin officielle : Bab arrive en deux sauts, la porte s'éclaire, lumière blanche, puis **logo vertical (icône
  au-dessus du nom)**, « بوّابتك نحو القرآن », « Découvrez les classes », l'adresse, la ligne des réseaux sociaux.
- **Présentateurs** : Sayyid Bilal (vidéos 1, 2, 3, 5, 6, 8, 9 et « Comment s'inscrire ») et Sayyida Khadija (4, 7, 10),
  tous deux africains ; « Sayyid / Sayyida » est un titre. La voix dit « Sayyide ». Sayyida est voilée (khimar), tenue
  lilas.
- **Voix** : uniquement des voix de synthèse. Sayyid Bilal : `ref_b`. Sayyida Khadija : voix A (`jessica_ref24`).
  **Jamais la voix clonée du directeur dans ces vidéos**, jamais de voix modifiée en hauteur.
- La voix dit « Riwaya » (Rewayah), « Coran » écrit tel quel, « point comme » pour « .com » (accepté le 21/12). La voix
  ne prononce jamais l'arabe : il est écrit à l'écran.
- **D'abord donner, ensuite inviter** (21/12) : aucun « chez nous, c'est mieux », aucune valeur donnée « pour
  recruter » ; l'invitation vient à la fin seulement.
- Aucun prix, aucune musique, aucun faux témoignage, aucun chiffre inventé, aucune durée promise, jamais « garanti »,
  « certifié », « gratuit ». « L'académie », jamais « l'école ». Aucun pays ni continent nommé. Vouvoiement. Pas de
  tiret long.
- Mentions à l'écran : « Personnage dessiné · voix de synthèse » et « Écrans de démonstration · prénoms fictifs » quand
  un téléphone ou un ordinateur est montré. Tout écran de l'application est dans un téléphone ou un ordinateur.
- Femmes voilées et pudiques ; enfants de dos, de profil ou par les mains seulement.
- Polices arabes : `P.coran` (UthmanicHafs) pour le Coran (texte de Tanzil, `supabase/migrations/0013_corpus_coranique.sql`),
  `P.arabe` (Uthman Taha Naskh) sinon ; tout texte arabe entièrement vocalisé.
- Couleurs de la marque seulement (`C.lilas`, jamais `C.lavande` dans la série).
- Chiffres réels (vidéo 5 et « Comment s'inscrire ») : 395 enseignants acceptés, 28 pays, 17 langues, lus le 20/12 ;
  les relire en base (lecture seule, totaux seulement) la veille de la publication.
- Sources religieuses à l'écran : versets 73:4, 112:1 ; hadiths Muslim 798, Muslim 1631, Bukhari 6464, Bukhari 4998,
  Bukhari 5027.

## 5. Règles de travail

- Branche : `claude/peaceful-babbage-kw51qm` ; ne jamais la supprimer ; jamais `main` (pousser sur `main` = mise en
  production). Le garde-fou refuse PR vers `main`, fusions, push forcé.
- Ne jamais versionner `outils/video/studio/public/`, `out/`, `serie-voix/refs/` ni aucun son de voix : le dépôt GitHub
  est public. Les fichiers lourds vont dans le dépôt HF **privé** (un envoi vers un dépôt HF public a été refusé : ne
  pas réessayer).
- Écrire au directeur en français simple, sans mots techniques (règle 10 de `CLAUDE.md`) ; dire d'abord ce qui est faux
  ou non prouvé.
- Envoyer les vidéos au directeur comme fichiers ; tenir `POUR-LE-DIRECTEUR.md` à jour.

## 6. Ce qui reste imparfait au 21/12

- Vidéo 3 : « vos cinq minutes » peut s'entendre « vaut cinq minutes » (accepté).
- Vidéo 5 : surtout une présentation de l'académie ; proposition faite au directeur de la réécrire en conseil (« comment
  reconnaître un bon enseignant »), sans réponse encore.
- Fin de « Comment s'inscrire » : la phrase « Pour vos enfants, et pour vous » se dit pendant la fin lumineuse.
