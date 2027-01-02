// L'emploi du temps sur papier : la semaine que l'ecran montre (`Semaine`), jour
// par jour, sous l'habillage commun. Rien n'est relu ni recalcule.
library;

import 'package:flutter/material.dart';

import '../../core/documents/habillage_papier.dart';
import '../../core/documents/service_papier.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_palette.dart';
import '../fiche_partage/decor_papier.dart' show TexteMele;
import '../fiches_personnes/imprimer_fiches.dart' show habillagePapier;
import '../semaine/modele_semaine.dart';
import 'papiers_prets.dart';

/// La hauteur disponible et celle de chaque element, en unites de la page.
const double _place = 1150;
const double _titreJour = 74;
const double _ligne = 78;
const double _enPlus = 30;

/// Les pages de [semaine] : les jours entiers, autant qu'il en tient par page.
PagesPapier pagesSemaine(
  Semaine Function() composer, {
  required String Function() titre,
  required ServicePapier service,
  required DateTime date,
}) {
  // Jamais d'heure sans ville sur un papier.
  if (fuseauChezMoi(date) == null) {
    throw PapierImpossible(() => t.exporter.villeInconnue);
  }
  final Semaine semaine = composer();
  final List<JourSemaine> jours = <JourSemaine>[
    ...semaine.cetteSemaine,
    ...semaine.suivante,
  ];
  // Les jours de chaque page ; les mots, eux, se composent a la peinture.
  final List<List<int>> pages = <List<int>>[<int>[]];
  double pris = 0;
  for (final (int i, JourSemaine j) in jours.indexed) {
    final double h =
        _titreJour +
        j.lignes.fold<double>(
          0,
          (double a, LigneSemaine l) =>
              a + _ligne + _enPlus * (l.surPapier ?? l.ailleurs).length,
        );
    if (pris + h > _place && pages.last.isNotEmpty) {
      pages.add(<int>[]);
      pris = 0;
    }
    pages.last.add(i);
    pris += h;
  }
  return <Widget Function()>[
    for (final List<int> p in pages)
      () {
        final Semaine s = composer();
        final List<JourSemaine> tous = <JourSemaine>[
          ...s.cetteSemaine,
          ...s.suivante,
        ];
        return _page(
          periode: tous.isEmpty
              ? null
              : t.papiers.periode(
                  debut: dateDansLaPhrase(_dateDuJour(tous.first)),
                  fin: dateDansLaPhrase(_dateDuJour(tous.last)),
                ),
          ville: _heureDeLaVille(date),
          s,
          <JourSemaine>[
            for (final int i in p)
              if (i < tous.length) tous[i],
          ],
          titre: titre(),
          service: service,
          date: date,
        );
      },
  ];
}

String _dateDuJour(JourSemaine j) =>
    dateDeLAppareil(chezMoi(j.lignes.first.debut));

/// « Heure de Paris » : la ville de toutes les heures de la page.
String _heureDeLaVille(DateTime date) {
  final String iana = fuseauChezMoi(date)!;
  if (iana == horlogeAcademie?.fuseau || iana == 'Asia/Riyadh') {
    return t.tc.groupe.horloges.heureMecque;
  }
  final String ville =
      t.semaine.villes[cleVilleFuseau(iana)] ?? villeDuFuseauLibelle(iana);
  return t.papiers.heureDe(
    ville: t.$meta.locale == AppLocale.fr ? deDevant(ville) : ville,
  );
}

Widget _page(
  Semaine semaine,
  List<JourSemaine> jours, {
  required String? periode,
  required String ville,
  required String titre,
  required ServicePapier service,
  required DateTime date,
}) {
  final (EnveloppePapier e, StylesPapier s) = habillagePapier(
    service: service,
    titre: titre,
    etiquette: t.papiers.fiche.emploi,
    date: date,
    signataire: null,
  );
  return PagePapier(
    enveloppe: e,
    styles: s,
    corps: SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // La periode et la ville de toutes les heures.
          if (periode != null) TexteMele(periode, style: s.valeur),
          TexteMele(ville, style: s.intitule),
          if (jours.isEmpty)
            TexteMele(
              t.papiers.impression.raison.sansCours,
              style: s.ouverture,
            ),
          for (final JourSemaine j in jours) ...<Widget>[
            const SizedBox(height: _CotesSemaine.avantJour),
            // Toujours le jour et la date : « aujourd'hui » n'a pas de sens
            // sur un papier.
            TexteMele(_dateDuJour(j), style: s.titreBloc),
            for (final LigneSemaine l in j.lignes) _rangee(l, s),
          ],
        ],
      ),
    ),
  );
}

abstract final class _CotesSemaine {
  static const double avantJour = 26;
  static const double heure = 190;
  static const double ligne = 12;
  static const double trait = 2;
}

Widget _rangee(LigneSemaine l, StylesPapier s) => DecoratedBox(
  decoration: BoxDecoration(
    border: Border(
      top: BorderSide(
        color: AppPaletteFiche.lavande.background,
        width: _CotesSemaine.trait,
      ),
    ),
  ),
  child: Padding(
    padding: const EdgeInsets.symmetric(vertical: _CotesSemaine.ligne),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: _CotesSemaine.heure,
          child: TexteMele(l.heure, style: s.titreBloc),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TexteMele(l.titre, style: s.valeur),
              TexteMele(l.detail, style: s.intitule),
              for (final String a in l.surPapier ?? l.ailleurs)
                TexteMele(a, style: s.signature),
            ],
          ),
        ),
      ],
    ),
  ),
);
