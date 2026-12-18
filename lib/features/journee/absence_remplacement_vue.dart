/// Les vues d'`ENS-13` (absence sur une seance) et d'`ENS-13B` (offre de
/// remplacement), posees dans Aujourd'hui (EN-8).
///
/// - La feuille d'absence est elle-meme l'etape de relecture (UX_REVIEW_04
///   ligne 14, a) : la seance rappelee en haut, la notice, puis « Annuler » au
///   bord de debut et « Declarer mon absence » au bord de fin. Pas de seconde
///   fenetre de confirmation.
/// - La feuille « Assurer ce remplacement ? » montre la Classe, la date,
///   l'heure locale, la duree et le nombre d'eleves avant le bouton (ligne 15,
///   a). « Pas cette fois » en secondaire.
/// - Pendant l'envoi, le bouton porte son etat de chargement ; la feuille ne
///   se ferme que sur la reponse. Sans reponse, elle le dit et rien ne change
///   (E7) : aucun etat n'est suppose.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/enseignant/absence_remplacement.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/router/routes.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/status_pill.dart';

/// Le libelle d'un etat d'absence, mot pour mot du doc 04 §17.2.
String libelleEtatAbsence(EtatAbsence etat) => switch (etat) {
  EtatAbsence.enregistree => t.enseignant.journee.absence.etats.enregistree,
  EtatAbsence.recherche => t.enseignant.journee.absence.etats.recherche,
  EtatAbsence.remplacantConfirme =>
    t.enseignant.journee.absence.etats.remplacantConfirme,
  EtatAbsence.aucunRemplacant =>
    t.enseignant.journee.absence.etats.aucunRemplacant,
  EtatAbsence.seanceAnnulee => t.enseignant.journee.absence.etats.seanceAnnulee,
  EtatAbsence.demandeAnnulee =>
    t.enseignant.journee.absence.etats.demandeAnnulee,
  EtatAbsence.sansEleve => t.enseignant.journee.absence.etats.sansEleve,
};

/// Le ton de la pastille d'un etat d'absence : le mot porte le sens, la
/// couleur ne fait que l'accompagner.
TonEtat tonEtatAbsence(EtatAbsence etat) => switch (etat) {
  EtatAbsence.remplacantConfirme => TonEtat.succes,
  EtatAbsence.aucunRemplacant || EtatAbsence.seanceAnnulee => TonEtat.alerte,
  EtatAbsence.recherche => TonEtat.avertissement,
  EtatAbsence.enregistree ||
  EtatAbsence.demandeAnnulee ||
  EtatAbsence.sansEleve => TonEtat.neutre,
};

/// La pastille d'etat d'une absence, annoncee une fois a son apparition.
class PastilleAbsence extends StatelessWidget {
  /// Cree la pastille.
  const PastilleAbsence({required this.etat, super.key});

  /// L'etat rendu par le serveur.
  final EtatAbsence etat;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    // « Seance annulee » est un etat de seance : la pastille partagee, avec
    // l'icone d'annulation (ANNUL-VIS-1). Les autres etats sont ceux de
    // l'absence.
    child: etat == EtatAbsence.seanceAnnulee
        ? PastilleEtatSeance(
            key: const ValueKey<String>('journee-etat-absence'),
            etat: EtatPastilleSeance.annulee,
            libelle: libelleEtatAbsence(etat),
          )
        : StatusPill(
            key: const ValueKey<String>('journee-etat-absence'),
            libelle: libelleEtatAbsence(etat),
            ton: tonEtatAbsence(etat),
          ),
  );
}

/// Ouvre la feuille « Vous ne pourrez pas assurer cette seance ? » et rend
/// l'etat que le serveur a enregistre, ou `null` (annulee, ou sans reponse).
Future<EtatAbsence?> ouvrirFeuilleAbsence(
  BuildContext context, {
  required DeclarationAbsence port,
  required String seanceId,
  required String classe,
  required DateTime debut,
  required DateTime fin,
  required String date,
}) => AppBottomSheet.ouvrir<EtatAbsence>(
  context,
  titre: t.enseignant.journee.absence.titre,
  constructeur: (BuildContext feuille) => _Resume(
    lignes: <LigneCleValeur>[
      LigneCleValeur(cle: t.enseignant.journee.classe, valeur: classe),
      LigneCleValeur(cle: t.enseignant.journee.absence.cleDate, valeur: date),
      LigneCleValeur(
        cle: t.enseignant.journee.heure,
        valeur: t.enseignant.journee.plage(
          debut: hhmmAbsence(debut),
          fin: hhmmAbsence(fin),
        ),
        chiffres: true,
      ),
      LigneCleValeur(
        cle: LibellesGroupe.dureeLibelle,
        valeur: LibellesGroupe.dureeSeule(fin.difference(debut)),
        chiffres: true,
      ),
    ],
    notice: t.enseignant.journee.absence.notice,
  ),
  actions: (BuildContext feuille) => _ActionsEnvoi<EtatAbsence>(
    cle: 'absence',
    secondaire: t.commun.annuler,
    principale: t.enseignant.journee.absence.declarer,
    envoyer: () => port.declarer(seanceId),
  ),
);

