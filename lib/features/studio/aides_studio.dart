/// Ce qui aide a faire son travail dans le Studio : le guide, les points a
/// verifier, les phrases pretes et le deroule de l'entretien sont ecrits ici ;
/// les videos, documents et liens viennent de la direction. Une aide qui
/// n'existe pas n'a pas de ligne.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/fichiers/ouvrir_onglet.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/studio/modeles_studio.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/status_pill.dart';

/// Une aide ecrite dans l'application.
enum AideEcrite {
  /// Le guide pour etudier une candidature.
  guide,

  /// Les quatre points a verifier.
  grille,

  /// Les phrases pretes a copier.
  phrases,

  /// Le deroule de l'entretien.
  entretien,
}

/// Le titre d'une aide ecrite.
String titreAide(AideEcrite aide) => switch (aide) {
  AideEcrite.guide => t.studio.guide.titre,
  AideEcrite.grille => t.studio.grille.titre,
  AideEcrite.phrases => t.studio.phrases.titre,
  AideEcrite.entretien => t.studio.entretien.titre,
};

/// A quoi elle sert.
String utiliteAide(AideEcrite aide) => switch (aide) {
  AideEcrite.guide => t.studio.guide.utilite,
  AideEcrite.grille => t.studio.grille.utilite,
  AideEcrite.phrases => t.studio.phrases.utilite,
  AideEcrite.entretien => t.studio.entretien.utilite,
};

/// Les aides ecrites d'un travail, dans l'ordre ou elles servent.
List<AideEcrite> aidesDe(TravailStudio travail) => switch (travail) {
  TravailStudio.etudier => const <AideEcrite>[
    AideEcrite.guide,
    AideEcrite.grille,
    AideEcrite.phrases,
  ],
  TravailStudio.planifier => const <AideEcrite>[AideEcrite.entretien],
};

/// Les paragraphes d'une aide : un titre et son texte.
List<(String?, String)> contenuAide(AideEcrite aide) {
  final g = t.studio.guide;
  final p = t.studio.grille;
  final e = t.studio.entretien;
  final f = t.studio.phrases;
  return switch (aide) {
    AideEcrite.guide => <(String?, String)>[
      (g.attenduTitre, g.attendu),
      (g.pointsTitre, g.points),
      (g.doute, g.douteDetail),
      (g.promesseTitre, g.promesse),
    ],
    AideEcrite.grille => <(String?, String)>[
      (p.langueTitre, p.langue),
      (p.coranTitre, p.coran),
      (p.heuresTitre, p.heures),
      (p.experienceTitre, p.experience),
    ],
    AideEcrite.entretien => <(String?, String)>[
      (e.debutTitre, e.debut),
      (e.milieuTitre, e.milieu),
      (e.finTitre, e.fin),
    ],
    AideEcrite.phrases => <(String?, String)>[
      (null, f.p1),
      (null, f.p2),
      (null, f.p3),
    ],
  };
}

/// Ouvre une aide ecrite, sans quitter la page.
Future<void> ouvrirAideEcrite(BuildContext context, AideEcrite aide) =>
    AppBottomSheet.ouvrir<void>(
      context,
      titre: titreAide(aide),
      constructeur: (BuildContext _) => ContenuAide(aide: aide),
    );

/// Le texte d'une aide ; une phrase prete se copie d'un toucher.
class ContenuAide extends ConsumerWidget {
  /// Cree le texte.
  const ContenuAide({required this.aide, super.key});

  /// L'aide.
  final AideEcrite aide;

