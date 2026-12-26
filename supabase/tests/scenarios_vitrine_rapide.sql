-- La vitrine plus rapide (20261226370700), toutes les saisons (20261226397000) : le calcul installé rend exactement ce que rend
-- le juge, l'ancien calcul avec la même règle des saisons écrite autrement.
-- L'ancien est rejoué à côté (_vitrine_ancien_of_nombres_profil.sql) sur 200 candidats et 40 enseignants fictifs, avec des
-- classes, des demi-heures, des durées de 45, 60 et 90 minutes, plusieurs fuseaux et langues, puis sur une semaine complète.
-- Aucune durée n'est exigée : elles sont seulement écrites, une machine chargée ne fait pas tomber le scénario.
\set ON_ERROR_STOP on
BEGIN;
\ir _vitrine_fixtures.sql
\ir _vitrine_ancien_of_nombres_profil.sql

-- Un candidat enseignant pret (etape verifications) : meme definition que scenarios_of_s4a.sql.
CREATE FUNCTION pg_temp.cand(p_genre text, p_langs text[], p_publics text[], p_disp jsonb DEFAULT '[]'::jsonb,
  p_tz text DEFAULT 'Europe/Paris', p_etape text DEFAULT 'verifications', p_etat text DEFAULT 'entretien_a_planifier')
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.mk_ens(p_genre, ARRAY[]::text[], 'Candidat'); c uuid := gen_random_uuid();
BEGIN
  PERFORM set_config('session_replication_role', 'replica', true);
  INSERT INTO public.candidatures (id, type_code, profile_id, genre, nom_complet, etape, etat, issue, source, recue_le)
  VALUES (c, 'enseignant', v, p_genre::public.gender, 'Candidat Fixture', p_etape, p_etat, 'en_cours', 'invitation',
          pg_catalog.clock_timestamp() - interval '1 hour');
  INSERT INTO public.candidature_reponses (candidature_id, questionnaire_version, reponses, source, soumis_le)
  VALUES (c, 'fixture', pg_catalog.jsonb_build_object(
            'languesExplication', pg_catalog.to_jsonb(p_langs), 'publics', pg_catalog.to_jsonb(p_publics),
            'debutPossible', 'immediat', 'classesSouhaitees', '2', 'fuseauIana', p_tz,
            'disponibilitesDeclarees', p_disp), 'candidat', pg_catalog.clock_timestamp());
  PERFORM set_config('session_replication_role', 'origin', true);
  RETURN v;
END $$;

-- Les memes heures (p_debut a p_fin) les jours p_jours.
CREATE FUNCTION pg_temp.disp(p_jours integer[], p_debut text, p_fin text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('jour', j, 'debut', p_debut, 'fin', p_fin) ORDER BY j)
    FROM pg_catalog.unnest(p_jours) j $$;

