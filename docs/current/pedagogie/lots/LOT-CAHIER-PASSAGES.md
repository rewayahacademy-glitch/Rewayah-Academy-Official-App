# Le cahier par élève : le contrat du serveur (étape 1, 25/12/2026)

Demande n° 1 du directeur, maquette validée le 25/12/2026. Migrations `20261226399800` à `399860`. Essais :
`supabase/tests/scenarios_cahier_par_eleve.sql`.

## Le passage

```json
{"support": "<library_resource.id>", "edition": 3, "debut": {"ou": "L1", "rang": 3}, "fin": {"ou": "L2", "rang": 6}}
```

| Support | `ou` | `rang` | `edition` |
| :--- | :--- | :--- | :--- |
| Coran, « Juz 'Amma en grands mots » (famille `coran`) | sourate, « 1 » à « 114 » | verset | absente |
| Nos livres (familles `lire`, `ablutions`, `priere`, `invocations`) | leçon, geste ou parole | ligne | obligatoire |
| Document | absent | page, à partir de 1 | absente |
| Audio, vidéo | absent | seconde, à partir de 0 | absente |

- Un champ vide peut manquer dans une réponse du serveur : absent et `null` se lisent pareil.
- Un passage enregistré a toujours ses deux bornes. Une proposition peut n'avoir qu'un début, ou que le support.
- Le Coran se vérifie sur les versets déjà en base. Un livre se vérifie sur `passage_reperes` (famille, édition, ordre, `ou`,
  nombre de rangs), remplie par `399845` depuis `tool/reperes_des_livres.csv`, la même table que l'application.
- Une édition publiée ne se modifie jamais ; une nouvelle s'ajoute.

## Les fonctions

