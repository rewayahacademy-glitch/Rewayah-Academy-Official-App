/// SUPPRIMER-bis : les comptes supprimes, cote direction (Personnes >
/// Suppressions, section « Comptes supprimes »).
///
/// Une ligne par compte (26/12/2026), vingt a la fois avec leur nombre : qui,
/// quand, ou il en est. La toucher ouvre son dossier : par qui, pourquoi, quand
/// son nom s'efface, et « Restaurer », rendu seulement si le serveur le permet
/// (`restaurable`) ; sinon la raison le remplace, jamais un bouton grise. La
/// restauration rouvre le compte, sans remettre l'eleve dans ses classes : la
/// section le dit avant le geste, et le dossier dit combien de classes sont a
/// reprendre (`classes_quittees`). Etats : chargement, contenu, vide, erreur,
/// hors ligne, port absent, refus.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/permission_insuffisante.dart';
import '../../core/capacites/port_retraits_comptes.dart';
import '../../core/domain/enums.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/identifiant_insecable.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/champ_date.dart' show horlogeFormulairesProvider;
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/filter_pill.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/liste_par_pages.dart';
import '../../core/widgets/rangee_filtres.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../mfa_controleur/double_verification.dart';

/// Une page des comptes supprimes, dans un etat. Relue a chaque ouverture et
/// apres chaque restauration.
final retraitsComptesProvider = FutureProvider.autoDispose
    .family<PageCurseur<RetraitCompte>, ({EtatRetraits etat, String? curseur})>(
      (Ref ref, ({EtatRetraits etat, String? curseur}) page) => ref
          .watch(portRetraitsComptesProvider)
          .lister(etat: page.etat, curseur: page.curseur),
      retry: (int _, Object _) => null,
    );

/// La section « Comptes supprimes ».
class RetraitsSection extends ConsumerStatefulWidget {
  /// Cree la section.
  const RetraitsSection({
    required this.nomRole,
    required this.gestes,
    required this.onOuvrir,
    super.key,
  });

  /// Le nom d'un role, tel que la page des suppressions le dit.
  final String Function(AppRole? role) nomRole;

  /// Ce qu'une restauration confirmee a deja change sur la page montree.
  final PageApresGestes<PageCurseur<RetraitCompte>> gestes;

  /// Ouvre le dossier d'un compte.
  final ValueChanged<RetraitCompte> onOuvrir;

  /// La ligne du retrait [retraitId] ; la toucher ouvre son dossier.
  static Key ligneKey(String retraitId) =>
      ValueKey<String>('retrait-$retraitId');

  /// Le geste « Restaurer » du retrait [retraitId].
  static Key restaurerKey(String retraitId) =>
      ValueKey<String>('retrait-restaurer-$retraitId');

  /// Le filtre d'etat [etat].
  static Key filtreKey(EtatRetraits etat) =>
      ValueKey<String>('retraits-filtre-${etat.name}');

  @override
  ConsumerState<RetraitsSection> createState() => _RetraitsSectionState();
}

class _RetraitsSectionState extends ConsumerState<RetraitsSection> {
  EtatRetraits _etat = EtatRetraits.enCours;

