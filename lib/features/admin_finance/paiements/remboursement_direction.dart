// FN-115c (pilote, 02/11/2026) : « Rembourser », dans le menu « ... » de la
// ligne d'un eleve de Finance > Paiements. Directeur, 24/12/2026 : « Ce qui est
// paye est remboursable : demande avec une raison, validee par la direction,
// visible par l'eleve, la famille et la direction. »
//
// La direction choisit le paiement, puis la raison. Sous chaque raison, la somme
// conseillee et ce que devient la classe ; ce qui ne vaut pas pour ce paiement
// dit pourquoi. La suite (somme, classe, motif, reference, seconde confirmation,
// envoi, etape) est celle de « A valider », `decision_remboursement.dart`. Une
// demande deja ouverte se decide dans sa feuille : jamais a deux endroits.
//
// Aucun calcul : sommes et dates viennent du serveur.
//
// Une base d'avant ne connait pas les raisons : la direction y confirme la somme
// que le serveur propose, puis l'application l'envoie, comme avant. Une cle par
// feuille : un double toucher, ou « Reessayer » apres une coupure, ne rembourse
// jamais deux fois. Un envoi note comme refuse ne se rejoue pas d'ici : la meme
// cle rendrait la meme demande, deja close.
//
// Etats : chargement, contenu, vide (« Aucun paiement a rembourser »), erreur,
// hors ligne.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/admin/personnes_modifiees.dart';
import '../../../core/capacites/capacite_indisponible.dart';
import '../../../core/capacites/port_demandes_remboursement.dart';
import '../../../core/capacites/port_remboursements_direction.dart';
import '../../../core/capacites/port_validations_finance.dart';
import '../../../core/finance/format_montant.dart';
import '../../../core/finance/montant.dart';
import '../../../core/fraicheur/avis_ephemere.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/reseau/service_reseau.dart';
import '../../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../../core/tc_horloge/mon_horloge.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/bandeau_attention.dart';
import '../../../core/widgets/choice_card_group.dart';
import '../../../core/widgets/comptable/ligne_activite.dart' show dateComptable;
import '../../../core/widgets/confirm_destructive.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/groupe_reglages.dart';
import '../../../core/widgets/lien_fleche.dart';
import '../../../core/widgets/ligne_cle_valeur.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_pill.dart';
import '../../foyer/demande_remboursement.dart' show phraseCause;
import '../../foyer/remboursement_paiement.dart' show RemboursementIllisible;
import '../a_valider/decision_remboursement.dart';
import '../a_valider/formulaire_remboursement.dart';

/// Les eleves qui ont un paiement remboursable : la capacite du serveur qui
/// montre « Rembourser » sur leur ligne. Une erreur n'en montre aucun.
final FutureProvider<Set<String>> elevesRemboursablesProvider =
    FutureProvider<Set<String>>((Ref ref) {
      ref.watch(personnesModifieesProvider);
      return ref
          .watch(portRemboursementsDirectionProvider)
          .elevesRemboursables();
    });

/// Les paiements d'un eleve, avec ce qu'on peut encore en rendre.
final paiementsRemboursablesProvider = FutureProvider.autoDispose
    .family<List<PaiementRemboursable>, String>(
      (Ref ref, String profilId) =>
          ref.watch(portRemboursementsDirectionProvider).paiements(profilId),
      // Un echec se dit, avec « Reessayer ».
      retry: (int _, Object _) => null,
    );

/// Ouvre la feuille ; vrai si un remboursement est parti.
Future<bool> ouvrirRemboursement(
  BuildContext context, {
  required String profilId,
  required String prenom,
}) async {
  final ProviderContainer portee = ProviderScope.containerOf(
    context,
    listen: false,
  );
  final RemboursementDirect geste = RemboursementDirect(
    portee,
    profilId: profilId,
    prenom: prenom,
  );
  final DemandeValidation? demande =
      await AppBottomSheet.ouvrir<DemandeValidation>(
        context,
        titre: t.admin.finance.pai.rembTitre(prenom: prenom),
        constructeur: (BuildContext _) => LibererAvecLaFeuille(
          objets: <ChangeNotifier>[geste],
          child: UncontrolledProviderScope(
            container: portee,
            child: FeuilleRemboursement(geste: geste),
          ),
        ),
        actions: (BuildContext _) => UncontrolledProviderScope(
          container: portee,
          child: _Pied(geste: geste),
        ),
      );
  // La demande prend la place de la feuille, jamais par-dessus.
  if (demande == null || !context.mounted) return geste.change;
  return await ouvrirDecisionRemboursement(context, demande) || geste.change;
}

/// Vrai si [x] n'est pas une formule payee d'avance : de l'argent qui n'a
/// encore paye aucun mois commence.
bool _inutilise(PaiementRemboursable x) =>
    x.moisCommences == 0 && (x.inutilise?.mineur ?? 0) > 0;

