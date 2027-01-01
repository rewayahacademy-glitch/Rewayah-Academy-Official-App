# GESTION DES ÉLÈVES : étude du domaine (28/11/2026)

Demande du directeur, 28/11/2026 : « tu oublies qu'il y a déjà le panneau latéral de l'admin » ; « les élèves
enfants sont dans un conteneur important qui doit jouer un rôle : la famille, c'est là que vient la plupart
des problèmes » ; « quelles actions backend pour la famille, quelles interactions […] toutes les situations et
états […] transférer, évaluer, suspendre, radier, cours reportés et rattrapages […] le paiement qui a été
bricolé plusieurs fois par morceaux […] l'interaction enseignant-élève dans la console, et à quelle mesure » ;
« tu t'es directement mis sur les maquettes alors que tu n'as rien pensé en amont ».

**Statut : proposition du pilote, relue par Fable le 28/11 (corrections intégrées, §12), non validée par le directeur.** Les maquettes du 28/11
(`maquettes/gestion-eleves.html`) sont suspendues : elles ne montraient ni la famille, ni l'argent, ni la vie
de classe. On redessine après validation de ce modèle.

Sources : relevés en lecture seule du 28/11 (code de `main`, migrations, documents) et vérification en
production (fonctions présentes, volumes anonymes). Chaque fait porte sa source dans les relevés ; ce document
garde les conclusions.

## 0. Volumes réels en production (28/11/2026, comptages anonymes)

11 tuteurs, 13 comptes élèves, 25 profils d'apprenant autonome (adultes, dont des tuteurs qui apprennent),
23 classes créées, **5 élèves dans une classe**, 8 demandes famille ou adulte marquées « en cours » (correction du
28/11 : 7 sont déjà acceptées, le serveur n'ayant pas d'état « acceptée » ; **une seule attend une décision**), 11 factures, 1 foyer à
deux tuteurs, 0 paiement Stripe réel constaté (document du 23/11). Conséquence : c'est le bon moment pour poser
le modèle, il y a très peu de données à reprendre.

## 1. Cinq principes

1. **On gère des familles, on suit des élèves.** La famille est l'unité de contact, de décision et de
   paiement (le titulaire paie et décide). L'élève est l'unité de classe, de présence, de progression. Un adulte
   seul est une famille d'une personne ; un parent qui apprend reste dans sa famille (et compte aujourd'hui dans
   le rang de prix de ses enfants).
