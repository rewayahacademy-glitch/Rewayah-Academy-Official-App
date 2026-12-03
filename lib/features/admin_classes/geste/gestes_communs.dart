// GESTION-CLASSES, CL-E3 : ce que les pages de geste partagent : le
// chargement du dossier de la classe, une option qui est une carte entiere
// (K-58), le titre d'un champ numerote, et le retour vers le dossier apres un
// geste (relecture des listes, de la barre, puis la phrase du resultat).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/capacites/capacite_indisponible.dart';
import '../../../core/gestion_eleves/lecture_classes.dart';
import '../../../core/gestion_eleves/modeles_classes.dart';
import '../../../core/gestion_eleves/modeles_dossier_classe.dart';
import '../../../core/gestion_eleves/port_compteurs.dart';
import '../../../core/gestion_eleves/port_conseils.dart' show RaisonConseil;
import '../../../core/gestion_eleves/port_dossier_classe.dart';
import '../../../core/gestion_eleves/retour_geste.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/router/routes_gestion_eleves.dart';
import '../../../core/tc_groupe/libelles_tc_groupe.dart' show LibellesGroupe;
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/page_shell.dart';
import '../../../core/widgets/skeleton.dart';
import '../../admin_inscriptions/libelles_inscriptions.dart' show phraseRaison;
import '../libelles_classes.dart';

/// Relit tout ce qu'un geste de classe a pu changer : le dossier, les listes
/// de classes, les compteurs de la barre.
void relireApresGesteClasse(WidgetRef ref, String? classeId) {
  if (classeId != null) {
    ref
      ..invalidate(dossierClasseProvider(classeId))
      ..invalidate(elevesConseillesClasseProvider);
  }
  relireListesClasses(ref);
  ref.invalidate(compteursGestionProvider);
}

/// Apres un geste : relit, va au dossier de la classe, rend la phrase que le
/// dossier dira.
RetourGeste versLeDossier(
  BuildContext context,
  WidgetRef ref,
  String classeId,
  String phrase,
) {
  relireApresGesteClasse(ref, classeId);
  final String adresse = RoutesGestionEleves.classePour(classeId);
  // La page du geste est empilee sur le dossier : on y revient (la liste
  // dessous garde sa recherche et ses filtres) ; sinon on y va.
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(adresse);
  }
  return RetourGeste(adresse: adresse, phrase: phrase);
}

/// Le nom de la classe pour un titre : « Al-Fajr » ou « Al-Fajr n° 2 ».
String nomDossier(DossierClasse d) => nomDeClasse(d.classe);

/// Charge le dossier d'une classe pour une page de geste : le squelette, la
/// phrase d'une lecture qui echoue (avec « Reessayer »), ou la classe
/// inconnue ; sinon le [constructeur].
class ChargeurDossierClasse extends ConsumerWidget {
  /// Cree le chargeur.
  const ChargeurDossierClasse({
    required this.classeId,
    required this.constructeur,
    super.key,
  });

  /// L'identifiant de la classe.
  final String classeId;

  /// Construit la page une fois le dossier lu.
  final Widget Function(BuildContext context, DossierClasse dossier)
  constructeur;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<DossierClasse?> lu = ref.watch(
      dossierClasseProvider(classeId),
    );
    final DossierClasse? d = lu.value;
    if (d != null) return constructeur(context, d);
    // Avant la lecture, la page du geste porte deja son titre et son retour.
    Widget enPage(Widget corps) => PageShell(
      titre: t.ge.classes.dossier.titre,
      onRetour: () => context.go(RoutesGestionEleves.classePour(classeId)),
      child: corps,
    );
    if (lu.hasError) {
      final bool droit = lu.error is CapaciteIndisponible;
      return enPage(
        EmptyState(
          message: droit
              ? t.ge.classes.dossier.droitManquant
              : t.ge.classes.dossier.erreur,
          icone: AppIcons.avertissement,
          libelleAction: t.commun.reessayer,
          onAction: () => ref.invalidate(dossierClasseProvider(classeId)),
        ),
      );
    }
    if (lu.hasValue) {
      return enPage(
        EmptyState(
          message: t.ge.classes.dossier.introuvable,
          icone: AppIcons.rienAAfficher,
          libelleAction: t.ge.classes.dossier.retourListe,
          onAction: () => context.go(RoutesGestionEleves.classes),
        ),
      );
    }
    return enPage(const Skeleton.liste(lignes: 4));
  }
}

/// Le titre d'un champ : « 1. Le nouvel enseignant », puis son aide.
class TitreChampGeste extends StatelessWidget {
  /// Cree le titre.
  const TitreChampGeste({required this.titre, this.aide, super.key});

  /// Le titre, numero compris.
  final String titre;

