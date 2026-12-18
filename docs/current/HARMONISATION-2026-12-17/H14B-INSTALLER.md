# H14-B : la page « Installer l'application » (`/installer`)

Lot H14 (« les notifications atteignent les gens »), morceau B, demandé en premier par le pilote le
18/12/2026 : les courriels de H15 (#1005) portent le lien `https://app.rewayahacademy.com/#/installer`,
et le pilote ne les fusionne pas tant que cette page n'existe pas en production.

Demande du directeur (18/12/2026) : « il faut ajouter un lien de téléchargement de l'app là où c'est
visible surtout pour les candidats sans oublier les élèves/famille, tu peux même ajouter le lien sur
les e-mails et pour ios je sais pas comment tu vas faire pour que le max ait l'app téléchargée ».
Il n'y a pas d'application de magasin (décision du 30/10) : « télécharger » veut dire ajouter
Rewayah à l'écran d'accueil.

## 0. Ce qui est faux, bloqué ou non prouvé

- **Rien n'est prouvé en production** : la page n'existe qu'après fusion ; la preuve est le
  directeur qui ouvre le lien sur son iPhone (Safari, puis une autre application), sur un Android et
  sur son ordinateur.
- **Les libellés exacts d'iOS 26 en français ne sont pas vérifiés** sur un appareil : les étapes
  nomment « Partager » et « Sur l'écran d'accueil » (libellés connus d'iOS) ; le menu aux trois
  points d'iOS 26 et l'interrupteur « app web » sont décrits sans citer leur libellé.
- **Sur iPhone, l'application installée ne garde pas la connexion de Safari** (stockage séparé,
  règle d'Apple) : la personne se reconnecte une fois. La page le dit à l'étape 4.
- Les liens visibles dans l'application (candidat, famille, élève, enseignant) ne sont **pas** dans
  ce morceau : ils sont dans le morceau suivant, `H14C-LIENS.md`.

## 1. La chaîne du geste (règle 2)

| Maillon | Ce qui se passe | Où |
| :--- | :--- | :--- |
| Lien | Courriel (H15) ou lien de l'application : `/#/installer` | `Routes.installer` |
| Garde | Ouverte sans connexion, connecté, en attente, suspendu, hors ligne : jamais redirigée | `deciderRedirection` (comme `/avis`) |
| Coque | Page d'entrée, hors de la coque des rôles (comme `/juridique` et `/avis`, décision du pilote du 18/12) : pas de barre latérale à 1440 ; la sortie est le disque de retour, à toutes les tailles (page d'avant, sinon la racine, que la garde envoie à l'accueil du rôle) | `PageShell(onRetour:)`, `_horsDefinition` du garde bureau |
| Lecture de l'appareil | `rewayahInstall.etat()` : `ouverte` (écran d'accueil), `installee` (pendant la visite), `proposable` (Chrome, Edge), `ios_safari`, `ios_autre` (Chrome iOS, Gmail, WhatsApp, Instagram…), `autre` | `web/push_client.js`, `InstallationSysteme` |
| Regarder | N'écrit rien : aucune installation, aucun abonnement, aucune lecture du serveur sans session | page |
| Chrome / Edge | « Installer l'application » ouvre la demande du navigateur (annonce `beforeinstallprompt` gardée, jamais ouverte seule) ; le bouton montre son attente | `_InstallationProposee` |
| Acceptée | Écho « C'est fait » en haut ; la page relit l'appareil et dit, sur elle-même, « C'est fait : Rewayah est sur votre écran d'accueil » | `etatInstallationProvider` |
| Refusée | Écho d'échec (« reprendre par le menu ») ; l'annonce est consommée, la page montre le menu du navigateur | idem |
| iPhone, Safari | Quatre gestes illustrés par l'icône telle qu'on la voit (Partager, Sur l'écran d'accueil, Ajouter, ouvrir et se connecter) ; une phrase pour une page ouverte dans une autre application | `_EtapesSafari` |
| iPhone, ailleurs | « Copier le lien de cette page » (écho « Lien copié »), puis Safari ; raccourci « Ouvrir dans Safari » | `_OuvrirDansSafari` |
| Autre navigateur | Téléphone : le menu (trois points), « Installer l'application » ou « Ajouter à l'écran d'accueil » ; dans une application, ouvrir dans Chrome | `_MenuDuNavigateur` |
| Ordinateur (H14, pilote, 18/12 : « un code QR du lien d'installation, au-dessus du lien en texte, qui reste ») | Dans tous les états lus : le téléphone d'abord, « Visez ce code avec l'appareil photo de votre téléphone. », le QR code du lien (noir sur blanc dans les deux thèmes, 200 points, marge de quatre modules, lu au lecteur d'écran par sa phrase), puis « Ou ouvrez ce lien sur votre téléphone : » et le lien en texte, sélectionnable. Sur iPhone, l'appareil photo ouvre le lien dans Safari, le seul navigateur qui l'installe. Ensuite l'ordinateur : Chrome, Edge : « Installer sur cet ordinateur », seul bouton plein, en bas ; autre navigateur : rien de nécessaire ; application de l'ordinateur : « installée sur cet ordinateur » (jamais « ce téléphone » ni « écran d'accueil ») | `_SurOrdinateur`, `_VersLeTelephone`, `_QrInstallation` |
| Dans l'application installée | « Vous êtes dans l'application » ; sans connexion : « Se connecter » ; connecté : la phrase de l'appareil et « Recevoir les notifications sur cet appareil » (même geste que la feuille des notifications), puis « Aller à mon espace » | `_DejaInstallee`, `_EtapeNotifications` |
| Compte sans notifications | (enfant, compte en attente tant que H14 n'est pas installé) : seulement « Aller à mon espace » | idem |

## 2. Fichiers

- `lib/features/installer/installer_page.dart` (nouveau, ligne dans `tool/nouveaux_fichiers_autorises.txt`).
- `lib/core/push/port_push.dart` : `EtatInstallation`, `InstallationApplication`.
- `lib/core/push/navigateur_push_web.dart`, `navigateur_push_memoire.dart` : `InstallationSysteme`.
- `lib/core/push/reglages_push.dart` : `installationProvider`, `etatInstallationProvider`.
- `web/push_client.js` : `window.rewayahInstall` (`beforeinstallprompt`, `appinstalled`).
- `lib/core/router/routes.dart`, `redirection.dart`, `app_router.dart` : la route publique.
- `lib/core/icons/app_icons.dart` : `partagerSafari`, `ecranAccueil`, `safari`, `menuNavigateur` (Phosphor, présents dans les deux graisses).
- Textes `installer.*` en français, anglais et arabe ; sources dans `tool/libelles_sources.json`.
- Tests : `test/features/installer/installer_page_test.dart` ; captures :
  `test/capture/h14_installer_capture_test.dart`, `docs/current/captures/E2E/h14-installer/`.

## 3. Ce que le directeur essaie après la fusion

1. Sur son iPhone, dans Safari : ouvrir `app.rewayahacademy.com/#/installer`, suivre les quatre
   gestes, ouvrir Rewayah depuis l'icône, se connecter, toucher « Recevoir les notifications ».
2. Sur son iPhone, depuis Gmail ou WhatsApp : la page demande d'ouvrir le lien dans Safari.
3. Sur un Android (Chrome) : « Installer l'application », puis l'icône sur l'écran d'accueil.
4. Sur l'ordinateur : la page montre un code carré ; le viser avec l'appareil photo de l'iPhone ouvre la page dans
   Safari, avec les quatre gestes. Le lien reste écrit dessous.
