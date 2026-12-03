# GESTION DES ÉLÈVES : les classes vitrines, le choix de la famille (V2-VITRINE)

Directeur, 29/11/2026 : « Pour les classes, on a créé la fonction qui permet d'affecter un élève à une classe par un
clic. On doit la garder et la perfectionner. Mais ce qu'on doit faire en premier sans l'oublier, c'est les classes
vitrines. Les familles qui choisissent elles-mêmes leur classe en fonction de leur créneau. […] Il faut faire en
sorte que le moteur de suggestion soit réutilisable pour qu'on puisse après proposer des classes très pertinentes
pour les familles lorsqu'elles devront choisir. » (V12 de `DECISIONS-ARBITREES-2026-11-28.md`.)

Ce document est une conception, pas du code. Il s'appuie sur `DECISION-OFFRES-GROUPES-2026-10-09.md` (la vitrine, la
demande, le regroupement), `DECISION-CLASSES-SIMULTANEES-2026-10-10.md` (N classes parallèles, R2, R11, R16, R20),
`MOTEURS.md` (le moteur et ses contraintes), `CONTRAT-V1.md` (`private.ge_placement_refus`, `placer_eleve`) et
`docs/current/pedagogie/STRATEGIE-FORMATION-DES-CLASSES.md` (les décisions F1 à F16 du 12/11, sur délégation).

## 0. Ce qui est faux, inconnu ou non prouvé (à lire d'abord)

1. **Rien de V2-VITRINE n'est codé.** Aucune fonction, aucun écran décrit au §3 et au §6 n'existe.
2. **La vitrine actuelle n'a jamais servi.** Production, relevé du 29/11 (lecture seule) : `offres_horaires` = 1 ligne,
   en brouillon (enfant, poular, lundi-mardi-mercredi 18 h Paris), **0 publiée** ; `demandes_horaires_famille` = 0 ;
   `intentions_horaire` = 0 ; `demandes_creneau_personnalise` = 0 ; aucune classe n'a `offre_id`. La chaîne
   « offre, demande, regroupement, Créer la classe » n'a donc **jamais été prouvée par un vrai passage**, seulement par
   des scénarios SQL. Le premier vrai passage sera la preuve du directeur, pas un test vert.
3. **Le moteur dont dépend ce lot n'est pas en production.** `classes_conseillees`, `private.ge_placement_refus` et
   `private.moteur_*` n'existent pas dans la base de production (vérifié le 29/11). Le code est sur les branches
   `claude/student-management-redesign-c8uhaq-s-moteurs` et `…-s-placement`, pas dans `origin/main`. V2-VITRINE ne peut
   pas être installé avant eux.
4. **Les poids du moteur sont des hypothèses** (`MOTEURS.md` §0.2) : la production a 5 membres de classes. « Très
   pertinent » ne sera mesurable qu'après quelques dizaines de choix réels (§5, VT-12).
5. **Le relevé de classes a bougé sans explication dans mes sources.** Les décisions du 28-29/11 parlent de 23 classes
   actives dont 15 au genre « à régler » ; la base du 29/11 montre 4 classes ouvertes (2 d'adultes mixtes, 2 d'enfants
   garçons à 0 et 1 membre) et 19 classes fermées (`ended_at` posé). Je ne sais pas qui les a fermées
   ni quand. Les chiffres du §1 sont ceux de la base, pas ceux des documents.
6. **La zone `lib/features/parcours_offres` était « interdite K-64 »** (`DECISION-OFFRES-GROUPES` §5, 09/10). Je n'ai
   pas pu vérifier que cette réserve est levée : le lot écran doit lire `.claude/hooks/garde.py` avant de coder.
7. **La photo de l'enfant est le vrai verrou du placement** : 13 enfants sur 13 n'en ont pas (F1 bis). Tant que les
   familles n'ont pas déposé la photo, aucun enfant ne peut être placé. L'écran de la famille doit donc la demander
   avant le reste ; sinon la vitrine promet ce que la porte refuse.
8. **L'argent n'est pas arbitré** (A1 à A7 de la stratégie). Le placement dans une classe lance le premier paiement
   (déclencheurs de `groupe_membres`). Aucune promesse de prix ni d'essai dans la vitrine.
9. Les mots des cartes (§2) sont des propositions : ils passent par la compétence `mots-rewayah` à l'écriture de
   l'écran.

## 1. Ce qui existe, ce qui manque

### 1.1 Serveur, sur `origin/main` (et en production sauf mention)

