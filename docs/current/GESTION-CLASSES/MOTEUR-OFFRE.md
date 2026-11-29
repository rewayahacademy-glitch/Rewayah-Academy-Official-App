# GESTION DES CLASSES : la vitrine, le moteur d'offre et de suggestion (29/11/2026)

Demande du directeur, 29/11/2026, 19 h UTC, relayée par le pilote : « J'avais proposé des classes vitrines, des
échantillons. Elles servent seulement à trier les gens et à leur permettre de choisir un créneau avant tout. Mais je ne
suis pas sûr. Je te laisse faire une étude optimale. » ; « tu es là pour arbitrer avec ta puissance de calcul, pas pour
me faire plaisir » ; « chaque action d'une famille ou d'un élève doit être récupérable, utilisable par le système et
par l'admin » ; sur la carte, « X enseignants dispo pour ce créneau », candidats qui n'attendent plus que l'entretien
compris (« c'est comme s'ils étaient déjà acceptés, ils sont juste nombreux »), et « le nombre de langues possibles
pour ce créneau » (« purement marketing ») ; le choix entre les deux langues de la famille ; toutes les combinaisons de
classes possibles à partir des ressources (« on évite de mélanger un tout petit de 6 ans à un autre de 12 ans » ; « ça
ne s'arrête pas là. C'est à toi de tout voir »).

**Statut : proposition de l'agent d'étude, non relue par Fable, non validée.** Complète `ETUDE-DOMAINE.md` (même
dossier) et s'appuie sur `GESTION-ELEVES/MOTEURS.md` et `GESTION-ELEVES/VITRINE.md`, qu'elle ne réécrit pas. Production
lue le 29/11 par des comptages anonymes seulement ; aucun nom, aucune valeur personnelle.

## 0. Ce qui est faux, inconnu ou non prouvé (à lire d'abord)

1. **Aucun entretien d'enseignant n'a jamais eu lieu** : `entretien_creneaux` = 0. 369 candidats « n'attendent plus que
   l'entretien » (étape `verifications`, état `entretien_a_planifier`). Leur taux de réussite à l'entretien est
   **inconnu** : le compter à 100 % est une hypothèse, pas un fait (§C).
2. **4 enseignants recrutés (candidature confirmée), tous des hommes. Aucune enseignante recrutée.** Toute carte d'une
   classe de filles ou de femmes repose aujourd'hui sur des candidates (63 attendent l'entretien).
3. **Les 369 candidats prêts n'ont ni langue ni disponibilités dans leur fiche d'enseignant** (`teacher_profiles.languages`
   vide, `weekly_availability` vide) : leurs réponses sont dans `candidature_reponses.reponses`
   (`languesExplication`, `disponibilitesDeclarees`, `publics`, `classesSouhaitees`, `debutPossible`, `fuseauIana`),
   présentes pour 373 sur 373. Le moteur `enseignants_conseilles` ne lit pas ces réponses ; comme aucune classe n'a de
   langue, la porte ne bloque pas non plus sur la langue.
4. **L'arabe est « actif » dans `langues_cours`** (codes actifs : `ar`, `english`, `francais`, `man`, `poular`, `pt`)
   alors que la décision du 22/10 dit que l'arabe n'est pas une langue de cours (`REGLES-NOUVELLES.md` L1). 346
   candidats prêts sur 369 (et 3 recrutés sur 4) l'indiquent ; 110 candidats prêts n'expliquent qu'en arabe.