  @override
  Widget build(BuildContext context) {
    final a = t.admin.suppressions.retraits;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final DateTime maintenant = ref.watch(horlogeFormulairesProvider)();
    return Column(
      key: const ValueKey<String>('retraits-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(a.contexte, style: _corps(context)),
        Ecart.vLg,
        RangeeFiltres(
          filtres: <Widget>[
            for (final EtatRetraits e in EtatRetraits.values)
              FilterPill(
                key: RetraitsSection.filtreKey(e),
                libelle: _libelleFiltre(e),
                retenue: e == _etat,
                onPress: () => setState(() => _etat = e),
              ),
          ],
        ),
        Ecart.vLg,
        ListeParPages<PageCurseur<RetraitCompte>>(
          key: const ValueKey<String>('retraits-bloc'),
          lecture: (String? curseur) =>
              retraitsComptesProvider((etat: _etat, curseur: curseur)),
          filtre: _etat,
          gestes: widget.gestes,
          squelette: const Skeleton.liste(lignes: 3),
          piedToujours: true,
          titreEchec: a.erreur,
          vide: EmptyState(
            key: const ValueKey<String>('retraits-vide'),
            message: _vide(_etat),
            icone: AppIcons.rienAAfficher,
            registre: RegistreVide.subi,
          ),
          etatEchec: (Object e, VoidCallback? reessayer) => switch (e) {
            CapaciteIndisponible(:final String dependance) => EtatSysteme(
              key: const ValueKey<String>('retraits-indisponible'),
              nature: NatureEtat.indisponible,
              titre: t.admin.suppressions.indisponibleTitre,
              phrase: t.admin.suppressions.indisponiblePhrase,
              dependance: dependance,
            ),
            PermissionInsuffisante() => _refus(reessayer),
            _ when horsLigne => EtatSansDonnees(
              key: const ValueKey<String>('retraits-sans-donnees'),
              quoi: a.sansDonnees,
              onAction: reessayer,
            ),
            _ => EtatSysteme(
              key: const ValueKey<String>('retraits-erreur'),
              nature: NatureEtat.echecServeur,
              phrase: a.erreur,
              onAction: reessayer,
            ),
          },
          construire: (PageCurseur<RetraitCompte> page) => GroupeReglages(
            lignes: <LigneRubrique>[
              for (final RetraitCompte r in page.lignes)
                LigneRubrique(
                  cle: RetraitsSection.ligneKey(r.retraitId),
                  libelle: isolerSens(nomRetrait(r)),
                  legende:
                      '${widget.nomRole(r.role)} · '
                      '${jourCourt(r.retireLe, maintenant)}',
                  marque: PastilleRetrait(r),
                  onPress: () => widget.onOuvrir(r),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// La liste est refusee en aal1 ; la direction saisit son code ici, puis la
  /// liste est relue.
  Widget _refus(VoidCallback? reessayer) {
    final bool monter = peutMonterIci(ref);
    return EtatSysteme(
      key: const ValueKey<String>('retraits-refuse'),
      nature: NatureEtat.echecServeur,
      phrase: t.admin.suppressions.refuse,
      libelleAction: monter ? t.compte.doubleVerification.saisirCode : null,
      onAction: monter
          ? () async {
              if (await demanderDoubleVerification(context)) reessayer?.call();
            }
          : null,
    );
  }

  static String _libelleFiltre(EtatRetraits e) {
    final f = t.admin.suppressions.retraits.filtres;
    return switch (e) {
      EtatRetraits.enCours => f.enCours,
      EtatRetraits.anonymises => f.anonymises,
      EtatRetraits.restaures => f.restaures,
      EtatRetraits.tous => f.tous,
    };
  }

  static String _vide(EtatRetraits e) {
    final v = t.admin.suppressions.retraits.vide;
    return switch (e) {
      EtatRetraits.enCours => v.enCours,
      EtatRetraits.anonymises => v.anonymises,
      EtatRetraits.restaures => v.restaures,
      EtatRetraits.tous => v.tous,
    };
  }
}

/// Le nom de la personne. Il s'efface avec son compte ; le matricule, qui
/// reste, distingue alors deux lignes.
String nomOuEfface(String nom, String matricule) => nom.trim().isNotEmpty
    ? nom.trim()
    : <String>[
        t.admin.suppressions.retraits.nomEfface,
        if (matricule.isNotEmpty) identifiantInsecable(matricule),
      ].join(' · ');

/// Le nom de la personne d'un compte supprime.
String nomRetrait(RetraitCompte r) => nomOuEfface(r.nom, r.matricule);

TextStyle _corps(BuildContext context) =>
    AppPalette.of(context).inkStrong
        .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle());

/// Ou en est un compte supprime.
class PastilleRetrait extends StatelessWidget {
  /// Cree la pastille de [retrait].
  const PastilleRetrait(this.retrait, {super.key});

  /// Le compte.
  final RetraitCompte retrait;

  @override
  Widget build(BuildContext context) {
    final e = t.admin.suppressions.retraits.etat;
    final (String libelle, TonEtat ton) = switch (retrait) {
      RetraitCompte(restaureLe: DateTime()) => (e.restaure, TonEtat.succes),
      RetraitCompte(anonymiseLe: DateTime()) => (e.anonymise, TonEtat.neutre),
      _ => (e.supprime, TonEtat.avertissement),
    };
    return StatusPill(libelle: libelle, ton: ton);
  }
}

/// Ce que dit le dossier d'un compte supprime, et sa restauration.
class CarteRetrait extends StatelessWidget {
  /// Cree la carte.
  const CarteRetrait({
    required this.retrait,
    required this.nomRole,
    required this.enCours,
    required this.classesQuittees,
    required this.onRestaurer,
    super.key,
  });

  /// Le compte.
  final RetraitCompte retrait;

  /// Le nom d'un role, tel que la page des suppressions le dit.
  final String Function(AppRole? role) nomRole;

  /// Vrai : la restauration attend sa reponse.
  final bool enCours;

  /// Les classes que l'eleve restaure avait quittees : a reprendre a la main.
  final int classesQuittees;

  /// Restaure le compte.
  final VoidCallback onRestaurer;

  @override
  Widget build(BuildContext context) {
    final a = t.admin.suppressions.retraits;
    final RetraitCompte r = retrait;
    final String? motif = r.motif?.trim();
    final DateTime? anonymise = r.anonymiseLe;
    final DateTime? restaure = r.restaureLe;
    final bool enAttente = anonymise == null && restaure == null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (r.matricule.isNotEmpty) ...<Widget>[
            LigneCleValeur(
              cle: t.admin.suppressions.matricule,
              valeur: identifiantInsecable(r.matricule),
            ),
            Ecart.vSm,
          ],
          LigneCleValeur(
            cle: t.admin.suppressions.role,
            valeur: nomRole(r.role),
          ),
          Ecart.vSm,
          LigneCleValeur(
            cle: a.supprimeLe,
            valeur: dateAnneeAuBesoin(r.retireLe),
          ),
          Ecart.vSm,
          LigneCleValeur(
            cle: a.par,
            valeur: switch (r.source) {
              SourceRetrait.direction => a.parDirection,
              SourceRetrait.tuteur => a.parTuteur,
            },
          ),
          if (motif != null && motif.isNotEmpty) ...<Widget>[
            Ecart.vSm,
            LigneCleValeur(cle: t.admin.suppressions.motif, valeur: motif),
          ],
          Ecart.vSm,
          if (restaure != null)
            LigneCleValeur(
              cle: a.restaureLe,
              valeur: dateAnneeAuBesoin(restaure),
            )
          else if (anonymise != null)
            LigneCleValeur(
              cle: a.anonymiseLe,
              valeur: dateAnneeAuBesoin(anonymise),
            )
          else
            LigneCleValeur(
              cle: a.anonymisationPrevue,
              valeur: dateAnneeAuBesoin(r.anonymiserLe),
            ),
          if (classesQuittees > 0) ...<Widget>[
            Ecart.vLg,
            BandeauAttention(
              titre: a.classesTitre,
              message: a.classesQuittees(n: classesQuittees),
            ),
          ],
          if (enAttente) ...<Widget>[
            Ecart.vLg,
            if (r.restaurable)
              ActionPrincipale(
                key: RetraitsSection.restaurerKey(r.retraitId),
                libelle: a.restaurer(deNom: deDevant(nomRetrait(r))),
                niveau: NiveauAction.secondaire,
                enCours: enCours,
                onPress: enCours ? null : onRestaurer,
              )
            else
              Text(a.nonRestaurable, style: _corps(context)),
          ],
        ],
      ),
    );
  }
}
