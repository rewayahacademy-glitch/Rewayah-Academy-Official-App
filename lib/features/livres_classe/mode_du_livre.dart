import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/theme/app_contour.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bouton_deplier.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/filter_pill.dart';
import 'libelles_livre_classe.dart';
import 'signe_age.dart';

/// Pour qui le livre est montre, toujours visible en haut : le petit signe de
/// l'age, et son nom (directeur, 24/12/2026 : « On doit savoir le mode activé…
/// ça doit être visible en haut »). Un appui ouvre le choix ([BandeDuMode]), un
/// autre le ferme.
class BoutonDuMode extends StatelessWidget {
  /// Cree le bouton.
  const BoutonDuMode({
    required this.livre,
    required this.reglage,
    required this.ouvert,
    required this.onPress,
    super.key,
  });

  /// Le livre.
  final LivreClasse livre;

  /// Le mode montre.
  final ReglageLivre reglage;

  /// Vrai quand le choix est ouvert.
  final bool ouvert;

  /// Ouvre ou ferme le choix.
  final VoidCallback onPress;

  /// Le signe au-dessus de son nom, sur un telephone : les deux tiennent dans la
  /// hauteur d'un bouton.
  static const double _signeSousUnNom = AppSpacing.xxl + AppSpacing.xs;

  /// Sur un telephone plus etroit, ou en texte plus grand, le nom prendrait la
  /// place du titre du livre.
  static const double _largeurPourLeNom = 360;
  static const double _texteAgrandiAuTelephone = 1.15;

  @override
  Widget build(BuildContext context) {
    // A cote du signe quand l'ecran est large, dessous sur un telephone. En tres
    // grand texte, le titre du livre garde la place : le signe reste, et le nom
    // est lu.
    final bool large = AppGabarit.de(context).estLarge;
    final double texte = MediaQuery.textScalerOf(context).scale(1);
    final bool nomme = large
        ? texte <= AppContour.seuilTexteAgrandi
        : texte <= _texteAgrandiAuTelephone &&
              MediaQuery.sizeOf(context).width >= _largeurPourLeNom;
    return BoutonDeplier(
      signe: SigneDeLAge(
        age: reglage.age,
        femme: reglage.femme,
        diametre: large ? AppSpacing.xxxl : _signeSousUnNom,
      ),
      nom: nomme ? nomDeLaTaille(reglage.age) : null,
      libelle: t.livresClasse.modeActuel(
        quoi: livre.dessine
            ? t.livresClasse.tailleEtDessins
            : t.livresClasse.tailleDesMots,
        choix: nomDuMode(livre, reglage),
      ),
      ouvert: ouvert,
      empile: !large,
      onPress: onPress,
    );
  }
}

/// Le choix du mode, ouvert sous l'en-tete : l'age, et pour un livre dessine les
/// dessins et la lecture. **Aucun voile, aucune feuille** : la page reste juste
/// dessous, et change au meme endroit a chaque appui (directeur, 24/12/2026 :
/// « quand tu cliques entre les différents types d'affichage, rien ne change sur
/// l'écran »).
class BandeDuMode extends StatelessWidget {
  /// Cree la bande.
  const BandeDuMode({
    required this.livre,
    required this.reglage,
    required this.onChange,
    super.key,
  });

  /// Le livre.
  final LivreClasse livre;

  /// Le mode choisi.
  final ReglageLivre reglage;

  /// Appele a chaque choix.
  final ValueChanged<ReglageLivre> onChange;

  /// La cle du choix de l'age.
  static const Key agesKey = ValueKey<String>('livre-classe-mode-ages');

  /// La cle du choix des dessins.
  static const Key dessinsKey = ValueKey<String>('livre-classe-mode-dessins');

  /// La cle de « Lecture et sens ».
  static const Key lectureKey = ValueKey<String>('livre-classe-mode-lecture');