| Morceau | Fichier / fonction | État réel |
| :--- | :--- | :--- |
| Offre (créneau vitrine, sans enseignant) | table `offres_horaires` (`0043_offres_horaires_et_intentions.sql`) : `type_public`, `langue_code`, `jours[]`, **une** `heure_locale`, `fuseau_iana`, `duree_minutes`, `programme_niveau_id`, `etat` | **Ni genre, ni tranche d'âge, ni lien à une classe.** `groupes.offre_id` existe, jamais renseigné |
| Publier, retirer, créer (direction) | `creer_offre_horaire`, `publier_offre_horaire`, `retirer_offre_horaire`, `offres_admin` | En place. Seule la direction publie (09/10) |
| Offres pour un apprenant | `public.offres_compatibles(p_membre_id, p_fuseau_vue)` | Filtre **égalité** sur public, langue, niveau ; **aucun classement**, ordre = public, heure, langue ; **ni genre ni âge** ; ne rend que des offres, **jamais une classe qui a une place** |
| Heure chez la famille, hiver et été | `public.apercu_offre_horaire(p_offre_id, p_fuseau)` (`20261123943100`, `20261130988000` : heure de La Mecque) | En place |
| Choisir une offre | `public.choisir_offre_horaire(p_membre_id, p_offre_id, p_fuseau_vue)` | Écrit une `intentions_horaire` et une ligne de `demandes_horaires_famille` (source `offre`). Rejoue `offres_compatibles`. Garde F86 (tuteur ou élève) |
| Créneau personnalisé | `demander_creneau_personnalise(uuid, text, smallint[], smallint)`, `etat_creneau_personnalise`, `retirer_creneau_personnalise` | En place, **sans écran** (relevé du 13/11) ; jour et heure obligatoires côté serveur (F86) ; s'ouvre au quota (5 enfants, 6 adultes, `app_config`) |
| Demande | table `demandes_horaires_famille` : états `envoyee`, `classe_validee`, `enseignant_affecte`, `refusee`, `retiree` ; **une seule vivante par élève** (index `…_eleve_active`) | En place, vide |
| Suivi par la famille | `mes_demandes_horaires`, `suivi_attente_foyer`, `lib/core/offres/frise_demandes_supabase.dart`, `lib/features/attente_classe/` | Livré (suivi de l'attente) ; barre « comme une livraison » (R20) |
| Regroupement | `regroupements_c11bis_admin()`, `regroupements_demandes_horaires_admin()` | Clé = public, côté, langue, instant UTC, niveau. Remplacé à terme par `regroupements_conseilles` (`MOTEURS.md` §5) |
| « Créer la classe » | `creer_classe_depuis_regroupement(uuid, uuid, text)` | En place ; geste de la direction, refusé sous le maximum ; les demandeurs sont intégrés (09/10 §3) |
| Publier une classe depuis une offre | `publier_groupe_depuis_offre(p_offre_id, p_teacher_profile_id, p_libelle, p_eleve_ids)` | En place, direction seulement |
| Notifications d'étapes | `0066_offres_transition_notifications.sql`, `20261011092243_c20_demande_timeline_events.sql` | En place |

### 1.2 Écrans, sur `origin/main`

| Morceau | Fichier | État |
| :--- | :--- | :--- |
| Choix de la famille | `lib/features/parcours_offres/parcours_offres_page.dart` (1089 lignes ; dernière question `_Question.offres`), `bloc_parcours.dart`, `libelles_parcours.dart` ; service `lib/core/offres/service_offres.dart` (`offresCompatibles`, `choisirOffre`) | Existe, jamais utilisé. Route `app_router.dart:1456`. Montre des **offres** dans l'ordre du serveur |
| Carte d'accueil de la famille | `lib/features/accueil_famille/carte_horaire.dart` | Existe |
| Administration des offres | `lib/features/admin_offres/` ; route `Routes.adminOperationsOffres` | Existe |
| Regroupements, « Créer la classe » | `lib/features/admin_regroupements/`, `lib/core/offres/port_regroupements_admin.dart` | Existe |
| Suivi de l'attente, famille | `lib/features/attente_classe/suivi_attente_page.dart`, `frise_attente.dart` | Livré |
| Horloge hiver et été | `lib/core/tc_horloge/apercu_offre.dart` | Livré |

### 1.3 Ce qui manque (la liste du lot)

1. **La famille ne voit aucune classe réelle.** Seules des offres. Une classe ouverte avec une place (4 aujourd'hui)
   n'est proposée à personne.
2. **Aucun classement** : la liste n'est pas rangée selon le créneau de la famille, alors que c'est la demande du
   directeur.
3. **Aucun filtre de genre ni d'âge** côté famille.
4. **Aucune fonction « famille » du moteur** : le moteur (`MOTEURS.md` §7.2) est réservé à la direction.
5. **Aucun écran pour « aucune ne me convient »** (le créneau personnalisé n'a pas d'écran).
6. **Aucun lien entre le choix de la famille et le placement en un clic** de la direction.
7. **`offre_id` des classes jamais posé** : on ne sait pas rattacher une classe à son créneau vitrine.
8. **Aucun suivi de la qualité** : on n'enregistre ni le rang de la carte choisie ni ce qui a été vu.

## 2. Le parcours de la famille

Un seul écran « Choisir la classe » (tuteur pour un enfant, élève adulte pour lui-même), **à la place** du dernier pas de
`ParcoursOffresPage` et de la carte de `carte_horaire.dart` : la nouvelle page remplace l'ancienne dans la même PR et
redirige son adresse (G3 bis). Un enfant de 6 à 9 ans ne le voit jamais (charte, arbitrages 99 et 106).

1. **Quand.** Pour un élève officiel (accepté) sans classe. Un candidat pas encore accepté n'y entre pas (VT-3).
2. **Ses heures d'abord.** Si le serveur ne connaît aucun vœu de cet élève (ni demande vivante, ni disponibilités, ni
   moments), la première question est « Quels jours et à quelle heure ? » (jours, heures chez soi, fuseau confirmé).
   Sinon, l'écran les rappelle et propose de les changer ; changer ne coûte rien (c'est le vœu simulé du moteur,
   `p_voeu`, rien n'est écrit).
3. **Les cartes, rangées par le moteur.** Une carte = **un créneau**, jamais une classe (VT-2). Elle montre : les jours
   et l'heure **chez la famille**, avec la mention hiver et été quand ils diffèrent (`apercu_offre`) ; la durée ; la
   langue ; « Classe de filles », « Classe de garçons », « Classe de femmes », « Classe d'hommes » ; le titre public de
   l'enseignant quand il y en a un (C-05 : « sayyida », « ustadh », jamais le nom) ; et **un état en mots** :
   - « Une place vous attend » : une classe ouverte, avec enseignant, a de la place à ce créneau ;
   - « Ouvre bientôt » : le minimum de demandes est atteint, la direction crée la classe ;
   - « En formation » : le créneau est publié, il attend d'autres familles.
   Les raisons rangées par le moteur sont dites en une ligne chacune, deux au plus, sans chiffre : « Les jours et l'heure
   que vous avez donnés », « Une heure plus tôt que votre demande », « Adaptée au niveau de [prénom] ». La première carte
   porte « Nous vous conseillons » seulement si le serveur dit `conseille` ; s'il y en a plusieurs elles sont à égalité.
4. **Choisir.** Un seul geste : « Choisir ce créneau ». Pas de bouton grisé : le bouton dit ce qui manque (photo de
   l'enfant, dette de la famille, compte à valider) ; l'écran le dit **une fois, en tête**, avec son geste.
5. **Être prévenue.** Après le choix, la famille voit la barre de suivi existante (R20) : « Demande envoyée » puis
   « Classe validée », « Enseignant affecté », « Début des cours : date et heure chez vous ». Notification et suivi à
   chaque étape (`DECISION-OFFRES` §4). Un refus dit le motif en clair et rouvre l'écran avec de nouvelles cartes.
6. **Aucune carte ne convient.** Un lien discret sous la liste : « Aucun de ces créneaux ne me convient ». Il ouvre
   la demande de créneau personnalisé : **jours et heure obligatoires**, notice « il ne s'ouvrira que si d'autres
   familles le choisissent et remplissent la classe », sans compte ni nombre. Le serveur place le vœu dans le
   regroupement ; la famille suit son état (`etat_creneau_personnalise`).
7. **Rien à afficher.** Si le serveur ne rend aucune carte (aucune offre publiée, tout est bloqué pour cet élève), l'écran
   dit « Les créneaux ouvrent bientôt », garde le lien du point 6 et ne montre ni compteur ni liste vide muette. C'est
   l'état de la production le 29/11 (0 offre publiée).
8. **Les cinq états de l'écran** : chargement (squelette), contenu, vide, erreur avec « Réessayer », hors ligne (cartes
   déjà lues, choix désactivé et dit). 320 px, texte ×2, arabe de droite à gauche, 1280 et 1440 sur ordinateur
   (jamais une colonne de téléphone étirée), la page défile, une seule barre de défilement.

**Ce que la famille ne voit jamais** (`DECISION-OFFRES` §4, R11, R16, F3) : un autre enfant ou une autre famille, un
effectif, un nombre de demandeurs, le nombre de classes parallèles, son rang d'attente, un nom d'enseignant, un
signalement, un motif d'absence, une donnée d'argent, la raison exacte pour laquelle un créneau n'est pas montré.

## 3. Réutiliser le moteur côté famille

### 3.1 Le principe : un cœur, deux portes

`MOTEURS.md` §7 donne à la direction `public.classes_conseillees`. Le lot extrait de son corps **un cœur privé** et le
fait servir deux portes :

```
private.moteur_classer(p_sujet uuid, p_voeu jsonb, p_options jsonb) RETURNS TABLE (…toutes les colonnes internes…)
        ├── public.classes_conseillees(…)    direction : garde de capacité, projection complète (blocages, raisons, notes)
        └── public.vitrine_pour_eleve(…)     famille   : garde de tuteur ou d'élève, projection en liste blanche
```

Le cœur est `STABLE`, sans écriture ni verrou, et rend pour chaque candidat : `bande`, `score`, `completude`,
`blocages`, `reserves`, `raisons` (codes et valeurs de classement), les champs de la classe, **et rien d'autre**. Il
ne connaît ni l'appelant ni l'écran : c'est le seul endroit des règles (P7 de `MOTEURS.md`). Un poids corrigé pour la
direction corrige la famille, et réciproquement : « très pertinent » se règle une fois.

### 3.2 Les candidats : deux sortes, un seul classement

Le moteur de la direction ne range que des classes (`private.moteur_classes()`). La vitrine ajoute une seconde sorte,
**le créneau publié** (`private.moteur_offres()`, une ligne par offre publiée), pour que la famille voie les deux
dans une seule liste :

| | Sorte `classe` (une classe ouverte) | Sorte `creneau` (une offre publiée) |
| :--- | :--- | :--- |
| Univers | `groupes` ouvertes, **avec place** (`effectif < seuil_max`), état `active` | `offres_horaires` `etat = 'publiee'` |
| Contraintes dures | D1 à D9 de `MOTEURS.md` §3.3, inchangées | D1 (public) ; langue (VT-5) ; D8 (nuit) ; genre et tranche : **sans objet** (l'offre n'en a pas ; le regroupement sépare plus tard) |
| Critères souples | les sept de `MOTEURS.md` §3.4 | `horaire` (34) et `niveau` (22 si `programme_niveau_id`), les autres `sans_objet` : la formule du §1.2 renormalise |
| Départage | `MOTEURS.md` §3.5 | après les classes de même score |

Le moteur ne fabrique pas la déduplication : une **carte** est un groupe de candidats de même signature
(`private.moteur_minutes` des quatre semaines, public, langue). Pour une carte :
- s'il existe au moins une classe de la sorte `classe` qui a une place et qui n'est pas bloquée pour cet élève : l'état
  est « Une place vous attend », la carte **représente la meilleure** de ces classes (R2 du 10/10 : la plus proche de
  son plafond, puis `MOTEURS.md` §3.5) et le choix la vise ;
- sinon, si l'offre existe : « Ouvre bientôt » ou « En formation » selon que `regroupement ≥ minimum`
  (`groupe.minimum_lancement`), le choix vise le créneau ;
- sinon la carte n'existe pas.

Les classes parallèles (R1, R16) restent invisibles : la famille voit « un créneau », le moteur choisit la classe.
La **dernière place** n'est jamais un nombre : si deux familles cliquent ensemble, le verrou du §3.4 en sert une et
renvoie l'autre sur des cartes à jour (VT-1).

### 3.3 La fonction publique

```sql
public.vitrine_pour_eleve(
  p_eleve_id uuid,                    -- le profil de l'élève
  p_fuseau   text    DEFAULT NULL,    -- fuseau d'affichage confirmé ; sinon celui du foyer
  p_voeu     jsonb   DEFAULT NULL,    -- {"creneaux":[{"jour":1,"heure":18}],"fuseau":"Europe/Paris"} ; rien n'est écrit
  p_curseur  text    DEFAULT NULL,
  p_taille   integer DEFAULT 12       -- 1 à 24
) RETURNS jsonb
```

`LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''`, propriétaire `postgres`, `REVOKE ALL … FROM PUBLIC,
anon, service_role, agent_ro`, `GRANT EXECUTE … TO authenticated`, commentaire F86.

**Garde (première instruction, modèle de `choisir_offre_horaire`)** : `app_account_valid()` et rôle `guardian` ou
`student`, puis `peut_decrire_apprenant(p_eleve_id)`. Sinon `VitrineNonAutorisee` (`42501`). Un enfant (`minor`)
n'appelle jamais lui-même : le tuteur appelle pour lui. Un agent IA n'a pas cette fonction (G4) : il passe par
`classes_conseillees`, réservée à la direction.

**Projection en liste blanche.** La fonction construit la réponse avec `jsonb_build_object` à clés écrites une à une, jamais
`to_jsonb(ligne)` : une colonne ajoutée plus tard au cœur ne peut pas fuir. Forme :

```json
{
  "version": 1,
  "sujet": {"prenom": "…", "type_public": "enfant", "fuseau": "Europe/Paris",
            "voeu": {"mode": "demande"|"disponibilites"|"moments"|"simule"|"inconnu", "creneaux": [{"jour":1,"heure":18}]},
            "prerequis": [{"code": "PHOTO_ENFANT_MANQUANTE"}, {"code": "FAMILLE_EN_DETTE"}]},
  "cartes": [{
    "carte": "k3f9…",                 -- jeton opaque (md5 de la signature), jamais un identifiant de classe ni d'offre
    "etat": "place" | "ouvre_bientot" | "en_formation",
    "conseillee": true,
    "creneaux": [{"jour":1,"heure":18,"minute":0,"duree":60,"varie_selon_saison":false}],
    "langue": "francais", "cote": "femmes",
    "enseignant": {"titre_public": "sayyida"} ,   -- seulement pour l'état « place »
    "raisons": [{"code":"HORAIRE_IDENTIQUE","sens":"plus"}]   -- au plus 2 ; sans valeurs chiffrées
  }],
  "suite": {"code": "VOEU_PERSONNALISE_POSSIBLE" | "AUCUN_CRENEAU_PUBLIE"},
  "page": {"taille": 12, "curseur_suivant": "…", "fin": true}
}
```

**Ce que la projection retire** (test négatif obligatoire, §6) : `blocages` et `reserves` (une carte bloquée n'est pas
rendue, sans compteur : le nombre de cartes cachées dirait ce qui existe pour d'autres) ; `score`, `completude`, `rang`,
`poids`, `apport` ; `effectif`, `places`, `capacite`, `cohortes_membres`, `niveaux_membres`, `foyers_enfants` ;
`classe_id`, `offre_id`, `numero`, `teacher_id`, nom ou prénom d'enseignant ; les valeurs des raisons (écarts en
minutes, niveaux des autres) ; les codes qui parlent des autres (`FRATRIE_MEME_CLASSE`, `PLACE_DERNIERE`,
`SOUS_LE_MINIMUM`, `TRANCHE_AGE_TROP_ELOIGNEE`, `MEME_ENSEIGNANT_QUE_LA_FRATRIE`). Une liste fermée de codes de raison
autorisés vit dans le cœur (`private.vitrine_raisons_permises`) : tout code hors liste est supprimé, pas affiché.

**Les contraintes de la famille sont celles du serveur, jamais de l'écran** : genre (D2, D3), public (D1), mixité des
enfants (D4, réglage éteint), âge (D7), fratrie (D6, silencieuse : une classe qui contiendrait un frère ou une sœur n'est
pas proposée et la fonction ne dit pas pourquoi), place (D5), langue (VT-5), nuit (D8), photo (prérequis, pas un filtre).
La photo reste un **prérequis du sujet** : les cartes sont montrées, le choix l'exige (§2.4).

**Ordre** : celui du moteur (`MOTEURS.md` §1.4) ; l'écran n'ordonne, ne filtre, ne recalcule rien (P8). La liste est
calculée entière (au plus quelques dizaines de créneaux) et paginée par curseur à l'empreinte des réglages (le curseur
périmé lève `VitrineCurseurPerime`).

