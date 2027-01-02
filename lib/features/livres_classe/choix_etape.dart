import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/lettres_du_jeu.dart';
import '../../core/livres_classe/partie_lettres.dart' show sansVoyelle;
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/pressable.dart';
import 'bouton_du_son.dart';
import 'histoire_points.dart' show nomDe;
import 'plan_points.dart';

/// Ce qui suit un niveau du jeu des lettres, pour qui joue pour soi : le niveau
/// d'apres, ou la carte des niveaux (`jeu_des_lettres_page.dart`).
@immutable
class SuiteDuJeu {
  /// Cree la suite du niveau [etape] d'une lecon.
  const SuiteDuJeu({
    required this.etape,
    required this.nom,
    required this.onFini,
    required this.onNiveaux,
    this.onSuivant,
    this.aRevoir = const <String>[],
  });

  /// L'etape de la lecon.
  final int etape;

  /// « Niveau 12 ».
  final String nom;

  /// Les lettres qui avaient demande de l'aide.
  final List<String> aRevoir;

  /// Le niveau est fini, avec les lettres a revoir.
  final ValueChanged<List<String>> onFini;

  /// Ouvre le niveau d'apres ; `null` au dernier.
  final VoidCallback? onSuivant;

  /// Montre les niveaux.
  final VoidCallback onNiveaux;
}

/// Ou l'on en est dans les lettres, et le moyen d'aller ailleurs : un jeu garde
/// sa place, l'eleve passe d'une etape a l'autre, l'enseignant ouvre celle qu'il
/// veut (directeur, 02/01/2027).
@immutable
class EtapeDuJeu {
  /// Cree l'etape [rang] du jeu de [lecon].
  const EtapeDuJeu({
    required this.lecon,
    required this.rang,
    this.aRevoir = const <String>[],
    this.onChoisir,
    this.onFin,
    this.suite,
  });

  /// Le jeu a des niveaux : ce qui suit celui-ci ; `null` en seance.
  final SuiteDuJeu? suite;

  /// Le code de la lecon.
  final String lecon;

  /// L'etape, depuis zero.
  final int rang;

  /// Les lettres qui avaient demande de l'aide la fois d'avant.
  final List<String> aRevoir;

  /// Ouvre une autre etape ; absent chez qui regarde.
  final ValueChanged<int>? onChoisir;

  /// La partie est finie, avec les lettres a revoir.
  final ValueChanged<List<String>>? onFin;

  /// Les lettres de l'etape [i].
  String lettresDe(int i) => etapesDuJeu(lecon)[i];

  /// L'etape d'apres ; `null` a la derniere.
  int? get suivante => rang + 1 < etapesDuJeu(lecon).length ? rang + 1 : null;
}

/// Les lettres d'une etape, ecartees ; un signe ou un mot, tel quel.
String _lettres(String etape) => etape.isEmpty
    ? t.livresClasse.jeuLettres.toutesLesLettres
    : _unMot(etape)
    ? etape
    : etape.split('').join(' ');

bool _unMot(String etape) => sansVoyelle(etape) != etape;

/// Les boutons de la fin d'une partie, les memes dans les trois jeux (directeur,
/// 02/01/2027 : « s'il n'y a rien a refaire, on te propose de passer
/// automatiquement ou bien de reprendre »). Ce qui reste a renforcer met
/// « Rejouer » en premier ; [compte] : les secondes avant la suite.
List<ActionPrincipale> boutonsDeFin({
  required PlanPoints plan,
  required EtapeDuJeu? etape,
  required VoidCallback onRejouer,
  required bool aRenforcer,
  required int? compte,
  required String libelleSuivant,
  VoidCallback? onFermer,
}) {
  ActionPrincipale bouton(
    Key cle,
    String libelle,
    VoidCallback onPress, {
    required bool premier,
  }) => ActionPrincipale(
    key: cle,
    libelle: libelle,
    niveau: premier ? NiveauAction.principale : NiveauAction.secondaire,
    pilule: true,
    pleineLargeur: plan.boutonsEnColonne,
    margeHorizontaleReduite: plan.boutonsEnColonne,
    onPress: onPress,
  );
  final SuiteDuJeu? suite = etape?.suite;
  final int? apres = etape?.suivante;
  final VoidCallback? suivant = suite != null
      ? suite.onSuivant ?? suite.onNiveaux
      : apres == null
      ? null
      : () => etape?.onChoisir?.call(apres);
  final bool refaire = suivant == null || (suite != null && aRenforcer);
  final ActionPrincipale rejouer = bouton(
    cleRejouer,
    t.livresClasse.jeuPoints.rejouer,
    onRejouer,
    premier: refaire,
  );
  final ActionPrincipale? continuer = suivant == null
      ? null
      : bouton(
          cleSuivante,
          suite == null
              ? libelleSuivant
              : suite.onSuivant == null
              ? t.livresClasse.niveaux.voir
              : compte == null
              ? t.commun.continuer
              : t.livresClasse.niveaux.continuerDans(secondes: compte),
          suivant,
          premier: !refaire,
        );
  return <ActionPrincipale>[
    if (!refaire) ?continuer,
    rejouer,
    if (refaire) ?continuer,
    // Deux boutons tiennent entre Khadija et Bilal ; le retour est en haut.
    if (onFermer != null && continuer == null)
      bouton(
        cleFermer,
        t.livresClasse.jeuPoints.fermer,
        onFermer,
        premier: false,
      ),
  ];
}

