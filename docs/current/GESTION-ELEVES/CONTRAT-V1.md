# GESTION DES ÉLÈVES : contrat serveur-écrans de la vague 1 (CONTRAT-V1)

Tâche `V0-ARCH-CONTRAT`, 28-29/11/2026. Fait foi pour les lots `V1-S-*` (serveur) et `V1-E-*` (écrans).
Sources : `DECISIONS-ARBITREES-2026-11-28.md` (prévaut), `ETUDE-DOMAINE.md`, le code de la branche
`claude/student-management-redesign-c8uhaq` et la production lue en lecture seule le 28/11 (projet
`gggmtelinlpseweouyav`).

## 0. Ce qui est faux, inconnu ou non prouvé (à lire d'abord)

1. **Rien de ce contrat n'est codé ni testé.** C'est une spécification. Les signatures des fonctions existantes
   citées ont été relues en production ; les fonctions nouvelles n'existent pas.
2. **Un collaborateur ne peut rien faire aujourd'hui sur les élèves.** En production : 1 compte `admin`, 0 compte
   `associe`. Toutes les portes existantes exigent `app_role() = 'admin'`, et toutes les politiques RLS de la
   direction aussi. Un collaborateur (`associe`) ne lit donc **aucune table** : il ne passera que par les
   fonctions `SECURITY DEFINER` de ce contrat. Les pages nouvelles ne lisent jamais une table directement.
3. **« Super administrateur » = tout compte de rôle `admin` au compte valide** (décision structurante, §2.1).
   La table `private.super_admin_kyc` (exception de genre pour les pièces d'identité) n'est pas cette notion et
   n'est pas touchée. Conséquence : créer un second compte `admin` lui donne tout ; un collaborateur est toujours
   un `associe` (ou un enseignant, un comptable) avec des capacités.
4. **Décider une admission par un collaborateur exige de retoucher le moteur des candidatures**
   (`private.mission_acteur`, `private.mission_droit`, lus par 6 lectures des candidatures des enseignants). C'est le
   point le plus risqué de la vague (§3.3, PL-0) ; relecture Fable obligatoire.
5. **La correction « vue par la personne » dépend du renouvellement de son jeton** : le serveur change le profil et
   augmente `authorization_version`, mais le jeton déjà émis garde l'ancien rôle jusqu'à son renouvellement (au
   plus sa durée de vie). L'application doit rafraîchir la session à la réception de la notification
   `compte_corrige` (§3.1, §4.6). Non prouvé tant qu'un essai réel n'est pas fait.
6. **Il n'existe aucune colonne d'année de naissance** ; K3 et K5 en créent une (`student_profiles.annee_naissance`,
   vide pour tous les élèves actuels : aucune valeur n'est devinée).
7. **Les valeurs exactes de quelques colonnes n'ont pas été relevées** (`candidatures.etat`,
   `student_concern.statut`, `demandes_horaires_famille.etat`, déclencheurs de `factures_mensuelles`). Chaque
   endroit porte la mention « à relever par l'agent » : il lit le corps installé, il n'invente pas.
8. **L'appel par un agent IA n'est pas ouvert en vague 1.** Le socle le prévoit (acteur, catalogue) ; le
   distributeur MCP est la tâche `V2-MCP`.
9. **Aucun nouveau modèle de courriel en vague 1** : la personne est prévenue dans l'application (et par
   notification poussée) ; un courriel ne part que par un modèle existant ou par la table
   `private.notification_courriel`.

---

## 1. Conventions communes à toute fonction de geste

### 1.1 Vocabulaire

- **Geste** : une fonction `public.*` qui change un état. **Lecture** : une fonction `public.*` `STABLE` qui ne
  change rien. Les deux sont `SECURITY DEFINER`, `SET search_path = ''`, propriétaire `postgres`, `EXECUTE` à
  `authenticated` seulement (`REVOKE ... FROM PUBLIC, anon, service_role, agent_ro`), prouvé par
  `has_function_privilege` dans un bloc `$postflight$` (modèle : `20261129790000_be2b_lectures_equipe.sql`).
- **Acteur** : la personne au nom de qui le geste est fait. Jamais `auth.uid()` lu directement dans un geste
  nouveau : toujours l'acteur rendu par `private.ge_ouvrir` ou `private.exiger_capacite` (§1.3), **lu une seule
  fois, au début** (certaines fonctions réutilisées échangent les claims en cours de route, voir
  `private.admission_fiches_auto`).
- Préfixe `ge_` = socle commun de la gestion des élèves.

### 1.2 Forme unique de la réponse d'un geste

Tout geste nouveau rend un `jsonb` de cette forme, et rien d'autre :

```json
{
  "ok": true,
  "code": "fait",
  "message": "ge.codes.fait",
  "params": {},
  "donnees": {},
  "rejoue": false
}
```

- `ok` : vrai si l'état voulu est atteint (y compris `deja_fait`).
- `code` : mot stable en `snake_case`, liste fermée par lot (§3) plus les codes communs ci-dessous.
- `message` : **clé de traduction**, toujours `ge.codes.<code>` ; l'écran traduit, le serveur n'écrit aucune phrase.
- `params` : valeurs à glisser dans la phrase (`par`, `le`, `prenom`, `classe`…), jamais un texte libre du serveur.
- `donnees` : ce que l'écran doit rafraîchir (identifiants, nouvelle phase…).
- `rejoue` : vrai si la réponse vient de la clé d'idempotence (rien n'a été refait).

Codes communs (tous lots) :

| Code | `ok` | Sens | `params` |
| :--- | :-- | :--- | :--- |
| `fait` | vrai | geste appliqué | selon le geste |
| `deja_fait` | vrai | l'état voulu était déjà là (rien écrit) | — |
| `deja_decide` | faux | une autre personne a décidé entre-temps (DÉCISIONS C6) | `par` (prénom et initiale du nom), `le` (UTC, ISO 8601) |
| `motif_requis` | faux | motif absent, de moins de 3 signes ou de plus de 500 | — |
| `cle_deja_utilisee` | faux | la même clé a servi à un autre geste ou à d'autres paramètres | — |
| `introuvable` | faux | la cible n'existe pas ou n'est pas de la bonne nature | `cible` |
| `etat_incompatible` | faux | le geste ne vaut pas dans l'état actuel | `etat` |
| `parametre_invalide` | faux | une valeur hors bornes | `champ` |

Ce qui **lève une exception** au lieu de rendre une réponse : l'absence de capacité (`ERRCODE 42501`, PostgREST
rend 403) et une clé d'idempotence nulle (`22023`). Aucune autre exception ne doit sortir d'un geste : toute
règle métier refusée est un `ok: false` avec son code. Les gestes **existants** gardent leur forme actuelle
(`{erreur: …}`, `{statut: …}`, `void`) ; l'adaptateur Dart les traduit (§4.2).

### 1.3 La garde de capacité : une seule

```
private.ge_acteur() -> TABLE (profile_id uuid, role text, super_admin boolean, par_agent boolean, agent_cle_id uuid)
private.a_capacite(p_capacite text) -> boolean          -- exigence positive, NULL vaut faux
private.exiger_capacite(p_capacite text) -> uuid        -- rend l'acteur, ou lève 42501
```

`private.ge_acteur()` rend une ligne au plus :

- **une personne** : `auth.uid()` non nul, `public.app_account_valid()`, rôle du jeton (`public.app_role()`) dans
  `admin`, `associe`, `teacher`, `accountant`, et pas un compte officiel (`private.comptes_officiels`) ;
- **un agent IA** (vague 2) : `auth.uid()` nul, rôle du jeton `service_role`, et les deux réglages de
  transaction `ge.agent_emetteur` (le profil qui a émis la clé Praxis) et `ge.agent_cle` posés par le
  distributeur après `private.praxis_porte`. L'acteur est alors **la personne qui a émis la clé**, marquée
  `par_agent = true`. Une session `authenticated` a toujours un `auth.uid()` : elle ne peut pas emprunter ce
  chemin, même en posant ces réglages.

`private.a_capacite(c)` :

1. acteur `super_admin` (rôle `admin`) : vrai pour toute capacité du catalogue ;
2. sinon, la ligne active de `private.capacites_accordees` pour (acteur, capacité) décide : `accordee` vrai,
   `retiree` faux ;
3. sinon (aucune ligne), la valeur par défaut du catalogue (`defaut_collaborateur`), **seulement pour le rôle
   `associe`** ; un enseignant ou un comptable n'a que ce qu'on lui accorde ligne par ligne ;
4. une capacité `delegable = false` n'est jamais vraie hors super administrateur ;
5. pour un agent : en plus, le geste doit être marqué `agent = 'agir'` dans le catalogue des gestes (vérifié par
   `private.ge_ouvrir`).

Toute fonction (geste ou lecture) commence par cette garde. Une garde par rôle (`app_role() = 'admin'`) n'est plus
écrite dans une fonction nouvelle.

### 1.4 Motif

Paramètre `p_motif text`, obligatoire pour tout geste qui change un état : 3 à 500 signes après `btrim`, sinon
`motif_requis`. Écrit dans le journal, jamais montré à la famille (la famille reçoit un événement, pas le motif
interne). Exceptions sans motif : accepter une demande (geste existant), attribuer un dossier à soi-même.

### 1.5 Clé d'idempotence

Paramètre `p_cle uuid`, obligatoire, créé par l'écran (un UUID v4 par intention de l'utilisateur, gardé pendant
les nouveaux essais). Table `private.ge_idempotence (acteur_id, cle)`. Même acteur, même clé, même geste, mêmes
paramètres : la réponse enregistrée est rendue avec `rejoue: true`, rien n'est refait. Même clé avec autre chose :
`cle_deja_utilisee`. Un **refus** n'est pas enregistré : la personne corrige et renvoie la même clé.
Les gestes existants gardent leur clé `text` (`p_cle_idempotence`, `p_cle_envoi`).

### 1.6 Concurrence

- Ordre des verrous, toujours le même, pour ne jamais se bloquer : **foyer, puis élève, puis classe**, identifiants
  croissants à l'intérieur d'un même type. Verrou consultatif de transaction
  `pg_advisory_xact_lock(hashtextextended('ge:<type>:<uuid>', 0))`, puis `SELECT … FOR UPDATE` sur la ligne.
  Les classes gardent en plus leur verrou existant (`'classe-famille:' || cle`) pris par `transferer_eleve` et
  `fusionner_classes`.
- L'état est **relu après le verrou**. Si une autre personne a déjà décidé : `deja_decide` avec `par` et `le`
  (lus dans `private.ge_journal` par `private.ge_dernier_decideur`). Si l'état voulu est déjà là par le même
  acteur : `deja_fait`.
- Les gestes d'admission gardent en plus leur version optimiste (`p_version_attendue`).

### 1.7 Journal

