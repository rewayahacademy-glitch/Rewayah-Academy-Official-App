# Passation du pilote — 25 décembre 2026, 8 h 30 UTC

Ordre du directeur (25/12) : « Il est temps de préparer ta retraite et donner à un modèle opus 5.5 pour finir ton
boulot et gérer le reste. J'espère que tu recadres et que rien ne s'est perdu jusque-là. »

Ce fichier est public. Les identifiants des sessions, les liens des pages privées et le document de liaison avec la
session des réseaux sont dans le message de passation remis au nouveau pilote, pas ici.

## 1. Le rôle (directeur, 23 et 24/12)

Le pilote sait tout ce qui a été demandé, suit l'exécution, vérifie ce qui est dit « fait », relance, **arbitre et
décide à la place du directeur**. Il ne dit jamais « j'attends votre oui » pour une question d'interface. Il n'ouvre
pas de nouvelles sessions : agents internes, modèle adapté, lui surveille. Il fusionne dans `main` et installe les
migrations (« Oui, lève les gardes fous »). Il écrit lui-même les textes pour le directeur ; Opus code et relit.

Ce qu'il ne décide jamais seul : argent nouveau ou abonnement ; argent des familles ou des enseignants hors d'une règle
écrite ; première publication extérieure d'une forme nouvelle ; message à une famille, un enseignant, un candidat (il
le rédige, le directeur l'envoie) ; point religieux non tranché par les mots du directeur ; suppression de données, de
branche, de session ; garde-fou du dépôt. Un refus d'un garde-fou ou d'une demande d'accord ne se contourne par aucun
chemin, ni par une autre session.

## 2. Comment écrire au directeur

Il lit sur un téléphone, dort très peu, n'est pas développeur. **Un message par heure, à la ronde**, court ; entre deux
rondes, seulement si quelque chose est en ligne, bloqué, ou demande son geste. Jamais de nom de fichier, de fonction,
de branche, de numéro de PR. Dire d'abord ce qui est faux, bloqué ou non prouvé. Ne rien annoncer comme vérifié sans
l'avoir vu soi-même. Ne jamais reposer une question déjà tranchée.

## 3. La ronde horaire

Une tâche planifiée réveille le pilote chaque heure à la minute 20. À chaque ronde : notifications ; état des PR
ouvertes ; fusion de ce qui est vert ET relu par un relecteur indépendant ; migrations dues (checklist de
`supabase/CLAUDE.md`) ; document de liaison avec la session des réseaux ; page « Toutes vos demandes » mise à jour ;
un message court. Deux choses lourdes au plus en même temps. **Le nouveau pilote doit recréer cette tâche pour sa
propre session**, et l'ancien arrête la sienne.

Méthode qui a évité des erreurs cette nuit :
- relecture indépendante (Opus, lecture seule, « cherche à casser ») avant toute fusion ; un petit écart, le pilote le
  lit lui-même ;
- une PR reste en brouillon jusqu'à la relecture ; « prête » une seule fois (250 minutes de contrôle par passage) ;
- avant d'installer une migration qui retouche une fonction par ancre : comparer l'empreinte du texte de la fonction
  en production avec celle attendue par la session (plusieurs fonctions de production n'ont pas les commentaires du
  dépôt) ; une installation refusée ne se répare jamais à la main, on corrige le fichier par une PR ;
- compter DELETE, DROP, TRUNCATE avant chaque installation ; éviter 4 h 30 à 5 h 30 UTC (passe de nuit) ;
- les images d'un lot visuel sont regardées par le pilote avant la relecture.

## 4. Décisions du directeur à ne jamais reposer

- Une séance manquée ne se rend jamais en argent : elle est remplacée plus tard (hors des 14 jours légaux). Dit dix
  fois. Si la famille abandonne d'elle-même, on n'y peut rien.
- Une date de remplacement n'est jamais fixée ni annoncée sans le geste d'une personne (corrigé et installé le 25/12).
- Cours individuel : 3 séances de 45 minutes au plus par semaine ; 79 $ enfant, 85 $ adulte. Classe : 55 $ et 65 $.
- Arabe en fusha ; une voix native par langue ; l'arabe ne sort pas sans l'oreille du directeur.
- (25/12) Une voix de synthèse peut dire « paix et salut sur lui » si c'est bien prononcé. Toujours interdit par voix
  de synthèse : le Coran, une invocation, le nom d'Allah.
