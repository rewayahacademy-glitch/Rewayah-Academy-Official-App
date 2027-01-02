// L'onglet « Paiements » de la Finance de la direction. Un paiement recu hors
// de l'application (virement, especes) s'enregistre ici, attribue a un eleve.
//
// Rendu DANS le `PageShell` de `FinancePage`. Lit `PortPaiementsSaisis` : sans
// source, l'onglet dit « Pas encore disponible ». Cinq etats par
// `BlocPolitique` : chargement, contenu (« A regulariser » puis « A jour »),
// vide, erreur, hors ligne.
//
// La fiche de saisie (K-57) : eleve et devise deduits de la ligne touchee,
// montant prerempli avec le reste a payer rendu par la source, reference seule
// saisie (le numero du virement n'est connu que de la personne qui l'a recu).
// L'issue est celle que rend la source, jamais deduite : « Mois regle », « Il
// manque encore », « deja enregistre », refus, ou issue inconnue (D5) ; la cle
// d'idempotence est tiree une fois par fiche, donc « Reessayer » ne compte
// jamais deux fois le meme paiement.
//
// La saisie de la comptabilite n'est creditee qu'apres la validation de la
// direction. L'issue rendue le dit (« Validation demandee », ou refus avec
// motif), et les demandes en attente ou refusees recemment s'affichent
// au-dessus de la liste ; la direction les decide dans l'onglet « A valider ».

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:uuid/uuid.dart';

import '../../../core/admin/personnes_modifiees.dart';
import '../../../core/capacites/capacite_indisponible.dart';
import '../../../core/capacites/port_paiements_saisis.dart';
import '../../../core/capacites/port_validations_finance.dart';
import '../../../core/comptable/statuts_comptable.dart';
import '../../../core/finance/finances_profil.dart';
import '../../../core/finance/format_montant.dart';
import '../../../core/finance/montant.dart';
import '../../../core/i18n/elision.dart';
import '../../../core/i18n/isolat_bidi.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/reseau/service_reseau.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/bandeau_attention.dart';
import '../../../core/widgets/carte_lignes.dart';
import '../../../core/widgets/champ_etiquete.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/lien_fleche.dart';
import '../../../core/widgets/ligne_cle_valeur.dart';
import '../../../core/widgets/menu_actions.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/setting_row.dart';
import '../../../core/widgets/status_pill.dart';
import '../../exporter/exporter.dart';
import '../../listes_imprimees/sources_liste.dart';
import '../../selection_personnes/lien_exporter.dart';
import '../a_valider/a_valider_page.dart'
    show CarteDemandeValidation, attendLaDirection, demandesValidationProvider;
import '../a_valider/decision_validation.dart' show ouvrirDecisionValidation;
import '../reserve_delegation/composants_politique.dart' show BlocPolitique;
import 'factures_mois.dart';
import 'paie_wise.dart';
import 'remboursement_direction.dart';
import 'tarifs_particuliers.dart';

/// Les eleves que la saisie peut viser, rendus par la source.
final FutureProvider<List<ElevePourPaiement>> elevesPourPaiementProvider =
    FutureProvider<List<ElevePourPaiement>>(
      (Ref ref) {
        ref.watch(personnesModifieesProvider);
        return ref.watch(portPaiementsSaisisProvider).eleves();
      },
      // Pas de retentative silencieuse derriere « Reessayer ».
      retry: (int _, Object _) => null,
      dependencies: <ProviderOrFamily>[portPaiementsSaisisProvider],
    );

/// Les paiements saisis qui attendent la direction, ou qu'elle a refuses,
/// rendus par la source (la comptabilite : les siens ; la direction : tous).
final FutureProvider<List<DemandeValidation>> paiementsAValiderProvider =
    FutureProvider<List<DemandeValidation>>(
      (Ref ref) => ref
          .watch(portValidationsFinanceProvider)
          .demandes(
            const FiltreDemandesValidation(
              nature: NatureDemandeValidation.paiementRecu,
            ),
          ),
      retry: (int _, Object _) => null,
      dependencies: <ProviderOrFamily>[portValidationsFinanceProvider],
    );