DO $cmp$
DECLARE i int; j int; n int:=0; diff int:=0; nn int:=0; g text; co text; c jsonb; a jsonb; b jsonb; t uuid; cl uuid; gr uuid[]:='{}'; t0 timestamptz; e uuid; m1 numeric:=0; m2 numeric:=0;
BEGIN
  PERFORM setseed(0.42); PERFORM pg_temp.admin();
  FOR i IN 1..200 LOOP
    PERFORM pg_temp.cand((ARRAY['male','female'])[1+floor(random()*2)::int],
      CASE floor(random()*5)::int WHEN 0 THEN ARRAY['francais'] WHEN 1 THEN ARRAY['english'] WHEN 2 THEN ARRAY['francais','english'] WHEN 3 THEN ARRAY['ar','francais'] ELSE ARRAY['poular'] END,
      CASE floor(random()*4)::int WHEN 0 THEN ARRAY['6_9','10_13'] WHEN 1 THEN ARRAY['10_13','14_17'] WHEN 2 THEN ARRAY['6_9'] ELSE ARRAY['adultes','6_9'] END,
      (SELECT jsonb_agg(jsonb_build_object('jour',d,'debut',lpad(h::text,2,'0')||':00','fin',lpad(least(h+1+floor(random()*12)::int,24)::text,2,'0')||':00')) FROM (SELECT d, floor(random()*22)::int h FROM generate_series(1,7) d WHERE random()<0.85) x),
      (ARRAY['Europe/Paris','Africa/Dakar','Europe/London','Asia/Riyadh','America/New_York'])[1+floor(random()*5)::int]);
  END LOOP;
  FOR i IN 1..40 LOOP
    t := pg_temp.mk_ens((ARRAY['male','female'])[1+i%2], CASE i%3 WHEN 0 THEN ARRAY['francais'] WHEN 1 THEN ARRAY['english','francais'] ELSE ARRAY['ar'] END,'Recrute');
    PERFORM pg_temp.mk_dispo(t, d.j, d.h) FROM (SELECT array_agg(z.jj) j, array_agg(z.hh) h FROM (SELECT jj,hh FROM generate_series(1,7) jj, generate_series(8,21) hh WHERE random()<0.8) z) d;
    FOR j IN 1..(i%5) LOOP
      cl := pg_temp.mk_classe('C'||i||j,'enfant',CASE i%2 WHEN 0 THEN 'hommes' ELSE 'femmes' END,'francais','lecture_lente',ARRAY[1+j%2,3+j%2,5+j%2],ARRAY[9+2*j,9+2*j,9+2*j],'Europe/Paris',5,t);
      gr := gr||cl;
    END LOOP;
  END LOOP;
  ANALYZE public.candidatures; ANALYZE public.candidature_reponses; ANALYZE public.profiles; ANALYZE public.teacher_profiles; ANALYZE public.weekly_availability; ANALYZE public.groupes;
  FOREACH g IN ARRAY ARRAY['male','female'] LOOP FOREACH co IN ARRAY ARRAY['enfant_6_9','enfant_10_13','ado_14_17','adulte_18_plus'] LOOP
    FOR i IN 1..6 LOOP
      SELECT jsonb_agg(jsonb_build_object('jeton','j'||q,'langue',(ARRAY['francais','english','ar',NULL])[1+floor(random()*4+q*0)::int],
         'groupe', CASE WHEN random()<0.3 THEN gr[1+floor(random()*array_length(gr,1)+q*0)::int] END,
         'creneaux',(SELECT jsonb_agg(jsonb_build_object('jour',d,'heure',h.h,'duree',h.du,'fuseau',h.tz)||CASE WHEN h.mi>0 THEN jsonb_build_object('minute',h.mi) ELSE '{}' END)
            FROM (SELECT d FROM generate_series(1,7) d ORDER BY random()+q*0 LIMIT 1+q%4) d,
            (SELECT 6+floor(random()*18+q*0)::int h,(ARRAY[45,60,90])[1+floor(random()*3+q*0)::int] du,(ARRAY[0,0,15,30,45])[1+floor(random()*5+q*0)::int] mi,(ARRAY['Europe/Paris','Asia/Riyadh','America/Toronto','Europe/London','nul'])[1+floor(random()*4.2+q*0)::int] tz) h)))
        INTO c FROM generate_series(1,CASE WHEN i=6 THEN 0 ELSE 80 END) q;
      t0:=clock_timestamp(); a:=private.of_nombres_profil_ancien(g,co,c); m1:=m1+extract(epoch from clock_timestamp()-t0)*1000;
      t0:=clock_timestamp(); b:=private.of_nombres_profil(g,co,c); m2:=m2+extract(epoch from clock_timestamp()-t0)*1000;
      n:=n+1; IF a IS DISTINCT FROM b THEN diff:=diff+1; END IF;
      nn:=nn+(SELECT count(*) FROM jsonb_each(a) x WHERE (x.value->>'nb_langues')::int>0);
    END LOOP; END LOOP; END LOOP;
  RAISE NOTICE 'aleatoire : % comparaisons, % differences, % cartes non vides ; ancien % ms, nouveau % ms', n,diff,nn,round(m1),round(m2);
  -- la semaine complete, comme vitrine_cellules
  FOREACH g IN ARRAY ARRAY['male','female'] LOOP
    SELECT jsonb_agg(jsonb_build_object('jeton',md5(z.j::text||h),'langue','francais','groupe',NULL,'creneaux',(SELECT jsonb_agg(jsonb_build_object('jour',x,'heure',h,'duree',60,'fuseau','Europe/Paris')) FROM unnest(z.j) x)))
      INTO c FROM (SELECT ARRAY[p,q,r] j FROM generate_series(1,7)p,generate_series(1,7)q,generate_series(1,7)r WHERE p<q AND q<r) z, generate_series(8,21) h;
    PERFORM private.of_nombres_profil_ancien(g,'enfant_6_9',c); PERFORM private.of_nombres_profil(g,'enfant_6_9',c);
    t0:=clock_timestamp(); FOR i IN 1..1 LOOP a:=private.of_nombres_profil_ancien(g,'enfant_6_9',c); END LOOP; m1:=extract(epoch from clock_timestamp()-t0)*1000;
    t0:=clock_timestamp(); FOR i IN 1..1 LOOP b:=private.of_nombres_profil(g,'enfant_6_9',c); END LOOP; m2:=extract(epoch from clock_timestamp()-t0)*1000;
    IF a IS DISTINCT FROM b THEN RAISE EXCEPTION 'ROUGE : la semaine complete differe (%)', g; END IF;
    RAISE NOTICE 'semaine % : % cartes, identiques %, ancien % ms, nouveau % ms', g, jsonb_array_length(c), a=b, round(m1), round(m2);
  END LOOP;
  IF diff > 0 THEN RAISE EXCEPTION 'ROUGE : % comparaisons sur % ne donnent pas le meme nombre', diff, n; END IF;
  IF nn < 100 THEN RAISE EXCEPTION 'ROUGE : trop peu de cartes avec un enseignant (%), la comparaison ne prouve rien', nn; END IF;
END $cmp$;
-- Les droits n'ont pas bougé.
DO $$
BEGIN
  IF pg_catalog.has_function_privilege('authenticated', 'private.of_nombres_profil(text,text,jsonb)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'private.of_nombres_profil(text,text,jsonb)', 'EXECUTE') THEN
    RAISE EXCEPTION 'ROUGE : le calcul est ouvert a une famille ou a un visiteur';
  END IF;
END $$;
ROLLBACK;
