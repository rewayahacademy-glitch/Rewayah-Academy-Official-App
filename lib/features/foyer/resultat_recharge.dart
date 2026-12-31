// Le resultat d'une recharge (FI-8 : guide Finance V4 §1.6 et §5.4,
// maquette 01, K-59, D5), sur `/tuteur/foyer/recharge/result?commande=`.
//
// L'ecran lit l'etat de la commande par le port (`suivre`) et rend l'un des
// huit etats, tel quel :
//
// - preparation : « Verifiez la repartition avant de payer. », et
//   « Verifier la recharge » qui rouvre la recharge (une seule page, R3-01)
//   avec la meme selection, son recapitulatif et son moyen de paiement ;
// - attente de confirmation : « Paiement en cours de confirmation » et le
//   bandeau « Ne payez pas une seconde fois. » ; aucun bouton « Payer ».
//   « Vous avez quitte le formulaire sans payer ? » et « Reprendre le
//   paiement » ne se montrent jamais a qui vient de payer dans le formulaire ;
// - confirme puis allocation en cours : « Paiement confirme », « Mise a jour
//   des soldes... » ;
// - termine, **seul etat de reussite** : montant total, reference, moyen,
//   date, repartition exacte et nouveau solde par profil (maquette 01) ;
// - echec : le motif rendu, la selection gardee, « Reessayer »,
//   « Changer de moyen de paiement » (la recharge, ou se choisit le moyen) et
//   le retour (« Retour aux soldes » dans tous les etats, E-15, R3-06) ;
// - annule, perime : ce qui s'est passe, rien de credite, recommencer avec
//   la meme selection.
//
// **Jamais « paiement confirme » au retour d'un ecran externe** (FI9) : seul
// l'etat rendu par la source fait foi. Une adresse rouverte relit l'etat,
// elle ne rejoue jamais le paiement. Apres un paiement envoye par le
// formulaire, et seulement la, l'etat se relit tout seul, un nombre de fois
// borne (`AppDelais.confirmationPaiement`) ; sinon par « Actualiser » (geste de
// la personne), jamais en boucle.
//
// Rien de recree (K-51) : `EcranResultat` (le heros), `BandeauAttention`,
// `LigneAllocation`, `MontantArgent`, `LigneMoyenPaiement` (en lecture),
// `LigneCleValeur`, `CarteLignes`, `EtatSysteme`, `BlocAsynchrone`,
// `Skeleton`, `LienFleche`, `ActionPrincipale`, et les briques privees de
// cette bibliotheque (titre de groupe, note, carte, actions, colonne, focus).
//
// Paiement dans l'application (directeur, 01/11/2026 : « le paiement doit
// se faire sur l'app, pas de sortir ailleurs ») : tant que la source garde
// le formulaire de la commande ([SourceFormulairePaiement]), la page le
// monte (`FormulaireStripe`) au lieu de l'etat. Paiement passe dans le
// formulaire : il s'efface et l'etat se relit, rien n'est conclu ici. Le
// formulaire qui ne se monte pas a son echec et « Reessayer » ; hors ligne,
// l'etat hors ligne ; « Revenir aux soldes sans payer » reste toujours la.
//
// **Aucun chiffre calcule ici** (FI6) : total, parts et nouveaux soldes
// viennent du port.

part of 'invitation_conjoint.dart';

/// L'etat d'une commande, relu a chaque « Actualiser ». Aucune relance
/// automatique : une capacite absente ne revient pas en insistant. Apres un
/// paiement envoye, une lecture sans reponse compte comme manquee : la suivante
/// part. De meme si le serveur dit perimee une commande dont le formulaire
/// vient d'accepter le paiement, ou se dit indisponible : on ne sait pas, et la
/// page ne conclut rien.
final suiviRechargeProvider = FutureProvider.autoDispose
    .family<SuiviPaiement, String>((Ref ref, String commandeId) async {
      final bool envoye = ref
          .read(paiementsEnvoyesProvider)
          .contains(commandeId);
      final bool incertain = ref
          .read(paiementsEnvoyesProvider.notifier)
          .incertain(commandeId);
      final Future<SuiviPaiement> lecture = ref
          .watch(portRechargeFoyerProvider)
          .suivre(commandeId);
      final SuiviPaiement lu;
      try {
        lu = envoye
            ? await lecture.timeout(AppDelais.lectureConfirmationMax)
            : await lecture;
      } on CapaciteIndisponible {
        // Une commande existe : elle est peut-etre payee.
        throw const SuiviIncertain();
      }
      if (!envoye) return lu;
      // Stripe a accepte ce paiement, et la source dit la commande perimee : on
      // ne sait pas. Dans le doute seul, une peremption que la source a verifiee
      // chez Stripe est vraie, et la famille peut payer de nouveau.
      if (lu.etat == EtatPaiement.perime && !incertain) {
        throw const SuiviIncertain();
      }
      return lu;
    }, retry: (int retryCount, Object error) => null);

/// Le formulaire integre de [commandeId], tant que la source le garde.
final formulairePaiementProvider = Provider.autoDispose
    .family<FormulairePaiement?, String>((Ref ref, String commandeId) {
      final PortRechargeFoyer port = ref.watch(portRechargeFoyerProvider);
      return switch (port) {
        final SourceFormulairePaiement source => source.formulairePour(
          commandeId,
        ),
        _ => null,
      };
    });

