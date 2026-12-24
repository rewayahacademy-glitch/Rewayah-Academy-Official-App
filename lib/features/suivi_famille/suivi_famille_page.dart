/// Le suivi des demandes, « comme une livraison », cote famille.
///
/// Deux ecrans sur le meme port ([PortFriseDemandes]) :
/// - la **liste** : une carte par demande et par enfant, avec son etape
/// courante, qui ouvre le detail ;
/// - le **detail** : la frise des etapes (fait, en cours, a venir), chacune
/// avec son horodatage, l'intervalle depuis l'etape precedente et, a l'attente,
/// son motif. Pas de rang, pas d'autres familles (R11).
///
/// L'ecran lit des donnees du serveur, jamais un role. Etats : chargement,
/// contenu, vide (bouton vers la demande), erreur, hors ligne.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/offres/port_frise_demande.dart';
import '../../core/offres/port_suivi_demandes.dart' show SuiviDemande;
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../suivi_demandes/autre_creneau_propose.dart';
import '../suivi_demandes/carte_contre_proposition.dart';
import '../suivi_demandes/libelles_suivi_demandes.dart';
import '../suivi_demandes/suivi_demandes_page.dart';
import 'libelles_suivi_famille.dart';

/// Ou mene chaque lien : le meme suivi sert la famille (tuteur) et l'eleve
/// adulte autonome, sur leurs propres routes.
class CheminsSuivi {
  /// Cree les chemins.
  const CheminsSuivi({
    required this.liste,
    required this.detail,
    required this.accueil,
    required this.choisirPour,
    this.demander,
  });

  /// La liste des demandes.
  final String liste;

  /// Le detail d'une demande.
  final String Function(String demandeId) detail;

  /// Le repli du retour de la liste.
  final String accueil;

  /// Ou faire une demande ; nul quand aucun parcours n'existe pour ce profil.
  final String? demander;

  /// Ou choisir un autre creneau apres une demande close, dans l'espace de la
  /// page (H19-F, S1-06 : l'adulte restait coince dans le parcours du tuteur,
  /// adresse que son retour refuse).
  final String Function(String eleveId) choisirPour;

  /// La famille (tuteur).
  static const CheminsSuivi tuteur = CheminsSuivi(
    liste: Routes.tuteurDemandes,
    detail: Routes.tuteurDemande,
    accueil: Routes.tuteurAccueil,
    choisirPour: Routes.parcoursPour,
    demander: Routes.tuteurAccueil,
  );

  /// L'eleve adulte autonome : son parcours vit dans son espace d'eleve.
  static const CheminsSuivi adulte = CheminsSuivi(
    liste: Routes.eleveAdulteDemandes,
    detail: Routes.eleveAdulteDemande,
    accueil: Routes.eleveAdulte,
    choisirPour: _parcoursAdulte,
  );

  static String _parcoursAdulte(String _) => Routes.eleveAdulteParcours;
}

