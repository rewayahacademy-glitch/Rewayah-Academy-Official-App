# EV-S0 : inventaire des objets qui lisent une séance (lecture seule, 29/11/2026)

Tâche `V2-S-EVALUATION`, lot `EV-S0`. Méthode : `pg_proc.prosrc ~ 'session_participants'` et `~ 'sessions'` sur la production
(projet de production de `supabase/CLAUDE.md`, schémas `public`, `private`, `app_private`, lecture seule, le 29/11/2026), vues
(`pg_views`), triggers (`pg_trigger`), tâches (`cron.job`), contraintes (`pg_constraint`), puis relecture du corps des fonctions
qui touchent l'argent, la présence, les alertes ou la salle. Les migrations du dépôt ne servent qu'à retrouver l'origine : la
production fait foi.

## 0. Ce qui est faux, inconnu ou non prouvé

1. **Aucun objet n'a été exécuté avec une séance d'évaluation en production** (il n'y en a aucune : `session_type = 'evaluation'`
   est refusé par `sessions_session_type_check`). Tout classement ci-dessous vient de la lecture du code installé, pas d'un essai.
   L'essai est `scenarios_ev_etancheite.sql` (Postgres nu), puis l'essai du directeur.
2. **Volume** : 67 fonctions lisent `session_participants` ; 130 de plus lisent `sessions` sans le lire ; 6 vues ; 15 triggers
   sur `sessions` et `session_participants` ; 22 tâches `pg_cron`. J'ai relu le corps de **toutes les fonctions qui touchent à
   l'argent** et d'un tiers des autres. Les autres sont classées par leur garde (`groupe_id IS NOT NULL`, `JOIN groupes`), relevé
   par expression régulière sur le corps, **corps non relu** : elles sont nommées au §5 (inconnus I1 à I4).
