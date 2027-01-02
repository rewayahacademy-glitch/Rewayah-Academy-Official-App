# Tout ce qui s'exporte : une seule liste, un seul comportement (02/01/2027)

Directeur, 02/01/2027 : « la liste complète des choses qui seront exportables, là où on doit les installer […] et surtout
le comportement, parce que tu refuses toujours de voir la chose comme un seul corps ».

## 1. Un seul corps
- UN catalogue dans le code : sujet (élève, enseignant, famille, classe, équipe, candidat, liste) -> papiers -> service ->
  qui y a droit -> source des données. Aucun écran ne dresse sa propre liste de papiers.
- UN bouton, « Exporter », en haut de la page du sujet, toujours au même endroit. Il ouvre UNE feuille : les papiers permis
  à celui qui regarde, et rien d'autre. La même feuille s'ouvre depuis le menu « ... » d'une ligne et depuis la barre des cases cochées.
- QUATRE gestes, les mêmes partout : Voir, Télécharger (PDF), Imprimer, Partager (feuille du téléphone). La direction en a
  un cinquième : Envoyer dans l'application, avec le nom de la personne et une confirmation. Liste : « Tableau » en plus.
- Exporter n'écrit rien. Seul « Envoyer » laisse une trace, sur l'objet : « Envoyé à la famille le 2 janvier ».
- Le papier dit ce que l'écran dit : mêmes lectures serveur, mêmes mots, mêmes heures. Jamais une seconde requête inventée.
- Langue : celle du destinataire. Heure : celle du destinataire d'abord, avec sa ville, puis celle de l'autre.
- Donnée absente : la ligne ne s'imprime pas ; côté direction, la feuille dit ce qui manque avec un lien pour compléter.
- Papier impossible (élève sans classe, aucun paiement) : il reste dans la feuille, avec la raison. Jamais un bouton muet.
- Un enfant ne voit jamais d'argent ni de papier de la famille. Jamais de contacts sur les papiers échangés entre
  famille et enseignant. Le serveur décide des droits.
- Plusieurs personnes : un PDF, une page par personne ; à la fin, qui n'a pas pu être fait, et pourquoi.

