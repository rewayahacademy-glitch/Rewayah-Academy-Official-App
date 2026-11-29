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

## Bloque ou non fait (dit en premier)
- Le socle Dart (`reponse_geste.dart`, `page_curseur.dart`, `modeles_personnes.dart`) n'existe sur aucune branche distante
  (git ls-remote, 29/11) : les trois fichiers sont ecrits en local pour compiler et NON commites. La branche seule ne
  compile pas sans eux ; fusionner le vrai socle d'abord et verifier ses signatures.
- Le dossier de l'eleve (fiche_eleve_direction_page.dart) est hors de cette part : classes conseillees, placer, K1 a K5 en
  ecran, signalements, journal et notes, e-mail nomme et rafraichissement de session (§4.6) ne sont PAS faits ici.
  Consequence : `port_corrections_comptes.dart`, `corrections_comptes_supabase.dart` et `reponse_geste.dart` restent
  « non atteints depuis main.dart » (verifier_branchement : 3 manquements) tant que le dossier ne les appelle pas.
- Ni le formulaire « e-mail » a une famille (aucun geste serveur pour une famille hors demande dans CONTRAT-V1), ni
  Precedent/Suivant dans le dossier (page de l'autre agente) : non faits.
- Garde de capacite `eleves.voir` sur les routes : non faite (`capacitesDirectionProvider` est dans le socle absent).
- Les routes utilisent `AdminDomaine.personnes` : a changer en `elevesFamilles` quand BARRE-INSCRIPTIONS le cree.
