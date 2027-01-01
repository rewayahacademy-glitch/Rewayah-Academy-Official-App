import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/vue_lecteur.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres/moteur_livres.dart';
import '../../core/livres/polices_livres.dart';
import '../../core/mouvement/attente_apres_echec.dart';
import '../../core/reseau/service_reseau.dart' show horsLigneProvider;
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/skeleton.dart';
import 'page_non_arrivee.dart';
import 'police_mushaf.dart';
import 'textes_lecteur_coran.dart';

/// Le Coran tant que son ecriture n'est pas la (directeur, 31/12/2026 : une
/// lettre manquait quand la police n'arrivait pas). L'attente d'abord, puis ce
/// qui manque et « Reessayer » (K-59). **Jamais un mot du Coran dans une autre
/// ecriture**, dans aucune vue du lecteur.
class CoranSansPolice extends ConsumerWidget {
  /// Cree l'etat de la page [page].
  const CoranSansPolice({required this.page, super.key});

  /// La cle de l'echec dit.
  static const Key cle = ValueKey<String>('mushaf-page-indisponible');

  /// La page attendue.
  final int page;

  static bool _estEchec(Widget w) => w.key == cle;

  static bool _estAttente(Widget w) => w is Skeleton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<bool> lecturePolice = ref.watch(
      policeMushafDisponibleProvider,
    );
    // Relance comprise : l'ancienne phrase d'echec ne reste pas a l'ecran.
    if (policeEnLecture(lecturePolice)) {
      return AttenteApresEchec(
        identite: page,
        estEchec: _estEchec,
        estAttente: _estAttente,
        child: const Skeleton.texte(lignes: 6),
      );
    }
    final TextesLecteurCoran? enrobage = TextesLecteurCoran.de(context);
    final bool eleve = enrobage?.pourEleve ?? false;
    final bool vous = enrobage?.vouvoiement ?? false;
    void relancerPolice() {
      // Comme dans la salle : la lecture bloquee est abandonnee, puis la
      // preparation des polices repart.
      ref.read(chargeurLivresProvider).relancer();
      PolicesLivres.relancer();
      ref.invalidate(policeMushafDisponibleProvider);
    }

    // Revue adverse finale (04/12, point 5) : hors ligne d'abord, comme
    // partout ailleurs. « Vous etes hors ligne », jamais « prevenez la
    // direction » ; la preparation repart seule au retour du reseau.
    if (ref.watch(horsLigneProvider).value ?? false) {
      return AttenteApresEchec(
        identite: page,
        estEchec: _estEchec,
        estAttente: _estAttente,
        child: PageNonArrivee(
          key: cle,
          page: page,
          cause: CauseEchecPage.reseau,
          onReessayer: relancerPolice,
          registre: registrePageNonArrivee(enrobage),
        ),
      );
    }
    return AttenteApresEchec(
      identite: page,
      estEchec: _estEchec,
      estAttente: _estAttente,
      child: EmptyState(
        key: cle,
        message: t.salle.coran.indisponible,
        invitation: !eleve
            ? t.salle.coran.indisponibleDetail
            : vous
            ? t.salle.coran.indisponibleDetailEleve
            : t.salle.coran.indisponibleDetailEleveTu,
        icone: AppIcons.rienAAfficher,
        libelleAction: t.commun.reessayer,
        onAction: relancerPolice,
      ),
    );
  }
}
