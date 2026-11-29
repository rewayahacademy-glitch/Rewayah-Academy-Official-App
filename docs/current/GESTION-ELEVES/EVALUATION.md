# GESTION DES ÉLÈVES : l'évaluation, les résultats, les attestations (EVALUATION)

Tâche `V2-ARCH-EVALUATION`, 29/11/2026. Fait foi pour les lots `V2-S-EVALUATION`, `V2-E-EVALUATION` et
`V2-CERTIFICATS`. Sources : `DECISIONS-ARBITREES-2026-11-28.md` (V3 amendé, V9, M ; prévaut), `CONTRAT-V1.md` (§1
conventions, §2 capacités), `MOTEURS.md`, `docs/current/pedagogie/EVALUATIONS.md` (la charte des évaluations, en
vigueur depuis le 12/11 : **ce document ne la réécrit pas, il la branche**), `REGLAGES.md`,
`REPRISE-PROGRAMME-PEDAGOGIQUE.md`, les compétences `programme-rewayah` et `mots-rewayah`, le code de la branche
`claude/student-management-redesign-c8uhaq` et la production lue en lecture seule le 29/11 (projet
`gggmtelinlpseweouyav`).

Le directeur, 28/11/2026 : « évaluer quelqu'un permet de lui assigner un groupe spécial qui aura sa visio, ses outils
et ses gestionnaires (personnels/enseignants) pour faire des évaluations ; […] tu dois penser aux résultats de
parcours ou d'évaluations, pour la famille ou l'élève, certificat, orientation, bref tout » ; « l'évaluation :
enseignant + direction (les collaborateurs peuvent déléguer à un enseignant ou plusieurs) ».

## 0. Ce qui est faux, inconnu ou non prouvé (à lire d'abord)

1. **Rien de ce document n'est codé ni testé.** C'est une spécification.
2. **L'évaluation n'est pas nécessaire pour inscrire demain.** Un élève accepté se place dans une classe avec son
   niveau déclaré (le moteur de `MOTEURS.md` le lit). L'évaluation d'entrée corrige ensuite l'étape (règle des trois
   premières semaines, `REGLAGES.md`). Faire croire que les inscriptions attendent ce chantier serait faux.
3. **Le socle de la vague 1 n'est pas installé en production** (`private.a_capacite`, `private.ge_ouvrir` absentes
   le 29/11 ; dernière migration installée : `20261127051106`). Tout ce document en dépend.
4. **Une « classe d'évaluation » n'est pas une ligne de `groupes`** (§1.1). La décision V3 dit « une classe de type
   évaluation » : c'est vrai pour ce que voient les personnes, pas pour la table. C'est un choix d'architecture
   prouvé par des faits, que le directeur peut refuser (§6, D1).
5. **La salle n'a jamais ouvert une séance d'élèves sans classe** (`sessions.groupe_id` nul avec un enseignant et
   des élèves). Le serveur le permet sur le papier (§1.4) ; côté écran et fonctions Edge, c'est **non prouvé** tant
   qu'un essai réel n'est pas fait sur la pile locale puis sur un aperçu (lot `EV-E2`).
6. **L'inventaire des fonctions qui prendraient une séance d'évaluation pour un cours n'est pas fait.** En
   production, 33 fonctions et 2 vues lisent `session_participants` sans lire `groupe_id`, dont la paie
   (`private.pai_eleves_presents`), les séances d'essai facturables (`private.fac_seances_essai`) et la présence.
   Le premier lot (`EV-S0`) fait cet inventaire avant toute ligne de code ; sans lui, rien ne s'installe.
7. **La paie d'un évaluateur n'est décidée nulle part.** Par défaut de ce document, une séance d'évaluation ne paie
   personne et ne facture rien (§6, D3). L'alerte `REGLES-NOUVELLES.md` s'applique : le premier agent qui touche à
   la paie pose la question au directeur.
8. **Le texte de l'attestation n'est pas validé.** Aucun texte n'existe dans `docs/current/TEXTES-VALIDES/`.
   L'émission reste éteinte par un réglage tant qu'il n'y est pas (§4.4).
9. **Les règles de la charte sont pour la plupart « ARBITRÉ » par l'architecte pédagogique, pas « DÉCIDÉ » par le
   directeur** (durées, délais, deuxième regard, recours). Elles sont appliquées ici telles quelles et restent des
   réglages.
10. **La langue des objectifs d'une étape n'a pas été relevée** (`programme_niveaux.objectifs`, tableau de textes).
    Les « points à renforcer » montrés à une famille sont ces objectifs : s'ils ne sont qu'en français, une famille
    arabophone les lira en français. À relever par l'agent du lot `EV-E3`, et à dire au directeur.
11. **Les migrations de ce chantier contiennent trois mots `DROP`** au plus, tous pour réécrire une contrainte
    CHECK (seule exception admise par la consigne 21) : `sessions_session_type_check`, `evaluations_statut_check`,
    `evaluations_realisation_coherente`. Une quatrième réécriture (`notifications_evenement_check`) n'a lieu que si
    le socle de la vague 1 passe par cette contrainte pour ses propres événements : l'agent fait comme le socle.
12. **Les branches `claude/point-de-seance` et `claude/suivi-eleve` ne contiennent rien sur l'évaluation**
    (relues le 29/11 : `point_seance*`, `historique_seances_eleve`, `suivi_pedagogique_eleve`, `private.etape_eleve`).
    Il n'y a donc rien à y reprendre pour ce chantier, et rien ici ne les double (§5.1).

Faits relevés en production le 29/11/2026 :

| Fait | Valeur |
| :--- | :--- |
| `evaluations`, `evaluation_publications`, `sourates_validees` | 0 ligne chacune |
| Élèves (fiches non supprimées) | 27, dont 18 mineurs ; **tous** à `diagnostic_statut = 'a_planifier'` |
| Niveau déclaré | débutants ou presque : 9 ; « dit lire » (`lecture_lente`, `lecture_courante`, `memorisation_partielle`) : 13 ; non renseigné : 5 |
| `progression_historique` | 5 lignes, toutes `diagnostic_initial` ; `eleve_etape_en_cours` : 7 lignes |
| Programme publié | 4 étapes : `BASES-1` à `BASES-4` |
| Classes ouvertes, élèves en classe | 4 et 5 |
| Fonctions qui lisent `groupes` / `groupe_membres` | 190 / 110 |
| Séances par type | `standard` 74, `child` 61, `entretien` 1 |
| Collaborateurs (`associe`) | 0 |

---

## 1. Le modèle

### 1.1 Une classe d'évaluation : oui pour les personnes, non pour la table `groupes`

**Réponse à la question posée.** Non, ce n'est pas `groupes.type` (la colonne n'existe pas, et il ne faut pas la
créer). C'est un objet à part, `public.classes_evaluation`, qui emploie la **même salle**, les **mêmes outils** et
le **même mot** (« classe d'évaluation ») que le reste.

Les faits qui l'imposent :

| Fait relevé | Conséquence si l'on passait par `groupes` et `groupe_membres` |
| :--- | :--- |
| Index unique `groupe_membres_actif_uidx` : une seule classe active par élève | un élève déjà en classe ne pourrait pas être évalué (examen, réévaluation) |
| Déclencheur `groupe_membres_premier_paiement` (`private.fac_premier_paiement_a_l_entree`) | entrer dans une classe d'évaluation lancerait le premier paiement |
| Déclencheur `groupe_membres_socle_etape` (`private.socle_entree_en_classe`) | l'élève recevrait l'étape de la « classe » avant d'être évalué |
| Déclencheurs `notifications_classe_membres`, `z_suivi_attente_pret_membres`, `tc_materialiser_apres_adhesion` | la famille lirait « votre classe est prête », des séances récurrentes naîtraient |
| `groupes` exige un jour et une heure récurrents (`weekday`, `hour_local` non nuls), `seuil_max` ≤ 6, un nom de la banque | une évaluation est datée, pas hebdomadaire |
| 190 fonctions lisent `groupes` (vitrine, regroupement, moteurs, planning, finance) | chacune devrait apprendre à ignorer le nouveau type ; un oubli montre une classe d'évaluation à une famille ou la paie |

`MOTEURS.md` §1.5 prévoyait de sortir « les classes de type évaluation » de l'univers du moteur : avec ce modèle,
elles n'y sont jamais (rien à filtrer).

### 1.2 Les tables

Toutes : `ENABLE ROW LEVEL SECURITY`, aucune politique, aucun droit pour `PUBLIC`, `anon`, `authenticated`,
`service_role`, `agent_ro` (lecture par fonctions seulement, comme `public.eleve_departs` du socle).

```sql
CREATE TABLE public.classes_evaluation (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  libelle text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(libelle)) BETWEEN 1 AND 80),
  nature text NOT NULL CHECK (nature IN ('entree','examen')),
  type_public text NOT NULL CHECK (type_public IN ('enfant','adulte')),
  genre_public text NOT NULL CHECK (genre_public IN ('hommes','femmes','indetermine')),
  langue_code text,
  capacite smallint NOT NULL CHECK (capacite BETWEEN 1 AND 6),
  organisee_par uuid NOT NULL REFERENCES public.profiles (id),
  organisee_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  close_le timestamptz, close_par uuid REFERENCES public.profiles (id), close_motif text,
  cle uuid NOT NULL,
  CONSTRAINT classes_evaluation_cloture_complete CHECK (
    (close_le IS NULL AND close_par IS NULL AND close_motif IS NULL)
    OR (close_le IS NOT NULL AND close_par IS NOT NULL AND pg_catalog.length(pg_catalog.btrim(close_motif)) >= 3))
);
CREATE TABLE public.classe_evaluation_evaluateurs (          -- « ses gestionnaires »
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  classe_id uuid NOT NULL REFERENCES public.classes_evaluation (id),
  profile_id uuid NOT NULL REFERENCES public.profiles (id),
  designe_par uuid NOT NULL REFERENCES public.profiles (id),
  designe_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  retire_le timestamptz, retire_par uuid REFERENCES public.profiles (id)
);
CREATE UNIQUE INDEX classe_evaluation_evaluateurs_actif
  ON public.classe_evaluation_evaluateurs (classe_id, profile_id) WHERE retire_le IS NULL;
CREATE TABLE public.classe_evaluation_seances (              -- « sa visio »
  session_id uuid PRIMARY KEY REFERENCES public.sessions (id),
  classe_id uuid NOT NULL REFERENCES public.classes_evaluation (id),
  evaluateur_id uuid NOT NULL REFERENCES public.profiles (id),   -- celui qui mène ; = sessions.teacher_id
  second_regard_id uuid REFERENCES public.profiles (id),
  planifiee_par uuid NOT NULL REFERENCES public.profiles (id),
  planifiee_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  issue text CHECK (issue IN ('tenue','annulee','evaluateur_absent')),
  consignee_par uuid REFERENCES public.profiles (id), consignee_le timestamptz
);
CREATE INDEX classe_evaluation_seances_classe_idx ON public.classe_evaluation_seances (classe_id);
```

L'élève n'a pas d'« appartenance » : **être dans une classe d'évaluation, c'est avoir une ligne `evaluations` ouverte
qui la désigne** (§2.3). Il peut donc rester dans sa classe de cours pendant qu'il est évalué.

### 1.3 Créneaux, capacité, durée

- **Créneaux** : une classe d'évaluation a une ou plusieurs **séances datées** (jamais récurrentes), créées une par
  une par `planifier_seance_evaluation`. Heure saisie et montrée selon la règle de l'horloge existante (heure de la
  personne, puis « à La Mecque »).
