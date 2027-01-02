-- Les livres en trois parties (directeur, 02/01/2027) : les repères de l'édition 2 d'« Apprendre à lire », de « La prière » et des
-- « Invocations ». Les ablutions n'ont pas changé : elles restent à l'édition 1. L'édition 1 ne bouge pas : un passage écrit avec
-- elle se lit toujours. Source : tool/reperes_des_livres.csv, la même que l'application (lib/core/passage/reperes_livres.g.dart).
-- À INSTALLER AVANT la mise en ligne des livres : sans elle, un passage choisi dans un de ces trois livres serait refusé.
-- Prérequis : 20261226399845. Rejouable. Aucun DELETE, DROP ni TRUNCATE. Scénario : scenarios_cahier_par_eleve.sql (13).
DO $reperes$
DECLARE
  v_neufs public.passage_reperes[];
  v_ecart integer;
BEGIN
  SELECT pg_catalog.array_agg(ROW(x.f, x.e, x.o, x.ou, x.r)::public.passage_reperes) INTO v_neufs FROM (VALUES
    ('lire',2,1,'L1',15), ('lire',2,2,'L2',18), ('lire',2,3,'L3',7), ('lire',2,4,'A',1), ('lire',2,5,'L4',21),
    ('lire',2,6,'L5',11), ('lire',2,7,'L6',5), ('lire',2,8,'L7',13), ('lire',2,9,'L8',11), ('lire',2,10,'L9',5),
    ('lire',2,11,'L10',13), ('lire',2,12,'L11',11), ('lire',2,13,'R1',10), ('lire',2,14,'L12',11), ('lire',2,15,'L13',10),
    ('lire',2,16,'L14',9), ('lire',2,17,'L15',10), ('lire',2,18,'L16',9), ('lire',2,19,'L17',10), ('lire',2,20,'L18',9),
    ('lire',2,21,'L19',7), ('lire',2,22,'L20',9), ('lire',2,23,'L21',9), ('lire',2,24,'L22',7), ('lire',2,25,'L23',7),
    ('lire',2,26,'R2',11), ('lire',2,27,'T1',1), ('lire',2,28,'T2',1), ('lire',2,29,'L24',8), ('lire',2,30,'L25',10),
    ('lire',2,31,'L26',11), ('lire',2,32,'L27',10), ('lire',2,33,'L28',10), ('lire',2,34,'R3',6), ('lire',2,35,'T3',1),
    ('lire',2,36,'T4',1), ('lire',2,37,'L29',11), ('lire',2,38,'L30',10), ('lire',2,39,'L31',10), ('lire',2,40,'R4',10),
    ('lire',2,41,'T5',1), ('lire',2,42,'T6',1), ('lire',2,43,'L32',11), ('lire',2,44,'L33',11), ('lire',2,45,'L34',11),
    ('lire',2,46,'T7',1), ('lire',2,47,'T8',1), ('lire',2,48,'L35',11), ('lire',2,49,'R5',6), ('lire',2,50,'T9',1),
    ('lire',2,51,'T10',1), ('lire',2,52,'L36',10), ('lire',2,53,'R6',10), ('lire',2,54,'L37',7), ('lire',2,55,'L38',13),
    ('lire',2,56,'L39',8), ('lire',2,57,'L40',8), ('lire',2,58,'L41',5), ('lire',2,59,'R7',8), ('lire',2,60,'L42',8),
    ('lire',2,61,'L43',12), ('lire',2,62,'R8',13), ('lire',2,63,'L44',6), ('lire',2,64,'L45',9), ('lire',2,65,'L46',10),
    ('lire',2,66,'L47',9), ('lire',2,67,'L48',14), ('lire',2,68,'R9',13), ('lire',2,69,'R10',11), ('lire',2,70,'R11',6),
    ('priere',2,1,'minaret',1), ('priere',2,2,'adhan-takbir-1',1), ('priere',2,3,'chahada-1',1),
    ('priere',2,4,'chahada-2',1), ('priere',2,5,'hayya-1',1), ('priere',2,6,'hayya-2',1), ('priere',2,7,'aube',1),
    ('priere',2,8,'adhan-takbir-2',1), ('priere',2,9,'tahlil',1), ('priere',2,10,'adhan',1), ('priere',2,11,'hawla',1),
    ('priere',2,12,'apres-1',1), ('priere',2,13,'apres-2',1), ('priere',2,14,'iqama-debout',1),
    ('priere',2,15,'iqama-phrase',1), ('priere',2,16,'iqama',1), ('priere',2,17,'debout',1), ('priere',2,18,'takbir',1),
    ('priere',2,19,'ouverture-1',1), ('priere',2,20,'ouverture-2',1), ('priere',2,21,'refuge',1),
    ('priere',2,22,'basmala',1), ('priere',2,23,'fatiha',1), ('priere',2,24,'sourate',1), ('priere',2,25,'ruku',1),
    ('priere',2,26,'leve',1), ('priere',2,27,'louange',1), ('priere',2,28,'sujud',1), ('priere',2,29,'pardon',1),
    ('priere',2,30,'sujud-2',1), ('priere',2,31,'deuxieme-unite',1), ('priere',2,32,'tachahhoud-1',1),
    ('priere',2,33,'tachahhoud-2',1), ('priere',2,34,'tachahhoud-3',1), ('priere',2,35,'tachahhoud-4',1),
    ('priere',2,36,'unites-suivantes',1), ('priere',2,37,'salat-1',1), ('priere',2,38,'salat-2',1),
    ('priere',2,39,'salat-3',1), ('priere',2,40,'salat-4',1), ('priere',2,41,'salut-droite',1),
    ('priere',2,42,'salut-gauche',1), ('priere',2,43,'astaghfir',1), ('priere',2,44,'paix-1',1), ('priere',2,45,'paix-2',1),
    ('priere',2,46,'trente-trois',1), ('priere',2,47,'cent-1',1), ('priere',2,48,'cent-2',1),
    ('priere',2,49,'trois-sourates',1), ('priere',2,50,'tilawa-versets',1), ('priere',2,51,'tilawa-takbir',1),
    ('priere',2,52,'tilawa-sujud',1), ('priere',2,53,'tilawa-suite',1), ('priere',2,54,'tilawa-sunna',1),
    ('priere',2,55,'cinq-prieres',1), ('invocations',2,1,'table',1), ('invocations',2,2,'table-oubli',1),
    ('invocations',2,3,'table-finie',1), ('invocations',2,4,'iftar',1), ('invocations',2,5,'saluer',1),
    ('invocations',2,6,'eternuer',1), ('invocations',2,7,'entendre',1), ('invocations',2,8,'repondre',1),
    ('invocations',2,9,'cadeau',1), ('invocations',2,10,'malade',1), ('invocations',2,11,'assemblee',1),
    ('invocations',2,12,'reveil',1), ('invocations',2,13,'nuit',1), ('invocations',2,14,'porte-fermee',1),
    ('invocations',2,15,'porte-ouverte',1), ('invocations',2,16,'maison-sortie',1), ('invocations',2,17,'maison-entree',1),
    ('invocations',2,18,'inv-23',1), ('invocations',2,19,'inv-24',1), ('invocations',2,20,'compte',1),
    ('invocations',2,21,'lecteur',1), ('invocations',2,22,'inv-27',1), ('invocations',2,23,'inv-28',1),
    ('invocations',2,24,'inv-29',1), ('invocations',2,25,'inv-30',1), ('invocations',2,26,'inv-31',1),
    ('invocations',2,27,'inv-32',1), ('invocations',2,28,'mosquee-entree',1), ('invocations',2,29,'mosquee-sortie',1),
    ('invocations',2,30,'pluie',1), ('invocations',2,31,'inv-34',1), ('invocations',2,32,'inv-35',1),
    ('invocations',2,33,'colere',1), ('invocations',2,34,'parents',1), ('invocations',2,35,'livre',1),
    ('invocations',2,36,'malheur',1)) AS x(f, e, o, ou, r);
  INSERT INTO public.passage_reperes (famille, edition, ordre, ou, rangs)
  SELECT n.famille, n.edition, n.ordre, n.ou, n.rangs FROM pg_catalog.unnest(v_neufs) n
  ON CONFLICT DO NOTHING;
  SELECT pg_catalog.count(*) INTO v_ecart FROM (
    (SELECT n.* FROM pg_catalog.unnest(v_neufs) n EXCEPT SELECT r.* FROM public.passage_reperes r)
    UNION ALL
    (SELECT r.* FROM public.passage_reperes r
      WHERE (r.famille, r.edition) IN (SELECT n.famille, n.edition FROM pg_catalog.unnest(v_neufs) n)
     EXCEPT SELECT n.* FROM pg_catalog.unnest(v_neufs) n)) x;
  IF v_ecart <> 0 THEN
    RAISE EXCEPTION 'CAHIER : % repère(s) différent(s) d''une édition déjà publiée', v_ecart;
  END IF;
END;
$reperes$;
