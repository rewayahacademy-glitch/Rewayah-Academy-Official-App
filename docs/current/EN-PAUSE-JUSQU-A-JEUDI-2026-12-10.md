# En pause jusqu'au jeudi 10/12/2026, ou jusqu'à l'ordre du directeur

Directeur, 04/12/2026, mot pour mot : « tout ce qui n'est pas commencé doit être programmé pour après
"jeudi" ou lorsque je vais dire de réactiver. assure-toi qu'on ne perd aucune tâche planifiée hier.
tu finis ce qui est en cours et on s'arrête. mais le plus important c'est de régler le problème des
blocages des inscriptions et des les relancer ».

Règle : **aucun agent ne lance une ligne de la section 3 avant le jeudi 10/12/2026, sauf si le
directeur dit « réactiver »**. Le jour de la reprise, on repart de cette page, dans l'ordre de la
section 1, puis de la section 3.

## 0. Faux, bloqué ou non prouvé, d'abord

- **Les blocages d'inscription ne sont pas prouvés réglés.** Le correctif de la connexion qui
  n'avançait pas après le code accepté (L1-SESSION, P0-A) est en production depuis le 04/12 à
  10:12 UTC (#812). Mais en production, lu le 04/12 vers 22:10 UTC : **71 comptes sans profil**,
  dont 35 qui se sont déjà connectés, et **le seul compte créé depuis #812 (le 04/12 à 16:04 UTC)
  s'est connecté sans qu'un profil soit créé**. Aucun profil n'a été créé depuis #812. On ne sait pas
  encore si cette personne s'est arrêtée d'elle-même ou si elle est encore bloquée.
- **Personne n'a été relancé.** La relance des comptes bloqués attend la preuve que l'inscription
  passe : relancer vers un parcours encore cassé ferait perdre ces personnes une seconde fois.

## 1. Seul chantier qui continue : les inscriptions bloquées (priorité du directeur)

1. Trouver pourquoi le compte du 04/12 à 16:04 UTC n'a pas de profil (journaux auth et API de
   production, lecture seule) ; corriger si c'est un défaut ; une PR.
2. Le directeur fait lui-même une inscription complète en production (preuve).
3. Relancer les 71 comptes sans profil : liste lue en production, message dans leur langue, par le
   canal courriel de l'application (jamais un envoi à la main) ; écarter les candidats enseignants
   qui ont déjà un dossier et les adresses fautives (R25 de `RETOURS-TERRAIN-INSCRIPTIONS.md`).
4. Écrire le cas dans `RETOURS-TERRAIN-INSCRIPTIONS.md`.

## 1 bis. Fait le 04/12 au soir (à prouver)

- **Relance envoyée** (ordre du directeur : « il faut les relancer quand même avec des messages simples ») :
  migration `20261210218000_relance_inscriptions_04_12.sql`, dans `main` par #839, jouée en production à 22:18 UTC ;
  11 courriels envoyés à 22:19 UTC (9 fr, 2 en), sans traduction automatique. Destinataires : 9 comptes sans profil
  créés depuis le 01/12 (dont 5 candidats enseignants, découverts ensuite) et 2 adultes admis sans classe. Ne pas la
  refaire ; rejouer la migration ne renvoie rien (clé d'idempotence).
- **Cause trouvée** (R49 de `RETOURS-TERRAIN-INSCRIPTIONS.md`) : (a) l'accueil adulte sans classe ne menait pas aux
  horaires, corrigé par #841 ; (b) 4 élèves ou familles venus du navigateur intégré de Facebook perdent leurs réponses
  quand le lien s'ouvre dans Chrome : **corrigé par #843**, en production le 04/12 vers 23:59 UTC (code à 6 chiffres dans le
  navigateur d'une application, Facebook, Instagram, Messenger, Threads, TikTok ; Google masqué ; envoi gardé 1 h ; même
  traitement sur `/connexion`). Non essayé dans un vrai navigateur Facebook. Textes écrits par l'agent, à valider.
