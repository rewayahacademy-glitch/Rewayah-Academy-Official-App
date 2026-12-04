# CY-S2 : contrat serveur-écrans et progrès (03/12/2026)

Points 2, 3, 5 et 6 du §1 de `docs/current/RESTE-A-FAIRE-2026-12-01.md` (référence :
`docs/current/GESTION-CLASSES/CYCLE-DEMANDE-CRENEAU.md`). Trois migrations, à installer dans cet ordre :
`20261210210000_cy_s2_fondations`, `20261210210100_cy_s2_minutes_regroupement`, `20261210210200_cy_s2_lectures`.
Scénario : `supabase/tests/scenarios_cy_s2.sql`. Les écrans de CY-E2 se construisent sur ce fichier.

## Ce qui est faux, non prouvé ou bloqué

1. **Rien n'est installé en production** (règle du lot) ; preuve = Postgres 16 nu seulement. Rien n'est « fait » avant la
   preuve du directeur.
2. **Les empreintes du preflight (md5 de `prosrc`) viennent d'une base rejouée** (stub_auth puis toutes les migrations de
   `main` au 03/12), pas de la production : si la production diffère, la migration 2 s'arrête avant d'écrire.
3. **Lecteurs qui ignorent encore la minute** : la vitrine (`private.vitrine_*`), `suivi_demandes_horaires_foyer` (v1) et
   `suivi_demandes_horaires_foyer_utc` (la frise), `private.ge_placement_refus`, `creer_classe_depuis_demandes`, et les
   classes (`groupe_creneaux` n'a pas de minute). Pour ne jamais créer une classe à la mauvaise heure, une demande à la
   minute n'a **pas de clé de regroupement** : elle n'est comptée dans aucun créneau et « Créer la classe » ne lui est
   jamais proposé ; `creer_classe_depuis_demandes` la refuse (`creneaux_differents`).
4. **`creer_classe_depuis_demandes` n'est pas touché** (lecture seule pour ce lot) : appelé directement, il accepte encore
   les demandes d'une seule famille. Seules les lectures cessent de proposer le geste.
5. **Une notification regroupée mise à jour ne repart pas en notification poussée** : le push part à l'insertion
   seulement (`private.push_depuis_notification`, AFTER INSERT). Le texte poussé est donc écrit pour rester vrai quel que
   soit le nombre.
6. **Tant que CY-E2 n'est pas livré, la cloche montre la phrase au singulier** d'une notification regroupée (« Une famille
   a accepté le créneau proposé. » alors que trois ont répondu) : CY-S2 et CY-E2 doivent arriver ensemble.
7. `private.push_evenements` n'a pas de ligne pour les événements du cycle (catégorie par défaut, sans étiquette) : les
   pluriels du push ne servent pas ; hors de ce lot.
8. `scenarios_cy_s2.sql` n'est pas dans `ci.yml` (fichier interdit aux agents) : rejoué à la main.
9. Le cas `I-deux-courriels` de `scenarios_cy_s1.sql` est rouge avec et sans CY-S2 : il dépend du jour (un jeudi soir, la
   séance du vendredi est à moins de 24 h). Hors de ce lot.

## Ce qui change

| Objet | Changement |
| :--- | :--- |
| `demandes_horaires_famille.minutes_locales` | nouvelle colonne `smallint[]`, NULL = heures entières ; 0, 15, 30 ou 45 par jour |
| `public.contre_proposer` | `p_creneau` accepte `"minute"` (absente = 0) ; enseignants comptés sur toutes les heures touchées |
| `public.repondre_contre_proposition` | l'acceptation garde la minute ; réponse à la direction regroupée |
| `private.push1_depuis_demande_horaire` | « demande retirée » regroupée |
| `private.cy_tache_horaire` | une seule notification « N demandes attendent », par ensembles (plus de boucle par demande) |
| `private.cy_vivantes`, `private.cy_cle_demande` | jeton décalé de la minute ; pas de clé à la minute ; calcul du moteur matérialisé |
| `public.demandes_creneaux_direction` | minute, `familles_meme_creneau`, « Créer la classe » seulement avec le seuil ET deux familles |
| `public.demandes_par_creneau_direction` | `familles`, `creer_possible` |
| `public.suivi_demandes_horaires_foyer_v2()` | nouvelle |
| `public.demande_creneau_direction(uuid)` | nouvelle |

## `public.suivi_demandes_horaires_foyer_v2()` (famille)

Mêmes garde, lignes et ordre que la v1 (prouvé colonne par colonne par le scénario F), plus :

- `pris_en_charge boolean`, `prise_en_charge_le timestamptz` : seulement tant que la demande est envoyée ; jamais le nom.
- `contre_proposition jsonb` (NULL sauf en attente de réponse) :
  `{sorte, jours[], heures_locales[], minutes_locales[], fuseau, propose_le, echeance, echeance_depassee, reponse: null}`,
  jours et heures **à l'heure du foyer** (`fuseau` = fuseau du foyer) ; ni enseignants ni places.
- `contre_proposition_echeance timestamptz`.
- `fermeture_raison text` : la raison écrite par la direction quand elle ferme la demande.
- `occurrences[]` porte `minute`.

L'adaptateur de l'application lit la v2 et retombe sur la v1 tant que la v2 n'est pas installée (PGRST202).

## `public.demande_creneau_direction(p_demande uuid) -> jsonb` (direction)

Capacité `classes.voir` (refus `42501`), `22023` si `p_demande` est NULL, `null` si la demande est inconnue. Un seul appel.
VOLATILE : sa seule écriture est le journal des accès sensibles quand elle rend des coordonnées.

La ligne de `demandes_creneaux_direction` (même calcul, lue par la file elle-même : `id`, `origine`, `source`,
`source_mots`, `etat`, `cree_le`, `attente_minutes`, `eleve`, `famille`, `creneau_famille`, `creneau_paris`,
`pris_en_charge {le, par {id, nom}}`, `contre_proposition`, `demandes_meme_creneau`, `familles_meme_creneau`,
`enseignants_disponibles`, `places_restantes`, `gestes`…), complétée de :

- `eleve` + `{photo, annee_naissance, age, langue_cours}` ;
- `famille` + `{fuseau, titulaire {id, prenom, nom, langue, courriel, whatsapp}, contact_permis}` : courriel et WhatsApp
  seulement avec `eleves.voir_contact` et jamais sous masquage d'agent ; lecture tracée
  (`audit_logs`, action `demande_creneau_contact_lu`) ;
- `a_la_minute boolean` ;
- `creneau_groupe` (NULL sans clé) : `{cle, nb_demandes, familles, seuil, demandes[≤ 50] {id, cree_le, etat, eleve {id,
  prenom}}, demandes_tronquees, seuil_atteint, creer_possible}` ;
- `historique[]` : l'envoi, puis le journal des gestes faits (`geste`, `le`, `par`, `creneau` d'une proposition sans
  enseignants ni places, `reponse`) ;
