# Vidéo sobre dans la salle, décision du directeur du 30/11/2026

But : payer le strict minimum à LiveKit sans abîmer la voix ni les supports. Complète les réglages de
`lib/core/video/livekit_session_provider.dart` (D15, 24-26/10/2026 ; voix du 11/11/2026) ; **la voix ne change pas**.

## Pourquoi (étude du 30/11/2026)

LiveKit facture surtout le **volume envoyé aux participants** (Go), pas les minutes. Avec les réglages actuels (chacun reçoit
l'image de tous, capture 720p jusqu'à 1,2 Mbit/s), le forfait Ship à 50 $ couvre environ 2 classes pleines par mois ; la voix seule
(environ 70 kbit/s avec la redondance) en couvrirait environ 13. Ces chiffres sont des **estimations** : la première étape du lot
est de lire dans le tableau de bord LiveKit le volume réel d'une semaine de vraies séances, avant et après.

Les supports (documents, tableau blanc) ne passent pas par la vidéo : réduire la vidéo ne les floute pas.

## Les règles (paroles du directeur, 30/11/2026)

> « je veux du 420p pour l'enseignant et l'élève qui parle. cliquer sur faire réciter ferme déjà tous les autres micros et caméras,
> c'est bien. maintenant l'élève qui ne parle pas on ferme automatiquement sa caméra. et l'enseignant qui partage un support sa
> caméra s'éteint automatiquement, il peut l'allumer manuellement... en tout cas chaque action qui ne nécessite pas forcément la
> caméra doit la fermer automatiquement, quand on sort de la salle aussi le micro peut continuer à fonctionner mais pas la caméra.
> le tableau blanc aussi, quand l'élève voit le support partagé le système réduit déjà la vidéo, alors la vignette doit afficher
> l'avatar ou la photo avec le halo actuel pour dire qu'il parle mais pas la vidéo elle-même, etc. »

1. **Qualité** : la vidéo de l'enseignant et celle de l'élève qui parle montent au plus à « 420p ».
2. **Faire réciter** ferme les micros et les caméras des autres : déjà fait, inchangé.
3. **L'élève qui ne parle pas** : sa caméra se ferme automatiquement.
4. **Support partagé par l'enseignant** : sa caméra s'éteint automatiquement ; il peut la rallumer à la main.
5. **Règle générale** : toute action qui n'a pas besoin de la caméra la ferme automatiquement (support, tableau blanc, etc.).
6. **Sortir de la salle** (autre écran, application en arrière-plan) : le micro peut continuer, la caméra s'arrête.
7. **Support ou tableau blanc à l'écran** : les vignettes montrent l'avatar ou la photo, avec le halo actuel de la parole, jamais
   la vidéo elle-même.

## Règle technique qui en découle

Cacher une vidéo ne suffit pas : une vignette remplacée par un avatar doit **cesser de recevoir** la piste (désabonnement ou piste
désactivée), sinon les Go sont payés quand même. Une caméra fermée ne publie plus rien.

## Questions ouvertes au directeur (à trancher avant de coder)

- **« 420p »** n'est pas une taille standard. Les tailles toutes prêtes sont 360p (640 × 360) et 540p (960 × 540) ; une taille
  sur mesure de 748 × 420 est possible. Laquelle ?
- **« L'élève qui ne parle pas »** : sa caméra est-elle fermée **par défaut** et ouverte seulement quand il a la parole (Faire
  réciter, main levée acceptée), ou fermée après un temps de silence (combien de secondes) ? La seconde voie fait clignoter les
  caméras à chaque pause.

## État au 30/11/2026

- Rien n'est codé. Lot à part, une PR, dans `lib/core/video/` et `lib/features/salle/`, sur ordre du directeur.
- Relevé : la salle ne réagit pas aujourd'hui au passage en arrière-plan (aucune écoute du cycle de vie de l'application dans
  `features/salle` ni `core/video`). **Corrigé le 03/12** : le cycle de vie est écouté par `core/tc_classe/session_persistante.dart`
  (`didChangeAppLifecycleState`), qui appelle `premierPlan` du moteur ; mais le moteur ne coupait rien (« le moteur ne coupe rien en
  arrière-plan »).
