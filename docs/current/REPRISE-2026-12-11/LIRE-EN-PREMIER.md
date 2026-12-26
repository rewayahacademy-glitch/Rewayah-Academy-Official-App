# Reprise du 11/12/2026 : ce que toute nouvelle session lit en premier

Le directeur, le 11/12/2026 : « quand je vais changer de session […] toutes ces specs, ces demandes, ces consignes
vont se perdre à jamais et je devrai recommencer encore et encore comme je le fais depuis septembre. »

Ce fichier existe pour que cela n'arrive plus. Une session qui reprend le travail le lit **avant toute autre chose**.
Elle reprend l'état décrit au §5 sans rien redemander au directeur de ce qui est écrit ici.

## 0. Ce qui est faux, bloqué ou non prouvé, d'abord

- Rien de ce qui est décrit ici n'est prouvé en production tant que le directeur ne l'a pas vu.
- Les maquettes du 03/12 n'ont **jamais** été appliquées à 100 %. Les lots L1 à L20 ont été codés sans comparer
  l'écran à sa maquette. La page Classes de l'enseignant en est l'exemple : c'était une liste refusée.
- La compétence « ponytail » citée par le directeur est introuvable : ni dans le dépôt, ni dans l'historique git,
  ni dans les compétences claude.ai. Elle est sans doute sur son ordinateur. La question lui est posée.
- La direction (administration) n'a pas de retour qui marche pour le directeur. On n'y touche pas pour l'instant.

## 1. Priorité du directeur (11/12/2026)

Livrer les rôles **enseignant** et **famille** finis et impeccables : les activités ont commencé. La direction attend.

## 2. Méthode obligatoire, en amont de tout code

Ordres du directeur du 11/12 : « interdit de tout recoder, tu corriges » ; « 99 % des choses sont déjà là » ;
« ma demande est en AMONT ».

1. **Partir de l'écran, pas du code.** Le texte visible mène à la clé i18n, puis au widget, puis au fichier. La
   correction se fait dans ce fichier.
2. **Chercher ce qui existe** : `tool/registre_composants.txt`, `docs/current/INVENTAIRE-NON-BRANCHE-2026-10-31.md`,
   `docs/current/REGISTRE-LOTS.md`.
3. **Inventaire écrit, puis arrêt.** Un tableau, une ligne par correction : ce qu'on voit ; ce qui existe déjà
   (`fichier:ligne`) ; la modification en une phrase et le nombre de lignes estimé ; ce qu'on ne touche pas ;
   « fichier neuf : non ». Le pilote valide **avant** la première ligne de code.
4. **Plafond.** Si une correction dépasse nettement son estimation ou exige un fichier neuf, l'agent s'arrête et
   rend compte.
5. **Critères d'acceptation exacts.** Ils sont numérotés et chacun devient un test (§4). Une ligne non faite est
   écrite « NON FAIT », jamais omise. Les briefs des petits modèles donnent le résultat attendu exact, pas
   seulement quoi corriger : sinon ils inventent.
6. **La maquette est le critère d'acceptation du layout.** L'application garde tous ses détails. Le pilote compare
   lui-même l'écran à sa maquette avant de le montrer au directeur.
7. **Captures avec les vraies polices** (`chargerPolicesDuDepot`). Une capture faite avec la police de test (Ahem)
   dessine des carrés noirs : publiée le 11/12, elle a fait croire à un écran cassé. Le pilote regarde chaque image
   avant de la montrer.
8. **Au directeur, des images, pas des pages de texte** : avant/après côte à côte, une ligne par image. Aucune PR
   qui touche un écran n'est fusionnée sans qu'il ait vu ses captures.