/// Les commandes payees dans le formulaire pendant cette session de
/// l'application : Stripe a accepte le paiement, le serveur ne l'a peut-etre pas
/// encore ecrit. Une application rechargee n'en garde aucune ; l'ouverture du
/// resultat relit alors l'etat, que le serveur verifie chez Stripe.
class PaiementsEnvoyes extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  final Set<String> _incertains = <String>{};

  /// Note le paiement de [commandeId] ; [incertain] : la demande est partie, sa
  /// reponse manque. Une reponse sure efface un doute d'avant.
  void noter(String commandeId, {bool incertain = false}) {
    if (incertain) {
      _incertains.add(commandeId);
    } else {
      _incertains.remove(commandeId);
    }
    state = <String>{...state, commandeId};
  }

  /// Le paiement note pour [commandeId] n'a pas eu lieu : refuse, jamais parti,
  /// ou ferme par le serveur avant d'ouvrir un formulaire neuf.
  void oublier(String commandeId) {
    _incertains.remove(commandeId);
    state = <String>{...state}..remove(commandeId);
  }

  /// Vrai quand on ne sait pas si le paiement de [commandeId] est passe.
  bool incertain(String commandeId) => _incertains.contains(commandeId);
}

/// Les paiements envoyes, lus par le resultat de chaque commande.
final NotifierProvider<PaiementsEnvoyes, Set<String>> paiementsEnvoyesProvider =
    NotifierProvider<PaiementsEnvoyes, Set<String>>(PaiementsEnvoyes.new);

/// Ce que paie chaque commande ouverte pendant cette session, pour la page de la
/// carte ; vide apres un rechargement (le total de Stripe reste).
class ResumesPaiement extends Notifier<Map<String, ResumePaiement>> {
  @override
  Map<String, ResumePaiement> build() => const <String, ResumePaiement>{};

  /// Garde le resume de [commandeId].
  void noter(String commandeId, ResumePaiement resume) =>
      state = <String, ResumePaiement>{...state, commandeId: resume};
}

/// Les resumes des paiements ouverts.
final NotifierProvider<ResumesPaiement, Map<String, ResumePaiement>>
resumesPaiementProvider =
    NotifierProvider<ResumesPaiement, Map<String, ResumePaiement>>(
      ResumesPaiement.new,
    );

/// Les commandes dont la page de la carte a ete quittee sans presser « Payer » :
/// rien n'est parti, et cela se dit (jamais « en cours de confirmation »).
class PaiementsQuittes extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  /// La page de [commandeId] est quittee sans payer.
  void noter(String commandeId) {
    // L'application a pu se fermer entre-temps.
    if (ref.mounted) state = <String>{...state, commandeId};
  }

  /// Un formulaire neuf s'ouvre, ou le paiement part.
  void oublier(String commandeId) {
    if (state.contains(commandeId)) {
      state = <String>{...state}..remove(commandeId);
    }
  }
}

/// Les paiements quittes sans payer.
final NotifierProvider<PaiementsQuittes, Set<String>> paiementsQuittesProvider =
    NotifierProvider<PaiementsQuittes, Set<String>>(PaiementsQuittes.new);

/// Vrai tant que la source peut encore changer [etat].
bool _peutChanger(EtatPaiement etat) => switch (etat) {
  EtatPaiement.preparation ||
  EtatPaiement.attenteConfirmation ||
  EtatPaiement.confirme ||
  EtatPaiement.allocationEnCours => true,
  EtatPaiement.termine ||
  EtatPaiement.echec ||
  EtatPaiement.aVerifier ||
  EtatPaiement.verifie ||
  EtatPaiement.annule ||
  EtatPaiement.perime => false,
};

/// Le resultat de la commande [commandeId].
class ResultatRechargePage extends ConsumerStatefulWidget {
  /// Cree la page.
  const ResultatRechargePage({
    required this.commandeId,
    required this.onRevenir,
    required this.onReprendre,
    super.key,
    this.libelleRevenir,
  });

  /// La commande suivie (`?commande=`) ; vide : aucune commande a suivre.
  final String commandeId;

  /// Revenir aux paiements du foyer (soldes).
  final VoidCallback onRevenir;

  /// H19-G (famille S2-08) : le mot du retour quand il ne mene pas aux
  /// soldes (« Retour a l'accueil », « Retour aux demandes ») : il nomme la
  /// page d'ou la recharge est partie. Nul : « Retour aux soldes ».
  final String? libelleRevenir;

  /// Revenir a la recharge avec la meme selection : les profils et le
  /// montant de chacun, tels que la commande les rend. La recharge est une
  /// seule page : « Reessayer », « Changer de moyen de paiement » et
  /// « Verifier la recharge » y menent tous.
  final ValueChanged<Map<String, Montant>> onReprendre;

  /// Le heros de l'etat [etat].
  static Key etatKey(EtatPaiement etat) => Key('resultat.etat.${etat.name}');

  /// Le bandeau de l'etat (attente, motif d'echec, soldes mis a jour).
  static const Key bandeauKey = Key('resultat.bandeau');

  /// Les details du paiement (reference, date, total).
  static const Key detailsKey = Key('resultat.details');

  /// La repartition par profil.
  static const Key repartitionKey = Key('resultat.repartition');

  /// « Actualiser ».
  static const Key actualiserKey = Key('resultat.actualiser');

  /// « Reessayer » (echec).
  static const Key reessayerKey = Key('resultat.reessayer');

  /// « Changer de moyen de paiement » (echec).
  static const Key changerMoyenKey = Key('resultat.changerMoyen');

  /// « Verifier la recharge » (preparation).
  static const Key verifierKey = Key('resultat.verifier');

  /// « Recommencer la recharge » (annule, perime).
  static const Key recommencerKey = Key('resultat.recommencer');

  /// « Payer », apres une verification qui laisse quelque chose a payer.
  static const Key payerKey = Key('resultat.payer');

  /// Le retour aux paiements du foyer.
  static const Key revenirKey = Key('resultat.revenir');

  /// Le formulaire de paiement monte dans la page.
  static const Key formulaireKey = Key('resultat.formulaire');

  /// « Revenir aux soldes sans payer », sous le formulaire.
  static const Key sansPayerKey = Key('resultat.sansPayer');

  /// « Reprendre le paiement », un formulaire neuf.
  static const Key reprendreKey = Key('resultat.reprendre');

  /// La ligne d'un profil dans la repartition.
  static Key allocationDe(String profil) => Key('resultat.allocation.$profil');

