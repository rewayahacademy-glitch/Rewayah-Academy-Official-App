# Page Classes, « En ce moment » : plan (2 janvier 2027)

Accord du directeur, 02/01/2027 : « Oui, construis la page Classes sur ce modèle. Il faut que le système soit
intelligent et sache bien parler et économe. » Avant : « ne reprendre de zéro […] tout doit communiquer ensemble ».
Maquettes (critère de mise en page, noms inventés) : `maquettes-classes-2027-01-02/`, 1 à 5.

## 1. Ce qui existe et reste
| Déjà là | Ce qu'on en fait |
|---|---|
| `features/admin_classes/classes_page.dart` (liste, grille, par horaire) | La grille devient « En ce moment ». Même adresse, `?aff=grille` y mène. |
| `projection_classes.dart` | Lit la même source ; aucun second calcul. |
| `cours_en_direct(p_classe, p_session)` et `private.cours_en_direct_json` | Seule vérité d'un cours. On l'enrichit, on n'en écrit pas une autre. |
| `core/cours_direct`, `features/cours_direct` (carte, gestes, remplacer, phrases) | Réutilisés tels quels par les cartes et l'aperçu. |
| `lister_classes` | On ajoute à chaque ligne les élèves (prénom, 6 au plus) et le prochain cours. |
| Alertes de remplacement (notification et téléphone) | Gardées. Aucune seconde alerte pour le même fait. |

## 2. Économe
Aujourd'hui chaque écran ouvert relit tout toutes les 10 secondes.
1. Table `public.cours_signaux` : une ligne par séance (`session_id` clé, `rang`, `change_le`), aucune donnée de personne.
   Lecture : direction seule (RLS). Ajoutée à la publication temps réel.
2. Déclencheurs APRÈS écriture sur `session_events` (`joined`, `left` seulement), `remplacements_seance`,
   `salle_exclusions`, `seances_reportees` : ils avancent le rang de cette séance. **Un échec du signal n'empêche
   jamais une entrée en salle** (exception avalée, essai obligatoire).
3. L'écran reçoit le signal, attend 1 seconde (les rafales se groupent), relit **ce seul cours** (`p_session`).
4. Ce qui change avec l'heure (début, délai dépassé) : le serveur rend `prochain_changement`, l'écran relit à cet instant.
5. Filet : relecture entière toutes les 60 s, seulement si l'écran est visible ; 10 s si le temps réel est coupé, et
   l'écran le dit. Écran caché : rien.
6. Les minutes restantes se comptent sur l'appareil, avec l'heure du serveur.
7. Aucun service payant, aucune IA appelée : des règles et des phrases écrites.

Mesure exigée avant fusion, 50 cours et 250 élèves sur une base d'essai : nombre de lectures et durée, avant et après.
Première lecture sous 500 ms ; sinon `enseignant_connexion` est lue en une fois pour tous les cours.

## 3. Intelligent : un seul problème par cours, le plus grave
`cours_en_direct_json` rend `probleme` : `{code, rang, depuis, personnes, geste}` ou rien.

| Rang | Code | Quand | Geste proposé |
|---|---|---|---|
| 6 | `eleves_seuls` | cours commencé, au moins un élève, personne pour tenir le cours, délai passé | Remplacer |
| 5 | `enseignant_absent` | commencé, personne, délai passé | Remplacer |
| 4 | `eleve_bloque` | un élève ne peut pas entrer (paiement, compte, exclu) | Régler, selon le motif |
| 3 | `va_et_vient` | une personne entre et sort N fois en M minutes | Écrire |
| 2 | `eleves_absents` | commencé, aucun élève, sans absence annoncée | Écrire à la famille |
| 1 | `depassement` | l'heure de fin est passée, la salle est encore occupée | aucun, information |

- Délais : réglages existants (`remplacement.alerte_direction_minutes`, `salle.sorties.delai_secondes`). Nouveaux
  réglages seulement pour N et M. Rien en dur.
- **Absence annoncée** : jamais un problème.
- **Déjà pris en main** : si un remplaçant est cherché ou désigné, la carte le dit et ne repropose pas le même geste.
- **Cause commune** : si plusieurs salles coupent dans les mêmes deux minutes (seuil en réglage), une seule carte en
  tête le dit : « 6 salles ont coupé en même temps. Le problème vient sans doute du service de visio. »
