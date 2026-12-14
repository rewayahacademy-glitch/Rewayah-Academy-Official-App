# MANQUES-GESTES (14/12/2026) : chaque manque a son geste réel

Plainte du directeur (14/12/2026) : « Changer la photo et le bouton est apparu, mais quand tu le cliques, ça ouvre
juste le dossier. Ça fait rien du tout. » Règle 3 de `CLAUDE.md` : un bouton porte son verbe et fait ce qu'il dit.
Inventaire des actions du 13/12, ligne 17 (« liste de ce qui manque, chaque manque avec son geste »).

Décision du pilote (14/12), que le directeur peut changer : « Compléter le dossier », qui ne faisait rien, devient
« Relancer la famille ».

**État : codé, non prouvé.** Rien n'est installé en production (migration `20261214600000` comprise). « Fait » ne se
dira qu'après la preuve du directeur en production.

## 1. La chaîne de chaque geste (règle 2), écrite avant le code

### G1. « Ajouter la photo » / « Changer la photo » (volet de l'élève, « Ce qui manque » du dossier)

| Maillon | Ce qui se passe |
| :--- | :--- |
| Bouton | « Ajouter la photo » s'il n'y a pas de photo, « Changer la photo » s'il y en a une. Rendu seulement si le serveur donne `comptes.corriger` et hors connexion jamais (`peutCorriger`, celui de #956). Sinon aucun bouton : la ligne dit « Ce geste n'est pas ouvert à votre compte. » |
| Toucher | Ouvre **directement** la feuille de #956 (`ouvrirChangerPhoto`, extraite de `ChangerPhotoDossier`, le même composant, jamais recopié) : choisir une photo, motif, « Changer la photo ». Le volet reste ouvert dessous ; on ne part pas vers le dossier. |
| Écriture en base | `preparer_photo_eleve_direction` (dépôt ouvert dix minutes dans le seul dossier de l'élève), dépôt du fichier, `poser_photo_eleve_direction` (motif, journal, `compte_corrige` nature photo à la famille). Inchangé, de #956. |
| État de l'objet | `student_profiles.avatar_storage_key` posé ; le signal `photo_manquante` tombe. Sur le dossier : « Photo changée par X, le … » (`faits_corrections_eleve`, #956). |
| Direction | La photo partout (`photoPersonneProvider` relu) ; la ligne « La photo manque » disparaît du dossier ; la liste et le volet la perdent à la relecture de la liste. |
| Famille | Notification `compte_corrige` (nature photo), de #956. |
| Enseignant | La photo de l'élève dans sa classe et la salle. |
| Où l'on se retrouve | Là où l'on était (volet ou dossier), avis en haut « La photo est changée. » |

### G2. « Placer dans une classe » (volet de l'élève, « Ce qui manque » du dossier)

| Maillon | Ce qui se passe |
| :--- | :--- |
| Bouton | Rendu seulement avec la capacité `classes.placer` (celle des boutons « Placer ici » du dossier). Sinon la ligne dit « Ce geste n'est pas ouvert à votre compte. » |
| Toucher | Ouvre **directement** le placement : la section « Classe » du dossier (`SectionPlacementDossier`, la même, réutilisée) dans un panneau à droite sur ordinateur, une feuille du bas au téléphone (`ouvrirPlacementEleve`). Plus de clic par le dossier. |
| Écriture en base | « Placer ici » : `placer` (port de placement, inchangé), avec sa feuille de réserves quand le serveur en donne. |
| État de l'objet | L'élève est membre de la classe ; sa situation devient « En classe » ; la phrase d'état du serveur le dit. |
| Direction | Le panneau montre la classe actuelle ; le dossier et la fiche sont relus ; la première page de la liste des élèves est relue (`elevesPremierePageProvider`) : l'élève quitte « À placer ». |
| Famille | Ce que `placer` envoie déjà (inchangé). |
| Enseignant | L'élève dans sa classe (inchangé). |
| Où l'on se retrouve | Dans le panneau de placement, qui montre la classe ; on le ferme pour revenir au volet ou au dossier. |

### G3. « Relancer la famille » (volet, « Ce qui manque » du dossier) et « Demander au tuteur » (section « Classe » du dossier, photo manquante)

| Maillon | Ce qui se passe |
| :--- | :--- |
| Bouton | Rendu seulement si la lecture serveur `relance_manques_eleve` dit `peutRelancer` (capacité `messages.ecrire_familles`, quelque chose manque, quelqu'un est joignable, pas déjà relancée aujourd'hui). Sinon une phrase vraie dit pourquoi (« Personne dans la famille n'a de compte actif : il n'y a personne à prévenir. », « Relancée aujourd'hui : une relance par jour. »). |
| Toucher | Le geste part tout de suite (courant, pas d'argent ni de compte) ; le bouton attend la réponse. |
| Écriture en base | `relancer_famille_manques(eleve, cle)` (migration `20261214600000`) : une notification `famille_manques` à chaque tuteur actif du foyer (ou à l'élève adulte lui-même), qui nomme ce qui manque (`photo`, `dossier`) ; une ligne `fait` au journal des gestes de l'élève (`notifies`, `manques`). Une par élève et par jour de l'académie. Si personne n'a pu être prévenu (`notifies = 0`), le geste est **refusé** (`famille_injoignable`) et rien n'est écrit comme fait. |
| État de l'objet | « Famille relancée par X, le … » (lu au journal par `relance_manques_eleve`), la même phrase dans le volet et dans le dossier, sous ce qui manque. |
| Direction | L'avis en haut : « Famille relancée. Personnes prévenues : n. » ; en cas de refus, l'avis dit la cause et reste. |
| Famille | Une notification dans la cloche (aucun courriel) : « La direction attend pour Prénom : la photo, la fiche d'inscription. » Elle ouvre l'accueil (`/tuteur`, comme `whatsapp_demande` : le CHECK des destinations n'admet pas la fiche d'un enfant). Elle informe, elle n'agit pas : la photo s'ajoute depuis la fiche de l'enfant. |
| Enseignant | Rien. |
| Où l'on se retrouve | Là où l'on était ; le bouton est remplacé par la phrase écrite sur l'objet. |

### G4. Numéro WhatsApp (« Ce qui manque » du dossier)

| Maillon | Ce qui se passe |
| :--- | :--- |
| Bouton | Le composant unique de #956, `LigneWhatsappDirection`, posé tel quel sur la ligne « Le numéro WhatsApp de la famille manque » : « Demander le numéro » et « Ajouter le numéro », seulement quand le serveur dit qu'ils peuvent aboutir ; sinon sa phrase vraie. La ligne n'apparaît que si le serveur dit que le numéro manque et qu'il n'est pas masqué. |
| Écriture, état, famille | Ceux de #956 (`demander_whatsapp_famille`, `ajouter_whatsapp_famille`), inchangés. Les deux lignes WhatsApp du dossier (Famille et Ce qui manque) lisent le même fournisseur : un geste sur l'une change l'autre. |

### G5. Fuseau à confirmer (volet) : inchangé

« Écrire à la famille » (`LienEcrireEmail`) était déjà un vrai geste ; il n'est pas touché.

## 2. Ce qui bouge par rapport à l'application actuelle

Rien ne se déplace : seuls des boutons s'ajoutent, ou font enfin ce qu'ils disent.

| Où | Avant | Après | Phrase du directeur |
| :--- | :--- | :--- | :--- |
| Volet de l'élève, « Ce qui manque », photo | « Ajouter la photo » ouvrait le dossier | Ouvre la feuille de la photo ; « Changer la photo » s'il y en a une ; aucun bouton sans le droit | « quand tu le cliques, ça ouvre juste le dossier. Ça fait rien du tout. » (14/12) |
| Volet, « Ce qui manque », classe | « Placer dans une classe » ouvrait le dossier | Ouvre le placement du dossier dans un panneau | idem |
| Volet, « Ce qui manque », dossier | « Compléter le dossier » ouvrait le dossier | « Relancer la famille », vrai geste, et « Famille relancée par X, le … » | idem ; décision du pilote du 14/12 |
| Dossier, « Ce qui manque » | Des lignes sans geste (photo, dossier) | Chaque ligne a son geste (photo, placement, relance, WhatsApp) ; une ligne sans geste possible le dit | Inventaire ligne 17 |
| Dossier, section « Classe », photo manquante | « demandez-la au tuteur » sans bouton | « Demander au tuteur » (la relance de G3) | Règle 3 |

## 3. Ce qui n'est pas fait, ou pas prouvé

- Rien n'est prouvé en production ; la migration `20261214600000` n'est pas installée.
- La famille n'a pas, sur son accueil, de ligne « À faire » pour la photo ou la fiche : la notification ouvre
  l'accueil, la photo s'ajoute depuis la fiche de l'enfant. Une ligne « À faire » est un autre lot.
- La liste des élèves ne montre pas « Famille relancée » sur sa ligne (seuls le volet et le dossier) : ajouter ce champ à
  `lister_eleves` serait une retouche de la fonction de la liste, hors de ce lot.
- Dépend de #956 (non fusionnée au moment d'écrire).

## 4. Captures (R3)

Polices réelles, données fictives (« Famille Exemple », « Amina K. »), produites par
`test/features/admin_eleves/manques_gestes_test.dart` avec `CAPTURE_DIR` :

| Fichier | Ce qu'il montre |
| :--- | :--- |
| `manques_volet_fr_390.png`, `manques_volet_fr_1280.png` | Le contenu du volet de l'élève, « Ce qui manque » : « Placer dans une classe », « Ajouter la photo », « Relancer la famille » et la phrase « Famille relancée par Amina K., le … » |
| `manques_volet_ar_390.png`, `manques_volet_ar_1280.png` | Le même en arabe, de droite à gauche |

À 1280, la capture montre le contenu du volet seul, sur toute la largeur de la vue de test ; dans l'application, ce
contenu vit dans le panneau latéral de la liste. Une capture prouve le rendu d'un état simulé, pas le geste en
production.
