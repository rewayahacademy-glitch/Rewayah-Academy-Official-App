// C4 CANDIDATS (directeur, 03/12/2026 : « le guide est caché ») : le guide de
// l'enseignant, en tête de l'onglet Dossier du candidat, au-dessus de la
// ligne de flottaison.
//
// Avant ce lot, le guide était à trois gestes (Messages, puis « À savoir »,
// puis un lien) : un peu plus de cent candidats l'avaient lu sur plus de
// sept cents. La carte dit s'il est lu (« Lu » / « Pas encore lu », servi par
// le serveur, `guide_lecture_etat`) et l'ouvre d'un toucher.
//
// K-56 : la carte n'a pas de bouton plein (celui de l'écran reste « à faire
// maintenant ») ; le guide s'ouvre par un lien à flèche.
//
// États : chargement (la carte, sans pastille), contenu (« Lu » ou « Pas
// encore lu »), erreur, hors ligne ou capacité pas encore installée (la carte,
// sans pastille : le guide reste à un toucher, la page du guide dit le reste).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/status_pill.dart';
import 'lettre/port_lecture_guide.dart';

/// La carte du guide de l'enseignant.
class CarteGuideCandidat extends ConsumerWidget {
  /// Crée la carte.
  const CarteGuideCandidat({super.key});

  /// La clé de la carte.
  static const Key cle = ValueKey<String>('carte-guide-candidat');

  /// La clé du lien qui ouvre le guide.
  static const Key cleLien = ValueKey<String>('carte-guide-candidat-lien');

  /// La clé de la pastille d'état.
  static const Key clePastille = ValueKey<String>(
    'carte-guide-candidat-pastille',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<EtatLectureGuide> etat = ref.watch(
      etatLectureGuideProvider,
    );
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final g = t.guideCandidat;
    // Seule une valeur lue du serveur pose la pastille : jamais un « Pas
    // encore lu » deviné pendant le chargement ou après un échec.
    final bool? lu = etat.hasValue && !etat.hasError
        ? etat.requireValue.lu
        : null;
    final bool agrandi = MediaQuery.textScalerOf(context).scale(14) / 14 > 1.3;
    return AppCard(
      key: cle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (!agrandi) ...<Widget>[
                ExcludeSemantics(
                  child: IconTheme(
                    data: palette.inkAccent.asIconTheme(size: AppSpacing.xxl),
                    child: Icon(AppIcons.livreOuvert.repos),
                  ),
                ),
                Ecart.hMd,
              ],
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    g.titre,
                    style: palette.inkStrong.applyTo(
                      textes.titleMedium ?? const TextStyle(),
                    ),
                  ),
                ),
              ),
              if (lu != null) ...<Widget>[
                Ecart.hSm,
                StatusPill(
                  key: clePastille,
                  libelle: lu ? g.lu : g.pasLu,
                  ton: lu ? TonEtat.succes : TonEtat.avertissement,
                ),
              ],
            ],
          ),
          Ecart.vSm,
          Text(
            g.phrase,
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
          Ecart.vSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: cleLien,
              alignerEnDebut: true,
              libelle: lu ?? false ? g.relire : g.lire,
              onPress: () =>
                  GoRouter.of(context).push(Routes.lettreEnseignants),
            ),
          ),
        ],
      ),
    );
  }
}