  /// Ce que le champ demande, en une phrase.
  final String? aide;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(titre, style: textes.titleSmall),
          if (aide != null) ...<Widget>[
            Ecart.vXs,
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Text(
                aide!,
                style: AppPalette.of(context).inkMuted
                    .applyTo(textes.bodySmall!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Une option qui est une carte entiere (K-58) : toute la carte se touche,
/// l'etat choisi se voit sur toute la carte (coche et contour, jamais la
/// couleur seule). Une option [choisissable] fausse ne se touche pas : elle
/// montre pourquoi (`raisons`).
class OptionCarteGeste extends StatelessWidget {
  /// Cree l'option.
  const OptionCarteGeste({
    required this.titre,
    required this.retenue,
    required this.onChoix,
    this.detail,
    this.raisons = const <RaisonConseil>[],
    this.mention,
    this.choisissable = true,
    this.cle,
    this.bande,
    super.key,
  });

  /// Le nom de l'option.
  final String titre;

  /// Choisie.
  final bool retenue;

  /// Appele au toucher d'une option choisissable.
  final VoidCallback onChoix;

  /// Une ligne sous le titre.
  final String? detail;

  /// Les raisons du moteur (plus, moins, bloque).
  final List<RaisonConseil> raisons;

  /// Une ligne de plus (« Photo manquante : ... »).
  final String? mention;

  /// Faux : l'option est montree avec sa raison, sans pouvoir la choisir.
  final bool choisissable;

  /// La cle de la carte.
  final Key? cle;

  /// Un mot de bande (« Conseillé », « Ne convient pas »).
  final String? bande;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final List<String> pour = <String>[
      for (final RaisonConseil r in raisons)
        if (r.sens == 'plus') phraseRaison(r),
    ];
    final List<String> contre = <String>[
      for (final RaisonConseil r in raisons)
        if (r.sens != 'plus') phraseRaison(r),
    ];
    final Widget contenu = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Icon(
            retenue
                ? AppIcons.succes.actif
                : (choisissable
                      ? AppIcons.succes.repos
                      : AppIcons.avertissement.repos),
            size: 20,
          ),
        ),
        Ecart.hMd,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(titre, style: textes.titleSmall),
              if (bande != null)
                Text(bande!, style: p.inkMuted.applyTo(textes.labelMedium!)),
              if (detail != null)
                Text(detail!, style: p.inkMuted.applyTo(textes.bodySmall!)),
              if (pour.isNotEmpty)
                Text(
                  '${t.ge.classes.geste.convient} ${pour.join(' · ')}',
                  style: p.inkSuccess.applyTo(textes.bodySmall!),
                ),
              if (contre.isNotEmpty)
                Text(
                  '${t.ge.classes.geste.neConvientPas} ${contre.join(' · ')}',
                  style: p.inkAlert.applyTo(textes.bodySmall!),
                ),
              if (mention != null)
                Text(mention!, style: p.inkWarning.applyTo(textes.bodySmall!)),
            ],
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      // Une option qui ne convient pas n'est pas un bouton grise : c'est une
      // carte qui montre pourquoi, sans geste.
      child: choisissable
          ? AppCard(
              key: cle,
              selectionnee: retenue,
              onPress: onChoix,
              libelleSemantique: titre,
              child: contenu,
            )
          : AppCard(key: cle, child: contenu),
    );
  }
}

/// Une liste d'options d'un moteur : le chargement, l'echec avec
/// « Reessayer » (K-59), le vide, ou les options.
class ListeOptionsGeste extends StatelessWidget {
  /// Cree la liste.
  const ListeOptionsGeste({
    required this.etat,
    required this.options,
    required this.vide,
    required this.onReessayer,
    super.key,
  });

  /// L'etat de la lecture.
  final AsyncValue<Object?> etat;

  /// Les options, quand la lecture est faite.
  final List<Widget> Function() options;

  /// Le message quand il n'y a rien a choisir.
  final String vide;

  /// Relit.
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) {
    if (etat.hasError) {
      return EmptyState(
        message: t.ge.classes.geste.lectureEchouee,
        icone: AppIcons.avertissement,
        libelleAction: t.commun.reessayer,
        onAction: onReessayer,
      );
    }
    if (!etat.hasValue) return const Skeleton.liste(lignes: 3);
    final List<Widget> lignes = options();
    if (lignes.isEmpty) {
      return EmptyState(message: vide, icone: AppIcons.rienAAfficher);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: lignes,
    );
  }
}

/// Le niveau d'un bouton de la page d'un geste qui est destructif.
NiveauAction niveauDeGeste(bool destructif) =>
    destructif ? NiveauAction.destructive : NiveauAction.principale;

/// Le libelle d'un jour (1 a 7) : « lundi ».
String jourEnMots(int jour) {
  final int rang = jour == 0 ? 7 : jour.clamp(1, 7);
  return t.commun.dates.jours[rang - 1];
}

/// Les creneaux d'une ligne de classe, en mots : « mardi 18 h, jeudi 18 h ».
String creneauxEnMots(LigneClasse c) => c.creneaux
    .map(
      (CreneauLigneClasse k) => '${jourEnMots(k.jour)} ${heureEnMots(k.heure)}',
    )
    .join(', ');

/// Une heure en mots : « 18 h », sans coupure entre le nombre et l'unite.
String heureEnMots(int heure) =>
    LibellesGroupe.insecable(t.admin.regroupements.heure(heure: '$heure'));