  @override
  ConsumerState<ResultatRechargePage> createState() =>
      _ResultatRechargePageState();
}

class _ResultatRechargePageState extends ConsumerState<ResultatRechargePage> {
  /// Apres un paiement envoye : la relecture automatique qui attend, le nombre
  /// de celles deja parties, la borne du guet entier, et sa fin.
  Timer? _prochaine;
  Timer? _borne;
  int _relectures = 0;
  bool _guetFini = false;

  /// La borne est passee pendant une lecture : la page ne l'attend plus.
  bool _lectureAbandonnee = false;

  @override
  void didUpdateWidget(ResultatRechargePage ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.commandeId == widget.commandeId) return;
    _guetNeuf();
  }

  void _guetNeuf() {
    _suspendre();
    _relectures = 0;
    _guetFini = false;
    _lectureAbandonnee = false;
  }

  /// Le reseau se perd, formulaire ouvert : il est quitte, et ne se remonte pas
  /// au retour. L'etat se relit alors chez la source.
  void _quitterLeFormulaire() {
    final PortRechargeFoyer port = ref.read(portRechargeFoyerProvider);
    if (port is! SourceFormulairePaiement) return;
    final SourceFormulairePaiement source = port as SourceFormulairePaiement;
    if (source.formulairePour(widget.commandeId) == null) return;
    source.oublierFormulaire(widget.commandeId);
    ref
      ..invalidate(formulairePaiementProvider(widget.commandeId))
      ..invalidate(suiviRechargeProvider(widget.commandeId));
  }

  @override
  void dispose() {
    _suspendre();
    super.dispose();
  }

  void _suspendre() {
    _prochaine?.cancel();
    _prochaine = null;
    _borne?.cancel();
    _borne = null;
  }

  void _relire() => ref.invalidate(suiviRechargeProvider(widget.commandeId));

  /// « Actualiser » et « Reessayer » : la personne attend cette lecture-la.
  void _actualiser() {
    if (_lectureAbandonnee) setState(() => _lectureAbandonnee = false);
    _relire();
  }

  void _finirLeGuet() {
    _borne = null;
    if (!mounted) return;
    setState(() {
      _guetFini = true;
      _lectureAbandonnee = ref
          .read(suiviRechargeProvider(widget.commandeId))
          .isLoading;
    });
  }

  /// Guette la confirmation d'un paiement envoye : programme la relecture
  /// suivante quand [lue] est finie, et rend vrai tant que la page se met a jour
  /// toute seule. Rien ne part hors ligne, apres un refus du serveur, ni quand
  /// l'etat ne peut plus changer ; apres la derniere relecture, « Actualiser ».
  bool _guetter(
    AsyncValue<SuiviPaiement> lue, {
    required bool envoye,
    required bool horsLigne,
  }) {
    final bool attendue =
        envoye &&
        !horsLigne &&
        !_guetFini &&
        switch (lue.error) {
          final Object e => !refusSansRelance(e),
          null => true,
        } &&
        switch (lue.value) {
          final SuiviPaiement s => _peutChanger(s.etat),
          null => true,
        };
    if (!attendue) {
      _suspendre();
      return false;
    }
    _borne ??= Timer(AppDelais.guetConfirmationMax, _finirLeGuet);
    if (lue.isLoading) return true;
    if (_relectures >= AppDelais.confirmationPaiement.length) {
      _guetFini = true;
      _suspendre();
      return false;
    }
    _prochaine ??= Timer(AppDelais.confirmationPaiement[_relectures], () {
      _prochaine = null;
      _relectures++;
      _relire();
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final String commandeId = widget.commandeId;
    final String? libelleRevenir = widget.libelleRevenir;
    final VoidCallback onRevenir = widget.onRevenir;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    ref.listen<AsyncValue<bool>>(horsLigneProvider, (
      _,
      AsyncValue<bool> coupe,
    ) {
      if (coupe.value ?? false) _quitterLeFormulaire();
    });
    final Widget corps;
    if (commandeId.isEmpty) {
      // Le vide : une adresse sans commande ne montre rien d'invente.
      corps = EtatSysteme(
        nature: NatureEtat.aucunResultat,
        titre: t.adulte.recharge.resultat.videTitre,
        phrase: t.adulte.recharge.resultat.videPhrase,
        libelleAction:
            libelleRevenir ?? t.adulte.recharge.resultat.retourSoldes,
        onAction: onRevenir,
      );
    } else if (ref.watch(formulairePaiementProvider(commandeId))
        case final FormulairePaiement formulaire) {
      // Un formulaire ouvert, c'est un nouvel envoi : son guet repart a zero.
      _guetNeuf();
      corps = horsLigne
          ? const EtatSysteme(nature: NatureEtat.horsLigne)
          : _PaiementIntegre(
              commandeId: commandeId,
              formulaire: formulaire,
              onRevenir: onRevenir,
            );
    } else {
      final AsyncValue<SuiviPaiement> lue = ref.watch(
        suiviRechargeProvider(commandeId),
      );
      final bool envoye = ref
          .watch(paiementsEnvoyesProvider)
          .contains(commandeId);
      final bool incertain = ref
          .read(paiementsEnvoyesProvider.notifier)
          .incertain(commandeId);
      final bool guette = _guetter(lue, envoye: envoye, horsLigne: horsLigne);
      // Une lecture coupee pendant que la page guette n'alarme pas qui vient de
      // payer : l'etat deja lu reste, la suivante part toute seule. A la
      // derniere, l'echec se dit.
      final bool abandonnee = _lectureAbandonnee && lue.isLoading;
      final AsyncValue<SuiviPaiement> lecture = switch (lue.value) {
        final SuiviPaiement s when guette || abandonnee =>
          AsyncData<SuiviPaiement>(s),
        null when abandonnee => const AsyncError<SuiviPaiement>(
          SuiviIncertain(),
          StackTrace.empty,
        ),
        _ => lue,
      };
      final Object? erreur = lecture.hasError ? lecture.error : null;
      if (guette && lue.value == null) {
        // Rien n'est encore lu : le paiement est envoye, et cela se dit.
        corps = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            BandeauAttention(
              key: ResultatRechargePage.bandeauKey,
              ton: TonEtat.accent,
              titre: t.adulte.recharge.resultat.attenteBandeauTitre,
              message: incertain
                  ? t.adulte.recharge.resultat.attenteBandeauPhrase
                  : t.adulte.recharge.resultat.envoyePhrase,
            ),
            Ecart.vXl,
            const Skeleton.liste(),
          ],
        );
      } else if (erreur != null && horsLigne) {
        corps = EtatSysteme(
          nature: NatureEtat.horsLigne,
          onAction: _actualiser,
        );
      } else {
        corps = BlocAsynchrone<SuiviPaiement>(
          valeur: lecture,
          squelette: const Skeleton.liste(),
          onReessayer: _actualiser,
          // Une lecture manquee ne dit jamais que rien n'est paye.
          erreurVersEtat: (Object _, VoidCallback? reessayer) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              EtatSysteme(
                nature: NatureEtat.echecServeur,
                titre: t.adulte.recharge.resultat.lectureEchecTitre,
                phrase: t.adulte.recharge.resultat.lectureEchecPhrase,
                onAction: reessayer,
              ),
              Ecart.vLg,
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: LienFleche(
                  key: ResultatRechargePage.revenirKey,
                  libelle:
                      libelleRevenir ?? t.adulte.recharge.resultat.retourSoldes,
                  onPress: onRevenir,
                ),
              ),
            ],
          ),
          construire: (SuiviPaiement suivi) => _ContenuResultat(
            suivi: suivi,
            horsLigne: horsLigne,
            envoye: envoye,
            incertain: incertain,
            guette: guette,
            enLecture: guette || (lue.isLoading && !abandonnee),
            onActualiser: _actualiser,
            onRevenir: onRevenir,
            onReprendre: widget.onReprendre,
          ),
        );
      }
    }
    // Le retour du systeme mene aux paiements du foyer, jamais a la page qui
    // portait « Payer ».
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool fait, Object? _) {
        if (!fait) onRevenir();
      },
      child: _LibelleRevenir(
        libelle: libelleRevenir,
        child: PageShell(actionsCoquille: false, child: _Colonne(child: corps)),
      ),
    );
  }
}

