/// La carte « Cours en direct » : ce que la direction voit d'un cours qui se
/// tient, et ses deux gestes, « Rejoindre » et « Remplacer l'enseignant ».
///
/// Une seule carte, trois places : l'accueil de la direction, le planning (ou
/// ouvrent les alertes de seance) et la fiche de la classe. Aucune carte quand
/// aucun cours ne se tient ; le serveur les range, le plus en difficulte
/// d'abord.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/cours_direct/cours_direct.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/session/session_controleur.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_groupes/bas_de_feuille.dart' show MessageAlerte;
import '../tc_observation_ui/routes_tc_g.dart';
import 'feuille_remplacer.dart';
import 'gestes_cours.dart';
import 'textes_cours.dart';

/// Les cours en direct, ou rien. [classeId] : ceux d'une seule classe.
class SectionCoursDirect extends ConsumerWidget {
  /// Cree la section.
  const SectionCoursDirect({super.key, this.classeId});

  /// La classe de la fiche ; `null` : toutes.
  final String? classeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(portCoursDirectProvider) == null ||
        !ref.watch(sessionProvider).observeEnDirection) {
      return const SizedBox.shrink();
    }
    final AsyncValue<List<CoursDirect>> lecture = ref.watch(
      coursDirectProvider(classeId),
    );
    final List<CoursDirect> cours = lecture.value ?? const <CoursDirect>[];
    final Widget contenu;
    if (cours.isNotEmpty) {
      contenu = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.md,
        children: <Widget>[
          for (final CoursDirect c in cours)
            CarteCoursDirect(
              key: ValueKey<String>('cours-direct-${c.seanceId}'),
              cours: c,
            ),
        ],
      );
    } else if (lecture.hasError &&
        lecture.error is! CoursRefuse &&
        !(ref.watch(horsLigneProvider).value ?? false)) {
      // Le silence ferait croire qu'aucun cours ne se tient.
      contenu = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TexteSansCoupure(
            t.coursDirect.lecture,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          LienFleche(
            libelle: t.commun.reessayer,
            fleche: false,
            alignerEnDebut: true,
            onPress: () => ref.invalidate(coursDirectProvider(classeId)),
          ),
        ],
      );
    } else {
      return const SizedBox.shrink();
    }
    return Padding(
      key: const ValueKey<String>('cours-direct'),
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(
            titre: t.coursDirect.titre,
            compteur: cours.length > 1 ? cours.length : null,
          ),
          Ecart.vMd,
          contenu,
        ],
      ),
    );
  }
}

/// Un cours en direct.
class CarteCoursDirect extends ConsumerStatefulWidget {
  /// Cree la carte.
  const CarteCoursDirect({required this.cours, super.key});

  /// Le cours.
  final CoursDirect cours;

  @override
  ConsumerState<CarteCoursDirect> createState() => _CarteCoursDirectEtat();
}

class _CarteCoursDirectEtat extends ConsumerState<CarteCoursDirect> {
  bool _entree = false;
  bool _retour = false;
  String? _message;

  CoursDirect get _cours => widget.cours;

  Future<void> _rejoindre() async {
    setState(() {
      _entree = true;
      _message = null;
    });
    final String? refus = await rejoindreEnDirection(
      context,
      ref,
      seanceId: _cours.seanceId,
      classeId: _cours.classeId,
      parMoi: _cours.parMoi,
    );
    if (!mounted) return;
    setState(() {
      _entree = false;
      _message = refus;
    });
  }

  Future<void> _rendre() async {
    setState(() {
      _retour = true;
      _message = null;
    });
    final String? refus = await rendreLeCours(context, ref, _cours);
    if (!mounted) return;
    setState(() {
      _retour = false;
      _message = refus;
    });
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final d = t.coursDirect;
    final CoursDirect c = _cours;
    final String? presents = presentsDuCours(c);
    final TextStyle doux = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final bool seul = c.commence && !c.present;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              Semantics(
                header: true,
                child: TexteSansCoupure(c.classe, style: textes.titleMedium),
              ),
              StatusPill(
                libelle: !c.commence
                    ? d.pastille.avant
                    : seul
                    ? d.pastille.personne
                    : d.pastille.tenu,
                ton: !c.commence
                    ? TonEtat.neutre
                    : seul
                    ? TonEtat.alerte
                    : TonEtat.succes,
              ),
            ],
          ),
          Ecart.vSm,
          Semantics(
            liveRegion: seul,
            child: TexteSansCoupure(
              veriteDuCours(c),
              key: const ValueKey<String>('cours-direct-verite'),
              style: textes.bodyLarge,
            ),
          ),
          if (presents != null) ...<Widget>[
            Ecart.vXs,
            TexteSansCoupure(presents, style: doux),
          ],
          for (final EleveDuCours e in c.eleves)
            if (dehorsDuCours(e) case final String raison) ...<Widget>[
              Ecart.vSm,
              TexteSansCoupure(raison, style: textes.bodyMedium),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: LienFleche(
                  key: ValueKey<String>('cours-direct-eleve-${e.id}'),
                  libelle: d.dehors.voir,
                  alignerEnDebut: true,
                  onPress: () => unawaited(
                    GoRouter.of(context)
                        .push<void>(RoutesGestionEleves.elevePour(e.id)),
                  ),
                ),
              ),
            ],
          if (_message case final String message) ...<Widget>[
            Ecart.vMd,
            MessageAlerte(message),
          ],
          Ecart.vLg,
          RangeeActions(
            children: <Widget>[
              if (c.peutRemplacer)
                ActionPrincipale(
                  key: const ValueKey<String>('cours-direct-remplacer'),
                  libelle: d.remplacer,
                  niveau: NiveauAction.secondaire,
                  pleineLargeur: false,
                  onPress: () => ouvrirRemplacerEnseignant(
                    context,
                    classe: c.classe,
                    seanceId: c.seanceId,
                    classeId: c.classeId,
                    titulaire: c.titulaire.nom,
                  ),
                ),
              ActionPrincipale(
                key: const ValueKey<String>('cours-direct-rejoindre'),
                libelle: d.rejoindre,
                enCours: _entree,
                pleineLargeur: false,
                onPress: () => unawaited(_rejoindre()),
              ),
            ],
          ),
          if (c.peutRendre)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: LienFleche(
                key: const ValueKey<String>('cours-direct-rendre'),
                libelle: d.rendre(nom: c.titulaire.nom),
                fleche: false,
                enCours: _retour,
                onPress: () => unawaited(_rendre()),
              ),
            ),
          if (c.regarderPermis)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: LienFleche(
                key: const ValueKey<String>('cours-direct-regarder'),
                libelle: d.regarder,
                onPress: () => unawaited(
                  GoRouter.of(context)
                      .push<void>(RoutesTcG.versObservation(c.seanceId)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
