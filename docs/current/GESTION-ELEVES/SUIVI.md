# GESTION DES ÉLÈVES : suivi lot par lot

**28/11 (soir) : l'ordre et le contenu des chantiers sont désormais ceux de `ETUDE-DOMAINE.md` §10 (0 à 11), et les
décisions celles du §11 (F1 à C6). Le tableau GE-0 à GE-8 ci-dessous est l'ancien découpage, gardé pour mémoire ;
la prochaine mise à jour le remplace par les chantiers 0 à 11 avec leurs huit cases.**

Le pilote met ce fichier à jour le jour même de chaque changement. Une case cochée porte sa preuve.
Les huit cases d'un lot : **S** serveur (migration + scénarios SQL) · **É** écran · **5** cinq états
(chargement, contenu, vide, erreur, hors ligne) · **M** mesures (1280/1366/1440 + 390, arabe RTL, clair et
sombre) · **C** captures dans `docs/current/captures/E2E/GE-n/` · **P** PR ouverte, CI verte · **F** fusionnée,
migration installée et vérifiée en production · **D** essayée par le directeur en production.
Une case sans objet s'écrit « — » avec sa raison.

## Décisions qui attendent le directeur (GE-0)

| # | Question | Réponse datée |
| :--- | :--- | :--- |
| Q1 | Maquette A, B, C ou mélange ? (proposition du pilote : B + placement de C) | |
| Q2 | Si A : exception datée à `DECISION-DEFILEMENT` pour le volet du dossier ? | |
| Q3 | Une famille : ligne de liste, ou partie du dossier de chaque enfant + « Ouvrir la famille » ? | |
| Q4 | Accepter avant le premier paiement : oui ou non ? | |
| Q5 | Équipe : qui reçoit quel droit (voir, contacter, décider, placer, voir le paiement) ? | |

## Ce qui manque aux listes et aux dossiers (relevé du 28/11/2026, demande du directeur : « pour que je puisse gérer, moi ou mon équipe »)

**Listes.** Séparation par phase calculée par le serveur ; pages de 50, recherche et filtres côté serveur
(aujourd'hui plafond de 1 000 lignes, filtres dans le navigateur) ; compteurs par file ; filtres (type, langue,
horaire souhaité, âge, genre, attente depuis, ce qui manque, responsable, classe, paiement, présence) ;
colonnes utiles ; « Qui s'en occupe » et « Mes dossiers » ; gestes sur la ligne sans ouvrir le dossier ;
gestes groupés seulement avec une opération serveur (relancer, prévenir, placer plusieurs) ; vues enregistrées
(attente de plus de 3 jours, sans classe, paiement en retard, absences répétées) ; invités et inscriptions
interrompues visibles ; au moins 10 lignes à 1440.

**Dossier d'une arrivée.** Ce qui manque en mots, redemander une pièce ; badge « Dossier complet » ; vrai
contact (jamais l'adresse technique) et correction d'une adresse mal tapée ; fratrie ; doublons possibles
(même courriel, même téléphone) ; classes possibles ; journal unique (qui a fait quoi) ; notes internes ;
trace des contacts ; décision avec motif et auteur.

**Dossier d'un élève.** Classe et ouvrir la classe ; affecter, transférer, retirer avec classes conseillées ;
enseignant, présences, étape ; paiement (existant) ; pause, reprise, départ datés ; page famille et fratrie ;
pièces ; journal, notes, contact.

**Équipe.** Les gestes d'admission ne sont ouverts qu'au rôle direction, sans capacité : un membre de l'équipe
ne peut rien faire. Il faut une capacité par geste, l'attribution d'un dossier à un membre, sa file
« Mes dossiers », sa notification, le nom de l'auteur dans le journal, et le refus d'une décision déjà prise
par un autre.

## Lots

| Lot | Contenu | Zone | S | É | 5 | M | C | P | F | D |
| :--- | :--- | :--- | :- | :- | :- | :- | :- | :- | :- | :- |
| GE-0 | Choix de maquette et réponses Q1 à Q4, écrites ci-dessus | directeur | — | — | — | — | — | — | — | ☐ |
| GE-1 | Phase unique de l'élève ; `lister_arrivees`, `lister_eleves` à curseur avec recherche et filtres serveur ; `compteurs_gestion_eleves` | serveur | ☐ | — | — | — | — | ☐ | ☐ | ☐ |
| GE-2 | `classes_conseillees`, « Accepter et placer », notes internes, trace des contacts (WhatsApp, courriel), relance d'invitation, redemander une pièce | serveur | ☐ | — | — | — | — | ☐ | ☐ | ☐ |
| GE-2b | Droits de l'équipe : capacités par geste, attribution d'un dossier, « Mes dossiers », notification | serveur | ☐ | — | — | — | — | ☐ | ☐ | ☐ |
| GE-3 | Écran Arrivées : liste, dossier, gestes | écran 1 | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| GE-4 | Écran Élèves : effectif, dossier, affecter à une classe, ouvrir la classe | écran 2 | — | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ |
| GE-5 | Barre de la direction : Arrivées, Élèves, Classes en un clic (barre réduite comprise), redirections | écran 1 | — | ☐ | — | ☐ | ☐ | ☐ | ☐ | ☐ |
| GE-6 | Ménage des doublons (liste précise validée par le directeur avant toute suppression) | pilote | — | ☐ | — | — | — | ☐ | ☐ | ☐ |
| GE-7 | Mesures et captures de chaque lot (rejouées par le pilote lui-même) | pilote | — | — | — | ☐ | ☐ | — | — | — |
| GE-8 | Essai du directeur en production, 10 gestes (ci-dessous) | directeur | — | — | — | — | — | — | — | ☐ |

## Les 10 gestes de l'essai GE-8

1. Inviter une famille, la voir dans Arrivées · Invités. 2. La voir passer dans Demandes reçues après son
inscription. 3. Demander une précision ; la demande passe dans À compléter. 4. Ouvrir WhatsApp depuis le
dossier ; le contact est noté au journal. 5. Accepter ; l'élève quitte les Arrivées et entre dans Élèves ·
Sans classe. 6. Le placer depuis son dossier dans une classe conseillée. 7. Ouvrir la classe depuis le
dossier. 8. Retrouver l'élève par son nom ou son matricule. 9. Le mettre en pause, puis le faire reprendre.
10. Refuser une autre demande, puis annuler le refus.

## Ensuite (pas avant GE-8)

Même modèle pour l'équipe : Candidats et Équipe séparés, mêmes composants, même suivi.

## Journal

- 28/11/2026 (soir) : le directeur demande l'étude en amont (famille, paiement, vie de classe, barre latérale,
  enseignant). Quatre relevés en lecture seule, vérification en production, `ETUDE-DOMAINE.md`, relecture Fable
  (corrections intégrées, §12), page publiée pour le directeur. Aucun code.

- 28/11/2026 : étude (vidéo du directeur, code, serveur, règles), trois maquettes publiées, plan écrit.
  Aucun code de construction.