### 3.4 Le choix : une seule porte d'écriture

```sql
public.choisir_carte_vitrine(
  p_eleve_id uuid, p_carte text, p_fuseau text, p_cle uuid
) RETURNS jsonb   -- {"ok":true,"code":"demande_envoyee"|"place_prise", …} ou {"ok":false,"code":"…"}
```

Elle **recalcule** au moment du clic (le jeton `p_carte` n'est qu'un pointeur), prend les verrous dans l'ordre de
`DECISION-CLASSES-SIMULTANEES` R8 (foyer, élève, clé de regroupement, classe), contrôle par `private.ge_placement_refus`
(§4) et la dette de famille, puis écrit **une** ligne : la demande, avec la classe visée si la carte est « place ».
Idempotente par `p_cle`. Elle remplace `choisir_offre_horaire`, qui reste une enveloppe de même signature (appelle le
même cœur) jusqu'au lot V1-MENAGE ; `offres_compatibles` n'est plus appelée par aucun écran.

### 3.5 Ce que le cœur doit prévoir dès maintenant

1. Le champ `sorte` (`classe` ou `creneau`) et la `carte` (signature) sortent du cœur, même pour la direction : la
   direction pourra un jour voir ses cartes comme la famille.
2. Les raisons portent un champ `public` (vrai/faux) : la famille ne reçoit que `public = true`.
3. Le cœur accepte un sujet **simulé** (`p_voeu`) : c'est ce qui permet « et si je voulais mercredi 20 h ? » sans écrire.
4. Le cœur n'a aucun `RAISE` dépendant de l'appelant : les erreurs de garde sont dans les deux portes.

