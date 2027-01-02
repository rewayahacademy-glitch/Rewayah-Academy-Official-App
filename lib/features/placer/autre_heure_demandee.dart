/// La famille : une autre heure lui est demandee, pour apprendre avec d'autres
/// eleves. Deux heures cote a cote, deux reponses ; un non ne change rien.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/attente_classe/modele_attente.dart'
    show suivisAttenteProvider;
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart' show villeDuFuseauLibelle;
import '../../core/offres/port_suivi_demandes.dart' show suiviDemandesProvider;
import '../../core/placer/modele_reunir.dart';
import '../../core/placer/port_placer.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import 'composants_placer.dart';
import 'phrases_placer.dart';

/// Les autres heures demandees a la famille connectee ; rien sinon.
class AutresHeuresDemandees extends ConsumerWidget {
  const AutresHeuresDemandees({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<AutreHeureDemandee> lues =
        ref.watch(mesAutresHeuresProvider).value ??
        const <AutreHeureDemandee>[];
    if (lues.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final AutreHeureDemandee a in lues) ...<Widget>[
          _Carte(key: ValueKey<String>('autre-heure-${a.id}-${a.eleve}'), a),
          Ecart.vLg,
        ],
      ],
    );
  }
}

class _Carte extends ConsumerStatefulWidget {
  const _Carte(this.demande, {super.key});

  final AutreHeureDemandee demande;

  @override
  ConsumerState<_Carte> createState() => _EtatCarte();
}

class _EtatCarte extends ConsumerState<_Carte> {
  bool? _enCours;
  String? _echec;

  Future<void> _repondre(bool accepte) async {
    final AutreHeureDemandee a = widget.demande;
    final ProviderContainer portee = ProviderScope.containerOf(
      context,
      listen: false,
    );
    setState(() {
      _enCours = accepte;
      _echec = null;
    });
    try {
      final ReponseGeste r = await ref
          .read(portPlacerProvider)
          .repondreAutreHeure(a.id, a.eleve, accepte: accepte);
      final m = t.placer.reunion;
      // La carte s'en va a la relecture : l'avis, en haut, redit la reponse.
      portee
          .read(avisEphemereProvider.notifier)
          .reussite(
            !accepte
                ? m.refusee
                : r.donnees['reunie'] != true
                ? m.attendent
                : a.moi
                ? m.faiteMoi
                : m.faite(prenom: a.prenom),
          );
      _relire(portee);
    } on Object catch (e) {
      if (e is GesteRefuse) _relire(portee);
      if (mounted) setState(() => _echec = echecPlacer(e));
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  void _relire(ProviderContainer portee) => portee
    ..invalidate(mesAutresHeuresProvider)
    ..invalidate(suivisAttenteProvider)
    ..invalidate(suiviDemandesProvider);

  @override
  Widget build(BuildContext context) {
    final AutreHeureDemandee a = widget.demande;
    final m = t.placer.reunion;
    final AppPalette palette = AppPalette.of(context);
    return AppCard(
      entete: Semantics(
        header: true,
        child: PhrasePlacer(
          a.moi ? m.titreMoi : m.titre(prenom: a.prenom),
          forte: true,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          PhrasePlacer(a.moi ? m.phraseMoi : m.phrase(prenom: a.prenom)),
          Ecart.vLg,
          DeuxHeures(
            ici: m.avant,
            heuresIci: a.avant,
            labas: m.apres,
            heuresLabas: a.apres,
            joursDits: true,
          ),
          Ecart.vSm,
          PhrasePlacer(m.fuseau(ville: villeDuFuseauLibelle(a.fuseau))),
          if (a.enseignant case final e?)
            PhrasePlacer(m.enseignant(nom: e.prenom)),
          if (phraseLangue(a.langue, seconde: a.seconde) case final String l)
            PhrasePlacer(l),
          Ecart.vLg,
          if (a.repondu)
            PhrasePlacer(m.attendent, encre: palette.inkSuccess)
          else ...<Widget>[
            PhrasePlacer(m.siNon),
            Ecart.vLg,
            ActionPrincipale(
              key: ValueKey<String>('autre-heure-oui-${a.eleve}'),
              libelle: a.moi ? m.accepterMoi : m.accepter,
              niveau: NiveauAction.secondaire,
              enCours: _enCours ?? false,
              onPress: _enCours == null
                  ? () => unawaited(_repondre(true))
                  : null,
            ),
            Ecart.vXs,
            ActionPrincipale(
              key: ValueKey<String>('autre-heure-non-${a.eleve}'),
              libelle: a.moi ? m.refuserMoi : m.refuser,
              niveau: NiveauAction.tertiaire,
              enCours: _enCours == false,
              onPress: _enCours == null
                  ? () => unawaited(_repondre(false))
                  : null,
            ),
          ],
          if (_echec case final String e) ...<Widget>[
            Ecart.vMd,
            Semantics(
              liveRegion: true,
              child: PhrasePlacer(e, encre: palette.inkAlert),
            ),
          ],
        ],
      ),
    );
  }
}
