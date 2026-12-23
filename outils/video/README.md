# Boîte à outils des vidéos promotionnelles (19/12/2026)

Demande du directeur (19/12/2026) : analyser les 9 outils d'une vidéo de la page CENIT, installer ceux qui servent, proposer mieux quand il existe, et ce qui manque, pour des vidéos de niveau agence sans payer.

## Pour le directeur

**Ce qui est prêt.** Trois outils gratuits sont installés et ont marché ici, sur une vraie vidéo d'essai (`exemples/essai-remotion-chatterbox.mp4`, 5 secondes, format story) :

- **L'animation** : c'est l'outil qui fait le gros du travail. La vidéo de CENIT n'est pas faite par une IA qui invente des images : ce sont des cartes, des textes et des icônes qui bougent proprement. C'est exactement ce que demande notre style (aplats violets, arches, Bab qui saute). **Depuis le 23 décembre 2026, on le fait avec notre propre outil, gratuit quel que soit le nombre de personnes.** L'ancien (Remotion) devenait payant dès la quatrième personne, enseignants payés compris.
- **La voix off** : Chatterbox, l'outil cité dans la vidéo. Il parle français, il marche sans carte graphique, et il peut reprendre une voix à partir de quelques secondes d'enregistrement.
- **Les sous-titres** : ils sont écrits automatiquement à partir de la voix, mot par mot, comme dans la vidéo de CENIT.

**Ce que je déconseille.**

- *Open Higgsfield* (images et vidéos par IA) n'est pas gratuit : c'est seulement une façade, il faut payer une clé chez un autre service, et plusieurs copies circulent sous ce nom, dont une signalée comme dangereuse. Pour les rares images dont on aurait besoin, notre compte Hugging Face donne un petit quota gratuit chaque jour.
- *OpenSEO, AppFlowy, Plane, Cal.com, Chatwoot* ne servent pas à faire des vidéos. Les rendez-vous et les messages existent déjà dans l'application : les installer créerait des doublons.
- *Handy* (dictée sans Internet) ne fait pas de vidéo. Il peut vous servir à dicter sur votre ordinateur, si vous le voulez.

**À installer sur votre ordinateur, pas ici.** *Cap* (remplaçant gratuit de Loom) pour filmer l'écran de l'application. Pour les écrans de l'application, je peux aussi les filmer moi-même avec les vraies polices.

**Votre voix (19/12/2026).** Votre enregistrement de 53 secondes suffit : j'en utilise 15. Le clone vous ressemble à 94 %, contre 65 % pour une voix ordinaire. Le projet sur GitHub est public, donc votre voix n'y est pas : elle est rangée dans un dossier privé de votre compte Hugging Face. La voix garde votre débit et vos pauses naturels : rien n'est ajouté ni ralenti (les deux ont été essayés et refusés le 19/12). Elle passe ensuite par un traitement de studio : bruit nettoyé, voix égalisée, « s » adoucis, volume réglé pour les réseaux sociaux. Chaque phrase est réécoutée par la machine et refaite si elle ne dit pas le texte. Pour que « Rewayah » et « Coran » soient bien dits, l'outil les écrit autrement avant de parler (« Riwaya », « Corane ») ; en arabe, le nom se dit « أَكَادِيمِيَّةُ الرِّوَايَةِ ». **Tout texte arabe s'écrit entièrement vocalisé (harakats) et grammaticalement relu** (directeur, 19/12/2026) : l'outil prévient s'il en manque. Chaque voix doit être réécoutée avant publication.

**Effets sonores et bruits de fond (19/12/2026).** Aucun des 9 outils de la vidéo n'en faisait. L'outil ajouté fabrique un effet ou une ambiance à partir d'une phrase, jamais de musique ; il est gratuit pour nous (moins d'un million de dollars de revenus par an) ; comptez environ 7 minutes par son. Freesound est écarté : sa clé gratuite interdit l'usage commercial.

**Dans toutes vos sessions.** Les outils s'installent maintenant tout seuls au démarrage de chaque nouvelle session de votre environnement par défaut. Ce n'est prouvé qu'à la prochaine session neuve. L'environnement « praxis-routine » ne les a pas.

