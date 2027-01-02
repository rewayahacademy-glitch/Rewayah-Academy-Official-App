# Rewayah Academy — App (Flutter · Supabase · LiveKit · R2 · Vercel)

Application de cours de Coran en visio par **classes stables** (groupe, horaire récurrent,
enseignant attitré). Remise à plat documentaire du 23 septembre 2026 : les seules
spécifications actives sont dans `docs/current/`. Tout le reste est archivé.

## RÈGLES ÉCRITES ICI ET PAS AILLEURS, PARCE QUE CE FICHIER EST LE SEUL QUE CHAQUE SESSION REÇOIT (directeur, 13/12/2026 : « l'autre session avait prétendu les avoir écrites là où toutes les sessions futures les verront, mais tu ne les as pas vues […] du bullshit ») 

Un document cité par ce fichier n'est lu que si un agent pense à l'ouvrir. Ces règles-ci sont donc écrites en entier :

1. **Une décision déjà prise ne se redemande jamais au directeur.** Avant toute question, chercher dans `docs/current/`, dans les migrations et dans les réglages (`app_config`, page des réglages de la direction). Une valeur que le directeur règle (seuils, durées, prix, minimums) se lit dans son réglage, jamais en dur dans le code ni dans une constante nouvelle. Exemple d'erreur (10/12) : un `seuil_ouverture` à 2 créé à côté du réglage existant `groupe.minimum_lancement` (4).
2. **Un seul corps.** Chaque geste a des conséquences visibles et invisibles : forme du bouton, écriture, état de l'objet, listes, compteurs, ce que voient les autres rôles, ce qui en découle (seuil, paiement, emploi du temps), où l'on se retrouve. Un lot écrit cette chaîne avant le code et la vérifie maillon par maillon.
3. **Regarder n'écrit jamais.** Ouvrir une page, une notification, un dossier n'agit pas à la place de la personne ; une action est un bouton qui porte son verbe. Une notification informe, elle n'agit pas.
4. **La vérité d'un geste s'écrit sur l'objet**, en une phrase (qui, quoi, depuis quand), la même partout. Un message n'est qu'un écho, en haut de l'écran, jamais dans le contenu hors de la vue.
5. **Un plan avant les corrections.** Le pilote suit `docs/current/GESTION-ELEVES/PLAN-MAITRE-2026-12-13.md` dans l'ordre de ses priorités ; il ne saute pas sur la dernière plainte. Les 91 actions à livrer, chacune rattachée à un lot, sont dans `docs/current/GESTION-ELEVES/INVENTAIRE-ACTIONS-2026-12-13.md` : aucune n'est laissée de côté, aucune n'est dite faite sans la preuve du directeur en production.
6. **Le design vient de Claude Design** (« Rewayah Academy Design System ») et des écrans existants ; une maquette ou une fiche qui ne les reprend pas n'est pas montrée.
7. **Un texte long se résume puis se tronque** (directeur, 18/12/2026 : « si le texte est long, d'écrire une portion et proposer un lien pour lire le reste, pas afficher tous les textes à chaque fois ») : quelques lignes, puis « Lire la suite » qui ouvre le texte entier ; une notice ajoutée près d'un texte déjà long (le guide) reste courte. Écran, courriel, push.
8. **Une question au directeur est une vraie question** (18/12 : « tu m'as laissé des questions mais des fausses questions ») : si la réponse est dans une décision datée, une migration, un réglage, ou dans l'intérêt évident de l'utilisateur final, l'agent décide, l'écrit et le dit.
9. **Tout bouton qui attend le serveur montre son attente, tout geste courant se voit tout de suite** (18/12 : « les états de chargement partout […] tu en as supprimé quelques-uns. Par exemple, les boutons de connexion ») ; règle détaillée : `docs/current/DECISION-FLUIDITE-2026-11-07.md`.
10. **Ce qui est écrit pour le directeur se lit par un humain qui n'est pas développeur** (18/12 : « moi je suis humain, pas une IA. Ta page elle est faite pour une IA, elle n'est pas faite pour être lue facilement pour un être humain qui n'est pas développeur ») : compte rendu, page, question, message. Des phrases simples : ce qui a changé pour lui, pour les élèves, les familles et les enseignants ; ce qu'il doit essayer et comment ; ce qu'il doit décider. Jamais de nom de fonction, de table, de fichier, de migration, de version, d'empreinte ni d'anglicisme technique ; les détails vont dans les pages des agents. Sa page : `docs/current/HARMONISATION-2026-12-17/POUR-LE-DIRECTEUR.md`, tenue à jour par le pilote.

11. **L'arabe et l'anglais s'écrivent, ils ne se traduisent pas** (directeur, 23/12/2026 : « tu ne dois pas les traduire, tu dois les écrire de base dans la même langue. En arabe, tu comprends le texte, tu l'écris comme un arabe natif, ainsi que l'anglais, car tes traductions sont trop nulles ») : contrat, attestation, reçu, relevé, carte, fiche, page de vérification, et tout papier. L'agent lit les faits (qui, combien, quel délai, quelle obligation), ferme le texte français, puis rédige dans la langue comme on y rédige ce type de papier. Ce qui doit être pareil d'une langue à l'autre : les faits, les chiffres, le numéro des articles ; jamais la tournure ni l'ordre des phrases. Règles et exemples : compétence `mots-rewayah`, section « Écrire en arabe et en anglais ».

Détail : `docs/current/CONTRAT-COMPORTEMENT-2026-12-13.md`.

## HARMONISATION GLOBALE, « VERSION FINALE » (directeur, 17/12/2026 : « Tout doit fonctionner comme un seul corps »)

Il n'y a plus de base de test : tout ce qui est fusionné dans `main` ou installé en base se voit chez de vrais élèves, enseignants et candidats. Ordre : inscription et paiement d'abord (qui doit payer paie, qui doit être payé l'est, qui doit être remboursé l'est), puis séances et remplacement, notifications, collaborateurs et contextes, fluidité, base, site. Plan, objectifs chiffrés par rôle, état de chaque lot H1 à H9 et arbitrages du pilote : `docs/current/HARMONISATION-2026-12-17/00-LIRE-D-ABORD.md` ; dernier bilan et questions ouvertes au directeur : `docs/current/HARMONISATION-2026-12-17/BILAN-NUIT-2026-12-18.md`. Arbitrages déjà pris (ne pas les reposer) : les alertes de remplacement et les incidents de séance ne partent plus par courriel (push et cloche) ; une diffusion à plus de 50 personnes n'envoie jamais un courriel par personne ; la présence d'un enseignant est la présence réelle (une sortie de plus de `salle.sorties.delai_secondes` relance le remplacement) ; le retour ne change jamais de contexte (profil, Studio) ; aucun délai chiffré n'est promis aux candidats ; **aucun entretien n'est promis non plus** (18/12) : un candidat accepté lit la vérité résumée (on contacte une personne seulement quand on a besoin d'elle, selon les inscriptions des élèves et la langue des classes ; presque aucun élève ne parle arabe aujourd'hui), courte, avec « Lire la suite ». Réponses du directeur du 18/12 au matin et décisions du pilote sur les questions de la nuit : `docs/current/HARMONISATION-2026-12-17/DIRECTEUR-2026-12-18-MATIN.md`.

## PLUSIEURS SESSIONS EN MÊME TEMPS (directeur, 01/01/2027 : « Je ne peux pas être le pont entre toi et l'autre session »)

Avant de commencer quoi que ce soit : `git fetch origin main`, puis `docs/current/QUI-FAIT-QUOI.md` (qui tient quel sujet, numéros de
migration réservés, mots entre sessions) et la liste des PR ouvertes. Un sujet déjà pris ne se refait pas. Jamais demander au
directeur de copier un message d'une session à l'autre.

## REPRISE (directeur, 01/01/2027 : « il faut le consigner sur un document qu'une session prochaine va les réutiliser »)

`docs/current/REPRISE-2027-01-01/LIRE-EN-PREMIER.md` : l'état en ligne, ce qui reste dans l'ordre, ce qui a une date, les défauts
connus, les questions ouvertes. À lire en premier par toute session qui reprend le pilotage ; ce qu'on livre en sort le jour même.
La demande de paiement est **allumée** depuis le 01/01/2027 ; un enseignant s'affecte toujours sans attendre le paiement.

## À LIRE AVANT TOUT (directeur, 11/12/2026 : « toutes ces specs, ces demandes, ces consignes vont se perdre à jamais »)

`docs/current/REPRISE-2026-12-11/LIRE-EN-PREMIER.md` : priorité enseignant et famille ; méthode obligatoire en amont (inventaire validé avant toute ligne de code, corriger l'existant, jamais recréer, critères d'acceptation exacts, maquette = critère du layout, captures avec les vraies polices, images au directeur) ; décisions du 11/12 (salle d'un seul corps, couleurs des boutons, barre de navigation existante gardée, cercle Compte, page Classes) ; état des lots en cours. Prévaut sur la pause du 04/12, levée.

## PAUSE (directeur, 04/12/2026) : rien de nouveau avant le jeudi 10/12/2026, sauf ordre « réactiver »

Tout ce qui n'est pas commencé attend le jeudi 10/12/2026 ou l'ordre du directeur. Seul chantier ouvert : **les inscriptions bloquées et la relance des comptes sans profil** (non prouvé réglé : 71 comptes sans profil lus le 04/12). La liste complète, pour ne rien perdre : `docs/current/EN-PAUSE-JUSQU-A-JEUDI-2026-12-10.md`.

## Mission en cours, décision du directeur du 24/10/2026 : Boucle 1 avant tout

Tant que `docs/current/BOUCLE-1_PLAN_2026-10-24.md` n'a pas ses quatre phrases vraies, ce plan
prévaut sur tout le reste de ce fichier et de `docs/current/`. Un agent lit le plan, puis
seulement les fichiers nommés dans l'étape en cours ; il ne relit ni la table ci-dessous, ni les
catalogues, ni les archives. Aucun nouvel écran, aucune nouvelle règle, aucun lot hors boucle,
aucune remise à plat d'architecture. Une étape, une pull request ; **depuis le 02/11, quatre agents
de construction au plus, zones séparées, sous les règles strictes de
`docs/current/DECISION-QUATRE-AGENTS-2026-11-02.md` ; les agents ouvrent les PR, le pilote fusionne et
installe les migrations** (`docs/current/DECISION-AUTONOMIE-2026-10-29.md`, qui prévaut ici) ;
les tâches mécaniques aux petits modèles. La preuve d'une étape, c'est le directeur
qui la fait lui-même en production, après fusion (décision du 24/10 : risque accepté, personne
d'autre n'utilise l'application).

## Vérité d'abord, règle du directeur du 24/10/2026

Il est formellement interdit de tromper le directeur pour ne pas le froisser. Un agent dit en
premier, en une phrase, ce qui est faux, bloqué, inconnu ou non prouvé. Un test vert n'est pas
une preuve ; « fait » veut dire « prouvé par le directeur en production ». Une capacité
« indisponible », un « plus tard », un lot « BR-x » sans date sont des blocages à annoncer au
directeur le jour même, jamais des états normaux. Quand une demande du directeur l'écarte de la
boucle ou répète une erreur passée, l'agent le dit avant d'obéir, avec le fait qui le prouve.

## Lire, dans cet ordre, et rien d'autre

| Tâche | Lire |
| :--- | :--- |
| **Refonte des espaces à partir des maquettes (directeur, 04/12/2026) : on garde TOUS les détails existants (couleur de chaque profil, paiement, navigation et ses spécificités…), on ne prend des maquettes que le layout et le style global** | `docs/current/REFONTE-ESPACES/LOTS-MAQUETTES-SUITE-2026-12-04.md` |
| **Drapeaux (directeur, 03/12/2026, remplace les règles précédentes du même jour) : aucun drapeau sur un avatar ; un seul drapeau, celui du pays du fuseau horaire de la personne, et seulement dans le détail d'un profil** | `docs/current/DECISION-DRAPEAUX-2026-12-03.md` (correspondance fuseau IANA vers pays, cas sans drapeau, pays écrit en toutes lettres) |
| **INTERDIT PARTOUT (directeur, 03/12/2026) : la « lèvre » (barre ou bordure de couleur sur un seul côté d'une carte, d'une ligne, d'un bandeau ou d'un élément actif) et tout motif générique d'IA ; et rien ne se déplace sans son ordre (« son emplacement actuel est bon ce sont les détails que j'ai cités qui grincent »)** | `docs/current/DECISION-ANTI-GENERIQUE-2026-12-03.md` : la liste des motifs interdits et leur remplacement, le tableau obligatoire « Ce qui bouge par rapport à l'application actuelle » avec la phrase du directeur, le contrôle avant de dire qu'un écran est fini. À lire avant toute maquette, tout écran, tout composant, tout courriel |
| **ALERTE (directeur, 01/12/2026 : « Pour tout ce qui reste à faire, il faut le mettre sur GitHub pour les prochains agents ») : ce qui reste à faire, dans l'ordre ; en tête, créer une classe et placer des élèves SANS enseignant (aujourd'hui impossible), puis la salle et la vidéo (coûts), les documents, et l'harmonisation des parcours élève, enseignant, direction de l'inscription à la création de classe** | `docs/current/RESTE-A-FAIRE-2026-12-01.md`, puis `docs/current/GESTION-CLASSES/CYCLE-DEMANDE-CRENEAU.md` (le cycle complet d'une demande de créneau : la référence de toute fonctionnalité qui touche la vitrine, les demandes, les notifications) et `docs/current/GESTION-CLASSES/VT-STOCK.md`. Règle du directeur (01/12) : une vision globale de chaque fonctionnalité (famille, enseignant, direction, notifications, volumes) AVANT tout code |
| **ALERTE (directeur, 28/11/2026, vidéo : « je tourne en rond ») : refonte totale de la gestion des élèves. Les personnes pas encore acceptées sortent de la liste officielle (« Arrivées »), l'effectif officiel devient « Élèves », avec affectation à une classe depuis le dossier ; ensuite le même modèle pour l'équipe** | `docs/current/GESTION-ELEVES/LIRE_D_ABORD.md`, puis **`ETUDE-DOMAINE.md`** (famille, états, 33 situations, paiement, barre latérale, ordre des chantiers, 28 décisions ; relu par Fable), puis `SUIVI.md` (huit cases par lot, une preuve par case) et `CAHIERS-AGENTS.md`. Maquettes : `docs/current/GESTION-ELEVES/maquettes/gestion-eleves.html`. **Aucun chantier ne démarre avant les réponses datées du directeur au §11 de l'étude.** Aucune nouvelle page à côté d'une ancienne : le lot qui livre redirige l'ancienne adresse |
| **ALERTE À TRAITER DANS LES JOURS QUI VIENNENT (directeur, 21/11/2026 : « pour la contradiction guide/app il faut le mentionner où les prochains agents le verront pour que ça soit traité ») : le guide de l'enseignant, en ligne depuis le 21/11, promet ce que l'application ne fait pas** | `docs/current/CANDIDATURES/LETTRE-CANDIDATS/REGLES-NOUVELLES.md`. Les plus graves, **contraires** à une règle écrite : **P1** part de l'enseignant « environ 45 % » pour les enfants (47 % pour tous dans `DECISION-TARIFS`) ; **P2** élève absent payé à moitié (`absence_eleve_payee: false`) ; **P3** montants en dollars donnés aux candidats (pourcentages seulement depuis le 22/10) ; **L1** l'arabe langue de cours (refusé le 22/10). Puis les **absents** : A2 avertissements avant perte de la classe, A5 enseigner ailleurs permis, A6 sortie de plus de 30 s signalée à la direction, P5 montant minimum versé au remplaçant. Pour chaque ligne : demander au directeur de trancher (le guide change, ou la règle et le code changent), écrire la décision datée dans la source nommée, puis coder, et fermer la ligne avec le numéro de PR. Le premier agent qui touche à la paie, aux langues, au remplacement ou au guide pose la question au directeur avant toute autre chose |
| **ALERTE (directeur, 21/11/2026, « j'ai tout détesté ») : la page « Personnes », son bureau, est à refaire** | `docs/current/PARCOURS-ENSEIGNANT/RESTE-A-FAIRE.md` §0 bis : aperçu inutile (photo, ce qui manque, badge vert « complet », synthèse pour agir sans ouvrir le dossier), liste coupée qui n'affiche que 4 à 5 lignes sur un 14 pouces, vues et filtres en menus déroulants sur la ligne des onglets, « Personnes » doit s'ouvrir d'un clic depuis la barre réduite. Montrer des références au directeur avant de coder. **Règle répétée depuis 3 mois (21/11/2026) : sur ordinateur, jamais une carte ou une colonne de téléphone étirée sur toute la largeur** ; vérifier chaque écran à 1280 et 1440 avant de dire qu'il est fini |
| **Annonces et notifications de tous les rôles, candidats compris : cloche, panneau, page, fermeture, traduction (directeur, 21/11/2026 : « je préfère le style C » ; « annonce jamais masquable ? […] c'est faux » ; « il faut traduire automatiquement les annonces »)** | `docs/current/DECISION-ANNONCES-NOTIFS-2026-11-21.md` : panneau de la cloche (ordinateur) et feuille (téléphone), trois onglets, une ligne par élément, annonces qu'on ferme, 20 par page, traduction automatique à l'envoi, tous les états ; le contrat serveur vers écrans. Prévaut sur « annonces jamais masquables » |
| **Toujours, avant tout : ce qui reste du parcours de l'enseignant et des maquettes validées (directeur, 21/11/2026 : « quelque part où chaque agent sera obligé de les voir même après 2 mois »)** | `docs/current/PARCOURS-ENSEIGNANT/RESTE-A-FAIRE.md` : **seulement ce qui est prévu et pas encore fait** (directeur, 21/11/2026) : ce qui manque des maquettes (écrans de chargement et de mise à jour avec Praxis, écarts du tableau de bord, icônes, mouvement, en-tête, interface de l'enseignant), la page « Personnes », les dettes (clé de Praxis le 24/11), les décisions en attente. Lire avant de toucher au parcours, au bureau, à Praxis, à une entrée, une liste ou une icône ; ce qu'on livre en sort le jour même |
| **Toujours, avant tout écran, tout geste, tout message (directeur, 13/12/2026 : « si tu voyais tout comme une seule entité tu allais automatiquement voir qu'elle ne devrait pas être là » ; « tu me fais faire des actions fantômes »)** | `docs/current/CONTRAT-COMPORTEMENT-2026-12-13.md` : la vérité d'un geste s'écrit sur l'objet ; regarder n'écrit jamais ; une notification informe et n'agit pas ; un seul canal de message, l'avis en haut ; liens et états communs ; cinq questions avant de dire qu'un écran est fini |
| **Toujours, avant tout : pourquoi l'application existe (directeur, 05/11/2026)** | `docs/current/VISION-ECOLE-2026-11-05.md` : une vraie école dans une application ; le suivi pédagogique (où en est l'élève, où il va, comment on le mesure, à quelle vitesse) est la priorité n° 1 ; une donnée saisie doit servir ; l'enseignant ne fait pas de corvée |
| **Toujours, avant tout : lots codés mais jamais livrés (directeur, 08/11/2026 : « tu l'écris comme une alerte pour ne pas l'oublier encore »)** | `docs/current/REGISTRE-LOTS.md` (11/11/2026, « ne plus perdre un seul lot ») : chaque lot hors de `main`, un statut et sa preuve ; avant d'écrire un lot, y chercher s'il existe déjà ; tout lot commencé y a sa ligne le jour même ; le pilote relance `tool/registre_lots.sh` avant chaque série de fusions. Historique : `docs/current/ALERTE-LOTS-NON-LIVRES-2026-11-08.md` (recherche livrée par #347, #351, #361, sauf le volet finance ; banque des noms de classes livrée par #350) ; un lot livrable n'est lancé que s'il marche avec l'existant, après tests |
| **Toujours, avant tout (directeur, 05/11/2026 : « ça doit être en vigueur »)** | `docs/orchestration/CONSIGNES-DIRECTEUR-EN-VIGUEUR.md` : toutes les consignes de comportement et de méthode données par le directeur au pilote et au garde-cap, avec date, citation et arbitrage des contradictions. En vigueur pour toute session et tout agent |
| **Avant tout diagnostic d'inscription (directeur, 14/11/2026)** | `docs/current/RETOURS-TERRAIN-INSCRIPTIONS.md` : les problèmes déjà rencontrés par de vraies personnes (candidats, puis élèves et parents), leur cause prouvée et leur correctif. Le chercher avant d'enquêter, et y ajouter tout nouveau problème (consigne 20) |
| **Avant de toucher au programme, à la pédagogie, à « Apprendre », au suivi d'un élève ou au point de fin de séance (directeur, 15/11/2026)** | `docs/current/REPRISE-PROGRAMME-PEDAGOGIQUE.md` : l'état vérifié des 14 lots du programme (livré, sur une branche, rien), les branches à reprendre avant d'écrire, les maquettes comme critère d'acceptation, l'ordre de reprise. Rien n'est en cours : ne rien relancer sans ordre du directeur, et ne rien recréer de ce qui existe |
| **Avant de toucher aux candidatures côté direction, au dossier d'un candidat, aux droits de l'équipe, au Studio ou à l'accès d'un agent IA (directeur, 16/11/2026 : « écris bien ces plans dans un endroit où ils ne se perdront pas »)** | `docs/current/BUREAU-EQUIPE/LIRE_D_ABORD.md` puis `SUIVI.md` : la stratégie (file, mission, liste, Studio, agent IA), le statut de chaque lot, un cahier par lot, les règles des agents. **Le secrétaire IA** (directeur, 16/11 : il agit lui-même quand il le peut, sinon prépare et confie ; priorité aux messages ; connecteur MCP ; sécurité en lecture seule) : `SECRETAIRE-IA.md`. Vagues 0 et 1 ordonnées ; vagues 2 à 5 sans ordre : ne pas les lancer |
| **Avant de toucher à la paie, au remplacement, aux absences d'un enseignant, aux langues de cours, aux remises ou à la lettre aux candidats (directeur, 20/11/2026 : « tu les mentionnes dans le repo »)** | `docs/current/CANDIDATURES/LETTRE-CANDIDATS/REGLES-NOUVELLES.md` : chaque promesse de la lettre validée aux candidats enseignants que l'application ne tient pas encore, ou qui contredit une règle écrite (45 % pour les enfants, absent payé à moitié, arabe langue de cours, avertissements, 30 s hors de la salle, etc.). Une ligne se ferme par une décision écrite puis par le code |
| **Avant de toucher au parcours du candidat enseignant (courriels, lien, connexion, formulaire, accueil du candidat, retrait), au tableau de bord, à l'en-tête ou à la navigation du bureau, aux feuilles du bas, au retour, à la barre du bas, aux icônes, à la fluidité, ou à l'accueil de l'enseignant (directeur, 19/11/2026 : « pour ne pas qu'on traite à 70 ou à 80 % […] et on oublie »)** | `docs/current/PARCOURS-ENSEIGNANT/LIRE_D_ABORD.md` puis `SUIVI.md` : la check-liste lot par lot (vagues P, A à G), le plan et ses arbitrages, le manuscrit du directeur, les noms des éléments pour chercher des références. Plan proposé le 19/11, **pas encore validé** : aucun lot ne démarre sans l'ordre du directeur. L'espace de l'élève est hors périmètre pour l'instant |
| **Supports payants de la Bibliothèque, second compte Stripe (directeur, 23/12/2026)** | `docs/current/CANAL-SUPPORTS/00-LIRE-D-ABORD.md` : l'argent des supports ne se mélange jamais à celui des cours ; un achat ouvre au foyer entier ; aucun repli sur le compte des cours |
| Toujours, en premier | `docs/current/00_LIRE_D_ABORD.md` (autorité, invariants, contradictions résolues) |
| Toujours, en second | `docs/current/08_DECISIONS_ET_FEUILLE_DE_ROUTE_2026-09-23.md` version 2 (gate C0 de configuration, décisions datées, **§5 bis = dernières décisions**, qui prévalent sur le §0 quand elles l'amendent) |
| Configuration de départ (C0) | `docs/current/09_PROMPT_REPRISE_VERTICALE.md` ; depuis le 23/09 (soir), **le travail UI isolé sur branche dédiée est autorisé sur ordre explicite du directeur, un écran à la fois** (`08` §5 bis) ; V0, V1, CORE24 restent suspendus ; fusion dans `main` et déploiement restent soumis aux contrôles CI, migrations et sécurité encore bloqués |
| Bilan C0 | `docs/current/CONFIGURATION_BASELINE_2026-09-23.md` (PASS / BLOCKED / INCONNU par point, avec preuves) |
| Produit, rôles, parcours, recette | `docs/current/01_PRODUIT_ET_PARCOURS.md` |
| Schéma, RLS, RPC, LiveKit, R2, CI | `docs/current/02_ARCHITECTURE_ET_SECURITE.md` |
| **Tout nouveau lot visuel ou nouvelle spec (règle gelée du directeur, 26/09/2026)** | `docs/current/DESIGN-GOV-2026-09-26.md`, immuable jusqu'à nouvelle décision datée du directeur |
| **Fluidité, attente, animations, actions instantanées (directeur, 07/11/2026)** | `docs/current/DECISION-FLUIDITE-2026-11-07.md` : amende DESIGN-GOV ; actions courantes affichées tout de suite (retour arrière si échec), actions sensibles (argent, compte, droits, suppression) attendues avec une belle animation ; tout dans `lib/core/`, une fois |
| **Remplacement d'un enseignant, alertes, « J'accepte » (directeur, 07/11/2026)** | `docs/current/DECISION-REMPLACEMENT-2026-11-07.md` : règle unique ; alerte à toute l'équipe, rang par genre puis langue dans une fenêtre de 5 à 10 s, une minute au plus jusqu'à la classe ; jamais de second circuit |
| **Recrutement des enseignants, trois salles (directeur, 07/11/2026)** | `docs/current/PLAN-TROIS-SALLES-2026-11-07.md` : salle 1 tout ici, salle 2 entretien, salle 3 = l'application de l'enseignant |
| **Textes validés par le directeur (cadre, contrats, avis)** | `docs/current/TEXTES-VALIDES/` : un texte validé ailleurs et absent d'ici n'existe pas pour les agents |
| Écran, composant, thème, accessibilité | `docs/current/03_DESIGN_SYSTEM_ET_UX.md` puis `lib/CLAUDE.md` |
| Branches, worktrees, déploiement, ménage | `docs/current/04_EXECUTION_GIT_CI_ET_MIGRATION.md` |
| Périmètre MVP et statuts de preuve | `docs/current/06_SPEC_FONCTIONNELLE_MVP.md` |
| Pédagogie avancée, finance (après MVP) | `docs/current/07_MEMOIRE_PEDAGOGIE_FINANCE.md` |
| Backend Supabase | `supabase/CLAUDE.md` |
| **Offres, demandes, création des classes (directeur, 09/10/2026)** | `docs/current/DECISION-OFFRES-GROUPES-2026-10-09.md` : seule l'administration publie ; vitrine sans enseignant ; aucune demande sans jour ni heure ; regroupement automatique et « Créer la classe » ; suivi et notifications de la famille à chaque étape |
| **Classes simultanées et montée en charge (directeur, 10/10/2026)** | `docs/current/DECISION-CLASSES-SIMULTANEES-2026-10-10.md` : une clé horaire et une catégorie peuvent porter N classes simultanées ; unicité sur l'élève et l'enseignant, jamais sur l'horaire ; verrous par clé, pagination, rafales, fusion et transfert |
| **Listes, tables, recherche, filtres, actions, sélection de toute vue de gestion (directeur, 23/10/2026 ; Comptes par rôle, 30/10/2026)** | `docs/current/DECISION-LISTES-2026-10-23.md` : « List-first, human-first », mesures de contrôle, correspondance règle vers composants, inventaire des listes et limites serveur. À lire avant de toucher une liste, une table ou un menu d'actions |
| **Défilement : la liste est la page (directeur, 01/11/2026, sans date de fin)** | `docs/current/DECISION-DEFILEMENT-2026-11-01.md` : **interdit partout** un contenu qui défile dans un cadre de hauteur fixe ; une seule barre de défilement par écran, celle de la page ; rien de gros collé au-dessus du contenu. À lire avant tout écran qui affiche une liste, une table ou un contenu long |
| **Supports de la Bibliothèque : Coran de l'enfant (Juz' Amma), livre des lettres, prière et ablutions illustrées, invocations, son et rattrapage, partage en salle (directeur, 18/12/2026) : PLAN PROPOSÉ, non validé** | `docs/current/SUPPORTS-BIBLIOTHEQUE/LIRE-D-ABORD.md` : un seul lecteur (le moteur des livres) pour quatre livres, position leçon/ligne/mot, voix du directeur calée mot par mot, partage par l'état partagé de la salle ; aucun lot ne démarre sans l'accord du directeur |
| **Ajouter ou modifier un document de la Bibliothèque, dépôt de fichiers (directeur, 13/11/2026)** | `docs/current/pedagogie/lots/LOT-DEPOT-SIMPLE.md` : le strict nécessaire (un fichier, un nom) ; le type se lit dans le fichier ; trois états visibles par dépôt ; une phrase vraie par cause d'échec, jamais « connexion » pour un refus du serveur ; dépôt direct de la direction (migration `20261124700000`) ; liste des réglages de production du dépôt. À lire avant de toucher `admin_pedagogie_bibliotheque`, `bibliotheque-upload` ou un message d'échec de dépôt |
| **Matricule et accueil des inscrits actuels (directeur, 12/10/2026)** | `docs/current/DECISION-IMMATRICULATION-2026-10-12.md` : matricule `RA-26-4817` (année + nombre au hasard, rôle à côté et non dedans), anciens codes abandonnés, inscrits actuels importés et accueillis sans tout ressaisir, mot d'accueil personnel saisi par l'administration |
| **Programme, pédagogie, et tout texte visible (directeur, 13-14/10/2026)** | Compétences `.claude/skills/programme-rewayah` (règles du programme, réponses figées, journal des décisions) et `.claude/skills/mots-rewayah` (vocabulaire unique de tous les textes), puis `docs/current/REGISTRE-RECONCILIATION-2026-10-14.md`. Obligatoire avant d'écrire un texte i18n, une fiche d'écran ou quoi que ce soit sur le parcours d'un élève. On ne change une règle ou un mot que sur décision datée du directeur |
| **Prix, remises, paiement, paie des enseignants (directeur, 18/10/2026 ; paie revue le 19/10/2026)** | `docs/current/DECISION-TARIFS-2026-10-18.md`, source unique pour l'application et le site public ; valeurs dans `docs/current/tarifs-2026-10-18.json`. 55 $ enfant (6-17 ans), 65 $ adulte (18 ans et plus), hors taxes ; **l'enseignant reçoit 47 % du prix** (19/10), payé par élève présent et par heure : 1,99 $ enfant, 1,57 $ adulte. **Dès le 01/01/2027** (décision du 03/12/2026, politique `v2.3.0`, migration `20261211143000`) : 45 % pour un enfant (1,90 $), 47 % pour un adulte (1,57 $), un élève absent compte pour moitié si son mois est payé ; **la paie de l'enseignant passe à ces taux dès le 01/12/2026** (directeur, 11/12/2026 : « le guide de l'enseignant prime », table `politique_paie_effet`, migration `20261211210000`, installée) ; les prix des familles ne changent pas avant le 01/01/2027. systeme.io n'a aucun lien avec ce projet. Toute autre valeur trouvée ailleurs est caduque |
| **Suppression d'un élève, remboursement, rétractation de 14 jours, arrêt temporaire (directeur, 07/11/2026) : DETTE OBLIGATOIRE** | `docs/current/A-HARMONISER-REGLES-ARGENT-ET-ARRET.md` : mois réservé non remboursable, 14 jours légaux pour les nouveaux inscrits, arrêt temporaire effectif le mois suivant si le mois est commencé ; toutes ces règles sont à harmoniser en une seule décision (lot HARMONISER-ARGENT). À lire avant tout code de remboursement, suppression, arrêt ou facture |
| **Langues, traduction, langue de l'interface (directeur, 07/11/2026) : LOT EN ATTENTE** | `docs/current/A-FAIRE-LANGUES.md` : ne pas lancer avant un nouvel ordre du directeur ; textes restés en français à traduire, une seule langue chargée à la fois (jamais toutes), langue liée au compte et non à l'appareil |
| **Lumières des accueils (directeur, 09/11/2026, lancé le 10/11/2026) : LOT EN COURS** | `docs/current/A-FAIRE-LUMIERE-ACCUEILS.md` : grammaire commune ; composant du halo de NAV-REFONTE réutilisé ; uniquement des états fournis par le serveur ; une PR par point |
| **Avis des familles et des élèves (directeur, 19/10/2026)** | `docs/current/DECISION-AVIS-2026-10-19.md` : lien de collecte créé par la direction, formulaire sans compte, accord de publication obligatoire, lecture par la direction avant publication, texte jamais modifié, site public lu au build |
| **Praxis, le personnage : le dessiner, l'animer, l'exporter, changer son avatar, lui faire dire une phrase à l'écran (directeur, 20/11/2026 : « praxis doit rester cohérent parce qu'il sera le visage de la communication »)** | Compétence `.claude/skills/praxis-rewayah` : le dessin de référence en code, les mesures, les couleurs, les expressions, la lumière, la marche à suivre et ses planches. Les yeux sont sa signature et ne changent jamais ; seuls les membres et la bouche s'ajoutent ; la toque ne descend jamais dans le visage. Un seul Praxis dans l'application (`lib/core/vivant/praxis_vivant.dart`, `lib/core/communications/image_praxis.dart`) : on ne le redessine pas de mémoire |
| **Marque, manifeste, Brand Book, communication, tout visuel avec le logo (directeur, 19/10/2026)** | Compétence `.claude/skills/marque-rewayah`, puis `docs/current/marque/00_LIRE_D_ABORD.md` : registre (décidé / proposé / ouvert), manifeste, cahier des charges visuel. Logo : `assets/brand/logo/README.md`. **PISI est un autre projet, sans interférence avec Rewayah.** Le site public est un brouillon, pas une référence. Signatures et manifeste : propositions tant que le registre ne les valide pas |
| **Domaine, référencement, anti-spam (directeur, 23/10/2026)** | `docs/current/DECISION-DOMAINE-2026-10-23.md` : site public sur `rewayahacademy.com` (racine vers `/fr/`), application et PWA sur `app.rewayahacademy.com`, `www` vers le domaine nu ; indexation par la seule construction de `main` ; aucune adresse e-mail lisible par un robot dans les pages ; DNS, Vercel, Supabase et Search Console réglés par le directeur, **après** la mise en production du site (`main` du 22/09 ne le contient pas) |
| **Backend et écrans (directeur, 17/10/2026)** | ChatGPT (Codex) n'est plus disponible : Claude fait aussi le backend (`supabase/**`, adaptateurs `*_supabase.dart`). `docs/orchestration/COHABITATION.md` est caduc sur ce point (`docs/orchestration/PASSATION-2026-10-17.md`) |

`docs/archive/` contient l'historique (HANDOFF, ADR, Bible V2, rapports d'agents).
**Ne pas le charger comme instruction.** On l'ouvre seulement pour retrouver une décision
passée nommément, et une règle archivée qui contredit `docs/current/` est caduque.

## Invariants (détail dans `00`)

- **Une refonte ne laisse jamais deux pages pour la même chose (directeur, 29/11/2026 : « pourquoi vous créez une
  surcouche ? […] presque tous les écrans de l'administration ont des surcouches » ; précisé le même jour : « je ne t'ai
  pas obligé à refaire chaque page en modifiant l'ancienne si cela prend plus de temps que faire directement une
  nouvelle »).** L'agent choisit le chemin le plus rapide : corriger le fichier sur place, ou écrire une page neuve. Une
  petite correction se fait sur place. S'il écrit une page neuve, il supprime l'ancien fichier et redirige son adresse
  **dans la même PR**, avec la liste des fichiers supprimés ; aucun lien provisoire vers une ancienne page, aucun
  « ménage plus tard ». Les tests qui visaient l'ancien écran sont mis à jour (la navigation, jamais ce
  qu'ils vérifient). Accord général du directeur pour supprimer tout écran ainsi remplacé. Inventaire des surcouches
  restantes : `docs/current/GESTION-ELEVES/LIGNE/rapports/V1-INVENTAIRE-SURCOUCHES.md`.
- La demande explicite la plus récente du directeur prévaut ; ensuite `docs/current/`.
- Autorisation côté serveur : RLS sur toutes les tables, capacités et jetons LiveKit
  délivrés par le serveur. Aucun secret ni calcul financier de référence côté Flutter.
- **Aucun contenu ne défile dans un cadre de hauteur fixe, nulle part** : la page défile, une seule
  barre de défilement par écran (directeur, 01/11/2026, `DECISION-DEFILEMENT-2026-11-01.md`).
- Un widget lit une capacité, jamais un rôle. Un écran n'est fini qu'avec ses états
  loading, content, empty, error, offline.
- Chaque bilan distingue `spécifié` / `présent dans le code` / `testé localement` /
  `testé sur staging` / `déployé`. Aucun `PASS` inventé.
- Aucun déploiement, migration distante, suppression de branche ou de mémoire sans
  inventaire, sauvegarde et feu vert explicite sur la liste précise.
- **Pousser sur `main` déploie réellement en production** (`.github/workflows/flutter-deploy.yml`,
  secrets Actions présents depuis le 24/09/2026, bilan C0 §1). Toute fusion dans `main` est une
  mise en production. Travailler sur une branche, ne fusionner qu'un lot prouvé.
- **Les minutes GitHub sont comptées (22/12/2026) : un contrôle entier coûte environ 250 minutes sur les 3 000 du mois.**
  Une PR s'ouvre en **brouillon** : rien ne se rejoue. Les tests touchés se passent d'abord sur le poste ; la PR devient
  « prête » une seule fois, à la fin. Pour la base seule : `gh workflow run ci.yml -f portee=base` (20 minutes).
- **Pour voir une branche « en live », ouvrir une pull request vers `main`** : le même workflow
  déploie un aperçu Vercel (URL unique, `staging`) et l'écrit en commentaire de la PR. Jamais de
  `vercel deploy --prod` à la main depuis un poste.
- Aucun fichier de `.claude/agents/` ou `.claude/commands/` n'est actif dans ce dépôt ; seuls
  `.claude/settings.json` et `.claude/hooks/` le sont (versionnés depuis le 10/10/2026, pour toutes
  les sessions et tous leurs agents). `hooks/garde.py` refuse avant exécution les écritures dans les
  zones interdites, tout push vers `main`, tout push forcé ou suppression de branche distante, toute
  PR vers `main` ou fusion de PR, et toute écriture sur Supabase, Vercel ou GitHub `main` ;
  `hooks/zones_apres.sh` signale après chaque commande shell une zone interdite modifiée ;
  `hooks/demarrage.sh` prépare Flutter au démarrage. Sans Python, le garde-fou refuse tout par
  prudence. Il se protège lui-même (`settings*.json`, `hooks/`) : il ne se modifie que sur ordre
  du directeur.

## Vérifier avant de dire que c'est fait

```
dart run slang
dart run tool/generer_textes_par_code.dart
dart run build_runner build --delete-conflicting-outputs
dart analyze --fatal-infos
flutter test
dart run tool/verifier_jetons.dart
dart run tool/verifier_branchement.dart
dart run tool/verifier_conversations.dart
dart run tool/trier_libelles_sources.dart --verifier
```

`tool/libelles_sources.json` est trié par clé (#833) : après un ajout, `dart run tool/trier_libelles_sources.dart` ; en cas de conflit de fusion sur ce fichier, prendre la version de `main` puis `dart run tool/trier_libelles_sources.dart --union <version de la PR>`.

Premier chargement (22/12/2026, `docs/current/PREMIER-CHARGEMENT-2026-12-22.md`) : une page secondaire s'importe avec
`deferred as` et `PageDifferee` ; `flat_map` reste faux dans `slang.yaml` ; un texte lu par un code du serveur passe par
`texteParCode`. `test/tool/premier_chargement_test.dart` nomme le lien fautif.

`verifier_branchement` (décision du 01/11/2026, `docs/current/DECISION-BRANCHEMENT-2026-11-01.md`) :
aucun fichier de `lib/` sans chemin depuis `lib/main.dart`, hors `tool/branchement_tolere.txt`, qui
ne fait que rétrécir. Pas de capture `docs/current/captures/E2E/<lot>/`, pas de fusion (R3).
`verifier_conversations` (16/11/2026, `docs/current/MESSAGERIE-MATRICE.md`) : tout fichier de `lib/` qui affiche ou
ouvre une conversation a sa ligne dans la matrice, et aucun écran ne recompose l'en-tête d'une conversation.

Côté base, sur un Postgres nu, ce que rejoue `.github/workflows/ci.yml` :
`supabase/tests/stub_auth.sql`, puis toutes les migrations, puis **une partie seulement** des
scénarios `supabase/tests/scenarios_*.sql` (30 sur 154 au 31/10/2026, nommés un par un dans
`ci.yml`) ; la pile locale de `tool/e2e/` les rejoue tous. Les migrations sont appliquées en production hors CI
(voir `deploy.yml`) ; la base distante enregistre des versions horodatées, pas la
numérotation `00xx` du dépôt.

**Installer une migration en production (directeur, 16/11/2026, consigne 21) : c'est l'agent qui
l'installe, plus le directeur.** Le directeur n'a jamais demandé à coller lui-même les migrations ; cette
pratique venait des agents. Le pilote, ou l'agent chargé du lot, installe la migration avec
`apply_migration` quand elle est nécessaire, en suivant à la lettre la checklist « Installer une
migration en production » de `supabase/CLAUDE.md`, puis vérifie en production et en rend compte.
Aucune erreur n'est admise en base (« Make no mistakes in the data base »). Le serveur Supabase demande
une seconde confirmation pour tout `DELETE`, `DROP` ou `TRUNCATE` : compter ces mots avant d'appeler
`apply_migration` ; au-dessus de 0 (seule exception admise : la réécriture d'un CHECK), s'arrêter et en
parler au directeur. La page à coller (`tool/page_migrations/generer.py`, règle du 23/10) ne sert plus
que si le directeur la demande. Détail historique : `docs/orchestration/LECONS-MIGRATIONS-STAGING.md`.

## État du code à connaître

- **Code présent mais non branché : `docs/current/INVENTAIRE-NON-BRANCHE-2026-10-31.md`.**
  Tout lot le lit d'abord et cherche dans le dépôt ce qui fait déjà la chose avant d'écrire
  une ligne ; son bilan dit ce qui a été réutilisé, et ce qui a été écarté et pourquoi.
  Lots Teaching Core D, F, H : l'essentiel est raccordé à `/salle` (relevé du 31/10) ;
  restent non branchés `session_persistante`, `portee_outils_salle`, une partie de
  `tc_etat_partage`, `tc_flux_academique`, `tc_dock` (voir l'inventaire). Ne pas les
  dupliquer ; un module en double d'un module branché ne se supprime qu'avec l'accord du
  directeur (accord général du 29/11/2026 pour tout écran remplacé par un lot : voir les invariants).
- Une seule salle : `/salle` (`features/salle`, atteinte par les quatre rôles). L'ancienne
  `/tc/classe` (`features/tc_classe_live`) est supprimée depuis le 17/10/2026
  (`DECISION-ENTREE-2026-10-17.md`) ; sa fiche pédagogique de séance vit dans
  `features/salle/fiche_seance.dart`.
- `/tc/groupes` montre au tuteur les **vraies classes** de sa famille : en production,
  `portGroupesProvider` lit `mes_groupes_famille_v` (`core/tc_groupe/groupes_supabase.dart`). La
  démonstration ne sert que derrière `PLAYGROUND` (correction du 08/11/2026 : la ligne précédente
  disait « démonstration », c'était faux).
- Le matching individuel par disponibilités (`core/matching`, `features/creneaux`,
  `features/disponibilites`, `admin_attribution`) est remplacé par le choix d'une classe
  précréée (`00`, contradictions résolues). Les disponibilités restent utiles pour
  options, exceptions et liste d'attente.
- « Mode enfant » devient « Interface guidée », activable aussi par un adulte. Le
  Teaching Core emploie déjà `interfaceGuidee`.
- Le bandeau « Cours enregistré » et le point de contrat sur l'enregistrement audio ne
  correspondent à aucun enregistrement réel côté client : arbitrage ouvert (`06`).
- Galerie (`/_galerie`) et playground sont des outils de développement derrière
  `GALERIE` et `PLAYGROUND`, forcés à `false` en production.

## Mémoire de l'agent

`C:\Users\dell\.claude\projects\C--\memory\MEMORY.md` (index court). Les mémoires
antérieures au 23 septembre 2026 sont sous `memory/archive/`. Ce fichier n'existe que sur le
poste du directeur : une session cloud n'a pas de mémoire durable, le dépôt en tient lieu.
