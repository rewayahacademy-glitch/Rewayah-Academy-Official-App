# Inventaire des fonctionnalités : famille et élève

Agent de conception D1, 03/12/2026. Rien ici n'est codé ni prouvé en production : c'est un relevé et une
proposition de placement, à valider par le directeur avant tout code.

## Comment lire ce tableau

- **Rôle.** T = famille titulaire (le parent ou tuteur, sur son appareil). E = enfant sur un appareil
  partagé, en Interface guidée. A = adulte apprenant (il est son propre titulaire).
- **Fréquence.** À chaque séance, chaque semaine, chaque mois, rare (quelques fois par an), une fois.
- **Importance.** 1 = sans cela, le cours n'a pas lieu ou la famille est bloquée. 2 = utile chaque
  semaine. 3 = confort ou réglage.
- **Nature.** C'est elle qui décide de la place (règles dans `ARCHITECTURE.md` §3) :
  - **PERMANENT** : toujours là, toujours au même endroit.
  - **OCCASIONNEL** : apparaît quand il y a quelque chose à faire, disparaît quand c'est fait.
  - **TEMPORAIRE** : n'existe que pendant une fenêtre de temps (la salle ouverte, un compte à rebours).
- **Route actuelle.** L'adresse dans le code d'aujourd'hui (`lib/app/router`), relevée le 03/12/2026.
  « aucune » = cela n'existe pas encore.

Navigation d'aujourd'hui dans le code : Accueil · Foyer · Historique · Compte (tuteur) ; Accueil · Ma
classe · Apprendre · Mon espace (enfant guidé) ; Aujourd'hui · Apprendre · Suivi · Profil (adulte).
Navigation des maquettes : Accueil · Famille · Compte (images du directeur) ; voir `ARCHITECTURE.md` §1 et §9.
Un élément ne change de place que si une image ou une phrase du directeur le demande.

## 1. Avant et pendant la séance

| Fonctionnalité | Rôle | Besoins (données, actions) | Fréquence | Imp. | Nature | Placement retenu | Route actuelle |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Choisir le profil regardé | T | Liste des profils du foyer, état court de chacun (« Salle ouverte », « À 18:00 », « Samedi », « Demande »), drapeaux ; un toucher | À chaque ouverture | 1 | PERMANENT | Accueil, première rangée sous le titre ; même rangée sur Famille | `/tuteur` (sélecteur) |
| Voir la prochaine séance | T, E, A | Date, heure chez soi puis heure de La Mecque, durée, classe, enseignant, étape du programme | À chaque séance | 1 | PERMANENT | Accueil, carte de la séance (première carte) ; E et A : carte unique de leur accueil | `/tuteur`, `/eleve`, `/eleve/adulte` |
| Rejoindre la salle | T, E, A | État « rejoignable » venu du serveur ; bouton plein « Rejoindre avec Mariam » (T), « Rejoindre » (E, A) | À chaque séance | 1 | TEMPORAIRE | Dans la carte de la séance, à la place du bouton « Voir la classe », seulement quand la salle est ouverte | `/salle` |
| Compte à rebours et pastille « Salle ouverte » | T, E, A | Heure de début, état de la salle | À chaque séance | 1 | TEMPORAIRE | Dans la carte de la séance, ligne du décompte ; la pastille du profil reprend l'état en deux mots | `/tuteur` (signal vert) |
| Observer la classe | T | Consentement donné, classe en cours | Rare | 3 | TEMPORAIRE | Page Classe, action secondaire à côté de « Rejoindre », seulement pendant la séance | `/tuteur/classes/:classeId/observer` |
| Conseil d'appareil (« Tablette ou ordinateur conseillé ») | T, A | Aucune donnée | À chaque séance | 3 | PERMANENT | Dernière ligne de la carte de la séance, en petit | `/tuteur` |
| Séance reportée, nouvelle date à venir | T, E, A | État de la séance | Rare | 1 | OCCASIONNEL | La carte de la séance change d'état (pastille « Séance reportée ») ; aucune ligne ailleurs | `/tuteur` |
| Accès bloqué (impayé, suspension) | T, A | Motif, geste attendu | Rare | 1 | OCCASIONNEL | Pile « À faire », en tête, ambre ; la carte de la séance dit « Accès à cette classe temporairement indisponible » ; à l'enfant, jamais d'argent | `/tuteur` (bandeau), `/eleve` |

## 2. Ce qu'il y a à faire