/// Ouvre la feuille « Assurer ce remplacement ? » et rend vrai seulement si
/// le serveur a confirme le remplacant (E7).
Future<bool> ouvrirFeuilleRemplacement(
  BuildContext context, {
  required ReponseRemplacement port,
  required OffreRemplacement offre,
  required String date,
}) async {
  final bool? confirme = await AppBottomSheet.ouvrir<bool>(
    context,
    titre: t.enseignant.journee.remplacement.titre,
    constructeur: (BuildContext feuille) => _Resume(
      phrase: t.enseignant.remplacements.urgentPhrase,
      panneau: PanneauOffreRemplacement(
        offre: offre,
        date: date,
        heureLocale: true,
        surfaceRelevee: true,
      ),
    ),
    actions: (BuildContext feuille) => _ActionsEnvoi<bool>(
      cle: 'remplacement',
      secondaire: t.enseignant.journee.remplacement.pasCetteFois,
      principale: t.enseignant.journee.remplacement.assurer,
      envoyer: () async => await port.assurer(offre) ? true : null,
    ),
  );
  return confirme ?? false;
}

/// Les lignes d'une seance de remplacement : Classe, date, heure, duree,
/// eleves (UX_REVIEW_04 ligne 15, a ; E12).
List<LigneCleValeur> lignesRemplacement(
  OffreRemplacement offre, {
  required String date,
  bool heureLocale = false,
}) => <LigneCleValeur>[
  LigneCleValeur(
    cle: t.enseignant.journee.classe,
    valeur: offre.classeDistincte,
  ),
  LigneCleValeur(cle: t.enseignant.journee.absence.cleDate, valeur: date),
  LigneCleValeur(
    cle: heureLocale
        ? t.enseignant.creneaux.cleHeureLocale
        : t.enseignant.journee.heure,
    valeur: t.enseignant.journee.plage(
      debut: hhmmAbsence(offre.debut),
      fin: hhmmAbsence(offre.fin),
    ),
    chiffres: true,
  ),
  LigneCleValeur(
    cle: LibellesGroupe.dureeLibelle,
    valeur: LibellesGroupe.dureeSeule(offre.fin.difference(offre.debut)),
    chiffres: true,
  ),
  LigneCleValeur(
    cle: t.enseignant.journee.eleves,
    valeur: offre.nbEleves == 1
        ? t.enseignant.journee.effectifUn
        : t.enseignant.journee.effectif(nombre: offre.nbEleves),
    chiffres: true,
  ),
];

/// ECARTS-MAQUETTES (Remplacements) : l'offre dans un panneau enfonce, comme la
/// maquette `enseignant/remplacement.html` : la Classe en titre, sa date dessous,
/// puis l'heure, la duree et les eleves cote a cote, la cle au-dessus de sa
/// valeur. Les cellules se replient quand la place manque. Memes donnees que
/// [lignesRemplacement] ; rien n'est ajoute.
class PanneauOffreRemplacement extends StatelessWidget {
  /// Cree le panneau. [avecClasse] faux quand le nom est deja le titre de la
  /// carte qui le porte.
  const PanneauOffreRemplacement({
    required this.offre,
    required this.date,
    this.heureLocale = false,
    this.avecClasse = true,
    this.surfaceRelevee = false,
    super.key,
  });

  /// L'offre.
  final OffreRemplacement offre;

  /// La date, en toutes lettres.
  final String date;

  /// Vrai : la cle de l'heure est « Heure locale ».
  final bool heureLocale;

  /// Vrai : la Classe ouvre le panneau.
  final bool avecClasse;

  /// Vrai dans une feuille : sous 840 points son fond est `surfaceCanvas`, le
  /// panneau prend alors `surfaceRaised`, comme les cartes d'une feuille (#930).
  final bool surfaceRelevee;

