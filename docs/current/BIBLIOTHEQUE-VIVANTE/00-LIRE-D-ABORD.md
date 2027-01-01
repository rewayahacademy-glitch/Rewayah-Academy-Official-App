# La Bibliothèque vivante : par où commencer

Tenu par la session des supports, ouvert le 24/12/2026 sur l'ordre du directeur. L'état de chaque demande est dans `LISTE-DE-CONTROLE.md`, à côté. La session le tient à jour sur sa branche (`claude/supports-vivants`) à chaque ronde ; `main` en reçoit une copie avec chaque lot.

## 1. Le but

**Un élève absent ou en retard se rattrape seul, sinon il décroche puis il abandonne.** Et l'on vient à la Bibliothèque parce qu'on s'y sent bien et qu'on avance.

## 2. Les mots du directeur (24/12/2026, transmis par le pilote)

> « C'est là que va apparaître pourquoi les gens vont nous payer nous au lieu des autres. »
> « La bibliothèque doit être un vivier mieux que la chocolaterie de Willy Wonka. »
> « Innover, apporter des choses simples, très utiles, qui permettent aux gens de se sentir bien, d'avancer, d'apprendre, de se soulager, de traiter leurs maux. »
> « Pas d'over-engineering. »
> « Il ne va pas inventer des textes… le Coran ou bien les invocations, on ne les invente pas. Ça, c'est la transmission. »

Sur le moteur, le même jour, devant « La prière » :

> « Ça doit être un moteur commun pour tous les fichiers, tous les livres qu'on ajoutera après. Tout doit se souvenir, tout doit savoir, tout doit communiquer. »
> « Il faut juste afficher un petit icône en haut qui désigne l'enfant ou l'adulte. On doit savoir le mode activé… ça doit être visible en haut. »
> « Quand tu cliques entre les différents types d'affichage, rien ne change sur l'écran. »
> « Il faut que la bibliothèque soit hyper intelligente… dire où la personne s'est arrêtée, dernière visite, et où reprendre, donner des simples gestes pour reprendre… même retenir du scroll, retenir le dernier document ouvert. »
> « On ne voit pas si l'enseignant a choisi un devoir, ou bien la leçon que la classe a faite. Avec un seul bouton… le système nous prend directement à la page et à la ligne exacte que l'enseignant a choisi. »
> « Tu as obligation de ratisser large… ne te limite pas à ce que je viens de te dire. »

Et le 23/12 : « normalement on clique sur une couverture et c'est ouvert ».

## 3. Les règles dures

1. **Rien d'inventé dans ce qui se transmet.** Un verset, un hadith, une invocation, une parole de la prière : le texte vient de sa source, sa source est écrite, et le directeur le relit avant qu'une personne le voie. Jamais une promesse de guérison.
2. **Pas de son du Coran ni d'une invocation par une voix de synthèse, pas de musique, pas de points, de médailles ni de classement entre élèves.** Aucun exercice ne fait lire une sourate à rebours. Aucune parole religieuse dans un jeu sans les mots datés du directeur.
3. **Regarder n'écrit jamais ce qui engage quelqu'un.** Retenir sa propre place est permis. « J'ai fini », « Donner à préparer », « La classe s'arrête ici » sont des boutons, avec leur verbe ; la phrase vraie (qui, quoi, depuis quand) s'écrit sur l'objet.
4. **Un seul corps** : la même Bibliothèque, le même lecteur, la même place, pour l'élève, le parent et l'enseignant ; une seule source de vérité sur le serveur pour la place de la classe et pour le travail à préparer. Jamais deux pages pour la même chose : on cherche d'abord ce qui existe.
5. **L'endroit se dit « leçon 3, ligne 5 », ou par le verset**, jamais par le numéro de page seul : la page change avec la taille des mots.
6. Pas de mot technique, pas de bloc vide, un texte long coupé en fin de mot. On dit « Travail à préparer », jamais « devoir » ; « l'académie », jamais « l'école » (`.claude/skills/mots-rewayah`).
7. Téléphone, tablette et ordinateur dessinés chacun pour lui. Le design vient des écrans et des composants existants.
8. Le dépôt est public : aucune donnée d'une personne, aucune voix, aucune vidéo.

## 4. L'ordre des lots (pilote, 24/12)

