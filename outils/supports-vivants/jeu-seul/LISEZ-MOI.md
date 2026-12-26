# Le jeu « Les points », seul sur une page

Le vrai jeu de l'application (branche `claude/jeu-des-points`, demande #1101), sans compte ni serveur, pour l'essayer et le filmer avant qu'il soit en ligne. Accord du pilote, 26/12/2026, 0 h 34 : page privée, « aucune clé, aucune adresse de serveur, aucun nom réel », une ligne qui dit que c'est un essai et que rien n'est gardé, aucune voix de synthèse.

- **La page** : https://claude.ai/artifact/PhVdbvXNyi7da8seqtQURH, au compte du directeur seulement. Son bouton « Jouer » est aussi sur la page de relecture, au-dessus des images du jeu.
- **Rien n'est filmé pour publication avant le « Oui » du directeur sur le jeu** (pilote, 26/12/2026, 0 h 47).
- **Pas prouvé** : personne n'y a joué sur un vrai téléphone. Les deux moteurs de dessin (Chrome, et celui de Safari et de Firefox) ont été essayés le 26/12/2026, dans Chrome.

## La refaire, si un dessin ou un mot du jeu change

1. Prendre une copie de l'application sur la branche du jeu, avec Flutter prêt (`dart run slang`, `build_runner`).
2. `bash construire.sh <la copie> <un dossier neuf>` : construit, garde les vingt fichiers utiles (18 Mo) et refuse une clé, une adresse de serveur ou un son. Trois minutes.
3. `node essai.js <le dossier>/page` : une partie entière au doigt pour un enfant, un adolescent et un adulte, dans un navigateur qui refuse tout ce qui n'est pas dans la page. Deux minutes. Puis `MOTEUR=plein node essai.js …` : la même chose avec le moteur de dessin que charge un iPhone.
4. Mettre à jour la même page (même adresse), puis prévenir la session du film si un écran ou une phrase a changé : elle filme la leçon 1, âge « enfant », à 390 points de large.

`entree.dart.txt` est le petit écran « Qui joue ? ». `construire.sh` le pose dans la copie sous le nom `lib/zz_jeu_seul.dart` : il n'entre jamais dans la branche du jeu.