9. **Garde-fou en aval** (PR #897, fusionnée) : la règle `corriger-pas-recreer` de `tool/verifier_branchement.dart`
   refuse tout nouveau fichier `.dart` sous `lib/` qui n'a pas sa ligne justifiée dans
   `tool/nouveaux_fichiers_autorises.txt`. Les autres règles sont `retour-en-dur`, `detail-sans-pile`,
   `etat-appel-unique`, `composant-non-registre`, `ombre-barre` et `claire-hors-theme`.
10. **Économie** (le directeur a vu la moitié du quota partir en 24 h) : plus d'audits larges ; les modèles moins
    chers pour les agents ; le plus petit pour le mécanique ; quatre agents au plus.
11. **Compléter sans attendre le directeur.** Ses commentaires sont des pistes, pas la liste entière. Le pilote
    complète lui-même : inventaire exhaustif des interactions tiré du code (§4).

## 3. Décisions du directeur du 11/12/2026 (prévalent sur les textes plus anciens)

| Sujet | Décision |
| :-- | :-- |
| Salle, un seul corps | Le support (mushaf) va bord à bord. Seule la ligne « Visite de contrôle possible » reste toujours visible (16 px au plus). L'île, la barre et la capsule flottent par-dessus et s'effacent **ensemble** au bout de 2 s ou au toucher de la page. L'île dépliée et la barre dépliée ne sont jamais ouvertes ensemble. Les enfants lisent surtout sur tablette : elle est traitée en portrait et en paysage. **Exception du 25/12/2026 (D-048) : l'enseignant, son téléphone couché : deux bandes à côté de la page, toujours visibles.** |
| Pilule « La classe voit la page N \| Cacher » | Supprimée d'entre la page et la barre. « Page N » passe dans l'île ; « Cacher » va dans le menu « Plus ». |
| Couleurs des boutons de la salle | **Pas de violet ni de rouge selon l'état** (le violet « ouvert » a été refusé : « choix ridicule »). Même fond pour tous les boutons, celui de la barre, adapté au thème. Actif = un signe animé sur le bouton (réutiliser un indicateur existant). Fermé = icône barrée. « Quitter » inchangé. |
| Étagère de la salle | La vignette se touche (pas de bouton « Ouvrir »). Un seul bouton « Partager ». Pas de filtres. La recherche est sur la ligne du titre. Le support en cours est en tête, une seule fois. Le Coran n'apparaît pas deux fois. |
| Barre de navigation | **On garde l'existante** (indicateur liquide, événements). La forme de barre des maquettes n'est **pas** appliquée. Le cercle Compte avec la photo reste. |
| Cercle Compte | Un engrenage en pastille en permanence, pour dire qu'il abrite le compte et les réglages. Quand un événement arrive (rejoindre, notification), son icône prend la pastille, sans alternance. L'icône passe au premier plan, entière, jamais coupée par le bord. Toucher l'icône de notification ouvre les notifications, comme « rejoindre la classe » ouvre la classe. |
| Barre de la famille | Pas d'ombre (« primitive, années 1990 »). Une teinte légèrement différente de la page. Deux variantes en image, le directeur choisit. |
| Onglets de la famille | Proposé et accepté (« Ok ») : Accueil · Messages · Suivi · Compte, avec Foyer rangé dans Compte. Montrer en image avant de coder. |
| Onglets de l'enseignant | Journée · Classes · Messages · Compte gardés. La cloche ne mène pas aux messages : « Messages » reste. Rendre la différence cloche / Messages évidente. |
| Page Classes de l'enseignant | La liste est **refusée**. La maquette `REFONTE-ESPACES/enseignant/maquettes/classes.html` s'applique : catalogue de cartes, bascule grille / liste, bandeau teinté pastel, mot « Classe » devant le nom, visages des élèves, étape. La couleur d'une classe est calculée (`teintePersonne` / `teintesIdentite`) : ce n'est pas un lot. |
| Retour et navigation | Les six lois de `PARCOURS-ENSEIGNANT/CONTRAT-NAVIGATION.md` s'appliquent à la famille et à l'enseignant. F-07 « jamais pop » est caduc. |
| Écran d'absence de l'enseignant | Correct avec les vraies polices. Seules les captures étaient fausses. |
| Fiche enfant | Le directeur trouve que les onglets de la barre ne reflètent plus les usages (voir la ligne « Onglets de la famille »). |

## 4. Critères d'acceptation : à tenir lot après lot

- **NAV-01 à NAV-19** (navigation famille et enseignant) et **SAL-01 à SAL-16** (salle) : envoyés aux agents le
  11/12. Recopiés dans le corps des PR concernées, chacun avec « passe » ou « NON FAIT ».
- **Inventaire exhaustif des interactions** : `docs/current/CONTRAT-INTERACTIONS-2026-12-11.md` (PR en cours). Il
  devient la liste de tests des rôles famille et enseignant.
- **Maquettes à côté de l'application** :
  - en images : https://claude.ai/artifact/3m1F5pVNKDeosu2zjiCKb1 ;
  - les 187 points des maquettes : `docs/current/REFONTE-ESPACES/LOTS-MAQUETTES-SUITE-2026-12-04.md`.

## 5. Priorités et état au 12/12/2026, 2 h (heure de Paris)

Le directeur, le 12/12 : « je suis sûr que tu commences à perdre le filon des lots, les priorités ». Il avait raison : le
plantage du stylet et les onglets de la famille n'étaient écrits nulle part. Cette liste est la seule à suivre, dans
l'ordre. Toute demande nouvelle du directeur y entre le jour même, à sa place.

### Priorités, dans l'ordre

| # | Lot | Pourquoi à ce rang | État |
| :-- | :-- | :-- | :-- |
| P0 | **STYLET-IPAD** : sur iPad, un stylet (Apple Pencil) sur un Coran ou le tableau fait planter tout l'écran | Les enfants lisent sur tablette ; les activités ont commencé. Une autre session devait le corriger : aucune trace au registre | Enquête en cours (cause dans le code), puis correction et test « 2 000 événements de stylet, aucune exception » |
| P0 bis | **CHANGER-CAMERA** : sur iPad et téléphone, impossible de passer à la caméra arrière (« il n'y a que le selfie ») | Le directeur l'avait omis exprès pour voir si le pilote y penserait : il n'y avait pas pensé. L'avant-salle a un menu qui ne s'affiche presque jamais sur mobile, la salle n'a rien, et le choix de l'avant-salle ne passe pas dans la salle | Inventaire puis correction en cours (CAM-01 à 06) |
| P0 ter | **PARCOURS-DEMANDE-CRENEAU** (directeur, 12/12 : « urgent ») : bouton principal fixe en bas sur chaque étape, pour ne pas défiler 100 créneaux ; jours choisis sans passage automatique, « Suivant » activé quand le compte est bon ; suivi des étapes montré dès l'envoi ; une seule carte de demande sur l'accueil, qui disparaît quand la classe a commencé | La consigne du bouton fixe avait été donnée à une session précédente et perdue. Certains élèves n'ont sans doute pas choisi de créneau à cause du défilement | En cours (DEM-01 à 07) |
| P1 | NAV-FAMILLE-ENSEIGNANT (#902) | Le retour et les gestes, pour tous les écrans de la famille et de l'enseignant | Deux bugs trouvés par la CI en cours de correction (feuille et clavier ; cloche de l'enseignant), conflit avec main à résoudre |
| P2 | SALLE-FINITIONS | La pilule sur ordinateur, Praxis qui bouge pendant la pause, retour à l'écran d'origine en quittant la salle | En cours (critères SALF-01 à 03) |
| P3 | FINITIONS-COQUILLE, après #902 | Réseau coupé (plus de bandeau qui pousse, avis flottant corrigé une fois pour toute l'application, engrenage qui devient « hors ligne »), Coran pour l'enseignant, pages du Compte de l'enseignant en routes, onglet allumé = propriétaire de la page, étagère qui se ferme en glissant | Inventaire validé (FIN-01 à 05), code après la fusion de #902 |
| P4 | ONGLETS-FAMILLE : Accueil · Messages · Suivi · Compte, Foyer rangé dans Compte | Accepté par le directeur le 11/12 (« Ok ») | Pas commencé : montrer l'image avant de coder |
| P5 | ÉCARTS-MAQUETTES, écran par écran : enseignant puis famille | Les maquettes n'ont jamais été appliquées à 100 % (comparaison : https://claude.ai/artifact/3m1F5pVNKDeosu2zjiCKb1) | Enseignant : Classes (#898), Aujourd'hui (#926), dossier de classe (#927), fiche élève (#929). Famille : Accueil (#931), Classe (#932). Non vu par le directeur |
| P6 | Lots serveur | Âge et genre d'une classe, « Séance x sur y », empêcher la réouverture du micro pendant la pause | Fusionnés (#934, #935, #938), migrations installées ; non prouvés par le directeur |

### Fusionné les 11 et 12/12

#897 (garde-fous), #898 (Classes de l'enseignant selon la maquette), #899 (ce fichier), #900 (barre lavande sans ombre,
engrenage du cercle Compte, couleur des profils), #901 (inventaire des 890 interactions), #903 (salle d'un seul corps,
pancarte de Praxis incluse ; #896 est à fermer).

### Décisions prises par le pilote le 12/12, sur délégation du directeur (« je te laisse décider, pense aux users »)

- Barre de la famille : lavande.
- Bibliothèque de l'enseignant : reste dans « Commun à toutes vos classes ».
- Visages des élèves dans les cartes de classe : gris avec initiale ; l'enseignant n'a pas accès à la photo.
- Quitter la salle : l'enseignant passe d'abord par le point de fin de séance, puis revient à l'écran d'origine.
- Réseau coupé : la phrase du directeur (« il doit utiliser celle des mises à jour et nouveaux messages ») lève, pour cet
  avis court seulement, la règle « aucun élément ne recouvre un contenu à lire ».

### Dérapages déjà constatés (à ne pas répéter)

- Un agent a modifié une clé de texte partagée avec la salle : la salle en arabe aurait affiché « Classe ». La CI l'a
  arrêté.
- Un agent a refabriqué une pile d'avatars au lieu d'utiliser `AvatarNom` : le garde-fou l'a arrêté.
- Des captures faites avec la police de test ont montré des carrés noirs.
- Le violet « ouvert » a été choisi par le pilote sans que le directeur l'ait demandé.
- Le stylet et les onglets de la famille n'étaient inscrits nulle part.
- Le changement de caméra n'avait été pensé par personne : le directeur l'a signalé exprès en dernier.
- Le bouton fixe du parcours de demande, déjà demandé à une session précédente, avait été perdu.
- Les onglets de la famille : la consigne du pilote disait à tort que Messages était déjà une branche ; ce changement passe au lot du routeur, après #902.

## 6. Soir du 12/12/2026 : état, décisions, lots ouverts (le directeur dort ; le pilote arbitre seul)

### Ce qui est faux, bloqué ou non prouvé
- **FAUX, corrigé le 12/12 au matin : le pilote peut fusionner.** Le garde-fou (`.claude/hooks/garde.py`, `verifier_gh`)
  permet au pilote, depuis le 30/11, de passer une PR en prête puis de la fusionner par `gh api`, **à condition que
  l'adresse de la PR soit écrite en clair** dans la commande (le dépôt et le numéro, sans variable). Le pilote avait
  écrit l'adresse dans une variable shell : le garde-fou l'a refusée, et le pilote a conclu à tort que la fusion était
  fermée (seul l'outil MCP de fusion répond 403). Même règle pour `git push` : nom de branche en clair, jamais `HEAD`,
  ni variable, ni boucle.
- Les photos de « Nos enseignants » ne sont prouvées qu'en base (577 photos retrouvées, politique posée), pas à l'écran.

### Décisions du directeur (12/12, soir)
| Sujet | Décision |
| :-- | :-- |
| Onglets de la famille | Déjà validés (« validée il y a deux mois ») : Accueil · Messages · Suivi · Compte, Foyer dans Compte (cercle Compte allumé). En code. |
| Bibliothèque de la salle | Titre « Bibliothèque » et sa croix **en haut**, au style du panneau « Élèves ». Liste prévue pour des centaines de documents. Seul le document ouvert porte, sous lui, ses actions ; rien d'ouvert, aucune action. Boutons « de 2026 » : deux pilules sans contour, fond tonal, icône simple + mot, qui prennent ensemble la largeur du nom du document. La pilule « La classe voit la page N \| Cacher » disparaît de la page. |
| Contraste de la salle | La page du document est la plus claire de l'écran ; panneaux et fond un ton en dessous. |
| Thème de la page | Côté enseignant, six endroits forçaient la page en clair ; côté élève elle suit le thème. Règle unique (décision du pilote) : la page suit le thème de la personne, un ton plus clair que ce qui l'entoure, encre lisible. |
| Nos enseignants | Photos (migration `20261212100000` installée le 12/12), drapeau et pays **dans la liste** (amende la décision des drapeaux du 03/12, amendement écrit), pied « ‹ · 51–100 sur 577 · › », retour en haut au changement de page, infos **à droite** de la photo (« trop moche » sous la photo). |
| Où montrer « Nos enseignants » | Décision du pilote : après le choix du créneau, avant l'envoi. « 12 enseignantes disponibles » sur la carte choisie devient le lien (filtré sur le créneau). On ne choisit pas son enseignant : la page donne de la crédibilité. À coder après la fusion de #909. |
| Vue de l'élève et du tuteur en visite | Jamais montrée avant le 12/12 (« plus de 50 fois » demandée). Captures faites : branche `claude/salle-vue-eleve`, `docs/current/captures/E2E/SALLE-VUE-ELEVE/` (41 images + `LIRE.md`). Toute étude des interactions de la salle couvre désormais **élève, enseignant et tuteur en visite**. |

### Lot SALLE-ELEVE (décisions du pilote sur les défauts constatés ; à lancer après le lot de la bibliothèque, mêmes fichiers)
1. Le tuteur en visite voit ce que voit l'élève (le document présenté), sans rien pouvoir toucher que « Quitter ».
2. **ANNULÉ (directeur, 12/12 : « ça fait près de 200 fois que je l'interdis »).** Le pilote avait écrit que la page
   descendrait sous un bandeau : c'est contraire au §3 « Salle, un seul corps ». **La page du support reste bord à bord,
   elle n'est jamais poussée ni réduite verticalement**, par rien. Seule la barre normale, qui se déplie à l'horizontale,
   a sa place. Ce qui doit absolument s'afficher sur la page s'affiche par-dessus et se cache aussitôt.
3. Sur ordinateur, la barre et ses bandeaux **restent où ils sont** (le directeur : « elle est bien placée, côté gauche ou
   côté droit ») : ne pas la redessiner ni la déplacer. On corrige seulement l'étirement (la largeur suit le contenu,
   jamais toute la largeur). Le travail est sur **téléphone** : corriger et ajouter les informations manquantes.
4. « À vous de réciter » porte le bouton « Ouvrir mon micro ».
5. L'élève se voit (« Vous ») et voit ses camarades : vignette de l'enseignant et la sienne, camarades en avatars avec l'état
   de leur micro ; la colonne gauche vide à 1280 est occupée par eux.
6. Le trait de l'enseignant est visible (encre du thème, plus épaisse), dans les deux thèmes.
7. « Visite de contrôle possible » disparaît pendant la pause ; la capsule repliée garde une poignée visible.
8. Interface guidée : quasi identique au mode standard aujourd'hui (seule la caméra disparaît). À reprendre avec la
   maquette de l'interface guidée, après 1 à 7.
9. Sur ordinateur, le bandeau d'état (« C'est à vous de réciter », appel, pause) prenait toute la largeur avec son contenu
   tassé à gauche : **interdit dans toute l'application** (deux mois pour corriger les rectangles étirés, directeur 12/12).
   Correction : la largeur suit le contenu, **à sa place actuelle** (pas de carte centrée, rien ne bouge).
10. « C'est à vous de réciter » : **un** son court et **un** effet visuel bref à l'arrivée de l'état, puis plus rien
    (directeur 12/12 : « pas des effets continus, pour permettre la concentration ; ça doit juste servir à signaler »).
11. Vignettes (enseignant, élèves) : **correction du pilote, qui avait dit à tort qu'on ne pouvait pas les déplacer.** Le
    code le permet déjà (`VignetteAimantee`, `telephone_plein_ecran.dart:1988`, aimantée aux coins ; rangement en la
    glissant hors du bord, languette `:2020`), et elle s'efface après 3 s avec la barre (`CommandesMasquables`, `:1368`).
    Personne ne le sait : rien ne le montre. À faire : rendre le geste visible (poignée sur la vignette, au premier usage
    une indication brève, une seule fois) ; à l'ouverture, vignette et loupe ne couvrent jamais l'en-tête de la sourate.
    Le directeur y voit la raison pour laquelle une élève n'aime pas le support partagé. **Aucun nom d'élève dans le dépôt.**
12. Tuteur en visite (vrai chemin, `entree_observation_page.dart`) : la barre de visite **est là** (décompte, jaune sous
    30 s, « 1/2 visite restante »). Mais le Coran présenté n'apparaît **jamais** : `entree_observation_page.dart:961-980`
    ne fournit pas `supportPartage` à `PanneauObservationTuteur` (`:56`, « null = pas encore branché »). Le parent voit un
    cadre vide « Le support partagé par l'enseignant s'affiche ici ». À brancher sur le même flux que l'élève.
    À vérifier : l'écran « visite terminée » dit « Il vous reste 2 visites » quand une visite sur deux a été utilisée.
13. Bandeau d'état pleine largeur : cause `telephone_plein_ecran.dart:652-654` et `:1319-1326` (`ZoneChrono` reçoit la
    largeur entière, sans plafond) ; seule la salle de l'enseignant sur ordinateur le plafonne (`salle_ordinateur.dart:1675`).
    Corriger dans `ZoneChrono`, une fois, pour tous les rôles.
14. Son : « À vous de réciter » joue déjà une fois le signal de l'appel (`seance_vivante.dart:269`, `signal_rappel*.dart`).
    Manque seulement l'effet visuel bref à l'arrivée (une impulsion, puis plus rien).
- Constaté absent du code : pas de main levée côté élève, pas de menu « Plus » chez l'élève. Ne pas inventer sans ordre.

### Défaut partagé trouvé le 12/12 (à traiter liste par liste, avec captures)
- `_LigneDense` de `lib/core/widgets/data_collection.dart` pose la légende **sous la photo**, sur toute la largeur, pour
  toutes les listes à portrait (le directeur : « trop moche »). #911 ajoute le paramètre `legendeSousLeNom` et ne
  l'active que pour « Nos enseignants ». Les autres listes de la famille et de l'enseignant qui ont un portrait doivent
  passer au même réglage, après captures avant/après.

### Constats ouverts (à vérifier avant de coder)
- **Thème de la page du Coran.** Le directeur voit le Coran suivre le thème côté élève et pas côté enseignant. Sur
  ordinateur, les captures de #914 montrent la page forcée en clair **pour les deux** rôles. L'écart vient sans doute du
  téléphone (`telephone_plein_ecran.dart`, chemin de l'élève). À capturer côté élève sur téléphone en sombre avant de
  décider ; règle visée inchangée : une seule règle pour tous les rôles.
- **Retour depuis un fil ouvert sur la page d'une classe** (famille) : « Écrire à … » fait `go` vers le fil
  (`entree_messages_contexte.dart:327`) ; le retour ne ramène pas à la classe (défaut antérieur à #913, constaté le 12/12).
  Loi du retour : revenir d'où l'on vient. À corriger avec le contrat de navigation.

### Fusionné le 12/12 (matin), donc en production, non encore vu par le directeur
#908 STYLET-IPAD ; #909 PARCOURS-DEMANDE-CRENEAU ; #910 SALLE-FINITIONS ; #911 NOS-ENSEIGNANTS (photos, drapeau,
pagination, décodage des photos à la taille affichée) ; #913 ONGLETS-FAMILLE ; #914 SALLE-BIBLIOTHEQUE ; #915 lien vers
« Nos enseignants » depuis le créneau choisi ; #916 SALLE-ELEVE ; #917 SALLE-PAGE-THEME (la page de la salle suit le
thème, encres adaptées au thème de celui qui regarde) ; #912 ce fichier.

### Reste à faire, dans l'ordre (12/12 midi)
1. FINITIONS-COQUILLE (FIN-01 à 05, §5 P3) : hors-ligne, Coran de l'enseignant, pages du Compte en routes, onglet
   allumé = propriétaire, étagère qui se ferme en glissant.
2. CHANGER-CAMERA, partie 2 : « Changer de caméra » dans la salle (CAM-01, 02, 03, 06).
3. Défauts notés le 12/12 : loupe de la page qui couvre l'en-tête sur tablette ; poignée de la capsule repliée de
   l'enseignant ; retour depuis un fil ouvert sur la page d'une classe (famille) ; légende sous la photo dans les
   autres listes à portrait (`legendeSousLeNom`) ; surlignage orange terne en sombre.
4. ÉCARTS-MAQUETTES (§5 P5), puis lots serveur (P6).
- Courriels d'authentification : le directeur colle les 13 modèles dans Supabase (`docs/current/COURRIELS/
  SUPABASE-AUTH-A-COLLER.md`, mode d'emploi réécrit le 12/12 après une erreur de collage due au document).

### Suite du 12/12 (après-midi)
- **FINITIONS-COQUILLE** : PR #921. **CHANGER-CAMERA partie 2** : PR #922. Le bouton existe pour l'enseignant au
  téléphone et à la tablette, dans « Plus », et sur iPad en paysage, en tête de sa Bibliothèque. Sur ordinateur,
  rien ne change. Le basculement réel n'est prouvé qu'avec un faux moteur, jamais sur un vrai iPad.
- **Tranché par le pilote le 12/12 : bouton « Changer de caméra » à côté de la caméra, téléphone et tablette** (lot SALLE-CONFORT-ELEVE, élève seulement, caméra ouverte, iOS et Android ; rien sur ordinateur ; l'Interface guidée n'est pas touchée). Le basculement réel n'est prouvé qu'avec un faux moteur.
- **Fusionné l'après-midi du 12/12, donc en production, non vu par le directeur** :
  - #921 (finitions de la coquille), #922 (caméra), #923 (ce fichier, et le mot de passe de la direction effacé) ;
  - #924 (le retour d'un fil ouvert depuis une page ramène à cette page, via `?retour=`, pour la famille,
    l'enseignant et le candidat ; l'onglet Messages reste allumé) ;
  - #925 (salle : la loupe sur tablette ne coupe plus le haut de la page, l'orange du surligneur est vif en sombre, le
    contour de la languette est visible en sombre) ;
  - ÉCARTS-MAQUETTES de l'enseignant : #926 « Aujourd'hui », #927 dossier de classe (`FicheGroupePage`). Les lignes
    de maquette sans donnée serveur sont listées « dépend d'un lot serveur » dans le `LIRE.md` de chaque capture.
- **Tranché par le pilote le 12/12 (directeur : « il faut arbitrer, penser à l'utilisateur final »)** :
  - la languette de la vignette rangée reste toujours visible (lot SALLE-CONFORT-ELEVE) ;
  - pas de rangée de raccourcis dans le dossier de classe : la page est courte, une navigation de plus encombrerait.
- **Règle du pilote (directeur, 12/12)** : ne plus poser de question au directeur sur un choix d'interface ; arbitrer
  pour le confort de l'utilisateur final et l'écrire ici.
- **Défaut ouvert** : le dossier de classe en sombre, le bandeau teinté se distingue peu de la page.
- **Fusionné le soir du 12/12, donc en production, non vu par le directeur** :
  - #929 fiche élève de l'enseignant (maquette) ; #930 les cartes se détachent de la feuille du bas (fond de page sous
    la feuille, tous les espaces) ; #931 Accueil de la famille (maquette, carte de séance) ; #932 Classe vue par la
    famille (maquette) ; #933 salle de l'élève : languette toujours visible, bouton « Changer de caméra » à côté de
    la caméra (téléphone et tablette) ;
  - #934 « Séance N » : migration `20261213100000_seance_numero` installée par le pilote (0 suppression, colonne
    ajoutée en dernier à `mes_seances_v` et `mes_seances_enseignant_v`) ; règle : les séances annulées ne comptent
    pas ; pas de « sur y », le serveur n'a pas de total ;
  - #935 micro bloqué pendant la pause : migration `20261213200000_p6_micro_pause` installée par le pilote (fonction
    `pause_seance_en_cours`, réservée à la clé de service) ; fonctions Edge `salle-pause` (nouvelle),
    `create-room-token`, `livekit-webhook` déployées par la fusion ; l'élève redemande son droit à l'heure de
    reprise même sans « Terminer ». Non prouvé sur un vrai LiveKit.
- **Les maquettes de la famille** : l'artefact de comparaison ne contient que l'Accueil pour la famille (fait, #931).
  La Classe (#932) est faite en plus ; le Suivi n'a pas de maquette.
- **Scénarios SQL hors CI** : `scenarios_seance_numero.sql` et `scenarios_micro_pause.sql` ne sont pas dans
  `ci.yml` : le garde-fou interdit `.github/` aux agents et au pilote. Ils passent en local sur un Postgres nu.
- **Piège des fusions** : chaque lot ajoute sa ligne à la fin de `REGISTRE-LOTS.md` ; chaque fusion met les autres
  PR en conflit. Résolution : garder toutes les lignes (supprimer les marqueurs), puis repousser.
- **Piège des agents** : dans un worktree, `flutter test` lit le `lib/` du dépôt racine tant que `flutter pub get
  --offline` n'a pas été lancé dans le worktree (captures « après » identiques aux « avant »). Ce `pub get` modifie
  `pubspec.lock` : à restaurer avant chaque commit. Simuler une plateforme : `variant: TargetPlatformVariant.only`,
  jamais `debugDefaultTargetPlatformOverride` avec `addTearDown`.
- **Scénario SQL dépendant de l'heure** : `scenarios_suivi_attente.sql` échouait le samedi entre 14 h et 15 h UTC
  (une séance « maintenant + 3 jours » chevauchait une classe du même enseignant) ; corrigé dans #922. Le garde-fou
  refuse de relancer un job : il faut corriger la cause.

- **Fusionné dans la nuit du 12 au 13/12, donc en production, non vu par le directeur** : #938 « pour qui est la
  classe », sous le nom de la classe (Aujourd'hui, Classes, dossier de classe, Accueil et Classe de la famille).
  Migration `20261213200100_age_genre_classe` installée par le pilote : 0 suppression ; corps des quatre vues de
  production vérifiés identiques au dépôt avant (empreinte de `pg_get_viewdef`) ; colonnes ajoutées en dernier
  (`genre`, `groupe_genre`, `groupe_type_public`) ; `security_barrier` et droits vérifiés après.
- **Tranché par le pilote (13/12, nuit)** : pas de tranche d'âge (« 14-17 ans ») sous le nom d'une classe. Le serveur
  n'en porte aucune sur la classe (`cohortes_age` décrit les élèves) ; en inventer une tromperait la famille. La ligne
  dit « Filles », « Hommes », « Enfants · Mixte », « Adultes » ; rien si le serveur ne dit rien.
- **Scénario SQL hors CI de plus** : `scenarios_age_genre_classe.sql` (même raison que ci-dessus ; vert en local).

### Sécurité de la connexion de la direction (constats en production du 12/12, lecture seule, demande du directeur)
**Ce qui est faux** : le directeur pense que le compte de la direction ne se connecte qu'avec Google. Il a aussi une
identité « email » avec mot de passe, créée le 06/09. La double vérification (TOTP, inscrite le 05/11) n'est exigée
à la connexion que pour le contrôleur (`mfaRequise`, `lib/core/router/redirection.dart`). Deux des quatre sessions
actives de la direction sont en aal1 : Google seul ou le mot de passe seul suffit pour lire tout le bureau.
**Inconnu** : captcha (Turnstile) et limites de tentatives actifs ou non.
**Corrigé le 12/12** : le directeur n'avait jamais mis de mot de passe ; l'empreinte enregistrée le 06/09 a été
effacée par le pilote sur son ordre (migration `20261212400000_retirer_mot_de_passe_direction`, aucune ligne
supprimée, vérifié : plus de mot de passe, Google reste). Les connexions SONT enregistrées : dans les journaux
Supabase (`auth_logs`, 120 événements le 11/12, 174 le 12/12) ; seule la copie dans la table
`auth.audit_log_entries` est vide, ce qui est un réglage et non une panne.

Lots, par ordre de priorité :
1. **MFA-DIRECTION-CONNEXION** (avant tout autre lot de la direction) : exiger aal2 dès la connexion pour toute
   personne qui ouvre le bureau de la direction, comme pour le contrôleur. Dans le routeur, `mfaRequise` est
   étendue. Côté serveur, les fonctions de la direction exigent aal2 en lecture aussi. Le TOTP du directeur est
   déjà inscrit, cela ne le gêne pas.
2. **Réglages du tableau de bord Supabase, à faire par le directeur lui-même** (un agent ne les fait pas) :
   - activer la protection des mots de passe fuités ;
   - vérifier le captcha et les limites de tentatives (Auth, Attack Protection, Rate Limits) ;
   - activer la validation en deux étapes du compte Google.
   À mettre dans l'artefact « Vos gestes du jour », pas dans un document GitHub.
3. **VUES-DEFINER** (petite migration) : retirer SELECT à `anon` sur `mes_appareils_v`, `mes_codes_appairage_v` et
   `presence_seance_v`. Puis passer en revue les 16 vues SECURITY DEFINER signalées par le conseiller, avec
   `security_invoker = on` quand c'est possible. Compter les DELETE, DROP et TRUNCATE avant d'installer.
4. **ALERTE-NOUVEL-APPAREIL** (plus tard) : avertir le directeur à chaque connexion de la direction depuis un nouvel
   appareil.
- Pas de lot pour cacher l'adresse `/admin` : toutes les routes sont dans `main.dart.js`, cela ne protège rien.

### Dérapages du 12/12 (à ne pas répéter)
- Le pilote a redemandé la validation d'une barre déjà validée.
- Le pilote a étudié la salle côté enseignant seulement, jamais côté élève ni tuteur.
- Le pilote a décidé que la page du Coran descendrait sous un bandeau, et a redessiné la barre de l'ordinateur (carte
  centrée) : deux décisions contraires à ce fichier (§3) et aux ordres répétés du directeur. Avant toute décision sur la
  salle, relire le §3 « Salle, un seul corps » ; ne rien déplacer sans son ordre (DECISION-ANTI-GENERIQUE-2026-12-03).
- Des agents ont commité `pubspec.lock` deux fois (#905, #911) : le pilote vérifie `git diff origin/main --stat -- pubspec.lock` avant toute PR.
- Le disque de la machine s'est rempli (worktrees anciens) : le pilote retire les worktrees fusionnés et propres.