/// L'entree de la route des demandes : la liste a frise quand le port existe,
/// sinon l'ecran de suivi existant.
class SuiviDemandesEntree extends ConsumerWidget {
  /// Cree l'entree.
  const SuiviDemandesEntree({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(portFriseDemandesProvider) == null
      ? const SuiviDemandesPage()
      : const SuiviFamillePage();
}

// H19-G (famille S2-03) : le retour commun ; la page fermee ne se rouvre
// pas par le retour du navigateur.
void _retour(BuildContext context, String repli) =>
    retourBureau(context, repli: repli);

/// Le bloc asynchrone commun a la liste et au detail.
Widget _bloc({
  required WidgetRef ref,
  required bool horsLigne,
  required String prefixe,
  required Widget vide,
  required Widget Function(List<FriseDemande>) construire,
}) {
  void relire() => ref.invalidate(frisesDemandesProvider);
  return BlocAsynchrone<List<FriseDemande>>(
    key: ValueKey<String>('$prefixe-bloc'),
    valeur: ref.watch(frisesDemandesProvider),
    squelette: const Skeleton.liste(lignes: 3),
    onReessayer: relire,
    vide: vide,
    erreurVersEtat: (Object _, VoidCallback? reessayer) => horsLigne
        ? EtatSansDonnees(
            key: ValueKey<String>('$prefixe-sans-donnees'),
            quoi: t.suiviFamille.sansDonnees,
            onAction: reessayer,
          )
        : EtatSysteme(
            key: ValueKey<String>('$prefixe-erreur'),
            nature: NatureEtat.echecServeur,
            phrase: t.suiviFamille.erreur,
            onAction: reessayer,
          ),
    construire: construire,
  );
}

/// La liste des demandes, avec l'etape courante de chacune.
class SuiviFamillePage extends ConsumerWidget {
  /// Cree l'ecran.
  const SuiviFamillePage({this.chemins = CheminsSuivi.tuteur, super.key});

  /// Les destinations des liens.
  final CheminsSuivi chemins;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    // L'accueil porte le parcours de chaque profil eleve (`BlocParcours`).
    final String? demander = chemins.demander;
    return PageShell(
      titre: t.suiviFamille.titre,
      sousTitre: t.suiviFamille.contexte,
      onRetour: () => _retour(context, chemins.accueil),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppPage.largeurReglages),
          child: _bloc(
            ref: ref,
            horsLigne: horsLigne,
            prefixe: 'suivi-famille',
            vide: EmptyState(
              key: const ValueKey<String>('suivi-famille-vide'),
              message: t.suiviFamille.vide,
              icone: AppIcons.creneaux,
              libelleAction: demander == null
                  ? null
                  : t.suiviFamille.faireDemande,
              onAction: demander == null
                  ? null
                  : () => GoRouter.maybeOf(context)?.go(demander),
            ),
            construire: (List<FriseDemande> lues) => PileCartes(
              key: const ValueKey<String>('suivi-famille-contenu'),
              children: <Widget>[
                for (final FriseDemande f in lues)
                  _CarteFrise(frise: f, chemins: chemins),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CarteFrise extends ConsumerWidget {
  const _CarteFrise({required this.frise, required this.chemins});

  final FriseDemande frise;
  final CheminsSuivi chemins;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SuiviDemande? autre = demandeAvecAutreCreneau(ref, frise.demandeId);
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TypeEtapeFrise? courante = frise.courante;
    final String phrase = frise.cloture != null
        ? libelleMotifCloture(frise.cloture!, frise.prenom)
        : courante == null
        ? t.suiviFamille.toutFait
        : t.suiviFamille.etapeCourante(etape: libelleEtape(courante));
    return AppCard(
      key: ValueKey<String>('frise-${frise.demandeId}'),
      entete: Semantics(
        header: true,
        child: TexteSansCoupure(
          t.suiviFamille.carteTitre(dePrenom: deDevant(frise.prenom)),
          style: textes.titleMedium ?? const TextStyle(),
        ),
      ),
      actions: LienFleche(
        key: ValueKey<String>('frise-voir-${frise.demandeId}'),
        libelle: t.suiviFamille.voirSuivi,
        alignerEnFin: true,
        onPress: () =>
            GoRouter.maybeOf(context)?.go(chemins.detail(frise.demandeId)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            phrase,
            key: ValueKey<String>('frise-courante-${frise.demandeId}'),
            style: palette.inkStrong.applyTo(
              textes.bodyLarge ?? const TextStyle(),
            ),
          ),
          // Un autre creneau propose attend la reponse de la famille.
          if (autre != null) ...<Widget>[
            Ecart.vLg,
            BlocContreProposition(demande: autre),
          ] else ...<Widget>[
            Ecart.vMd,
            AutreCreneauRepondu(demandeId: frise.demandeId),
          ],
        ],
      ),
    );
  }
}

/// Le detail d'une demande : la frise de ses etapes.
class FriseDemandePage extends ConsumerWidget {
  /// Cree le detail de [demandeId].
  const FriseDemandePage({
    required this.demandeId,
    this.chemins = CheminsSuivi.tuteur,
    super.key,
  });

  /// Les destinations des liens.
  final CheminsSuivi chemins;

  /// La demande ouverte.
  final String demandeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    FriseDemande? frise;
    for (final FriseDemande f
        in ref.watch(frisesDemandesProvider).value ?? const <FriseDemande>[]) {
      if (f.demandeId == demandeId) frise = f;
    }
    return PageShell(
      titre: frise == null
          ? t.suiviFamille.titre
          : t.suiviFamille.detailTitre(dePrenom: deDevant(frise.prenom)),
      onRetour: () => _retour(context, chemins.liste),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppPage.largeurReglages),
          child: _bloc(
            ref: ref,
            horsLigne: horsLigne,
            prefixe: 'frise-detail',
            vide: _Introuvable(liste: chemins.liste),
            construire: (List<FriseDemande> lues) {
              final Iterable<FriseDemande> trouvees = lues.where(
                (FriseDemande f) => f.demandeId == demandeId,
              );
              return trouvees.isEmpty
                  ? _Introuvable(liste: chemins.liste)
                  : _Frise(frise: trouvees.first, chemins: chemins);
            },
          ),
        ),
      ),
    );
  }
}

