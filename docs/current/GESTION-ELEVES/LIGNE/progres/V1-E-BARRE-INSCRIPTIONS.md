# V1-E-BARRE-INSCRIPTIONS : progrès

Branche `claude/student-management-redesign-c8uhaq-e-barre-inscriptions`. Dernière mise à jour : 29/11/2026.

## Ce qui est écrit

- Socle Dart (`lib/core/gestion_eleves/`) : réponse de geste, page à curseur, capacités, modèles communs, garde de page.
  Écrit ici faute de branche `…-dart-socle` au moment du travail (`git ls-remote` vide à chaque essai) ; à fusionner
  avec elle s'il y a des différences (prendre la leur, adapter les imports).
- Ports, adaptateurs et faux : arrivées, compteurs, placement, conseils.
- `lib/core/router/routes_gestion_eleves.dart` : les constantes de toutes les routes du §4.4 ; seules
  `inscriptions` et `inscription` sont enregistrées dans `app_router.dart`.
- Barre latérale : `admin_domaine.dart` (dix domaines, calculés depuis les capacités, sous-liens à compteur),
  `admin_shell.dart` (compteurs, barre réduite : toucher ouvre la page, appui long ouvre les pages).
- Page Inscriptions et dossier de la demande, en page (maquette B).
- Notifications : les sept événements du §1.8 (`contenu_notification.dart`, `notifications_supabase.dart`).
- Clés `ge.codes.*`, `ge.barre.*`, `ge.inscriptions.*`, `ge.placement.*`, `ge.moteurs.*` en français, arabe, anglais.

## Ce qui n'est pas fait, et pourquoi

- Le cas particulier de l'associé dans `app_router.dart` (coquille à une page) **n'est pas retiré** : le garde de
  préfixe (`Routes.prefixePour(AppRole.associe)`) ne laisse ouvrir que les candidatures, et un associé n'a aucune
  capacité tant que le socle et V1-S-EQUIPE ne sont pas installés. Le retirer sans eux enfermerait l'associé hors de sa
  seule page. À faire quand `mes_capacites()` existe en production.
- Les sous-liens « Élèves », « Familles », « Équipe de la direction », « Contacts masqués » pointent vers les constantes
  des autres lots : ils n'ouvrent rien tant que `V1-E-ELEVES-FAMILLES` et `V1-E-EQUIPE` ne sont pas fusionnés.
- `jour` d'un créneau de classe conseillée : l'ordre du contrat n'est pas dit (0 à 6 ou 1 à 7) ; l'écran lit 1 à 7 et
  traite 0 comme dimanche.
- Précédent et Suivant ne parcourent que les 100 premières demandes de la file (limite dite dans le code).
- Écrire à plusieurs familles : le serveur n'a pas d'envoi groupé ; l'écran envoie une famille après l'autre et dit le
  résultat ligne par ligne.

## Fait / à relire

Voir la PR.