/// « Rembourser » : ce que la direction lit, choisit et ecrit, partage par le
/// corps de la feuille et son pied.
class RemboursementDirect extends GesteRemboursement {
  /// Cree le geste pour l'eleve [profilId] ; ses paiements se lisent aussitot.
  RemboursementDirect(
    ProviderContainer portee, {
    required this.profilId,
    required this.prenom,
  }) : _portee = portee,
       super(portee) {
    _abonnePaiements = portee.listen(
      paiementsRemboursablesProvider(profilId),
      (
        AsyncValue<List<PaiementRemboursable>>? _,
        AsyncValue<List<PaiementRemboursable>> lus,
      ) => _recevoirPaiements(lus),
      fireImmediately: true,
    );
  }

  final ProviderContainer _portee;

  /// L'eleve.
  final String profilId;

  /// Son prenom, dit dans la seconde confirmation.
  final String prenom;

  late final ProviderSubscription<AsyncValue<List<PaiementRemboursable>>>
  _abonnePaiements;
  ProviderSubscription<AsyncValue<PrevisionRemboursement>>? _abonnePrevision;

  AsyncValue<List<PaiementRemboursable>> _lus =
      const AsyncLoading<List<PaiementRemboursable>>();

  /// Les paiements, tels qu'ils se lisent.
  AsyncValue<List<PaiementRemboursable>> get paiementsLus => _lus;

  /// Ceux dont il reste une somme a rendre, le plus recent d'abord. Quand il n'y
  /// en a aucun, ceux dont le serveur dit pourquoi : deja rendu, en route,
  /// conteste aupres de la banque. Une base d'avant ne le dit pas.
  List<PaiementRemboursable> get paiements {
    final List<PaiementRemboursable> lus =
        _lus.value ?? const <PaiementRemboursable>[];
    final List<PaiementRemboursable> aRendre = <PaiementRemboursable>[
      for (final PaiementRemboursable x in lus)
        if (x.remboursable) x,
    ];
    if (aRendre.isNotEmpty) return aRendre;
    return <PaiementRemboursable>[
      for (final PaiementRemboursable x in lus)
        if (x.paiementId != null) x,
    ];
  }

  String? _cleChoisie;

  /// Le paiement choisi : le plus recent d'office. `null` s'il n'y en a pas.
  /// Celui que la direction regarde le reste, meme s'il vient d'etre rendu : la
  /// feuille dit alors pourquoi, elle ne passe pas a un autre.
  PaiementRemboursable? get choisi {
    for (final PaiementRemboursable x
        in _lus.value ?? const <PaiementRemboursable>[]) {
      if (x.cle == _cleChoisie) return x;
    }
    return paiements.firstOrNull;
  }

  /// Vrai quand la direction a demande les paiements plus anciens.
  bool tousLesPaiements = false;

  /// Le paiement dont [prevision] est lue.
  String? _suivi;
  AsyncValue<PrevisionRemboursement>? _prevue;

  /// Ce que le contrat prevoit pour le paiement choisi ; `null` sur une base
  /// d'avant.
  AsyncValue<PrevisionRemboursement>? get previsionLue => _prevue;

  /// Vrai quand le serveur a dit que les montants avaient change et que leur
  /// relecture a echoue : ceux d'avant ne valent plus rien.
  bool get montantsPerimes => _perimee;
  bool _perimee = false;

  /// La meme chose, une fois lue ; `null` tant que des montants perimes n'ont pas
  /// ete relus : aucun nouveau geste ne part sur eux.
  PrevisionRemboursement? get prevision => _perimee ? null : _prevue?.value;

  RaisonRemboursement? _raison;

  /// Le cas choisi ; `null` tant que la direction n'a pas choisi.
  CasRemboursement? get cas {
    for (final CasRemboursement c
        in prevision?.possibles ?? const <CasRemboursement>[]) {
      if (c.raison == _raison) return c;
    }
    return null;
  }

  /// La demande deja ouverte sur ce paiement : elle se decide dans sa feuille.
  String? get demandeOuverte => prevision?.demandeOuverteId;

  /// Ce qui a empeche d'ouvrir cette demande.
  String? erreurOuverture;

  /// Vrai quand la direction peut choisir une raison.
  bool get raisonsLues =>
      prevision != null &&
      demandeOuverte == null &&
      prevision!.reste.mineur > 0;

  void _recevoirPaiements(AsyncValue<List<PaiementRemboursable>> lus) {
    // La demande faite, la feuille ne montre plus qu'elle.
    if (engage || demande != null) return;
    _lus = lus;
    _suivre();
    notifyListeners();
  }

  /// Lit ce que le contrat prevoit pour le paiement choisi.
  void _suivre() {
    final String? id = choisi?.paiementId;
    if (id == _suivi) return;
    _suivi = id;
    _abonnePrevision?.close();
    _abonnePrevision = null;
    _prevue = null;
    _perimee = false;
    _raison = null;
    preparer(null);
    if (id == null) return;
    _abonnePrevision = _portee.listen(previsionRemboursementProvider(id), (
      AsyncValue<PrevisionRemboursement>? _,
      AsyncValue<PrevisionRemboursement> lue,
    ) {
      if (!engage && demande == null) _poserPrevision(lue);
    }, fireImmediately: true);
  }