- **Calme** : un problème apparaît après son délai et disparaît dès qu'il est réglé ; l'ordre des cartes ne saute pas
  quand la gravité est égale (le plus ancien d'abord).
- Qualité du lien : jamais lue ni affichée pour un mineur. Pour lui, seulement ses entrées et sorties.

## 4. Sait parler
Une seule fonction de phrases, `textes_cours.dart`, pour la carte, l'aperçu, la salle et la projection.
- Le fait, puis la conséquence, puis ce qui est déjà en cours. Jamais un code, jamais « incident » ni « anomalie ».
- Des prénoms : « Aya attend seule. », « Aya et Bilal attendent. », « Aya, Bilal et 2 autres attendent. »
- Singulier, pluriel, masculin, féminin justes ; genre inconnu : tournure neutre (« a quitté la salle »).
- On ne dit que ce qu'on sait : « Idris a quitté la salle à 18 h 12 », pas « Idris a un problème de connexion ».
- Titres : « 50 cours en ce moment. 3 ont besoin de vous. » ; « 1 cours en ce moment. Tout se passe bien. » ;
  « Aucun cours en ce moment. Le prochain commence à 21 h. »
- Toute heure porte sa ville. L'arabe et l'anglais sont rédigés, pas traduits.

## 5. Un seul corps
| Fait | Direction | Enseignant | Famille | Remplaçant |
|---|---|---|---|---|
| Enseignant sorti | carte en tête | sa salle l'attend | état du cours déjà prévu | l'alerte existante |
| Direction remplace | la carte le dit | avis existant | nom du remplaçant | son cours |
| Élève bloqué | motif et geste | « ne peut pas entrer », **sans motif d'argent** | le motif, à l'adulte | rien |
| Élève absent prévenu | pointillé, pas d'alerte | absence annoncée | son annonce | absence annoncée |

L'enfant ne lit jamais d'argent. Une visite chez une enseignante garde la règle en place (`regarder_permis`).

## 5 bis. La liste des enseignants dit qui est en classe
Directeur, 02/01/2027 : « devant chaque nom, je peux voir s'il est en classe actuellement ou pas, s'il devrait être en
classe, et voir […] un effet visuel ». N'existe pas aujourd'hui (vérifié : aucune présence dans la liste).

| Situation | Devant le nom | Mots |
|---|---|---|
| Dans la salle | point vert, halo qui respire | « En classe avec Aya et Bilal » |
| Devrait y être | point rouge, fixe | « Attendu en classe depuis 4 min » |
| Sorti pendant le cours | point rouge, fixe | « A quitté la salle à 18 h 12 » |
| Cours dans l'heure | rien | « Cours dans 20 min » |
| Autrement | rien | la ligne d'aujourd'hui, inchangée |

- Même source : `cours_en_direct`, une lecture pour toute la liste, jamais une par enseignant. Même signal.
- Un seul composant du point, dans `lib/core/`, repris par la page Classes, le dossier de l'enseignant et l'équipe.
- Le remplaçant qui tient le cours est « En classe » ; le titulaire remplacé n'est pas « attendu ».
- Un élève dont tout le monde a prévenu de l'absence : l'enseignant n'est pas « attendu ».
- Le halo s'arrête si l'appareil demande moins d'animations ; l'état se lit toujours dans les mots, pas dans la couleur.
- Toucher l'état ouvre l'aperçu du cours. Filtre « En classe (n) ».
- On ne dit que « en classe ». « En ligne dans l'application » n'est pas mesuré : ne pas l'écrire.

## 6. Réglages
Aperçu, « Réglages de la classe » : le composant du lot des réglages (`claude/reglages-ranges`), pas un autre.

## 7. Ordre
1. **Serveur** : `cours_signaux`, `probleme`, `prochain_changement`, élèves et prochain cours dans `lister_classes`.
2. **Écran** : « En ce moment », aperçu, liste. Part de `claude/choisir-plusieurs` et `claude/placer-un-eleve`, qui
   modifient déjà `classes_page.dart` ; « Peuvent être réunies » vient du placement, pas d'un second calcul.
3. Relecture, images à 390, 1280 et 1440, puis mise en ligne hors des heures de cours.

## 8. Accepté quand
- 50 cours tiennent sur un écran de 1440 ; 0, 1, 3 et 60 cours restent lisibles ; prénoms longs et classes de 6 aussi.
- Entrée ou sortie visible en moins de 3 secondes ; un signal en panne ne gêne aucune entrée (essai).
- Un enseignant, une famille, un élève, un contrôleur ne lisent ni `cours_signaux` ni `cours_en_direct` (essai).
- Chargement, vide, erreur, hors ligne, temps réel coupé : chacun a son écran.
- L'ancienne grille et tout code devenu inutile sont retirés dans la même livraison.
- Fini = vu par le directeur pendant un vrai cours.
