# GESTION DES ÉLÈVES : les moteurs de conseil et de regroupement (V0-ARCH-MOTEURS)

Directeur, 28/11/2026 : « un moteur puissant et intelligent, sans IA, qui sait suggérer avec une pertinence de
presque 100 % mais sans pénaliser les autres choix moins pertinents » ; « regrouper les profils qui se ressemblent
pour faire une action commune avec une sélection groupée (envoyer un message, les ajouter dans une seule classe, les
évaluer) ». Décisions M1 et M2 de `DECISIONS-ARBITREES-2026-11-28.md`.

## 0. Ce qui est faux, non prouvé ou ouvert (à lire d'abord)

1. **Rien n'est codé.** Ce document est une spécification. Aucune fonction décrite ici n'existe.
2. **Les poids et les seuils sont des hypothèses de départ**, raisonnées, jamais confrontées à de vraies décisions :
   la production compte 5 élèves en classe (relevé du 28/11). « Presque 100 % » ne sera mesurable en production
   qu'après quelques dizaines de placements réels (§8). Sur le jeu de référence, l'objectif est 100 %, et c'est
   vérifiable dès l'écriture des scénarios.
3. **Trois règles sont posées ici pour la première fois** et attendent une confirmation datée du directeur ; elles
   sont réglables sans migration et peuvent être éteintes : la plage de nuit (« horaire impossible », §3.3 D8),
   l'écart de tranches d'âge bloquant (§3.3 D7), la langue de cours traitée en réserve et non en blocage pour un
   élève (§3.4).
4. **Les portes d'écriture sont aujourd'hui plus larges que les contraintes dures de ce document** (relevé du code,
   §10). Tant qu'elles ne sont pas alignées, une classe marquée « ne convient pas » peut encore être forcée par un
   appel direct. Le lot GESTES-VIE doit fermer cet écart ; les moteurs ne le ferment pas (ils ne font que lire).
5. **Le nom des capacités dépend de `CONTRAT-V1.md`**, qui n'existe pas encore (tâche V0-ARCH-CONTRAT). Les codes du
   §7 sont des propositions.
6. Les vœux d'horaire d'un élève accepté sans demande d'horaire n'existent nulle part en base : pour lui, le
   critère d'horaire est « inconnu » et le conseil repose sur le niveau, l'âge et le remplissage.

## 1. Principes communs aux trois moteurs