Chaque geste abouti écrit : une ligne dans `private.ge_journal` (geste, acteur, agent, cible, foyer, motif,
détails, code) et une ligne dans `audit_logs` par `public.log_sensitive_access('<geste>', '<table>', '<id>',
<details>)`. Chaque refus métier écrit une ligne `issue = 'refuse'` dans `private.ge_journal` seulement. Le
journal est à ajout seul (aucune fonction ne le modifie, aucun droit pour les rôles de l'API). Il n'est effacé
qu'avec le compte (effacement légal existant : hors de ce contrat, à raccorder en vague 2).

### 1.8 Notifications

| Fonction du socle | Destinataires | Moyen |
| :--- | :--- | :--- |
| `private.ge_notifier_famille(p_eleve uuid, p_evenement text, p_params jsonb, p_destination text, p_source_id text)` | les tuteurs actifs du foyer de l'élève ; à défaut l'élève adulte lui-même ; **jamais un mineur** | `private.push1_ajouter` (notification dans l'application, poussée par le déclencheur existant) |
| `private.ge_notifier_personne(p_profil uuid, …)` | une personne adulte nommée | idem |
| `private.ge_notifier_responsables(p_evenement text, p_foyer uuid, p_params jsonb, p_destination text, p_source_id text)` | selon le routage (§3.5, C8) ; dans le socle : tous les `admin` (comme `private.notifier_direction`) ; le lot ÉQUIPE remplace le corps | idem |

Événements nouveaux de la vague 1 (liste fermée ; les clés d'affichage sont ajoutées **par un seul lot d'écrans**,
`V1-E-BARRE-INSCRIPTIONS`, dans `lib/features/notifications/contenu_notification.dart` et les trois fichiers
`assets/i18n`) :

| Événement | Émis par | Vers | Destination (à vérifier contre `Routes`) |
| :--- | :--- | :--- | :--- |
| `compte_corrige` | COMPTES (K1, K2, K3, K5) | la personne ou sa famille | accueil du rôle |
| `enfant_ajoute` | COMPTES (K4) | les tuteurs du foyer | accueil du tuteur |
| `eleve_depart_enregistre` | PLACEMENT | la famille | accueil du rôle |
| `dossier_attribue` | ÉQUIPE | le collaborateur | `/admin/familles/<foyer>` |
| `capacites_changees` | ÉQUIPE | le collaborateur | `/admin` |
| `contact_masque` | ANTIFUITE | l'expéditeur, une fois | le fil |
| `fuite_signalee` | ANTIFUITE | les responsables (routage) | `/admin/equipe/signalements-contact` |

**Ne pas doubler** : l'entrée dans une classe, le transfert et la fusion préviennent déjà la famille (déclencheur
`notifications_classe_membres` sur `groupe_membres`, et `app_private.deplacer_membre_classe`). Les gestes de
placement n'ajoutent aucune notification à la famille. Un signalement de sécurité de l'enfant n'est jamais
notifié à la famille (C2).

### 1.9 Le catalogue des gestes, pour l'IA

Table `private.gestes_catalogue` ; lecture `public.catalogue_gestes()` (toute personne de la direction : rend les
gestes dont elle a la capacité, et tous pour le super administrateur). Chaque lot **insère ses lignes** dans sa
migration (`INSERT … ON CONFLICT (nom) DO NOTHING`).

| Colonne | Sens |
| :--- | :--- |
| `nom` | le nom exact de la fonction `public.*` |
| `capacite` | code du catalogue des capacités |
| `rubrique` | celle de la capacité |
| `description` | une phrase en français, à l'infinitif, sans jargon (lue par l'IA et par l'écran Équipe) |
| `parametres` | `jsonb` : `[{ "nom": "p_eleve", "type": "uuid", "requis": true, "sens": "…" }, …]` |
| `lecture` | vrai pour une lecture |
| `agent` | `jamais`, `preparer` ou `agir` (vague 1 : `agir` pour les lectures, `jamais` pour le reste, sauf mention) |
| `lot` | identifiant de la tâche qui l'a livré |

Le catalogue complet de la vague 1 est la réunion des tableaux « Gestes » du §3.

### 1.10 Le socle : une migration, posée avant les lots

Fichier **`supabase/migrations/20261210115000_ge_socle.sql`** (plage ÉQUIPE, moitié haute), écrit **par le pilote
ou en premier commit de `V1-S-EQUIPE`**, que les cinq autres lots serveur prennent comme base de branche. Sans
lui, aucun lot ne se rejoue sur un Postgres nu. Il ne contient aucun mot d'effacement. Contenu exact :

```sql
-- Tables (toutes : ENABLE ROW LEVEL SECURITY, aucun droit pour PUBLIC, anon, authenticated, service_role, agent_ro)
CREATE TABLE private.capacites_catalogue (
  code text PRIMARY KEY CHECK (code ~ '^[a-z]+\.[a-z_]+$'),
  rubrique text NOT NULL CHECK (rubrique IN ('inscriptions','eleves','classes','evaluation','argent',
                                             'messages','equipe','comptes','reglages')),
  ordre smallint NOT NULL,
  defaut_collaborateur boolean NOT NULL DEFAULT false,
  delegable boolean NOT NULL DEFAULT true,
  copie_super_admin boolean NOT NULL DEFAULT false,
  disponible boolean NOT NULL DEFAULT true          -- faux : capacité réservée, aucun geste ne la lit encore
);
CREATE TABLE private.capacites_accordees (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  profile_id uuid NOT NULL REFERENCES public.profiles (id),
  capacite text NOT NULL REFERENCES private.capacites_catalogue (code),
  effet text NOT NULL CHECK (effet IN ('accordee','retiree')),
  decide_par uuid NOT NULL REFERENCES public.profiles (id),
  motif text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(motif)) BETWEEN 3 AND 500),
  cle uuid NOT NULL,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  close_le timestamptz,                              -- posée quand une ligne plus récente la remplace
  UNIQUE (decide_par, cle, capacite)
);
CREATE UNIQUE INDEX capacites_accordees_active ON private.capacites_accordees (profile_id, capacite)
  WHERE close_le IS NULL;
CREATE TABLE private.gestes_catalogue (
  nom text PRIMARY KEY,
  capacite text NOT NULL REFERENCES private.capacites_catalogue (code),
  rubrique text NOT NULL,
  description text NOT NULL,
  parametres jsonb NOT NULL DEFAULT '[]'::jsonb CHECK (pg_catalog.jsonb_typeof(parametres) = 'array'),
  lecture boolean NOT NULL DEFAULT false,
  agent text NOT NULL DEFAULT 'jamais' CHECK (agent IN ('jamais','preparer','agir')),
  lot text NOT NULL
);
CREATE TABLE private.ge_idempotence (
  acteur_id uuid NOT NULL REFERENCES public.profiles (id),
  cle uuid NOT NULL,
  geste text NOT NULL,
  empreinte text NOT NULL,                           -- md5 du jsonb des paramètres
  reponse jsonb NOT NULL,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  PRIMARY KEY (acteur_id, cle)
);
CREATE TABLE private.ge_journal (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  geste text NOT NULL,
  acteur_id uuid REFERENCES public.profiles (id),
  par_agent boolean NOT NULL DEFAULT false,
  agent_cle_id uuid,
  cible_type text NOT NULL CHECK (cible_type IN ('eleve','foyer','demande','classe','collaborateur','message','reglage')),
  cible_id uuid,
  foyer_id uuid,
  issue text NOT NULL CHECK (issue IN ('fait','refuse')),
  code text NOT NULL,
  motif text,
  details jsonb NOT NULL DEFAULT '{}'::jsonb,
  cree_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp()
);
CREATE INDEX ge_journal_cible_idx ON private.ge_journal (cible_type, cible_id, cree_le DESC);
CREATE INDEX ge_journal_foyer_idx ON private.ge_journal (foyer_id, cree_le DESC) WHERE foyer_id IS NOT NULL;

-- Tables de domaine lues par plusieurs lots (donc dans le socle)
CREATE TABLE public.eleve_departs (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  eleve_id uuid NOT NULL REFERENCES public.profiles (id),
  foyer_id uuid,
  nature text NOT NULL CHECK (nature IN ('depart_famille','fin_parcours','correction_compte','radiation','majorite','autre')),
  date_effet date NOT NULL,
  motif text NOT NULL CHECK (pg_catalog.length(pg_catalog.btrim(motif)) BETWEEN 3 AND 500),
  enregistre_par uuid NOT NULL REFERENCES public.profiles (id),
  enregistre_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  annule_le timestamptz, annule_par uuid REFERENCES public.profiles (id), annule_motif text,
  reinscrit_le timestamptz
);
CREATE UNIQUE INDEX eleve_departs_un_ouvert ON public.eleve_departs (eleve_id)
  WHERE annule_le IS NULL AND reinscrit_le IS NULL;
ALTER TABLE public.eleve_departs ENABLE ROW LEVEL SECURITY;   -- aucune politique : lecture par fonctions seulement
CREATE TABLE private.foyer_responsables (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  foyer_id uuid NOT NULL REFERENCES public.households (id),
  responsable_id uuid NOT NULL REFERENCES public.profiles (id),
  attribue_par uuid NOT NULL REFERENCES public.profiles (id),
  attribue_le timestamptz NOT NULL DEFAULT pg_catalog.clock_timestamp(),
  motif text, cle uuid NOT NULL,
  clos_le timestamptz, clos_par uuid REFERENCES public.profiles (id)
);
CREATE UNIQUE INDEX foyer_responsables_un_actif ON private.foyer_responsables (foyer_id) WHERE clos_le IS NULL;

-- Colonnes ajoutées (nulles pour toutes les lignes existantes ; aucune valeur écrite)
ALTER TABLE public.student_profiles ADD COLUMN IF NOT EXISTS annee_naissance smallint
  CHECK (annee_naissance IS NULL OR annee_naissance BETWEEN 1900 AND 2100);
ALTER TABLE public.candidature_apprenants ADD COLUMN IF NOT EXISTS retire_le timestamptz;
ALTER TABLE public.candidature_apprenants ADD COLUMN IF NOT EXISTS retire_motif text;

-- Le catalogue des capacités du §2.2, mot pour mot (une ligne par code : rubrique, ordre, défaut, délégable,
-- copie, disponible), pour qu'aucun lot ne dépende de la migration d'un autre :
-- INSERT INTO private.capacites_catalogue (...) VALUES (...) ON CONFLICT (code) DO NOTHING;

-- Réglage (DÉCISIONS V11), faux par défaut
INSERT INTO public.app_config (key, value) VALUES ('classes.mixite_enfants', 'false'::jsonb)
ON CONFLICT (key) DO NOTHING;
```

Fonctions du socle (corps à écrire selon §1.3 à §1.8 ; toutes `SECURITY DEFINER`, `search_path` vide, **aucun
`EXECUTE` pour les rôles de l'API**, sauf les deux lectures publiques de la fin) :

| Fonction | Rend | Rôle |
| :--- | :--- | :--- |
| `private.ge_acteur()` | table | §1.3 |
| `private.a_capacite(text)` | `boolean` | §1.3 |
| `private.exiger_capacite(text)` | `uuid` | lève `42501` « capacite requise : <code> » |
| `private.ge_reponse(p_ok boolean, p_code text, p_params jsonb, p_donnees jsonb)` | `jsonb` | fabrique la forme du §1.2 |
| `private.ge_ouvrir(p_geste text, p_cle uuid, p_parametres jsonb, p_motif text, p_motif_requis boolean DEFAULT true)` | `jsonb` | lit la capacité du geste dans `gestes_catalogue` (geste inconnu : exception) ; exige la capacité ; refuse un geste `agent <> 'agir'` pour un agent ; contrôle le motif ; verrouille la clé ; rend `{"rejoue": <réponse>}`, `{"refus": <réponse>}` ou `{"acteur": "<uuid>", "par_agent": false, "empreinte": "<md5>"}` |
| `private.ge_refuser(p_geste text, p_ouverture jsonb, p_code text, p_params jsonb, p_cible_type text, p_cible_id uuid)` | `jsonb` | journalise le refus, rend `ok: false` |
| `private.ge_conclure(p_geste text, p_cle uuid, p_ouverture jsonb, p_code text, p_params jsonb, p_donnees jsonb, p_cible_type text, p_cible_id uuid, p_foyer uuid, p_motif text, p_details jsonb DEFAULT '{}')` | `jsonb` | enregistre l'idempotence, le journal et `audit_logs`, rend `ok: true` |
| `private.ge_dernier_decideur(p_cible_type text, p_cible_id uuid, p_gestes text[])` | `jsonb` `{par, le}` | pour `deja_decide` |
| `private.ge_verrouiller(p_type text, p_id uuid)` | `void` | §1.6 |
| `private.ge_notifier_famille`, `private.ge_notifier_personne`, `private.ge_notifier_responsables` | `integer` | §1.8 |
| `private.ge_endosser(p_profil uuid)` / `private.ge_rendre(p_sauvegarde jsonb)` | `jsonb` / `void` | échange puis rend les claims le temps d'appeler une fonction existante « au nom du titulaire » (extrait mot pour mot de `private.admission_fiches_auto`) ; **jamais pour endosser un `admin`** |
| `private.ge_foyer_de(p_profil uuid)` | `uuid` | `profiles.household_id` |
| `private.ge_titulaire_de(p_foyer uuid)` | `uuid` | `households.primary_guardian_id` |
| `private.ge_sortir_de_classe(p_eleve uuid, p_motif text, p_acteur uuid)` | `integer` | clôt toutes les appartenances actives (`left_at`, `left_by`, `left_reason`) et retire l'élève des séances à venir, **mêmes instructions que `public.retirer_eleve_groupe`**, sans garde ; employé par COMPTES et PLACEMENT |
| `public.mes_capacites()` | `jsonb` | `{"superAdministrateur": true, "role": "admin", "capacites": ["inscriptions.voir", …]}` ; `EXECUTE` à `authenticated` ; rend `capacites: []` pour qui n'est pas de la direction (jamais d'exception) |
| `public.catalogue_gestes()` | `jsonb` | §1.9 |

Squelette obligatoire d'un geste nouveau :

```sql
v_o := private.ge_ouvrir('placer_eleve', p_cle,
         pg_catalog.jsonb_build_object('eleve', p_eleve, 'classe', p_classe), p_motif);
IF v_o ? 'rejoue' THEN RETURN v_o -> 'rejoue'; ELSIF v_o ? 'refus' THEN RETURN v_o -> 'refus'; END IF;
v_acteur := (v_o ->> 'acteur')::uuid;
PERFORM private.ge_verrouiller('foyer', v_foyer);   -- foyer, puis élève, puis classe
-- relire l'état, contrôler ; un refus : RETURN private.ge_refuser('placer_eleve', v_o, 'classe_pleine', …);
-- effets
RETURN private.ge_conclure('placer_eleve', p_cle, v_o, 'fait', v_params, v_donnees, 'eleve', p_eleve, v_foyer, p_motif);
```

Commentaire de chaque fonction : `'<LOT>: guard_type=CAPACITE:<code>; … date=2026-11-29.'` (la CI lit `guard_type`).

---

## 2. Le catalogue des capacités, par rubrique

### 2.1 Qui est qui

| Mot du directeur | Dans le serveur | Capacités |
| :--- | :--- | :--- |
| Super administrateur | rôle `admin`, compte valide | toutes, toujours |
| Collaborateur | rôle `associe` (invité par `inviter_associe`), compte valide | les valeurs par défaut ci-dessous, puis ce que le super administrateur donne ou retire, une par une |
| Enseignant ou comptable à qui on délègue | rôle `teacher` ou `accountant` | aucune par défaut ; seulement ce qui est accordé ligne par ligne |
| Agent IA | clé Praxis ; agit au nom de la personne qui a émis la clé | celles de l'émetteur, bornées par `gestes_catalogue.agent` (vague 2) |

« Direction » (DÉCISIONS G2) = toute personne pour qui `private.a_capacite(<capacité du geste>)` est vrai.

### 2.2 Les capacités

`Défaut` = valeur pour un collaborateur sans décision particulière. `V1` = un geste de la vague 1 la lit ; sinon
la capacité est créée avec `disponible = false` (elle paraît grisée dans l'écran Équipe, « bientôt »), pour que le
catalogue soit complet dès maintenant.

**Inscriptions**

| Code | Permet | Défaut | Super admin en copie | V1 |
| :--- | :--- | :-- | :-- | :-- |
| `inscriptions.voir` | voir les demandes, les inscriptions interrompues, les refus | oui | non | oui |
| `inscriptions.decider` | accepter, refuser, annuler une acceptation ou un refus, accepter et placer | oui | non | oui |
| `inscriptions.contacter` | écrire par e-mail à une famille en demande, demander des précisions, ouvrir son WhatsApp | oui | non | oui |
| `inscriptions.inviter` | envoyer et relancer une invitation à une famille | oui | non | non |

**Élèves et familles**

| Code | Permet | Défaut | Copie | V1 |
| :--- | :--- | :-- | :-- | :-- |
| `eleves.voir` | listes Élèves et Familles, dossier, arbre de la famille, compteurs, journal des gestes | oui | non | oui |
| `eleves.voir_contact` | voir courriel, téléphone et WhatsApp d'une famille (lecture tracée) | oui | non | oui |
| `eleves.enregistrer_depart` | enregistrer le départ daté d'un élève décidé par sa famille, l'annuler | oui | non | oui |
| `eleves.signalements` | voir les signalements d'un élève | oui | oui (sécurité de l'enfant) | non |
| `eleves.traiter_signalements` | clore ou transmettre un signalement | non | oui | non |
| `eleves.noter` | écrire une note interne | oui | non | non |
| `eleves.pause` | accorder, terminer une pause | non | non | non |
| `eleves.suspendre` | suspendre par décision de la direction | non | oui | non |
| `eleves.radier` | radier, réinscrire | non | oui | non |
| `eleves.changer_titulaire` | changer le titulaire d'une famille | non | oui | non |

**Classes**

| Code | Permet | Défaut | Copie | V1 |
| :--- | :--- | :-- | :-- | :-- |
| `classes.voir` | voir les classes, leurs places, les classes et enseignants conseillés, les profils semblables | oui | non | oui |
| `classes.placer` | placer un élève, en placer plusieurs, le retirer d'une classe sans départ | oui | non | oui |
| `classes.transferer` | transférer un élève vers une classe parallèle | oui | non | oui |
| `classes.gerer` | créer, clore, fusionner une classe, changer d'enseignant, de créneau | non | non | oui (fusion seulement) |

**Évaluation** (vague 2, toutes `disponible = false`)

| Code | Permet | Défaut |
| :--- | :--- | :-- |
| `evaluation.organiser` | créer une classe d'évaluation, y placer des élèves, désigner les évaluateurs | oui |
| `evaluation.evaluer` | évaluer un élève, écrire le résultat | non |
| `evaluation.publier` | rendre un résultat visible de la famille | non |

**Argent** (toutes `disponible = false` en vague 1 ; les portes existantes restent réservées au rôle `admin`, et au
comptable là où elles l'admettent déjà)

| Code | Permet | Défaut | Copie |
| :--- | :--- | :-- | :-- |
| `argent.voir` | voir ce que doit un élève, une famille | non | non |
| `argent.encaisser` | consigner un paiement reçu | non | oui |
| `argent.rembourser` | décider un remboursement | non | oui |
| `argent.tarifs` | accorder une bourse, un tarif particulier | non | oui |
| `argent.annuler_facture` | annuler une facture, régler une dette | non | oui |

**Messages**

| Code | Permet | Défaut | Copie | V1 |
| :--- | :--- | :-- | :-- | :-- |
| `messages.ecrire_familles` | écrire à une famille dans l'application au nom de l'équipe | non | non | non (le fil « équipe » exige aujourd'hui le rôle `admin`) |
| `messages.annoncer` | publier une annonce | non | non | non |
| `messages.signalements_contact` | voir les messages où un contact a été masqué | non | oui | oui |
| `messages.lire_litige` | lire un fil enseignant-famille sur litige ou signalement (lecture tracée) ; `delegable = false` | non | oui | oui |

**Équipe**

| Code | Permet | Défaut | Copie | V1 |
| :--- | :--- | :-- | :-- | :-- |
| `equipe.voir` | voir les collaborateurs et leurs capacités | non | non | oui |
| `equipe.inviter` | inviter un collaborateur, révoquer une invitation | non | oui | oui |
| `equipe.capacites` | donner et retirer une capacité ; `delegable = false` | non | — | oui |
| `equipe.attribuer_dossiers` | attribuer le dossier d'une famille à un collaborateur | non | non | oui |
| `equipe.prendre_dossier` | se déclarer responsable d'un dossier libre | oui | non | oui |
| `equipe.notifications` | régler qui reçoit quelle alerte ; `delegable = false` | non | — | oui |

**Comptes**

| Code | Permet | Défaut | Copie | V1 |
| :--- | :--- | :-- | :-- | :-- |
| `comptes.corriger` | K1 à K5 | non | oui | oui |
| `comptes.fusionner` | K6 | non | oui | non |
| `comptes.supprimer` | supprimer des comptes | non | oui | non |
| `comptes.importer` | importer des inscrits | non | non | non |

**Réglages**

| Code | Permet | Défaut | V1 |
| :--- | :--- | :-- | :-- |
| `reglages.mixite_enfants` | activer les classes mixtes pour les enfants ; `delegable = false` | non | oui |
| `reglages.generaux` | les autres réglages | non | non |

Ce que le super administrateur garde par défaut (DÉCISIONS C5), dit autrement : tout ce qui porte « non » dans la
colonne Défaut, soit l'argent, la radiation, la suspension, le remboursement, le changement de titulaire, la
correction des comptes, les droits de l'équipe et les réglages. Il peut déléguer chacune, sauf les quatre
`delegable = false`.

### 2.3 Branchement sur l'existant, sans le casser

| Existant | Ce qui se passe |
| :--- | :--- |
| Rôle `associe`, `inviter_associe`, `inscrire_associe_invite`, `invitations_associe_admin` | **Inchangés.** Le correctif de l'invitation appartient à `V0-DIAG-EQUIPE` (plage `…110000-…114999`). ÉQUIPE les appelle, ne les réécrit pas |
| Missions (`private.missions`, `accorder_mission`, `private.mission_*`) | **Restent le seul droit sur les candidatures des enseignants.** Le catalogue des capacités ne contient aucune capacité de recrutement (vague 3). Deux fonctions seulement reçoivent une branche de plus pour les demandes de famille et d'adulte : §3.3, PL-0 |
| `public.capacites_candidatures()`, `com_mes_capacites()`, `capacite_decider_piece`, `private.controle_capacites` (contrôleurs) | Inchangés, sans rapport |
| Gardes `app_role() = 'admin'` des fonctions réutilisées | Remplacées **par ancrage** (une ancre trouvée une seule fois, sinon la migration s'arrête ; modèle `20261129420000`) par `private.a_capacite('<code>')`, par le lot propriétaire de la fonction (§6). Pour le rôle `admin`, rien ne change |
| Politiques RLS | **Aucune n'est modifiée.** Un collaborateur ne lit que par fonctions |
| `custom_access_token_hook` | Inchangé. Les capacités ne sont pas dans le jeton : elles sont lues à chaque appel (un retrait vaut tout de suite) |
| `private.notifier_direction` | Inchangée (tous les `admin`). Les événements nouveaux passent par `private.ge_notifier_responsables` |
| Coquille de l'associé (`app_router.dart`, « une seule page, les candidatures ») | Remplacée par une barre latérale filtrée par capacité (§4.7), par `V1-E-BARRE-INSCRIPTIONS` |

---

## 3. Les lots serveur de la vague 1

Chaque lot : ses migrations dans sa plage, son fichier `supabase/tests/scenarios_<lot>.sql` (chaque geste, chaque
refus, la concurrence, l'idempotence, un collaborateur avec et sans la capacité, un rôle `guardian` refusé), ses
lignes dans `private.gestes_catalogue`, son préfixe de traduction pour les codes (`ge.codes.<code>` est commun ;
les autres textes sous le préfixe du lot). **Aucun lot n'écrit dans `.github/`** : la ligne de `ci.yml` est donnée
au pilote.

### 3.1 V1-S-COMPTES (K1 à K5)

Plage : `20261210120000` à `20261210129999`. Fichier conseillé : `20261210120000_ge_comptes.sql`.
Capacité : `comptes.corriger` pour tout. Préfixe de traduction : `ge.comptes.`. Scénarios :
`scenarios_ge_comptes.sql`. Relecture Fable avant fusion (`V1-REVUE-FABLE-COMPTES`).

Table du lot : `private.corrections_comptes (id, geste, profile_id, foyer_id, avant jsonb, apres jsonb, preuve
text, journal_id bigint)` : l'état d'avant et d'après de chaque correction, pour pouvoir la défaire à la main.
Rien n'est supprimé : un profil d'élève retiré garde sa ligne (`student_profiles.deleted_at`).

Entrée de chaque geste : le rapport anonyme de `V0-DIAG-COMPTES` dit quels cas existent en production ; chaque
cas du rapport a son scénario.

#### Gestes

| Geste | Signature | Rend dans `donnees` |
| :--- | :--- | :--- |
| K1 | `public.changer_eleve_en_tuteur(p_profil uuid, p_motif text, p_cle uuid) -> jsonb` | `{profil, foyer, classesQuittees, facturesAnnulees, factureMoisCourant}` |
| K2 | `public.retirer_profil_eleve(p_profil uuid, p_motif text, p_cle uuid) -> jsonb` | idem |
| K2 inverse | `public.retablir_profil_eleve(p_profil uuid, p_motif text, p_cle uuid) -> jsonb` | `{profil}` |
| K3 | `public.corriger_identite(p_profil uuid, p_prenom text, p_nom text, p_genre text, p_annee_naissance integer, p_motif text, p_cle uuid) -> jsonb` (un paramètre `NULL` = inchangé) | `{profil, champsChanges: ["prenom", …]}` |
| K4 a | `public.ajouter_enfant_famille(p_foyer uuid, p_prenom text, p_nom text, p_genre text, p_annee_naissance integer, p_niveau text, p_motif text, p_cle uuid) -> jsonb` | `{eleve, matricule, foyer}` |
| K4 b | `public.rattacher_enfant_famille(p_eleve uuid, p_foyer uuid, p_motif text, p_cle uuid) -> jsonb` | `{eleve, ancienFoyer, foyer}` |
| K5 | `public.changer_type_eleve(p_eleve uuid, p_type text, p_annee_naissance integer, p_preuve text, p_motif text, p_cle uuid) -> jsonb` (`p_type` : `minor` ou `autonomous`) | `{eleve, type, effetPrix: "prochaine_facture"}` |
| Lecture | `public.apercu_correction(p_geste text, p_profil uuid, p_parametres jsonb) -> jsonb` | ce que le geste **ferait** (classes quittées, factures annulées, fils fermés, blocages) sans rien écrire ; l'écran l'affiche avant de confirmer |

#### Ce qui change pour que la correction soit réelle, table par table

Pour **K1** (un adulte inscrit comme élève devient tuteur) et **K2** (on retire le profil d'élève, le compte adulte
reste). K1 = K2 + les lignes marquées « K1 ».

| Sujet | Effet exact |
| :--- | :--- |
| Verrous | foyer, puis profil |
| Rôle (`profiles.role`) | K1 : si `student`, devient `guardian`. Une fonction `SECURITY DEFINER` de propriétaire `postgres` passe le déclencheur `guard_profile_privileged_columns`. K2 : un adulte de rôle `student` sans foyer propre devient aussi `guardian` (un compte adulte sans profil d'élève n'a pas d'autre rôle possible) ; un `guardian` reste `guardian` |
| Jeton | le déclencheur `profiles_bump_authorization_version` augmente `authorization_version` dès que le rôle ou le foyer change ; le crochet de jeton relit le profil au prochain renouvellement. Si le rôle ne change pas (tuteur qui apprenait), le jeton reste valable ; seule la revendication de présentation `tranche_age` devient `inconnu` |
| Profil d'élève (`student_profiles`) | `deleted_at = now()` ; la ligne reste (historique, et `retablir_profil_eleve` la rouvre). `private.corrections_comptes` garde l'avant |
| Foyer et titulaire (K1) | si la personne n'a pas de foyer : en créer un (`households`, fuseau de la personne, `usage_inscription = 'famille'`) et y rattacher son profil ; si son foyer n'a pas de titulaire ou si elle en est déjà la titulaire : `primary_guardian_id = p_profil`, `usage_inscription = 'famille'` ; si le foyer a **un autre** titulaire : refus `autre_titulaire` (c'est un changement de titulaire, vague 2) |
| Demande d'admission | la ligne de l'apprenant liée à ce profil (`candidature_apprenants.profil_eleve_id = p_profil`) reçoit `retire_le`, `retire_motif` ; la demande elle-même n'est ni refusée ni supprimée. `candidatures.type_code` n'est **pas** changé (la référence `CAND-…` reste) ; **à relever par l'agent** : les lecteurs de `type_code = 'eleve_adulte'` et de `households.usage_inscription` côté famille, pour confirmer que l'accueil de la personne devient bien celui d'un tuteur ; le résultat est écrit dans le rapport du lot |
| Classes | `private.ge_sortir_de_classe(p_profil, 'correction_compte', acteur)` : appartenances closes, séances à venir quittées ; le déclencheur existant clôt les demandes d'horaire liées |
| Départ | une ligne `public.eleve_departs` (`nature = 'correction_compte'`, `date_effet = aujourd'hui`) : la personne sort de la liste Élèves par la même règle que tout départ |
| Pauses | toute pause `demandee` ou `acceptee` à venir ou en cours : `statut = 'annulee'` (même instruction que `public.pause_annuler`) |
| Factures | les factures `a_financer` dont le mois est **après** le mois courant : `statut = 'annulee'`, `annulee_le`, `annulee_par`, `motif_annulation = 'correction_compte'`. La facture du **mois courant** n'est pas touchée (aucune règle d'argent nouvelle) : elle est rendue dans `donnees.factureMoisCourant` pour que le super administrateur la voie. **À relever par l'agent** : les déclencheurs de `factures_mensuelles` ; si une annulation directe est interdite ou a un effet de trésorerie, le geste ne touche à aucune facture et le dit (`facturesAnnulees: 0`, `factureFuturesARegler: n`) |
| Facturation future | plus de profil d'élève ni de classe : plus rien n'est émis (à prouver par scénario avec la fonction d'émission mensuelle) |
| Fils de messagerie | rien n'est écrit : `private.com_paires` recalcule les paires autorisées à chaque lecture ; le fil élève-enseignant reste lisible et n'accepte plus de message (scénario : `peut_ecrire` faux) |
| Matricule | `profiles.immutable_id` et `private.person_registrations` : jamais touchés (scénario : identiques avant et après) |
| Notification | `compte_corrige` à la personne (`params: {"nature": "eleve_en_tuteur"}` ou `"profil_eleve_retire"`) |

Refus de K1 et K2 : `introuvable`, `pas_eleve` (aucun profil d'élève actif), `pas_adulte` (K1 sur un profil
`minor` : passer d'abord par K5), `autre_titulaire`, `deja_fait`.

**K3, corriger l'identité** (tuteur compris). Effets : `profiles.first_name`, `last_name` (le déclencheur
`profiles_nom_propre` normalise), `gender` ; `student_profiles.annee_naissance` (seulement si la personne a un
profil d'élève) ; si le genre change : `auth.users.raw_app_meta_data.gender` pour un compte d'enfant,
`candidature_apprenants.genre` de sa ligne, et `candidatures.genre` si la personne est titulaire de la demande ;
si le nom change et que la personne est titulaire d'une demande : `candidatures.nom_complet` (la recherche le
lit). Refus : `classe_incompatible` (le nouveau genre contredit `groupes.genre_public` de sa classe active : la
retirer ou la transférer d'abord), `parametre_invalide` (`champ`), `rien_a_changer`. Notification
`compte_corrige` (`nature: "identite"`) à la personne adulte, ou aux tuteurs pour un enfant.

**K4 a, ajouter un enfant**. Effets : `private.admission_compte_enfant(titulaire, genre)` crée le compte
d'identité de l'enfant, puis `public.creer_profil_enfant(…)` est appelée **au nom du titulaire**
(`private.ge_endosser`), avec `p_age = année en cours − p_annee_naissance`, exactement comme
`private.admission_fiches_auto` ; puis `annee_naissance` et le niveau déclaré sont rangés. Les règles de
`creer_profil_enfant` s'appliquent sans copie (6 à 17 ans, prénom du titulaire refusé). Refus :
`foyer_sans_titulaire`, `age_hors_bornes`, `prenom_du_titulaire`, `dette_famille` (le déclencheur
`profiles_dette_famille` bloque l'ajout), `doublon_probable` (un enfant du foyer porte déjà ce prénom :
`params.eleve`). Notification `enfant_ajoute` aux tuteurs.

**K4 b, rattacher un enfant à la bonne famille**. Effets : `profiles.household_id` de l'enfant ;
`auth.users.raw_app_meta_data.child_of` = nouveau titulaire (le jeton de l'enfant est émis par son tuteur :
`20261024170000_jeton_eleve_par_tuteur.sql`) ; `student_profiles.titulaire_profile_id` s'il était renseigné ;
`household_id` des factures `a_financer` futures de l'enfant. Les factures passées, les messages et la demande
d'origine ne bougent pas. Refus : `pas_enfant`, `foyer_sans_titulaire`, `meme_foyer` (`deja_fait`),
`fratrie_meme_classe` (dans sa classe active se trouve un enfant du nouveau foyer), `dette_famille`.
Notification `compte_corrige` (`nature: "famille"`) aux tuteurs des **deux** foyers.

**K5, changer le type mineur ou adulte**. `p_preuve` obligatoire (3 à 500 signes : ce que la direction a vérifié,
jamais un document). Effets : `student_profiles.student_type`, `annee_naissance` ; rien d'autre n'est écrit : le
prix, la messagerie et la règle des frères et sœurs lisent ce champ, le prix change à la prochaine facture (la
facture du mois n'est pas recalculée). Refus : `classe_incompatible` (sa classe active est d'un autre
`type_public` : le retirer ou le transférer d'abord), `tuteur_requis` (passage à mineur sans titulaire autre que
lui-même dans son foyer), `est_titulaire` (un titulaire ne devient pas mineur), `deja_fait`. Notification
`compte_corrige` (`nature: "type"`) aux tuteurs, ou à l'adulte.

Exemple de réponse (K2) :

```json
{"ok": true, "code": "fait", "message": "ge.codes.fait", "params": {},
 "donnees": {"profil": "…", "foyer": "…", "classesQuittees": 1, "facturesAnnulees": 0,
             "factureMoisCourant": {"id": "…", "statut": "a_financer", "totalMineur": 5500, "devise": "USD"}},
 "rejoue": false}
```

Fonctions existantes : **appelées** sans modification (`creer_profil_enfant`, `private.admission_compte_enfant`,
`lier_apprenant_profil` si utile) ; **aucune réécrite** par ce lot. `public.corriger_mon_nom` (la personne corrige
elle-même) reste.

### 3.2 V1-S-PERSONNES (phase, signaux, listes, famille, compteurs)

Plage : `20261210130000` à `20261210139999`. Fichier conseillé : `20261210130000_ge_personnes.sql`.
Préfixe de traduction : `ge.personnes.`. Scénarios : `scenarios_ge_personnes.sql`. Lectures seulement
(`STABLE`), plus deux retouches de garde par ancrage.

#### Définitions SQL (fonctions privées, la seule vérité)

**Qui est dans l'effectif officiel.** Un élève est une ligne `student_profiles` non retirée d'un profil non
supprimé. Il est « officiel » si son compte est valide et si la dernière demande d'admission de sa famille est
acceptée (ou s'il n'y a pas de demande : comptes d'avant les admissions, importés) :

```sql
CREATE FUNCTION private.ge_eleves_base()
RETURNS TABLE (eleve_id uuid, foyer_id uuid, titulaire_id uuid, type public.student_type, officiel boolean)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
  SELECT p.id, p.household_id, coalesce(h.primary_guardian_id, p.id), sp.student_type,
         p.account_status IN ('active', 'provisional_active')
         AND coalesce((
           SELECT c.etape = 'confirmee' AND c.issue = 'en_cours'
             FROM public.candidatures c
            WHERE c.type_code IN ('famille', 'eleve_adulte')
              AND c.profile_id = coalesce(h.primary_guardian_id, p.id)
            ORDER BY c.recue_le DESC, c.id DESC
            LIMIT 1), true)
    FROM public.student_profiles sp
    JOIN public.profiles p ON p.id = sp.profile_id AND p.deleted_at IS NULL
    LEFT JOIN public.households h ON h.id = p.household_id AND h.deleted_at IS NULL
   WHERE sp.deleted_at IS NULL
     AND NOT EXISTS (SELECT 1 FROM private.comptes_officiels o WHERE o.profile_id = p.id);
$f$;
```

**La phase** (une seule valeur ; priorité de l'étude §3.1 : Parti, Suspendu, En pause, En classe, Accepté sans
classe). `v_jour` = la date du jour dans le fuseau de l'académie (`app_config` `fuseau_academie`).

```sql
CREATE FUNCTION private.ge_phase(p_eleve uuid, p_jour date)
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $f$
  SELECT CASE
    WHEN EXISTS (SELECT 1 FROM public.eleve_departs d
                  WHERE d.eleve_id = p_eleve AND d.annule_le IS NULL AND d.reinscrit_le IS NULL
                    AND d.date_effet <= p_jour)                                   THEN 'parti'
    WHEN m.en_classe AND NOT private.acces_paye(p_eleve)                          THEN 'suspendu'
    WHEN EXISTS (SELECT 1 FROM public.pauses_eleve pa
                  WHERE pa.student_id = p_eleve AND pa.statut = 'acceptee'
                    AND p_jour BETWEEN pa.debut AND pa.fin)                       THEN 'en_pause'
    WHEN m.en_classe                                                              THEN 'en_classe'
    ELSE 'accepte_sans_classe'
  END
  FROM (SELECT EXISTS (SELECT 1 FROM public.groupe_membres gm
                         JOIN public.groupes g ON g.id = gm.groupe_id AND g.ended_at IS NULL
                        WHERE gm.student_id = p_eleve AND gm.left_at IS NULL) AS en_classe) m;
$f$;
```

Notes : « Suspendu » = accès coupé pour paiement avec une place gardée (`private.acces_paye` est la seule porte ;
la suspension décidée par la direction viendra en vague 2 et prendra la même ligne). Un élève sans classe en
retard de paiement reste `accepte_sans_classe` avec le signal `paiement_retard`. Un départ à date future ne
change pas la phase avant sa date. « Dans une demande » n'est pas une phase d'élève : c'est une ligne de la liste
des arrivées. `sousPhase` est réservé (`null` en vague 1 ; « en vacances », V10, en vague 2).

**Les signaux** (plusieurs à la fois) : `private.ge_signaux(p_eleve uuid) -> text[]`, liste fermée en vague 1 :

| Signal | Prédicat |
| :--- | :--- |
| `paiement_retard` | `private.fac_etat_paiement(p_eleve) = 'en_retard'` |
| `photo_manquante` | élève `minor` sans photo au sens de `private.photo_eleve_cle(student_profiles.avatar_storage_key, profiles.photo_storage_key)` : l'avatar de `student_profiles` (écrit par `poser_photo_eleve` et `poser_ma_photo`), sinon la photo du profil, sinon rien ; une clé vide n'est pas une photo (bloque le placement, F1, corrigé le 29/11 par CL-S1 : la première rédaction citait `profiles.photo_storage_key`, que le client n'écrit jamais pour un mineur) |
| `dossier_incomplet` | `student_profiles.onboarding_fait_le IS NULL` |
| `signalement_ouvert` | une ligne `public.student_concern` de cet élève non close (**valeurs de `statut` à relever par l'agent**) |
| `demande_famille` | une pause `demandee`, ou une demande d'horaire ouverte (**valeurs de `demandes_horaires_famille.etat` à relever**) |
| `depart_prevu` | un départ ouvert dont `date_effet > p_jour` |

Réservés à la vague 2 (jamais rendus en vague 1, déjà connus de l'écran) : `absences_repetees`,
`evaluation_a_faire`, `etape_a_confirmer`, `seance_a_rattraper`, `transfert_conseille`.

**L'état d'une famille** : `private.ge_etat_famille(p_foyer uuid, p_jour date) -> text`, premier cas vrai :

```sql
SELECT CASE
  WHEN d.issue = 'refusee' AND n.officiels = 0                          THEN 'refusee'
  WHEN d.issue = 'en_cours' AND d.etape <> 'confirmee' AND d.a_completer THEN 'a_completer'
  WHEN d.issue = 'en_cours' AND d.etape <> 'confirmee'                   THEN 'demande_envoyee'
  WHEN d.id IS NULL AND n.eleves = 0                                     THEN 'inscription_interrompue'
  WHEN n.officiels > 0 AND n.actifs = 0                                  THEN 'partie'
  WHEN n.actifs > 0 AND (n.signales > 0 OR n.dette)                      THEN 'active_signal'
  WHEN n.actifs > 0                                                      THEN 'active'
  ELSE 'inscription_interrompue'
END
```

où `d` = la dernière demande d'admission du titulaire (comme dans `ge_eleves_base`) ; `d.a_completer` = une
demande de précisions est ouverte (**prédicat à recopier du corps installé de `demander_precisions_admission` et
de `private.candidature_etat_direction`, sans l'inventer**) ; `n.eleves` = élèves du foyer ; `n.officiels` = ceux
qui sont officiels ; `n.actifs` = officiels dont la phase n'est pas `parti` ; `n.signales` = actifs portant
`paiement_retard` ou en phase `suspendu` ; `n.dette` = une ligne `public.dettes_famille` non réglée. « Invitée »
(invitation envoyée, aucun compte) n'a pas de foyer : elle n'est pas un état calculé ici, elle reste dans la page
des invitations existante.

#### Curseur, tri, recherche (toutes les listes)

- `p_curseur text` opaque (base64url de `<valeur de tri>|<uuid>`), `NULL` pour la première page ; `p_taille integer`
  (défaut 50, borné 1 à 100). Tri stable : (clé de tri, identifiant). Pagination par clé, jamais par décalage.
- Réponse : `{"lignes": […], "total": 137, "suivant": "<curseur ou null>", "taille": 50}`. `total` = le nombre de
  lignes de la vue avec la recherche et les filtres (l'écran écrit « 1-50 sur 137 »).
- `p_recherche text` : normalisée par `private.cand_normaliser` (minuscules, sans accents, arabe sans voyelles) ;
  cherche dans le prénom et le nom (élève, titulaire), le courriel (`public.courriel_adresse_profil`), le matricule
  (`profiles.immutable_id`) et la référence de la demande (`candidatures.reference`). Moins de 2 signes : ignorée.
- Sans `eleves.voir_contact`, le courriel et le téléphone sont rendus `null` et la recherche par courriel est
  ignorée. Sous `public.agent_identite_masquee()`, les noms aussi (comme `fiche_eleve_direction`).
- Erreur de paramètre (`p_vue` inconnue, curseur illisible) : exception `22023`.

#### Lectures

| Lecture | Signature | Capacité |
| :--- | :--- | :--- |
| Arrivées | `public.lister_arrivees(p_vue text, p_recherche text DEFAULT NULL, p_filtre jsonb DEFAULT '{}', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 50) -> jsonb` | `inscriptions.voir` |
| Élèves | `public.lister_eleves(p_vue text, p_recherche text DEFAULT NULL, p_filtre jsonb DEFAULT '{}', p_tri text DEFAULT 'nom', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 50) -> jsonb` | `eleves.voir` |
| Familles | `public.lister_familles(p_vue text, p_recherche text DEFAULT NULL, p_filtre jsonb DEFAULT '{}', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 50) -> jsonb` | `eleves.voir` |
| Une famille | `public.lire_famille(p_foyer uuid) -> jsonb` | `eleves.voir` |
| Compteurs | `public.compteurs_gestion_eleves() -> jsonb` | une au moins de `inscriptions.voir`, `eleves.voir`, `classes.voir` (les compteurs des rubriques non permises sont `null`) |
| Journal | `public.journal_gestes(p_cible_type text, p_cible_id uuid, p_curseur text DEFAULT NULL, p_taille integer DEFAULT 50) -> jsonb` | `eleves.voir` |

`lister_arrivees`. `p_vue` : `a_decider` (défaut ; `issue = 'en_cours'` et `etape = 'recue'`, sans précisions
ouvertes), `a_completer`, `acceptees` (acceptées dont au moins un apprenant est sans classe), `refusees`,
`retirees`, `interrompues` (comptes commencés sans demande : même source que `20261130984000_pe_a4_comptes_egares`),
`toutes`. `p_filtre` : `{"type": "famille" | "eleve_adulte", "mesDossiers": true}`. Tri : `recue_le` croissant
(la plus ancienne d'abord), puis identifiant. Une ligne :

```json
{"id": "…", "reference": "CAND-00000", "type": "famille", "nom": "…", "courriel": null,
 "recueLe": "2026-11-20T10:00:00Z", "derniereActivite": "…", "etape": "recue", "issue": "en_cours",
 "vue": "a_decider", "version": 3, "langue": "fr", "foyer": "…", "responsable": {"id": "…", "nom": "…"},
 "apprenants": [{"id": "…", "prenom": "…", "age": 9, "genre": "female", "estTitulaire": false,
                 "niveau": "debutant", "langue": "fr", "moments": ["…"], "eleve": null, "phase": null,
                 "photo": false}],
 "decision": {"par": "…", "le": "…"}}
```

Les apprenants dont `retire_le` n'est pas nul ne sont pas rendus. `apprenants[].eleve` = le profil d'élève lié
(après acceptation), avec sa `phase`. Les champs de l'apprenant sont ceux de `lister_demandes_admission`
(riwaya, mémorisation… : les garder tous, mêmes noms). `decision` = `private.ge_dernier_decideur`.

`lister_eleves`. Seulement l'effectif officiel. `p_vue` : `tous` (défaut : toutes les phases sauf `parti`),
`sans_classe`, `en_classe`, `en_pause`, `suspendus`, `partis`. `p_filtre` : `{"type": "minor" | "autonomous",
"genre": "female" | "male", "signal": "<code>", "classe": "<uuid>", "foyer": "<uuid>", "mesDossiers": true}`.
`p_tri` : `nom` (défaut), `entree` (date d'entrée dans l'effectif, la plus récente d'abord), `famille` (nom du
titulaire puis prénom : sert au regroupement « par famille »). Un tuteur qui apprend paraît **une fois**, comme
élève adulte. Une ligne :

```json
{"id": "…", "matricule": "RA-26-0000", "prenom": "…", "nom": "…", "genre": "female", "type": "minor",
 "anneeNaissance": null, "photo": true, "phase": "en_classe", "sousPhase": null,
 "signaux": ["paiement_retard"],
 "classe": {"id": "…", "libelle": "…", "numero": 2, "enseignant": "…"},
 "famille": {"id": "…", "nom": "…", "membres": 3, "couleur": 4},
 "entreLe": "2026-11-02T00:00:00Z", "depart": null}
```

`famille.nom` = le nom du titulaire ; `famille.couleur` = un entier stable de 0 à 11 dérivé de l'identifiant du
foyer (`hashtext` modulo 12) ; `depart` = `{"le": "2026-12-01", "nature": "depart_famille"}` pour un parti ou un
départ prévu.

`lister_familles`. `p_vue` : `actives` (défaut : `active`, `active_signal`), `a_suivre` (`active_signal`),
`en_demande` (`demande_envoyee`, `a_completer`), `parties`, `refusees`, `interrompues`, `toutes`. `p_filtre` :
`{"mesDossiers": true}`. Une ligne :

```json
{"id": "…", "nom": "…", "etat": "active_signal", "titulaire": {"id": "…", "prenom": "…", "nom": "…"},
 "secondAdulte": true, "eleves": 2, "elevesActifs": 2, "signaux": ["paiement_retard"], "dette": false,
 "langue": "fr", "fuseau": "Europe/Paris", "couleur": 4, "responsable": null, "derniereActivite": "…"}
```

`lire_famille` (DÉCISIONS F5, l'arbre). `NULL` si le foyer n'existe pas. Forme :

```json
{"id": "…", "nom": "…", "etat": "active", "langue": "fr", "fuseau": "Europe/Paris", "couleur": 4,
 "responsable": {"id": "…", "nom": "…"},
 "titulaire": {"id": "…", "matricule": "…", "prenom": "…", "nom": "…", "genre": "female",
               "courriel": null, "whatsapp": null, "compte": "active", "apprend": true,
               "eleve": {"id": "…", "phase": "en_classe", "signaux": [], "classe": {"id": "…", "libelle": "…"}}},
 "secondAdulte": {"id": "…", "prenom": "…", "nom": "…", "compte": "active", "invitation": null},
 "enfants": [{"id": "…", "matricule": "…", "prenom": "…", "nom": "…", "genre": "male", "anneeNaissance": null,
              "photo": false, "phase": "accepte_sans_classe", "signaux": ["photo_manquante"], "classe": null,
              "depart": null}],
 "autresAdultes": [],
 "demande": {"id": "…", "reference": "CAND-00000", "etape": "confirmee", "issue": "en_cours", "version": 4},
 "argent": null,
 "echangesEnseignant": {"nombre": 0, "dernierLe": null},
 "journal": [{"le": "…", "geste": "placer_eleve", "par": "…", "parAgent": false, "cible": "…", "code": "fait"}]}
```

- `titulaire.apprend` et `titulaire.eleve` : l'adulte qui apprend est **dans** le nœud du titulaire, jamais
  recopié parmi les enfants. `autresAdultes` : adultes du foyer qui apprennent sans être titulaire ni second adulte.
- `secondAdulte.invitation` : `{"statut": "…", "expireLe": "…"}` si une invitation est en cours
  (`invitations_foyer`) et que personne n'a encore rejoint.
- `argent` : toujours `null` en vague 1 (PAIEMENT-UN, vague 2). Seuls les signaux `paiement_retard` et `dette`
  disent quelque chose de l'argent.
- `echangesEnseignant` (C1) : le nombre et la date des messages des fils foyer-enseignant, **jamais leur texte**.
- `journal` : les 20 dernières lignes de `private.ge_journal` du foyer ; la suite par `journal_gestes`.
- `courriel`, `whatsapp` : `null` sans `eleves.voir_contact` ; quand ils sont rendus, la lecture est tracée
  (`public.log_sensitive_access('famille_contact_lu', …)`).

`compteurs_gestion_eleves` :

```json
{"inscriptions": {"aDecider": 1, "aCompleter": 0, "interrompues": 3},
 "eleves": {"sansClasse": 6, "enPause": 0, "suspendus": 0, "aSuivre": 2},
 "classes": {"aOuvrir": null, "seancesReportees": null},
 "mesDossiers": 0, "calculeLe": "…"}
```

`classes.aOuvrir` et `classes.seancesReportees` sont `null` en vague 1 (le chantier CLASSES les servira) ; l'écran
n'affiche pas de compteur pour un `null`.

#### Fonctions existantes

| Fonction | Sort |
| :--- | :--- |
| `public.lister_demandes_admission(text, text, integer)` | **Remplacée** par `lister_arrivees` : plus aucun écran ne l'appelle après `V1-MENAGE`. Elle reste en base (aucun `DROP`), avec un commentaire `OBSOLETE: remplacee par lister_arrivees` posé par ce lot |
| `public.comptes_admin_page`, `comptes_admin_par_role`, `comptes_admin` | Inchangées ; elles servent encore les vues Enseignants et Direction de « Comptes ». Les vues Élèves et Familles de « Comptes » sont remplacées par `lister_eleves` et `lister_familles` |
| `public.fiche_eleve_direction(uuid)` | **Gardée, garde retouchée par ce lot** (ancre unique) : `private.a_capacite('eleves.voir')` ; courriel et téléphone du tuteur `NULL` sans `eleves.voir_contact` (seconde ancre ; si elle n'est pas unique, le lot s'arrête et le dit). Le dossier de l'élève continue de la lire ; ce lot **ajoute** à sa réponse, par une fonction d'enveloppe `public.dossier_eleve(p_eleve uuid) -> jsonb` = `fiche_eleve_direction` + `{"phase", "sousPhase", "signaux", "famille", "depart", "anneeNaissance", "journal"}` : une seule lecture pour l'écran |
| `public.whatsapp_famille_direction(uuid, uuid)` | Garde retouchée par ce lot : `eleves.voir_contact` ou `inscriptions.contacter` |
| `public.signalements_ouverts_direction()` | Inchangée (vague 2) |

Gestes du catalogue pour ce lot : les six lectures et `dossier_eleve`, toutes `lecture = true`, `agent = 'agir'`.

### 3.3 V1-S-PLACEMENT

Plage : `20261210140000` à `20261210149999`. Fichiers conseillés : `…140000_ge_placement_gardes.sql` (PL-0 et les
retouches), `…141000_ge_placement.sql` (gestes). Préfixe : `ge.placement.`. Scénarios :
`scenarios_ge_placement.sql`. Relecture Fable avant fusion (`V1-REVUE-FABLE-PLACEMENT`).

#### PL-0 : ouvrir les décisions d'admission à un collaborateur (le point risqué)

Constat (production, 28/11) : `accepter_admission` et les cinq autres gestes d'admission passent par
`private.admission_garde` (rôle `admin`), puis par `private.candidature_geste_ouvrir`, qui lit
`private.mission_acteur()` et `private.mission_droit()`. Un `associe` sans mission y est refusé. Or
`private.mission_acteur()` est aussi lue par `lire_candidature`, `voisins_candidature`,
`lire_contact_candidature`, `selection_resultats_file` et `lister_candidatures` (candidatures des enseignants).

À faire, par ancrage, dans une migration à part :

1. `private.admission_garde(p_id uuid, p_capacite text)` (nouvelle) : `private.a_capacite(p_capacite)`, puis le
   contrôle du type (`famille`, `eleve_adulte`) inchangé. L'ancienne `private.admission_garde(p_id)` devient
   `RETURN private.admission_garde(p_id, 'inscriptions.decider')`. `contacter_admission` et
   `demander_precisions_admission` appellent la version à deux arguments avec `'inscriptions.contacter'`.
2. `private.mission_droit(p_candidature, p_geste)` : une branche de plus, **seulement** pour une demande de type
   `famille` ou `eleve_adulte` : `private.a_capacite('inscriptions.decider')` (ou `inscriptions.contacter` pour les
   deux gestes de contact).
3. `private.mission_acteur()` : une troisième branche qui rend la ligne de l'acteur quand il n'est ni la direction
   ni porteur de mission et qu'il a `inscriptions.decider` ou `inscriptions.contacter`.
4. **Preuve exigée, sans laquelle le lot ne se fusionne pas** : un scénario par lecture citée ci-dessus montre
   qu'un `associe` qui n'a que `inscriptions.decider` ne lit **aucune** candidature d'enseignant (ni ligne, ni
   contact, ni voisin). Si une de ces lectures ne filtre pas ligne par ligne (`private.mission_permis`), le lot
   s'arrête, n'installe rien de PL-0, et le dit : les décisions d'admission restent alors au super administrateur
   en vague 1, et c'est annoncé au directeur.

#### Règles de placement (une fonction privée, lue par tous les gestes et par les moteurs)

`private.ge_placement_refus(p_eleve uuid, p_classe uuid) -> text[]` : la liste des incompatibilités **dures**,
vide si le placement est permis. C'est la seule source de ces règles : `ajouter_eleve_groupe`, `transferer_eleve`,
`fusionner_classes`, `placer_eleve` et les moteurs (§3.4, champ `conforme`) l'appellent.

| Code | Règle |
| :--- | :--- |
| `eleve_non_officiel` | l'élève n'est pas dans l'effectif officiel (`private.ge_eleves_base`) ou est parti |
| `classe_fermee` | `groupes.ended_at` non nul |
| `classe_pleine` | membres actifs ≥ `seuil_max` (le déclencheur `groupe_membres_cap` reste le dernier rempart) |
| `deja_en_classe` | l'élève a déjà une classe active (une seule, règle existante) |
| `type_incompatible` | `student_type = minor` et `type_public = 'adulte'`, ou l'inverse |
| `genre_incompatible` | adulte : `genre_public` contredit son genre (règle existante D5). **Enfant : refusé seulement si le réglage `classes.mixite_enfants` est faux** et que la classe est d'un autre genre, ou qu'elle contient déjà un enfant de l'autre genre quand `genre_public` vaut `indetermine` (V11) |
| `fratrie_meme_classe` | `private.fratrie_verifier` (deux enfants d'un même foyer) |
| `photo_manquante` | élève `minor` sans photo : règle unique `private.photo_eleve_cle(student_profiles.avatar_storage_key, profiles.photo_storage_key)` (F1, corrigé le 29/11 par CL-S1) ; la porte, le moteur, les signaux, la vitrine et les pastilles « photo » des listes la lisent au même endroit |
| `horaire_impossible` | une de ses séances à venir chevauche un créneau de la classe (même calcul que R5 de `transferer_eleve`) |

`private.fratrie_verifier` n'est pas réécrite ; `ge_placement_refus` l'emploie dans un bloc qui attrape son
exception.

#### Gestes

| Geste | Signature | Capacité |
| :--- | :--- | :--- |
| Placer | `public.placer_eleve(p_eleve uuid, p_classe uuid, p_motif text, p_cle uuid) -> jsonb` | `classes.placer` |
| Accepter et placer | `public.accepter_et_placer(p_demande uuid, p_version_attendue integer, p_placements jsonb, p_motif text, p_cle uuid) -> jsonb` | `inscriptions.decider` et `classes.placer` |
| Placer plusieurs | `public.placer_plusieurs(p_placements jsonb, p_motif text, p_cle uuid) -> jsonb` | `classes.placer` |
| Retirer d'une classe | `public.retirer_de_classe(p_eleve uuid, p_classe uuid, p_motif text, p_cle uuid) -> jsonb` | `classes.placer` |
| Départ daté | `public.enregistrer_depart(p_eleve uuid, p_date_effet date, p_nature text, p_motif text, p_cle uuid) -> jsonb` | `eleves.enregistrer_depart` |
| Annuler un départ | `public.annuler_depart(p_eleve uuid, p_motif text, p_cle uuid) -> jsonb` | `eleves.enregistrer_depart` |
| Régler la mixité | `public.regler_mixite_enfants(p_active boolean, p_motif text, p_cle uuid) -> jsonb` | `reglages.mixite_enfants` |
| Lire la mixité | `public.lire_reglages_placement() -> jsonb` (`{"mixiteEnfants": false}`) | `classes.voir` |

`placer_eleve`. Verrous : foyer, élève, classe. Contrôles : `ge_placement_refus` ; le premier code de la liste
est le `code` du refus, la liste entière est dans `params.raisons`. Effet : une ligne `groupe_membres` (les
déclencheurs existants inscrivent l'élève aux séances, préviennent la famille, lancent le premier paiement).
Rien d'autre. `donnees` : `{"eleve", "classe": {"id", "libelle", "numero"}, "phase": "en_classe"}`.

`accepter_et_placer`. `p_placements` : `[{"apprenant": "<id de candidature_apprenants>", "classe": "<uuid>"}, …]`,
vide permis (alors c'est une acceptation simple). Dans **une** transaction : (1) `public.accepter_admission(p_demande,
p_version_attendue, p_cle::text)` telle quelle (les fiches des élèves naissent là) ; si elle rend `{erreur: …}`,
traduire : `version_perimee` ou une demande déjà décidée → `deja_decide` ; `transition_interdite` →
`etat_incompatible` ; (2) pour chaque placement, retrouver l'élève par `candidature_apprenants.profil_eleve_id`
(absent : la fiche n'a pas pu naître, ligne `fiche_non_creee`) et placer comme `placer_eleve`, **chaque
placement dans son propre bloc** : un placement refusé n'annule ni l'acceptation ni les autres. Réponse :

```json
{"ok": true, "code": "fait_partiel", "message": "ge.codes.fait_partiel", "params": {"places": 1, "refuses": 1},
 "donnees": {"demande": {"id": "…", "version": 5, "etape": "confirmee"},
             "lignes": [{"apprenant": "…", "eleve": "…", "classe": "…", "ok": true, "code": "fait"},
                        {"apprenant": "…", "eleve": "…", "classe": "…", "ok": false,
                         "code": "photo_manquante", "raisons": ["photo_manquante"]}]},
 "rejoue": false}
```

`code` : `fait` (tout placé, ou aucun placement demandé), `fait_partiel` (acceptée, au moins un placement refusé ;
`ok` reste vrai : l'acceptation est faite), ou un refus de l'acceptation (`ok: false`, rien n'est écrit).

`placer_plusieurs`. `p_placements` : `[{"eleve": "<uuid>", "classe": "<uuid>"}, …]`, 1 à 50 lignes (au-delà :
`parametre_invalide`). Traite les lignes dans l'ordre des verrous, chacune dans son bloc. Réponse : comme
ci-dessus sans `demande` ; `code` : `fait`, `fait_partiel`, ou `aucun_place` (`ok: false`). La sélection
groupée venue des profils semblables (M2) appelle ce geste.

`retirer_de_classe`. Sans départ : l'élève redevient `accepte_sans_classe`. Effet : comme
`public.retirer_eleve_groupe` (qui reste, voir plus bas). Refus : `pas_dans_cette_classe`.

`enregistrer_depart` (geste minimal, **aucune règle d'argent nouvelle**). `p_nature` : `depart_famille`,
`fin_parcours`, `autre` (`radiation` et `majorite` refusés : vague 2). `p_date_effet` : d'aujourd'hui à 92 jours
plus tard (une date passée : `parametre_invalide`). Effets : une ligne `public.eleve_departs` ; si la date est
aujourd'hui, `private.ge_sortir_de_classe` tout de suite ; si elle est future, la sortie de classe est faite par
une tâche planifiée du lot (`private.ge_departs_echus()`, appelée chaque jour par `pg_cron` comme les autres
tâches du dépôt, idempotente). **Les factures ne sont pas touchées** : le mois commencé reste dû, et les
factures suivantes ne naissent plus puisque l'élève n'a plus de classe ; `donnees.facturesOuvertes` rend le
nombre de factures `a_financer` de l'élève pour que la direction sache qu'il reste de l'argent en jeu.
Notification `eleve_depart_enregistre` à la famille (`params: {"prenom", "le"}`), jamais le motif. Refus :
`deja_parti`, `eleve_non_officiel`. `annuler_depart` : pose `annule_le` ; ne remet pas l'élève dans sa classe.

`regler_mixite_enfants`. Écrit `app_config` `classes.mixite_enfants`. Ne déplace aucun élève ; éteindre le réglage
ne sort personne d'une classe déjà mixte (les classes formées ne sont pas touchées, comme pour la fratrie).

#### Fonctions existantes : une seule version reste

| Fonction | Sort (ce lot seulement) |
| :--- | :--- |
| `public.ajouter_eleve_groupe(uuid, uuid, text)` | Gardée pour les écrans existants. Garde retouchée → `private.a_capacite('classes.placer')` ; ses contrôles propres remplacés, par ancrage, par un appel à `private.ge_placement_refus` (elle gagne ainsi la photo, la mixité, le type). `placer_eleve` l'**appelle** : aucune seconde écriture de `groupe_membres` |
| `public.retirer_eleve_groupe(uuid, uuid, text)` | Garde retouchée → `classes.placer` ; `retirer_de_classe` l'appelle |
| `public.transferer_eleve(uuid, uuid, uuid, text)` | Garde retouchée → `classes.transferer` ; **ajout du contrôle `fratrie_meme_classe`, `genre_incompatible`, `photo_manquante`** par `ge_placement_refus` (en ignorant `deja_en_classe`), rendu dans sa forme actuelle : `{"statut": "refuse", "raison": "autre", "motif": "<code>"}` ; ajout du verrou du foyer avant les verrous de classe |
| `public.fusionner_classes(uuid, uuid, text)` | Garde retouchée → `classes.gerer` ; avant de déplacer, vérifie pour chaque élève de la source `fratrie_meme_classe` et `genre_incompatible` contre la cible **et contre les autres élèves déplacés** ; au premier conflit, la fusion entière est refusée (`{"statut": "refuse", "raison": "autre", "motif": "fratrie_meme_classe", …}` avec les prénoms concernés), rien n'est déplacé ; verrous des foyers concernés, identifiants croissants, avant les classes |
| `app_private.deplacer_membre_classe` | Inchangée |
| `public.creer_classe_depuis_regroupement` | Inchangée (elle vérifie déjà la fratrie) |
| `public.accepter_admission`, `refuser_admission`, `annuler_admission`, `annuler_refus_admission`, `contacter_admission`, `demander_precisions_admission` | Corps inchangés ; seule la garde change (PL-0) |
| `private.mission_acteur`, `private.mission_droit`, `private.admission_garde` | PL-0 |

### 3.4 V1-S-MOTEURS (signatures seulement)

Plage : `20261210150000` à `20261210159999`. L'algorithme, les scores et les raisons sont dans `MOTEURS.md`
(tâche `V0-ARCH-MOTEURS`). Ce contrat fixe les noms, les paramètres et la forme de la réponse. Préfixe :
`ge.moteurs.` (les codes de raison se traduisent sous `ge.moteurs.raisons.<code>`). Scénarios :
`scenarios_ge_moteurs.sql`. Lectures `STABLE`, capacité `classes.voir`, `agent = 'agir'`.

| Lecture | Signature |
| :--- | :--- |
| Classes conseillées | **Signatures réelles = `MOTEURS.md` §7.1 (pilote, 29/11 : PR #737 les implémente ; ce tableau est caduc sur les noms)** : `public.classes_conseillees(p_eleve_id uuid DEFAULT NULL, p_apprenant_id uuid DEFAULT NULL, p_mode text DEFAULT 'placement', p_options jsonb DEFAULT '{}', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20) -> jsonb` (exactement un des deux premiers ; `p_apprenant_id` = une ligne `candidature_apprenants` pas encore acceptée) ; capacité `classes.voir` |
| Enseignants conseillés | `public.enseignants_conseilles(p_classe_id uuid DEFAULT NULL, p_session_id uuid DEFAULT NULL, p_projet jsonb DEFAULT NULL, p_mode text DEFAULT NULL, p_exiger_disponibilites boolean DEFAULT NULL, p_options jsonb DEFAULT '{}', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20) -> jsonb` ; capacité `classes.voir` |
| Profils semblables | `public.profils_semblables(p_eleve_id uuid DEFAULT NULL, p_apprenant_id uuid DEFAULT NULL, p_action text DEFAULT NULL, p_univers text DEFAULT 'sans_classe', p_options jsonb DEFAULT '{}', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 50) -> jsonb` ; capacités `classes.voir`, `eleves.voir` et celle de l'action (`messages.ecrire_familles`, `classes.placer`, `evaluation.organiser`) ; `public.regroupements_conseilles(p_filtres jsonb DEFAULT '{}', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20) -> jsonb`, capacité `classes.gerer` |

Forme commune :

```json
{"lignes": [{"rang": 1, "score": 87, "conforme": true,
             "raisons": [{"code": "meme_langue", "sens": "plus", "poids": 20, "params": {}},
                         {"code": "classe_pleine", "sens": "bloque", "poids": 0, "params": {"places": 0}}],
             "cible": {"type": "classe", "id": "…", "libelle": "…", "numero": 2, "places": 3,
                       "enseignant": "…", "creneaux": [{"jour": 2, "heure": 18}], "fuseau": "…"}}],
 "total": 12, "suivant": null, "taille": 20, "calculeLe": "…"}
```

- `rang` à partir de 1, `score` entier de 0 à 100, tri : `conforme` d'abord, puis `score` décroissant, puis
  identifiant (stable, pour le curseur).
- **Rien de valide n'est écarté, rien d'invalide n'est caché** (M1) : une cible non conforme est rendue avec
  `conforme: false` et ses raisons `sens: "bloque"`. `conforme` est vrai si et seulement si
  `private.ge_placement_refus` rend une liste vide (classes), ou la règle équivalente de `MOTEURS.md`
  (enseignants). **Dépendance** : `private.ge_placement_refus` appartient à PLACEMENT ; tant que PLACEMENT n'est
  pas fusionné, MOTEURS travaille sur la base de la branche de PLACEMENT (§6).
- `raisons[].sens` : `plus`, `moins`, `bloque`. `code` : liste fermée de `MOTEURS.md`.
- `cible.type` : `classe`, `enseignant` (`{"id", "prenom", "nom", "classes": 2, "langues": […]}`) ou `eleve`
  (`{"id" | "apprenant", "prenom", "phase", "famille": {…}}`).
- Aucun geste : agir sur une sélection de profils semblables passe par `placer_plusieurs` (PLACEMENT).

### 3.5 V1-S-EQUIPE

Plage : `20261210110000` à `20261210119999` ; `…110000-…114999` au diagnostic de l'invitation
(`V0-DIAG-EQUIPE`) ; `…115000` = le socle (§1.10) ; ce lot : `…116000_ge_equipe_capacites.sql`,
`…117000_ge_equipe_dossiers.sql`, `…118000_ge_equipe_notifications.sql`. Préfixe : `ge.equipe.`. Scénarios :
`scenarios_ge_equipe.sql`.

Le catalogue des capacités (§2.2) est rempli par le socle, pas par ce lot : un changement du catalogue passe par
une migration de ce lot (`INSERT` d'une capacité nouvelle, jamais un retrait).

Les gestes `equipe.capacites` et `equipe.inviter` exigent en plus la double vérification (`auth.jwt() ->> 'aal' =
'aal2'`), comme `inviter_associe` et `accorder_mission` aujourd'hui ; sans elle : refus `double_verification_requise`.

| Geste ou lecture | Signature | Capacité |
| :--- | :--- | :--- |
| Catalogue | `public.catalogue_capacites() -> jsonb` | `equipe.voir` |
| Collaborateurs | `public.lister_collaborateurs() -> jsonb` | `equipe.voir` |
| Un collaborateur | `public.lire_collaborateur(p_profil uuid) -> jsonb` | `equipe.voir` |
| Inviter | `public.inviter_collaborateur(p_courriel text, p_nom text, p_capacites text[], p_motif text, p_cle uuid) -> jsonb` | `equipe.inviter` |
| Donner | `public.donner_capacite(p_profil uuid, p_capacite text, p_motif text, p_cle uuid) -> jsonb` | `equipe.capacites` |
| Retirer | `public.retirer_capacite(p_profil uuid, p_capacite text, p_motif text, p_cle uuid) -> jsonb` | `equipe.capacites` |
| Régler plusieurs | `public.regler_capacites(p_profil uuid, p_accordees text[], p_retirees text[], p_motif text, p_cle uuid) -> jsonb` | `equipe.capacites` |
| Attribuer un dossier | `public.attribuer_dossier(p_foyer uuid, p_responsable uuid, p_motif text, p_cle uuid) -> jsonb` (`p_responsable NULL` = libérer) | `equipe.attribuer_dossiers`, ou `equipe.prendre_dossier` quand `p_responsable` est l'acteur et que le dossier est libre |
| Mes dossiers | `public.mes_dossiers(p_curseur text DEFAULT NULL, p_taille integer DEFAULT 50) -> jsonb` | `eleves.voir` |
| Routage | `public.lire_routage_notifications() -> jsonb`, `public.regler_routage_notification(p_evenement text, p_mode text, p_copie_super_admin boolean, p_motif text, p_cle uuid) -> jsonb` | `equipe.notifications` |

`catalogue_capacites` : `[{"rubrique": "inscriptions", "ordre": 1, "capacites": [{"code": "inscriptions.voir",
"defaut": true, "delegable": true, "copieSuperAdmin": false, "disponible": true, "gestes": ["lister_arrivees"]}]}]`.
Les libellés et les descriptions sont des clés de traduction côté écran : `ge.equipe.capacites.<rubrique>.<verbe>.titre`
et `.aide`.

`lister_collaborateurs` : les comptes `associe` actifs, plus tout `teacher` ou `accountant` qui porte au moins une
ligne `accordee` active, plus les invitations d'associé en cours (`invitations_associe`, non utilisées, non
révoquées, non expirées). Jamais un compte officiel.

```json
{"collaborateurs": [{"id": "…", "prenom": "…", "nom": "…", "role": "associe", "genre": "female",
                     "compte": "active", "capacites": 9, "dossiers": 3, "missions": 0, "depuisLe": "…"}],
 "invitations": [{"id": "…", "nom": "…", "courriel": "…", "expireLe": "…", "capacitesPrevues": ["…"]}]}
```

`lire_collaborateur` : l'en-tête ci-dessus, plus `capacites: [{"code", "effective": true, "source": "defaut" |
"accordee" | "retiree", "decidePar", "le", "motif"}]` pour **toutes** les capacités du catalogue, plus
`dossiers` (les 20 premiers) et `historique` (les 20 dernières décisions de capacité).

`inviter_collaborateur` : appelle `public.inviter_associe(p_courriel, p_nom, p_cle)` telle quelle (la version
corrigée par `V0-DIAG-EQUIPE`) et range `p_capacites` dans une table du lot
`private.invitations_capacites (invitation_id, capacites text[], decide_par, motif)` ; à l'inscription de
l'associé, ces capacités sont posées en lignes `accordee` et les capacités par défaut absentes de la liste en
lignes `retiree`. **Sans toucher à `inscrire_associe_invite`** : un déclencheur `AFTER UPDATE OF utilisee_par` sur
`public.invitations_associe`, appartenant à ce lot. `p_capacites NULL` = les valeurs par défaut. Refus : ceux
d'`inviter_associe` traduits (`courriel_invalide`, `deja_invite`, `compte_existant`),
`capacite_inconnue`, `capacite_non_delegable`.

`donner_capacite` / `retirer_capacite`. Verrou : le profil cible. Effet : la ligne active de (profil, capacité)
reçoit `close_le`, une ligne nouvelle est insérée (`accordee` ou `retiree`). Refus : `pas_collaborateur` (rôle
hors `associe`, `teacher`, `accountant`, ou compte non valide), `capacite_inconnue`, `capacite_non_delegable`,
`capacite_indisponible` (`disponible = false`), `soi_meme` (personne ne change ses propres capacités),
`deja_fait`. Notification `capacites_changees` à la personne (`params: {"accordees": n, "retirees": n}`).
Un retrait vaut à l'appel suivant (rien dans le jeton).

`attribuer_dossier`. Le dossier est celui d'une **famille** (un foyer) : la demande d'admission, les élèves et
la famille ont le même responsable. Effet : la ligne active de `private.foyer_responsables` est close, une
nouvelle est insérée. Refus : `responsable_invalide` (le responsable doit avoir `eleves.voir`),
`deja_decide` (dossier pris par un autre entre-temps, avec `par` et `le`), `deja_fait`. Notification
`dossier_attribue` au responsable. `candidatures.responsable_id` (candidatures des enseignants, geste
`definir_responsable`) n'est pas touché.

`mes_dossiers` : les familles dont l'acteur est responsable, forme d'une ligne de `lister_familles` (appeler la
même fonction privée de ligne que PERSONNES si elle est fusionnée ; sinon rendre `{"id", "nom", "attribueLe"}` et
le dire dans le rapport). Le filtre `mesDossiers` des listes de PERSONNES lit `private.foyer_responsables`
directement.

**Routage des notifications (C8).** Table du lot :

```sql
CREATE TABLE private.notif_routage (
  evenement text PRIMARY KEY,
  capacite text NOT NULL REFERENCES private.capacites_catalogue (code),
  mode text NOT NULL DEFAULT 'responsable_puis_capacite'
    CHECK (mode IN ('responsable_puis_capacite', 'tous_capacite', 'super_admin_seul')),
  copie_super_admin boolean NOT NULL DEFAULT false,
  modifie_par uuid, modifie_le timestamptz
);
```

Ce lot **remplace le corps** de `private.ge_notifier_responsables(p_evenement, p_foyer, …)` :
`responsable_puis_capacite` = le responsable du foyer s'il existe et s'il a la capacité de l'événement ; sinon
toutes les personnes qui ont cette capacité ; `copie_super_admin` ajoute tous les `admin`. Un événement absent de
la table : tous les `admin` (comportement d'aujourd'hui). Valeurs de départ :

| Événement | Capacité | Mode | Copie |
| :--- | :--- | :--- | :-- |
| `admission_recue` (existant) | `inscriptions.decider` | responsable puis capacité | non |
| `fuite_signalee` | `messages.signalements_contact` | tous ceux qui ont la capacité | oui |
| `signalement_depose` (existant, sécurité de l'enfant comprise) | `eleves.signalements` | responsable puis capacité | oui |
| `paiement_en_retard`, `remboursement_demande` (existants) | `argent.voir` | super administrateur seul | — |
| `depart_enregistre_equipe` | `eleves.enregistrer_depart` | responsable puis capacité | non |

Les événements « existants » de ce tableau continuent d'être émis par `private.notifier_direction` en vague 1
(aucun émetteur existant n'est retouché) : leur ligne est posée pour l'écran de réglage et prendra effet quand
leurs émetteurs seront branchés (vague 2, plage NOTIFS). **À dire dans l'écran** : seuls les événements nouveaux
suivent le réglage aujourd'hui.

Fonctions existantes : `inviter_associe`, `revoquer_invitation_associe`, `invitations_associe_admin`,
`lister_missions`, `lister_attributions`, `accorder_mission` : **appelées, jamais réécrites** par ce lot.

### 3.6 V1-S-ANTIFUITE

Plage : `20261210160000` à `20261210169999`. Préfixe : `ge.antifuite.`. Scénarios : `scenarios_ge_antifuite.sql`.

**Où brancher.** Un seul endroit : `private.com_envoyer_message_interne(p_auteur, p_role, p_foyer, p_fil_id,
p_texte, p_cle_idempotence, p_controle_humain)`, par où passent les personnes (`public.com_envoyer_message`) et
Praxis. Retouche par ancrage, **par ce lot seulement** : juste avant l'`INSERT INTO public.com_messages`, le
texte passe par `private.af_filtrer(p_auteur, p_role, p_fil_id, p_texte) -> jsonb` (`{"texte": "<texte à
enregistrer>", "masques": [{"type": "telephone", "debut": 12, "longueur": 14}], "filtre": true}`). `com_messages`
est à ajout seul (déclencheur `com_messages_ajout_seul`) : on enregistre **le texte masqué** ; l'original va dans
l'archive privée. Le masquage est fait avant l'insertion, jamais après.

**Qui est filtré.** L'auteur est filtré si son rôle est `teacher`, `associe` ou `accountant`, **et** si l'autre
partie du fil est une famille ou un élève (`com_fils.partie_*_nature = 'foyer'`, ou un profil de rôle `guardian`
ou `student`). Types de fil concernés : `eleve`, `classe`, `foyer` ; jamais `candidature`, `equipe` entre
membres du personnel, `remplacement`.

**Qui est exempté.** Le rôle `admin` (super administrateur) ; Praxis (compte officiel) ; les messages d'une
famille ou d'un élève (non filtrés en vague 1 : la décision C1 bis vise l'enseignant et le collaborateur).

**Motifs détectés** (`private.af_detecter(p_texte text) -> jsonb`, expressions régulières, sans IA) :

| Type | Motif |
| :--- | :--- |
| `telephone` | 8 chiffres ou plus dans une suite de chiffres, espaces, points, tirets, parenthèses, avec ou sans `+` ou `00` ; chiffres arabes (U+0660 à U+0669) et persans compris ; chiffres séparés par des espaces ou écrits un par un |
| `courriel` | `quelquechose@domaine.tld`, et les formes déguisées « arobase », « at », « (at) », « point com », « dot com » |
| `lien` | `http://`, `https://`, `www.`, et tout mot en `.com`, `.net`, `.org`, `.me`, `.io`, `.co`, `.app`, `.link` ; `wa.me/`, `t.me/`, `bit.ly/` |
| `pseudo` | `@identifiant` de 3 signes ou plus ; un nom de messagerie externe (WhatsApp, Telegram, Signal, Instagram, Snapchat, Facebook, Messenger, TikTok, Discord, Skype, Zoom, IMO, Viber, WeChat, et leurs écritures arabes) suivi d'un identifiant ou d'un numéro dans les 40 signes |

Ne pas masquer (faux positifs à prouver par scénario) : une heure (« 18h30 », « 18:30 »), une date, un numéro de
verset ou de page (« sourate 2, verset 255 », « page 604 »), un prix, le matricule `RA-26-0000`, un nom de
messagerie cité seul sans identifiant.

**Ce qui est masqué.** Chaque passage détecté est remplacé par le signe convenu `⟦contact masqué⟧` (l'écran le
rend par un petit bloc traduit, `ge.antifuite.masque`). Le reste du message part.

**Effets.**
- `private.com_messages_originaux (message_id uuid PRIMARY KEY, texte_original text, masques jsonb, cree_le)` :
  l'original, lisible seulement par `lire_fil_litige` et `lire_signalement_contact`.
- `private.af_signalements (id, message_id, fil_id, auteur_id, types text[], nombre integer, cree_le, traite_le,
  traite_par, decision text CHECK (decision IN ('sans_suite', 'rappel_fait', 'a_suivre')), note text)`.
- L'expéditeur est prévenu **une fois** (`contact_masque`, seulement s'il n'a jamais reçu cet événement) ; la
  réponse de `com_envoyer_message` gagne un champ `masque: true` pour que l'écran dise tout de suite « un contact
  a été masqué ».
- Les responsables sont prévenus par `private.ge_notifier_responsables('fuite_signalee', <foyer>, …)`.
- **Aucun blocage de compte, aucun message refusé.** Si le filtre lui-même échoue (exception), le message part
  tel quel et l'échec est journalisé : la messagerie ne tombe jamais à cause du filtre.

| Geste ou lecture | Signature | Capacité |
| :--- | :--- | :--- |
| Signalements de contact | `public.lister_signalements_contact(p_vue text DEFAULT 'ouverts', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 50) -> jsonb` | `messages.signalements_contact` |
| Lire un signalement | `public.lire_signalement_contact(p_id uuid, p_motif text) -> jsonb` (rend l'original du message signalé ; lecture tracée) | `messages.signalements_contact` |
| Traiter | `public.traiter_signalement_contact(p_id uuid, p_decision text, p_note text, p_cle uuid) -> jsonb` | `messages.signalements_contact` |
| Lire un fil sur litige | `public.lire_fil_litige(p_fil uuid, p_motif text, p_curseur text DEFAULT NULL, p_taille integer DEFAULT 50) -> jsonb` | `messages.lire_litige` |
| Échanges d'une famille | `public.echanges_enseignant_famille(p_foyer uuid) -> jsonb` (`[{"fil", "enseignant", "nombre", "dernierLe"}]`, jamais le texte) | `eleves.voir` |

`lire_fil_litige` (C1) : rend les messages d'un fil famille-enseignant (texte enregistré, et l'original quand il
y en a un). Le motif est obligatoire ; **chaque appel** écrit `private.ge_journal` (`geste = 'lire_fil_litige'`)
et `audit_logs` (`log_sensitive_access('fil_lu_sur_litige', 'com_fils', <fil>, {"motif": …})`). Un fil où est
partie un mineur n'existe pas (protection en place) : rien à ajouter.

Fonction existante : `private.com_envoyer_message_interne`, **retouchée par ce lot seulement** ; le contrôle
d'empreinte de `20261129610000` (le bloc déplacé) n'est pas rejoué, mais l'ancre de ce lot doit être trouvée une
seule fois dans le corps installé. `public.com_envoyer_message` : sa réponse gagne `masque` (retouche par ancrage,
même lot).

---

## 4. Côté Dart

### 4.1 Règles

- Dossier nouveau : `lib/core/gestion_eleves/`. Les écrans codent contre le **port** ; le provider rend
  l'adaptateur Supabase ; les tests remplacent le provider par le **faux**.
- Modèles immuables : classes `final` à constructeur `const`, champs `final`, fabrique `depuisJson`, sans
  génération de code (comme `port_admissions_direction.dart`).
- **Les faux vivent dans `test/support/gestion_eleves/`**, pas dans `lib/` (`verifier_branchement` refuse un
  fichier de `lib/` sans chemin depuis `main.dart`). Chaque faux porte : des données en mémoire, `retenue`
  (un `Completer` pour l'état de chargement), `erreurLecture`, `erreurGeste`, la liste des gestes reçus (modèle :
  `_Port` de `test/features/admin_admissions/admissions_page_test.dart`).
- **Qui écrit quoi** : les agents serveur n'écrivent aucun fichier Dart. Les ports, modèles, adaptateurs et
  faux sont écrits par les agents écrans, à partir de ce contrat (les exemples JSON du §3 sont le format exact).
- **Socle Dart commun** : les fichiers marqués « socle » ci-dessous servent à plusieurs lots d'écrans. Ils sont
  posés une fois, sur une branche `…-dart-socle` créée par le pilote (ou par `V1-E-BARRE-INSCRIPTIONS` en premier
  commit), d'où partent les trois lots d'écrans. Cette branche n'est pas fusionnée seule (ses fichiers ne sont
  pas encore branchés) : elle arrive dans `main` avec la première PR d'écran.
- Un widget lit une capacité, jamais un rôle : `capacitesDirectionProvider`, jamais `sessionProvider.role`.
- Clés d'idempotence : un UUID v4 par intention, créé à l'ouverture de la feuille de confirmation.

### 4.2 Socle (propriétaire : `V1-E-BARRE-INSCRIPTIONS`)

| Fichier | Contenu |
| :--- | :--- |
| `lib/core/gestion_eleves/reponse_geste.dart` | `class ReponseGeste { final bool ok; final String code; final Map<String, Object?> params; final Map<String, Object?> donnees; final bool rejoue; }` ; `class GesteRefuse implements Exception { final String code; final Map<String, Object?> params; }` ; `class CapaciteManquante implements Exception` (403) ; `String phraseDuCode(Translations t, String code, Map<String, Object?> params)` (clé `ge.codes.<code>`, repli `ge.codes.autre`) ; `ReponseGeste lireReponse(Object? json)` ; `Future<ReponseGeste> appelerGeste(SupabaseClient c, String nom, Map<String, Object?> params)` (traduit `42501` en `CapaciteManquante`, lève `GesteRefuse` si `ok` est faux) |
| `lib/core/gestion_eleves/page_curseur.dart` | `class PageCurseur<T> { final List<T> lignes; final int total; final String? suivant; final int taille; }` |
| `lib/core/gestion_eleves/capacites_direction.dart` | `enum CapaciteDirection` (une valeur par code du §2.2, avec `code`) ; `class CapacitesDirection { final bool superAdministrateur; final Set<String> codes; bool a(CapaciteDirection c); bool aUneDe(Iterable<CapaciteDirection>); }` ; `abstract interface class PortCapacitesDirection { Future<CapacitesDirection> lire(); }` ; `portCapacitesDirectionProvider` ; `capacitesDirectionProvider` (`FutureProvider<CapacitesDirection>`, relu à chaque reprise de session et à la notification `capacites_changees`) |
| `lib/core/gestion_eleves/capacites_direction_supabase.dart` | `rpc('mes_capacites')` |
| `lib/core/gestion_eleves/modeles_personnes.dart` | `enum PhaseEleve { accepteSansClasse, enClasse, enPause, suspendu, parti }` ; `enum SignalEleve` (les 6 de la vague 1 et les 5 réservés, plus `inconnu`) ; `enum EtatFamille` ; `class MarqueFamille { id, nom, membres, couleur }` ; `class ClasseCourte { id, libelle, numero, enseignant }` ; `class Decideur { par, le }` |
| `test/support/gestion_eleves/faux_capacites.dart` | `class FauxCapacites implements PortCapacitesDirection` (toutes, aucune, ou une liste) |

### 4.3 Par lot serveur

| Lot serveur | Port (fichier, interface, méthodes) | Modèles | Adaptateur | Faux | Provider | Lot d'écran propriétaire |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| PERSONNES, arrivées | `port_arrivees.dart` : `PortArrivees { Future<PageCurseur<LigneArrivee>> lister(VueArrivees vue, {String? recherche, FiltreArrivees filtre, String? curseur, int taille = 50}); }` | `LigneArrivee`, `ApprenantArrivee`, `enum VueArrivees`, `FiltreArrivees` | `arrivees_supabase.dart` | `faux_arrivees.dart` | `portArriveesProvider` | `V1-E-BARRE-INSCRIPTIONS` |
| PERSONNES, compteurs | `port_compteurs.dart` : `PortCompteurs { Future<CompteursGestion> lire(); }` | `CompteursGestion` (champs `int?`) | `compteurs_supabase.dart` | `faux_compteurs.dart` | `portCompteursProvider`, `compteursGestionProvider` (relu toutes les 60 s quand la barre est visible, et après chaque geste) | `V1-E-BARRE-INSCRIPTIONS` |
| PERSONNES, élèves | `port_eleves.dart` : `PortEleves { lister(VueEleves, {recherche, FiltreEleves, TriEleves, curseur, taille}); Future<DossierEleve?> dossier(String eleveId); Future<PageCurseur<LigneJournal>> journal(String type, String id, {curseur}); }` | `LigneEleve`, `DossierEleve` (enveloppe la `FicheEleveDirection` existante de `lib/core/admin/fiche_eleve_direction.dart`, sans la recopier, et ajoute phase, signaux, famille, départ, journal), `LigneJournal` | `eleves_supabase.dart` | `faux_eleves.dart` | `portElevesProvider` | `V1-E-ELEVES-FAMILLES` |
| PERSONNES, familles | `port_familles.dart` : `PortFamilles { lister(VueFamilles, {…}); Future<Famille?> lire(String foyerId); }` | `LigneFamille`, `Famille`, `NoeudTitulaire`, `NoeudSecondAdulte`, `NoeudEnfant`, `EchangesEnseignant` | `familles_supabase.dart` | `faux_familles.dart` | `portFamillesProvider` | `V1-E-ELEVES-FAMILLES` |
| PLACEMENT | `port_placement.dart` : `PortPlacement { Future<ReponseGeste> placer(eleve, classe, {motif, cle}); Future<ResultatPlacements> accepterEtPlacer(demande, version, List<PlacementApprenant>, {motif, cle}); Future<ResultatPlacements> placerPlusieurs(List<PlacementEleve>, {motif, cle}); retirerDeClasse(…); enregistrerDepart(eleve, DateTime dateEffet, NatureDepart, {motif, cle}); annulerDepart(…); Future<bool> mixiteEnfants(); reglerMixiteEnfants(bool, {motif, cle}); }` | `PlacementApprenant`, `PlacementEleve`, `LignePlacement { ok, code, raisons }`, `ResultatPlacements { code, lignes, places, refuses }`, `enum NatureDepart` | `placement_supabase.dart` | `faux_placement.dart` | `portPlacementProvider` | socle (`V1-E-BARRE-INSCRIPTIONS`), lu aussi par `V1-E-ELEVES-FAMILLES` |
| MOTEURS | `port_conseils.dart` : `PortConseils { Future<PageCurseur<Conseil>> classesConseillees({String? eleve, String? apprenant, curseur, taille}); enseignantsConseilles(String classe, {…}); profilsSemblables({eleve, apprenant, filtre, curseur, taille}); }` | `Conseil { rang, score, conforme, raisons, cible }`, `RaisonConseil { code, sens, poids, params }`, `sealed class CibleConseil` (`CibleClasse`, `CibleEnseignant`, `CibleEleve`) | `conseils_supabase.dart` | `faux_conseils.dart` | `portConseilsProvider` | socle (`V1-E-BARRE-INSCRIPTIONS`) |
| COMPTES | `port_corrections_comptes.dart` : `PortCorrectionsComptes { Future<ApercuCorrection> apercu(GesteCorrection, String profil, Map params); changerEleveEnTuteur(profil, {motif, cle}); retirerProfilEleve(…); retablirProfilEleve(…); corrigerIdentite(profil, {prenom, nom, genre, anneeNaissance, motif, cle}); ajouterEnfant(foyer, {prenom, nom, genre, anneeNaissance, niveau, motif, cle}); rattacherEnfant(eleve, foyer, {motif, cle}); changerType(eleve, TypeEleve, {anneeNaissance, preuve, motif, cle}); }` (toutes rendent `Future<ReponseGeste>`) | `ApercuCorrection`, `enum GesteCorrection`, `enum TypeEleve` | `corrections_comptes_supabase.dart` | `faux_corrections_comptes.dart` | `portCorrectionsComptesProvider` | `V1-E-ELEVES-FAMILLES` |
| ÉQUIPE | `port_equipe_direction.dart` : `PortEquipeDirection { Future<List<RubriqueCapacites>> catalogue(); Future<EquipeDirection> lister(); Future<Collaborateur?> lire(String profil); inviter(courriel, nom, {capacites, motif, cle}); donner(profil, code, {motif, cle}); retirer(…); regler(profil, {accordees, retirees, motif, cle}); attribuerDossier(foyer, String? responsable, {motif, cle}); Future<PageCurseur<LigneFamille>> mesDossiers({curseur}); Future<List<RoutageNotification>> routage(); reglerRoutage(evenement, ModeRoutage, bool copie, {motif, cle}); }` | `RubriqueCapacites`, `CapaciteCatalogue`, `EquipeDirection`, `LigneCollaborateur`, `InvitationCollaborateur`, `Collaborateur`, `CapaciteEffective`, `RoutageNotification`, `enum ModeRoutage` | `equipe_direction_supabase.dart` | `faux_equipe_direction.dart` | `portEquipeDirectionProvider` | `V1-E-EQUIPE` |
| ANTIFUITE | `port_contacts_masques.dart` : `PortContactsMasques { lister(VueSignalementsContact, {curseur}); lire(String id, {motif}); traiter(String id, DecisionContact, {note, cle}); Future<PageCurseur<MessageLitige>> lireFilLitige(String fil, {motif, curseur}); }` | `SignalementContact`, `MessageLitige`, `enum DecisionContact` | `contacts_masques_supabase.dart` | `faux_contacts_masques.dart` | `portContactsMasquesProvider` | `V1-E-EQUIPE` (une section « Contacts masqués » de la page Équipe ; si le lot manque de temps, il le dit et la section passe en vague 2 : le serveur, lui, filtre dès son installation) |

Ports existants **gardés** et à ne pas doubler : `PortAdmissionsDirection` (refuser, annuler, demander des
précisions, contacter : ses gestes restent ; sa méthode `lister` n'est plus appelée par la page Inscriptions, qui
lit `PortArrivees`), `lib/core/admin/fiche_eleve_direction.dart` (lu par `DossierEleve`),
`lib/core/admin/service_groupes.dart` (classes), `lib/core/admin/whatsapp_direction.dart`.
`lib/core/admin/service_comptes.dart` reste pour les vues Enseignants et Direction.

### 4.4 Routes : `lib/core/router/routes_gestion_eleves.dart`

Classe `RoutesGestionEleves` (constantes et fabriques ; `routes.dart` n'est pas alourdi), branchée dans
`app_router.dart` par `V1-E-BARRE-INSCRIPTIONS` (seul lot à toucher `app_router.dart` pour ces routes ; les deux
autres lots d'écrans lui donnent leurs pages).

| Constante | Adresse | Page | Capacité exigée (sinon retour à `/admin`) |
| :--- | :--- | :--- | :--- |
| `inscriptions` | `/admin/inscriptions` (`?vue=a_decider…`) | Inscriptions | `inscriptions.voir` |
| `inscription` | `/admin/inscriptions/:reference` | une demande, en page | `inscriptions.voir` |
| `eleves` | `/admin/eleves` (`?vue=…`) | Élèves | `eleves.voir` |
| `eleve` | `/admin/eleves/:eleveId` | dossier de l'élève | `eleves.voir` |
| `familles` | `/admin/familles` | Familles | `eleves.voir` |
| `famille` | `/admin/familles/:foyerId` | page Famille (arbre) | `eleves.voir` |
| `equipe` | `/admin/equipe` | Équipe de la direction | `equipe.voir` |
| `collaborateur` | `/admin/equipe/collaborateurs/:profilId` | un collaborateur, ses capacités | `equipe.voir` |
| `contactsMasques` | `/admin/equipe/signalements-contact` | contacts masqués | `messages.signalements_contact` |

Redirections (G3 ; l'ancienne page est supprimée par le lot qui livre la nouvelle, ou par `V1-MENAGE`) :

| Ancienne adresse | Nouvelle |
| :--- | :--- |
| `Routes.adminPersonnesAdmissions` (`/admin/personnes/demandes`) | `/admin/inscriptions` |
| `Routes.adminPersonnesEleve` (`/admin/personnes/eleves/:eleveId`) | `/admin/eleves/:eleveId` |
| `Routes.adminPersonnesEquipe` (`/admin/personnes/equipe`) | `/admin/equipe` (les missions de recrutement y gardent leur section) |
| `Routes.adminPersonnesComptes`, vues Élèves et Familles | `/admin/eleves`, `/admin/familles` (les vues Enseignants et Direction restent sur « Comptes » jusqu'à la vague 3) |

Les classes gardent leurs adresses actuelles en vague 1 (`Routes.adminOperationsGroupes`, `…Regroupements`,
`…Planning`) : seule leur place dans la barre change.

### 4.5 Barre latérale : `lib/core/admin/admin_domaine.dart` (propriétaire : `V1-E-BARRE-INSCRIPTIONS`)

`enum AdminDomaine` gagne `inscriptions`, `elevesFamilles`, `classes`, `equipe` ; `personnes` est retiré par
`V1-MENAGE` (ses outils Importer et Suppressions vont dans le menu « Outils » des pages concernées). Ordre :
Accueil, **Inscriptions**, **Élèves et familles**, **Classes**, **Équipe**, Opérations, Pédagogie, Finance,
Configuration, Sécurité et audit. Le commentaire « huit domaines fixes » est réécrit avec la date et la décision
(C4, étude §9).

| Domaine | Ouvre | Sous-liens (compteur) | Visible si |
| :--- | :--- | :--- | :--- |
| Inscriptions | `/admin/inscriptions` | À décider (`inscriptions.aDecider`), À compléter (`inscriptions.aCompleter`), Invitations (page existante), Inscriptions interrompues (`inscriptions.interrompues`), Refusés | `inscriptions.voir` |
| Élèves et familles | `/admin/eleves` | Élèves, Familles, Sans classe (`eleves.sansClasse`), En pause (`eleves.enPause`), Partis | `eleves.voir` |
| Classes | `Routes.adminOperationsGroupes` | Classes, Classes à ouvrir (`classes.aOuvrir`), Planning, Séances reportées (`classes.seancesReportees`) | `classes.voir` |
| Équipe | `/admin/equipe` | Équipe de la direction, Contacts masqués ; Candidats et Enseignants (adresses existantes) | `equipe.voir`, ou une mission de recrutement |
| Opérations | l'espace de traitement | Offres, Pilotage, Communications, E-mails, Avis, Chiffres, Guide | super administrateur |
| Pédagogie, Finance, Configuration, Sécurité et audit | inchangés | inchangés | super administrateur |

- Compteurs : `typedef SousLien` reste ; une table à côté, `Map<String, String> compteurDuSousLien` (adresse vers
  clé de `CompteursGestion`). Un compteur `null` ou à zéro ne s'affiche pas. Le domaine porte la somme des
  compteurs « à faire » de ses sous-liens (Inscriptions : à décider ; Élèves : sans classe).
- **Toucher un domaine ouvre toujours sa page**, barre réduite comprise (les sous-liens restent atteignables par
  le survol ou un chevron, jamais à la place de la page).
- La liste des domaines se calcule depuis `CapacitesDirection` : `domainesAdmin({required CapacitesDirection
  capacites, …})`. Le cas particulier de l'associé dans `app_router.dart` (« une seule page ») disparaît : un
  associé voit les domaines de ses capacités, et « Candidatures » s'il porte une mission.

### 4.6 Rafraîchir la session après une correction de compte

À la réception d'une notification `compte_corrige`, `enfant_ajoute` ou `capacites_changees`, l'application
appelle le renouvellement de session existant (`lib/core/session/source_session.dart`) puis relit le profil.
Propriétaire : `V1-E-ELEVES-FAMILLES`. C'est ce qui rend la correction visible par la personne sans attendre
l'expiration de son jeton. À prouver par un essai réel sur l'aperçu.

### 4.7 Préfixes de traduction (ajout seulement, français, arabe, anglais)

| Préfixe | Propriétaire | Contenu |
| :--- | :--- | :--- |
| `ge.codes.*` | `V1-E-BARRE-INSCRIPTIONS` | une phrase par code de réponse du §1.2 et du §3 (liste fermée, donnée par ce contrat), plus `ge.codes.autre` |
| `ge.barre.*`, `ge.inscriptions.*` | `V1-E-BARRE-INSCRIPTIONS` | barre, page Inscriptions |
| `ge.placement.*`, `ge.moteurs.*` | `V1-E-BARRE-INSCRIPTIONS` | feuilles de placement, raisons des conseils |
| `ge.eleves.*`, `ge.familles.*`, `ge.personnes.*`, `ge.comptes.*` | `V1-E-ELEVES-FAMILLES` | pages Élèves, Familles, dossier, phases, signaux, corrections |
| `ge.equipe.*`, `ge.antifuite.*` | `V1-E-EQUIPE` | page Équipe, capacités par rubrique, contacts masqués |
| notifications des 7 événements du §1.8 | `V1-E-BARRE-INSCRIPTIONS` | dans la structure existante des notifications |

Le formulaire qui écrit à une famille dit « e-mail » dans son titre et son bouton (C9) : `ge.inscriptions.ecrire.*`
et `ge.familles.ecrire.*`. Vocabulaire : `.claude/skills/mots-rewayah` (« classe », « la direction »).

---

## 5. Plages de migrations

| Lot | Plage | Fichiers prévus |
| :--- | :--- | :--- |
| PAIEMENT (correctif) | `20261210100000` à `20261210109999` | `V0-DIAG-PAIEMENT` |
| ÉQUIPE, diagnostic de l'invitation | `20261210110000` à `20261210114999` | `V0-DIAG-EQUIPE` |
| **Socle commun** | `20261210115000` | `20261210115000_ge_socle.sql` (§1.10) |
| ÉQUIPE | `20261210116000` à `20261210119999` | `…116000` capacités, `…117000` dossiers, `…118000` notifications |
| COMPTES | `20261210120000` à `20261210129999` | `…120000_ge_comptes.sql` |
| PERSONNES | `20261210130000` à `20261210139999` | `…130000_ge_personnes.sql` |
| PLACEMENT | `20261210140000` à `20261210149999` | `…140000` gardes (PL-0), `…141000` gestes |
| MOTEURS | `20261210150000` à `20261210159999` | selon `MOTEURS.md` |
| ANTIFUITE | `20261210160000` à `20261210169999` | `…160000_ge_antifuite.sql` |
| ÉVALUATION (vague 2) | `20261210170000` à `20261210179999` | — |
| NOTIFS (vague 2) | `20261210180000` à `20261210189999` | — |

La dernière migration de `main` est `20261205100000` : la plage est libre. L'ordre des numéros est l'ordre de
dépendance : une migration ne lit que des objets d'un numéro inférieur, **sauf** MOTEURS, qui lit
`private.ge_placement_refus` (PLACEMENT, numéro inférieur : cohérent).

Chaque fichier : aucun `DROP`, `DELETE` ni `TRUNCATE` ; sans `BEGIN` ni `COMMIT` de premier niveau ; un bloc
`$preflight$` qui s'arrête si le socle ou une dépendance manque, ou si le lot est déjà installé ; un bloc
`$postflight$` qui prouve propriétaire, `search_path`, droits et RLS.

---

## 6. Dépendances et ordre de fusion sûr

### 6.1 Une fonction existante, un seul lot

| Fonction existante | Lot qui la retouche | Nature |
| :--- | :--- | :--- |
| `public.inviter_associe` et les autres portes d'invitation d'associé | `V0-DIAG-EQUIPE` | correctif |
| les fonctions de paiement | `V0-DIAG-PAIEMENT` | correctif |
| `private.ge_notifier_responsables` (socle) | ÉQUIPE | corps remplacé |
| `public.fiche_eleve_direction`, `public.whatsapp_famille_direction`, commentaire de `lister_demandes_admission` | PERSONNES | garde |
| `private.admission_garde`, `private.mission_acteur`, `private.mission_droit`, `public.contacter_admission`, `public.demander_precisions_admission` | PLACEMENT (PL-0) | garde |
| `public.ajouter_eleve_groupe`, `public.retirer_eleve_groupe`, `public.transferer_eleve`, `public.fusionner_classes` | PLACEMENT | garde et règles |
| `private.com_envoyer_message_interne`, `public.com_envoyer_message` | ANTIFUITE | filtre |
| aucune | COMPTES, MOTEURS | — |

Conflits repérés et tranchés :

1. **`accepter_admission`** : PERSONNES la remplace-t-elle (liste), PLACEMENT l'enveloppe-t-elle ? Tranché :
   personne ne réécrit son corps. PLACEMENT l'appelle dans `accepter_et_placer` et retouche sa garde par PL-0.
2. **`fiche_eleve_direction`** : PERSONNES (garde, enveloppe `dossier_eleve`) ; COMPTES ne la touche pas même si
   K3 change ce qu'elle rend.
3. **Sortie de classe** : COMPTES (K1, K2) et PLACEMENT (départ) en ont besoin. Tranché : `private.ge_sortir_de_classe`
   dans le socle ; `retirer_eleve_groupe` n'est retouchée que par PLACEMENT.
4. **Règles de placement** : PLACEMENT et MOTEURS. Tranché : `private.ge_placement_refus` appartient à PLACEMENT ;
   MOTEURS l'appelle et part de la branche de PLACEMENT.
5. **Tables lues par deux lots** (`eleve_departs`, `foyer_responsables`, `annee_naissance`, `retire_le`) : dans le
   socle, pour qu'aucun lot ne dépende de la migration d'un autre.
6. **`mes_dossiers`** (ÉQUIPE) rend des lignes de famille (PERSONNES) : repli écrit au §3.5.
7. **`app_router.dart` et `admin_domaine.dart`** : un seul lot d'écran, `V1-E-BARRE-INSCRIPTIONS`.
8. **`contenu_notification.dart`** : un seul lot, `V1-E-BARRE-INSCRIPTIONS`, pour les 7 événements.

### 6.2 Ordre de fusion et d'installation

1. `V0-DIAG-PAIEMENT` (après relecture Fable) et `V0-DIAG-EQUIPE` : indépendants de tout le reste.
2. **Socle** `20261210115000` : fusion, installation, vérification (`has_function_privilege`, RLS des 7 tables).
   Il ne change rien pour les utilisateurs.
3. `V1-S-EQUIPE` : avant lui, `private.a_capacite` est déjà vrai pour le super administrateur (le catalogue est
   dans le socle) et un collaborateur n'a que les valeurs par défaut ; rien ne casse si un autre lot arrive avant.
   Il est placé ici parce que la page Équipe et le routage des alertes en dépendent.
4. `V1-S-PERSONNES` (lectures ; aucun risque pour les données).
5. `V1-S-COMPTES`, après relecture Fable.
6. `V1-S-PLACEMENT`, après relecture Fable : d'abord `…140000` (PL-0 et gardes), vérification en production que
   le super administrateur accepte, refuse, place, transfère comme avant ; puis `…141000`.
7. `V1-S-MOTEURS` (après PLACEMENT et `MOTEURS.md`).
8. `V1-S-ANTIFUITE` : en dernier côté serveur (elle retouche l'envoi de tous les messages) ; essai d'un message
   réel juste après l'installation.
9. Écrans : `V1-E-BARRE-INSCRIPTIONS` (avec le socle Dart), puis `V1-E-ELEVES-FAMILLES` et `V1-E-EQUIPE`, puis
   `V1-MENAGE`. Un écran peut être fusionné avant son serveur seulement si sa route n'est pas encore dans la
   barre ; sinon la direction verrait une page en erreur.

Base de branche de chaque lot serveur : la branche du socle. MOTEURS : la branche de PLACEMENT. Tout lot qui
retouche une fonction par ancrage **relit le corps installé en production** avant d'écrire son ancre (les corps du
dépôt ont été retouchés plusieurs fois par ancrage : la production fait foi).

---

## 7. Volontairement hors de la vague 1

- **Argent** : état de paiement par élève et par mois, montant dû d'une famille, annulation d'une facture, règles
  de pause, de départ, de transfert, rang de fratrie (PAIEMENT-UN, vague 2). `lire_famille.argent` est `null`.
  Aucune capacité `argent.*` n'ouvre de geste. La paie des enseignants n'est pas touchée.
- **Vie de l'élève** : radiation, suspension par la direction, réinscription, pause « en vacances » (V10),
  transfert vers un autre horaire ou un autre niveau, bascule à 18 ans, changement de titulaire (F4), droits du
  second adulte (F2), séances reportées d'un parti.
- **Évaluation** : classes d'évaluation, évaluateurs, résultats, attestations (vague 2 ; capacités créées,
  indisponibles).
- **Journal complet de la vie de l'élève** (ÉVÉNEMENTS, vague 2) : la vague 1 n'a que `private.ge_journal` (les
  gestes de ce contrat) et `public.eleve_departs`.
- **Signalements** : dépôt par la famille et l'élève adulte, affichage sur les deux dossiers (C7) ; la vague 1 ne
  rend que le signal `signalement_ouvert`.
- **Notes internes** (C3), **fusion de comptes en double** (K6), **import** et **suppressions** par capacité.
- **Agent IA** : le distributeur MCP (`V2-MCP`), le mode `preparer`, les plafonds. Le socle est prêt
  (`ge_acteur`, `gestes_catalogue`).
- **Périmètre d'une capacité** (par côté, par langue, par liste de dossiers, par durée) : une capacité de la vague
  1 vaut pour tous les élèves. Les missions de recrutement gardent leur périmètre.
- **Messagerie d'un collaborateur** au nom de l'équipe (`messages.ecrire_familles`) : le fil « équipe » exige
  encore le rôle `admin`. Le filtre anti-fuite ne vise donc en pratique que les enseignants tant que cela n'est pas
  ouvert.
- **Routage des alertes existantes** (admission reçue, paiement, signalement) : réglable à l'écran, sans effet
  avant la vague 2 (plage NOTIFS).
- **Nouveaux courriels** : aucun modèle nouveau.
- **Déplacement des adresses des classes**, compteurs « Classes à ouvrir » et « Séances reportées » (chantier
  CLASSES).
- **Candidats enseignants et équipe enseignante** sur ce modèle (vague 3) ; « Comptes » garde ses vues
  Enseignants et Direction.
- **Parents séparés** (F3), **Ramadan**, **classe sous le minimum**.