2. **Une seule vérité serveur par question** : la phase d'un élève, l'état de paiement d'un élève pour un mois
   (n'existe pas aujourd'hui : l'état actuel est par élève, sans mois), l'état d'une famille. L'écran ne calcule
   rien, ne reconstitue rien.
3. **Chaque événement de vie est un geste serveur nommé** : motif, auteur, date d'effet, journal, notification
   de la famille, et ses conséquences sur la classe, l'argent et la pédagogie décidées à l'avance, pas au cas
   par cas. Exception écrite : un signalement pour la sécurité de l'enfant n'est jamais notifié à la famille.
   Chaque geste irréversible est protégé contre la double décision (le premier gagne, le second voit qui a
   décidé et quand).
4. **Rien ne se supprime, tout se date** : entrée, pause, suspension, départ, radiation, réinscription. Seule
   exception : l'effacement légal d'un compte, déjà en place, encadré par sa propre règle.
5. **Un objet, une page** : Famille, Élève, Classe ont chacun une seule page dans la console, la même d'où
   qu'on l'ouvre, toujours en lien, jamais recopiée.

## 2. Les objets : ce qui existe, ce qui manque

| Objet | Aujourd'hui | Ce qui manque |
| :--- | :--- | :--- |
| **Famille** (`households`) | Conteneur nu : un fuseau, un titulaire, un statut `active/suspended/closed` dont `suspended` n'est jamais posé. Tuteurs et enfants partagent `profiles.household_id`. Aucune page côté direction : l'onglet « Familles » liste des comptes de tuteurs et reconstitue le foyer dans le navigateur. | Nom d'affichage (« Famille X »), langue de communication, pays et fuseau, contact préféré (WhatsApp, courriel), **état calculé**, solde et dette, membres, journal, notes internes, page dans la console |
| **Titulaire** | Seul à décider et à payer ; un seul foyer par personne | Rien de bloquant ; voir le second adulte |
| **Second adulte** | Rejoint par invitation, lit, écrit dans le fil du foyer, **aucun droit propre** ; un tuteur qui a des enfants ne peut pas rejoindre un autre foyer | Décision : droits du second adulte (payer ? demander une pause ?) ; parents séparés impossibles aujourd'hui |
| **Élève enfant** | Profil `minor`, pas de date de naissance (l'âge sert à l'inscription puis disparaît), matricule propre | Date de naissance ou année, bascule à 18 ans, phase unique |
| **Élève adulte** | Profil `autonomous` ; un tuteur qui apprend est le même compte (tuteur + élève) | Apparaît deux fois dans les listes actuelles (tuteur et élève) : à traiter dans les listes |
| **Classe** (`groupes`) | Création, enseignant, capacité au plus 6, créneaux, fusion, clôture ; « en attente d'enseignant » | Aucun minimum surveillé, aucune vue des places libres |
| **Appartenance à une classe** (`groupe_membres`) | Ligne avec `left_at`, `left_reason` ; au plus une classe active par élève | Aucun statut : « en classe » se déduit de `left_at IS NULL` |
| **Séance** (`sessions`) | 9 états (prévue, en cours, terminée, enseignant absent, élève absent, panne, annulée…) ; report automatique si l'enseignant ne vient pas, nouvelle date fixée par la direction | Aucun geste « annuler cette séance » ; aucun état « reportée » (c'est une table à part) ; `student_absent` jamais posé |
| **Facture d'un élève pour un mois** | Une par élève et par mois ; statuts `a_financer`, `financee`, `annulee` ; l'état « à payer, payé, en retard, exonéré » est calculé **par élève, sans mois** (`fac_etat_paiement`) et reste « payé » à vie pour un élève parti ; relances J-7, J-3, J-1 ; accès coupé au 4e jour | Voir §6 : trois vocabulaires, aucun état par mois, règles de pause, de départ et de transfert absentes |
| **Crédit** | Par élève, jamais par famille ; aucun transfert entre frères et sœurs (décision du 23/11) | Sort du crédit d'un élève parti |
| **Dette de la famille** | Frais de litige ; bloque l'ajout d'un enfant et toute demande de classe | Rien |

## 3. Les états, en deux couches

L'erreur de la page actuelle : une seule pilule de couleur mélange « où en est la personne » et « ce qui
demande une action ». On sépare :

- **la phase** : une seule valeur, calculée par le serveur, qui range la personne dans une liste ;
- **les signaux** : plusieurs à la fois, chacun avec son geste qui le lève, affichés en petites marques sur la
  ligne et en tête du dossier.

### 3.1 Phase d'un élève (une seule à la fois)

| Phase | Sens | Entrée | Sortie |
| :--- | :--- | :--- | :--- |
| Dans une demande | Prénom, âge, genre dans la demande de la famille ; pas encore de profil | demande envoyée | accepter, refuser |
| Accepté, sans classe | Élève de l'académie, matricule actif, aucune classe | accepter | placer |
| En classe | Une classe active | placer, transférer | pause, suspension, départ, radiation |
| En pause | Mois de pause ou exception accordée ; garde sa place | pause accordée | fin de pause |
| Suspendu | Accès coupé, place gardée : paiement (automatique) ou décision de la direction | relance non payée, décision | paiement, levée |

