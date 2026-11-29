// GESTION-ELEVES, V1-E-EQUIPE : la liste des capacites, classee par rubrique.
// Le cœur de la page : une carte par rubrique (cartes detachees, 16 entre
// deux), une ligne par capacite avec son titre, ce qu'elle permet, sa valeur par
// defaut et qui a decide autrement. Une capacite « bientot » ou reservee au
// super administrateur n'a pas de case : elle porte une pastille qui le dit
// (une case qui ne peut pas aboutir n'est pas rendue). Ecran partage par la
// page d'un collaborateur et par la feuille d'invitation.
library;

import 'package:flutter/material.dart';

import '../../core/gestion_eleves/modeles_equipe_direction.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/case_a_cocher.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/status_pill.dart';
import 'libelles_equipe_direction.dart';

/// La liste des capacites d'un collaborateur, ou celles d'une invitation.
class ListeCapacites extends StatelessWidget {
  /// Cree la liste.
  const ListeCapacites({
    required this.catalogue,
    required this.valeurs,
    required this.onChange,
    super.key,
    this.collaborateur,
    this.modifiable = true,
    this.cles = true,
  });

  /// Le catalogue, deja classe par rubrique.
  final List<RubriqueCapacites> catalogue;

  /// La valeur voulue de chaque code (ce que la personne verrait une fois
  /// enregistre).
  final Map<String, bool> valeurs;

  /// Une case change.
  final void Function(String code, bool valeur) onChange;

  /// Le collaborateur dont on montre les decisions passees ; nul pour une
  /// invitation (seule la valeur par defaut se dit).
  final Collaborateur? collaborateur;

  /// Faux : lecture seule, aucune case.
  final bool modifiable;

  /// Vrai : chaque ligne porte une cle `capacite-<code>` (tests).
  final bool cles;

  String _etat(CapaciteCatalogue c, {required bool modifiee}) {
    final r = t.ge.equipe.collaborateur.capacites;
    final CapaciteEffective? v = collaborateur?.valeur(c.code);
    final List<String> morceaux = <String>[];
    switch (v?.source ?? SourceCapacite.defaut) {
      case SourceCapacite.defaut:
        // La valeur par defaut se dit une fois, juste apres.
        break;
      case SourceCapacite.accordee:
        morceaux.add(
          v?.le == null || v!.decidePar.isEmpty
              ? r.sourceDonneeSansDate
              : r.sourceDonnee(par: v.decidePar, date: dateCourte(v.le!)),
        );
      case SourceCapacite.retiree:
        morceaux.add(
          v?.le == null || v!.decidePar.isEmpty
              ? r.sourceRetireeSansDate
              : r.sourceRetiree(par: v.decidePar, date: dateCourte(v.le!)),
        );
    }
    morceaux.add(c.defaut ? r.defautOui : r.defautNon);
    if (modifiee) morceaux.add(r.modifiee);
    return morceaux.join(' · ');
  }

  Widget? _controle(CapaciteCatalogue c, bool valeur) {
    final r = t.ge.equipe.collaborateur.capacites;
    if (!c.disponible) {
      return StatusPill(libelle: r.bientot, ton: TonEtat.neutre);
    }
    if (!c.delegable) {
      return StatusPill(libelle: r.reservee, ton: TonEtat.neutre);
    }
    if (!modifiable) {
      return StatusPill(
        libelle: valeur ? r.oui : r.non,
        ton: valeur ? TonEtat.succes : TonEtat.neutre,
      );
    }
    return CaseACocher(
      valeur: valeur,
      libelle: titreCapacite(c.code),
      onChange: (bool v) => onChange(c.code, v),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<RubriqueCapacites> rubriques = <RubriqueCapacites>[...catalogue]
      ..sort(
        (RubriqueCapacites a, RubriqueCapacites b) =>
            a.ordre.compareTo(b.ordre),
      );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < rubriques.length; i++) ...<Widget>[
          if (i > 0) Ecart.vXl,
          SectionHeader(
            titre: libelleRubrique(rubriques[i].rubrique),
            compteur: rubriques[i].capacites
                .where((CapaciteCatalogue c) => valeurs[c.code] ?? false)
                .length,
          ),
          Ecart.vMd,
          CarteLignes(
            lignes: <Widget>[
              for (final CapaciteCatalogue c in rubriques[i].capacites)
                SettingRow(
                  key: cles ? ValueKey<String>('capacite-${c.code}') : null,
                  title: titreCapacite(c.code),
                  description:
                      '${aideCapacite(c.code)}\n'
                      '${_etat(c, modifiee: _modifiee(c))}',
                  controle: _controle(c, valeurs[c.code] ?? false),
                ),
            ],
          ),
        ],
      ],
    );
  }

  bool _modifiee(CapaciteCatalogue c) {
    final bool? initiale = collaborateur?.valeur(c.code)?.effective;
    if (initiale == null) return false;
    return (valeurs[c.code] ?? false) != initiale;
  }
}
