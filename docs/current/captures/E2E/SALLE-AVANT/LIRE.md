# SALLE-AVANT : R-12 et L17 (avant-salle, attente avec Praxis, pause), preuve du 11/12/2026

**Ce qui est faux, non fait ou non prouvé, d'abord.**

- Ces images viennent de **tests widget** (la vraie `SallePage` ou l'écran seul, un essai factice dont l'image est une
  silhouette de démonstration, un faux son), pas d'un navigateur. **Rien n'est prouvé sur une vraie caméra, un vrai micro,
  un vrai haut-parleur, ni sur Safari iPad ou Android.** Le script `tool/e2e/` n'a pas été rejoué. Aucune ligne n'est « passée ».
- « Écouter un son » joue une note de 440 Hz (0,6 s, générée en mémoire, `just_audio`) sur la **sortie par défaut** de l'appareil.
  Elle ne se **choisit** pas (c'est du moteur vidéo : SALLE-1E point 8, resté ouvert). Non prouvé sur un navigateur ni un
  téléphone (sur iOS, `StreamAudioSource` passe par un petit serveur local : à essayer).
- Fermer la caméra l'éteint (`stop` + `dispose` de la piste) ; couper le micro le **mute** (`mute(stopOnMute: false)`, la piste
  reste ouverte). Non vérifié que le voyant du micro s'éteint, ni que la réouverture de la caméra marche sur tous les
  navigateurs (un échec la laisse fermée).
- Le nom de l'appareil choisi (« Caméra avant ») lit `getSettings()['deviceId']` de la piste : non vérifié sur un vrai appareil.
- **Pas de test « dès 20 minutes avant »** : cette fenêtre (T-20 à T-5, heure du serveur par `ancre.a()`, jamais l'appareil
  seul) existait déjà (C1-FENETRE, #813) ; ce lot n'y touche pas. Elle reste non prouvée en production.
- **NON FAIT, demandé par la spec D3 §7** : les **trois barres de connexion** et « La voix passera avant l'image » (le réseau n'est
  pas mesuré avant la salle, F-29/F-76) ; le bouton **« Rejoindre à HH:mm » inactif** (le projet interdit un bouton grisé :
  l'heure d'ouverture est dite, le bouton arrive à l'ouverture) ; l'en-tête avec l'**enseignant** (seul le nom de la Classe est
  dit, quand la salle le connaît : sur ces captures il est vide, car le harnais ne le sert pas) ; **« Ouvrir les réglages »**
  (une page web ne peut pas les ouvrir : la phrase dit où aller) ; les **anecdotes** validées par le directeur (les conseils
  actuels restent) ; l'état « chargement (squelette) » n'est qu'une phrase (« Ouverture de la caméra et du micro… »).
- **NON FAIT, demandé par la spec D3 §6 et §9** : **la pancarte de Praxis** à l'entrée, et ses **gestes neufs** (tenir une
  pancarte, boire, tenir le cadran, frapper à la porte, tendre l'oreille). La compétence `praxis-rewayah` impose de les
  **montrer au directeur avant d'entrer dans l'application** : je n'ai donc dessiné aucun geste. Praxis est le Praxis
  unique de `core/vivant/` (`AvatarPraxisCandidat`), avec ses humeurs existantes (calme, heureux, curieux, yeux fermés) ; ses
  yeux ne changent pas. La situation de l'attente (« Vous êtes le premier arrivé », « 3 élèves vous attendent », remplaçant,
  report) n'est **pas** faite : seules les trois étapes de l'entrée que le moteur connaît (matériel, ouverture, connexion)
  sont dites par Praxis. Aucune phrase n'invente une situation.
