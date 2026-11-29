// V1-NOMS-DOUBLES (directeur, 29/11/2026) : la question posee avant l'envoi
// quand un nom est ecrit deux fois ou quand le nom de famille est deja dans le
// prenom. Une phrase, deux choix et la carte « Autre » (`ChoiceCardGroup`,
// ADR-013) ; jamais de correction sans reponse. La detection et la suite sont
// dans `nom_a_verifier.dart` (meme regle que le serveur).

import 'package:flutter/material.dart';

import '../accessibilite/texte_sans_coupure.dart';
import '../i18n/isolat_bidi.dart';
import '../i18n/strings.g.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../widgets/choice_card_group.dart';
import 'nom_a_verifier.dart';

/// De qui parle la question : de la personne qui ecrit, ou d'un enfant.
enum SujetNom {
  /// « Votre nom ».
  soi,

  /// « Le nom de famille » d'un enfant.
  enfant,
}

/// La question d'un [ConstatNom]. [onReponse] rend la reponse a chaque
/// changement, ou `null` quand la carte « Autre » est choisie sans texte : la
/// page applique la reponse a son bouton d'action, pas a chaque frappe.
class QuestionNom extends StatelessWidget {
  /// Cree la question.
  const QuestionNom({
    required this.constat,
    required this.sujet,
    required this.onReponse,
    this.reponseManquante = false,
    super.key,
  });

  /// Cle de la phrase (tests).
  static const Key cleQuestion = Key('question-nom');

  /// Cle de la phrase « Choisissez une reponse » (tests).
  static const Key cleManquante = Key('question-nom-manquante');

  /// Cle du groupe de cartes (tests).
  static const Key cleChoix = Key('question-nom-choix');

  /// Le motif a decider.
  final ConstatNom constat;

  /// De qui on parle.
  final SujetNom sujet;

  /// Vrai quand la personne a voulu continuer sans repondre : la phrase le dit.
  final bool reponseManquante;

  /// La reponse en cours, ou `null`.
  final void Function(ReponseNom? reponse) onReponse;

  static const String _voulu = 'voulu';
  static const String _propose = 'propose';

  @override
  Widget build(BuildContext context) {
    final bool soi = sujet == SujetNom.soi;
    final n = t.nomsDoubles;
    final String nom = isolerSens(constat.mot);
    final String phrase;
    final OptionChoix garder;
    final OptionChoix corriger;
    switch (constat.motif) {
      case MotifNom.motRepeteDansNom:
        phrase = soi ? n.nomRepeteSoi(nom: nom) : n.nomRepeteEnfant(nom: nom);
        garder = OptionChoix(
          valeur: _voulu,
          libelle: soi ? n.ouiNomSoi : n.ouiNomEnfant,
          description: n.rienNeChange,
        );
        corriger = OptionChoix(
          valeur: _propose,
          libelle: n.corrigerNom(propose: isolerSens(constat.nomPropose)),
          description: n.corrigerNomDetail(
            propose: isolerSens(constat.nomPropose),
          ),
        );
      case MotifNom.nomDansPrenom:
        final String prenom = isolerSens(constat.prenomPropose);
        phrase = soi
            ? n.nomDansPrenomSoi(nom: nom, prenom: prenom)
            : n.nomDansPrenomEnfant(nom: nom, prenom: prenom);
        // Ici le premier choix est la correction, comme la phrase le demande.
        garder = OptionChoix(
          valeur: _propose,
          libelle: n.ouiPrenomSeul,
          description: n.ouiPrenomSeulDetail(
            propose: prenom,
            nom: isolerSens(constat.nomPropose),
          ),
        );
        corriger = OptionChoix(
          valeur: _voulu,
          libelle: soi ? n.nonPrenomCompletSoi : n.nonPrenomCompletEnfant,
          description: n.rienNeChange,
        );
      case MotifNom.motRepeteDansPrenom:
        final String prenom = isolerSens(constat.prenom);
        phrase = soi
            ? n.prenomRepeteSoi(prenom: prenom)
            : n.prenomRepeteEnfant(prenom: prenom);
        garder = OptionChoix(
          valeur: _voulu,
          libelle: soi ? n.ouiPrenomSoi : n.ouiPrenomEnfant,
          description: n.rienNeChange,
        );
        corriger = OptionChoix(
          valeur: _propose,
          libelle: n.corrigerPrenom(propose: isolerSens(constat.prenomPropose)),
          description: n.corrigerPrenomDetail(
            propose: isolerSens(constat.prenomPropose),
          ),
        );
    }
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TexteSansCoupure(
          phrase,
          key: cleQuestion,
          style: palette.inkStrong.applyTo(
            textes.titleMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vMd,
        ChoiceCardGroup(
          key: cleChoix,
          options: <OptionChoix>[garder, corriger],
          onChange: (ReponseChoix r) {
            final String? texte = r.saisieLibre;
            if (r.valeurs.contains(ChoiceCardGroup.valeurAutre) ||
                (texte != null && texte.isNotEmpty)) {
              onReponse(
                texte == null || texte.trim().isEmpty
                    ? null
                    : ReponseNom(ChoixNom.libre, texte: texte),
              );
              return;
            }
            if (r.valeurs.contains(_propose)) {
              onReponse(const ReponseNom(ChoixNom.propose));
            } else if (r.valeurs.contains(_voulu)) {
              onReponse(const ReponseNom(ChoixNom.voulu));
            } else {
              onReponse(null);
            }
          },
        ),
        if (reponseManquante) ...<Widget>[
          Ecart.vSm,
          TexteSansCoupure(
            n.reponseManquante,
            key: cleManquante,
            style: palette.inkAlert.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
      ],
    );
  }
}
