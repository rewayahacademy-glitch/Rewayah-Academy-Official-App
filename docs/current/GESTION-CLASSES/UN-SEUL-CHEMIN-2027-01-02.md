# Créer une classe, placer un élève : un seul chemin

Écrit le 02/01/2027, sur `main` `270a8aaf99`. Ordre du directeur, le même jour : « une chose que tu oublies souvent quand tu proposes un nouveau système, de supprimer et d'effacer l'autre. […] on a fait plusieurs types et plusieurs versions de création de classes et d'assignation de classes. Donc, tu supprimes les autres dès maintenant. Si on n'en a pas besoin, n'oublie rien dedans. Plus de doublons. »

**Le système unique visé** : « Élèves qui attendent » → un élève → « Qui va lui enseigner ? » (les enseignants libres, le meilleur en premier) → un bouton : la classe se crée, la famille et l'enseignant sont prévenus → « C'est fait », élève suivant. Personne de libre : d'autres heures à proposer à la famille.

**Règle des lots** : on retire l'écran, les appels, les textes et les droits devenus inutiles. Les tables et les données restent. Une page remplacée redirige son adresse, dans la même PR.

## À savoir avant de construire

- **La fonction serveur du bouton unique manque.** `creer_classe_depuis_demandes` refuse sous `groupe.minimum_lancement` (`sous_minimum`). `creer_cours_individuel_depuis_demande` fait tout en un geste, mais pour un cours individuel seulement (une place, prix à part). Il faut une fonction calquée sur la seconde : classe en groupe, des places libres, prix normal, un élève accepté.
- **Toutes les portes de placement passent par les mêmes règles** (`private.ge_placement_refus`) : retirer un écran n'en perd aucune.
- **Le premier paiement se demande tout seul** quand un élève entre dans une classe (déclencheur sur `groupe_membres`) ; un échec n'empêche jamais l'affectation.
- Un élève à placer peut n'avoir aucune demande : la file le montre aussi.
- « Nouvelle classe » est aujourd'hui le seul moyen d'ouvrir une classe d'un élève avec des places libres. Elle ne part qu'après la preuve du nouveau bouton en production.

**Mise à jour du 02/01/2027, soir (lot B1)** : le nouveau chemin existe sur la branche `claude/placer-un-eleve` : « Élèves à placer », « Placer {prénom} », la carte de l'enseignant, l'attente et l'annonce de la famille. Fonctions : `proposer_eleve`, `placer_chez_enseignant`, `placer_sans_enseignant`, `repondre_proposition_eleve`, `annuler_proposition_eleve`, `annuler_placement_eleve` (`20261226402700` à `402720`, pas encore installées). Une classe ne se crée plus vide. Restent dans B1 : un seul « Retirer », une seule feuille de transfert, les visages de « Changer l'enseignant ». Captures : `docs/current/captures/E2E/PLACER-UN-ELEVE/`.

**Second temps (branche `claude/placer-second-temps`)** : « Ils pourraient être ensemble » sur « Élèves à placer » (`reunions_possibles`, `reunir_eleves`, `annuler_reunion`, `mes_reunions_proposees`, `repondre_reunion`), et le placement sans la direction, éteint (`private.auto_passer`, toutes les deux minutes quand il est allumé). Ordre : une classe qui existe, aux heures exactes de la famille ; sinon le meilleur enseignant, puis le suivant ; sinon la direction, prévenue une fois. Aucun second moteur : `private.moteur_classer` et ses réglages.

