-- Liste blanche des fonctions volatiles de `public` executables par un compte
-- connecte. Audit final 16/10/2026, lot L1-09. Toute fonction qui apparait ici
-- a ete relue : garde positive sur le role ET app_account_valid(), ou fonction
-- d'ecriture volontairement ouverte. Ajouter une ligne = une relecture.
-- La presence dans la liste ne prouve pas la garde (cas geler_archive_seance, corrige
-- par L1-08-reprise) : la requete de controle est
--   select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--    where n.nspname = 'public' and p.provolatile = 'v' and p.prosecdef
--      and has_function_privilege('authenticated', p.oid, 'execute')
--      and p.prosrc like '%app_role()%' and p.prosrc not like '%app_account_valid%';
-- et elle rend zero ligne.
--
-- Ce scenario ne vaut que sous le stub de `stub_auth.sql` qui pose les
-- privileges par defaut de Supabase : sur l'ancien stub, `authenticated` n'avait
-- aucun EXECUTE explicite et le scenario echouait pour la mauvaise raison (anon,
-- authenticated vides) ou ne mesurait rien.
--
-- Comparaison avec STAGING (MESURES-2026-10-16.md section 3) : NON VERIFIABLE
-- CONTRE STAGING fonction par fonction (aucun acces a STAGING cette nuit). Les
-- totaux concordent : 552 fonctions dans `public`, 313 SECURITY DEFINER, 165
-- DEFINER volatiles executables par `authenticated`, comme sur STAGING. Le
-- rejeu local en liste 169 au total : les 4 de plus sont des fonctions
-- SECURITY INVOKER (guard_profile_privileged_columns, guard_jeton_agent_immuable,
-- tc_groupes_observation_bump_revision, signer_contrat), que la section 3 ne
-- compte pas.
--
-- Les trois lignes marquees `A RETIRER PAR L1-01` sont les fonctions que le
-- lot L1-01 ferme (P0-1). Ce scenario echoue tant qu'une fonction hors liste
-- est ouverte ; une fois L1-01 appliquee, retirer ces trois lignes, et il doit
-- toujours passer.
--
-- Cote anon : une seule exception documentee, `agent_pre_request()`, ouverte a
-- anon, authenticated, service_role et agent_ro par 0014 (section 7) car
-- PostgREST l'appelle avant chaque requete, sous n'importe quel role ; elle ne
-- prend aucun parametre et ne lit que le jeton de l'appelant.
begin;
set local search_path = public, pg_catalog;
do $$
declare
  v_liste text[] := array[
    -- « Ecrire a la classe » (23/12/2026) : l'enseignant effectif de la seance seulement (app_role() = 'teacher',
    -- app_account_valid(), par private.phrase_classe_enseignant). Ecrit une phrase, ou l'heure de son retrait. Relues par
    -- l'agent.
    'phrase_classe_envoyer(uuid,text,uuid)',
    'phrase_classe_retirer(uuid,uuid)',
    -- DONNEES-1223 (23/12/2026) : geler l'effacement d'une piece pour un litige. Qui peut appeler : la direction
    -- (app_role() = 'admin', app_account_valid()) en double verification, sur une piece que read_kyc_documents() lui
    -- montre. Ce qu'elle ecrit : effacement_gele_le et effacement_gele_motif, une ligne de journal sans le motif.
    -- Relue par l'agent.
    'geler_effacement_piece(uuid,boolean,text)',
    -- LOT APPAREILS (22/12/2026) : l'appareil d'un eleve dit quelle session il vient d'ouvrir. Qui peut appeler : un
    -- eleve (app_role() = 'student', app_account_valid()), avec le jeton de SON appareil (profile_id = auth.uid(),
    -- appareil non retire). Ce qu'elle ecrit : devices.auth_session_id, lue dans son propre jeton d'acces. Aucune
    -- notification. Relue par l'agent.
    'rattacher_session_appareil(text)',
    -- ABSENCE-PERIODE (11/12/2026, A3 du guide de l'enseignant) : l'absence annoncee avec une date de depart et
    -- une date de retour. Qui peut appeler : un enseignant (app_role() = 'teacher', app_account_valid()), sur ses
    -- seules periodes (enseignant_id = auth.uid()). Ce qu'elles ecrivent : une ligne de public.absences_enseignant
    -- (annonce : preavis, duree, anticipation et chevauchement verifies ; ecourter : retour plus tot, jamais dans le
    -- passe ; annuler : avant le depart), les seances de la periode dans l'horizon declarees absentes par
    -- l'evenement du circuit existant (remplacements_seance, absence_declaree, acteur = le titulaire), une ligne de
    -- journal (log_sensitive_access) et une notification par administrateur actif. Relue par l'agent.
    'declarer_absence_periode(date,date,uuid)',
    'ecourter_absence_periode(uuid,date)',
    'annuler_absence_eleve(uuid,uuid)',
    'annuler_absence_periode(uuid)',
    'corriger_seance_eleve_absent(uuid,text,uuid)',
    'modifier_absence_eleve(uuid,date,date,text,uuid)',
    'noter_absence_eleve(uuid,date,date,text,uuid)',
    -- POINT-DE-SEANCE (11/12/2026, lot 6 et P7 du guide de l'enseignant) : l'enseignant envoie ou corrige le point
    -- de fin de seance. Qui peut appeler : un enseignant (app_role() = 'teacher', app_account_valid()), enseignant de
    -- la seance (private.point_seance_enseignant : effectif, sinon attitre), seance tenue ; correction dans le delai
    -- point_seance.modifiable_heures. Ce qu'elle ecrit : public.point_seance, public.point_seance_eleves (eleves
    -- presents seulement), public.point_seance_journal, et la page d'arret dans public.classe_position_reprise (sauf
    -- si une seance plus recente l'a deplacee). Aucune notification. Relue par l'agent.
    'point_seance_envoyer(uuid,jsonb,text,integer)',
    -- CAHIER-PAR-ELEVE (25/12/2026) : l'enseignant envoie ou corrige le cahier d'une seance, passages compris. Memes
    -- gardes que point_seance_envoyer, qu'elle appelle. Ce qu'elle ecrit en plus : public.point_seance_passages, les
    -- remarques de public.point_seance_eleves, l'identifiant d'envoi du journal. Un envoi rejoue n'ecrit rien.
    'cahier_envoyer(uuid,uuid,jsonb,jsonb,jsonb,text,integer,boolean)',
    -- UNE SEULE PAGE DE FIN (26/12/2026) : ce que l'ancien cahier ecrivait, geste par geste. Qui peut appeler : un
    -- enseignant (app_role() = 'teacher', app_account_valid()) qui tient la seance, ou la derniere seance de la classe ou
    -- l'eleve etait inscrit ; 42501 sinon. Ce qu'elles ecrivent : une ligne de session_presence_override (jamais une
    -- decision de la direction) et une ligne d'audit ; une ligne de sourates_validees ; une ligne de cahier_observations.
    -- Aucune notification.
    'point_presence_corriger(uuid,uuid,text)',
    'valider_sourate(uuid,uuid,integer)',
    'dire_pret_bilan(uuid,uuid,boolean)',
    -- « J'ai révisé » : l'élève pour sa dernière leçon, sa famille pour un cours manqué ; gardes par foyer.
    'lecon_revisee(uuid,uuid,boolean)',
    -- PAIE-SUITE (11/12/2026, P5 du guide de l'enseignant) : la direction fixe le montant minimum a partir duquel les
    -- gains de remplacement sont verses. Qui peut appeler : admin (app_role() = 'admin', app_account_valid()). Ce
    -- qu'elle ecrit : une ligne de public.paie_minimum_remplacement (mois en cours ou a venir, jamais un mois passe,
    -- montant 0 a 10 000 000) et une ligne de journal (log_sensitive_access). Relue par l'agent.
    'fixer_minimum_remplacement(bigint,date)',
    -- REGLAGES-PAIE (11/12/2026, point 2) : la direction change les reglages du point de fin de seance. Qui peut
    -- appeler : admin (app_role() = 'admin', app_account_valid()). Ce qu'elle ecrit : au plus trois lignes de
    -- public.app_config (point_seance.modifiable_heures 1 a 168, point_seance.a_suivi_par_semaine 0 a 7,
    -- point_seance.tient_lieu_de_cahier), journalisees par app_config_history, et une ligne de journal
    -- (log_sensitive_access). Relue par l'agent.
    'fixer_reglages_point_seance(integer,integer,boolean)',
    -- GUIDE-PRIME (11/12/2026, A6 du guide de l'enseignant) : l'enseignant sorti de la salle apres le delai hors de
    -- l'application. Qui peut appeler : un enseignant (app_role() = 'teacher', app_account_valid()), enseignant
    -- effectif (private.c29_enseignant_effectif_session) d'un cours standard ou enfant en cours ; absence au moins
    -- egale a salle.sorties.delai_secondes. Ce qu'elle ecrit : une ligne de public.sorties_enseignant_salle (heure du
    -- serveur, une au plus par seance et par 2 minutes) et une notification par administrateur actif. Relue par l'agent.
    'signaler_sortie_enseignant(uuid,integer)',
    -- GE-COMPTES (29/11/2026, V1-S-COMPTES) : les sept gestes de correction de compte. Qui peut appeler : la
    -- personne qui a la capacite comptes.corriger (private.exiger_capacite, via private.ge_ouvrir : compte valide,
    -- rôle admin, associe, teacher ou accountant, jamais un tuteur ni un eleve), cle d'idempotence obligatoire, motif
    -- de 3 a 500 signes. Ce qu'elles ecrivent : le profil (role, foyer, nom, genre), student_profiles (retrait par
    -- deleted_at, type, annee), les classes quittees, les pauses et factures a venir annulees (statut, jamais
    -- supprimees), un depart, la ligne retiree de la demande, private.corrections_comptes, private.ge_journal,
    -- audit_logs et des notifications. Ce qu'elles n'ecrivent jamais : le matricule, une suppression, la paie.
    -- Relue par l'agent du lot le 29/11/2026.
    'changer_eleve_en_tuteur(uuid,text,uuid)',
    'retirer_profil_eleve(uuid,text,uuid)',
    'retablir_profil_eleve(uuid,text,uuid)',
    'corriger_identite(uuid,text,text,text,integer,text,uuid)',
    'ajouter_enfant_famille(uuid,text,text,text,integer,text,text,uuid)',
    'rattacher_enfant_famille(uuid,uuid,text,uuid)',
    'changer_type_eleve(uuid,text,integer,text,text,uuid)',
    -- V1-NOMS-DOUBLES (29/11/2026) : confirmer ou corriger le nom d'un eleve ou d'un tuteur signale. Qui peut appeler : la
    -- personne qui a la capacite comptes.corriger (private.ge_ouvrir), cle d'idempotence, motif de 3 a 500 signes. Ce qu'elle
    -- ecrit : par corriger_identite le nom du profil ; seule, le nom de la ligne de la demande (colonne nom, quand elle est
    -- vide) ; private.ge_journal. Elle ne touche ni le matricule ni aucune suppression. Relue par l'agent du lot.
    'corriger_nom(uuid,text,text,text,uuid)',
    -- V1-FAMILLE-GESTES (29/11/2026, 20261210198000 et 20261210198100). Qui peut appeler : la personne qui a la capacite
    -- comptes.corriger (private.ge_ouvrir), cle d'idempotence, motif de 3 a 500 signes. ajouter_profil_eleve_adulte (K7)
    -- ecrit une ligne de student_profiles (profil d'eleve adulte d'un tuteur qui n'en a jamais eu), private.corrections_comptes,
    -- private.ge_journal, audit_logs et une notification. retirer_profil_double annule (statut) les factures a_financer du
    -- double, le sort de ses classes (private.ge_comptes_sortir), date son profil et son profil d'eleve, desactive et bannit
    -- son compte ; retablir_profil_double remet ce que la correction avait garde. Ce qu'elles n'ecrivent jamais : le
    -- matricule, une suppression, private.retraits_comptes (pas d'anonymisation), la paie. Relue par l'agent du lot.
    'ajouter_profil_eleve_adulte(uuid,text,text,text,uuid)',
    'retirer_profil_double(uuid,uuid,text,uuid)',
    'retablir_profil_double(uuid,text,uuid)',
    'abandonner_reprise_tresorerie(bigint,text)',
    'accepter_demande_presentation(uuid)',
    -- FAC-E-01 (18/10) : la direction accorde et retire les bourses, note les parrainages.
    'accorder_bourse(uuid,text)',
    'accorder_capacite_controle(uuid,timestamp with time zone,timestamp with time zone,boolean,uuid[],uuid[],uuid)',
    -- Lot (A) tarifs particuliers (02/11) : acces offert ou prix special saisi par la direction ; garde private.fac_direction() (admin, compte valide).
    'accorder_tarif_particulier(uuid,text,integer,bigint,date,text)',
    'admin_library_review_rights(uuid,uuid,jsonb,integer)',
    'affecter_enseignant_classe_c11bis(uuid,uuid)',
    -- Salle 3 (03/11) : l'affectation d'une candidate, lecture de la direction de son cote, journalisee hors portee ; garde positive admin et app_account_valid().
    'affectation_candidat(uuid)',
    -- CAND-L2A2 (22/10) : admission en Salle de verification (transition 10), direction active de son cote (moteur, controles nommes).
    'admettre_salle_verification(uuid,integer,text)',
    -- PX-1 (16/11) : les trois portes de la direction pour Praxis. Qui peut appeler : la direction seulement, garde positive
    -- public.app_account_valid(), public.app_role() = 'admin' et auth.jwt() ->> 'aal' = 'aal2'. Ce que chaque porte ecrit :
    -- emettre_cle une ligne de private.praxis_cles (l'empreinte sha256, jamais le secret) plus une ligne d'audit ;
    -- revoquer_cle la revocation d'une cle (date, auteur, motif) plus une ligne d'audit ; regler les reglages de
    -- private.praxis_reglages (actif, autonome, plafond par heure) plus une ligne d'audit. Ce qu'elles n'ecrivent
    -- jamais : un compte, un role, un message, une annonce. Les outils de Praxis (praxis_*) ne sont executables que par
    -- service_role : hors de cette liste.
    -- PAIEMENT-UNIFIE P5 (23/11) : demander le paiement d'un eleve maintenant ; garde private.fac_direction().
    'demander_paiement_maintenant(uuid)',
    -- PAIEMENT A VERIFIER (25/12/2026) : garde private.fac_direction() (role ET compte valide), motif obligatoire, journal.
    'paiement_a_verifier_clore(uuid,text)',
    -- PAIEMENT-FAMILLE-ACCES D7 (23/11) : la direction reconnait le reglement d'une dette de famille ; garde role admin et app_account_valid(), motif obligatoire, trace log_sensitive_access.
    'regler_dette_famille(uuid,text)',
    -- SALLE-SECOND-APPAREIL (23/11) : un profil, un appareil a la fois dans une seance. Gardes : private.salle_peut_agir_pour (soi-meme ou
    -- le tuteur du foyer pour son eleve, compte valide) ; la demande n'est lisible, annulable ou repondable que par son demandeur ou le profil concerne.
    'salle_battement(uuid,uuid,uuid,text)',
    'salle_repondre_passage(uuid,boolean)',
    'salle_etat_passage(uuid)',
    'salle_annuler_passage(uuid)',
    'direction_praxis_emettre_cle(text,text,timestamp with time zone,uuid)',
    'direction_praxis_regler(boolean,boolean,integer)',
    -- PX-4 (17/11) : MODE ESSAI, la porte du directeur (administrateur valide, aal2) qui nomme les conversations d'essai
    -- (dix au plus, existantes) dans private.praxis_reglages.essai_fils, plus une ligne d'audit (praxis_regle_essai). Tant que la
    -- liste n'est pas vide, Praxis ne voit que ces fils et n'annonce rien. Elle n'ecrit ni message, ni annonce, ni compte.
    'direction_praxis_regler_essai(uuid[])',
    -- PX-2 (17/11) : trois portes de la direction (administrateur valide, aal2). regler_donnees_reelles ouvre ou ferme les donnees reelles
    -- (faux a l'installation, ouvert par le directeur apres la publication de la politique) ; valider execute le geste PREPARE par Praxis
    -- par la porte publique existante, sous l'identite de la direction, et marque la proposition validee ; ecarter la marque ecartee.
    -- Chacune ecrit private.praxis_reglages ou private.praxis_propositions et une ligne d'audit ; aucune n'ecrit directement un dossier.
    -- direction_praxis_propositions est STABLE : hors de cette liste.
    'direction_praxis_ecarter(uuid,text,uuid)',
    'direction_praxis_regler_donnees_reelles(boolean)',
    'direction_praxis_repondre(uuid,text)',
    -- PRAXIS-PLAFOND-GLOBAL (20261129870000) : le plafond d'appels par cle et par heure ; admin, aal2, une ligne d'audit.
    'direction_praxis_regler_plafond(integer)',
    -- PX-5 (20261130300000) : le plafond des ouvertures de dialogue de Praxis (100 par 5 heures a l'installation) ; admin, aal2, une
    -- ligne d'audit (praxis_regle_ouvertures). Elle n'ecrit que private.praxis_reglages : ni message, ni dossier, ni compte.
    'direction_praxis_regler_ouvertures(integer,integer)',
    -- PX-6 (20261130800000) : les jours pendant lesquels une conversation reste a la direction, et la reouverture des entretiens
    -- ecrits de Praxis ; admin, aal2, une ligne d'audit (praxis_regle_conversations). Elle n'ecrit que private.praxis_reglages.
    'direction_praxis_regler_conversations(integer,boolean)',
    'direction_praxis_valider(uuid,integer,text,uuid[])',
    -- PX-3 (17/11) : « Ce que Praxis a envoye », LECTURE de la direction, administrateur au compte valide (la double
    -- verification n'est pas exigee pour lire). Elle n'ecrit qu'une ligne d'audit (public.log_sensitive_access, action
    -- praxis_journal_lu : qui a lu, la limite et le curseur, jamais un texte) : c'est pourquoi elle est VOLATILE.
    -- direction_praxis_etat est STABLE et ne laisse aucune trace : hors de cette liste.
    'direction_praxis_journal(integer,bigint)',
    'direction_praxis_revoquer_cle(uuid,text,uuid)',
    -- BE-2a-1 (16/11) : les missions. Qui peut appeler : la direction seulement, garde positive public.app_role() = 'admin',
    -- public.app_account_valid() et auth.jwt() ->> 'aal' = 'aal2'. Ce que chaque porte ecrit : une ligne de private.missions,
    -- de private.mission_attributions ou de private.mission_journal, plus une ligne d'audit (log_sensitive_access).
    -- Ce qu'elle n'ecrit jamais : le compte de la personne (role, statut, genre), les candidatures, les gestes.
    -- lister_missions et lister_attributions n'ecrivent rien : elles sont STABLE, donc hors de cette liste.
    'accorder_mission(uuid,uuid,jsonb,timestamp with time zone,timestamp with time zone,uuid)',
    'archiver_mission(uuid,text,uuid)',
    -- CHIFFRES-ACADEMIE (21/11) : les chiffres de la page de la direction. Volatile pour UNE seule raison : elle
    -- recalcule, au plus toutes les 10 minutes, l'unique ligne de app_private.chiffres_cache (des nombres seulement).
    -- Garde positive : app_account_valid() ET app_role() = 'admin', sinon 42501 ; aucun parametre ; ne rend que des
    -- agregats ; n'ecrit nulle part ailleurs. Relue par l'agent du lot le 21/11/2026.
    'chiffres_academie()',
    -- GUIDE-AVIS (21/11) : le lecteur du guide de l'enseignant pose ou retire son avis (« jaime », « pas_clair ») sur une
    -- partie. Garde : celle de la lecture du guide (public.lire_lettre_candidats : role enseignant du jeton en garde positive,
    -- profil enseignant ouvert, compte actif ou candidature en cours avec ses accords), via private.guide_avis_acces(), sinon
    -- 42501 ; pas app_account_valid(), qui refuserait les candidats en attente (pending_kyc) qui lisent le guide. N'ecrit
    -- qu'une ligne de private.guide_avis, celle de l'appelant. Relue par l'agent du lot le 21/11/2026.
    'donner_avis_guide(text,text)',
    -- GUIDE-COMMENTAIRES (21/11) : le lecteur du guide ecrit dans son fil prive (garde : celle de la lecture du guide, comme
    -- donner_avis_guide) ; la direction repond (garde positive app_role() = 'admin' ET app_account_valid()). N'ecrivent
    -- qu'une ligne de private.guide_commentaires. Relues par l'agent du lot le 21/11/2026.
    'commenter_guide(text,text)',
    'repondre_commentaire_guide(uuid,text)',
    -- H4-BIS (18/12/2026) : le lecteur qui a pose « Pas clair » dit en une ligne ce qui n'est pas clair (garde : celle de
    -- la lecture du guide, private.guide_avis_acces, comme donner_avis_guide ; refus si son avis sur la partie n'est pas
    -- « pas_clair »). N'ecrit qu'une ligne de private.guide_commentaires, la sienne. Relue par l'agent du lot le 18/12/2026.
    'preciser_pas_clair(text,text)',
    'creer_mission(text,text[],uuid)',
    'retirer_mission(uuid,text,uuid)',
    'agent_pre_request()',
    -- GE-PLACEMENT (29/11/2026, V1-S-PLACEMENT) : les gestes de placement et de depart. Garde positive : private.exiger_capacite
    -- (via private.ge_ouvrir) sur la capacite du catalogue de gestes ; compte valide ; cle d'idempotence ; motif ; une ecriture
    -- par geste (groupe_membres par ajouter_eleve_groupe, eleve_departs, app_config pour la mixite) plus le journal. Relues par l'agent du lot le 29/11/2026.
    'accepter_et_placer(uuid,integer,jsonb,text,uuid)',
    'annuler_depart(uuid,text,uuid)',
    'enregistrer_depart(uuid,date,text,text,uuid)',
    'placer_eleve(uuid,uuid,text,uuid)',
    'placer_plusieurs(jsonb,text,uuid)',
    'regler_mixite_enfants(boolean,text,uuid)',
    'regler_photo_enfant_obligatoire(boolean,text,uuid)',
    'retirer_de_classe(uuid,uuid,text,uuid)',
    -- CL-S3 (30/11/2026) : les sept gestes de classe. Garde positive : private.exiger_capacite (classes.gerer ou seances.gerer) via
    -- private.ge_ouvrir ; cle d'idempotence ; motif ; chaque geste appelle UNE ancienne fonction de production (dont la garde lit la
    -- meme capacite) puis ecrit au journal. Relues par l'agent du lot le 30/11/2026.
    'changer_enseignant_classe(uuid,uuid,text,uuid)',
    'creer_classe(text,jsonb,text,uuid)',
    'designer_remplacant(uuid,uuid,boolean,text,uuid)',
    'fermer_classe(uuid,text,text,uuid)',
    'fixer_date_seance(uuid,timestamp with time zone,text,uuid)',
    'modifier_creneaux_classe(uuid,jsonb,text,uuid)',
    'regler_classe(uuid,jsonb,text,uuid)',
    -- GE-VITRINE (30/11/2026, VT-S1) : choisir une carte de la vitrine (la famille) et regler le placement direct (la direction).
    -- Garde positive : app_account_valid() ET role guardian ou student ET peut_decrire_apprenant (choisir_carte_vitrine) ;
    -- private.exiger_capacite via private.ge_ouvrir (regler_placement_direct_famille). Une demande horaire ecrite, jamais un
    -- placement ; cle d'idempotence ; journal. Relues par l'agent du lot le 30/11/2026.
    'choisir_carte_vitrine(uuid,text,text,uuid,jsonb)',
    'regler_placement_direct_famille(boolean,text,uuid)',
    -- GE-VITRINE (30/11/2026, VT-D) : placer d'un clic l'eleve dans la classe que sa famille a choisie. Garde positive :
    -- private.exiger_capacite('classes.placer') via private.ge_ouvrir ; la porte du placement (private.ge_pl_placer) decide ; une
    -- ecriture de groupe_membres, la demande passe a classe_validee, le journal ; cle d'idempotence. Relue par l'agent du lot le 30/11/2026.
    'placer_choix_classe(uuid,text,uuid)',
    -- VT-STOCK-S (01/12/2026) : la famille renseigne le genre d'un eleve qui n'en a pas. Garde positive : app_account_valid() ET
    -- role guardian ou student ET peut_decrire_apprenant (comme choisir_carte_vitrine) ; seule ecriture : profiles.gender quand
    -- il est vide ; cle d'idempotence ; journal. Relue par l'agent du lot le 01/12/2026.
    'renseigner_genre_eleve(uuid,text,uuid)',
    -- CY-S1 (01/12/2026) : le cycle d'une demande de creneau. Gestes de la direction : garde positive
    -- private.exiger_capacite (classes.placer ; classes.gerer et classes.placer pour creer_classe_depuis_demandes) via
    -- private.ge_ouvrir ; motif de 3 a 500 signes (facultatif pour prendre_en_charge) ; cle d'idempotence ; verrous foyer puis
    -- eleve ; journal ; jamais d'effacement. Geste de la famille (repondre_contre_proposition) : garde positive
    -- app_account_valid() ET role guardian ou student ET peut_decrire_apprenant ; cle d'idempotence ; journal.
    -- Relues par l'agent du lot le 01/12/2026.
    'prendre_en_charge(uuid,uuid,text)',
    'contre_proposer(uuid,jsonb,text,uuid,integer)',
    'fermer_demande(uuid,text,uuid)',
    'inviter_vitrine(uuid,text,uuid)',
    'creer_classe_depuis_demandes(uuid[],uuid,text,text,uuid)',
    'repondre_contre_proposition(uuid,boolean,uuid)',
    -- CY-S2 (03/12/2026) : une demande de creneau en entier pour la direction. Lecture : garde positive
    -- private.moteur_garde('classes.voir') (comme demandes_creneaux_direction) ; les coordonnees de la famille seulement avec
    -- eleves.voir_contact et jamais sous masquage d'agent. VOLATILE parce que sa seule ecriture est le journal des acces
    -- sensibles (public.log_sensitive_access), comme lire_famille. Relue par l'agent du lot le 03/12/2026.
    'demande_creneau_direction(uuid)',
    -- GE-CORRECTIFS-FAMILLE (29/11/2026, pilote) : lire une famille ecrit le journal des acces sensibles
    -- (public.log_sensitive_access), elle est donc VOLATILE (STABLE, PostgREST la rejouait en lecture seule : HTTP 405).
    -- Garde positive : private.exiger_capacite. Lecture seule des donnees de la famille ; seule ecriture, le journal.
    'lire_famille(uuid)',
    'ajouter_eleve_groupe(uuid,uuid,text)',
    'ajouter_niveau_programme(uuid,text,text,text,integer,text)',
    'annuler_evaluation(uuid,text)',
    'annuler_invitation_conjoint()',
    -- CPT-SUPPR-EXPORT (18/10) : la personne annule sa demande de suppression (compte valide).
    'annuler_suppression_compte()',
    'annuler_upload_bibliotheque(uuid)',
    -- BIBLIOTHEQUE-UNE (20261123921000, 12/11/2026) : la vignette d'un document, deposee en deux temps comme son fichier ; direction active de son cote (garde positive admin et app_account_valid), intention propre a l'appelant, confirmation signee relue par la base ; seule ecriture : library_resource.vignette_cle.
    'annuler_vignette_bibliotheque(uuid)',
    'confirmer_vignette_bibliotheque(uuid,text,bigint,text,text)',
    'demander_vignette_bibliotheque(uuid,text,bigint,text)',
    'lire_vignette_bibliotheque(uuid)',
    -- CAND-L3 (23/10) : apercu d'import des formulaires, super-admin en double verification (aal2) exigee en base, aucune ecriture sauf le journal d'acces.
    'apercu_import_formulaires(text,text,text,jsonb,text)',
    -- INVITATIONS-PERSONNELLES (20261120000000, 07/11) : apercu des candidats importes a inviter, direction active super-admin en aal2 (garde role ET app_account_valid, puis private.inv_cand_garde), comptes seulement, audit.
    'apercu_invitations_candidats_importes()',
    -- CAND-PREVENIR (24/10, porte par CANDIDATS-FLUX 06/11) : apercu des personnes a prevenir par e-mail (direction active de son cote, compteurs seulement, audit).
    'apercu_prevenir_par_courriel()',
    -- CAND-L2A2 (22/10) : apercu d'une action groupee, direction active de son cote (trace des candidatures hors portee).
    'apercu_lot_candidats(text,uuid[])',
    'autoriser_ecoute_archive(uuid)',
    'autoriser_lecture_piece_identite(uuid)',
    'autoriser_lecture_version(uuid)',
    -- REVENUS-VERITE point 5 (20261110210000, 06/11/2026) : la direction annule un autre revenu (annule_le, jamais d'effacement) ; garde admin et compte valide ; journalisé ; relue deux fois.
    'autre_revenu_annuler(uuid)',
    -- REVENUS-VERITE point 5 (20261110210000, 06/11/2026) : la direction attribue une aide Internet, une prime ou une mission du mois ; garde admin et compte valide ; idempotence par clé ; journalisé ; relue deux fois.
    'autre_revenu_attribuer(uuid,date,text,text,bigint,text)',
    -- CALENDRIER-ET-PAUSES (12/11) : la direction saisit une date du calendrier de l'ecole ; garde positive admin et app_account_valid().
    'calendrier_ecole_enregistrer(uuid,text,text,text,date,date,text,text,uuid)',
    -- CALENDRIER-ET-PAUSES (12/11) : la direction publie ou retire de la publication ; garde positive admin et app_account_valid().
    'calendrier_ecole_publier(uuid,boolean)',
    'changer_affichage_evaluation(uuid,text)',
    -- COULEUR-PROFIL 22 i (20261110500000, 06/11/2026) : couleur d'un profil, garde tuteur du foyer ou adulte autonome ; relue deux fois.
    'choisir_accent_profil(uuid,text)',
    'choisir_offre_horaire(uuid,uuid,text)',
    'clore_exception_progression(uuid,text)',
    'clore_regle(uuid,text)',
    'cloturer_groupe(uuid,text)',
    'com_annonce_marquer_lue(uuid)',
    -- ANNONCES-SIMPLES (20261126900000, 14/11/2026) : envoi par la direction active (com_appelant admin + app_account_valid) ; vue par un lecteur adulte ou candidat, jamais un mineur.
    'com_annonce_envoyer(text[],text,text,timestamp with time zone,boolean,uuid)',
    'com_annonce_vue(uuid)',
    -- ANNONCES-SERVEUR (20261130976000, 21/11/2026) : fermer et rouvrir une annonce, par son lecteur seulement (private.com_annonce_lecteur : adulte au compte actif ou candidat, jamais un mineur ; annonce lisible par lui, 42501 sinon). Ce qu'elles ecrivent : la seule ligne de l'appelant dans com_annonce_fermetures (fermee vrai ou faux), rien d'autre.
    'com_annonce_fermer(uuid)',
    'com_annonce_rouvrir(uuid)',
    'com_annonce_publier(text,text,text,timestamp with time zone,uuid)',
    'com_envoyer_message(uuid,text,uuid)',
    -- IMAGES-MESSAGERIE (20261129100100 et 20261129100300, 16/11/2026) : depot, confirmation signee (HMAC) et annulation d'une image, coeur pose ou retire. Garde positive app_account_valid() ET droits du fil (private.com_image_droits : participant, ecriture pour le depot) ; le depot refuse en plus tout eleve mineur ; 42501 sinon. Ce qu'elles peuvent ecrire : UNE ligne com_message_images (20 par heure et par personne) ou le coeur de l'appelant, jamais celui d'un autre.
    'message_image_demander(uuid,text,bigint,text,bigint,integer,integer,text)',
    'message_image_confirmer(uuid,text,text,text,text)',
    'message_image_annuler(uuid)',
    -- C3 (revue adverse finale 2 du 04/12/2026, 20261210212000) : l'auteur pose l'intention d'abandon de SON depot en attente. Garde positive app_account_valid() ou candidat de MESSAGES-CANDIDAT, et auteur = auth.uid() (42501 sinon). Ce qu'elle ecrit : abandon_demande_le de cette seule ligne, une fois.
    'message_image_poser_abandon(uuid)',
    'aimer_message(uuid)',
    'ne_plus_aimer_message(uuid)',
    'com_fil_pour_objet(text,uuid)',
    'com_marquer_lu(uuid)',
    'com_ouvrir_conversation(text,uuid,text)',
    'completer_kyc_document()',
    'completer_niveau_demande_horaire(uuid)',
    'configurer_canal_support(text,text)',
    -- CAND-L3 (23/10) : confirmation de l'import des formulaires (super-admin, aal2, cle d'idempotence, jeton HMAC).
    'confirmer_import_formulaires(text,text,text,text,jsonb,text,jsonb,text)',
    'confirmer_import_inscriptions(text,text,jsonb)',
    -- CAND nom latin (23/10, porte par CANDIDATS-FLUX 06/11) : la personne confirme son nom en lettres latines.
    'confirmer_nom_latin(text)',
    'confirmer_upload_bibliotheque(uuid,text,bigint,text,text)',
    'controleur_ajouter_complement(uuid,text,text)',
    'controleur_envoyer_message(uuid,uuid,text)',
    'controleur_fil_de_mission(uuid)',
    'controleur_lister_fils()',
    'controleur_lister_rapports()',
    -- LISTES-SANS-FIN (25/12/2026) : les memes lectures, vingt a la fois. Qui peut appeler : la direction, ou un controleur dont la
    -- capacite court, connectes en deux etapes (private.b12_exiger_lecture). Ce qu'elles ecrivent : une ligne du journal d'acces
    -- (log_sensitive_access), comme les deux d'avant. Relues par l'agent.
    'controleur_fils_page(text,integer)',
    'controleur_rapports_page(timestamp with time zone,text,text,uuid,text,integer)',
    'creer_classe_depuis_regroupement(uuid,uuid,text)',
    'creer_code_appairage(uuid)',
    'creer_groupe(uuid,text,text,smallint,smallint,smallint,text,smallint)',
    -- Classe a plusieurs creneaux et mixite (29/10), duree par creneau (30/10) :
    -- direction active seulement.
    'creer_classe_creneaux_admin(uuid,text,text,smallint,text,jsonb,text,smallint)',
    -- Cours individuel (22/12/2026) : direction active seulement (private.ind_direction).
    'choisir_format_cours(uuid,text)',
    'creer_cours_individuel(uuid,text,text,text,jsonb,text,bigint,smallint)',
    'creer_cours_individuel_depuis_demande(uuid,uuid,bigint,text,text,uuid)',
    'demander_cours_individuel(uuid,text,uuid,jsonb,jsonb)',
    'cours_individuel_fixer_prix(uuid,bigint)',
    'modifier_creneau_classe_admin(uuid,integer,integer,integer,integer,integer,text)',
    'ajouter_creneau_classe_admin(uuid,integer,integer,integer)',
    -- Surcharge a 3 arguments (20261025020000), toujours presente a cote de celle a 4 : direction active seulement (app_account_valid ET admin).
    'ajouter_creneau_classe_admin(uuid,integer,integer)',
    -- RESTES-CL R-08 (11/12/2026) : l'horaire d'une classe a la minute. Les quatre : direction active seulement (memes gardes que
    -- leurs aines : capacite classes.gerer pour ajouter, admin actif pour modifier ; les variantes avec fuseau : admin actif).
    'ajouter_creneau_classe_admin(uuid,integer,integer,integer,integer)',
    'modifier_creneau_classe_admin(uuid,integer,integer,integer,integer,integer,text,integer)',
    'ajouter_creneau_classe_fuseau(uuid,integer,integer,integer,text,integer)',
    'modifier_creneau_classe_fuseau(uuid,integer,integer,integer,integer,integer,text,text,integer)',
    -- CALENDRIER-ET-PAUSES (12/11) : le tuteur, l'adulte ou la direction annule une pause avant son debut ; garde private.pause_famille_peut ou admin, compte valide.
    'pause_annuler(uuid)',
    -- CALENDRIER-ET-PAUSES (12/11) : la direction accepte ou refuse une pause au-dela du plafond ; garde positive admin et app_account_valid().
    'pause_decider(uuid,boolean,text)',
    -- CALENDRIER-ET-PAUSES (12/11) : le tuteur (enfant) ou l'adulte autonome demande une pause d'un mois ; garde private.pause_famille_peut (foyer ou soi, jamais l'enfant), compte valide.
    'pause_demander(uuid,date)',
    -- CALENDRIER-ET-PAUSES (12/11) : la direction accorde une pause d'exception (motif, fin, nom) ; garde positive admin et app_account_valid().
    'pause_exception_accorder(uuid,date,date,text)',
    -- CALENDRIER-ET-PAUSES (13/11) : la direction termine une pause d'exception plus tot (geste trace) ; garde positive admin et app_account_valid().
    'pause_exception_terminer(uuid,date)',
    -- CALENDRIER-ET-PAUSES (13/11) : la direction retire une fermeture, en confirmant au besoin d'abandonner des seances qui ne se retablissent pas (geste trace) ; garde positive admin et app_account_valid().
    'calendrier_ecole_retirer(uuid,integer)',
    -- CALENDRIER-ET-PAUSES (13/11) : la liste des conflits d'un retrait simule le retablissement puis le defait (aucune ecriture ne subsiste) ; garde positive admin et app_account_valid().
    'calendrier_retrait_conflits(uuid)',
    'retirer_creneau_classe_admin(uuid,integer,integer,text)',
    -- HORLOGE-ET-LIEU (13/11/2026) : l'heure saisie avec son fuseau, direction active
    -- seulement (app_account_valid ET admin), le serveur convertit vers le fuseau de la classe.
    'ajouter_creneau_classe_fuseau(uuid,integer,integer,integer,text)',
    'modifier_creneau_classe_fuseau(uuid,integer,integer,integer,integer,integer,text,text)',
    'modifier_groupe_fuseau(uuid,text,smallint,smallint,smallint,text,smallint)',
    -- HORLOGE-ET-LIEU (13/11/2026) : la ville de la personne (tuteur ou enseignant, compte valide,
    -- identifiant lu dans le JWT), et la verification de la ville d'un enseignant (direction active).
    'enregistrer_ma_ville(bigint)',
    'reporter_ma_ville()',
    'verifier_lieu_enseignant(uuid)',
    'regler_genre_classe_admin(uuid,text,text)',
    'creer_jeton_agent(text,uuid,integer,boolean)',
    'creer_offre_horaire(text,text,text,smallint[],smallint,smallint)',
    -- HORAIRES-MINUTES (03/12/2026) : la meme, a la minute ; elle appelle la version a six arguments (garde direction et
    -- compte valide) avant de poser la minute.
    'creer_offre_horaire(text,text,text,smallint[],smallint,smallint,smallint)',
    'creer_profil_eleve_titulaire()',
    'creer_profil_enfant(uuid,uuid,text,text,integer,text)',
    'creer_profil_enfant(uuid,uuid,text,text,integer,text,text)',
    'creer_profil_inscription(text,text,text,gender,text,boolean)',
    'creer_version_programme(uuid)',
    'decider_demande(uuid,boolean,text)',
    'decider_dossier(uuid,boolean,text)',
    'decider_placement(uuid,uuid,text)',
    -- PLAN-DE-CLASSE A (migration 20261125700000) : gestes de la direction sur
    -- l'etape de la classe et le jour de debut. SECURITY DEFINER, garde
    -- positive app_account_valid() ET direction (capacite), 42501 sinon ; elles
    -- n'ecrivent que niveau et jour de debut de l'eleve, avec motif et ligne
    -- d'audit, jamais de suppression. Relues par l'agent du lot le 14/11/2026.
    'donner_niveau_classe(uuid,uuid,text)',
    'dater_entree_etape(uuid,date,text)',
    'decider_placement_depuis(uuid,uuid,text,date)',
    'apercu_date_limite(uuid,date,uuid)',
    'rattacher_eleves_et_classes()',
    'etat_publication_brouillon(uuid)',
    'repartir_des_bases_programme()',
    'decider_reprise_foyer(uuid,boolean,uuid)',
    'decider_tresorerie_duree(bigint,timestamp with time zone,timestamp with time zone)',
    'decider_tresorerie_montant(bigint,bigint,text)',
    'declarer_absence_seance(uuid,uuid)',
    'declarer_conflit_mission(uuid,uuid)',
    -- PED-APRES-BACK (18/10) : la direction regle le partage pedagogique d'une classe et d'un eleve.
    'definir_partage_classe(uuid,boolean,text,text)',
    -- CAND-L2A2 (22/10) : confirmation et retrait consignes par la direction (transitions 24 et 17), direction active de son cote (moteur).
    'confirmer_moyen_paiement_candidat(uuid,text,text,integer,text)',
    -- CAND-L3 (23/10) : personne prevenue par le lien d'inscription (transition 26), direction active de son cote (moteur).
    'consigner_prevenu_candidat(uuid,text,text,date,integer,text)',
    'consigner_retrait_candidat(uuid,text,date,text,integer,text)',
    'definir_politique_observation_groupe(uuid,text,smallint,integer,integer)',
    -- CAND-L2A2 (22/10) : responsable d'une candidature (transition 28), direction active de son cote (moteur).
    'definir_responsable_candidat(uuid,uuid,integer,text)',
    'definir_regle_partage_eleve(uuid,uuid,text,text,text)',
    -- CAND-L2A2 (22/10) : complement demande (transitions 7 et 23), direction active de son cote (moteur, liste fermee).
    'demander_complement_candidat(uuid,text[],text,integer,text)',
    'demander_creneau_personnalise(uuid,text,smallint[],smallint)',
    'demander_presentation_standard()',
    'demander(text,uuid,text,text,integer)',
    -- CPT-SUPPR-EXPORT (18/10) : la personne demande la suppression de son compte (compte valide).
    'demander_suppression_compte(text)',
    'demander_upload_bibliotheque(uuid,text,text,text,bigint,text)',
    'demandes_en_attente()',
    'demarrer_mission_controle(uuid)',
    -- N3 (03/11) : le controleur de la mission joint son compte rendu (aal2, capacite active, visite commencee).
    'controleur_envoyer_compte_rendu(uuid,text,jsonb,uuid)',
    'deposer_reprise_foyer(uuid)',
    'deposer_student_concern(text,uuid,uuid,text,text,text)',
    -- PHOTOS-1 (03/11) : chaque adulte au compte valide pose sa photo ; le tuteur actif celle de son enfant mineur (garde role ET app_account_valid).
    'poser_ma_photo(text)',
    -- CAND-PHOTO (06/11) : la photo du candidat (titulaire d'une candidature en cours) et son accord de
    -- publication (enseignant ou candidat, garde positive, nom signe relu au serveur).
    'poser_photo_candidat(text)',
    'accepter_accord_publication(text)',
    'retirer_accord_publication()',
    'poser_photo_eleve(uuid,text)',
    -- V1-a (03/11) : la direction active, de son cote, planifie et consigne un entretien (moteur des candidatures : version attendue, cle, journal ; garde role ET app_account_valid), choisit et retire ses participants (cote impose, fondateurs comptes), tient la coche fondateur ; un participant ecrit son compte rendu.
    'planifier_entretien(uuid,timestamp with time zone,integer,uuid[],integer,text)',
    'consigner_entretien(uuid,text,text,integer,text)',
    'ajouter_participant_entretien(uuid,uuid)',
    'retirer_participant_entretien(uuid,uuid)',
    'poser_fondateur(uuid,boolean)',
    'ecrire_compte_rendu_entretien(uuid,text,text,text,text,text[],text)',
    -- V1-b (03/11) : la direction ouvre et annule un creneau d'entretien de son cote (super-admin des deux cotes) ; le candidat reserve (moteur des candidatures, auteur candidat : version, cle, journal).
    'ouvrir_creneau_entretien(gender,timestamp with time zone,integer,text[],uuid[])',
    'ouvrir_plage_entretien(gender,timestamp with time zone,timestamp with time zone,integer,text[],uuid[])',
    'annuler_creneau_entretien(uuid)',
    'reserver_creneau_entretien(uuid,integer,text)',
    -- D1-bis (03/11) : la direction active traite un signalement (examiner, rediger le message pour la famille, clore) ; garde role ET app_account_valid, journal a chaque geste.
    'examiner_student_concern(uuid)',
    'rediger_resume_student_concern(uuid,text)',
    'clore_student_concern(uuid,text)',
    'designer_remplacant_admin(uuid,uuid,uuid)',
    -- Remplacements direction (31/10) : R12, libre a l'heure exacte, genre souple sur choix explicite trace ; direction active.
    'designer_remplacant_admin(uuid,uuid,uuid,boolean)',
    'confier_cours(uuid,uuid,uuid,text,boolean,boolean,text)',
    'donner_ce_cours(uuid,uuid)',
    'reporter_cours_en_direct(uuid)',
    -- A3 (31/10) : un enseignant actif candidat se declare pret pendant la pre-alerte ; le premier gagne.
    'se_declarer_pret_remplacement(uuid)',
    -- FN-115c (02/11) : « Rembourser » confirme par la direction ; garde private.fn115c_direction() (admin, compte valide), plafond arrete par le serveur.
    'remboursement_confirmer(uuid,uuid,bigint,uuid)',
    -- PAIEMENT S2b (24/12) : la personne qui paie (titulaire, ou eleve adulte pour ce qu'il a paye) lit ce que le contrat prevoit et demande, garde private.remb_est_payeur ; la direction decide, garde private.fn115c_direction().
    'remboursement_prevoir(bigint)',
    'remboursement_demander(bigint,text,text,uuid)',
    'remboursement_demande_decider(uuid,text,bigint,boolean,text,text,uuid)',
    'remboursement_rendre(bigint,bigint,text,text,boolean,text,uuid)',
    -- Horloge de classe (25/10) : la seance a rejoindre d'une classe, lue par la direction, l'enseignant, l'eleve ou le tuteur de la classe ; compte valide exige (lecture non declaree STABLE).
    'seance_a_rejoindre(uuid)',
    'dossiers_en_attente()',
    'effacer_etat_partage(uuid)',
    'eleves_sans_enseignant()',
    -- FAC-B-01, FAC-C-01 (17/10) : direction ou comptabilite, compte valide.
    'emettre_factures_mois(date)',
    -- FINANCE-ENSEIGNANT (20261110700000, 06/11/2026) : garde positive (titulaire enseignant au compte valide, ou direction admin/accountant au compte valide par private.versement_direction) ; relue deux fois (garde-cap 06/11, ancien garde-cap 07/11).
    'enregistrer_mes_coordonnees_versement(text,text,text,text,text,text,text,text,text,text,boolean,text,boolean)',
    'enregistrer_paiement(uuid,bigint,text,text,uuid)',
    'enregistrer_parrainage(uuid,uuid)',
    -- CAHIER-C1 (20261110100000, 06/11/2026) : enseignant effectif de la séance, compte valide, fenêtre de la séance ; relue deux fois.
    'enregistrer_page_presentee(uuid,integer)',
    'enregistrer_profil_apprentissage(uuid,text,text,text,text,text)',
    'enregistrer_regles_tirage(jsonb,uuid)',
    'enregistrer_resultat_evaluation(uuid,text,text)',
    'enregistrer_resume_seance(uuid,uuid,text,uuid,boolean)',
    -- CAND-L6 (21/10) : referentiel de paiement, direction ou comptabilite, compte valide.
    -- REAFFECTER-CLASSE (31/10) : la direction retire une Classe a son enseignant (verifier_affectation_enseignant, verrou par enseignant) ; direction active.
    'enseignants_pour_reaffectation(uuid)',
    'enregistrer_ligne_referentiel_paiement(uuid,text,text,text,text,text,text,text,date,text,integer,text)',
    -- CAND-AUTRES (22/10) : les autres competences du candidat, titulaire d'une candidature enseignant au compte valide (apres l'envoi de la Salle d'examen, version attendue, cle d'idempotence ; aucune garde de role).
    'enregistrer_autres_competences(jsonb,text,text,boolean,integer,text)',
    -- I1 (02/11) : la direction active envoie l'invitation d'un foyer importe, ou de tous apres confirmation du nombre (garde role ET app_account_valid).
    'envoyer_invitation_famille_importee(uuid)',
    -- INVITATIONS-PERSONNELLES (20261120000000, 07/11) : invitation a code et son e-mail pour les candidats importes, super-admin en aal2, nombre attendu, 200 par geste, plafond propre de 300 par 24 h.
    'envoyer_invitations_candidats_importes(integer,integer)',
    'envoyer_invitations_familles_importees(integer)',
    -- CAND-AUTRES (22/10) : le catalogue des competences, ecriture reservee a la direction active (ajout ou modification par version attendue, cle d'idempotence, jamais de suppression ; journal en ajout seul).
    'enregistrer_competence_catalogue(text,text,integer,text,text,boolean,integer,text)',
    -- CAND-L2A1 (22/10) : brouillon de la Salle d'examen, titulaire de la candidature (moteur, version du brouillon, cle).
    'enregistrer_reponses_salle_examen(text,jsonb,integer,text)',
    -- CAND-L2A1 (22/10) : envoi du questionnaire (transition 6), titulaire de la candidature (moteur, version des conditions).
    'envoyer_reponses_salle_examen(text,jsonb,boolean,text,integer,text)',
    'enseignants_pour_classe(uuid)',
    'enseignants_pour(uuid)',
    'entrer_observation(uuid,text)',
    -- FAC-D-01 (18/10) : la direction decide les demandes de la comptabilite.
    -- FAC-F-01 (18/10) : la direction (AAL2) lance a la main les relances et la suspension pour paiement.
    -- CAND-L2A2 (22/10) : execution d'une action groupee, direction active de son cote (jeton, nombre, moteur ligne par ligne).
    'executer_lot_candidats(text,uuid[],text,integer,text,text,text,date)',
    'fac_traiter_relances_du_jour()',
    'finance_validation_decider(uuid,text,text,uuid)',
    'fusionner_classes(uuid,uuid,text)',
    -- CAND-L3 (23/10) : reponse importee gardee pour suivi (transition 2), direction active de son cote.
    'garder_formulaire_pour_suivi(uuid)',
    'geler_archive_seance(uuid,text,boolean)',
    'guard_app_config_history()',
    'guard_assignment_cap()',
    'guard_audit_logs_immutable()',
    'guard_contract_acceptances_immutable()',
    'guard_devices_max()',
    'guard_devices_max_reactivation()',
    'guard_jeton_agent_immuable()',
    'guard_prayer_adjustments()',
    'guard_profile_immutable_id()',
    'guard_profile_privileged_columns()',
    'guard_rule_override_coherente()',
    'guard_rule_override_immutable()',
    'guard_session_state_transition()',
    -- CAND-L1 (21/10) : candidatures, lectures journalisees par la direction.
    'historique_candidature(uuid,bigint,integer)',
    -- INVITATIONS-PERSONNELLES (20261120000000, 07/11) : « Copier le lien » d'une reponse importee, super-admin en aal2 ; reutilise ou emet une invitation, aucun e-mail, journal sans code ni adresse.
    'lien_invitation_candidat_importe(uuid,text)',
    'lire_candidature(uuid)',
    'lire_contact_candidature(uuid)',
    -- CAND-L6 (21/10) : referentiel de paiement, lecture qui journalise l'exception super-admin.
    'lire_referentiel_paiement(text)',
    -- CAND-L3 (23/10) : listes de la direction (personnes a prevenir, reponses importees), lecture bornee a son cote et journalisee.
    'lister_a_prevenir_candidats(boolean,integer)',
    'lister_formulaires_importes(jsonb,integer)',
    'lister_candidatures(jsonb,text,integer)',
    -- PE-LISTE-CANDIDATURES (20/11) : « Selectionner les N resultats », corps engendre depuis lister_candidatures
    -- (meme garde positive admin ou mission ET app_account_valid, meme audit).
    'selection_resultats_file(jsonb,text)',
    -- LP-1 (16/11) : la liste des enseignants, meme garde et meme audit que lister_candidatures.
    'lister_enseignants(jsonb,text,integer)',
    -- BE-1g (16/11) : la direction dispense une candidature de l'entretien (garde positive direction active, moteur des gestes : motif ecrit, categorie, version, cle ; ecrit la dispense, annule un entretien planifie).
    'dispenser_entretien(uuid,text,text,integer,text)',
    -- BE-1j (17/11) : la direction deplace le creneau d'un entretien planifie (transition 47).
    'deplacer_entretien(uuid,timestamp with time zone,integer,text,integer,text)',
    -- COMPLEMENT-SALLE-EXAMEN (17/11) : la direction annule le complement demande en Salle d'examen (garde positive direction active, moteur des gestes : motif ecrit, version, cle ; le dossier revient a en_examen).
    'annuler_complement_candidat(uuid,text,integer,text)',
    -- APRES-CONFIRMEE (17/11) : la direction restreint une candidature confirmee (ou demande une verification de la piece ou du versement) et leve la restriction (garde positive direction active, moteur des gestes : motif ecrit, version, cle ; levee sous controles revérifiés).
    'restreindre_candidat(uuid,text,text,integer,text)',
    'lever_restriction_candidat(uuid,text,integer,text)',
    -- BE-1h (16/11) : la direction ramene une candidature de la decision a l'entretien (transition 46).
    'refaire_entretien(uuid,text,integer,text)',
    -- BE-S1 (16/11) : les voisins d'un dossier dans la file ; lecture de references seulement, bornee a son cote, volatile parce qu'une reference de l'autre cote est tracee (cand_hors_portee) ; garde positive direction active.
    'voisins_candidature(text,jsonb,text)',
    -- MAJEUR (16/11) : le candidat atteste avoir 18 ans ou plus ; il n'ecrit que sa propre candidature (une declaration, une pause si moins de 18 ans) ; garde positive : titulaire d'une candidature d'enseignant en cours, compte valide.
    'attester_majorite(boolean)',
    -- MAJEUR (16/11) : la direction remet a zero la declaration « 18 ans ou plus » d'une candidature (motif obligatoire, version attendue, pause de l'age levee) ; garde positive : direction active seule ; tracee (engagement, reprise, journal).
    'rouvrir_declaration_majorite_candidat(uuid,integer,text)',
    'lister_rapprochements_candidats(integer)',
    'indicateurs_admin()',
    -- CAND-L3 (23/10) : inscription publique ou sur invitation (compte, accord, plafond horaire ; la candidature suit la confirmation du courriel).
    'inscrire_candidat(text,text,text,gender,text,text,text)',
    'inscrire_comptable_invite(text,text,text,gender)',
    -- ONBOARDING-PRAXIS (22/11) : p_source s'ajoute, l'ancienne forme part dans private.
    -- AUDIT-FAMILLE-2 (22/11) : p_langue s'ajoute, l'ancienne forme part dans private.
    -- WHATSAPP-FAMILLE (23/11) : p_whatsapp s'ajoute, l'ancienne forme part dans private ; la famille corrige son numero, la direction le lit (journalise).
    'inscrire_titulaire(text,text,text,gender,text,boolean,jsonb,text,text,text)',
    'definir_mon_whatsapp(text)',
    'whatsapp_famille_direction(uuid,uuid)',
    -- ADMISSION lot C (30/10) : gestes de la direction sur les familles et
    -- les eleves adultes (direction active seulement), et le lien d'un enfant
    -- de la demande a son profil (le titulaire, sur sa demande confirmee).
    'accepter_admission(uuid,integer,text)',
    'refuser_admission(uuid,text,text,integer,text)',
    'annuler_refus_admission(uuid,text,integer,text)',
    'annuler_admission(uuid,text,integer,text)',
    'demander_precisions_admission(uuid,text,integer,text)',
    'contacter_admission(uuid,text,text,text)',
    -- GE CONTACT-FAMILLE (29/11) : la direction ecrit un e-mail au titulaire d'un foyer ; capacite messages.ecrire_familles (private.ge_ouvrir), cle d'idempotence, journal.
    'contacter_famille(uuid,text,text,text)',
    'lier_apprenant_profil(uuid,uuid)',
    'inscrire_enseignant_invite(text,text,text,gender)',
    -- CAND-L2A2 (22/10) : infirmation d'un moyen de paiement declare (transition 25), direction active de son cote (moteur, motif).
    'infirmer_moyen_paiement_candidat(uuid,text,text,text,integer,text)',
    'inviter_conjoint(text,uuid)',
    'inviter_comptable(text)',
    -- BE-2a-2 (17/11) : l'invitation d'un associe (direction active en aal2, cle d'idempotence) et sa revocation
    -- (direction active, motif ecrit) ; l'inscription est une session sans profil, code lie a l'adresse, usage unique.
    'inviter_associe(text,text,uuid)',
    'revoquer_invitation_associe(uuid,text,uuid)',
    'inscrire_associe_invite(text,text,text,gender)',
    'inviter_enseignant(text)',
    -- CAND-L2A1 (22/10) : journal borne par genre (C15) ; ecrit la trace de l'exception super-admin.
    'journal_audit_filtres()',
    'journal_audit(uuid,text,timestamp with time zone,integer,timestamp with time zone,bigint)',
    -- CAND-L2A2 (22/10) : levee de la pause (transition 18), direction active de son cote (moteur).
    'lever_pause_candidat(uuid,integer,text,text)',
    'library_attribuer(uuid,uuid[],boolean,integer)',
    'library_creer_brouillon(jsonb)',
    'library_get_detail(uuid)',
    'library_mettre_a_jour(uuid,jsonb,integer)',
    'library_nouvelle_version(uuid)',
    'library_publier_version(uuid,uuid,integer,text)',
    'library_retirer(uuid,text,integer)',
    'lire_cahier_admin(uuid,uuid)',
    'lire_upload_bibliotheque(uuid)',
    'ma_capacite_controle_active()',
    'maj_eleve_pedagogie(uuid,text,text)',
    'maj_profil_enseignant(text,text[],text)',
    -- CPT-SUPPR-EXPORT (18/10) : la copie des donnees de la personne (journalisee).
    'mes_donnees_export()',
    -- CAND-L2A2 (22/10) : pose de la pause (transition 18), direction active de son cote (moteur, motif et modele).
    'mettre_en_pause_candidat(uuid,text,text,date,integer,text)',
    'modifier_groupe(uuid,text,smallint,smallint,smallint,text,smallint)',
    -- CAHIER-C2 (06/11) : direction seulement, compte valide, brouillon seulement.
    'modifier_contenu_niveau(uuid,text[],jsonb,jsonb)',
    'modifier_niveau_programme(uuid,text,text,integer,text)',
    'mon_invitation_en_cours()',
    'pause_reglage_ecrire(uuid,boolean,integer,integer,text,text)',
    'pause_seance_demarrer(uuid,text)',
    -- PAUSE-SERVEUR (12/11/2026) : le Non a la pause proposee ; memes gardes que pause_seance_demarrer (enseignant titulaire, compte valide, seance en cours).
    'pause_seance_refuser(uuid,text)',
    'pause_seance_terminer(uuid,text)',
    'planifier_evaluation(uuid,uuid,text,date)',
    'poser_exception_progression(uuid,text,text)',
    -- FINANCE-ENSEIGNANT (20261110700000, 06/11/2026) : garde positive (titulaire enseignant au compte valide, ou direction admin/accountant au compte valide par private.versement_direction) ; relue deux fois (garde-cap 06/11, ancien garde-cap 07/11).
    'poser_modele_wise(jsonb)',
    'poser_regle(uuid,text,integer,text)',
    'prendre_remplacement(uuid,uuid)',
    -- PRIERE-1 (12/11/2026) : l'enseignant ajuste ses heures (role teacher et app_account_valid(), pour lui seul) ;
    -- la direction pose ou retire un lieu, ou relance le recalcul (admin et app_account_valid(), aal2 pour le recalcul).
    'priere_ajuster(text,integer)',
    'priere_lieu_definir(uuid,text,numeric,numeric,text,text,text,boolean,time without time zone,time without time zone)',
    'priere_lieu_retirer(uuid)',
    'priere_ma_position(numeric,numeric,text)',
    'priere_corriger(uuid,text,text,boolean,time without time zone,time without time zone)',
    'priere_recalculer_maintenant()',
    'preparer_depot_piece_identite(uuid,text)',
    -- CAHIER-C2 (06/11) : direction seulement, compte valide, brouillon vide.
    'preremplir_bases_programme(uuid)',
    -- CAND-PREVENIR (24/10, porte par CANDIDATS-FLUX 06/11) : met en file l'invitation, une par adresse (direction active de son cote).
    'prevenir_par_courriel(integer)',
    'previsualiser_import_inscriptions(text,text)',
    'progression_promouvoir(uuid,uuid,text)',
    'publier_etat_partage(uuid,uuid,uuid,jsonb,jsonb,text,jsonb,jsonb,jsonb,integer)',
    'publier_evaluation(uuid,text,text)',
    'publier_offre_horaire(uuid)',
    -- FAC-A-01 (17/10) : direction, compte valide, double verification.
    'publier_politique_commerciale(jsonb)',
    'publier_resume_seance(uuid,uuid,text,text)',
    'publier_version_programme(uuid,text)',
    'quitter_salle(uuid)',
    -- 26/12 : le tuteur qui a ouvert la salle pour son enfant ; garde positive, foyer lu en base.
    'quitter_salle_enfant(uuid,uuid)',
    'read_kyc_documents()',
    -- Salle en groupe (30/10) : l'enseignant effectif readmet un eleve sorti (garde positive, compte valide).
    -- REAFFECTER-CLASSE (31/10) : direction active, seances futures, journal enseignant_reaffecte_classe.
    'reaffecter_enseignant_classe(uuid,uuid,text)',
    'readmettre_eleve_salle(uuid,uuid)',
    'rech_d1_curseur_creer(text,text,text,uuid,bigint)',
    'rech_d1_curseur_lire(uuid,text,text,bigint)',
    'rech_d1_rechercher_classes(text,uuid,integer)',
    'rech_d1_rechercher_supports(text,uuid,integer)',
    -- FI-BR-06 (18/10) : titulaire du foyer, compte valide (bf1_est_titulaire).
    'recharge_payer(uuid,uuid)',
    'recharge_verifier_montants(jsonb)',
    -- CAND-L3 (23/10) : reponse importee rattachee a une candidature par la direction (transition 27), direction active de son cote (moteur).
    'rattacher_formulaire_candidat(uuid,uuid,integer,text)',
    'rechercher_personne_par_matricule(text)',
    'reclamer_preinscription_apres_preuve()',
    -- CAND-L2A2 (22/10) : refus d'une candidature (transition 16), direction active de son cote (moteur, motif et modele).
    'refuser_candidat(uuid,text,text,integer,text)',
    'refuser_demande_horaire(uuid,text)',
    'refuser_demande_presentation(uuid)',
    'refuser_reprise_foyer(uuid)',
    -- MA-PROGRESSION (08/11) : la direction regle les sourates, les heures de revision et les
    -- repetitions d'une etape (garde positive app_role() = 'admin' et app_account_valid()).
    'regler_etape_progression(text,numeric,integer)',
    'rejoindre_observation(uuid)',
    'renoncer_intention_horaire(uuid,text)',
    'repondre_invitation_conjoint(text,uuid)',
    'reprendre_alimentation_tresorerie()',
    -- PE-A6 REPRISE-CANDIDATURE (20/11) : le candidat enseignant reprend lui-meme sa candidature retiree, pendant 7 jours.
    -- Garde positive : session et titulaire d'une candidature (private.candidature_du_titulaire, compte valide), sinon 42501 ;
    -- par le moteur (version attendue, cle d'idempotence) ; n'ecrit que SA candidature (issue, version, evenement, audit).
    'reprise_candidat(integer,text)',
    -- CAND-L2A1 (22/10) : retrait par le candidat (transition 17), titulaire de la candidature (moteur).
    'retrait_candidat(integer,text)',
    -- PAYS-VERSEMENT (20261127000300, 15/11/2026) : le candidat change le pays de son compte de versement apres l'envoi. Garde positive : titulaire d'une candidature en cours (private.candidature_du_titulaire, compte non supprime, statut pending_kyc, provisional_active ou active, acces non expire), sinon 42501 ; etat de la candidature controle ; pays dans la liste ISO. Ecrit UN document de reponses du titulaire, remet ses coordonnees a valider, une ligne de journal ; jamais d'effacement ni de refus. Meme garde que retrait_candidat.
    'modifier_mon_pays_versement(text)',
    -- VERSEMENT-QUESTIONS (16/11) : le candidat modifie tout le bloc de versement (compte, pays, services) tant que le dossier n'est pas valide ; titulaire d'une candidature en cours seul.
    'modifier_mon_versement(boolean,text,text[])',
    -- VERSEMENT-QUESTIONS (16/11) : la direction debloque le versement (motif obligatoire, moteur des gestes) ; direction active et de genre connu.
    'debloquer_versement_candidat(uuid,integer,text,text)',
    -- CAND-L2A2 (22/10) : reouverture d'une candidature refusee ou retiree (transition 19), direction active de son cote (moteur, controles nommes).
    'rouvrir_candidat(uuid,text,integer,text)',
    -- CAND-AUTRES (22/10) : retrait des reponses et de l'accord, meme titulaire (a toute issue de la candidature ; version attendue, cle d'idempotence).
    'retirer_autres_competences(integer,text)',
    'retirer_bourse(uuid,text)',
    'retirer_capacite_controle(uuid,text,uuid)',
    'retirer_creneau_personnalise(uuid)',
    'retirer_demande_horaire(uuid,text)',
    'retirer_eleve_groupe(uuid,uuid,text)',
    -- FINANCE-ENSEIGNANT (20261110700000, 06/11/2026) : garde positive (titulaire enseignant au compte valide, ou direction admin/accountant au compte valide par private.versement_direction) ; relue deux fois (garde-cap 06/11, ancien garde-cap 07/11).
    'retirer_mes_coordonnees_versement()',
    'retirer_offre_horaire(uuid,text)',
    'revoquer_appareil(uuid)',
    'revoquer_invitation_comptable(text)',
    'revoquer_invitation_enseignant(text)',
    'revoquer_jeton_agent(uuid)',
    'revoquer_resume_seance(uuid,uuid,text,text)',
    -- SES-CLOTURE-AUTO (18/10) : la direction (aal2) declenche la cloture des seances echues.
    'ses_cloturer_seances_echues_maintenant()',
    'signaler_horaire_insatisfait(uuid,jsonb)',
    'signer_contrat(text,text)',
    'sortir_observation(uuid)',
    'soumettre_feedback(uuid,text,text)',
    'supprimer_niveau_programme(uuid,text)',
    'tc_annuler_derniere_annotation(uuid)',
    'tc_groupes_observation_bump_revision()',
    'tc_poser_annotation_marqueur(uuid,uuid,jsonb,text,text)',
    'traiter_anomalie_qualite(text,uuid,text)',
    -- CPT-SUPPR-EXPORT (18/10) : la direction anonymise un compte (double verification).
    'traiter_demande_suppression(uuid)',
    'transferer_eleve(uuid,uuid,uuid,text)',
    'transmettre_student_concern(uuid,text)',
    -- FINANCE-ENSEIGNANT (20261110700000, 06/11/2026) : garde positive (titulaire enseignant au compte valide, ou direction admin/accountant au compte valide par private.versement_direction) ; relue deux fois (garde-cap 06/11, ancien garde-cap 07/11).
    'valider_coordonnees_versement(uuid,uuid)',
    -- Salle 3 (03/11) : valider la piece d'une candidate (transition 14), direction active de son cote (moteur, controles nommes, tout ou rien).
    'valider_piece_candidat(uuid,integer,text)',
    -- FINANCE-ENSEIGNANT (20261110700000, 06/11/2026) : garde positive (titulaire enseignant au compte valide, ou direction admin/accountant au compte valide par private.versement_direction) ; relue deux fois (garde-cap 06/11, ancien garde-cap 07/11).
    'versement_export_wise(date)',
    -- FINANCE-ENSEIGNANT (20261110710000, 06/11/2026) : la direction ou la comptabilite annule un versement note (annule_le, motif exige, jamais d'effacement) ; garde positive admin ou comptable et compte valide ; CONFORME du garde-cap 01:41, ajout par l'integration selon la regle du 07/11.
    'versement_paie_annuler(uuid,text)',
    -- FINANCE-ENSEIGNANT (20261110710000, 06/11/2026) : la direction ou la comptabilite note un versement a un enseignant ; garde positive admin ou comptable et compte valide ; idempotence par cle ; CONFORME du garde-cap 01:41, ajout par l'integration selon la regle du 07/11.
    'versement_paie_noter(uuid,bigint,text,date,text,text,date,text,uuid)',
    'verifier_chaine_audit(integer)',
    -- COURRIELS-1 et 2 (23/10) : la direction ecrit, relance et regle les
    -- adresses d'envoi (garde is_admin_user en tete) ; chacun regle la langue
    -- de ses propres e-mails (auth.uid()).
    'admin_courriel_categorie_regler(text,text,text,text,boolean)',
    'admin_courriel_envoyer(uuid,text,text,text,text,uuid)',
    'admin_courriel_reessayer(uuid)',
    'ma_langue_communication_regler(text)',
    'ma_preference_theme_regler(text)',
    -- NOM-PROPRE (INCIDENT-CANDIDATS, 14/11/2026) : chacun corrige son propre nom
    -- (auth.uid(), profil existant), regle du nom propre verifiee, ligne d'audit.
    'corriger_mon_nom(text,text)',
    -- COURRIELS-1 : la desinscription par le lien d'un e-mail, sans compte
    -- (jeton a usage unique, seule son empreinte sha256 est gardee).
    'courriel_desinscrire(text)',
    -- AVIS-PUBLICS (19/10) : liens de collecte et moderation par la direction
    -- (garde positive app_role() = 'admin' et compte valide) ; depot par le
    -- formulaire, avec ou sans compte (jeton de lien verifie dans la fonction).
    'avis_lien_creer(text,integer,integer)',
    'avis_lien_fermer(uuid)',
    'avis_moderer(uuid,text,text)',
    'avis_deposer(text,text,text,text,date,integer,text,text,boolean)',
    -- SNT (03/11) : la direction fixe la nouvelle date d'une seance reportee
    -- (garde positive app_account_valid() et app_role() = 'admin', celle de C1).
    'fixer_nouvelle_date_seance(uuid,timestamp with time zone)',
    -- SUPPRIMER (03/11) : la direction retire une selection de comptes (garde
    -- positive app_role() = 'admin', app_account_valid() et app_aal() = 'aal2').
    'direction_supprimer_comptes(uuid[],text,boolean)',
    -- SUPPRIMER (03/11) : un tuteur retire le profil d'un mineur de son foyer
    -- (garde positive app_role() = 'guardian' et app_account_valid()).
    'tuteur_supprimer_profil_enfant(uuid)',
    -- SUPPRIMER-bis (03/11) : la direction restaure des retraits non encore
    -- anonymises (garde positive app_role() = 'admin', app_account_valid() et
    -- app_aal() = 'aal2').
    'direction_restaurer_comptes(uuid[])',
    -- PUSH-1 (07/11) : chacun inscrit, retire et regle les notifications de
    -- SON appareil (auth.uid() ; garde positive private.push_compte_autorise :
    -- compte valide, role adulte, jamais un enfant ; la desinscription ne
    -- touche que les abonnements de l'appelant).
    'push_inscrire(text,text,text,text)',
    'push_desinscrire(text)',
    'push_regler_categorie(text,boolean)',
    -- H14-A (18/12/2026) : la notification d'essai. Qui peut appeler : un compte que le push accepte (garde positive
    -- private.push_compte_autorise(auth.uid())). Ce qu'elle ecrit : une notification « push_essai » a l'appelant
    -- seul et sa ligne de public.push_sortants, une par minute au plus, rien s'il n'a aucun appareil abonne. Relue
    -- par l'agent.
    'push_essai()',
    -- INVITATION-SECOND-ADULTE (07/11) : le titulaire renvoie l'invitation en
    -- attente de son foyer (garde positive app_role() = 'guardian' et
    -- app_account_valid(), titulaire du foyer actif ; trois renvois au plus).
    'renvoyer_invitation_conjoint(uuid)',
    -- INVITATION-ACCUEIL (09/11) : la personne invitee dans un foyer, sans
    -- profil, accepte en creant son compte dans le foyer qui invite, ou refuse
    -- sans rien creer (garde positive : session, adresse confirmee, AUCUN
    -- profil, invitation de foyer en attente pour cette adresse ; pas de
    -- app_role(), puisqu'elle n'a pas encore de role).
    'accepter_invitation_nouveau_compte(text,text,gender,uuid)',
    'refuser_invitation_sans_compte(uuid)',
    -- NOUVEAUTES (07/11) : la personne a ouvert une fonctionnalite signalee
    -- (garde positive app_account_valid() et role de la ligne ; idempotent).
    -- C4 CANDIDATS (03/12/2026) : compte une ouverture du guide de l'enseignant (garde : le serveur rend le
    -- guide a ce compte, lire_lettre_candidats ; upsert sur la ligne du compte, d'ou VOLATILE).
    'marquer_guide_lu()',
    'marquer_nouveaute_vue(text)',
    -- VU-UNE-FOIS (16/11) : la personne a vu une aide ou une explication, une fois pour toute la vie
    -- du compte (garde positive app_account_valid(), cle au format borne, 200 cles au plus ; idempotent).
    'marquer_vu(text)',
    -- PHOTO-FIGEE (07/11) : la direction lit la photo figee d'un dossier de
    -- candidature (garde positive app_role() = 'admin' et app_account_valid(),
    -- genre du lecteur ; journalise l'exception super admin, d'ou VOLATILE).
    'photo_dossier_candidat(uuid)',
    -- PARTAGE-GENERIQUE (20261123700000, 11/11/2026) : l'enseignant effectif
    -- de la seance retient la page presentee d'un support autre que le Coran
    -- (garde positive app_account_valid() ET app_role() = 'teacher' ET
    -- private.c29_enseignant_effectif_session(seance) = auth.uid() ; fenetre
    -- de la seance a 60 minutes pres ; support, version et page bornes ; une
    -- ligne par Classe et par support). Relue par le pilote de la salle le
    -- 11/11/2026 (la CI l'avait refusee hors liste, a raison).
    'enregistrer_position_support(uuid,text,text,integer,integer)',
    -- RESEAU-PREUVE (20261123700100, 11/11/2026, BROUILLON non installe) :
    -- un participant ecrit SA ligne du releve de qualite de connexion.
    -- Qui peut appeler : l'enseignant ou un eleve ADULTE de la seance, pour
    -- lui-meme ; un tuteur pour un eleve adulte de son foyer. Garde positive :
    -- app_account_valid() ET (p_profile_id = auth.uid() OU (app_role() =
    -- 'guardian' ET est_du_foyer(p_profile_id))) ET un jeton video
    -- d'enseignant ou d'eleve delivre pour cette seance (video_token_grants ;
    -- par le chemin du tuteur, un jeton d'eleve seulement) ET aucune
    -- opposition acceptee ET, pour un eleve, student_type = 'autonomous'
    -- (aucun eleve mineur) ET la fenetre de la seance a 60 minutes pres ;
    -- 42501 sinon. Ce qu'elle peut ecrire : UNE
    -- ligne dans releve_qualite_lien (etat parmi bon, faible, perdu ; micro
    -- ouvert ou non ; heure du serveur), au plus toutes les 8 s, jamais deux
    -- fois le meme etat, 400 au plus par personne et par seance ; aucune
    -- modification, aucun effacement. Relue par l'agent du lot le 11/11/2026.
    'noter_qualite_lien(uuid,uuid,text,boolean)',
    -- RESEAU-PREUVE (meme migration) : la direction lit le releve de qualite
    -- d'une seance. Garde positive app_account_valid() ET app_role() =
    -- 'admin' ; 42501 sinon. VOLATILE parce qu'elle ecrit chaque lecture au
    -- journal d'audit (log_sensitive_access, action lecture_releve_qualite) :
    -- c'est sa seule ecriture. Relue par l'agent du lot le 11/11/2026.
    'releve_qualite_seance(uuid)',
    -- SUIVI-ATTENTE (12/11/2026, migration 20261123960000) : l'enseignant
    -- regle ce que les familles de ses classes voient de lui (visibilite, deux
    -- pays, mot de presentation). Garde positive app_account_valid() ET
    -- app_role() = 'teacher' ; 42501 sinon ; une seule ligne ecrite, la
    -- sienne (profile_id = auth.uid()). VOLATILE : elle ecrit. Relue par
    -- l'agent du lot le 12/11/2026.
    'regler_presentation_aux_familles(boolean,text,text,text)',
    -- CORRIGER-SOURATE (migration 20261123820000) : retirer une sourate
    -- validee par erreur. Garde positive app_account_valid() ET (app_role() =
    -- 'admin', ou app_role() = 'teacher' ET auteur de la validation dans les
    -- 24 h) ; 42501 sinon, la meme reponse que la sourate existe ou non. Ce
    -- qu'elle peut ecrire : le marquage retiree_le, retiree_par, motif (500
    -- signes au plus) d'UNE ligne de sourates_validees, jamais d'effacement ;
    -- et une ligne d'audit (log_sensitive_access, action sourate_retiree).
    -- Relue par l'agent du lot le 12/11/2026.
    'retirer_sourate_validee(uuid,integer,text)',
    -- DEPOT-SIMPLE (migration 20261124700000) : le depot direct de la
    -- direction. Garde positive app_account_valid() ET app_role() = 'admin' ;
    -- 42501 sinon. Ce qu'elle peut ecrire : les droits de la version brouillon
    -- du document (valeurs par defaut la ou rien n'est saisi, approbation
    -- tracee : acteur, date), la visibilite 'admin' -> 'inscrits', une ligne
    -- d'audit (library_direct_deposit), les tranches d'age du public choisi,
    -- puis la publication par library_publier_version (meme controle, meme
    -- idempotence). Tout ou rien : une publication bloquee leve et n'ecrit
    -- rien. Hors du rayon des cours, refuse sans la declaration du droit de
    -- diffuser. Relue par l'agent du lot le 13/11/2026.
    'library_depot_direct(uuid,integer,text,text,boolean,text)',
    -- DEPOT-SIMPLE (meme migration) : changer l'acces d'un document sans
    -- redeposer son fichier. Garde positive app_account_valid() ET app_role() =
    -- 'admin' ; 42501 sinon. Ce qu'elle peut ecrire : l'usage « telechargement »
    -- des droits de la version courante (ou du dernier brouillon), la revision
    -- du document, une ligne d'audit (library_access_changed). Jamais le
    -- fichier ni la version. Relue par l'agent du lot le 13/11/2026.
    'library_changer_acces(uuid,text,integer)',
    -- HORS-SALLE-2 (migration 20261124200000) : l'accord du journal des
    -- sorties de l'application, par eleve. Garde positive
    -- private.sorties_peut_decider (app_account_valid() ET eleve reconnu par
    -- sa fiche ET, soit lui-meme ET ma_capacite_eleve() (eleve autonome, quel
    -- que soit son role), soit app_role() = 'guardian' ET un autre eleve de
    -- son foyer non autonome) ; 42501 sinon. Ce qu'elles peuvent
    -- ecrire : le marquage retire_le, retire_par de l'accord en cours et UNE
    -- ligne d'accord (accepter, journal allume, version en cours seulement),
    -- jamais d'effacement ; une ligne d'audit (log_sensitive_access).
    -- Relues par l'agent du lot le 13/11/2026.
    'accepter_accord_sorties(uuid,text)',
    'retirer_accord_sorties(uuid)',
    -- HORS-SALLE-2 (meme migration) : noter une sortie de l'application.
    -- Garde positive app_account_valid() ET (eleve reconnu par sa fiche pour
    -- lui-meme, ou 'guardian' ET est_du_foyer(eleve) non autonome, D6) ET
    -- eleve participant
    -- de la seance en cours ET journal allume ET accord valide ; sinon rend
    -- {"note": false} sans rien ecrire. Ce qu'elle peut ecrire : UNE ligne de
    -- journal_sorties_app, heures du serveur, 200 au plus par seance et par
    -- eleve, une par seconde au plus. Relue par l'agent du lot le 13/11/2026.
    'noter_sortie_app(uuid,integer,boolean,uuid)',
    -- PERSONNES-LECTURES (20261130969000, 21/11/2026) : les lignes de
    -- dossiers_en_attente() (deja listee : sa garde admin + compte valide, sa
    -- portee, sa ligne de journal d'acces log_sensitive_access, la seule
    -- ecriture), plus la reference de la candidature enseignante du compte.
    -- Volatile parce qu'elle appelle dossiers_en_attente, qui ecrit ce journal ;
    -- n'ecrit rien d'autre. Relue par l'agent du lot le 21/11/2026.
    'dossiers_en_attente_references()',
    -- REF-SUIVI (22/11/2026) : note une seule fois, pour auth.uid() seulement,
    -- l'organisation qui a envoye la famille (private.sources_inscription) ;
    -- premiere pose gagnante, n'ecrit rien d'autre.
    'noter_source_inscription(text)',
    -- LIENS-PROMOTION (20261222600000, 22/12) : ajoute un au compteur d'un lien et d'un jour (deux gestes connus, fin
    -- d'adresse de 48 signes au plus), sans donnee de personne ; 20 000 par heure au total, 300 fins inconnues au plus.
    -- Ouverte aussi a anon (voir v_anon_ok).
    'lien_promotion_passage(text,text)',
    -- LIENS-PROMOTION : la direction seule (42501 sinon) cree des liens (100 au plus), en range un ou le remet ; journal
    -- d'acces.
    'liens_promotion_creer(jsonb,text,text,text,text)',
    -- CANAL-SUPPORTS (23/12/2026) : achat réservé au titulaire du foyer ; gestion réservée à la direction.
    'support_commander(uuid,uuid,boolean)',
    'support_partenaire_enregistrer(uuid,text,numeric)',
    'support_offre_enregistrer(uuid,jsonb)',
    'support_offre_etat(uuid,boolean)',
    'lien_promotion_ranger(text,boolean)',
    -- LISTES-IMPRIMEES (20261222700000, 22/12) : la direction selon ses capacites (42501 sinon) ; ecrit une trace au
    -- journal, rend les moyens de joindre de 500 personnes au plus.
    'preparer_liste(text,uuid[],text[],text)',
    -- GE V1-S-ANTIFUITE (29/11/2026) : lecture tracee du message d'origine d'un
    -- signalement de contact. Garde : private.exiger_capacite
    -- ('messages.signalements_contact') puis motif de 3 a 500 signes. Ecrit une
    -- ligne de journal (private.ge_journal) et une ligne d'audit
    -- (log_sensitive_access), rien d'autre. Relue par l'agent du lot le 29/11/2026.
    'lire_signalement_contact(uuid,text)',
    -- GE V1-S-ANTIFUITE : traite un signalement de contact. Garde :
    -- private.exiger_capacite('messages.signalements_contact') via ge_ouvrir ;
    -- cle d'idempotence. Ecrit la decision sur private.af_signalements (verrou de
    -- ligne), le journal et l'audit, rien d'autre. Relue par l'agent du lot le 29/11/2026.
    'traiter_signalement_contact(uuid,text,text,uuid)',
    -- GE V1-S-ANTIFUITE : lecture tracee d'un fil enseignant-famille sur litige.
    -- Garde : private.exiger_capacite('messages.lire_litige') (non delegable), puis
    -- motif de 3 a 500 signes. Ecrit une ligne de journal et une ligne d'audit a
    -- chaque appel, rien d'autre. Relue par l'agent du lot le 29/11/2026.
    'lire_fil_litige(uuid,text,text,integer)',
    -- GE NOTES-INTERNES (29/11/2026) : notes de la direction sur un eleve. Garde private.exiger_capacite('eleves.noter') via
    -- private.ge_ouvrir (42501 sinon), cle d'idempotence, journal ; le retrait exige en plus l'auteur ou le super administrateur.
    -- Ecrivent une ligne de private.notes_eleve (le texte n'entre jamais dans le journal) ; jamais de suppression physique.
    'ajouter_note_eleve(uuid,text,text)',
    'retirer_note_eleve(uuid,text,text)',
    -- GE V1-S-EQUIPE (29/11/2026) : gestes d'equipe, tous DEFINER, search_path vide, garde de capacite
    -- (private.ge_ouvrir -> exiger_capacite : equipe.inviter, equipe.capacites, equipe.prendre_dossier /
    -- equipe.attribuer_dossiers, equipe.notifications), reponse uniforme, cle d'idempotence, motif.
    -- Ecrivent : private.capacites_accordees, private.invitations_capacites, private.foyer_responsables,
    -- private.notif_routage, le journal private.ge_idempotence / ge_journal, audit_logs, des notifications.
    -- inviter_collaborateur appelle inviter_associe (deja listee). Relue par l'agent du lot le 29/11/2026.
    'inviter_collaborateur(text,text,text[],text,uuid)',
    'donner_capacite(uuid,text,text,uuid)',
    'retirer_capacite(uuid,text,text,uuid)',
    'regler_capacites(uuid,text[],text[],text,uuid)',
    'attribuer_dossier(uuid,uuid,text,uuid)',
    'regler_routage_notification(text,text,boolean,text,uuid)',
    -- V1-EQUIPE-INVITER-EXISTANT (29/11/2026) : inviter dans l'equipe une personne deja inscrite (enseignant, comptable).
    -- inviter_collaborateur_inscrit et revoquer_invitation_equipe_compte : garde de capacite `equipe.inviter`
    -- (private.ge_ouvrir -> exiger_capacite), double verification, cle d'idempotence, motif de 3 a 500 signes ; ecrivent
    -- private.invitations_equipe_compte, private.ge_idempotence / ge_journal, audit_logs et une notification ; elles ne
    -- posent AUCUNE capacite. repondre_invitation_equipe : la personne invitee elle-meme (garde positive : role teacher ou
    -- accountant, app_account_valid(), invitation rattachee a auth.uid()) ; elle ne pose que les capacites prevues par
    -- l'invitation, jamais une non delegable, et ne touche ni le role ni le compte. Relues par l'agent du lot le 29/11/2026.
    'inviter_collaborateur_inscrit(uuid,text[],text,uuid)',
    'revoquer_invitation_equipe_compte(uuid,text,uuid)',
    'repondre_invitation_equipe(uuid,boolean,uuid)',
    -- EQUIPE-UNE-ENTREE (30/11/2026) : une seule porte pour donner des droits. Les deux nouvelles signatures
    -- d'invitation portent une mission facultative : meme garde que les anciennes (capacite `equipe.inviter` par
    -- private.ge_ouvrir, double verification, cle, motif), la mission reservee au super administrateur ; elles ecrivent
    -- l'invitation (capacites et mission), jamais une attribution (la mission est accordee a l'acceptation, par la
    -- personne elle-meme). changer_mission : direction active en aal2 (garde positive comme accorder_mission), retrait et
    -- accord d'une attribution dans la meme transaction. Relues par l'agent du lot le 30/11/2026.
    'inviter_collaborateur_inscrit(uuid,text[],jsonb,text,uuid)',
    'inviter_collaborateur(text,text,text[],jsonb,text,uuid)',
    'changer_mission(uuid,uuid,jsonb,text,uuid)',
    -- C3 PHOTOS DU CHAT (20261210212000, 03/12) : plafond d'images lues en secours ; garde auth.uid(), 1 a 12 par appel
    -- (ou une image complete), seau md5 de l'uid. Ecrit une ligne de public.rate_limits (seau a fuite, poids miniature 1,
    -- image complete 20, 6 000 points par heure), jamais effacee. Relue par l'agent du lot le 04/12/2026.
    'message_images_octets_debit(integer,integer)',
    -- R-03 INSCRIPTION-BROUILLON-SERVEUR (20261211170000, 11/12) : ecrit les reponses du parcours d'inscription de
    -- l'appelant (garde auth.uid(), 42501 sans session), sans effet si le profil existe, liste blanche de cles, valeurs
    -- de 120 caracteres au plus, une ligne par compte. Relue par le pilote le 11/12/2026.
    'inscription_brouillon_ecrire(jsonb)',
    -- INSCRIPTION-MESURE (20261211250000, 11/12) : note un passage d'etape du parcours d'inscription, sans donnee
    -- personnelle (etape de la liste blanche private.inscription_etapes, identifiant de visite au hasard, navigateur
    -- integre oui/non, langue fr/en/ar). Ouverte aussi a anon (voir v_anon_ok). Ecrit une ligne de
    -- public.inscription_evenements et debite le seau entonnoir:global de public.rate_limits ; 80 par visite et par
    -- heure, 6 000 par heure au total ; etape inconnue = 22023. Relue par l'agent du lot le 11/12/2026.
    'inscription_etape_noter(text,uuid,boolean,text)',
    -- LOT1-A MARQUE DE TEST (20261213300000, 13/12) : marque ou demarque une fois un compte ou une classe de test ;
    -- capacite reglages.generaux par private.ge_ouvrir (42501 sinon), motif, cle d'idempotence, journal ge ; ecrit
    -- private.marques_test (retrait = fermeture de la ligne, jamais d'effacement). Relue par l'agent du lot le 13/12/2026.
    'marquer_test(text,uuid,boolean,text,uuid)',
    -- LOT3B (20261213430000, 13/12) : relance groupee des eleves a placer ; garde positive private.exiger_capacite
    -- (classes.placer) via private.ge_ouvrir, 1 a 50 eleves, motif facultatif borne, cle d'idempotence, journal par eleve,
    -- une notification par famille et par jour au plus ; jamais d'effacement. Vues enregistrees de la liste des eleves :
    -- garde eleves.voir, chacun n'ecrit et ne retire que les siennes, 20 au plus, nom de 1 a 60 signes, jamais le texte
    -- cherche ; un retrait marque la ligne, jamais d'effacement. Relues par l'agent du lot le 13/12/2026.
    'relancer_eleves_a_placer(uuid[],text,uuid)',
    'enregistrer_vue_liste(text,text,jsonb)',
    'retirer_vue_liste(uuid)',
    -- LOT5A (20261214500000, 14/12) : WhatsApp, corrections, etape, contact note. Gestes par private.ge_ouvrir (garde
    -- positive private.exiger_capacite : messages.ecrire_familles, comptes.corriger, evaluation.evaluer, eleves.noter),
    -- motif borne quand le geste change une donnee, cle d'idempotence, journal ge (jamais le numero) ; jamais
    -- d'effacement. whatsapp_fiche_direction : lecture tracee (log_sensitive_access), garde eleves.voir_contact ou
    -- inscriptions.contacter. preparer_photo_eleve_direction : comptes.corriger, ouvre dix minutes le depot du seul
    -- dossier de l'eleve. Relues par l'agent du lot le 14/12/2026.
    'whatsapp_fiche_direction(uuid,uuid)',
    'demander_whatsapp_famille(uuid,uuid)',
    'ajouter_whatsapp_famille(uuid,text,text,uuid)',
    'preparer_photo_eleve_direction(uuid)',
    'poser_photo_eleve_direction(uuid,text,text,uuid)',
    'corriger_langue_cours(uuid,text,text,uuid)',
    'definir_etape_eleve(uuid,uuid,text,uuid)',
    'noter_contact_eleve(uuid,text,text,timestamp with time zone,text)',
    -- MANQUES-GESTES (20261214600000, 14/12) : « Relancer la famille ». Geste par private.ge_ouvrir (garde positive
    -- private.exiger_capacite : messages.ecrire_familles), cle d'idempotence, une par eleve et par jour, journal ge ;
    -- n'ecrit qu'une notification a la famille ; jamais d'effacement. Relue par l'agent du lot le 14/12/2026.
    'relancer_famille_manques(uuid,uuid)',
    -- WHATSAPP-MODELES (20261215100000, 15/12) : modifier_whatsapp_modele, geste par private.ge_ouvrir (garde positive
    -- private.exiger_capacite : reglages.generaux), cle d'idempotence, journal ge sans le texte ; noter_contact_whatsapp,
    -- garde positive private.exiger_capacite('eleves.noter') puis le geste existant noter_contact_eleve, et pose le code
    -- du modele sur la note qu'il vient d'ecrire. Aucun effacement. Relues par l'agent du lot le 15/12/2026.
    'modifier_whatsapp_modele(text,text,text,uuid)',
    'noter_contact_whatsapp(uuid,text,text,timestamp with time zone,text)',
    -- H1-SUITE (20261218100000, 18/12) : les gestes de la file de paie, par seance. Garde positive
    -- private.h1s_garde_decision (direction, app_account_valid(), aal2), puis les gestes existants
    -- decider_tresorerie_montant / decider_tresorerie_duree (meme garde) ; montant > 0 et motif borne (5 a 500) ;
    -- n'ecrivent que la ligne de la file, la paie de la seance (tresorerie_mouvements, paie_seances_motifs) et le
    -- journal ; aucun effacement. Relues par l'agent du lot le 18/12/2026.
    'paie_seance_fixer_montant(uuid,bigint,text)',
    'paie_seance_retenir_duree(uuid)',
    'paie_seance_reprendre(uuid)',
    -- H13 PR 2 (20261218600100, 18/12) : contester la paie d'un cours, retenir la paie d'un cours signale, decider.
    -- paie_contester : garde positive enseignant (app_role() = 'teacher', app_account_valid()), sur un de ses seuls
    -- cours termines (private.h13_enseignant_du_cours), phrase bornee (10 a 1000), une par enseignant et par cours,
    -- dans le delai paie.contestation_jours ; n'ecrit qu'une ligne de public.paie_examens et une notification a la
    -- direction (cloche et push). paie_retenir_cours et paie_examen_decider : garde positive
    -- private.h1s_garde_decision (direction, app_account_valid(), aal2), phrase bornee, montant de 0 au plafond
    -- (private.h1s_verifier_plafond). paie_retenir_cours n'ecrit qu'une ligne de public.paie_examens ;
    -- paie_examen_decider ecrit la decision sur cette ligne et, si le montant change, une paire de mouvements de
    -- correction (tresorerie_mouvements, regle remuneration_examen, jamais l'ecriture d'origine) ; chacune une
    -- notification a l'enseignant (cloche et push). Aucun effacement. Relues par l'agent du lot le 18/12/2026.
    'paie_contester(uuid,text)',
    'paie_retenir_cours(uuid,uuid,text,text)',
    'paie_examen_decider(uuid,bigint,text)',
    -- H16-TER (20261221200000, 19/12) : « J'ai remis la somme » sur une somme qui manquait a un remboursement.
    -- Garde positive private.h1s_garde_decision (direction, app_account_valid(), aal2) ; ligne et cle exigees ; ne vise
    -- qu'une ligne de raison remboursement_manque ; n'ecrit que cette ligne (qui, quand, la phrase, la cle) et une
    -- ligne de journal (log_sensitive_access), aucune si la ligne est deja fermee. Aucun mouvement d'argent, aucun
    -- effacement. Relue par l'agent du lot le 19/12/2026.
    'paie_remboursement_somme_remise(bigint,uuid)',
    -- H10-BIS (20261218300000, 18/12) : la file de « Dossiers a valider » (pieces en attente hors du parcours des
    -- candidats). Garde positive app_role() = 'admin' ET app_account_valid() ; volatile parce qu'elle lit les pieces par
    -- read_kyc_documents(), qui journalise la lecture (log_sensitive_access) ; n'ecrit que cette ligne de journal, et
    -- aucune quand rien n'attend. Aucun effacement. Relue par l'agent du lot le 18/12/2026.
    'dossiers_a_valider()',
    -- H20 (20261219700000, 18/12) : « Oui, c'est ma ville », quand la ville est hors du pays declare. Garde du compte
    -- recopiee de enregistrer_ma_ville (app_account_valid(), ou le candidat enseignant en pending_kyc non supprime),
    -- puis garde positive du role par private.proprietaire_lieu() = 'teacher' ; pays verifie dans
    -- private.pays_iso_3166, ville dans villes_ref. N'ecrit que le lieu de l'appelant (par enregistrer_ma_ville si la
    -- ville change, puis les trois colonnes pays_confirme_*) et une ligne de journal (log_sensitive_access). Aucun
    -- effacement. Relue par l'agent du lot le 18/12/2026.
    'confirmer_ma_ville(bigint,text)',
    -- DOCUMENTS-VERIFIABLES (20261222300000) : la carte de membre. Garde positive par private.documents_droit, qui
    -- exige app_account_valid() : soi-meme (jamais un mineur), le tuteur pour un enfant mineur de son foyer (foyer lu
    -- dans le jeton), ou la direction par private.a_capacite. emettre_carte_membre lit tous les faits au serveur ;
    -- n'ecrit que public.documents_emis (une ligne neuve, la precedente marquee remplacee), son compteur horaire et
    -- une ligne de journal. annuler_document : la meme garde ; un code inconnu et le document d'un autre repondent
    -- pareil. Aucun effacement.
    'emettre_carte_membre(uuid,text,text,boolean,boolean)',
    -- DOCUMENTS-ATTESTES (20261222800000, 22/12) : l'exemplaire d'un engagement signe (sa propre signature, ou la
    -- direction par private.a_capacite) et le certificat d'inscription (la direction seule) ; les faits sont lus au
    -- serveur, plafond par heure, journal.
    'emettre_engagement(uuid,text,text,text)',
    'emettre_certificat_inscription(uuid,text)',
    'emettre_recu(bigint,text)',
    'annuler_document(text,text)',
    -- Ouverte aussi a anon (voir v_anon_ok). Volatile parce qu'elle compte les essais (private.plafond_horaire) ;
    -- n'ecrit rien d'autre.
    'verifier_document(text)',
    -- STUDIO (20261224100000, 22/12) : la personne invitee ne laisse a la direction qu'un dossier de sa propre mission
    -- (private.mission_droit_dossier) ; confier, repondre et ranger les aides, la direction seule
    -- (private.studio_direction) ; cles de rejeu, journal.
    'studio_laisser(uuid,text,uuid)',
    'studio_confier(uuid,text,integer,integer,uuid)',
    'studio_retourner(bigint,text,text)',
    'studio_ressource_ajouter(text,text,text,text,text,integer,uuid)',
    'studio_ressource_retirer(uuid)',
    -- CONTRATS (20261225100000) : chacun ne signe que son propre contrat (auth.uid(), compte valide, role lu au serveur),
    -- sur le texte dont il rend l'empreinte ; son identite pour ses papiers, lui seul. Imprimer et creer un papier :
    -- private.documents_droit, soi-meme ou la direction, faits lus au serveur, plafond par heure, journal. Mettre en
    -- vigueur : la direction seule, par une capacite qui ne se delegue pas, et jamais un agent. Aucun effacement.
    'contrat_signer(text,text,text,text,jsonb)',
    'contrat_identite_enregistrer(jsonb)',
    'contrat_imprimer(uuid,text,text,text[])',
    'emettre_attestation_collaboration(uuid,text,text[])',
    'emettre_releve_activite(uuid,date,date,text,text[])',
    'emettre_releve_versements(uuid,date,date,text,text[])',
    'contrat_mettre_en_vigueur(text,text,text,text)',
    -- SIGNETS DU MOUSHAF (20261226290000, 23/12) : chacun n'ecrit que ses propres signets (app_user_id(), compte valide,
    -- aucun identifiant recu), pages et versets qui existent, 200 gestes au plus par appel. Aucun effacement.
    'signets_mushaf(jsonb)',
    -- REPRENDRE (20261226400000, 24/12) : chacun n'ecrit que ses places de lecture et son affichage, ou ceux d'un eleve
    -- mineur de son foyer pour un tuteur (private.lecture_lecteur, compte valide, foyer lu dans le jeton) ; documents que
    -- l'appelant voit, versets qui existent, endroit au format de l'application (aucun texte libre), 50 au plus par appel.
    -- Sans rien recevoir, elle ne fait que lire. Aucun effacement.
    'ma_lecture(jsonb,text,text,uuid)',
    -- ALERTES PAR CLASSE (20261226401000, 31/12) : la direction seule (private.a_capacite('classes.gerer')) allume ou
    -- eteint les alertes d'une classe qui existe ; n'ecrit que public.classes_reglages et une ligne de journal
    -- (log_sensitive_access), seulement si la valeur change. Aucun effacement.
    'regler_alertes_classe(uuid,boolean)',
    -- PAIEMENT PAR CLASSE (20261226401100, 31/12) : la direction seule, double verification faite et compte valide
    -- (private.fac_direction()), avec la capacite classes.gerer. Ecrit public.classes_reglages ; eteint, annule (jamais
    -- n'efface) les factures encore a payer du mois en cours ou a venir des eleves de la classe, rouvre leur entree
    -- (private.fac_retablir_acces) ; une ligne de journal. Rien si la valeur ne change pas.
    'regler_paiement_classe(uuid,boolean)',
    -- PLACER UN ELEVE (20261226402700, 02/01) : proposer, placer, placer sans enseignant, retirer et annuler passent par
    -- private.ge_ouvrir (capacite classes.placer, compte valide, cle d'idempotence, journal) ; l'enseignant connecte ne
    -- repond qu'a SA proposition encore en attente. Predicat d'affectation avant toute ecriture. Aucun effacement.
    'proposer_eleve(uuid,uuid,jsonb,text,text,uuid)',
    'placer_chez_enseignant(uuid,uuid,jsonb,text,text,uuid)',
    'placer_sans_enseignant(uuid,jsonb,text,text,uuid)',
    'annuler_proposition_eleve(uuid,text,uuid)',
    'annuler_placement_eleve(uuid,uuid,text,uuid)',
    'repondre_proposition_eleve(uuid,boolean,text,text)',
    -- REUNIR DES ELEVES (20261226402730, 02/01) : reunir et retirer passent par private.ge_ouvrir ; la famille ne repond que
    -- pour SON eleve (public.peut_decrire_apprenant), a une demande encore ouverte. Aucun effacement.
    'reunir_eleves(uuid,uuid[],uuid[],text,uuid)',
    'annuler_reunion(uuid,text,uuid)',
    'repondre_reunion(uuid,uuid,boolean)',
    -- 20261226402705 : la direction note la deuxieme langue (private.ge_ouvrir, capacite comptes.corriger).
    'noter_langue_secours(uuid,text,text,uuid)'
  ];
  -- Ouvertes a anon par choix : la desinscription d'un e-mail et le depot d'un
  -- avis se font sans compte.
  v_anon_ok text[] := array['agent_pre_request()', 'courriel_desinscrire(text)',
    'avis_deposer(text,text,text,text,date,integer,text,text,boolean)',
    -- INSCRIPTION-MESURE : la personne qui ouvre l'inscription n'a pas encore de compte ; sans cette porte, tout ce
    -- qui precede le compte reste invisible (audit A1, P2-F). Aucun texte libre ne peut passer (etape de liste
    -- blanche, uuid, booleen, langue a trois valeurs), plafonnee par visite et au total, aucune lecture ouverte.
    'inscription_etape_noter(text,uuid,boolean,text)',
    -- DOCUMENTS-VERIFIABLES : on verifie un papier sans avoir de compte. Un code de 60 bits, un plafond par visiteur et
    -- au total, un contenu minimal (prenom et initiale), aucun texte libre rendu.
    'verifier_document(text)',
    -- LIENS-PROMOTION : le visiteur du site qui arrive par un lien n'a pas de compte ; un compteur, aucune lecture.
    'lien_promotion_passage(text,text)'];
  v_hors_liste text;
  v_anon text;
begin
  select string_agg(p.oid::regprocedure::text, ', ' order by p.oid::regprocedure::text)
    into v_hors_liste
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.prokind = 'f' and p.provolatile = 'v'
     and has_function_privilege('authenticated', p.oid, 'execute')
     and not (p.oid::regprocedure::text = any (v_liste));
  if v_hors_liste is not null then
    raise exception 'AF-LB: fonctions volatiles executables par authenticated hors liste blanche : %', v_hors_liste;
  end if;

  select string_agg(p.oid::regprocedure::text, ', ' order by p.oid::regprocedure::text)
    into v_anon
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.prokind = 'f' and p.provolatile = 'v'
     and has_function_privilege('anon', p.oid, 'execute')
     and not (p.oid::regprocedure::text = any (v_anon_ok))
     and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e');
  if v_anon is not null then
    raise exception 'AF-LB: fonctions volatiles executables par anon : %', v_anon;
  end if;

  -- GE-CORRECTIFS-FAMILLE (29/11/2026) : PostgREST execute une fonction STABLE ou IMMUTABLE en lecture seule ; si elle
  -- ecrit (journal des acces sensibles, INSERT, UPDATE), l'appel echoue en HTTP 405. Aucune ne doit le faire.
  select string_agg(p.oid::regprocedure::text, ', ' order by p.oid::regprocedure::text)
    into v_hors_liste
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.prokind = 'f' and p.provolatile in ('s', 'i')
     and (p.prosrc ~* 'log_sensitive_access' or p.prosrc ~* '\m(insert\s+into|update\s+[a-z_.]+\s+set)\M');
  if v_hors_liste is not null then
    raise exception 'AF-LB: fonctions STABLE ou IMMUTABLE qui ecrivent (HTTP 405 sous PostgREST) : %', v_hors_liste;
  end if;
end $$;
rollback;