/// Le formulaire de Stripe dans la page : payer sans quitter l'application.
class _PaiementIntegre extends ConsumerStatefulWidget {
  const _PaiementIntegre({
    required this.commandeId,
    required this.formulaire,
    required this.onRevenir,
  });

  final String commandeId;
  final FormulairePaiement formulaire;
  final VoidCallback onRevenir;

  @override
  ConsumerState<_PaiementIntegre> createState() => _PaiementIntegreState();
}

class _PaiementIntegreState extends ConsumerState<_PaiementIntegre> {
  /// Le formulaire n'a pas pu se monter.
  bool _echec = false;

  /// La source, gardee pour oublier le formulaire a la sortie (la lecture d'un
  /// provider n'est plus permise pendant `dispose`).
  SourceFormulairePaiement? _source;

  late final PaiementsQuittes _quittes;

  /// L'onglet est quitte : plus de formulaire dans la page.
  bool _retire = false;

  /// « Payer » a ete presse au moins une fois : quitter n'est plus « sans
  /// payer ».
  bool _presse = false;

  @override
  void initState() {
    super.initState();
    final PortRechargeFoyer port = ref.read(portRechargeFoyerProvider);
    if (port case final SourceFormulairePaiement source) _source = source;
    _quittes = ref.read(paiementsQuittesProvider.notifier);
  }

