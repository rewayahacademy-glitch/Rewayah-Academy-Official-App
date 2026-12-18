import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/icons/app_icons.dart';
import '../../core/planning/service_planning.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/skeleton.dart';
import 'feuille_plage.dart';
import 'plages.dart';

/// `ENS-06` « Mes disponibilites » : une ligne par plage (DISPO-1).
///
/// Le directeur, 01/10 23:16 : la grille de cases jour x heure etait trop
/// compliquee. L'ecran lit donc les heures posees comme des plages
/// « Lundi | de 17 h | a 23 h », et « Ajouter une plage » ouvre une feuille
/// (jours en puces, « de » et « a » dans deux listes, raccourcis). Toucher une
/// plage ouvre la meme feuille, preremplie, pour la modifier ou la supprimer.
class PlagesDisponibilite extends ConsumerStatefulWidget {
  /// Cree la section.
  const PlagesDisponibilite({super.key});

  @override
  ConsumerState<PlagesDisponibilite> createState() =>
      _PlagesDisponibiliteEtat();
}

class _PlagesDisponibiliteEtat extends ConsumerState<PlagesDisponibilite> {
  String? _confirmation;
  NatureAvis _natureConfirmation = NatureAvis.reussite;

  Future<void> _ouvrir({
    required String monId,
    required String fuseau,
    required Set<HeureSemaine> existantes,
    Plage? plage,
  }) async {
    final RetourFeuillePlage?
    retour = await AppBottomSheet.ouvrir<RetourFeuillePlage>(
      context,
      titre: plage == null
          ? t.enseignant.creneaux.feuilleAjouterTitre
          : t.enseignant.creneaux.feuilleModifierTitre(
              jour: t.disponibilites.joursLongs[plage.jour - 1],
            ),
      constructeur: (BuildContext _) => FeuillePlage(
        profilId: monId,
        fuseau: fuseau,
        existantes: existantes,
        modifiee: plage,
        // Chaque ecriture partielle relit la liste : ce qui est passe se voit
        // derriere la feuille, meme si l'enseignant la ferme sur un echec.
        onEcrit: () => ref.invalidate(disponibilitesProvider(monId)),
      ),
    );
    if (retour != null && mounted) {
      setState(() {
        _confirmation = retour.message;
        _natureConfirmation = retour.nature;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final String? monId = ref.watch(sessionProvider).profileId;

    if (monId == null) {
      // La session n'a pas encore livre l'identifiant : c'est un CHARGEMENT.
      return const Skeleton.liste(lignes: 6);
    }

    // FUSEAU-IDENTITE-PRO (garde-cap, 12/11/2026) : le fuseau du profil, lu
    // par `mon_horloge`, sans repli. Sans lui, aucune disponibilite ne se
    // pose : on n'ecrit jamais Paris sans le dire.
    final AsyncValue<MonHorloge?> horloge = ref.watch(monHorlogeProvider);
    final AsyncValue<List<Creneau>> creneaux = ref.watch(
      disponibilitesProvider(monId),
    );
    // Tant que la reponse n'est pas la, l'appareil est repute en ligne : un
    // bandeau affiche pendant la premiere frame clignoterait a chaque montage.
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;

    // Jamais par le type d'execution de l'`AsyncValue` (Riverpod 3).
    final bool lisible = horloge.hasValue && creneaux.hasValue;
    final bool echec = horloge.hasError || creneaux.hasError;

    if (!lisible) {
      if (echec) {
        return EmptyState(
          message: t.enseignant.creneaux.grilleErreur,
          invitation: t.enseignant.creneaux.grilleErreurDetail,
          icone: AppIcons.avertissement,
          libelleAction: t.commun.reessayer,
          onAction: () {
            ref.invalidate(monHorlogeProvider);
            ref.invalidate(disponibilitesProvider(monId));
          },
        );
      }
      // Aucune heure affichee avant que le fuseau ait repondu : une heure lue
      // dans un fuseau de repli est une heure fausse.
      return const Skeleton.liste(lignes: 6);
    }

    final List<Creneau> poses = creneaux.requireValue;
    final String? fuseauProfil = switch (horloge.requireValue?.moi?.fuseau) {
      final String f when f.trim().isNotEmpty => f.trim(),
      _ => null,
    };
    // Les plages se lisent dans LEUR fuseau enregistre : quand il n'est pas
    // celui du profil (ou que le profil n'en a pas), la phrase le nomme.
    final List<String> autresFuseaux = <String>{
      for (final Creneau c in poses)
        if (c.fuseau != fuseauProfil) c.fuseau,
    }.toList();
    // Ecrire demande le reseau ET un fuseau de profil.
    final bool ecriture = !horsLigne && fuseauProfil != null;
    final Set<HeureSemaine> existantes = heuresDe(poses);
    final List<Plage> plages = deduirePlages(existantes);
    final bool bureau = AppGabarit.de(context) == Gabarit.desktop;

    void ouvrir([Plage? plage]) => _ouvrir(
      monId: monId,
      fuseau: fuseauProfil!,
      existantes: existantes,
      plage: plage,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // K-58 : l'ecran commence par une phrase de contexte.
        TexteSansCoupure(
          t.disponibilites.titreEnseignant,
          style: textes.titleMedium,
        ),
        Ecart.vXs,
        TexteSansCoupure(
          plages.isEmpty
              ? t.enseignant.creneaux.aucuneHeure
              : t.enseignant.creneaux.plagesContexte,
          style: textes.bodySmall,
        ),
        if (plages.isNotEmpty) ...<Widget>[
          Ecart.vMd,
          _ListePlages(
            plages: plages,
            // Hors ligne, la liste reste CONSULTABLE mais inerte : une plage
            // touchee sans reseau echouerait apres le geste.
            onToucher: ecriture ? ouvrir : null,
          ),
          Ecart.vSm,
          TexteSansCoupure(switch (poses.length) {
            1 => t.disponibilites.poseeUne,
            _ => LibellesGroupe.valeurSeule(
              t.disponibilites.posees(nombre: poses.length),
            ),
          }, style: textes.bodySmall),
        ],
        if (autresFuseaux.isNotEmpty) ...<Widget>[
          Ecart.vSm,
          TexteSansCoupure(
            t.enseignant.creneaux.plagesDansFuseau(
              villes: autresFuseaux.map(villeDuFuseauLibelle).join(', '),
            ),
            key: const ValueKey<String>('plages-autre-fuseau'),
            style: textes.bodySmall,
          ),
        ],
        // Sans fuseau de profil : la phrase dit pourquoi rien ne se pose, et
        // mene a la ville (H12-BIS : la meme page que « Identite
        // professionnelle » et les Informations, seule facon de poser le
        // fuseau ; elle revient ici apres l'enregistrement).
        if (fuseauProfil == null && !horsLigne) ...<Widget>[
          Ecart.vMd,
          TexteSansCoupure(
            t.enseignant.creneaux.fuseauManquant,
            key: const ValueKey<String>('plages-fuseau-manquant'),
            style: palette.inkWarning.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
          Ecart.vMd,
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ActionPrincipale(
              key: const ValueKey<String>('plages-regler-fuseau'),
              libelle: t.enseignant.creneaux.reglerFuseau,
              // « Ajouter une plage » reste la seule action pleine de l'ecran
              // (les deux ne sont jamais rendues ensemble).
              niveau: NiveauAction.secondaire,
              pleineLargeur: !bureau,
              onPress: () =>
                  unawaited(GoRouter.of(context).push<void>(Routes.ville)),
            ),
          ),
        ],
        if (horsLigne) ...<Widget>[
          Ecart.vSm,
          TexteSansCoupure(
            t.enseignant.creneaux.horsLigneGrille,
            style: palette.inkWarning.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
        ],
        Ecart.vSm,
        // L'etat « enregistre », nomme : quelle plage, quels jours.
        LocalFeedback(message: _confirmation, nature: _natureConfirmation),
        // K-56 : la seule action pleine de l'ecran, sous sa liste, au bord de
        // fin ; pleine largeur sur telephone seulement (contrat B). Hors
        // ligne, elle n'est pas rendue (jamais grisee) : la phrase ci-dessus
        // dit pourquoi.
        if (ecriture) ...<Widget>[
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ActionPrincipale(
              libelle: t.enseignant.creneaux.ajouterPlage,
              prefixe: Icon(AppIcons.ajouter.repos),
              pleineLargeur: !bureau,
              onPress: ouvrir,
            ),
          ),
        ],
      ],
    );
  }
}

/// Les plages, une par ligne, dans UNE carte a filets (K-55, contenus lies).
///
/// Trois colonnes alignees « Lundi | de 17 h | a 23 h » tant qu'elles
/// tiennent ; a texte agrandi ou sur une ligne etroite, la ligne s'empile
/// (« Lundi » puis « de 17 h a 23 h ») au lieu de couper un mot.
class _ListePlages extends StatelessWidget {
  const _ListePlages({required this.plages, required this.onToucher});

  final List<Plage> plages;
  final void Function(Plage plage)? onToucher;

  /// Ce que la ligne pose autour des colonnes : retrait de debut (16), ecart
  /// minimal entre le libelle et la suite de la ligne (12), ecart et chevron
  /// (8 + 20), retrait de fin (16), et le filet de la carte.
  static const double _fixes =
      AppSpacing.lg +
      AppSpacing.md +
      AppSpacing.sm +
      AppSpacing.xl +
      AppSpacing.lg +
      AppSpacing.xs;

  /// Ecart entre deux colonnes.
  static const double _gouttiere = AppSpacing.lg;

  static double _largeur(BuildContext context, String texte, TextStyle style) {
    final TextPainter p = TextPainter(
      text: TextSpan(text: texte, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final double largeur = p.width.ceilToDouble() + 1;
    p.dispose();
    return largeur;
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextStyle style = palette.inkStrong.applyTo(
      Theme.of(context).textTheme.bodyLarge ?? const TextStyle(),
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final double jour = plages
            .map((Plage p) => _largeur(context, jourCapitalise(p.jour), style))
            .fold<double>(0, (double a, double b) => a > b ? a : b);
        final double de = plages
            .map((Plage p) => _largeur(context, libelleDe(p.de), style))
            .fold<double>(0, (double a, double b) => a > b ? a : b);
        final double a = plages
            .map((Plage p) => _largeur(context, libelleA(p.a), style))
            .fold<double>(0, (double x, double y) => x > y ? x : y);
        final bool colonnes =
            MediaQuery.textScalerOf(context).scale(1) <= seuilTexteEmpile &&
            jour + _gouttiere + de + a + _fixes <= c.maxWidth;

        return GroupeReglages(
          lignes: <LigneRubrique>[
            for (final Plage plage in plages)
              _ligne(
                plage,
                colonnes: colonnes,
                jour: jour,
                de: de,
                style: style,
              ),
          ],
        );
      },
    );
  }

  LigneRubrique _ligne(
    Plage plage, {
    required bool colonnes,
    required double jour,
    required double de,
    required TextStyle style,
  }) {
    final String nom = jourCapitalise(plage.jour);
    final String debut = libelleDe(plage.de);
    final String fin = libelleA(plage.a);
    final VoidCallback? onPress = onToucher == null
        ? null
        : () => onToucher!(plage);
    // Aucun libelle semantique pose : la ligne (un bouton) est lue par ses
    // textes, « Lundi, de 17 h, a 23 h », une seule fois.

    if (colonnes) {
      // DISPO-1b : les trois colonnes tiennent dans le CORPS de la ligne,
      // sans tete de ligne (`meneur`) : le filet du groupe court ainsi sous
      // le jour, « de » et « a », comme sur les autres listes a filets. Le
      // jour est le libelle ; « de » et « a » forment la suite de la ligne,
      // calee a la largeur de jour mesuree pour que « de » commence au meme
      // bord sur chaque ligne.
      return LigneRubrique(
        libelle: nom,
        // USAGE DETOURNE ASSUME : `pastille` est prevu pour une pastille
        // d'etat. C'est le seul emplacement de `LigneRubrique` qui accepte
        // un widget DANS le corps de la ligne (au-dessus du filet), a cote
        // du libelle ; y poser « de | a » evite de modifier ou de forker
        // `GroupeReglages`. `pastilleSousLibelle: false` le garde sur la
        // ligne du jour ; `_SuiteColonnes` prend toute la largeur restante,
        // si bien que le `Wrap` (spaceBetween) le cale au bord du jour + la
        // gouttiere. Pas de semantique d'etat : la ligne est lue par ses
        // textes, « Lundi, de 17 h, a 23 h ».
        pastille: _SuiteColonnes(
          jour: jour,
          de: de,
          debut: debut,
          fin: fin,
          style: style,
        ),
        pastilleSousLibelle: false,
        onPress: onPress,
      );
    }
    return LigneRubrique(
      libelle: nom,
      legende: '$debut $fin',
      onPress: onPress,
    );
  }
}

/// « de 17 h | a 23 h » : la suite d'une ligne en colonnes, apres le jour.
///
/// La ligne du groupe range le libelle et cette suite aux deux bords de sa
/// largeur (`Wrap`, `spaceBetween`). La suite prend donc toute la largeur
/// moins la colonne du jour et la gouttiere : elle commence au meme bord sur
/// chaque ligne, quel que soit le jour, et « a » aussi.
class _SuiteColonnes extends StatelessWidget {
  const _SuiteColonnes({
    required this.jour,
    required this.de,
    required this.debut,
    required this.fin,
    required this.style,
  });

  /// Largeur mesuree de la colonne du jour (le plus long des jours listes).
  final double jour;

  /// Largeur mesuree de la colonne « de ».
  final double de;

  final String debut;
  final String fin;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) => SizedBox(
      width: math.max(0, c.maxWidth - jour - _ListePlages._gouttiere),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: de,
            child: Text(debut, style: style, softWrap: false),
          ),
          const SizedBox(width: _ListePlages._gouttiere),
          Flexible(child: Text(fin, style: style, softWrap: false)),
        ],
      ),
    ),
  );
}
