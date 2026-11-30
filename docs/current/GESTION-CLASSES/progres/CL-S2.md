# CL-S2 LECTURES : contrat serveur-écrans et progrès (30/11/2026)

Migrations `20261210200000` à `20261210200300` (à installer dans cet ordre), scénarios `supabase/tests/scenarios_cl_s2.sql`
(+ une ligne du scénario `scenarios_ge_personnes.sql` mise à jour : les compteurs de Classes ne sont plus nuls).
Les écrans CL-E1 (barre), CL-E2 (liste), CL-E3 (dossier) se construisent sur ce fichier. Tout est en lecture seule (`STABLE`).

## Ce qui est faux, non prouvé ou bloqué

1. **Aucune installation en production n'a été faite** (règle du lot). Preuve = Postgres nu seulement ; rien n'est « fait » avant la preuve du directeur.
2. **Le moteur inverse est lent à grande échelle.** Mesuré sur 500 classes : environ 250 ms par élève balayé (le cœur recalcule toutes les classes à chaque appel, comme `classes_conseillees` : 300 ms pour un élève). Balayage par défaut : 25 élèves (≈ 6 s à 500 classes), maximum 200. Aujourd'hui (23 classes, 11 élèves sans classe) l'ordre de grandeur est de 10 ms par élève, non mesuré en production. Le vrai correctif est dans le cœur (calculer les classes une fois pour tous les élèves) : lot de performance des moteurs, pas ici.
3. **`lister_classes` et le compteur `aSurveiller` coûtent 150 à 220 ms à 500 classes** (aujourd'hui : 23 classes, non mesuré en production). Le compteur est lu à chaque page de la barre : si la mesure de production dépasse 50 ms, passer `aSurveiller` en cache court ou en compteur calculé à la demande.
4. **`aOuvrir` ne compte pas les propositions prêtes du moteur** `regroupements_conseilles` (trop coûteux pour la barre) : seulement les élèves sans classe qui ont une demande d'horaire envoyée. Les propositions prêtes se lisent dans la page « À ouvrir » (CL-E5).
5. **« Sans enseignant depuis n jours »** = jours depuis la création de la classe (aucune date d'affectation n'est gardée).
6. **La vue « par horaire »** garde la limite du pilotage : les enseignants libres ne tiennent pas compte de la phase de recrutement (`enseignant_recrute`). À corriger dans un lot à part ; la vue ne la corrige pas (parité voulue avec `pilotage_admin_page`).
7. **Les noms des élèves** ne sortent qu'avec `eleves.voir` (choix du lot : la liste des classes n'exige que `classes.voir`). Défaut du catalogue : les collaborateurs ont les deux.
8. **Présence des quatre dernières séances** : décision de la direction (`session_presence_override`), sinon `presente` si un événement `joined` existe, sinon `absente`. Pas d'état « en retard » ici : `public.etat_presence` refuse tout rôle autre que admin et controller, donc un collaborateur.
9. Non fait, hors lot : gestes (CL-S3), écrans, redirections, suppression des anciennes lectures (`classes_admin_page`, `groupes_admin`, `pilotage_admin_page`, `eleves_proposables_classe` ne sont ni retirées ni modifiées).

## Conventions communes