/// Les remboursements que la direction decide, rendus par la source ; vide pour
/// la comptabilite et sur une base qui ne les connait pas encore.
final FutureProvider<List<DemandeValidation>> remboursementsAValiderProvider =
    FutureProvider<List<DemandeValidation>>(
      (Ref ref) => ref
          .watch(portValidationsFinanceProvider)
          .demandes(
            const FiltreDemandesValidation(
              nature: NatureDemandeValidation.remboursement,
            ),
          ),
      retry: (int _, Object _) => null,
      dependencies: <ProviderOrFamily>[portValidationsFinanceProvider],
    );

/// Le nom affiche d'un eleve : prenom et nom.
String nomElevePaiement(ElevePourPaiement e) {
  final String? nom = e.nom;
  return nom == null || nom.isEmpty ? e.prenom : '${e.prenom} $nom';
}

/// Le montant en unites mineures lu dans [saisie] pour [devise], ou `null`
/// si la saisie n'est pas un montant positif (« 50 », « 50,5 », « 50.50 »).
int? mineurDepuisSaisie(String saisie, String devise) {
  final String s = saisie.trim().replaceAll(' ', '').replaceAll(',', '.');
  final int decimales = decimalesDe(devise);
  final RegExp forme = decimales == 0
      ? RegExp(r'^\d{1,9}$')
      : RegExp('^\\d{1,9}(\\.\\d{1,$decimales})?\$');
  if (!forme.hasMatch(s)) return null;
  final List<String> parties = s.split('.');
  final String fraction = parties.length > 1
      ? parties[1].padRight(decimales, '0')
      : ''.padRight(decimales, '0');
  final int mineur = int.parse('${parties[0]}$fraction');
  return mineur > 0 ? mineur : null;
}

/// La saisie preremplie d'un montant (le reste a payer), vide s'il est nul.
String saisieDepuisMontant(Montant m) {
  if (m.mineur <= 0) return '';
  final int decimales = decimalesDe(m.devise);
  if (decimales == 0) return '${m.mineur}';
  final String chiffres = m.mineur.toString().padLeft(decimales + 1, '0');
  final String entier = chiffres.substring(0, chiffres.length - decimales);
  final String fraction = chiffres.substring(chiffres.length - decimales);
  return int.parse(fraction) == 0 ? entier : '$entier,$fraction';
}

/// Le corps de l'onglet « Paiements ».
class PaiementsBloc extends ConsumerWidget {
  /// Cree le corps.
  const PaiementsBloc({super.key});

  /// La cle de l'etat vide.
  static const Key cleVide = ValueKey<String>('paiements-vide');

  /// La cle de la ligne d'un eleve.
  static Key cleEleve(String id) => ValueKey<String>('paiements-$id');

  /// La cle du menu « ... » d'un eleve remboursable.
  static Key cleMenuEleve(String id) => ValueKey<String>('paiements-menu-$id');

  /// La cle de la carte d'un paiement saisi a valider ou refuse.
  static Key cleDemande(String id) => ValueKey<String>('paiements-demande-$id');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          t.admin.finance.pai.sousTitre,
          style: palette.inkMuted.applyTo(
            textes.bodyLarge ?? const TextStyle(),
          ),
        ),
        Ecart.vXl,
        // Les factures du mois avant la liste : on facture, puis on enregistre
        // ce qui est recu.
        SectionHeader(titre: t.admin.finance.fac.factures),
        Ecart.vMd,
        BlocFacturesMois(
          onEmises: () => ref.invalidate(elevesPourPaiementProvider),
        ),
        Ecart.vSection,
        const BlocTarifsParticuliers(),
        Ecart.vSection,
        // La paie des enseignants par fichier Wise, et les versements notes.
        const BlocPaieWise(),
        Ecart.vSection,
        const _RemboursementsATraiter(),
        const _PaiementsAValider(),
        BlocPolitique<List<ElevePourPaiement>>(
          fournisseur: elevesPourPaiementProvider,
          construire: (List<ElevePourPaiement> eleves) =>
              _Liste(eleves: eleves),
        ),
      ],
    );
  }
}