| # | Principe | Conséquence technique |
| :- | :--- | :--- |
| P1 | **Tout est rangé, rien de valide n'est écarté.** | Chaque moteur rend tout l'univers en trois bandes : `conseille`, `possible`, `ne_convient_pas`. Aucun seuil ne retire une ligne. Les compteurs des trois bandes sont toujours dans la réponse. |
| P2 | **Une contrainte dure se montre avec sa raison**, elle ne se cache pas. | Toutes les contraintes dures sont évaluées (pas d'arrêt à la première) ; la ligne porte la liste `blocages`. Seul ce qui est interdit à afficher sort de l'univers (§1.5). |
| P3 | **Le score est une moyenne pondérée de notes entre 0 et 1**, chacune explicable par un code et des valeurs. | Arithmétique en `numeric`, arrondie à 4 décimales ; jamais de `float` (résultats identiques sur toute machine). |
| P4 | **Une donnée absente ne pénalise pas : elle est neutre et dite.** | Note neutre `moteur.note_neutre` (0,5) et code `…_INCONNU` ; la part connue du score est rendue (`completude`). |
| P5 | **Déterminisme** : mêmes données, mêmes réglages, même réponse, même ordre. | Départage final par identifiant ; aucun `random()`, aucun ordre implicite ; « aujourd'hui » = `private.jour_academie()` (jour de La Mecque). |
| P6 | **Le moteur conseille, la porte décide.** | Fonctions `STABLE`, sans écriture ni verrou. Chaque contrainte dure du moteur est aussi un refus nommé de la fonction d'écriture ; un test de parité le prouve (§8.4). |
| P7 | **Un seul endroit par règle.** | Un noyau privé (`private.moteur_*`) lu par les trois moteurs ; les fonctions existantes sont réutilisées (§1.6), jamais recopiées. |
| P8 | **Une suggestion fausse se corrige par un poids ou une règle serveur, jamais par du code client.** | L'écran n'ordonne pas, ne filtre pas, ne recalcule pas (§7.4). |

### 1.1 Le temps : la signature d'un créneau

Faits du schéma : un créneau de classe est (`weekday` ISO 1 à 7, `hour_local` 0 à 23, fuseau `groupes.timezone_iana`,
durée `app_private.creneaux_de_classe(g).duree`) ; l'ancre est dans `groupes`, les autres dans `groupe_creneaux`.
Un vœu de famille est (`jours[]`, `heures_locales[]`, `fuseau_iana`) dans `demandes_horaires_famille`. La
granularité est l'heure entière.

Deux créneaux de fuseaux différents coïncident ou non selon la saison (Paris 18 h et New York 12 h coïncident en
hiver et en été, pas pendant les semaines où un seul des deux a changé d'heure). On compare donc sur **quatre
semaines de référence**, celles de `app_private.instant_hebdo_utc` (hiver, entre-deux de printemps, été, entre-deux
d'automne) :

- réglage `moteur.semaines_reference` = `["2026-01-12","2026-03-16","2026-07-13","2026-10-26"]` (quatre lundis) ;
- réglage `moteur.poids_saisons` = `[0.35, 0.05, 0.55, 0.05]` (part de l'année que représente chaque semaine).

`private.moteur_minutes(p_jour int, p_heure int, p_fuseau text) RETURNS integer[]` (STABLE) rend quatre entiers, un
par semaine de référence `L` : `u = ((L + (p_jour - 1)) + make_interval(hours => p_heure)) AT TIME ZONE p_fuseau AT
TIME ZONE 'UTC'` ; `m = (isodow(u) - 1) * 1440 + hour(u) * 60 + minute(u)`, donc `m` dans `[0, 10080)`. Les minutes
existent dans la valeur (fuseaux à la demi-heure) même si la saisie est à l'heure.

Distance entre deux minutes de semaine : `d(a, b) = least(abs(a - b), 10080 - abs(a - b))` (la semaine est un cercle :
dimanche 23 h et lundi 0 h sont à 60 minutes).

Proximité de deux créneaux pour une semaine de référence : `p = greatest(0, 1 - d / T)`, avec `T =
moteur.horaire.tolerance_minutes` (120). Même instant : 1 ; une heure d'écart : 0,5 ; deux heures ou plus : 0.

**Ressemblance de deux ensembles de créneaux A et B** (Dice souple), pour la semaine `r` :

```
S_r(A, B) = ( Σ_{a∈A} max_{b∈B} p_r(a, b) + Σ_{b∈B} max_{a∈A} p_r(b, a) ) / ( |A| + |B| )
S(A, B)   = Σ_{r=1..4} poids_saisons[r] × S_r(A, B)            -- dans [0, 1] ; 1 si et seulement si identiques toute l'année
```

Exemples : trois créneaux identiques, `S = 1` ; « lundi, mercredi » demandé contre « lundi, mercredi, vendredi »
proposé, `S = (2 + 2) / (2 + 3) = 0,8` ; les mêmes jours une heure plus tôt, `S = 0,5` ; aucun créneau à moins de deux
heures, `S = 0`. `S_min = min_r S_r` et `S_max = max_r S_r` sont rendus : s'ils diffèrent, le code
`HORAIRE_DECALE_SELON_SAISON` s'ajoute.

**Signature d'horaire** (texte, pour regrouper) : les minutes des quatre semaines, triées par semaine puis par valeur,
`r1:m,m,m/r2:m,m,m/r3:…/r4:…`. Deux ensembles ont la même signature si et seulement si `S = 1`. Elle remplace, pour
les moteurs, `public.cle_horaire_utc`, qui n'ancre que la semaine en cours (sa clé change deux fois par an, §9 P3).

**Vœu sans créneau précis.** Un apprenant d'une demande pas encore acceptée (`candidature_apprenants`) n'a que
`moments` (`matin`, `apres_midi`, `soir`) et le fuseau de la demande (`candidatures.fuseau_iana`). Plages réglables
`moteur.horaire.moments` = `{"matin":[6,12],"apres_midi":[12,18],"soir":[18,23]}` (heure locale de début, borne haute
exclue). Sa ressemblance avec un ensemble de créneaux B est la part pondérée par saison des créneaux de B dont l'heure
locale de début, dans le fuseau de l'apprenant, tombe dans un de ses moments. Code `HORAIRE_PAR_MOMENTS`.

**Vœu par disponibilités.** Un élève sans demande mais avec des lignes `weekly_availability` : la ressemblance est la
part pondérée par saison des créneaux de B couverts par ses heures déclarées
(`app_private.creneau_couvert_par_disponibilites`). Code `HORAIRE_PAR_DISPONIBILITES`.

Ordre de lecture du vœu d'un sujet : demande d'horaire active (`etat IN ('envoyee','classe_validee',
'enseignant_affecte')`, au plus une par élève, index `demandes_horaires_famille_eleve_active`), sinon disponibilités,
sinon moments, sinon inconnu.

### 1.2 Le score

Pour un candidat `k`, chaque critère `i` a un état : `connu` (note `n_i` dans [0, 1]), `inconnu` (donnée absente d'un
côté : `n_i = ν`, `ν = moteur.note_neutre` = 0,5) ou `sans_objet` (le critère n'a pas de sens pour ce sujet : il sort
du calcul). `A_k` = critères non `sans_objet`, de poids `w_i > 0`.

```
score_k      = round( Σ_{i∈A_k} w_i × n_i  /  Σ_{i∈A_k} w_i , 4 )
completude_k = round( Σ_{i∈A_k, connu} w_i /  Σ_{i∈A_k} w_i , 4 )
apport_i     = round( w_i × n_i / Σ_{i∈A_k} w_i , 4 )          -- rendu pour chaque raison
```

Si `Σ w_i = 0` : `score = ν`, `completude = 0`. Les poids sont des nombres de 0 à 100 ; un poids à 0 éteint un critère
(il reste calculé et rendu dans `raisons`, avec `poids: 0`).

### 1.3 Les bandes et le mot « conseillé »

1. `blocages` non vide : bande `ne_convient_pas`. Le score est quand même calculé et rendu.
2. Sinon, la ligne est **éligible au conseil** si `score ≥ seuil_conseille`, `completude ≥ moteur.completude_min_conseil`
   (0,5) et `reserves` est vide. Soit `S1` le meilleur score des lignes éligibles. Bande `conseille` si la ligne est
   éligible et `score ≥ S1 − moteur.marge_equivalence` (0,03).
3. Sinon : bande `possible`.

Une **réserve** est un critère souple dont la note vaut 0 sur une donnée connue et que la direction doit voir avant de
choisir (langue différente, niveau à trois crans, horaire sans rapport). Elle n'interdit rien : la ligne reste
`possible`, choisissable, à sa place dans le rang ; elle ne peut seulement pas porter le mot « conseillé ».

Plusieurs lignes peuvent être `conseille` (elles sont équivalentes à la marge près) : `meta.conseilles` en donne le
nombre, et l'écran ne présente un « premier choix » que s'il vaut 1. S'il vaut 0, la réponse le dit
(`meta.aucun_conseil` avec sa cause : `DONNEES_INSUFFISANTES`, `AUCUNE_COMPATIBLE`, `SCORES_TROP_BAS`) : le moteur ne
fabrique pas un conseil.

### 1.4 L'ordre, toujours le même

`ORDER BY` bande (`conseille` 1, `possible` 2, `ne_convient_pas` 3), puis dans `ne_convient_pas` le nombre de blocages
croissant, puis `score DESC`, puis les clés de départage propres au moteur, puis l'identifiant croissant. `rang` est le
numéro de ligne dans cet ordre, à partir de 1, sur tout l'univers (pas sur la page).

### 1.5 Ce qui sort de l'univers (jamais affiché)

- les comptes supprimés (`profiles.deleted_at`) ou désactivés (`account_status = 'disabled'`), les fiches
  d'élève ou d'enseignant supprimées ;
- les classes closes (`groupes.ended_at`), les classes de type « évaluation » (V3, quand le type existera) dans le
  moteur (a), et la classe actuelle de l'élève (rendue à part, `sujet.classe_actuelle`) ;
- tout ce que l'appelant n'a pas la capacité de voir ; les noms et prénoms sont nuls quand
  `public.agent_identite_masquee()` est vrai (le matricule reste) ;
- **jamais dans une raison** : un signalement, un motif d'absence, une donnée d'argent, une note interne. Les codes de
  raison ne portent que des valeurs de classement (horaire, niveau, tranche, effectif, langue, charge).

Les moteurs sont réservés à la direction et à ses collaborateurs. Aucune famille, aucun élève, aucun enseignant ne les
appelle : ni rang, ni autres élèves, ni nombre de classes parallèles ne sortent vers eux (R11, R16 du 10/10).

### 1.6 Ce qui existe et se réutilise (ne pas réécrire)

| Besoin | Fonction en place | Fichier |
| :--- | :--- | :--- |
| Créneaux d'une classe avec leur durée | `app_private.creneaux_de_classe(uuid)` | `20261030100000` |
| Instant d'un créneau, semaine n | `public.instant_creneau(int,int,text,int)` | `20261012133000` |
| Chevauchement de deux créneaux sur 52 semaines | `app_private.series_se_chevauchent(timestamptz[],int,timestamptz[],int)` | `20261120200400` |
| Créneau couvert par les heures déclarées | `app_private.creneau_couvert_par_disponibilites(uuid,int,int,text,int)` | `20261023000000` |
| Maximum de classes par enseignant | `app_private.classes_max_par_enseignant()` (réglage `enseignant.classes_max`, 3) | `20261022000200` |
| Rang d'un remplaçant (genre, langue) | `private.remplacement_rang(uuid,uuid)` (réglage `remplacement.preferences`) | `20261119300000` |
| Remplaçant libre à l'instant de la séance | `private.remplacant_libre_a_l_heure(uuid,uuid)` | `20261102400000` |
| Numéro d'une classe dans sa famille | `app_private.classes_numerotees()` | `20261016100000` |
| Jour de l'académie (La Mecque) | `private.jour_academie()` | `20261125700000` |
| Dette de famille ouverte | `private.dette_famille_ouverte(uuid)` | `20261203100000` |
| Lecture d'un entier de réglage | `public.app_config_int(text,int)` | `0001` |

Les lectures que les moteurs **remplacent à l'écran** (elles restent en base jusqu'au lot de ménage, G3) :
`public.enseignants_pour_classe(uuid)` (elle saute en silence l'enseignant refusé : contraire à P2),
`public.eleves_proposables_classe(uuid)`, `public.regroupements_c11bis_admin()`.

## 2. Le noyau privé (à écrire une fois, lot V1-S-MOTEURS)

Toutes `STABLE`, `SECURITY DEFINER`, `SET search_path = ''`, propriétaire `postgres`, aucun `EXECUTE` client.

| Fonction | Rend | Rôle |
| :--- | :--- | :--- |
| `private.moteur_version()` | `text` (`'1.0.0'`) | Version du code des moteurs ; change à chaque migration qui change une règle. |
| `private.moteur_reglage(p_cle text, p_defaut jsonb)` | `jsonb` | Lit `app_config` ; à défaut, la valeur par défaut du §6 (la même que le semis). |
| `private.moteur_reglages_empreinte()` | `text` | 12 premiers caractères du `md5` de la concaténation triée `clé=valeur` de toutes les clés `moteur.%`, `groupe.%`, `enseignant.classes_max`, `classes.mixite_enfants`, `remplacement.preferences`. |
| `private.moteur_minutes(int,int,text)` | `integer[4]` | §1.1. |
| `private.moteur_ressemblance_horaire(p_a jsonb, p_b jsonb)` | `jsonb {s, s_min, s_max, mode}` | §1.1 ; `p_a`, `p_b` = `{"creneaux":[{"m":[…4]}]}` ou `{"moments":[…],"fuseau":"…"}` ou `{"dispos_de":"<uuid>"}`. |
| `private.moteur_sujet(p_eleve uuid, p_apprenant uuid)` | une ligne (§3.1) | La fiche normalisée d'un élève ou d'un apprenant d'une demande. |
| `private.moteur_sujets_sans_classe()` | lignes de même forme | Tout l'univers du moteur (c), en une requête. |
| `private.moteur_classes()` | une ligne par classe ouverte (§3.2) | Effectif, places, tranches et niveaux des membres, créneaux et minutes. |
| `private.moteur_note_ecart(p_table jsonb, p_ecart int)` | `numeric` | `p_table[least(p_ecart, longueur-1)]`. |
| `private.moteur_curseur_lire(text)` / `_ecrire(jsonb)` | `jsonb` / `text` | Curseur opaque : `base64(jsonb)`. |

Aucune table nouvelle, aucune vue matérialisée, aucun cache en version 1 : tout est calculé à l'appel (volumes du §3.7).
Raison : un cache se périme à chaque changement de créneau, de membre ou de fuseau, et une suggestion périmée est une
suggestion fausse.

## 3. Moteur (a) : `classes_conseillees`, les classes pour un élève

### 3.1 Le sujet : entrées exactes

Deux sortes de sujet, une seule forme interne (`private.moteur_sujet`) :

| Champ interne | Élève (un `profiles` qui a un `student_profiles` non supprimé) | Apprenant d'une demande (`candidature_apprenants`, `profil_eleve_id` nul) |
| :--- | :--- | :--- |
| `type_public` | `student_profiles.student_type` : `minor` → `enfant`, `autonomous` → `adulte` | `est_titulaire` → `adulte`, sinon `enfant` |
| `genre` | `profiles.gender` | `candidature_apprenants.genre` |
| `foyer` | `profiles.household_id` | `household_id` du profil de la demande (`candidatures.profile_id`) |
| `cohorte`, `cohorte_ordre` | `student_profiles.cohorte` → `cohortes_age.ordre` | la tranche active qui contient `age` ; titulaire : `adulte_18_plus` |
| `langue` | `student_profiles.langue_cours`, sinon `langue_code` de sa demande d'horaire | `candidature_apprenants.langue_code` |
| `niveau_declare` (1 à 5) | `student_profiles.niveau_declare` | `candidature_apprenants.niveau_declare` |
| `etape` | `eleve_etape_en_cours.niveau_id` et son rang dans sa version | aucune |
| `voeu` | §1.1 (demande, sinon disponibilités, sinon inconnu) | `moments` + `candidatures.fuseau_iana` |
| `fuseau` | fuseau de la demande, sinon `households.timezone` | `candidatures.fuseau_iana`, sinon `households.timezone` |
| `photo` | `student_profiles.avatar_storage_key IS NOT NULL` | faux (aucun profil) |
| `classe_actuelle` | `groupe_membres` actif (`left_at IS NULL`) | aucune |
| `demande_le` | `created_at` de la demande d'horaire, sinon `profiles.created_at` | `candidatures.recue_le` |

Échelle du niveau déclaré : `debut_lettres` 1, `lettres_avec_aide` 2, `lecture_lente` 3, `lecture_courante` 4,
`memorisation_partielle` 5. Rang d'une étape du programme : `row_number()` dans sa version, trié par l'ordre de son
niveau (`programme_cycles.ordre`) puis `programme_niveaux.ordre`, puis `id`.

**Prérequis du sujet** (rendus une fois, dans `sujet.prerequis`, jamais répétés par classe ; ils ne changent ni le rang
ni les bandes, ils posent `sujet.placement_possible = false`) :

| Code | Condition | Qui le lève |
| :--- | :--- | :--- |
| `PHOTO_ENFANT_MANQUANTE` | enfant sans photo (F1) | la famille dépose la photo |
| `PAS_ENCORE_ACCEPTE` | sujet apprenant : il faut « Accepter et placer » | la direction |
| `GENRE_INCONNU` | `genre` nul : aucune classe non mixte ne peut être vérifiée | correction de compte (K3) |
| `COMPTE_NON_VALIDE` | `access_until` dépassé | la direction |
| `FAMILLE_EN_DETTE` | `private.dette_famille_ouverte` vraie pour le foyer | paiement de la dette |
| `DEJA_EN_CLASSE` | `classe_actuelle` non nulle et `p_mode <> 'transfert'` | passer en mode transfert |

La photo est un **prérequis au placement, pas un critère de score** : la liste des classes est calculée et montrée
à l'identique, pour que la direction prépare le placement pendant que la famille dépose la photo.

### 3.2 Les classes : entrées exactes

Univers : `public.groupes` où `ended_at IS NULL`, hors classe actuelle du sujet. Par classe (`private.moteur_classes`) :
`type_public`, `genre_public`, `mixte`, `langue_code`, `niveau`, `programme_niveau_id`, `etat`, `teacher_id`,
`seuil_max`, `timezone_iana`, `created_at`, `offre_id` ; `effectif` = membres actifs ; `places = seuil_max − effectif` ;
`cohortes_membres` (ordres des tranches des membres enfants) ; `niveaux_membres` (niveaux déclarés des membres) ;
`foyers_enfants` (foyers des membres `minor`) ; `creneaux` avec leurs minutes (§1.1) ; `numero`
(`app_private.classes_numerotees`).

Niveau d'une classe sur l'échelle 1 à 5 : `groupes.niveau` s'il est posé ; sinon la médiane basse des niveaux déclarés
de ses membres ; sinon inconnu.

### 3.3 Contraintes dures (bande `ne_convient_pas`, raison montrée)

| # | Code | Condition exacte | Valeurs rendues | Source de la règle |
| :- | :--- | :--- | :--- | :--- |
| D1 | `PUBLIC_DIFFERENT` | `classe.type_public <> sujet.type_public` | les deux publics | 0017 ; décision du 30/10 (un adulte seulement en classe adulte) |
| D2 | `GENRE_INCOMPATIBLE` | `genre_public = 'hommes'` et sujet non `male`, ou `'femmes'` et sujet non `female` | genre de la classe | Non-mixité, 10/10 et D1 du 29/10 |
| D3 | `GENRE_CLASSE_A_REGLER` | `genre_public` nul, ou `'indetermine'` avec `mixte = false`, **et la classe n'est pas vide** | — | Q1 du 29/10 : tant que la direction n'a pas choisi, on n'y ajoute personne. **Arbitrage M4 bis du 29/11 : une classe VIDE non réglée n'est plus bloquée** : elle est « possible » (réserve `GENRE_FIXE_PAR_LE_PREMIER_ELEVE`, raison de poids 0 « le premier élève fixe le genre »), jamais « conseillée » ; le placement du premier élève règle son genre. Une classe non vide non réglée reste fermée |
| D4 | `MIXITE_ENFANTS_FERMEE` | `mixte = true`, `type_public = 'enfant'`, réglage `classes.mixite_enfants` faux | — | V11 du 28/11 (éteint par défaut) |
| D5 | `CLASSE_PLEINE` | `effectif >= seuil_max` | effectif, capacité | Déclencheur `groupe_membres_cap` |
| D6 | `FRATRIE_MEME_CLASSE` | sujet `enfant` et son foyer est dans `foyers_enfants` | — (jamais le nom du frère ou de la sœur dans la raison) | `private.fratrie_verifier`, 22/11 |
| D7 | `TRANCHE_AGE_TROP_ELOIGNEE` | enfant, classe non vide, `max |cohorte_ordre − ordre d'un membre| >= moteur.classes.ecart_tranches_bloquant` (2) | tranche du sujet, tranches de la classe | **Nouvelle, à confirmer** ; 0 éteint la règle |
| D8 | `HORAIRE_DE_NUIT` | pour au moins une semaine de référence, l'heure locale de début d'un créneau, dans le fuseau du sujet, est dans la plage de nuit de son public | créneau, heure locale, saison | **Nouvelle, à confirmer** ; « horaire impossible » de M1 |
| D9 | `CHEVAUCHE_UNE_AUTRE_SEANCE` | le sujet a des séances à venir hors de sa classe actuelle (groupe d'évaluation, V3) qui chevauchent un créneau | séance en conflit | R5 du 10/10 |

Plage de nuit : `moteur.classes.nuit_enfant = [22, 6]` et `moteur.classes.nuit_adulte = [0, 4]`, lues comme un
intervalle circulaire `[début, fin)` sur 24 heures (22, 23, 0, 1, 2, 3, 4, 5 pour un enfant). `début = fin` éteint la
règle. Si le fuseau du sujet est inconnu, D8 n'est pas évaluée et le code souple `FUSEAU_INCONNU` est rendu.

Toutes sont évaluées, sans arrêt à la première. Aucune n'est dérogeable depuis l'écran en version 1 : pour lever D3
ou D4 on règle la classe ou le réglage, pour lever D5 on libère une place.

**Ce qui n'est pas une contrainte dure** : une classe « en attente d'enseignant » (R7 : valide), une classe sous le
minimum, une langue différente (réserve, §3.4), un horaire différent du vœu (critère souple), l'état de paiement
(jamais lu par le moteur, sauf la dette en prérequis).

### 3.4 Critères souples et formule

Poids par défaut `moteur.classes.poids` (somme 100) :

| Critère | Poids | Note (0 à 1) | Inconnu si | Sans objet si | Réserve si |
| :--- | :-: | :--- | :--- | :--- | :--- |
| `horaire` | 34 | `S(voeu, creneaux)` du §1.1 | aucun vœu | — | vœu précis connu et `S < moteur.classes.horaire_reserve_sous` (0,25) |
| `niveau` | 22 | voir ci-dessous | un des deux niveaux manque | — | niveau déclaré connu, écart ≥ 3 |
| `age` | 14 | `moteur.age.notes_par_ecart[e]` = `[1, 0.5, 0.1, 0]`, `e = max |ordre sujet − ordre d'un membre|` | classe vide, ou tranche du sujet absente | sujet adulte | — |
| `remplissage` | 10 | `(effectif + 1) / seuil_max` | — | — | — |
| `langue` | 10 | même langue : 1 ; différente : 0 | langue de la classe ou du sujet absente | — | différente |
| `enseignant` | 6 | classe `active` avec enseignant : 1 ; `en_attente_enseignant` : `moteur.classes.note_sans_enseignant` (0,3) | — | — | — |
| `fratrie_enseignant` | 4 | l'enseignant de la classe n'enseigne à aucun autre enfant du foyer : 1 ; sinon 0 | classe sans enseignant | sujet adulte, ou aucun autre enfant du foyer en classe | — |

`niveau`, deux échelles, dans cet ordre :
1. si le sujet a une étape et la classe un `programme_niveau_id` de la **même version** : écart `e` = différence des
   rangs d'étape ; note `moteur.niveau.notes_par_ecart_etape[e]` = `[1, 0.8, 0.5, 0.2, 0]` ; code `ETAPE_…` ;
2. sinon, niveaux déclarés : écart `e` sur l'échelle 1 à 5 ; note `moteur.niveau.notes_par_ecart[e]` =
   `[1, 0.5, 0.15, 0]` ; code `NIVEAU_…`.

`remplissage` applique R2 du 10/10 : « d'abord la classe ouverte la plus proche de son plafond ». Une classe à 4 sur 5
vaut 1 après placement, une classe vide 0,2.

Seuil : `moteur.classes.seuil_conseille` = 0,70.

Pourquoi ces poids (à lire avant de les changer) : l'horaire est l'engagement de la famille et pèse plus que tout ;
niveau et âge font ensemble un peu plus que l'horaire, pour qu'une classe au bon horaire mais à deux crans de niveau
(34 + 22 × 0,15 = 37) passe derrière une classe à une heure d'écart au bon niveau (17 + 22 = 39) ; le remplissage
départage deux classes parallèles de même clé ; l'enseignant et la fratrie ne font que départager.

### 3.5 Départage

Après bande et score : (1) classe avec enseignant avant classe en attente ; (2) classe non mixte avant classe mixte ;
(3) `effectif` décroissant (R2) ; (4) `created_at` croissant (l'ordre de `classes_numerotees`) ; (5) `id` croissant.

### 3.6 Explication et réponse

Codes de raison du moteur (a) (clés de traduction `ge.moteur.raison.<CODE>`, en ajout, français, arabe, anglais) :

| Critère | Codes | Valeurs |
| :--- | :--- | :--- |
| horaire | `HORAIRE_IDENTIQUE` (S = 1), `HORAIRE_PROCHE` (0,5 ≤ S < 1), `HORAIRE_ELOIGNE` (S < 0,5), `HORAIRE_INCONNU`, `HORAIRE_PAR_MOMENTS`, `HORAIRE_PAR_DISPONIBILITES`, `HORAIRE_DECALE_SELON_SAISON`, `FUSEAU_INCONNU` | `creneaux_demandes`, `creneaux_classe`, `creneaux_communs` (proximité 1), `ecart_minutes_max`, `s_min`, `s_max` |
| niveau | `NIVEAU_IDENTIQUE`, `NIVEAU_VOISIN` (écart 1), `NIVEAU_ELOIGNE`, `NIVEAU_INCONNU`, `ETAPE_IDENTIQUE`, `ETAPE_VOISINE`, `ETAPE_ELOIGNEE` | `niveau_sujet`, `niveau_classe`, `ecart`, `source_classe` (`classe`, `membres`) |
| age | `AGE_MEME_TRANCHE`, `AGE_TRANCHE_VOISINE`, `AGE_CLASSE_VIDE`, `AGE_INCONNU` | `tranche_sujet`, `tranches_classe` |
| remplissage | `PLACE_DERNIERE` (1 place), `PLACES_LIBRES`, `CLASSE_VIDE`, `SOUS_LE_MINIMUM` (effectif + 1 < minimum) | `effectif`, `capacite`, `minimum` |
| langue | `LANGUE_IDENTIQUE`, `LANGUE_DIFFERENTE`, `LANGUE_INCONNUE` | `langue_sujet`, `langue_classe` |
| enseignant | `ENSEIGNANT_EN_PLACE`, `EN_ATTENTE_ENSEIGNANT` | — |
| fratrie_enseignant | `ENSEIGNANT_DIFFERENT_DE_LA_FRATRIE`, `MEME_ENSEIGNANT_QUE_LA_FRATRIE` | — |

`sens` : `plus` si `note ≥ 0,75`, `moins` si `note ≤ 0,25`, sinon `neutre` ; `inconnu` pour un critère inconnu. Les
raisons sont triées par `apport` décroissant pour les `plus`, puis les `neutre`, puis les `moins`.

```json
{
  "moteur": {"nom": "classes_conseillees", "version": "1.0.0", "reglages": "a41f09c2be77",
             "calcule_le": "2026-11-29T05:12:00Z", "jour_academie": "2026-11-29", "mode": "placement"},
  "sujet": {"sorte": "eleve", "id": "…", "type_public": "enfant", "genre": "female", "tranche": "enfant_8_10",
            "langue": "francais", "niveau_declare": "lecture_lente", "fuseau": "Europe/Paris",
            "voeu": {"mode": "demande", "creneaux": [{"jour": 1, "heure": 18}, {"jour": 3, "heure": 18}]},
            "classe_actuelle": null, "prerequis": [{"code": "PHOTO_ENFANT_MANQUANTE"}],
            "placement_possible": false},
  "meta": {"conseilles": 1, "aucun_conseil": null,
           "compte": {"conseille": 1, "possible": 6, "ne_convient_pas": 14, "total": 21}},
  "lignes": [{
    "rang": 1, "classe_id": "…", "libelle": "…", "numero": 2, "bande": "conseille",
    "score": 0.9120, "completude": 1.0000,
    "classe": {"type_public": "enfant", "genre_public": "femmes", "mixte": false, "langue_code": "francais",
               "niveau": "lecture_lente", "etat": "active", "effectif": 3, "capacite": 5, "places": 2,
               "enseignant": {"id": "…", "titre_public": "sayyida", "prenom": "…", "nom": "…"},
               "creneaux": [{"jour": 1, "heure": 18, "duree": 60, "fuseau": "Europe/Paris",
                             "chez_le_sujet": {"jour": 1, "heure": 18, "minute": 0, "varie_selon_saison": false}}]},
    "blocages": [], "reserves": [],
    "raisons": [{"code": "HORAIRE_IDENTIQUE", "critere": "horaire", "sens": "plus", "etat": "connu",
                 "note": 1.0000, "poids": 34, "apport": 0.3400,
                 "valeurs": {"creneaux_demandes": 2, "creneaux_classe": 2, "creneaux_communs": 2}}]
  }],
  "suite": {"code": "RIEN", "semblables_sans_classe": 0, "minimum": 3, "regroupement_cle": null},
  "page": {"taille": 20, "curseur_suivant": "…", "fin": false}
}
```

`chez_le_sujet` donne l'heure du créneau dans le fuseau du sujet pour la semaine en cours (`private.jour_academie()`).

`suite` dit quoi faire quand aucune classe ne convient ou n'est conseillée (R2, R3 du 10/10) :
`CREER_UNE_CLASSE` (au moins `minimum` semblables sans classe, avec la `regroupement_cle` du moteur (c)),
`ATTENDRE_DES_SEMBLABLES` (moins que le minimum : le nombre est rendu), `LIBERER_UNE_PLACE` (la meilleure ligne n'est
bloquée que par `CLASSE_PLEINE`), sinon `RIEN`.

### 3.7 Pagination, coût, index

- **Pagination** : par curseur de clés. La fonction calcule toutes les lignes (au plus quelques centaines), les trie
  (§1.4) et rend `p_taille` lignes (20 par défaut, 50 au plus) après la position du curseur. Le curseur porte le
  `rang`, l'`id` de la dernière ligne et l'empreinte des réglages ; si l'empreinte ou la version a changé, la fonction
  lève `MoteurCurseurPerime` (`P0001`) et l'écran recharge la première page. `meta.compte` est toujours sur tout
  l'univers. `p_options.bandes` (tableau) limite les bandes rendues, jamais les compteurs.
- **Coût** : pour C classes ouvertes, K créneaux par classe (7 au plus), V créneaux du vœu, M membres (6 au plus) :
  `O(C × (4 × K × V + M))`. Pour C = 500, K = V = 3 : 54 000 comparaisons d'entiers et 6 000 conversions de fuseau.
  Budget à prouver par scénario : moins de 150 ms à 500 classes et 5 000 élèves.
- **Index à créer** (les autres existent : `groupe_membres_groupe_actif_idx`, `groupe_membres_actif_uidx`,
  `groupe_creneaux_par_groupe`, `profiles_foyer_idx`, `demandes_horaires_famille_eleve_active`) :
  - `groupes_ouvertes_public_genre_idx ON public.groupes (type_public, genre_public) WHERE ended_at IS NULL` ;
  - `student_profiles_classement_idx ON public.student_profiles (student_type, langue_cours, niveau_declare)
    WHERE deleted_at IS NULL` ;
  - `candidature_apprenants_candidature_idx ON public.candidature_apprenants (candidature_id)` (si absent : la
    contrainte d'unicité `(candidature_id, rang)` en tient lieu).

## 4. Moteur (b) : `enseignants_conseilles`, les enseignants pour une classe

### 4.1 Trois modes, ce qui change

| | `creation` | `reaffectation` | `remplacement` |
| :--- | :--- | :--- | :--- |
| Objet | une classe sans enseignant (`etat = 'en_attente_enseignant'`), ou un **projet** de classe pas encore créée (`p_projet`) | une classe active dont le titulaire s'en va | **une séance** (`p_session_id`) |
| Univers | tous les enseignants | tous sauf le titulaire actuel | tous sauf le titulaire absent |
| Genre | **dur** | **dur** | **souple** : premier critère du rang (décision du 07/11) ; la direction peut choisir l'autre genre, choix tracé (R12) |
| Langue de la classe | **dur** (c'est ce que fait la porte) | **dur** | **souple** : second critère du rang |
| Maximum de classes (3) | dur | dur, cette classe non comptée | **ne s'applique pas** (un remplacement n'est pas une classe) |
| Plafond d'heures par semaine | dur | dur | ne s'applique pas |
| Chevauchement | récurrent, sur 52 semaines, contre ses classes, ses élèves suivis seuls et ses séances datées | idem | **l'instant exact de la séance** (`private.remplacant_libre_a_l_heure`) |
| Disponibilités déclarées | critère souple ; dur seulement si la porte l'exige (§4.3 E8) | idem | non lues |
| Continuité (« connaît la classe ») | sans objet | critère souple, poids 20 | calculée et rendue, **poids 0** tant que le directeur ne l'a pas activée (proposition du 07/11 non validée) |
| Ordre | bande, score | bande, score | bande, **rang 1 à 4 de `private.remplacement_rang`**, puis score |

Le mode `remplacement` ne crée **aucun second circuit** : le rang vient de la fonction unique existante et du réglage
`remplacement.preferences`. Il sert à la liste que la direction ouvre pour désigner un remplaçant ; l'alerte à toute
l'équipe et la fenêtre de 8 secondes ne passent pas par ce moteur.

### 4.2 Entrées exactes

Enseignant : `profiles` (`role = 'teacher'`, `gender`, `account_status`, `access_until`, `deleted_at`, `created_at`),
`teacher_profiles` (`languages` en codes de `langues_cours`, `weekly_hours_cap`, `kyc_status`, `timezone_iana`,
`deleted_at`, `created_at`), `weekly_availability` (heures déclarées), ses classes actives (`groupes.teacher_id`,
`etat = 'active'`, `ended_at IS NULL`) et leurs créneaux, `teacher_student_assignments` actifs, `sessions`
(`teacher_id`, `started_at`, `ended_at`, `status`, `groupe_id`), `remplacements_seance`, et la réponse `publics` de sa
candidature (`private.praxis_reponses(candidature) -> 'publics'`, lue par `candidatures.profile_id`).

Classe ou projet : `type_public`, `genre_public`, `mixte`, `langue_code`, `timezone_iana`, créneaux avec durée,
`foyers_enfants`. Un projet se passe en `p_projet` :
`{"type_public": "enfant", "genre_public": "femmes", "langue_code": "francais", "fuseau": "Europe/Paris",
"creneaux": [{"jour": 1, "heure": 18, "duree": 60}], "eleves": ["<uuid>"]}` (`eleves` sert au critère de fratrie).

### 4.3 Contraintes dures (modes `creation` et `reaffectation`)

Elles reprennent, une pour une, les refus de la porte `app_private.verifier_affectation_enseignant` (base, plus le
plafond de classes). La porte prend un verrou et ne peut pas être appelée depuis une fonction `STABLE` : le moteur
relit les mêmes règles en ensemble, et le test de parité du §8.4 garantit qu'ils disent la même chose.

| # | Code | Condition | Valeurs | Refus correspondant de la porte |
| :- | :--- | :--- | :--- | :--- |
| E1 | `ACCES_EXPIRE` | `access_until <= now()` | — | « enseignant indisponible ou genre inconnu » |
| E2 | `PIECE_NON_VALIDEE` | `kyc_status <> 'approved'` | — | idem |
| E3 | `FICHE_ENSEIGNANT_ABSENTE` | pas de `teacher_profiles`, ou supprimée | — | idem |
| E4 | `GENRE_ENSEIGNANT_INCONNU` | `gender` nul | — | idem |
| E5 | `GENRE_INCOMPATIBLE` | classe `hommes` et enseignante, ou classe `femmes` et enseignant ; classe `indetermine` (mixte) : tout genre | genre de la classe | « enseignant incompatible avec le public de la classe » |
| E6 | `GENRE_CLASSE_A_REGLER` | `genre_public` nul | — | idem |
| E7 | `LANGUE_NON_ENSEIGNEE` | `langue_code` non nul et absent de `languages` | langue de la classe | « enseignant indisponible… » (clause de langue) |
| E8 | `HORS_DISPONIBILITES` | **seulement si `p_exiger_disponibilites`** : un créneau non couvert par ses heures déclarées | créneaux non couverts | « enseignant non disponible : jour…, heure… » |
| E9 | `PLAFOND_HEURES` | heures par semaine après affectation > `weekly_hours_cap` | heures, plafond | « plafond horaire enseignant dépassé » |
| E10 | `PLAFOND_CLASSES` | classes actives (cette classe non comptée) >= `enseignant.classes_max` | classes, maximum | `plafond_classes_atteint` |
| E11 | `CHEVAUCHE_UNE_CLASSE` | un créneau chevauche, sur 52 semaines, un créneau d'une de ses classes actives ou d'un élève suivi seul (`app_private.series_se_chevauchent`, durées propres) | classe en conflit, jour, heure, fuseau | « chevauchement avec une classe ou affectation active » |
| E12 | `CHEVAUCHE_UNE_SEANCE` | un créneau chevauche une séance datée à venir de l'enseignant hors classe (remplacement accepté, séance ponctuelle) | date, heure | « chevauchement avec une séance existante » |

`p_exiger_disponibilites` : nul = ce que fera la porte. Classe existante en attente (affectation par
`affecter_enseignant_classe`, strict) : vrai. Projet de classe (création par `creer_groupe` ou
`creer_classe_creneaux_admin`, D4 du 21/10 : avertissement) : faux. Cet écart entre les deux portes existe dans le
code ; il est à trancher (§10).

Mode `remplacement`, contraintes dures : E1, E2, E3, plus `OCCUPE_A_CETTE_HEURE` (`private.remplacant_libre_a_l_heure`
faux). Le genre et la langue n'y sont jamais des blocages.

### 4.4 Critères souples et formule

Poids `moteur.enseignants.poids` (modes `creation` et `reaffectation`, somme 100) :

| Critère | Poids | Note | Inconnu si | Sans objet si |
| :--- | :-: | :--- | :--- | :--- |
| `disponibilite` | 30 | créneaux de la classe couverts par ses heures déclarées / créneaux de la classe | il n'a déclaré aucune heure | — |
| `charge` | 20 | `1 − classes_actives / classes_max` (cette classe non comptée ; borné à [0, 1]) | — | — |
| `continuite` | 20 | `least(1, n / moteur.enseignants.continuite_seances)` (4), `n` = séances de **cette** classe tenues par lui (titulaire ou remplaçant) dans les `moteur.enseignants.continuite_jours` (90) derniers jours | — | mode `creation` ; classe sans séance tenue |
| `confort_horaire` | 12 | part pondérée par saison des créneaux dont l'heure locale de début, dans son fuseau, est dans `moteur.enseignants.plage_confort` (`[7, 22]`, borne haute exclue) | fuseau absent | — |
| `public_souhaite` | 10 | sa réponse `publics` contient le public de la classe : 1 ; ne le contient pas : 0 | pas de réponse | — |
| `fratrie` | 8 | il n'enseigne à aucun autre enfant des foyers des élèves de la classe : 1 ; sinon 0 (R4 : « si possible, enseignants différents ») | — | classe adulte, ou aucun enfant de ces foyers dans une autre classe |

Seuil : `moteur.enseignants.seuil_conseille` = 0,65.

Mode `remplacement` : poids `moteur.enseignants.poids_remplacement` = `{"charge": 100, "continuite": 0}`. `charge` y
vaut `1 − (séances qu'il tient ce jour-là, jour de la séance dans son fuseau) / 4`, borné. Bande `conseille` : rang 1
de `remplacement_rang`, à la marge près sur le score ; les rangs 2 à 4 sont `possible`.

### 4.5 Départage

(1) moins de classes actives ; (2) moins d'heures par semaine ; (3) `teacher_profiles.created_at` croissant (le plus
ancien dans l'équipe d'abord, à charge égale) ; (4) `profiles.id` croissant. En mode `remplacement`, le rang de
`remplacement_rang` passe avant le score.

### 4.6 Explication et réponse

Codes : `DISPONIBLE_SUR_TOUS_LES_CRENEAUX`, `DISPONIBLE_EN_PARTIE` (`couverts`, `total`),
`DISPONIBILITES_NON_DECLAREES`, `AUCUNE_CLASSE`, `CHARGE_LEGERE`, `CHARGE_PROCHE_DU_MAXIMUM` (`classes`, `maximum`),
`CONNAIT_LA_CLASSE` (`seances`), `NE_CONNAIT_PAS_LA_CLASSE`, `HORAIRE_CONFORTABLE`, `HORAIRE_TOT_OU_TARD`
(`heure_locale`), `PUBLIC_SOUHAITE`, `PUBLIC_NON_SOUHAITE`, `PUBLIC_NON_RENSEIGNE`,
`ENSEIGNE_DEJA_A_LA_FRATRIE`, et en remplacement `RANG_GENRE_ET_LANGUE` (1), `RANG_GENRE` (2), `RANG_LANGUE` (3),
`RANG_AUCUN` (4).

Même enveloppe qu'au §3.6. `sujet` devient `classe` (ou `projet`, ou `seance`). Une ligne :

```json
{"rang": 1, "enseignant_id": "…", "matricule": "RA-26-0000", "prenom": "…", "nom": "…", "titre_public": "sayyida",
 "fuseau": "Africa/Conakry", "bande": "conseille", "score": 0.8800, "completude": 0.9000,
 "charge": {"classes": 1, "maximum": 3, "heures_semaine": 3, "plafond_heures": 40},
 "rang_remplacement": null,
 "creneaux_chez_lui": [{"jour": 1, "heure": 17, "minute": 0, "varie_selon_saison": true}],
 "blocages": [], "reserves": [],
 "raisons": [{"code": "DISPONIBLE_SUR_TOUS_LES_CRENEAUX", "critere": "disponibilite", "sens": "plus",
              "etat": "connu", "note": 1.0000, "poids": 30, "apport": 0.3000, "valeurs": {"couverts": 3, "total": 3}}]}
```

Si aucun enseignant n'est compatible : `suite.code = 'CLASSE_EN_ATTENTE_D_ENSEIGNANT'` avec le blocage le plus fréquent
et son nombre (R7 : la direction voit l'écart entre la demande et l'offre d'enseignants).

### 4.7 Pagination, coût, index

- Pagination : comme au §3.7 (20 par défaut, 50 au plus).
- Coût : pour E enseignants (200 à l'horizon de 500 classes), chacun 3 classes × 3 créneaux : une série de 52 instants
  par créneau distinct, calculée une fois (technique de `20261120200400`), soit environ 2 000 séries, puis `E × 9 × K`
  comparaisons de séries. Budget à prouver : moins de 400 ms à 200 enseignants et 500 classes. Mode `remplacement` :
  une requête de recouvrement par enseignant sur `sessions_teacher_time_ix`, moins de 100 ms.
- Index à créer : `weekly_availability_profil_idx ON public.weekly_availability (profile_id)` (si la contrainte
  d'unicité `(profile_id, weekday, hour_local)` ne suffit pas au plan) ;
  `sessions_groupe_enseignant_tenues_idx ON public.sessions (groupe_id, started_at) WHERE deleted_at IS NULL AND status
  = 'ended'` (continuité). Les autres existent : `groupes_teacher_actif_idx`, `sessions_teacher_time_ix`.

## 5. Moteur (c) : profils semblables et regroupement

Deux lectures, un seul calcul de ressemblance :

- `profils_semblables` : à partir d'**une personne** (la graine), les personnes qui lui ressemblent, rangées, pour
  les cocher ensemble ;
- `regroupements_conseilles` : **tout le monde sans classe**, rangé en groupes, avec pour chaque groupe la
  proposition « créer une classe avec ces N ».

### 5.1 Univers

`private.moteur_sujets_sans_classe()` réunit, sous la forme du §3.1 :

| Sorte | Qui | Phase (étude §3.1) |
| :--- | :--- | :--- |
| `eleve` | profil avec `student_profiles` non supprimé, compte valide, aucune ligne active dans `groupe_membres`, non parti | « Accepté, sans classe » |
| `apprenant` | `candidature_apprenants` sans `profil_eleve_id`, dont la demande est en cours (`candidatures.issue = 'en_cours'`) | « Dans une demande » |

`p_univers` de `profils_semblables` : `sans_classe` (défaut), `tous` (élèves en classe compris, pour un message ou une
évaluation), ou `classe:<uuid>` (les membres d'une classe). Quand la lecture de phase du lot PHASES existera, « non
parti » se lit d'elle ; d'ici là : compte non désactivé.

### 5.2 Ressemblance de deux personnes

`sim(a, b)`, formule du §1.2 sur les critères ci-dessous (poids `moteur.semblables.poids`) :

| Critère | Poids | Note |
| :--- | :-: | :--- |
| `horaire` | 50 | deux vœux précis : `S` du §1.1 ; un précis et un par moments : part des créneaux du premier dans les moments du second ; deux par moments : `|M_a ∩ M_b| / |M_a ∪ M_b| × greatest(0, 1 − |écart des deux fuseaux en heures, semaine en cours| / 6)` ; inconnu si un vœu manque |
| `niveau` | 30 | `moteur.niveau.notes_par_ecart[e]` (ou l'échelle des étapes si les deux ont une étape de la même version) |
| `age` | 20 | `moteur.age.notes_par_ecart[e]` ; sans objet entre deux adultes |

Le public, le genre et la langue ne sont **pas** dans la ressemblance : ils forment le **bloc**, selon l'action (§5.3).

### 5.3 Ce que l'action change (`p_action`)

| | `message` | `placer` | `evaluer` |
| :--- | :--- | :--- | :--- |
| Bloc dur (hors bloc : `ne_convient_pas`) | aucun | même `type_public` ; même genre (`AUTRE_GENRE`), sauf enfants si `classes.mixite_enfants` est vrai et que la direction demande un groupe mixte (`p_options.mixte`) ; adultes : `p_options.mixte` suffit | même `type_public` ; même genre, mêmes exceptions |
| Autres contraintes dures | — | `FRATRIE_AVEC_LA_GRAINE` (deux enfants du même foyer) ; `TRANCHE_AGE_TROP_ELOIGNEE` (D7) ; `DEJA_EN_CLASSE` si l'univers est `tous` | — |
| Réserve | — | `LANGUE_DIFFERENTE` | `LANGUE_DIFFERENTE` |
| Prérequis rendu par personne (ne retire pas de la liste) | `MINEUR_MESSAGE_AU_FOYER` : un mineur ne reçoit jamais de message, il part au foyer ; les enfants d'un même foyer comptent pour un destinataire | `PHOTO_ENFANT_MANQUANTE`, `PAS_ENCORE_ACCEPTE`, `FAMILLE_EN_DETTE` | `PAS_ENCORE_ACCEPTE` |
| Sélection proposée | toutes les lignes `conseille` | les `conseille` dans l'ordre, dans la limite des places (capacité du public moins 1 pour la graine) | toutes les lignes `conseille`, dans la limite de `moteur.semblables.taille_evaluation` (6) |

`p_action` nul : aucun bloc, aucune contrainte, la ressemblance seule (pour explorer).

Bandes : seuil `moteur.semblables.seuil_semblable` = 0,80. Départage : `demande_le` croissant (le plus ancien dans
l'attente d'abord, R11), puis identifiant.

### 5.4 Le regroupement (`regroupements_conseilles`) : l'algorithme

Déterministe, en trois temps, sans comparer toutes les paires de personnes.

**Temps 1 : groupes exacts, par clé.** Pour chaque sujet au vœu précis, au genre, à la langue et au niveau déclaré
connus : `cle = type_public | cote | langue | signature_horaire | niveau_declare` (`cote` = `hommes` ou `femmes`
d'après le genre ; la signature du §1.1). `groupe_cle = md5(cle)`. Un `GROUP BY` : `O(n log n)`. C'est la clé de
`public.c11bis_cle_regroupement` (R1 du 10/10), avec une signature d'horaire stable toute l'année.

Les autres sujets vont dans des **groupes à préciser**, par `type_public | cote | langue | niveau_declare` (valeur
`?` pour ce qui manque), marqués `a_preciser: true` avec la liste de ce qui manque (`HORAIRE_A_PRECISER`,
`NIVEAU_A_PRECISER`, `GENRE_INCONNU`, `LANGUE_A_PRECISER`). Ils ne donnent jamais de proposition de classe.

**Temps 2 : propositions de classe dans un groupe exact (R3 du 10/10).** `M` = capacité du public
(`groupe.capacite_enfant` 5, `groupe.capacite_adulte` 6), `m` = `groupe.minimum_lancement` (3). Membres triés par
(`cohorte_ordre`, `demande_le`, identifiant). On remplit des paquets, dans cet ordre :

1. le paquet en cours reçoit le membre suivant si : il a moins de `M` membres, il ne contient aucun enfant du même
   foyer (fratrie), et l'écart de tranche avec son premier membre est inférieur à
   `moteur.classes.ecart_tranches_bloquant` ;
2. si le blocage est la fratrie, le membre est mis en tête de la file du paquet suivant et on continue avec le membre
   d'après (tout membre finit donc dans un paquet) ;
3. si le paquet est plein ou si l'écart de tranche bloque, on ferme le paquet et on en ouvre un autre.

Sans fratrie ni écart d'âge, cela donne exactement `⌊N / M⌋` classes pleines et un reste. Un paquet de `m` membres ou
plus est une proposition `prete`. Un paquet de moins de `m` est `incomplete`, avec `manque = m − taille`.

**Temps 3 : voisins et compléments.** Pour chaque groupe exact, ses voisins sont les groupes exacts du **même bloc**
(`type_public`, `cote`, `langue`) dont la ressemblance de groupe est ≥ `moteur.regroupement.seuil_voisin` (0,60).
Ressemblance de deux groupes = `sim` de leurs clés : horaire (`S` des deux signatures) poids 60, niveau (table des
écarts) poids 40. Au plus `moteur.regroupement.voisins_max` (3) voisins, par ressemblance décroissante puis clé. Coût
`O(G²)` sur le nombre de groupes `G`, pas sur le nombre de personnes.

Une proposition `incomplete` reçoit des **compléments** : les membres des voisins et des groupes à préciser du même
bloc, par ressemblance décroissante avec le paquet (moyenne des `sim` avec ses membres), puis `demande_le`, dans la
limite de `M − taille`, s'ils respectent fratrie et écart de tranche avec le paquet. Chaque complément porte ses écarts
(`HORAIRE_DECALE` avec les minutes, `NIVEAU_VOISIN`, `HORAIRE_PAR_MOMENTS`). La proposition devient
`prete_avec_ecarts` si elle atteint `m`. **Rien n'est fusionné tout seul** : c'est une proposition que la direction
lit et accepte ou non.

Avant toute proposition, R2 du 10/10 : si une classe ouverte de **même clé** a de la place, la réponse le dit
(`classes_ouvertes_meme_cle: [{classe_id, places}]`) et propose d'abord d'y placer les membres. On ne crée pas une
classe parallèle à côté d'une classe qui a de la place.

Ordre des groupes : `prete` d'abord, puis `prete_avec_ecarts`, puis `incomplete`, puis `a_preciser` ; ensuite taille
décroissante, puis plus ancienne `demande_le` croissante, puis `groupe_cle`.

### 5.5 Réponses

`profils_semblables` : enveloppe du §3.6, `sujet` = la graine, et par ligne :

```json
{"rang": 1, "sorte": "eleve", "id": "…", "matricule": "RA-26-0000", "prenom": "…", "nom": "…",
 "foyer_id": "…", "phase": "sans_classe", "bande": "conseille", "similarite": 0.9400, "completude": 1.0000,
 "blocages": [], "reserves": [], "prerequis": [{"code": "PHOTO_ENFANT_MANQUANTE"}],
 "raisons": [{"code": "HORAIRE_IDENTIQUE", "critere": "horaire", "sens": "plus", "note": 1.0, "poids": 50,
              "apport": 0.5000, "valeurs": {"creneaux_communs": 3}}],
 "dans_la_selection_proposee": true}
```

plus, au niveau de l'enveloppe : `"selection_proposee": {"ids": [{"sorte": "eleve", "id": "…"}], "taille": 4,
"limite": 4, "prets": 3}`.

`regroupements_conseilles` :

```json
{"moteur": {"nom": "regroupements_conseilles", "version": "1.0.0", "reglages": "a41f09c2be77", "calcule_le": "…"},
 "meta": {"personnes": 37, "groupes": 9,
          "compte": {"prete": 2, "prete_avec_ecarts": 1, "incomplete": 3, "a_preciser": 3}},
 "groupes": [{
   "groupe_cle": "5f1c…", "a_preciser": false,
   "cle": {"type_public": "enfant", "cote": "femmes", "langue": "francais", "niveau": "lecture_lente",
           "creneaux": [{"jour": 1, "heure": 18, "fuseau_reference": "Europe/Paris"}]},
   "taille": 7, "capacite": 5, "minimum": 3, "plus_ancienne_demande": "2026-11-02",
   "classes_ouvertes_meme_cle": [],
   "propositions": [
     {"etat": "prete", "membres": [{"sorte": "eleve", "id": "…"}], "taille": 5, "prets": 4,
      "prerequis": [{"id": "…", "code": "PHOTO_ENFANT_MANQUANTE"}], "complements": []},
     {"etat": "incomplete", "membres": [{"sorte": "eleve", "id": "…"}], "taille": 2, "manque": 1,
      "complements": [{"sorte": "apprenant", "id": "…", "similarite": 0.7100,
                       "ecarts": [{"code": "HORAIRE_PAR_MOMENTS"}]}]}],
   "voisins": [{"groupe_cle": "9a2e…", "similarite": 0.8000, "ecarts": [{"code": "NIVEAU_VOISIN"}]}],
   "membres_apercu": [{"sorte": "eleve", "id": "…", "prenom": "…", "nom": "…", "tranche": "enfant_8_10"}]
 }],
 "page": {"taille": 20, "curseur_suivant": "…", "fin": false}}
```

`fuseau_reference` est le fuseau du premier membre du groupe (par `demande_le`), pour afficher l'heure ; la clé, elle,
ne dépend d'aucun fuseau. `membres_apercu` : les 8 premiers ; la liste entière se lit par
`profils_semblables(p_univers => 'groupe:<groupe_cle>')`.

### 5.6 La sélection groupée, côté serveur (M2)

Les moteurs ne gardent aucune sélection (ils n'écrivent rien). Les fonctions d'**action groupée** (lots GESTES-VIE et
Communications, hors de ce document) reçoivent toutes le même paramètre `p_selection jsonb`, sous une de ces formes :

- `{"ids": [{"sorte": "eleve", "id": "…"}, …]}` : au plus `moteur.selection_max` (200) ;
- `{"groupe_cle": "…", "proposition": 1, "sauf": ["…"], "avec_complements": ["…"]}` : le serveur **recalcule** les
  membres du groupe par `private.moteur_groupe_membres(p_cle text)` au moment de l'action. Si le groupe a changé
  depuis l'affichage (un membre placé ailleurs, un nouveau venu), l'action rend la différence
  (`selection_changee: {entres, sortis}`) et n'agit que si l'appelant a passé `p_confirmer_changement`.

Dans les deux cas, l'action revérifie chaque personne (contraintes dures et prérequis du §3) et rend un résultat
**par personne** (`fait`, ou `refuse` avec son code), dans la réponse uniforme de `CONTRAT-V1`. Trois actions sont
attendues : écrire à la sélection (un message par foyer), placer la sélection dans une classe existante ou créer la
classe avec elle, placer la sélection dans un groupe d'évaluation (V3).

### 5.7 Pagination, coût, index

- `profils_semblables` : une ressemblance par personne de l'univers, `O(n × 4 × K²)` ; pour n = 5 000 : 180 000
  comparaisons d'entiers et 60 000 conversions de fuseau. Budget à prouver : moins de 500 ms. Pagination par curseur,
  50 par page par défaut, 100 au plus.
- `regroupements_conseilles` : `O(n log n)` pour les groupes, `O(G²)` pour les voisins, `O(n)` pour les paquets ;
  les compléments ne comparent que les membres des 3 voisins. Budget à prouver : moins de 800 ms pour 5 000 sujets
  sans classe (cas extrême : en régime normal, les sans-classe sont une petite part des 5 000). Pagination par
  curseur sur les groupes, 20 par page.
- Si la mesure dépasse le budget : première mesure à prendre, garder les minutes de chaque demande dans une colonne
  calculée par déclencheur (`demandes_horaires_famille.minutes_reference integer[]`), pas un cache de résultats.
- Index à créer : `demandes_horaires_famille_actives_idx ON public.demandes_horaires_famille (eleve_id, created_at)
  WHERE etat IN ('envoyee','classe_validee','enseignant_affecte')` (si l'index unique existant ne suffit pas au plan) ;
  `candidatures_en_cours_idx ON public.candidatures (id) WHERE issue = 'en_cours'`.

## 6. Réglages (`app_config`) : modifiables sans migration

Une ligne par clé, valeur `jsonb`. Semis par `INSERT … ON CONFLICT (key) DO NOTHING` (un choix de la direction n'est
jamais écrasé). Le journal est celui des autres réglages (`app_config_history`). Un déclencheur
`private.moteur_reglages_valider()` (modèle : `private.plafond_classes_valider`) refuse : une clé `moteur.%` inconnue,
un poids hors de [0, 100], une table de poids dont tous les poids valent 0, un nom de critère inconnu, un seuil hors de
[0, 1], une table de notes non décroissante ou hors de [0, 1], une plage d'heures hors de [0, 24] ; ces clés ne se
renomment ni ne s'effacent.

| Clé | Défaut | Sens |
| :--- | :--- | :--- |
| `moteur.note_neutre` | `0.5` | Note d'un critère dont la donnée manque |
| `moteur.marge_equivalence` | `0.03` | Écart de score sous lequel deux lignes sont dites équivalentes |
| `moteur.completude_min_conseil` | `0.5` | Part connue du score sous laquelle rien n'est « conseillé » |
| `moteur.semaines_reference` | `["2026-01-12","2026-03-16","2026-07-13","2026-10-26"]` | Les quatre lundis de comparaison des fuseaux |
| `moteur.poids_saisons` | `[0.35,0.05,0.55,0.05]` | Part de l'année de chaque semaine de référence (somme 1) |
| `moteur.horaire.tolerance_minutes` | `120` | Écart à partir duquel deux créneaux n'ont plus rien de commun |
| `moteur.horaire.moments` | `{"matin":[6,12],"apres_midi":[12,18],"soir":[18,23]}` | Heures locales de chaque moment |
| `moteur.niveau.notes_par_ecart` | `[1,0.5,0.15,0]` | Note selon l'écart de niveau déclaré (0, 1, 2, 3 et plus) |
| `moteur.niveau.notes_par_ecart_etape` | `[1,0.8,0.5,0.2,0]` | Note selon l'écart d'étape du programme |
| `moteur.age.notes_par_ecart` | `[1,0.5,0.1,0]` | Note selon l'écart de tranche d'âge |
| `moteur.classes.poids` | `{"horaire":34,"niveau":22,"age":14,"remplissage":10,"langue":10,"enseignant":6,"fratrie_enseignant":4}` | Poids du moteur (a) |
| `moteur.classes.seuil_conseille` | `0.70` | Score à partir duquel une classe peut être conseillée |
| `moteur.classes.horaire_reserve_sous` | `0.25` | Ressemblance d'horaire sous laquelle la classe porte une réserve |
| `moteur.classes.note_sans_enseignant` | `0.3` | Note d'une classe en attente d'enseignant |
| `moteur.classes.ecart_tranches_bloquant` | `2` | Écart de tranche d'âge qui bloque (0 : jamais) |
| `moteur.classes.nuit_enfant` | `[22,6]` | Heures locales de début interdites à un enfant (`[début, fin)` circulaire) |
| `moteur.classes.nuit_adulte` | `[0,4]` | Idem pour un adulte |
| `moteur.enseignants.poids` | `{"disponibilite":30,"charge":20,"continuite":20,"confort_horaire":12,"public_souhaite":10,"fratrie":8}` | Poids du moteur (b), création et réaffectation |
| `moteur.enseignants.poids_remplacement` | `{"charge":100,"continuite":0}` | Poids du moteur (b), après le rang, en remplacement |
| `moteur.enseignants.seuil_conseille` | `0.65` | Seuil du moteur (b) |
| `moteur.enseignants.continuite_jours` | `90` | Fenêtre de « connaît la classe » |
| `moteur.enseignants.continuite_seances` | `4` | Séances tenues qui valent la note 1 |
| `moteur.enseignants.plage_confort` | `[7,22]` | Heures locales confortables pour un enseignant |
| `moteur.semblables.poids` | `{"horaire":50,"niveau":30,"age":20}` | Poids de la ressemblance de deux personnes |
| `moteur.semblables.seuil_semblable` | `0.80` | Ressemblance à partir de laquelle deux profils sont dits semblables |
| `moteur.semblables.taille_evaluation` | `6` | Taille proposée d'un groupe d'évaluation |
| `moteur.regroupement.poids_groupes` | `{"horaire":60,"niveau":40}` | Poids de la ressemblance de deux groupes |
| `moteur.regroupement.seuil_voisin` | `0.60` | Ressemblance à partir de laquelle un groupe est voisin |
| `moteur.regroupement.voisins_max` | `3` | Voisins rendus par groupe |
| `moteur.selection_max` | `200` | Taille maximale d'une sélection groupée |
| `classes.mixite_enfants` | `false` | V11 : classes mixtes pour les enfants (super administrateur seul) |

Réglages existants lus, jamais dupliqués : `groupe.capacite_enfant` (5), `groupe.capacite_adulte` (6),
`groupe.minimum_lancement` (3), `enseignant.classes_max` (3), `remplacement.preferences`.

**Version dans la réponse** : `moteur.version` (le code, `private.moteur_version()`) et `moteur.reglages`
(l'empreinte des réglages en vigueur). Deux réponses de même version et de même empreinte sur les mêmes données sont
identiques. Le journal d'un geste qui suit un conseil garde ces deux valeurs (§8.3).

L'écran Réglages de la direction (`lib/features/admin_configuration_regles`) devra lister ces clés ; tant qu'il ne le
fait pas, elles se changent par `app_config_admin_update`. C'est un écart d'écran, pas un blocage du moteur.

## 7. Contrat d'appel

### 7.1 Les quatre fonctions publiques

Toutes : `LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''`, propriétaire `postgres`, `REVOKE ALL … FROM
PUBLIC, anon, service_role, agent_ro` puis `GRANT EXECUTE … TO authenticated`, garde de capacité en première
instruction, commentaire F86. Elles rendent un `jsonb`.

```sql
public.classes_conseillees(
  p_eleve_id     uuid    DEFAULT NULL,   -- un élève (profil)…
  p_apprenant_id uuid    DEFAULT NULL,   -- …ou un apprenant d'une demande ; exactement un des deux
  p_mode         text    DEFAULT 'placement',  -- 'placement' | 'transfert'
  p_options      jsonb   DEFAULT '{}',   -- {"bandes": ["conseille","possible"], "voeu": {…}}
  p_curseur      text    DEFAULT NULL,
  p_taille       integer DEFAULT 20      -- 1 à 50
) RETURNS jsonb

public.enseignants_conseilles(
  p_classe_id    uuid    DEFAULT NULL,   -- une classe…
  p_session_id   uuid    DEFAULT NULL,   -- …ou une séance (mode remplacement)…
  p_projet       jsonb   DEFAULT NULL,   -- …ou un projet de classe ; exactement un des trois
  p_mode         text    DEFAULT NULL,   -- nul : déduit (séance → remplacement ; classe avec enseignant → reaffectation ; sinon creation)
  p_exiger_disponibilites boolean DEFAULT NULL,
  p_options      jsonb   DEFAULT '{}',
  p_curseur      text    DEFAULT NULL,
  p_taille       integer DEFAULT 20
) RETURNS jsonb

public.profils_semblables(
  p_eleve_id     uuid    DEFAULT NULL,
  p_apprenant_id uuid    DEFAULT NULL,   -- la graine : exactement un des deux, sauf univers 'groupe:<cle>'
  p_action       text    DEFAULT NULL,   -- nul | 'message' | 'placer' | 'evaluer'
  p_univers      text    DEFAULT 'sans_classe',  -- 'sans_classe' | 'tous' | 'classe:<uuid>' | 'groupe:<cle>'
  p_options      jsonb   DEFAULT '{}',   -- {"mixte": false}
  p_curseur      text    DEFAULT NULL,
  p_taille       integer DEFAULT 50      -- 1 à 100
) RETURNS jsonb

public.regroupements_conseilles(
  p_filtres      jsonb   DEFAULT '{}',   -- {"type_public": "enfant", "cote": "femmes", "langue": "francais", "etat": "prete"}
  p_curseur      text    DEFAULT NULL,
  p_taille       integer DEFAULT 20      -- 1 à 50
) RETURNS jsonb
```

Pourquoi quatre et non trois : « les profils qui ressemblent à cette personne » et « tous les groupes à former » n'ont
ni la même entrée, ni la même réponse, ni la même pagination ; une seule fonction à deux formes de réponse serait
ambiguë pour l'écran et pour un agent IA (G4). Les noms proposés par le pilote sont gardés.

`p_options.voeu` de `classes_conseillees` permet de demander « et si la famille voulait tel horaire » sans rien
écrire : `{"creneaux": [{"jour": 1, "heure": 18}], "fuseau": "Europe/Paris"}`. La réponse porte alors
`sujet.voeu.mode = 'simule'`.

### 7.2 Capacités et erreurs

| Fonction | Capacité proposée | Lecture supplémentaire |
| :--- | :--- | :--- |
| `classes_conseillees` | `eleves.placer` | — |
| `enseignants_conseilles` | `classes.affecter_enseignant` ; en mode remplacement `remplacements.designer` | — |
| `profils_semblables` | `eleves.voir`, plus celle de l'action demandée (`communications.ecrire`, `eleves.placer`, `evaluation.organiser`) | — |
| `regroupements_conseilles` | `classes.creer` | — |

La garde est celle de `CONTRAT-V1.md` (une fonction du lot DROITS qui vérifie compte valide et capacité). Tant qu'elle
n'existe pas : `coalesce(public.app_role() = 'admin' AND public.app_account_valid(), false)`, la garde de toutes les
lectures de la direction aujourd'hui. Le super administrateur a toutes les capacités (G2).

Erreurs (toutes nommées, `ERRCODE` entre parenthèses) : `MoteurNonAutorise` (`42501`), `MoteurParametresInvalides`
(`22023` : aucun sujet, deux sujets, taille hors bornes, mode inconnu), `MoteurSujetIntrouvable` (`P0002`),
`MoteurCurseurPerime` (`P0001`). Une liste vide n'est pas une erreur : la réponse a `lignes: []` et `meta.aucun_conseil`.

Les moteurs n'écrivent pas au journal (ils sont `STABLE`) : c'est le geste qui suit qui trace (§8.3).

### 7.3 Appel par un agent IA (G4)

Chaque fonction a sa ligne dans le catalogue des gestes de `CONTRAT-V1`, en lecture seule. L'agent reçoit la même
réponse, noms masqués si `public.agent_identite_masquee()` est vrai. Les codes de raison et leurs valeurs suffisent à
lui faire écrire l'explication : il ne reçoit aucun texte libre à interpréter.

### 7.4 Comment l'écran montre « conseillé » sans masquer le reste

1. **L'ordre du serveur est l'ordre de l'écran.** Aucun tri, aucun filtre, aucun recalcul côté Flutter. L'écran
   affiche `lignes` dans l'ordre reçu.
2. Trois sections dans **une seule liste qui défile avec la page** (`DECISION-DEFILEMENT`), jamais trois onglets :
   « Conseillé » (une marque, pas une couleur seule), « Aussi possible (n) », « Ne convient pas (n) ». Les trois
   titres portent leur compteur de `meta.compte`, même quand la section n'est pas encore chargée. La troisième section
   est repliée par défaut, son titre et son compteur toujours visibles ; un clic la charge.
3. Une ligne conseillée montre ses deux ou trois premières raisons `plus` en clair (« Même horaire », « Même
   niveau », « Dernière place ») ; toute ligne montre ses raisons `moins`, ses réserves et ses blocages. « Pourquoi ? »
   ouvre la liste complète avec la note de chaque critère.
4. Une ligne `possible` se choisit en un geste, comme une ligne conseillée : pas de confirmation en plus, pas de bouton
   grisé. Une ligne à réserve demande une confirmation qui cite la réserve.
5. Une ligne `ne_convient_pas` n'a pas de bouton de choix ; elle dit pourquoi et, quand il existe, le geste qui lève le
   blocage (« Régler le genre de la classe », « Libérer une place »).
6. S'il y a plusieurs conseillés, ils sont présentés à égalité (« 3 classes conviennent autant ») ; s'il n'y en a
   aucun, l'écran le dit avec `meta.aucun_conseil`, et montre `suite`.
7. Les prérequis du sujet (photo, dette, pas encore accepté) s'affichent une fois, en tête, avec leur geste ; ils ne
   grisent aucune ligne.
8. Sur ordinateur : une table (`lib/core/widgets/`, `DECISION-LISTES`), au moins dix lignes visibles à 1440 × 900.

## 8. Mesurer « presque 100 % »

### 8.1 Le jeu de référence

Fichier `supabase/tests/scenarios_moteurs_reference.sql` (ajouté à la liste de `ci.yml`). Chaque cas construit ses
données (aucun nom réel), appelle le moteur, et vérifie : (1) le **rang 1 attendu** ; (2) sa **raison principale** ;
(3) que **toutes** les autres lignes valides sont présentes (`possible`) ; (4) que les lignes bloquées sont présentes
avec **leur code**. Réglages par défaut du §6, sauf mention. Une classe « C » est, sauf mention : enfants, filles,
français, niveau `lecture_lente`, lundi-mercredi-vendredi 18 h Europe/Paris, active avec enseignante, 3 membres de
8 à 10 ans sur 5. L'élève « É » : fille de 8 à 10 ans, français, `lecture_lente`, photo déposée, vœu identique.

| # | Moteur | Entrée | Rang 1 attendu | Raison vérifiée |
| :- | :-: | :--- | :--- | :--- |
| 1 | a | É ; C1 identique ; C2 à 17 h | C1, `conseille` | `HORAIRE_IDENTIQUE` ; C2 `possible` avec `HORAIRE_PROCHE` |
| 2 | a | É ; C1 et C2 identiques, C1 à 4 sur 5, C2 à 2 sur 5 | C1 | `PLACE_DERNIERE` (R2) ; C2 `possible` (écart 0,042), jamais absente |
| 3 | a | É ; C1 pleine (5 sur 5) ; C2 à 17 h | C2 | C1 présente en `ne_convient_pas`, `CLASSE_PLEINE` ; `suite` n'est pas `LIBERER_UNE_PLACE` |
| 4 | a | É ; seule classe : C1 pleine | aucune compatible | `meta.aucun_conseil = AUCUNE_COMPATIBLE`, `suite.code = LIBERER_UNE_PLACE` |
| 5 | a | É ; C1 où sa sœur (enfant, même foyer) est membre ; C2 identique sans elle | C2 | C1 `FRATRIE_MEME_CLASSE`, sans nom dans les valeurs |
| 6 | a | adulte titulaire (femme, compte `guardian`, fiche d'élève `autonomous`) dont la fille est membre de C ; A1 : classe d'adultes, femmes, même horaire | A1 | lue comme élève malgré son rôle ; C est `PUBLIC_DIFFERENT`, sans `FRATRIE_MEME_CLASSE` (la règle vise les enfants) |
| 7 | a | garçon ; C1 filles ; C2 garçons | C2 | C1 `GENRE_INCOMPATIBLE` |
| 8 | a | É ; C1 mixte (enfants), réglage de mixité éteint ; C2 filles à 17 h | C2 | C1 `MIXITE_ENFANTS_FERMEE` |
| 9 | a | cas 8, réglage `classes.mixite_enfants` allumé | C1 (même horaire) | C1 n'est plus bloquée ; « non mixte avant mixte » ne joue qu'à score égal |
| 10 | a | É ; C1 de genre `indetermine` non mixte ; C2 filles à 19 h | C2 | C1 `GENRE_CLASSE_A_REGLER` |
| 11 | a | É de New York, vœu lundi 12 h America/New_York ; C1 lundi 18 h Europe/Paris, 4 sur 5 ; C2 lundi 17 h Europe/London, 2 sur 5 | C1 (même instant que C2 toute l'année ; le remplissage départage) | sur les deux : `HORAIRE_PROCHE` et `HORAIRE_DECALE_SELON_SAISON`, `s_max = 1`, `s_min = 0,5`, `S = 0,95` (une heure d'écart pendant les deux entre-deux) |
| 12 | a | É de Paris ; C1 lundi 18 h Europe/Paris ; C2 lundi 17 h Europe/London | C1 et C2 `conseille` (même instant toute l'année) | les deux `HORAIRE_IDENTIQUE` ; départage par remplissage puis ancienneté |
| 13 | a | É de 5 à 7 ans ; C1 identique mais membres de 11 à 14 ans ; C2 à 17 h, membres de 5 à 7 ans | C2 | C1 `TRANCHE_AGE_TROP_ELOIGNEE` (écart 2) |
| 14 | a | É de 8 à 10 ans ; C1 membres de 11 à 14 ans (écart 1) ; C2 membres de 8 à 10 ans, même horaire | C2 | `AGE_MEME_TRANCHE` contre `AGE_TRANCHE_VOISINE` ; C1 `possible` |
| 15 | a | É ; C1 même horaire, niveau `debut_lettres` (écart 2) ; C2 à 17 h, niveau `lecture_lente` | C2 (0,802 contre 0,784) | le niveau exact à une heure passe devant l'horaire exact à deux crans ; C1 reste `conseille` (dans la marge) |
| 16 | a | É ; C1 même horaire, en anglais ; C2 à 17 h, en français | C2 | C1 `possible` avec la réserve `LANGUE_DIFFERENTE`, jamais `conseille` |
| 17 | a | É ; C1 active avec enseignante ; C2 identique en attente d'enseignant | C1 | `ENSEIGNANT_EN_PLACE` ; C2 `possible`, `EN_ATTENTE_ENSEIGNANT`, jamais bloquée |
| 18 | a | É **sans photo** ; C1 identique | C1, `conseille` | `sujet.prerequis` contient `PHOTO_ENFANT_MANQUANTE`, `placement_possible = false` ; le rang est le même qu'avec photo |
| 19 | a | É acceptée **sans demande d'horaire** ; C1 même niveau ; C2 niveau voisin | C1 | `HORAIRE_INCONNU` neutre sur les deux ; `completude` < 1 |
| 20 | a | apprenante d'une demande (moments `soir`, fuseau Paris, 9 ans, fille) ; C1 18 h ; C2 10 h | C1 | `HORAIRE_PAR_MOMENTS` ; prérequis `PAS_ENCORE_ACCEPTE` |
| 21 | a | enfant de Paris ; seule classe : lundi 23 h Europe/Paris | aucune compatible | `HORAIRE_DE_NUIT` avec l'heure locale |
| 22 | a | É déjà en classe C0, mode `transfert` ; C1 identique | C1 | C0 absente des lignes, rendue dans `sujet.classe_actuelle` |
| 23 | a | É dont le foyer a une dette ouverte ; C1 identique | C1 | prérequis `FAMILLE_EN_DETTE` ; rang inchangé |
| 24 | a | 21 classes compatibles, `p_taille = 20` | page 1 puis page 2 par curseur | `rang` continu de 1 à 21, aucune ligne en double, `meta.compte.total = 21` sur les deux pages |
| 25 | b | classe de filles en attente ; T1 enseignante disponible sur les 3 créneaux, 0 classe ; T2 enseignante disponible sur 3, 2 classes | T1 | `AUCUNE_CLASSE` (charge) |
| 26 | b | même classe ; T1 enseignant (homme) parfait ; T2 enseignante disponible sur 2 créneaux sur 3, `p_exiger_disponibilites = false` | T2 | T1 présent, `GENRE_INCOMPATIBLE` |
| 27 | b | T1 enseignante déjà à 3 classes ; T2 enseignante à 1 classe | T2 | T1 `PLAFOND_CLASSES` (3 sur 3) |
| 28 | b | T1 a une classe lundi 18 h Europe/Paris ; classe cible lundi 17 h Europe/London ; T2 libre | T2 | T1 `CHEVAUCHE_UNE_CLASSE` avec la classe, le jour, l'heure |
| 29 | b | classe en français ; T1 ne déclare que l'anglais ; T2 déclare le français | T2 | T1 `LANGUE_NON_ENSEIGNEE` |
| 30 | b | réaffectation ; T1 a tenu 4 séances de cette classe en remplacement ; T2 jamais ; même charge, mêmes disponibilités | T1 | `CONNAIT_LA_CLASSE` |
| 31 | b | réaffectation : le titulaire actuel | absent des lignes | hors univers ; compteur total = enseignants − 1 |
| 32 | b | remplacement, classe de femmes en français ; T1 homme francophone libre ; T2 femme anglophone libre ; T3 femme francophone occupée | T2 (rang 2) devant T1 (rang 3) | T3 `OCCUPE_A_CETTE_HEURE` ; T1 **non bloqué** (genre souple en remplacement) |
| 33 | b | remplacement ; T1 enseignante déjà à 3 classes, libre à l'heure, femme francophone | T1, rang 1 | le maximum de classes ne s'applique pas à un remplacement |
| 34 | b | classe d'enfants dont un élève a une sœur dans une classe de T1 ; T1 et T2 égales par ailleurs | T2 | T1 `ENSEIGNE_DEJA_A_LA_FRATRIE`, non bloquée |
| 35 | c | 7 filles de même clé | 1 proposition `prete` de 5, 1 `incomplete` de 2 (`manque = 1`) | R3 |
| 36 | c | 6 filles de même clé dont deux sœurs | une proposition `prete` de 5 avec une seule des deux sœurs ; la seconde sœur seule dans une proposition `incomplete` (`manque = 2`) | fratrie dans le paquet : jamais les deux ensemble |
| 37 | c | 2 filles de clé K1 ; 2 filles de clé K2 (même horaire, niveau voisin) | K1 `prete_avec_ecarts` avec les 2 filles de K2 en compléments ; K2 de même avec celles de K1 | voisins à 0,80 ; `NIVEAU_VOISIN` sur chaque complément ; les deux groupes restent distincts |
| 38 | c | une demande lundi 18 h Europe/Paris, une lundi 17 h Europe/London, une lundi 12 h America/New_York | les deux premières dans le même groupe ; la troisième voisine | signature stable ; `HORAIRE_DECALE_SELON_SAISON` sur le voisin |
| 39 | c | 3 filles de même clé, une classe ouverte de même clé à 2 places | `classes_ouvertes_meme_cle` non vide | R2 : placer d'abord, ne pas créer |
| 40 | c | graine É, action `placer` ; un garçon de même horaire et niveau | le garçon en `ne_convient_pas`, `AUTRE_GENRE` | bloc dur de l'action |
| 41 | c | même graine, action `message` | le garçon `conseille` | aucun bloc pour un message ; deux enfants d'un foyer = un destinataire |
| 42 | c | graine É, action `placer`, 9 profils identiques à elle (ressemblance 1) | sélection proposée de 4 (capacité 5 moins la graine) : les 4 demandes les plus anciennes | R11 ; les 5 autres restent `conseille`, hors sélection proposée |
| 43 | a | É ; C1 même horaire, niveau voisin ; C2 à 17 h, niveau identique. D'abord réglages par défaut, puis le poids `horaire` de `moteur.classes.poids` mis à 0 | C1 par défaut (83 contre 77 sur 96) ; **C2** après le changement | le rang 1 change par un seul réglage, sans migration ; l'empreinte `moteur.reglages` a changé |
| 44 | tous | rejouer deux fois n'importe quel cas | réponses identiques octet pour octet, hors `calcule_le` | déterminisme |

Les cas 11 et 12 se vérifient avec les semaines de référence par défaut ; les valeurs exactes de `s_min` et `s_max`
sont calculées dans le scénario à partir de `private.moteur_minutes`, pas écrites en dur.

### 8.2 Les mesures

- **Exactitude au rang 1** sur le jeu de référence = cas dont le rang 1 est celui attendu / cas. **Objectif : 100 %**,
  à chaque exécution de la CI. Un cas rouge bloque la fusion.
- **Présence au rang 3** = cas où le choix attendu est dans les trois premiers. Objectif 100 %.
- **Non-pénalisation** = cas où toutes les lignes valides sont rendues et choisissables. Objectif 100 % ; vérifié dans
  chaque cas par le compte des lignes.
- **En production** (§8.3) : part des placements où la classe choisie était au rang 1, et part au rang 3 ou mieux,
  sur les 50 dernières décisions. Seuils d'alerte : rang 1 sous 85 %, rang 3 sous 97 %. « Presque 100 % » se lit sur
  la seconde mesure : la direction trouve presque toujours son choix dans les trois premiers.

### 8.3 Ce que les gestes doivent écrire pour qu'on puisse mesurer

Le geste qui place un élève (lot GESTES-VIE) **recalcule lui-même** le conseil au moment d'écrire (une fonction privée
du noyau, quelques dizaines de millisecondes) et note au journal du geste : `moteur.version`, `moteur.reglages`, le
`rang`, la `bande` et le `score` de la classe choisie, et l'identifiant du rang 1. Le client n'envoie jamais ces
valeurs (il pourrait se tromper ou mentir). De même pour l'affectation d'un enseignant. Une lecture
`public.moteurs_mesure(p_jours integer)` (direction) rend les deux taux et la liste des décisions hors du rang 3.

### 8.4 Le test de parité moteur et porte

Fichier `supabase/tests/scenarios_moteurs_parite.sql` : sur un jeu de 40 enseignants × 20 classes et de 60 élèves × 20
classes construits pour couvrir chaque contrainte, pour **chaque paire** :

- moteur (b) `compatible` ⇔ `app_private.verifier_affectation_enseignant` ne lève rien (appelé dans un bloc avec
  point de reprise, puis annulé) ;
- moteur (a) `compatible` et prérequis vides ⇔ la porte de placement ne lève rien.

Une divergence est un échec de CI. C'est ce test qui empêche les moteurs et les portes de dériver l'un de l'autre.

### 8.5 La règle de correction

Quand la direction juge un conseil faux :

1. on écrit le cas (entrée, rang 1 attendu, raison) dans le jeu de référence : il est rouge ;
2. on le rend vert en changeant **un réglage** (`app_config`, sans migration), ou, si aucun réglage ne suffit, **une
   règle du serveur** (migration, `private.moteur_version()` incrémentée) ;
3. tous les autres cas restent verts.

**Jamais** : un tri, un filtre, une exception ou un « cas particulier » dans le code Flutter ; jamais une ligne
retirée de la liste pour faire monter une autre. Un écran qui réordonne les lignes est un défaut à corriger, pas une
correction.

## 9. Les pièges

| # | Piège | Ce que fait le moteur |
| :- | :--- | :--- |
| P1 | **Fuseaux** : la classe a son fuseau, la famille le sien, l'enseignant le sien. | Tout est comparé en minutes de semaine UTC (§1.1) ; les heures locales ne servent qu'à l'affichage (`chez_le_sujet`, `creneaux_chez_lui`) et aux plages de nuit et de confort. |
| P2 | **Heure de La Mecque** : le « jour » de l'académie. | `private.jour_academie()` pour « aujourd'hui » (semaine en cours, fenêtre de continuité, ancienneté). Le fuseau de La Mecque n'entre **jamais** dans la comparaison de deux créneaux. |
| P3 | **Changement d'heure** : l'Europe et l'Amérique du Nord ne changent pas le même jour ; l'hémisphère sud est inversé ; `cle_horaire_utc` n'ancre que la semaine en cours, donc l'identifiant d'un regroupement existant change deux fois par an. | Quatre semaines de référence pondérées ; signature stable ; code `HORAIRE_DECALE_SELON_SAISON`. Les lundis de référence sont un réglage : le pilote les avance chaque année (une ligne). Limite : un pays qui change d'heure hors de ces périodes (Maroc pendant le ramadan) n'est pas vu. |
| P4 | **Horaires sur plusieurs jours** (3 séances par semaine par défaut, jusqu'à 7). | La ressemblance compare des **ensembles** de créneaux, dans les deux sens : une classe à 3 créneaux dont 2 conviennent vaut 0,8, pas 0 ni 1. Le passage de minuit et dimanche-lundi sont couverts par la distance circulaire. |
| P5 | **Classes simultanées** : N classes de même clé. | Aucune unicité sur l'horaire ; elles sortent toutes, départagées par le remplissage (R2) puis l'ancienneté ; le moteur (c) signale la classe ouverte de même clé avant de proposer d'en créer une. |
| P6 | **Mixité des enfants**, éteinte par défaut. | D4 : une classe d'enfants mixte est `ne_convient_pas` tant que `classes.mixite_enfants` est faux ; le moteur (c) ne propose jamais un groupe mixte d'enfants sans ce réglage **et** `p_options.mixte`. Adultes : une classe est mixte par réglage explicite de la classe (D1 du 29/10), inchangé. |
| P7 | **Fratrie** : règle dure depuis le 22/11 (« jamais dans la même classe »), qui a remplacé le « autant que possible » du 10/10. | D6 côté classe ; séparation dans les paquets du moteur (c) ; « enseignants différents si possible » reste souple (critères `fratrie_enseignant` et `fratrie`). La règle vise les enfants : elle ne s'applique jamais à un adulte, même parent d'un élève. |
| P8 | **Photo obligatoire** pour placer un enfant (F1). | Prérequis du sujet, hors score : même liste, même rang, `placement_possible = false`. |
| P9 | **Adulte titulaire** : un compte `guardian` avec un `student_profiles` `autonomous` sur lui-même (D5). | Le sujet est le profil, quel que soit son rôle ; `type_public` vient de `student_type`, jamais de `profiles.role`. Il apparaît une fois dans le moteur (c), comme élève. |
| P10 | **Classe « en attente d'enseignant »** (R7). | Valide, choisissable, note 0,3 sur le critère `enseignant` ; jamais bloquée. |
| P11 | **Capacité** : `seuil_max` par classe (6 au plus), défauts 5 enfants et 6 adultes. | Le moteur lit `seuil_max` de la classe (pas le réglage) pour une classe existante, et le réglage du public pour une classe à créer. |
| P12 | **Minimum** (3). | Jamais bloquant pour placer (un élève de plus aide la classe) ; il gouverne les propositions du moteur (c) et le code `SOUS_LE_MINIMUM`. |
| P13 | **Enseignant au maximum de 3 classes**. | E10, dur en création et réaffectation ; **ignoré** en remplacement. La classe réaffectée n'est pas comptée. |
| P14 | **Genre de l'enseignant** (règle du dépôt, vérifiée dans `verifier_affectation_enseignant` et `UX_REVIEW_CLASSE-FORM-1`) : classe d'hommes ou de garçons : un homme ; classe de femmes ou de filles : une femme ; classe mixte : les deux. Aucune exception par âge de l'enfant. En remplacement : préférence, pas filtre (07/11). | E5 dur, sauf mode `remplacement`. |
| P15 | **Langues** : `teacher_profiles.languages` porte des codes de `langues_cours` ; une saisie libre n'égale aucun code. | E7 compare des codes ; une langue hors référentiel ne rend l'enseignant éligible à aucune classe de langue connue, et le code le dit. Ne pas confondre avec `profiles.langue_communication` (langue des messages), que les moteurs ne lisent pas. |
| P16 | **Deux échelles de niveau** : niveau déclaré (5 valeurs) et étape du programme (par version). | L'étape passe d'abord si les deux côtés en ont une de la même version ; sinon le niveau déclaré ; jamais un mélange des deux dans un même écart. |
| P17 | **Pas de date de naissance**, seulement une tranche figée à l'inscription. | L'âge est comparé par tranche ; un enfant qui a changé de tranche sans correction est classé sur l'ancienne. Limite dite au §10. |
| P18 | **Données incohérentes** (tranche adulte et `student_type` mineur ; genre absent). | `student_type` fait foi pour le public ; un signal `DOSSIER_INCOHERENT` s'ajoute aux prérequis ; rien n'est deviné. |
| P19 | **Un élève accepté sans demande d'horaire**. | Critère `horaire` inconnu, neutre ; la complétude baisse ; sous 0,5 rien n'est « conseillé » et la réponse dit `DONNEES_INSUFFISANTES`. |
| P20 | **Égalités de score**. | Arrondi à 4 décimales en `numeric`, puis départage écrit jusqu'à l'identifiant : jamais d'ordre implicite. |

## 10. Ce qui reste hors de portée, et pourquoi

1. **L'optimisation globale** (répartir tous les élèves dans toutes les classes pour le meilleur total). Le moteur
   conseille pour une personne ou propose des paquets gloutons ; il ne résout pas un problème d'affectation
   d'ensemble. Raison : la direction décide élève par élève, les familles ont choisi un horaire, et une solution
   « optimale » qui déplace des élèves déjà placés est contraire à « les élèves déjà inscrits ne sont jamais touchés ».
2. **Les portes d'écriture ne sont pas alignées sur les contraintes dures** (relevé du code, 28/11) :
   `ajouter_eleve_groupe` ne vérifie ni le genre ni le public d'un compte `student` (seulement pour l'adulte
   titulaire), ni la photo, ni la mixité des enfants, ni la tranche d'âge ; `transferer_eleve` et `fusionner_classes`
   ne vérifient pas la fratrie (CORRECTIF-FRATRIE). À fermer dans GESTES-VIE ; le test de parité (§8.4) restera rouge
   tant que ce n'est pas fait.
3. **Deux portes d'affectation d'un enseignant n'ont pas la même exigence** sur les disponibilités déclarées
   (strict pour une classe en attente, simple avertissement à la création à la main). Le moteur suit chaque porte
   (`p_exiger_disponibilites`) ; l'harmonisation est une décision du directeur.
4. **Le vœu d'horaire d'un élève accepté sans demande** n'existe pas en base. Le conseil est alors moins sûr, et le
   dit. Y remédier demande un geste « noter l'horaire souhaité » (hors de ce document).
5. **La préférence de public d'un enseignant** n'est qu'une réponse de candidature, pas une colonne de sa fiche : le
   critère `public_souhaite` est faible (poids 10) et « inconnu » pour un enseignant importé.
6. **L'âge réel** : sans année de naissance (V4, décidée, pas codée), la tranche ne suit pas l'anniversaire.
7. **Les horaires du ramadan** et les pays qui changent d'heure en dehors des périodes habituelles.
8. **La durée et les minutes** : la saisie est à l'heure entière ; deux classes de durées différentes au même début
   sont « même horaire » pour un élève (le chevauchement d'un enseignant, lui, compte les durées).
9. **Le paiement, les absences, le comportement, les signalements** ne sont pas des critères, par choix : un conseil de
   classe ne doit ni révéler ni pénaliser cela. Seule la dette de famille, qui bloque déjà toute demande de classe,
   sort en prérequis.
10. **Les classes d'évaluation** (V3) n'existent pas encore : le moteur (c) sait proposer un groupe à évaluer ; le
    type de classe, sa porte et D9 se branchent quand le lot existe.
11. **Les parents séparés** (F3) : un enfant, un foyer ; la fratrie se lit sur le foyer seul.
12. **La mesure en production** ne dira rien de fiable avant quelques dizaines de décisions réelles.
13. **Trois décisions à confirmer par le directeur**, toutes réglables : la plage de nuit (D8), l'écart de tranches
    bloquant (D7), la langue en réserve plutôt qu'en blocage pour un élève. Et une quatrième, déjà posée le 07/11 et
    toujours ouverte : activer « connaît déjà la classe » dans le remplacement (un poids à changer, aucun code).

## 11. Ordre d'écriture conseillé pour le lot V1-S-MOTEURS

1. Réglages (§6) et leur déclencheur de validation ; `private.moteur_version`, `moteur_reglage`, `moteur_reglages_empreinte`.
2. `private.moteur_minutes` et `moteur_ressemblance_horaire`, avec leurs scénarios (cas 11, 12, 38 d'abord : ce sont
   les plus faciles à rater).
3. `private.moteur_sujet`, `moteur_classes` ; puis `public.classes_conseillees` et les cas 1 à 24.
4. `public.enseignants_conseilles` et les cas 25 à 34 ; le test de parité avec la porte des enseignants.
5. `private.moteur_sujets_sans_classe`, `public.profils_semblables`, `public.regroupements_conseilles`,
   `private.moteur_groupe_membres` et les cas 35 à 42.
6. Cas 43 et 44, mesure des temps à 5 000 élèves, 500 classes, 200 enseignants (sorties collées dans le rapport), index.
7. `public.moteurs_mesure` quand le journal des gestes existe (lot GESTES-VIE).