  void _poserPrevision(AsyncValue<PrevisionRemboursement> lue) {
    _prevue = lue;
    if (lue.hasValue && !lue.isLoading && !lue.hasError) _perimee = false;
    _poserRaison(_raison);
  }

  /// Une raison qui ne vaut plus s'oublie : la direction en choisit une autre.
  void _poserRaison(RaisonRemboursement? raison) {
    _raison = raison;
    final CasRemboursement? c = cas;
    if (c == null) _raison = null;
    preparer(
      c == null || !raisonsLues ? null : RegleSaisie.duCas(c, prevision!),
    );
  }

  /// Un autre paiement : la raison, la somme et les mots repartent de zero.
  void choisirPaiement(String? cle) {
    if (cle == null || cle == choisi?.cle) return;
    _cleChoisie = cle;
    message = null;
    erreurOuverture = null;
    fermee = false;
    _suivre();
    notifyListeners();
  }

  /// Montre aussi les paiements plus anciens.
  void montrerTout() {
    tousLesPaiements = true;
    notifyListeners();
  }

  /// Pourquoi la direction rend cet argent.
  void choisirRaison(RaisonRemboursement? raison) {
    _cleChoisie = choisi?.cle;
    message = null;
    _poserRaison(raison);
  }

  @override
  String get eleveId => profilId;

  /// Relit les paiements.
  void relirePaiements() =>
      _portee.invalidate(paiementsRemboursablesProvider(profilId));

  /// Relit ce que le contrat prevoit.
  void relirePrevision() {
    if (_suivi case final String id) {
      _portee.invalidate(previsionRemboursementProvider(id));
    }
  }

  @override
  Future<void> relirePaiement({bool deZero = false}) async {
    final String? id = _suivi;
    if (id == null || libere) return;
    relirePaiements();
    try {
      await _portee.refresh(previsionRemboursementProvider(id).future);
    } on Object {
      // Les montants montres ne sont plus les bons : la feuille propose de les
      // relire, sous le refus du serveur.
      _perimee = true;
    }
    if (libere) return;
    if (deZero) _raison = null;
    _poserPrevision(_portee.read(previsionRemboursementProvider(id)));
  }

  @override
  void auRepos() {
    if (demande != null) return;
    final AsyncValue<List<PaiementRemboursable>> lus = _abonnePaiements.read();
    if (lus != _lus) _recevoirPaiements(lus);
    final AsyncValue<PrevisionRemboursement>? lue = _abonnePrevision?.read();
    if (lue != null && lue != _prevue) _poserPrevision(lue);
  }

  /// Rend le paiement choisi, avec la raison choisie.
  Future<void> rendreChoisi(BuildContext context) async {
    final String? id = _suivi;
    final RaisonRemboursement? raison = _raison;
    if (id == null || raison == null) return;
    await rendre(context, paiementId: id, raison: raison, eleve: prenom);
  }

  /// La demande deja ouverte, lue avant que sa feuille ne prenne la place de
  /// celle-ci ; `null` si elle ne s'ouvre pas : la feuille dit pourquoi.
  Future<DemandeValidation?> lireDemande() async {
    final String? id = demandeOuverte;
    if (id == null || enCours) return null;
    enCours = true;
    erreurOuverture = null;
    notifyListeners();
    try {
      if (await chercher(id) case final DemandeValidation d) return d;
      message = t.remboursement.direction.rendre.demandeDecidee;
      await relirePaiement();
    } on Object {
      erreurOuverture = t.remboursement.direction.rendre.demandeIllisible;
    } finally {
      enCours = false;
      if (!libere) {
        auRepos();
        notifyListeners();
      }
    }
    return null;
  }

  // --- Une base d'avant : ni raison, ni choix pour la classe. ---

  /// Tiree une fois par feuille, rejouee telle quelle a chaque nouvel essai.
  final String _cleSansRaison = const Uuid().v4();
  String? _envoiSansRaison;
  bool _questionSansRaison = false;

  /// Ce que l'envoi a donne sur une base d'avant.
  IssueRemboursement? issueSansRaison;

  /// Vrai quand le serveur ne connait pas encore les raisons.
  bool get sansRaison => choisi != null && choisi!.paiementId == null;

  /// Vrai quand un appui a un sens sur une base d'avant : une somme a rendre, ou
  /// une reponse qui n'est pas arrivee.
  bool get peutRendreSansRaison =>
      sansRaison &&
      !fermee &&
      issueSansRaison == null &&
      (inconnue || choisi!.remboursable);