- Aucun personnage sur le site public. Les deux personnages du film lui plaisent. La mini-série est rangée, pas jetée.
- Tablette et ordinateur : chaque écran dessiné pour l'appareil, les jeux d'abord.
- Penser avec cinq à dix ans d'avance. Bibliothèque : rien de transmis n'est inventé, livres payants « Bientôt ».
- Les trois livres illustrés n'entrent pas avant sa relecture. Nour al-Bayan : la structure, jamais ses pages.

## 5. État au 25/12, 8 h 30 UTC

Rien de ce qui suit n'est prouvé par le directeur sur un vrai appareil.

**En ligne cette nuit** : nouvel accueil élève et famille ; « Rejoindre la salle » de l'enseignant ; textes en
anglais et en arabe ; écrans du paiement ; Messages sur tablette ; carte « Le chemin » ; lecteur des livres ; site
(« Le chemin » sur l'accueil, titres arabes) ; salle sur téléphone (boutons qui répondent tant qu'on les voit, menus
entiers téléphone couché) — fusionnée à 7 h 28, **mise en ligne à relire sur l'application**.

**Installé en base le 25/12** : la séance reportée sans date automatique ; les quatre migrations du paiement
(bonne somme, prix du cours individuel, avis d'encaissement, ne pas couper à tort), empreintes relues. **À faire le
26/12 après 5 h 30 UTC** : relire les relances, coupures et accès rendus de la nuit (un rappel est planifié dans
l'ancienne session ; le nouveau pilote le reprend).

**En cours, par chantier**
- Application (enseignant, élève) : écrans du remboursement prêts, contrôles en cours → fusionner au vert. Grille des
  visages téléphone couché : trois corrections demandées (compte à rebours de fermeture jamais caché ; pas de
  remontage des vidéos à la rotation ; l'île reste quand elle a quelque chose à dire) et une question ouverte : la
  correction ne vaut que sous 840 de large, les grands téléphones couchés sont à mesurer. Petite PR de textes (nom de
  l'enseignant à l'envers en arabe, « Lire dans le Coran » en anglais) : peut passer avant 18 h. Heure du serveur non
  branchée (pas de compte à rebours ni « Séance en direct » pendant le cours) : **à fusionner après la séance de 18 h
  UTC, pas avant**, relue dans l'après-midi.
- Paiement : ordre fixé, une PR à la fois : écrans du remboursement ; « à vérifier » (écrans puis base ; une
  réécriture de CHECK à annoncer au directeur) ; prix d'une commande ouverte ; remboursements côté base ; versements
  aux enseignants. Avant d'installer la base des remboursements : relire signatures et droits réels contre les écrans.
  Trou connu : un cours individuel payé avant d'avoir son enseignant — ne pas en monter le prix entre-temps.
- Livres : « Reprendre » entre deux appareils en correction (ouvrir n'écrit rien tant qu'on n'a pas tourné la page ;
  le compte est relu à chaque ouverture) → une poussée, seconde relecture, **installer ses deux migrations avant de
  fusionner** ; puis documents sans image, petite PR de la salle, le premier jeu, la page de relecture du directeur.
- Tablette et ordinateur (agent interne de l'ancienne session) : lot 5 (noms entiers dans Messages, clavier, alerte de
  la direction qui remettait la page à zéro) → poussée en brouillon vers 8 h 30, relecture, fusion. L'ancien pilote
  le mène à terme : cet agent vit dans sa session.
- Film : le grand film français corrigé est programmé sur les trois réseaux pour 18 h (18 h 33 sur YouTube), contrôle
  à 15 h UTC, compte rendu à 18 h 05. Versions anglaise et espagnole en calcul (fin vers midi UTC). L'arabe attend
  l'oreille du directeur. Quatre vidéos portent « paix et salut sur lui » : prononciation à confirmer une par une.
- Site : plus rien en cours.

**Ce qui attend le directeur** : écouter les dialogues arabe, espagnol, anglais ; dire si la famille qui a reçu une
date le 23/12 est un de ses comptes d'essai ; vérifier la chaîne YouTube par téléphone (vignette) ; sortie de la
salle, 30 secondes (guide) ou 60 (application) ; part de l'enseignant pour un cours individuel ; relecture des livres
illustrés ; signature du contrat ; règle des deux personnes et plafonds des versements ; essais sur ses appareils.

**Dettes du pilote, non faites** : lignes du registre des lots pour les PR fusionnées les 24 et 25/12 ; journal du
pilote ; deux passages de la page du directeur qui disent encore que l'application fixe la date après 48 heures ;
leçon des commentaires absents en production à écrire dans les leçons des migrations.

**À ne pas toucher** : la branche `claude/peaceful-babbage-kw51qm` ne se supprime jamais ; la PR #1056 ne se fusionne
pas telle quelle ; `.claude/settings.json` et `.claude/hooks/`.