Priorité quand deux faits se superposent : Parti, puis Suspendu, puis En pause, puis En classe, puis Accepté sans
classe. « Payé » n'est jamais une phase : l'argent est un signal. Une pause doit suspendre relances et
suspension (aujourd'hui aucune fonction d'argent ne lit la pause : l'élève en pause est facturé puis suspendu).
| Parti | Sorti de l'effectif avec une date et un motif : départ de la famille, radiation, fin de parcours, majorité | geste daté | réinscription |

### 3.2 Signaux d'un élève (plusieurs à la fois)

Paiement en retard · dossier incomplet · absences répétées · transfert demandé ou conseillé · évaluation à
faire · étape proposée par l'enseignant à confirmer · signalement ouvert · séance à rattraper · demande de la
famille en attente (pause, horaire).

### 3.3 État d'une famille (calculé à partir de ses membres et de son argent)

Invitée · Inscription interrompue · Demande envoyée · À compléter · Active · Active avec un signal (retard,
dette, enfant suspendu) · Partie (plus aucun élève actif) · Refusée.

### 3.4 Classe

À ouvrir (regroupement de demandes) · En attente d'enseignant · Active · Active sous le minimum · Fermée
(fusion ou clôture).

### 3.5 Séance

Prévue · Tenue · Non tenue par l'académie (enseignant absent, nouvelle date due) · Annulée (fermeture,
changement d'horaire) · Manquée par l'élève (à rattraper par l'élève seul, selon la charte) .

## 4. Qui parle à qui, et ce que voit la console

| Relation | Canal aujourd'hui | Ce que la console doit montrer | Décision ouverte |
| :--- | :--- | :--- | :--- |
| Famille et ses enfants | Le titulaire crée les profils, les appareils, la pause, paie ; l'enfant n'a pas de messagerie | Les membres de la famille et la phase de chacun | Droits du second adulte |
| Famille et direction | Fil famille-équipe, WhatsApp (lecture tracée), courriel (file), annonces, demandes de pause et d'horaire | Un journal unique de la famille : messages, contacts, demandes, décisions, paiements | — |
| Direction et enfant | **Jamais de message privé à un mineur** (protection en place) ; tout geste sur l'enfant passe par la famille et lui est notifié | Les gestes sur l'enfant depuis son dossier, avec la notification à la famille visible | — |
| Direction et adulte autonome | Direct | Comme une famille d'une personne | — |
| Enfant et classe | Appartenance, présence calculée, étape, travail à préparer | Classe, enseignant, présences, étape, dernière séance | — |
| Enseignant et famille | Fil foyer-enseignant ; la direction ne le lit pas (règle C6, « à confirmer ») | Voir la décision | **La direction voit-elle ces échanges ?** Option proposée : la date et le nombre des derniers échanges, et la lecture seulement sur signalement |
| Enseignant et direction | Signalement (`student_concern`), absence, remplacement, cahier | Les signalements et les propositions d'étape sur le dossier de l'élève ; « Écrire à l'enseignant » depuis le dossier | — |

## 5. Les situations : déclencheur, geste, conséquences

Légende de la colonne « Serveur » : **oui** = geste en production ; **partiel** = existe avec un trou nommé ;
**non** = rien.

| # | Situation | Qui décide | Serveur | Classe | Argent | Famille prévenue | Trou principal |
| :- | :--- | :--- | :- | :--- | :--- | :- | :--- |
| 1 | Accepter une demande | direction | oui | — | facturation au premier jour de classe | oui | pas d'« accepter et placer » |
| 2 | Placer dans une classe | direction | oui | place prise | prorata **seulement à la toute première facture** ; un retour paie le mois plein | oui | aucune classe conseillée |
| 3 | Transférer (même horaire, classe parallèle) | direction | oui | | | oui | **la règle des frères et sœurs n'est pas vérifiée au transfert ni à la fusion** (correctif à livrer seul) |
| 4 | Transférer vers un autre horaire ou un autre niveau | direction, ou demande de la famille | **non** | | facture du mois figée, pas de prorata | | geste à créer |
| 5 | Changer d'horaire à la demande de la famille | famille demande, direction décide | partiel | | | oui | même trou que 4 |
| 6 | Évaluation d'entrée (entretien de lecture) | enseignant | **non** pour les élèves (décidé le 12/10 et le 02/11) | fixe l'étape d'entrée | — | | objet serveur à créer |
| 7 | Étape validée | enseignant propose, direction confirme | partiel (table des évaluations vide, point de séance sur une branche non fusionnée) | | | | voir `REPRISE-PROGRAMME-PEDAGOGIQUE.md` |
| 8 | Pause d'un mois | **direction seule** (la demande de la famille est fermée par un réglage tant que la règle d'argent n'est pas décidée) | oui | place gardée | **l'élève reste facturé, puis peut être suspendu pendant sa pause** | oui | décision du 07/11 (« effectif le mois suivant ») jamais codée |
| 9 | Suspension pour impayé | automatique au 4e jour | oui | accès coupé, place gardée | relances | oui | aucune date de libération de la place (« place libérée le 16 » non codée) |
| 10 | Suspension décidée par la direction (comportement) | direction | **non** | | | | geste à créer |
| 11 | Radiation | direction | **non** | | | | geste, motifs, préavis, contestation, réinscription : tout à décider |
| 12 | Départ décidé par la famille | famille, direction enregistre | partiel (retrait de la classe) | place libérée | le mois du départ reste facturé (même parti le jour de l'entrée) ; impayée, cette facture devient une **dette qui bloque la famille** ; aucun geste n'annule une facture | | aucun statut « parti » daté avec motif |
| 13 | La famille retire un enfant | titulaire | oui | sort de la classe | **aucune règle d'argent** | | règle 3 de `A-HARMONISER` ouverte |
| 14 | Absence d'un élève | — | présence calculée par la connexion | | — | | aucune justification par la famille ; seule la direction excuse |
| 15 | Absences répétées | règle | **non** (seulement dans la charte) | | | | moteur de suivi non construit |
| 16 | Séance non tenue par l'académie | automatique, la direction fixe la nouvelle date | oui | séance reportée | rien | oui | — |
| 17 | Séance manquée par l'élève | — | **non** | l'élève rattrape seul avec la lecture enregistrée (charte) | rien | | aucun « séance à rattraper » visible |
| 18 | Enseignant absent ou remplacé | enseignant, règle, direction | oui | remplacement | paie au remplaçant | oui | — |
| 19 | Enseignant qui quitte la classe | direction | partiel (réaffectation manuelle) | | | oui | retrait automatique après 14 jours non codé |
| 20 | Classe sous le minimum, dissolution | direction | **non** | fusion ou clôture à la main | | | aucune surveillance |
| 21 | Deux enfants d'une famille dans la même classe | règle | oui à l'ajout, **non** au transfert ni à la fusion | | | | voir 3 |
| 22 | Un enfant atteint 18 ans | — | **non** | | passe au prix adulte ? | | décision et geste |
| 23 | Second parent, séparation, changement de titulaire | titulaire, direction | partiel (reprise de foyer) | | qui paie | | parents séparés impossibles |
| 24 | La famille change de fuseau | famille | non vérifié | l'heure locale change | | | |
| 25 | Ramadan | direction | un interrupteur seulement | | | | aucun horaire de Ramadan |
| 26 | Signalement (comportement, sécurité de l'enfant) | enseignant dépose, direction traite | oui | | | selon le cas | non relié au dossier dans la console |
| 27 | Réinscription après départ ou refus | famille | partiel (refus : 30 jours) | | rang de fratrie | | aucun geste pour un parti |
| 28 | Comptes égarés, doublons, inscriptions interrompues | direction | partiel | | | | invisibles dans la console |
| 29 | Le premier enfant d'une fratrie part, ou reçoit une bourse | — | **automatique et silencieux** | | **le prix des autres change** (rang recalculé chaque mois ; le parent qui apprend compte dans le rang) | **non** | décision |
| 30 | Paiement d'avance (1 à 12 mois) puis pause, départ, transfert ou radiation | — | **non** | | le remboursement compte les mois commencés ; rien d'autre | | règles à décider |
| 31 | Classe sans enseignant | direction | partiel | | **l'élève est sans doute facturé sans cours** (la facturation ignore l'état de la classe ; à vérifier) | | décision |
| 32 | Séance reportée due à un élève parti ou transféré | — | **non** | le report reste attaché à l'ancienne classe | | | décision |
| 33 | Changement de type mineur ou adulte (18 ans, erreur de saisie) | — | **non** | **un seul champ commande à la fois la protection de l'enfant, le prix et la règle des frères et sœurs** | prix | | geste gardé, preuve, journal |

## 6. Le paiement : verdict et chantier à part

Ce qui est solide : un prix par élève et par mois, une seule fonction de montant (`fac_mensualite`), une seule
porte d'accès (`acces_paye`), un seul calcul de remboursement, Stripe en mode intégré, aucun calcul d'argent
côté écran. Le mois d'entrée est facturé depuis le 27/11 ; il reste 3 à 4 jours sans paiement avant la
suspension.

Ce qui est bricolé, et pourquoi la console ne peut pas afficher l'argent tel quel :

1. **Trois vocabulaires pour le même état** : côté famille (`finances_profil` : finance, manque, en
   confirmation, expiré, à régulariser, essai), côté fiche de la direction (`fac_etat_paiement` : à payer, payé,
   en retard, exonéré) et la porte d'accès (oui ou non). La famille peut lire « financé » pendant que la fiche
   dit « à payer ».
2. **Une facture à 0 $ (bourse) compte comme jamais payée** ; un crédit remboursé compte encore comme payé.
3. **Deux chemins de prix** : le remboursement et l'offre de plusieurs mois ne calculent pas le prix d'une
   séance de la même façon.
4. **Aucune règle pour la pause, le départ en cours de mois, le transfert en cours de mois.**
5. **Le rang de fratrie** suit la date de création du profil, recalculé chaque mois : si le premier enfant
   part, les autres changent de prix sans prévenir.
6. **Pas d'état par mois** : l'état actuel est par élève ; il reste « payé » à vie pour un élève parti qui a payé
   une fois. Le remboursement recalcule le rang d'aujourd'hui, pas celui de la facture remboursée.
10. **Un élève parti reste facturé pour son mois de départ** ; impayée, la facture devient une dette qui bloque la
   famille. Aucun geste n'annule une facture, hors effacement de compte.
11. **Le paiement d'avance** (1 à 12 mois) n'a aucune règle pour la pause, le départ, le transfert ou la radiation.
7. **Promis, absent ou de démonstration** : crédit de parrainage, encaissements du comptable, vue globale de la
   finance, reçus, libération de la place.
8. **Aucun paiement réel n'a encore traversé toute la chaîne** en production.
9. La paie de l'enseignant (47 %) n'est pas reprise quand une famille est remboursée après des séances suivies.

**Chantier PAIEMENT-UN, avant tout écran qui affiche de l'argent** : une seule lecture serveur qui rend, pour
chaque élève et chaque mois, et pour chaque famille, l'état, le montant dû, l'échéance et **la raison en mots** ;
un seul vocabulaire partout (famille, direction, comptable) ; les règles de pause, de départ, de transfert, de
fratrie et de premier paiement tranchées une fois par le directeur, puis codées ; des scénarios SQL pour chacune ;
un paiement réel de bout en bout. Relecture Fable obligatoire avant installation.

## 7. La famille dans la console : la montrer sans surcharger

Problème : l'enfant est géré seul, la famille n'apparaît qu'en morceaux (un tuteur sur la fiche, des comptes
dans un onglet). Proposition, sans maquette :

1. **Une page Famille**, la seule : en-tête (nom de famille, titulaire, second adulte, langue, contact,
   état global, argent dû = somme de ce que doivent ses membres et sa dette ; il n'existe pas de solde de famille) ; une carte par membre (phase, classe, signaux) ; un journal unique ; les gestes de
   famille (contacter, payer ou régler la dette, demander une pause, ajouter un enfant, changer de titulaire).
2. **Une marque de famille** sur chaque ligne d'élève : nom court et nombre de membres (« Famille X · 3 ») ;
   un clic ouvre la page Famille. Rien d'autre de la famille sur la ligne.
3. **La liste des élèves regroupable « par famille »** : une ligne de famille, ses enfants en dessous,
   repliable. Par défaut, liste à plat.
4. **Le dossier de l'élève** commence par « Fait partie de la famille X » avec les frères et sœurs en petits
   visages cliquables ; il ne recopie jamais le contact ni l'argent de la famille, il y renvoie.
5. **Une couleur stable par famille** pour reconnaître les frères et sœurs d'un coup d'œil (à vérifier avec la
   couleur de profil qui existe déjà).

## 8. L'enseignant dans la console : jusqu'où

Sur le dossier de l'élève : l'enseignant de sa classe, sa dernière séance, ses présences, les comptes rendus,
les signalements, les étapes proposées, et « Écrire à l'enseignant » (fil direction-enseignant existant). Pas
de lecture des échanges enseignant-famille sans décision du directeur (§4). Pas d'agenda d'enseignant dans la
page élève : il vit dans la page de la classe.

## 9. La barre latérale : intégrer, pas ajouter

Aujourd'hui (relevé du 28/11) : Accueil · Opérations (Espace de traitement, Classes à ouvrir, Classes, Offres
vitrine, Planning, Pilotage des horaires, Communications, E-mails, Avis, Chiffres, Commentaires du guide) ·
Personnes (Importer, Suppressions) · Pédagogie · Finance · Configuration · Sécurité et audit. Aucun compteur. Dans
la barre réduite, toucher un domaine qui a des sous-liens ouvre un menu au lieu de la page.

Proposition (les domaines de la direction au quotidien, dans l'ordre du travail) :

| Domaine | Ouvre | Sous-liens, avec compteur serveur |
| :--- | :--- | :--- |
| Accueil | tableau de bord | — |
| **Inscriptions** | les demandes à décider | À décider (n), À compléter (n), Invitations, Inscriptions interrompues, Refusés |
| **Élèves et familles** | les élèves | Élèves, Familles, Sans classe (n), En pause, Partis |
| **Classes** (sorti d'Opérations) | les classes | Classes, Classes à ouvrir (n), Planning, Séances reportées (n) |
| **Équipe** (chantier suivant) | les enseignants | Candidats, Enseignants, Équipe de la direction |
| Opérations | l'espace de traitement | Offres, Pilotage, Communications, E-mails, Avis, Chiffres, Guide |
| Pédagogie, Finance, Configuration, Sécurité | inchangés | |

Le domaine mélangé « Personnes » disparaît ; Importer et Suppressions vont dans le menu « Outils » des pages
concernées. Toucher un domaine ouvre toujours sa page, barre réduite comprise. Cette proposition remplace, si le
directeur la valide, l'idée non validée du 19/11 « Accueil, Personnes, Messages, le reste dans Plus » (PE-C8).

## 10. Les chantiers, dans l'ordre (corrigé après la relecture de Fable)

L'ordre du premier jet était dangereux : coder l'argent avant les événements datés est circulaire, et livrer
des gestes irréversibles avant les droits ouvre la double décision. Ordre retenu :

| # | Chantier | Contenu | Zone | Modèle | Relecture Fable |
| :- | :--- | :--- | :--- | :--- | :--- |
| 0 | CORRECTIF-FRATRIE | Règle des frères et sœurs vérifiée aussi au transfert et à la fusion, avec verrou sur le foyer. Règle déjà décidée : livré seul, sur feu vert du directeur | serveur | Sonnet | non |
| 1 | DÉCISIONS | §11, écrites et datées ; réunit le lot HARMONISER-ARGENT ; la question sur la paie de l'enseignant passe d'abord par l'alerte `REGLES-NOUVELLES.md` | directeur | — | — |
| 2 | ÉVÉNEMENTS | Le journal daté de la vie de chaque élève (entrée, placement, transfert, pause, suspension, départ, radiation, réinscription, changement de type) avec date d'effet, motif, auteur et règle de concurrence. Tout le reste lit ce journal | serveur | Sonnet | **oui** |
| 3 | DROITS | Un droit par geste, attribution d'un dossier, « Mes dossiers ». Avant tout geste irréversible | serveur | Sonnet | non |
| 4 | PAIEMENT-UN | État par élève **et par mois**, lu depuis les événements ; un seul vocabulaire ; départ, pause, transfert, paiement d'avance, rang de fratrie, crédit d'un parti, classe sans enseignant ; un paiement réel de bout en bout | serveur | Sonnet | **oui, avant installation** |
| 5 | PHASES | Phase (avec sa priorité) et signaux, listes à curseur, compteurs | serveur | Sonnet | non |
| 6 | GESTES-VIE | Accepter et placer, classes conseillées, transfert vers tout horaire ou niveau, départ, suspension par la direction, radiation, réinscription, changement de type gardé | serveur | Sonnet | **oui, avant fusion** |
| 7 | FAMILLE | Famille enrichie, état calculé, page, journal et notes ; changement de titulaire et droits du second adulte | serveur | Sonnet | **oui** (sécurité de l'enfant) |
| 8 | BARRE | §9 | écran | Sonnet | non |
| 9 | ÉCRANS | Inscriptions, Élèves, Familles, dossier, page Famille, d'après de nouvelles maquettes validées | écran | Sonnet, deux agents | non |
| 10 | CLASSES | Places libres, sous le minimum, séances reportées | écran et serveur | Sonnet | non |
| 11 | MÉNAGE et PREUVES | Une page par fonction, redirections, mesures, captures, cinq états, arabe | pilote | Haiku | — |

Articulation avec l'existant : ce chantier contredit la règle « aucune nouvelle règle » du plan Boucle 1, jamais
clos ; la demande du directeur du 28/11 prévaut, et c'est dit ici. Le moteur de suivi (absences répétées,
rattrapage, évaluation d'entrée) dépend de `REPRISE-PROGRAMME-PEDAGOGIQUE.md` et ne se relance pas sans ordre.

Répartition des modèles : Haiku pour les inventaires, redirections, clés de traduction et captures ; Sonnet pour
la construction ; le pilote pour l'orchestration, les contrats entre serveur et écrans et la vérification finale ;
Fable seulement pour ÉVÉNEMENTS, PAIEMENT-UN, GESTES-VIE et la partie sécurité de FAMILLE.

## 11. Décisions qui attendent le directeur (avec la recommandation du pilote)

Le directeur peut répondre « d'accord » ou changer une ligne. Rien n'est codé avant sa réponse datée.

**Famille**
- F1. La famille est l'unité de contact, de décision et de paiement ; l'élève, l'unité de classe. *Recommandé : oui.*
- F2. Second adulte. *Recommandé : il peut payer et écrire ; il ne décide pas (pause, retrait d'un enfant, changement de titulaire restent au titulaire).*
- F3. Parents séparés, un enfant dans deux foyers. *Recommandé : pas maintenant ; un enfant, un foyer ; limite écrite.*
- F4. Changement de titulaire. *Recommandé : geste de la direction seulement, après vérification, journalisé, les deux adultes prévenus.*

**Argent**
- A1. Pause. *Recommandé : une pause d'un mois civil accordée avant le 1er n'est pas facturée ; pendant la pause, ni relance ni suspension ; pendant un paiement d'avance, l'engagement est décalé d'un mois.*
- A2. Départ. *Recommandé : le mois commencé est dû ; aucune facture pour les mois suivants ; une facture déjà émise pour le mois suivant est annulée.*
- A3. Transfert en cours de mois. *Recommandé : même prix, aucune nouvelle facture, le mois en cours n'est pas recalculé.*
- A4. Rang de fratrie (départ ou bourse d'un aîné, parent qui apprend). *Recommandé : le prix d'un enfant ne change jamais sans que la famille soit prévenue un mois avant ; le parent qui apprend ne compte pas dans le rang des enfants.*
- A5. Premier paiement avant le premier cours. *Recommandé : oui.*
- A6. Crédit d'un élève parti. *Recommandé : remboursé selon la règle en vigueur, jamais transféré à un frère ou une sœur (décision du 23/11).*
- A7. Retour après un départ. *Recommandé : prorata comme une première entrée.*
- A8. Classe sans enseignant. *Recommandé : aucune facture tant que la classe n'a pas eu sa première séance.* **Caduque le 01/01/2027** (directeur : le paiement est demandé dès la création de la classe ; `docs/current/PAIEMENT/PAYER-AVANT-LE-COURS-2026-12-31.md`).
- A9. Paie de l'enseignant après un remboursement. *Recommandé : jamais reprise : l'enseignant a fait cours. (Question posée d'abord selon `REGLES-NOUVELLES.md`.)*
- A10. Libération de la place. *Recommandé : impayé, place libérée le 16 du mois ; pause, place gardée.*

**Vie de l'élève**
- V1. Radiation. *Recommandé : direction seule, motif écrit, famille prévenue, effet immédiat, mois en cours dû, réinscription seulement sur décision de la direction.*
- V2. Suspension décidée par la direction. *Recommandé : durée fixée, 30 jours au plus, place gardée, facturée normalement.*
- V3. Évaluation d'entrée. *Recommandée avant le placement ; elle ne bloque pas l'acceptation.*
- V4. Date de naissance. *Recommandé : l'année de naissance seulement (le choix de ne pas garder la date est écrit dans `0043`).*
- V5. 18 ans. *Recommandé : l'élève reste dans sa famille ; prix adulte, messagerie directe et fin de la règle des frères et sœurs le mois suivant, toujours par un geste de la direction, jamais automatiquement.*
- V6. Qui change le type mineur ou adulte. *Recommandé : la direction seule, avec preuve, journalisé ; jamais une saisie de la famille.*
- V7. Séances reportées dues à un élève parti ou transféré. *Recommandé : perdues pour un parti ; elles suivent l'élève transféré.*
- V8. Minimum d'une classe. *Recommandé : 3 élèves ; en dessous, une alerte, jamais de fermeture automatique.*

**Console**
- C1. Échanges entre l'enseignant et la famille. *Recommandé : la direction voit la date et le nombre des échanges, et lit seulement sur signalement.*
- C2. Exception à la notification. *Recommandé : un signalement pour la sécurité de l'enfant n'est jamais notifié à la famille.*
- C3. Notes internes. *Recommandé : visibles de la direction seulement, jamais d'information médicale, effacées avec le compte.*
- C4. Barre latérale du §9. *Recommandé : oui.*
- C5. Droits de l'équipe. *Recommandé : l'équipe voit les dossiers et décide les inscriptions et les placements ; l'argent, la radiation, le remboursement et le changement de titulaire restent au directeur.*
- C6. Deux décisions en même temps. *Recommandé : la première gagne ; la seconde voit « déjà décidé par X à telle heure ».*

## 12. Ce que la relecture de Fable a corrigé (28/11/2026)

- La facture n'a pas les états « à payer, payé, en retard, exonéré » : ses statuts sont « à financer, financée,
  annulée » ; l'état est calculé par élève, sans mois, et reste « payé » à vie pour un parti.
- La famille ne peut pas demander de pause aujourd'hui (réglage fermé) ; seule la direction accorde.
- Le prorata ne vaut que pour la première facture d'un élève.
- Le mois d'entrée est facturé depuis le 27/11 ; il reste 3 à 4 jours sans paiement avant la suspension.
- Le parent qui apprend compte dans le rang de prix de ses enfants ; une bourse d'un aîné change aussi le rang.
- Le crédit est par élève ; il n'existe pas de solde de famille.
- Angles morts ajoutés : facture d'un élève parti qui devient dette, pause suivie d'une suspension, paiement
  d'avance, classe sans enseignant facturée, séances reportées d'un parti, un seul champ pour la protection de
  l'enfant, le prix et la fratrie, exception de notification, concurrence, effacement légal.
- L'ordre des chantiers est refait (§10) ; les décisions sont complétées (§11).
