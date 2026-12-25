import 'package:rewayah_academy/core/livres_classe/livre_classe.dart';

/// Le reglage d'un livre dont la partie [fermee] n'est pas encore ouverte.
///
/// Depuis le 24/12/2026, les quatre parties d'« Apprendre a lire » le sont, et
/// aucun autre livre n'en a de fermee. Le lecteur et la salle savent toujours le
/// faire : le jour ou une partie attendra sa relecture, elle se verra dans la
/// table sans s'ouvrir, et ses pages se sauteront. Ce reglage garde ces essais.
class ReglageAvecPartieFermee extends ReglageLivre {
  /// Cree le reglage.
  const ReglageAvecPartieFermee(this.fermee, {super.age});

  /// La partie qui n'a pas encore de fichier.
  final PartieLivre fermee;

  @override
  PlanLivre plan(LivreClasse livre) => PlanLivre(<VoletLivre>[
    for (final VoletLivre v in super.plan(livre).volets)
      v.partie == fermee
          ? (
              partie: v.partie,
              fichier: v.fichier,
              etat: FichierLivre(premier: v.etat.premier, pages: v.etat.pages),
            )
          : v,
  ]);
}