3. **`sessions_no_teacher_overlap`** (contrainte d'exclusion, `WHERE session_type IN ('standard','child')`) **ne protège pas**
   une séance d'évaluation : un évaluateur peut être placé à la même heure sur un cours et sur une évaluation, ou sur deux
   évaluations. Une contrainte d'exclusion ne se réécrit qu'avec un `DROP` hors de la liste admise : le contrôle est donc
   porté par `private.entretien_personne_occupee` (retouchée par EV-S1), que les gestes d'organisation (EV-S2) devront appeler.
4. **`mes_seances_v` exclue pour l'évaluation** (décision `EVALUATION.md` §5.3) : `lib/features/salle_seance/bornes_salle.dart`
   lit `mes_seances_v` (élève) et `mes_seances_enseignant_v` (enseignant) pour borner l'entrée en salle. **Non prouvé** : la salle
   s'ouvre-t-elle pour une séance absente de ces vues ? C'est l'essai du lot `EV-E2`, qui devra peut-être borner la salle par
   `mes_evaluations`. Rien n'est cassé aujourd'hui (aucune séance d'évaluation).
5. **`evaluations_realisation_coherente` installée diffère de la spec** : en production, une évaluation `planifiee` exige
   `evaluateur_id IS NULL` ; la spec (§2.3) l'autorise renseigné (recopié de la séance). La réécriture d'EV-S1 suit la spec.

## 1. L'argent : le résultat qui compte

| Objet (dernière définition = production) | Ligne citée | Classement | Action EV-S1 |
| :--- | :--- | :--- | :--- |
| `private.fac_seances_essai` | `JOIN public.session_participants sp ... WHERE sp.profile_id = p_profil AND sp.role = 'student' AND s.deleted_at IS NULL AND private.fac_seance_tenue(s.status)` : aucun filtre de type | **À retoucher** : une évaluation tenue compterait comme séance d'essai (`fac_en_essai`, `bf1_finance_profil`, `fac_mensualite`) | `AND s.session_type <> 'evaluation'` |
| `private.pai_eleves_presents` | `FROM public.session_participants sp CROSS JOIN LATERAL private.presence_temps_reel(...) WHERE sp.session_id = p_seance AND sp.role = 'student'` | **À retoucher** : base du montant de paie (`pai_due_seance`), de `pai_releve_seances`, de `pai_minutes_payees`, et de la file « durée indéterminée » de `ses_cloturer_seances_echues` | rend 0 pour une séance d'évaluation |
| `public.remuneration_due_seance` | `IF v_s.groupe_id IS NOT NULL AND p.version IS NOT NULL ... THEN RETURN private.pai_due_seance(...) END IF; RETURN private.x217_remuneration_horaire(p_seance);` : **une séance sans classe tombe sur l'ancienne paie horaire** | **À retoucher** (défense en profondeur : le déclencheur ne l'appelle pas pour `evaluation`, mais `reprendre_alimentation_tresorerie` l'appelle par identifiant) | `RETURN NULL` pour `evaluation` |
| `public.fn115c_montant_propose` (montant remboursable) | `FROM public.session_participants sp JOIN public.sessions x ON x.id = sp.session_id WHERE ... sp.entered_at IS NOT NULL AND x.deleted_at IS NULL` : toute séance « suivie » est **déduite du remboursement** (délai de 14 jours) | **À retoucher** : une évaluation suivie réduirait ce que la famille se fait rembourser | `AND x.session_type <> 'evaluation'` |
| `private.ses_cloturer_seances_echues` (tâche `ses_cloture_auto`, `*/15`) | `IF private.pai_eleves_presents(v_s.id) > 0 AND NOT EXISTS (...) THEN PERFORM public.x217_mettre_en_file('prestation', ..., 'duree_indeterminee')` | **Couvert par** `pai_eleves_presents` (0 pour évaluation : aucune ligne en file) ; sans cela, une file de « décision de paie » naîtrait | aucune retouche propre |
| `public.x217_sessions_cloture_tresorerie` (trigger `sessions_tresorerie_cloture`) | `AND NEW.session_type IN ('standard', 'child') THEN PERFORM public.remuneration_due_seance(NEW.id)` | **Ignore déjà** (preuve : le scénario compte `tresorerie_mouvements`) | — |
| `private.pai_due_seance` | écrit `tresorerie_mouvements` ; atteinte seulement par `remuneration_due_seance` avec `groupe_id` non nul | Ignore déjà (+ garde ci-dessus) | — |
| `private.pai_releve_seances` | `WHERE s.groupe_id IS NOT NULL AND s.deleted_at IS NULL AND s.status IN ('ended','tech_failure')` | Ignore déjà | — |
| `private.bf1_prestations`, `public.mes_revenus_enseignant`, `public.mes_revenus_mois_disponibles` | `WHERE s.groupe_id IS NOT NULL` ; `JOIN public.groupes g ON g.id = p.groupe` | Ignore déjà | — |
| `private.pai_minutes_payees`, `pai_fenetre`, `pai_minutes_enseignant` | `JOIN public.groupes g ON g.id = s.groupe_id` ; lectures sans écriture | Ignore déjà | — |
| `private.x217_remuneration_horaire` | exige une écriture `wallet_entries` `reference_type = 'debit'` pour la séance : aucune n'existe pour une évaluation | Ignore déjà (seconde barrière) | — |
| `public.reprendre_alimentation_tresorerie` | appelle `remuneration_due_seance(source_id::uuid)` | Couvert par `remuneration_due_seance` | — |
| `private.fac_mensualite` | `FROM public.sessions s WHERE s.groupe_id = v_adh.groupe_id ... s.id NOT IN (SELECT ... fac_seances_essai(...))` | Ignore déjà (compte les séances de la classe de l'élève) ; consommateur de `fac_seances_essai` | — |
| `private.fac_en_essai`, `private.bf1_finance_profil` | `SELECT count(*) FROM private.fac_seances_essai(...)` | Couverts par `fac_seances_essai` | — |
| tâches `fac-emission-factures`, `fac-relances-quotidiennes` | ne lisent ni `sessions` ni `session_participants` | Ignore déjà | — |

Conclusion argent : **quatre retouches** (`fac_seances_essai`, `pai_eleves_presents`, `remuneration_due_seance`,
`fn115c_montant_propose`), toutes des **exclusions** : aucun montant, taux ou règle ne change pour un cours.

## 2. Présence, alertes, remplacement, report

| Objet | Ligne citée | Classement | Action |
| :--- | :--- | :--- | :--- |
| `private.remplacement_auto_passer` (tâche `remplacement_auto`, chaque minute), `remplacement_auto_a_faire` | `JOIN public.groupes g ON g.id = s.groupe_id AND g.ended_at IS NULL` ; écrit `seances_reportees (session_id, groupe_id, ...)` | **Ignore déjà** (séance sans classe jamais prise) | — |
| `remplacement_choisir`, `remplacement_choisir_pret`, `remplacement_rang`, `remplacement_enseignant_compatible`, `remplacants_possibles_seance`, `offres_remplacement`, `prendre_remplacement`, `designer_remplacant_admin`, `remplacements_direction`, `lister_seances_reportees`, `lister_incidents_seances` | filtre `groupe_id` / `JOIN groupes` relevé par regex ; corps non relu | Ignore déjà (I1) | — |
| `private.remplacement_fenetres_passer` (tâche `remplacement_fenetres`) | ne lit que des lignes d'alerte de remplacement, créées par `remplacement_auto_passer` | Ignore déjà | — |
| `private.remplacant_libre_a_l_heure` | `JOIN public.sessions autre ... private.c29_enseignant_effectif_session(autre.id) = p_teacher_id` : toute séance occupe l'enseignant | **Effet voulu** (un remplaçant en évaluation n'est pas libre) | — |
| `private.notifier_classe_seances` (trigger `notifications_classe_seances`) | `IF OLD.groupe_id IS NULL OR NOT EXISTS (SELECT 1 FROM public.groupes ...) THEN RETURN` | **Ignore déjà** (aucune annonce « séance annulée/déplacée » à une classe) | — |
| `private.avis_seance_terminee_enseignant` / `_famille` (trigger `seance_terminee_avis_cloture`) | `IF NOT FOUND OR v_s.groupe_id IS NULL THEN RETURN` | **Ignore déjà** | — |
| `private.c29_attribuer_mission_controle` / `c29_clore_mission_controle` (triggers) | `OR NEW.groupe_id IS NULL OR NEW.deleted_at IS NOT NULL THEN RETURN NEW` | **Ignore déjà** (aucune mission de contrôle sur une évaluation) | — |
| `pause_seance_snapshot_trigger` | `AND NEW.groupe_id IS NOT NULL` | Ignore déjà | — |
| `private.c20_record_first_session_event`, `priere_trg_seance`, `seance_jour_ferme_garde`, `suivi_attente_*`, `z_suivi_attente_pret_seances` | `NEW.groupe_id IS NULL` / `WHEN new.groupe_id IS NOT NULL` | Ignore déjà | — |
| `private.fermeture_synchroniser`, `fermeture_notifier`, `fermeture_signaler_conflit` | `JOIN public.groupes g ON g.id = s.groupe_id` | Ignore déjà (une évaluation n'est pas annulée par une fermeture : elle ne se **planifie** pas un jour fermé, EV-S2) | — |
| `private.presence_mesure`, `presence_temps_reel`, `public.etat_presence`, `presence_temps_seance` | lisent `session_events` / `session_participants` d'une séance précise ; ne créent **aucune** absence | **Effet voulu** (la salle mesure l'arrivée) | — |
| `public.retard_en_direct`, `noter_sortie_app`, `sorties_seance` | lecture en direct d'une séance `in_progress` ; `noter_sortie_app` écrit `journal_sorties_app` (accord valide exigé) | **Effet voulu** | — |
| `public.declarer_absence_seance` | `groupe_id` requis (relevé par regex, corps non relu) | Ignore déjà (I1) | — |
| `private.cahier_*` (`cahier_appliquer_exceptions`, `cahier_c3_observations`, `cahier_sourates_validees`, `cahier_semaine_couvert`), `public.brouillon_cahier`, `enregistrer_resume_seance`, `cahier_semaine_depose` | déclencheurs sur `lesson_reports` ; aucun cahier créé automatiquement | Ignore déjà (le cahier se dépose à la main ; I2 : l'écran de l'enseignant ne doit pas en réclamer un pour une évaluation) | — |
| `public.doit_demander_feedback`, `question_feedback_pour` | `where s.groupe_id = v_seance.groupe_id` (rang de la séance dans la classe) | À lire (I1) : avec `groupe_id` NULL, `s.groupe_id = NULL` ne trouve rien, rang 0 : aucune question. Non retouché | — |

## 3. Qui peut entrer, qui est occupé, ce que la liste montre

| Objet | Ligne citée | Classement | Action EV-S1 |
| :--- | :--- | :--- | :--- |
| `public.autoriser_jeton_video` | rôle : `select sp.role ... session_participants` puis, si absent, `c29_enseignant_effectif_session(...) = p_profile_id` donne `teacher` ; `fac_eleve_suspendu`/`acces_paye` refusent un élève suspendu (D4) ; `v_role = 'admin_visible'` : voix et image sans données | **Effet voulu** : l'évaluateur (`sessions.teacher_id`) reçoit `teacher`, l'élève `student`, le deuxième regard `admin_visible` | — (prouvé par `scenarios_ev_salle.sql`) |
| `public.autoriser_jeton_video_eleve` | `select 1 from public.session_participants sp where ... sp.role = 'student'` | Effet voulu (chemin du tuteur pour un enfant) | — |
| `public.autoriser_geste_salle`, `motif_refus_salle`, `salle_passage`, `autoriser_ecoute_archive`, `session_has_participant`, `session_in_household`, `session_belongs_to_teacher`, `tc_annotation_*` | participant ou enseignant de la séance | Effet voulu | — |
| `public.guard_session_participant_cap` | `max_participants_per_session` = 7, `allow_multi_participant_sessions` = true (production) ; les rôles `admin_visible`, `guardian_observer`, `masked_*` sont exclus du compte | **Effet voulu** : 6 élèves admis (prouvé par le scénario salle) | — |
| `public.guard_session_overlap` | `sp.role IN ('teacher','student')` et chevauchement | **Effet voulu** (un élève ne peut pas être en cours et en évaluation) | — |
| `private.entretien_personne_occupee` | `(s.session_type IN ('standard','child') AND (s.teacher_id = x.profil OR effectif = x.profil))` | **À retoucher** : un évaluateur déjà en évaluation n'est pas détecté occupé (les élèves le sont, par la seconde branche) | ajouter `'evaluation'` à la liste |
| `private.candidat_engagement_en_cours` | `s.session_type IN ('standard', 'child')` | **À retoucher** : un candidat enseignant ne doit pas avoir d'évaluation à mener | ajouter `'evaluation'` |
| trigger `sessions_candidat_non_affectable` | `WHEN (new.teacher_id IS NOT NULL AND new.session_type = ANY (ARRAY['standard','child']))` | **À retoucher** : défense en profondeur (un candidat enseignant ne devient pas évaluateur) | recréer le déclencheur avec `'evaluation'` |
| `public.calendrier_retrait_conflits` | `o.session_type IN ('standard','child')` ; ne simule que `JOIN groupes` | Ignore déjà (ne concerne que les séances de classes fermées) | — |
| vue `mes_seances_v` | aucune restriction de type ; `LEFT JOIN groupes cl` ; lue par le planning, le suivi du foyer, l'historique, **et la salle** (`bornes_salle.dart`) | **À retoucher** (décision `EVALUATION.md` §5.3) : une évaluation ne doit pas paraître comme un cours dans le planning et l'historique d'une famille | `AND s.session_type <> 'evaluation'` (voir §0.4 : essai de la salle à `EV-E2`) |
| vue `mes_seances_enseignant_v` | `LEFT JOIN groupes`, `s.teacher_id = auth.uid()` : toute séance de l'enseignant, entretiens compris | **À retoucher** : le planning de l'enseignant ne montre pas l'évaluation comme un cours ; elle s'affichera par `mes_evaluations_a_mener` | `AND s.session_type <> 'evaluation'` |
| vues `presence_seance_v`, `session_peers_v`, `teacher_roster_v` | par séance précise ; `presence_seance_v` sert la **liste de présence de la salle** | **Effet voulu** : la salle d'évaluation a besoin de ces lectures. L'historique d'une famille part de `mes_seances_v` (filtrée) | — |
| `public.seances_passees_eleve_adulte` | `from public.session_participants sp join public.sessions s ... s.status in ('ended','student_absent')` : l'historique d'un adulte | **À retoucher** : une évaluation ne paraît pas dans « mes cours passés » | `and s.session_type <> 'evaluation'` |
| `public.assister_seance` | accepterait tout enfant du foyer, classe ou non, **mais** `EXECUTE` retiré à `authenticated` depuis `0041` (`has_function_privilege` = faux en production le 29/11) | **Ignore déjà** (porte fermée) | — |
| `public.entrer_observation` (seule porte de l'observation par un tuteur, `EXECUTE` ouvert), `budget_observation`, `annonces_observation` | exige un groupe et un enfant du foyer dans la classe (`lien_tuteur_absent` sans groupe, prouvé par `scenarios_ctr01.sql` C10) | **Ignore déjà** : un tuteur n'observe pas une évaluation (D14) ; prouvé pour l'évaluation par `scenarios_ev_salle.sql` | — |
| `public.rejoindre_observation`, `controleur_*`, `demarrer_mission_controle` | observation par le contrôle qualité (rôle `controller`, `aal2`) : refuse seulement une séance dont la personne est partie prenante | **Effet voulu** (le contrôle peut observer une évaluation ; la direction qui assiste passe par `admin_visible`) | — |

## 4. Edge et tâches planifiées

| Objet | Ligne citée | Classement | Action |
| :--- | :--- | :--- | :--- |
| `supabase/functions/_shared/fermeture_salle.ts` | `export const TYPES_DE_COURS = ['standard', 'child'] as const` | **À retoucher** : sans cela, une évaluation dont l'évaluateur est parti laisse des enfants sans adulte | ajouter `'evaluation'` + un test Deno |
| `_shared/seance_salle.ts` | `.select('provider, ws_url, room_name, sessions!inner(status, session_type, ...)')` | Ignore déjà (rend le type, ne le filtre pas) | — |
| `create-room-token`, `livekit-webhook`, `salle-gestes`, `_shared/livekit.ts`, `_shared/publication_differee.ts` | aucune occurrence de `groupe_id`, `standard` ou `child` (`grep`, 29/11) ; rôles `teacher` / `student` seulement | Ignore déjà : rien n'exige une classe | — |
| `observation-coupure` | `guardian_session_visit` seulement | Ignore déjà | — |
| `ses_cloture_auto` (`*/15`) | voir §1 | couvert | — |
| `remplacement_auto`, `remplacement_fenetres` (chaque minute), `entretien_avis` | §2 ; `entretien_avis_passer` : `JOIN sessions s ON s.id = e.session_id` sur `entretiens` | Ignore déjà | — |
| `seances_cloche` (`materialiser_classes_actives`), `fermeture-balayage-nuit`, `horloge_academie`, `horloge_annonces`, `priere-recalcul-nuit` | classes actives / classes seulement | Ignore déjà | — |
| `tache_minute`, `courriels-envoi`, `push-envoi`, `audit_chaine`, purges | ne lisent aucune séance (corps de `tache_minute` relu) | Ignore déjà | — |

## 5. Bilan chiffré

| Classement | Nombre d'objets nommés individuellement |
| :--- | :--- |
| **À retoucher** | **11** : `fac_seances_essai`, `pai_eleves_presents`, `remuneration_due_seance`, `fn115c_montant_propose`, `entretien_personne_occupee`, `candidat_engagement_en_cours`, trigger `sessions_candidat_non_affectable`, vues `mes_seances_v` et `mes_seances_enseignant_v`, `seances_passees_eleve_adulte`, Edge `fermeture_salle.ts` |
| Effet voulu | 14 (jeton, salle, plafond, chevauchement, présence, vues de la salle, `remplacant_libre_a_l_heure`) |
| Ignore déjà (corps ou garde relus) | environ 50 (paie, report, avis, missions, fermeture, Edge) |
| Couvert par une retouche voisine | 5 (`ses_cloturer_seances_echues`, `reprendre_alimentation_tresorerie`, `fac_en_essai`, `bf1_finance_profil`, `fac_mensualite`) |

**Inconnus nommés** (corps non relu, classés par leur garde ; à relire par `EV-S2` avant d'installer ses gestes) :

- **I1** : `declarer_absence_seance`, `lister_incidents_seances`, `lister_seances_reportees`, `fixer_nouvelle_date_seance`, `offres_remplacement`, `remplacants_possibles_seance`, `prendre_remplacement`, `designer_remplacant_admin`, `remplacements_direction`, `doit_demander_feedback` : garde `groupe_id` relevée par expression régulière.
- **I2** : `lister_planning_direction`, `calendrier_seances_concernees`, `calendrier_ecole_liste`, `horloge_seance`, `horloge_classe`, `horloge_interlocuteurs`, `prochaine_seance_groupe`, `position_reprise_seance`, `positions_reprise_supports_seance`, `enregistrer_page_presentee`, `enregistrer_position_support`, `priere_*`, `pause_seance_*` : listes et outils de classe ; une évaluation sans classe n'y paraît pas, **non prouvé**.
- **I3** : `chiffres_academie`, `indicateurs_admin`, `anomalies_qualite`, `releve_qualite_seance`, `mes_donnees_export`, `fiche_eleve_direction`, `praxis_dossier`, `apercu_familial` : tableaux de bord et exports ; compteurs de séances qui compteront peut-être une évaluation (aucun montant). À lire par `EV-E1`.
- **I4** : `lp_phase`, `cpt_situation`, `cpt_anonymiser`, `suppr_retirer` (effacement légal : une séance d'évaluation d'un élève supprimé est-elle anonymisée ?) : **à relire avant `EV-S2`**, c'est le seul inconnu qui touche à une obligation légale.