  /// La largeur du choix de l'age, puis de celui des dessins : les trois choix
  /// d'un livre dessine tiennent sur une ligne des une tablette debout, sur deux
  /// au telephone.
  static const double _largeurAges = AppSpacing.respiration * 5;
  static const double _largeurDessins = AppSpacing.respiration * 2;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.only(
      start: AppGabarit.de(context).gouttiere,
      end: AppGabarit.de(context).gouttiere,
      bottom: AppSpacing.md,
    ),
    // Choix de formulaire, pas un filtre : trois reglages du livre ouvert.
    child: Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.sm,
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _largeurAges),
          child: ChoixDeLAge(
            key: agesKey,
            reglage: reglage,
            onChange: onChange,
          ),
        ),
        if (livre.dessine) ...<Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _largeurDessins),
            child: ChoixDeLaPersonne(
              key: dessinsKey,
              reglage: reglage,
              onChange: onChange,
              sansMots: true,
            ),
          ),
          if (proposeLectureEtSens(reglage))
            FilterPill(
              key: lectureKey,
              libelle: t.livresClasse.lectureEtSens,
              retenue: reglage.lecture,
              onPress: () => onChange(reglage.avec(lecture: !reglage.lecture)),
            ),
        ],
      ],
    ),
  );
}

/// Les trois ages, chacun avec son signe.
class ChoixDeLAge extends StatelessWidget {
  /// Cree le choix.
  const ChoixDeLAge({required this.reglage, required this.onChange, super.key});

  /// Le mode choisi.
  final ReglageLivre reglage;

  /// Appele au choix.
  final ValueChanged<ReglageLivre> onChange;

  @override
  Widget build(BuildContext context) => Semantics(
    label: t.livresClasse.tailleDesMots,
    container: true,
    explicitChildNodes: true,
    child: ControleSegmente<AgeLivre>(
      rectangle: true,
      segments: <Segment<AgeLivre>>[
        for (final AgeLivre a in AgeLivre.values)
          Segment<AgeLivre>(
            valeur: a,
            libelle: nomDeLaTaille(a),
            apercu: SigneDeLAge(
              age: a,
              femme: reglage.femme,
              diametre: AppSpacing.section,
            ),
          ),
      ],
      valeur: reglage.age,
      onChange: (AgeLivre a) => onChange(reglage.avec(age: a)),
    ),
  );
}

/// Un garcon ou une fille, un homme ou une femme : les dessins du livre.
class ChoixDeLaPersonne extends StatelessWidget {
  /// Cree le choix.
  const ChoixDeLaPersonne({
    required this.reglage,
    required this.onChange,
    super.key,
    this.sansMots = false,
    this.aChoisir = false,
  });

  /// Le mode choisi.
  final ReglageLivre reglage;

  /// Appele au choix.
  final ValueChanged<ReglageLivre> onChange;

  /// Vrai pour montrer les deux personnes sans leur nom : il reste lu par le
  /// lecteur d'ecran, et dit au survol.
  final bool sansMots;

  /// Vrai tant que personne n'a choisi : rien n'est coche d'avance, un garcon
  /// qui touche « Un garçon » a repondu.
  final bool aChoisir;

  @override
  Widget build(BuildContext context) => Semantics(
    label: t.livresClasse.dessins,
    container: true,
    explicitChildNodes: true,
    child: ControleSegmente<bool?>(
      rectangle: true,
      iconesSeules: sansMots,
      segments: <Segment<bool?>>[
        for (final bool femme in const <bool>[false, true])
          Segment<bool?>(
            valeur: femme,
            libelle: nomDeLaPersonne(reglage.avec(femme: femme)),
            apercu: SigneDeLAge(
              age: reglage.age,
              femme: femme,
              diametre: sansMots ? AppSpacing.xxxl : AppSpacing.titreEcran,
            ),
          ),
      ],
      valeur: aChoisir ? null : reglage.femme,
      onChange: (bool? femme) => onChange(reglage.avec(femme: femme)),
    ),
  );
}
