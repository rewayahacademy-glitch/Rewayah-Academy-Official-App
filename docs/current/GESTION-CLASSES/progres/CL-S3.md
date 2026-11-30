# CL-S3 GESTES : contrat serveur-écrans et progrès (30/11/2026)

Migrations `20261210201000` à `20261210201300` (à installer dans cet ordre), scénarios `supabase/tests/scenarios_cl_s3.sql`
et `supabase/tests/concurrence_cl_s3.sh` (deux sessions réelles, hors CI). Le dossier d'une classe (CL-E3) se construit sur ce
fichier. Les sept gestes **enveloppent** les fonctions de production, relues en production le 30/11/2026 (`execute_sql`,
`prosrc`, lecture seule) ; aucune de leurs règles n'est réécrite, aucune n'est supprimée, aucune ne change de signature ni de
type de retour.

## Ce qui est faux, non prouvé ou bloqué

1. **Aucune installation en production n'a été faite** (règle du lot). Preuve = Postgres nu seulement ; rien n'est « fait »
   avant la preuve du directeur.
2. **La partie argent de `fermer_classe` est bloquée** (décisions D3 et D4 du directeur non prises). Le geste n'écrit ni ne
   défait aucune ligne de facture, de paie ni de remboursement (prouvé : comptes de `factures_mensuelles`, `versements_paie`,
   `remboursements_paiement`, `repartitions_paiement` identiques avant et après, scénario D12). Fermer une classe en cours de
   mois laisse la facturation exactement comme `cloturer_groupe` la laissait.
