// Un mois en grille : sept colonnes, une rangee par semaine.
//
// Ce qui revient a chaque cours ne s'empile plus : un mois tient en six rangees
// au plus, et les fleches changent de mois. Un jour marque est un bouton, avec
// sa couleur ET son signe (jamais la couleur seule) ; un jour ordinaire n'est
// qu'un chiffre. Sous la grille, chaque signe est nomme et compte.
//
// Le composant ne sait rien d'un cours : il recoit des marques.

import 'package:flutter/material.dart';

import '../accessibilite/texte_sans_coupure.dart';
import '../i18n/dates_appareil.dart' show jourDuCours;
import '../theme/app_color_pair.dart';
import '../theme/app_palette.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'barre_precedent_suivant.dart';
import 'pressable.dart';
import 'selecteur_mois.dart';
import 'status_pill.dart';

/// Ce qu'un jour porte : un ton, un signe et le mot qui le nomme.
@immutable
class MarqueJour {
  /// Cree la marque.
  const MarqueJour({
    required this.ton,
    required this.signe,
    required this.mot,
    this.barre = false,
  });

  /// La famille de couleur.
  final TonEtat ton;

  /// Le signe pose sous le chiffre.
  final IconData signe;

  /// Le mot, dans la legende et au lecteur d'ecran.
  final String mot;

  /// Vrai : le chiffre est barre (le cours n'a pas eu lieu).
  final bool barre;
}

/// Un mois en grille, ses fleches et sa legende.
class CalendrierMois extends StatelessWidget {
  /// Cree le mois.
  const CalendrierMois({
    required this.mois,
    required this.marques,
    required this.onJour,
    required this.libellePrecedent,
    required this.libelleSuivant,
    super.key,
    this.choisi,
    this.onPrecedent,
    this.onSuivant,
  });

  /// Un jour du mois montre.
  final DateTime mois;

  /// Le jour du mois (1 a 31) vers ses marques, sans doublon ; la premiere
  /// donne sa couleur au jour, chacune y pose son signe.
  final Map<int, List<MarqueJour>> marques;

  /// Un jour marque est touche.
  final ValueChanged<DateTime> onJour;

  /// Le jour ouvert, ou nul.
  final DateTime? choisi;

  /// Le mois d'avant ; nul au premier mois : la fleche n'est pas rendue.
  final VoidCallback? onPrecedent;

  /// Le mois d'apres ; nul au dernier mois.
  final VoidCallback? onSuivant;

  /// Ce que lit le lecteur d'ecran sur les fleches.
  final String libellePrecedent;

  /// Voir [libellePrecedent].
  final String libelleSuivant;

  /// La cle du jour [jour].
  static Key cleJour(int jour) => ValueKey<String>('calendrier-jour-$jour');

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final List<String> lettres = MaterialLocalizations.of(context)
        .narrowWeekdays;
    final int nombre = DateUtils.getDaysInMonth(mois.year, mois.month);
    // La semaine commence le lundi, comme partout dans l'application.
    final int vides = DateTime(mois.year, mois.month).weekday - 1;
    final int rangees = ((vides + nombre) / 7).ceil();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        BarrePrecedentSuivant(
          position: _titre(SelecteurMois.enMots(mois)),
          motsEntiers: true,
          libellePrecedent: libellePrecedent,
          libelleSuivant: libelleSuivant,
          onPrecedent: onPrecedent,
          onSuivant: onSuivant,
        ),
        Ecart.vSm,
        ExcludeSemantics(
          child: Row(
            children: <Widget>[
              for (int i = 1; i <= 7; i++)
                Expanded(
                  child: Text(
                    lettres[i % 7],
                    textAlign: TextAlign.center,
                    style: palette.inkMuted.applyTo(
                      textes.labelMedium ?? const TextStyle(),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Ecart.vXs,
        for (int r = 0; r < rangees; r++)
          Row(
            children: <Widget>[
              for (int c = 0; c < 7; c++)
                Expanded(child: _case(context, r * 7 + c - vides + 1, nombre)),
            ],
          ),
      ],
    );
  }

  /// Un titre commence par une majuscule (« Décembre 2026 »).
  static String _titre(String mois) =>
      mois.isEmpty ? mois : mois[0].toUpperCase() + mois.substring(1);

  Widget _case(BuildContext context, int jour, int nombre) {
    if (jour < 1 || jour > nombre) return const SizedBox.shrink();
    final List<MarqueJour> siennes = marques[jour] ?? const <MarqueJour>[];
    if (siennes.isEmpty) return _JourNu(jour);
    final DateTime date = DateTime(mois.year, mois.month, jour);
    return _JourMarque(
      key: cleJour(jour),
      date: date,
      marques: siennes,
      choisi: choisi != null && DateUtils.isSameDay(choisi, date),
      onPress: () => onJour(date),
    );
  }
}

/// Le cote d'un signe, sous le chiffre.
const double _coteSigne = AppSpacing.lg;

/// Le neutre se perd dans la carte en sombre : un filet le detache, comme la
/// pastille d'etat.
BoxDecoration? _filetNeutre(
  AppPalette palette,
  TonEtat ton,
  BorderRadius arrondi,
) => ton == TonEtat.neutre
    ? BoxDecoration(
        borderRadius: arrondi,
        border: Border.fromBorderSide(palette.contourCarte.asBorderSide()),
      )
    : null;

/// Le chiffre et, dessous, la place du signe : la meme mise en page pour un
/// jour marque et un jour ordinaire, les chiffres restent alignes.
class _Contenu extends StatelessWidget {
  const _Contenu({required this.jour, required this.style, this.signe});

  final int jour;
  final TextStyle style;
  final Widget? signe;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: AppTouchTarget.standard),
    // Le jour marque dit sa date entiere et ses mots ; un jour ordinaire se
    // tait.
    child: ExcludeSemantics(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Deux chiffres tiennent dans la case sans toucher ceux d'a cote,
          // meme a texte x2 sur un petit telephone ; tous les jours gardent la
          // meme taille.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: TexteSansCoupure(
              '$jour',
              voisins: const <String>['30'],
              textAlign: TextAlign.center,
              style: AppTypography.tabulaire(style),
            ),
          ),
          SizedBox(
            height: MediaQuery.textScalerOf(context).scale(_coteSigne),
            child: signe,
          ),
        ],
      ),
    ),
  );
}

