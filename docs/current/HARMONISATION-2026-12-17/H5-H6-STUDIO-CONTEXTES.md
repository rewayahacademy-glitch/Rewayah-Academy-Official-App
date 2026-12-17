# H5-H6 : le collaborateur invité travaille sans erreur ; on ne sort jamais d'un espace par accident

Directeur, 17/12/2026 : « du côté des collaborateurs, inviter quelqu'un, il y a beaucoup trop de problèmes […] Quand la
personne invitée se connecte sur son interface, beaucoup de choses ne se chargent pas, ça donne des erreurs, ça dit que
les infos ne se chargent pas et tout. Tu relances à l'infini, ça ne marche pas. Donc cette interface, elle doit être
impeccable, correcte, jolie. Et surtout le switch entre compte personnel de l'enseignant et son interface studio, là où il
travaille pour les tâches. Ça doit être bien pensé. Actuellement, on peut en ressortir accidentellement. Et d'ailleurs,
c'est le cas partout. Par exemple, un enseignant, ou bien un membre de famille, un tuteur qui rentre dans son compte
personnel comme élève […] S'il ne fait pas attention, il ressort pour revenir à l'accueil de la famille, de la fratrie,
sans s'en rendre compte. Donc je veux une architecture claire. Oui, ça doit être facile de revenir, mais pas
accidentellement. »

## 1. À lire

`PARCOURS-ENSEIGNANT/CONTRAT-NAVIGATION.md` (les six lois du retour), `CONTRAT-COMPORTEMENT-2026-12-13.md`,
`BUREAU-EQUIPE/LIRE_D_ABORD.md` puis `SUIVI.md` (missions, Studio), `REPRISE-2026-12-11/LIRE-EN-PREMIER.md` §3 (cercle
Compte, onglets de la famille et de l'enseignant : **gardés**), `DECISION-ANTI-GENERIQUE-2026-12-03.md` (rien ne bouge sans
ordre ; pas de « lèvre »), `lib/CLAUDE.md`.

## 2. Temps 1 : le diagnostic (écrit avant toute correction)

`docs/current/HARMONISATION-2026-12-17/H5-DIAGNOSTIC.md` :

1. **Qui est un collaborateur** dans le code et la base (invitation de l'équipe, missions, capacités), par quelle porte il
   entre, quel espace il voit (« Studio »), et comment il passe à son espace personnel d'enseignant.
2. **Ce qui ne se charge pas** : pour chaque écran atteint par un collaborateur, chaque appel au serveur qu'il fait et sa
   réponse pour ce rôle. Indices de production : dans `edge_logs` (outil `query_logs`), les réponses 403 du 17/12
   (`horloge_classe`, `mon_horloge`, `ma_capacite_eleve`, `accords_sorties`, `ma_situation_suppression`,
   `mon_nom_a_corriger`, `mes_coordonnees_versement`, `ma_langue_communication`, `ma_preference_theme`) : relier
   `request.sb.jwt.authorization.payload.subject` au rôle et aux missions du profil (lecture seule, **aucun nom recopié
   dans le dépôt**). Pour chaque appel refusé : la coquille appelle-t-elle une fonction qui ne concerne pas ce rôle, ou
   la fonction refuse-t-elle à tort ?
3. **Les relances infinies** : où un écran relance sans fin (grep des `retry`, `Timer.periodic`, `ref.invalidate` en
   boucle, `FutureProvider` sans plafond) dans les écrans du collaborateur, et dans le composant commun d'erreur.
4. **Les sorties accidentelles**, rôle par rôle : collaborateur (Studio ⇄ espace personnel), enseignant, tuteur entré dans
   le profil d'un enfant, adulte qui est aussi tuteur. Pour chacun : la racine de l'espace, ce que fait le retour du
   système (Android, geste iOS, bouton du navigateur, touche Échap sur ordinateur), ce que fait le bouton retour de
   l'écran, et où l'on tombe. Une ligne par cas, avec le fichier.

## 3. Temps 2 : les corrections

Arbitrage du pilote (00-LIRE-D-ABORD §5, point 5) : **le retour ne change jamais de contexte**. Un contexte = un espace
(Studio, espace personnel, profil d'un enfant, accueil de la famille).

1. **Indicateur permanent du contexte** : l'en-tête (ou le cercle Compte, déjà là) dit dans quel espace on est (photo et
   nom du profil, ou « Studio »), sans rien déplacer de ce qui existe (barre et cercle Compte gardés).
2. **Un seul sélecteur de contexte**, au même endroit partout (le cercle Compte) : il liste les espaces de la personne et
   écrit le nom de la cible (« Revenir à la famille », « Ouvrir mon espace enseignant », « Ouvrir le Studio »). Changer de
   contexte = un toucher sur une ligne qui porte ce verbe. Réutiliser le sélecteur qui existe s'il existe.
3. **À la racine d'un contexte**, le retour ne mène pas à un autre contexte : sur Android, il fait ce que fait une
   application à sa racine (l'onglet d'accueil, puis la sortie de l'application) ; sur le web, le bouton du navigateur ne
   doit pas faire quitter le profil d'un enfant sans que l'en-tête le montre clairement. Les six lois de
   CONTRAT-NAVIGATION restent vraies dans un contexte.
4. **Le collaborateur** : chaque écran ouvert par une mission se charge ; un écran non confié n'est ni proposé ni en
   erreur (« Pas dans vos missions ») ; un appel qui ne concerne pas son rôle n'est plus fait ; un refus serveur faux est
   corrigé (migration, plage `20261217400000`–`20261217499999`). Plus aucune relance sans fin : trois essais espacés au
   plus, puis « Réessayer ».
5. L'interface du collaborateur suit le style existant de la direction (Claude Design, `lib/core/theme`) : aucun nouveau
   composant si un composant commun fait la chose (`tool/registre_composants.txt`).

## 4. Zone

`lib/core/router/` (redirections, retour, racines), `lib/core/widgets/nav_shell.dart`, `admin_shell.dart`, le cercle
Compte et son sélecteur, les écrans du collaborateur (`lib/features/admin_equipe/`, `com_studio/`, missions) ; fonctions
serveur des capacités du collaborateur. **Pas** les écrans de paiement (H1) ni la salle.

## 5. Objectifs

STU-1, STU-2, STU-3, FAM-6 (00-LIRE-D-ABORD §2). Preuves : tests de navigation (un par contexte et par plateforme simulée
`TargetPlatformVariant`), scénario SQL des refus corrigés, captures 390 / 1280 / 1440 avec les vraies polices du
sélecteur et de l'en-tête, avant et après, regardées par l'agent avant d'être rendues.