- **Pause : ce qui est fait et ce qui ne l'est pas.** La scène prend l'écran quand le **serveur** dit que la pause est en cours
  (`PauseSeance.statut`), avec Praxis, l'heure de reprise servie, le compte à rebours (calculé sur l'ancre du serveur ;
  **sans ancre mesurée : aucun compte**, seulement l'heure de reprise) et une réplique toutes les 20 s, jamais deux fois de suite.
  **NON FAIT : la fermeture des micros et des caméras de tous pendant la pause** (c'est au serveur de visio de la tenir ; la
  scène n'affirme donc rien à ce sujet), « Ajouter 2 min » (absent du contrat du serveur), l'annonce 5 s avant, « Une personne
  qui entre pendant la pause arrive sur la scène » non testée. Chez l'élève, la pause arrive par le relais de la séance
  (`pauseRecue`) : **non capturée** (seul l'enseignant l'est dans la vraie salle ; l'élève et l'enfant le sont sur la scène seule).
  Les **répliques de Praxis sont des propositions** (spec D3 §5), à faire valider par le directeur avant `TEXTES-VALIDES/`.
  La pause de prière n'a aucune plaisanterie.
- Hors ligne pendant la pause, et pause finie côté serveur sans que l'appareil le sache : non testés.
- La fenêtre « autre appareil » (PDF p. 4) est corrigée sur ordinateur (boutons à leur taille, au bord de fin, Refuser puis
  Accepter) ; au téléphone elle reste en colonne pleine largeur. Seule « Accepter / Refuser » est capturée ; l'attente du
  second appareil et la carte « cession » reçoivent le même rangement, sans capture.

## Ce qui bouge

- `lib/features/salle/avant_salle.dart` : deux interrupteurs (caméra, micro) avec leur état en toutes lettres, l'appareil choisi
  lisible, « On vous entend », « Écouter un son », le nom de la Classe, et, sur ordinateur, l'essai sur toute la largeur
  (image à gauche, réglages à droite) sous la ligne « heure + Praxis ». Praxis dit l'étape de l'entrée.
- `lib/features/salle/essai_materiel.dart` : `PistesReglables` (fermer la caméra, couper le micro), `SonDeTest`.
- `lib/features/salle/scene_pause.dart` (nouveau), `scene_classe.dart`, `salle_page.dart` : la scène de la pause.
- `lib/features/salle/passage_second_appareil.dart` : la fenêtre.
- `lib/features/candidature/praxis_candidat.dart` : trois humeurs de plus (celles de `PraxisVivant`).
- Textes : `avantSalle.reglages.*`, `avantSalle.cameraCoupee`, `microCoupe`, `microEntendu`, `ecouterSon`, `sonJoue`,
  `sonEchec`, `classeDe` (et leurs variantes `tu`), `salle.scenePause.*` ; fr, en, ar.
- Aucun fichier supprimé, aucune migration.

## Une ligne par fonction

| Fonction | Verdict | Preuve |
| :-- | :-- | :-- |
| Interrupteur caméra : ferme, dit « fermée », rouvre | VU (tests) / NON VU (navigateur) | `test/features/salle/avant_salle_r12_test.dart` ; `*-a2-camera-fermee.png` |
| Interrupteur micro, barre à 0, « On vous entend » | VU (tests) / NON VU (vrai micro) | idem ; `*-a3-micro-coupe.png`, `*-a4-entendu-et-son.png` |
| Appareil choisi lisible | VU (tests) / NON VU (vrais libellés) | idem |
| « Écouter un son » | VU (faux son) / NON VU (vraie sortie) | `*-a4-entendu-et-son.png` |
| Refus du navigateur (micro, ou caméra seule), en une phrase vraie | VU (tests) | `*-a5-refus.png`, `*-a6-camera-refusee.png` |
| Chargement, hors ligne | VU (tests) | `*-a7-chargement.png`, `*-a8-hors-ligne.png` |
| Ordinateur : tout l'essai sans défiler à 1280 x 800 et 1440 x 900 | VU (tests) | `1280x800-*-a1-avant-salle.png`, `1440x900-*` |
| Praxis dit l'étape de l'entrée | VU (tests) | `*-b1-attente-praxis.png` |
| Scène de la pause (compte, reprise, réplique, dernière minute, reprise, prière) | VU (tests) | `*-c1` à `*-c4` ; `*-enseignant-*-c5-salle-en-pause.png` (vraie salle) |
| Fenêtre « autre appareil » centrée | VU (tests) | `*-d1-fenetre.png` |