class _Introuvable extends StatelessWidget {
  const _Introuvable({required this.liste});

  final String liste;

  @override
  Widget build(BuildContext context) => EmptyState(
    key: const ValueKey<String>('frise-introuvable'),
    message: t.suiviFamille.introuvable,
    icone: AppIcons.creneaux,
    registre: RegistreVide.subi,
    libelleAction: t.suiviFamille.retour,
    onAction: () => GoRouter.maybeOf(context)?.go(liste),
  );
}

class _Frise extends StatelessWidget {
  const _Frise({required this.frise, required this.chemins});

  final FriseDemande frise;
  final CheminsSuivi chemins;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final List<EtapeFrise> etapes = frise.etapes;
    DateTime? precedente;
    bool precedenteJourSeul = false;
    final List<Widget> lignes = <Widget>[];
    for (final (int i, EtapeFrise e) in etapes.indexed) {
      final EtatEtapeFrise etat = frise.etatDe(e.type);
      final DateTime? quand = e.quand;
      // L'intervalle ne se dit qu'entre deux instants franchis ; en jours
      // entiers des que l'un n'a que son jour.
      final String? depuis =
          etat != EtatEtapeFrise.aVenir && quand != null && precedente != null
          ? (e.jourSeul || precedenteJourSeul
                ? intervalleEnJours(precedente, quand)
                : intervalleEntre(precedente, quand))
          : null;
      if (etat != EtatEtapeFrise.aVenir && quand != null) {
        precedente = quand;
        precedenteJourSeul = e.jourSeul;
      }
      lignes.add(
        _LigneFrise(
          key: ValueKey<String>('frise-etape-${e.type.name}'),
          etape: e,
          etat: etat,
          depuis: depuis,
          motif:
              e.type == TypeEtapeFrise.enAttente &&
                  etat == EtatEtapeFrise.enCours
              ? libelleMotifAttente(frise.motifAttente!)
              : null,
          derniere: i == etapes.length - 1,
          rang: i + 1,
          total: etapes.length,
        ),
      );
    }
    return Column(
      key: const ValueKey<String>('frise-contenu'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ...lignes,
        if (frise.cloture != null) ...<Widget>[
          Ecart.vLg,
          _Cloture(frise: frise, chemins: chemins),
        ],
        Ecart.vLg,
        Text(
          t.suiviFamille.fuseau(
            deVille: deFuseau(frise.fuseauIana, cle: 'suiviFamille.fuseau'),
          ),
          key: const ValueKey<String>('frise-fuseau'),
          style: palette
              .encreSecondaireSur(palette.surfaceCanvas)
              .applyTo(textes.bodySmall ?? const TextStyle()),
        ),
      ],
    );
  }
}

class _LigneFrise extends StatelessWidget {
  const _LigneFrise({
    required this.etape,
    required this.etat,
    required this.derniere,
    required this.rang,
    required this.total,
    this.depuis,
    this.motif,
    super.key,
  });

