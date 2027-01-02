import 'package:flutter/material.dart';

import '../../core/livres_classe/lettres_du_jeu.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/partie_en_salle.dart';
import '../../core/router/page_differee.dart';
import '../../core/theme/app_radius.dart';
import 'jeu_points_page.dart' deferred as d_jeu_points;
import 'suivi_du_jeu.dart';

/// Le nom du morceau qui porte les jeux.
const String morceauDesJeux = 'jeu_en_salle.d_jeu_points';

/// Le charge d'avance (essais).
Future<void> prechargerLesJeux() =>
    PageDifferee.precharger(morceauDesJeux, d_jeu_points.loadLibrary);

/// La cle du jeu pose sur la page du livre, dans la salle.
const Key cleJeuEnSalle = ValueKey<String>('livre-salle-jeu');

/// La page du support dans la salle, ou le jeu que l'enseignant y a ouvert, a la
/// meme place. L'enseignant joue ; la classe regarde la meme partie.
///
/// Le jeu tient a sa page : l'enseignant en montre une autre, il se ferme pour
/// toute la classe.
class PageOuJeu extends StatefulWidget {
  /// Cree la place.
  const PageOuJeu({
    required this.jeu,
    required this.support,
    required this.page,
    required this.montree,
    required this.child,
    super.key,
  });

  /// La partie de la salle ; `null` : hors d'une seance.
  final JeuDeLaSalle? jeu;

  /// Le document ouvert, et sa page.
  final String? support;

  /// Voir [support].
  final int? page;

  /// Faux quand le tableau cache la page : le jeu attend dessous.
  final bool montree;

  /// La page.
  final Widget child;

  @override
  State<PageOuJeu> createState() => _PageOuJeuState();
}

class _PageOuJeuState extends State<PageOuJeu> {
  @override
  void didUpdateWidget(PageOuJeu ancien) {
    super.didUpdateWidget(ancien);
    final JeuDeLaSalle? jeu = widget.jeu;
    final PartieEnSalle? partie = jeu?.partie.value;
    if (jeu?.mener == null ||
        partie == null ||
        partie.estSur(widget.support, widget.page)) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.jeu?.partie.value?.cle != partie.cle) return;
      if (partie.estSur(widget.support, widget.page)) return;
      widget.jeu?.mener?.call(null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final JeuDeLaSalle? jeu = widget.jeu;
    if (jeu == null) return widget.child;
    return ValueListenableBuilder<PartieEnSalle?>(
      valueListenable: jeu.partie,
      child: widget.child,
      builder: (BuildContext context, PartieEnSalle? partie, Widget? page) =>
          widget.montree &&
              partie != null &&
              partie.estSur(widget.support, widget.page)
          ? _Jeu(key: cleJeuEnSalle, jeu: jeu, partie: partie)
          : page!,
    );
  }
}

class _Jeu extends StatelessWidget {
  const _Jeu({required this.jeu, required this.partie, super.key});

  final JeuDeLaSalle jeu;
  final PartieEnSalle partie;

  @override
  Widget build(BuildContext context) => GestureDetector(
    // Un glissement pose un point : il ne tourne pas la page du livre.
    behavior: HitTestBehavior.opaque,
    onHorizontalDragStart: (_) {},
    onVerticalDragStart: (_) {},
    child: MediaQuery.removePadding(
      context: context,
      removeTop: true,
      removeBottom: true,
      removeLeft: true,
      removeRight: true,
      // L'arrondi d'une page ; le vent du jeu n'en sort pas.
      child: ClipRRect(
        borderRadius: AppRadius.arrondiSm,
        child: PageDifferee(
          cle: morceauDesJeux,
          charger: d_jeu_points.loadLibrary,
          construire: () => d_jeu_points.JeuPointsPage(
            // Une autre partie repart de zero.
            key: ValueKey<String>(partie.cle),
            age: partie.age,
            lecon: partie.lecon,
            salle: jeu,
            onRetour: switch (jeu.mener) {
              null => null,
              final ValueChanged<PartieEnSalle?> mener => () => mener(null),
            },
          ),
        ),
      ),
    ),
  );
}

/// La lecon dont la page [page] ouvre un jeu que la classe peut suivre, ou
/// `null` : pas de jeu, une lecon jouee (elle ne se montre pas en salle), ou un
/// livre pas encore [lu].
String? jeuDeLaPage(
  LivreClasse livre,
  ReglageLivre reglage,
  int page,
  LivreLu? Function(String fichier) lu,
) {
  if (livre != LivreClasse.apprendre) return null;
  final VoletLivre volet = reglage.plan(livre).voletDe(page);
  if (volet.partie == PartieLivre.lecture) return null;
  final List<ChapitreLivre>? chapitres = lu(volet.fichier)
      ?.chapitres(reglage.version(livre));
  if (chapitres == null) return null;
  final int rang = rangDuChapitre(chapitres, page - volet.etat.premier);
  final String? lecon = jeuDuChapitre(chapitres[rang].code, rang);
  return lecon == leconOuverture ? null : lecon;
}

/// La partie que l'enseignant ouvre sur la page [page] de [livre].
PartieEnSalle nouvellePartie(
  LivreClasse livre,
  ReglageLivre reglage, {
  required int page,
  required String lecon,
}) => PartieEnSalle(
  support: livre.ressourceId,
  page: page,
  lecon: lecon,
  age: reglage.age,
  graine: SuiviDuJeu.nouvelleGraine(),
);