  Future<void> _copier(WidgetRef ref, String texte) async {
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    try {
      await Clipboard.setData(ClipboardData(text: texte));
      avis.reussite(t.studio.aides.copie);
    } on Object {
      avis.echec(t.studio.aides.copieEchec);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final (int i, (String?, String) x) in contenuAide(
          aide,
        ).indexed) ...<Widget>[
          if (i > 0) Ecart.vXl,
          if (x.$1 case final String titre) ...<Widget>[
            Semantics(
              header: true,
              child: Text(titre, style: textes.titleSmall),
            ),
            Ecart.vXs,
          ],
          SelectableText(x.$2, style: textes.bodyLarge),
          if (aide == AideEcrite.phrases) ...<Widget>[
            Ecart.vXs,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionPrincipale(
                libelle: t.studio.aides.copier,
                niveau: NiveauAction.tertiaire,
                pleineLargeur: false,
                prefixe: Icon(AppIcons.copier.repos),
                onPress: () => unawaited(_copier(ref, x.$2)),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// La ligne d'une aide ecrite.
class LigneAideEcrite extends StatelessWidget {
  /// Cree la ligne.
  const LigneAideEcrite({required this.aide, super.key});

  /// L'aide.
  final AideEcrite aide;

  @override
  Widget build(BuildContext context) => SettingRow(
    icon: aide == AideEcrite.phrases
        ? AppIcons.discussion
        : AppIcons.livreOuvert,
    title: titreAide(aide),
    description: utiliteAide(aide),
    onPress: () => unawaited(ouvrirAideEcrite(context, aide)),
  );
}

/// La ligne d'une aide ajoutee par la direction : elle s'ouvre dans un nouvel
/// onglet.
class LigneRessource extends ConsumerWidget {
  /// Cree la ligne.
  const LigneRessource({required this.ressource, this.controle, super.key});

  /// L'aide.
  final RessourceStudio ressource;

  /// Ce que la direction peut en faire, a la place de « Nouveau ».
  final Widget? controle;

  /// Ce qui est ajoute depuis moins longtemps se dit « Nouveau ».
  static const Duration _nouveau = Duration(days: 7);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = t.studio.aides;
    final String nature = switch (ressource.nature) {
      NatureRessource.video => a.video,
      NatureRessource.document => a.document,
      NatureRessource.lien => a.lien,
    };
    final DateTime? le = ressource.creeLe;
    final bool nouveau = le != null && DateTime.now().difference(le) < _nouveau;
    return SettingRow(
      icon: switch (ressource.nature) {
        NatureRessource.video => AppIcons.video,
        NatureRessource.document => AppIcons.document,
        NatureRessource.lien => AppIcons.lien,
      },
      title: ressource.titre,
      description: <String>[
        ?ressource.utilite,
        <String>[
          nature,
          if (ressource.minutes case final int n)
            LibellesGroupe.insecable(a.minutes(n: n)),
        ].join(t.admin.candidatures.historique.separateur),
      ].join('\n'),
      controle:
          controle ??
          (nouveau
              ? StatusPill(libelle: a.nouveau, ton: TonEtat.accent)
              : null),
      onPress: () => unawaited(
        ref.read(ouvreurOngletProvider)(Uri.parse(ressource.adresse)),
      ),
      lien: true,
    );
  }
}

/// « Comment faire », sans quitter le dossier : les aides du travail.
Future<void> ouvrirCommentFaire(
  BuildContext context,
  TravailStudio travail,
  List<RessourceStudio> ressources,
) => AppBottomSheet.ouvrir<void>(
  context,
  titre: t.studio.commentFaire,
  constructeur: (BuildContext _) =>
      CommentFaire(travail: travail, ressources: ressources),
);

/// Le contenu de « Comment faire » : la video de la direction s'il y en a une,
/// puis les points ou le deroule, puis le reste.
class CommentFaire extends StatelessWidget {
  /// Cree le contenu.
  const CommentFaire({
    required this.travail,
    required this.ressources,
    super.key,
  });

  /// Le travail.
  final TravailStudio travail;

  /// Les aides de la direction.
  final List<RessourceStudio> ressources;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      if (ressources
              .where(
                (RessourceStudio r) =>
                    r.travail == travail && r.nature == NatureRessource.video,
              )
              .toList()
          case final List<RessourceStudio> videos when videos.isNotEmpty)
        CarteLignes(
          lignes: <Widget>[
            for (final RessourceStudio r in videos)
              LigneRessource(ressource: r),
          ],
        ),
      Ecart.vSm,
      ContenuAide(
        aide: travail == TravailStudio.etudier
            ? AideEcrite.grille
            : AideEcrite.entretien,
      ),
      Ecart.vLg,
      if (travail == TravailStudio.etudier)
        const CarteLignes(
          lignes: <Widget>[
            LigneAideEcrite(aide: AideEcrite.guide),
            LigneAideEcrite(aide: AideEcrite.phrases),
          ],
        ),
    ],
  );
}

/// Un texte discret.
class TexteDiscret extends StatelessWidget {
  /// Cree le texte.
  const TexteDiscret(this.texte, {super.key});

  /// Le texte.
  final String texte;

  @override
  Widget build(BuildContext context) => Text(
    texte,
    style: AppPalette.of(context).inkMuted
        .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
  );
}
