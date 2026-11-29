# Progrès V1-S-PERSONNES (29/11/2026)

Branche `claude/student-management-redesign-c8uhaq-s-personnes`. Plage `20261210130000` à `20261210139999` : un seul
fichier, `20261210130000_ge_personnes.sql`.

## Fait (prouvé en local sur Postgres nu, 29/11 00 h 30 UTC)
- Définitions privées : `ge_jour`, `ge_titulaire_du_foyer`, `ge_foyer_accepte`, `ge_eleves_base`, `ge_est_officiel`,
  `ge_phase`, `ge_signaux`, `ge_en_retard`, `ge_etat_famille`, aides d'affichage. Versions par ensemble pour les listes :
  `ge_eleves_phases`, `ge_signalees`, `ge_familles_etats` (le scénario prouve qu'elles disent la même chose que les
  définitions par élève et par famille).
- Lectures publiques (STABLE) : `lister_arrivees`, `lister_eleves`, `lister_familles`, `lire_famille`,
  `compteurs_gestion_eleves`, `journal_gestes`, `dossier_eleve` ; 7 lignes dans `private.gestes_catalogue`.
- Retouches par ancrage (ancres uniques, relues contre la production : md5 identiques) : garde et contact de
  `fiche_eleve_direction`, garde de `whatsapp_famille_direction`, commentaire OBSOLETE de `lister_demandes_admission`.
- Scénarios `supabase/tests/scenarios_ge_personnes.sql` ; mesure `supabase/tests/mesure_ge_personnes.sql`.

## Écarts et choix à connaître
- Le socle n'existait pas : essais contre une copie provisoire non commitée. À rejouer contre le vrai socle.
- `ge_en_retard` : raccourci équivalent à `fac_etat_paiement = 'en_retard'` (lancé seulement s'il y a une suspension ou une
  facture à financer). Le scénario compare les deux ; à revoir si PAIEMENT ajoute un cas de retard.
- Choix non fixés par le contrat : `famille.nom` = prénom et nom du titulaire ; `aSuivre` = élèves non partis avec au moins
  un signal ; `entreLe` = création de la fiche d'élève ; élève d'une famille non acceptée : phase `null` dans `lire_famille`.
- `lire_famille` écrit une ligne d'audit (`famille_contact_lu`) dans une fonction STABLE : ne pas l'appeler en GET (lecture
  seule) ; `.rpc()` de supabase-js est en POST.
- Pas de tri « entrée » sur une date d'acceptation (inexistante) : voir `entreLe`.

## Reste / bloqué
- Rejeu contre le vrai socle et la ligne de `ci.yml` pour `scenarios_ge_personnes.sql` (le pilote, `.github/` interdit).
- Aucune installation en production.
