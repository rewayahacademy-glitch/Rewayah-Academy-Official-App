# Contrat de comportement : une seule application (13/12/2026)

Ordre du directeur (13/12/2026) : « tout ce que tu fais c'est comme si tu prenais chaque composant
d'une autre application et les regroupais ensemble sans aucune cohérence ni concordance. C'est pour
cela que cette notice violette est placée là, si tu voyais tout comme une seule entité tu allais
automatiquement voir qu'elle ne devrait pas être là. » Et : « Tu me fais faire des actions fantômes
mais qui ont des conséquences réelles. »

Ce document est **le** point d'entrée sur le comportement des éléments : retours après un geste,
liens entre les surfaces, gestes, états. Il ne remplace pas les décisions qu'il relie ; il les met
ensemble, tranche leurs trous et leurs contradictions, et prévaut sur elles là où il tranche. Il
vaut pour tout écran de tout rôle. Arbitrage du pilote (ordre du directeur du 13/12 : « tu
arbitres »), sur les standards cités entre parenthèses.

Sources reliées : `PARCOURS-ENSEIGNANT/CONTRAT-NAVIGATION.md` (20/11, surfaces, touchers, retour,
sélection), `DECISION-FLUIDITE-2026-11-07.md` (courant ou sensible), `DECISION-ANNONCES-NOTIFS-2026-11-21.md`
(cloche, panneau, états d'une annonce), `DECISION-LISTES-2026-10-23.md`, `DECISION-DEFILEMENT-2026-11-01.md`,
`REPRISE-2026-12-10/REFERENCE-UX.md` (salle), `DESIGN-GOV-2026-09-26.md` (délais d'attente).

## 0. La loi unique

**La vérité d'un geste s'écrit sur l'objet, pas dans un message.** Quand quelque chose change (une
demande prise en charge, un élève placé, un paiement reçu), l'objet le dit lui-même, en mots, à sa
place habituelle et pour toujours : « Prise en charge par vous, aujourd'hui à 6 h 35 ». Un message
n'est que l'écho de ce changement ; si on le rate, on ne perd rien. (Nielsen n° 1, visibilité de
l'état du système.)

Conséquence : avant d'ajouter un message, l'agent écrit d'abord où l'objet montre son nouvel état.
S'il ne trouve pas, c'est l'objet qui manque, pas le message.

## 1. Gestes : rien d'automatique qui compte

1. **Regarder n'écrit jamais.** Ouvrir une page, un volet, une notification, un dossier, faire
   défiler, rechercher : aucune écriture en base, sauf la marque « vu » d'une notification ou d'un
   message. Une prise en charge, une acceptation, un placement, un changement d'état ne se font
   que par un toucher sur un bouton qui porte ce verbe.
2. **Une notification informe, elle n'agit pas.** Elle ouvre l'objet concerné (CONTRAT-NAVIGATION
   §2). Ce qu'il faut faire y est un bouton, avec son verbe. Un élément du tableau de bord qui a
   l'air d'une information ne déclenche jamais d'action en un toucher ; ce qui demande un geste est
   rangé dans « À faire », et le bouton dit le geste.
3. **Courant ou sensible** (DECISION-FLUIDITE) : courant = affiché tout de suite, retour arrière
   si le serveur refuse ; sensible (argent, compte, droits, suppression, présence, cahier) =
   attendu, bouton en attente, délai maximal, puis « résultat inconnu, vérifier ». En cas de doute,
   sensible.
4. **Toute écriture faite par le système à la place d'une personne** (rappel automatique,
   regroupement, relance) est nommée sur l'objet comme telle : « fait par l'application, le… ».
   Jamais au nom d'une personne qui n'a rien touché.

Appliqué le 13/12 : « Prise en charge » d'une demande de créneau devient un bouton. La ligne
« ouvrir la demande suffit » de `GESTION-CLASSES/CYCLE-DEMANDE-CRENEAU.md:31` est caduque.

## 2. Retours : une place, une forme

| Ce qui arrive | Où on le lit | Combien de temps |
| :--- | :--- | :--- |
| Un geste a réussi | Sur l'objet (§0), **et** un avis en haut (`AvisFlottant`) qui le redit et propose « Annuler » si c'est réversible | L'objet : pour toujours. L'avis : 6 s, compteur arrêté tant que le pointeur ou le focus est dessus et tant que l'onglet est caché ; croix pour le fermer avant |
| Un geste a échoué | Sur le bouton (il revient à son état) **et** un avis en haut qui reste jusqu'à ce qu'on le ferme : ce qui manque, la cause, quoi faire | Jusqu'à fermeture |
| Résultat inconnu (délai dépassé) | Sur le bouton : « Résultat inconnu », avec « Vérifier » | Jusqu'à vérification |
| Une erreur de saisie | Sous le champ, au moment où on quitte le champ ou envoie | Tant que l'erreur existe |
| Un événement venu d'ailleurs (nouveau message, mise à jour, réseau coupé) | Avis en haut, ou la cloche (DECISION-ANNONCES-NOTIFS) | Selon cette décision |

- **Un seul canal de message : l'avis en haut**, par-dessus, toujours dans la vue, un seul à la fois,
  annoncé aux lecteurs d'écran (WCAG 4.1.3). Il ne pousse rien (CONTRAT-NAVIGATION §1).
- **Plus de message posé dans le contenu** : `LocalFeedback`, qui s'affichait à l'endroit du
  changement, donc hors de la vue quand on a défilé, cesse d'être un canal à part. Son API reste
  pour ne pas toucher 48 écrans, mais il passe par la couche des avis (une seule correction, dans
  le composant).
- **Six secondes et pas trois** : le délai le plus court de la fourchette 4 à 10 s déjà admise pour
  la salle (REFERENCE-UX B4) qui laisse lire une phrase de dix mots à quelqu'un qui regardait
  ailleurs ; et il ne court pas pendant qu'on le regarde ou que la page est cachée (WCAG 2.2.1).
  Ce délai ne vaut que parce que l'objet garde la trace (§0). La salle de cours garde ses règles
  propres (rien sur la scène).

## 3. Liens : qui ouvre quoi

CONTRAT-NAVIGATION §2 à §7 s'applique tel quel. Contradiction tranchée : pour une ligne de liste,
`DECISION-LISTES` (23/10) dit « le dossier en page », CONTRAT-NAVIGATION (20/11) dit « le volet
d'aperçu ». **Le plus récent prévaut : le volet**, puis « Ouvrir le dossier » mène à la page. Tant
qu'une liste n'a pas son volet, elle ouvre la page, et ce n'est pas un défaut à corriger seul :
c'est un lot de liste entier.

Après un geste (§7 du contrat) : on reste où l'on est, l'objet change d'état, **tous les compteurs
et toutes les listes qui le montrent changent avec lui** (un filtre « À traiter » ne garde pas une
ligne traitée, et la ligne traitée est trouvable dans le filtre de son nouvel état).

## 4. États

Toute surface a ses états chargement, contenu, vide, erreur, hors connexion (CLAUDE.md), dits en
mots (CONTRAT-NAVIGATION §8, délais de DESIGN-GOV : squelette après 180 ms, explication à 8 s,
état récupérable à 20 s). **Tout objet a de plus son état métier écrit en une phrase** (qui, quoi,
depuis quand), et cette phrase est la même sur la ligne, le volet, le dossier et la notification.
(Nielsen n° 4, cohérence.)

## 5. Contrôle avant de dire qu'un écran est fini

La PR répond, pour chaque geste de l'écran :

1. Quel toucher le déclenche ? (Aucune réponse = geste fantôme, interdit.)
2. Où l'objet montre-t-il son nouvel état, et avec quelle phrase ?
3. Quel avis le redit, et quelle place sur l'écran a-t-il quand la page est défilée en bas ?
4. Quelles listes et quels compteurs changent ailleurs ?
5. Que voit-on si le serveur refuse, ou ne répond pas ?