  /// Rend la somme que le serveur propose pour [paiement].
  ///
  /// Seconde confirmation : garde-fou demande par le directeur le 02/11/2026
  /// contre un remboursement par accident. « Annuler » a le focus. Une demande
  /// deja confirmee, reprise apres une coupure, repart telle quelle.
  Future<void> rendreSansRaison(
    BuildContext context,
    PaiementRemboursable paiement,
  ) async {
    if (enCours || _questionSansRaison) return;
    if (_envoiSansRaison == null) {
      final p = t.admin.finance.pai;
      _questionSansRaison = true;
      final bool oui = await ConfirmDestructive.demander(
        context,
        question: p.rembQuestion(
          montant: formaterMontant(paiement.propose),
          prenom: prenom,
        ),
        consequence: p.rembSansRetour,
        libelleConfirmer: p.rembOui,
        annulerParDefaut: true,
      );
      _questionSansRaison = false;
      if (!oui || libere) return;
    }
    enCours = true;
    inconnue = false;
    message = null;
    // La feuille reste sur ce paiement, meme s'il n'y a plus rien a en rendre.
    _cleChoisie = paiement.cle;
    notifyListeners();
    final PortRemboursementsDirection port = _portee.read(
      portRemboursementsDirectionProvider,
    );
    try {
      // La meme cle a chaque essai : le serveur rend la meme demande.
      final String envoi = _envoiSansRaison ??= await port.confirmer(
        commandeId: paiement.commandeId!,
        profilId: profilId,
        montant: paiement.propose,
        cle: _cleSansRaison,
      );
      issueSansRaison = await port.envoyer(envoi);
      change = true;
    } on RefusRemboursement catch (e) {
      await _refuserSansRaison(e, paiement);
    } on CapaciteIndisponible {
      // Sans demande enregistree, rien n'a pu partir.
      if (_envoiSansRaison == null) {
        message = t.remboursement.direction.manque.panne;
      } else {
        inconnue = true;
      }
    } on Object {
      inconnue = true;
    } finally {
      enCours = false;
      relireRemboursements(_portee);
      if (!libere) {
        if (!inconnue) auRepos();
        notifyListeners();
      } else {
        _direEnHaut(paiement);
      }
    }
  }

  /// La feuille s'est fermee pendant l'envoi : l'issue se dit en haut de
  /// l'ecran. Quand elle est inconnue, « Reessayer » n'est plus la : la phrase
  /// dit ou regarder, elle ne promet pas de reprise.
  void _direEnHaut(PaiementRemboursable paiement) {
    final p = t.admin.finance.pai;
    final AvisEphemereControleur avis = _portee.read(
      avisEphemereProvider.notifier,
    );
    switch (issueSansRaison) {
      case IssueRemboursement.envoye || IssueRemboursement.rembourse:
        avis.reussite('${p.rembEnvoyeTitre}. ${p.rembEnvoyePhrase}');
      case IssueRemboursement.refuse:
        avis.echec('${p.rembRefuseTitre}. ${p.rembRefusePhrase}');
      case null:
        avis.echec(
          message ??
              p.rembInconnuFerme(
                montant: formaterMontant(paiement.propose),
                prenom: prenom,
              ),
        );
    }
  }

  /// Le serveur a refuse de rendre [paiement] : rien n'est enregistre. La somme a
  /// pu changer depuis l'ouverture : elle est relue, et rien ne part sans que la
  /// direction l'ait lue.
  Future<void> _refuserSansRaison(
    RefusRemboursement e,
    PaiementRemboursable paiement,
  ) async {
    final m = t.remboursement.direction.manque;
    if (e.motif == MotifRefusRemboursement.acces) {
      message = m.acces;
      fermee = true;
      return;
    }
    message = m.panne;
    if (libere) return;
    try {
      final List<PaiementRemboursable> lus = await _portee.refresh(
        paiementsRemboursablesProvider(profilId).future,
      );
      for (final PaiementRemboursable x in lus) {
        if (x.cle != paiement.cle || x.propose == paiement.propose) continue;
        message = x.remboursable ? m.sommeChangee : m.plusRien;
      }
    } on Object {
      // La somme ne se relit pas non plus : « dans un moment » reste vrai.
    }
  }

  @override
  void dispose() {
    _abonnePaiements.close();
    _abonnePrevision?.close();
    super.dispose();
  }
}