  /// Un onglet quitte reste vivant (`StatefulShellRoute.indexedStack`) : la page
  /// de la carte, posee au-dessus de l'application, restait donc affichee, et
  /// ni « Retour » ni les liens ne la fermaient (directeur, 31/12/2026). Des que
  /// son onglet n'est plus celui qu'on regarde, elle se ferme.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (TickerMode.valuesOf(context).enabled || _oublie) return;
    _quitter();
    // Un onglet cache ne se relit pas : le formulaire se retire ici meme, l'etat
    // se relira au retour.
    _retire = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;
      ref
        ..invalidate(formulairePaiementProvider(widget.commandeId))
        ..invalidate(suiviRechargeProvider(widget.commandeId));
    });
  }

  /// Un formulaire quitte sans payer ne se remonte jamais tel quel ; au retour,
  /// « Reprendre le paiement » en demande un neuf au serveur.
  void _quitter() {
    if (_oublie) return;
    _oublie = true;
    _source?.oublierFormulaire(widget.commandeId);
    if (_presse) return;
    final PaiementsQuittes quittes = _quittes;
    final String commandeId = widget.commandeId;
    // Hors de la construction et de la fermeture de l'arbre.
    scheduleMicrotask(() => quittes.noter(commandeId));
  }

  @override
  void dispose() {
    _quitter();
    super.dispose();
  }

  /// Vrai quand le formulaire est deja oublie (paiement passe).
  bool _oublie = false;

  /// Un paiement est en route : « sans payer » serait faux.
  bool _confirmation = false;

  /// Chaque nouvel essai remonte un formulaire neuf.
  int _essai = 0;

  /// La demande part : si la page se ferme avant la reponse (reseau perdu,
  /// retour du systeme), le doute est deja note. Un refus lu page fermee ne
  /// l'efface pas : le formulaire detruit ne prouve rien.
  void _envoi(EtatEnvoi etat) {
    if (!mounted) return;
    _presse = true;
    setState(() => _confirmation = etat == EtatEnvoi.enRoute);
    final PaiementsEnvoyes envois = ref.read(paiementsEnvoyesProvider.notifier);
    etat == EtatEnvoi.sansPaiement
        ? envois.oublier(widget.commandeId)
        : envois.noter(widget.commandeId, incertain: true);
  }

  void _termine({bool incertain = false}) {
    // Le formulaire a fini : l'etat se relit chez la source (FI9), jamais
    // deduit ici.
    _presse = true;
    ref
        .read(paiementsEnvoyesProvider.notifier)
        .noter(widget.commandeId, incertain: incertain);
    final PortRechargeFoyer port = ref.read(portRechargeFoyerProvider);
    if (port case final SourceFormulairePaiement source) {
      source.oublierFormulaire(widget.commandeId);
      _oublie = true;
    }
    ref
      ..invalidate(formulairePaiementProvider(widget.commandeId))
      ..invalidate(suiviRechargeProvider(widget.commandeId));
  }

  @override
  Widget build(BuildContext context) {
    if (_retire) return const SizedBox.shrink();
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final r = t.adulte.recharge.resultat;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            r.formulaireTitre,
            style: palette.inkStrong.applyTo(
              textes.titleMedium ?? const TextStyle(),
            ),
          ),
        ),
        Ecart.vLg,
        if (_echec)
          EtatSysteme(
            nature: NatureEtat.echecServeur,
            titre: r.formulaireEchecTitre,
            phrase: r.formulaireEchecPhrase,
            onAction: () => setState(() {
              _echec = false;
              _essai++;
            }),
          )
        else
          FormulaireStripe(
            key: ValueKey<String>(
              '${ResultatRechargePage.formulaireKey}$_essai',
            ),
            formulaire: widget.formulaire,
            onTermine: _termine,
            onIncertain: () => _termine(incertain: true),
            onEnvoi: _envoi,
            onEchec: () {
              if (mounted) setState(() => _echec = true);
            },
            onRevenir: widget.onRevenir,
            titre: r.formulaireTitre,
            resume: ref.watch(resumesPaiementProvider)[widget.commandeId],
            libelleRetour: _LibelleRevenir.de(context, r.formulaireSansPayer),
            rassurance: t.payUx.rassurance,
            libellePayer: t.payUx.payer,
            libelleOuCarte: t.payUx.ouCarte,
            libellePayerMontant: (String montant) =>
                t.adulte.recharge.payer(montant: montant),
            libelleFermer: t.payUx.fermer,
            libelleChargement: t.payUx.chargement,
            libelleConfirmation: t.payUx.confirmation,
            libelleEnCours: t.payUx.enCours,
            libelleRefus: t.payUx.refus,
            libelleTotal: t.payUx.total,
            libelleEnvoiImpossible: t.payUx.envoiImpossible,
            onSignaler: (String etape, String message) =>
                _source?.signalerFormulaire(widget.commandeId, etape, message),
          ),
        if (!_confirmation) ...<Widget>[
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: LienFleche(
              key: ResultatRechargePage.sansPayerKey,
              libelle: _LibelleRevenir.de(context, r.formulaireSansPayer),
              onPress: widget.onRevenir,
            ),
          ),
        ],
      ],
    );
  }
}

/// Le paiement est conteste aupres de la banque : la verification n'est pas
/// terminee, et l'eleve doit payer en attendant.
bool _conteste(SuiviPaiement s) => s.verification?.issue == 'contestation';

/// Ce que la verification a donne, puis ce qui reste a payer.
String _phraseVerifie(VerificationPaiement? v) {
  final r = t.adulte.recharge.resultat;
  return <String>[
    ?switch (v?.issue) {
      'compte' => r.verifieCompte,
      'rendu' => r.verifieRendu,
      'contestation_perdue' => r.verifieReprise,
      'contestation' => r.contestePhrase,
      _ => null,
    },
    phraseSituation(v?.situation ?? const SituationPaiement()),
  ].join(' ');
}

/// Le rendu d'un etat rendu par la source.
class _ContenuResultat extends ConsumerWidget {
  const _ContenuResultat({
    required this.suivi,
    required this.horsLigne,
    required this.envoye,
    required this.incertain,
    required this.guette,
    required this.enLecture,
    required this.onActualiser,
    required this.onRevenir,
    required this.onReprendre,
  });

  final SuiviPaiement suivi;
  final bool horsLigne;

  /// Le formulaire de cette commande a ete paye pendant cette session.
  final bool envoye;

  /// Vrai quand on ne sait pas si ce paiement est passe.
  final bool incertain;

  /// La page relit l'etat toute seule.
  final bool guette;

  /// Une lecture est en cours, ou va partir seule : « Actualiser » montre
  /// l'attente.
  final bool enLecture;
  final VoidCallback onActualiser;
  final VoidCallback onRevenir;
  final ValueChanged<Map<String, Montant>> onReprendre;