- Hébergement de LiveKit sur nos propres serveurs : écarté pour l'instant (maintenance, plusieurs serveurs dans le monde).

## Ordre du directeur du 03/12/2026

> « Pour la vidéo, il faut que la résolution descende autour de 500 si possible. Pour les élèves, il faut voir. En tout cas il faut
> chercher des cas inutiles et couper automatiquement la vidéo. Quand le professeur partage un document, l'application doit
> automatiquement couper la vidéo et laisser l'audio ; le prof peut l'activer. Quand on fait réciter un élève, la vidéo des autres
> est coupée et seule la vidéo de l'élève peut être activée. Partout où on peut économiser de la bande passante, on le fait. La voix
> n'est pas négociable, le son, il ne faut pas le négliger. »

## Arbitré le 03/12/2026 (pilote, réversible ; lot C2, PR « C2 : vidéo sobre dans la salle »)

Ces arbitrages tranchent les deux questions ouvertes ci-dessus. Chacun se défait en changeant une ligne de
`lib/core/video/video_sobre.dart` ou de `optionsSalle()`.

1. **Taille** : capture **960 × 540** (`h540_169`, le préréglage standard le plus proche de 500), **600 kbit/s** au plus,
   **24 images par seconde**, pour toute caméra (l'enseignant et l'élève qui parle). Couches de simulcast 180p et 360p conservées,
   `adaptiveStream` et `dynacast` actifs. Pourquoi pas 888 × 500 : ce n'est pas un format de caméra ; sur Android et iOS la capture
   se rabat sur le format natif le plus proche (souvent 960 × 540, parfois 800 × 480, hors 16:9). Ce qui coûte, c'est le débit,
   plafonné à 600 kbit/s quelle que soit la taille.
2. **L'élève qui ne parle pas** : sa caméra peut publier (pour l'enseignant), mais **ses camarades ne la reçoivent pas** (avatar et
   halo de la parole à la place) ; l'enseignant, le tuteur et le contrôleur la reçoivent **en couche basse** (180p). Pas de
   coupure après un silence (aucun clignotement). `dynacast` suspend chez l'élève les couches que personne ne demande.
3. **Réciter ou main levée acceptée** (parole donnée) : seule la vidéo de l'élève qui a la parole est reçue, avec celle de
   l'enseignant, chez **tous** (enseignant compris). Fait vérifié le 03/12 : la règle 2 ci-dessus (« Faire réciter ferme déjà
   les caméras des autres ») était **inexacte** : depuis RECITATION-MICRO-SEUL (11/11/2026,
   `supabase/functions/_shared/recitation.ts`), le serveur ne ferme que les **micros** des camarades, leur caméra reste. C'est
   désormais le désabonnement de qui regarde qui coupe ces vidéos.