/// Le contenu de la feuille « Rembourser ».
class FeuilleRemboursement extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleRemboursement({required this.geste, super.key});

  /// Ce que la direction lit, choisit et ecrit.
  final RemboursementDirect geste;

  /// La cle du bouton qui rembourse, sur une base d'avant.
  static const Key cleConfirmer = ValueKey<String>('remboursement-confirmer');

  /// La cle du montant propose, sur une base d'avant.
  static const Key clePropose = ValueKey<String>('remboursement-propose');

  /// La cle du bandeau « Remboursement envoye », sur une base d'avant.
  static const Key cleEnvoye = ValueKey<String>('remboursement-envoye');

  /// La cle du bandeau d'un envoi note comme refuse, sur une base d'avant.
  static const Key cleNonConfirme = ValueKey<String>(
    'remboursement-non-confirme',
  );

  /// La cle de l'etat vide.
  static const Key cleVide = ValueKey<String>('remboursement-vide');

  /// La cle de « Voir la demande ».
  static const Key cleVoirDemande = ValueKey<String>(
    'remboursement-voir-demande',
  );

  /// La cle de « Voir les paiements plus anciens ».
  static const Key clePlusAnciens = ValueKey<String>(
    'remboursement-plus-anciens',
  );

  /// La cle d'un paiement a choisir.
  static Key clePaiement(String cle) =>
      ValueKey<String>('remboursement-paiement-$cle');

  /// La cle d'une raison a choisir.
  static Key cleRaison(RaisonRemboursement r) =>
      ValueKey<String>('remboursement-raison-${r.name}');

  /// La cle d'une raison qui ne vaut pas, avec sa cause.
  static Key cleImpossible(RaisonRemboursement r) =>
      ValueKey<String>('remboursement-non-${r.name}');

  @override
  ConsumerState<FeuilleRemboursement> createState() =>
      _FeuilleRemboursementState();
}

class _FeuilleRemboursementState extends ConsumerState<FeuilleRemboursement> {
  /// Au-dela, les paiements plus anciens s'ouvrent sur demande.
  static const int _recents = 3;

  final GlobalKey _saisie = GlobalKey();

  void _choisirRaison(ReponseChoix r) {
    widget.geste.choisirRaison(
      RaisonRemboursement.deCode(r.valeurs.firstOrNull),
    );
    // La somme et la suite s'ouvrent sous les cartes : elles viennent a l'ecran.
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      final BuildContext? cible = _saisie.currentContext;
      if (cible == null || !cible.mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          cible,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // Les dates du contrat sont au fuseau du profil.
    ref.watch(monHorlogeProvider);
    return ListenableBuilder(
      listenable: widget.geste,
      builder: (BuildContext context, Widget? _) {
        final RemboursementDirect g = widget.geste;
        if (g.demande != null) return DemandeDecidee(geste: g);
        return AbsorbPointer(
          absorbing: g.verrouille,
          child: ExcludeFocus(
            excluding: g.verrouille,
            child: _contenu(context),
          ),
        );
      },
    );
  }

  Widget _contenu(BuildContext context) {
    final RemboursementDirect g = widget.geste;
    final AsyncValue<List<PaiementRemboursable>> lus = g.paiementsLus;
    if (!lus.hasValue) {
      return lus.hasError
          ? RemboursementIllisible(
              enCours: lus.isLoading,
              onRelire: g.relirePaiements,
            )
          : const Skeleton.liste();
    }
    final PaiementRemboursable? choisi = g.choisi;
    if (choisi == null) {
      final p = t.admin.finance.pai;
      // Une base d'avant compte ensemble l'argent rendu et celui que la banque
      // retient : la phrase vaut pour les deux.
      final bool sorti = lus.requireValue.any(
        (PaiementRemboursable x) => x.dejaRendu != null,
      );
      return EmptyState(
        key: FeuilleRemboursement.cleVide,
        message: sorti ? p.rembRienMaintenant : p.rembAucun,
        registre: RegistreVide.subi,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ..._cartes(g.paiements, choisi),
        ..._detail(context, choisi),
        if (g.sansRaison) ...<Widget>[Ecart.vLg, ?_issue()] else ...<Widget>[
          Ecart.vXl,
          ..._prevision(context),
        ],
      ],
    );
  }

  /// Les paiements, quand il y en a plusieurs : les plus recents, puis les
  /// autres sur demande.
  List<Widget> _cartes(
    List<PaiementRemboursable> paiements,
    PaiementRemboursable choisi,
  ) {
    final p = t.admin.finance.pai;
    final RemboursementDirect g = widget.geste;
    final bool envoi =
        g.sansRaison && (g.verrouille || g.issueSansRaison != null);
    final bool seul = paiements.every(
      (PaiementRemboursable x) => x.cle == choisi.cle,
    );
    if (seul || envoi) return const <Widget>[];
    // Un seul de plus se montre tout de suite : le lien prendrait sa place.
    final bool tous =
        g.sansRaison || g.tousLesPaiements || paiements.length <= _recents + 1;
    return <Widget>[
      ChoiceCardGroup(
        // Un paiement qui n'a plus rien a rendre sort de la liste : les cartes
        // repartent de celui que la feuille montre.
        key: ValueKey<String>(
          paiements.map((PaiementRemboursable x) => x.cle).join(' '),
        ),
        compacte: !g.sansRaison,
        options: <OptionChoix>[
          for (final PaiementRemboursable x
              in tous ? paiements : paiements.take(_recents))
            OptionChoix(
              valeur: x.cle,
              libelle: p.rembPaiement(date: dateComptable(x.payeLe)),
              description: _somme(x),
              cle: FeuilleRemboursement.clePaiement(x.cle),
            ),
        ],
        valeurInitiale: ReponseChoix(valeurs: <String>{choisi.cle}),
        autoriserSaisieLibre: false,
        onChange: (ReponseChoix r) => g.choisirPaiement(r.valeurs.firstOrNull),
      ),
      if (!tous)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: LienFleche(
            key: FeuilleRemboursement.clePlusAnciens,
            libelle: t.remboursement.direction.rendre.plusAnciens,
            fleche: false,
            alignerEnDebut: true,
            onPress: g.montrerTout,
          ),
        ),
      Ecart.vLg,
    ];
  }

