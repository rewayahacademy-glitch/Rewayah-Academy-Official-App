# CL-S1 CORRECTIFS : progres (29/11/2026)

Migration `supabase/migrations/20261210198500_cl_s1_correctifs.sql`, scenarios `supabase/tests/scenarios_cl_s1.sql`,
parite etendue dans `supabase/tests/scenarios_moteurs_parite.sql`.

- [x] AR2 : `private.enseignant_recrute(profil)` ; branchee dans la porte, `enseignants_conseilles` (blocage
      `CANDIDAT_EN_RECRUTEMENT`), `enseignants_pour_public`, `enseignants_pour` ;
      `enseignants_pour_classe` et `enseignants_pour_reaffectation` suivent par la porte.
- [x] Photo (corrige apres relecture) : regle unique `private.photo_eleve_cle` (avatar de student_profiles, repli profil), lue par la porte, le moteur, les signaux, la vitrine et les pastilles des listes.
- [x] AR3 : `private.ge_fixer_genre_classe` remplace un nom de la banque d'un autre genre (marqueur `nom_banque_id`).
- [ ] Reste, hors de ce lot : signal "classe tenue par un enseignant non recrute" (CL-S2, l'aide existe) ; AR15 non touche.
- [x] Remplacement : `private.remplacant_eligible_sans_genre` et `public.remplacement_enseignant_compatible` exigent le recrutement (couvre prendre_remplacement, designer_remplacant_admin, offres_remplacement, alertes).