## 4. Le lien avec le placement en un clic de la direction

Le directeur veut **garder** le placement en un clic et le perfectionner. Il ne change pas ; il devient la seconde moitié
du choix de la famille.

| Point | Direction (V1-S-PLACEMENT, déjà conçu) | Famille (V2-VITRINE) |
| :--- | :--- | :--- |
| Moteur | `classes_conseillees` → `private.moteur_classer` | `vitrine_pour_eleve` → **le même** `private.moteur_classer` |
| Porte d'écriture | `placer_eleve(p_eleve, p_classe, p_motif, p_cle)` | `choisir_carte_vitrine` écrit une demande ; **l'acceptation appelle `placer_eleve`** |
| Règles dures | `private.ge_placement_refus(p_eleve, p_classe)`, refus nommé (`classe_pleine`, `genre_incompatible`, `fratrie_meme_classe`, `photo_manquante`, …) | la même fonction, relue **au clic** puis **à l'acceptation** |
| Parité | test de parité moteur ↔ porte (`MOTEURS.md` §8.4) | le même test couvre la projection famille : tout candidat rendu par la famille doit avoir `ge_placement_refus = []` |

Déroulé d'un choix sur une classe réelle (carte « Une place vous attend ») :

1. La famille choisit. `choisir_carte_vitrine` écrit une demande `source = 'classe'`, `groupe_souhaite_id = <classe
   retenue par le moteur>` (nouvelle colonne, §6 VT-S1), état `envoyee`. La famille voit « Demande envoyée ».
