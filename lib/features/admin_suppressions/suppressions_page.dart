/// Les demandes de suppression de compte, cote direction.
///
/// Une carte par demande : qui, depuis quand, le motif, ce qui reste du. Pour
/// une demande en attente, le geste « Traiter la demande » anonymise le compte.
/// Il engage et ne se defait pas : il passe par une confirmation qui le dit, et
/// le solde restant du y figure.
///
/// Le geste n'est rendu que si le serveur dit la demande traitable
/// (`delai_ecoule`) et qu'aucune seance n'est a venir (le serveur refuse sinon)
/// : sinon la raison le remplace, jamais un bouton grise. L'ecran lit une
/// capacite, jamais un role. Aucun delai calcule ici. Etats : chargement,
/// contenu, vide, erreur, hors ligne, port absent.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/permission_insuffisante.dart';
import '../../core/capacites/port_suppressions_admin.dart';
import '../../core/domain/enums.dart';
import '../../core/finance/format_montant.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/identifiant_insecable.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/confirm_destructive.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/liste_par_pages.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/selecteur_section.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../mfa_controleur/double_verification.dart';
import 'retraits_section.dart';

/// Les demandes de suppression, lues au serveur (`demandes_suppression_page`),
/// la page qui suit ce curseur (nul : la premiere). Relues a chaque ouverture de
/// l'ecran et apres chaque decision.
final suppressionsAdminProvider = FutureProvider.autoDispose
    .family<PageAvecAttente<DemandeSuppressionAdmin>, String?>(
      (Ref ref, String? curseur) =>
          ref.watch(portSuppressionsAdminProvider).lister(curseur: curseur),
      retry: (int _, Object _) => null,
    );

/// Ce que dit la ligne en haut de l'ecran apres un geste.
enum RetourSuppression {
  /// Le compte est anonymise.
  traitee,

  /// La demande n'est plus en attente.
  dejaTraitee,

  /// Le delai de reflexion court encore.
  delaiNonEcoule,

  /// Des seances sont encore prevues.
  seancesRefus,

  /// La demande n'existe plus.
  introuvable,

  /// Le serveur refuse cette personne (direction sans double verification).
  refuse,

  /// La decision n'est pas confirmee.
  echec,

  /// Pas de reseau : rien n'est parti.
  horsLigne,
}

/// Les deux sections de l'ecran.
enum SectionSuppressions {
  /// Les demandes de l'interesse.
  demandes,

  /// Les comptes supprimes par la direction ou un tuteur, a restaurer
  /// pendant le delai.
  supprimes,
}

/// L'ecran « Suppressions de compte ».
class SuppressionsPage extends ConsumerStatefulWidget {
  /// Cree l'ecran.
  const SuppressionsPage({super.key});

  /// La ligne qui dit ce qu'est devenu le dernier geste.
  static const Key retourKey = ValueKey<String>('suppressions-retour');

  /// Le geste « Traiter la demande » de la demande [id].
  static Key traiterKey(String id) =>
      ValueKey<String>('suppression-traiter-$id');

  /// La raison qui remplace le geste, pour la demande [id].
  static Key raisonKey(String id) => ValueKey<String>('suppression-raison-$id');

  @override
  ConsumerState<SuppressionsPage> createState() => _SuppressionsPageState();
}

class _SuppressionsPageState extends ConsumerState<SuppressionsPage> {
  SectionSuppressions _section = SectionSuppressions.demandes;
  String? _enCours;
  RetourSuppression? _retour;
  final PageApresGestes<PageAvecAttente<DemandeSuppressionAdmin>> _gestes =
      PageApresGestes<PageAvecAttente<DemandeSuppressionAdmin>>();

  bool get _horsLigne => ref.read(horsLigneProvider).value ?? false;