| Fonction | Qui | Ce qu'elle rend |
| :--- | :--- | :--- |
| `cahier_lire(séance)` | l'enseignant de la séance (remplaçant compris), la direction | le point, et par élève : `passages`, `remarques`, `dernier`, `propose` ; `passage_classe` |
| `cahier_envoyer(séance, envoi, …)` | l'enseignant de la séance | le cahier relu |
| `lecon_du_jour(élève)` | l'élève à tout âge, sa famille, l'enseignant, la direction | la dernière leçon ; `a_rattraper` pour un absent. L'enfant de 6 à 9 ans, avec son compte, ne reçoit ni `reponse` ni `remarques` ; son tuteur, oui |
| `historique_seances_eleve` et `historique_du_mois` (le calendrier) | comme avant (jamais l'enfant de 6 à 9 ans) | en plus, sur chaque cours : `passages`, `remarques`, `a_rattraper` ; écrits une fois, dans `private.historique_lignes` |
| `lecon_revisee(séance, élève, vrai ou faux)` | l'élève ; sa famille, seulement pour un cours manqué | « J'ai révisé », « J'ai rattrapé ce cours » : la leçon relue, avec `revisee_le` ; « faux » : la personne annule |
| `seance_eleves_a_savoir` | comme avant | en plus : `arret` |

`cahier_envoyer` : `p_envoi` est tiré une fois par l'application et repris à chaque nouvel essai. Un élève absent de
`p_passages` garde les siens ; une liste vide les retire (rien n'est effacé en base). Six passages au plus par élève.

Refus nouveaux : `point_seance_deja_envoye` (un autre appareil l'a envoyé), `cahier_passage_invalide`,
`cahier_remarque_inconnue`, `cahier_trop_de_passages`, `cahier_envoi_inconnu`. Ceux du point restent.

## Décidé en écrivant (à relire par le pilote)

- L'élève présent moins de la moitié du cours n'est pas au point (règle existante) : il reçoit la leçon de la classe, comme
  un absent. Un élève arrivé en retard mais présent la moitié du cours a sa carte.
- **Leçon ou révision** (pilote, 25/12/2026) : un passage est une leçon ; `"revision": true`, à côté du passage, dit le
  contraire. Rien d'autre ne les distingue. Seule la leçon dit où l'élève et la classe se sont arrêtés, ce qui est proposé
  la fois d'après, et ce que l'absent rattrape. « Même passage pour toute la classe » copie aussi ce mot.
- La page d'arrêt de la classe : une voix par élève, la page où finit sa leçon dans le Coran (ses morceaux qui se suivent
  comptent ensemble ; un document placé avant n'empêche rien), telle qu'elle est gardée une fois l'envoi écrit : corriger un
  élève ne déplace pas les autres. La page la plus fréquente ; à égalité, la plus loin. Aucune leçon dans le Coran : pas de
  page, sauf celle écrite à la main.
- **La page est celle que la classe voit** (pilote, 25/12/2026) : `verset.page_numero` se trompe d'une page pour 56 versets : 43 trop tôt
  (94:8 : 596 en base, 597 à l'écran), 13 trop tard (5:77, 5:83, 5:90, 55:17…). Le cahier ne le lit plus : `private.coran_page`, `coran_premier_verset`, `coran_dernier_verset`
  (`399805`), tirés des fichiers de la page affichée. Les données de `verset` ne changent pas. `seance_eleves_a_savoir`, qui le lisait
  encore pour la sourate de la page de reprise, ne le lit plus (`399860`).
- La page retirée (tout est vidé) : la reprise en salle revient à l'arrêt d'avant, ou au début du Coran s'il n'y en a pas ;
  une séance plus récente qui l'a fixée ne bouge pas.
- L'absent reçoit la leçon entière, tous ses morceaux (2:6-2:60).
- Le dernier arrêt d'un élève suit ses passages qui se suivent (2:6-2:10 puis 2:11-2:20 : il repart à 2:21).
- L'application déjà ouverte, qui corrige un point sans connaître les passages, ne les perd pas.

## Pourquoi la salle n'a rien retenu pour les livres (0 ligne lue en production)

Aucune séance n'a eu lieu depuis leur mise en ligne le 24/12 : ce n'est pas une panne constatée. Le chemin est écrit et
appelé ; il reste à le voir marcher à la première séance où un livre est montré.

## Dans l'application : rien ne se perd (étape 1)

**Ordre obligatoire** (pilote, 25/12/2026) : les migrations du cahier (#1183, puis #1188) s'installent AVANT la fusion de
l'application (#1186). L'ancien envoi recouvrirait sans le dire le cahier d'un autre appareil : l'application ne l'emploie
plus. Sans la fonction au serveur, un cahier est gardé et attend.

- **Ouverture** : quand le serveur ferme la salle, l'enseignant arrive directement sur le cahier, si un élève est venu.
  L'écran de fin ne reste que s'il n'y a rien à écrire, ou si la salle se ferme pour autre chose que la fin (remplaçant
  entré, accès perdu, séance annulée ou reportée). Salle réduite (il est sur une autre page) : rien ne l'arrache à ce
  qu'il fait ; un avis reste en haut, « Écrire le point », jusqu'à ce qu'il l'ouvre ou le ferme.
- **Chaque geste** est écrit tout de suite sur l'appareil (`coffre_cahiers.dart`), puis relu : « gardé » ne se dit qu'après.
  Application fermée au milieu : tout est retrouvé.
- **Ce que l'appareil garde**, par personne : les gestes pas encore envoyés, les points confirmés qui attendent, et la
  dernière lecture des points à faire (vingt au plus) : la classe, l'heure, le prénom et l'étape des élèves dont le point
  parle, leurs réponses, la note écrite. Jamais un nom de famille, ni les absents. Un point reçu par le serveur s'efface
  aussitôt.
  - **Téléphone** : le coffre chiffré du système, trois entrées à nom fixe par personne (gestes, envois, lectures), chacune
    avec toutes les séances. Elles s'effacent sans être lues ; une entrée lue mais abîmée se remplace. Une lecture qui
    échoue (panne d'un instant) n'efface rien : l'écriture est refusée, et la page le dit.
  - **Navigateur** : une entrée simple par personne et par séance, **sans chiffrement** (pilote, 25/12/2026). Ce qui attend est
    donc **lisible par qui fouille ce navigateur** tant que l'enseignant y est connecté. Un chiffrement y rangeait sa clé à
    côté des données, et deux onglets neufs se la cassaient. **Session expirée jamais rouverte** : au-delà de 30 jours
    (`AppDelais.gardeNavigateurMax`), tout s'efface à la prochaine ouverture de l'application dans ce navigateur, quel que
    soit le compte. Les gestes et les envois de la personne connectée restent, même si l'heure de l'appareil est fausse.
- **Un autre compte** sur le même appareil ne voit ni n'efface ce qui attend pour le premier (session expirée). La
  déconnexion voulue efface tout ce qui est à la personne, et rien d'autre ; elle aboutit toujours, coffre abîmé ou muet.
- **Envoyer** : le cahier entre dans une file, puis part (`envois_cahier.dart`). Une panne (réseau, serveur occupé, session
  à renouveler) le laisse dans la file ; il repart au retour du réseau, au réveil de l'application, à sa réouverture, puis
  chaque minute. Son identifiant ne change pas : le serveur ne le compte qu'une fois, même si sa réponse s'est perdue.
- **Un refus** (liste des présents changée, délai passé) n'est jamais réessayé seul : il se dit, et les réponses reviennent
  dans la page avant que l'envoi s'efface. Déjà envoyé : si le serveur reconnaît un essai d'avant de cet appareil, le nouveau
  le corrige ; sinon, ce qui est au serveur fait foi et les réponses saisies ici
  restent dans la page, proposées en correction.
- **Modifié pendant que l'ancien part** : les changements restent dans la page et deviennent une correction. Quand l'ancien
  arrive, son effacement prend son tour parmi les écritures de la séance : il n'emporte jamais le nouveau.
- **Stockage plein, refusé ou muet** (deux secondes au plus) : l'envoi part quand même ; sans réseau, la page reste ouverte et
  dit de garder l'application ouverte. Elle ne promet plus rien.
- **Un autre compte pendant un départ** : la personne est vérifiée avant chaque envoi et après chaque attente ; rien de l'une
  ne part ni ne s'écrit sous l'autre.
- **Gardé plus de trois jours** (`AppDelais.departSeulMax`) : il ne part plus tout seul ; la page demande de le relire et de
  l'envoyer.
- **« À terminer »** garde la ligne jusqu'à l'envoi reçu ; elle dit alors « En attente d'envoi : il partira tout seul ».
- **Lire sans réseau** : la dernière lecture de la page est gardée (vingt séances au plus) et se relit au retour.
  **Limite** : réseau coupé avant toute ouverture de la page, il n'y a pas d'élèves à montrer ; seul le serveur sait qui
  était présent.
- **Se déconnecter** : un dernier essai de trois secondes, puis le nombre de cahiers non partis est dit et la personne
  choisit ; puis tout ce qui est à elle est effacé de l'appareil. Une session expirée n'efface rien.

**Ordre d'installation** : `20261226398920` (l'historique du mois), puis `399800`, `399805`, `399810`, `399815`, `399820`,
`399830`, `399840`, puis `399845` et `399860` avant l'application de l'étape 2. Rejouer `398920` est refusé maintenant.
Rejouer seule `399810`, `399815` ou `399820` après `399840` défait sans message une partie de `399840` (et de `399860` pour
`399815` et `399820`) : rejouer `399840`, puis `399860`, répare.

**L'élève présent en partie** (« Arrivé tard ou parti tôt », pilote, 25/12/2026 ; migration `20261226399840`, à installer
après les six) : `cahier_lire` le rend dans `a_ajouter`, avec son dernier arrêt et une proposition ; l'enseignant ajoute sa
carte s'il l'a écouté, et `cahier_envoyer` l'accepte, au premier envoi ou pendant le délai. Il n'est jamais l'élève tiré. Sa
présence reste « présent en partie » et la paie ne lit pas les cartes. Sans carte, il reçoit la leçon de la classe, comme un
absent. Une carte envoyée se corrige, elle ne se retire pas. Un absent reste refusé.

- Une carte vide (ni réponse, ni passage, ni remarque) n'est rien : elle n'ajoute pas l'élève (colonne
  `point_seance_eleves.ajoute`). Tant que sa carte n'a pas de passage, sa famille lit la leçon de la classe.
- Sa leçon ne compte pour la page de la classe, ni pour ce que les absents rattrapent, que si aucun présent n'en a une.
- Sa présence corrigée en « présent » après l'envoi : il peut être ajouté, et il a une voix.
- Personne de présent : il n'est pas proposé.

## Étape 2 : les cartes et la leçon coloriée

**L'enseignant** (`cartes_cahier.dart`, à la place de l'ancien formulaire) : une carte par élève, déjà remplie ; « Confirmer,
puis Bilal » ; tout relire ; « Envoyer le point ». « Même passage pour toute la classe » copie le passage et le mot
« révision », jamais la réponse, et garde les cartes déjà confirmées en le disant. « Changer de document » passe du Coran à un
de nos livres. Un seul élève : sa carte s'envoie directement (sa réponse, puis « Envoyer » : deux touchers au lieu d'un).