5. **La deuxième langue de la famille existe mais se perd** : la demande la porte (`candidature_apprenants.langue_demandee`,
   `langue_secours`), la fiche d'élève n'a que `langue_cours`, et aucun moteur ne lit la langue de secours (recherche
   dans les migrations `2026121*` : seule la fiche de la direction l'affiche).
6. **La demande est presque vide** : 10 apprenants dans des demandes en cours (7 sans aucun moment donné) ; 11 élèves
   acceptés sans classe et sans aucun vœu d'horaire (0 demande d'horaire, 0 disponibilité d'élève) ; 0 choix dans la
   vitrine. Aucun calcul de délai d'ouverture fondé sur des arrivées passées n'est possible aujourd'hui.
7. **Performance non tenue** : relevés transmis par le pilote, 410 ms et 290 ms à 500 classes ; la ligne VT-S1 de
   `GESTION-ELEVES/LIGNE/taches.json` attribue 290 ms à la vitrine (500 classes, 200 créneaux) ; objectif : 150 ms.
8. Non vérifié : l'heure des disponibilités des candidats est lue comme une heure de début dans leur fuseau déclaré
   (261 sur 373 à `Asia/Riyadh`, l'heure de La Mecque) ; le libellé du formulaire (« À quelle heure pouvez-vous
   commencer, le {jour} ? ») ne dit pas le fuseau. À confirmer avant de compter.

## V. La vitrine, arbitrée

### V.1 Ce qui est en production

VT-S1 (#748) et VT-D (#749) sont installés : un cœur privé partagé (`private.moteur_classer`) sert la direction
(`classes_conseillees`) et la famille (`vitrine_pour_eleve`, réponse en liste blanche de clés) ; une carte est **un
créneau**, qui représente soit la meilleure classe ouverte avec une place (« Une place vous attend »), soit un créneau
publié (« Ouvre bientôt » si le regroupement atteint le minimum, sinon « En formation ») ; la famille choisit
(`choisir_carte_vitrine`), la direction place d'un clic (`placer_choix_classe`). C'est déjà un modèle mixte. Ce qui
manque : l'écran de la famille (VT-F, bloqué par le garde-fou, levée ordonnée par le directeur le 29/11), des créneaux
publiés (0), et tout lien avec l'offre réelle d'enseignants.

### V.2 Trois modèles comparés

| | (a) Échantillons seuls | (b) Vraies classes ouvertes | (c) Le créneau qui devient classe (mixte) |
| :--- | :--- | :--- | :--- |
| Ce que la carte est | un créneau type, sans classe derrière | une classe créée, avec son enseignant, qu'on remplit | un créneau ; derrière, une classe qui a une place, ou rien encore ; il devient une classe au seuil, par un clic de la direction |
| Ce que la famille croit | « J'ai choisi mon heure ; on me rappellera » | « Il y a une place pour mon enfant, maintenant » | « À cette heure, dans ma langue ; tout de suite s'il y a une place, sinon dès que la classe est formée » |
| Ce que le système peut tenir | rien de daté : pas d'enseignant engagé, pas de seuil | une place réelle, un enseignant nommé | une place quand elle existe ; sinon un état vrai (en formation, ouvre bientôt, en recrutement) et un délai borné |
| Risque de promesse non tenue | fort : l'échantillon ne s'ouvre jamais si les vœux se dispersent | faible pour la place, mais classes vides qui attendent (la production a 4 classes pour 5 élèves) et enseignants bloqués sur des créneaux sans élèves | moyen, maîtrisé par deux règles : peu de créneaux en formation à la fois (concentration) et un délai borné avec des créneaux voisins proposés |
| Attente sans fin | oui | non, mais peu de cartes, donc des familles sans carte | non : 14 jours au plus (F15 du 12/11), puis proposition de créneaux voisins et alerte à la direction |
| Données récupérées | vœux précis (bon), sans engagement | choix d'une vraie classe (fort), mais sur peu d'options | vœux précis et engagés, rang de la carte, refus, langue de secours, tout au journal |
| Coût pour l'académie | faible | élevé : créer et staffer avant la demande | faible : on ne crée qu'au seuil, avec un enseignant trouvé par le moteur |

### V.3 Recommandation : (c), avec sept règles

Le modèle (a) est la bonne intuition du directeur pour **trier et faire choisir un créneau avant tout** ; seul, il
disperse les vœux et promet ce qu'il ne tient pas. Le modèle (b) tient sa promesse mais coûte des classes vides. Le (c)
garde l'intuition (a) et la promesse (b), et c'est presque ce qui est en production.

1. **La carte est un créneau, jamais une classe** (VT-2 inchangé).
2. **Les créneaux proposés naissent de l'offre réelle** (§M.7) : le moteur d'offre propose à la direction les
   créneaux où des enseignants peuvent enseigner et où la demande se concentre ; la direction les publie d'un geste,
   en lot. Plus de saisie à la main d'un créneau au hasard.
3. **Concentration** : au plus `offre.creneaux_en_formation_max` (3 par défaut) créneaux « en formation » publiés à la
   fois pour un même segment (langue, côté, tranche). C'est la règle qui empêche la dispersion du modèle (a) : dix
   échantillons pour dix familles ne forment aucune classe ; trois en forment.
4. **Choisir avant tout, même avant l'acceptation** : à l'inscription, la famille choisit ses créneaux sur les mêmes
   cartes (un premier choix et deux de rechange, F6 du 12/11), au lieu des « moments » vagues d'aujourd'hui (7 apprenants
   sur 10 n'en donnent aucun). Ces vœux sont rangés sur la demande (`candidature_apprenants`), **pas** dans
   `demandes_horaires_famille` : la personne n'est pas encore élève (VT-3 tenu sur le fond). À l'acceptation, le premier
   vœu devient la demande d'horaire et la direction peut « Accepter et placer » d'un geste (`accepter_et_placer`
   existe). VT-3 est amendé sur la forme (proposition, §7 D11 de l'étude).
5. **Le seuil ouvre la classe par un clic, jamais en silence** : « Créer la classe » sur la proposition prête, avec
   l'enseignant conseillé (VT-D et `V2-VITRINE-SUITE`). Le placement direct par la famille reste éteint (VT-1).
6. **Délai borné** : à 7 jours sans ouverture, la famille reçoit les créneaux voisins qui s'ouvrent plus vite (même
   langue, puis sa langue de secours, §M.6) ; à 14 jours, la direction est alertée et la famille peut garder son vœu
   en connaissance de cause. Aucun basculement automatique.
7. **Une seule liste, deux portes** : la direction et la famille lisent le même cœur (P7 de `MOTEURS.md`) ; la famille
   ne voit que ce qui lui convient, sans motif ni compteur sur les autres (VT-6).

### V.4 Chemin depuis la production

1. Lever la zone `lib/features/parcours_offres` (le directeur modifie la ligne de `zones_apres.sh`, 29/11), puis VT-F
   sans changement de contrat : la famille voit déjà les cartes de VT-S1.
2. OF-S1 : l'offre (enseignants recrutés et candidats prêts) et les cellules, en lecture (§M.4).
3. OF-S2 : signatures d'horaire des classes précalculées (performance des moteurs et de la vitrine, §M.10).
4. OF-S3 : vœux avant l'acceptation, langue de secours portée jusqu'à l'élève, journal des actions de la famille (§M.9).
5. OF-S4 : états « en recrutement », choix entre les deux langues, délai borné, hystérésis (§M.5, §M.6).
6. OF-E1 (direction) : « Créneaux à publier » proposés par le moteur, publication en lot, mesures F16 ; OF-E2
   (famille) : comptes de la carte (§C) et proposition de la langue de secours, dans l'écran de VT-F.

## M. Le moteur d'offre et de suggestion

### M.1 Principes

Les huit principes de `MOTEURS.md` §1 restent : tout est rangé et rien de valide n'est écarté ; une contrainte dure se
montre avec sa raison (à la direction) ; score explicable ; une donnée absente est neutre et dite ; déterminisme ; le
moteur conseille, la porte décide ; un seul endroit par règle ; une suggestion fausse se corrige par un réglage serveur.
S'y ajoutent :

- **P9. Le précalcul peut être en retard, la porte jamais.** Les comptes de l'offre (enseignants, langues) sont
  précalculés et peuvent dater de quelques minutes ; tout geste (placer, créer, affecter) revérifie en direct.
- **P10. Une passe, sans boucle.** Chaque calcul est une requête bornée (pas d'itération jusqu'à convergence, pas de
  suggestion qui en déclenche une autre).
- **P11. Hystérésis.** Un état de carte ou une proposition de langue ne change que s'il franchit un seuil avec une
  marge ; une proposition refusée n'est remontrée que si la situation s'améliore nettement (§M.8).
- **P12. Une action de la famille laisse une trace exploitable** par le moteur, la direction et l'agent IA (§M.9).

### M.2 L'offre : qui on compte, et pourquoi

| Population | Définition serveur proposée | Nombre au 29/11 | Données lues | Compté dans l'offre |
| :--- | :--- | :- | :--- | :--- |
| Enseignants recrutés | candidature d'enseignant confirmée, ou enseignant sans candidature (importé) ; compte actif, accès valide, pièce approuvée (`private.lp_phase` : « disponible » ou « en poste ») | 4 confirmés (+ 1 sans candidature qui tient une classe) | `teacher_profiles.languages`, `weekly_availability` (heure, fuseau), `profiles.gender`, `publics` de sa candidature, classes actives et leurs créneaux, `enseignant.classes_max` (6) | oui, avec sa capacité restante (maximum moins classes tenues) et sans les heures déjà prises |
| Candidats prêts | étape `verifications`, état `entretien_a_planifier`, pièce approuvée, ni en pause, ni restreint, ni indisponible ; `debutPossible` ≠ `inconnu` | 369 (63 femmes, 306 hommes) ; 6 ont un début `inconnu` sur les 373 réponses lues | `candidature_reponses.reponses` : `languesExplication`, `disponibilitesDeclarees` (jour, début, fin ; 3 126 plages, 8,4 par personne), `publics` (6_9 : 148, 10_13 : 243, 14_17 : 276, adultes : 248), `classesSouhaitees`, `fuseauIana` | oui, **séparément** des recrutés (statut « prêt »), plafonnés à leurs `classesSouhaitees` |
| Candidats en préqualification | étape `prequalification` | 309 (285 à compléter) | | non : rien n'est vérifié |
| Refusés, retirés, en pause | | 24 clos | | non |

Pourquoi séparer « recruté » et « prêt » : seul le recruté peut recevoir une classe (AR2 de l'étude) ; le prêt dit ce
que l'académie **pourra** ouvrir quand elle fera passer les entretiens. Les deux servent à la vitrine (§C) et aux
créneaux proposés (§M.7), jamais au même titre.

Langues comptées : celles de `langues_cours` actives, une fois tranchée la question de l'arabe (§7 D6 de l'étude). Sur
les 369 prêts, ceux qui expliquent dans une langue de cours autre que l'arabe : 225 (32 femmes, 193 hommes) ; en
français 49, en anglais 191, en peul ou mandingue 4 (une personne peut en avoir plusieurs).

Ce qui aide déjà : 362 des 373 candidats lus déclarent au moins une heure de début possible sur trois jours ou plus
(2 255 couples « personne, heure » sur trois jours ou plus) : l'offre horaire est large ; le goulot est l'entretien.

### M.3 La demande : ce qu'on lit

| Source | Contenu | Nombre au 29/11 | Manque |
| :--- | :--- | :- | :--- |
| Vœux à l'inscription (demande pas encore acceptée) | `candidature_apprenants` : âge, genre, niveau déclaré, `moments` (matin, après-midi, soir), `langue_demandee` puis `langue_secours`, fuseau de la demande | 10 apprenants ; langues : peul 5, français 4, arabe 1 ; ordre « français puis peul » 3, « peul puis français » 1, « peul seul » 2 ; moments donnés : 3 | un créneau précis (§V.3, règle 4) |
| Demandes d'horaire (élèves acceptés) | `demandes_horaires_famille` (source offre, personnalisée, classe) | 0 | — |
| Élèves acceptés sans classe | fiche d'élève : `langue_cours`, `cohorte`, `niveau_declare` | 11 (9 enfants, 2 adultes) ; aucun vœu d'horaire | vœu d'horaire, langue de secours, année de naissance (0 sur 16) |
| Choix dans la vitrine | demande `source = 'classe'` | 0 | — |
| Signaux « l'horaire ne convient pas » | `matching_requests` | 5 en attente | rattachement au dossier |

Les élèves en classe ne sont pas de la demande, sauf s'ils demandent à changer.

### M.4 Les cellules possibles

Une **cellule** est une classe qui pourrait exister : `motif de jours × heure × langue × côté × tranche × bande de
niveau`.

- **Motif de jours** : une classe se tient 3 fois par semaine aux mêmes jours et à la même heure (D2 du 29/10, et le
  formulaire des candidats). Plutôt que les 35 triplets de jours, une liste courte réglée par la direction :
  `offre.motifs_jours`, proposée `[[1,3,5],[2,4,6],[5,6,7]]` (lundi-mercredi-vendredi, mardi-jeudi-samedi, vendredi au
  dimanche). Raison : peu de motifs concentrent la demande (règle 3 du §V.3).
- **Heure** : heure de début, comparée en minutes de semaine UTC sur les quatre semaines de référence de `MOTEURS.md`
  §1.1 (`private.moteur_minutes`), pour que Paris 18 h et Londres 17 h tombent dans la même cellule toute l'année.
- **Langue** : une langue de cours active.
- **Côté** : garçons, filles, hommes, femmes ; « mixte adultes » seulement si `offre.mixte_adultes` est vrai ; « mixte
  enfants » seulement si `classes.mixite_enfants` est vrai (éteint).
- **Tranche** : celles de `cohortes_age` (§T).
- **Bande de niveau** : débutant (niveaux déclarés 1 et 2 ; capacité 4, F10) ou lecteur (3 à 5).

Bornes : 3 motifs × 24 heures × 6 langues × 4 côtés × 4 tranches × 2 bandes = 13 824 cellules au plus ; seules celles
qui ont au moins une personne de l'offre sont gardées.

**Offre d'une cellule** = nombre de personnes distinctes (recrutées, puis prêtes, comptées à part) telles que : genre
compatible avec le côté (règle P14 de `MOTEURS.md` : un homme pour garçons et hommes, une femme pour filles et femmes,
les deux pour un côté mixte) ; tranche dans ses `publics` ; langue dans ses langues ; heure de début possible les trois
jours du motif, au moins pour les semaines d'hiver et d'été ; capacité restante (recruté : maximum moins classes, sans
chevauchement ; prêt : `classesSouhaitees` ≥ 1).

**Demande d'une cellule** = vœux qui y tombent (premier choix et rechanges séparés), élèves sans classe dont le vœu y
tombe, choix de la vitrine. **Classes d'une cellule** = classes ouvertes de même signature, avec leurs places.

**Calcul rapide** :
1. `private.offre_personnes` (vue matérialisée) : une ligne par personne de l'offre (statut, genre, langues, tranches,
   capacité restante).
2. `private.offre_heures` (vue matérialisée) : une ligne par personne, semaine de référence et heure UTC, avec le
   masque des jours où elle peut commencer (environ 11 300 heures déclarées aujourd'hui, × 4 semaines).
3. `private.offre_cellules` (vue matérialisée) : comptes par cellule, obtenus par `bit_count(masque & masque_du_motif) = 3`
   et un `GROUP BY` ; index unique sur la clé de cellule.
4. Demande et classes : lues en direct (quelques dizaines de lignes), par la même clé.

**Rafraîchissement** : `REFRESH MATERIALIZED VIEW CONCURRENTLY` par `pg_cron` toutes les 10 minutes, et dès qu'un
drapeau « à recalculer » est posé par un déclencheur (candidature qui change d'étape, réponses soumises,
disponibilités, classe créée, fermée ou réaffectée). Aucun `DELETE` dans les migrations : la vue se recalcule entière.
Budget à prouver : moins de 2 s pour 2 000 personnes, moins de 20 ms pour lire les comptes d'une carte.

### M.5 L'état d'une cellule pour une famille

| État | Condition (serveur) | Ce que dit la carte |
| :--- | :--- | :--- |
| Place | une classe ouverte de la cellule, avec enseignant, a une place et convient (aucune contrainte dure) | « Une place vous attend » |
| Ouvre bientôt | demande ≥ minimum − 1 et au moins un enseignant recruté libre dans la cellule | « Ouvre bientôt » |
| En formation | au moins un enseignant recruté libre, demande plus faible | « En formation » |
| En recrutement | aucun recruté, au moins `offre.prets_min` (3) candidats prêts | « Ouvre après le recrutement d'un enseignant » |
| Absente | ni recruté ni assez de prêts | pas de carte : aucune promesse |

Le minimum est `groupe.minimum_lancement` (4 en production ; §7 D1 de l'étude). Hystérésis : « Ouvre bientôt » n'est
quitté que si la demande retombe sous minimum − 2 ou si plus aucun recruté n'est libre.

### M.6 Le choix entre les deux langues

Données : `langue_demandee` (L1) et `langue_secours` (L2) de la demande, portées sur la fiche d'élève à l'acceptation
(OF-S3). Règle déterministe, sans probabilité inventée (la demande passée ne permet aucune estimation fiable, §0.6) :

1. Le rang des états : Place > Ouvre bientôt > En formation > En recrutement > Absente.
2. Pour un même créneau (même motif, même heure), si l'état en L2 est meilleur d'au moins un rang que l'état en L1, la
   carte L1 porte une seconde ligne : « Plus rapide en peul : ouvre bientôt » (la langue et l'état réels).
3. Si L1 n'a aucune carte à un créneau où L2 en a une, la carte L2 est montrée **marquée** « dans votre seconde langue ».
4. Jamais si L1 est déjà « Place » ou « Ouvre bientôt ».
5. La famille choisit ; rien ne bascule. Un choix en L2 est écrit comme tel (la langue de la demande devient L2, au
   journal, réversible tant que l'élève n'est pas placé).
6. Une proposition refusée n'est remontrée pour ce vœu que si l'écart passe à deux rangs ou après 14 jours.
7. Quand la demande passée suffira (après une trentaine de choix réels), un délai d'ouverture estimé par langue pourra
   remplacer les rangs, derrière un réglage éteint, avec sa mesure ; pas avant.

Côté direction, la même règle s'affiche dans le dossier de l'élève (« La seconde langue ouvrirait plus vite ») ; c'est
une raison du moteur, pas un geste.

### M.7 Les suggestions à la direction : l'algorithme d'offre

Le moteur ne crée rien. Il range, pour la direction, trois listes :

1. **Créneaux à publier** : les cellules « En formation » ou « En recrutement » qui n'ont pas encore de carte, rangées
   par (a) demande déjà présente (vœux, premier choix puis rechanges), (b) offre recrutée, (c) offre prête, (d) heure
   confortable pour les familles des régions visées (soirs et fins de semaine en Europe et en Amérique du Nord, décision
   du 09/10), dans la limite de la règle de concentration. Geste : « Publier ces créneaux » (en lot, idempotent).
2. **Classes à créer** : les propositions prêtes de `regroupements_conseilles`, avec l'enseignant conseillé par
   `enseignants_conseilles` (mode création ou projet). Geste : « Créer la classe ».
3. **Entretiens à faire en premier** : les candidats prêts qui débloqueraient le plus de demande (cellules en
   recrutement où des familles attendent ; femmes d'abord pour les classes de filles et de femmes). C'est le lien
   entre la vitrine et le recrutement : l'entretien devient le geste qui ouvre des classes. Geste : planifier
   l'entretien (existant, `entretien_creneaux`).

Ce qui n'est pas fait, et pourquoi : l'optimisation globale (déplacer des élèves déjà placés pour un meilleur total)
est exclue, comme dans `MOTEURS.md` §10.1.

### M.8 Garde-fous

- Le moteur ne fait que proposer : tout geste est humain, ou passe par un geste du catalogue, idempotent (clé), avec
  motif et journal (G4).
- Déterministe et borné : mêmes données, mêmes réglages, même réponse ; une requête par lecture ; aucune boucle.
- Pas d'oscillation : hystérésis des états (§M.5), mémoire des propositions refusées (§M.6), version du moteur et
  empreinte des réglages écrites avec chaque choix.
- Pas de fausse action : une carte qui mènerait à un refus prévisible n'est pas montrée ; les prérequis (photo, dette,
  compte) sont dits une fois en tête ; le test de parité vitrine-porte de VT-S1 est étendu à la photo (constat 2 de
  l'étude).
- Une explication lisible accompagne chaque suggestion : des codes de raison et leurs valeurs (direction), deux raisons
  au plus en mots, sans chiffre sur les autres familles (famille).

### M.9 Ce que chaque action d'une famille laisse, et qui le lit

Un journal d'actions de la vitrine (`vitrine_evenements`, ajout seulement, sans texte libre ; effacé avec le compte),
plus les tables qui existent déjà.

| Action de la famille ou de l'élève | Trace | Lu par |
| :--- | :--- | :--- |
| Voir la liste des cartes | `cartes_vues` : signatures montrées, rangs, états, version du moteur | moteur (choix par rang), direction (mesures F16) |
| Ouvrir le détail d'une carte | `carte_ouverte` | direction (intérêt par créneau) |
| Choisir des créneaux à l'inscription | vœux sur `candidature_apprenants` (premier choix, deux rechanges) | moteur (demande des cellules), direction (« Accepter et placer ») |
| Choisir une carte après l'acceptation | demande d'horaire (existe) + `carte_choisie` (rang, état, VT-12) | moteur, direction (file des choix, VT-D) |
| Voir, accepter, refuser la seconde langue | `langue_proposee`, `langue_acceptee`, `langue_refusee` | moteur (mémoire, §M.6), direction |
| « Aucun ne me convient » | `aucun_ne_convient` + créneau personnalisé (existe) | moteur (créneaux à publier), direction |
| Retirer sa demande | état de la demande (existe) + trace | moteur, direction |
| Dire que l'horaire ne convient plus (élève placé) | signal sur le dossier (aujourd'hui `matching_requests`) | direction (geste « changer de classe ») |
| Laisser passer un délai sans répondre | trace datée | direction (relance) |

L'agent IA lit les agrégats et les dossiers dans les capacités de la personne qui a émis sa clé, noms masqués si le
réglage le demande ; il n'écrit que par les gestes du catalogue.

### M.10 Objectifs de performance et preuves

| Lecture | Objectif | Aujourd'hui | Moyen |
| :--- | :--- | :--- | :--- |
| `vitrine_pour_eleve` | 150 ms à 500 classes, 200 créneaux, 2 000 personnes d'offre | 290 ms (500 classes, 200 créneaux) | signatures d'horaire des classes précalculées (OF-S2) au lieu de convertir les fuseaux à chaque appel ; comptes d'offre lus dans `offre_cellules` |
| `classes_conseillees` | 150 ms à 500 classes et 5 000 élèves (`MOTEURS.md` §3.7) | relevé du pilote : 410 ms à 500 classes (attribution non vérifiée) | idem |
| `regroupements_conseilles` | 300 ms à 5 000 vœux | non mesuré | clés précalculées |
| Rafraîchissement de l'offre | 2 s à 2 000 personnes | n'existe pas | vues matérialisées, masques de jours |
| Comptes d'une carte | 20 ms | n'existe pas | index unique sur la clé de cellule |

Preuves : scénarios SQL sur données synthétiques (aucun nom réel), rejoués sur la pile locale `tool/e2e/` et listés
dans `ci.yml`, avec la sortie d'`EXPLAIN (ANALYZE, BUFFERS)` collée dans la PR ; un scénario de déterminisme (deux
appels, même réponse octet pour octet hors horodatage) ; un scénario d'hystérésis (la demande qui oscille autour du
minimum ne fait pas clignoter l'état) ; un scénario de concentration (au plus 3 créneaux en formation par segment).

### M.11 Fonctions proposées

- `public.offre_cellules_admin(p_filtres jsonb, p_curseur text, p_taille int)` : les cellules et leurs comptes
  (recrutés, prêts, demande, classes, places), capacité `classes.voir`.
- `public.creneaux_a_publier(p_filtres jsonb, p_curseur text, p_taille int)` et le geste
  `public.publier_creneaux(p_cellules text[], p_motif text, p_cle uuid)` (capacité `classes.gerer`).
- `public.entretiens_prioritaires(p_curseur text, p_taille int)` (capacité de l'équipe de recrutement).
- La famille n'a pas de fonction nouvelle : `vitrine_pour_eleve` gagne les champs de la carte (§C) en liste blanche, et
  une variante pour l'inscription (vœux d'un apprenant d'une demande en cours, mêmes cartes, garde du titulaire de la
  demande).

## C. La carte de la vitrine

### C.1 Ce qui est sur la carte, ce qui est dans le détail

Principe : la carte se lit d'un coup d'œil et ne porte que ce qui sert à choisir ; tout le reste vient au toucher.

| Sur la carte | Dans le détail (au toucher) |
| :--- | :--- |
| Jours et heure **chez la famille** (avec « l'heure change en été » quand c'est vrai) | les trois jours et l'heure à chaque saison ; l'heure de La Mecque |
| La classe : « Filles de 10 à 13 ans », « Femmes », « Garçons de 6 à 9 ans » | la durée, la pause, le niveau visé, la lecture du Coran |
| L'état en mots (§M.5) | ce que veut dire l'état, et la prochaine étape |
| « Nous vous conseillons » si le serveur le dit | les deux raisons du moteur en mots |
| Une ligne d'élan : « 12 enseignantes pour ce créneau » (§C.2) | « dont 2 enseignent déjà à l'académie ; les autres finissent leur recrutement » |
| La langue de la famille | « Ce créneau existe aussi en anglais et en peul » (§C.3) ; la proposition de la seconde langue (§M.6) |
| Un seul bouton : « Choisir ce créneau » | le titre de l'enseignant quand une classe existe (« sayyida », « ustadh », jamais le nom) |

Jamais sur la carte ni dans le détail : un autre enfant, un effectif, un nombre de places, le nombre de classes
parallèles, un rang d'attente, un nom d'enseignant, un prix (VT-4, R11, R16).

### C.2 Point de vérité : « X enseignants disponibles »

Compter les 369 candidats prêts comme des enseignants « disponibles » **n'est pas vrai** pour la famille aujourd'hui :
aucun n'a passé d'entretien, aucun entretien n'est même planifié, leur langue et leurs heures sont déclarées et non
vérifiées, et « disponible » laisse croire qu'un enseignant attend son enfant. Ne compter que les recrutés serait vrai
mais tuerait la carte : 4 hommes, 0 femme.

Proposition, qui vend sans tromper :
- **le mot** : « peuvent enseigner à ce créneau » (vrai : ils l'ont déclaré), jamais « disponibles », jamais
  « vous attendent » ; au féminin pour une classe de filles ou de femmes (« enseignantes ») ;
- **le détail dit la part** : « dont R enseignent déjà à l'académie ; les autres finissent leur recrutement » ; si R
  vaut 0 : « tous finissent leur recrutement » ;
- **le calcul** : recrutés et prêts de la cellule (§M.4), chaque personne une fois, après les filtres de genre, de
  tranche, de langue, des trois jours et de la capacité ;
- **les seuils** : le nombre n'est montré qu'à partir de 3 ; de 1 à 2 : « Des enseignants peuvent enseigner à ce
  créneau » ; au-delà de 20 : « Plus de 20 » (un grand nombre laisserait croire à des places sans limite) ; 0 : pas de
  carte ;
- **la revue** : quand une centaine d'entretiens auront eu lieu, le taux de réussite réel entre dans le calcul (un
  candidat prêt compte pour ce taux), derrière un réglage.

Le directeur accepte d'être contredit : la contradiction porte sur le mot « disponibles » et sur l'absence de part
montrée, pas sur l'idée de compter les candidats prêts, qui est bonne.

### C.3 Point de vérité : « N langues possibles »

Sur la carte, ce chiffre ne sert pas à choisir : la langue est celle que la famille a choisie, et il peut laisser
croire qu'elle choisira la langue dans la classe. Proposition :
- **dans le détail**, pas sur la carte : « Ce créneau existe aussi en anglais et en peul » (les noms, pas un nombre) ;
- **sur la carte seulement quand il aide** : la ligne de la seconde langue (§M.6), qui est vraie et utile ;
- **le calcul** : une langue est « possible » à ce créneau si la cellule a au moins 1 recruté ou 3 prêts dans cette
  langue ; la demande (élèves et familles) ne rend pas une langue possible, elle la rend **plus rapide** (état
  « Ouvre bientôt ») ;
- jamais l'arabe tant que la décision du 22/10 tient (§7 D6 de l'étude).

## R. La carte des rôles

| Rôle | Ce qu'il fait sur une classe | Ce qu'il voit | Quand |
| :--- | :--- | :--- | :--- |
| Direction (super administrateur) | tout : publier des créneaux, créer, attribuer, placer, transférer, fusionner, scinder, mettre en pause, fermer, reprogrammer, désigner un remplaçant | tout, bandes et blocages du moteur compris | en continu ; compteurs de la barre |
| Collaborateur de la direction | ce que ses capacités permettent (`classes.voir`, `placer`, `transferer`, `gerer`, `seances.gerer` proposée) | les dossiers que ses capacités ouvrent | idem ; notifications selon C8 |
| Enseignant titulaire | tient les séances, point de fin de séance, propose une étape, signale, se présente aux familles (« Me présenter ») | sa classe, ses élèves (prénom, photo, étape, présence), les séances ; jamais l'argent d'une famille, jamais une autre classe | avant et après chaque séance ; notifications de classe |
| Enseignant remplaçant | tient une séance, lit le cahier du remplaçant | la classe pour cette séance | à l'alerte, jusqu'à la fin de la séance |
| Candidat prêt | déclare ses langues, ses heures, ses publics | aucune classe, aucune famille ; ne reçoit aucune classe avant d'être recruté (AR2) | compte dans l'offre dès l'étape « vérifications » |
| Famille (titulaire) | choisit des créneaux, accepte ou refuse la seconde langue, demande, paie, signale que l'horaire ne convient plus | sa demande et son état, la classe de ses enfants (titre de l'enseignant, horaire chez elle) ; jamais d'autres familles ni d'effectifs | à chaque étape (R20), notifications |
| Second adulte | écrit, peut payer (F2) | comme le titulaire | idem |
| Élève adulte | comme une famille pour lui-même | sa classe, ses camarades (prénom, photo) | idem |
| Élève de 10 à 17 ans | suit sa classe | sa classe, ses séances, ses camarades (prénom, photo) ; ne choisit pas la classe | séances |
| Élève de 6 à 9 ans | suit sa classe en interface guidée | sa classe ; aucune notification, aucune date | séances |
| Agent IA (Praxis) | lit, prépare, agit seulement par les gestes du catalogue dans les capacités de l'émetteur de sa clé | agrégats et dossiers permis, noms masqués si réglé ; jamais la vitrine d'une famille | à la demande |
| Moteur | lit ce qui sert au classement, écrit seulement ses précalculs | — | à chaque lecture ; précalcul toutes les 10 minutes et à chaque changement |

## T. Les tranches d'âge et les autres contraintes de groupe

**Ce qui existe** : `cohortes_age` porte quatre tranches actives, `enfant_6_9` (interface guidée), `enfant_10_13`,
`ado_14_17`, `adulte_18_plus` (décidées le 29/09, confirmées le 12/10) ; les publics des candidats ont les mêmes
quatre valeurs ; la fiche d'élève garde une tranche figée à l'inscription et **aucune année de naissance** (0 sur 16,
V4 décidée le 28/11 et non codée). Le moteur bloque à partir de **deux** tranches d'écart
(`moteur.classes.ecart_tranches_bloquant` = 2) : il laisse donc un enfant de 6 ans entrer dans une classe dont un
membre a 13 ans (tranches 6-9 et 10-13), exactement ce que le directeur veut éviter.

**Proposition** :
- **Une classe d'enfants = une tranche.** Réglage `moteur.classes.ecart_tranches_bloquant` à 1 (pas de code) ; la
  porte du placement gagne la même règle (parité) ; la direction peut réunir deux tranches **voisines** par exception,
  avec motif et journal (F12 du 12/11), jamais 6-9 avec 14-17. Les cellules de l'offre sont par tranche.
- **Pourquoi ces quatre tranches** : 6-9, lecture débutante et attention courte, interface guidée, aucune notification ;
  10-13 et 14-17, la séparation qui suit l'adolescence ; 18 ans, le prix et la messagerie d'adulte. Les découper plus
  fin éparpillerait la demande (10 apprenants aujourd'hui) ; plus large, on mélange 6 et 12 ans.
- **Âge réel** : demander l'année de naissance à l'inscription (V4) et recalculer la tranche une fois par an, à une date
  fixe, par un geste de la direction proposé par le serveur ; jamais en cours de mois sans geste.
- **Genre** : non mixte par défaut à tout âge ; adultes mixtes par réglage de la classe ; enfants mixtes par le réglage
  `classes.mixite_enfants` (éteint, super administrateur). Proposition de finesse : le réglage par tranche (par
  exemple seulement 6-9), question religieuse et pédagogique laissée au directeur (§7 D12 de l'étude).
- **Genre de l'enseignant** : celui du côté, sans exception par âge ; souple seulement en remplacement (07/11).
- **Niveau** : deux bandes pour l'offre (débutant, lecteur) ; pour une classe qui vit, l'étape du programme (une étape
  d'écart au plus, F4).
- **Fuseau** : la cellule compare des instants UTC sur quatre semaines de référence ; la famille voit son heure ;
  l'académie raisonne à l'heure de La Mecque. Les heures de prière des enseignants (`priere_creneaux_*`, en
  production) pourraient retirer de l'offre les heures qui tombent sur une prière (F5 du 12/11) : à brancher plus tard,
  non vérifié.
- **Capacité** : celle du réglage du public (5 enfants, 6 adultes), 4 pour des débutants (F10, réglage présent mais lu
  par personne ; §7 D8 de l'étude).

## Lots de ce document

| Lot | Contenu | Zone | Dépend de | Modèle | Fable |
| :--- | :--- | :--- | :--- | :--- | :--- |
| VT-F | écran famille de la vitrine (inchangé) | `parcours_offres` | levée de la zone par le directeur | Sonnet | non |
| OF-S1 | offre et cellules (§M.2, §M.4), lecture direction | serveur | AR2, D6 | Sonnet | non |
| OF-S2 | signatures d'horaire des classes précalculées ; performance (§M.10) | serveur | — | Sonnet | non |
| OF-S3 | vœux à l'inscription, langue de secours portée à l'élève, `vitrine_evenements` | serveur | D11 | Sonnet | non |
| OF-S4 | états « en recrutement », seconde langue, délai borné, hystérésis, concentration | serveur | OF-S1, OF-S3 | Sonnet | oui (règles visibles des familles) |
| OF-E1 | direction : créneaux à publier, publication en lot, entretiens prioritaires, mesures F16 | écran | OF-S1, OF-S4 | Sonnet | non |
| OF-E2 | famille : comptes de la carte, seconde langue, vœux à l'inscription | écran | VT-F, OF-S3, OF-S4, D9, D10 | Sonnet | non |

Les décisions D6, D9, D10, D11 et D12 sont au §7 de `ETUDE-DOMAINE.md`.
