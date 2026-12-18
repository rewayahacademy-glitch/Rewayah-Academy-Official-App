# H15 : les courriels mènent à l'application, le remplacement atteint toujours un enseignant

Directeur, 18/12/2026 : « il faut ajouter un lien de téléchargement de l'app là où c'est visible surtout pour les
candidats sans oublier les élèves/famille, tu peux même ajouter le lien sur les e-mails […] Assure-toi que les notifs
marchent, les push, etc. Car une grande promesse est construite autour... Comme les remplacements pour être sûr que
l'élève ne manque jamais ses cours. »

Décision du pilote (règle 8, ligne H15 de `docs/current/REGISTRE-LOTS.md`), qui amende l'arbitrage du 17/12 « les
alertes de remplacement ne partent plus par courriel » : cet arbitrage supposait que le push atteint les enseignants ;
le 18/12 il n'en atteint que 2 sur 5 et aucun iPhone. Un enseignant **actif** (jamais un candidat) sans push qui marche
reçoit l'alerte de remplacement par courriel ; la direction de même pour un incident de séance. Le courriel cesse dès
que le push marche pour cette personne. Les diffusions de masse restent sans courriel.

## 1. Mesures en production (18/12/2026, lecture seule)

- Enseignants actifs : 5. Un seul a un abonnement push dont le dernier envoi a réussi ; un autre a un abonnement dont le
  dernier envoi a échoué (« http 403 » d'Apple) ; trois n'ont aucun abonnement. Direction active : 1, sans abonnement.
- 60 derniers jours (avant H3) : `remplacement_pre_alerte` 87 courriels, `remplacement_avertissement` 29,
  `remplacement_personne_en_salle` 27, `seance_reportee_direction` 15, `remplacement_propose` 7.
- `remplacement_propose` (l'alerte « J'accepte » envoyée à toute l'équipe quand une absence est déclarée) n'est **pas**
  dans la liste `courriels.modeles_jamais` de H3 : il part encore par courriel à **tous** les enseignants, push ou non.
  C'est une alerte de remplacement : elle suit désormais la même règle que les autres (arbitrage de l'agent du lot,
  règle 8, écrit ici et dit au pilote).

## 2. La règle, en une phrase

**Une alerte de remplacement ou un incident de séance arrive toujours dans la cloche et, si la personne a un push qui
marche, en push ; si elle n'en a pas, et seulement si c'est un enseignant actif ou une personne de la direction, elle
arrive aussi par courriel, une fois par alerte, avec la phrase qui dit pourquoi et le lien pour installer
l'application.**

- « Push qui marche » = une seule fonction serveur, `private.push_marche(personne)` : le compte a droit au push, il a au
  moins un abonnement actif, et le **dernier envoi** vers lui n'est pas en échec (un envoi en attente de nouvel essai
  après une erreur compte comme un échec). Sans aucun envoi encore, un abonnement neuf compte comme qui marche.
- Les modèles concernés sont un réglage, `courriels.repli_sans_push` : `remplacement_pre_alerte`,
  `remplacement_avertissement`, `remplacement_propose` (enseignant appelé ou titulaire), `remplacement_personne_en_salle`,
  `enseignant_sorti_salle`, `seance_reportee_direction` (direction). Hors de cette liste, un modèle de
  `courriels.modeles_jamais` reste sans courriel pour tout le monde (`remplacement_inutile`, par exemple).