  /// La selection de la commande : chaque profil et SA part.
  Map<String, Montant> get _selection => <String, Montant>{
    for (final AllocationProfil a in suivi.allocations) a.profilId: a.montant,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final r = t.adulte.recharge.resultat;
    final EtatPaiement etat = suivi.etat;
    // Une commande qui attend encore le prestataire, quittee sans payer, se
    // reprend par un formulaire NEUF (le serveur ferme l'ancien). Payee dans le
    // formulaire, elle ne se reprend pas : sa confirmation arrive.
    final PortRechargeFoyer port = ref.watch(portRechargeFoyerProvider);
    final bool rouvrable =
        etat == EtatPaiement.attenteConfirmation &&
        (!envoye || (incertain && !guette)) &&
        !horsLigne &&
        port is SourceFormulairePaiement &&
        (port as SourceFormulairePaiement).peutRouvrir(suivi.commandeId);
    final bool quitte =
        rouvrable &&
        !incertain &&
        ref.watch(paiementsQuittesProvider).contains(suivi.commandeId);
    final ({AppIcon icone, TonEtat ton, String titre, String phrase}) heros =
        switch (etat) {
          EtatPaiement.preparation => (
            icone: AppIcons.horloge,
            ton: TonEtat.accent,
            titre: r.preparationTitre,
            phrase: r.preparationPhrase,
          ),
          EtatPaiement.attenteConfirmation when quitte => (
            icone: AppIcons.horloge,
            ton: TonEtat.accent,
            titre: t.payUx.quitteTitre,
            phrase: t.payUx.quittePhrase(montant: formaterMontant(suivi.total)),
          ),
          EtatPaiement.attenteConfirmation => (
            icone: AppIcons.attente,
            ton: TonEtat.accent,
            titre: r.attenteTitre,
            phrase: r.attentePhrase,
          ),
          EtatPaiement.confirme => (
            icone: AppIcons.attente,
            ton: TonEtat.accent,
            titre: r.confirmeTitre,
            phrase: r.confirmePhrase,
          ),
          EtatPaiement.allocationEnCours => (
            icone: AppIcons.attente,
            ton: TonEtat.accent,
            titre: r.confirmeTitre,
            phrase: r.allocationPhrase,
          ),
          // Le seul etat de reussite (FI9).
          EtatPaiement.termine => (
            icone: AppIcons.succes,
            ton: TonEtat.succes,
            titre: r.confirmeTitre,
            phrase: r.terminePhrase(montant: formaterMontant(suivi.total)),
          ),
          EtatPaiement.echec => (
            icone: AppIcons.avertissement,
            ton: TonEtat.alerte,
            titre: r.echecTitre,
            phrase: r.echecPhrase,
          ),
          EtatPaiement.aVerifier => (
            icone: AppIcons.avertissement,
            ton: TonEtat.avertissement,
            titre: r.aVerifierTitre,
            phrase: r.aVerifierPhrase,
          ),
          EtatPaiement.verifie when _conteste(suivi) => (
            icone: AppIcons.avertissement,
            ton: TonEtat.avertissement,
            titre: r.contesteTitre,
            phrase: _phraseVerifie(suivi.verification),
          ),
          EtatPaiement.verifie => (
            icone: AppIcons.succes,
            ton: TonEtat.accent,
            // Perdue pour une partie, la direction n'a pas toujours clos : la
            // verification n'est pas dite terminee.
            titre: suivi.verification?.issue == 'contestation_perdue'
                ? r.repriseTitre
                : r.verifieTitre,
            phrase: _phraseVerifie(suivi.verification),
          ),
          EtatPaiement.annule => (
            icone: AppIcons.annuler,
            ton: TonEtat.neutre,
            titre: r.annuleTitre,
            phrase: r.annulePhrase,
          ),
          EtatPaiement.perime => (
            icone: AppIcons.horloge,
            ton: TonEtat.avertissement,
            titre: r.perimeTitre,
            phrase: r.perimePhrase,
          ),
        };
    final bool termine = etat == EtatPaiement.termine;
    // Une verification ou une contestation se termine sans que cette page
    // l'apprenne seule : elle se relit, sans etre guettee.
    final bool enCours =
        _peutChanger(etat) ||
        etat == EtatPaiement.aVerifier ||
        (etat == EtatPaiement.verifie && _conteste(suivi));
    // Verifie : rien a payer se dit seulement si le serveur l'a dit. Une somme
    // connue mene d'abord au paiement ; inconnue, le chemin reste offert.
    final SituationPaiement? situation = suivi.verification?.situation;
    final bool aPayer =
        situation?.reste != null ||
        situation?.frais != null ||
        situation?.aJour == false;
    final bool peutPayer =
        etat == EtatPaiement.verifie && (aPayer || situation?.aJour != true);
    Widget titre(String texte) => Semantics(
      header: true,
      child: Text(
        texte,
        style: palette.inkStrong.applyTo(
          textes.titleMedium ?? const TextStyle(),
        ),
      ),
    );
    // « Actualiser » : un lien, seulement tant que l'etat peut changer et que
    // la relecture peut aboutir (jamais un bouton grise, K-56).
    final Widget? actualiser = enCours && !horsLigne
        ? LienFleche(
            key: ResultatRechargePage.actualiserKey,
            libelle: r.actualiser,
            fleche: false,
            icone: AppIcons.reconnexion,
            enCours: enLecture,
            onPress: onActualiser,
          )
        : null;
    final Widget? bandeau = switch (etat) {
      // Quittee sans presser « Payer » : le heros le dit deja.
      EtatPaiement.attenteConfirmation when quitte => null,
      // Quand la reprise est offerte, le bandeau ne dit pas « Ne payez pas une
      // seconde fois » a cote de « Reprendre le paiement » : il dit pourquoi
      // reprendre est sur.
      EtatPaiement.attenteConfirmation when rouvrable => BandeauAttention(
        key: ResultatRechargePage.bandeauKey,
        ton: TonEtat.accent,
        // Qui a presse « Payer » n'a pas « quitte sans payer ».
        titre: incertain
            ? t.payUx.repriseIncertaineTitre
            : t.payUx.repriseTitre,
        message: incertain
            ? t.payUx.repriseIncertainePhrase
            : t.payUx.reprisePhrase,
        action: actualiser,
      ),
      EtatPaiement.attenteConfirmation => BandeauAttention(
        key: ResultatRechargePage.bandeauKey,
        ton: TonEtat.accent,
        titre: r.attenteBandeauTitre,
        message: guette && !incertain ? r.envoyePhrase : r.attenteBandeauPhrase,
        action: actualiser,
      ),
      EtatPaiement.echec || EtatPaiement.aVerifier => switch (suivi.motif) {
        final String motif => BandeauAttention(
          key: ResultatRechargePage.bandeauKey,
          ton: etat == EtatPaiement.echec
              ? TonEtat.alerte
              : TonEtat.avertissement,
          titre: r.echecMotif,
          message: motif,
        ),
        null => null,
      },
      EtatPaiement.termine => BandeauAttention(
        key: ResultatRechargePage.bandeauKey,
        ton: TonEtat.succes,
        titre: r.soldesTitre,
        message: r.soldesPhrase,
      ),
      _ => null,
    };
    void reprendre() => onReprendre(_selection);
    // Un seul bouton plein par etat (K-56) : son geste, et au plus une
    // action secondaire a filet.
    final ({Key cle, String libelle, VoidCallback geste}) principale =
        switch (etat) {
          EtatPaiement.termine => (
            cle: ResultatRechargePage.revenirKey,
            libelle: _LibelleRevenir.de(context, r.retourSoldes),
            geste: onRevenir,
          ),
          // La selection n'est jamais perdue.
          EtatPaiement.echec => (
            cle: ResultatRechargePage.reessayerKey,
            libelle: r.reessayer,
            geste: reprendre,
          ),
          EtatPaiement.annule || EtatPaiement.perime => (
            cle: ResultatRechargePage.recommencerKey,
            libelle: r.recommencer,
            geste: reprendre,
          ),
          // Rien n'est encore paye : la phrase demande de verifier, le
          // geste y mene, la selection gardee (K-59).
          EtatPaiement.preparation => (
            cle: ResultatRechargePage.verifierKey,
            libelle: t.adulte.recharge.verifier,
            geste: reprendre,
          ),
          EtatPaiement.verifie when aPayer => (
            cle: ResultatRechargePage.payerKey,
            libelle: t.adulte.recharge.payerSeul,
            geste: () => onReprendre(const <String, Montant>{}),
          ),
          // En cours : aucun « Payer », seulement le retour (ne pas payer
          // deux fois).
          _ => (
            cle: ResultatRechargePage.revenirKey,
            libelle: _LibelleRevenir.de(
              context,
              t.adulte.recharge.resultat.retourSoldes,
            ),
            geste: onRevenir,
          ),
        };
    final ({Key cle, String libelle, VoidCallback geste})? secondaire =
        switch (etat) {
          // La recharge, ou le moyen se choisit, la selection gardee.
          EtatPaiement.echec => (
            cle: ResultatRechargePage.changerMoyenKey,
            libelle: r.changerMoyen,
            geste: reprendre,
          ),
          EtatPaiement.verifie when peutPayer && !aPayer => (
            cle: ResultatRechargePage.payerKey,
            libelle: t.adulte.recharge.payerSeul,
            geste: () => onReprendre(const <String, Montant>{}),
          ),
          EtatPaiement.verifie when !aPayer => null,
          EtatPaiement.verifie ||
          EtatPaiement.preparation ||
          EtatPaiement.annule ||
          EtatPaiement.perime => (
            cle: ResultatRechargePage.revenirKey,
            libelle: _LibelleRevenir.de(
              context,
              t.adulte.recharge.resultat.retourSoldes,
            ),
            geste: onRevenir,
          ),
          _ => null,
        };
    // Non termine et reprenable : reprendre est le geste de l'ecran, le retour
    // passe au second rang.
    final Widget actions = _Actions(
      secondaire: switch (rouvrable ? principale : secondaire) {
        (:final Key cle, :final String libelle, :final VoidCallback geste) =>
          ActionPrincipale(
            key: cle,
            libelle: libelle,
            niveau: NiveauAction.secondaire,
            onPress: geste,
            pleineLargeur: false,
          ),
        null => null,
      },
      principale: rouvrable
          ? _ReprendrePaiement(commandeId: suivi.commandeId)
          : _boutonPlein(
              cle: principale.cle,
              libelle: principale.libelle,
              geste: principale.geste,
            ),
    );
    final RailPaiement? moyen = suivi.moyen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Le heros, lu d'abord a chaque changement d'etat.
        _FocusALApparition(
          key: ResultatRechargePage.etatKey(etat),
          child: Semantics(
            liveRegion: true,
            child: EcranResultat(
              icone: heros.icone,
              ton: heros.ton,
              titre: heros.titre,
              phrase: heros.phrase,
            ),
          ),
        ),
        if (bandeau != null) ...<Widget>[Ecart.vXl, bandeau],
        if (actualiser != null &&
            etat != EtatPaiement.attenteConfirmation) ...<Widget>[
          Ecart.vLg,
          Align(alignment: AlignmentDirectional.centerEnd, child: actualiser),
        ],
        if (horsLigne && enCours) ...<Widget>[
          Ecart.vLg,
          _Note(texte: r.horsLigne),
        ],
        Ecart.vXl,
        // Les details : reference, date, total (maquette 01). Le total est
        // celui que la source arrete, jamais une somme faite ici.
        _Carte(
          key: ResultatRechargePage.detailsKey,
          lignes: <Widget>[
            titre(r.details),
            Ecart.vSm,
            if (suivi.reference case final String reference)
              LigneCleValeur(
                cle: r.reference,
                valeur: reference,
                chiffres: true,
              ),
            if (suivi.date case final DateTime date)
              LigneCleValeur(cle: r.date, valeur: dateLongue(date)),
            Ecart.vSm,
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.md,
              children: <Widget>[
                Text(
                  r.total,
                  style: palette.inkStrong.applyTo(
                    textes.titleSmall ?? const TextStyle(),
                  ),
                ),
                MontantArgent(suivi.total, taille: TailleMontant.titre),
              ],
            ),
          ],
        ),
        // Le moyen rendu par la source, en lecture : rien ne se choisit ici.
        if (moyen != null && LigneMoyenPaiement.estMontre(moyen)) ...<Widget>[
          Ecart.vLg,
          titre(r.moyen),
          Ecart.vSm,
          LigneMoyenPaiement(rail: moyen, retenu: true),
        ],
        Ecart.vLg,
        titre(r.repartition),
        Ecart.vSm,
        // On voit toujours a qui va chaque montant ; le nouveau solde,
        // seulement quand la source le rend (`termine`).
        KeyedSubtree(
          key: ResultatRechargePage.repartitionKey,
          child: CarteLignes(
            lignes: <Widget>[
              for (final AllocationProfil a in suivi.allocations)
                LigneAllocation(
                  key: ResultatRechargePage.allocationDe(a.profilId),
                  prenom: a.prenom,
                  montant: a.montant,
                  detail: switch ((termine, a.nouveauSolde)) {
                    (true, final Montant solde) => r.nouveauSolde(
                      montant: formaterMontant(solde),
                    ),
                    _ => null,
                  },
                  // Credite, avec son « + », seulement quand la source rend
                  // `termine` (maquette 01, R3-04).
                  credite: termine,
                  avatar: BandeauProfil(
                    avatar: PhotoEleve(
                      prenom: a.prenom,
                      cleAvatar: null,
                      personneId: a.profilId,
                      diametre: AppAvatar.moyen,
                    ),
                    diametre: AppAvatar.moyen,
                    accent: accentLu(
                      ref.watch(accentsProfilsProvider),
                      a.profilId,
                    ),
                    // Le bandeau remonte dans la marge de la ligne, le cercle
                    // reste en haut : l'avatar a cote du prenom, rien ne
                    // depasse la ligne (R3-03, FI12-E07).
                    remontee: LigneCleValeur.margeVerticale,
                  ),
                ),
            ],
          ),
        ),
        if (etat == EtatPaiement.echec) ...<Widget>[
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: LienFleche(
              key: ResultatRechargePage.revenirKey,
              libelle: _LibelleRevenir.de(
                context,
                t.adulte.recharge.resultat.retourSoldes,
              ),
              onPress: onRevenir,
            ),
          ),
        ],
        Ecart.vLg,
        actions,
      ],
    );
  }
}

