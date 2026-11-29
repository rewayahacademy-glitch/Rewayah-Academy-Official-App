# V1-E-ELEVES-FAMILLES : progres (29/11/2026, partie pages)

## Fait (prouve : dart analyze --fatal-infos propre, 38 tests verts dont les captures, verifier_jetons propre)
- Couche donnees (commit precedent) : modeles, ports, adaptateurs, faux.
- `lib/features/admin_eleves/eleves_page.dart` : vues par phase, filtres en menus sur la ligne du titre (classe, paiement,
  famille), marque de famille, regroupement « par famille » repliable, recherche serveur, curseur, cinq etats.
- `lib/features/admin_familles/familles_page.dart`, `famille_page.dart`, `arbre_famille.dart` : liste des familles et page
  Famille avec l'arbre (F5).
- `lib/core/router/routes_gestion_eleves.dart` (constantes et fabriques du §4.4) ; `app_router.dart` : routes eleves,
  eleve (page existante), familles, famille ; l'ancienne adresse de la fiche redirige vers `/admin/eleves/:eleveId`.
- Cles `ge.eleves.*`, `ge.familles.*` (dont `ge.familles.page.*`), `ge.personnes.*` en fr, ar, en ; fichiers generes commites.
- Captures R3 et mesures : `docs/current/captures/E2E/ge-eleves-familles/`.

## Mise a jour (29/11/2026, apres le message du pilote)
- Socle Dart reel fusionne (branche `...-dart-socle`), copies locales supprimees ; `main` fusionnee (regle 11), slang regenere.
- Garde `eleves.voir` branchee sur les quatre routes (`capacitesDirectionProvider`, retour a `/admin`).
- verifier_revue au socle : 8 violations corrigees (groupes en CarteLignes, AvatarNom, jetons d'avatar, plus de bouton grise).

## Bloque ou non fait (dit en premier)
- `verifier_branchement` : 4 manquements restants, tous hors de mes pages : `port_corrections_comptes.dart`,
  `corrections_comptes_supabase.dart`, `reponse_geste.dart` (le dossier de l'eleve, autre agente, doit les appeler) et
  `capacites_direction_supabase.dart` (le socle ne l'atteint pas depuis `main`, a verifier par le pilote).
- Le dossier de l'eleve (classes conseillees, placer, K1 a K5 en ecran, signalements, journal, e-mail nomme,
  rafraichissement de session §4.6) n'est PAS fait ici.
- Pas de formulaire « e-mail » a une famille (aucun geste serveur pour une famille hors demande) ; pas de Precedent/Suivant
  dans le dossier ; pages jamais vues avec le vrai serveur (PERSONNES pas installe) ni dans la coque d'administration.
- Les routes utilisent `AdminDomaine.personnes` : a changer en `elevesFamilles` avec BARRE-INSCRIPTIONS.