1. **La Bibliothèque de tous** (#1112) : même présentation pour chaque rôle, le bouton grille / liste, le Coran ouvert au parent, la couverture qui ouvre pour la direction. **En ligne depuis le 24/12, 17 h 38.**
2. **La tablette et l'ordinateur** (#1121) : cinq corrections du Coran et des livres, et le titre de la Bibliothèque qui défile. Ne dépend d'aucun autre lot.
3. **Le jeu « Les points »** (#1101) : il entre avec le nouvel « Apprendre à lire » (#1115), après la relecture du directeur ; puis son film, avant le mercredi 30.
4. **Les noms des sourates** (#1123), écrits comme dans les livres, dans les trois langues : derrière #1121. Puis **une vraie couverture pour chaque document** sans image (idée M).
5. **Le moteur, premier morceau** : le mode visible en haut et le changement qui se voit ; la carte « Reprendre » ; la place retenue partout ; et ce que dit `MOTEUR.md`, partie 5.
6. **Le moteur, second morceau** : le travail à préparer et la place de la classe, avec sa migration.
7. **Le reste des douze points**, et les idées acceptées.
8. Ensuite : les versions jouées des autres livres ; l'adab, les invocations du matin et du soir, les neuf règles.

Le contenu et le plan d'« Apprendre à lire » (#1115, branche `claude/apprendre-a-lire-refonte`) et de « Juz 'Amma en grands mots » (#1120, branche `claude/juz-amma-ouverture`) sont refaits par un autre agent : ici, on n'y touche pas. #1107 s'éteint.

## 5. Où sont les choses

| Quoi | Où |
|---|---|
| Les lignes des livres, les contrôles, le générateur | `outils/supports-classe/LISEZ-MOI.md`, sur la branche `claude/supports-vivants` ; et sur `main` dès que #1115 y sera |
| Ce qui est décidé sur les livres | `docs/current/SUPPORTS-BIBLIOTHEQUE/DECISIONS-2026-12-23.md` |
| Les livres dans l'application | `docs/current/SUPPORTS-BIBLIOTHEQUE/DANS-L-APPLICATION.md` ; code : `lib/core/livres_classe/`, `lib/features/livres_classe/` |
| La Bibliothèque | `lib/core/apprendre/corps_documents.dart` (le corps commun), `lib/features/apprendre/`, `lib/features/tc_catalogue/` |
| **Le moteur** : ce qui existe, la chaîne de chaque geste, les lots | `docs/current/BIBLIOTHEQUE-VIVANTE/MOTEUR.md` |
| La place de la classe, le travail, le rattrapage : les règles | `docs/current/pedagogie/CHARTE-ACADEMIE.md`, `MOTEUR-DE-SUIVI.md`, `SCENARIOS-ELEVES.md` (4) |
| Les livres payants | `docs/current/CANAL-SUPPORTS/00-LIRE-D-ABORD.md` |

## 6. La ronde

**À chaque envoi, et au moins une fois par heure de travail :**

1. Relire `LISTE-DE-CONTROLE.md` ligne par ligne. Corriger chaque état, avec sa preuve. « En ligne » ne s'écrit qu'après la fusion et la mise en ligne réussie ; « essayé par le directeur », quand il le dit.
2. Relancer ce qui traîne. Une ligne qui n'a pas bougé depuis un jour dit pourquoi.
3. Écrire au pilote seulement ce qui a changé, ce qui bloque, et ce qui a été décidé.

**Avant de dire « fini » sur un écran :**

- L'ai-je vu dans un vrai navigateur, pour chaque rôle, en français, en arabe et en anglais, sur téléphone, tablette et ordinateur ?
- L'ai-je vu **dans l'application entière**, avec sa barre du bas, à 390 × 844 et à 320 × 568 ? Une page montrée seule cache ce qui flotte dessus. Le 25/12/2026, la barre couvrait les personnages du jeu et la fin de la liste des gestes ; les essais et les images de la page seule n'en disaient rien.
- Que voit l'élève qui a manqué la séance ?
- Y a-t-il un mot technique, ou un bloc vide ?
- Le geste se voit-il tout de suite ?
- Que dirait le directeur en ouvrant cette page pour la première fois ?

**Pour chaque lot, au moins trois idées simples que personne n'a demandées** : ce que la personne y gagne, le geste, ce que cela coûte, pourquoi ce n'est pas une complication. Le pilote arbitre. Elles sont en bas de la liste.
