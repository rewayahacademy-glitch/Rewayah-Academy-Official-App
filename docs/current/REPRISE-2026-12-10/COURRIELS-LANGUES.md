# Courriels : une langue, un modèle écrit (lot R-09, 11/12/2026)

> **Suite, le même jour (lot COURRIELS-SANS-GOOGLE, directeur, 11/12/2026 : « Pour les emails, on doit désactiver
> Google Traduction parce que ça coûte trop cher ») :** les 22 modèles manquants sont écrits en espagnol et en
> portugais, et les messages libres ne sont plus traduits (ils partent dans leur langue d'écriture, cadre dans la
> langue du destinataire). Ce qui suit décrit l'état d'avant. État à jour : `docs/current/COURRIELS/MODELES-2026-12-11.md`.

Le directeur a demandé le 04/12 d'arrêter Google Traduction, et ordonné le 11/12 de finir tous les lots.
Ce document dit ce qui est fait, ce qui reste, et ce qui n'est **pas** touché.

## Ce qui est faux ou non prouvé

- Rien n'est prouvé en production : le code est sur la branche `claude/courriels-sans-traduction`, non fusionnée,
  aucun courriel réel n'a été envoyé avec ce changement.
- Le relevé du 04/12 (70 / 69 / 55 / 48) ne se retrouve pas dans le code de `main` au 11/12 : le décompte réel est
  fr 63, ar 62, en 48, es 41, pt 41 (clés de `modeles`, `message_libre` et `nouvelles` comprises ; le relevé
  comptait sans doute aussi les clés de textes fixes). Les écarts, eux, étaient justes : 15 modèles manquaient en
  anglais, 1 en arabe. Les quatre « refus_* » ne sont pas des modèles mais des clés de données de
  `admission_refusee`, déjà écrites (table `REFUS_ADMISSION`, ajoutée aussi en anglais).
- **Espagnol et portugais : aucun modèle écrit dans ce lot.** Ils restent à 41 des 63 modèles du français, et
  les 22 autres partent en anglais (repli explicite, voir plus bas). C'est la consigne de repli du lot ; l'écriture
  de ces 44 textes (22 par langue) est une suite possible, à valider mot à mot.
- La CI ne lance pas les tests Deno des courriels (`.github/workflows/ci.yml` n'exécute que `_shared/r2/` et
  `creer-profil-enfant/`). Ils ont été lancés à la main (`deno test --allow-read supabase/functions/_shared/courriel/
  supabase/functions/_shared/annonces/`). Sur `main`, 3 tests échouaient déjà ; après ce lot, 1 échoue encore :
  « UX-030 : les villes des fuseaux » (la table de villes du serveur s'écarte de celle de l'application), sans lien
  avec ce lot. Ajouter ce dossier à la CI demande de modifier `.github/`, interdit ici : à faire par le pilote.

## Inventaire des modèles par langue (avant / après)

Registre : `supabase/functions/_shared/courriel/modeles_<langue>.ts` ; la référence est `modeles_fr.ts`
(`MODELES`).

| Langue | Avant | Écrits dans ce lot | Après | Manque |
| :--- | ---: | ---: | ---: | :--- |
| fr | 63 | 0 | 63 | rien |
| en | 48 | 15 | 63 | rien |
| ar | 62 | 1 | 63 | rien |
| es | 41 | 0 | 41 | 22 (repli anglais) |
| pt | 41 | 0 | 41 | 22 (repli anglais) |

(Décompte des clés de `modeles`, dont `message_libre` et `nouvelles`, qui existent dans chaque langue.)

Modèles ajoutés en anglais (15) : `admission_precisions`, `admission_recue`, `admission_refusee`, `attente_candidat`,
`compte_enseignant_valide`, `coordonnees_versement_changees`, `coordonnees_versement_validees`,
`entretien_a_replanifier`, `entretien_rappel`, `entretien_rappel_direction`, `entretien_reserve`, `entretien_tenu`,
`invitation_associe`, `invitation_famille_importee`, `message_candidat_recu`.
Modèle ajouté en arabe (1) : `invitation_associe`.

