# Supports de la Bibliothèque : Coran de l'enfant, livre des lettres, prière illustrée, invocations

**Statut : PLAN PROPOSÉ au directeur le 18/12/2026, pas encore validé. Aucun lot ne démarre sans son accord.**
Page du directeur (lisible, sans technique) : `plan-pour-le-directeur.html` dans ce dossier (aussi en page claude.ai).

## La demande du directeur (18/12/2026, résumé fidèle)

Trois supports pour la Bibliothèque, à côté du Coran entier : un Coran version enfant (mots et lignes très grands, au
moins le Juz' Amma) ; l'alphabet (il fournira une transcription de Nour al-Bayân comme référence) ; les invocations
quotidiennes et la salat, illustrées. Lisibles sur tout appareil, pour tous (enfants, jeunes, adultes), légers. Le son
intégré pour que l'absent lise et écoute en même temps et rattrape seul. Partagés en direct dans la salle comme le Coran
aujourd'hui (par le code, pas par le flux vidéo, sans surcharger la base ni LiveKit). Découpés en petites leçons
(micro-learning) pour la transmission après chaque cours. « Ce ne sont pas des consignes, ce sont des demandes à étudier
et élargir. » Sources déposées par lui dans Google Drive si trop lourdes.

## Ce qui est déjà décidé ailleurs (ne pas le redemander)

- Nour al-Bayân est protégé : Rewayah écrit son livre, inspiré sans copie (`.claude/skills/programme-rewayah`, partie 4 ;
  `pedagogie/CONTENUS-ATTENDUS.md` partie 2, cahier des charges du livre de lecture).
- Le son est la voix du directeur, ordre d'enregistrement fixé (`CONTENUS-ATTENDUS.md` n° 2 ; `SCENARIOS-ELEVES.md` 4.a) ;
  « Rattraper ce cours » : 3 écoutes, 5 répétitions.
- Prière et ablutions rédigées, à relire (5 points) : `pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md`. Illustrations validées
  par le directeur (DÉCIDÉ 14/10).
- Programme découpé séance par séance (312 séances) : `pedagogie/PROGRAMME-SEANCE-PAR-SEANCE.md` = la commande du livre.
- Police : UthmanicHafs pour tout arabe de contenu ; texte coranique jamais retapé (texte du Mushaf de l'application).
- Le cahier est remplacé par le point de fin de séance (13/11).

## Les choix du plan (proposés, à confirmer avec le plan)

1. **Un seul lecteur, quatre livres.** Chaque support est un livre du moteur des livres (`docs/current/LIVRES-MOTEUR.md`,
   `lib/core/livres/`) : fichiers statiques versionnés par empreinte, découpés en tranches, gardés sur l'appareil au bon
   moment. Ne pas créer un second moteur.
2. **Coran de l'enfant** : Al-Fâtiha + sourates 78 à 114, à partir du texte déjà servi (`web/livres/tanzil-*`), mise en
   page recomposée (un verset par bloc, très grande police), pas la page de Médine. Position = sourate, verset, mot.
   Tajwid : seulement les neuf règles des bases aux endroits listés (`EVALUATIONS.md` 4.1 bis), affichage choisi par
   l'enseignant ; pas de coloration complète.
3. **Livre des lettres** : position = leçon, ligne, case (et non page, ligne : une page dépend de l'écran). Écart assumé
   avec l'arbitrage du 13/11 (« page et ligne ») ; une version imprimable garderait leçon et ligne.
4. **Prière** : une étape par écran ; dessins sans visage, style de la marque (compétence `style-silhouette-rewayah`),
   versions garçon/homme et fille/femme, montrée selon l'élève ; légers (dessin vectoriel).
5. **Invocations** : ~20 courtes, par moment de la journée ; liste proposée puis validée avant toute rédaction.
6. **Son** : le directeur enregistre d'un trait (sourate, ligne de lettres) ; les agents découpent et calent chaque mot
   (horodatage par mot dans un petit fichier) : mot lu allumé, mot touché entendu. Voix compressée pour la parole.
   Lecteur audio : `just_audio` déjà en dépendance.
7. **Salle** : même mécanisme que le Coran, l'état partagé (`lib/core/tc_etat_partage/`, `SharedContentState` :
   ressource + position + révision) étendu aux positions leçon/ligne/mot et sourate/verset/mot. « Faire écouter » =
   chaque appareil joue son propre fichier au même instant ; rien ne passe par la vidéo.
8. **Rattrapage** : écouter en suivant, répéter (pause après chaque ligne), lire seul, puis bouton « J'ai rattrapé cette
   leçon » qui écrit sur l'objet (qui, quoi, quand) ; ouvrir la page n'écrit rien (contrat de comportement).
9. **Petites leçons** : chaque séance du programme pointe vers sa plage dans les livres ; après le point de fin de séance,
   l'élève reçoit la leçon du jour (la notification informe, n'agit pas). Durée visée = réglage de la direction, jamais
   en dur.
10. **Adaptation** : par tranche d'âge et Interface guidée (déjà connues), même contenu pour tous ; sur ordinateur jamais
    une colonne de téléphone étirée.

## Ordre proposé

1. Lecteur + Coran de l'enfant (sans son) : peut commencer, rien à attendre.
2. Son et rattrapage : attend les premiers enregistrements (Al-Fâtiha, 112 à 114).
3. Livre des lettres : rédaction possible tout de suite, validation par étape ; hamza et ya à trancher.
4. Prière illustrée : attend la relecture des 5 points.
5. Invocations : attend la validation de la liste.
6. Leçons du jour : après 1 et 2.

Chaque lot : fiche et maquettes tirées de Claude Design (« Rewayah Academy Design System ») montrées au directeur avant le
code ; ligne au `REGISTRE-LOTS.md` le jour où il commence.

## La seule question ouverte au directeur

En attendant sa voix : Coran de l'enfant muet, ou récitation publique pour enfants (après vérification du droit d'usage),
remplacée par sa voix au fur et à mesure ?
