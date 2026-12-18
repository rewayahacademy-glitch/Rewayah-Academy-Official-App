# H11-TER : les derniers boutons montrent leur attente (18/12/2026)

Directeur, 18/12/2026 : « les états de chargement partout […] tu en as supprimé quelques-uns » (règle 9 de `CLAUDE.md`,
`DECISION-FLUIDITE-2026-11-07.md`). Suite de H11 et H11-SUITE : les 25 gestes que l'inventaire laissait sans attente
reconnue. Branche `claude/h11-ter-gestes`, PR brouillon vers `main`. **Aucune migration.** Aucun fichier neuf sous `lib/`.

## 0. D'abord : ce qui est faux, bloqué ou non prouvé

- **Rien n'est prouvé en production.** Tests de widgets et captures seulement ; « fait » attend la preuve du directeur.
- **Les captures de la salle montrent un instant de la glissade au téléphone** : la page glissée est partie et reste
  blanche jusqu'à son retour (existant, délai `pageGlisseeSansReponse`), l'avis en haut dit déjà la cause. Je n'ai pas
  changé ce mouvement.
- **Le tour de page partagé n'est pas posé « tout de suite »** : la page de la classe vient du canal de la salle, pas
  d'un état local ; je ne peux pas la montrer avant que la salle ne la confirme sans la faire mentir. Elle attend, un
  seul envoi à la fois, et si la salle refuse, la page revient et la phrase le dit. Aujourd'hui l'attente (page en
  préparation) existait déjà.
- **Le panneau de l'enseignant (`panneau_enseignant.dart`) n'a pas d'anneau** : ses commandes se grisent déjà pendant
  l'envoi, un seul geste à la fois, l'échec va en haut. L'anneau demanderait de toucher `BarrePrecedentSuivant`
  (composant partagé hors de ma zone). Non fait.
- **La carte de pause (`DynamiqueChrono`) n'a pas d'anneau** (hors zone) : seulement un seul envoi à la fois et sa
  phrase existante.
- **Les 19 gestes de la table « relus à la main » de l'outil d'inventaire sont ma lecture**, pas une mesure : le passage
  de 25 à 0 « sans attente » vient surtout de cette table (§4). Ce qui est prouvé par un test, c'est §3.
- **`LienFleche` et `LigneRubrique` avaient déjà `enCours` depuis H11-SUITE** : je ne les ai pas modifiés, j'ai seulement
  branché ceux qui ne l'utilisaient pas (dossier élève « Relancer », page Élèves « Retirer », « Annuler » d'un revenu).
- **Contre-épreuve faite** pour la salle, l'avant-salle, la ville, les « J'aime » du guide et le trait annulé (tests
  rouges sans le code, verts avec). Pas faite pour les réponses du guide, le retrait d'un élève, la relance d'une
  famille et l'annulation d'un revenu.
- **Un test de la salle dépend de l'heure de la machine** (déjà signalé par H11-SUITE, non touché).
- **Un geste n'a pas été vu faux, mais l'inventaire était trompé** : `majorite_etape`, `pays_versement_portail`, les deux
  panneaux de la réserve et de la délégation, l'essai de notification portaient déjà leur attente ; rien changé.

## 1. Ce qui change, en mots simples (pour la page du directeur)

- **Entrer dans la salle** : le bouton « Rejoindre la salle » montre un petit cercle qui tourne tant que l'entrée n'est
  pas faite, et un second appui ne fait pas entrer deux fois.
- **Pendant le cours, l'enseignant** : couper un micro, faire réciter, réadmettre un élève, mettre en pause, présenter,
  cacher, ranger, tourner la page ne partent qu'une fois à la fois. Si la salle ne confirme pas, une phrase en haut de
  l'écran le dit (« La page n'a pas tourné pour la classe », « Retour en salle non confirmé pour Yusuf »…) et le geste
  peut être refait. Rien ne bouge de place ni de couleur.
- **Écouter un son** (essai avant la salle) et **annuler un trait** au tableau : un seul envoi, un cercle ou une phrase
  si ça ne passe pas.
- **Candidat** : l'enregistrement de la ville montre « Enregistrement de votre ville en cours » ; un « J'aime » du guide
  ne part pas deux fois.
- **Direction** : « Retirer » un élève, « Relancer la famille », « Répondre » à un commentaire du guide, « Annuler » un
  revenu montrent un cercle ; un refus est dit en haut de l'écran au lieu de passer en silence.

## 2. Décisions pour la salle (écrites ici, à reprendre dans la page du directeur)

- **Entrer = geste sensible** (c'est la présence) : il attend avec l'animation commune.
- **Commandes en direct = gestes courants** : elles se voient tout de suite quand l'état est local, reviennent si le
  serveur ou la salle refuse, et la cause vraie tient en une phrase en haut.
- **Un geste à la fois**, par élève ou par commande : un double appui n'envoie jamais deux fois.
- **Rien ne change de place, de forme ni de couleur au repos.**

## 3. Chaînes par geste (bouton, serveur, objet, autres rôles, retour arrière)

| Geste | Chaîne |
| :- | :- |
| Rejoindre la salle | bouton avec anneau, un seul appui → accès vidéo → la personne est présente, l'enseignant la voit dans la salle ; refus : l'anneau s'efface, la phrase d'entrée existante |
| Couper le micro, réadmettre, faire réciter, terminer la récitation | un envoi par élève → salle → l'élève est coupé, réadmis ou récite, tous le voient ; refus : phrase en haut (`gesteEchecTitre`, `readmettreEchecTitre`, `recitationEchec`) |
| Mettre en pause | un envoi → la salle ; refus : phrase existante |
| Présenter, cacher, ranger, tourner la page | un envoi → la classe voit la page ; refus : la page ou le document reste comme avant, phrase `pageEchec`, `partageEchec`, `cacherEchec`, `fermerEchec` |
| Écouter un son | anneau sur le lien, un seul essai |
| Annuler un trait | un envoi → le trait disparaît pour tous ; refus : le trait reste, phrase `traitEchec` |
| Ville du candidat | choix → enregistrement (anneau + phrase) → la direction lit la ville ; refus : phrase `lieu.echec` en place |
| « J'aime » du guide | un seul envoi à la fois |
| Retirer un élève, relancer une famille, répondre à un commentaire, annuler un revenu | anneau sur le bouton ou le lien, un seul envoi, refus dit en haut |

## 4. Inventaire (`python3 tool/inventaire_gestes.py --resume`)

| | gestes | a (attente) | b (tout de suite) | c (rien) | ? |
| :- | -: | -: | -: | -: | -: |
| Avant (main après H11-SUITE) | 312 | 273 | 14 | 19 | 6 |
| Après | 311 | 285 | 26 | 0 | 0 |

L'outil est heuristique. J'ai ajouté 20 lignes à sa table `RELUS_A_LA_MAIN`, chacune avec sa raison (le fichier de
l'outil n'était pas dans la zone nommée, je l'ai pourtant modifié : à relire).

## 5. Tests et vérifications

Tests ajoutés : salle (4), avant-salle (Rejoindre, son), ville (2), « J'aime » du guide, réponses du guide, retrait d'un
élève, relance d'une famille, annulation d'un revenu (2), trait annulé. Captures R3 (vraies polices) dans
`docs/current/captures/E2E/h11-ter-gestes/` : entrer, page refusée en salle, ville en attente, à 390 fr, 1440 fr et
1440 ar. Textes nouveaux en fr, en, ar (`salle.gestes.*Echec*`, `lieu.enregistrement`).
