# CL-S1 CORRECTIFS : progres (29/11/2026)

Migration `supabase/migrations/20261210198500_cl_s1_correctifs.sql`, scenarios `supabase/tests/scenarios_cl_s1.sql`,
parite etendue dans `supabase/tests/scenarios_moteurs_parite.sql`.

- [x] AR2 : `private.enseignant_recrute(profil)` ; branchee dans la porte, `enseignants_conseilles` (blocage
      `CANDIDAT_EN_RECRUTEMENT`), `enseignants_pour_public`, `enseignants_pour`, `remplacants_possibles_seance` ;
      `enseignants_pour_classe` et `enseignants_pour_reaffectation` suivent par la porte.
- [x] Photo : `private.moteur_sujets` lit `profiles.photo_storage_key` (source de la porte du placement).
- [x] AR3 : `private.ge_fixer_genre_classe` remplace un nom de la banque d'un autre genre (marqueur `nom_banque_id`).
- [ ] Reste, hors de ce lot : signal "classe tenue par un enseignant non recrute" (CL-S2, l'aide existe) ; ecriture du
      remplacement (`prendre_remplacement`, `designer_remplacant_admin`, `offres_remplacement`) ne regarde pas encore le
      recrutement ; AR15 (tranches) non touche.
