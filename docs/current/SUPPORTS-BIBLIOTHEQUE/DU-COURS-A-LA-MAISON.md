# Du cours à la maison : comment un support suit la classe, puis l'élève

**Pour les agents. La stratégie est GARDÉE par le directeur (22/12/2026 : « J'adore, il faut juste pousser à fond »). Le raccord dans l'application, lui, attend
encore son ordre.** Sa page, avec la démonstration qu'il joue lui-même : https://claude.ai/artifact/2rBv5ZgbVNCxfPj7GazMwi

## Ce qu'il a demandé (22/12/2026)

> « L'enseignant partage, comme il partage le Coran. […] lui, il n'aura pas besoin des sons ni des explications parce qu'il est là pour enseigner. Mais par
> contre, l'élève, une fois la classe terminée, lui, il aura besoin de ces choses-là, les explications et tout, les sons, pour se rattraper ou bien pour
> réviser. […] Comment le système va lire le bon style, le bon moment et au bon moment, le bon type de document au bon moment, et surtout lorsque le cours a
> eu lieu, comment chaque support va savoir où la classe s'est arrêtée pour proposer l'endroit exact à l'élève pour réviser ou bien pour se rattraper. C'est ce
> que j'attends d'abord. »

Il dit aussi qu'il n'a pas encore tout donné, « par exemple, le document référentiel », et que les lettres seront « lues par des vrais lecteurs humains » : le
lecteur n'est donc pas forcément lui seul.

## La règle, en une phrase

**Une leçon, deux visages, les mêmes étapes.** La planche (classe) et la leçon (maison) ont les mêmes étapes numérotées ; « où la classe s'est arrêtée » est
donc un numéro d'étape, et ce numéro suffit pour ouvrir le bon endroit partout.

| | En classe : la planche | À la maison : la leçon |
| :--- | :--- | :--- |
| Qui la conduit | L'enseignant, d'un toucher ; l'écran de chaque élève suit | L'élève |
| Son, personnages, réponses | Aucun | Bilal, Khadija, les vrais sons, des réponses à ses erreurs |
| Code | `outils/supports-vivants/moteur/planche.ts` et `supports/<support>/planche.ts` | `moteur/support.ts` et `supports/<support>/lecon.ts` |

## Ce qui existe, vérifié le 22/12/2026 (production en lecture seule)

| Maillon | État |
| :--- | :--- |
| La page du Coran retenue par classe (`classe_position_reprise`) | **Sert** : 4 classes, dernière écriture le 18/12 |
| La même mémoire pour tout autre support (`classe_position_support`, `enregistrer_position_support`) | **Installée, jamais servie** : 0 ligne. L'en-tête de la migration `20261123700000` dit encore « non appliqué » : c'est périmé |
| Le point de fin de séance (`point_seance`, `point_seance_envoyer`) | **Installé** : 1 point, le 15/12. `page_arret` ne sait dire qu'une page du Coran |
| La présence réelle (qui entre, qui sort) | Existe (`private.presence_temps_reel`) |
| L'historique des séances lu par la famille (`historique_seances_eleve`) | Installé ; donne la page d'arrêt |
| « Réviser », « Rattraper ce cours », « J'ai rattrapé ce cours » | **Rien dans le code** : seulement des règles (SCENARIOS-ELEVES partie 4, MOTEUR-DE-SUIVI règles 1 à 3) |
| Le programme séance par séance, en données | **Rien** (cœur du lot 5) ; il n'existe qu'en document |
| Les enregistrements humains | Trouvés et calés le 22/12 : le Coran (Al-Fatiha, 'Amma), les paroles, trois lettres. À faire écouter par un enseignant. Rien d'enregistré par l'académie |

## La chaîne, maillon par maillon

1. **Avant le cours.** Le support du jour = la leçon prévue par le programme ; tant que le plan n'est pas en données : la première leçon non finie de la classe,
   à l'étape qui suit l'arrêt. L'enseignant peut en ouvrir un autre.
2. **Pendant.** La leçon est un support de la salle comme un autre (`SupportDeSalle`) : identifiant `lecon:e1-l02`, version = empreinte du contenu, **page =
   étape**, pages = 8. L'écriture de la position existe déjà. Les gestes de l'enseignant (points cachés, langue, lettre suivante) voyagent comme le pointeur : un
   mot par le canal de données, jamais d'image, jamais le flux vidéo.
3. **Le journal des étapes** (à créer, petit) : séance, support, étape, heure. Sans lui on connaît l'arrêt, pas ce qu'un élève parti en route a manqué. Croisé avec
   la présence réelle, il donne les étapes manquées par chacun.
4. **La fin.** L'arrêt proposé = l'étape **la plus loin** montrée ce jour-là (pas la dernière : l'enseignant revient souvent en arrière pour réviser). Il confirme ou
   corrige d'un toucher, dans le point de fin de séance qui existe ; ce point apprend à dire « leçon, étape » en plus de « page du Coran ».
5. **À la maison.** Une seule lecture serveur, pour l'élève et son tuteur, jamais pour un autre : la séance, le support, le mode, les étapes, le ton, fait ou non.
   - présent : **Réviser**, les étapes vues. On interroge d'abord ;
   - absent : **Rattraper ce cours**, les étapes vues, expliquées d'abord ;
   - présent en partie (règle du partiel, `REGLAGES.md`) ou parti avant la fin : **Rattraper ce cours**, à partir de l'étape manquée ;
   - plusieurs cours manqués : depuis **son** dernier endroit, jusqu'à celui de la classe.
   La leçon s'arrête à l'étape de la classe : la suite se découvre avec l'enseignant.
6. **Le ton.** Calculé par le serveur depuis l'âge : 6 à 13 ans, 14 à 17 ans, 18 ans et plus. L'Interface guidée reste ouverte à un adulte. Avant 10 ans, un parent
   est à côté et c'est lui qui appuie sur le bouton de fin (`REGLAGES.md`).
   **Le devoir** (ajouté le 22/12, « quand le prof donne un devoir […] ça doit bien communiquer ») : à la fin du cours, l'enseignant choisit les étapes d'un
   toucher ; chaque élève le trouve en haut de sa liste, avec une seule phrase : « Travail à préparer » (le mot décidé, `mots-rewayah` ; « devoir » reste le mot parlé). Un rappel part avant le cours suivant, une fois, à celui qui
   n'a rien ouvert.
7. **« J'ai révisé », « J'ai rattrapé ce cours »** : le seul geste qui écrit. Ouvrir la leçon n'écrit rien (contrat de comportement).
8. **Avant le cours suivant.** Seulement ce qu'il a raté (les lettres « à renforcer » que la leçon a repérées), trois minutes.
9. **Au cours suivant.** L'enseignant reprend à l'étape d'après l'arrêt ; à côté du nom, une marque discrète : « a révisé », « a rattrapé », « n'a pas rattrapé ».

## Quel support pour quoi

| Étape du programme | Planche (classe) | À la maison |
| :--- | :--- | :--- |
| 1. Les lettres | Les lettres, en très grand | La leçon animée, le son de chaque lettre |
| 2. Les voyelles | Les lignes à lire | Les mêmes lignes, lues, puis à lire seul |
| 3 et 4. Le Coran | La page du Coran (existe) | Les versets vus, verset par verset, avec la récitation ; aux grands mots, avec Bilal et Khadija ou seulement le texte |
| Prière, ablutions | Les gestes dessinés | Les gestes et les paroles ; et « Les paroles » seules, à répéter et à dire par cœur (un travail à préparer tout prêt : « Apprendre les deux paroles ») |

## Les vrais sons

- **Une banque, pas des leçons sonores.** Un son = un fichier, un nom stable (`ba`, `ba-fatha`…), un lecteur nommé, un état (vide, à réécouter, validé). Une leçon
  demande un son par son nom : le jour où il est validé, il s'entend partout, sans refaire la leçon.
- Ordre décidé (SCENARIOS-ELEVES 4.a) : les 28 lettres seules, leurs formes, les voyelles, la prière, les sourates courtes.
- Le lecteur lit la liste d'une traite ; la machine découpe et range ; un humain réécoute chaque son avant qu'il serve. Aucune voix clonée, aucune synthèse.
- **Jamais dans ce dépôt** (public) : les sons se servent depuis le stockage privé, par le moteur des livres (`docs/current/LIVRES-MOTEUR.md`).
- Un récitateur connu : seulement avec une autorisation écrite retrouvée et gardée.

## L'ordre proposé (après l'accord du directeur)

1. La planche dans la salle, et l'arrêt par étape (maillons 2 à 4) : utile à l'enseignant tout de suite, sans aucun son.
2. « Réviser » et « Rattraper ce cours » (maillons 5 à 7), avec la leçon 2.
3. La banque de sons, dès le premier enregistrement.
4. Les marques chez l'enseignant et la petite révision (maillons 8 et 9).
5. Les leçons suivantes, dans l'ordre du programme.

Une question technique à trancher au premier lot : la leçon est une page web ; l'application (servie en web) peut l'accueillir dans un cadre et lui parler par
messages. À prouver sur un petit téléphone avant de généraliser.
