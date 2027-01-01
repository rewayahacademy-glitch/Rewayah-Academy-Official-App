import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/capacites/port_acces_foyer.dart';
import '../../core/domain/enums.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/tc_bibliotheque/capacite_lecture_coran.dart';
import '../../core/tc_bibliotheque/content_position.dart';
import '../../core/tc_bibliotheque/library_resource.dart';
import '../../core/tc_bibliotheque/ouvrir_ressource.dart';
import '../../core/tc_bibliotheque/vue_catalogue.dart';
import '../../core/widgets/page_shell.dart';
import '../acces_finance/acces_finance.dart' show LivresFermesFoyer;
import '../compte/donnees_compte.dart' show accesFoyerProvider;
import 'routes_tc_b.dart';
import 'surface_bibliotheque.dart';

/// La Bibliotheque hors classe.
///
/// Elle n'est qu'une coquille : tout le contenu vient de
/// [SurfaceBibliotheque], celle-la meme qu'ouvre le `ClassLibraryPicker`. Une
/// page qui recomposerait ses propres sections deviendrait une deuxieme
/// bibliotheque des le premier ajout (decision D-20).
///
/// `defilante: false` : la surface gere son propre defilement, en slivers, et
/// recoit donc une hauteur bornee. Le commentaire de `PageShell` documente
/// pourquoi le cas inverse a fait disparaitre cinq corps d'ecran en release.
class BibliothequePage extends ConsumerStatefulWidget {
  /// Cree l'ecran.
  const BibliothequePage({super.key, this.groupeId});

  /// Le groupe dont on montre les ressources epinglees, quand on vient de son
  /// espace. `null` depuis la navigation generale.
  final String? groupeId;

  @override
  ConsumerState<BibliothequePage> createState() => _BibliothequeEtat();
}

class _BibliothequeEtat extends ConsumerState<BibliothequePage> {
  String? _enOuverture;

  void _details(LibraryResource r) => context.go(RoutesTcB.versRessource(r.id));

  /// Toucher une carte ouvre le document ; ce qui ne s'ouvre pas d'un toucher
  /// mene a sa page, qui dit pourquoi.
  Future<void> _ouvrir(LibraryResource r) async {
    if (_enOuverture != null) return;
    if (r.resourceType == TypeRessource.quran &&
        ref.read(capaciteLectureCoranProvider)) {
      final String chemin = ref.read(cheminLectureCoranProvider);
      // L'enseignant n'a pas de branche : le lecteur s'empile sur la
      // Bibliotheque et le retour y revient.
      if (chemin == Routes.tcMushaf) {
        unawaited(context.push(chemin));
      } else {
        context.go(chemin);
      }
      return;
    }
    final String? version = r.currentVersionId;
    if (version == null ||
        !lisibleParLien(r.resourceType) ||
        ref.read(aSonLecteurProvider)(r.id)) {
      _details(r);
      return;
    }
    setState(() => _enOuverture = r.id);
    final bool ouvert = await ouvrirVersion(ref, version, ressource: r.id);
    if (!mounted) return;
    setState(() => _enOuverture = null);
    if (!ouvert) _details(r);
  }

  /// Seul un tuteur a un foyer a lire ; un enseignant n'en demande pas. Une
  /// session illisible (demonstration) n'en demande pas non plus.
  bool _tuteur() {
    try {
      return ref.watch(
        sessionProvider.select((SessionState s) => s.role == AppRole.guardian),
      );
    } on Object {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool livresFermes =
        _tuteur() &&
        (ref
                .watch(accesFoyerProvider)
                .value
                ?.any((AccesBeneficiaire a) => a.place.ferme) ??
            false);
    return PageShell(
      titre: t.tc.bibliotheque.titre,
      defilante: false,
      // Le titre defile avec les livres : la surface le prend en tete.
      teteAvecLaListe: true,
      // Les cartes passent sous la barre flottante ; la surface ajoute l'encart
      // a sa fin.
      encartBasDansLeCorps: true,
      child: SurfaceBibliotheque(
        contexte: ContexteDecouverte.horsClasse,
        groupeId: widget.groupeId,
        enOuverture: _enOuverture,
        enTete: livresFermes ? const LivresFermesFoyer() : null,
        onDetails: _details,
        // La position demandee par une recherche chiffree n'est pas transmise :
        // aucun lecteur ne sait encore ouvrir un support a cet endroit.
        onChoisir: (LibraryResource r, ContentPosition? _) =>
            unawaited(_ouvrir(r)),
      ),
    );
  }
}
