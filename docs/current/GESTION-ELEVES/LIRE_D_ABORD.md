# GESTION DES ÉLÈVES : refonte (directeur, 28/11/2026) — LIRE D'ABORD

**Statut au 28/11/2026 (soir) : le directeur a demandé l'étude en amont avant toute maquette. Lire d'abord
`ETUDE-DOMAINE.md` (famille, états, 33 situations, paiement, barre latérale, ordre des chantiers, 28 décisions
avec recommandation), relue par Fable. Les maquettes du 28/11 sont suspendues. Aucun chantier ne démarre avant
les réponses datées du directeur au §11 de l'étude, sauf CORRECTIF-FRATRIE sur son feu vert.**

## La demande (directeur, 28/11/2026, vidéo en production, téléphone, arabe)

> « C'est un cercle à l'infini […] je tourne en rond sans pouvoir faire ce que je veux. » « Quelqu'un qui
> n'est pas encore accepté dans l'académie ne doit pas être dans une liste officielle. Il doit être sur une
> liste isolée. » « Quand j'accepte quelqu'un, il doit rejoindre la liste des vrais élèves […] je dois voir le
> nom de la classe, ouvrir cette classe, et surtout affecter cet élève à une classe. » « Je n'aime pas des
> fenêtres qui s'ouvrent partout, l'une au-dessus de l'autre. » « Il y a des pages qui se bousculent, parfois
> 2 ou 3 versions d'une seule page : il ne faut pas faire la même chose ici. » « Ensuite on fera de même pour
> les autres personnels. »

Défauts vus dans la vidéo : la page « Personnes » mélange élèves, familles, 701 candidats enseignants et
l'équipe, distingués par des pilules ; la boucle ligne → feuille du bas → « Ouvrir la fiche » → page → retour ;
aucun élève n'a de classe et rien ne permet d'en affecter une depuis le dossier ; adresse technique
`eleve-…@eleves…` affichée comme un courriel ; « Actif » à côté de « Paiement dû ».

## Le principe commun aux trois maquettes

- **Arrivées** (hors effectif officiel) : Demandes reçues, À compléter, Invités, Inscriptions interrompues,
  Refusés.
- **Élèves** (effectif officiel) : Sans classe, En classe, En pause, Partis.
- **Classes**, à un clic.
- On passe des Arrivées aux Élèves par le seul geste « Accepter » (ou « Accepter et placer »).
- Le dossier se lit en entier sans aucune fenêtre par-dessus ; au téléphone, en page entière avec retour au
  même endroit de la liste.

Maquettes cliquables : `maquettes/gestion-eleves.html` (publiée pour le directeur comme page privée).
A = trois volets comme la messagerie ; B = liste pleine page puis dossier à sa place ; C = bureau de tri
(un dossier à la fois) et bureau de placement (élèves sans classe face aux classes).

## Sources à lire, et seulement elles

| Sujet | Source |
| :--- | :--- |
| Admission, quatre gestes, refus annulable 7 jours, mot « Demandes » | `docs/current/DECISION-ADMISSION-2026-10-27.md` |
| Listes : lignes visibles, filtres, menus, sélection | `docs/current/DECISION-LISTES-2026-10-23.md` (alerte en tête) |
| Une seule barre de défilement | `docs/current/DECISION-DEFILEMENT-2026-11-01.md` |
| Page d'ordinateur (B4 à B10, `EspaceTravailAdaptatif`) | `docs/current/DEFINITION-PAGE-ORDINATEUR-2026-11-06.md` |
| Défauts de la page Personnes | `docs/current/PARCOURS-ENSEIGNANT/RESTE-A-FAIRE.md` §0 bis et §3 |
| Classes, regroupement, « Créer la classe » | `docs/current/DECISION-OFFRES-GROUPES-2026-10-09.md` |
| Problèmes déjà vus sur le terrain | `docs/current/RETOURS-TERRAIN-INSCRIPTIONS.md` (R1, R9, R14 à R16, R26, R31, R45) |
| Vocabulaire | `.claude/skills/mots-rewayah` (« classe » jamais « groupe », « la direction », « Demandes ») |
| Agents, zones, PR | `docs/current/DECISION-QUATRE-AGENTS-2026-11-02.md` |

## Ce qui existe déjà et qu'on réutilise (relevé du 28/11/2026)

- Serveur : `accepter_admission` (crée les profils élèves), `refuser_admission`, `annuler_refus_admission`,
  `demander_precisions_admission`, `contacter_admission`, `lister_demandes_admission` ;
  `whatsapp_famille_direction` + `lib/core/admin/whatsapp_direction.dart` ; `ajouter_eleve_groupe`
  (règle des frères et sœurs), `transferer_eleve`, `fusionner_classes`, `creer_classe_depuis_regroupement` ;
  `fiche_eleve_direction` ; `comptes_admin_page` (installée, non utilisée).
- Écran : `lib/core/widgets/espace_travail_adaptatif.dart` (volets), composants de liste de `lib/core/widgets/`,
  `features/admin_personnes/fiche_eleve_direction_page.dart`, `section_paiement_fiche.dart`,
  `features/admin_admissions/reponses_admission.dart`, `ligne_whatsapp_direction.dart`.

## Doublons à faire disparaître (une page par fonction, GE-6, sur accord du directeur)

`/admin/personnes/comptes` (`admin_comptes/comptes_page.dart`), `/admin/personnes/demandes`
(`admin_admissions/admissions_page.dart`), onglets Élèves et Familles de `/admin/personnes`
(`admin_personnes/personnes_page.dart`), feuille `admin_comptes/apercu_compte.dart` pour les élèves. Chaque
ancienne adresse redirige vers la nouvelle page dans le lot qui la remplace ; la suppression des fichiers
attend la liste précise validée par le directeur.

## Règles propres à ce chantier

1. Une ligne de `SUIVI.md` n'est cochée qu'avec sa preuve (numéro de PR, capture, chiffre mesuré, date).
2. Un lot n'est « fini » qu'avec ses huit cases ; « fait » = essayé par le directeur en production.
3. Aucune page nouvelle à côté d'une ancienne : le lot qui livre redirige l'ancienne adresse.
4. Mesure obligatoire des lignes visibles à 1280, 1366 et 1440 (au moins 10 à 1440 × 900), et téléphone 390.
5. Aucune fenêtre par-dessus pour lire un dossier ; pas de feuille du bas au-dessus de 840 px.
6. Le dépôt est public : aucun nom réel d'élève ou de famille dans les documents, captures ou tests.