class _Liste extends ConsumerWidget {
  const _Liste({required this.eleves});

  final List<ElevePourPaiement> eleves;

  Future<void> _ouvrir(
    BuildContext context,
    WidgetRef ref,
    ElevePourPaiement e,
  ) async {
    final bool change = await ouvrirSaisiePaiement(context, e);
    if (change) {
      ref
        ..invalidate(elevesPourPaiementProvider)
        ..invalidate(paiementsAValiderProvider);
    }
  }

  Future<void> _rembourser(
    BuildContext context,
    WidgetRef ref,
    ElevePourPaiement e,
  ) async {
    final bool change = await ouvrirRemboursement(
      context,
      profilId: e.profilId,
      prenom: e.prenom,
    );
    if (change) {
      ref
        ..invalidate(elevesPourPaiementProvider)
        ..invalidate(elevesRemboursablesProvider)
        ..invalidate(paiementsRemboursablesProvider(e.profilId));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = t.admin.finance.pai;
    // FN-115c : « Rembourser » n'existe que pour un eleve que le serveur dit
    // remboursable ; une erreur de lecture n'en montre aucun.
    final Set<String> remboursables =
        ref.watch(elevesRemboursablesProvider).value ?? const <String>{};
    if (eleves.isEmpty) {
      return EmptyState(
        key: PaiementsBloc.cleVide,
        message: p.videTitre,
        invitation: p.videPhrase,
        registre: RegistreVide.subi,
      );
    }
    final List<ElevePourPaiement> dus = <ElevePourPaiement>[
      for (final ElevePourPaiement e in eleves)
        if (!e.aVerifier && e.resteAPayer.mineur > 0) e,
    ];
    final List<ElevePourPaiement> aVerifier = <ElevePourPaiement>[
      for (final ElevePourPaiement e in eleves)
        if (e.aVerifier) e,
    ];
    final List<ElevePourPaiement> aJour = <ElevePourPaiement>[
      for (final ElevePourPaiement e in eleves)
        if (!e.aVerifier && e.resteAPayer.mineur <= 0) e,
    ];
    Widget lignes(List<ElevePourPaiement> liste) => CarteLignes(
      lignes: <Widget>[
        for (final ElevePourPaiement e in liste)
          _ligne(
            context,
            ref,
            e,
            remboursable: remboursables.contains(e.profilId),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: LienExporter(
            sujet: SujetExport.paiement,
            liste: () => sourcePaiements(
              eleves: <ElevePourPaiement>[...dus, ...aVerifier, ...aJour],
              cochees: const <String>{},
              reste: _resteEnMots,
            ),
          ),
        ),
        Ecart.vMd,
        if (dus.isNotEmpty) ...<Widget>[
          SectionHeader(titre: p.aRegulariser, compteur: dus.length),
          lignes(dus),
        ],
        if (dus.isNotEmpty && (aVerifier.isNotEmpty || aJour.isNotEmpty))
          Ecart.vSection,
        if (aVerifier.isNotEmpty) ...<Widget>[
          SectionHeader(
            titre: t.admin.ficheEleve.paiement.aVerifier.pastille,
            compteur: aVerifier.length,
          ),
          lignes(aVerifier),
          if (aJour.isNotEmpty) Ecart.vSection,
        ],
        if (aJour.isNotEmpty) ...<Widget>[
          SectionHeader(titre: p.aJour, compteur: aJour.length),
          lignes(aJour),
        ],
      ],
    );
  }
}

/// Ce qui reste a payer, en mots : le meme sur la ligne et sur le papier.
String _resteEnMots(ElevePourPaiement e) => e.aVerifier
    ? t.admin.ficheEleve.paiement.aVerifier.pastille
    : e.resteAPayer.mineur > 0
    ? formaterMontant(e.resteAPayer)
    : t.admin.finance.pai.aJourValeur;

extension on _Liste {
  Widget _ligne(
    BuildContext context,
    WidgetRef ref,
    ElevePourPaiement e, {
    required bool remboursable,
  }) {
    final p = t.admin.finance.pai;
    final Widget ligne = SettingRow(
      key: PaiementsBloc.cleEleve(e.profilId),
      title: nomElevePaiement(e),
      description: e.matricule,
      value: _resteEnMots(e),
      lien: true,
      onPress: () => _ouvrir(context, ref, e),
    );
    if (!remboursable) return ligne;
    // FN-115c : le menu « ... » en bout de ligne porte « Rembourser » (meme
    // forme que les lignes « A faire » des notifications). Le fond de la
    // ligne court sous le menu, pour un filet de carte egal.
    return ColoredBox(
      color: AppPalette.of(context).surfaceRaised.background,
      child: Row(
        children: <Widget>[
          Expanded(child: ligne),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
            child: MenuActions(
              key: PaiementsBloc.cleMenuEleve(e.profilId),
              points: true,
              objet: nomElevePaiement(e),
              actions: <EntreeAction>[
                EntreeAction(
                  libelle: p.rembourser,
                  onChoix: () => _rembourser(context, ref, e),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Les remboursements qui attendent un geste de la direction : a decider, a
/// envoyer ou a relancer. L'avis d'une demande ouvre cet onglet. Rien tant
/// qu'il n'y en a pas ; une lecture ratee se dit, elle cacherait une demande.
class _RemboursementsATraiter extends ConsumerWidget {
  const _RemboursementsATraiter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = t.remboursement.direction;
    final AsyncValue<List<DemandeValidation>> lecture = ref.watch(
      remboursementsAValiderProvider,
    );
    final List<DemandeValidation> aTraiter = <DemandeValidation>[
      for (final DemandeValidation d
          in lecture.value ?? const <DemandeValidation>[])
        if (attendLaDirection(d)) d,
    ];
    if (aTraiter.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: d.aTraiter, compteur: aTraiter.length),
          for (int i = 0; i < aTraiter.length; i++) ...<Widget>[
            if (i > 0) Ecart.vLg,
            CarteDemandeValidation(
              key: PaiementsBloc.cleDemande(aTraiter[i].id),
              demande: aTraiter[i],
              onOuvrir: () => ouvrirDecisionValidation(context, aTraiter[i]),
            ),
          ],
          Ecart.vSection,
        ],
      );
    }
    final bool ratee =
        lecture.hasError && lecture.error is! CapaciteIndisponible;
    // Hors ligne, le bandeau de la page et la liste des eleves le disent deja.
    if (!ratee || (ref.watch(horsLigneProvider).value ?? false)) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        BandeauAttention(
          titre: d.listeIllisible,
          message: '',
          action: LienFleche(
            libelle: t.admin.finance.pai.reessayer,
            fleche: false,
            alignerEnDebut: true,
            onPress: () => ref.invalidate(remboursementsAValiderProvider),
          ),
        ),
        Ecart.vSection,
      ],
    );
  }
}

/// Le nombre de refus recents montres sous les demandes en attente.
const int _refusMontres = 5;

/// Les paiements en attente de validation, puis les refus recents. Rien tant
/// qu'il n'y en a pas : la liste des eleves, juste dessous, dit deja le
/// chargement, l'erreur et le hors ligne.
class _PaiementsAValider extends ConsumerWidget {
  const _PaiementsAValider();

  Future<void> _ouvrir(
    BuildContext context,
    WidgetRef ref,
    DemandeValidation d,
  ) async {
    final bool change = await ouvrirDecisionValidation(context, d);
    if (change) {
      ref
        ..invalidate(paiementsAValiderProvider)
        ..invalidate(demandesValidationProvider)
        ..invalidate(elevesPourPaiementProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<DemandeValidation> demandes =
        ref.watch(paiementsAValiderProvider).value ??
        const <DemandeValidation>[];
    final List<DemandeValidation> enAttente = <DemandeValidation>[
      for (final DemandeValidation d in demandes)
        if (d.etat == EtatDemandeValidation.enAttente) d,
    ];
    final List<DemandeValidation> refusees = <DemandeValidation>[
      for (final DemandeValidation d in demandes)
        if (d.etat == EtatDemandeValidation.refusee) d,
    ].take(_refusMontres).toList();
    if (enAttente.isEmpty && refusees.isEmpty) return const SizedBox.shrink();
    final p = t.admin.finance.pai;
    Widget cartes(List<DemandeValidation> liste) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < liste.length; i++) ...<Widget>[
          if (i > 0) Ecart.vLg,
          CarteDemandeValidation(
            key: PaiementsBloc.cleDemande(liste[i].id),
            demande: liste[i],
            onOuvrir: () => _ouvrir(context, ref, liste[i]),
          ),
        ],
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (enAttente.isNotEmpty) ...<Widget>[
          SectionHeader(titre: p.enAttente, compteur: enAttente.length),
          cartes(enAttente),
          Ecart.vSection,
        ],
        if (refusees.isNotEmpty) ...<Widget>[
          SectionHeader(titre: p.refusesRecemment, compteur: refusees.length),
          cartes(refusees),
          Ecart.vSection,
        ],
      ],
    );
  }
}

/// Ouvre la fiche de saisie pour [eleve] ; rend vrai si la liste est a
/// relire.
///
/// Avec [reference], la fiche compte sur le solde ce qui reste d'un paiement a
/// verifier (`resteAPayer` de [eleve]) : la reference est remplie et ne se
/// change pas, sinon l'argent serait compte et le paiement resterait ouvert.
/// [doublePossible] : une somme deja saisie, peut-etre le meme argent.
/// [precision] : ce qu'il faut savoir avant d'envoyer.
Future<bool> ouvrirSaisiePaiement(
  BuildContext context,
  ElevePourPaiement eleve, {
  String? reference,
  Montant? doublePossible,
  String? precision,
}) async {
  // La fiche lit le port de la portee de la page.
  final ProviderContainer portee = ProviderScope.containerOf(
    context,
    listen: false,
  );
  bool tarif = false;
  final bool? change = await AppBottomSheet.ouvrir<bool>(
    context,
    titre: reference == null
        ? t.admin.finance.pai.feuilleTitre(prenom: eleve.prenom)
        : t.admin.ficheEleve.paiement.aVerifier.compter,
    constructeur: (BuildContext feuille) => UncontrolledProviderScope(
      container: portee,
      child: FeuillePaiement(
        eleve: eleve,
        // Lot (A) : la fiche se ferme, celle de l'acces offert ou du prix
        // special s'ouvre pour le meme eleve.
        onTarif: reference != null
            ? null
            : () {
                tarif = true;
                Navigator.of(feuille).pop(false);
              },
        reference: reference,
        doublePossible: doublePossible,
        precision: precision,
      ),
    ),
  );
  if (tarif && context.mounted) {
    return ouvrirTarifParticulier(
      context,
      profilId: eleve.profilId,
      prenom: eleve.prenom,
      devise: eleve.resteAPayer.devise,
    );
  }
  return change ?? false;
}

enum _Phase { saisie, envoi, faite, refusee, inconnue }

/// Le contenu de la fiche de saisie d'un paiement.
class FeuillePaiement extends ConsumerStatefulWidget {
  /// Cree la fiche.
  const FeuillePaiement({
    required this.eleve,
    super.key,
    this.onTarif,
    this.reference,
    this.doublePossible,
    this.precision,
  });

