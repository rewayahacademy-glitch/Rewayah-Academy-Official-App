// Un texte de contrat a l'ecran : ses articles, leurs titres, leurs listes, dans
// le sens de sa langue, quelle que soit celle de l'interface. Et les mots que
// toutes les pages des contrats partagent.
library;

import 'package:flutter/material.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/contrats/contrats.dart';
import '../../core/documents/carte_membre.dart' show LangueCarte;
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/controle_segmente.dart';
import '../carte_membre/textes_carte.dart' show dateCarte;

/// Largeur a partir de laquelle les pages des contrats se posent en deux
/// colonnes.
const double largeurColonnesContrat = 900;

/// La langue dans laquelle un contrat s'ouvre : celle de l'interface.
LangueCarte langueDeLecture() => LangueCarte.values.firstWhere(
  (LangueCarte l) => l.name == LocaleSettings.currentLocale.languageCode,
  orElse: () => LangueCarte.fr,
);

/// Le nom d'un texte du contrat.
String nomPiece(PieceContrat piece) => switch (piece) {
  PieceContrat.contrat => t.contrats.pieces.contrat,
  PieceContrat.conduite => t.contrats.pieces.conduite,
  PieceContrat.cadre => t.contrats.pieces.cadre,
  PieceContrat.remuneration => t.contrats.pieces.remuneration,
  PieceContrat.information => t.contrats.pieces.information,
};

/// La fonction de qui signe pour l'academie.
String nomFonction(FonctionSignataire f) => switch (f) {
  FonctionSignataire.directeur => t.contrats.fonctions.directeur,
  FonctionSignataire.fondateurDirecteur =>
    t.contrats.fonctions.fondateurDirecteur,
  FonctionSignataire.representant => t.contrats.fonctions.representant,
};

/// [mot] en tete d'une ligne : « Directeur ».
String enTete(String mot) =>
    mot.isEmpty ? mot : mot[0].toUpperCase() + mot.substring(1);

/// « À signer avant le 5 janvier 2027 ».
String echeanceContrat(ContratALire c) => switch (c.signerAvant) {
  final DateTime d => t.contrats.ligne.aSigner(date: dateCarte(t, d)),
  null => t.contrats.ligne.aSignerSansDate,
};

/// Un article : son titre, s'il en a un, puis ses lignes.
typedef ArticleContrat = ({
  String? titre,
  List<({bool puce, String texte})> lignes,
});

final RegExp _titreArticle = RegExp(r'^\d+\.\s+\S');
const int _longueurTitre = 90;

/// Les articles de [texte] : une ligne vide les separe, une ligne numerotee et
/// courte est un titre, un tiret ouvre un element de liste.
List<ArticleContrat> articlesDe(String texte) => <ArticleContrat>[
  for (final String bloc in texte.trim().split(RegExp(r'\n\s*\n')))
    if (bloc.trim().split('\n') case final List<String> lignes)
      if (lignes.length > 1 &&
          lignes.first.length <= _longueurTitre &&
          _titreArticle.hasMatch(lignes.first))
        (titre: lignes.first.trim(), lignes: _lignes(lignes.skip(1)))
      else
        (titre: null, lignes: _lignes(lignes)),
];

List<({bool puce, String texte})> _lignes(Iterable<String> lignes) =>
    <({bool puce, String texte})>[
      for (final String l in lignes)
        if (l.trim().isNotEmpty)
          l.startsWith('- ')
              ? (puce: true, texte: l.substring(2).trim())
              : (puce: false, texte: l.trim()),
    ];

/// Le sens de lecture de [langue].
TextDirection sensDe(LangueCarte langue) =>
    langue == LangueCarte.ar ? TextDirection.rtl : TextDirection.ltr;

/// Un texte de contrat, entier.
class TexteContrat extends StatelessWidget {
  /// Cree le texte.
  const TexteContrat({required this.texte, required this.langue, super.key});

  /// Le texte, articles separes par une ligne vide.
  final String texte;

  /// Sa langue.
  final LangueCarte langue;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle corps = textes.bodyLarge ?? const TextStyle();
    return Directionality(
      textDirection: sensDe(langue),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final (int i, ArticleContrat a) in articlesDe(
            texte,
          ).indexed) ...<Widget>[
            if (i > 0) Ecart.vXl,
            if (a.titre case final String titre) ...<Widget>[
              Semantics(
                header: true,
                child: TexteSansCoupure(titre, style: textes.titleMedium),
              ),
              Ecart.vSm,
            ],
            for (final (int n, ({bool puce, String texte}) l)
                in a.lignes.indexed) ...<Widget>[
              if (n > 0) Ecart.vSm,
              if (l.puce)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ExcludeSemantics(child: Text('•', style: corps)),
                    Ecart.hSm,
                    Expanded(child: TexteSansCoupure(l.texte, style: corps)),
                  ],
                )
              else
                TexteSansCoupure(l.texte, style: corps),
            ],
          ],
        ],
      ),
    );
  }
}

/// Les points importants d'un contrat.
class PointsContrat extends StatelessWidget {
  /// Cree les points.
  const PointsContrat({required this.points, required this.langue, super.key});

  /// Les points, dans l'ordre.
  final List<PointContrat> points;

  /// Leur langue.
  final LangueCarte langue;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Directionality(
      textDirection: sensDe(langue),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final (int i, PointContrat p) in points.indexed) ...<Widget>[
            if (i > 0) Ecart.vLg,
            TexteSansCoupure(p.titre, style: textes.titleSmall),
            Ecart.vXs,
            TexteSansCoupure(p.texte, style: textes.bodyMedium),
          ],
        ],
      ),
    );
  }
}

/// Le choix de la langue de lecture.
class ChoixLangueContrat extends StatelessWidget {
  /// Cree le choix.
  const ChoixLangueContrat({
    required this.langues,
    required this.valeur,
    required this.onChange,
    super.key,
  });

  /// Les langues proposees.
  final List<LangueCarte> langues;

  /// Celle qui est lue.
  final LangueCarte valeur;

  /// Appele au choix.
  final ValueChanged<LangueCarte> onChange;

  @override
  Widget build(BuildContext context) {
    final l = t.carteMembre.langues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(t.contrats.langue, style: Theme.of(context).textTheme.titleSmall),
        Ecart.vSm,
        ControleSegmente<LangueCarte>(
          rectangle: true,
          valeur: valeur,
          segments: <Segment<LangueCarte>>[
            for (final LangueCarte x in langues)
              Segment<LangueCarte>(
                valeur: x,
                libelle: switch (x) {
                  LangueCarte.fr => l.fr,
                  LangueCarte.en => l.en,
                  LangueCarte.ar => l.ar,
                },
              ),
          ],
          onChange: onChange,
        ),
      ],
    );
  }
}

/// Ouvre un texte en entier, sur la surface de lecture de l'application.
/// [version] : celle du texte, quand la page la connait.
Future<void> ouvrirTexteContrat(
  BuildContext context, {
  required String titre,
  required WidgetBuilder texte,
  String? version,
  WidgetBuilder? actions,
}) => AppBottomSheet.ouvrirLecture<void>(
  context,
  titre: titre,
  sousTitre: version == null ? null : t.contrats.version(version: version),
  libelleFermer: t.commun.fermer,
  actions: actions,
  constructeur: (BuildContext contexte) =>
      SingleChildScrollView(child: texte(contexte)),
);
