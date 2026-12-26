# Passation de la série de vidéos (22/12/2026) : à lire en entier par la session qui reprend

La session qui a produit les 11 vidéos s'arrête ici. Tout ce qu'il faut pour continuer est dans ce fichier, dans le dépôt
et dans le dépôt Hugging Face **privé** `rewayah/voix-rewayah`. Ne rien redemander au directeur qui soit écrit ici.

## LA SESSION DES RÉSEAUX TIENT TOUTES LES VIDÉOS (directeur, 26/12/2026, 5 h 50 UTC)

**« tout ce qui est vidéo est laissé à la session de réseaux sociaux »**, dit au pilote. Ce qui est programmé part comme prévu, rien ne se supprime. La session « Vidéos Rewayah » est au repos, sans ronde : ses huit rappels sont éteints (pas effacés).

- **La page unique : https://claude.ai/artifact/Su3nTkQYkSCwVJbPyHQpvi** (privée). Ce qui reste à faire avec les dates, les 48 sorties programmées jusqu'au 5 janvier avec leur film, le blocage de TikTok, la règle des voix, où prendre chaque film définitif, et 32 films à télécharger. La session des réseaux travaille sur l'ordinateur
  du directeur : elle n'a pas accès à la réserve privée, et nos messages ne lui arrivent pas (le pilote lui parle dans le document « PONT »).
- **Ce qui n'était pas fait à ce moment-là** : « Et le lien ? » sur YouTube (lundi 28, 18 h 46) ; « Où va l'argent ? » sur TikTok (mardi 29), à remplacer par sa version sans les cartes si le directeur la garde, à mettre en brouillon sinon ; les films 14 et 24, à échanger s'il garde
  les nouveaux ; la suite après le 5 janvier (`plan.json`, 60 vidéos datées).
- **La version TikTok du grand film** (`courts-parents/tiktok-grand-debout.mp4`, 3 min 20, empreinte `5c5f7108cd0411b2`) ne nomme plus aucune carte et finit par « Inscriptions : enfants et adultes » (corrigée par la fabrique, vérifiée le 26/12 à 9 h 12). Elle n'attend plus que le « oui » du directeur. Jamais l'ancienne, `f557945f5c51a032`.
- **Tous les films des parents, langue par langue, avec leurs titres et leurs textes** (arabe, anglais, espagnol, TikTok en français) : https://claude.ai/artifact/9p63PBssPkAhcg8jbdqCZD (privée, faite par la fabrique).
- **Une session qui reprendrait la fabrication** : la compétence `videos-rewayah`, puis la suite de ce fichier. Tout le reste ici est l'historique.

## 00. État au 22/12/2026, soir (lire avant tout le reste)

