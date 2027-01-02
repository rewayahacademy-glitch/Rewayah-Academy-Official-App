/// « Yacine attend son enseignant » : ce que la famille lit tant que personne
/// n'est trouve. Ce qu'elle a demande, trois etapes, et rien a faire.
library;

import 'package:flutter/material.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/attente_classe/modele_attente.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart' show villeDuFuseauLibelle;
import '../../core/placer/modele_placer.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../attente_classe/frise_attente.dart' show LigneFrise;
import '../attente_classe/libelles_attente.dart'
    show jourDateCourt, libelleEtatEtape;
import 'composants_placer.dart';
import 'phrases_placer.dart' show joursEtHeures;

/// L'attente de la famille, en une page.
class EnseignantAttendu extends StatelessWidget {
  const EnseignantAttendu({
    required this.suivi,
    required this.creneau,
    super.key,
  });

  final SuiviAttente suivi;
  final CreneauDemande creneau;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final List<(String, EtatEtapeAttente)> etapes =
        <(String, EtatEtapeAttente)>[
          (t.placer.famille.etapeRecue, EtatEtapeAttente.fait),
          (t.placer.famille.etapeCherche, EtatEtapeAttente.enCours),
          (t.placer.famille.etapePremier, EtatEtapeAttente.aVenir),
        ];
    return Column(
      key: const ValueKey<String>('placer-attendu'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: TexteSansCoupure(
            t.placer.famille.attend(prenom: suivi.prenom),
            style: palette.inkStrong.applyTo(
              textes.titleLarge ?? const TextStyle(),
            ),
          ),
        ),
        Ecart.vLg,
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TetePersonne(
                personne: PersonnePlacer(
                  id: suivi.eleveId,
                  prenom: suivi.prenom,
                ),
                titre: t.placer.famille.demande,
                ligne: joursEtHeures(<HeureCours>[
                  for (final OccurrenceCreneau o in creneau.occurrences)
                    HeureCours(o.jourIso, o.heure, o.minute, 0),
                ]),
              ),
              Ecart.vMd,
              TexteSansCoupure(
                t.placer.famille.fuseau(
                  ville: villeDuFuseauLibelle(suivi.fuseauIana),
                ),
                style: texteDoux(context),
              ),
            ],
          ),
        ),
        Ecart.vLg,
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final (int i, (String nom, EtatEtapeAttente etat))
                  in etapes.indexed)
                LigneFrise(
                  key: ValueKey<String>('placer-etape-${i + 1}'),
                  etat: etat,
                  derniere: i == etapes.length - 1,
                  cleMarqueur: ValueKey<String>('placer-etape-${etat.name}'),
                  etiquette: '$nom, ${libelleEtatEtape(etat)}',
                  child: etat == EtatEtapeAttente.aVenir
                      ? TexteSansCoupure(nom, style: texteDoux(context))
                      : PhrasePlacer(
                          nom,
                          forte: etat == EtatEtapeAttente.enCours,
                        ),
                ),
            ],
          ),
        ),
        Ecart.vLg,
        if (suivi.creneauChangeLe case final DateTime change) ...<Widget>[
          PhrasePlacer(
            t.suiviAttente.changement(date: jourDateCourt(change)),
            key: const ValueKey<String>('attente-changement'),
          ),
          Ecart.vSm,
        ],
        if (suivi.delai?.depasse ?? false) ...<Widget>[
          PhrasePlacer(t.suiviAttente.delai.depasse),
          Ecart.vSm,
        ],
        PhrasePlacer(t.placer.famille.rien),
      ],
    );
  }
}
