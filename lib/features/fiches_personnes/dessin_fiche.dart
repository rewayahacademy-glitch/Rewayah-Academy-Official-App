// Le corps d'une fiche de personne sous l'habillage commun : la photo dans une
// arche et sa phrase, deux colonnes de faits, les cours de la semaine en grand,
// les dernieres seances. Trop long pour la page, il se reduit d'un bloc.
library;

import 'package:flutter/material.dart';

import '../../core/documents/habillage_papier.dart';
import '../../core/theme/app_palette.dart';
import '../documents_attestes/briques_attestes.dart' show TientDansLaPage;
import '../fiche_partage/decor_papier.dart' show TexteMele;
import 'modele_fiche.dart';

/// Le corps de [fiche].
class CorpsFiche extends StatelessWidget {
  /// Cree le corps.
  const CorpsFiche({required this.fiche, required this.styles, super.key});

  /// La fiche.
  final FichePersonne fiche;

  /// Les styles.
  final StylesPapier styles;

  // Les mesures du modele (page de 1190).
  static const double _entreBlocs = 62;
  static const double _colonnes = 84;
  static const double _photoLarge = 170;
  static const double _photoHaut = 206;
  static const double _apresPhoto = 44;
  static const double _ligne = 9;
  static const double _rangees = 34;
  static const double _cartes = 28;
  static const double _filet = 3;
  static const double _sousHeure = 10;

  @override
  Widget build(BuildContext context) {
    final StylesPapier s = styles;
    final List<BlocFaits> blocs = <BlocFaits>[
      for (final BlocFaits b in fiche.blocs)
        if (b.lignes.isNotEmpty) b,
    ];
    final BlocFaits? liste = fiche.liste;
    final BlocFaits? suivi = fiche.suivi;
    final List<Widget> parties = <Widget>[
      if (fiche.photo != null || fiche.ouverture != null) _ouverture(),
      if (blocs.isNotEmpty)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: _bloc(blocs.first)),
            const SizedBox(width: _colonnes),
            Expanded(
              child: blocs.length > 1
                  ? _bloc(blocs[1])
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      if (fiche.cours.isNotEmpty)
        _cours()
      else if (fiche.sansCours case final String phrase)
        TexteMele(phrase, style: s.ouverture),
      if (suivi != null && suivi.lignes.isNotEmpty) _bloc(suivi),
      if (liste != null && liste.lignes.isNotEmpty) _bloc(liste),
    ];
    return TientDansLaPage(
      children: <Widget>[
        for (final (int i, Widget p) in parties.indexed) ...<Widget>[
          if (i > 0) const SizedBox(height: _entreBlocs),
          p,
        ],
      ],
    );
  }

  Widget _ouverture() => Row(
    children: <Widget>[
      if (fiche.photo case final image?) ...<Widget>[
        ClipPath(
          clipper: const _Arche(),
          child: ColoredBox(
            color: AppPaletteFiche.lavande.background,
            child: SizedBox(
              width: _photoLarge,
              height: _photoHaut,
              child: RawImage(image: image, fit: BoxFit.cover),
            ),
          ),
        ),
        const SizedBox(width: _apresPhoto),
      ],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (fiche.ouverture case final String o)
              TexteMele(o, style: styles.ouverture),
            if (fiche.sousOuverture case final String o) ...<Widget>[
              const SizedBox(height: 12),
              TexteMele(o, style: styles.intitule),
            ],
          ],
        ),
      ),
    ],
  );

  Widget _bloc(BlocFaits b) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      TexteMele(b.titre, style: styles.titreBloc),
      const SizedBox(height: 16),
      for (final (String k, String v) in b.lignes)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: _ligne),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TexteMele(k, style: styles.intitule),
              const SizedBox(width: 16),
              Expanded(
                child: Text.rich(
                  TexteMele.morceaux(v, styles.valeur),
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
        ),
    ],
  );

  Widget _cours() {
    final StylesPapier s = styles;
    final String? titre = fiche.titreCours;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (titre != null) ...<Widget>[
          TexteMele(titre, style: s.titreBloc),
          const SizedBox(height: 16),
        ],
        // Trois par rangee, sans `LayoutBuilder` : la page se mesure pour
        // tenir d'un bloc.
        for (int i = 0; i < fiche.cours.length; i += 3) ...<Widget>[
          if (i > 0) const SizedBox(height: _rangees),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (int j = i; j < i + 3; j++) ...<Widget>[
                if (j > i) const SizedBox(width: _cartes),
                Expanded(
                  child: j < fiche.cours.length
                      ? _carte(fiche.cours[j])
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _carte(CarteCours k) {
    final StylesPapier s = styles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ColoredBox(
          color: AppPaletteFiche.violet.background,
          child: const SizedBox(height: _filet, width: double.infinity),
        ),
        const SizedBox(height: 16),
        TexteMele(k.jour, style: s.valeur),
        TexteMele(k.heure, style: s.heure),
        TexteMele(k.lieu, style: s.intitule.copyWith(fontSize: 21)),
        if (k.autreHeure case final String h) ...<Widget>[
          const SizedBox(height: _sousHeure),
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TexteMele.morceaux(h, s.valeur.copyWith(fontSize: 22)),
                TexteMele.morceaux(
                  ' ${k.autreLieu ?? ''}',
                  s.signature.copyWith(fontSize: 22),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Arche extends CustomClipper<Path> {
  const _Arche();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, size.height)
    ..lineTo(0, size.width / 2)
    ..arcToPoint(
      Offset(size.width, size.width / 2),
      radius: Radius.circular(size.width / 2),
    )
    ..lineTo(size.width, size.height)
    ..close();

  @override
  bool shouldReclip(_Arche old) => false;
}
