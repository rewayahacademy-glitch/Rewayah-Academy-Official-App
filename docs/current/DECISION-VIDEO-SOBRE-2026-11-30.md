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
  `features/salle` ni `core/video`).
- Hébergement de LiveKit sur nos propres serveurs : écarté pour l'instant (maintenance, plusieurs serveurs dans le monde).