  /// Ce qui distingue un paiement des autres.
  String _somme(PaiementRemboursable x) {
    final Montant? reste = x.reste;
    if (reste == null) return formaterMontant(x.propose);
    return reste == x.paye
        ? formaterMontant(x.paye)
        : t.remboursement.direction.rendre.reste(
            paye: formaterMontant(x.paye),
            reste: formaterMontant(reste),
          );
  }

  List<Widget> _detail(BuildContext context, PaiementRemboursable x) {
    final p = t.admin.finance.pai;
    final bool sansRaison = widget.geste.sansRaison;
    final PrevisionRemboursement? lue = widget.geste.prevision;
    // Lu apres la liste : ce qui reste est plus recent ici.
    final bool perimes = widget.geste.montantsPerimes;
    final Montant? reste = perimes ? null : lue?.reste ?? x.reste;
    final Montant? deja = perimes ? null : _dejaRendu(x, lue);
    final String? regle = _regle(x);
    return <Widget>[
      LigneCleValeur(
        cle: p.rembPaiement(date: dateComptable(x.payeLe)),
        valeur: x.reference.isEmpty && !x.parCarte
            ? t.remboursement.direction.rendre.aLaMain
            : x.reference,
      ),
      LigneCleValeur(
        cle: p.rembPaye,
        valeur: formaterMontant(x.paye),
        chiffres: true,
      ),
      if (x.regle == RegleRemboursement.delai && x.prixSeance != null)
        LigneCleValeur(
          cle: p.rembSeances,
          // Sans seance suivie, le serveur ne donne pas de prix : « 0 × 0 $ »
          // dirait qu'une seance ne coute rien.
          valeur: x.seancesSuivies == 0
              ? '0'
              : p.rembFois(
                  n: x.seancesSuivies,
                  prix: formaterMontant(x.prixSeance!),
                ),
          chiffres: true,
        ),
      if (x.regle == RegleRemboursement.prepaiement &&
          x.prixMensuel != null &&
          !_inutilise(x))
        LigneCleValeur(
          cle: p.rembMois,
          valeur: p.rembFois(
            n: x.moisCommences,
            prix: formaterMontant(x.prixMensuel!),
          ),
          chiffres: true,
        ),
      if (deja != null)
        LigneCleValeur(
          cle: p.rembDejaRendu,
          valeur: formaterMontant(deja),
          chiffres: true,
        ),
      // Chaque raison a sa somme : une seule « juste » ne se dit que sur une
      // base qui ne connait pas les raisons.
      if (sansRaison)
        LigneCleValeur(
          key: FeuilleRemboursement.clePropose,
          cle: p.rembPropose,
          valeur: formaterMontant(x.propose),
          chiffres: true,
          valeurForte: true,
        )
      else if (reste != null && reste != x.paye)
        LigneCleValeur(
          cle: t.remboursement.direction.reste,
          valeur: formaterMontant(reste),
          chiffres: true,
          valeurForte: true,
        ),
      if (regle != null) ...<Widget>[
        Ecart.vSm,
        Text(
          regle,
          style: AppPalette.of(context).inkMuted.applyTo(
            Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
          ),
        ),
      ],
    ];
  }

  /// Ce qui est deja rendu ou en route. La liste compte ce qui est en route ; la
  /// prevision [lue], plus recente, connait ce qui vient d'etre rendu. Pour un
  /// paiement conteste, le serveur y compte l'argent que la banque retient :
  /// personne ne l'a rendu, il ne se dit pas ici. Tant que rien ne le distingue,
  /// un paiement sans reste ne dit pas « deja rendu ».
  Montant? _dejaRendu(PaiementRemboursable x, PrevisionRemboursement? lue) {
    final Montant? liste = x.dejaRendu;
    if (lue == null) return x.remboursable ? liste : null;
    if (lue.contestee) return null;
    return lue.dejaRendu.mineur > (liste?.mineur ?? 0) ? lue.dejaRendu : liste;
  }

