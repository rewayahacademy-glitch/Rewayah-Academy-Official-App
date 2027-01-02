/// « Salma est l'enseignante de Yacine » : ce que la famille lit quand tout
/// est pret. Son enseignant, le premier cours, la semaine a l'heure de chez
/// elle et de chez lui. Aucun montant.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/placer/modele_placer.dart';
import '../../core/placer/port_placer.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/section_header.dart';
import '../parcours_offres/libelles_vitrine.dart' show majuscule;
import 'composants_placer.dart';
import 'phrases_placer.dart';

/// L'enseignant de [eleveId] ; [attente] tant qu'il n'y en a pas, ou que la
/// lecture n'a pas repondu.
class EnseignantTrouve extends ConsumerWidget {
  const EnseignantTrouve({
    required this.eleveId,
    required this.attente,
    super.key,
    this.adresseClasse,
  });

  final String eleveId;
  final Widget attente;

  /// L'adresse de la classe pour ce lecteur, ou `null` sans bouton.
  final String Function(String classe)? adresseClasse;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(enseignantDeLEleveProvider(eleveId)).value) {
        null => attente,
        final EnseignantDeLEleve e => _Trouve(
          trouve: e,
          adresseClasse: adresseClasse,
        ),
      };
}

class _Trouve extends StatelessWidget {
  const _Trouve({required this.trouve, this.adresseClasse});

  final EnseignantDeLEleve trouve;
  final String Function(String classe)? adresseClasse;

  @override
  Widget build(BuildContext context) {
    final PersonnePlacer p = trouve.enseignant;
    final DateTime? premier = trouve.premier;
    final String Function(String)? adresse = adresseClasse;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final String titre = p.feminin
        ? t.placer.femme.estSonEnseignant(nom: p.prenom, prenom: trouve.eleve)
        : t.placer.homme.estSonEnseignant(nom: p.prenom, prenom: trouve.eleve);
    return Column(
      key: const ValueKey<String>('placer-trouve'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: TexteSansCoupure(
            titre,
            style: palette.inkStrong.applyTo(
              textes.titleLarge ?? const TextStyle(),
            ),
          ),
        ),
        Ecart.vLg,
        AppCard(
          child: TetePersonne(
            personne: p,
            titre: premier == null || trouve.dejaCommence
                ? p.prenom
                : t.placer.famille.premier,
            ligne: premier == null || trouve.dejaCommence
                ? joursDe(trouve.chezVous)
                : dateEtHeureLisible(premier),
          ),
        ),
        if (phraseLangue(trouve.langue, seconde: trouve.seconde)
            case final String l) ...<Widget>[Ecart.vMd, PhrasePlacer(l)],
        Ecart.vXxl,
        SectionHeader(titre: t.placer.famille.semaine),
        Ecart.vMd,
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final (int i, HeureCours h)
                  in trouve.chezVous.indexed) ...<Widget>[
                if (i > 0) ...<Widget>[
                  Ecart.vMd,
                  const FiletCarte(),
                  Ecart.vMd,
                ],
                _Jour(
                  ici: h,
                  labas: trouve.chezEnseignant.elementAtOrNull(i),
                  nom: p.prenom,
                ),
              ],
              Ecart.vMd,
              TexteSansCoupure(
                villeEnTete(trouve.fuseau),
                style: texteDoux(context),
              ),
            ],
          ),
        ),
        if (adresse != null) ...<Widget>[
          Ecart.vXl,
          ActionPrincipale(
            key: const ValueKey<String>('placer-trouve-classe'),
            libelle: t.placer.moi.voirClasse,
            niveau: NiveauAction.secondaire,
            onPress: () => unawaited(context.push(adresse(trouve.classe))),
          ),
        ],
      ],
    );
  }
}

class _Jour extends StatelessWidget {
  const _Jour({required this.ici, required this.labas, required this.nom});

  final HeureCours ici;
  final HeureCours? labas;
  final String nom;

  @override
  Widget build(BuildContext context) {
    final HeureCours? l = labas;
    final bool autreHeure =
        l != null && (l.heure != ici.heure || l.minute != ici.minute);
    final String jour = majuscule(
      t.disponibilites.joursLongs[(ici.jour - 1) % 7],
    );
    return MergeSemantics(
      child: Row(
        children: <Widget>[
          Expanded(child: PhrasePlacer(jour, forte: true)),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              PhrasePlacer(heureDe(ici), forte: true),
              if (autreHeure)
                TexteSansCoupure(
                  t.placer.famille.chezEnseignant(heure: heureDe(l), nom: nom),
                  style: texteDoux(context),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