**Ce qui reste vrai.** Il n'y a pas de musique dans nos vidéos (décision du style Silhouette) : aucun outil de musique n'est donc proposé. Une vidéo réaliste générée par IA (personnes, décors filmés) de bonne qualité demande une carte graphique puissante ou un abonnement : gratuitement, c'est limité à quelques essais par jour. Notre style n'en a pas besoin.

## Pour les agents

**Sessions cloud : déjà installé dans `/opt/outils-video`** ; copie exacte du script de démarrage : `script-demarrage-environnement.sh` ; arabe : `voix.py "texte vocalisé" sortie.wav directeur ar` ; par le script de démarrage de l'environnement par défaut (19/12/2026) : `.venv/` (Python), `studio/` (Remotion vierge), `voix.py`, `sous_titres.py`. Vérifier : `ls /opt/outils-video`. Si absent (autre environnement, ancienne session) : `bash outils/video/installer.sh`, ou rejouer le script de démarrage.

- Voix du directeur (accord écrit du 19/12/2026, usage Rewayah seulement) : `/opt/outils-video/.venv/bin/python -I /opt/outils-video/voix.py "Texte" sortie.wav` (voix par défaut : `... sortie.wav defaut`). Référence dans le dépôt Hugging Face **privé** `rewayah/voix-rewayah` (`directeur/reference.wav`, 15 s ; original `directeur/enregistrement-original.m4a`), lue grâce à la clé Hugging Face que le proxy de la session ajoute. **Jamais dans ce dépôt GitHub : il est public.**
- Prononciation corrigée automatiquement dans `voix.py` : Rewayah → Riwaya, Coran → Corane (vérifié par retranscription).
- Sous-titres : le texte affiché vient du script écrit, jamais de la transcription (Whisper entend « eux-mêmes » pour « le même ») ; Whisper ne sert qu'aux temps.

| Rôle | Outil | Version testée | Commande |
| :--- | :--- | :--- | :--- |
| Animation, montage, film 1080 × 1920 | **Notre moteur** (React et esbuild, MIT ; Chromium par Playwright, Apache 2.0 ; ffmpeg), depuis le 23/12/2026 | `studio/src/serie-animee/MOTEUR.md` | `cd studio && node src/serie-animee/outils/courte.mjs liste` ; `… courte.mjs S-v36 film.mp4` (50 s pour une vidéo de 35 s) ; tout le reste par `serie-voix/usine.sh` |
| Voix off FR | Chatterbox Multilingual (`chatterbox-tts`) | 0.1.7, torch 2.6 CPU | `.venv/bin/python -I voix.py "Texte" voix.wav [ref.wav]` (environ 2 s de calcul par seconde de voix, plus 40 s de chargement) |
| Sous-titres `.srt` horodatés | faster-whisper (modèle `small`) | 1.2.1 | `.venv/bin/python -I sous_titres.py voix16k.wav sortie.srt` |
| Effets sonores, ambiances (jamais de musique) | Stable Audio Open 1.0 (diffusers 0.43, `.venv-sons`) | 19/12/2026 | `ETAPES=30 /opt/outils-video/.venv-sons/bin/python -I /opt/outils-video/sons.py "description en anglais" son.wav 2` (environ 7 min, 11 s par étape ; modèle de 5 Go téléchargé au premier usage) |
| Assemblage, encodage | ffmpeg | système | `ffmpeg -i video.mp4 -i voix.wav -map 0:v -map 1:a -c:v copy -c:a aac -shortest final.mp4` |

Notes :

- `faster-whisper` 1.2.1 casse avec la version de PyAV installée (`metadata_errors`) : `sous_titres.py` lit le wav lui-même ; convertir d'abord en mono 16 kHz.
- **L'ancien outil de montage, Remotion, ne sert plus** (pilote des sessions, 23/12/2026). `courte.mjs` met `compatible.tsx` à la place du mot « remotion » quand il assemble la page, et `studio/tsconfig.json` fait pareil pour le contrôle
  des types : un réglage que notre moteur ne connaît pas arrête `usine.sh rendre`. Le paquet reste installé (esbuild vient avec lui) mais rien ne l'appelle ; le retirer de `package.json` en y mettant `esbuild` est un ménage à faire quand
  la mini-série aura fini. Les fichiers `studio/src/serie-animee/` appartiennent à la session de la mini-série (branche `claude/mini-serie-bilal-khadija`) : ne pas les modifier ici, reprendre sa version.
