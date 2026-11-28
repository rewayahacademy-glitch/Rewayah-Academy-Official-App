# GESTION DES ÉLÈVES : étude du domaine (28/11/2026)

Demande du directeur, 28/11/2026 : « tu oublies qu'il y a déjà le panneau latéral de l'admin » ; « les élèves
enfants sont dans un conteneur important qui doit jouer un rôle : la famille, c'est là que vient la plupart
des problèmes » ; « quelles actions backend pour la famille, quelles interactions […] toutes les situations et
états […] transférer, évaluer, suspendre, radier, cours reportés et rattrapages […] le paiement qui a été
bricolé plusieurs fois par morceaux […] l'interaction enseignant-élève dans la console, et à quelle mesure » ;
« tu t'es directement mis sur les maquettes alors que tu n'as rien pensé en amont ».

**Statut : proposition du pilote, relue par Fable, non validée par le directeur.** Les maquettes du 28/11
(`maquettes/gestion-eleves.html`) sont suspendues : elles ne montraient ni la famille, ni l'argent, ni la vie
de classe. On redessine après validation de ce modèle.

Sources : relevés en lecture seule du 28/11 (code de `main`, migrations, documents) et vérification en
production (fonctions présentes, volumes anonymes). Chaque fait porte sa source dans les relevés ; ce document
garde les conclusions.

## 0. Volumes réels en production (28/11/2026, comptages anonymes)

11 tuteurs, 13 comptes élèves, 25 profils d'apprenant autonome (adultes, dont des tuteurs qui apprennent),
23 classes créées, **5 élèves dans une classe**, 8 demandes famille ou adulte en cours, 11 factures, 1 foyer à
deux tuteurs, 0 paiement Stripe réel constaté (document du 23/11). Conséquence : c'est le bon moment pour poser
le modèle, il y a très peu de données à reprendre.

## 1. Cinq principes

1. **On gère des familles, on suit des élèves.** La famille est l'unité de contact, de décision et de
   paiement (le titulaire paie et décide). L'élève est l'unité de classe, de présence, de progression. Un adulte
   autonome est sa propre famille d'une personne.
2. **Une seule vérité serveur par question** : la phase d'un élève, l'état de paiement d'un élève pour un mois,
   l'état d'une famille. L'écran ne calcule rien, ne reconstitue rien.
3. **Chaque événement de vie est un geste serveur nommé** : motif, auteur, date d'effet, journal, notification
   de la famille, et ses conséquences sur la classe, l'argent et la pédagogie décidées à l'avance, pas au cas
   par cas.
4. **Rien ne se supprime, tout se date** : entrée, pause, suspension, départ, radiation, réinscription.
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
| **Facture d'un élève pour un mois** | Une par élève et par mois ; états `a_payer`, `paye`, `en_retard`, `exonere` ; relances J-7, J-3, J-1 ; accès coupé au 4e jour | Voir §6 : trois vocabulaires, règles de pause, de départ et de transfert absentes |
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
| 2 | Placer dans une classe | direction | oui | place prise | facture du mois au prorata | oui | aucune classe conseillée |
| 3 | Transférer (même horaire, classe parallèle) | direction | oui | | | | **la règle des frères et sœurs n'est pas vérifiée au transfert ni à la fusion** |
| 4 | Transférer vers un autre horaire ou un autre niveau | direction, ou demande de la famille | **non** | | facture du mois figée, pas de prorata | | geste à créer |
| 5 | Changer d'horaire à la demande de la famille | famille demande, direction décide | partiel | | | oui | même trou que 4 |
| 6 | Évaluation d'entrée (entretien de lecture) | enseignant | **non** pour les élèves (décidé le 12/10 et le 02/11) | fixe l'étape d'entrée | — | | objet serveur à créer |
| 7 | Étape validée | enseignant propose, direction confirme | partiel (table des évaluations vide, point de séance sur une branche non fusionnée) | | | | voir `REPRISE-PROGRAMME-PEDAGOGIQUE.md` |
| 8 | Pause d'un mois | famille demande, direction ou règle accepte | oui | place gardée | **l'élève reste facturé** | oui | contredit « arrêt temporaire effectif le mois suivant » (décision du 07/11, jamais codée) |
| 9 | Suspension pour impayé | automatique au 4e jour | oui | accès coupé, place gardée | relances | oui | aucune date de libération de la place (« place libérée le 16 » non codée) |
| 10 | Suspension décidée par la direction (comportement) | direction | **non** | | | | geste à créer |
| 11 | Radiation | direction | **non** | | | | geste, motifs, préavis, contestation, réinscription : tout à décider |
| 12 | Départ décidé par la famille | famille, direction enregistre | partiel (retrait de la classe) | place libérée | mois entier dû, remboursement seulement dans les 14 jours du premier paiement | | aucun statut « parti » daté avec motif |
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
| 29 | Le premier enfant d'une fratrie part | — | **automatique et silencieux** | | **le prix des autres change** (rang recalculé chaque mois) | **non** | décision |