3. **Les anciennes fonctions ont une garde retouchée par ancrage** (obligatoire : sinon un collaborateur muni de la capacité est
   refusé par la fonction qu'enveloppe le geste). `app_role() = 'admin'` y devient `private.a_capacite('classes.gerer')` ou
   `('seances.gerer')`. Le super administrateur garde exactement son droit ; **mais un collaborateur muni de `classes.gerer` ou de
   `seances.gerer` peut désormais appeler aussi ces anciennes fonctions directement** (même précédent que `ajouter_eleve_groupe`,
   `20261210140200`). Liste au §« Réutilisé ».
4. **« Débutant » n'est défini nulle part** : le réglage `groupe.capacite_debutant` (4) existe, la décision D8 (« exactement 4 »)
   est seulement recommandée. Le geste prend pour débutants les niveaux `debut_lettres` et `lettres_avec_aide`
   (`private.cl_niveaux_debutants()`, un seul endroit à changer) ; à confirmer par le directeur. Une classe de débutants n'a que
   la capacité du réglage : `creer_classe` et `regler_classe` refusent toute autre valeur (`capacite_debutant`).
5. **L'origine `regroupement` n'applique pas la capacité des débutants** : `creer_classe_depuis_regroupement` fixe la capacité au
   réglage du public (5 ou 6) et exige autant de demandeurs ; la changer reviendrait à réécrire sa règle.
6. **Une classe créée « à la main » exige un enseignant** (l'ancienne fonction `creer_classe_creneaux_admin` en exige un) ; une
   classe sans enseignant ne naît que d'un regroupement. Aucune ancienne fonction ne crée une classe sans enseignant à la main.
7. **L'arabe reste acceptable comme langue de cours** : la liste `langues_cours` le dit actif et la décision D6 n'est pas prise ;
   le geste ne le bloque pas.
8. **Règle R5 (aucun chevauchement pour l'élève) non vérifiée** quand un créneau change : aucune ancienne fonction ne la vérifie
   (constat 12 de l'étude), le geste ne l'ajoute pas. Les séances reportées en attente d'une classe fermée ne sont pas traitées
   (V7). AR5 (classe vide sans séance) et la pause d'une classe sont au lot CL-S4.
9. **Motif facultatif pour `fixer_date_seance` et `designer_remplacant`** (écart assumé du contrat §1.4 : décider d'une date de
   rattrapage ou d'un remplaçant n'a rien à justifier ; le journal garde le motif s'il est donné). Tous les autres gestes
   exigent un motif de 3 à 500 signes.
10. **Aucun de ces gestes n'est appelable par un agent IA** (`agent = 'jamais'` au catalogue ; un agent reçoit `42501`).
11. **Le message brut d'un refus d'une ancienne fonction** est rendu dans `params.detail` (mots-clés techniques, parfois une
    phrase de la porte), pour l'ingénieur ; l'écran n'affiche que `code` (clé `ge.codes.<code>`).

## Conventions communes

- Tous les gestes : `SECURITY DEFINER`, `search_path = ''`, `VOLATILE`, propriétaire `postgres`, `EXECUTE` à `authenticated`
  seulement (`anon`, `service_role`, `agent_ro` : aucun, prouvé par `has_function_privilege`).
- **Capacité absente** (enseignant, tuteur, collaborateur sans la capacité, anon) : exception `42501` (HTTP 403), rien n'est écrit.
  Une clé d'idempotence nulle : `22023`.
- **Tout refus métier est un `ok: false`** avec un code stable, journalisé (`private.ge_journal`, `issue = 'refuse'`, cible
  `classe`), jamais enregistré pour l'idempotence. Une écriture faite avant le refus est annulée (sous-transaction) : un geste
  est tout ou rien.
- **Réponse** : `{ok, code, message: "ge.codes.<code>", params, donnees, rejoue}`. `donnees.classe` = `{id, libelle, numero}`.
- **Idempotence** : `p_cle uuid` obligatoire ; même clé et mêmes paramètres : la réponse enregistrée avec `rejoue: true`, rien
  de refait ; même clé et autre chose : `cle_deja_utilisee`.
- **Concurrence** : verrou de classe (`private.ge_verrouiller('classe', id)`) ; l'état est relu après le verrou ; une classe
  déjà fermée par une autre personne : `deja_decide` avec `par` (« Prénom N. ») et `le` (UTC).
- **Journal** : une ligne par geste abouti (`private.ge_journal`, cible `classe`, motif, détails) et une ligne `audit_logs`
  (`log_sensitive_access`, en plus de celle de l'ancienne fonction appelée).
- **Notifications** : les gestes n'en ajoutent aucune ; elles partent des déclencheurs existants (`notifications_classe_*`,
  différés, une seule fois par destinataire), prouvé au scénario F1.
- **Codes communs** du contrat §1.2 (`fait`, `deja_fait`, `deja_decide`, `motif_requis`, `cle_deja_utilisee`, `introuvable`,
  `etat_incompatible`, `parametre_invalide`). Codes ajoutés par ce lot, à traduire par l'écran : `langue_inconnue`,
  `capacite_debutant` (`params.capacite`), `capacite_sous_effectif`, `creneaux_invalides`, `creneau_existant`,
  `creneau_introuvable`, `dernier_creneau`, `genre_invalide`, `nom_deja_pris`, `classe_indisponible`, `classe_fermee`,
  `chevauchement`, `enseignant_incompatible`, `enseignant_indisponible`, `remplacant_incompatible`, `remplacement_deja_pris`,
  `seance_indisponible`, `date_invalide`, `date_fermee`, `date_deja_fixee`, `regroupement_introuvable`, `regroupement_incoherent`,
  `offre_introuvable`, `effectif_offre_invalide`, `eleve_sans_preference`, `placement_impossible` (+ `params.lignes`),
  `regle_refusee` (tout refus qu'aucun code ne couvre ; lire `params.detail`).
- **Capacités** : `classes.gerer` (créer, changer l'enseignant, régler, créneaux, fermer) : super administrateur, ou accordée ;
  **pas par défaut** pour un collaborateur. **`seances.gerer`** (nouvelle capacité, rubrique `classes`, ordre 5, délégable,
  **donnée par défaut aux collaborateurs**, AR12) : `fixer_date_seance`, `designer_remplacant`. Le catalogue passe de 42 à
  43 capacités, les valeurs par défaut des collaborateurs de 14 à 15.

## Les sept gestes

### 1. `public.creer_classe(p_origine text, p_donnees jsonb, p_motif text, p_cle uuid) -> jsonb`

Capacité `classes.gerer`. Origines et `p_donnees` :

| Origine | Clés de `p_donnees` | Fonction enveloppée |
| :--- | :--- | :--- |
| `main` | `type_public` (`enfant`, `adulte`), `genre` (`hommes`, `femmes`, `mixte`), **`langue`** (code de `langues_cours` actif, obligatoire, AR4), `creneaux` (`[{jour 1-7, heure 0-23, duree 15-240}]`, 1 à 7), `enseignant` (uuid), facultatifs : `niveau` (`debut_lettres`, `lettres_avec_aide`, `lecture_lente`, `lecture_courante`, `memorisation_partielle`), `libelle`, `capacite` (1 à 6), `fuseau` (IANA) | `creer_classe_creneaux_admin`, puis `groupes.langue_code` et `niveau`, puis la porte `verifier_affectation_enseignant_base` (langue de l'enseignant) |
| `proposition` | comme `main`, plus `eleves` (uuid, au plus la capacité) : placés dans la même transaction par `private.ge_pl_placer` (la porte du placement, exige aussi `classes.placer`) ; **tout ou rien** : un élève refusé annule la classe (`placement_impossible`, `params.lignes`) | idem |
| `regroupement` | `regroupement` (uuid de `c11bis_id_regroupement`), `libelle` facultatif | `creer_classe_depuis_regroupement` (la clé `p_cle` sert aussi de clé de l'ancienne fonction) ; classe **sans enseignant**, langue et niveau du regroupement, demandeurs intégrés |
| `offre` | `offre` (uuid), `enseignant`, `eleves` (uuid[]), `libelle` facultatif ; exige `classes.placer` | `publier_groupe_depuis_offre` (`offre_id` et `langue_code` posés) |

Capacité : classe de débutants = `groupe.capacite_debutant` ; sinon `capacite` demandée, sinon `groupe.capacite_enfant`
(5) ou `groupe.capacite_adulte` (6).
Réponse `fait` : `donnees = {classe, phase, origine}` (`phase` de `private.cl_phase`). Refus : `parametre_invalide`
(`params.champ`), `langue_inconnue`, `capacite_debutant`, `creneaux_invalides`, `enseignant_incompatible`,
`enseignant_indisponible`, `chevauchement`, `regroupement_introuvable`, `regroupement_incoherent`, `offre_introuvable`,
`effectif_offre_invalide`, `eleve_sans_preference`, `placement_impossible`, `regle_refusee`.
Notifié (déclencheurs existants) : l'enseignant (`classe_creee`, `enseignant_affecte`) ; origine `regroupement` : les familles
(`classe_validee`) ; origines `proposition` et `offre` : les familles (`classe_creee`, `eleve_inscrit`), les enfants de 6 à 9 ans
jamais.

### 2. `public.changer_enseignant_classe(p_classe uuid, p_enseignant uuid, p_motif text, p_cle uuid) -> jsonb`

Capacité `classes.gerer`. Classe sans enseignant : `affecter_enseignant_classe_c11bis` (la classe devient `active`, séances
générées) ; classe qui en a un : `reaffecter_enseignant_classe` (séances à venir au nouvel enseignant). Même enseignant :
`deja_fait`.
`donnees = {classe, ancien, nouveau, seancesReaffectees, phase}`. Refus : `introuvable`, `etat_incompatible` (classe fermée),
`enseignant_incompatible` (genre, langue, plafonds ; `params.detail` dit la raison : `plafond_classes_atteint`…),
`enseignant_indisponible`, `chevauchement`, `classe_indisponible`.
Notifié : familles (`enseignant_change`, une fois), ancien et nouvel enseignant ; première affectation : familles
(`enseignant_affecte`).

### 3. `public.regler_classe(p_classe uuid, p_changements jsonb, p_motif text, p_cle uuid) -> jsonb`

Capacité `classes.gerer`. `p_changements` : une ou plusieurs clés parmi `nom`, `capacite` (1 à 6), `langue` (code actif),
`genre` (`hommes`, `femmes`, `mixte` ; **`mixte` = classe mixte**). Nom et capacité : `modifier_groupe` (7 paramètres, l'horaire
ne bouge pas ; refuse une capacité sous l'effectif) ; genre : `regler_genre_classe_admin` ; langue : écriture de
`groupes.langue_code` puis la porte de langue de l'enseignant. Rien à changer : `deja_fait`. Clé inconnue : `parametre_invalide`
(`params.champ`). `donnees = {classe, phase}` ; le journal garde l'état avant et après.
Refus : `langue_inconnue`, `capacite_debutant`, `capacite_sous_effectif`, `genre_invalide`, `nom_deja_pris`,
`enseignant_incompatible` (genre ou langue de l'enseignant en place), `introuvable`, `etat_incompatible`.
Notifié : aucun événement propre (un changement de genre, de nom ou de capacité n'en émet pas aujourd'hui).

### 4. `public.modifier_creneaux_classe(p_classe uuid, p_operations jsonb, p_motif text, p_cle uuid) -> jsonb`

Capacité `classes.gerer`. `p_operations` : 1 à 7 opérations appliquées dans l'ordre, **toutes ou aucune** :
`{"op":"ajouter","jour","heure","duree"}` (`ajouter_creneau_classe_admin`), `{"op":"modifier","jour","heure","nouveau_jour",
"nouvelle_heure","nouvelle_duree"}` (`modifier_creneau_classe_admin` : séances de l'ancien créneau annulées avec le motif,
séances régénérées), `{"op":"retirer","jour","heure"}` (`retirer_creneau_classe_admin`, jamais le dernier créneau).
`donnees = {classe, creneaux: [{jour, heure, duree}], resultats: [{rang, op, seances}]}`.
Refus : `creneaux_invalides`, `creneau_existant`, `creneau_introuvable`, `dernier_creneau`, `enseignant_indisponible`,
`chevauchement`, `introuvable`, `etat_incompatible` ; `params.rang` donne l'opération en cause.
Notifié : familles et enseignant (`creneau_change`, une fois), `seance_annulee` pour les séances annulées.

### 5. `public.fermer_classe(p_classe uuid, p_nature text, p_motif text, p_cle uuid) -> jsonb`

Capacité `classes.gerer`. `p_nature` : `fusionnee`, `faute_eleves`, `scindee`, `fin`, `erreur` (colonne nouvelle
`groupes.nature_fermeture`). Appelle `cloturer_groupe` (élèves sortis, classe fermée, séances à venir annulées), puis pose la
nature et **le motif sur chaque séance annulée** (`sessions.motif_annulation = 'fermeture de la classe (<nature>) : <motif>'`,
300 signes au plus). Une classe déjà fermée : `deja_decide` (`params.par`, `params.le`) ou `etat_incompatible`.
`donnees = {classe, phase: "fermee", nature, seancesAnnulees, elevesSortis}`. **Aucune écriture d'argent (bloqué : D3, D4).**
Notifié : familles et enseignant (`classe_supprimee`, une fois).

### 6. `public.fixer_date_seance(p_report uuid, p_debut timestamptz, p_motif text, p_cle uuid) -> jsonb`

Capacité **`seances.gerer`**. Enveloppe `fixer_nouvelle_date_seance` (nouvelle séance du même enseignant, mêmes élèves, jamais
un jour de fermeture, jamais un chevauchement). Motif facultatif. `donnees = {classe, report, seance, debut}`.
Refus : `introuvable` (`params.cible = report`), `deja_decide` (déjà redatée : `par`, `le`), `date_invalide` (passée),
`date_fermee`, `chevauchement`, `classe_fermee`.
Notifié : familles et enseignant (`seance_deplacee`).

### 7. `public.designer_remplacant(p_seance uuid, p_remplacant uuid, p_hors_genre boolean, p_motif text, p_cle uuid) -> jsonb`

Capacité **`seances.gerer`**. Enveloppe `designer_remplacant_admin` à quatre paramètres (la règle unique du remplacement : jamais
un second circuit ; la clé `p_cle` sert aussi de clé à l'ancienne fonction). Motif facultatif.
`donnees = {classe, seance, remplacant}`. Refus : `introuvable` (séance), `remplacant_incompatible` (genre, ou le titulaire
lui-même), `chevauchement` (remplaçant occupé), `remplacement_deja_pris`, `seance_indisponible`.
Notifié : familles (`remplacement_pris`).

## Réutilisé, écarté

**Réutilisé tel quel (corps lus en production, jamais réécrits)** : `creer_classe_creneaux_admin`, `creer_classe_depuis_regroupement`,
`publier_groupe_depuis_offre` (et `creer_groupe` à huit paramètres qu'elle appelle), `affecter_enseignant_classe_c11bis`,
`reaffecter_enseignant_classe`, `modifier_groupe` (sept paramètres), `regler_genre_classe_admin`, `ajouter_creneau_classe_admin`
(quatre paramètres), `modifier_creneau_classe_admin`, `retirer_creneau_classe_admin`, `cloturer_groupe`,
`fixer_nouvelle_date_seance`, `designer_remplacant_admin` (quatre et trois paramètres), `private.classe_creneau_garde`,
`private.ge_pl_placer` (la porte du placement, pour les élèves d'une proposition), `private.ge_pl_classe_json`,
`app_private.verifier_affectation_enseignant_base` (langue de l'enseignant), `private.cl_phase` (CL-S2), tout le socle
(`ge_ouvrir`, `ge_refuser`, `ge_conclure`, `ge_verrouiller`, `ge_dernier_decideur`, `a_capacite`).

**Garde retouchée par ancrage (13 fonctions, `20261210201000`)** : `classes.gerer` pour `creer_classe_creneaux_admin`,
`creer_classe_depuis_regroupement`, `publier_groupe_depuis_offre`, `creer_groupe` (8), `affecter_enseignant_classe_c11bis`,
`reaffecter_enseignant_classe`, `modifier_groupe` (7), `ajouter_creneau_classe_admin` (4), `private.classe_creneau_garde`
(donc `modifier_creneau_classe_admin`, `retirer_creneau_classe_admin`, `regler_genre_classe_admin`), `cloturer_groupe` ;
`seances.gerer` pour `fixer_nouvelle_date_seance`, `designer_remplacant_admin` (4 et 3). Chaque ancre est trouvée exactement
une fois, sinon la migration s'arrête ; le commentaire `md5_functiondef` et `guard_type` de la CI est mis à jour. Les autres
anciennes fonctions (`creer_groupe` à 6 paramètres, `modifier_groupe` à 5, `ajouter_creneau_classe_admin` à 3,
`affecter_enseignant_classe`, `retirer_eleve_groupe`…) ne sont pas touchées.

**Écarté, avec la raison**
- *Réécrire ou fusionner les anciennes fonctions de création* : interdit par le lot (« ne réécris jamais sa règle ») ; elles
  continuent de répondre (scénario F4).
- *Créer une classe sans enseignant à la main* : aucune fonction de production ne le fait ; l'inventer serait une règle nouvelle.
- *Appliquer la capacité des débutants au regroupement* : voir « faux » 5.
- *Appliquer la règle R5, le contrôle de nuit, une alerte sous le minimum* : règles nouvelles, hors lot.
- *Un `UPDATE` de `groupes.niveau` dans `regler_classe`* : la liste du lot est nom, capacité, langue, genre, mixité ; le niveau
  se pose à la création.
- *Un geste de pause, de changement de classe, de scission, d'annulation d'une séance* : lot CL-S4.
- *Notifier depuis les gestes* : doublerait les déclencheurs existants (consigne « ne pas doubler », contrat §1.8).
- *Retirer l'« arabe » de `langues_cours`* : décision D6 non prise.
- *`DROP` d'aucune fonction* : aucun ; la liste des fonctions sans appelant attend CL-MENAGE.

## À installer, dans l'ordre

1. `20261210201000_cl_s3_fondations.sql` : capacité, colonne `nature_fermeture`, aides privées, gardes retouchées.
2. `20261210201100_cl_s3_creer_changer_enseignant.sql` : `creer_classe`, `changer_enseignant_classe`.
3. `20261210201200_cl_s3_regler_creneaux.sql` : `regler_classe`, `modifier_creneaux_classe`.
4. `20261210201300_cl_s3_fermer_seances.sql` : `fermer_classe`, `fixer_date_seance`, `designer_remplacant`.

Aucun `DELETE`, `DROP` ni `TRUNCATE` dans les migrations (à recompter avant `apply_migration`). Le premier fichier retouche 13
corps en production ; vérifier après installation que `anon` n'a toujours aucun `EXECUTE` sur elles.

## Preuves (Postgres 16 nu, 30/11/2026)

- `stub_auth.sql`, les 656 migrations (dont les quatre de ce lot), puis `scenarios_cl_s3.sql` : `CL-S3 OK 0, A, A bis, B, C, D, E, F`
  (une soixantaine de contrôles : nominal, refus anon, enseignant, tuteur, collaborateur sans la capacité, idempotence, journal,
  notifications, droits, anciennes fonctions).
- `concurrence_cl_s3.sh` (sessions réelles) : `CONCURRENCE OK` (fermeture à deux clés : un fait et un `deja_decide` ; même clé deux
  fois : un seul fait ; nouvelle date à deux clés : une seule séance ; deux remplaçants : un seul désigné).
- Rejeu de `scenarios_cl_s1.sql`, `scenarios_cl_s2.sql`, `scenarios_moteurs_parite.sql` : verts.
- Les 202 scénarios nommés par `ci.yml`, rejoués dans l'ordre : verts. Les 219 autres fichiers `scenarios_*.sql` : 18 échecs, dont
  15 **existent aussi sans ce lot** (base chargée sans les quatre migrations) ; les trois qui venaient du lot sont corrigés :
  `scenarios_ge_socle.sql` et `scenarios_ge_equipe.sql` (42 capacités devient 43, 14 valeurs par défaut devient 15),
  `scenarios_af_liste_blanche_volatiles.sql` (les sept gestes ajoutés à la liste blanche des fonctions volatiles).
  `scenarios_x2_15_incidents.sql` ne casse que derrière d'autres scénarios qui laissent des lignes (vert seul).
- Dette connue : `.github/workflows/ci.yml` ne rejoue pas `scenarios_cl_s3.sql` (zone interdite aux agents) ; à ajouter par le pilote.
