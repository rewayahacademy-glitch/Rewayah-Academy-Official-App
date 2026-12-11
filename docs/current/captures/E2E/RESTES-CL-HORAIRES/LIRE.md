# RESTES-CL-HORAIRES : captures R3 (11/12/2026)

Lots R-07 (restes de CL-SANS-PROF et CY-S2 / CY-E2) et R-08 (les minutes remplacent l'heure pleine).
Captures des vraies pages et feuilles, polices du depot, densite 1, avec des **donnees de demonstration**
(`FauxPlacement`, `FauxCreneaux`, `FauxDemandeEntiere` : noms fictifs). **Aucune n'a ete prise en production ni sur une
base reelle** ; le directeur n'a rien essaye.

Largeurs : 390x844 (telephone) et 1440x900 (ordinateur). Francais, clair.

| Fichier | Ce qu'il montre |
| :--- | :--- |
| `r07b_attente_depassee_fr_{390,1440}.png` | R-07b : la page d'une demande dont l'attente a passe le delai prevu : icone, phrase « Attend depuis plus de 48 heures », sous l'etat. |
| `r07d_1_avant_affecter_fr_{390,1440}.png` | R-07d : la feuille « Affecter un enseignant » avant l'envoi (la phrase d'aide ne dit plus qu'une disponibilite est exigee). |
| `r07d_2_avertissement_fr_{390,1440}.png` | R-07d : apres l'envoi, l'enseignant est affecte, la feuille dit qu'il n'a pas declare l'heure et reste jusqu'a « Fermer ». |
| `r08_1_creneaux_classe_fr_{390,1440}.png` | R-08 : la liste des creneaux d'une classe. |
| `r08_2_modifier_18h30_fr_{390,1440}.png` | R-08 : modifier l'horaire d'une classe existante : le champ d'heure se tape au quart d'heure (18:30). |
| `r08_3_ajouter_20h45_fr_{390,1440}.png` | R-08 : ajouter un creneau a 20:45. |

Non captures : R-07a (la notification poussee ouvre la demande : serveur et adresse, prouve par
`supabase/tests/scenarios_restes_cl.sql` cas A et `test/features/notifications/destination_creneaux_test.dart`), R-07c
(`groupes_admin()` : cas C du scenario), le pilotage par horaire a la minute (cas G du scenario ; carte
`par_horaire_classes.dart` lue avec la minute, test de lecture seulement) et l'apercu « heure de La Mecque » a la minute
(cas H ; la ligne ne s'affiche qu'avec le serveur : sans reponse, aucune phrase, comme avant).

Reproduire : `CAPTURE_DIR=docs/current/captures/E2E/RESTES-CL-HORAIRES flutter test <fichier> --plain-name "RESTES-CL"`
sur `test/features/cl_sans_prof_ecrans_test.dart`, `test/features/admin_demandes_creneaux/demande_creneau_page_test.dart`
et `test/features/admin_groupes/creneau_classe_test.dart`.
