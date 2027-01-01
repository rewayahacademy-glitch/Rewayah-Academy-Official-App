# Corriger un mot d'« Apprendre à lire »

Pour l'agent qui applique une réponse du directeur. Pilote, 25/12/2026 : « Lis toi-même ses réponses et corrige dans l'heure » ; « S'il change un mot d'arabe : une seule poussée avec tout. »

**Ce qui n'est pas prouvé** : la répétition a été faite sur une copie, jamais sur une vraie réponse. Elle montre le temps et les refus, pas que l'arabe choisi est juste : cela, le directeur seul le dit.

## La répétition du 25/12/2026

| Essai | Temps | Ce qui a refusé |
| :-- | :-- | :-- |
| Rien de changé | 10 minutes, dont 8 d'essais | Rien. Tous les fichiers reviennent au même octet |
| Un mot enlevé dans un petit texte | 9 minutes | Rien. Dix fichiers changent, tous attendus |
| Une ligne enlevée, une ligne ajoutée | 7 minutes, après deux refus | Un mot écrit de mémoire : il n'était pas dans le Mushaf. Puis deux mots sans leur sens en français. Les 445 essais du livre et du cahier passent ensuite : aucun ne compte les lignes à la main |

## Où s'écrit chaque chose

Les fichiers sont dans `outils/supports-classe/`, sur la branche du livre.

| Le directeur change | Où |
| :-- | :-- |
| Un des quatre titres arabes | `assets/i18n/ar.i18n.json`, `livresClasse.parties` (`lettres`, `voyelles`, `lecture`, `sourates`), puis `dart run slang`. Aucune page du livre ne change |
| Un petit texte (T1 à T10), une phrase à nous | `voyelles.json` (chapitres 2 à 5), `lettres.json` (chapitre 1), `lecture.json` (chapitres 6 et 7). « ~ » : l'écriture de tous les jours ; « _ » : une espace dans la même case |
| Un mot du Coran | Le même fichier, « = » devant. **Jamais écrit à la main** : il se copie du Mushaf par programme (`versets.py`), au signe près. Un signe de travers, et la fabrication refuse |
| Une sourate courte | Rien : `sourates.json` est écrit par `sourates.py`, depuis le Mushaf |
| Le sens d'un mot | `sens.json`, partie `sens`. Un mot nouveau sans son sens arrête tout ; un sens qui ne sert plus aussi |

## La marche à suivre

1. Écrire la correction, et rien d'autre. Relire l'arabe dans une image de la page, pas seulement dans le fichier.
2. Refaire le livre : `bash outils/supports-classe/refaire.sh <copie de l'application> <dossier de la page> <port libre>`. Quatorze étapes ; la première qui refuse dit pourquoi. On reprend à une étape en donnant son numéro.
3. **Une ligne enlevée ou ajoutée, avant la mise en ligne** : `EDITION1=1 bash outils/supports-classe/refaire.sh …`. La table des endroits du cahier par élève se refait en première édition, puisque aucun cahier n'est encore parti. **Après la mise en ligne, jamais** : une édition nouvelle (`reperes.js --nouvelle-edition`), sinon les leçons déjà envoyées diraient un autre endroit.
4. Une phrase de « À dire » qui parle d'une ligne changée : la fabrication s'arrête et la montre. On la relit en face du livre, on corrige, puis `a-dire.py … --relu`.
5. Envoyer en une seule fois, **au mot du pilote** pour une demande déjà relue. Dire la nouvelle tête, puis le total de l'essai complet.

## Qui prévenir

- Le pilote, à chaque réponse du directeur, tout de suite.
- La session de l'application, **en même temps que le pilote**, dès qu'une ligne est enlevée ou ajoutée : sa base recopie `tool/reperes_des_livres.csv`.
- Ce qui est posé sur le livre se refait ensuite : le cahier par élève (réunir la nouvelle tête, refaire les repères), les flèches du téléphone couché, le jeu « Les points » s'il s'agit d'une lettre d'une des leçons 1 à 11.
- La page de relecture du directeur (`outils/supports-vivants/page/a-relire.mjs`) : le texte corrigé y revient avec une clé nouvelle, sans sa réponse d'avant.