- **Sa licence (Remotion, version 4.0.550, relue le 23/12/2026).** Le texte livré avec l'outil (`studio/node_modules/remotion/LICENSE.md`) donne l'usage gratuit, commerce compris, à « an individual », « a for-profit
  organization with up to 3 employees » et « a non-profit or not-for-profit organization ». Il ne dit pas qui est un « employee ». La page de questions de l'éditeur (remotion.dev/docs/license/faq) compte des personnes : « an organization or
  team of individuals with up to 3 people », « as long as your total headcount is 3 or less ». Les conditions de la version 5, pas encore en vigueur, précisent : « Headcount means all personnel, regardless of whether they use the Remotion
  Software », temps partiel et indépendants compris. **Donc : trois fondateurs, c'est permis ; dès la quatrième personne, un enseignant payé compris, il faut payer.** Prix affichés : 25 $ par mois et par personne qui fabrique elle-même
  (« AI agents. Only the people using them need a Seat »), 100 $ par mois au moins quand un programme lance les vidéos (« owning code that programmatically calls […] npx remotion render »), ce que fait notre fabrique. Rien n'oblige à
  retirer une vidéo faite avant. Aucune licence n'a été prise ; ne pas contacter l'éditeur (pilote des sessions, 23/12).
- **D'où viennent les voix des vidéos courtes (vérifié le 23/12/2026).** Aujourd'hui, dans les 116 vidéos : Khadija = `developpeuse-3.wav`, Bilal = `fabieng-enhanced-v2.wav`, dépôt public `kyutai/tts-voices`,
  dossier `unmute-prod-website`. L'éditeur écrit : « our own recordings and you may use them as CC0 ». Ce sont donc des enregistrements de vraies personnes, libres de droits, commerce compris ; nous n'avons pas
  d'accord signé d'elles, seulement cette permission publique. Le modèle Kyutai TTS 1.6B est en CC-BY 4.0. Mesuré : ressemblance de 0,85 à 0,94 avec ces deux voix, jamais plus de 0,75 avec les anciennes.
  **Abandonnées, ne plus les employer** : `jessica_ref24` et `ref_b`, faites avec Piper, voix `fr_FR-upmc-medium` (« jessica », « pierre » ; ressemblance 0,94 et 0,90 avec les échantillons de l'outil). Derrière, deux
  vraies personnes enregistrées pour une université ; licence CC-BY-SA 4.0 : il faut les nommer et partager aux mêmes conditions. Elles ne sont que dans les onze versions du 21/12 (Khadija : 4, 7, 10) et l'essai à deux de
  la vidéo 6, rangés en privé, jamais publiés : ils y restent, et aucune version qui contient ces voix ne sort. `voix_lot.py`, `timbre.py` et `file.sh` refusent désormais de les employer.
  Sources : huggingface.co/kyutai/tts-voices (README, « unmute-prod-website ») et huggingface.co/rhasspy/piper-voices (`fr/fr_FR/upmc/medium/MODEL_CARD`).
- Chatterbox : code sous licence MIT ; Resemble a arrêté son offre commerciale en août 2026, le modèle reste ouvert. Chaque fichier porte un filigrane inaudible. Cloner une voix seulement avec l'accord écrit de la personne. Relire la transcription de la voix générée : un mot peut glisser (« le même » entendu « eux-mêmes » à l'essai).
- Toute vidéo suit `style-silhouette-rewayah` (aplats, Bab, polices DM Sans, Plus Jakarta Sans, Uthman Taha Naskh, fin avec le logo, pas de musique) et `marque-rewayah`. L'essai de `exemples/` est un test technique avec une police système : il n'est pas un modèle à montrer.
- Le studio de `studio/` est le point de départ des vidéos : une composition par vidéo, dans `src/`.

- Script de démarrage : `script-demarrage-environnement.sh` (copie exacte). Il télécharge `voix.py`, `sous_titres.py`, `sons.py` depuis ce dépôt (`main`, sinon la branche `claude/peaceful-babbage-kw51qm`) : **modifier ces fichiers ici suffit**, pas besoin de toucher au script.
- Publicités réalistes (vidéo générée) : Google Flow (Veo), 50 crédits gratuits par jour ; Higgsfield écarté (aucun crédit gratuit, filigrane, pas d'usage commercial en gratuit). Le style Silhouette ne s'applique pas aux publicités réalistes (directeur, 19/12/2026), seulement aux publications ordinaires.