- Restes de #843, non corrigés : la récupération d'accès (`/connexion/recuperation`, « Lien expiré ou jamais reçu ? »)
  n'a ni champ de code ni traitement du navigateur d'une application (déjà ainsi avant #843) ; `/connexion` oublie
  l'état « envoyé » si l'onglet se recharge ; les réponses ne sont pas gardées côté serveur avant le compte (point b).
- Défauts vus, non corrigés : la carte « Choisir un créneau » s'étire sur toute la largeur à 1280 et 1440 ; un adulte
  lit son propre prénom à la troisième personne (« Les horaires ouverts pour … »).

## 2. En cours le 04/12 : on finit, puis on s'arrête

| Lot | État au 04/12 soir | Ce qui reste |
| :--- | :--- | :--- |
| #838 CHARGEMENT-CODE-1 suite | brouillon, contrôles rouges (`service_coran_livres_test.dart:144`), conflit `.g.dart` avec `main` | correction de l'agent, puis fusion par le pilote |
| HORAIRES-MINUTES (classe à 18 h 45, regroupement des demandes à la minute) | **fusionné (#840)**, migration `20261210216000` installée et vérifiée le 04/12 vers 23:00 UTC | preuve du directeur ; restent à l'heure pleine : modifier l'horaire d'une classe, `verifier_affectation_enseignant_base`, `groupes_admin`, pilotage, `publier_groupe_depuis_offre` |
| #814 (C3, ancienne PR) | remplacée par ce qui est déjà dans `main` | le directeur la ferme d'un clic (l'outil des agents ne peut pas fermer une PR) |

Déjà en production le 04/12 (à prouver par le directeur) : #836 FERMETURE-15 suite, #810 C6 écrans de
chargement avec Praxis, #834 maquettes et suite des lots, #812 L1, et les migrations C1, C3, C4,
fermeture à 15 min (installées et vérifiées).

## 3. En pause jusqu'au jeudi 10/12/2026 (rien n'est perdu)

### 3.1 Lots planifiés le 03/12 et le 04/12

| Lot | Où le reprendre | État |
| :--- | :--- | :--- |
| Les 22 lots des maquettes (garder chaque détail existant : couleur des profils, paiement, navigation) | `docs/current/REFONTE-ESPACES/LOTS-MAQUETTES-SUITE-2026-12-04.md` | non commencé |
| ADULTE-STANDARD-PAR-DEFAUT : l'Interface guidée reste pour tout le compte qui l'active ; l'adulte a l'affichage standard par défaut (valeur par défaut `'child'` de `student_profiles.interface_mode`, chemins d'insertion ; aucune donnée existante réécrite) | même fichier | non commencé |
| Bouton « Refuser » qui déborde à 1280 ; code PIN à taper au clavier physique | même fichier | non commencé |
| C7 : plantage au changement de thème en plein cours, éclair vert, halo du profil qui ne mène nulle part, écrans de téléphone étirés sur ordinateur, ombre de la barre du bas | PR #806 (brouillon, en conflit avec `main`) | code écrit, à remettre à jour |
| LÈVRE : retirer les trois barres de couleur sur un seul côté | PR #811 (brouillon) | code écrit, à vérifier |
| C2 : vidéo sobre (environ 500p, caméra coupée au partage d'un support, réciter = seule la vidéo de l'élève, pistes cachées désabonnées, voix intacte) | `docs/orchestration/` plan du 03/12 (PR #795) | non livré |
| C1, reste : test caméra et micro dès 20 min avant, attente avec Praxis | PR #795 | non commencé |
| C4, reste : espace du candidat simplifié ; ouvrir la lecture publique du guide (`app_config` `guide.lecture_publique`, décision du directeur) | PR #795 | serveur installé, le reste non |
| C5 : icônes (planche de choix) | PR #797 | planche seulement |
| PFS : point de fin de séance | PR #808 (conception) | conception seulement |
| CHARGEMENT-SUPPORTS : chargement des supports et du mushaf | PR #809 (conception) | conception seulement |
| FLUIDITÉ : apparitions brutales, défilement qui saute en fin de page (vidéos du 03/12) | PR #795 | non commencé |
| FERMETURE-15, point 4 : horloge de l'appareil quand l'heure du serveur n'a jamais été reçue ; bandeau de fermeture qui pousse le contenu | `docs/current/` (suite FERMETURE-15) | à décider après l'essai du directeur |
| #810, à relire : la phrase arabe du chargement lent (« صبركم ») et le style du bouton « Recharger » | `main` | à relire |
| Plan d'orchestration du 03/12 et maquettes D1 à D4 | PR #795, #798, #799, #801, #802 (brouillons, #795 et #806 en conflit) | documents à garder |
| Audit connexion et courriels | PR #800 | document à garder |
| DRAPEAUX-ENSEIGNANTS (2/3), VT-DEMANDE-RANG | PR #826, #825 (brouillons) | à vérifier puis fusionner |

### 3.1 bis Arrêter Google Traduction (directeur, 04/12/2026 : « on doit arrêter google translate, c'était une mauvaise suggestion »)

Premier lot à la reprise, juste après les inscriptions. Aujourd'hui, `supabase/functions/_shared/courriel/traduction.ts`
appelle l'API Cloud Translation (clé `GOOGLE_TRADUCTION_CLE`, décision COURRIELS-2 du 23/10) chaque fois qu'un
courriel n'est pas écrit dans la langue du destinataire, et `_shared/annonces/traduire_annonces.ts` traduit les
annonces (décision du 21/11). Relevé dans `main` le 04/12 :

- modèles écrits en français : 70 ; en arabe : 69 (il manque `invitation_associe`) ; en anglais : 55. Il manque
  `admission_precisions`, `admission_recue`, `admission_refusee`, `attente_candidat`, `compte_enseignant_valide`,
  `coordonnees_versement_changees`, `coordonnees_versement_validees`, `entretien_a_replanifier`, `entretien_rappel`,
  `entretien_rappel_direction`, `entretien_reserve`, `entretien_tenu`, `invitation_associe`,
  `invitation_famille_importee` et `message_candidat_recu` ; en espagnol et en portugais : 48 chacun ;
- les messages libres de la direction (`message_libre`, `nouvelles`) et les annonces passent toujours par Google ;
- les sujets des courriels de Supabase Auth (lien de connexion) dans chaque langue : à coller par le directeur
  (`docs/current/COURRIELS/SUPABASE-AUTH-A-COLLER.md`, PE-A1), **non vérifié** en production.

À faire : écrire les modèles manquants (fr, ar, en d'abord, compétence mots-rewayah), puis retirer l'appel à Google.
Pour les messages libres et les annonces, la direction écrit chaque langue, ou une autre traduction choisie par le
directeur. Ne pas retirer la clé avant : un échec de traduction envoie le courriel en français.

### 3.2 Seulement sur ordre du directeur (inchangé)

- H : harmonisation enseignant et famille, Interface guidée, scan d'un autre appareil depuis la
  connexion.
- PAIE : 45 % enfant, 47 % adulte, absence payée à moitié (`CANDIDATURES/LETTRE-CANDIDATS/REGLES-NOUVELLES.md`).
- Les PR plus anciennes en brouillon (#789, #786, #758, #739, #726, #725, #655, #626 à #638, #421,
  #382, #26) gardent leur statut dans `docs/current/REGISTRE-LOTS.md`.
