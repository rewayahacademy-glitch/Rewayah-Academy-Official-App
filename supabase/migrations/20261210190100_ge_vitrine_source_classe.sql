-- GE V2-VITRINE VT-S1 (2/4) : la reecriture de deux contraintes CHECK de demandes_horaires_famille, et rien d'autre.
-- C'est la SEULE exception admise a la regle « aucun mot d'effacement » : une contrainte ne se modifie pas, elle se
-- refait. Aucune ligne n'est touchee. Les deux nouvelles contraintes acceptent la source 'classe' (la carte choisie vise une
-- classe : groupe_souhaite_id est exige) et gardent les deux anciennes sources telles quelles ; 'offre' et 'personnalisee'
-- refusent en plus une classe visee. Les lignes existantes (source offre ou personnalisee, groupe_souhaite_id NULL, colonne
-- posee par la migration precedente) satisfont les nouvelles contraintes : la validation ne peut pas echouer sur elles.
-- Le preambule verifie la definition exacte des deux anciennes contraintes : si la production differe, arret sans rien toucher.
-- Pas de BEGIN/COMMIT de premier niveau. L'atomicite des deux remplacements depend du runner (un fichier d'un bloc) :
-- non verifiee ici ; sur une table qui compte 0 ligne en production (releve du 29/11), la fenetre sans contrainte serait sans effet.

DO $preflight$
DECLARE
  v_a text;
  v_b text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_attribute a
                  WHERE a.attrelid = 'public.demandes_horaires_famille'::regclass AND a.attname = 'groupe_souhaite_id' AND NOT a.attisdropped) THEN
    RAISE EXCEPTION 'VT-S1 source classe : la colonne groupe_souhaite_id manque (migration 20261210190000)';
  END IF;
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_a FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.demandes_horaires_famille'::regclass AND c.conname = 'demande_horaire_source';
  SELECT pg_catalog.pg_get_constraintdef(c.oid) INTO v_b FROM pg_catalog.pg_constraint c
   WHERE c.conrelid = 'public.demandes_horaires_famille'::regclass AND c.conname = 'demandes_horaires_famille_source_check';
  IF v_a IS DISTINCT FROM 'CHECK ((((source = ''offre''::text) AND (offre_id IS NOT NULL)) OR ((source = ''personnalisee''::text) AND (offre_id IS NULL))))'
     OR v_b IS DISTINCT FROM 'CHECK ((source = ANY (ARRAY[''offre''::text, ''personnalisee''::text])))' THEN
    RAISE EXCEPTION 'VT-S1 source classe : les contraintes installees different de celles attendues (%, %), arret sans rien toucher', v_a, v_b;
  END IF;
END
$preflight$;

ALTER TABLE public.demandes_horaires_famille DROP CONSTRAINT demandes_horaires_famille_source_check;
ALTER TABLE public.demandes_horaires_famille ADD CONSTRAINT demandes_horaires_famille_source_check
  CHECK (source = ANY (ARRAY['offre'::text, 'personnalisee'::text, 'classe'::text]));

ALTER TABLE public.demandes_horaires_famille DROP CONSTRAINT demande_horaire_source;
ALTER TABLE public.demandes_horaires_famille ADD CONSTRAINT demande_horaire_source
  CHECK ((source = 'offre' AND offre_id IS NOT NULL AND groupe_souhaite_id IS NULL)
      OR (source = 'personnalisee' AND offre_id IS NULL AND groupe_souhaite_id IS NULL)
      OR (source = 'classe' AND groupe_souhaite_id IS NOT NULL));

DO $postflight$
BEGIN
  IF (SELECT pg_catalog.count(*) FROM pg_catalog.pg_constraint c
       WHERE c.conrelid = 'public.demandes_horaires_famille'::regclass
         AND c.conname IN ('demande_horaire_source', 'demandes_horaires_famille_source_check') AND c.convalidated) <> 2 THEN
    RAISE EXCEPTION 'VT-S1 source classe : les deux contraintes ne sont pas en place et validees';
  END IF;
END
$postflight$;