2. La direction voit la demande dans **Inscriptions / regroupements** (la page existante, G3 bis : pas de page nouvelle)
   avec la classe **déjà sélectionnée** et un bouton « Placer ». Un clic = `placer_eleve` avec le motif « choix de la
   famille ». La demande passe à `classe_validee` (puis `enseignant_affecte`), la famille est prévenue.
3. Si `ge_placement_refus` refuse à ce moment (classe remplie entre-temps, genre réglé autrement), la direction voit le
   refus nommé et **les autres lignes du moteur** ; la demande reste `envoyee`, la famille est prévenue en clair
   (« cette classe vient de se remplir ») et l'écran famille rouvre de nouvelles cartes.
4. Réglage `vitrine.placement_direct_famille` (faux par défaut, super administrateur) : vrai, l'étape 2 est faite par le
   serveur au clic (même `placer_eleve`, origine « famille » au journal). Le bouton de la direction devient un simple
   contrôle. On ne l'allume que sur décision du directeur (VT-1).

Sur un **créneau sans classe** (« Ouvre bientôt », « En formation »), rien ne change : la demande va au regroupement
(`regroupements_conseilles`), la direction presse « Créer la classe » (`creer_classe_depuis_regroupement`), les
demandeurs sont intégrés (09/10) **par le même `placer_eleve`**, chacun avec sa propre contrainte (un élève bloqué par la
fratrie ou la photo reste « en attente », les autres entrent : un refus n'annule pas les autres, comme
`accepter_et_placer`).