/// La cle de « Continuer », a la fin.
const Key cleSuivante = ValueKey<String>('jeu-lettres-suivante');

/// La cle de « Rejouer », dans tous les jeux.
const Key cleRejouer = ValueKey<String>('jeu-rejouer');

/// La cle de « Revenir au livre », a la fin.
const Key cleFermer = ValueKey<String>('jeu-points-fermer');

/// Un niveau su sans aide mene au suivant tout seul : les secondes se voient sur
/// le bouton, et toucher l'ecran les arrete. Avec un lecteur d'ecran, rien ne
/// part tout seul.
mixin Enchainement<T extends StatefulWidget> on State<T> {
  Timer? _secondes;

  /// Les secondes qui restent ; `null` : rien ne part tout seul.
  int? compte;

  /// Commence a compter avant la suite de [etape], si elle en a une.
  void enchainer(EtapeDuJeu? etape) {
    final VoidCallback? suivant = etape?.suite?.onSuivant;
    if (suivant == null || MediaQuery.accessibleNavigationOf(context)) return;
    _secondes?.cancel();
    setState(() => compte = AppMouvement.jeuEnchaine.inSeconds);
    _secondes = Timer.periodic(const Duration(seconds: 1), (Timer horloge) {
      final int reste = (compte ?? 1) - 1;
      if (reste > 0) return setState(() => compte = reste);
      horloge.cancel();
      suivant();
    });
  }

  /// La personne a touche l'ecran : elle choisit.
  void resterIci() {
    _secondes?.cancel();
    if (compte != null) setState(() => compte = null);
  }

  @override
  void dispose() {
    _secondes?.cancel();
    super.dispose();
  }
}

/// Les lettres de l'etape, en haut, a cote de « Couper le son » : un toucher
/// montre toutes les etapes.
class BoutonEtape extends StatelessWidget {
  /// Cree le bouton.
  const BoutonEtape({required this.etape, required this.plan, super.key});

  /// La cle du bouton.
  static const Key cle = ValueKey<String>('jeu-etape');

  /// La cle du choix de rang [i], dans la feuille.
  static Key cleEtape(int i) => ValueKey<String>('jeu-etape-$i');

  /// La place qu'il prend dans la barre, son ecart compris.
  static const double place = 104;

  /// L'etape.
  final EtapeDuJeu etape;

  /// Le plan de l'ecran.
  final PlanPoints plan;

