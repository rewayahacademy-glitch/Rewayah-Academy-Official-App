# Le cycle complet d'une demande de créneau (01/12/2026)

Directeur, 01/12/2026 : « arrête de bricoler. il faut une vision globale de chaque fonctionnalité […] le moteur de
créneaux marche parfaitement côté famille mais tu as complètement oublié qu'il est impératif que ces résultats soient
visibles et traitables par la direction […] tu n'as jamais parlé d'une notif de demande de créneaux que la direction
recevrait. et une fois inscriptions ouvertes ce sera le bordel car des centaines de demandes qui tombent mais on ne voit
rien, n'entend rien. »

Ce document est la référence de tout lot qui touche une demande de créneau : la vitrine, la page de la direction, les
notifications, la capacité, le paiement. Un lot qui n'en couvre qu'un bout dit lequel, et ce qui reste.

## 0. Ce qui manque aujourd'hui (constaté le 01/12)

1. **La direction ne voit pas les demandes.** La première vraie demande (01/12, 03 h 47 UTC, une place de la vitrine)
   n'apparaît sur aucune page : la seule file (`choix_classe_vitrine`) ne lit que les demandes pour une classe existante.
2. **La direction est prévenue dans le vide.** Correction du 01/12 (vérifié en base) : la demande de 03 h 47 a bien créé une
   notification dans l'application pour la direction (`demande_horaire_recue`, une par demande, sans courriel), mais son
   lien ouvre l'ancienne page « Demandes » (`/admin/operations/demandes`, retirée de la barre latérale), qui lit une autre
   file (`demandes_en_attente`) : la demande n'y est pas prouvée. La famille, elle, reçoit deux notifications (application
   et courriel), constaté par le directeur.
3. **La vitrine peut vendre dix fois la même place.** Une cellule « 1 enseignant disponible » reste affichée même si 30
   familles l'ont déjà demandée : le moteur ne retire pas les demandes en cours de la capacité.
4. **Rien ne dit qui traite, ni depuis quand une demande attend.**
5. Le paiement à l'envoi (garantie) est décidé, pas construit (lot VT-PAIEMENT).

## 1. Les états d'une demande (une seule ligne de vie, jamais deux)