## 5. Les décisions restantes, chacune avec une recommandation ferme

Le directeur a dit le 29/11 de choisir ; elles sont donc **retenues telles quelles** tant qu'il ne les corrige pas
(consigne du 29/11). Une décision d'argent n'est pas dans cette liste (A1 à A7 restent à lui).

| N° | Question | Décision recommandée | Raison |
| :--- | :--- | :--- | :--- |
| VT-1 | Choisir une classe réelle : la famille est-elle placée **tout de suite** ou demande-t-elle ? | **Elle demande ; la direction place d'un clic** (§4). Réglage `vitrine.placement_direct_famille`, éteint, à allumer après 10 placements réels sans erreur | Le placement lance le premier paiement (argent non arbitré), l'élève peut avoir à passer l'évaluation d'entrée (F7), la photo manque pour 13 enfants sur 13, et le directeur a dit « un clic » pour la direction. Une demande se répare, un placement se défait mal |
| VT-2 | Une carte = une classe ou un créneau ? | **Un créneau** ; le moteur choisit la classe parallèle derrière | R1 et R16 du 10/10 : la famille ne voit jamais le nombre de classes parallèles ; deux cartes identiques pour deux classes jumelles seraient un bruit sans valeur |
| VT-3 | Un candidat pas encore accepté voit-il la vitrine ? | **Non** en V2. Il voit ses heures déjà données (moments) ; la direction les lit dans « Accepter et placer » (`p_placements` pré-rempli par `classes_conseillees` en mode apprenant). Après l'acceptation, l'élève voit la vitrine | « Les personnes pas encore acceptées sortent de la liste officielle » (28/11) ; une vitrine avant l'acceptation créerait une demande de classe d'une personne qui n'est pas élève |
| VT-4 | Que dit une carte sur les places ? | **Trois états en mots, jamais un nombre** : « Une place vous attend », « Ouvre bientôt », « En formation ». Pas de « dernière place », pas de « 3 inscrits » | F3 du 12/11 : un chiffre bas décourage, un chiffre inventé trompe ; R11 du 10/10 |
| VT-5 | La langue d'une classe différente de celle de l'élève ? | **La famille ne voit que sa langue de cours** (comme `offres_compatibles` aujourd'hui). La « réserve » de `MOTEURS.md` §3.4 reste pour la direction | Une famille ne choisit pas un cours qu'elle ne peut pas suivre ; la direction, elle, peut vouloir déroger |
| VT-6 | Les contraintes dures sont cachées ou montrées à la famille ? | **Cachées, sans compteur ni motif** : la carte bloquée n'existe pas pour elle. La direction, elle, voit tout (P2 de `MOTEURS.md`). Exception : les prérequis du sujet (photo, dette) sont dits | Montrer « bloquée par la fratrie » révélerait un autre enfant ; montrer le nombre de cartes cachées dirait ce qui existe pour d'autres |
| VT-7 | Les heures de nuit (D8) ? | **Le moteur décide** (plage `moteur.classes.nuit_enfant`, arbitrée le 29/11) : pas de carte à 2 h du matin pour un enfant. La stratégie du 12/11 (D8 : « classer plus bas, ne pas interdire ») est **écartée** parce que M3 du 29/11 est plus récent. Si le directeur veut laisser décider la famille : régler la plage à `[0,0]`, sans code | Une seule règle de nuit pour la direction et la famille |
| VT-8 | Vœux de rechange (F6 : « cochez deux autres ») ? | **Reporté** après le premier passage réel. En V2 : un choix, plus « aucun ne me convient » | Une seule demande vivante par élève (index `…_eleve_active`) ; en ajouter exige de toucher le regroupement. À rouvrir si le délai de formation dépasse 14 jours |
| VT-9 | « Créneau proposé » visible des autres familles dès 2 demandes (F8, D6) ? | **Reporté** avec VT-8 | Même raison ; et c'est une donnée sur d'autres familles |
| VT-10 | La famille voit-elle une carte « Ouvre bientôt » alors qu'aucune classe n'existe ? | **Oui**, état calculé par le serveur (`regroupement ≥ groupe.minimum_lancement`), jamais saisi | F3 bis ; c'est la promesse « ouverte quand le minimum est atteint » (09/10 §2) |
| VT-11 | Qui alimente la vitrine, puisqu'elle est vide ? | **La direction, depuis ses créneaux personnalisés populaires** (§6 VT-D) : l'écran des offres propose « publier ce créneau » pour tout vœu personnalisé repris par au moins 2 familles. Tant qu'aucune offre n'est publiée, la production affiche « Les créneaux ouvrent bientôt » et le lien du point 6 | La stratégie F5 (publier selon les enseignants et les prières) est un autre lot (FC-3) ; ici on ne publie que ce que des familles ont demandé |
| VT-12 | Mesurer « très pertinent » ? | **Chaque choix écrit au journal** : rang et bande de la carte choisie, nombre de cartes `conseille`, `moteur.version`, empreinte des réglages. Mesure : part des choix portés par une carte `conseille` ; objectif visé 80 % après 30 choix, **annoncé comme non prouvé tant qu'il y en a moins** | `MOTEURS.md` §8.3 ; sans cela on ne saura jamais si le moteur aide la famille |
| VT-13 | Une nouvelle page ou la page existante ? | **La page existante** : le dernier pas de `ParcoursOffresPage` devient « Choisir la classe », la carte d'accueil y mène, l'ancienne liste d'offres disparaît dans la même PR (G3 bis) | « Pourquoi vous créez une surcouche ? » (directeur, 29/11) |
| VT-14 | Fratrie : deux enfants du foyer ont des créneaux qui se chevauchent ? | **Non bloquant** ; le moteur range d'abord les créneaux qui ne chevauchent pas ceux du frère ou de la sœur déjà placé (`fratrie_enseignant` pour les classes, signature horaire pour les créneaux). Jamais dit comme « votre frère » dans une carte | F11 bis (PROPOSÉ) devient décision ; reste interne |

## 6. Les lots

Ordre : **VT-S1, puis VT-F et VT-D en parallèle** (zones séparées : `supabase/**`, `lib/features/parcours_offres` +
`lib/core/offres`, `lib/features/admin_regroupements`). Chaque lot : une PR, ouverte par l'agent, fusionnée par le pilote.
**Aucun lot ne démarre tant que V1-S-MOTEURS et V1-S-PLACEMENT ne sont pas fusionnés et installés** (§0.3).
La preuve d'un lot est celle du directeur en production.

### VT-S1 : serveur

À faire : extraire `private.moteur_classer` ; ajouter `private.moteur_offres()` et la déduplication en cartes ; écrire
`public.vitrine_pour_eleve` (liste blanche) et `public.choisir_carte_vitrine` ; ajouter à `demandes_horaires_famille`
la colonne `groupe_souhaite_id uuid REFERENCES groupes(id)` et étendre la contrainte `source` à `'classe'` (qui exige
`groupe_souhaite_id`, comme `'offre'` exige `offre_id`) ; réglages `vitrine.placement_direct_famille` (faux),
`vitrine.cartes_max` (24) dans `app_config` avec leur validation ; journal du choix (VT-12) ; enveloppe de
`choisir_offre_horaire` ; mêmes verrous que `placer_eleve` ; poser `groupes.offre_id` quand la création vient d'une offre.

**Fini quand** (un scénario SQL nommé pour chacun, rejoués sur la pile locale `tool/e2e/` et listés dans `ci.yml`) :
1. **Cloisonnement négatif** : deux familles A et B ; A appelle `vitrine_pour_eleve` pour l'élève de B → `42501`. A pour son
   enfant : aucune clé de la réponse hors de la liste blanche (le scénario compare la liste des clés, récursivement, à
   une liste écrite en dur) ; aucun identifiant de classe ni d'offre, aucun nombre d'inscrits.
2. Genre : une fille ne reçoit aucune carte de classe d'hommes ou de garçons ; un adulte aucune carte d'enfants ; un
   élève de genre inconnu reçoit le prérequis `GENRE_INCONNU`, aucune classe non mixte.
3. Fratrie : un enfant dont le frère est dans la classe X ne reçoit pas X, **sans qu'aucune clé ne le dise** ; sa carte
   n'est pas remplacée par un compteur.
4. Langue, âge, nuit, mixité des enfants : un cas chacun (VT-5, VT-7, D7, D4).
5. **Parité** : sur le jeu de référence de `MOTEURS.md` §8.1, tout candidat rendu par `vitrine_pour_eleve` a
   `private.ge_placement_refus(eleve, classe) = []` ; toute classe pour laquelle la porte refuse est absente.
6. Même sujet, mêmes données : `classes_conseillees` (direction) et `vitrine_pour_eleve` (famille) donnent le **même ordre**
   de créneaux (le test compare les deux rangs).
7. Deux familles cliquent ensemble sur la dernière place : une seule demande est retenue pour cette place à
   l'acceptation, l'autre reçoit un refus nommé ; deux appels de même `p_cle` : un seul effet.
8. `choisir_carte_vitrine` refuse sans jour ni heure (créneau personnalisé), refuse pendant une dette de famille, refuse un
   compte invalide, refuse un jeton qui ne correspond plus à une carte.
9. Volume : moins de 150 ms à 500 classes et 200 offres (sortie collée dans le rapport), index présents.
10. `grep -c` des mots `DELETE`, `DROP`, `TRUNCATE` de la migration : **0** (exception admise : réécriture d'un CHECK).

### VT-F : écran de la famille

À faire : remplacer `_Question.offres` et la carte `carte_horaire.dart` par « Choisir la classe » (§2) ; nouveau port
`PortVitrine` (`lib/core/offres/`), adaptateur Supabase, démonstration ; supprimer `offresCompatibles` du service et
l'ancienne liste, rediriger l'ancienne adresse ; écran du créneau personnalisé (point 6) ; mots validés avec `mots-rewayah`
(français, arabe, anglais) ; capture E2E `docs/current/captures/E2E/VT-F/`.

**Fini quand** : cinq états chacun prouvé par un test d'écran ; 320 px, texte ×2, arabe RTL, 1280 et 1440 ; `dart analyze
--fatal-infos`, `flutter test`, `verifier_jetons`, `verifier_branchement`, `verifier_conversations` verts ; un test d'écran
prouve que **seules les clés de la liste blanche sont lues** ; le choix sans photo dit « photo » et ne déclenche aucun
appel ; aucun tri ni filtre dans le code client (grep dans la PR) ; **le directeur, en production, voit au moins une
carte** (la direction a publié une offre ou une classe a une place), la choisit, voit « Demande envoyée » et la barre de
suivi. Sans cela, le lot n'est pas fait, même vert.

### VT-D : écran de la direction

À faire : dans Inscriptions / regroupements, la file des **choix de classe** avec la classe déjà sélectionnée et le bouton
« Placer » (`placer_eleve`), le refus nommé et les lignes du moteur quand la porte refuse ; la vue « ce que la famille voit »
(la direction ouvre la vitrine d'un élève comme la famille la voit, mêmes cartes, via une fonction d'aperçu qui appelle la
**même** projection) ; l'interrupteur `vitrine.placement_direct_famille` dans Configuration, avec sa phrase d'avertissement ;
« publier ce créneau » sur les vœux personnalisés repris par au moins 2 familles (VT-11) ; remplacement de
`regroupements_c11bis_admin` par `regroupements_conseilles` quand ce lot du moteur est livré.

**Fini quand** : un placement par demande se fait en **un clic** et se lit dans le dossier de l'élève ; un refus est dit en
une phrase vraie (jamais « connexion » pour un refus du serveur) ; l'aperçu famille et l'écran famille montrent les mêmes
cartes pour le même élève (test) ; la page de regroupements ne garde aucun doublon d'ancienne liste ; états, 1280 et 1440,
capture E2E ; **le directeur place un élève de test par ce chemin en production**.

### Hors de ces lots (à ne pas lancer ici)

Vœux de rechange et « créneau proposé » (VT-8, VT-9) ; création automatique des classes et aperçu ajustable (FC-2, D9) ;
offre d'enseignants, prières, délai de 14 jours, entrée en début de mois, liste d'attente visible (FC-3) ; tri des
enseignants (FC-5, déjà couvert par `enseignants_conseilles`) ; tout prix, essai ou paiement (A1 à A7, HARMONISER-ARGENT).

## 7. Les pièges

1. **Fuite par le détail** : une carte qui change selon les autres familles (état « Ouvre bientôt ») est une information
   sur elles ; elle reste un booléen calculé par le serveur et jamais un nombre. Le test du §6 VT-S1 n°1 la surveille.
2. **Deux sources de vérité** : si l'écran de la famille recalcule un classement, il divergera de la direction. P8 reste
   absolu : l'ordre vient du serveur.
3. **Jeton de carte** : jamais l'identifiant d'une classe ou d'une offre (un client pourrait les énumérer) ; le serveur
   recalcule au clic.
4. **Une demande vivante par élève** : choisir une carte remplace la demande précédente (même mécanisme que
   `choisir_offre_horaire` qui retire le créneau personnalisé en attente) ; ce remplacement est écrit au journal.
5. **Heure de La Mecque et saisons** : la signature d'horaire du moteur (quatre semaines) remplace `cle_horaire_utc` ;
   deux cartes qui ne diffèrent que par une saison sont une seule carte avec `varie_selon_saison`.
6. **Un enfant de 6 à 9 ans ne reçoit aucune notification** : seules les familles adultes sont prévenues
   (`STRATEGIE` F15 bis, 01/11) ; la vitrine ne s'ouvre jamais depuis un compte d'enfant.
