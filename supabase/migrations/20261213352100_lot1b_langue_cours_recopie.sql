-- LOT 1-B (13/12/2026) : recopie de la langue de cours dans la fiche de l'eleve (inventaire ligne 6).
--
-- ECRIT DANS DES FICHES DE PERSONNES : une ligne par eleve dont la fiche n'a pas de langue de cours et qui a une
-- demande d'horaire vivante dans une langue. Seule la colonne vide est remplie ; une langue deja posee n'est jamais
-- touchee. Lu en production le 13/12/2026 : 0 fiche concernee (21 fiches, 1 sans langue et sans demande). La
-- migration est donc sans effet en production a cette date ; elle est gardee pour une base ou la situation differe.
-- Idempotente. Aucun effacement. Sans BEGIN ni COMMIT.

UPDATE public.student_profiles sp
   SET langue_cours = d.langue_code
  FROM (SELECT DISTINCT ON (x.eleve_id) x.eleve_id, x.langue_code
          FROM public.demandes_horaires_famille x
         WHERE x.etat IN ('envoyee', 'classe_validee', 'enseignant_affecte') AND x.langue_code IS NOT NULL
         ORDER BY x.eleve_id, x.created_at DESC, x.id) d
 WHERE sp.profile_id = d.eleve_id AND sp.deleted_at IS NULL AND sp.langue_cours IS NULL;
