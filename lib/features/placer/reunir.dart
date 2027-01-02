/// « Ils pourraient etre ensemble » : les eleves et les petites classes que le
/// moteur verrait bien dans une meme classe, et le geste qui les reunit. Si
/// l'heure change pour une famille, elle repond d'abord : rien ne bouge avant.
library;

import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/placer/modele_placer.dart';
import '../../core/placer/modele_reunir.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/carte_groupee.dart' show FiletCarte;
import '../../core/widgets/section_header.dart';
import 'composants_placer.dart';
import 'phrases_placer.dart';

/// Qui reunir, puis ce qui attend une famille ; rien quand il n'y a rien.
class SectionReunir extends StatelessWidget {
  const SectionReunir({
    required this.reunions,
    required this.enCours,
    required this.onReunir,
    required this.onRetirer,
    super.key,
  });

  final Reunions reunions;

  /// Le geste qui attend le serveur, ou `null` : un seul a la fois.
  final String? enCours;
  final ValueChanged<ReunionPossible> onReunir;
  final ValueChanged<ReunionDemandee> onRetirer;

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey<String>('placer-reunir'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      SectionHeader(titre: t.placer.reunir.titre),
      Ecart.vLg,
      EnColonnes(
        largeurCarte: 340,
        enfants: <Widget>[
          for (final ReunionPossible r in reunions.possibles) _possible(r),
          for (final ReunionDemandee r in reunions.enCours)
            _demandee(context, r),
          for (final ReunionDemandee r in reunions.refusees)
            AppCard(
              key: ValueKey<String>('placer-reunion-refusee-${r.id}'),
              child: TetePersonnes(
                personnes: r.classe.eleves,
                titre: t.placer.reunir.refusee(noms: nomsDe(r.classe.eleves)),
                prenoms: false,
              ),
            ),
        ],
      ),
    ],
  );

  Widget _possible(ReunionPossible r) => AppCard(
    key: ValueKey<String>('placer-reunir-${r.cible.id}'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TetePersonnes(
          personnes: r.personnes,
          titre: t.placer.reunir.noms(noms: nomsDe(r.personnes)),
          prenoms: false,
        ),
        Ecart.vLg,
        const FiletCarte(),
        Ecart.vLg,
        PhrasePlacer(
          t.placer.reunir.ensemble(
            heures: joursEtHeuresDansPhrase(r.cible.academie),
            ville: villeEnTete(reunions.fuseau),
          ),
          forte: true,
        ),
        PhrasePlacer(switch (r.cible.enseignant) {
          null => t.placer.existante.sans,
          final PersonnePlacer e => t.placer.existante.avec(nom: e.nomComplet),
        }),
        if (phraseLangue(r.langue, seconde: r.seconde, plusieurs: true)
            case final String l)
          PhrasePlacer(l, forte: r.seconde),
        for (final VenantReunir v in r.venants) ...<Widget>[
          Ecart.vMd,
          PhrasePlacer(
            v.memesHeures
                ? t.placer.reunir.memeHeure(noms: nomsDe(v.personnes))
                : v.personnes.length == 1
                ? t.placer.reunir.autreHeure(
                    noms: nomsDe(v.personnes),
                    heures: joursEtHeuresDansPhrase(v.academie),
                  )
                : t.placer.reunir.autresHeures(
                    noms: nomsDe(v.personnes),
                    heures: joursEtHeuresDansPhrase(v.academie),
                  ),
          ),
        ],
        Ecart.vLg,
        ActionPrincipale(
          key: ValueKey<String>('placer-reunir-action-${r.cible.id}'),
          libelle: r.venants.every((VenantReunir v) => v.memesHeures)
              ? t.placer.reunir.action
              : t.placer.reunir.demander,
          niveau: NiveauAction.secondaire,
          enCours: enCours == 'reunir-${r.cible.id}',
          onPress: enCours == null ? () => onReunir(r) : null,
        ),
      ],
    ),
  );

  Widget _demandee(BuildContext context, ReunionDemandee r) {
    final List<PersonnePlacer> eleves = r.classe.eleves;
    final String cible = nomsDe(r.cible.eleves);
    return AppCard(
      key: ValueKey<String>('placer-reunion-${r.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TetePersonnes(
            personnes: <PersonnePlacer>[...eleves, ...r.cible.eleves],
            titre: eleves.length == 1
                ? t.placer.reunir.enCours(noms: nomsDe(eleves), cible: cible)
                : t.placer.reunir.enCoursTous(
                    noms: nomsDe(eleves),
                    cible: cible,
                  ),
            prenoms: false,
          ),
          Ecart.vMd,
          PhrasePlacer(t.placer.reunir.attend(noms: nomsDe(r.attendent))),
          if (r.ontDitOui.isNotEmpty)
            PhrasePlacer(
              t.placer.reunir.oui(noms: nomsDe(r.ontDitOui)),
              encre: AppPalette.of(context).inkSuccess,
            ),
          Ecart.vLg,
          ActionPrincipale(
            key: ValueKey<String>('placer-reunion-retirer-${r.id}'),
            libelle: t.placer.reunir.retirer,
            niveau: NiveauAction.tertiaire,
            enCours: enCours == 'retirer-reunion-${r.id}',
            onPress: enCours == null ? () => onRetirer(r) : null,
          ),
        ],
      ),
    );
  }
}