**L'élève et sa famille** (`carte_lecon.dart`, un seul composant) : accueil de l'élève, accueil accessible, accueil de
l'élève adulte, accueil de la famille pour l'enfant choisi (le titulaire qui suit ses propres cours y dit lui-même « J'ai
révisé »). La leçon s'ouvre sur place, coloriée. Sans leçon, rien. L'historique dit, cours par cours, les
passages, la remarque, et ce qui reste à rattraper.

**« J'ai révisé »** : table `lecon_revisions`, une ligne par élève, par séance et par jour ; aucune ligne n'est supprimée. Le geste s'annule, dans l'avis du haut et sur la carte ; une révision d'un autre jour reste vraie. La date ne vaut que pour la leçon telle qu'elle est : corrigée, ou la carte d'un absent ajoutée après coup, elle est à revoir. Le geste se voit tout de
suite ; s'il n'est pas enregistré, le bouton revient et le dit. La direction et l'enseignant le lisent au serveur
(`lecon_du_jour`) ; aucun écran ne le leur montre encore.

**L'avis « La leçon est prête »** : écrit, mais **coupé**. Il part quand `app_config` `cahier.avis_famille` vaut `true`
(décision du directeur attendue). Un avis au plus par personne et par séance ; une panne de l'avis ne retient jamais le point.