Deviennent sans appel, à ajouter à A2 : `creer_classe_creneaux_admin`, `creer_cours_individuel`, `creer_classe_depuis_demandes`, `creer_cours_individuel_depuis_demande`, `accepter_et_placer`, `apercu_vitrine_eleve`, `placer_choix_classe`, `classes_conseillees`, `enseignants_conseilles`, `eleves_proposables_classe` (vérifier chaque nom dans la base d'abord).

## Une case par porte

Cochée : fait. Le lot est entre parenthèses. « Garder » : nécessaire et distinct.

### Créer une classe
- [x] (A1) Créer depuis un regroupement de demandes (C11 bis), sa liste par pages et sa fonction `regroupements-pages` : aucun écran ne les lisait.
- [x] (A1) `ServiceGroupes.creer` (`creer_groupe`) et son repli : l'application crée par `creer_classe_creneaux_admin`.
- [ ] (A2) `publier_groupe_depuis_offre` : aucune porte dans l'application, encore appelée par `creer_classe`.
- [x] (B1, branche `claude/placer-un-eleve`) « Nouvelle classe » (feuille de la page Classes), avec ou sans prix individuel.
- [x] (B1, branche `claude/placer-un-eleve`) « Créer la classe avec ces demandes ». À reprendre : plusieurs élèves à la même heure.
- [x] (B1, branche `claude/placer-un-eleve`) « Créer le cours individuel ». À reprendre : jamais plus cher que le prix montré à la famille.

### Placer, déplacer, retirer
- [x] (B1, branche `claude/placer-un-eleve`) « Placer ici » du dossier et du volet de l'élève. À reprendre : une classe qui a déjà une place, avec ses raisons.
- [x] (B1, branche `claude/placer-un-eleve`) « Accepter et placer » d'une inscription. Accepter reste.
- [x] (B1, branche `claude/placer-un-eleve`) « Placer » un ou plusieurs acceptés.
- [x] (B1, branche `claude/placer-un-eleve`) « Placer dans la classe choisie » par la famille. À reprendre : la classe choisie d'abord, et la demande close.
- [x] (B1, branche `claude/placer-un-eleve`) « Ajouter un élève » depuis une classe.
- [ ] (B1) « Retirer » depuis une classe (`retirer_eleve_groupe`) : un seul retrait, celui du dossier (`retirer_de_classe`).
- [ ] (B1) « Envoyer les horaires ouverts » aux élèves à placer. À reprendre dans la file.
- [ ] (B1) Transférer : garder le geste, réduire ses deux feuilles à une.
- Garder : fusionner deux classes, départ d'un élève et son annulation.

### Donner ou changer un enseignant
- [x] (A1) Confirmer un enseignant depuis un regroupement : aucun écran.
- [ ] (PR 1239) « Réaffecter » du planning : même geste que « Changer l'enseignant ».
- [ ] (B1) « Changer l'enseignant » d'une classe ouverte : garder le geste, lui donner les mêmes visages que le nouvel écran.
- Garder : remplacer pour une séance, remplacements et absences de l'enseignant.

### Demandes et horaires, côté direction
- [x] (A1) Ancien matching (`demander`) et ancienne décision d'une demande (`decider_demande`, `demandes_en_attente`).
- [x] (A1) File « choix de classe » (`choix_classe_vitrine`) : jamais affichée.
- [x] (A1) Pilotage (`pilotage_admin_page`) : la vue « Par horaire » lit `lister_classes`.
- [x] (B1, branche `claude/placer-un-eleve`) « Demandes de créneaux » : les deux vues, le dossier d'un créneau, la page d'une demande, la prise en charge, l'invitation, l'aperçu de la vitrine.
- [x] (B1, branche `claude/placer-un-eleve`) « Proposer un autre créneau » : la feuille part, `contre_proposer` reste.
- [ ] (B2) « Créneaux vitrine », « Nouveau créneau », « Retirer », et le réglage du placement direct.
- Garder : fermer une demande, réglages des classes (mixité, photo), horaires, genre, capacité et fermeture d'une classe, nouvelle date d'une séance, niveau pédagogique.

### Famille, élève, enseignant
- [x] (A1) « Classes disponibles » de l'enseignant : démonstration seulement.
- [ ] (après B2) Trois écrans suivent la même demande (`SuiviAttentePage`, `SuiviDemandesPage`, `SuiviFamillePage`) : n'en garder qu'un.
- Garder : le choix à l'inscription, « Choisir un créneau » (il écrit la demande), la réponse à un autre créneau, le retrait d'une demande, « Mes disponibilités » (elles disent qui est libre).

## Ordre des lots

1. **A1** (fait, branche `claude/classes-sans-doublons`) : ce qu'aucun écran ne lisait.
2. Fusionner les PR 1235 puis 1239.
3. **A2**, migration de droits seulement, après lecture des anciens circuits en production. Rien ne s'efface.
   - Sans appel : `choisir_offre_horaire`, `offres_compatibles`, `demander_creneau_personnalise`, `etat_creneau_personnalise`, `retirer_creneau_personnalise`, `mes_demandes_horaires`, `offres_admin`, `pool_offre`, `apercu_offre_horaire`, `refuser_demande_horaire`, `affectation_candidat`, `enseignants_pour_classe`, `regroupements_conseilles`, `eleves_conseilles_classe`, `suivi_demandes_horaires_foyer_utc`, `completer_niveau_demande_horaire`, `renoncer_intention_horaire`, `signaler_horaire_insatisfait`, `rech_d1_rechercher_classes`, `decider_placement`, `modifier_creneaux_classe`, `designer_remplacant`.
   - Sans appel depuis A1 : `regroupements_c11bis_admin`, `classes_a_confirmer_admin`, `pilotage_admin_page`, `choix_classe_vitrine`, `demander`, `decider_demande`, `demandes_en_attente`.
   - Droit du client à retirer, fonction gardée (une autre l'appelle) : `creer_classe`, `creer_groupe`, `creer_classe_depuis_regroupement`, `affecter_enseignant_classe_c11bis`, `cloturer_groupe` ; `reaffecter_enseignant_classe` après la PR 1239 ; `ajouter_eleve_groupe` et `retirer_eleve_groupe` après B1.
   - La fonction Edge `regroupements-pages` est encore en ligne : la retirer à la main.
   - Chercher d'abord chaque nom dans les textes SQL construits à l'exécution.
4. **B1**, dans la PR du nouveau système. Adresses à rediriger : `/admin/operations/demandes-creneaux`, la même avec l'identifiant d'une demande (elle ouvre cet élève), `/admin/eleves?vue=a_placer`. Les redirections plus anciennes restent : des notifications enregistrées les portent.
5. **B2**, quand aucune demande ni classe vivante ne vient d'un créneau publié à la main. Adresses : `/admin/classes/creneaux` et `/admin/classes/creneaux/nouvelle`.

Ce que B1 retire aussi : `nouvelleCleEnvoi` change de dossier (`admin_regroupements` disparaît), et l'écran « Nouvelle classe » emporte `retientGenre`, `retientFuseau`, `accepteSansEnseignant` et `fuseauServeurParDefaut`, toujours vrais ou sans usage depuis A1.

## Ce que le nouveau système reprend

Refus dits avant le bouton (photo manquante, genre inconnu, déjà en classe, frères et sœurs dans la même classe, classe pleine, horaire impossible, mixité) ; langue de la demande ; fuseau de la famille et de La Mecque ; durées de 30, 45, 60 et 90 minutes ; prix ; enseignant validé, dans ses plafonds d'heures et de classes ; classe sans enseignant ; interrupteurs du paiement et des alertes ; un seul avis « tout est prêt » à la famille, un avis à l'enseignant ; clé contre le double envoi ; annulation (aujourd'hui deux gestes : retirer l'élève, puis fermer la classe).

`contre_proposer` n'accepte qu'un créneau à la fois, avec le même nombre de jours, pour une demande envoyée : proposer plusieurs heures demande une extension.
