-- CL-SANS-PROF (3/3, 03/12/2026) : un index des adhesions par eleve et date d'entree.
-- Regle 29 du directeur (03/12/2026) : "Tout ce qu'on fait on pense d'abord a performance et optimisation BD" ; un index
-- pour chaque filtre nouveau.
--
-- Le filtre nouveau de 20261210208100 (private.cl_adhesion_facturable : student_id, joined_at, left_at), lu une fois par
-- profil dans l'emission quotidienne (private.fac_emettre_factures_du_mois), ne trouvait aucun index : seul
-- groupe_membres_actif_uidx (student_id) WHERE left_at IS NULL existe, et il ne couvre pas les adhesions closes du mois.
-- Chaque appel parcourait toute la table groupe_membres. private.fac_adhesion (meme filtre, d'avant ce lot, lue plusieurs
-- fois par profil dans la meme boucle) le parcourait deja : l'index la sert aussi.
--
-- Mesure locale (fixture de 24 000 adhesions, 12 000 eleves, 2 000 classes ; detail dans la description de la PR) :
-- private.fac_adhesion d'un eleve, parcours de table (3,3 ms) avant, lecture d'index apres.
-- NON MESURE en production (aucune lecture de la production dans ce lot).
--
-- CREATE INDEX simple, pas CONCURRENTLY : l'installation tourne dans une transaction. La table est verrouillee en
-- ecriture le temps de construire l'index (une ligne par adhesion). Aucune donnee touchee.
-- MOTS D'EFFACEMENT : 0. Sans BEGIN ni COMMIT de premier niveau. Aucun caractere non ASCII dans ce fichier.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('public.groupe_membres') IS NULL THEN
    RAISE EXCEPTION 'CL-SANS-PROF index : public.groupe_membres absente';
  END IF;
  IF pg_catalog.to_regclass('public.groupe_membres_eleve_entree_idx') IS NOT NULL THEN
    RAISE EXCEPTION 'CL-SANS-PROF index : groupe_membres_eleve_entree_idx existe deja';
  END IF;
  IF pg_catalog.to_regprocedure('private.cl_adhesion_facturable(uuid,date)') IS NULL THEN
    RAISE EXCEPTION 'CL-SANS-PROF index : installer d''abord 20261210208100';
  END IF;
END
$preflight$;

CREATE INDEX groupe_membres_eleve_entree_idx ON public.groupe_membres USING btree (student_id, joined_at);

COMMENT ON INDEX public.groupe_membres_eleve_entree_idx IS
  'CL-SANS-PROF (20261210208200) : adhesions d''un eleve par date d''entree (private.cl_adhesion_facturable, private.fac_adhesion).';

DO $postflight$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_index i
                  WHERE i.indexrelid = 'public.groupe_membres_eleve_entree_idx'::pg_catalog.regclass
                    AND i.indrelid = 'public.groupe_membres'::pg_catalog.regclass
                    AND i.indisvalid AND i.indisready AND NOT i.indisunique
                    AND pg_catalog.pg_get_indexdef(i.indexrelid)
                        = 'CREATE INDEX groupe_membres_eleve_entree_idx ON public.groupe_membres USING btree (student_id, joined_at)') THEN
    RAISE EXCEPTION 'CL-SANS-PROF index : groupe_membres_eleve_entree_idx absent, invalide ou inattendu';
  END IF;
END
$postflight$;