**Les cartes sous le doigt** (relecture du pilote, 25/12/2026) : la carte suit le doigt et change au-delà d'un tiers de sa
largeur ou d'un lancer ; en arabe, dans l'autre sens. En changeant de carte, on arrive en haut de la suivante. Le bouton
reste au bas de l'écran ; au téléphone, il prend la place de la barre du bas. Un geste vertical qui part d'à côté d'un rond
fait défiler la page ; sur le rond lui-même, il le déplace. « Annuler le changement » revient au passage d'avant.
« Même passage pour toute la classe » ne touche pas une carte déjà changée, confirmée ou notée, le dit, et s'annule ;
« Annuler » ne défait que les cartes auxquelles l'enseignant n'a pas touché depuis. Un doigt qui part puis revient ne choisit
aucun verset. Un passage changé pendant que le point attend le réseau : la ligne de l'élève dit qu'il n'est pas encore envoyé. Un passage sans fin ne se
confirme pas : l'avis dit ce qui manque.

**Téléphone couché, pas encore** (relecture du 26/12/2026) : tenir le rond au bas de l'écran ne fait pas avancer la page si la
dernière ligne du passage est hors de vue ; un glissement parti tout en bas de la carte ne change pas de carte.

**Un point refusé** (déjà envoyé d'un autre appareil, ou délai passé ; pilote, 26/12/2026) : la page montre ce que le serveur a
et dit que les réponses d'ici ne sont pas envoyées. « Revoir mes réponses » les montre, « Voir ce qui est enregistré » y
revient ; aucune des deux versions ne se perd, même application fermée. Elles ne remplacent le point enregistré que si
l'enseignant les a revues puis enregistre la correction. Un bouton qui vient d'apparaître ignore le second d'un double appui.
Corriger à la main le point enregistré, puis l'enregistrer, oublie les réponses mises de côté. Une carte changée et pas encore
au serveur le dit sur sa ligne.

**Dans le navigateur, construit comme en production** (26/12/2026, faux serveur local) : même passage puis « Annuler », changer
de document, envoyer, corriger, réseau coupé puis revenu (parti seul, une fois), « J'ai révisé » puis « Annuler » chez l'élève
et l'élève adulte ; aucune erreur dans la console. Pas encore essayé sur un vrai téléphone.

**Une seule page de fin de séance** (directeur, 26/12/2026 ; migration `20261226400500`, essai
`scenarios_une_seule_page_de_fin.sql`). L'ancien cahier restait ouvert quand aucun élève n'avait été présent assez longtemps :
c'est lui que le directeur a eu à 16 h 36. Il est supprimé ; son adresse mène au point.

| Séance | Ce que la page montre | Ce qui part |
| :--- | :--- | :--- |
| Des présents | les cartes | comme avant |
| Personne assez longtemps, « élève absent », « panne » | une phrase, les absents, la note, « Envoyer le point » | le point, sans réponse |
| Un présent en partie, seul | « Ajouter la carte » | sa carte |
| Close par un ancien cahier | « Point envoyé » et sa date | rien : `point_seance_deja_close` |
| Annulée, reportée, enseignant absent | « Cette séance n'a pas eu lieu » | rien |

Ce que l'ancien envoi écrivait, et qui l'écrit maintenant :

| Avant, `lesson_reports` | Maintenant |
| :--- | :--- |
| la paie de la séance, « À terminer » | la ligne de `point_seance` (`private.point_seance_couvre`) |
| « il était bien là », avec un motif | `point_presence_corriger`, depuis la ligne de l'absent ; même table, même droit, même trace, même paie |
| les sourates récitées | `valider_sourate`, page de la classe, à côté de leur retrait |
| « Prêt pour le petit bilan » | `dire_pret_bilan`, dans la même feuille ; lu par la fiche de l'élève |
| les points à renforcer, la page d'arrêt | les remarques et les passages du point |
| l'avis « séance terminée » à la famille | rien : en attente du directeur (`cahier.avis_famille`) |

Une séance sans présent ne retient toujours pas le versement du mois : `private.point_seance_attendu` n'a pas changé. Un ancien
cahier validé sans réseau avant la mise à jour part encore seul. Le réglage « le point tient lieu de cahier » ne doit plus
être éteint : l'enseignant n'a plus d'autre page.

**Les mots** (pilote, 25/12/2026) : « Point de fin de séance » partout, en trois langues ; plus aucun « cahier de transmission »
chez l'enseignant, avis et courriel compris. Les écrans de la direction ne changent pas ici.

**Pas encore** : choisir un document, un audio ou une vidéo comme leçon (s'ils sont proposés par le serveur, ils se disent et
s'envoient, sans page à ouvrir) ; le calendrier de l'élève (étape 5).
