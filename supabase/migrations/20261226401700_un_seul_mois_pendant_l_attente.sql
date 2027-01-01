-- UN SEUL MOIS PENDANT L'ATTENTE (directeur, 01/01/2027 : « On ne reclame pas 110 $ »). Un eleve a suivi des cours sans payer,
-- puis passe dans une classe sans enseignant : ce mois reste du, et tant qu'il l'est, le mois en cours n'est pas facture en
-- plus. A l'arrivee de l'enseignant, private.fac_refaire_apres_attente emet le mois en cours, sans les creneaux manques.
-- Une seule ligne change dans private.fac_attente_deja_demandee (20261226401500), lue par private.fac_emettre_facture seule.
-- Sans effet tant que paiement.premier_avant_cours n'a jamais ete allume. Rejouable, 0 effacement.
SET LOCAL lock_timeout = '5s';

SELECT private.lot1_inserer('private.fac_attente_deja_demandee(uuid,date)'::regprocedure,
  '  END LOOP;
  RETURN false;
',
  '  END LOOP;
  -- Ce qui reste est un mois ou des cours ont ete donnes : il est demande, lui seul.
  RETURN EXISTS (SELECT 1 FROM private.factures_en_attente_enseignant a JOIN public.factures_mensuelles x ON x.id = a.facture_id
                  WHERE x.profile_id = p_eleve AND x.statut = ''a_financer'' AND x.total_mineur > 0 AND x.mois < p_mois);
');