## 2. Catalogue
SUJET | PAPIER | SERVICE | QUI L'EXPORTE | OÙ | ÉTAT au 02/01
Élève | Fiche complète | Planification | direction | dossier élève, liste | nouveau modèle, bouton « Exporter » sur le dossier (direction) ; à prouver en production
Élève | Emploi du temps | Planification | direction, famille, élève adulte, enseignant (ses cours) | dossier, La semaine | nouveau, direction, depuis le dossier ; famille, élève, enseignant et « La semaine » : pas faits
Élève | Suivi : étape, présences, à réviser | Planification | direction, famille, élève adulte, enseignant de la classe | dossier, progression | à créer
Élève | Votre nouvel élève (pour l'enseignant) | Planification | direction, son enseignant | dossier, classe | nouveau, direction ; côté enseignant : pas fait
Élève | Certificat d'inscription | Admissions | direction, famille, élève adulte | dossier, documents | existe
Élève | Carte d'élève | Admissions | direction, famille, l'élève | dossier, compte | existe
Enseignant | Fiche complète | Enseignants | direction | dossier enseignant, liste | nouveau, direction ; attend la migration de lecture
Enseignant | Votre enseignant (pour la famille) | Planification | direction, famille, élève adulte | dossier, classe | nouveau, depuis le dossier de l'élève (direction) ; côté famille : pas fait
Enseignant | Emploi du temps | Enseignants | direction, lui-même | dossier, Ma semaine | nouveau, direction ; attend la migration de lecture ; côté enseignant : pas fait
Enseignant | Attestation de collaboration | Enseignants | direction, lui-même | dossier, documents | existe
Enseignant | Attestation d'activité | Enseignants | direction, lui-même | dossier, documents | existe
Enseignant | Relevé de revenus du mois | Financier | direction, lui-même | dossier, Mes revenus | existe, incomplet
Enseignant | Relevé des versements | Financier | direction, lui-même | dossier, documents | existe
Enseignant | Contrat signé | Direction générale | direction, lui-même | dossier, documents | existe
Enseignant | Carte d'enseignant | Enseignants | direction, lui-même | dossier, compte | existe
Famille | Fiche de la famille | Admissions | direction | dossier famille, liste | à créer
Famille | Emploi du temps de tous les enfants | Planification | direction, famille | dossier, La semaine | à créer
Famille | Reçu de paiement | Financier | direction, famille, élève adulte | paiements, documents | existe
Famille | Relevé des paiements (période) | Financier | direction, famille, élève adulte | paiements | à créer
Famille | Engagement signé | Direction générale | direction, famille | dossier, documents | existe
Famille | Carte de parent | Admissions | direction, parent | compte | existe
Classe | Fiche de la classe | Planification | direction, son enseignant | page de la classe | à créer
Classe | Liste d'appel | Planification | direction, son enseignant | page de la classe | à créer
Classe | Suivi de la classe (cahiers) | Planification | direction, son enseignant | page de la classe | à créer
Équipe | Fiche du membre | Direction générale | direction, lui-même | fiche du membre | à créer
Équipe | Carte de membre | Direction générale | direction, lui-même | fiche, compte | existe
Candidat | Dossier de candidature | Enseignants | direction | dossier du candidat, liste | à créer
Listes | Élèves, enseignants, équipe | selon la liste | direction | la liste | existe, ignore parfois les cases
Listes | Familles, classes, candidatures, paiements | selon la liste | direction (comptable : paiements) | la liste | à créer
Direction | Planning de la semaine | Planification | direction | planning | à créer

## 3. Par rôle
Direction : tout. Enseignant : ses papiers, et ceux de ses classes et de ses élèves, sans contact ni argent de la famille.
Famille et élève adulte : les leurs. Enfant : sa carte et son emploi du temps, rien d'autre. Comptable : papiers du Service Financier.

## 4. Ordre
1) catalogue + feuille « Exporter » + fiche élève, fiche enseignant, emplois du temps, « votre enseignant » / « votre nouvel élève » ;
2) classe (fiche, appel, suivi), famille, listes ; 3) finances, équipe, candidat, anciens papiers rhabillés, anciens boutons retirés.


## Suivi de construction (branche claude/papiers-modele-final)

- Fait : catalogue (`lib/features/exporter/catalogue.dart`), feuille « Exporter » (Voir, Télécharger, Imprimer, Partager, Envoyer non branché), bouton sur le dossier d’un élève et d’un enseignant confirmé.
- « Envoyer dans l’application » : il faut côté serveur une fonction de la direction qui reçoit le PDF, le range dans un seau privé, crée la notification et écrit sur l’objet « Envoyé à ... le ... ». Rien n’est branché.
- Pas fait : famille, classe, équipe, candidat, paiements, relevés, boutons des espaces famille, élève et enseignant, retrait de la page « Fiche à partager » (elle porte l’envoi WhatsApp), anciens papiers rhabillés, langue du destinataire (le papier suit la langue de l’écran).

### Tranche 1 (état au 02/01, codée et essayée sur la branche, rien d’installé, non prouvée en production)

- Fait : emploi du temps imprimé avec le jour et la date, la période et la ville des heures (jamais « aujourd’hui » ni « cet appareil » ; sans ville connue, aucun papier) ; « Votre enseignant » depuis La semaine de la famille et de l’élève adulte ou enfant ; « Votre nouvel élève » depuis la fiche de l’élève chez l’enseignant ; reçus, certificat et revenus du mois dans la feuille ; page « Fiche à partager » retirée, son adresse mène au dossier, son envoi WhatsApp est dans la feuille ; langue préréglée sur celle de la famille quand elle est connue ; droits de chaque lecture prouvés par `supabase/tests/scenarios_papiers_droits.sql`.
- Perdu avec l’ancienne page : l’image au format « story » de la fiche d’un élève.
- À installer après fusion : la lecture de la fiche d’un enseignant par la direction (migration `20261226402600`) ; sans elle, ce papier dit qu’il n’est pas encore disponible.
- Limites : la langue préréglée ne vaut que pour les papiers ouverts depuis le dossier d’un élève ; le relevé des revenus garde son ancien dessin et la langue de l’écran (tranche 2).