4. **Support partagé ou tableau ouvert pour la classe** : l'image de l'enseignant n'est plus envoyée, avec une annonce discrète
   ~~(« Caméra éteinte pendant le partage » ; « Touchez Caméra pour la rallumer »)~~ (texte remplacé le 04/12 : « Votre image n'est
   pas envoyée pendant le partage », voir l'arbitrage du 04/12 ci-dessous) ; renvoyée par lui, elle reste envoyée jusqu'à la fin
   de ce partage ; coupée par l'application, elle repart à la fin du partage, **sauf si la capture a été arrêtée après 2 minutes**
   (revue finale du 04/12 ci-dessous : il faut alors un geste). Support ou tableau **à l'écran** (et non la grille
   des visages), les vignettes des élèves montrent l'avatar et le halo, et leurs pistes vidéo sont **désabonnées** chez tous.
   **Écart à la règle 7, arbitré** : l'élève qui a la parole garde sa vidéo même support à l'écran (sinon « Faire réciter » sur la
   page du Coran perdrait l'image du récitant, la seule utile à ce moment).
5. **Arrière-plan ou autre écran de l'application** (appel gardé, barre « Séance toujours en direct ») : la caméra s'arrête, plus
   aucune vidéo n'est reçue, **le micro et le son reçu continuent** ; tout revient au retour.
6. **La voix ne change pas** : `defaultAudioCaptureOptions`, `defaultAudioPublishOptions` (32 kbit/s, priorité haute, sans DTX, RED
   actif) et `debitVoix` sont intacts (diff vide sur ces lignes).

## Décisions du pilote du 03/12/2026 (consigne 34 : plus de question au directeur, le pilote arbitre)

Retenues le 03/12/2026 par le pilote, à la revue de la PR #804. Elles valent décision jusqu'à un ordre contraire du directeur.

- **D-VS-1, retenue** : l'élève qui a la parole (récitation ou main levée acceptée) **garde sa vidéo pendant un partage**, support
  ou tableau à l'écran (écart assumé à la règle 7 ; point 4 ci-dessus).
- **D-VS-2, retenue** : l'enseignant (et le tuteur, le contrôleur) voit les élèves **en couche basse** dans la grille (180p) ;
  l'élève qui a la parole et l'enseignant restent en couche haute (point 2 ci-dessus).
- **D-VS-3, retenue** : la **couche basse** est la couche du bas de la diffusion (`VideoQuality.LOW`), avec le **plafond voulu** de
  l'envoi (540p, 600 kbit/s, 24 images par seconde ; point 1 ci-dessus). Une couche déjà reçue n'est jamais redemandée au serveur.

## Reprise du 03/12/2026 (revue du pilote, PR #804)

- **La voix d'abord** : au retour au premier plan, la reprise de la voix (`_reprendreAuRetour`) part tout de suite ; la politique
  vidéo n'est appliquée qu'après elle, et seulement salle **connectée ou rétablie** (`CoordinationSobre.auRetour`). Pendant une
  reconnexion, ni la caméra ni les abonnements ne sont touchés : l'application est retenue et passe au retour du lien.
- **La voix d'abord aussi pendant une reprise** (seconde revue) : après `RoomReconnectedEvent` et à la fin d'une reprise complète,
  le son et le micro sont rendus avant qu'aucune application ne touche la caméra (`CoordinationSobre.voixDAbord`) : le SDK publie
  une piste à la fois, une caméra ouverte avant ferait attendre le micro. Une voix qui échoue ou dépasse 8 s ne fige jamais la vidéo ;
  deux reprises qui se chevauchent n'appliquent qu'à la fin de la dernière (compteur). Une application de plus de 8 s n'est pas
  annulée : la file attend sa fin réelle (30 s au plus, le temps d'une demande de permission), puis relit l'état voulu seulement s'il a changé depuis son lancement (scène, lien, premier plan) et qu'aucune application
  n'attend déjà : une caméra prise par une autre application n'est pas retentée en boucle ; deux
  applications ne se croisent jamais. ~~Une coupure n'est levée qu'après une caméra effectivement rouverte.~~ Remplacé le 04/12
  (ci-dessous) : une reprise qui échoue lève la coupure et n'est jamais retentée seule.
- **La caméra rendue après une reconnexion complète** : une coupure qui finit sans salle est levée par le pilote
  (`IssueCameraSobre.renduePlusTard`), et la politique est relue à la fin de la reprise et après `RoomReconnectedEvent`.
- **La sortie remet tout** : la scène revient à l'ordinaire avec la coupure ; l'écran compare sa scène à celle du moteur.
- ~~**Une application à la fois** : toutes passent par une file (`CoordinationSobre.faire`).~~ Remplacé le 04/12 : deux files
  et un passage immédiat (ci-dessous).
- **Le rendu vidéo gardé** (revue de la PR #806) : `renduVideo` rend le même widget tant que la piste d'une identité est le même
  objet (`CacheRendus`) ; il est oublié au départ du participant, quand sa piste vidéo est dépubliée ou désabonnée, quand la
  politique ne la fait plus recevoir, à la fermeture de la salle (reprise) et à la sortie. La clé `piste.sid` ne distingue pas un
  réabonnement (même sid, piste neuve) : c'est le `didUpdateWidget` du lecteur du SDK qui y rattache la nouvelle piste. Avant, chaque dessin recréait
  le lecteur natif (une douzaine de fois pendant un changement de thème) : cause plausible du plantage, non prouvée.
- **« Instable » compte comme ouvert** : la salle y est connectée, seul le lien est mauvais (le SDK ne se reconnecte pas), et c'est
  précisément là que le repli du réseau baisse les vidéos ; le retenir aurait bloqué ce repli. Seuls `reconnexion`, la reprise
  complète et l'échec retiennent l'application.

## Revue adverse finale du pilote (04/12/2026, 05:25), règles tranchées et codées

1. **La voix d'abord, sans file.** Le repli du réseau (couche basse, puis désabonnement) et l'« audio seul » choisi par la personne
   s'appliquent **tout de suite**, hors de toute file (`CoordinationSobre.toutDeSuite`), comme sur `main` : jamais derrière une
   reprise de caméra qui attend une invite.
2. **Deux files distinctes.** Une pour la caméra locale (`CoordinationSobre.faire`), une pour les abonnements et la qualité des
   vidéos reçues (`faireVideos`). Une invite caméra ouverte ne retient plus aucun désabonnement.
3. **Entretiens.** Chez le candidat et l'intervieweur (`AccesSalle.rolesEntretien`), la vidéo reçue est `haute` des deux côtés ;
   seul le repli du réseau (ou l'« audio seul ») la baisse. Le rôle de qui regarde suffit (il vient du jeton signé).
4. **Une coupure automatique n'arrête plus la capture.** Partage, tableau, onglet caché, page quittée : la piste passe en
   sourdine (`stopCameraCaptureOnMute: false`, livekit_client 2.12.0), plus aucune image ne part, mais la capture continue ; la
   reprise lève la sourdine sans `getUserMedia`, donc sans invite, et le micro n'attend plus derrière elle dans la file de
   publication du SDK. Une coupure demandée par la personne (bouton Caméra, « audio seul ») arrête la capture comme avant (voyant
   éteint), même si la piste était déjà en sourdine (la piste est alors retirée). Une reprise automatique qui échoue quand même
   (capture arrêtée par le système, caméra prise) lève la coupure tout de suite et **n'est plus jamais retentée seule** (ni au
   changement de scène, ni par le repli, ni par une reprise de la salle) : la personne voit sa caméra éteinte, la pilule
   d'échec de caméra déjà existante dit la cause, et le bouton Caméra la rallume d'un geste.
   **Conséquence visible** : pendant une coupure automatique, le voyant de la caméra (ou le point vert d'iOS) reste allumé,
   puisque la capture continue ; aucune image ne part pour autant. **Limité à 2 minutes par l'arbitrage du pilote du 04/12
   (section suivante).**
5. **Contre-épreuves au niveau de la page** (`test/features/salle/video_sobre_salle_test.dart`) : la parole donnée et le tableau,
   avec la vraie `SallePage`.

## Arbitrage du pilote du 04/12/2026 : le voyant dit la vérité (enfants et parents)

1. **Pendant une coupure automatique, l'écran ne dit jamais « caméra éteinte » ni « caméra coupée ».** Il dit que l'image
   n'est pas envoyée : « Image non envoyée » sous le bouton Caméra (`videoSobre.imageNonEnvoyee`, dock de la salle, les trois
   tailles), « Envoyer de nouveau votre image » pour le lecteur d'écran, et l'annonce « Votre image n'est pas envoyée pendant
   le partage » (« Ton image… » quand la salle tutoie), en fr, en et ar. Les anciennes clés `cameraCoupeeTitre` et
   `cameraCoupeePartage` sont supprimées. Le bouton dit « Caméra éteinte » seulement quand la personne l'a éteinte (ou qu'une
   reprise a échoué).
2. **Le voyant reste allumé 2 minutes au plus.** Une coupure automatique qui dure plus de `AppDelais.coupureSansArretMax`
   (2 minutes) arrête la capture : la piste est retirée, le voyant s'éteint, l'image n'est toujours pas envoyée. ~~La reprise
   suivante refait alors un `getUserMedia`.~~ Remplacé par la revue finale du 04/12 (ci-dessous) : une capture arrêtée n'est
   **jamais** rouverte sans un geste de la personne. Le micro n'est jamais touché (ni par la coupure, ni par l'arrêt, ni par la reprise). Le minuteur tient
   tant qu'aucune image ne part, y compris quand la coupure est levée pendant un repli du réseau ; il tombe à la reprise, à
   son échec et au geste de la personne.

## Revue adverse du 04/12/2026 (après la tête 6e068f1e), quatre défauts corrigés

1. **Course entre « j'éteins ma caméra » et la coupure automatique.** Le pilote lit l'état **voulu** par la personne, plus
   `isCameraEnabled` (que le SDK ne change qu'au bout de sa file, parfois derrière le micro). Un geste porte un numéro, relu
   après chaque attente ; tant qu'il est en cours, aucune coupure ni reprise automatique ne passe, et la politique est relue à
   sa fin. Une coupure automatique ne rallume jamais une caméra que la personne a éteinte.
2. **Fin du repli du réseau et fin de l'« audio seul ».** La caméra est rendue par la reprise sobre (`CameraSobreSdk.reprendre`),
   dans la file de la caméra : une capture qui tourne encore n'est que sortie de sourdine, sans `getUserMedia`, sans retenir le
   micro. Un échec n'est pas retenté. Le repli éteint la caméra (capture arrêtée, voyant éteint). Il ne reste aucun appel direct
   à `setCameraEnabled(true)` hors de `CameraSobreSdk`.
3. **Retour de veille sur iOS.** Une capture figée par le système (`MediaStreamTrack.muted`) n'est pas « sortie de sourdine » :
   elle est rouverte (`getUserMedia`), même règle d'échec.
4. **Firefox.** « Éteindre » (geste ou « audio seul ») arrête la capture même quand le SDK ne le fait pas à la sourdine
   (`skipStopForTrackMute`) : une capture encore active est retirée, le voyant s'éteint.

Tests : `test/core/video/video_sobre_test.dart`, groupes « le voyant dit la verite : 2 minutes au plus » et « revue adverse du
04/12 (points 1 a 4) », chacun avec sa contre-épreuve. Ils prouvent contre un faux SDK seulement.

## Revue adverse finale du 04/12/2026 (après la tête 2a62d087), huit défauts, arbitrage du pilote

Priorité : la vie privée des enfants (jamais une caméra qui repart sans geste) et la voix intacte.

1. **Une capture arrêtée après 2 minutes n'est jamais rouverte sans un geste.** À la fin du partage, au retour sur la page, au
   retour du lien, à la fin du repli ou de l'« audio seul » : aucun `getUserMedia`. L'image reste non envoyée
   (`RaisonCoupureCamera.aRallumer`) et une annonce dit « Votre image n'est pas envoyée » ; « Touchez Caméra pour envoyer de
   nouveau votre image. » (« Ton image… », « Touche Caméra… » quand la salle tutoie ; fr, en, ar). Le bouton Caméra la rouvre
   d'un geste. Une capture seulement en sourdine (moins de 2 minutes) reprend seule, comme avant. Le micro passe tout de suite.
2. **« Image non envoyée » est le mot visible** partout où le bouton porte un nom, au même endroit, avec la même icône barrée :
   colonne nommée de l'ordinateur (enseignant, 1280 et 1440). ~~Sous 840 points, toute la barre passe en icônes.~~ Remplacé
   par l'arbitrage du 04/12 « barre sous 840 » ci-dessous.
3. **Captures** (`docs/current/captures/E2E/C2-VIDEO-SOBRE/`) : caméra du faux moteur coupée avant la capture ; 390, 412, 1280,
   1440 ; thème sombre ; arabe ; image à renvoyer ; élève mineur tutoyé.
4. Ce document est aligné sur le code (textes barrés ci-dessus).
5. **La reprise relit tout quand sa tâche passe** (`_rendreCameraMaintenant`) : un « Éteindre » donné pendant que la file est
   occupée laisse la caméra éteinte ; une salle remplacée entre-temps n'est pas touchée.
6. **Un arrêt de 2 minutes retenu pendant une reconnexion ou une reprise de la voix est rejoué** au retour du lien.
7. **Contre-épreuves de page** : le faux moteur des tests de page fait tourner le vrai `PiloteCameraSobre`, note chaque sourdine,
   arrêt et `getUserMedia`, et remplit les abonnements par `qualiteVideoRecue`.
8. **Variante tutoyée** `videoSobre.envoyerImageTutoie` (« Envoyer de nouveau ton image »), en fr, en et ar.

Tests : `test/core/video/video_sobre_test.dart` et `test/features/salle/video_sobre_salle_test.dart`, chaque point avec sa
contre-épreuve. Contre un faux SDK seulement.

## Arbitrage du pilote du 04/12/2026 : barre sous 840 (consigne 32, rien ne bouge sans ordre du directeur)

1. **Sous 840 points, la barre de l'enseignant ne passe jamais en icônes à cause de la coupure.** Elle garde ses noms, comme sur
   `main` ; la case de la caméra garde « Caméra » avec l'icône barrée (`DockSeance.imageDansLeNom: false` dans
   `BarreCommandesTelephone`). C'est l'annonce qui dit « Votre image n'est pas envoyée » ; le lecteur d'écran dit « Envoyer de
   nouveau votre image » (ou « ton image »). À 840 points et plus (colonne de l'ordinateur), le nom reste « Image non envoyée ».
2. **L'annonce n'est jamais recouverte et ne recouvre pas la capsule.** Au téléphone, la capsule de la vidéo de l'enseignant est
   marquée `EviteParAnnonce` (`annonce_geste.dart`) : l'annonce se pose sous elle, à sa place réservée, entière ; la capsule et les
   autres éléments ne bougent pas. Avant, l'annonce passait par-dessus la capsule (et les captures la montraient avant son entrée).
   Sans capsule (élève, ordinateur), l'annonce reste en tête, comme avant.

Tests : `test/features/salle/video_sobre_salle_test.dart` (390, 412 et 768 : noms gardés, aucun nom coupé ; 390 et 412 : aucun
recouvrement entre l'annonce et la capsule ; chacun avec sa contre-épreuve) et `test/features/salle_seance/annonce_evitee_test.dart`.
Captures 390 et 412, en clair, en sombre et en arabe.

## Ce qui est codé le 03/12/2026 (lot C2, branche `claude/jolly-turing-urmofs-c2-video`)

État : **présent dans le code, testé localement**. Pas testé sur staging, pas déployé, pas prouvé par le directeur.

- **LA politique, à un seul endroit** : `lib/core/video/video_sobre.dart` (`qualiteVideoRecue`, `coupureCamera`,
  `PiloteCameraSobre`, `SceneVideo`). `video_camarades.dart` (`videoRecue`, `accorderAbonnementsVideo`) n'en est plus qu'une lecture.
- **Moteur** (`livekit_session_provider.dart`) : capture `captureCamera` ; `reglerSceneVideo` ; `_appliquerSobre` (caméra puis
  abonnements, pour **tous** les rôles, plus seulement l'élève) ; le repli du réseau et l'« audio seul » passent par la même
  politique (plafond) ; `premierPlan` coupe et rend ; `renduVideo` ne rend rien de ce que la politique ne fait pas recevoir.
- **Écran** (`salle_page.dart`) : la scène (`partage`, `vignettesSeulement`, `paroleDonnee`, `salleAffichee`) est calculée à un seul
  endroit et posée au moteur ; la page fermée pendant un appel gardé pose `salleAffichee: false` ; ~~l'annonce de la caméra
  coupée~~ l'annonce de l'image non envoyée (arbitrage du 04/12) et celle de l'image à renvoyer (revue finale du 04/12).
  `videoMontree` (`media_salle.dart`) et `SceneClasse` lisent la même scène.
- **Tests** : `test/core/video/video_sobre_test.dart` (chaque cas : rien de spécial, support, tableau, réciter, main levée,
  arrière-plan, autre écran, repli, rallumage par l'enseignant, caméra fermée par la personne), `video_camarades_test.dart`,
  `reglages_salle_test.dart`, `test/features/salle/video_sobre_vignettes_test.dart` (avatar et halo à la place de l'image).
- **Limite connue** : c'est le client qui choisit ses abonnements (comme CAMARADES, journal D-040) ; un client modifié pourrait encore
  s'abonner. Fermer cela côté serveur demanderait des permissions de piste posées par le serveur (pas de migration dans ce lot).

## Estimation avant / après, séance type (1 enseignant, 6 élèves, 90 min)

**Estimation, non mesurée.** La mesure réelle se lit dans le tableau de bord LiveKit (volume descendant par salle) ; seul le
directeur y a accès. À relever une semaine avant et une semaine après la mise en production.

Hypothèses : LiveKit facture le volume **descendant** (reçu par les participants), pas l'envoi ; 4 élèves sur 6 caméra allumée ;
60 % du temps un support (page du Coran) est à l'écran, 40 % la grille des visages ; un élève récite (ou a la parole) 50 % du
temps ; couches simulcast au débit du SDK (180p ≈ 0,16 Mbit/s, 360p ≈ 0,45, 540p ≈ 0,6, 720p ≈ 1,0 à 1,2) ; une vignette reçoit en
moyenne ≈ 0,28 Mbit/s (`adaptiveStream`). « Avant » = le code de `main` du 03/12 (CAMARADES compris : un élève ne reçoit déjà que
l'enseignant et le récitant) ; ce n'est donc pas la ligne « Actuel » de l'étude du 30/11, qui supposait que chacun reçoit tout.

| Flux reçu | Avant | Après |
| :--- | ---: | ---: |
| Vidéo de l'enseignant vers 6 élèves | ≈ 3,5 Mbit/s (720p en grand 40 %, vignette 60 %) | ≈ 1,4 Mbit/s (540p, coupée pendant le support) |
| Vidéos des élèves vers l'enseignant | ≈ 0,7 Mbit/s | ≈ 0,3 Mbit/s (couche basse, rien pendant le support, le récitant seul) |
| Vidéo du récitant vers 5 camarades | ≈ 0,7 Mbit/s | ≈ 0,6 Mbit/s (plafond 540p) |
| **Vidéo, total** | **≈ 4,9 Mbit/s, ≈ 3,3 Go par séance** | **≈ 2,3 Mbit/s, ≈ 1,6 Go par séance (≈ − 52 %)** |
| Voix (inchangée) | ≈ 0,8 Mbit/s, ≈ 0,6 Go | ≈ 0,8 Mbit/s, ≈ 0,6 Go |
| **Séance, total** | **≈ 3,9 Go** | **≈ 2,2 Go (≈ − 44 %)** |

Sur le forfait Ship (250 Go descendants par mois) : ≈ 65 séances avant, ≈ 115 après. Non comptés : l'arrière-plan et les autres
écrans (gain en plus), les élèves au téléphone dont la vignette montre l'enseignant et non le récitant (`adaptiveStream` suspend
alors la piste du récitant : gain en plus), un enseignant qui rallume sa caméra pendant le support (gain en moins).

## Non prouvé, à vérifier sur appareil (03/12/2026, mis à jour le 04/12/2026)

- **La reprise sur Safari et Firefox n'est toujours pas prouvée sur un appareil réel.** Depuis le 04/12 (point 4 ci-dessus), la
  reprise après une coupure automatique ne redemande plus la caméra : elle lève la sourdine d'une capture qui tourne encore. Ceci
  est prouvé contre un faux SDK seulement ; le point reste à prouver par le directeur en séance : Safari (iPhone, Mac, PWA iOS) et
  Firefox, un partage puis sa fin, et un onglet caché puis rouvert, sans aucune invite et sans attente du micro.
- Safari iOS (PWA) en arrière-plan : le système peut arrêter la capture lui-même ; la reprise refait alors un `getUserMedia`, et un
  échec n'est plus retenté (la personne rallume d'un geste). Non prouvé sur appareil.
- Le voyant de la caméra reste allumé 2 minutes au plus pendant une coupure automatique (arbitrage du pilote du 04/12), puis
  s'éteint : prouvé contre un faux SDK seulement ; à vérifier sur appareil (Chrome, Safari iPhone, Firefox), voyant compris.
- Firefox : le retrait de la piste à l'extinction (voyant éteint) et sa recréation au geste suivant ne sont prouvés que contre
  un faux SDK qui imite `skipStopForTrackMute`.
- `rePublishAllTracks` du SDK (reprise complète du lien) avec la caméra coupée par le pilote : elle ne doit pas revenir seule.
- Après 2 minutes de coupure, aucune caméra ne repart sans geste (revue finale du 04/12) : prouvé contre un faux SDK seulement ;
  à vérifier sur appareil, voyant compris, en particulier après une reprise complète du lien.
- ~~Au téléphone, l'annonce de l'enseignant passe sous sa capsule vidéo.~~ Corrigé par l'arbitrage du 04/12 « barre sous 840 ».
