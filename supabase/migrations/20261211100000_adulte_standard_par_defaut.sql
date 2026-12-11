-- ADULTE-STANDARD-PAR-DEFAUT (R-05 ; directeur, 04/12/2026 : l'adulte « naît » en
-- affichage standard ; ordre du 11/12/2026 : finir tous les lots).
--
-- Constat (lu en production le 11/12/2026, lecture seule) : toutes les fonctions qui
-- créent une fiche d'élève posent déjà le mode explicitement.
--   * adulte (18 ans et plus) : 'standard' dans creer_profil_eleve_titulaire(),
--     ajouter_profil_eleve_adulte(), private.creer_profil_inscription_interne() et
--     private.b21_realiser_preinscription() ;
--   * enfant : creer_profil_enfant() choisit 'child' jusqu'à l'âge `child_ui_mode_max_age`
--     (9 par défaut) et 'standard' au-delà, d'après l'âge lu côté serveur.
-- Reste la valeur par défaut de la colonne : 'child' (0001_fondations.sql). Toute
-- insertion qui omet le mode (une fonction future, un import, un correctif à la main)
-- donnait donc l'Interface guidée à un adulte. Cette migration ne change que ce défaut :
-- un oubli d'écriture n'impose plus l'Interface guidée, qui reste un choix (activable par
-- un adulte, `interface_page.dart`) et la règle d'âge des enfants.
--
-- Ne réécrit AUCUNE donnée existante : un changement de défaut ne touche pas les lignes
-- déjà là. Aucun effacement. Aucune fonction n'est modifiée (les chemins d'insertion
-- posent déjà le mode selon l'âge ; les recréer ne ferait que risquer une régression).
-- Pas de BEGIN/COMMIT de premier niveau.

ALTER TABLE public.student_profiles
  ALTER COLUMN interface_mode SET DEFAULT 'standard';

COMMENT ON COLUMN public.student_profiles.interface_mode IS
  'Affichage : standard (par défaut, adulte compris) ou child (Interface guidée). Les fonctions de création posent le mode selon l''âge ; un oubli donne standard.';