  final EtapeFrise etape;
  final EtatEtapeFrise etat;
  final bool derniere;
  final int rang;
  final int total;
  final String? depuis;
  final String? motif;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final AppInkColor secondaire = palette.encreSecondaireSur(
      palette.surfaceCanvas,
    );
    final (AppIcon icone, bool plein, AppInkColor encre) = switch (etat) {
      EtatEtapeFrise.fait => (AppIcons.succes, true, palette.inkSuccess),
      EtatEtapeFrise.enCours => (AppIcons.horloge, true, palette.inkAccent),
      EtatEtapeFrise.aVenir => (AppIcons.attente, false, secondaire),
    };
    final DateTime? quand = etape.quand;
    final String? instant = quand == null
        ? null
        : etat == EtatEtapeFrise.fait
        ? (etape.jourSeul ? jourSeul(quand) : horodatage(quand))
        : (etape.jourSeul ? datePrevueJour(quand) : datePrevue(quand));
    final String nom = libelleEtape(etape.type);
    final TextStyle titre =
        (etat == EtatEtapeFrise.enCours ? palette.inkAccent : palette.inkStrong)
            .applyTo(
              (etat == EtatEtapeFrise.enCours
                      ? textes.titleMedium
                      : textes.titleSmall) ??
                  const TextStyle(),
            );
    final TextStyle detail = secondaire.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final String etiquette = <String>[
      t.suiviFamille.etapeSurTotal(n: rang, total: total, etape: nom),
      libelleEtat(etat),
      ?instant,
      ?depuis,
      ?motif,
    ].join(', ');
    return Semantics(
      label: etiquette,
      container: true,
      excludeSemantics: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              width: AppSpacing.xxl,
              child: Column(
                children: <Widget>[
                  IconTheme(
                    data: encre.asIconTheme(size: AppSpacing.xxl),
                    child: ExcludeSemantics(
                      child: Icon(icone.resoudre(selectionne: plein)),
                    ),
                  ),
                  if (!derniere)
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: BorderDirectional(
                            start: palette.borderStrong.asBorderSide(),
                          ),
                        ),
                        child: const SizedBox(width: 0),
                      ),
                    ),
                ],
              ),
            ),
            Ecart.hMd,
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: derniere ? 0 : AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(nom, style: titre),
                    Text(libelleEtat(etat), style: detail),
                    if (instant != null)
                      Text(
                        instant,
                        key: ValueKey<String>('frise-quand-${etape.type.name}'),
                        style: detail,
                      ),
                    if (depuis != null)
                      Text(
                        depuis!,
                        key: ValueKey<String>(
                          'frise-depuis-${etape.type.name}',
                        ),
                        style: detail,
                      ),
                    if (motif != null) ...<Widget>[
                      Ecart.vXs,
                      Text(
                        motif!,
                        key: const ValueKey<String>('frise-motif'),
                        style: palette.inkStrong.applyTo(
                          textes.bodyMedium ?? const TextStyle(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// La cloture d'une demande : son motif en clair et ce qui reste possible.
/// « Deja en classe » n'est ni un refus ni une erreur : message neutre, sans
/// piste a suivre.
class _Cloture extends StatelessWidget {
  const _Cloture({required this.frise, required this.chemins});

  final FriseDemande frise;
  final CheminsSuivi chemins;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final MotifClotureFrise motif = frise.cloture!;
    final bool choix =
        frise.peutChoisirAutreCreneau &&
        motif != MotifClotureFrise.dejaEnClasse;
    return Column(
      key: const ValueKey<String>('frise-cloture'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: StatusPill(
            libelle: t.suiviFamille.close.etat,
            ton: motif == MotifClotureFrise.dejaEnClasse
                ? TonEtat.neutre
                : TonEtat.avertissement,
          ),
        ),
        Ecart.vSm,
        Text(
          libelleMotifCloture(motif, frise.prenom),
          key: const ValueKey<String>('frise-cloture-motif'),
          style: palette.inkStrong.applyTo(
            textes.bodyLarge ?? const TextStyle(),
          ),
        ),
        Ecart.vSm,
        Text(
          choix
              ? t.suiviFamille.close.suite(prenom: frise.prenom)
              : t.suiviFamille.close.suiteSansChoix,
          style: palette.inkStrong.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        if (choix) ...<Widget>[
          Ecart.vSm,
          LienFleche(
            key: const ValueKey<String>('frise-cloture-rechoisir'),
            libelle: t.suiviFamille.close.choisirAutre(prenom: frise.prenom),
            alignerEnFin: true,
            onPress: () => unawaited(
              GoRouter.maybeOf(context)
                  ?.push<void>(chemins.choisirPour(frise.eleveId)),
            ),
          ),
        ],
      ],
    );
  }
}