## 6. Le paiement : verdict et chantier à part

Ce qui est solide : un prix par élève et par mois, une seule fonction de montant (`fac_mensualite`), une seule
porte d'accès (`acces_paye`), un seul calcul de remboursement, Stripe en mode intégré, aucun calcul d'argent
côté écran.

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
6. **Le premier cours est gratuit** tant qu'aucune facture n'est en retard (`premier_avant_cours` éteint).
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
   état global, argent dû) ; une carte par membre (phase, classe, signaux) ; un journal unique ; les gestes de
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

## 10. Les chantiers, dans l'ordre

| Chantier | Contenu | Zone | Modèle | Relecture Fable |
| :--- | :--- | :--- | :--- | :--- |
| D | Décisions du directeur (§11), écrites et datées | directeur | — | — |
| PAIEMENT-UN | §6 | serveur | Sonnet construit | **oui, avant installation** |
| FAMILLE-OBJET | Famille enrichie, état calculé, lecture de la page Famille, journal et notes de famille | serveur | Sonnet | non |
| PHASES | Phase et signaux de l'élève, listes à curseur, compteurs (ex GE-1) | serveur | Sonnet | non |
| GESTES-VIE | Accepter et placer, classes conseillées, transfert vers tout horaire ou niveau (fratrie et argent compris), départ daté, suspension par la direction, radiation, réinscription (ex GE-2) | serveur | Sonnet | **oui, avant fusion** |
| DROITS | Capacités par geste, attribution d'un dossier, « Mes dossiers » (ex GE-2b) | serveur | Sonnet | non |
| BARRE | §9 | écran | Sonnet | non |
| ÉCRANS | Inscriptions, Élèves, Familles, dossier de l'élève, page Famille, après nouvelles maquettes validées | écran | Sonnet, deux agents | non |
| CLASSES | Places libres, sous le minimum, séances reportées dans la page Classes | écran et serveur | Sonnet | non |
| MÉNAGE | Une page par fonction, redirections, suppression sur liste validée | pilote | Haiku pour l'inventaire | non |
| PREUVES | Mesures, captures, cinq états, arabe, clair et sombre | pilote | Haiku pour les captures | — |

Hors de ce chantier, sans ordre du directeur : le moteur de suivi (absences répétées, rattrapage, évaluation
d'entrée) dépend de `REPRISE-PROGRAMME-PEDAGOGIQUE.md`, qui interdit de relancer sans ordre. Les signaux
« absences répétées » et « séance à rattraper » attendront ce moteur.

Répartition des modèles : Haiku pour les inventaires, les redirections, les clés de traduction et les captures ;
Sonnet pour les agents de construction ; le pilote pour l'orchestration, les contrats entre serveur et écrans et
la vérification finale ; Fable seulement pour relire ce modèle, PAIEMENT-UN et GESTES-VIE.

## 11. Décisions qui attendent le directeur

1. La famille est-elle l'unité de la console (contact, décision, paiement) et l'élève l'unité de classe ?
2. Droits du second adulte : payer ? demander une pause ? décider ?
3. La direction voit-elle les échanges entre l'enseignant et la famille ? (jamais ; date et nombre seulement ;
   lecture sur signalement)
4. Pause : l'élève est-il facturé pendant sa pause ?
5. Départ en cours de mois : le mois est-il dû en entier ?
6. Radiation : qui décide, quels motifs, préavis, contestation, réinscription ?
7. Suspension décidée par la direction (comportement) : existe-t-elle, pour combien de temps ?
8. Transfert en cours de mois vers un autre horaire : que devient la facture ?
9. Si le premier enfant d'une fratrie part, le prix des autres change-t-il ?
10. Premier paiement avant le premier cours ?
11. Évaluation d'entrée obligatoire avant de placer un élève ?
12. Un enfant qui atteint 18 ans reste-t-il dans la famille, comme adulte ?
13. Parents séparés : deux foyers pour un enfant ?
14. Accepter une famille avant son premier paiement ?
15. La barre latérale du §9 ?
16. Quels droits pour quels membres de l'équipe, en particulier sur l'argent ?
