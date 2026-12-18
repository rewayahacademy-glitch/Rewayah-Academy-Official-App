# H14-C : le lien « Installer l'application sur ce téléphone »

Lot H14 (« les notifications atteignent les gens »), morceau C, après la page `/installer` (H14-B).

Demande du directeur (18/12/2026) : « il faut ajouter un lien de téléchargement de l'app là où c'est
visible surtout pour les candidats sans oublier les élèves/famille ». Consigne du pilote (18/12) :
« candidat d'abord (page d'attente, là où il revient le plus souvent), puis famille et élève
(accueil), puis enseignant. Une ligne discrète, jamais un bandeau de couleur sur un côté (« lèvre »
interdite), cachée en mode application. »

## 0. Ce qui est faux, bloqué ou non prouvé

- **Rien n'est prouvé en production** : la preuve est le directeur qui ouvre son dossier de
  candidat, l'accueil d'une famille et la journée d'un enseignant sur son iPhone dans Safari (le lien
  est là), puis depuis l'icône de l'écran d'accueil (le lien n'y est plus).
- **Le candidat installe l'application mais ne reçoit pas encore de notification** : le serveur
  refuse les notifications aux comptes en attente tant que la migration du morceau suivant (H14,
  notifications des candidats) n'est pas installée. Le lien ne promet donc rien d'autre que
  l'installation ; la page `/installer` le dit pour qui est connecté (« Aller à mon espace » seul).
- **Sur ordinateur, aucun lien, sauf pour le candidat** (H14, pilote, 18/12 : « sur l'accueil du candidat seulement,
  garde une ligne discrète « Installer l'application sur votre téléphone » qui ouvre /installer ») : la ligne du
  candidat ouvre le QR code de `/installer` ; famille, élève et enseignant n'ont rien de plus sur ordinateur.
- **Android : un appareil lu une fois par ouverture de la page.** Si la personne installe par le
  menu de son navigateur sans passer par `/installer`, le lien reste affiché jusqu'à la prochaine
  ouverture de l'accueil, ou disparaît dès qu'elle ouvre l'application installée.

## 1. La chaîne du geste (règle 2)

| Maillon | Ce qui se passe | Où |
| :--- | :--- | :--- |
| Lecture de l'appareil | Téléphone ou tablette (`mobile`), puis l'état d'installation déjà lu par H14-B | `installationProvider`, `etatInstallationProvider` |
| Rendu | Une ligne `LienFleche` (icône de téléchargement, « Installer l'application sur ce téléphone », ou « sur cette tablette » quand le côté court de l'écran atteint le seuil de la tablette d'`AppGabarit`, flèche), au bord de début. Aucun fond, aucune bordure, aucune couleur sur un côté | `LienInstallerApplication` (`installer_page.dart`) |
| Caché | Ordinateur (sauf le candidat : « Installer l'application sur votre téléphone », dans tous les états lus sur le web, `aussiSurOrdinateur`) ; application ouverte depuis l'écran d'accueil (`ouverte`) ; installée pendant la visite (`installee`) ; hors du web (`sansObjet`) ; appareil pas encore lu ; lecture en échec. Rien ne prend de place, ni le lien ni ses écarts | `aSaPlace` |
| Candidat | Dossier, sous « À faire maintenant » et « Ensuite », avant les lignes du dossier. Pas pour une candidature retirée ou fermée (la reprise passe d'abord) | `OngletDossier` |
| Famille | Accueil, fixe avec la rangée des profils, sous « Utiliser un autre appareil ». Il s'efface, comme lui, devant « Rejoindre » ou une alerte (paiement, appareil d'un enfant), qui restent en tête | `AccueilFamillePage` (`contenuProfil`) |
| Élève adulte | Accueil, sous la salutation (et sous le suivi de l'attente d'une classe), avant la prochaine séance | `AccueilAdultePage` |
| Enfant | Rien : un compte d'enfant ne reçoit pas de notification | (aucun) |
| Enseignant | Journée, sous les alertes de tête (entretien du jour, invitation à l'équipe), avant la journée | `JourneePage` |
| Toucher | Ouvre `/installer` par-dessus la page (retour à la page d'avant) ; regarder n'écrit rien | `GoRouter.push(Routes.installer)` |
| Après l'installation | Ouverte depuis l'icône : le lien n'existe plus nulle part | `aSaPlace(ouverte) == false` |

## 2. Fichiers

- `lib/features/installer/installer_page.dart` : `LienInstallerApplication` (aucun fichier nouveau dans `lib/`).
- `lib/features/candidature/onglet_dossier.dart`, `lib/features/accueil_famille/accueil_famille_page.dart`,
  `lib/features/accueil_adulte/accueil_adulte_page.dart`, `lib/features/journee/journee_page.dart` : une ligne chacun.
- Texte `installer.lien` en français, anglais et arabe ; source dans `tool/libelles_sources.json`.
- Tests : `test/features/installer/lien_installer_test.dart` (le lien seul, l'élève adulte),
  `test/features/candidature/accueil_candidat_test.dart`, `test/features/accueil_famille/titulaire_sans_appareil_test.dart`,
  `test/features/journee_test.dart` (groupes « H14-C ») ; appareil simulé : `test/features/installer/fausse_installation.dart`.
- Captures : `docs/current/captures/E2E/h14-liens/`.

## 3. Ce que le directeur essaie après la fusion

1. Sur son iPhone, dans Safari, connecté avec un compte de candidat : sous « À faire maintenant »,
   la ligne « Installer l'application sur ce téléphone » ; la toucher ouvre la page d'installation.
2. Même chose avec une famille (sous « Utiliser un autre appareil ») et un enseignant (en haut de
   « Aujourd'hui »).
3. Après l'installation, ouvrir Rewayah depuis son icône : la ligne n'apparaît plus.
4. Sur l'ordinateur : aucune ligne, sauf dans le dossier du candidat (« Installer l'application sur votre téléphone »,
   qui ouvre le QR code).