  /// L'eleve vise.
  final ElevePourPaiement eleve;

  /// La reference d'un paiement a verifier, imposee ; `null` : saisie libre.
  final String? reference;

  /// Une somme deja saisie sans la reference de ce paiement, ou `null`.
  final Montant? doublePossible;

  /// Ce qu'il faut savoir avant d'envoyer, ou `null`.
  final String? precision;

  /// La cle de l'avertissement « peut-etre le meme argent ».
  static const Key cleDouble = ValueKey<String>('paiement-double');

  /// La cle de la ligne de la reference imposee.
  static const Key cleReferenceImposee = ValueKey<String>(
    'paiement-reference-imposee',
  );

  /// Lot (A) : ouvre « Accès offert ou prix spécial » pour cet eleve ; nul,
  /// l'action n'est pas proposee.
  final VoidCallback? onTarif;

  /// La cle de l'action « Accès offert ou prix spécial ».
  static const Key cleTarif = ValueKey<String>('paiement-tarif');

  /// La cle du champ du montant.
  static const Key cleMontant = ValueKey<String>('paiement-montant');

  /// La cle du champ de la reference.
  static const Key cleReference = ValueKey<String>('paiement-reference');

  /// La cle de la ligne du reste a payer apres un paiement partiel.
  static const Key cleManque = ValueKey<String>('paiement-manque');