class _JourNu extends StatelessWidget {
  const _JourNu(this.jour);

  final int jour;

  @override
  Widget build(BuildContext context) => _Contenu(
    jour: jour,
    style: AppPalette.of(context).inkMuted
        .applyTo(Theme.of(context).textTheme.bodyLarge ?? const TextStyle()),
  );
}

class _JourMarque extends StatelessWidget {
  const _JourMarque({
    required this.date,
    required this.marques,
    required this.choisi,
    required this.onPress,
    super.key,
  });

  final DateTime date;
  final List<MarqueJour> marques;
  final bool choisi;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppColorPair paire = palette.paireDe(marques.first.ton);
    return Pressable(
      onPress: onPress,
      selectionne: choisi,
      respecterCibleTactile: false,
      arrondiFocus: AppRadius.arrondiSm,
      libelleSemantique: <String>[
        jourDuCours(date),
        for (final MarqueJour m in marques) m.mot,
      ].join(', '),
      child: Padding(
        // La moitie de l'ecart de chaque cote : 4 points entre deux jours.
        padding: const EdgeInsets.all(AppSpacing.xs / 2),
        child: Container(
          decoration: paire.decoration(borderRadius: AppRadius.arrondiSm),
          foregroundDecoration: choisi
              ? BoxDecoration(
                  borderRadius: AppRadius.arrondiSm,
                  border: Border.fromBorderSide(
                    palette.inkAccent.asBorderSide(width: 2),
                  ),
                )
              : _filetNeutre(palette, marques.first.ton, AppRadius.arrondiSm),
          child: _Contenu(
            jour: date.day,
            style: paire
                .applyTo(
                  Theme.of(context).textTheme.titleMedium ?? const TextStyle(),
                )
                .copyWith(
                  decoration: marques.every((MarqueJour m) => m.barre)
                      ? TextDecoration.lineThrough
                      : null,
                ),
            signe: FittedBox(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (final MarqueJour m in marques)
                    Icon(m.signe, size: _coteSigne, color: paire.onBackground),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Les signes presents ce mois-ci, nommes et comptes.
class LegendeMois extends StatelessWidget {
  /// Cree la legende.
  const LegendeMois(this.signes, {super.key});

  /// Chaque signe et son nombre, dans l'ordre de lecture.
  final List<(MarqueJour, int)> signes;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.lg,
    runSpacing: AppSpacing.sm,
    children: <Widget>[
      for (final (MarqueJour m, int n) in signes) _Signe(marque: m, nombre: n),
    ],
  );
}

class _Signe extends StatelessWidget {
  const _Signe({required this.marque, required this.nombre});

  final MarqueJour marque;
  final int nombre;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppColorPair paire = palette.paireDe(marque.ton);
    final TextTheme textes = Theme.of(context).textTheme;
    // Le signe grandit avec le mot, comme dans la grille.
    final TextScaler echelle = MediaQuery.textScalerOf(context);
    return MergeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: echelle.scale(AppSpacing.xl),
            height: echelle.scale(AppSpacing.xl),
            decoration: paire.decoration(borderRadius: AppRadius.arrondiXs),
            foregroundDecoration: _filetNeutre(
              palette,
              marque.ton,
              AppRadius.arrondiXs,
            ),
            child: Icon(
              marque.signe,
              size: echelle.scale(AppSpacing.md),
              color: paire.onBackground,
            ),
          ),
          Ecart.hSm,
          Flexible(
            child: TexteSansCoupure(
              marque.mot,
              style: palette.inkStrong.applyTo(
                textes.bodySmall ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.hXs,
          Text(
            '$nombre',
            style: AppTypography.tabulaire(
              palette.inkMuted.applyTo(textes.bodySmall ?? const TextStyle()),
            ),
          ),
        ],
      ),
    );
  }
}
