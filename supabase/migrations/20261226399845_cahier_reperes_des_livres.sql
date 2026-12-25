-- CAHIER-PAR-ELEVE, étape 2 : les repères de nos livres (leçon et ligne, geste, parole), édition 1. Sans eux, un passage de
-- livre est refusé. Source : tool/reperes_des_livres.csv, la même que l'application (lib/core/passage/reperes_livres.g.dart).
-- Une édition publiée ne se modifie jamais : une ligne déjà là et différente arrête tout.
-- Prérequis : 20261226399800. Rejouable. Scénario : scenarios_cahier_etape_2.sql (1).
DO $reperes$
DECLARE
  v_ecart integer;
BEGIN
  CREATE TEMP TABLE cahier_reperes_neufs (famille text, edition integer, ordre integer, ou text, rangs integer) ON COMMIT DROP;
  INSERT INTO cahier_reperes_neufs VALUES
    ('lire',1,1,'L1',15), ('lire',1,2,'L2',15), ('lire',1,3,'A',1), ('lire',1,4,'L3',18), ('lire',1,5,'L4',13),
    ('lire',1,6,'L5',11), ('lire',1,7,'L6',5), ('lire',1,8,'L7',13), ('lire',1,9,'L8',11), ('lire',1,10,'L9',5),
    ('lire',1,11,'L10',13), ('lire',1,12,'L11',11), ('lire',1,13,'R1',10), ('lire',1,14,'L12',11), ('lire',1,15,'L13',10),
    ('lire',1,16,'L14',9), ('lire',1,17,'L15',10), ('lire',1,18,'L16',9), ('lire',1,19,'L17',10), ('lire',1,20,'L18',9),
    ('lire',1,21,'L19',7), ('lire',1,22,'L20',9), ('lire',1,23,'L21',9), ('lire',1,24,'L22',7), ('lire',1,25,'L23',7),
    ('lire',1,26,'R2',11), ('lire',1,27,'T1',1), ('lire',1,28,'T2',1), ('lire',1,29,'L24',8), ('lire',1,30,'L25',10),
    ('lire',1,31,'L26',11), ('lire',1,32,'L27',10), ('lire',1,33,'L28',10), ('lire',1,34,'R3',6), ('lire',1,35,'T3',1),
    ('lire',1,36,'T4',1), ('lire',1,37,'L29',11), ('lire',1,38,'L30',10), ('lire',1,39,'L31',10), ('lire',1,40,'R4',10),
    ('lire',1,41,'T5',1), ('lire',1,42,'T6',1), ('lire',1,43,'L32',11), ('lire',1,44,'L33',11), ('lire',1,45,'L34',11),
    ('lire',1,46,'T7',1), ('lire',1,47,'T8',1), ('lire',1,48,'L35',11), ('lire',1,49,'R5',6), ('lire',1,50,'T9',1),
    ('lire',1,51,'T10',1), ('lire',1,52,'L36',10), ('lire',1,53,'R6',10), ('lire',1,54,'L37',7), ('lire',1,55,'L38',13),
    ('lire',1,56,'L39',8), ('lire',1,57,'L40',8), ('lire',1,58,'L41',5), ('lire',1,59,'R7',8), ('lire',1,60,'L42',8),
    ('lire',1,61,'L43',12), ('lire',1,62,'R8',13), ('lire',1,63,'L44',6), ('lire',1,64,'L45',9), ('lire',1,65,'L46',10),
    ('lire',1,66,'L47',9), ('lire',1,67,'R9',13), ('lire',1,68,'R10',11), ('lire',1,69,'R11',6), ('lire',1,70,'S',1),
    ('lire',1,71,'L48',5), ('lire',1,72,'L49',3), ('lire',1,73,'R12',6), ('lire',1,74,'L50',6), ('lire',1,75,'N9',11),
    ('lire',1,76,'L51',3), ('lire',1,77,'R13',6), ('lire',1,78,'L52',7), ('lire',1,79,'L53',4), ('lire',1,80,'R14',6),
    ('lire',1,81,'L54',5), ('lire',1,82,'N8',15), ('lire',1,83,'L55',9), ('lire',1,84,'R15',6), ('lire',1,85,'L56',3),
    ('lire',1,86,'L57',8), ('lire',1,87,'R16',6), ('lire',1,88,'L58',11), ('lire',1,89,'L59',6), ('lire',1,90,'R17',6),
    ('lire',1,91,'L60',5), ('lire',1,92,'L61',8), ('lire',1,93,'R18',17), ('ablutions',1,1,'bismillah',1),
    ('ablutions',1,2,'mains',1), ('ablutions',1,3,'bouche-nez',1), ('ablutions',1,4,'visage',1),
    ('ablutions',1,5,'bras-droit',1), ('ablutions',1,6,'bras-gauche',1), ('ablutions',1,7,'tete',1),
    ('ablutions',1,8,'oreilles',1), ('ablutions',1,9,'pied-droit',1), ('ablutions',1,10,'pied-gauche',1),
    ('ablutions',1,11,'attestation-1',1), ('ablutions',1,12,'attestation-2',1), ('ablutions',1,13,'tawwabin',1),
    ('ablutions',1,14,'ordre',1), ('priere',1,1,'debout',1), ('priere',1,2,'takbir',1), ('priere',1,3,'ouverture-1',1),
    ('priere',1,4,'ouverture-2',1), ('priere',1,5,'refuge',1), ('priere',1,6,'basmala',1), ('priere',1,7,'fatiha',1),
    ('priere',1,8,'sourate',1), ('priere',1,9,'ruku',1), ('priere',1,10,'leve',1), ('priere',1,11,'louange',1),
    ('priere',1,12,'sujud',1), ('priere',1,13,'pardon',1), ('priere',1,14,'sujud-2',1), ('priere',1,15,'deuxieme-unite',1),
    ('priere',1,16,'tachahhoud-1',1), ('priere',1,17,'tachahhoud-2',1), ('priere',1,18,'tachahhoud-3',1),
    ('priere',1,19,'tachahhoud-4',1), ('priere',1,20,'unites-suivantes',1), ('priere',1,21,'salat-1',1),
    ('priere',1,22,'salat-2',1), ('priere',1,23,'salat-3',1), ('priere',1,24,'salat-4',1), ('priere',1,25,'salut-droite',1),
    ('priere',1,26,'salut-gauche',1), ('priere',1,27,'cinq-prieres',1), ('invocations',1,1,'table',1),
    ('invocations',1,2,'table-oubli',1), ('invocations',1,3,'table-finie',1), ('invocations',1,4,'saluer',1),
    ('invocations',1,5,'eternuer',1), ('invocations',1,6,'entendre',1), ('invocations',1,7,'repondre',1),
    ('invocations',1,8,'cadeau',1), ('invocations',1,9,'reveil',1), ('invocations',1,10,'nuit',1),
    ('invocations',1,11,'porte-fermee',1), ('invocations',1,12,'porte-ouverte',1), ('invocations',1,13,'maison-sortie',1),
    ('invocations',1,14,'maison-entree',1), ('invocations',1,15,'mosquee-entree',1), ('invocations',1,16,'mosquee-sortie',1),
    ('invocations',1,17,'colere',1), ('invocations',1,18,'parents',1), ('invocations',1,19,'livre',1);
  INSERT INTO public.passage_reperes (famille, edition, ordre, ou, rangs)
  SELECT n.famille, n.edition, n.ordre, n.ou, n.rangs FROM cahier_reperes_neufs n
  ON CONFLICT DO NOTHING;
  SELECT pg_catalog.count(*) INTO v_ecart FROM (
    (SELECT n.famille, n.edition, n.ordre, n.ou, n.rangs FROM cahier_reperes_neufs n
     EXCEPT SELECT r.famille, r.edition, r.ordre, r.ou, r.rangs FROM public.passage_reperes r)
    UNION ALL
    (SELECT r.famille, r.edition, r.ordre, r.ou, r.rangs FROM public.passage_reperes r
      WHERE (r.famille, r.edition) IN (SELECT n.famille, n.edition FROM cahier_reperes_neufs n)
     EXCEPT SELECT n.famille, n.edition, n.ordre, n.ou, n.rangs FROM cahier_reperes_neufs n)) x;
  IF v_ecart <> 0 THEN
    RAISE EXCEPTION 'CAHIER : % repère(s) différent(s) d''une édition déjà publiée', v_ecart;
  END IF;
END;
$reperes$;
