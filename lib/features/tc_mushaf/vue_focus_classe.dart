import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/service_coran.dart';
import '../../core/coran/vue_lecteur.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/tc_coran/etat_lecture_coran.dart';
import '../../core/tc_coran/moteur_mushaf.dart';
import '../../core/tc_coran/page_mushaf_vm.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/skeleton.dart';
import 'page_non_arrivee.dart';
import 'textes_lecteur_coran.dart';
import 'vue_verset_agrandi.dart';

/// Le rendu « focus », pret pour la classe.
///
/// Trois gestes, et rien d'autre : la plage active est **mise au centre**, le
/// chrome est **reduit**, et le texte est **grossi** si la place le permet.
///
/// **Le focus ne modifie jamais la source.** Il ne cree aucune copie du
/// support, il n'ecrit rien : c'est une lentille posee sur les memes versets
/// que les deux autres rendus. La plage vient de l'etat partage de la classe
/// quand il y en a un ; hors classe, il centre la page ouverte.
class VueFocusClasse extends ConsumerWidget {
  /// Cree le rendu focus.
  const VueFocusClasse({this.pageFeuilletee, super.key});

  /// La page du feuillet (MUSHAF-MODES), ou `null` pour la page ouverte.
  final int? pageFeuilletee;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int numero = pageFeuilletee ?? ref.watch(lectureCoranProvider).page;
    // Revue adverse finale (04/12, point 3) : une page en echec en cache se
    // relit a l'arrivee.
    return RelectureALArrivee(
      pages: <int>[numero],
      child: _corps(context, ref),
    );
  }

  Widget _corps(BuildContext context, WidgetRef ref) {
    final EtatLectureCoran etat = ref.watch(lectureCoranProvider);
    final AsyncValue<PageMushafVM> page = ref.watch(
      pageMushafProvider(pageFeuilletee ?? etat.page),
    );

    if (!page.hasValue || page.value == null) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }
    final PageMushafVM vue = page.value!;

    if (vue.etat == EtatLecteur.indisponible) {
      return Center(
        // CHARGEMENT-CODE-1 (K-59) : une phrase vraie par cause.
        child: PageNonArrivee(
          page: vue.numero,
          cause: vue.causeEchec ?? CauseEchecPage.inconnue,
          onReessayer: () => relireSourcesDeLaPage(ref, vue.numero),
          registre: registrePageNonArrivee(TextesLecteurCoran.de(context)),
        ),
      );
    }
    // Revue du pilote (04/12, point 6) : la page qui arrive n'est pas une
    // page vide. Le squelette, puis au-dela de 20 s « la page n'est pas
    // arrivee » et « Reessayer », comme le lecteur.
    if (vue.etat == EtatLecteur.chargement) {
      return AttentePageCoran(
        page: vue.numero,
        attente: const Skeleton.texte(lignes: 6),
        onReessayer: () => relireSourcesDeLaPage(ref, vue.numero),
        registre: registrePageNonArrivee(TextesLecteurCoran.de(context)),
      );
    }
    if (vue.etat != EtatLecteur.lecture) {
      return Center(
        child: EmptyState(
          message: t.eleve.coran.absent,
          invitation: t.eleve.coran.absentDetail,
          icone: AppIcons.rienAAfficher,
        ),
      );
    }

    final List<VersetCoran> retenus = versetsDansPlage(
      vue.versets,
      etat.plageFocus,
    );

    // MUSHAF-MODES : meme rendu que la lecture agrandie (texte continu, rosace
    // en ligne), plus le surlignage discret de la plage que l'enseignant
    // designe ; hors classe, la page ouverte en entier, sans phrase d'aide.
    if (vue.estMadina15) {
      return ColonneContinueDeLaPage(
        vue: vue,
        zoom: etat.zoomLocal,
        surlignes: <String>{
          if (retenus.length < vue.versets.length)
            for (final VersetCoran v in retenus) v.reference,
        },
        selectionnable: pageFeuilletee == null,
      );
    }
    // Le passage retenu occupe le centre de l'ecran : c'est la seule difference
    // visible entre focus et lecture agrandie, et c'est celle qui compte quand
    // un enseignant dit « regardez ici ».
    return Center(
      child: ColonneVersetsReflow(
        versets: retenus,
        zoom: etat.zoomLocal,
        sections: vue.sections,
      ),
    );
  }
}