- `gestes[]` : avant la vitrine = ceux de la ligne (`inviter_vitrine`, `fermer_demande`) ; demande envoyée =
  `prendre_en_charge` (si pas prise), `contre_proposer` (sauf proposition en attente), `fermer_demande`,
  `placer_choix_classe` (source classe), `creer_classe_depuis_demandes` (seulement si `creer_possible`) ;
- `liens {dossier_eleve, dossier_famille}` avec `eleves.voir`.

## Notifications regroupées (direction)

Une seule ligne par membre de la direction et par événement, **mise à jour** tant qu'elle n'est ni lue, ni écartée, ni
traitée ; une fois lue, la suivante en ouvre une autre. `params` : `groupe: true`, `nb`, `demande_id` (seulement quand
`nb = 1` : la notification ouvre cette demande ; sinon la page filtrée), `derniere_id`, `derniere_le`, `depuis`, `portee`.

- `creneaux_reponse_famille` : `acceptees`, `refusees`, `reponse` (la dernière) ;
- `creneaux_demande_annulee` : rien de plus ;
- `creneaux_demande_attend` : `nb` = demandes en retard **maintenant** (le nombre suit tant que la notification n'est pas
  lue, sans remonter en tête), `heures`, `nouvelles`, `plus_ancienne_le`. Une demande n'est signalée qu'une fois
  (`private.cy_attentes_signalees` ; une alerte unitaire de CY-S1 vaut signalement).

Destination inchangée : `/admin/operations/demandes-creneaux`.

## Performance (base locale, Postgres 16, 400 candidats, 232 demandes vivantes, statistiques à jour)

| Lecture | Avant CY-S2 | Après |
| :--- | ---: | ---: |
| `demande_creneau_direction` (un appel) | — | 61 à 92 ms |
| `demandes_creneaux_direction('vivantes', NULL, 50)` | 238 à 256 ms | 225 à 233 ms |
| `demandes_par_creneau_direction(NULL, 50)` | 319 à 335 ms | 231 ms |
| `suivi_demandes_horaires_foyer_v2()` (v1 pour comparaison) | 25 ms (v1) | 1,8 ms |
| `cy_tache_horaire()`, premier passage (30 demandes en retard) | 43 ms, 30 notifications | 7,8 ms, 1 notification |

Gains : `private.cy_vivantes` calculait le moteur trois fois par demande (CTE recopiée à chaque référence) : 113 ms
→ 36 ms pour 200 demandes ; la file ne recompte que les demandes de même public, langue, genre et cohorte qu'une ligne de
la page ; la demande en entier lit sa ligne par un curseur exact (une ligne au lieu de vingt) ; le suivi de la famille
borne les demandes au foyer du jeton avant le contrôle d'accès (au lieu de l'appeler sur toute la table).
