-- LE NOMBRE D'ENSEIGNANTS D'UN CRENEAU, QUEL QUE SOIT LEUR FUSEAU (25/12/2026 ; reprise de #1089 sur la fonction de #1109).
-- « Choisir un creneau » ne comptait pas un enseignant libre toute l'annee des qu'il avait declare ses heures dans un fuseau qui ne
-- change pas d'heure comme celui de la famille : 18 h a Paris est 20 h a La Mecque l'hiver, 19 h l'ete. Une heure est maintenant
-- couverte quand elle l'est a chacune des semaines de reference. Libre une saison seulement : toujours pas compte. Un nombre ne
-- peut qu'augmenter. La fin du calcul, qui relisait toute la liste pour chaque carte, la lit une fois : plus rapide qu'avant.
-- QUI est compte ne change pas : les enseignants recrutes ET les candidats dont l'entretien n'est pas fait.
-- Une seule fonction, private.of_nombres_profil(text,text,jsonb) : trois passages remplaces dans la fonction installee, controlee
-- avant et apres. Aucune table, aucun reglage, aucun droit, aucune ligne ecrite. Rejouee, elle ne change rien.
DO $m$
DECLARE
  v_f pg_catalog.regprocedure := 'private.of_nombres_profil(text,text,jsonb)';
  v_md5 text := (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = v_f);
  v_def text := pg_catalog.pg_get_functiondef(v_f);
  v_droits text := (SELECT p.proacl::text FROM pg_catalog.pg_proc p WHERE p.oid = v_f);
  v record;
  v_i integer;
  v_j integer;
BEGIN
  IF v_md5 = '58c643bf587427b1d1e2c095ed617b6d' THEN
    RETURN;
  END IF;
  IF v_md5 <> '092343e6617e29259ff619c377b22eb7' THEN
    RAISE EXCEPTION 'enseignants, toutes saisons : la fonction a change (%), rien n''est installe', v_md5;
  END IF;
  -- De debut (compris) a fin (non compris), le passage devient neuf.
  FOR v IN SELECT * FROM (VALUES
    (1, $a$  req AS ($a$, $a$  -- Les heures prises par une$a$,
$b$  -- Qui couvre chaque heure des seances. Une heure est couverte quand elle l'est a CHACUNE des semaines de reference, par
  -- une heure declaree qui peut differer d'une saison a l'autre : 18 h a Paris est 20 h a La Mecque l'hiver, 19 h l'ete.
  -- Jusqu'au 25/12/2026, une seule heure declaree devait convenir toute l'annee, ce qu'un fuseau sans heure d'ete ne permet
  -- jamais. declare : qui declare cette heure ; semaine_ref : qui est libre a cette minute de cette semaine de reference.
  declare_h AS MATERIALIZED (
    SELECT h.jour, h.h, h.tz, pg_catalog.bit_or(pg_catalog.set_bit(zero.z, p.b, 1)) AS qui
      FROM ph h JOIN pers p ON p.pid = h.pid AND p.kind = h.kind CROSS JOIN zero
     GROUP BY h.jour, h.h, h.tz
  ),
  semaine_ref AS MATERIALIZED (
    SELECT u.r, u.m, pg_catalog.bit_or(d.qui) AS qui
      FROM cmin c
      JOIN declare_h d ON d.jour = c.jour AND d.h = c.h AND d.tz = c.tz
      CROSS JOIN LATERAL pg_catalog.unnest(c.mins) WITH ORDINALITY u(m, r)
     GROUP BY u.r, u.m
  ),
  couv AS MATERIALIZED (
    SELECT x.mins, pg_catalog.bit_and(coalesce(w.qui, zero.z)) AS qui
      FROM (SELECT DISTINCT s.mins FROM seance s) x
      CROSS JOIN LATERAL pg_catalog.unnest(x.mins) WITH ORDINALITY u(m, r)
      LEFT JOIN semaine_ref w ON w.r = u.r AND w.m = u.m
      CROSS JOIN zero
     GROUP BY x.mins
  ),
  recrutes AS MATERIALIZED (
    SELECT coalesce(pg_catalog.bit_or(pg_catalog.set_bit(zero.z, p.b, 1)), (SELECT z FROM zero)) AS qui
      FROM pers p CROSS JOIN zero WHERE p.kind = 'rec'
  ),
  -- Un candidat couvre toutes les heures touchees ; un recrute, celle du debut (et la suivante pour une demi-heure).
  ok AS MATERIALIZED (
    SELECT s.sid, pg_catalog.bit_and(CASE WHEN s.k = 0 OR (s.k = 1 AND s.mi > 0) THEN c.qui ELSE c.qui | recrutes.qui END) AS qui
      FROM seance s JOIN couv c ON c.mins = s.mins CROSS JOIN recrutes
     GROUP BY s.sid
  ),
$b$),
    (2, $a$  libre AS MATERIALIZED ($a$, $a$  -- Un candidat, ou un recrute qui$a$,
$b$  pris AS MATERIALIZED (
    SELECT b.sid, pg_catalog.bit_or(pg_catalog.set_bit(zero.z, p.b, 1)) AS qui
      FROM busy b JOIN pers p ON p.pid = b.pid CROSS JOIN zero
     GROUP BY b.sid
  ),
  libre AS MATERIALIZED (
    SELECT k.sid, k.qui & ~ coalesce(b.qui, zero.z) AS qui
      FROM ok k LEFT JOIN pris b ON b.sid = k.sid CROSS JOIN zero
  ),
$b$),
    (3, $a$  )
  SELECT coalesce(pg_catalog.jsonb_object_agg(c.jeton$a$, $a$  RETURN v_res;
END;$a$,
$b$  ),
  -- Une ligne par carte : chaque carte relisait trois fois toute la liste des comptes, plus de la moitie du temps du calcul.
  par_carte AS MATERIALIZED (
    SELECT n.jeton, pg_catalog.count(*)::integer AS nl, pg_catalog.jsonb_agg(n.lang ORDER BY n.lang) AS ls,
           pg_catalog.jsonb_object_agg(n.lang, n.n) AS par
      FROM cnt n GROUP BY n.jeton
  )
  SELECT coalesce(pg_catalog.jsonb_object_agg(c.jeton, pg_catalog.jsonb_build_object(
           'nb_enseignants', CASE WHEN c.langue IS NULL THEN NULL
                                  ELSE least(coalesce((p.par ->> c.langue)::integer, 0), 21) END,
           'nb_langues', coalesce(p.nl, 0),
           'langues', coalesce(p.ls, '[]'::jsonb))), '{}'::jsonb)
    INTO v_res
    FROM cartes c LEFT JOIN par_carte p ON p.jeton = c.jeton;
$b$)) x(n, debut, fin, neuf)
   ORDER BY x.n
  LOOP
    v_i := pg_catalog.strpos(v_def, v.debut);
    v_j := pg_catalog.strpos(v_def, v.fin);
    IF v_i = 0 OR v_j <= v_i THEN
      RAISE EXCEPTION 'enseignants, toutes saisons : le passage % est introuvable, rien n''est installe', v.n;
    END IF;
    v_def := pg_catalog.left(v_def, v_i - 1) || v.neuf || pg_catalog.substr(v_def, v_j);
  END LOOP;
  EXECUTE v_def;
  IF (SELECT pg_catalog.md5(p.prosrc) FROM pg_catalog.pg_proc p WHERE p.oid = v_f) IS DISTINCT FROM '58c643bf587427b1d1e2c095ed617b6d'
     OR (SELECT p.proacl::text FROM pg_catalog.pg_proc p WHERE p.oid = v_f) IS DISTINCT FROM v_droits THEN
    RAISE EXCEPTION 'enseignants, toutes saisons : la fonction obtenue n''est pas celle qui a ete essayee, rien n''est installe';
  END IF;
END
$m$;