/// Le seul bouton plein de l'ecran : le geste de l'etat, ou la reprise.
ActionPrincipale _boutonPlein({
  required Key cle,
  required String libelle,
  required VoidCallback? geste,
  bool enCours = false,
}) => ActionPrincipale(
  key: cle,
  libelle: libelle,
  enCours: enCours,
  onPress: geste,
  pleineLargeur: false,
);

/// « Reprendre le paiement » d'une commande qui attend encore le prestataire.
/// Le serveur ferme l'ancien formulaire (jamais un formulaire deja paye) puis
/// en ouvre un neuf ; s'il n'a pas pu le fermer, rien ne s'ouvre et la phrase
/// le dit (rien n'est paye deux fois).
class _ReprendrePaiement extends ConsumerStatefulWidget {
  const _ReprendrePaiement({required this.commandeId});

  final String commandeId;

  @override
  ConsumerState<_ReprendrePaiement> createState() => _ReprendrePaiementState();
}

class _ReprendrePaiementState extends ConsumerState<_ReprendrePaiement> {
  bool _envoi = false;
  String? _message;

  /// Ce paiement-ci a pu etre fait : un refus de la reprise n'affirme jamais
  /// que rien n'a ete paye.
  Future<void> _reprendre() async {
    final PortRechargeFoyer port = ref.read(portRechargeFoyerProvider);
    if (port is! SourceFormulairePaiement) return;
    final SourceFormulairePaiement source = port as SourceFormulairePaiement;
    final String commandeId = widget.commandeId;
    final PaiementsEnvoyes envois = ref.read(paiementsEnvoyesProvider.notifier);
    final PaiementsQuittes quittes = ref.read(
      paiementsQuittesProvider.notifier,
    );
    setState(() {
      _envoi = true;
      _message = null;
    });
    String? message;
    try {
      // Le serveur a ferme l'ancien, non paye, avant d'en ouvrir un neuf : le
      // doute d'avant n'est plus vrai, meme page quittee.
      if (await source.rouvrirFormulaire(commandeId) != null) {
        envois.oublier(commandeId);
        quittes.oublier(commandeId);
      }
    } on PaiementPrecedentOuvert {
      message =
          '${t.payUx.precedentOuvertTitre}. ${t.payUx.precedentOuvertPhrase}';
    } on MontantChange {
      message =
          '${t.adulte.recharge.montantChangeTitre}. '
          '${t.adulte.recharge.repriseRefusee}';
    } on PaiementRefuse catch (e) {
      message = switch (e.cause) {
        CausePaiementRefuse.session =>
          '${t.adulte.recharge.refusSessionTitre} '
              '${t.adulte.recharge.repriseSession}',
        CausePaiementRefuse.titulaire =>
          '${t.adulte.recharge.refusTitulaireTitre} '
              '${t.adulte.recharge.repriseRefusee}',
        CausePaiementRefuse.recapitulatif =>
          '${t.adulte.recharge.refusTitre} '
              '${t.adulte.recharge.repriseRefusee}',
      };
    } on Object {
      message = t.adulte.recharge.paiementEchecPhrase;
    }
    if (!mounted) return;
    setState(() {
      _envoi = false;
      _message = message;
    });
    // Le formulaire neuf (ou l'etat a jour) se relit chez la source.
    ref
      ..invalidate(formulairePaiementProvider(widget.commandeId))
      ..invalidate(suiviRechargeProvider(widget.commandeId));
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String? message = _message;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (message != null) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              message,
              key: const ValueKey<String>('resultat.reprendre.message'),
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vSm,
        ],
        _boutonPlein(
          cle: ResultatRechargePage.reprendreKey,
          libelle: t.payUx.reprendre,
          enCours: _envoi,
          geste: _envoi ? null : () => unawaited(_reprendre()),
        ),
      ],
    );
  }
}

/// H19-G (famille S2-08) : le mot du retour du resultat, pose une fois par la
/// page ([ResultatRechargePage.libelleRevenir]) et lu par chacun de ses
/// boutons de retour.
class _LibelleRevenir extends InheritedWidget {
  const _LibelleRevenir({required this.libelle, required super.child});

  final String? libelle;

  /// Le mot du retour, ou [parDefaut] (les soldes).
  static String de(BuildContext context, String parDefaut) =>
      context.dependOnInheritedWidgetOfExactType<_LibelleRevenir>()?.libelle ??
      parDefaut;

  @override
  bool updateShouldNotify(_LibelleRevenir ancien) => ancien.libelle != libelle;
}
