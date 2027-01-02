/// Ce que l'application a place sans la direction (`20261226402740`), et la
/// porte pour tout changer. Rien quand le reglage est eteint et que rien n'a
/// ete fait.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/dates_appareil.dart' show dateDansLaPhrase;
import '../../core/i18n/strings.g.dart';
import '../../core/placer/modele_placer.dart';
import '../../core/placer/modele_reunir.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/section_header.dart';
import 'composants_placer.dart';
import 'phrases_placer.dart';

/// « Placee automatiquement le samedi 2 janvier ».
class PlacesAutomatiquement extends StatelessWidget {
  const PlacesAutomatiquement({required this.lu, super.key});

  final PlacementsAutomatiques lu;

  @override
  Widget build(BuildContext context) {
    if (!lu.allume && lu.faits.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const ValueKey<String>('placer-automatique'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Ecart.vXxl,
        SectionHeader(titre: t.placer.auto.titre),
        Ecart.vMd,
        if (lu.allume)
          PhrasePlacer(
            t.placer.auto.allume(duree: dureeMinutes(lu.delaiHeures * 60)),
          ),
        if (lu.faits.isNotEmpty) ...<Widget>[
          Ecart.vLg,
          EnColonnes(
            largeurCarte: 340,
            enfants: <Widget>[
              for (final PlacementAutomatique p in lu.faits) _fait(context, p),
            ],
          ),
        ],
      ],
    );
  }

  Widget _fait(BuildContext context, PlacementAutomatique p) {
    final PersonnePlacer? e = p.enseignant;
    final DateTime? le = p.le?.toLocal();
    return AppCard(
      key: ValueKey<String>('placer-auto-${p.eleve.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TetePersonne(
            personne: p.eleve,
            titre: e == null
                ? p.eleve.prenom
                : t.placer.auto.avec(prenom: p.eleve.prenom, nom: e.prenom),
            ligne: le == null
                ? null
                : p.eleve.feminin
                ? t.placer.auto.femme(date: dateDansLaPhrase(dateLisible(le)))
                : t.placer.auto.homme(date: dateDansLaPhrase(dateLisible(le))),
          ),
          Ecart.vMd,
          LienFleche(
            key: ValueKey<String>('placer-auto-dossier-${p.eleve.id}'),
            libelle: t.placer.voirDossier,
            alignerEnFin: true,
            onPress: () => unawaited(
              context.push(RoutesGestionEleves.elevePour(p.eleve.id)),
            ),
          ),
        ],
      ),
    );
  }
}