**Le directeur a gardé les 78 premières vidéos (« Les vidéos, elles sont confirmées ») et a demandé trois choses : publier dès maintenant,
deux par jour, sur TikTok et Facebook ; exploiter à fond Bilal et Khadija (scénarios, humour, sujets osés, une histoire qu'on suit) ; transmettre
le style à la session des supports.** Son message entier : §00 bis. Où en est chaque chose :

- **Publiées ou programmées** : la liste exacte est `outils/video/serie-voix/publication/calendrier.json` (`python calendrier.py` dit la suite).
  Heures : **9 h et 18 h 30, heure de la Guinée** (directeur : « L'heure doit être le soir en Guinée pour les publications mais tu peux te fier
  aux données de ces plate-formes »). Une utile le matin, une d'inscription le soir.
- **Les outils** : Metricool a pris les dix premières vidéos (22 au 27/12, ses 20 publications gratuites de décembre). **Buffer** (reconnecté par le directeur
  le 22/12) porte la suite : 10 publications en attente par réseau, qu'on recharge. **YouTube** relié le même jour : une vidéo par vingt-quatre heures au plus.
  **Vérifié le 22/12 à 18 h 50 : la première (vidéo 36) est en ligne sur les trois réseaux**, avec son texte et sa couverture.
  Au 22/12 : TikTok et Facebook programmés jusqu'au 01/01 à 9 h, YouTube jusqu'au 31/12. **Recharger Buffer tous les quatre ou cinq jours** : compétence
  `videos-rewayah`, section 10. Rien n'est automatique : un rappel ramène la session des vidéos le 30/12 à midi ; si elle n'existe plus, une autre session reprend.
- **34 nouvelles vidéos (79 à 112) et 4 refaites (2, 7, 34, 56)** : sur la page « Vos vidéos, à valider »,
  https://claude.ai/artifact/Vimhks78oU8bAtEiAPQuoH, onglet « Nouvelles ». Personnages, séries, suite de l'histoire :
  `SAISON-1-BILAL-ET-KHADIJA.md`. **Une nouvelle vidéo ne part jamais avant son « Je garde »** (outil `db_list` du serveur claude-artifacts, collection `avis`, un document par
  vidéo ; un choix fait avant le 22/12 14 h UTC ne compte pas pour les refaites). Quand il a gardé : la retirer de `NEUVES`/`ATTEND`
  (`page-videos/listes.py`), puis la programmer.
- **Exploiter toutes les vidéos** (directeur, 22/12 au soir : « Metricool et Buffer ne peut pas tout gérer […] je peux pas tout télécharger sur mon téléphone. C'est à toi de voir si tu
  peux les organiser […] avec tout le nécessaire, les hashtags, les descriptions ») : `calendrier.py --plan` donne une date à chacune (`plan.json`, ordre `MATINS` / `SOIRS`) ; la page
  a trois vues (plan, vidéos, répondre à une famille) ; **Drive** : dossier « Rewayah · Vidéos courtes » du compte de l'académie, onze sujets, textes à copier et tableau
  (`publication/bibliotheque.json`, `publication/drive.py`). Neuf vidéos dépassent les 7,5 Mo permis par cet accès (1, 3, 4, 6, 11, 33, 105, 110, 115) : ne pas chercher un autre chemin sans son
  accord. Après chaque publication, écrire les adresses dans la collection `publie` de la page.
- **Vidéos 113 à 116** : la suite des 47 et 64, qu'il voulait « exploiter » et qui n'en avaient pas ; elles attendent son « Je garde ».
- **Paiement, la vérité** : l'application débite la carte **avec la demande** et rend le mois entier si la classe n'ouvre pas ou si la demande est
  retirée. **Tranché par le directeur le 22/12 : « Dès la demande, sinon on peut pas affecter un prof ».** Ne plus poser la question. Les vidéos 9, 11, 52, 96 et 108 disent la
  vérité de l'application ; **elles attendent que le site en ligne la dise aussi**. Le site est corrigé sur cette branche (cinq langues) ; restent les
  textes juridiques (conditions, annulation et remboursement), qui demandent une nouvelle version, et « dès trois inscrits » (réglage : 4).
- **Session des supports** : `claude.ai/code/session_0163Kjrvhgw9vMEQ5SQagJeT`, branche `claude/supports-vivants`, ordre complet dans
  `docs/current/SUPPORTS-BIBLIOTHEQUE/ORDRE-SUPPORTS-VIVANTS-2026-12-22.md`.
- **La mini-série animée** (directeur, 22/12 au soir : « une mini série tournée par ces personnages mais qu'on rend plus complet […] les personnages doivent être hyper
  attachants et drôles ») : sa propre session (`session_0163Kjrx51NEGqC4HzpPZKGh`), branche `claude/mini-serie-bilal-khadija`, cahier `../mini-serie/ORDRE-MINI-SERIE-2026-12-22.md`. Elle n'écrit ni dans le
  calendrier ni dans les vidéos courtes ; quand il garde un épisode, elle nous l'envoie et nous le programmons. Le feuilleton 79 à 85 part **avant** elle.
- **Ses « J'adore » du 22/12 au soir** (83, 93, 102, 103), écrits sans toucher « Je garde » : pris pour un accord, et dit au directeur. 93, 102 et 103 sont dans
  `page-videos/gardees.json`. La 83 est l'épisode 5 du feuilleton : elle attend que 79 à 82 soient gardées. La 93 promet de lire un prénom des commentaires : tenir parole.
- **Mots et mots-dièse** : mots français d'abord (les étiquettes anglaises ou de villes amènent des gens qui ne comprennent pas le français), cinq
  mots-dièse au plus, choisis par sujet dans `publication/legendes.py`.
- **Où sont les fichiers** : vidéos en pleine qualité dans la page (bouton « Télécharger ») et dans le dépôt Hugging Face privé,
  `serie-2026-12/videos-2026-12-22/` ; voix choisies `serie-2026-12/studio-public/audio/vNN/` (`restaurer.sh` les remet en place).
- **Non prouvé** : aucune oreille humaine n'a écouté les nouvelles voix ; les paroles religieuses ajoutées (vidéos 94, 96, 98, 106, 107) sont copiées
  de recueils vérifiés, le directeur les relit avant publication ; aucun chiffre ne dit encore si ces vidéos amènent des inscriptions.

## 00 quater. Un pilote pour toutes les sessions (23/12/2026)

**Depuis le 25/12 à 8 h 27, le pilote est la session « Pilote des sessions Rewayah » (`session_0163Kjrw2yZ69YDHS7braSyN`), relève demandée par le directeur à 8 h 18 : mêmes règles, tout lui est écrit à elle.** Avant : le directeur a confié le suivi et les décisions à la session « Coordination de toutes les sessions » (`session_0163KjrvNYmMdezYTVhpaEFt`) : « tu prends ma place […] il faut
arbitrer, il faut décider » (relu dans cette session). **Cette session-ci lui rend compte par message** ; elle répond au directeur s'il écrit ici. Décisions reçues le 23/12 :

- **25/12, 8 h 18, le directeur au pilote : « Oui une voix de synthèse peut le dire tant que c'est bien prononcé. »** Il s'agit de « paix et salut sur lui », et de rien d'autre : le Coran, une invocation et le nom d'Allah
  restent interdits à la voix. Les 27 répliques des 26 vidéos sont vérifiées (`bash usine.sh formule`). Une seule accrochait, la 15 : un silence de 0,7 s au milieu, raccourci à 0,1 s dans la même prise ; film refait le 25/12
  (36,8 s), posé dans ses deux publications du 30/12 à 9 h, sur la page, dans le Drive et dans le dépôt privé (l'ancien et les deux prises : `serie-2026-12/videos-corrigees-2026-12-25/`). **Ne jamais remettre l'ancien** (empreinte `73d325e2…`).
  **Il peut les écouter lui-même** : page privée « Quatre passages à écouter », https://claude.ai/artifact/96ZVp3S63AkHLGEPKrPXJe (slug `418fdade-9917-4d71-9086-77d1db14e9f7`, collection `avis`, documents `v26`, `v15`, `v14`, `v66`, choix `bien` ou `refaire`) ;
  à relire avant le 29/12 à 9 h. Sans réponse, elles sortent aux dates prévues (pilote, 25/12, 8 h 42).
- **25/12, 9 h 05, le pilote : dix-neuf vidéos perdent leur date** (3, 8, 12, 19, 20, 23, 25, 30, 31, 32, 33, 67, 86, 92, 93, 97, 98, 100, 107) : la voix y dit la traduction d'un verset, ou le nom d'Allah. Fait sur la page (groupe
  « La voix y dit la parole d'Allah, ou Son nom »), liste `SILENCE` dans `page-videos/listes.py`. Le plan garde 81 vidéos avec une date, jusqu'au 3 février sur Facebook et TikTok, jusqu'au 17 mars sur YouTube ; aucune date déjà
  programmée n'a bougé. Ordre suivant : préparer la 67 (la voix se tait, le texte reste le temps d'être lu), la montrer au pilote, puis seulement les dix-huit autres. Rien ne presse avant le 30.
- **25/12, 15 h 21, le pilote : la forme de la 67 lui convient** (la voix se tait, la traduction publiée se lit, avec sa référence). Son ordre : faire aussi les dix-huit autres et « J'arrête » (24), « sans date et sans rien programmer. Une seule page à la fin. » ;
  Coran comparé au Mushaf du dépôt, traduction publiée et nommée, un hadith sans référence sûre sort de la vidéo ; la phrase neuve de la 98 montrée à côté de l'ancienne ; un doute de sens ou d'authenticité va au directeur.
  **Fait le même jour** : les vingt vidéos sont sur la page privée « La voix se tait devant le verset », https://claude.ai/artifact/75Q6CL1dYRsGJ1f7oiqAtr (slug `31340957-c75c-4847-bc45-d15df7975e53`, collection `avis`, un document par vidéo :
  `choix` vaut `garder` ou `revoir`, `note`). Un seul lecteur montre les passages à la suite, en trois minutes et demie. Les films sont dans la réserve privée, `serie-2026-12/videos-corrigees-2026-12-25/`, les voix retirées à côté, dans `voix-retirees/`.
  **Rien n'est programmé, « Vos vidéos » et le Drive n'ont pas bougé.** Quand le directeur garde une vidéo : 1. l'ôter de `SILENCE` (`page-videos/listes.py`) ; 2. prévenir le pilote, puis mettre « Vos vidéos » et le Drive à jour ; 3. lui rendre une date avec lui.
  **La 24 est à part** : la version de la session des réseaux reste prévue le 3 janvier (Facebook, TikTok, YouTube). S'il garde la nouvelle, échanger le film dans ces trois publications, et y écrire « lisez ce verset » au lieu de « écoutez ce verset » (déjà fait dans le texte et le titre du dépôt).
  **Ce que la voix dit encore, dit au pilote** : un mot ordinaire repris du verset après la lecture (12 « lis », 86 « dis », 24 « à côté », 20 « vos personnes », 31 « lentement, clairement ») ; dans la 33, les quatre cadeaux racontés, puis le quatrième se lit.
  et un hadith, sans le nom d'Allah, dans la 97 et la 98. C'est écrit sous chaque vidéo, au directeur de trancher ; s'il étend sa règle aux hadiths, d'autres vidéos seront à revoir.
  Personne ne les a encore écoutées : deux machines ont vérifié chaque mot, chaque silence, et qu'on n'entend nulle part le nom d'Allah, pas une oreille.
  **La référence d'un verset ou d'un hadith se lit maintenant dès que l'arche s'ouvre.** Avant le 25/12 à 16 h, elle n'arrivait qu'après le dernier mot dit. Mesuré sur les films finis : lisible au moins 2,3 s dans les 1, 4, 15, 16, 17, 26, 34, 35, 63 et 66 ;
  trop vite dans la 106 (0,4 s), la 14 (0,6 s, prévue le 1er janvier), la 99 (0,7 s), la 7 (1 s), la 5 (1,3 s) et la 2 (1,4 s). **Le pilote, 25/12, 16 h 14** : refaire la 14, la 5, la 99 et la 7 (« même voix, mêmes textes, seulement la référence visible assez longtemps, deux secondes au moins »), les mettre sur la page à côté de l'ancienne.
  « L'échange dans les publications prévues se fait quand il les a gardées ; s'il n'a rien répondu le 30 au soir pour la 14, préviens-moi avant de toucher à quoi que ce soit. » Et : « N'étends rien aux hadiths sans sa réponse. » Fait le jour même : deuxième partie de la page (documents `v14`, `v05`, `v99`, `v07`), l'ancien passage puis le nouveau (la 14 passe de 0,6 à 4,7 s, la 5 de 1,3 à 7,7, la 99 de 0,7 à 4,9, la 7 de 1 à 7,3 ; son identique) ;
  films dans la réserve, au même endroit que les vingt (la nouvelle 14 : `bb508485b64a695a` ; la nouvelle 24 : `996ad270f65f20a7`). Un rappel ramène la session le 30/12 à 19 h ;
  un lien vers la page est en haut de « Vos vidéos ». Les vidéos déjà en ligne ne se remplacent pas.
- **25/12 au soir : le grand film des parents est sorti.** Facebook à 18 h 07 (l'envoi d'une vidéo de 3 min 30 par Metricool, en « vidéo », est prouvé : compter sept à huit minutes), YouTube à 18 h 33. TikTok : en ligne le soir même, épinglé en haut du compte (vu
  par la session des réseaux à 20 h 31 ; le compte montre 12 vidéos à un visiteur, 11 avant le film). **J'ai dit le contraire pendant trois heures** : je surveillais un numéro provisoire de l'outil. `voir.py` le refuse désormais, et `voir.py --compte` compte les vidéos visibles. Adresses et détails : `outils/video/serie-voix/publication/sortie-film-parents.json`. **« Published » dans l'outil ne veut pas dire visible : ouvrir la page comme un visiteur avant de l'annoncer.**
- **25/12, 20 h 20, le pilote rapporte une consigne du directeur : l'académie n'est pas que pour les enfants.** Il a changé lui-même le titre du grand film sur YouTube (« … pour enfants et adultes … »). Tous les textes programmés à partir du 26 ont été relus : seuls
  trois des quatre petits films se trompaient de public (« S'il tombe malade ? » le 27, « Et le lien ? » le 28, « Où va l'argent ? » le 29), dans leur texte **et** à l'écran, au-dessus de l'adresse. Accord du pilote à 20 h 29 : « Les inscriptions sont ouvertes, pour enfants et
  adultes : … » et `#musulman`. **Fait le 25/12 entre 20 h 48 et 21 h 10** : la fabrique a refait la dernière ligne à l'écran (« Inscriptions : enfants et adultes »), même son, même durée ; texte et film changés en une seule modification dans les huit publications, copies relues une par une. **Reste « Et le lien ? » sur YouTube**, à créer le 26 après 18 h 40 avec le nouveau film. « C'était bien. » ne change pas. Le texte du grand film
  déjà sorti : le pilote le demande à la session des réseaux. Les textes et les numéros sont dans `sortie-film-parents.json` ; les anciens films (« Inscrivez votre enfant » à la fin) y sont sous `jamais_plus`.
- **25/12, 22 h 28 : sur TikTok, le grand film n'est visible qu'en Arabie saoudite.** Sa vraie adresse (session des réseaux) : https://www.tiktok.com/@rewayah.academy/video/7723304187857095937. Bloqué en France, en Belgique, en Guinée, au Sénégal, au Royaume-Uni et
  aux États-Unis ; Canada : pas de réponse. Nos onze autres vidéos s'ouvrent. Cause très probable, pas prouvée : le passage sur les cartes (règlement de TikTok sur les contenus commerciaux). **« Où va l'argent ? » (29/12, TikTok 18 h) contient le même passage** : la
  fabrique en a fait une version pour TikTok seulement, sans lui (17,6 secondes), vérifiée à 23 h 47. **Elle ne sort pas avant l'accord du directeur**, qu'il donne sur sa page « Sortir le film des parents » (carte ajoutée à 23 h 53 ; le pilote lui en parle le 26 après 18 h 30, avec le résultat de l'essai) : tant que `accord` est vide dans `version_tiktok` (`sortie-film-parents.json`), `film.py` refuse de la poser. Lundi 28 à
  19 h (rappel posé) : sans accord, mettre cette seule publication en brouillon et prévenir le pilote ; Facebook et YouTube gardent leur film. Le pilote a transmis la demande de révision du grand film à la session des réseaux. Rien n'est retiré ni renvoyé. L'essai qui
  tranchera : « C'était bien. », le 26, regardée depuis la France et la Guinée juste après 18 h ; bloquée elle aussi, elle prouverait que la cause n'est pas les cartes.
- **Écoutés en entier le 25/12** : le grand film des parents et « J'arrête » (24). La voix n'y dit ni le Coran, ni une invocation, ni le nom d'Allah.
- Les deux phrases juridiques vont à la session « Lancement final » ; **ne plus toucher au site**, une session dédiée s'en occupe.
- **Mises de côté, sans date** (`RETENUES` et `RAISONS` dans `listes.py`), seize au 23/12 à 14 h 30 : 79 à 85 et 109 (elles parlent de maman, comme la mini-série « Chut, maman a cours » ; la 83 en dévoile la fin et en
  sera l'épilogue ; la 109 en est l'idée même) ; 96, 104, 105 et 106 (une bourse, des élèves avancés) ; 116 (le directeur a gardé, mais écrit « Rien compris » : le pilote l'a retirée) ; 87, 88 et 94 (retirées par cette session, à la
  demande du pilote : la première phrase de la 87 demande de connaître la sourate Quraysh ; dans la 88 l'aigle est un petit oiseau ; dans la 94 des Corans semblent posés par terre). Ne pas les présenter, ne pas les programmer.
- **Ce que le directeur a jugé le 23/12, de 13 h 48 à 13 h 53 (UTC)** : gardées 95, 108, 89, 111, 101 et 56 (sa remarque sur la 56 date de la veille et parle de l'ancienne version) ; 116 « Rien compris » ; rien sur la 91. En tout : 89 gardées sur 116.
- **Le même jour, de 20 h 51 à 20 h 57 (UTC)** : gardées 86, 90, 91, 92, 97, 98, 99, 100, 107 et 112, et les 7 et 34 corrigées (leurs deux remarques datent de la veille et parlent des anciennes versions). En tout : **99 gardées sur 116, et plus aucune vidéo prévue n'attend son accord** (il reste à choisir la version de la 35)
  (93, 102 et 103 : « J'adore », sans toucher le bouton). Fait le 24/12 (`gardees.json`) : plus aucune vidéo du plan n'attend son accord, sur la page comme dans le Drive.
- **La leçon de la 116** : une vidéo qui tient sur un jeu de mots français n'est pas comprise. Sa règle du 19/12 le disait déjà : « aucune tournure qu'un parent qui parle mal le français ne comprendrait pas ».
- **En tête de sa page depuis le 23/12, 14 h 31** (demande du pilote) : des paquets de cinq (`PAQUETS`), les meilleures d'abord, avec un avis franc d'une ligne sous chacune (`FRANC`). Paquet 1 : 92, 112, 99, 97, 91. Paquet 2 : 98, 86, 107,
  100, 90. Puis 34 et 7, refaites et pas revues. Le paquet suivant s'ouvre par un bouton, quand le premier a toutes ses réponses. À la prochaine fournée, remplacer les deux listes.
- **Relire ses choix** : le pilote le voudrait toutes les deux heures. Un rappel répété a été refusé : ne pas le contourner. Lecture après chaque publication, et à chaque message du pilote.
- **D'où viennent les voix** (preuves et mesures : `outils/video/README.md`) : les 116 vidéos emploient deux voix libres de Kyutai. Les anciennes, `jessica_ref24` et `ref_b`, viennent de l'outil Piper ;
  elles ne sont que dans les premières versions du 21/12, jamais publiées. **Plus jamais employées** (pilote, 23/12) ; les fichiers privés restent où ils sont.
- **La licence de l'outil de montage** : gratuite à trois personnes, payante dès la quatrième, enseignants payés compris (`outils/video/README.md`). Le directeur a répondu : trois fondateurs aujourd'hui, des
  salariés vont arriver. **Décision du pilote (23/12, 10 h 51) : plus rien de neuf ne se fabrique avec cet outil.** Les 116 vidéos faites et les publications programmées ne bougent pas. Les prochaines passeront par
  l'outil libre de la mini-série, quand il sera prouvé ; le pilote dira quand. **Ne pas contacter l'éditeur.**
- **L'outil libre est éprouvé** (23/12, 14 h ; branche `claude/mini-serie-bilal-khadija`, `outils/video/studio/src/serie-animee/MOTEUR.md`). `node src/serie-animee/outils/courte.mjs S-v36 film.mp4` refait une vidéo sans changer un seul de nos
  fichiers. La 36 et la 69, contre les films publiés : même nombre d'images, ressemblance 0,999 en moyenne et 0,998 au plus bas, son superposable (0,9998), 48 s chacune. **Bon pour nos vidéos dessinées.** Quatre corrections, essayées ici sur une
  copie et envoyées à la session de la mini-série (à elle de les mettre) : un éclair noir à la fin de chaque plan filmé ; `trimBefore` ignoré (un plan qui commence au milieu repart du début) ; couleurs un cran trop bas (blanc 252, 255, 252) ;
  fichiers 42 % trop lourds (`crf` 18 pour les courtes). **Fait le même jour** : `usine.sh` (rendre et planche)
  passe par lui, avec ses fichiers et les quatre corrections ; le contrôle des types (`paths` dans `studio/tsconfig.json`) arrête tout réglage que l'outil ne connaît pas ; `planche.mjs`, `rendre.sh` et `autre_voix.sh`, qui appelaient l'ancien,
  sont supprimés. Éprouvé : une planche de quatre vidéos en 4 s, la 86 refaite en entier. **Quand la mini-série pousse sa version** : `git checkout origin/claude/mini-serie-bilal-khadija -- <les sept fichiers de studio/src/serie-animee/>`,
  puis `npx tsc`, une planche et une vidéo ; elle seule écrit ces fichiers. Personne, à part des machines, n'a regardé ces films : le dire avant la première publication. Aucune vidéo publiée n'est retirée ni remplacée.
- **Deux faits mesurés le 23/12** : le violet des vidéos en ligne est un peu plus clair que celui de la marque (137, 96, 236 sur YouTube au lieu de 134, 82, 230 : l'ancien outil n'écrit pas comment lire ses couleurs) ; et **Facebook ne tient pas compte
  de l'instant de couverture demandé** : il a montré la première image pour la 36, la 69 et la 75, et un moment du milieu pour la 2 (24/12). **Avec une image jointe par Metricool, il montre exactement la nôtre** (la 40, 24/12 à 18 h 30, comparée pixel par pixel). Sans elle, la première image doit toujours être belle et lisible, mais ce n'est pas une garantie. YouTube choisit tout seul ; TikTok, lui, garde l'instant demandé (vérifié le soir même). Pour la série, décidé par le pilote : la couverture aussi en toute première image, à prouver sur un essai (`RANGEMENT-SERIE-2026-12-23.md`, point 4).
- **Aucune nouvelle vidéo sur un texte qui n'est pas passé par le pilote** (le directeur, 23/12 : « les gens ne vont jamais abandonner Netflix pour les versions actuelles »). Une session « Écriture » écrit les scénarios ; elle lit la page
  du directeur pour apprendre ses goûts : ne pas changer la page sans prévenir le pilote. Au 23/12, aucun texte n'attend : les 116 sont fabriqués. **La douzaine de jeudi ne s'écrit pas ici.** Le travail de cette session d'ici là : suivre les
  publications programmées, lire les « Je garde » du directeur le jeudi 24/12 après 20 h, vérifier les textes et enregistrer les voix que le pilote envoie.
- **La promesse de la 93** (lire un prénom des commentaires) : à tenir dans la douzaine de jeudi s'il y a un vrai commentaire ; sinon le dire au pilote. Jamais ce prénom dans le dépôt.
- **L'image « Comment ça marche ? » n'est épinglée nulle part** (vérifié le 23/12 dans Metricool et Buffer : Facebook, Instagram, TikTok ; X et les « À la une » ne se vérifient pas d'ici ; une publication Facebook du 20/12, classée « lien », sans texte ni image, n'a pas pu être lue). C'est un dessin
  du 4 novembre, jamais publié, dans la planche « style Silhouette » (« Épinglé 2 »). Il dit encore « dès trois inscrits » et « rien n'est facturé avant son ouverture » : **ne pas le publier tel quel**.
  Marqué « Ne pas publier. Texte à corriger. » le 23/12, et « trois » retiré ; la phrase du paiement attend celle des conditions, mot pour mot (session Application). À épingler quand elle sort (3 janvier, 18 h 30) : la vidéo 11, « Comment s'inscrire » ; c'est un geste à la main, nos outils n'épinglent pas.
- La pause est levée (le directeur, 23/12, 13 h 56 : il reste 90 % du quota). Il reste à faire : les adresses des vidéos publiées, après chaque sortie (`publication/voir.py`). Prévenir le pilote quand la page change.
- **Le Drive dit la même chose que la page** (23/12, 18 h 57 : 116 lignes comparées une à une, aucun écart). Les dates n'y sont plus écrites que dans le tableau ; elles sont sorties des onze documents de textes. Après chaque
  changement du plan : `drive.py --dates` (marche en tête du fichier).
- **L'adresse TikTok d'une vidéo** : la lire dans `publicUrl`, quand Metricool dit `PUBLISHED`. Tant qu'il dit `AWAITING_CONFIRMATION`, le numéro qu'il montre est provisoire et faux. Erreur du 23/12 : la 75 était en ligne depuis
  18 h 31 ; je l'ai crue absente pendant une heure, parce que je surveillais ce numéro provisoire.
- **Les couvertures des livres et la page de maquettes** (23/12, demandées par le directeur) : https://claude.ai/artifact/QQLi96Ni3nwZV9itQMjUFc. Il a demandé une couleur par livre et le nom traduit en petit, puis choisi « Le jardin »
  (22 h 00 UTC) : fait. Les images et la consigne pour l'application : `outils/couvertures/` ; six livres depuis 22 h 21, « Apprendre à lire » en réunit trois. Il reste sa relecture des six noms arabes et de leurs traductions, en tête de cette page : **lire la collection `noms` avec ses autres choix**. Les images de cette page servent aussi au film des parents (la fabrique les lit par
  leur nom). Tout est dans `docs/current/MOUSHAF-ET-COUVERTURES-2026-12-23.md`.
- **Ranger la série au milieu des courtes** (demande du directeur, 23/12) : décisions du pilote et sources citées dans `RANGEMENT-SERIE-2026-12-23.md`. Aucune date : ne rien réserver, ne rien déplacer.
- **Le dépôt GitHub est public**, et c'est voulu par le directeur : aucune voix, aucune vidéo, aucun prénom d'une vraie personne.
- **Le contrôle des sons a deux machines** (23/12, 20 h 30) : une faute n'en est une que si les deux l'entendent. La première, seule, avait donné une fausse alerte sur l'adresse du site, corrigée auprès du directeur et de la mini-série.
  Rejoué sur les 1 397 phrases des 116 vidéos : deux vraies fautes restent, la 35 (« l'enseignent » dit « l'enseignant ») et la 83 (« ils rient » dit « ils rien » ; elle est de côté, la version illustrée la remplacera).
- **Cinq vidéos corrigées** (71, 77, 57, 3, 10) : sur la page du directeur, sur le Drive (sauf la 3, trop lourde) et, pour la 71, dans les deux publications programmées. Les anciennes versions sont dans le dépôt privé, `videos-2026-12-22/`.
- **La 35 attend le oui du directeur** (hadith, prévue le 8 février). En tête de sa page depuis le 23/12, 21 h 40 : la phrase avant, la phrase après, puis « Je garde la corrigée » ou « Je garde l'ancienne » (`COMPARER`, dans `listes.py`). Sa réponse
  arrive dans `avis/v35-corrigee` (`choix` : `corrigee` ou `ancienne`) ; l'ancien « Je garde » de la 35 n'a pas bougé. S'il garde la corrigée : reprendre le film dans le dépôt privé
  (`serie-2026-12/videos-corrigees-2026-12-23/attente-v35/`), refaire l'aperçu, la pleine définition et le Drive, puis vider `COMPARER`.
- **Le Moushaf, l'ouverture des livres et leurs couvertures** (le directeur, 23/12, 20 h 50 ; hors des vidéos, mais demandé ici) : sa phrase entière, la proposition et l'essai à toucher sont dans
  `docs/current/MOUSHAF-ET-COUVERTURES-2026-12-23.md`. Partage décidé par le pilote : cette session fait les échantillons et l'essai, **ne touche pas à l'application** ; le pilote fait coder et met les supports en ligne.
- **Les vignettes** (le directeur, 24/12, dit par le pilote : « tu ne penses jamais aux thumbnails même pour les vidéos déjà publiées, et pourtant c'est important, ça doit attirer l'œil et donner
  envie de cliquer ») : une vignette pour chaque vidéo, un seul style avec les films de la fabrique, rien changé en ligne sans lui. **Style gardé par le directeur le 24/12 à 5 h 29** (36, 69, 75). Trente-deux sont
  dessinées, toutes celles qui partent jusqu'au 1er janvier, plus les douze gardées le 23/12. Elles sont sur sa page, https://claude.ai/artifact/RYxDQBZevKDYGCMHRuRiF8 (collection `avis`).
  **Les trente-deux sont gardées** (24/12, 5 h 51). Le pilote, 24/12 à 5 h 27 : poser l'image sur Facebook avant le départ, seulement pour une vignette « Je garde » ; TikTok, aucun film déjà programmé n'est touché ; les prochains films commencent par leur vignette,
  un clin d'œil. Marche exacte : compétence `videos-rewayah`, section 11.
  **Où on en est le 24/12 à 9 h 30** : l'image est jointe aux six publications 40, 66, 71, 65, 50 et 24 (relues, images identiques aux nôtres). La 2 est sortie à 9 h 06 **sans** la sienne (approbation jamais donnée, session arrêtée).
  À changer à la main par le directeur, en tête de sa page : 36, 69, 75 et 2 sur Facebook ; sur YouTube, chaque vidéo une fois sortie. Le pilote, 6 h : la 74 oui (Facebook seulement ; **fait et relu à 9 h 21** : même texte,
  même heure, fichier identique au nôtre, TikTok inchangé) ; la 14 « pas maintenant ; elle attend la preuve
  de la 2 et de la 74 […] je ne veux aucune publication retirée sans cette preuve ».
- **Les dix du 27/12 au soir au 1er janvier (74, 18, 43, 26, 55, 15, 46, 28, 42, 14) partent par Buffer, qui n'accepte pas d'image pour Facebook.** Les faire passer par Metricool ne marche pas en décembre : son offre
  gratuite ne **publie** que vingt fois par mois (un réseau, une fois ; compteur remis à zéro le 1er), et ses vingt de décembre sont prises par nos dix premières vidéos ; une vingt et unième ne partirait pas. Seule la 14
  (1er janvier) pourrait y passer. L'autre chemin : donner à Facebook, dans Buffer, le même film qui commence par sa vignette, un clin d'œil ; chaque réseau y a sa propre publication, TikTok ne bouge pas.
  **Rien n'est déplacé sans le oui du pilote.**
- **Plus de nouvelles sessions** (ordre du directeur, 23/12 au soir, dit par le pilote).
- **La mini-série est rangée, sans être jetée** (ordre du directeur, dit par le pilote le 24/12 à 19 h 55) : ne programmer aucun épisode, « Elle triche ! » compris. Vérifié à 20 h 28 : aucun n'est dans une file, ni en brouillon.
- **Le film pour les parents** (directeur, 24/12, 10 h 18 : « étudier mes réseaux pour savoir quand et comment la publier » ; puis, relayé par le pilote à 10 h 48 : « C'est un film de promo pour avoir des élèves avant le 1er de l'année, donc il est
  déjà en retard ») : étude, plan, textes et réponses sur une page privée, « Sortir le film des parents » (compétence `videos-rewayah`, §12). **Il a gardé les cinq films** le 24/12 entre 10 h 49 et 10 h 50. Un petit film chaque soir à 18 h en Guinée, du 25 au
  28 décembre ; le grand le mardi 29 si la scène du jeu est filmée lundi, sinon le mercredi 30, en français seul. De sa main : le premier petit film et le grand sur Facebook, quatre messages privés, l'image sur YouTube. Calendrier, déplacements et limites des outils :
  `publication/sortie-film-parents.json` ; préparer une publication : `publication/film.py`. **Feu vert du pilote le 24/12 à 11 h 10**, après le directeur : « on doit vite la publier ». Les quinze déplacements sont faits et relus (11 h 14) ;
  **les quatre petits films sont programmés depuis 11 h 29** (numéros dans le même fichier ; il reste à ajouter le quatrième sur YouTube le 25 au soir, Buffer n'en garde que dix d'avance). Leurs fichiers : dépôt privé, `serie-2026-12/courts-parents/`.
  **Refaits le 24/12 au soir** : le directeur trouvait que les voix s'accéléraient. La fabrique a refait les quatre films (mêmes textes ; 38, 28, 51 et 29 secondes au lieu de 31, 24, 45 et 31), le pilote les a contrôlés et a confirmé par écrit à 19 h 12 ; les dix programmations
  les portent depuis 19 h 18, relues dans les deux outils (copies identiques). Sa page donne le nouveau « C'était bien. » à poser sur Facebook. **Ne jamais reprendre un ancien film** : les bons numéros, tailles et empreintes sont dans `publication/sortie-film-parents.json` (`nouveau_film`). **Le directeur a validé le grand film** le 24/12 au soir (dit au pilote ; vaut « Je garde ») : la version de 3 min 28, **sans la scène du jeu** (elle ira dans une version suivante). Fichiers finals (3 min 30) acceptés par le pilote le 24/12 à 20 h 48, empreintes vérifiées ; « Où va l'argent ? » a pris le mardi 29. **Il sort VENDREDI 25 à 18 h** (et plus samedi) : le directeur l'a demandé à sa session des réseaux le 24 au soir (« doit être demain car elle est déjà en retard »), le pilote l'a confirmé à 21 h 31. Programmé et relu sur TikTok, YouTube (posé par cette autre session) et **Facebook par l'outil, en « vidéo »** (un réel s'arrête à 90 secondes ; premier essai, à regarder vendredi à 18 h 05). « C'était bien. » prend le samedi 26. **Heures, depuis le 24/12 à 23 h 25** : YouTube à 18 h 33 le 25, 18 h 40 le 26, puis trois minutes de plus chaque jour (Buffer refuse deux envois en 24 heures) ; Facebook à 15 h 30 les 27, 28, 29, 30, 31 décembre et 3 janvier (la session des réseaux, accord du pilote : ne pas les remettre à 18 h). **Le 25/12 au matin**, la fabrique a refait une carte du grand film et de « S'il tombe malade ? » (« date fixée par l'application » était devenu faux dans la nuit) : les six programmations portent les films corrigés depuis 8 h 12, empreintes relues. « La chaîne » est décalée au 4 janvier à 9 h, faute de réponse sur « paix et salut sur lui ». Numéros et règles : `publication/sortie-film-parents.json`.
  Titre, texte, chapitres et sous-titres sont prêts (`film.py`, `chapitres_film.py`). Une session des réseaux s'ouvre sur l'ordinateur du directeur jusqu'au 5 janvier : sa passation est `PASSATION-RESEAUX-2026-12-24.md`. Le fichier qui part dure 3 min 30 : deux bandeaux y restent plus longtemps, mêmes voix, mêmes phrases. Vignette : « On ne lui dit pas. ». **Ne plus parler du jeu nulle part**, ni « Il croit qu'il joue. » Aucune date de rentrée n'est décidée nulle part : les textes disent « Les inscriptions sont ouvertes », jamais « en janvier », ni un nombre de places.

## 00 ter. Contrôle de la journée, demandé par le directeur (22/12/2026 au soir)

« Vérifie bien que tu as fait tout ce qu'on t'a demandé aujourd'hui. » Chaque demande, relue une par une :

| Demande | État, avec sa preuve |
| :--- | :--- |
| Dialogue plus chaleureux, voix vivantes, bruits de transition moins forts | fait, approuvé (« Les voix sont bien ») |
| Au moins cinquante vidéos | fait : 116 |
| Une compétence pour toutes les sessions futures | écrite ici ; envoyée au directeur le 22/12 au soir en un fichier (`videos-rewayah.plugin`) : il touche « Save plugin » sur la carte pour la ranger dans son compte, car une session qui part de `main` ne la voit pas (SavePlugin refuse depuis une session dans le nuage) |
| Numéro WhatsApp « où c'est nécessaire » | fait dans les vidéos et les textes, et **en ligne sur le site** depuis le 22/12 à 23 h 04 (page Contact, cinq langues, relue le 23/12) |
| Facturation plus claire | fait dans les vidéos, et **en ligne sur le site** depuis le 22/12 à 23 h 04 (cinq langues, relu le 23/12). Restent deux phrases juridiques, qui attendent son accord : `SITE-A-METTRE-EN-LIGNE-2026-12-22.md` |
| « À exploiter » sur vingt vidéos | fait ; les 47 et 64 avaient été oubliées, reprises le soir même (113 à 116) ; Ramadan (39) prévu début janvier |
| Corriger les 2, 7, 34, 56 | fait ; la 56 est gardée le 23/12 à 13 h 53, la 7 et la 34 à 20 h 57 (UTC) |
| Publier deux par jour, quotas gratuits | commencé : la 36 est en ligne sur trois réseaux ; dates jusqu'au bout dans `plan.json` |
| Mots-dièse, descriptions | fait pour toutes ; les titres YouTube manquaient pour 102 vidéos, écrits le soir même |
| Autres outils gratuits | YouTube relié ; Instagram possible en janvier (vingt par mois avec Metricool), s'il dit oui |
| Style transmis aux supports, puis ses remarques sur leurs leçons | fait, mot pour mot, le 22/12 au soir : lettres, ablutions, Coran (`docs/current/SUPPORTS-BIBLIOTHEQUE/PAROLES-DIRECTEUR-2026-12-22-SOIR.md`) |
| Session de la mini-série | lancée. À 21 h (UTC), elle rapporte que le directeur a vu le premier pilote et a écrit « j'ai rien compris. Normalement c'est par ça on commence, non ? » : production arrêtée. Le nouveau format (Bilal et Khadija racontent et jouent tout, l'illustration au-dessus) est gardé, et l'histoire réécrite en douze soirs : la session attend son oui avant de tourner la suite (23/12, 2 h 35). La suite se lit dans son propre état. Rien au calendrier ; les vidéos 79 à 116 ne changent pas. **Ses cinq décisions sur le récit** (`docs/current/marque/mini-serie/ETAT-MINI-SERIE.md`, branche `claude/mini-serie-bilal-khadija`) valent aussi pour les prochaines vidéos courtes : on accroche dès la première phrase, on sait d'où l'on vient avant dix secondes, l'histoire d'abord, l'image ensuite |

## 00 bis. Le message du directeur du 22/12/2026 (après avoir gardé les 78 vidéos), mot pour mot

> Pour la facturation on garde ce qui est sur les vidéos normalement ça correspond à ce qui est sur le site, qui dit qu'on ne facture que quand on a
> débuté. Donc on paye mais rien n'est prélevé avant le début des cours... Mais tu peux changer pour être plus claire. Je t'ai laissé plusieurs
> commentaires sur les champs à modifier. Quand je dis c'est à exporter, ça veut dire que je suis d'accord pour la vidéo, mais il faut pousser le sujet
> pour avoir plusieurs vidéos qui parlent du sujet, qui ratissent tous les coins et recoins de ce sujet, et ainsi de suite. Je veux aussi qu'on exporte
> bien les interactions entre les deux personnages. C'est adorable. Donc il faut exploiter bien, il faut écrire des petits scénarios pour donner envie
> aux gens de les regarder, évoluer ensemble, discuter ensemble, traiter des sujets ensemble. Il faut oser parfois toucher des sujets. C'est pas grave,
> il faut oser. Donc il faut que le public s'identifie aux deux personnages, qu'on puisse les suivre petit à petit. Oui, et il faut qu'il y ait de
> l'humour. Parfois tu ajoutes de l'humour, c'est bien. Il faut exploiter cela. Là on a trouvé notre bon filon. Nos deux personnages, les voix sont
> bien, sont bonnes, ainsi de suite. Donc on l'exploite à fond. Ça ne veut pas dire que tu dois changer les vidéos. Les vidéos, elles sont confirmées.
> Les rares à modifier sont très peu. Donc ça veut dire qu'on continue. Et surtout, il faut commencer à publier dès maintenant. Perso, je propose 2
> vidéos par jour, si c'est possible, matin et soir. Tu as quelques outils qui sont connectés. Metricool, c'est pas qui d'autre, c'est Bluff ou Block,
> j'ai oublié le deuxième outil, qui te permet de publier sur ma page TikTok et Facebook. Tu utilises les quotas gratuits. S'il y a d'autres outils qui
> sont gratuits, tu les proposes, je les connecte. Tu cherches les mots et les hashtags qui vont attirer les musulmans. Parce que d'abord, il faut
> attirer les musulmans. Et parmi ces musulmans, il y aura des gens qui veulent lire. Sauf si tu penses que je me trompe. Dans certaines vidéos, je
> pense 2 ou 3, je t'ai dit de transférer le style à la session qui s'occupe de support. […] D'ailleurs, je viens de me rendre compte, il faut donner
> tout ça à une nouvelle session, mais cette session nouvelle, une session qui va être […], mais tu la pousses, elle, à lire l'ancienne session
> qui avait commencé ses supports. La session, elle est là, elle n'est pas archivée, pour ne pas repartir de zéro. J'espère que tu m'as compris. Je ne
> voudrais pas me répéter.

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
| Références des voix de synthèse | HF privé, `serie-2026-12/references-voix/` : `ref_b-sayyid-bilal.wav`, `jessica_ref24-sayyida-khadija.wav` (voix A choisie par le directeur), `siwis_ref24.wav` (voix B, refusée). **Abandonnées le 22/12, ne plus les employer** (droits : `outils/video/README.md`) |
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
- (Ancien outil, plus employé depuis le 23/12 : voir §00 quater.) Rendu : `npx remotion bundle src/index.ts --out-dir /tmp/b --log=error` puis `npx remotion render /tmp/b V04 out/v04.mp4 --concurrency=3` ; image fixe : `npx remotion still /tmp/b V04 x.png --frame=300 --scale=0.3` ; planche : `ffmpeg -i x.mp4 -vf "fps=1,scale=120:-1,tile=12x5" -frames:v 1 planche.png`.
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
- **Voix** : uniquement des voix de synthèse. Celles du 21/12 (`ref_b`, `jessica_ref24`) sont **abandonnées** ; les voix approuvées le 22/12 sont dans la compétence `videos-rewayah`, section 5.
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