- Une alerte vers plus de `notifications.seuil_diffusion` personnes sans push (50 aujourd'hui) n'écrit jamais plus de ce
  nombre de courriels (arbitrage du 17/12 : une diffusion à plus de 50 personnes n'envoie jamais un courriel par
  personne). Arbitrage de l'agent : les 50 premiers servis plutôt qu'aucun, parce que la promesse est que la classe
  trouve un enseignant.
- Une personne reçoit au plus un courriel par alerte (même modèle, même séance, même cycle de remplacement). Pour la
  direction, quand la même alerte arrive par deux chemins (la notification, puis l'appel direct qui porte la classe et
  l'enseignant), la seconde complète la première ligne au lieu d'en écrire une autre. Une seconde sortie du même
  enseignant pendant la même séance n'écrit pas de second courriel (elle est dans la cloche et en push).
- La limite de la direction à un courriel automatique par 24 h (DIR-3, H3) ne bloque pas un courriel de repli : elle
  supposait que l'urgent arrive en push.
- Ces courriels sont de la catégorie « classes », essentielle comme avant (pas de lien de désinscription) : une alerte
  de remplacement n'est pas une lettre d'information.
- Candidats (`pending_kyc`), familles, élèves, comptes désactivés : jamais de courriel de repli.

## 3. La chaîne du geste, maillon par maillon (règle 2)

| Geste | Ce qui s'écrit (serveur) | Ce que voit la personne | Les autres rôles | Ce qui en découle |
| :- | :- | :- | :- | :- |
| L'enseignant n'est pas dans sa salle à T + 3 min | `remplacement_auto_passer` (inchangée) écrit `remplacement_avertissement` au titulaire et `remplacement_pre_alerte` à l'équipe | Titulaire sans push : cloche + courriel « Vous n'êtes pas dans la salle » avec la ligne de repli. Avec push : cloche + push, rien d'autre | Enseignants de l'équipe sans push : cloche + courriel « Un remplacement se prépare » ; avec push : push. Candidats : rien | Celui qui lit le courriel ouvre « Remplacements » et se déclare prêt : même circuit qu'avant (rang, fenêtre, remplaçant pris) |
| Une absence est déclarée (par le titulaire ou par le serveur) | Déclencheur existant : `remplacement_propose` à l'équipe | Sans push : cloche + courriel « Un remplacement vous est proposé » avec la ligne de repli ; avec push : push seulement (**avant H15 : un courriel à tous**) | — | « J'accepte » dans l'application : rang, fenêtre, « Un autre enseignant a pris ce cours » |
| Personne en salle à T + 3 min | Étape d (inchangée) : notification de la direction, puis appel direct à la file des courriels | Direction sans push : un seul courriel « Personne n'est dans la salle », avec la classe et l'enseignant, et la ligne de repli ; avec push : push + cloche | — | La direction trouve un remplaçant ou prévient les familles |
| L'enseignant sort plus de 60 s pendant son cours | `as_sorties_enseignant` ou `signaler_sortie_enseignant` (inchangées) : notification `enseignant_sorti_salle` | Direction sans push : un courriel par séance ; avec push : push + cloche | Le circuit du remplacement repart (H2) : les enseignants sans push reçoivent la pré-alerte par courriel | — |
| Séance non tenue à T + 30 min | Étape e (inchangée) : appel direct `seance_reportee_direction` | Direction sans push : courriel « Séance reportée : nouvelle date à fixer » + cloche ; avec push : push + cloche | Familles : courriel « Séance reportée » (inchangé) | La direction fixe la nouvelle date |
| La personne installe l'application et active les notifications (H14) | `abonnements_push`, puis le premier push réussi (`push_sortants` « envoye ») | Plus aucun courriel de repli dès ce premier push réussi | — | Si un push échoue plus tard, le courriel revient pour l'alerte suivante |
| Un courriel de jalon part (candidature reçue, dossier accepté, bienvenue de la famille, classe prête, élève inscrit, tout est prêt, premier cours demain, bienvenue dans l'équipe, classe confiée) | Rien de nouveau en base | Une ligne courte avant la note du pied : « Installez l’application pour recevoir les alertes de vos cours sur votre téléphone. Installer l’application » ; le candidat lit « Installez l’application sur votre téléphone pour suivre votre candidature. » (un compte de candidat ne reçoit pas de push aujourd'hui : on ne lui promet pas d'alertes) | — | La page d'installation (H14) |

Ce qui ne bouge pas : les fonctions du remplacement, les diffusions (annonces), `remplacement_inutile`, les courriels
des familles (sauf ci-dessous), les courriels d'authentification (Supabase Auth).

**`remplacement_pris`** (« Le remplacement est attribué », envoyé à l'équipe, jamais au titulaire ni au remplaçant ;
5 courriels en 30 jours en production) : décision du pilote du 18/12, au nom de la règle du 17/12 (« pas de courriel
pour le remplacement »). Il rejoint `courriels.modeles_jamais` et sa ligne de `private.notification_courriel` passe à
faux. **Sans repli** : il ferme une offre et n'attend aucun geste, et l'application le dit à qui l'ouvre ; il ne
s'adresse pas au titulaire. Conséquence à connaître : le même modèle partait aussi, avec ce texte d'enseignant (« Voir
ma journée »), aux familles d'une séance pas encore commencée quand un remplaçant la prend (aucun cas en 30 jours) ;
elles le gardent dans la cloche et en push. Leur donner un courriel « un remplaçant assurera la séance » demanderait un
texte pour la famille et une règle par portée : non fait.

## 4. Ce qui bouge par rapport à l'application actuelle

| Élément | Avant → après | Phrase du directeur qui le demande |
| :- | :- | :- |
| Courriels du candidat (`candidature_recue`, `retenu_entretien`) | + une ligne discrète et son lien vers `/#/installer`, avant la note du pied (après le lien du guide quand il y est) | « il faut ajouter un lien de téléchargement de l'app là où c'est visible surtout pour les candidats […] tu peux même ajouter le lien sur les e-mails » |
| Courriels de la famille et de l'élève (`admission_acceptee`, `classe_validee`, `eleve_inscrit`, `tout_est_pret`, `premier_cours_demain`) | idem | « sans oublier les élèves/famille » |
| Courriels de l'enseignant (`compte_enseignant_valide`, `enseignant_affecte`, `eleve_inscrit` côté classe) | idem | « tu peux même ajouter le lien sur les e-mails » |
| Alertes de remplacement et incidents de séance, pour une personne sans push qui marche | aucun courriel → un courriel, avec la phrase « Les alertes de l’application n’arrivent pas sur votre téléphone : c’est pourquoi vous recevez cet e-mail. » et le lien | « Assure-toi que les notifs marchent […] pour être sûr que l'élève ne manque jamais ses cours » ; décision du pilote du 18/12 |
| `remplacement_propose`, pour une personne avec push qui marche | courriel → plus de courriel (push + cloche) | arbitrage du 17/12 (« les alertes de remplacement […] ne partent plus par courriel ») et décision du pilote du 18/12 |

La ligne ajoutée est un bloc « lien » existant du gabarit (phrase discrète + lien court), jamais un second bouton.

## 5. Construction

- Migration `20261218500000_h15_repli_sans_push.sql` (plage `20261218500000`–`20261218599999`) : réglage
  `courriels.repli_sans_push` ; `remplacement_propose` ajouté à `courriels.modeles_jamais` et la table de décision mise
  d'accord ; `private.push_marche`, `private.courriel_repli_sans_push` ; `public.courriel_enfiler` et
  `public.courriel_depuis_notification` recopiées depuis la production (empreintes vérifiées) puis complétées ; deux
  index (`push_sortants` par destinataire, lignes de repli de la file). Mots d'effacement : 0.
- Courriels : `supabase/functions/_shared/courriel/` (`modeles.ts` : `avecInstaller`, listes `MODELES_INSTALLER` et
  `MODELES_INSTALLER_CANDIDAT` ; `outils.ts` : `INSTALLER` = `https://app.rewayahacademy.com/#/installer`, `blocInstaller`,
  `MotsInstaller` ; la phrase dans les cinq langues, `installer` obligatoire dans chaque langue). Le lien porte le
  fragment `/#/` comme tous les liens des courriels (CAND-04, test « chaque lien vers l application passe par le fragment
  /#/ ») : il ne dépend pas de la réécriture de `web/index.html`. Déploiement de `courriels-envoi`.
- Preuves : `supabase/tests/scenarios_h15_repli.sql` (le repli, le push qui marche, le candidat, la diffusion, le
  plafond, un modèle hors liste) ; `scenarios_h2_presence.sql` complété (le vrai circuit, sans push : la pré-alerte,
  l'avertissement, « personne en salle » et la séance reportée partent par courriel de repli, une ligne chacun) ;
  `scenarios_a3bis_remplacement.sql`, `scenarios_snt_seance_non_tenue.sql` et `scenarios_h3_canaux.sql` donnent à leur
  direction un push qui marche (leur règle « aucun courriel à la direction » vaut quand le push marche) ; tests Deno
  `_shared/courriel/installer_test.ts`.
- Hors CI : `.github/` est interdit aux agents ; `scenarios_h15_repli.sql` n'est pas nommé dans `ci.yml` (a3bis et SNT
  y sont, et passent avec H15).

## 6. Ordre d'installation

1. La page `/installer` (H14) en production : sans elle, le lien des courriels ne mène pas à la page d'installation.
2. La fonction Edge `courriels-envoi` déployée depuis ce lot (les jalons portent le lien ; la phrase du repli est prête).
3. La migration H15. Installée avant la fonction, les premiers courriels de repli partiraient sans la phrase qui dit
   pourquoi ; rien d'autre ne casse.