| Fonctionnalité | Rôle | Besoins (données, actions) | Fréquence | Imp. | Nature | Placement retenu | Route actuelle |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Aucun appareil prêt pour un enfant | T | Appareils appairés du profil ; « Connecter » | Rare | 1 | OCCASIONNEL | Pile « À faire », première ligne quand une séance approche | `/tuteur/foyer/appairer/:eleveId`, `/tuteur/foyer/appareils` |
| Paiement du mois | T, A | Montant dû, date limite ; « Payer » | Chaque mois | 1 | OCCASIONNEL | Pile « À faire » ; le détail vit dans Compte, Finances | `/tuteur/foyer/recharge`, `/tuteur/compte/paiements`, `/eleve/finances` |
| Pays d'origine manquant | T, A | Profil sans pays d'origine ; « Indiquer » | Une fois | 2 | OCCASIONNEL | Pile « À faire », jamais bloquant ; la pastille du drapeau reste en pointillés tant que c'est vide | aucune |
| Photo à fournir | T, A | Profil sans photo ; « Ajouter la photo » | Une fois | 3 | OCCASIONNEL | Puce sur l'identité de la carte de la séance et de la fiche (comme sur les maquettes du directeur) ; pas dans la pile | `/tuteur/foyer/:eleveId/informations` |
| Inscription à reprendre | T, A | Étape où l'on s'est arrêté ; « Reprendre » | Une fois | 1 | OCCASIONNEL | Pile « À faire », en tête tant que le dossier n'est pas complet | `/tuteur/inscription-reprise` |
| Consentement d'observation à donner | T | Demande en attente ; « Lire et répondre » | Rare | 3 | OCCASIONNEL | Pile « À faire » | `/tuteur/compte/consentements` |
| Proposition de la direction à accepter ou refuser | T, A | Créneau proposé ; « Accepter », « Refuser » | Rare | 1 | OCCASIONNEL | Pile « À faire » et carte de la demande du profil (même geste, un seul écran de réponse) | `/tuteur/demandes/:demandeId` |
| Travail à préparer | T, E, A | Tâches de la semaine, case à cocher, lien vers le document | Chaque semaine | 2 | PERMANENT | Carte « Avant le prochain cours » (colonne de droite à l'ordinateur) ; page Classe, section du même nom | `/tuteur/classes/:classeId/travail` |
| Rattraper ce cours | T, E, A | Séance manquée ; « J'ai rattrapé ce cours » | Rare | 2 | OCCASIONNEL | Première ligne de « Avant le prochain cours », tant que ce n'est pas fait | `/tuteur/seances/:seanceId` |
| Notifications | T, E, A | Liste, lu et non lu, geste attendu | Chaque semaine | 2 | PERMANENT | La cloche de l'en-tête, avec son compteur ; jamais un halo sur le cercle Compte | `/tuteur/notifications`, `/eleve/notifications` |

## 3. La classe et le suivi

| Fonctionnalité | Rôle | Besoins (données, actions) | Fréquence | Imp. | Nature | Placement retenu | Route actuelle |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Page de la classe d'un profil | T, E, A | Nom, enseignant, horaire de la semaine, effectif, étape, prochaine séance | Chaque semaine | 2 | PERMANENT | Niveau 2 sous Accueil (« Voir la classe ») et sous Famille (ligne du membre) | `/tuteur/classes/:classeId`, `/tc/groupes` |
| Horaire de la semaine | T, E, A | Jours, heure chez soi et à La Mecque | Rare | 2 | PERMANENT | Page Classe, colonne de droite | `/tuteur/classes/:classeId/planning` |
| Camarades de la classe | T, E, A | Prénoms, drapeaux ; rien d'autre | Rare | 3 | PERMANENT | Page Classe (non dessiné dans les maquettes de ce lot). Une classe d'enfants de 6 à 13 ans peut réunir filles et garçons (mixité allumée en production) ; à partir de 14 ans, jamais | aucune |
| Documents de la classe | T, E, A | Documents des cours, page en cours | Chaque semaine | 2 | PERMANENT | Inchangé : ligne « Bibliothèque » sur l'Accueil, sous la carte de la classe ; aussi dans la page Classe ; E et A : Apprendre, onglet Bibliothèque | `/tuteur/classes/:classeId/ressources`, `/tc/bibliotheque` |
| Progression dans le programme | T, E, A | Étape, lettres, règles, sourates vues | Chaque mois | 2 | PERMANENT | Page Classe, section « Où en est Mariam » ; E et A : Apprendre, onglet Programme | `/tuteur/classes/:classeId/progression`, `/tuteur/parcours/:eleveId`, `/eleve/apprendre` |
| Dernière séance | T, A | Présence, point de fin de séance de l'enseignant, qualité du réseau si elle est mesurée | À chaque séance | 2 | PERMANENT | Inchangé : Accueil, sous la carte de la classe et le travail ; lien « Voir l'historique » | `/tuteur/seances/:seanceId` |
| Historique des séances | T, A | Liste par date, classe, enseignant, présence, filtre par profil et par mois | Chaque mois | 2 | PERMANENT | Niveau 2 sous Accueil (ce n'est plus un onglet : images 1, 3, 8, 11) ; aussi depuis la page Classe | `/tuteur/suivi`, `/eleve/suivi` |
| Observations de l'enseignant | T, A | Notes transmises par la direction | Rare | 2 | OCCASIONNEL | Dans la séance concernée de l'Historique ; une nouvelle note arrive par la cloche | `/tuteur/suivi/observations`, `/tuteur/seances/:seanceId/observations` |
| Mon livret (résultats, attestations) | T, E, A | Bilans, attestations | Rare | 2 | PERMANENT | Page Classe, lien « Programme » ; E et A : Apprendre, onglet Mon livret | `/eleve/apprendre` |
| Coran et lecture | E, A | Document de la Bibliothèque | Chaque semaine | 2 | PERMANENT | Apprendre, onglet Bibliothèque | `/eleve/coran` |

## 4. Demandes et classes à venir

| Fonctionnalité | Rôle | Besoins (données, actions) | Fréquence | Imp. | Nature | Placement retenu | Route actuelle |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Suivre une demande de classe | T, A | Étape sur 5, phrase de l'étape, ce qu'il y a à faire (souvent rien) | Une fois par profil | 1 | TEMPORAIRE | Pour un profil sans classe, la carte de la demande prend la place de la carte de la séance ; « Suivre la demande » ouvre la page de suivi | `/tuteur/attente/:demandeId`, `/tuteur/demandes/:demandeId`, `/eleve/attente/:demandeId` |
| Classe confirmée, enseignant à venir | T, A | Classe, horaire, date du premier cours ; aucun nom d'enseignant inventé | Une fois | 1 | TEMPORAIRE | La carte de la séance, avec « Enseignant à venir » à la place du nom | `/tuteur` |
| Choisir une classe, faire une demande | T, A | Vitrine (sans enseignant), jour et heure obligatoires | Une fois par profil | 1 | OCCASIONNEL | Bouton de l'état vide du profil (« Choisir une classe ») ; jamais une carte permanente | `/tuteur/presentation`, `/tuteur/demandes` |
| Demander un changement de classe ou d'horaire | T, A | Classe actuelle, nouveau jour et heure | Rare | 3 | OCCASIONNEL | Famille, « Actions utiles » | `/tuteur/demandes/changement` |
| Demander une pause d'un mois | T, A | Règle (effective le mois suivant si le mois est commencé) | Rare | 3 | OCCASIONNEL | Famille, « Actions utiles » | `/tuteur/suivi/pause`, `/eleve/suivi/pause` |

## 5. La famille et ses profils

| Fonctionnalité | Rôle | Besoins (données, actions) | Fréquence | Imp. | Nature | Placement retenu | Route actuelle |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Voir tous les profils du foyer | T | Membres, classe ou demande de chacun, prochain cours, ce qui manque | Chaque semaine | 2 | PERMANENT | Onglet Famille : résumé en trois chiffres, puis une ligne par membre | `/tuteur/foyer` |
| Ajouter un profil élève | T | Prénom, date de naissance, pays d'origine et de résidence | Rare | 2 | PERMANENT | Dernière case de la rangée des profils ; bouton « Ajouter » de l'en-tête de Famille | `/tuteur/foyer/ajouter` |
| Fiche d'un enfant | T | Identité, matricule, classe, progression, appareils, paiement | Chaque mois | 2 | PERMANENT | Niveau 2 sous Famille | `/tuteur/foyer/:eleveId` |
| Modifier l'identité (photo, pays, date de naissance) | T, A | Champs du profil | Rare | 3 | PERMANENT | Fiche enfant, carte « Identité », bouton « Modifier » | `/tuteur/foyer/:eleveId/informations`, `/tuteur/foyer/:eleveId/inscription` |
| Interface guidée, couleur du profil, caméra | T | Réglages par profil | Rare | 3 | PERMANENT | Fiche enfant, « Paramètres de Mariam » | `/tuteur/foyer/:eleveId/interface`, `/couleur`, `/camera` |
| Accès de l'enfant : code PIN, appareils | T | Appareils appairés, code ; « Changer le code », « Retirer » | Rare | 2 | PERMANENT | Fiche enfant, carte « Appareils » ; vue d'ensemble dans Famille, « Appareil familial » | `/tuteur/foyer/:eleveId/acces`, `/tuteur/foyer/:eleveId/appareils`, `/tuteur/foyer/appareils` |
| Ouvrir l'espace de l'élève sur cet appareil | T, E | Choix du profil, code PIN | Chaque semaine (appareil partagé) | 1 | PERMANENT | Famille, carte « Appareil familial » ; sur l'appareil partagé, écran « Qui apprend aujourd'hui ? » puis code PIN | `/connexion/eleve`, `/connexion/eleve/code`, `/connexion/eleve/scanner` |
| Drapeaux de chaque personne | T, E, A | Pays d'origine, pays de résidence | Toujours | 2 | PERMANENT | Une ou deux pastilles en bas à gauche de chaque avatar (origine, puis résidence si elle diffère) | aucune (composant unique à venir dans `lib/core`) |

## 6. Messages, compte, argent

| Fonctionnalité | Rôle | Besoins (données, actions) | Fréquence | Imp. | Nature | Placement retenu | Route actuelle |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Messages avec la direction et l'enseignant | T, A | Fils, non lus, écrire | Chaque semaine | 2 | PERMANENT | Inchangé : depuis la Classe (« Écrire à Sayyida Amina ») et depuis Compte (« Écrire à la direction ») | `/tuteur/messages`, `/tuteur/messages/:filId` |
| Donner son numéro WhatsApp | T, A | Numéro | Une fois | 3 | OCCASIONNEL | Inchangé : ligne sur l'Accueil, pour les comptes sans numéro seulement | `/tuteur` (ligne) |
| Finances : ce qui est dû, ce qui est payé | T, A | Solde, prochaine date, mouvements, reçus | Chaque mois | 2 | PERMANENT | Inchangé : carte « Finances de Mariam » sur l'Accueil, après « Dernière séance » ; Compte, « Paiements » ; par enfant dans sa fiche. Ce qui est à payer est en plus dans la pile | `/tuteur/compte/paiements`, `/tuteur/foyer/:eleveId/finances`, `/tuteur/foyer/:eleveId/mouvements`, `/eleve/finances` |
| Nos prix, en toute transparence | T, A | Prix, répartition en pourcentages | Rare | 3 | PERMANENT | Compte, Finances, lien | `/tuteur/foyer/prix` |
| Informations du titulaire | T, A | Nom, courriel, téléphone, pays | Rare | 3 | PERMANENT | Compte, section « Mon compte » | `/tuteur/compte/informations` |
| Sécurité et accès | T, A | Mot de passe, appareils connectés, sorties | Rare | 2 | PERMANENT | Compte, section « Sécurité » | `/tuteur/compte/securite`, `/acces`, `/sorties` |
| Préférences : langue, apparence, notifications | T, A | Réglages | Rare | 3 | PERMANENT | Compte, section « Préférences » | `/tuteur/compte/preferences`, `/preferences/apparence` |
| Aide | T, E, A | Questions, contact | Rare | 3 | PERMANENT | Compte, section « Aide » ; E : bouton « Aide » de son accueil | `/tuteur/compte/aide`, `/eleve/aide` |
| Consentements, informations légales, mes données | T, A | Textes, export, retrait | Rare | 3 | PERMANENT | Compte, dernière section | `/tuteur/compte/consentements`, `/informations-legales`, `/mes-donnees` |
| Recherche | T, A | Tout le contenu de la famille | Rare | 3 | PERMANENT | Inchangé : loupe en icône dans les actions d'en-tête, à côté de la cloche | `/recherche` |

## 7. États de tout écran

| État | Rôle | Ce qu'on montre | Nature | Placement retenu |
| :--- | :--- | :--- | :--- | :--- |
| Chargement | tous | La forme de l'écran en gris, à la place exacte du contenu | TEMPORAIRE | L'écran lui-même |
| Vide, aucun enfant | T | Une phrase, un seul bouton « Ajouter un profil élève » | OCCASIONNEL | Accueil, à la place des cartes |
| Aucune classe | T, A | « Choisir une classe » à la place de la carte de la séance | OCCASIONNEL | Accueil, même place |
| Classe confirmée, enseignant à venir | T, A | La carte de la séance sans nom d'enseignant | TEMPORAIRE | Accueil, même place |
| Erreur | tous | Une phrase vraie sur la cause, « Réessayer » | TEMPORAIRE | À la place du contenu qui a échoué, jamais toute la page si le reste est lisible |
| Hors ligne | tous | Bandeau en haut du contenu, dernières données connues avec leur heure | TEMPORAIRE | Sous l'en-tête |

## 8. Ce qui change sur l'Accueil, et ce qui ne change pas

Depuis la consigne du directeur du 03/12 à 21 h 25, l'Accueil garde tous ses blocs à leur place. Deux
choses seulement changent, chacune avec sa source (`ARCHITECTURE.md` §9) :

| Bloc d'aujourd'hui | Dans la maquette |
| :--- | :--- |
| Bandeau de blocage ou de paiement, invite de consentement, ligne WhatsApp, empilés au-dessus des cartes | Lignes d'une seule pile « À faire », là où ses images 8, 11 et 12 posent l'alerte |
| Carte de suivi d'attente au-dessus de la grille | La carte de la situation du profil concerné (source faible, à confirmer) |
| Carte de la classe, ligne Bibliothèque, « Avant le prochain cours », « Dernière séance », carte Finances | Inchangés, même ordre |
