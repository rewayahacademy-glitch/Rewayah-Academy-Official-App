# V1-E-ELEVES-FAMILLES : progres (29/11/2026)

## Fait (prouve : dart analyze --fatal-infos propre, 2 tests verts, verifier_jetons propre)
- Modeles `modeles_eleves_familles.dart` (LigneEleve, LigneFamille, Famille et son arbre, DossierEleve, LigneJournal).
- Ports `port_eleves.dart` (PortEleves, PortFamilles, vues, tri, filtres), `port_corrections_comptes.dart` (K1 a K5 et apercu).
- Adaptateurs `eleves_supabase.dart`, `familles_supabase.dart`, `corrections_comptes_supabase.dart` (noms de parametres du contrat).
- Faux `test/support/gestion_eleves/faux_eleves_familles.dart`.

## Bloque ou non fait
- La branche `...-dart-socle` n'existait pas (git ls-remote, 29/11). `reponse_geste.dart`, `page_curseur.dart`, `modeles_personnes.dart` ont ete ecrits en local pour compiler et NON commites : a la fusion du socle, verifier que ses signatures correspondent (ReponseGeste, GesteRefuse, appelerGeste, PageCurseur, PhaseEleve, SignalEleve, EtatFamille, MarqueFamille, ClasseCourte).
- Pages ElevesPage, FamillesPage, FamillePage, fusion dans fiche_eleve_direction_page.dart (classes conseillees, placer, K1 a K5 en ecran, signalements, journal, e-mail nomme), routes, cles ge.eleves.* / ge.familles.* / ge.personnes.* / ge.comptes.* (fr, ar, en), rafraichissement de session (§4.6), captures R3 et mesures de lignes : NON FAITS.
- Le port conseils et le port placement (BARRE-INSCRIPTIONS) ne sont pas dans la branche.