Les 22 modèles absents en espagnol et en portugais (identiques dans les deux) : `admission_acceptee`,
`admission_precisions`, `admission_recue`, `admission_refusee`, `admission_reprise`, `attente_candidat`,
`compte_enseignant_valide`, `coordonnees_versement_changees`, `coordonnees_versement_validees`,
`entretien_a_replanifier`, `entretien_creneau_ouvert`, `entretien_rappel`, `entretien_rappel_direction`,
`entretien_reserve`, `entretien_tenu`, `horaire_ouvert`, `invitation_associe`, `invitation_candidat_importe`,
`invitation_enseignant`, `invitation_famille_importee`, `message_candidat_recu`, `retenu_entretien`.

Les nouveaux textes anglais et arabe suivent le sens du français, mêmes variables, mêmes liens, mêmes boutons,
vocabulaire de `mots-rewayah`. Ils sont **à relire par le directeur** (propositions, comme tout texte non validé).

## Ce qui change dans le code

1. `_shared/courriel/modeles.ts` (`rendre`) : un courriel à modèle prend la langue du destinataire, sinon
   **l'anglais, puis le français**. `traduireDepuis` n'est plus jamais posé pour lui. Le texte, la raison, le
   libellé de désinscription, la langue et le sens d'écriture suivent la langue réellement rendue.
2. `courriels-envoi/index.ts` : l'appel à `traduireContenu` ne s'applique plus qu'aux messages libres.
3. `_shared/courriel/modeles_fr.ts` : la liste `TRADUITS_A_L_ENVOI` est supprimée (plus rien n'est « traduit à
   l'envoi »).
4. Tests : `modeles_parite_test.ts` (nouveau) vérifie que chaque modèle existe en fr, en et ar, avec les mêmes
   variables lues (cles de donnees), les mêmes liens et les mêmes blocs que le français, et que le repli d'une
   langue sans modèle est l'anglais sans traduction. Les tests de `courriel_test.ts` et `guide_candidat_test.ts`
   qui attendaient une traduction ont été mis à jour.

## Deux cas qui gardent leur traduction (décision en attente)

Google Traduction n'est **pas** retiré de ces deux cas, faute de décision du directeur :

- **Annonces** (`_shared/annonces/traduire_annonces.ts`) : la décision du 21/11/2026
  (`DECISION-ANNONCES-NOTIFS-2026-11-21.md`, règle 6) demande une traduction automatique à l'envoi, vers fr, en et
  ar. Elle prévaut tant que le directeur ne la change pas. Retirer cet appel veut dire que la direction écrit
  chaque annonce en trois langues.
- **Messages libres de la direction** (`message_libre`, `nouvelles`) : ce sont des textes écrits par une personne,
  sans modèle ; il n'existe pas de « modèle manquant » à écrire. Ils partent de leur langue d'écriture, traduits
  seulement si elle diffère de celle du destinataire. Même question au directeur : la direction écrit-elle chaque
  langue, ou garde-t-on une traduction pour ces messages ?

Question à poser au directeur : pour les annonces et les messages libres, on garde Google, on écrit chaque
langue à la main, ou on choisit un autre traducteur ?

## Ce qui n'est pas touché

- La clé `GOOGLE_TRADUCTION_CLE` reste en place : les annonces et les messages libres s'en servent encore. Aucun
  secret n'est modifié. La retirer sera possible seulement quand la question ci-dessus aura une réponse.
- R-10 (sujets des courriels de Supabase Auth par langue, `docs/current/COURRIELS/SUPABASE-AUTH-A-COLLER.md`) : geste du directeur,
  non vérifié en production, non traité ici.
- Déploiement de la fonction `courriels-envoi` : fait par le workflow à la fusion.