- Capacité exigée : `classes.voir` (direction, et collaborateur par défaut) ; refus = exception `42501` (HTTP 403). `anon` n'a aucun `EXECUTE` (prouvé par `has_function_privilege`). Un enseignant, un tuteur, un élève : `42501`.
- Erreur de paramètre (vue, tri, clé de filtre inconnue, valeur hors bornes, curseur illisible) : exception `22023`. Une classe inconnue rend `null` (pas d'exception).
- Curseur : texte opaque, `null` pour la première page ; tri stable (clé, identifiant) ; la pagination est par clé, jamais par décalage. Réponse : `suivant` (curseur ou `null`), `total` (lignes de la vue après recherche et filtres), `taille` (1 à 100, défaut 50).
- Sous `public.agent_identite_masquee()`, les noms (enseignant, élève) sont `null`.
- Les heures sont celles de la classe avec son fuseau IANA : l'écran convertit (heure de la personne qui regarde, heure de La Mecque), saisons comprises.

## `public.lister_classes(p_vue, p_recherche, p_filtre, p_tri, p_curseur, p_taille) -> jsonb`

`p_vue text DEFAULT 'ouvertes'` : `ouvertes` (phase différente de `fermee`), `sans_enseignant`, `places_libres` (ouverte et effectif < capacité), `sous_minimum` (signal `sous_minimum`), `a_surveiller`, `par_horaire`, `fermees`, `toutes`.
`p_recherche text DEFAULT NULL` : nom, numéro (« 3 » ou « n 3 »), prénom, nom ou titre de l'enseignant ; normalisée (sans accents, minuscules) ; moins de 2 signes : ignorée. Ignorée dans la vue `par_horaire`.
`p_filtre jsonb DEFAULT '{}'` : clés permises `type` (`enfant`, `adulte`), `genre` (`hommes`, `femmes`, `mixte`, `indetermine`), `langue` (code), `jour` (1 à 7, un créneau secondaire compte), `heure` (0 à 23), `fuseau`, `enseignant` (uuid), `etape` (uuid), `remplissage` (`pleine`, `avec_places`), `signal` (vue `par_horaire` seulement : `penurie`, `sous_minimum`, `attente_enseignant`). Toute autre clé : `22023`. Dans `par_horaire` seuls `type`, `jour`, `heure`, `fuseau`, `signal` agissent.
`p_tri text DEFAULT 'nom'` : `nom`, `horaire` (premier créneau), `creation` (la plus ancienne d'abord).
`p_taille integer DEFAULT 50` : borné 1 à 100.

Réponse (vues autres que `par_horaire`) :

```json
{ "vue": "ouvertes", "total": 23, "suivant": "<curseur|null>", "taille": 50,
  "lignes": [ <ligne de classe> ],
  "compteurs": { "ouvertes": 4, "sansEnseignant": 0, "placesLibres": 3, "sousMinimum": 4, "aSurveiller": 4, "fermees": 19, "toutes": 23 },
  "facettes": { "jours": [1,3], "heures": [18], "fuseaux": ["Europe/Paris"], "genres": ["femmes"],
                "langues": [{"code":"francais","nom":"Français"}], "enseignants": [{"id":"…","libelle":"Prénom Nom"}] } }
```

`compteurs` est calculé sur la recherche et les filtres, quelle que soit la vue (l'écran écrit les compteurs des onglets). `facettes` vient de toutes les classes (valeurs des menus du panneau de filtres).

**Ligne de classe** (la même dans la liste, le dossier et le moteur inverse) :

```json
{ "id": "uuid", "libelle": "…", "numero": 1,
  "phase": "sans_enseignant|pas_encore_commencee|active|en_pause|fermee",
  "signaux": ["places_libres", "sous_minimum", "etape_a_poser"], "aSurveiller": true,
  "type": "enfant|adulte", "genre": "hommes|femmes|indetermine|mixte", "mixte": false,
  "langue": {"code":"francais","nom":"Français"} | null, "niveau": "lecture_lente" | null,
  "etape": {"id":"uuid","nom":"…"} | null,
  "effectif": 2, "capacite": 5, "places": 3, "fuseau": "Europe/Paris",
  "creneaux": [{"jour":1,"heure":18,"duree":60}],
  "enseignant": {"id":"uuid","prenom":"…","nom":"…","titre":"…"|null,"photo":false} | null,
  "mesures": {"seancesAReprogrammer":0,"choixFamilles":0,"horaireNeConvientPas":0,"elevesSansEtape":2,"joursSansEnseignant":null},
  "creeLe": "…", "finLe": null, "motifFin": null }
```

Réponse de la vue `par_horaire` (parité avec `pilotage_admin_page`, prouvée ligne à ligne) :

```json
{ "vue": "par_horaire", "total": 84, "suivant": "…", "taille": 50,
  "lignes": [ { "id": "enfant|1|18|Europe/Paris", "jour": 1, "heure": 18, "fuseau": "Europe/Paris", "type": "enfant",
                "classes": 3, "effectif": 7, "capacite": 15, "classesSousMinimum": 1, "classesSansEnseignant": 2,
                "demandesEnAttente": 1, "penurie": true,
                "parGenre": [ {"genre":"hommes","libres":0,"manquants":0}, {"genre":"femmes","libres":1,"manquants":1} ] } ],
  "resume": { "classes":0, "classesSansEnseignant":0, "classesSousMinimum":0, "demandesEnAttente":0, "enseignantsLibres":0, "enseignantsManquants":0 },
  "compteurs": { "penurie":0, "sousMinimum":0, "sansEnseignant":0 } }
```

Ordre : pénurie d'abord, puis le plus d'enseignants manquants, puis le plus de classes sans enseignant, puis jour et heure. `resume` porte sur les lignes de la vue filtrée.

## Phase et signaux (§2.1, §2.2 de l'étude)

**Phase** (une valeur ; priorité Fermée, En pause, Sans enseignant, Pas encore commencée, Active) : `fermee` (`ended_at`), `en_pause` (une fermeture du calendrier publiée vise la classe aujourd'hui : `private.jour_ferme_pour_classe`), `sans_enseignant` (état `en_attente_enseignant` ou aucun titulaire), `pas_encore_commencee` (aucune séance tenue), `active`. « À ouvrir » n'est pas une phase de classe (ce n'est pas une ligne de `groupes`).

**Signaux** (plusieurs à la fois ; vide pour une classe fermée). `aSurveiller` = au moins un signal hors information. Gestes suggérés = ce que l'étude §4.3 place à côté du signal (CL-S3 les fournit).

| Code | Vrai quand | Information seulement | Geste (étude §4.3) |
| :--- | :--- | :-: | :--- |
| `pleine` | effectif ≥ capacité | oui | Placer ailleurs, voir les classes de même horaire |
| `places_libres` | effectif < capacité (le nombre est dans `places`) | oui | Placer un élève |
| `vide` | aucun élève | non | Placer un élève |
| `sous_minimum` | effectif < `groupe.minimum_lancement` (y compris classe vide) | non | Voir les classes de même horaire |
| `sans_enseignant` | phase `sans_enseignant` (`mesures.joursSansEnseignant`) | non | Changer d'enseignant (moteur `enseignants_conseilles`) |
| `enseignant_absent_aujourdhui` | séance du jour `teacher_absent` sans `remplacement_pris` | non | Désigner un remplaçant |
| `seances_a_reprogrammer` | `seances_reportees` sans nouvelle date (`mesures.seancesAReprogrammer`) | non | Fixer les dates |
| `genre_a_regler` | classe non vide, genre indéterminé, non mixte | non | Régler le genre |
| `premier_eleve_fixera_genre` | classe vide, genre non réglé | oui | — |
| `mixte_enfants_ferme` | classe d'enfants mixte, réglage `classes.mixite_enfants` éteint | non | Régler la mixité |
| `langue_a_poser` | aucune langue de cours | non | Poser la langue |
| `etape_a_poser` | aucune étape posée sur la classe | non | Poser l'étape |
| `eleves_sans_etape` | au moins un élève sans étape (`mesures.elevesSansEtape`) | non | Dater l'entrée d'étape |
| `choix_familles_attente` | demandes `source = 'classe'` envoyées visant la classe (`mesures.choixFamilles`) | non | Placer |
| `horaire_ne_convient_pas` | signalements `horaire_insatisfait` en attente d'élèves de la classe | non | Changer de classe (CL-S3) |
| `enseignant_non_recrute` | le titulaire a une candidature pas encore confirmée (`private.enseignant_recrute`) ; jamais pour un compte importé sans candidature | non | Changer d'enseignant |

Jamais dans un signal : argent d'une famille, motif d'absence, signalement sur un enfant, note interne.

## `public.dossier_classe(p_classe uuid) -> jsonb`

Une seule lecture ; `null` si la classe n'existe pas. Capacité `classes.voir`.

```json
{ "classe": <ligne de classe>,
  "eleves": [ { "id":"uuid", "prenom":"…|null", "nom":"…|null", "matricule":"…", "photo":true, "type":"enfant|adulte",
                "phase":"en_classe|suspendu|en_pause|…", "signaux":["…"], "entreLe":"…",
                "famille": {"id":"uuid","nom":"…|null","membres":2,"couleur":…} | null,
                "etape": {"id":"uuid","nom":"…","entreLe":"…"} | null,
                "presences": [ {"seance":"uuid","etat":"presente|absente|<décision de la direction>"} ] } ],
  "enseignant": { "id":"uuid","prenom":"…","nom":"…","titre":"…","photo":true,"recrute":true,
                  "classes":1,"classesMax":6,"prochaineSeance":"…",
                  "remplacements":[{"seance":"uuid","evenement":"absence_declaree|remplacement_pris","le":"…","remplacant":"Prénom N.|null"}] } | null,
  "seances": { "aReprogrammer":[{"id","seance","debut","fin","motif","creeLe"}],
               "aVenir":[{"id","debut","fin","etat","remplace":false,"fermee":false}],
               "passees":[{"id","debut","fin","etat","motifAnnulation","presents":1,"remplace":false}] },
  "demandes": { "choixFamilles":[{"eleve":"uuid","prenom":"…|null","creeLe":"…"}], "horaireNeConvientPas": 0 },
  "reglages": { "capacite":5,"nom":"…","genre":"femmes|null","mixte":false,"langue":"…|null","niveau":"…|null",
                "etape":"uuid|null","nomBanque":12,"offre":"uuid|null","observationSource":"academie" },
  "journal": { "gestes":[{"id","le","geste","par","parAgent","cible","cibleType","cibleId","issue","code","motif"}],
               "mouvements":[{"id","nature","source","cible","eleve","nombre","le","par"}] },
  "droits": { "placer":true, "transferer":true, "gerer":true, "voirEleves":true },
  "calculeLe": "…" }
```

Bornes : `aVenir` = 28 jours, 40 séances ; `passees` = 20 ; `journal.gestes` = 20 ; `mouvements` = 20 ; `remplacements` = 10 ; `presences` = les 4 dernières séances tenues (de la plus récente à la plus ancienne). La suite du journal : `journal_gestes('classe', id, curseur)`. Sans `eleves.voir`, `prenom`, `nom` et `famille.nom` sont `null` (le reste sort). `droits` sert à afficher ou masquer les boutons (« un widget lit une capacité »).

## `public.compteurs_gestion_eleves() -> jsonb` (retouche par ancrage)

`classes` n'est plus `{aOuvrir: null, seancesReportees: null}` : `{ aOuvrir, seancesReportees, remplacementsNonPourvus, aSurveiller, creneauxBrouillon }` (entiers). `null` seulement sans `classes.voir`. Barre (étude §4.1) : Classes = `aSurveiller` ; À ouvrir = `aOuvrir` (limite 4 ci-dessus) ; Séances = `seancesReportees` + `remplacementsNonPourvus` ; Créneaux vitrine = `creneauxBrouillon`. `seancesReportees` est égal à la longueur de `lister_seances_reportees()` (prouvé).

## `public.eleves_conseilles_classe(p_classe uuid, p_options jsonb DEFAULT '{}', p_curseur text DEFAULT NULL, p_taille integer DEFAULT 20) -> jsonb`

« Quels élèves sans classe pour cette classe ? » Capacité `classes.voir`. Pour chaque élève de l'effectif officiel en phase `accepte_sans_classe` et de même public que la classe (adulte ou enfant), du plus ancien au plus récent, il appelle le cœur `private.moteur_classer(élève, mode 'placement')` et garde la ligne de cette classe. Aucune règle nouvelle ; parité prouvée avec `classes_conseillees(élève)` : bande, score, complétude, blocages, réserves, raisons et prérequis identiques.
`p_options` : `balayage` (1 à 200, défaut 25), `bandes` (liste parmi `conseille`, `possible`, `ne_convient_pas` ; défaut toutes). Autre clé : `22023`. `p_taille` 1 à 50. Curseur périmé (réglage changé entre deux pages) : exception `P0001` « MoteurCurseurPerime ». Classe inconnue ou fermée : `null`.

```json
{ "moteur": {"nom":"eleves_conseilles_classe","version":"…","reglages":"…","calcule_le":"…","jour_academie":"…","mode":"placement"},
  "classe": {"id","libelle","type","genre","mixte","effectif","capacite","places","phase"},
  "meta": {"balayes":3,"sansClasse":11,"ecartesParPublic":2,"tronque":false,"conseilles":2,
           "compte":{"conseille":2,"possible":1,"ne_convient_pas":0,"total":3}},
  "lignes": [ { "eleve":{"id","prenom":"…|null","nom":"…|null","matricule","photo","genre","type","tranche","langue","niveau","demandeLe"},
                "bande":"conseille|possible|ne_convient_pas", "score":0.9792, "completude":1,
                "blocages":[{"code":"GENRE_INCOMPATIBLE","valeurs":{}}], "reserves":[{"code":"HORAIRE_SANS_RAPPORT"}],
                "raisons":[…], "prerequis":[{"code":"PHOTO_ENFANT_MANQUANTE"}], "placementPossible":false, "rang":1 } ],
  "page": {"taille":20,"fin":true,"curseur_suivant":null} }
```

Ordre entre élèves (seul choix du lot) : bande, puis nombre de blocages pour « ne convient pas », puis score décroissant, puis ancienneté de la demande. `tronque` vrai quand des élèves sans classe n'ont pas été balayés. Les apprenants d'une demande pas encore acceptée ne sont jamais proposés. « Placer » appelle le geste existant `placer_eleve` (qui refuse ce que `placementPossible` dit faux).

## Fichiers

- `supabase/migrations/20261210200000_cl_s2_phase_signaux.sql` : `private.cl_etat(date, uuid[])` (une requête d'ensemble), `private.cl_phase(uuid, date)`, `private.cl_signaux(uuid, date)`.
- `supabase/migrations/20261210200100_cl_s2_lectures.sql` : `private.cl_creneaux_de`, `private.cl_lignes_json`, `private.cl_par_horaire`, `public.lister_classes`, `public.dossier_classe`.
- `supabase/migrations/20261210200200_cl_s2_compteurs.sql` : retouche de `public.compteurs_gestion_eleves()` par ancrage (la fonction garde ses droits).
- `supabase/migrations/20261210200300_cl_s2_moteur_inverse.sql` : `public.eleves_conseilles_classe`.
- `supabase/tests/scenarios_cl_s2.sql` ; `supabase/tests/scenarios_ge_personnes.sql` (une assertion des compteurs mise à jour).

## Suivi (30/11/2026)

- [x] Phase et signaux (une fonction privée chacune, lues par toutes les lectures) : prouvés par les scénarios A.
- [x] `lister_classes` à curseur : recherche, filtres, vues, `par_horaire` (parité avec `pilotage_admin_page`) : scénarios B, C, D.
- [x] `dossier_classe` (une lecture) : scénario E.
- [x] Compteurs de la barre (les `NULL` de Classes remplis) : scénario F.
- [x] Moteur inverse `eleves_conseilles_classe` (parité avec le cœur) : scénario G.
- [x] Contrat écrit (ce fichier).
- [ ] Installation en production : à faire par le pilote, hors de ce lot. Mesures de production : à faire après installation.
- [ ] Performance du moteur inverse à grande échelle (point 2 ci-dessus) : lot de performance des moteurs.