| État | Qui le pose | Ce que voit la famille (accueil) | Ce que voit la direction |
| :--- | :--- | :--- | :--- |
| Envoyée | la famille | « Demande reçue » | nouvelle, compteur rouge, minuteur d'attente |
| Prise en charge | la direction (ouvrir la demande suffit) | « La direction étudie votre demande » | qui l'a prise, depuis quand |
| Regroupée | le serveur (même triplet, même heure, même public, même langue) | inchangé | dans « Par créneau », avec les autres demandes du même créneau |
| Classe à ouvrir | le serveur (seuil d'ouverture atteint) | « Assez de familles : la classe se prépare » | alerte « la classe peut ouvrir » |
| Enseignant proposé → entretien → affecté | la direction (liste « Entretiens à faire en premier », OF-S1) | « Enseignant affecté », sa date de premier cours | l'enseignant, son statut |
| Placée | la direction (classe existante ou classe créée) | « Classe confirmée », la date | sortie de la file, entrée dans la classe |
| Payée | la famille (garantie à l'envoi, VT-PAIEMENT) | « Tout est prêt » | marquée payée |
| Contre-proposée | la direction (un autre créneau réel) | « La direction vous propose … » avec Accepter / Refuser | attend la réponse, minuteur |
| Fermée | la famille (annule) ou la direction (motif écrit) | la raison, en une phrase | archivée, jamais effacée |

Une demande ne sort de la file de la direction que placée, contre-proposée acceptée, ou fermée avec motif.

## 2. La direction voit et entend

**Notifications (sans bruit, même à des centaines de demandes)** — par `private.notifier_direction`, à toute personne qui
a la capacité de traiter les demandes :
- nouvelle demande : une notification regroupée, mise à jour (« 3 nouvelles demandes de créneaux depuis 9 h »), jamais
  une par demande ;
- un créneau atteint le seuil d'ouverture : une notification par créneau (« Mar-Jeu-Sam 19 h Paris, filles 6-9 ans,
  français : 2 demandes, la classe peut ouvrir ») ;
- une demande attend plus de 48 heures sans prise en charge : une alerte ;
- une famille annule, accepte ou refuse une contre-proposition ;
- un résumé chaque matin (nouvelles, en attente, plus vieilles, classes à ouvrir).
Le compteur de la barre latérale et du tableau de bord est lu au serveur, en direct.

**La page « Demandes de créneaux »** (Classes), deux vues des mêmes demandes :
- **Par créneau** (le travail principal) : un groupe par créneau compatible, son nombre de demandes, le seuil, les
  enseignants possibles (candidats prêts et recrutés), et le geste « Créer la classe avec ces demandes » ; elle remplace
  l'onglet « À ouvrir » (une page par chose) ;
- **Une par une** : toutes les demandes, les plus anciennes d'abord, minuteur d'attente, filtres en champs déroulants ;
  gestes : ouvrir le dossier, placer dans une classe existante, contre-proposer, fermer avec motif.
Gestes en lot (plusieurs demandes d'un coup). Pagination serveur.

**La page « Vitrines et vraies classes »** (onglet de Classes) : la vitrine telle que la voit une famille d'un profil
choisi ; pour chaque place, les enseignants disponibles, les demandes déjà reçues et les places restantes.

## 3. La capacité réelle (ne jamais vendre une place qui n'existe pas)

Places d'une cellule = enseignants libres sur ce créneau × taille de classe (réglages : 4 débutants, 5 enfants, 6 adultes)
− demandes vivantes sur ce créneau. À zéro, la cellule sort de la vitrine ; en dessous d'une classe restante, la carte dit
« Dernières places ». Un enseignant proposé pour une classe en formation est réservé sur ce créneau.

## 4. La famille est prévenue à chaque étape, dans l'application ET par courriel

Comme aujourd'hui pour « demande reçue » (directeur, 01/12 : « la famille elle, reçoit deux notifs in app et e-mail »),
chaque étape part par les deux canaux : prise en charge, classe confirmée avec la date, enseignant affecté,
contre-proposition (à accepter ou refuser), paiement reçu, rappel la veille du premier cours, fermeture avec la raison.
La direction aussi : notification dans l'application (regroupée) et courriel (résumé du matin, et alerte de seuil).

## 5. Ce qui existe déjà et ce qui manque

| Morceau | État |
| :--- | :--- |
| Vitrine famille, moteur des places, genre sur place | en production (#787, #788) |
| Cartes identiques, jour choisi grisé, prix | en cours (VT-CARTES-E) |
| Vitrine vue par la direction | en cours (VT-ADMIN-S, VT-CARTES-E) |
| Regroupement des demandes, « Créer la classe » | existe (« À ouvrir », DECISION-OFFRES-GROUPES) ; à fondre dans la page des demandes |
| Entretiens à faire en premier (candidats d'un créneau) | existe (OF-S1, OF-E0) |
| Placer, créer une classe, affecter un enseignant, fixer la date | existent (CL-S3) ; écrans en cours (CL-E3, #786, en pause) |
| Suivi de la famille en cinq étapes | existe ; états « prise en charge » et « contre-proposée » à ajouter |
| Notifications à la direction | une par demande, application seulement, lien vers une page qui ne la montre pas : **à refaire** (regroupée, courriel, lien vers la nouvelle page) |
| Capacité déduite des demandes | **manque** |
| Lecture serveur de toutes les demandes | **manque** |
| Paiement à l'envoi, remboursement | **manque** (VT-PAIEMENT) |

## 6. Les lots, dans l'ordre (une PR chacun)

1. **CY-S1 (serveur)** : états « prise en charge », « contre-proposée », « fermée avec motif » ; lecture de toutes les
   demandes (une par une et par créneau) ; notifications à la direction (regroupées, seuil, 48 h, résumé du matin) ;
   capacité déduite des demandes dans la vitrine.
2. **CY-E1 (écran)** : page « Demandes de créneaux » (Par créneau, Une par une, gestes en lot), qui remplace « À ouvrir »
   et la file actuelle ; compteur dans la barre latérale.
3. VT-ADMIN-S et VT-CARTES-E (en cours) : vitrine vue par la direction, cartes complètes.
4. **CY-E2** : nouveaux messages de la famille (prise en charge, contre-proposition).
5. VT-PAIEMENT : garantie à l'envoi et remboursement.

## 7. Décisions du directeur (recommandations du pilote, appliquées sauf contre-ordre)

- Seuil d'ouverture d'une classe : **2 demandes** (D13, jamais tranché).
- Alerte d'attente : **48 heures** sans prise en charge.
- Résumé du matin : **oui**, dans l'application et par courriel, à 8 h heure de Paris.
- Qui reçoit : toute personne de la direction qui a la capacité de traiter les demandes.