  /// Des 840 points la feuille est une boite de dialogue sur `surfaceRaised` :
  /// le panneau garde alors le fond enfonce de la page.
  static bool _enDialogue(BuildContext context) {
    final ClasseLargeur classe = AppGabarit.classe(
      MediaQuery.sizeOf(context).width,
    );
    return classe == ClasseLargeur.etendue || classe == ClasseLargeur.large;
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    Widget cellule(String cle, String valeur) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          cle,
          style: palette.inkMuted.applyTo(
            textes.bodySmall ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        Text(
          valeur,
          style: palette.inkStrong
              .applyTo(textes.titleMedium ?? const TextStyle())
              .copyWith(
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
        ),
      ],
    );
    return DecoratedBox(
      key: ValueKey<String>('remplacement-panneau-${offre.seanceId}'),
      decoration: BoxDecoration(
        // Clair : la surface enfoncee. Sombre, le fond de la page, plus
        // profond que la carte ou la feuille (meme choix qu'Aujourd'hui).
        color: surfaceRelevee && !_enDialogue(context)
            ? palette.surfaceRaised.background
            : Theme.of(context).brightness == Brightness.dark
            ? palette.surfaceCanvas.background
            : palette.surfaceSunken.background,
        borderRadius: AppRadius.arrondiSm,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (avecClasse) ...<Widget>[
              Semantics(
                header: true,
                child: TexteSansCoupure(
                  offre.classeDistincte,
                  style: palette.inkStrong.applyTo(
                    textes.titleMedium ?? const TextStyle(),
                  ),
                ),
              ),
              Ecart.vXs,
            ],
            Text(
              date,
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
            Ecart.vLg,
            Wrap(
              spacing: AppSpacing.xxl,
              runSpacing: AppSpacing.lg,
              children: <Widget>[
                cellule(
                  heureLocale
                      ? t.enseignant.creneaux.cleHeureLocale
                      : t.enseignant.journee.heure,
                  t.enseignant.journee.plage(
                    debut: hhmmAbsence(offre.debut),
                    fin: hhmmAbsence(offre.fin),
                  ),
                ),
                cellule(
                  LibellesGroupe.dureeLibelle,
                  LibellesGroupe.dureeSeule(offre.fin.difference(offre.debut)),
                ),
                cellule(
                  t.enseignant.journee.eleves,
                  offre.nbEleves == 1
                      ? t.enseignant.journee.effectifUn
                      : t.enseignant.journee.effectif(nombre: offre.nbEleves),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// La carte « Remplacement » d'Aujourd'hui (doc 04 §17.3) : le mot sur la
/// pastille, pas une couleur seule (UX_REVIEW_04 ligne 15, c).
class CarteRemplacement extends StatelessWidget {
  /// Cree la carte.
  const CarteRemplacement({required this.offre, required this.date, super.key});

  /// Le remplacement confirme par le serveur.
  final OffreRemplacement offre;

  /// La date, en toutes lettres.
  final String date;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final List<LigneCleValeur> lignes = lignesRemplacement(offre, date: date);
    final String? groupe = offre.groupeId;
    return AppCard(
      key: ValueKey<String>('journee-carte-remplacement-${offre.seanceId}'),
      // E11 et doc 04 §17.3 : le remplacant ouvre la Classe remplacee, ou le
      // bloc « A preparer » donne l'objectif, le support et la reprise.
      // `push` : le retour se referme sur Aujourd'hui (R1).
      actions: groupe == null
          ? null
          : ActionPrincipale(
              key: ValueKey<String>(
                'journee-carte-remplacement-voir-${offre.seanceId}',
              ),
              libelle: t.enseignant.journee.voirClasse,
              niveau: NiveauAction.secondaire,
              onPress: () =>
                  GoRouter.of(context).push<void>(Routes.groupePour(groupe)),
            ),
      // COUPE-MOTS-1 point 5 : le nom et la pastille partagent la ligne tant
      // qu'ils y tiennent entiers (pastille au bord de fin) ; sinon la
      // pastille passe dessous, au bord de debut. Avant, la pastille a sa
      // largeur naturelle ecrasait le nom (« Al- / Fatiha ») et debordait a
      // 320 px, texte a 200 %.
      entete: OverflowBar(
        alignment: MainAxisAlignment.spaceBetween,
        overflowAlignment: OverflowBarAlignment.start,
        spacing: AppSpacing.sm,
        overflowSpacing: AppSpacing.sm,
        children: <Widget>[
          Semantics(
            header: true,
            child: TexteSansCoupure(
              offre.classeDistincte,
              style: textes.titleLarge ?? const TextStyle(),
            ),
          ),
          StatusPill(
            libelle: t.enseignant.classes.remplacement,
            ton: TonEtat.accent,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Le nom est deja le titre de la carte.
          for (int i = 1; i < lignes.length; i++) ...<Widget>[
            if (i > 1) Ecart.vSm,
            lignes[i],
          ],
        ],
      ),
    );
  }
}

/// Le resume d'une feuille : les lignes, puis la notice eventuelle.
class _Resume extends StatelessWidget {
  const _Resume({
    this.lignes = const <LigneCleValeur>[],
    this.notice,
    this.phrase,
    this.panneau,
  });

  final List<LigneCleValeur> lignes;
  final String? notice;

  /// Une phrase avant le panneau (maquette Remplacement).
  final String? phrase;

  /// Le panneau enfonce de l'offre, a la place des lignes cle / valeur.
  final Widget? panneau;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final String? texte = notice;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (phrase != null) ...<Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Maquette : l'icone de remplacement ouvre l'en-tete ; l'urgence
              // reste dite par le mot, pas par l'icone.
              IconTheme(
                data: IconThemeData(
                  color: palette.inkAlert.applyTo(const TextStyle()).color,
                  size: AppSpacing.xxl,
                ),
                child: ExcludeSemantics(
                  child: Icon(AppIcons.remplacement.repos),
                ),
              ),
              Ecart.hMd,
              Expanded(
                child: Text(
                  phrase!,
                  key: const ValueKey<String>('remplacement-phrase'),
                  style: palette.inkMuted.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                ),
              ),
            ],
          ),
          Ecart.vLg,
        ],
        ?panneau,
        for (int i = 0; i < lignes.length; i++) ...<Widget>[
          if (i > 0) Ecart.vSm,
          lignes[i],
        ],
        if (texte != null) ...<Widget>[
          Ecart.vLg,
          Text(
            texte,
            key: const ValueKey<String>('absence-notice'),
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
      ],
    );
  }
}

/// Les deux actions d'une feuille : la secondaire au bord de debut, la
/// principale au bord de fin. La feuille ne se ferme que sur la reponse ;
/// sans reponse (`null`), elle le dit et reste ouverte.
class _ActionsEnvoi<T> extends StatefulWidget {
  const _ActionsEnvoi({
    required this.cle,
    required this.secondaire,
    required this.principale,
    required this.envoyer,
  });

  final String cle;
  final String secondaire;
  final String principale;
  final Future<T?> Function() envoyer;

  @override
  State<_ActionsEnvoi<T>> createState() => _ActionsEnvoiEtat<T>();
}

class _ActionsEnvoiEtat<T> extends State<_ActionsEnvoi<T>> {
  bool _enCours = false;
  bool _echec = false;

  Future<void> _envoyer() async {
    setState(() {
      _enCours = true;
      _echec = false;
    });
    T? reponse;
    try {
      reponse = await widget.envoyer();
    } on Object {
      reponse = null;
    }
    if (!mounted) return;
    if (reponse == null) {
      setState(() {
        _enCours = false;
        _echec = true;
      });
      return;
    }
    Navigator.of(context).pop(reponse);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_echec) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              t.enseignant.journee.absence.echec,
              key: ValueKey<String>('${widget.cle}-echec'),
              style: palette.inkStrong.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vLg,
        ],
        LayoutBuilder(
          builder: (BuildContext contexte, BoxConstraints contraintes) {
            final Widget secondaire = ActionPrincipale(
              key: ValueKey<String>('${widget.cle}-secondaire'),
              libelle: widget.secondaire,
              niveau: NiveauAction.secondaire,
              onPress: _enCours ? null : () => Navigator.of(context).pop(),
            );
            final Widget principale = ActionPrincipale(
              key: ValueKey<String>('${widget.cle}-principale'),
              libelle: widget.principale,
              enCours: _enCours,
              onPress: _envoyer,
            );
            final double facteur = math.max(
              1,
              MediaQuery.textScalerOf(contexte).scale(1),
            );
            // Maquette : les deux actions cote a cote, la principale au bord
            // de fin (a droite en francais, a gauche en arabe), tant que 360
            // de contenu le permettent (texte agrandi compris) ; sinon
            // empilees comme avant.
            if (contraintes.maxWidth / facteur >= 360) {
              return Row(
                children: <Widget>[
                  Expanded(child: secondaire),
                  Ecart.hSm,
                  Expanded(child: principale),
                ],
              );
            }
            return Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: <Widget>[secondaire, principale],
            );
          },
        ),
      ],
    );
  }
}

/// L'heure d'un instant, a l'heure du profil ([heureChezMoi], HEURES-PROFIL
/// H1, 12/11/2026) : `quand.hour` donnait l'heure de l'appareil.
String hhmmAbsence(DateTime quand) => heureChezMoi(quand);