  Future<void> _ouvrir(BuildContext context) async {
    final int? choisie = await AppBottomSheet.ouvrir<int>(
      context,
      titre: t.livresClasse.jeuLettres.choisirEtape,
      constructeur: (BuildContext feuille) => _Etapes(etape: etape),
    );
    if (choisie != null && choisie != etape.rang) {
      etape.onChoisir?.call(choisie);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette couleurs = AppPalette.of(context);
    final List<String> etapes = etapesDuJeu(etape.lecon);
    final String lettres = etapes[etape.rang];
    return PositionedDirectional(
      end: BoutonDuSon.place,
      top: 0,
      height: plan.barre,
      width: place - AppSpacing.sm,
      child: Center(
        child: Pressable(
          key: cle,
          onPress: () => _ouvrir(context),
          libelleSemantique:
              '${t.livresClasse.jeuLettres.choisirEtape}. '
              '${t.livresClasse.jeuLettres.etape(rang: etape.rang + 1)}',
          arrondiFocus: AppRadius.arrondiFull,
          child: ExcludeSemantics(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: couleurs.surfaceOverlay.background,
                borderRadius: AppRadius.arrondiFull,
                border: Border.fromBorderSide(
                  couleurs.borderHairline.asBorderSide(),
                ),
              ),
              child: SizedBox(
                height: AppTouchTarget.standard,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _Lettres(
                            // Huit lettres ne se liraient pas ici : la premiere et
                            // la derniere.
                            texte: lettres.length > 4 && !_unMot(lettres)
                                ? '${lettres[0]} … ${lettres[lettres.length - 1]}'
                                : _lettres(lettres),
                            arabe: lettres.isNotEmpty,
                            taille: 20,
                            couleur: couleurs.surfaceOverlay.onBackground,
                          ),
                        ),
                      ),
                      Ecart.hXs,
                      Icon(
                        AppIcons.deplier.repos,
                        size: AppSpacing.lg,
                        color: couleurs.surfaceOverlay.onBackground,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Toutes les etapes, l'une sous l'autre.
class _Etapes extends StatelessWidget {
  const _Etapes({required this.etape});

  final EtapeDuJeu etape;

  @override
  Widget build(BuildContext context) {
    final AppPalette couleurs = AppPalette.of(context);
    if (etapesDuJeu(etape.lecon).first.length == 1) return _alphabet(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final (int i, String e) in etapesDuJeu(etape.lecon).indexed)
          Pressable(
            key: BoutonEtape.cleEtape(i),
            onPress: () => Navigator.of(context).pop(i),
            libelleSemantique:
                '${t.livresClasse.jeuLettres.etape(rang: i + 1)}, '
                '${_lettres(e)}',
            arrondiFocus: AppRadius.arrondiMd,
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: i == etape.rang
                        ? couleurs.surfaceActionDouce.background
                        : null,
                    borderRadius: AppRadius.arrondiMd,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: AppTouchTarget.standard,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      child: Row(
                        children: <Widget>[
                          Text(
                            t.livresClasse.jeuLettres.etape(rang: i + 1),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          Ecart.hMd,
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: _Lettres(
                                  texte: _lettres(e),
                                  arabe: e.isNotEmpty,
                                  taille: 26,
                                  couleur: couleurs.surfaceCanvas.onBackground,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Les vingt-huit lettres, quatre par ligne comme dans le livre ; au bout de
  /// la ligne, les quatre ensemble ; en bas, tout l'alphabet.
  Widget _alphabet(BuildContext context) {
    final List<String> etapes = etapesDuJeu(etape.lecon);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int ligne = 0; ligne < etapes.length - 1; ligne += 5)
          Row(
            textDirection: TextDirection.rtl,
            children: <Widget>[
              for (int i = ligne; i < ligne + 4; i++)
                Expanded(
                  child: _Case(
                    etape: etape,
                    rang: i,
                    libelle: nomDe(etapes[i]),
                    enfant: (Color c) => _Lettres(
                      texte: etapes[i],
                      arabe: true,
                      taille: 32,
                      couleur: c,
                    ),
                  ),
                ),
              Expanded(
                child: _Case(
                  etape: etape,
                  rang: ligne + 4,
                  libelle:
                      '${t.livresClasse.uneLettre.ecouterLigne} : '
                      '${etapes[ligne + 4].split('').map(nomDe).join(', ')}',
                  enfant: (Color c) => Icon(AppIcons.audio.repos, color: c),
                ),
              ),
            ],
          ),
        _Case(
          etape: etape,
          rang: etapes.length - 1,
          libelle: _lettres(''),
          enfant: (Color c) => _Lettres(
            texte: _lettres(''),
            arabe: false,
            taille: 24,
            couleur: c,
          ),
        ),
      ],
    );
  }
}

/// Une lettre, ou les quatre ensemble, dans l'alphabet.
class _Case extends StatelessWidget {
  const _Case({
    required this.etape,
    required this.rang,
    required this.libelle,
    required this.enfant,
  });

  final EtapeDuJeu etape;
  final int rang;
  final String libelle;
  final Widget Function(Color encre) enfant;
  @override
  Widget build(BuildContext context) {
    final AppPalette couleurs = AppPalette.of(context);
    final bool ici = rang == etape.rang;
    final AppColorPair paire = ici
        ? couleurs.surfaceActionDouce
        : couleurs.surfaceCanvas;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xs / 2),
      child: Pressable(
        key: BoutonEtape.cleEtape(rang),
        onPress: () => Navigator.of(context).pop(rang),
        libelleSemantique: libelle,
        arrondiFocus: AppRadius.arrondiMd,
        child: ExcludeSemantics(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: paire.background,
              borderRadius: AppRadius.arrondiMd,
              border: Border.fromBorderSide(
                couleurs.borderHairline.asBorderSide(),
              ),
            ),
            child: SizedBox(
              height: AppTouchTarget.standard + AppSpacing.sm,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xs / 2),
                child: SizedBox.expand(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: enfant(couleurs.surfaceCanvas.onBackground),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Lettres extends StatelessWidget {
  const _Lettres({
    required this.texte,
    required this.arabe,
    required this.taille,
    required this.couleur,
  });

  final String texte;
  final bool arabe;
  final double taille;
  final Color couleur;

  @override
  Widget build(BuildContext context) => Text(
    texte,
    maxLines: 1,
    textDirection: arabe ? TextDirection.rtl : null,
    style: arabe
        ? AppTypography.livreClasse(
            // Cette police ecrit le ya seul avec ses deux points.
            famille: AppFontFamily.arabeDocument,
            taille: taille,
            graisse: 400,
            couleur: couleur,
          )
        : AppTypography.nomDeLettre(taille: taille * 0.7, couleur: couleur),
  );
}