  /// Ce que cet argent a deja paye. Sur une base d'avant, un paiement sans reste
  /// n'est montre que sous le refus du serveur, qui le dit.
  String? _regle(PaiementRemboursable x) {
    final p = t.admin.finance.pai;
    if (widget.geste.sansRaison && !x.remboursable) return null;
    return switch (x.regle) {
      RegleRemboursement.delai => LibellesGroupe.insecable(
        p.rembRegleDelai(jours: x.delaiJours ?? 0),
      ),
      RegleRemboursement.prepaiement =>
        _inutilise(x) ? p.rembRegleInutilise : p.rembReglePrepaiement,
      // Le serveur dit lequel des deux cas c'est ; sans sa reponse, la phrase
      // vaut pour les deux.
      RegleRemboursement.garantie => switch (x.pourUneDemande) {
        true => p.rembRegleGarantie,
        false => p.rembRegleInutilise,
        null => p.rembReglePasServi,
      },
      // Le contrat ne prevoit rien, mais la direction peut encore choisir de
      // rendre : les raisons le disent.
      _ => null,
    };
  }

  /// Ce que le contrat prevoit, raison par raison.
  List<Widget> _prevision(BuildContext context) {
    final RemboursementDirect g = widget.geste;
    final AsyncValue<PrevisionRemboursement>? lue = g.previsionLue;
    final PrevisionRemboursement? prevision = g.prevision;
    if (prevision == null) {
      return <Widget>[
        if (lue?.hasError ?? false)
          RemboursementIllisible(
            enCours: lue!.isLoading,
            onRelire: g.relirePrevision,
          )
        else
          const Skeleton.liste(),
      ];
    }
    final d = t.remboursement.direction;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle fort = palette.inkStrong.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    if (g.demandeOuverte != null) {
      return <Widget>[Text(d.rendre.demandeOuverte, style: fort)];
    }
    if (!g.raisonsLues) {
      return <Widget>[
        Text(
          phraseCause(
            prevision.impossibles.firstOrNull?.cause,
            prevision: prevision,
          ),
          style: fort,
        ),
      ];
    }
    final TextStyle titre = palette.inkStrong.applyTo(
      textes.titleSmall ?? const TextStyle(),
    );
    return <Widget>[
      ..._raisons(prevision, titre),
      ..._suite(prevision, palette, textes.bodyMedium ?? const TextStyle()),
      if (prevision.impossibles.isNotEmpty) ...<Widget>[
        Ecart.vXl,
        Semantics(
          header: true,
          child: Text(t.remboursement.demande.ailleurs.titre, style: titre),
        ),
        Ecart.vMd,
        GroupeReglages(
          lignes: <LigneRubrique>[
            for (final CasRemboursement c in prevision.impossibles)
              LigneRubrique(
                cle: FeuilleRemboursement.cleImpossible(c.raison),
                libelle: libelleRaisonDirection(c.raison),
                legende: phraseCause(
                  c.cause,
                  prevision: prevision,
                  finLe: c.finLe,
                ),
              ),
          ],
        ),
      ],
    ];
  }

  /// Les raisons qui valent, en cartes.
  List<Widget> _raisons(PrevisionRemboursement p, TextStyle titre) {
    final CasRemboursement? choisi = widget.geste.cas;
    final List<CasRemboursement> possibles = p.possibles;
    return <Widget>[
      Semantics(
        header: true,
        child: Text(t.remboursement.direction.rendre.question, style: titre),
      ),
      Ecart.vMd,
      ChoiceCardGroup(
        // Un autre paiement, ou d'autres raisons : le choix repart de zero.
        key: ValueKey<String>(
          <String>[
            p.paiementId,
            for (final CasRemboursement c in possibles) c.raison.code,
          ].join(' '),
        ),
        compacte: true,
        autoriserSaisieLibre: false,
        valeurInitiale: choisi == null
            ? null
            : ReponseChoix(valeurs: <String>{choisi.raison.code}),
        options: <OptionChoix>[
          for (final CasRemboursement c in possibles)
            OptionChoix(
              cle: FeuilleRemboursement.cleRaison(c.raison),
              valeur: c.raison.code,
              libelle: libelleRaisonDirection(c.raison),
              description: _prevu(c, p),
            ),
        ],
        onChange: _choisirRaison,
      ),
    ];
  }

  /// La somme conseillee, puis ce que devient la classe.
  String _prevu(CasRemboursement c, PrevisionRemboursement p) {
    final d = t.remboursement.direction;
    final RegleSaisie regle = RegleSaisie.duCas(c, p);
    final String? classe = regle.choixClasse
        ? (p.enClasse ? d.rendre.choisirClasse : d.rendre.choisirSansClasse)
        : phraseClasse(regle);
    return <String>[
      if (regle.conseille.mineur > 0)
        d.rendre.conseillee(montant: formaterMontant(regle.conseille))
      else
        phraseCalcul(regle, dansDelai: p.dansDelai),
      ?classe,
    ].join('\n');
  }

