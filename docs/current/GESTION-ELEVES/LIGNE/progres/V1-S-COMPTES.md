# V1-S-COMPTES : progrès (29/11/2026)

Fait et rejoué (Postgres nu, stub_auth, toutes les migrations, socle 20261210115000 réel, puis le lot) :
- `20261210120000_ge_comptes.sql` : K1, K2, K2 inverse, K3, K4a, K4b, K5, `apercu_correction`, table
  `private.corrections_comptes`, 8 lignes de catalogue. Aucun mot d'effacement.
- `20261210120100_ge_comptes_evenements.sql` : `compte_corrige` et `enfant_ajoute` dans le CHECK des événements
  (un seul `DROP CONSTRAINT`, la réécriture d'un CHECK ; liste lue dans la contrainte installée, rien de perdu).
- `supabase/tests/scenarios_ge_comptes.sql` (vert) et `concurrence_ge_comptes.sh` (vert : première `fait`, seconde `deja_decide`).

Choix faits là où le contrat se taisait :
- Un compte tuteur ou élève a toujours un foyer (`profiles_household_required`) : la création de foyer du contrat K1 est
  sans objet ; K1/K2 refusent `etat_incompatible` (`sans_foyer`) un compte sans foyer.
- K4b : `factures_mensuelles` est figée (déclencheur `fac_facture_figee`), `household_id` ne se réécrit pas : les factures
  à venir `a_financer` sont annulées (jamais supprimées) et réémises au bon foyer ; celle du mois courant ne bouge pas.
- K4b : `student_profiles.titulaire_profile_id` d'un enfant est toujours nul (CHECK) : rien à réécrire.
- K3 : une année de naissance sans profil d'élève actif est refusée (`parametre_invalide`), jamais devinée ; l'âge de la
  ligne de la demande ne bouge que dans 6 à 17 ans.
- K5 : adulte = année de naissance d'au moins 18 ans en années civiles (limite : pas de jour de naissance) ; rôle non touché.
- Codes ajoutés au contrat : `seance_en_cours`, `rien_a_changer`, `sans_foyer` (état).

Non fait / non prouvé : voir la PR.