  /// La cle du bouton qui enregistre.
  static const Key cleEnregistrer = ValueKey<String>('paiement-enregistrer');

  /// La cle du bandeau « Validation demandee ».
  static const Key cleDemande = ValueKey<String>('paiement-demande');

  @override
  ConsumerState<FeuillePaiement> createState() => _FeuillePaiementState();
}

class _FeuillePaiementState extends ConsumerState<FeuillePaiement> {
  /// Tiree une fois par fiche, rejouee telle quelle a chaque nouvel essai.
  final String _cle = const Uuid().v4();
  late final TextEditingController _montant = TextEditingController(
    text: saisieDepuisMontant(widget.eleve.resteAPayer),
  );
  final TextEditingController _reference = TextEditingController();

  _Phase _phase = _Phase.saisie;
  String? _erreurMontant;
  PaiementEnregistre? _resultat;
  MotifRefusPaiement? _refus;
  int? _mineurEnvoye;
  bool _change = false;

  String get _devise => widget.eleve.resteAPayer.devise;

  @override
  void dispose() {
    _montant.dispose();
    _reference.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    if (_phase == _Phase.envoi) return;
    // Un nouvel essai apres une issue inconnue rejoue la meme saisie : meme
    // cle, meme montant, jamais un second paiement.
    final int? mineur = _phase == _Phase.inconnue
        ? _mineurEnvoye
        : mineurDepuisSaisie(_montant.text, _devise);
    if (mineur == null) {
      setState(() => _erreurMontant = t.admin.finance.pai.erreurMontant);
      return;
    }
    final String reference = widget.reference ?? _reference.text.trim();
    setState(() {
      _phase = _Phase.envoi;
      _erreurMontant = null;
      _mineurEnvoye = mineur;
    });
    try {
      final PaiementEnregistre r = await ref
          .read(portPaiementsSaisisProvider)
          .enregistrer(
            profilId: widget.eleve.profilId,
            montant: Montant(mineur, _devise),
            cle: _cle,
            reference: reference.isEmpty ? null : reference,
          );
      if (!mounted) return;
      setState(() {
        _resultat = r;
        _change = true;
        _phase = _Phase.faite;
      });
    } on RefusPaiement catch (refus) {
      if (!mounted) return;
      setState(() {
        _refus = refus.motif;
        // Le paiement a change depuis la lecture : le dossier se relit.
        if (phraseRefusAVerifier(refus.motif) != null) _change = true;
        _phase = _Phase.refusee;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _change = true;
        _phase = _Phase.inconnue;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = t.admin.finance.pai;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final bool saisie = _phase == _Phase.saisie || _phase == _Phase.envoi;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        LigneCleValeur(cle: p.eleve, valeur: nomElevePaiement(widget.eleve)),
        if (widget.reference case final String reference)
          LigneCleValeur(
            key: FeuillePaiement.cleReferenceImposee,
            cle: t.admin.ficheEleve.paiement.aVerifier.referencePaiement,
            valeur: isolerSens(reference),
          ),
        LigneCleValeur(
          cle: widget.reference == null
              ? p.resteAPayer
              : t.admin.ficheEleve.paiement.aVerifier.reste,
          valeur: widget.eleve.resteAPayer.mineur > 0
              ? formaterMontant(widget.eleve.resteAPayer)
              : p.aJourValeur,
          chiffres: true,
        ),
        Ecart.vLg,
        if (saisie) ...<Widget>[
          if (widget.precision case final String precision) ...<Widget>[
            Text(
              precision,
              style: AppPalette.of(context).inkStrong.applyTo(
                Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
              ),
            ),
            Ecart.vLg,
          ],
          if (_memeArgent() case final String phrase) ...<Widget>[
            BandeauAttention(
              key: FeuillePaiement.cleDouble,
              titre: t.admin.ficheEleve.paiement.aVerifier.doubleOuvertTitre,
              message: phrase,
              ton: TonEtat.avertissement,
            ),
            Ecart.vLg,
          ],
          ChampEtiquete(
            key: FeuillePaiement.cleMontant,
            libelle: p.montantRecu(devise: _devise),
            controller: _montant,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            obligatoire: true,
            aide:
                _erreurMontant ??
                (widget.reference == null
                    ? p.montantAide
                    : t.admin.ficheEleve.paiement.aVerifier.montantAide),
            onChanged: (String _) {
              if (_erreurMontant != null) {
                setState(() => _erreurMontant = null);
              }
            },
          ),
          Ecart.vLg,
          if (widget.reference == null) ...<Widget>[
            ChampEtiquete(
              key: FeuillePaiement.cleReference,
              libelle: p.reference,
              controller: _reference,
              aide: p.referenceAide,
            ),
            Ecart.vLg,
          ],
        ],
        ..._issue(),
        Ecart.vXl,
        _actions(context, horsLigne: horsLigne),
      ],
    );
  }

  /// Avant de compter : cet argent est peut-etre deja saisi, ou deja recu.
  String? _memeArgent() {
    final v = t.admin.ficheEleve.paiement.aVerifier;
    return switch (widget.doublePossible) {
      final Montant m => v.doubleOuvert(montant: sansAncre(formaterMontant(m))),
      null when widget.reference == null && widget.eleve.aVerifier =>
        v.saisieLibre,
      null => null,
    };
  }

  List<Widget> _issue() {
    final p = t.admin.finance.pai;
    final String prenom = widget.eleve.prenom;
    switch (_phase) {
      case _Phase.faite:
        final PaiementEnregistre r = _resultat!;
        switch (r.issue) {
          case IssuePaiement.validationDemandee:
            return <Widget>[
              BandeauAttention(
                key: FeuillePaiement.cleDemande,
                titre: p.demandeTitre,
                message: r.nouveau
                    ? p.demandePhrase(prenom: prenom)
                    : p.demandeDejaFaite,
                ton: TonEtat.avertissement,
              ),
            ];
          case IssuePaiement.refuse:
            return <Widget>[
              BandeauAttention(
                titre: p.refuseTitre,
                message: p.refusePhrase(motif: r.motifRefus ?? ''),
                ton: TonEtat.alerte,
              ),
            ];
          case IssuePaiement.enregistre:
            break;
        }
        final FinancesProfil? f = r.finance;
        final Montant? manque = f?.manque;
        final String message = !r.nouveau
            ? p.dejaEnregistre
            : f?.etat == EtatFinancier.finance
            ? p.moisRegle(dePrenom: deDevant(prenom))
            : manque != null
            ? p.ilManque(dePrenom: deDevant(prenom))
            : p.enregistreSansEtat(prenom: prenom);
        return <Widget>[
          BandeauAttention(
            titre: p.faitTitre,
            message: message,
            ton: TonEtat.succes,
          ),
          if (r.nouveau &&
              f?.etat != EtatFinancier.finance &&
              manque != null) ...<Widget>[
            Ecart.vMd,
            CarteLignes(
              lignes: <Widget>[
                SettingRow(
                  key: FeuillePaiement.cleManque,
                  title: p.resteAPayer,
                  value: formaterMontant(manque),
                ),
              ],
            ),
          ],
        ];
      case _Phase.refusee:
        return <Widget>[
          BandeauAttention(
            titre: p.refusTitre,
            message: _refus == MotifRefusPaiement.droits
                ? p.refusDroits
                : phraseRefusAVerifier(
                        _refus,
                        reste: widget.reference == null
                            ? null
                            : widget.eleve.resteAPayer,
                      ) ??
                      p.refusInvalide,
            ton: TonEtat.alerte,
          ),
        ];
      case _Phase.inconnue:
        return <Widget>[
          BandeauAttention(
            titre: p.inconnuTitre,
            message: p.inconnuPhrase,
            ton: TonEtat.alerte,
          ),
        ];
      case _Phase.saisie:
      case _Phase.envoi:
        return const <Widget>[];
    }
  }

  Widget _actions(BuildContext context, {required bool horsLigne}) {
    final p = t.admin.finance.pai;
    final TextTheme textes = Theme.of(context).textTheme;
    final bool envoi = _phase == _Phase.envoi;
    final bool peutEnvoyer =
        _phase == _Phase.saisie || envoi || _phase == _Phase.inconnue;
    final List<Widget> boutons = <Widget>[];
    Widget? phrase;
    if (!peutEnvoyer) {
      boutons.add(
        ActionPrincipale(
          libelle: p.fermer,
          niveau: NiveauAction.tertiaire,
          onPress: () => Navigator.of(context).pop(_change),
        ),
      );
    } else if (horsLigne) {
      // Hors ligne : rien ne part ; une phrase, pas de bouton grise.
      phrase = Text(
        p.horsLigne,
        style: AppPalette.of(context).inkMuted
            .applyTo(textes.bodyMedium ?? const TextStyle()),
      );
      boutons.add(
        ActionPrincipale(
          libelle: p.fermer,
          niveau: NiveauAction.tertiaire,
          onPress: () => Navigator.of(context).pop(_change),
        ),
      );
    } else {
      final VoidCallback? onTarif = widget.onTarif;
      if (onTarif != null && _phase == _Phase.saisie) {
        boutons.add(
          ActionPrincipale(
            key: FeuillePaiement.cleTarif,
            libelle: t.admin.finance.tarifs.accorder,
            niveau: NiveauAction.secondaire,
            onPress: onTarif,
          ),
        );
      }
      boutons
        ..add(
          ActionPrincipale(
            libelle: p.annuler,
            niveau: NiveauAction.tertiaire,
            onPress: envoi ? null : () => Navigator.of(context).pop(_change),
          ),
        )
        ..add(
          ActionPrincipale(
            key: FeuillePaiement.cleEnregistrer,
            libelle: _phase == _Phase.inconnue
                ? p.reessayer
                : p.enregistrer(dePrenom: deDevant(widget.eleve.prenom)),
            enCours: envoi,
            onPress: _enregistrer,
          ),
        );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (phrase != null) ...<Widget>[phrase, Ecart.vMd],
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          alignment: WrapAlignment.end,
          children: boutons,
        ),
      ],
    );
  }
}
