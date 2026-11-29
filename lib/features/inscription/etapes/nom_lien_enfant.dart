// V1-NOMS-DOUBLES (directeur, 29/11/2026) : « Assumer automatiquement que les
// enfants sont les fils du tuteur est une erreur. » Pour chaque enfant, la
// famille repond a deux questions, sans carte choisie d'avance : son nom de
// famille (« le meme nom que vous » ou un autre) et le lien du titulaire avec
// lui. Le nom ne part pas tant que la famille n'a pas choisi.

import 'package:flutter/material.dart';

import '../../../core/accessibilite/texte_sans_coupure.dart';
import '../../../core/i18n/isolat_bidi.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/identite/lien_titulaire.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/champ_etiquete.dart';
import '../../../core/widgets/choice_card_group.dart';

/// Les deux questions d'un enfant : son nom de famille, puis le lien.
class NomLienEnfant extends StatelessWidget {
  /// Cree le bloc.
  const NomLienEnfant({
    required this.rang,
    required this.prenom,
    required this.nomTitulaire,
    required this.choixNom,
    required this.onChoixNom,
    required this.controleurNom,
    required this.onNomChange,
    required this.lien,
    required this.precision,
    required this.onLien,
    required this.nomManquant,
    required this.lienManquant,
    this.erreurNom,
    super.key,
  });

  /// Le rang de l'enfant (cles des tests).
  final int rang;

  /// Le prenom de l'enfant.
  final String prenom;

  /// Le nom du titulaire, tel qu'il le tape (pour la carte « le meme nom »).
  final String nomTitulaire;

  /// Le choix du nom, ou `null` : aucune carte n'est choisie d'avance.
  final ChoixNomEnfant? choixNom;

  /// Le choix change.
  final void Function(ChoixNomEnfant choix) onChoixNom;

  /// Le champ de l'autre nom.
  final TextEditingController controleurNom;

  /// Le texte de l'autre nom change.
  final void Function(String) onNomChange;

  /// Le lien choisi, ou `null`.
  final LienTitulaire? lien;

  /// Le lien ecrit quand [lien] vaut [LienTitulaire.autre].
  final String precision;

  /// Le lien (et sa precision) change.
  final void Function(LienTitulaire? lien, String precision) onLien;

  /// Vrai quand la famille a voulu continuer sans choisir le nom.
  final bool nomManquant;

  /// Vrai quand la famille a voulu continuer sans choisir le lien.
  final bool lienManquant;

  /// L'erreur du champ de l'autre nom (vide, ecriture refusee).
  final String? erreurNom;

  /// La cle du groupe de cartes du nom (tests).
  static Key cleNom(int rang) => Key('enfant-nom-$rang');

  /// La cle du groupe de cartes du lien (tests).
  static Key cleLien(int rang) => Key('enfant-lien-$rang');

  /// La cle du champ de l'autre nom (tests).
  static Key cleChampNom(int rang) => Key('enfant-nom-champ-$rang');

  @override
  Widget build(BuildContext context) {
    final n = t.nomsDoubles;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final String qui = isolerSens(prenom);
    final String nomAffiche = nomTitulaire.trim().isEmpty
        ? ''
        : isolerSens(nomTitulaire.trim());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TexteSansCoupure(
          n.questionNom(prenom: qui),
          style: palette.inkStrong.applyTo(
            textes.titleMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vMd,
        ChoiceCardGroup(
          key: cleNom(rang),
          autoriserSaisieLibre: false,
          valeurInitiale: choixNom == null
              ? null
              : ReponseChoix(valeurs: <String>{choixNom!.name}),
          options: <OptionChoix>[
            OptionChoix(
              valeur: ChoixNomEnfant.meme.name,
              libelle: n.memeNom(nom: nomAffiche),
              description: n.memeNomDetail,
            ),
            OptionChoix(
              valeur: ChoixNomEnfant.autre.name,
              libelle: n.autreNom,
              description: n.autreNomDetail,
            ),
          ],
          onChange: (ReponseChoix r) {
            for (final ChoixNomEnfant c in ChoixNomEnfant.values) {
              if (r.valeurs.contains(c.name)) {
                onChoixNom(c);
                return;
              }
            }
          },
        ),
        if (choixNom == ChoixNomEnfant.autre) ...<Widget>[
          Ecart.vMd,
          ChampEtiquete(
            libelle: n.champNom(prenom: qui),
            obligatoire: true,
            cleChamp: cleChampNom(rang),
            controller: controleurNom,
            onChanged: onNomChange,
            textCapitalization: TextCapitalization.words,
            actionClavier: TextInputAction.next,
            erreur: erreurNom,
          ),
        ],
        if (nomManquant && choixNom == null) ...<Widget>[
          Ecart.vSm,
          TexteSansCoupure(
            n.nomAChoisir(prenom: qui),
            style: palette.inkAlert.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
        Ecart.vXl,
        TexteSansCoupure(
          n.questionLien(prenom: qui),
          style: palette.inkStrong.applyTo(
            textes.titleMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vSm,
        TexteSansCoupure(
          n.lienAide,
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vMd,
        ChoiceCardGroup(
          key: cleLien(rang),
          compacte: true,
          valeurInitiale: lien == null
              ? null
              : lien == LienTitulaire.autre
              ? ReponseChoix(
                  valeurs: const <String>{ChoiceCardGroup.valeurAutre},
                  saisieLibre: precision,
                )
              : ReponseChoix(valeurs: <String>{lien!.name}),
          options: <OptionChoix>[
            OptionChoix(
              valeur: LienTitulaire.parent.name,
              libelle: n.lienParent,
            ),
            OptionChoix(
              valeur: LienTitulaire.grandParent.name,
              libelle: n.lienGrandParent,
            ),
            OptionChoix(
              valeur: LienTitulaire.oncleTante.name,
              libelle: n.lienOncleTante,
            ),
            OptionChoix(
              valeur: LienTitulaire.frereSoeur.name,
              libelle: n.lienFrereSoeur,
            ),
          ],
          onChange: (ReponseChoix r) {
            if (r.valeurs.contains(ChoiceCardGroup.valeurAutre)) {
              onLien(LienTitulaire.autre, r.saisieLibre ?? '');
              return;
            }
            for (final LienTitulaire l in LienTitulaire.values) {
              if (l != LienTitulaire.autre && r.valeurs.contains(l.name)) {
                onLien(l, '');
                return;
              }
            }
            onLien(null, '');
          },
        ),
        if (lienManquant &&
            (lien == null ||
                (lien == LienTitulaire.autre &&
                    precision.trim().isEmpty))) ...<Widget>[
          Ecart.vSm,
          TexteSansCoupure(
            n.lienAChoisir(prenom: qui),
            style: palette.inkAlert.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
      ],
    );
  }
}