- **Capacité** : `classes_evaluation.capacite` élèves **par séance**, 1 à 6 ; valeur proposée à la création :
  réglage `evaluation.capacite_seance` (6, égal à `moteur.semblables.taille_evaluation`). Un examen se planifie
  d'ordinaire avec 1 ou 2 élèves par séance : c'est le choix de la personne qui organise, pas une règle.
- **Durée** : choisie à la planification, 15 à 180 minutes ; valeurs proposées par les réglages
  `evaluation.duree_entree_minutes` (45) et `evaluation.duree_examen_minutes` (30). Les durées par élève de la
  charte (§4.1 : 20 à 30 minutes d'examen selon l'âge) guident l'écran, elles ne bloquent rien.
- **Fermeture de l'académie** : une séance ne se planifie pas sur un jour fermé
  (`private.session_en_fermeture(p_debut, NULL)` vrai : refus `academie_fermee`).

### 1.4 La salle : la même, par un type de séance de plus

Une séance d'évaluation est une ligne `public.sessions` :

| Colonne | Valeur |
| :--- | :--- |
| `session_type` | **`'evaluation'`** (valeur nouvelle : la CHECK `sessions_session_type_check` est réécrite pour l'admettre, modèle `20261107700000_v1_entretien_types.sql`) |
| `groupe_id` | `NULL` |
| `teacher_id` | **l'évaluateur qui mène** (enseignant, collaborateur ou super administrateur) |
| `status`, `join_opens_at` | `'planned'`, début moins 10 minutes |

Rôles dans la salle, **sans aucune valeur nouvelle de `participant_role`** :

| Personne | Ligne `session_participants` | Rôle du jeton | Pourquoi |
| :--- | :--- | :--- | :--- |
| L'évaluateur qui mène | aucune | `teacher`, déduit de `sessions.teacher_id` par `private.c29_enseignant_effectif_session` (chemin existant de `autoriser_jeton_video`) | il a tous les outils de l'enseignant (canal de données, modération, Mushaf, Bibliothèque) ; la règle « le micro d'un élève attend l'enseignant » (MICRO-AVANT-ENSEIGNANT, sécurité des enfants) vaut sans rien changer |
| L'élève évalué | `student` | `student` | chemin du tuteur pour un enfant (`autoriser_jeton_video_eleve` exige `student`), politique de caméra du profil, Interface guidée, exclusion de la salle : tout est déjà là |
| Le deuxième regard, ou une personne de la direction qui assiste | `admin_visible` | `admin_visible` | voix et image, sans canal de données ; paraît sous « Administration Rewayah » (limite connue : il n'est pas nommé) |

Pourquoi pas les rôles de l'entretien des candidats (`candidat`, `intervieweur`) : ils n'ont ni outils ni canal de
données, et les fonctions Edge de la sécurité des enfants (`create-room-token`, `_shared/livekit.ts`,
`_shared/publication_differee.ts`, `livekit-webhook`, `salle-gestes`) ne connaissent que `teacher` et `student`.
Créer deux rôles de plus obligerait à retoucher la salle, l'écran le plus fragile du produit.

Ce que ce choix coûte, et qu'il faut fermer (lot `EV-S1`, §5.3) : pour le serveur, une séance avec un `teacher` et
des `student` ressemble à un cours. Chaque fonction qui paie, facture, compte une présence, alerte un remplaçant ou
reporte une séance doit ignorer `session_type = 'evaluation'`. C'est l'inventaire du point 0.6.

Le modèle `v1a_entretiens` est réutilisé pour **la forme**, pas pour les rôles : une table sœur de `sessions`
(`entretiens` ↔ `classe_evaluation_seances`), des participants désignés, une issue consignée, une lecture « mes
séances à mener » (`mes_entretiens` ↔ `mes_evaluations_a_mener`), le contrôle « personne déjà occupée »
(`private.entretien_personne_occupee`).

### 1.5 Les outils

- Ceux de la salle, inchangés (Mushaf, Bibliothèque, tableau, gestes de l'enseignant).
- **Le tirage de l'épreuve**, côté serveur (`tirer_epreuve`, §5.4) : pour un examen, Al-Fatiha puis 6 sourates
  tirées parmi les 16 autres dont au moins 2 parmi les six plus longues de la charte (§4.6) ; le tirage est écrit
  dans l'évaluation, il ne change pas si l'évaluateur recharge.
- **La fiche d'évaluation** : une page (pas un panneau dans la salle), ouverte sur le même appareil ou un autre,
  pendant ou après la séance. Rien n'est ajouté dans `features/salle`.

### 1.6 Qui y entre, comment on en sort

- **Entre** : un élève de l'effectif officiel (`private.ge_eleves_base`, lot PERSONNES), inscrit par une personne qui
  a `evaluation.organiser` (un par un, ou une sélection du moteur des profils semblables, action `evaluer`, M2).
  Un apprenant d'une demande pas encore acceptée n'a pas de profil : refus `pas_encore_accepte`.
- **Contraintes dures à l'inscription** (`private.ev_inscription_refus(p_eleve, p_classe, p_seance) -> text[]`,
  vide si permis) : `eleve_non_officiel` ; `type_incompatible` (mineur et classe `adulte`, ou l'inverse) ;
  `genre_incompatible` (mêmes règles que `private.ge_placement_refus`, mixité des enfants comprise) ;
  `classe_evaluation_close` ; `seance_pleine` ; `seance_passee` ; `eleve_occupe` (une de ses séances chevauche,
  même calcul que le déclencheur `guard_session_overlap`) ; `deja_inscrit` (une évaluation ouverte du même type).
  La photo de l'enfant et la fratrie **ne bloquent pas** une évaluation (ce sont des règles de classe de cours).
- **Sort** : sans geste. Quand le résultat est écrit (ou l'inscription annulée), l'élève n'est plus dans la classe
  d'évaluation. Pour une évaluation d'entrée, **l'orientation vers une classe passe par le moteur existant** :
  la confirmation du résultat pose l'étape de l'élève (§2.6), puis l'écran appelle
  `classes_conseillees(p_eleve_id)` (qui lit `eleve_etape_en_cours`) et propose « Placer » (`placer_eleve`, lot
  PLACEMENT). L'évaluateur peut suggérer une classe (`orientation_classe_id`, interne) : elle paraît marquée
  « suggérée par l'évaluateur » dans la liste du moteur, sans changer son rang.
- **Une classe d'évaluation se clôt** par `clore_classe_evaluation` quand elle n'a plus d'évaluation ouverte.

---

## 2. Les évaluations

### 2.1 Les quatre évaluations, et où elles se passent

La charte (`EVALUATIONS.md` §2) fait foi. La table `evaluations` garde ses quatre valeurs de `type`.

| Mot du directeur | Mot de la charte | `evaluations.type` | Où | Qui évalue | Ce que ça décide |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Entrée | Entretien de lecture | `initiale` | **classe d'évaluation** (`nature = 'entree'`) | un évaluateur désigné : enseignant ou personne de la direction | l'étape d'entrée et le niveau constaté |
| Périodique, fin d'étape | Petit bilan (étapes 1 à 3) | `periodique` | **dans la classe de cours**, pendant un cours normal ; aucune classe d'évaluation | l'enseignant de la classe | une des trois phrases ; « Étape validée » ferme l'étape |
| Certification | Examen de fin des bases (plus tard : examens de lecture et de mémorisation, non en service) | `certification` | **classe d'évaluation** (`nature = 'examen'`) | un évaluateur désigné, **autre que l'enseignant de la classe**, avec un deuxième regard | une des trois phrases ; « Étape validée » ferme les bases et émet l'attestation |
| (recours) | Réévaluation | `reevaluation` | là où s'est tenue l'évaluation contestée | une personne qui ne l'a pas fait passer | son résultat remplace le premier |

L'étape 4 n'a pas de petit bilan (ses sourates se cochent une à une, l'examen la ferme) : refus
`etape_sans_petit_bilan`. La rencontre de récitation n'est pas une évaluation : rien ici.

**Qui a besoin d'une évaluation d'entrée** (règle du 12/10, déjà codée dans `eleves_sans_etape` : raison
`attente_entretien`) : l'élève dont `student_profiles.niveau_declare` vaut `lecture_lente`, `lecture_courante` ou
`memorisation_partielle`, sans aucune ligne `progression_historique` ; ou l'élève qui revient après une
interruption d'au moins `evaluation.interruption_longue_jours` (92). Un débutant déclaré commence à l'étape 1 sans
épreuve. C'est le signal `evaluation_a_faire` réservé par `CONTRAT-V1.md` (§5.5).

### 2.2 Qui peut quoi (capacités du contrat, et la délégation)

Les trois capacités du contrat passent à `disponible = true` ; une quatrième est ajoutée.

| Capacité | Permet | Défaut collaborateur | Copie super admin | Délégable |
| :--- | :--- | :-- | :-- | :-- |
| `evaluation.organiser` | créer une classe d'évaluation, désigner ses évaluateurs, planifier ses séances, y inscrire des élèves | oui | non | oui |
| `evaluation.evaluer` | écrire le résultat de **toute** évaluation | non | non | oui |
| `evaluation.publier` | confirmer « Étape validée » et l'étape d'entrée, dispenser d'évaluation, décider un recours | non | oui | oui |
| `evaluation.attester` (nouvelle) | retirer une attestation, régler les signataires | non | oui | **non** |

**La délégation à un ou plusieurs enseignants** (directeur, 28/11) ne passe pas par les capacités : seul le super
administrateur les donne (`equipe.capacites` n'est pas délégable), et une capacité vaut pour tous les élèves. Elle
passe par la **désignation** :

> Une personne qui a `evaluation.organiser` (un collaborateur, par défaut) **désigne** un ou plusieurs enseignants
> comme évaluateurs d'une classe d'évaluation. Chaque personne désignée peut écrire le résultat des élèves **de
> cette classe d'évaluation seulement**, sans aucune capacité.

Une seule fonction dit qui peut écrire un résultat :

```
private.ev_peut_evaluer(p_evaluation uuid, p_acteur uuid) -> boolean
  vrai si : private.a_capacite('evaluation.evaluer')
        ou : l'évaluation est dans une classe d'évaluation dont p_acteur est évaluateur actif
             (classe_evaluation_evaluateurs.retire_le IS NULL) ou l'évaluateur de la séance, ou son deuxième regard
        ou : type = 'periodique' et p_acteur est l'enseignant effectif de la classe de cours de l'élève
             (groupes.teacher_id, ou le remplaçant de la séance en cours : même règle que lire_resultats_evaluations)
  et jamais si p_acteur est l'élève, ou un membre de son foyer.
```

**Qui peut être désigné évaluateur** (`private.ev_evaluateur_refus(p_profil, p_classe) -> text[]`) : un membre du
personnel au compte actif (`private.personnel_actif`, déjà là : `admin`, `teacher`, `accountant`, `controller`) ou
un `associe` au compte valide ; pas un candidat enseignant (`private.candidat_non_affectable`) ; du genre de la
classe d'évaluation quand elle est `hommes` ou `femmes`, sauf l'exception du super administrateur de
`private.entretien_cote_permis` ; pour un examen, **pas l'enseignant de la classe de cours d'un élève inscrit**
(réglage `evaluation.examen_evaluateur_distinct`, vrai). Codes : `evaluateur_non_autorise`, `evaluateur_autre_cote`,
`evaluateur_est_l_enseignant`, `evaluateur_occupe`.

**Les gestes des personnes désignées** ne peuvent pas passer par `private.ge_ouvrir` (qui exige la capacité du
catalogue et lève 42501). Le lot écrit `private.ev_ouvrir(p_geste text, p_cle uuid, p_parametres jsonb, p_motif
text, p_motif_requis boolean, p_evaluation uuid) -> jsonb` : si l'acteur (`private.ge_acteur()`) a la capacité du
geste, elle appelle `private.ge_ouvrir` telle quelle ; sinon, si `private.ev_peut_evaluer` est vrai, elle fait
**les mêmes contrôles que `ge_ouvrir` moins la capacité** (motif, clé, rejeu dans `private.ge_idempotence`) et
rend la même forme ; sinon elle lève 42501. Le corps est recopié de `ge_ouvrir` **installée**, et un scénario
compare les deux réponses pour un super administrateur (parité).

### 2.3 La table `evaluations` : gardée, étendue (0 ligne en production)

Colonnes ajoutées (toutes nulles ou à valeur par défaut ; aucune ligne à convertir) :

| Colonne | Type | Sens |
| :--- | :--- | :--- |
| `classe_evaluation_id` | `uuid` → `classes_evaluation` | la classe d'évaluation (entrée, examen, réévaluation) |
| `session_id` | `uuid` → `sessions` | la séance d'évaluation où l'élève est attendu |
| `groupe_id` | `uuid` → `groupes` | la classe de cours de l'élève au moment de l'évaluation (petit bilan : toujours) |
| `origine` | `text` CHECK `('direction','enseignant','famille','systeme')`, défaut `'direction'` | qui l'a demandée |
| `propose_par`, `propose_le` | `uuid`, `timestamptz` | l'enseignant qui propose l'élève (examen) |
| `second_regard_id` | `uuid` → `profiles` | deuxième regard (examen) |
| `etape_resultat_id` | `uuid` → `programme_niveaux` | entrée : l'étape d'entrée ; étape validée : l'étape suivante (nul à la fin des bases) |
| `niveau_constate` | `text` CHECK des cinq valeurs de `niveau_declare` | entrée seulement |
| `points_a_renforcer` | `smallint[]` NOT NULL défaut `'{}'`, 5 au plus | rangs (à partir de 1) des objectifs de l'étape `niveau_id` à renforcer |
| `details` | `jsonb` NOT NULL défaut `'{}'` | parties de l'examen, tirage, sourates dites connues (formats du §2.5) |
| `mot_famille` | `text`, 500 signes au plus | le mot de l'évaluateur, lu par la famille tel quel |
| `orientation_classe_id` | `uuid` → `groupes` | classe suggérée par l'évaluateur (interne) |
| `orientation_voie` | `text` CHECK `('lecture','memorisation')` | fin des bases ; **jamais écrite tant que le programme d'après les bases n'est pas en service** |
| `prochaine_verification_le` | `date` | calculée (§2.5) |
| `confirme_par`, `confirme_le` | `uuid`, `timestamptz` | la confirmation de la direction |
| `publie_le` | `timestamptz` | l'instant où la famille peut lire le résultat |
| `progression_id` | `uuid` → `progression_historique` | la décision d'étape née de la confirmation |
| `entree_a_redater` | `boolean` NOT NULL défaut `false` | §2.6, cas de l'élève évalué avant d'avoir une classe |
| `remplace_id` | `uuid` → `evaluations` | réévaluation : l'évaluation remplacée |
| `ecartee_le`, `ecartee_par` | `timestamptz`, `uuid` | résultat écarté (remplacé par une réévaluation, ou non confirmé) : gardé, plus jamais montré comme résultat |
| `reports` | `smallint` NOT NULL défaut 0 | nombre de fois où l'épreuve n'a pas pu se tenir |
| `version` | `integer` NOT NULL défaut 1 | version optimiste |
| `cle` | `uuid` | clé d'idempotence de la création |

`notes` (déjà là) devient **la note interne** : évaluateurs et direction, jamais la famille, jamais l'enseignant de
la classe de cours, jamais d'information médicale (C3).

Contraintes réécrites (les deux mots `DROP` du point 0.11) :

```sql
-- evaluations_statut_check : 'proposee' en plus
CHECK (statut IN ('proposee','planifiee','realisee','annulee'))
-- evaluations_realisation_coherente
CHECK (
  (statut = 'proposee'  AND date_realisee IS NULL AND resultat IS NULL AND session_id IS NULL)
  OR (statut = 'planifiee' AND date_realisee IS NULL AND resultat IS NULL)
  OR (statut = 'realisee'  AND date_realisee IS NOT NULL AND evaluateur_id IS NOT NULL
      AND (resultat IS NOT NULL OR type = 'initiale'))
  OR (statut = 'annulee'))
```

`resultat` garde ses trois valeurs en base, **jamais affichées** (règle de `mots-rewayah` §4 ; l'écran existant
traduit déjà `reussi` par « Étape validée ») :

| En base | À l'écran, mot pour mot |
| :--- | :--- |
| `reussi` | « Étape validée » |
| `a_revoir` | « Quelques points sont à renforcer » |
| `echec` | « Une nouvelle vérification est nécessaire » |
| (aucun : épreuve non tenue) | aucune phrase ; « Nouvelle date à venir » |

Index ajoutés : `(statut, date_prevue)` partiel sur `statut IN ('proposee','planifiee')` ; `(session_id)` partiel non
nul ; `(classe_evaluation_id)` partiel non nul ; `(confirme_le)` partiel `statut = 'realisee' AND confirme_le IS NULL
AND ecartee_le IS NULL`. Un index unique partiel empêche deux évaluations ouvertes du même type pour un élève :
`(student_id, type) WHERE statut IN ('proposee','planifiee')`.

### 2.4 Le cycle de vie

```
proposee ──(affecter à une séance / dater le petit bilan)──> planifiee ──(résultat écrit)──> realisee
   ▲                                                            │                              │
   └──────(épreuve non tenue : absent, panne, séance annulée)───┘                 confirmée, publiée, ou écartée
proposee | planifiee ──(retirer)──> annulee
```

- `date_prevue` (non nulle depuis 0023) : pour une évaluation `proposee`, la date **au plus tard** (date limite de
  l'étape si elle existe, sinon le jour de la demande plus 14 jours) ; pour une `planifiee`, le jour de la séance.
- **Une épreuve non tenue n'est jamais un résultat** (décidé le 12/10) : l'évaluation revient à `proposee`,
  `reports` augmente, `session_id` se vide, la ligne `session_participants` de l'élève est close. Aucune phrase,
  aucune absence comptée dans sa classe de cours.
- **Un petit bilan n'a ni `proposee` ni séance** : l'enseignant l'enregistre d'un geste, pendant ou après un cours
  (`enregistrer_petit_bilan` crée la ligne directement `realisee`). « L'enseignant propose » = ce geste quand le
  résultat est « Étape validée ».
- **Un examen est proposé par l'enseignant de la classe, jamais par l'évaluateur** (décidé le 12/10) :
  `proposer_evaluation` crée la ligne `proposee`, `origine = 'enseignant'`. La direction peut aussi l'inscrire
  (`origine = 'direction'`).

### 2.5 Le résultat : l'évaluateur constate, le serveur calcule la phrase

L'évaluateur ne choisit pas la phrase : il dit ce qu'il a entendu, et **le serveur applique la table de la charte**
(§3.4 et §4.6). `apercu_resultat` montre la phrase avant l'envoi. Paramètre `p_resultat jsonb`, par type :

**Petit bilan (`periodique`)** — `{"points_a_renforcer": [2, 4], "centrale_grave": false, "mot_famille": "…",
"note_interne": "…"}`. Les rangs désignent `programme_niveaux.objectifs` de l'étape en cours de l'élève (3 à 5
objectifs) ; `centrale_grave` : la compétence centrale de l'étape est à renforcer avec une erreur grave répétée.

| Constat | `resultat` |
| :--- | :--- |
| aucun point, `centrale_grave` faux | `reussi` |
| 1 ou 2 points, `centrale_grave` faux | `a_revoir` |
| 3 points ou plus, ou `centrale_grave` vrai | `echec` |

**Examen (`certification`)** — `{"parties": {"lecture": "atteinte", "sourates": "a_renforcer", "priere":
"atteinte"}, "points_a_renforcer": [], "mot_famille": "…", "note_interne": "…"}`. Chaque partie vaut `atteinte` ou
`a_renforcer`.

| Constat | `resultat` |
| :--- | :--- |
| les trois parties `atteinte` | `reussi` |
| une seule partie `a_renforcer`, et ce n'est pas `lecture` | `a_revoir` (seule cette partie est revérifiée) |
| `lecture` à renforcer, ou deux parties ou plus | `echec` |

**Entrée (`initiale`)** — `{"etape_entree": "<uuid d'une étape de la version publiée>", "niveau_constate":
"lecture_lente", "points_a_renforcer": [1], "sourates_connues": [1, 112, 113, 114], "mot_famille": "…",
"note_interne": "…", "orientation_classe": "<uuid ou null>"}`. Aucune phrase (`resultat` nul). Les rangs de
`points_a_renforcer` désignent les objectifs de `etape_entree`. `sourates_connues` est une information pour
l'enseignant de la future classe (« à vérifier dès les premiers cours ») : **elle ne coche rien**
(`sourates_validees` exige une séance de cours et un point de fin de séance ; seul l'enseignant coche).

**Réévaluation** — le format du type de l'évaluation remplacée.

`prochaine_verification_le` (jour de l'académie, `private.jour_academie()`) : `a_revoir` → plus
`evaluation.delai_points_jours` (14) ; `echec` → plus `evaluation.delai_verification_jours` (21), ou
`evaluation.delai_examen_jours` (28) pour un examen ; sinon nul. Si `REGLAGES.md` ou `app_config` porte déjà ces
valeurs sous un autre nom, l'agent emploie la clé existante et le dit dans sa PR.

Refus de forme : `resultat_invalide` (avec `params.champ`), `point_inconnu` (rang hors des objectifs de l'étape),
`etape_inconnue` (étape hors de la version publiée), `mot_trop_long`.

### 2.6 La confirmation : « Étape validée » n'est jamais automatique

| Résultat écrit | Publication à la famille | Effet sur l'étape |
| :--- | :--- | :--- |
| `a_revoir`, `echec` | **tout de suite** (`publie_le` à l'écriture) : l'étape ne change pas | aucun ; la date de la nouvelle vérification est posée |
| `reussi` (petit bilan, examen) | **après** `confirmer_resultat` par une personne qui a `evaluation.publier` | voir ci-dessous |
| entrée (`initiale`) | **après** `confirmer_resultat` | voir ci-dessous |

`confirmer_resultat` écrit **une ligne `progression_historique`**, et rien d'autre sur l'étape : le déclencheur
existant `progression_historique_socle_etape` (`private.socle_decision_niveau`) met à jour `eleve_etape_en_cours`
et ses dates. Aucune seconde écriture de l'étape n'est créée.

| Cas | Ligne `progression_historique` (`niveau_id`, `type_mouvement`) |
| :--- | :--- |
| Petit bilan validé sur l'étape de rang k (1 à 3) | l'étape de rang k+1 de la même version, `'promotion'` |
| Examen de fin des bases validé | l'étape en cours (`BASES-4`), `'reevaluation'` (convention de 0023 : même code, le déclencheur ne change rien) ; puis l'attestation (§4) et le message neutre de la charte |
| Entrée, l'élève n'a aucune ligne `progression_historique` | `etape_entree`, `'diagnostic_initial'` |
| Entrée, l'élève en a déjà une (retour d'interruption, correction dans les trois semaines) | `etape_entree`, `'correction'` |

- `decide_par` = la personne qui confirme ; `motif` = `'evaluation <id>'` suivi du motif saisi.
- `p_depuis date` (facultatif) : le jour d'entrée dans l'étape, appliqué par `private.fixer_entree_etape`
  (bornes existantes : jamais dans le futur, jamais sous le plancher). Sans lui : le jour de la confirmation.
- **Élève évalué avant d'avoir une classe** : sa date limite ne doit pas courir pendant qu'il attend une place
  (charte §6 : « comptée depuis son entrée »). La confirmation pose `entree_a_redater = true` quand l'élève n'a
  aucune classe active. Un déclencheur `AFTER INSERT` sur `groupe_membres`, nommé
  `groupe_membres_z_ev_redater` (il passe après `groupe_membres_socle_etape`), fait alors, **seulement** si une
  évaluation `initiale` de l'élève porte `entree_a_redater` : `private.fixer_entree_etape(élève,
  least(NEW.joined_at::date, private.jour_academie()))`, puis remet le drapeau à faux. Il ne touche jamais une date
  posée par `decider_placement_depuis` (la direction y a choisi une date passée exprès).
- `student_profiles.diagnostic_statut` (déjà là, aujourd'hui toujours `a_planifier`) est enfin tenu : `planifie` à
  l'affectation à une séance, `fait` à la confirmation, `non_requis` à la dispense.
- **La direction n'est pas d'accord** : `ecarter_resultat` pose `ecartee_le` et crée une évaluation `reevaluation`
  `proposee` (`remplace_id`). Rien n'est publié. La charte (§6) : « la direction tranche ou désigne une troisième
  personne ».
- **Celui qui évalue a aussi `evaluation.publier`** (le directeur, aujourd'hui) : `enregistrer_resultat` accepte
  `p_confirmer boolean` et fait les deux dans la même transaction. Sans la capacité, `p_confirmer` est ignoré.
- **Dispense** (`dispenser_evaluation_entree`) : la direction pose l'étape d'entrée sans entretien, avec un motif ;
  même écriture `diagnostic_initial`. Remplace, pour les écrans nouveaux, `decider_placement_depuis` (qui exige le
  rôle `admin`).

### 2.7 Recours (charte §6)

Table `public.evaluation_recours (id, evaluation_id → evaluations, demande_par, demande_le, motif 3 à 500 signes,
etat CHECK ('ouvert','accepte','refuse'), decide_par, decide_le, decision_motif, reevaluation_id → evaluations)`,
un seul recours `ouvert` par évaluation (index unique partiel).

- `demander_reevaluation` : le titulaire ou le second adulte du foyer d'un mineur, ou l'élève adulte lui-même ;
  dans les `evaluation.recours_delai_jours` (14) après `publie_le` ; jamais contre `reussi` (refus
  `recours_sans_objet`) ; refus `recours_hors_delai`, `recours_deja_ouvert`.
- `decider_recours` (`evaluation.publier`) : `accepte` crée une évaluation `reevaluation` `proposee`, que la
  direction planifie avec une personne **qui n'a pas fait passer l'épreuve** (refus `evaluateur_deja_juge`) ; son
  résultat remplace le premier (`ecartee_le` sur l'ancien, à la publication du nouveau). `refuse` : motif
  obligatoire, la famille est prévenue.

---

## 3. Les résultats

### 3.1 Ce qui est écrit

| Donnée | Entrée | Petit bilan | Examen |
| :--- | :-- | :-- | :-- |
| Étape (`etape_resultat_id`) | étape d'entrée | étape suivante si validée | — (fin des bases) |
| Niveau constaté | oui | — | — |
| Phrase (`resultat`) | — | oui | oui |
| Points à renforcer (rangs d'objectifs) | oui | oui | oui |
| Parties de l'épreuve, tirage | — | — | oui |
| Prochaine vérification | — | si non validée | si non validée |
| Mot de l'évaluateur à la famille | oui | oui | oui |
| Orientation proposée | classe suggérée (interne) | — | voie (plus tard) |
| Note interne | oui | oui | oui |
| Évaluateur, deuxième regard, date | oui | oui | oui |

### 3.2 Qui voit quoi

| | Élève adulte | Enfant | Tuteur (mineur du foyer) | Enseignant de la classe de cours | Évaluateur désigné | Direction (`eleves.voir`) |
| :--- | :-- | :-- | :-- | :-- | :-- | :-- |
| Évaluation prévue (jour, heure, « Rejoindre ») | oui | oui, sans la date avant 10 ans : « bientôt » | oui | le jour seulement | oui | oui |
| Résultat **publié** : phrase, trois lignes, mot de l'évaluateur | oui | oui, sans date avant 10 ans | oui | oui | oui | oui |
| Résultat écrit, pas encore confirmé | non | non | non | non (sauf s'il en est l'auteur) | oui | oui |
| Date de la prochaine vérification, date limite | oui | à partir de 10 ans (`private.eleve_voit_dates`, déjà là) | oui | oui | oui | oui |
| Nom de l'évaluateur | non | non | non | non | oui | oui |
| Note interne, classe suggérée, résultat écarté | non | non | non | non | oui | oui |
| Sourates dites connues à l'entrée | non | non | non | oui (« à vérifier ») | oui | oui |
| Résultats d'un autre élève, rang, moyenne, comparaison | **jamais, pour personne** | | | | | |

Un adulte du foyer ne lit jamais le résultat d'un **autre adulte** du foyer (règle de `lire_resultats_evaluations`).
Aucune notification, aucun courriel ne part à un mineur : les messages vont au tuteur
(`private.ge_notifier_famille`).

### 3.3 Les mots (rien d'autre ne s'affiche)

Résultat publié, dans « Mon livret » et sur le dossier, toujours dans cet ordre :

1. la phrase : « Étape validée » · « Quelques points sont à renforcer » · « Une nouvelle vérification est
   nécessaire » ; pour une entrée : « Étape d'entrée : <nom de l'étape> » ;
2. **ce qui est solide** : les objectifs de l'étape qui ne sont pas dans `points_a_renforcer` ;
3. **ce qu'on travaille** : les objectifs de `points_a_renforcer`, **trois au plus** (les premiers dans l'ordre du
   programme) ; pour un examen, le nom de la partie (« la lecture dans le Coran », « les sourates », « les paroles
   de la prière ») ;
4. **la prochaine étape**, avec sa date (« à finir avant le… », ou « nouvelle vérification à partir du… ») ; sans
   date pour un enfant de 6 à 9 ans ;
5. le mot de l'évaluateur, s'il existe.

Jamais : « Réussi », « Échec », « En progrès », « Maîtrisé », « À revoir », une note, un pourcentage, un rang, « test »,
« contrôle », « diagnostic », « niveau faible ». L'épreuve s'appelle « entretien de lecture », « petit bilan »,
« examen de fin des bases », « réévaluation ». Le lieu s'appelle « classe d'évaluation », jamais « groupe ». Une
épreuve non tenue se dit « Nouvelle date à venir », jamais « absence » ni « échec ». Fin des bases, tant que le
programme suivant n'est pas en service : « Les bases sont validées. La direction vous écrit pour la suite. »
Un test (`test/…/mots_interdits_evaluation_test.dart`) échoue si une clé `ge.evaluation.*`, `ge.livret.*` ou
`ge.attestation.*` contient un mot interdit, dans les trois langues.

### 3.4 Notifications (liste fermée ; clés d'affichage ajoutées par le seul lot `EV-E1`)

| Événement | Quand | Vers | Destination |
| :--- | :--- | :--- | :--- |
| `evaluation_planifiee` | affectation à une séance, déplacement | la famille ou l'adulte | la carte de l'accueil |
| `evaluation_reportee` | épreuve non tenue, séance annulée | la famille ou l'adulte | idem |
| `evaluation_resultat` | `publie_le` posé | la famille ou l'adulte | « Mon livret » |
| `evaluation_a_mener` | désignation, planification d'une séance | l'évaluateur, le deuxième regard | la fiche de la séance |
| `evaluation_a_confirmer` | résultat `reussi` ou d'entrée écrit sans confirmation | les responsables (`private.ge_notifier_responsables`, capacité `evaluation.publier`) | `/admin/evaluations?vue=a_confirmer` |
| `examen_propose` | un enseignant propose un élève | les responsables (`evaluation.organiser`) | `/admin/evaluations?vue=a_planifier` |
| `recours_recu` | `demander_reevaluation` | les responsables (`evaluation.publier`) | `/admin/evaluations?vue=recours` |
| `recours_decide` | `decider_recours` | la famille ou l'adulte | « Mon livret » |
| `attestation_emise` | émission | la famille ou l'adulte | « Mon livret » |

Le motif interne n'est jamais dans une notification. Un rappel avant la séance réemploie le rappel de séance
existant **seulement si** l'inventaire `EV-S0` montre qu'il ne dit pas « cours » ; sinon aucun rappel en vague 2.

---

## 4. Attestations et certificats

### 4.1 Ce qui existe comme document (noms décidés le 12/10, jamais « ijaza »)

| Document | Quand | Signé par | Vague 2 ? |
| :--- | :--- | :--- | :--- |
| **Attestation des bases** | examen de fin des bases validé **et confirmé** | le directeur, au nom de la direction | **oui** (lot `EV-C1`), éteinte tant que le texte n'est pas validé |
| Certificat de lecture, Certificat de mémorisation | examens finaux du programme d'après les bases | le directeur et un associé détenteur d'une ijaza | **non** : ce programme est « PROPOSÉ », pas en service. La table les admet déjà (aucune migration le jour venu) |
| Résultat d'un entretien, d'un petit bilan | — | — | ce n'est pas un document : c'est une ligne du livret |
| Attestation d'inscription (demande possible d'une famille pour une école, une administration) | — | — | **non** : aucune règle ni texte n'existe (§6, D10) |

### 4.2 La table

```sql
CREATE TABLE public.attestations (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  numero text NOT NULL UNIQUE CHECK (numero ~ '^AT-[0-9]{2}-[0-9]{6}$'),     -- AT-26-481730 : année, six chiffres au hasard
  code_verification text NOT NULL UNIQUE CHECK (code_verification ~ '^[A-HJ-NP-Z2-9]{12}$'),
  type text NOT NULL CHECK (type IN ('attestation_bases','certificat_lecture','certificat_memorisation')),
  eleve_id uuid NOT NULL REFERENCES public.profiles (id),
  evaluation_id uuid NOT NULL REFERENCES public.evaluations (id),
  programme_version_id uuid NOT NULL REFERENCES public.programme_versions (id),
  initiales text NOT NULL CHECK (pg_catalog.length(initiales) BETWEEN 1 AND 6),   -- figées à l'émission
  signataires jsonb NOT NULL CHECK (pg_catalog.jsonb_typeof(signataires) = 'array'),   -- [{"nom": "…", "fonction": "…"}]
  emise_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  emise_par uuid NOT NULL REFERENCES public.profiles (id),
  retiree_le timestamptz, retiree_par uuid REFERENCES public.profiles (id), retiree_motif text
);
CREATE UNIQUE INDEX attestations_une_par_evaluation ON public.attestations (evaluation_id, type);
```

Numéro et code sont tirés par `extensions.gen_random_bytes` (modèle `private.tirer_nombre_evaluation`), avec nouvel
essai sur collision. Le numéro n'est pas le matricule et n'en dérive pas.

### 4.3 Contenu, format, vérification

- **Contenu** (charte §7.2) : le nom du document ; ce qu'il atteste (« lecture dans le Mushaf en Hafs 'an 'Asim, les
  17 sourates des bases, les paroles de la prière ») ; le critère (la version du programme Rewayah) ; prénom et nom
  de l'élève ; signataire, fonction ; date ; numéro ; adresse de vérification ; la phrase « Ce document n'est pas
  une ijaza. » Ni note, ni rang, ni durée d'inscription, ni somme payée.
- **Format** : l'attestation est **une page de l'application** (widget, mêmes polices, arabe en `arabeMushaf`,
  logo selon `marque-rewayah`). « Télécharger » en fait une **image** (rendu du widget) et un **PDF d'une page qui
  contient cette image**. Raison : le rendu arabe et la marque sont ceux de l'application, sans moteur de mise en
  page de texte en PDF à prouver dans trois langues. Le paquet `pdf` n'est pas dans `pubspec.yaml` : l'ajouter est
  une décision (§6, D9) ; sans lui, l'image seule est livrée.
- **Qui la télécharge** : le tuteur (mineur du foyer) ou l'élève adulte, depuis « Mon livret » ; la direction, depuis
  le dossier. Jamais un enfant seul en Interface guidée (il la voit).
- **Vérification publique** : `public.verifier_attestation(p_code text) -> jsonb`, exécutable par `anon`, rend
  **seulement** `{"document": "attestation_bases", "initiales": "A. B.", "emise_le": "2027-03-14", "etat":
  "emise" | "retiree", "numero": "AT-27-481730"}` ou `{"etat": "inconnue"}`. Ni prénom, ni date de naissance, ni
  photo, ni résultat. Page sans connexion : `/verifier/:code` sur `app.rewayahacademy.com`, hors indexation.
  Douze signes sur 32 symboles : on ne devine pas un code.
- **Retrait** (`retirer_attestation`, `evaluation.attester`, motif obligatoire) : la ligne reste, `etat` devient
  `retiree` partout. Une attestation n'est jamais modifiée : on la retire et on en émet une autre.

### 4.4 Émission

`confirmer_resultat` d'un examen de fin des bases validé appelle `private.ev_emettre_attestation(p_evaluation,
p_acteur)` **dans la même transaction**, si le réglage `evaluation.attestation_active` est vrai (faux par défaut).
Signataires : réglage `evaluation.attestation_signataires` (`[{"nom": "", "fonction": ""}]`, vide par défaut ; vide :
aucune émission, `donnees.attestation = null` et `params.attestation = 'non_emise'`). Quand le directeur aura validé
le texte dans `docs/current/TEXTES-VALIDES/` et rempli les signataires, `emettre_attestations_en_attente`
(`evaluation.attester`) émet celles des examens déjà confirmés. Aucune attestation n'est jamais émise sans examen
confirmé.

---

## 5. Le lien avec l'existant

### 5.1 Ce qu'on réutilise

| Existant | Emploi |
| :--- | :--- |
| Table `public.evaluations` (0023), ses index, sa RLS | **la** table des évaluations, étendue (§2.3) |
| `progression_historique` et son déclencheur `private.socle_decision_niveau` | la seule écriture de l'étape (§2.6) |
| `private.fixer_entree_etape`, `private.jour_academie`, `private.eleve_placable`, `private.eleve_voit_dates`, `private.dates_etape`, `private.etape_publiee_equivalente` | dates, bornes, qui est élève (un adulte titulaire élève a le rôle `guardian` : `eleve_placable` le sait) |
| `public.eleves_sans_etape` (raison `attente_entretien`) | la règle « qui a besoin d'un entretien » ; la lecture elle-même reste à l'ancien écran |
| `student_profiles.diagnostic_statut`, `niveau_declare` | enfin tenus (§2.6) |
| `sessions`, `session_participants`, `autoriser_jeton_video`, `autoriser_jeton_video_eleve`, les fonctions Edge de la salle | la visio, sans rôle nouveau (§1.4) |
| Modèle `v1a_entretiens` (`entretiens`, `mes_entretiens`, `consigner_entretien`, `private.entretien_personne_occupee`, `private.personnel_actif`, `private.entretien_cote_permis`) | la forme d'une séance désignée, le contrôle d'occupation, le côté |
| Socle `CONTRAT-V1` (`ge_ouvrir`, `ge_conclure`, `ge_refuser`, `ge_verrouiller`, `ge_journal`, `ge_notifier_*`, catalogue des gestes) | toutes les conventions |
| `private.ge_eleves_base` (PERSONNES), `private.ge_placement_refus` (PLACEMENT), `classes_conseillees`, `profils_semblables` (MOTEURS) | effectif officiel, règle de genre, orientation, sélection groupée |
| `lib/features/apprendre/onglet_livret.dart` (état vide honnête) | rempli par `EV-E3` |
| `lib/core/candidature/entretiens_direction_supabase.dart`, `features/admin_candidature/entretiens_du_jour.dart` | modèle de la carte « à mener aujourd'hui » et de l'entrée dans la salle par l'identifiant de séance |
| Branches `claude/point-de-seance`, `claude/suivi-eleve` | **rien pour ce chantier** (point 0.12). Quand le point de fin de séance sera livré, ses marques « À renforcer » pré-rempliront `points_a_renforcer` d'un petit bilan : hors de ce document |

### 5.2 Ce qui est remplacé (une seule version)

| Existant | Sort |
| :--- | :--- |
| `public.planifier_evaluation`, `enregistrer_resultat_evaluation`, `annuler_evaluation` (rôle `admin`, résultat choisi à la main) | remplacées par les gestes du §5.4. Dans la migration `…176000`, **installée après la fusion du nouvel écran** : `REVOKE EXECUTE … FROM authenticated` et commentaire « retirée le … ». Les fonctions restent en base (aucun `DROP`) |
| `public.evaluations_admin()` | remplacée par `lister_evaluations` ; même retrait |
| `public.lire_resultats_evaluations(uuid)` (jamais appelée par l'application : vérifié) | remplacée par `livret_eleve` et `evaluations_eleve` ; même retrait |
| `lib/features/admin_pedagogie_evaluations/evaluations_page.dart`, `lib/core/admin/service_evaluations.dart` | supprimés par `EV-E1` ; `Routes` `/admin/pedagogie/evaluations` redirige vers `/admin/evaluations` (G3) |
| `public.decider_placement`, `decider_placement_depuis`, `progression_promouvoir`, écrans `admin_pedagogie_diagnostics` et `admin_pedagogie_progression` | **gardés** en vague 2 (ils servent le lot PLAN-DE-CLASSE et la correction manuelle par le super administrateur). Doublon partiel avec la dispense et la confirmation : §6, D8 |
| `evaluation_publications`, `private.evaluation_codes`, `publier_evaluation`, `changer_affichage_evaluation`, `evaluation_publiee_lignes`, `mes_evaluations_publiees` (codes `EV-NNNN`, décision du 12/10) | **non touchés, non employés** : une liste de résultats par classe contredit la charte du 12/11 (« ni classement ni comparaison »). Les retirer est une décision du directeur (§6, D7) |

### 5.3 Migrations (plage `20261210170000` à `20261210179999`)

Chaque fichier suit `CONTRAT-V1.md` §5 : `$preflight$` (socle et dépendances présents, lot pas déjà installé),
`$postflight$` (propriétaire, `search_path`, droits, RLS), sans `BEGIN` ni `COMMIT`, sans `DELETE` ni `TRUNCATE`.

| Fichier | Contenu | Mots `DROP` |
| :--- | :--- | :-- |
| `20261210170000_ev_socle.sql` | CHECK `sessions_session_type_check` (+ `'evaluation'`) ; tables du §1.2 ; colonnes, index et deux CHECK de `evaluations` (§2.3) ; `evaluation_recours` ; capacités (`UPDATE … SET disponible = true` pour les trois, `INSERT … ON CONFLICT DO NOTHING` pour `evaluation.attester`) ; réglages `app_config` (`ON CONFLICT (key) DO NOTHING`) ; fonctions privées `ev_peut_evaluer`, `ev_ouvrir`, `ev_inscription_refus`, `ev_evaluateur_refus`, `ev_calculer_resultat`, `ev_eleve_a_evaluer` | 3 |
| `20261210171000_ev_exclusions.sql` | les retouches **par ancrage** des fonctions et vues existantes qui doivent ignorer `session_type = 'evaluation'`, d'après l'inventaire `EV-S0` (liste de départ ci-dessous). Relecture Fable obligatoire | 0 |
| `20261210172000_ev_gestes_organiser.sql` | gestes d'organisation (§5.4, A) et leurs lignes du catalogue | 0 |
| `20261210173000_ev_gestes_evaluer.sql` | gestes d'évaluation et de confirmation (B, C), déclencheur `groupe_membres_z_ev_redater`, balayage `private.ev_balayer` et sa tâche `pg_cron` `ev_balayage` (`*/15 * * * *`) | 0 |
| `20261210174000_ev_lectures.sql` | lectures (E) et signaux `evaluation_a_faire`, `etape_a_confirmer` | 0 |
| `20261210175000_ev_recours_attestations.sql` | recours (D), `attestations`, `verifier_attestation`, émission, retrait | 0 |
| `20261210176000_ev_anciennes_portes.sql` | retrait des droits des anciennes fonctions (§5.2) ; **après** la fusion de `EV-E1` | 0 |

Réglages créés (`app_config`, tous modifiables sans migration) : `evaluation.capacite_seance` 6 ;
`evaluation.duree_entree_minutes` 45 ; `evaluation.duree_examen_minutes` 30 ; `evaluation.interruption_longue_jours`
92 ; `evaluation.delai_points_jours` 14 ; `evaluation.delai_verification_jours` 21 ; `evaluation.delai_examen_jours`
28 ; `evaluation.recours_delai_jours` 14 ; `evaluation.correction_jours` 7 ; `evaluation.examen_evaluateur_distinct`
vrai ; `evaluation.examen_second_regard` vrai ; `evaluation.attestation_active` faux ;
`evaluation.attestation_signataires` `[]`.

**Liste de départ de l'inventaire `EV-S0`** (relevée en production le 29/11 ; l'agent la complète par
`pg_proc.prosrc ~ 'session_participants'`, `~ 'teacher_id'` sur `sessions`, les vues, les tâches `pg_cron` et les
fonctions Edge, puis classe chaque objet : « ignore déjà », « à retoucher », « effet voulu ») :

| Objet | Pourquoi il compte | Attendu |
| :--- | :--- | :--- |
| `private.fac_seances_essai` | compte toute séance tenue d'un `student` comme séance d'essai facturable | ignorer `evaluation` |
| `private.pai_eleves_presents`, `public.mes_revenus_enseignant`, les fonctions de paie qui les lisent | paie par élève présent | ignorer `evaluation` (D3) |
| `public.x217_sessions_cloture_tresorerie` | clôture de trésorerie | ignore déjà (`standard`, `child`) : à prouver |
| `private.ses_cloturer_seances_echues` (tâche `ses_cloture_auto`) | clôture automatique | à lire : clôt-elle sans effet d'argent ? |
| `private.remplacement_auto_passer` (tâche `remplacement_auto`), les fonctions `remplacement_*`, SNT (`seances_reportees`) | alerte de remplacement à toute l'équipe, « Séance reportée » | ignorer `evaluation` : un évaluateur ne se remplace pas par une alerte |
| `private.tache_minute` et les rappels de séance | « votre cours commence » | ignorer, ou effet voulu si le texte ne dit pas « cours » |
| vues `mes_seances_v`, `session_peers_v`, `presence_seance_v` | listes de cours, présence | `mes_seances_v` ignore `evaluation` (l'entrée se fait par `mes_evaluations`) ; les deux autres : à lire |
| `private.presence_mesure`, les compteurs d'absences, `private.cahier_*`, `public.retard_en_direct`, `public.noter_sortie_app` | présence et cahier de la classe | aucune absence de cours née d'une évaluation |
| `public.guard_session_overlap`, `public.guard_session_participant_cap` | chevauchement, plafond de participants | **effet voulu** (un élève ne peut pas être en cours et en évaluation) ; vérifier que le plafond admet 6 élèves |
| `public.budget_observation`, `public.rejoindre_observation`, `public.assister_seance` | observation par un tuteur ou la direction | un tuteur n'observe pas une évaluation en vague 2 (il est à côté de l'enfant) ; à prouver : refus propre |
| `private.entretien_personne_occupee`, `private.candidat_engagement_en_cours`, `public.calendrier_retrait_conflits` (filtrent `standard`, `child`) | « personne occupée » | **ajouter** `evaluation` : un évaluateur en évaluation est occupé |
| Edge `_shared/fermeture_salle.ts` (`TYPES_DE_COURS`) | ferme une salle restée sans enseignant | **ajouter** `evaluation` (des enfants ne restent pas seuls) |
| Edge `create-room-token`, `livekit-webhook`, `salle-gestes` | jeton, ouverture, gestes | à lire : rien ne doit exiger `groupe_id` |

La preuve ne repose pas sur la relecture seule : le scénario `scenarios_ev_etancheite.sql` (§5.6) compte les lignes
de toutes les tables d'argent, de paie, de présence, de remplacement et de report **avant et après** une séance
d'évaluation tenue, puis une séance où l'évaluateur n'est pas venu, tâches planifiées jouées : aucun écart toléré.

### 5.4 Fonctions (conventions de `CONTRAT-V1.md` §1 : réponse uniforme, motif, clé `uuid`, verrous, journal)

Verrous, dans cet ordre : foyer, élève, classe d'évaluation (`private.ge_verrouiller('classe_evaluation', id)`), puis
`SELECT … FOR UPDATE` sur la ligne `evaluations`. Journal : `private.ge_journal` avec `cible_type = 'eleve'`
(ou `'classe'` pour une classe d'évaluation) et `details.evaluation`. Commentaire de chaque fonction :
`'V2-S-EVALUATION: guard_type=CAPACITE:<code>; … date=…'` (`guard_type=DESIGNATION` pour les gestes ouverts aux
personnes désignées, `guard_type=FOYER` pour ceux de la famille).

**A. Organiser** (`evaluation.organiser`)

| Geste | Signature | Refus propres |
| :--- | :--- | :--- |
| Créer une classe d'évaluation | `creer_classe_evaluation(p_nature text, p_type_public text, p_genre_public text, p_langue text, p_libelle text, p_capacite smallint, p_evaluateurs uuid[], p_motif text, p_cle uuid) -> jsonb` | `evaluateur_non_autorise`, `evaluateur_autre_cote` (avec `params.profil`) |
| Désigner, retirer des évaluateurs | `designer_evaluateurs(p_classe uuid, p_ajouter uuid[], p_retirer uuid[], p_motif text, p_cle uuid) -> jsonb` | idem ; `evaluateur_a_une_seance` (on ne retire pas celui qui mène une séance à venir) |
| Planifier une séance | `planifier_seance_evaluation(p_classe uuid, p_debut timestamptz, p_duree_minutes integer, p_evaluateur uuid, p_second_regard uuid, p_motif text, p_cle uuid) -> jsonb` | `debut_passe`, `academie_fermee`, `evaluateur_non_designe`, `evaluateur_occupe`, `second_regard_requis` (examen, réglage vrai), `second_regard_identique` |
| Déplacer une séance, changer qui la mène | `deplacer_seance_evaluation(p_seance uuid, p_debut timestamptz, p_duree_minutes integer, p_evaluateur uuid, p_second_regard uuid, p_motif text, p_cle uuid) -> jsonb` | les mêmes ; `seance_commencee` ; `eleve_occupe` (liste dans `params.eleves`) |
| Annuler une séance | `annuler_seance_evaluation(p_seance uuid, p_motif text, p_cle uuid) -> jsonb` | `seance_commencee` |
| Inscrire des élèves | `inscrire_a_evaluation(p_selection jsonb, p_type text, p_classe uuid, p_seance uuid, p_motif text, p_cle uuid) -> jsonb` | par élève : les codes de `ev_inscription_refus`, `pas_encore_accepte`, `examen_non_propose` (information, ne bloque pas la direction) |
| Affecter à une séance | `affecter_a_seance(p_evaluations uuid[], p_seance uuid, p_motif text, p_cle uuid) -> jsonb` | `seance_pleine`, `eleve_occupe`, `evaluateur_est_l_enseignant`, `evaluateur_deja_juge` |
| Retirer un élève | `retirer_d_evaluation(p_evaluation uuid, p_motif text, p_cle uuid) -> jsonb` | `etat_incompatible` |
| Clore la classe d'évaluation | `clore_classe_evaluation(p_classe uuid, p_motif text, p_cle uuid) -> jsonb` | `evaluations_ouvertes` (`params.nombre`) |

`p_selection` : le format de `MOTEURS.md` §5.6 (`{"ids": [{"sorte": "eleve", "id": "…"}]}` ou `{"groupe_cle": …}`),
50 élèves au plus. `p_type` : `initiale`, `certification` ou `reevaluation` (`periodique` refusé : un petit bilan ne
s'organise pas). `p_seance` nul : les évaluations naissent `proposee`. Chaque élève dans son bloc, réponse par
ligne, codes `fait`, `fait_partiel`, `aucun_inscrit`, comme `placer_plusieurs`. La capacité de l'action `evaluer`
de `profils_semblables` est `evaluation.organiser` (`MOTEURS.md` §7.2 proposait `eleves.evaluer` : le contrat
prévaut).

Effets de `planifier_seance_evaluation` : une ligne `sessions` (§1.4), une ligne `classe_evaluation_seances`, une
ligne `session_participants` `admin_visible` pour le deuxième regard ; `evaluation_a_mener` à l'évaluateur et au
deuxième regard. Effets de l'affectation : `session_id`, `statut = 'planifiee'`, `date_prevue`, `evaluateur_id` et
`second_regard_id` recopiés de la séance, une ligne `session_participants` `student` ; `evaluation_planifiee` à la
famille ; `diagnostic_statut = 'planifie'` pour une entrée.

**B. Proposer, évaluer** (personnes désignées, par `private.ev_ouvrir` ; ou `evaluation.evaluer`)

| Geste | Signature | Qui | Refus propres |
| :--- | :--- | :--- | :--- |
| Proposer un élève à l'examen | `proposer_evaluation(p_eleve uuid, p_type text, p_cle uuid) -> jsonb` | l'enseignant effectif de sa classe de cours, ou `evaluation.organiser` | `pas_votre_eleve`, `deja_inscrit`, `eleve_sans_etape` |
| Enregistrer un petit bilan | `enregistrer_petit_bilan(p_eleve uuid, p_resultat jsonb, p_confirmer boolean, p_cle uuid) -> jsonb` | l'enseignant effectif de sa classe de cours, ou `evaluation.evaluer` | `pas_votre_eleve`, `etape_sans_petit_bilan`, `eleve_sans_etape`, `verification_trop_tot` (avant `prochaine_verification_le` du précédent ; `params.le`) |
| Tirer l'épreuve | `tirer_epreuve(p_evaluation uuid, p_cle uuid) -> jsonb` | `ev_peut_evaluer` | `etat_incompatible` ; rejouée, rend le même tirage |
| Enregistrer un résultat (entrée, examen, réévaluation) | `enregistrer_resultat(p_evaluation uuid, p_version integer, p_resultat jsonb, p_confirmer boolean, p_cle uuid) -> jsonb` | `ev_peut_evaluer` | `deja_decide` (version), `etat_incompatible`, refus de forme du §2.5 |
| Corriger un résultat non confirmé | `corriger_resultat(p_evaluation uuid, p_version integer, p_resultat jsonb, p_motif text, p_cle uuid) -> jsonb` | son auteur, ou `evaluation.evaluer` | `resultat_confirme`, `delai_depasse` (`evaluation.correction_jours` après `date_realisee`) |
| Déclarer l'épreuve non tenue | `declarer_non_tenue(p_evaluation uuid, p_cause text, p_cle uuid) -> jsonb` | `ev_peut_evaluer`, ou `evaluation.organiser` | `p_cause` : `eleve_absent`, `panne`, `evaluateur_absent` |
| Consigner la séance | `consigner_seance_evaluation(p_seance uuid, p_issue text, p_motif text, p_cle uuid) -> jsonb` | celui qui la mène, ou `evaluation.organiser` | `seance_non_passee` |

Ces gestes n'exigent pas de motif, sauf la correction (l'enseignant ne fait pas de corvée ; le résultat est son
propre motif). `donnees` rend toujours `{"evaluation": {"id", "version", "statut", "resultat", "publie": bool,
"aConfirmer": bool, "prochaineVerificationLe"}}`.

`private.ev_balayer()` (toutes les 15 minutes, idempotente) : pour chaque séance d'évaluation finie depuis plus du
délai de grâce existant (`grace_after_end_minutes`) et sans issue, pose `tenue` si celui qui mène est entré
(`session_events`), sinon `evaluateur_absent` ; toute évaluation de la séance encore `planifiee` revient à
`proposee` (`reports + 1`), avec `evaluation_reportee` à la famille et un événement aux responsables.

**C. Confirmer, publier** (`evaluation.publier`)

| Geste | Signature | Refus propres |
| :--- | :--- | :--- |
| Confirmer un résultat | `confirmer_resultat(p_evaluation uuid, p_version integer, p_depuis date, p_motif text, p_cle uuid) -> jsonb` | `deja_decide`, `rien_a_confirmer`, `resultat_ecarte`, `etape_absente_du_programme` (le déclencheur a refusé le code d'étape), `date_future`, `date_sous_plancher` |
| Écarter un résultat et demander une réévaluation | `ecarter_resultat(p_evaluation uuid, p_version integer, p_motif text, p_cle uuid) -> jsonb` | `resultat_confirme` |
| Dispenser de l'entretien d'entrée | `dispenser_evaluation_entree(p_eleve uuid, p_etape uuid, p_depuis date, p_motif text, p_cle uuid) -> jsonb` | `eleve_deja_place` (une ligne `progression_historique` existe : passer par une entrée, type `correction`), `etape_inconnue` |

`confirmer_resultat` : motif facultatif (`p_motif_requis = false`). `donnees` : `{"evaluation": {…}, "etape": {"id",
"nom", "dateLimite"}, "attestation": {"id", "numero"} | null, "sansClasse": bool}` ; quand `sansClasse` est vrai,
l'écran enchaîne sur les classes conseillées.

**D. Recours et attestations**

| Geste | Signature | Garde |
| :--- | :--- | :--- |
| Demander une réévaluation | `demander_reevaluation(p_evaluation uuid, p_motif text, p_cle uuid) -> jsonb` | la famille ou l'adulte (compte valide ; `public.est_du_foyer` et élève mineur, ou l'élève lui-même) ; même forme de réponse, sans `ge_ouvrir` |
| Décider un recours | `decider_recours(p_recours uuid, p_decision text, p_motif text, p_cle uuid) -> jsonb` | `evaluation.publier` |
| Retirer une attestation | `retirer_attestation(p_attestation uuid, p_motif text, p_cle uuid) -> jsonb` | `evaluation.attester` |
| Émettre les attestations en attente | `emettre_attestations_en_attente(p_motif text, p_cle uuid) -> jsonb` | `evaluation.attester` |
| Vérifier une attestation | `verifier_attestation(p_code text) -> jsonb` | **`anon` et `authenticated`** ; `STABLE` ; aucune autre fonction de ce chantier n'est ouverte à `anon` |

**E. Lectures** (`STABLE` ; curseur, tri et total selon `CONTRAT-V1.md` §3.2)

| Lecture | Signature | Garde |
| :--- | :--- | :--- |
| Élèves à évaluer à l'entrée | `eleves_a_evaluer(p_filtres jsonb, p_curseur text, p_taille integer) -> jsonb` | `evaluation.organiser` |
| Évaluations, par vue | `lister_evaluations(p_vue text, p_filtres jsonb, p_curseur text, p_taille integer) -> jsonb` ; vues : `a_planifier`, `planifiees`, `a_confirmer`, `publiees`, `recours` | `evaluation.organiser`, ou `evaluation.publier` pour `a_confirmer` et `recours` |
| Une évaluation | `lire_evaluation(p_evaluation uuid) -> jsonb` | `eleves.voir`, ou `ev_peut_evaluer` |
| Aperçu de la phrase | `apercu_resultat(p_evaluation uuid, p_eleve uuid, p_type text, p_resultat jsonb) -> jsonb` (`{"resultat", "prochaineVerificationLe", "aConfirmer"}`) | `ev_peut_evaluer` |
| Classes d'évaluation | `lister_classes_evaluation(p_vue text, p_curseur text, p_taille integer) -> jsonb` ; vues : `a_venir`, `passees`, `closes` | `evaluation.organiser` |
| Une classe d'évaluation | `lire_classe_evaluation(p_classe uuid) -> jsonb` (évaluateurs, séances, élèves par séance, places) | `evaluation.organiser`, ou évaluateur désigné |
| Évaluateurs possibles | `evaluateurs_possibles(p_classe uuid, p_debut timestamptz, p_duree_minutes integer) -> jsonb` (chaque ligne : `conforme`, `raisons`) | `evaluation.organiser` |
| Compteurs | `compteurs_evaluation() -> jsonb` (`{"aEvaluer", "aPlanifier", "aConfirmer", "recours"}`, `null` sans la capacité) | direction |
| Évaluations d'un élève | `evaluations_eleve(p_eleve uuid) -> jsonb` | `eleves.voir` (tout), ou enseignant effectif de sa classe de cours (publié seulement, sans note interne) |
| Mes évaluations à mener | `mes_evaluations_a_mener(p_jours integer) -> jsonb` | toute personne désignée |
| Mes évaluations (élève, famille) | `mes_evaluations() -> jsonb` (à venir : séance, heure, élève, type ; sans nom d'évaluateur) | élève adulte, tuteur |
| Le livret | `livret_eleve(p_eleve uuid) -> jsonb` (`{"resultats": […], "attestations": […], "voitDates": bool}`) | l'élève lui-même, ou le tuteur d'un mineur de son foyer |

Signaux réservés par `CONTRAT-V1.md` §3.2, définis ici (fonctions privées lues par les listes du lot PERSONNES,
qui les ajoute à ses réponses dans une retouche d'une ligne, par ce lot) :

| Signal | Prédicat |
| :--- | :--- |
| `evaluation_a_faire` | `private.ev_eleve_a_evaluer(p_eleve)` : §2.1, et aucune évaluation `initiale` non annulée ; **ou** une évaluation `proposee` de l'élève |
| `etape_a_confirmer` | une évaluation `realisee`, `confirme_le` nul, `ecartee_le` nul, et (`resultat = 'reussi'` ou `type = 'initiale'`) |

### 5.5 Côté Dart et écrans

Règles de `CONTRAT-V1.md` §4 : dossier `lib/core/gestion_eleves/`, ports, adaptateurs, faux dans
`test/support/gestion_eleves/`, un widget lit une capacité. Ports : `port_evaluations.dart` (`PortEvaluations` :
direction et évaluateurs), `port_livret.dart` (`PortLivret` : famille et élève), `port_attestations.dart`.
Préfixes de traduction (ajout seulement, trois langues) : `ge.evaluation.*`, `ge.livret.*`, `ge.attestation.*`,
plus une phrase `ge.codes.<code>` par code de refus de ce document.

| Écran | Adresse | Pour qui | Contenu |
| :--- | :--- | :--- | :--- |
| Évaluations | `/admin/evaluations?vue=…` | direction (`evaluation.organiser` ou `evaluation.publier`) | cinq vues (À évaluer, À planifier, Planifiées, À confirmer, Recours) plus « Classes d'évaluation » ; liste selon `DECISION-LISTES` (au moins 10 lignes à 1440 × 900) ; sélection groupée → « Inscrire à une évaluation » |
| Classe d'évaluation | `/admin/evaluations/classes/:classeId` | direction, évaluateurs désignés | évaluateurs, séances, élèves par séance, « Planifier une séance », « Rejoindre » |
| Fiche d'évaluation | `/evaluations/:evaluationId` | évaluateur, direction | l'élève, l'étape, la grille du type (objectifs à toucher, parties, tirage), la phrase calculée, « Enregistrer », « Confirmer » si capacité |
| Dossier de l'élève, section « Évaluations et résultats » | `/admin/eleves/:eleveId` | direction | historique, résultat en attente, « Évaluer », « Dispenser », classes conseillées après une entrée |
| Barre latérale | domaine « Classes » | direction | sous-lien « Évaluations » avec la somme `aPlanifier + aConfirmer + recours` |
| Aujourd'hui de l'enseignant | carte « Évaluations à mener » | enseignant désigné | séance, heure, élèves, « Rejoindre », « Ouvrir la fiche » |
| Fiche d'un élève de la classe | existante (`fiche_groupe/fiche_eleve_enseignant.dart`) | enseignant | « Faire le petit bilan », « Proposer à l'examen », résultats publiés |
| Accueil de la famille, de l'adulte, de l'enfant | carte « Évaluation prévue » | famille, élève | type, jour et heure (sans date avant 10 ans), « Rejoindre » (même chemin que pour un cours : tuteur pour un enfant) |
| « Mon livret » | onglet existant d'« Apprendre » | famille, élève | résultats publiés (§3.3), attestations, « Demander une réévaluation » (famille ou adulte seulement) |
| Attestation | `/livret/attestations/:id` | famille, adulte, direction | la page, « Télécharger » |
| Vérification | `/verifier/:code` | tout le monde, sans connexion | §4.3 |

Chaque écran a ses cinq états (chargement, contenu, vide, erreur, hors ligne), se mesure à 1280, 1366, 1440 et 390,
en arabe RTL, clair et sombre ; jamais une colonne de téléphone étirée sur ordinateur ; une seule barre de
défilement ; aucune fenêtre par-dessus pour lire. Confirmer une étape et retirer une attestation sont des actions
sensibles : attendues, avec animation (`DECISION-FLUIDITE`). La salle n'est pas modifiée ; si l'essai de `EV-E2`
montre qu'elle exige une classe (titre, fiche de séance, point de fin de séance), le correctif se limite à
admettre `groupe_id` nul et s'écrit dans la PR avec sa capture.

### 5.6 Scénarios de preuve

SQL, sur la pile locale (`supabase/tests/`), chacun avec des élèves fictifs :

| Fichier | Ce qu'il prouve |
| :--- | :--- |
| `scenarios_ev_etancheite.sql` | une séance d'évaluation tenue, puis une où l'évaluateur n'est pas venu, tâches planifiées jouées : **zéro** ligne nouvelle de paie, de facture, de séance d'essai, d'absence de cours, de remplacement, de report de séance ; l'élève garde sa classe de cours |
| `scenarios_ev_salle.sql` | `autoriser_jeton_video` : celui qui mène reçoit `teacher` ; l'élève inscrit `student` (enfant par `autoriser_jeton_video_eleve`) ; le deuxième regard `admin_visible` ; un enseignant non désigné, un élève non inscrit, un tuteur observateur sont refusés ; un élève suspendu pour paiement est refusé (D4) |
| `scenarios_ev_delegation.sql` | un `associe` aux capacités par défaut crée une classe d'évaluation et désigne un enseignant ; cet enseignant écrit le résultat d'un élève de cette classe ; il est refusé (42501) pour un élève d'une autre classe d'évaluation ; un `associe` sans `evaluation.publier` ne confirme pas |
| `scenarios_ev_entree.sql` | inscription, séance, résultat, confirmation : une ligne `diagnostic_initial`, `eleve_etape_en_cours` à l'étape choisie, `diagnostic_statut = 'fait'` ; l'élève sans classe est redaté à son entrée en classe ; une date posée par `decider_placement_depuis` n'est pas redatée |
| `scenarios_ev_petit_bilan.sql` | les trois issues calculées par le serveur ; `a_revoir` publié tout de suite sans changement d'étape ; `reussi` invisible de la famille avant confirmation, puis étape suivante avec sa date limite comptée du jour de la confirmation ; étape 4 refusée ; l'enseignant d'une autre classe refusé |
| `scenarios_ev_examen.sql` | proposition par l'enseignant ; l'enseignant de la classe refusé comme évaluateur ; deuxième regard exigé ; tirage stable ; les trois issues ; non tenue = aucun résultat, `reports` augmente |
| `scenarios_ev_concurrence.sql` | deux confirmations en même temps : la seconde lit `deja_decide` avec `par` et `le` ; même clé rejouée : `rejoue = true`, une seule ligne `progression_historique` |
| `scenarios_ev_lectures.sql` | la famille ne lit ni note interne, ni nom d'évaluateur, ni résultat non publié, ni résultat écarté ; un adulte du foyer ne lit pas un autre adulte ; un enfant de 6 à 9 ans n'a aucune date |
| `scenarios_ev_recours.sql` | délai, pas de recours contre `reussi`, la réévaluation remplace, l'auteur de la première ne peut pas mener la seconde |
| `scenarios_ev_attestation.sql` | aucune émission réglage éteint ; émission à la confirmation réglage allumé ; `verifier_attestation` par `anon` ne rend que les cinq champs ; retrait |
| `scenarios_ev_droits.sql` | `has_function_privilege` : `anon` n'exécute que `verifier_attestation` ; RLS active sans politique sur les tables nouvelles ; les anciennes portes sont fermées après `…176000` |

Essai du directeur en production (après fusion et installation), sans lequel rien n'est « fait » :

1. Depuis le dossier d'un élève de test qui « dit lire », « Évaluer » : créer une classe d'évaluation, se désigner,
   planifier une séance dans dix minutes.
2. Rejoindre la salle comme évaluateur ; l'élève de test la rejoint ; le Mushaf s'ouvre.
3. Écrire le résultat d'entrée, confirmer : l'élève passe à l'étape choisie ; les classes conseillées s'affichent ;
   le placer.
4. Côté tuteur : lire le résultat dans « Mon livret », avec les mots du §3.3.
5. Comme enseignant de la classe : faire un petit bilan validé ; comme direction : le confirmer ; voir l'étape
   suivante et sa date limite, comptée de ce jour (c'est la preuve du lot 12 du plan pédagogique).
6. Vérifier dans Finance qu'aucune facture ni paie n'est née de la séance d'évaluation.

---

## 6. Ce qui reste au directeur, avec la recommandation

| # | Question | Recommandation | Si le directeur dit autre chose |
| :-- | :--- | :--- | :--- |
| D1 | Une classe d'évaluation est-elle une ligne des classes de cours (`groupes`) ? | **Non** : objet à part, même salle, mêmes outils, même mot (§1.1, faits à l'appui) | passer par `groupes` oblige à retoucher le paiement d'entrée, la règle « une seule classe », 10 déclencheurs de `groupe_membres` et 190 lectures : plusieurs semaines et un risque sur l'argent |
| D2 | Un collaborateur peut-il confier une évaluation à un enseignant sans passer par le super administrateur ? | **Oui**, par désignation sur une classe d'évaluation (§2.2) ; l'enseignant n'évalue que ces élèves-là | sinon seul le super administrateur délègue, une capacité à la fois |
| D3 | L'évaluateur est-il payé pour une séance d'évaluation, et combien ? | **Rien d'automatique en vague 2** : la séance ne paie ni ne facture ; le nombre de séances menées par personne est lisible, pour décider ensuite | une règle de paie se décide et s'écrit dans `DECISION-TARIFS` avant tout code |
| D4 | Un élève suspendu pour impayé peut-il passer une évaluation ? | **Non** (règle de la salle inchangée). Un nouvel élève sans facture en retard entre normalement | une exception se code dans `autoriser_jeton_video` : à éviter |
| D5 | L'étape d'entrée posée par un évaluateur vaut-elle sans confirmation de la direction ? | **Non** : un toucher de la direction dans « À confirmer » ; un mauvais placement coûte trois semaines | réglage à ajouter : confirmation automatique des entrées |
| D6 | Examen : évaluateur autre que l'enseignant de la classe, et deuxième regard obligatoire (charte, « ARBITRÉ ») ? | **Oui aux deux**, par réglages allumés. Aujourd'hui l'équipe compte un seul administrateur : tant que personne d'autre n'est désigné, aucun examen ne peut se tenir, et c'est dit à l'écran | éteindre `evaluation.examen_second_regard` |
| D7 | Les listes de résultats par classe sous codes `EV-NNNN` (décision du 12/10, jamais employées) : les garder ? | **Les retirer** : la charte du 12/11 interdit toute comparaison ; « Mon livret » les remplace | ne rien toucher : elles restent, sans écran |
| D8 | Les pages Diagnostics et Progression de la Pédagogie (placement et promotion à la main, super administrateur) : les garder à côté de la page Évaluations ? | **Les garder en vague 2** (correction manuelle), puis les fondre dans le dossier de l'élève au lot de ménage | les supprimer dès `EV-E1` : la correction manuelle disparaît avec elles |
| D9 | Attestation : image et PDF d'une page fabriqués par l'application (ajout du paquet `pdf`) ? | **Oui** ; à défaut, image seule | un PDF fabriqué par le serveur : un lot de plus |
| D10 | Texte de l'Attestation des bases, nom et fonction du signataire | à écrire avec `marque-rewayah`, à valider par le directeur, à déposer dans `TEXTES-VALIDES/` ; **rien n'est émis avant** | — |
| D11 | Une attestation d'inscription (pour une école, une administration) ? | **Plus tard**, sur demande réelle d'une famille | un lot à part, avec son texte validé |
| D12 | Le deuxième regard paraît dans la salle sous « Administration Rewayah », sans son nom | **Accepté en vague 2** (aucune retouche de la salle) | un rôle de salle nouveau : lot à part, retouche de la salle et des fonctions Edge |
| D13 | L'orientation après les bases (mémoriser ou lire), décidée le 13/10 | **Attendre** la validation du programme d'après les bases ; d'ici là, le message neutre | — |
| D14 | Le tuteur peut-il assister à l'examen « si la direction ouvre la séance » (12/10) ? | **Pas en vague 2** : l'enfant se connecte depuis l'appareil du tuteur, qui est à côté de lui | un lot à part (observation d'une séance sans classe) |

---

## 7. Découpage en lots

Ordre : `EV-S0` → `EV-S1` → `EV-S2` → (`EV-E1`, `EV-E2`) → `EV-S3` → `EV-E3` → `EV-S4` → `EV-C1` → `EV-S5`.
Préalables de tous : socle `20261210115000` installé ; lots PERSONNES, PLACEMENT et MOTEURS installés (pour
`ge_eleves_base`, `ge_placement_refus`, `classes_conseillees`). Chaque lot : une PR en brouillon dont la
description commence par ce qui est faux ou non prouvé ; les huit cases de `SUIVI.md` ; sa ligne dans
`REGISTRE-LOTS.md` le jour même. La tâche `V2-S-EVALUATION` de `LIGNE/taches.json` couvre `EV-S0` à `EV-S3`,
`V2-E-EVALUATION` couvre `EV-E1` à `EV-E3`, `V2-CERTIFICATS` couvre `EV-S4`, `EV-C1` et le livret.

| Lot | Contenu | Fini quand |
| :--- | :--- | :--- |
| **EV-S0** · inventaire (lecture seule, aucun code) | Le tableau complet des objets qui lisent une séance (§5.3) : fonctions SQL, vues, tâches planifiées, fonctions Edge, classés « ignore déjà », « à retoucher », « effet voulu », avec la ligne de code citée | le fichier `docs/current/GESTION-ELEVES/LIGNE/rapports/EV-S0-INVENTAIRE.md` existe ; chaque objet de la liste de départ et chaque objet trouvé en plus a son classement ; les inconnus sont nommés ; relu par Fable |
| **EV-S1** · socle et étanchéité | `…170000_ev_socle.sql`, `…171000_ev_exclusions.sql`, la retouche de `_shared/fermeture_salle.ts` | `scenarios_ev_etancheite`, `scenarios_ev_salle`, `scenarios_ev_droits` verts sur la pile locale ; tests Deno de `fermeture_salle` verts ; compte des mots `DROP` écrit dans la PR (3) ; relecture Fable ; installé en production et vérifié : les cours existants s'ouvrent, se paient et se clôturent comme avant (une séance réelle observée) |
| **EV-S2** · entrée et orientation | `…172000` ; de `…173000` : `enregistrer_resultat` (entrée), `confirmer_resultat` (entrée), `dispenser_evaluation_entree`, `declarer_non_tenue`, `consigner_seance_evaluation`, `ev_balayer`, le déclencheur de redatage ; de `…174000` : les lectures de la direction et de l'évaluateur, `mes_evaluations`, les deux signaux | `scenarios_ev_delegation`, `scenarios_ev_entree`, `scenarios_ev_concurrence` verts ; chaque geste a sa ligne dans `private.gestes_catalogue` ; installé et vérifié en production par une lecture : `compteurs_evaluation().aEvaluer` égale le nombre recalculé à la main par une requête jointe à la PR (13 élèves « disent lire » le 29/11, dont ceux qui ont déjà une étape décidée sont à retrancher) |
| **EV-E1** · écrans de la direction | page Évaluations, page d'une classe d'évaluation, fiche d'évaluation (entrée), section du dossier, sous-lien et compteur de la barre, événements du §3.4, redirection et suppression de l'ancienne page (liste des fichiers dans la PR) | cinq états, mesures et captures dans `docs/current/captures/E2E/EV-E1/` ; test des mots interdits vert ; la suite de vérification du dépôt verte ; aperçu Vercel essayé par le pilote de bout en bout (inscrire, planifier, écrire, confirmer, placer) |
| **EV-E2** · évaluateur et salle | carte « Évaluations à mener », entrée dans la salle par la séance, carte « Évaluation prévue » de la famille et de l'élève, **essai réel de la salle sans classe** (enseignant, adulte, enfant par le tuteur) | l'essai est filmé ou capturé à chaque rôle ; tout écart de la salle est listé et corrigé dans la PR, ou nommé comme blocage ; le micro d'un enfant ne s'ouvre pas avant l'arrivée de l'évaluateur (preuve) |
| **EV-S3** · petit bilan et examen | le reste de `…173000` : `proposer_evaluation`, `enregistrer_petit_bilan`, `tirer_epreuve`, `enregistrer_resultat` et `confirmer_resultat` (petit bilan, examen), `corriger_resultat`, `ecarter_resultat`, `apercu_resultat`, `evaluations_eleve` | `scenarios_ev_petit_bilan`, `scenarios_ev_examen`, `scenarios_ev_lectures` verts ; la table de la charte §3.4 et §4.6 est couverte cas par cas ; relecture Fable de la confirmation |
| **EV-E3** · enseignant et livret | « Faire le petit bilan », « Proposer à l'examen » sur la fiche d'un élève de la classe ; grilles du petit bilan et de l'examen dans la fiche d'évaluation ; « Mon livret » rempli ; relevé de la langue des objectifs (point 0.10) | un petit bilan se fait en moins de 20 secondes pour un élève validé (mesuré) ; « Mon livret » montre le résultat avec les mots du §3.3 dans les trois langues ; un enfant de 6 à 9 ans ne voit aucune date (capture) ; `REPRISE-PROGRAMME-PEDAGOGIQUE.md`, ligne du lot 12, mise à jour |
| **EV-S4** · recours | `…175000`, partie recours ; « Demander une réévaluation » dans le livret ; vue Recours | `scenarios_ev_recours` vert ; un recours de test traité de bout en bout sur l'aperçu |
| **EV-C1** · attestations | `…175000`, partie attestations ; page de l'attestation, téléchargement, page publique de vérification ; proposition de texte remise au directeur | `scenarios_ev_attestation` vert ; la page de vérification, sans connexion, ne montre que les cinq champs (capture) ; le réglage reste **éteint** en production tant que D10 n'a pas de réponse datée, et c'est écrit dans `SUIVI.md` |
| **EV-S5** · anciennes portes | `…176000`, après la fusion de `EV-E1` | `scenarios_ev_droits` (seconde partie) vert ; aucune fonction retirée n'est appelée par `lib/` (recherche jointe à la PR) |

Le plus court chemin vers un premier usage réel est `EV-S0`, `EV-S1`, `EV-S2`, `EV-E1`, `EV-E2` : l'entretien
d'entrée et l'orientation vers une classe. Le petit bilan, l'examen, le recours et l'attestation suivent, et
rien en production ne les appelle encore (aucune évaluation, aucune sourate validée le 29/11).
