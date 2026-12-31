/// Les demandes de suppression de compte, cote direction.
///
/// Une ligne par demande (26/12/2026) : qui, ce qui est demande, depuis quand, ou
/// elle en est. Aucun geste depuis la ligne : la toucher ouvre le dossier (le
/// motif, ce qui reste du, le foyer), et le geste « Traiter la demande » y
/// anonymise le compte. Il engage et ne se defait pas : il passe par une
/// confirmation qui le dit, et le solde restant du y figure.
///
/// Le geste n'est rendu que si le serveur dit la demande traitable
/// (`delai_ecoule`) et qu'aucune seance n'est a venir (le serveur refuse sinon)
/// : sinon la raison le remplace, jamais un bouton grise. L'ecran lit une
/// capacite, jamais un role. Aucun delai calcule ici. Etats : chargement,
/// contenu, vide, erreur, hors ligne, port absent.
///
/// La seconde section est celle des comptes supprimes (`retraits_section.dart`).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin/personnes_modifiees.dart';
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/permission_insuffisante.dart';
import '../../core/capacites/port_retraits_comptes.dart';
import '../../core/capacites/port_suppressions_admin.dart';
import '../../core/domain/enums.dart';
import '../../core/finance/format_montant.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/fraicheur/lectures_vivantes.dart' show tirageDePage;
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/identifiant_insecable.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/champ_date.dart' show horlogeFormulairesProvider;
import '../../core/widgets/confirm_destructive.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/liste_par_pages.dart';
import '../../core/widgets/liste_sous_detail.dart';
import '../../core/widgets/page_shell.dart';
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

  /// La ligne de la demande [id] ; la toucher ouvre son dossier.
  static Key ligneKey(String id) => ValueKey<String>('suppression-$id');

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

  /// Le dossier ouvert, demande ou compte supprime ; `null` tous les deux : la
  /// page.
  DemandeSuppressionAdmin? _demande;
  RetraitCompte? _retrait;

  /// Les demandes et les retraits dont le geste attend sa reponse.
  final Set<String> _enCours = <String>{};
  final PageApresGestes<PageAvecAttente<DemandeSuppressionAdmin>> _demandes =
      PageApresGestes<PageAvecAttente<DemandeSuppressionAdmin>>();
  final PageApresGestes<PageCurseur<RetraitCompte>> _retraits =
      PageApresGestes<PageCurseur<RetraitCompte>>();

  /// Les classes que chaque eleve restaure ici avait quittees.
  final Map<String, int> _classesQuittees = <String, int>{};

  void _fermer() => setState(() => _demande = _retrait = null);

  /// Le conteneur et l'avis en haut, pris avant l'attente d'un geste : la liste
  /// est relue, et le resultat se lit, meme si la page a ete quittee (`ref`
  /// leverait une StateError).
  (ProviderContainer, AvisEphemereControleur) _avantAttente() => (
    ProviderScope.containerOf(context, listen: false),
    ref.read(avisEphemereProvider.notifier),
  );

  bool get _horsLigne => ref.read(horsLigneProvider).value ?? false;

  Future<void> _traiter(DemandeSuppressionAdmin d) async {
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
    final (ProviderContainer conteneur, AvisEphemereControleur enHaut) =
        _avantAttente();
    final PortSuppressionsAdmin port = ref.read(portSuppressionsAdminProvider);
    // Hors ligne, rien ne part.
    if (_horsLigne) {
      enHaut.echec(a.horsLigne);
      return;
    }
    setState(() => _enCours.add(d.id));
    final DemandeSuppressionAdmin traitee = d.traitee(le: DateTime.now());
    // La demande telle que la reponse la laisse ; `null` : seule la liste relue
    // le sait.
    DemandeSuppressionAdmin? apres;
    String? echec;
    try {
      // En aal1, le code est demande puis le geste rejoue.
      (apres, echec) = switch (await avecDoubleVerification(
        context,
        ref,
        () => port.traiter(d.id),
      )) {
        ResultatTraitementSuppression.traitee => (traitee, null),
        ResultatTraitementSuppression.dejaTraitee => (null, a.dejaTraitee),
        ResultatTraitementSuppression.delaiEnCours => (null, a.delaiNonEcoule),
        ResultatTraitementSuppression.seancesAVenir => (null, a.seancesRefus),
        ResultatTraitementSuppression.introuvable => (null, a.introuvable),
      };
    } on PermissionInsuffisante {
      (apres, echec) = (d, a.refuse);
    } on Object {
      // La reponse a pu se perdre apres l'effacement, reseau coupe compris : la
      // liste est relue.
      echec = a.echec;
    }
    // Copie pour le compilateur web : tool/compilateur_web/garde.dart.
    final String? phrase = echec;
    // Dans tous les cas la liste est relue : une decision dont la reponse s'est
    // perdue doit y apparaitre traitee, jamais « non envoyee ». Si elle ne se
    // relit pas, elle dit l'heure ou elle a ete lue.
    if (phrase != null) tirageDePage.apresUnGeste();
    conteneur.invalidate(suppressionsAdminProvider);
    phrase == null ? enHaut.reussite(a.traitee) : enHaut.echec(phrase);
    if (!mounted) return;
    setState(() {
      _enCours.remove(d.id);
      if (phrase == null) {
        _demandes.confirmer(
          (PageAvecAttente<DemandeSuppressionAdmin> p) => p.changee(
            (DemandeSuppressionAdmin x) => x.id == d.id ? traitee : x,
            attend: (DemandeSuppressionAdmin x) => x.enAttente,
          ),
        );
      }
      // La liste, ou un autre dossier, ouverts pendant l'attente le restent.
      if (_demande?.id == d.id) _demande = apres;
    });
  }

  Future<void> _restaurer(RetraitCompte r) async {
    if (_enCours.contains(r.retraitId)) return;
    final a = t.admin.suppressions;
    final (ProviderContainer conteneur, AvisEphemereControleur enHaut) =
        _avantAttente();
    final PortRetraitsComptes port = ref.read(portRetraitsComptesProvider);
    if (_horsLigne) {
      enHaut.echec(a.horsLigne);
      return;
    }
    setState(() => _enCours.add(r.retraitId));
    final RetraitCompte restaure = r.restaure(le: DateTime.now());
    RetraitCompte? apres;
    String? echec;
    int classes = 0;
    try {
      // En aal1, le code est demande puis le geste rejoue.
      final ResultatRestauration? x = (await avecDoubleVerification(
        context,
        ref,
        () => port.restaurer(<String>[r.profilId]),
      )).where((ResultatRestauration x) => x.id == r.profilId).firstOrNull;
      if (x != null && x.restaure) {
        apres = restaure;
        classes = x.classesQuittees;
      } else {
        echec = switch (x?.raison) {
          RaisonRefusRetrait.aucunRetrait => a.retraits.refus.aucunRetrait,
          RaisonRefusRetrait.dejaAnonymise => a.retraits.refus.dejaAnonymise,
          RaisonRefusRetrait.etatAvantInconnu =>
            a.retraits.refus.etatAvantInconnu,
          _ => a.retraits.refus.erreur,
        };
      }
    } on PermissionInsuffisante {
      (apres, echec) = (r, a.refuse);
    } on Object {
      // Reseau coupe compris : le compte est peut-etre deja restaure.
      echec = a.retraits.refus.erreur;
    }
    // Copie pour le compilateur web : tool/compilateur_web/garde.dart.
    final String? phrase = echec;
    // Dans tous les cas la liste est relue : une restauration dont la reponse
    // s'est perdue doit y apparaitre. Un compte restaure revient aussi dans
    // Comptes et les autres listes.
    if (phrase != null) tirageDePage.apresUnGeste();
    conteneur
      ..invalidate(retraitsComptesProvider)
      ..read(personnesModifieesProvider.notifier).signaler();
    phrase == null
        ? enHaut.reussite(a.retraits.restaure(deNom: deDevant(nomRetrait(r))))
        : enHaut.echec(phrase);
    if (!mounted) return;
    setState(() {
      _enCours.remove(r.retraitId);
      if (phrase == null) {
        _classesQuittees[r.retraitId] = classes;
        _retraits.confirmer(
          (PageCurseur<RetraitCompte> p) => p.changee(
            (RetraitCompte x) => x.retraitId == r.retraitId ? restaure : x,
          ),
        );
      }
      if (_retrait?.retraitId == r.retraitId) _retrait = apres;
    });
  }

  @override
  Widget build(BuildContext context) {
    final DemandeSuppressionAdmin? demande = _demande;
    final RetraitCompte? retrait = _retrait;
    return ListeSousDetail(
      onRetour: _fermer,
      liste: _page(),
      detail: demande != null
          ? _dossier(
              nom: _nomComplet(demande),
              pastille: _pastille(demande),
              carte: _CarteSuppression(
                demande: demande,
                enCours: _enCours.contains(demande.id),
                onTraiter: () => unawaited(_traiter(demande)),
              ),
            )
          : retrait != null
          ? _dossier(
              nom: nomRetrait(retrait),
              pastille: PastilleRetrait(retrait),
              carte: CarteRetrait(
                retrait: retrait,
                nomRole: _nomRole,
                enCours: _enCours.contains(retrait.retraitId),
                classesQuittees: _classesQuittees[retrait.retraitId] ?? 0,
                onRestaurer: () => unawaited(_restaurer(retrait)),
              ),
            )
          : null,
    );
  }

  /// Le dossier ouvert : qui, ou il en est, puis tout ce qu'on en sait et son
  /// geste.
  Widget _dossier({
    required String nom,
    required Widget pastille,
    required Widget carte,
  }) => PageShell(
    titre: isolerSens(nom),
    onRetour: _fermer,
    child: Align(
      alignment: AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppPage.largeurReglages),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Align(alignment: AlignmentDirectional.centerStart, child: pastille),
            Ecart.vLg,
            carte,
          ],
        ),
      ),
    ),
  );

  Widget _page() {
    final a = t.admin.suppressions;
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
                libelle: a.retraits.sections,
                valeur: _section,
                onChange: (SectionSuppressions s) =>
                    setState(() => _section = s),
                sections: <Segment<SectionSuppressions>>[
                  Segment<SectionSuppressions>(
                    valeur: SectionSuppressions.demandes,
                    libelle: a.retraits.sectionDemandes,
                  ),
                  Segment<SectionSuppressions>(
                    valeur: SectionSuppressions.supprimes,
                    libelle: a.retraits.sectionSupprimes,
                  ),
                ],
              ),
              Ecart.vLg,
              switch (_section) {
                SectionSuppressions.demandes => _sectionDemandes(),
                SectionSuppressions.supprimes => RetraitsSection(
                  nomRole: _nomRole,
                  gestes: _retraits,
                  onOuvrir: (RetraitCompte r) => setState(() => _retrait = r),
                ),
              },
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionDemandes() {
    final a = t.admin.suppressions;
    final bool etroit = AppGabarit.de(context) == Gabarit.mobile;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final DateTime maintenant = ref.watch(horlogeFormulairesProvider)();
    return ListeParPages<PageAvecAttente<DemandeSuppressionAdmin>>(
      key: const ValueKey<String>('suppressions-bloc'),
      lecture: suppressionsAdminProvider.call,
      gestes: _demandes,
      squelette: const Skeleton.liste(lignes: 3),
      titreEchec: a.erreur,
      piedToujours: true,
      vide: EmptyState(
        key: const ValueKey<String>('suppressions-vide'),
        message: a.vide,
        icone: AppIcons.rienAAfficher,
        registre: RegistreVide.subi,
      ),
      etatEchec: (Object e, VoidCallback? reessayer) => switch (e) {
        CapaciteIndisponible(:final String dependance) => EtatSysteme(
          key: const ValueKey<String>('suppressions-indisponible'),
          nature: NatureEtat.indisponible,
          titre: a.indisponibleTitre,
          phrase: a.indisponiblePhrase,
          dependance: dependance,
        ),
        PermissionInsuffisante() => EtatSysteme(
          key: const ValueKey<String>('suppressions-refuse'),
          nature: NatureEtat.echecServeur,
          phrase: a.refuse,
        ),
        _ when horsLigne => EtatSansDonnees(
          key: const ValueKey<String>('suppressions-sans-donnees'),
          quoi: a.sansDonnees,
          onAction: reessayer,
        ),
        _ => EtatSysteme(
          key: const ValueKey<String>('suppressions-erreur'),
          nature: NatureEtat.echecServeur,
          phrase: a.erreur,
          onAction: reessayer,
        ),
      },
      construire: (PageAvecAttente<DemandeSuppressionAdmin> page) => Column(
        key: const ValueKey<String>('suppressions-contenu'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (page.attendent > 0) ...<Widget>[
            Text(
              a.attente(n: page.attendent),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Ecart.vLg,
          ],
          GroupeReglages(
            lignes: <LigneRubrique>[
              for (final DemandeSuppressionAdmin d in page.lignes)
                LigneRubrique(
                  cle: SuppressionsPage.ligneKey(d.id),
                  libelle: isolerSens(_nomComplet(d)),
                  legende: <String>[
                    a.demande,
                    '${_nomRole(d.role)} · '
                        '${jourCourt(d.demandeeLe, maintenant)}',
                  ].join(etroit ? '\n' : ' · '),
                  marque: _pastille(d),
                  onPress: () => setState(() => _demande = d),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static Widget _pastille(DemandeSuppressionAdmin d) {
    final e = t.admin.suppressions.etat;
    final (String libelle, TonEtat ton) = switch (d.statut) {
      StatutSuppression.enAttente when d.delaiEcoule => (
        e.aTraiter,
        TonEtat.accent,
      ),
      StatutSuppression.enAttente => (e.enAttente, TonEtat.avertissement),
      StatutSuppression.annulee => (e.annulee, TonEtat.neutre),
      StatutSuppression.traitee => (e.traitee, TonEtat.succes),
    };
    return StatusPill(libelle: libelle, ton: ton);
  }
}

String _nomComplet(DemandeSuppressionAdmin d) =>
    nomOuEfface('${d.prenom} ${d.nom}', d.matricule);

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
    required this.onTraiter,
  });

  final DemandeSuppressionAdmin demande;
  final bool enCours;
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
    return AppCard(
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
            if (d.traitable)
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