  Future<void> _traiter(DemandeSuppressionAdmin d) async {
    if (_enCours != null) return;
    final a = t.admin.suppressions;
    final SituationSuppressionAdmin? s = d.situation;
    final String consequence = <String>[
      a.confirmerConsequence,
      if (s != null && s.soldeDu)
        VersionMagasin.active
            ? '${a.soldeTitre}. ${t.magasin.notification.montantAilleurs}'
            : a.confirmerSolde(
                montant: enchainer(
                  s.montantsDus.map<String>(formaterMontant),
                  ' · ',
                ),
              ),
    ].join(' ');
    final bool oui = await ConfirmDestructive.demander(
      context,
      question: a.confirmerQuestion(nom: _nomComplet(d)),
      consequence: consequence,
      libelleConfirmer: a.confirmerAction,
      libelleAnnuler: a.confirmerRester,
      irreversible: true,
    );
    if (!oui || !mounted) return;
    // Hors ligne, rien ne part.
    if (_horsLigne) {
      setState(() => _retour = RetourSuppression.horsLigne);
      return;
    }
    setState(() {
      _enCours = d.id;
      _retour = null;
    });
    RetourSuppression retour;
    try {
      // En aal1, le code est demande puis le geste rejoue.
      retour = switch (await avecDoubleVerification(
        context,
        ref,
        () => ref.read(portSuppressionsAdminProvider).traiter(d.id),
      )) {
        ResultatTraitementSuppression.traitee => RetourSuppression.traitee,
        ResultatTraitementSuppression.dejaTraitee =>
          RetourSuppression.dejaTraitee,
        ResultatTraitementSuppression.delaiEnCours =>
          RetourSuppression.delaiNonEcoule,
        ResultatTraitementSuppression.seancesAVenir =>
          RetourSuppression.seancesRefus,
        ResultatTraitementSuppression.introuvable =>
          RetourSuppression.introuvable,
      };
    } on PermissionInsuffisante {
      retour = RetourSuppression.refuse;
    } on Object {
      // La reponse a pu se perdre apres l'effacement, reseau coupe compris : la
      // liste est relue.
      retour = RetourSuppression.echec;
    }
    // Dans tous les cas la liste est relue : une decision dont la reponse s'est
    // perdue doit y apparaitre traitee, jamais « non envoyee ».
    ref.invalidate(suppressionsAdminProvider);
    if (!mounted) return;
    setState(() {
      _enCours = null;
      _retour = retour;
      if (retour == RetourSuppression.traitee) {
        _gestes.confirmer(
          (PageAvecAttente<DemandeSuppressionAdmin> p) => p.changee(
            (DemandeSuppressionAdmin x) =>
                x.id == d.id ? x.traitee(le: DateTime.now()) : x,
            attend: (DemandeSuppressionAdmin x) => x.enAttente,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = t.admin.suppressions;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final RetourSuppression? retour = _retour;
    return PageShell(
      titre: a.titre,
      // La section des comptes supprimes porte sa propre phrase de contexte.
      sousTitre: _section == SectionSuppressions.demandes ? a.sousTitre : null,
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppPage.largeurReglages),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SelecteurSection<SectionSuppressions>(
                key: const ValueKey<String>('suppressions-sections'),
                libelle: t.admin.suppressions.retraits.sections,
                valeur: _section,
                onChange: (SectionSuppressions s) =>
                    setState(() => _section = s),
                sections: <Segment<SectionSuppressions>>[
                  Segment<SectionSuppressions>(
                    valeur: SectionSuppressions.demandes,
                    libelle: t.admin.suppressions.retraits.sectionDemandes,
                  ),
                  Segment<SectionSuppressions>(
                    valeur: SectionSuppressions.supprimes,
                    libelle: t.admin.suppressions.retraits.sectionSupprimes,
                  ),
                ],
              ),
              Ecart.vLg,
              if (_section == SectionSuppressions.supprimes)
                const RetraitsSection(nomRole: _nomRole)
              else ...<Widget>[
                if (retour != null)
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Text(
                        _message(retour),
                        key: SuppressionsPage.retourKey,
                        style:
                            (retour == RetourSuppression.traitee
                                    ? palette.inkStrong
                                    : palette.inkAlert)
                                .applyTo(
                                  textes.bodyMedium ?? const TextStyle(),
                                ),
                      ),
                    ),
                  ),
                ListeParPages<PageAvecAttente<DemandeSuppressionAdmin>>(
                  key: const ValueKey<String>('suppressions-bloc'),
                  lecture: suppressionsAdminProvider.call,
                  gestes: _gestes,
                  squelette: const Skeleton.liste(lignes: 3),
                  titreEchec: a.erreur,
                  piedToujours: true,
                  vide: EmptyState(
                    key: const ValueKey<String>('suppressions-vide'),
                    message: a.vide,
                    icone: AppIcons.rienAAfficher,
                    registre: RegistreVide.subi,
                  ),
                  etatEchec: (Object e, VoidCallback? reessayer) {
                    if (e is CapaciteIndisponible) {
                      return EtatSysteme(
                        key: const ValueKey<String>(
                          'suppressions-indisponible',
                        ),
                        nature: NatureEtat.indisponible,
                        titre: a.indisponibleTitre,
                        phrase: a.indisponiblePhrase,
                        dependance: e.dependance,
                      );
                    }
                    if (e is PermissionInsuffisante) {
                      return EtatSysteme(
                        key: const ValueKey<String>('suppressions-refuse'),
                        nature: NatureEtat.echecServeur,
                        phrase: a.refuse,
                      );
                    }
                    return horsLigne
                        ? EtatSansDonnees(
                            key: const ValueKey<String>(
                              'suppressions-sans-donnees',
                            ),
                            quoi: a.sansDonnees,
                            onAction: reessayer,
                          )
                        : EtatSysteme(
                            key: const ValueKey<String>('suppressions-erreur'),
                            nature: NatureEtat.echecServeur,
                            phrase: a.erreur,
                            onAction: reessayer,
                          );
                  },
                  construire: (PageAvecAttente<DemandeSuppressionAdmin> page) =>
                      Column(
                        key: const ValueKey<String>('suppressions-contenu'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (page.attendent > 0) ...<Widget>[
                            Text(
                              a.attente(n: page.attendent),
                              style: textes.titleMedium,
                            ),
                            Ecart.vLg,
                          ],
                          PileCartes(
                            children: <Widget>[
                              for (final DemandeSuppressionAdmin d
                                  in page.lignes)
                                _CarteSuppression(
                                  demande: d,
                                  enCours: _enCours == d.id,
                                  occupe: _enCours != null,
                                  onTraiter: () => unawaited(_traiter(d)),
                                ),
                            ],
                          ),
                        ],
                      ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _message(RetourSuppression r) {
    final a = t.admin.suppressions;
    return switch (r) {
      RetourSuppression.traitee => a.traitee,
      RetourSuppression.dejaTraitee => a.dejaTraitee,
      RetourSuppression.delaiNonEcoule => a.delaiNonEcoule,
      RetourSuppression.seancesRefus => a.seancesRefus,
      RetourSuppression.introuvable => a.introuvable,
      RetourSuppression.refuse => a.refuse,
      RetourSuppression.echec => a.echec,
      RetourSuppression.horsLigne => a.horsLigne,
    };
  }
}

String _nomComplet(DemandeSuppressionAdmin d) => '${d.prenom} ${d.nom}'.trim();

String _nomRole(AppRole? role) => switch (role) {
  AppRole.admin => t.admin.comptes.roleAdmin,
  AppRole.accountant => t.admin.comptes.roleComptable,
  AppRole.controller => t.admin.comptes.roleControleur,
  AppRole.teacher => t.admin.comptes.roleEnseignant,
  AppRole.guardian => t.admin.comptes.roleTuteur,
  AppRole.student => t.admin.comptes.roleEleve,
  AppRole.associe => t.admin.comptes.roleAssocie,
  null => t.admin.comptes.roleInconnu,
};

class _CarteSuppression extends StatelessWidget {
  const _CarteSuppression({
    required this.demande,
    required this.enCours,
    required this.occupe,
    required this.onTraiter,
  });

  final DemandeSuppressionAdmin demande;
  final bool enCours;
  final bool occupe;
  final VoidCallback onTraiter;

  @override
  Widget build(BuildContext context) {
    final a = t.admin.suppressions;
    final DemandeSuppressionAdmin d = demande;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle corps = palette.inkStrong.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final SituationSuppressionAdmin? s = d.situation;
    final String? motif = d.motif;
    final DateTime? annulee = d.annuleeLe;
    final DateTime? traitee = d.traiteeLe;
    final String nom = _nomComplet(d);
    return AppCard(
      key: ValueKey<String>('suppression-${d.id}'),
      entete: OverflowBar(
        alignment: MainAxisAlignment.spaceBetween,
        overflowAlignment: OverflowBarAlignment.start,
        spacing: AppSpacing.sm,
        overflowSpacing: AppSpacing.sm,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(isolerSens(nom), style: textes.titleMedium),
          ),
          switch (d.statut) {
            StatutSuppression.enAttente when d.delaiEcoule => StatusPill(
              libelle: a.etat.aTraiter,
              ton: TonEtat.accent,
            ),
            StatutSuppression.enAttente => StatusPill(
              libelle: a.etat.enAttente,
              ton: TonEtat.avertissement,
            ),
            StatutSuppression.annulee => StatusPill(
              libelle: a.etat.annulee,
              ton: TonEtat.neutre,
            ),
            StatutSuppression.traitee => StatusPill(
              libelle: a.etat.traitee,
              ton: TonEtat.succes,
            ),
          },
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          LigneCleValeur(
            cle: a.matricule,
            valeur: identifiantInsecable(d.matricule),
          ),
          Ecart.vSm,
          LigneCleValeur(cle: a.role, valeur: _nomRole(d.role)),
          Ecart.vSm,
          LigneCleValeur(
            cle: a.demandeeLe,
            valeur: dateAnneeAuBesoin(d.demandeeLe),
          ),
          if (annulee != null) ...<Widget>[
            Ecart.vSm,
            LigneCleValeur(
              cle: a.annuleeLe,
              valeur: dateAnneeAuBesoin(annulee),
            ),
          ],
          if (traitee != null) ...<Widget>[
            Ecart.vSm,
            LigneCleValeur(
              cle: a.traiteeLe,
              valeur: dateAnneeAuBesoin(traitee),
            ),
          ],
          if (motif != null && motif.trim().isNotEmpty) ...<Widget>[
            Ecart.vSm,
            LigneCleValeur(cle: a.motif, valeur: motif.trim()),
          ],
          if (d.enAttente) ...<Widget>[
            // Ce qui reste est dit avant le geste, jamais apres.
            if (s != null && s.soldeDu) ...<Widget>[
              Ecart.vLg,
              BandeauAttention(
                titre: a.soldeTitre,
                message: VersionMagasin.active
                    ? t.magasin.notification.montantAilleurs
                    : a.soldeDetail(
                        montant: enchainer(
                          s.montantsDus.map<String>(formaterMontant),
                          ' · ',
                        ),
                      ),
              ),
            ],
            if (s != null && s.seancesAVenir > 0) ...<Widget>[
              Ecart.vLg,
              BandeauAttention(
                titre: a.seancesTitre,
                message: a.seancesDetail(n: s.seancesAVenir),
              ),
            ],
            if (d.elevesDuFoyer > 0) ...<Widget>[
              Ecart.vLg,
              BandeauAttention(
                titre: a.foyerTitre,
                message: a.foyerDetail(n: d.elevesDuFoyer),
              ),
            ],
            Ecart.vLg,
            // Pendant une decision, les autres gestes ne sont pas rendus.
            if (d.traitable && (enCours || !occupe))
              ActionPrincipale(
                key: SuppressionsPage.traiterKey(d.id),
                libelle: a.traiter,
                niveau: NiveauAction.secondaire,
                enCours: enCours,
                onPress: enCours ? null : onTraiter,
              )
            else if (!d.delaiEcoule)
              Text(
                a.delaiEnCours(
                  date: dateDansLaPhrase(dateAnneeAuBesoin(d.echeanceLe)),
                ),
                key: SuppressionsPage.raisonKey(d.id),
                style: corps,
              ),
          ],
        ],
      ),
    );
  }
}
