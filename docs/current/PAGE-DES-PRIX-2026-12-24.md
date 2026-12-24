# La page « Nos prix, en toute transparence » (24/12/2026)

Ordres du directeur, 23 et 24/12/2026 : « Pour le bénéfice, tu ne le dis pas. Tu dis juste le pourcentage. Et tu dis
que tant qu'on n'a pas atteint 100 élèves, on n'est pas rentable. » · « il faut lister tout ce qu'on paie » · « Cette
page, elle doit être accessible aux familles. Ça doit être facile pour elles de la voir. » · l'hébergement en offre
payante : « tu dois en tenir compte dès maintenant ».

## La chaîne

| Maillon | Où | Ce qui est vrai |
| :--- | :--- | :--- |
| Les pourcentages | `public.repartitions_paiement`, une ligne par version des prix, somme 1 000 | Aucun n'est écrit dans l'écran |
| La part par public | `public.politique_part_enseignant` | 45 % enfant, 47 % adulte pour la version `v2.3.0` |
| Laquelle vaut aujourd'hui | `private.pai_politique_au(jour)`, qui lit `politique_paie_effet` | La `v2.3.0` paie l'enseignant depuis le 01/12/2026, avant sa date commerciale (01/01/2027) |
| Ce que la famille reçoit | `public.politique_commerciale_famille()`, clé `repartition` | Des pourcentages ; jamais un montant de dépense |
| L'écran | `lib/features/foyer/nos_prix_page.dart` | Une seule page pour tous |

**Le défaut corrigé.** La fonction du serveur choisissait la répartition à la date des prix des familles, pas à celle de
la paie : la page disait 47 % pour tous en décembre. La migration `20261226310000_repartition_part_par_public.sql` la
fait suivre la règle de paie et ajoute les deux parts. Tant qu'elle n'est pas installée, la page garde l'ancien chiffre.

L'enseignant : 46 % est la moyenne pour 50 enfants et 50 adultes ; c'est elle qui entre dans le total de 100 %. Les deux
parts exactes sont écrites dessous.

## Qui voit quoi, et par où

| Personne | Lien « Voir nos prix, en toute transparence » |
| :--- | :--- |
| Parent, téléphone | Foyer, sous les soldes (nouveau), **absent d'un Foyer sans élève** ; Compte, section Paiements (nouveau) |
| Parent, tablette et ordinateur | Foyer, sous « Vue financière du foyer » (existant), **seulement si les finances sont lisibles** ; Compte, section Paiements (nouveau) |
| Élève adulte | « Mes paiements », en bas (existant) ; Compte, section Paiements (nouveau) |
| Enfant | Aucun ; l'adresse directe le ramène à son accueil |
| Version des magasins (Google Play, App Store) | Aucun, et l'adresse reste fermée : règle des magasins et décision du 23/12 (`MAGASINS/00-LIRE-D-ABORD.md`). Ce blocage n'est pas levé |

Le Compte couvre les deux cas où le Foyer ne montre pas le lien : sa ligne ne dépend ni des élèves, ni des finances.

## Chaque chose payée, et sa ligne

Aucune ligne n'est ajoutée : chaque nom est rattaché à une ligne qui a déjà son pourcentage.

| Ligne | Ce qui est nommé dessous |
| :--- | :--- |
| Frais de paiement par carte et de change | Stripe |
| Frais d'envoi de la paie | Wise |
| Visioconférence | LiveKit |
| Application et hébergement | Supabase, Vercel (offre payante), assistant IA (Claude, d'Anthropic), nom du site, frais de banque : le contenu de cette ligne dans la source du directeur (`sources-directeur-2026-10/OFFRE_ET_TARIFS_2026-10-18.md`) |
| E-mails | Resend, Google Workspace |
| Stockage des fichiers | Cloudflare |
| Comptabilité, Développement | Une phrase, aucun fournisseur |
| Administration | Gestion, société à Londres (adresse, déclaration annuelle), numéro de téléphone (Telnyx) |
| Impôt, Bénéfice | Leur ligne seule |

Sous la liste, la page dit que ces parts sont une estimation, et que la société à Londres, le numéro de téléphone et les
courriels de l'académie sont rangés dans la ligne la plus proche.

**À qui demander les montants exacts** : à la direction, dans les trois langues (« la direction », « the management »,
« الإدارة »). Le français et l'anglais disaient « l'administration » ; l'arabe disait déjà « الإدارة », le mot de
l'application pour la direction.

## Non prouvé, à décider

1. Les pourcentages datent du calcul d'octobre (`TRANSPARENCE-REPARTITION-2026-10-31.md`). L'hébergement y était déjà
   compté dans « Application et hébergement ». Le numéro de téléphone, la société à Londres et les courriels de
   l'académie n'y sont pas identifiés : leur rattachement est un choix de ce lot, et leur coût n'est peut-être pas
   compris dans le pourcentage de leur ligne.
2. « Nous n'y sommes pas encore » est une phrase fixe : à retirer le jour où l'académie atteint 100 élèves.
3. Le paragraphe « Pourquoi l'application n'est pas sur l'App Store ni sur Google Play » deviendra faux à la
   publication dans un magasin.

## Ce qui bouge par rapport à l'application actuelle

| Élément | Avant → après | Phrase du directeur |
| :--- | :--- | :--- |
| Lien vers les prix, Foyer au téléphone | absent → sous les soldes | « Ça doit être facile pour elles de la voir » |
| Lien vers les prix, Compte | absent → section Paiements | la même |
| Phrase en tête de la page | absente → deux phrases | « tu dis que tant qu'on n'a pas atteint 100 élèves, on n'est pas rentable » |
| Phrase sous la liste | estimation seule → estimation, et ce qui est rangé dans la ligne la plus proche | la même que ci-dessous |
| Texte sous chaque dépense | absent → ce qui est payé | « il faut lister tout ce qu'on paie » |

Rien d'autre ne se déplace. Captures : `captures/E2E/PAGE-DES-PRIX/`.
