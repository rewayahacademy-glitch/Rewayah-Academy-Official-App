/// Les visages d'un cours : l'enseignant dans un carre arrondi, un eleve dans un
/// rond ; qui n'est pas dans la salle est en pointille. Des initiales, sans
/// photo : cinquante cours a l'ecran ne lisent pas deux cent cinquante images.
library;

import 'package:flutter/material.dart';

import '../../core/cours_direct/cours_direct.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/avatar_tile.dart' show initialesDe;

/// Un visage.
class VisageDuCours extends StatelessWidget {
  /// Cree le visage.
  const VisageDuCours({
    required this.id,
    required this.nom,
    required this.cote,
    this.carre = false,
    this.present = true,
    super.key,
  });

  /// Son profil : il donne la couleur.
  final String id;

  /// Son prenom : il donne l'initiale.
  final String nom;

  /// La taille.
  final double cote;

  /// Vrai pour l'enseignant.
  final bool carre;

  /// Faux : en pointille.
  final bool present;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final paire = palette.teintePersonne(id);
    final double rayon = carre ? cote * 0.28 : cote / 2;
    final TextStyle style = TextStyle(
      fontSize: cote * 0.42,
      height: 1,
      fontWeight: FontWeight.w600,
    );
    final Widget lettre = Center(
      child: Text(
        initialesDe(nom.split(' ').first),
        textScaler: TextScaler.noScaling,
        style: present
            ? style.copyWith(color: paire.onBackground)
            : palette.inkMuted.applyTo(style),
      ),
    );
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: cote,
        child: present
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: paire.background,
                  borderRadius: BorderRadius.circular(rayon),
                ),
                child: lettre,
              )
            : CustomPaint(
                painter: _Pointille(
                  palette.borderStrong.asBorderSide().color,
                  rayon,
                ),
                child: lettre,
              ),
      ),
    );
  }
}

/// Les visages d'un cours a la suite : l'enseignant ([avecEnseignant]), puis les
/// eleves. Six au plus ; serres quand ils sont plus de trois.
class VisagesDuCours extends StatelessWidget {
  /// Cree la suite.
  const VisagesDuCours({
    required this.cours,
    required this.cote,
    this.avecEnseignant = false,
    this.max = plus,
    super.key,
  });

  /// Le nombre de visages d'eleves montres au plus.
  static const int plus = 6;

  /// Les visages d'eleves montres ; les autres sont comptes (« +1 »).
  final int max;

  /// La largeur de [n] visages d'eleves de cote [cote], et de « +n » quand il en
  /// reste.
  static double largeurDe(int n, int total, double cote) {
    final int places = n + (total > n ? 1 : 0);
    return places == 0 ? 0 : _pas(places, cote) * (places - 1) + cote;
  }

  static double _pas(int places, double cote) =>
      places > 3 ? cote * 0.72 : cote + AppSpacing.xs;

  /// Le cours.
  final CoursDirect cours;

  /// La taille d'un visage.
  final double cote;

  /// Montre aussi qui tient le cours.
  final bool avecEnseignant;

  @override
  Widget build(BuildContext context) {
    final int reste = cours.eleves.length - max;
    final List<Widget> visages = <Widget>[
      if (avecEnseignant)
        VisageDuCours(
          id: cours.tenuPar.id,
          nom: cours.tenuAppel,
          cote: cote,
          carre: true,
          present: cours.present,
        ),
      for (final EleveDuCours e in cours.eleves.take(max))
        VisageDuCours(
          id: e.id,
          nom: e.appel,
          cote: cote,
          present: e.etat == EtatEleveDuCours.present,
        ),
      if (reste > 0) PlusDeVisages(nombre: reste, cote: cote),
    ];
    final double pas = avecEnseignant
        ? cote + AppSpacing.xs
        : _pas(visages.length, cote);
    return SizedBox(
      width: visages.isEmpty ? 0 : pas * (visages.length - 1) + cote,
      height: cote,
      child: Stack(
        children: <Widget>[
          for (int i = 0; i < visages.length; i++)
            PositionedDirectional(start: pas * i, child: visages[i]),
        ],
      ),
    );
  }
}

/// « +2 » : ceux qui n'ont pas leur visage.
class PlusDeVisages extends StatelessWidget {
  /// Cree le compte.
  const PlusDeVisages({required this.nombre, required this.cote, super.key});

  /// Combien.
  final int nombre;

  /// La taille d'un visage.
  final double cote;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: cote,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surfaceSunken.background,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              '+$nombre',
              textDirection: TextDirection.ltr,
              textScaler: TextScaler.noScaling,
              style: palette.inkMuted.applyTo(
                TextStyle(
                  fontSize: cote * 0.42,
                  height: 1,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Un nom sur une ligne, entier : reduit quand la place manque.
class NomEntier extends StatelessWidget {
  /// Cree le nom.
  const NomEntier(this.nom, {required this.style, super.key});

  /// Le nom.
  final String nom;

  /// Son style.
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(nom, maxLines: 1, style: style),
    ),
  );
}

/// Un nom et, au bord de fin, les visages des eleves. La place manque : un
/// visage de moins et « +1 », jamais un nom coupe.
class NomEtVisages extends StatelessWidget {
  /// Cree la ligne.
  const NomEtVisages({
    required this.cours,
    required this.style,
    required this.cote,
    super.key,
  });

  /// Le cours.
  final CoursDirect cours;

  /// Le style du nom.
  final TextStyle style;

  /// La taille d'un visage.
  final double cote;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext contexte, BoxConstraints c) {
      final TextPainter mesure = TextPainter(
        text: TextSpan(text: cours.tenuAppel, style: style),
        textDirection: Directionality.of(contexte),
        textScaler: MediaQuery.textScalerOf(contexte),
        maxLines: 1,
      )..layout();
      final double nom = mesure.width;
      mesure.dispose();
      final int total = cours.eleves.length;
      int n = total < VisagesDuCours.plus ? total : VisagesDuCours.plus;
      while (n > 0 &&
          nom + AppSpacing.sm + VisagesDuCours.largeurDe(n, total, cote) >
              c.maxWidth) {
        n--;
      }
      return Row(
        spacing: AppSpacing.xs,
        children: <Widget>[
          Expanded(child: NomEntier(cours.tenuAppel, style: style)),
          VisagesDuCours(cours: cours, cote: cote, max: n),
        ],
      );
    },
  );
}

class _Pointille extends CustomPainter {
  const _Pointille(this.couleur, this.rayon);

  final Color couleur;
  final double rayon;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint trait = Paint()
      ..color = couleur
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final Path bord = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.6),
          Radius.circular(rayon),
        ),
      );
    for (final metrique in bord.computeMetrics()) {
      for (double d = 0; d < metrique.length; d += 6) {
        canvas.drawPath(metrique.extractPath(d, d + 3.5), trait);
      }
    }
  }

  @override
  bool shouldRepaint(_Pointille ancien) =>
      ancien.couleur != couleur || ancien.rayon != rayon;
}