  /// Une fois la raison choisie : d'ou vient la somme conseillee, ou les faits
  /// qui aident a la choisir, puis ce que la direction ecrit.
  List<Widget> _suite(
    PrevisionRemboursement p,
    AppPalette palette,
    TextStyle style,
  ) {
    final CasRemboursement? c = widget.geste.cas;
    final SaisieRemboursement? saisie = widget.geste.saisie;
    if (c == null || saisie == null) return const <Widget>[];
    final List<Widget> reperes = <Widget>[
      if (saisie.regle.conseille.mineur > 0) ...<Widget>[
        Text(
          phraseCalcul(saisie.regle, dansDelai: p.dansDelai),
          style: palette.inkMuted.applyTo(style),
        ),
        if (c.creditParrainage != null) Ecart.vXs,
      ],
      ...reperesRemboursement(
        context,
        faits: c.faits,
        credit: c.creditParrainage,
      ),
    ];
    return <Widget>[
      Ecart.vXl,
      Column(
        key: _saisie,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (reperes.isNotEmpty) ...<Widget>[...reperes, Ecart.vLg],
          ChampsRemboursement(saisie: saisie),
        ],
      ),
    ];
  }

  /// Ce que l'envoi a donne sur une base d'avant ; `null` avant lui.
  Widget? _issue() {
    final p = t.admin.finance.pai;
    final RemboursementDirect g = widget.geste;
    return switch (g.issueSansRaison) {
      IssueRemboursement.envoye ||
      IssueRemboursement.rembourse => BandeauAttention(
        key: FeuilleRemboursement.cleEnvoye,
        titre: p.rembEnvoyeTitre,
        message: p.rembEnvoyePhrase,
        ton: TonEtat.succes,
      ),
      // Cette base note « refuse » aussi quand la reponse s'est perdue.
      IssueRemboursement.refuse => BandeauAttention(
        key: FeuilleRemboursement.cleNonConfirme,
        titre: p.rembRefuseTitre,
        message: p.rembRefusePhrase,
        ton: TonEtat.avertissement,
      ),
      // Personne ne sait encore : ni « refuse », ni « envoye ».
      null when g.inconnue => BandeauAttention(
        titre: p.rembErreur,
        message: '',
        ton: TonEtat.avertissement,
      ),
      null => null,
    };
  }
}

/// Le pied de la feuille : les memes boutons que « A valider » une fois les
/// raisons lues ; sinon « Voir la demande », ou « Rembourser » sur une base
/// d'avant. Il reste au-dessus du clavier.
class _Pied extends ConsumerWidget {
  const _Pied({required this.geste});

  final RemboursementDirect geste;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    return ListenableBuilder(
      listenable: geste,
      builder: (BuildContext context, Widget? _) =>
          geste.demande != null || geste.raisonsLues
          ? PiedRemboursement(
              geste: geste,
              rendre: geste.rendreChoisi,
              invite: t.remboursement.direction.manque.raison,
            )
          : _simple(context, horsLigne: horsLigne),
    );
  }

  Future<void> _voir(BuildContext context) async {
    final DemandeValidation? demande = await geste.lireDemande();
    if (demande != null && context.mounted) Navigator.of(context).pop(demande);
  }

  Widget _simple(BuildContext context, {required bool horsLigne}) {
    final p = t.admin.finance.pai;
    final RemboursementDirect g = geste;
    final PaiementRemboursable? x = g.choisi;
    final bool ouverte = g.demandeOuverte != null;
    final bool attend = ouverte || g.peutRendreSansRaison;
    final ({Key cle, String libelle, VoidCallback geste})? agir =
        horsLigne || !attend
        ? null
        : ouverte
        ? (
            cle: FeuilleRemboursement.cleVoirDemande,
            libelle: t.remboursement.direction.rendre.voirDemande,
            geste: () => unawaited(_voir(context)),
          )
        : (
            cle: FeuilleRemboursement.cleConfirmer,
            libelle: g.inconnue
                ? p.reessayer
                : p.rembConfirmer(montant: formaterMontant(x!.propose)),
            geste: () => unawaited(g.rendreSansRaison(context, x!)),
          );
    // Des montants a relire ne disent pas pourquoi : le refus du serveur, si.
    final String? erreur =
        g.erreurOuverture ??
        (g.montantsPerimes || g.sansRaison ? g.message : null);
    final String? phrase = erreur ?? (horsLigne && attend ? p.horsLigne : null);
    final AppPalette palette = AppPalette.of(context);
    final TextStyle base =
        Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (phrase != null) ...<Widget>[
          // En pleine fenetre, le corps s'arrete au ras du pied.
          Ecart.vMd,
          Semantics(
            liveRegion: erreur != null,
            child: Text(
              phrase,
              style: erreur == null
                  ? palette.inkMuted.applyTo(base)
                  : palette.inkAlert.applyTo(base),
            ),
          ),
          Ecart.vMd,
        ],
        RangeeActions(
          children: <Widget>[
            if (!g.enCours)
              ActionPrincipale(
                libelle: agir == null || ouverte ? p.fermer : p.annuler,
                niveau: NiveauAction.tertiaire,
                onPress: () => Navigator.of(context).pop(),
              ),
            if (agir != null)
              ActionPrincipale(
                key: agir.cle,
                libelle: agir.libelle,
                enCours: g.enCours,
                onPress: agir.geste,
              ),
          ],
        ),
      ],
    );
  }
}
