// La recharge du foyer, un seul moteur (EA-10 puis FI-7 : guide Finance V4
// §1.6, §4, §5.3, maquettes 04 et 07) : UNE page, sans etapes (revue
// FI-VAGUE-R, R3-01 ; UX_REVIEW_08 ligne 6 a et e, E-4), puis le paiement
// qui s'arrete sur un etat honnete. « Recharger Mariam » (Foyer),
// « Recharger plusieurs profils » (carte de synthese) et « Recharger »
// (Compte > Paiements) ouvrent tous CETTE page, sur `/tuteur/foyer/recharge`.
//
// - « Profils a recharger » : un ou plusieurs profils (une case par ligne,
//   sans « Tout selectionner », E-14), chacun avec son avatar, son accent
//   (K-62), son solde, et le montant qu'il recevra. Le montant se choisit
//   parmi ceux que la source rend (moins / plus), jamais saisi ni calcule
//   (K-57, FI6) ; il est desactive tant que le profil n'est pas coche
//   (§5.3). Le montant suggere par la source (le manque du mois) est retenu
//   a la coche.
// - Le recapitulatif SEPARE par profil, sur la meme page : a chaque choix,
//   la source l'arrete (`verifierMontants`, FI-BR-06 : qui recoit, montant
//   paye, solde attribue, remise seulement si rendue avec son libelle,
//   statut) et rend le total, affiche tel quel (jamais additionne ici, E-3).
//   Une reponse depassee par un choix plus recent est ignoree. La
//   repartition s'explique : un seul paiement, pas de solde commun.
// - Le moyen de paiement (seul le paiement web, §1.6 : ni App Store ni
//   Play), puis « Payer {total} » : le total que la source vient de rendre.
//   Si elle le change apres un choix, le bouton dit le nouveau total ; tant
//   qu'elle ne l'a pas rendu, il attend, avec une phrase qui dit pourquoi.
// - Sur bureau (classe large, a partir de 1200, maquette 07, K-63) : trois
//   colonnes, comme la maquette. A gauche les profils ; au milieu l'aide
//   (l'explication du paiement unique, puis les trois faits deja dits au
//   bas de la fiche Finances : pas de consommation par seance, acces lie a
//   la periode financee, absences ordinaires ; aucun texte neuf) ; a droite
//   le recapitulatif, le moyen et « Payer » (revue FI-VAGUE-CORR-R R3-02,
//   decide par delegation le 08/10 : la maquette). Dessous, le bandeau
//   « Acces a regulariser » sans croix (Q-FI-6), dont le lien « Ajouter
//   {prenom} a la recharge » coche le profil avec le montant suggere (revue
//   ligne 7 d). Plus etroit : une seule colonne, le bandeau en tete.
// - « Payer » : le port rend l'identifiant de la commande et l'ecran ouvre
//   son resultat (`ResultatRechargePage`, FI-8), qui relit l'etat ; jamais
//   un succes local (F13). Sans prestataire branche (production) :
//   « Paiement pas encore disponible ». Une coupure dit seulement que le
//   paiement n'a pas ete confirme (D5) ; la meme cle rend une nouvelle
//   tentative sure, et la meme commande. Des que le paiement est parti, les
//   choix se figent : un autre recapitulatif tirerait une autre cle.
//
// **Aucun chiffre economique calcule ici** (FI6) : les montants proposes,
// le recapitulatif et le total viennent du port. Rien sur le second adulte
// au-dela de ce que la recharge exige (F6, F10) : ni Classe, ni photo (Q4).
//
// Rien de recree (K-51) : `PageShell`, `CarteGroupee`, `AvatarNom` et
// `BandeauProfil` (identite, K-62), `PhotoEleve` (K-44), `BoutonIcone`,
// `MontantArgent`, `LigneMoyenPaiement`, `LigneCleValeur`,
// `BandeauAttention`, `ActionPrincipale`, `EtatSysteme`, `BlocAsynchrone`,
// `Skeleton`, `LienFleche`, et les briques privees de l'invitation du
// titulaire (ce fichier en est une partie, comme l'acceptation d'EA-7 et la
// sortie d'EA-8).

part of 'invitation_conjoint.dart';

/// Ce que l'ecran dit apres une verification ou un paiement manques.
enum _EchecRecharge {
  /// Aucune reponse : une coupure, un serveur en panne.
  reseau,
  indisponible,
  precedentOuvert,
  montantChange,

  /// Le serveur refuse les choix qu'il vient lui-meme de proposer, ou un
  /// recapitulatif qui n'est plus valable.
  refuse,

  /// La session a pris fin avant « Payer ».
  session,

  /// Le compte n'est pas celui du titulaire du foyer.
  titulaire,
}

/// Ce que dit un paiement refuse : une phrase vraie par cause. Rien n'est paye.
({String titre, String phrase}) _phraseRefus(CausePaiementRefuse cause) =>
    switch (cause) {
      CausePaiementRefuse.session => (
        titre: t.adulte.recharge.refusSessionTitre,
        phrase: t.adulte.recharge.refusSessionPhrase,
      ),
      CausePaiementRefuse.titulaire => (
        titre: t.adulte.recharge.refusTitulaireTitre,
        phrase: t.adulte.recharge.refusTitulairePhrase,
      ),
      CausePaiementRefuse.recapitulatif => (
        titre: t.adulte.recharge.refusTitre,
        phrase: t.adulte.recharge.refusPhrase,
      ),
    };

/// La recharge du foyer, pour le titulaire seulement.
class RechargeFoyerPage extends ConsumerStatefulWidget {
  /// Cree la page.
  const RechargeFoyerPage({
    required this.onAbandon,
    required this.onTerminee,
    required this.onPaye,
    super.key,
    this.preselection = const <String>{},
    this.montantsInitiaux = const <String, Montant>{},
    this.regularisation = true,
    this.libelleRevenirPaiements,
    this.commandeSuivie,
  });

  /// Les profils deja coches a l'ouverture : « Recharger Mariam » ouvre le MEME
  /// flux que la recharge de plusieurs profils, Mariam cochee. Un identifiant
  /// qui n'est pas un beneficiaire rendu ne coche rien.
  final Set<String> preselection;

  /// Les montants rappeles a l'ouverture : un montant n'est retenu que s'il
  /// fait partie de ceux que la source propose a ce profil ; sinon le montant
  /// suggere s'applique.
  final Map<String, Montant> montantsInitiaux;

  /// Faux pour ne jamais lire les finances du foyer (le bandeau « Acces a
  /// regulariser ») : l'eleve adulte autonome ne recharge que son profil, et
  /// rien d'un autre membre n'est charge pour lui.
  final bool regularisation;

  /// Le geste qui ramene aux paiements quand le paiement est indisponible ;
  /// nul : « Revenir aux paiements du foyer » (H19-F, S1-02 : l'eleve adulte,
  /// dans son espace, revient a SES paiements).
  final String? libelleRevenirPaiements;

  /// La commande dont le resultat est ouvert au-dessus de la page (l'adresse
  /// la porte) : au retour du navigateur, la page la suit et ne repropose
  /// jamais « Payer » pour ce qui vient d'etre paye. Une fois le paiement
  /// confirme par la source, l'espace rouvre une page neuve.
  final String? commandeSuivie;

  /// Le paiement a rendu la commande [commandeId] : ouvrir son resultat.
  final ValueChanged<String> onPaye;

  /// Quitter avant le paiement : retour a l'ecran d'ou la recharge a ete
  /// ouverte (le Foyer, ou Compte > Paiements).
  final VoidCallback onAbandon;

  /// Le retour une fois le paiement parti (ou peut-etre parti, D5) : la ou
  /// l'on verifie.
  final VoidCallback onTerminee;

  /// La carte des profils a recharger.
  static const Key profilsKey = Key('recharge.profils');

  /// La colonne d'aide du milieu, sur bureau (maquette 07, R3-02).
  static const Key aideKey = Key('recharge.aide');

  /// L'explication de la repartition (« pas de solde commun »).
  static const Key repartitionKey = Key('recharge.repartition');

  /// La phrase qui dit pourquoi « Payer » attend.
  static const Key raisonKey = Key('recharge.raison');

  /// Le recapitulatif par beneficiaire, rendu par la source.
  static const Key recapitulatifKey = Key('recharge.recapitulatif');

  /// La carte du total rendu.
  static const Key totalKey = Key('recharge.total');

  /// La carte « frais dus par la famille » et ses deux gestes.
  static const Key fraisDusKey = Key('recharge.fraisDus');

  /// Le geste « Regler les frais dus ».
  static const Key fraisDusReglerKey = Key('recharge.fraisDus.regler');

  /// Le geste « Ne pas regler les frais dus ».
  static const Key fraisDusAnnulerKey = Key('recharge.fraisDus.annuler');

  /// La phrase « pourquoi les mois s'arretent » d'un profil.
  static Key limiteDe(String profilId) => Key('recharge.limite.$profilId');

  /// La phrase « un seul mois avant le debut des cours » d'un profil.
  static Key avantPremierMoisDe(String profilId) =>
      Key('recharge.avantPremierMois.$profilId');

  /// La ligne « frais dus par la famille » du recapitulatif.
  static const Key detteFamilleKey = Key('recharge.detteFamille');

  /// Le moyen de paiement.
  static const Key moyenKey = Key('recharge.moyen');

  /// « Payer {total} ».
  static const Key payerKey = Key('recharge.payer');

  /// Le lien vers les conditions de remboursement et de contestation.
  static const Key conditionsKey = Key('recharge.conditions');

  /// La phrase sur les frais d'une contestation bancaire.
  static const Key fraisContestationKey = Key('recharge.fraisContestation');

  /// Pourquoi payer avant le premier cours.
  static const Key pourquoiPayerKey = Key('recharge.pourquoiPayer');

  static const Key annulerKey = Key('recharge.annuler');

  static const Key prixEtTaxesKey = Key('recharge.prixEtTaxes');

  /// « Suivre le paiement », une fois la commande rendue.
  static const Key suivreKey = Key('recharge.suivre');

  /// Un echec ou l'etat du paiement, qui prend le focus a son apparition.
  static const Key focusEtatKey = Key('recharge.focusEtat');

  /// Le bandeau « Acces a regulariser ».
  static const Key bandeauKey = Key('recharge.bandeau');

  /// La case d'un beneficiaire.
  static Key caseDe(String beneficiaire) => Key('recharge.case.$beneficiaire');

  /// La ligne d'un beneficiaire dans « Profils a recharger ».
  static Key profilDe(String beneficiaire) =>
      Key('recharge.profil.$beneficiaire');

  /// Le montant choisi pour un beneficiaire.
  static Key montantDe(String beneficiaire) =>
      Key('recharge.montant.$beneficiaire');

  /// « Diminuer le montant » d'un beneficiaire.
  static Key moinsDe(String beneficiaire) =>
      Key('recharge.moins.$beneficiaire');

  /// « Augmenter le montant » d'un beneficiaire.
  static Key plusDe(String beneficiaire) => Key('recharge.plus.$beneficiaire');

  /// La ligne du recapitulatif d'un beneficiaire.
  static Key ligneDe(String beneficiaire) =>
      Key('recharge.ligne.$beneficiaire');

  /// « Ajouter {prenom} a la recharge », dans le bandeau.
  static Key ajouterDe(String beneficiaire) =>
      Key('recharge.ajouter.$beneficiaire');

  /// L'explication du montant choisi pour un beneficiaire.
  static Key explicationDe(String beneficiaire) =>
      Key('recharge.explication.$beneficiaire');

  /// Un seul choix (H22) : le lien « Voir le detail » / « Masquer le detail »
  /// de l'explication d'un beneficiaire.
  static Key detailLienDe(String beneficiaire) =>
      Key('recharge.explication.lien.$beneficiaire');

  /// Un seul choix (H22) : le detail deplie d'un beneficiaire.
  static Key detailDe(String beneficiaire) =>
      Key('recharge.explication.detail.$beneficiaire');

  @override
  ConsumerState<RechargeFoyerPage> createState() => _RechargeFoyerPageState();
}

class _RechargeFoyerPageState extends ConsumerState<RechargeFoyerPage> {
  /// Les beneficiaires coches, et le montant choisi pour chacun : le montant
  /// d'un beneficiaire decoche puis recoche est garde (W-337). Une entree
  /// `null` : le titulaire a retire le montant suggere ; aucune entree : le
  /// montant suggere s'applique.
  final Set<String> _selection = <String>{};
  final Map<String, Montant?> _montants = <String, Montant?>{};

  /// Le titulaire regle seulement les frais dus par la famille : aucun profil
  /// n'est coche, le serveur calcule la dette.
  bool _detteSeule = false;

  @override
  void initState() {
    super.initState();
    // Stripe.js se charge pendant que la famille choisit les montants, plus
    // apres « Payer ».
    prechargerStripe();
    // GAINS : la fonction de paiement se reveille pendant que la famille
    // choisit, plus au toucher de « Payer ».
    if (ref.read(portRechargeFoyerProvider) case final ChauffePaiement c) {
      c.chaufferPaiement();
    }
    _selection.addAll(widget.preselection);
    _commande = switch (widget.commandeSuivie) {
      final String c when !ref.read(paiementsQuittesProvider).contains(c) => c,
      _ => null,
    };
    // PAIEMENT-ECRANS (24/12/2026) : ce qui a ete lu a une visite d'avant ne
    // vaut plus (un mois paye depuis, ici ou par l'autre parent). La liste se
    // relit a chaque ouverture, et son recapitulatif part quand elle arrive
    // (`ref.listen` dans `build`). Hors ligne, elle reste lisible : rien ne
    // se paie, et le reseau revenu la relit. Sous le resultat d'un paiement,
    // elle attend sa confirmation.
    final AsyncValue<List<BeneficiaireRecharge>> lecture = ref.read(
      beneficiairesRechargeProvider,
    );
    _ancienne =
        _commande == null &&
        (lecture.hasValue || lecture.hasError) &&
        !(ref.read(horsLigneProvider).value ?? false);
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;
      if (!_ancienne) {
        _actualiser();
      } else if (!ref.read(beneficiairesRechargeProvider).isLoading) {
        _invaliderListe();
      }
    });
  }

  /// Vrai tant que la liste lue avant cette ouverture n'est pas relue : elle
  /// n'est ni montree (un montant deja paye) ni envoyee au serveur.
  bool _ancienne = false;

  /// Relit les profils a payer, et les frais dus par la famille.
  void _invaliderListe() => ref
    ..invalidate(beneficiairesRechargeProvider)
    ..invalidate(detteFamilleProvider);

  /// Le numero de la derniere demande de recapitulatif : une reponse plus
  /// ancienne est ignoree, elle ne correspond plus aux choix affiches.
  int _demande = 0;
  bool _verifEnCours = false;
  _EchecRecharge? _echecVerif;
  String? _dependanceVerif;
  RecapitulatifRecharge? _recapitulatif;

  /// Les choix que le serveur a refuses : ils ne repartent pas tout seuls, ni
  /// en changeant les cases. « Verifier a nouveau » les renvoie une fois : la
  /// cause a pu passer.
  final Set<String> _refuses = <String>{};

  /// Le total a change sans geste (des choix refuses, ou la liste relue pendant
  /// que la page etait ouverte) : il porte « Le montant a change » jusqu'au
  /// geste suivant.
  bool _montantMisAJour = false;

  /// Le dernier total montre pour les choix en cours ; `null` apres un geste.
  String? _totalVu;

  /// Le moyen de paiement retenu : le seul rendu au lancement.
  RailPaiement _rail = RailPaiement.webStripe;

  /// Une cle par recapitulatif : une nouvelle tentative apres une coupure
  /// reprend la meme ; un autre recapitulatif en tire une autre.
  String _cle = const Uuid().v4();
  bool _paiementEnCours = false;
  _EchecRecharge? _echecPaiement;

  /// La commande rendue par le paiement : plus de « Payer » sur cette page,
  /// seulement son suivi (FI-8, « Ne payez pas une seconde fois »).
  String? _commande;

  /// La reponse d'un paiement est perdue (D5) : il est peut-etre passe. Les
  /// choix ne se modifient plus et la cle reste la meme ; seule une nouvelle
  /// tentative (meme cle) ou le retour aux paiements du foyer, ou l'on verifie,
  /// reste possible : jamais un second paiement sous une autre cle. Une
  /// recharge rouverte plus tard tire une autre cle : seul le serveur peut
  /// alors reconnaitre le paiement en suspens.
  bool get _paiementIncertain => _echecPaiement == _EchecRecharge.reseau;

  /// Le paiement est parti, part, ou s'est arrete sur l'etat honnete : les
  /// choix se figent, le recapitulatif aussi.
  bool get _engage =>
      _paiementEnCours || _commande != null || _echecPaiement != null;

  /// Le montant retenu pour [b] : celui que le titulaire a choisi, sinon le
  /// montant rappele s'il est propose, sinon le montant suggere par la source.
  /// Un montant nul n'est jamais retenu. Un profil qui n'a qu'un choix le
  /// retient a la coche : la case seule decide, il n'y a ni « moins » ni « plus
  /// ».
  Montant? _montantDe(BeneficiaireRecharge b) {
    if (_unSeulChoix(b)) {
      final Montant seul = b.montantsProposes.single;
      return seul.estNul ? null : seul;
    }
    final Montant? rappele = widget.montantsInitiaux[b.id];
    // Un montant choisi que la liste relue ne propose plus n'est pas retenu.
    final Montant? choisi = _montants[b.id];
    final Montant? m =
        _montants.containsKey(b.id) &&
            (choisi == null || b.montantsProposes.contains(choisi))
        ? choisi
        : rappele != null && b.montantsProposes.contains(rappele)
        ? rappele
        : b.montantSuggere;
    return m == null || m.estNul ? null : m;
  }

  /// Vrai quand la source ne propose qu'un montant a [b] : un mois a la fois
  /// (le reglage de la direction, 1 par defaut), ce qui est du seul, ou un
  /// seul mois avant le debut des cours.
  bool _unSeulChoix(BeneficiaireRecharge b) => b.montantsProposes.length == 1;

  /// Vrai quand [b] est coche, et qu'il a encore quelque chose a payer.
  bool _coche(BeneficiaireRecharge b) => b.payable && _selection.contains(b.id);

  /// Les frais dus par la famille tels que le serveur les lit, ou `null`.
  Montant? get _fraisDus {
    final DetteFamille? dette = ref.read(detteFamilleProvider).value;
    return dette != null && dette.ouverte ? dette.total : null;
  }

  /// Vrai quand le titulaire regle les frais dus, et qu'il en reste.
  bool get _regleFrais => _detteSeule && _fraisDus != null;

  List<MontantRecharge> _choix(List<BeneficiaireRecharge> liste) => _detteSeule
      ? <MontantRecharge>[
          if (_fraisDus case final Montant m)
            MontantRecharge(beneficiaireId: '', montant: m, detteFamille: true),
        ]
      : <MontantRecharge>[
          for (final BeneficiaireRecharge b in liste)
            if (_coche(b))
              if (_montantDe(b) case final Montant m)
                MontantRecharge(
                  beneficiaireId: b.id,
                  montant: m,
                  nbMois: b.optionPour(m)?.nbMois,
                ),
        ];

  /// Des choix tels qu'ils partent au serveur, dans un ordre fixe : de quoi
  /// reconnaitre ceux qu'il a deja refuses.
  static String _signature(List<MontantRecharge> choix) => (<String>[
    for (final MontantRecharge c in choix)
      '${c.beneficiaireId} ${c.montant.mineur} ${c.montant.devise} ${c.nbMois}',
  ]..sort()).join('|');

  /// Au moins un beneficiaire coche, et un montant pour chacun.
  bool _pret(List<BeneficiaireRecharge> liste) {
    if (_detteSeule) return _choix(liste).isNotEmpty;
    final int coches = liste.where(_coche).length;
    return coches > 0 && _choix(liste).length == coches;
  }

  /// Les choix ont change (ou le reseau, ou la liste) : le recapitulatif
  /// affiche ne vaut plus. Un nouveau part si les choix sont complets et le
  /// reseau present ; sinon la page dit pourquoi « Payer » attend. Une liste
  /// d'une visite d'avant ne verifie rien : elle se relit d'abord. Des choix
  /// deja refuses par le serveur ne repartent pas : la page le dit.
  void _actualiser() {
    if (!mounted || _engage || _ancienne) return;
    // « Regler les frais dus » : ils se relisent avec la liste.
    if (_detteSeule && ref.read(detteFamilleProvider).isLoading) return;
    final List<BeneficiaireRecharge>? liste = ref
        .read(beneficiairesRechargeProvider)
        .value;
    final bool horsLigne = ref.read(horsLigneProvider).value ?? false;
    final int demande = ++_demande;
    if (liste == null || horsLigne || !_pret(liste)) {
      setState(() {
        _verifEnCours = false;
        _echecVerif = null;
        _recapitulatif = null;
      });
      return;
    }
    final List<MontantRecharge> choix = _choix(liste);
    if (_refuses.contains(_signature(choix))) {
      setState(() {
        _verifEnCours = false;
        _echecVerif = _EchecRecharge.refuse;
        _recapitulatif = null;
        _montantMisAJour = true;
      });
      return;
    }
    unawaited(_verifier(choix, demande));
  }

  /// Un geste de choix : ce que le serveur avait change est lu, le
  /// recapitulatif se refait.
  void _choisir(VoidCallback geste) {
    setState(() {
      _montantMisAJour = false;
      _totalVu = null;
      geste();
    });
    _actualiser();
  }

  void _basculer(String id, bool coche) => _choisir(() {
    if (coche) {
      _detteSeule = false;
      _selection.add(id);
    } else {
      _selection.remove(id);
    }
  });

  /// « Ajouter {prenom} a la recharge » (bandeau) : le profil coche, avec le
  /// montant que la source suggere (revue ligne 7 d).
  void _ajouter(BeneficiaireRecharge b) => _choisir(() {
    _detteSeule = false;
    _selection.add(b.id);
    _montants.remove(b.id);
  });

  /// Le montant voisin dans la liste rendue : le suivant ([pas] = 1) ou le
  /// precedent ([pas] = -1) ; avant le premier, aucun montant. Rien n'est
  /// additionne : l'ecran se deplace dans la liste de la source (FI6).
  void _deplacer(BeneficiaireRecharge b, int pas) => _choisir(() {
    final List<Montant> proposes = b.montantsProposes;
    final int i = switch (_montantDe(b)) {
      final Montant m => proposes.indexOf(m),
      null => -1,
    };
    final int cible = i + pas;
    _montants[b.id] = cible < 0 || cible >= proposes.length
        ? null
        : proposes[cible];
  });

  Future<void> _verifier(List<MontantRecharge> choix, int demande) async {
    setState(() {
      // Le recapitulatif d'avant reste lisible, « Payer » attend le nouveau.
      _verifEnCours = true;
      _echecVerif = null;
    });
    final RecapitulatifRecharge recapitulatif;
    try {
      recapitulatif = await ref
          .read(portRechargeFoyerProvider)
          .verifierMontants(choix);
    } on CapaciteIndisponible catch (e) {
      if (mounted && demande == _demande) {
        setState(() {
          _verifEnCours = false;
          _recapitulatif = null;
          _echecVerif = _EchecRecharge.indisponible;
          _dependanceVerif = e.dependance;
        });
      }
      return;
    } on Object catch (e) {
      if (!mounted || demande != _demande) return;
      if (e is PostgrestException && refusSansRelance(e)) {
        // Un refus n'est pas une coupure : le serveur ne propose plus ces choix
        // (un mois paye entre-temps, un prix change). Les renvoyer rendrait le
        // meme refus ; la liste se relit, et le total se refait avec ce qu'il
        // propose maintenant.
        _refuses.add(_signature(choix));
        _montantMisAJour = true;
        _relireListe();
        return;
      }
      setState(() {
        _verifEnCours = false;
        _recapitulatif = null;
        _echecVerif = _EchecRecharge.reseau;
      });
      return;
    }
    if (!mounted || demande != _demande) return;
    setState(() {
      _verifEnCours = false;
      if (_totalVu case final String vu when vu != recapitulatif.total) {
        _montantMisAJour = true;
      }
      _totalVu = recapitulatif.total;
      _recapitulatif = recapitulatif;
      _cle = const Uuid().v4();
    });
  }

  /// Relit la liste ; le recapitulatif se refait quand elle arrive, avec les
  /// montants que le serveur propose maintenant. Rien ne part avec la liste
  /// d'avant : l'attente se voit sur le total et sur « Payer ».
  void _relireListe() {
    setState(() {
      _demande++;
      _verifEnCours = true;
      _echecVerif = null;
      _echecPaiement = null;
      _recapitulatif = null;
    });
    _invaliderListe();
  }

  /// « Verifier a nouveau » apres un refus : la liste se relit, et ce qu'elle
  /// propose repart une fois, meme si c'est ce qui venait d'etre refuse.
  void _verifierDeNouveau() {
    _refuses.clear();
    _montantMisAJour = false;
    _relireListe();
  }

  /// Le montant a change : l'echec s'efface, les offres se relisent (un montant
  /// qui n'existe plus n'est pas retenu).
  void _relireApresChangement() {
    _montants.clear();
    _relireListe();
  }

  void _retour() {
    if (_paiementEnCours) return;
    if (_paiementIncertain || _commande != null) {
      // Paiement non confirme (D5) ou commande rendue : le retour mene la ou
      // l'on verifie, jamais a une recharge qui tirerait une autre cle.
      widget.onTerminee();
      return;
    }
    widget.onAbandon();
  }

  /// Ce que [r] paie, en une ligne par profil, pour la page de la carte.
  ResumePaiement _resume(RecapitulatifRecharge r) {
    final Map<String, BeneficiaireRecharge> profils =
        <String, BeneficiaireRecharge>{
          for (final BeneficiaireRecharge b
              in ref.read(beneficiairesRechargeProvider).value ??
                  const <BeneficiaireRecharge>[])
            b.id: b,
        };
    String? mois(String id) => switch (profils[id]) {
      final BeneficiaireRecharge b => switch (_montantDe(b)) {
        final Montant m => moisPayes(b, b.optionPour(m)),
        null => null,
      },
      null => null,
    };
    return ResumePaiement(
      total: r.total,
      lignes: <LigneResume>[
        for (final LigneRecapitulatif l in r.lignes)
          (qui: l.prenom, mois: mois(l.beneficiaireId), montant: l.montantPaye),
        if (r.detteFamille case final String dette)
          (
            qui: t.adulte.recharge.detteFamilleLigne,
            mois: null,
            montant: dette,
          ),
      ],
    );
  }

  Future<void> _payer(RecapitulatifRecharge recapitulatif) async {
    // Double envoi : un seul appel part, le bouton attend la reponse ; une
    // commande deja rendue ne se repaie pas.
    if (_paiementEnCours || _verifEnCours || _commande != null) return;
    setState(() {
      _paiementEnCours = true;
      _echecPaiement = null;
      _montantMisAJour = false;
    });
    _EchecRecharge? echec;
    String? commande;
    try {
      commande = await ref
          .read(portRechargeFoyerProvider)
          .payer(recapitulatifId: recapitulatif.id, cle: _cle);
    } on CapaciteIndisponible {
      echec = _EchecRecharge.indisponible;
    } on PaiementPrecedentOuvert {
      echec = _EchecRecharge.precedentOuvert;
    } on MontantChange {
      echec = _EchecRecharge.montantChange;
    } on PaiementRefuse catch (e) {
      echec = switch (e.cause) {
        CausePaiementRefuse.session => _EchecRecharge.session,
        CausePaiementRefuse.titulaire => _EchecRecharge.titulaire,
        CausePaiementRefuse.recapitulatif => _EchecRecharge.refuse,
      };
    } on Object {
      echec = _EchecRecharge.reseau;
    }
    if (!mounted) return;
    if (commande != null) {
      ref
          .read(resumesPaiementProvider.notifier)
          .noter(commande, _resume(recapitulatif));
    }
    setState(() {
      _paiementEnCours = false;
      _echecPaiement = echec;
      _commande = commande;
    });
    // Le resultat relit l'etat de la commande : rien n'est conclu ici.
    if (commande != null) widget.onPaye(commande);
  }

  @override
  Widget build(BuildContext context) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    // La liste lue (ou relue apres un echec) et le reseau revenu ou perdu :
    // le recapitulatif suit, sans geste de plus.
    ref
      ..listen<AsyncValue<List<BeneficiaireRecharge>>>(
        beneficiairesRechargeProvider,
        (
          AsyncValue<List<BeneficiaireRecharge>>? _,
          AsyncValue<List<BeneficiaireRecharge>> apres,
        ) {
          if (apres.isLoading && !apres.retrying) return;
          // Relue, ou la relecture a echoue (l'echec se dit alors a la place
          // de la liste) : ce qui s'affiche est de maintenant.
          final bool relue = apres.hasValue && !apres.hasError;
          setState(() {
            _ancienne = false;
            if (!relue) _verifEnCours = false;
          });
          if (relue) _actualiser();
        },
      )
      ..listen<AsyncValue<DetteFamille>>(detteFamilleProvider, (
        AsyncValue<DetteFamille>? _,
        AsyncValue<DetteFamille> apres,
      ) {
        // « Regler les frais dus » : le total suit les frais relus.
        if (_detteSeule &&
            !apres.isLoading &&
            !ref.read(beneficiairesRechargeProvider).isLoading) {
          _actualiser();
        }
      }, weak: true)
      // La page de la carte est quittee sans presser « Payer » : rien n'est
      // parti, « Le paiement est envoye » serait faux. On peut payer, avec un
      // recapitulatif neuf ; le serveur ferme l'ancien formulaire avant d'en
      // ouvrir un autre.
      ..listen<Set<String>>(paiementsQuittesProvider, (
        Set<String>? _,
        Set<String> quittes,
      ) {
        if (_commande == null || !quittes.contains(_commande)) return;
        setState(() => _commande = null);
        _verifierDeNouveau();
      })
      ..listen<AsyncValue<bool>>(horsLigneProvider, (
        AsyncValue<bool>? avant,
        AsyncValue<bool> apres,
      ) {
        final bool perdu = apres.value ?? false;
        if ((avant?.value ?? false) == perdu) return;
        // Le reseau revenu : un paiement a pu passer pendant la coupure, la
        // liste se relit avant toute verification.
        if (perdu) {
          _actualiser();
        } else if (!_engage) {
          _relireListe();
        }
      });
    final Widget page = PopScope(
      canPop: !_paiementEnCours && !_paiementIncertain && _commande == null,
      onPopInvokedWithResult: (bool fait, Object? _) {
        if (!fait) _retour();
      },
      // « Recharge » et « Choisissez les profils et les montants » : un titre,
      // aucune barre d'etape.
      child: PageShell(
        actionsCoquille: false,
        titre: t.adulte.recharge.titre,
        // Un seul beneficiaire rendu (adulte autonome, foyer d'un enfant) : la
        // phrase au singulier. Aucun profil n'a rien a payer : rien a choisir.
        sousTitre: switch (ref.watch(beneficiairesRechargeProvider).value) {
          final List<BeneficiaireRecharge> l
              when l.isNotEmpty &&
                  !l.any((BeneficiaireRecharge b) => b.payable) =>
            null,
          final List<BeneficiaireRecharge>? l when _unSeul(l) =>
            t.adulte.recharge.phraseUnique,
          _ => t.adulte.recharge.phrase,
        },
        onRetour: _retour,
        child: _corps(context, horsLigne),
      ),
    );
    final bool epingle = _epingle(context);
    final MediaQueryData media = MediaQuery.of(context);
    // Le meme arbre avec et sans le bouton : la page garde son defilement.
    return Column(
      children: <Widget>[
        Expanded(
          child: MediaQuery(
            data: epingle ? media.removePadding(removeBottom: true) : media,
            child: page,
          ),
        ),
        if (epingle)
          ColoredBox(
            color: AppPalette.of(context).surfaceCanvas.background,
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.sm + media.padding.bottom,
              ),
              child: _boutonPayer(horsLigne, pleineLargeur: true),
            ),
          ),
      ],
    );
  }

  /// Au telephone, la famille arrive avec l'eleve deja choisi (« Payer 40 \$ »
  /// de l'accueil ou de l'avis) : le bouton final se voit sans defiler,
  /// au-dessus de la barre du bas (directeur, 01/01/2027). Ailleurs, il reste
  /// sous le moyen de paiement.
  bool _epingle(BuildContext context) {
    final AsyncValue<List<BeneficiaireRecharge>> lue = ref.watch(
      beneficiairesRechargeProvider,
    );
    return widget.preselection.isNotEmpty &&
        _commande == null &&
        _echecPaiement != _EchecRecharge.indisponible &&
        !_ancienne &&
        // Un echec prend la place de la liste : aucun « Payer » sous lui.
        !lue.hasError &&
        AppGabarit.de(context) == Gabarit.mobile &&
        MediaQuery.sizeOf(context).height >= AppGabarit.hauteurMinEpingle &&
        (lue.value ?? const <BeneficiaireRecharge>[]).any(
          (BeneficiaireRecharge b) => b.payable,
        );
  }

  /// Les moyens que la politique active ouvre, sinon le seul paiement web du
  /// lancement ; jamais un rail StoreKit ou Play.
  List<RailPaiement> _rails() {
    final Set<RailPaiement> ouverts =
        ref.watch(politiqueActiveProvider).value?.railsActifs ??
        const <RailPaiement>{RailPaiement.webStripe};
    return <RailPaiement>[
      for (final RailPaiement r in RailPaiement.values)
        if (ouverts.contains(r) && LigneMoyenPaiement.estMontre(r)) r,
    ];
  }

  /// « Payer {total} », ou le suivi d'une commande deja rendue.
  Widget _boutonPayer(bool horsLigne, {bool pleineLargeur = false}) {
    final RecapitulatifRecharge? recapitulatif = _recapitulatif;
    final String? commande = _commande;
    final bool payable =
        recapitulatif != null &&
        !_verifEnCours &&
        !horsLigne &&
        _rails().isNotEmpty &&
        _echecVerif == null;
    return ActionPrincipale(
      key: commande != null
          ? RechargeFoyerPage.suivreKey
          : RechargeFoyerPage.payerKey,
      // Le total que la source vient de rendre : un choix change, le bouton dit
      // le nouveau total, jamais l'ancien.
      libelle: commande != null
          ? t.adulte.recharge.suivrePaiement
          : recapitulatif != null && !_verifEnCours
          ? t.adulte.recharge.payer(montant: recapitulatif.total)
          : t.adulte.recharge.payerSeul,
      fleche: commande != null,
      affirmee: pleineLargeur,
      onPress: commande != null
          ? () => widget.onPaye(commande)
          : switch (recapitulatif) {
              final RecapitulatifRecharge r when payable => () => unawaited(
                _payer(r),
              ),
              _ => null,
            },
      enCours: commande == null && (_paiementEnCours || _verifEnCours),
      pleineLargeur: pleineLargeur,
    );
  }

  /// La phrase des jours pour annuler : le nombre vient de la politique en
  /// vigueur ; non lu (lecture en cours, en erreur, ou aucune duree), la phrase
  /// sans nombre, jamais un nombre invente.
  static String _phraseAnnuler(AsyncValue<int?> delai) {
    final int? jours = delai.asData?.value;
    if (jours == null || jours <= 0) return t.adulte.recharge.annulerSansDuree;
    return LibellesGroupe.insecable(
      t.adulte.recharge.annulerDansDelai(jours: jours),
    );
  }

  /// Vrai quand la source ne rend qu'un beneficiaire : rien a repartir.
  static bool _unSeul(List<BeneficiaireRecharge>? liste) => liste?.length == 1;

  /// L'accent de profil choisi par le tuteur (K-62), `null` sans choix.
  AccentProfil? _accent(String id) =>
      accentLu(ref.watch(accentsProfilsProvider), id);

  Widget _corps(BuildContext context, bool horsLigne) {
    // Hors ligne, des beneficiaires deja lus restent affiches. Une liste d'une
    // visite d'avant attend sa relecture : le squelette, jamais un montant
    // qui n'est plus du.
    final AsyncValue<List<BeneficiaireRecharge>> lue = ref.watch(
      beneficiairesRechargeProvider,
    );
    final AsyncValue<List<BeneficiaireRecharge>> lecture = _ancienne
        ? const AsyncLoading<List<BeneficiaireRecharge>>()
        : lectureHorsLigne(lue, horsLigne: horsLigne);
    void relire() => ref.invalidate(beneficiairesRechargeProvider);
    final Object? erreur = lecture.hasError ? lecture.error : null;
    final Widget etat;
    if (erreur is CapaciteIndisponible) {
      etat = EtatSysteme(
        nature: NatureEtat.indisponible,
        titre: t.adulte.recharge.indisponibleTitre,
        phrase: t.adulte.recharge.indisponiblePhrase,
        dependance: erreur.dependance,
      );
    } else if (erreur is PostgrestException && erreur.code == '42501') {
      // Le second parent recoit aussi les avis de paiement : le serveur ne lui
      // ouvre pas la liste, ce n'est pas une panne.
      final (:String titre, :String phrase) = _phraseRefus(
        CausePaiementRefuse.titulaire,
      );
      etat = EtatSysteme(
        nature: NatureEtat.accesRefuse,
        titre: titre,
        phrase: phrase,
      );
    } else if (sansDonneesHorsLigne(lecture, horsLigne: horsLigne)) {
      // Sans reseau ni beneficiaires deja lus : le bandeau de `PageShell` dit
      // le reseau, le bloc dit ce qui manque.
      etat = EtatSansDonnees(
        quoi: t.adulte.recharge.sansDonnees,
        onAction: relire,
      );
    } else {
      return BlocAsynchrone<List<BeneficiaireRecharge>>(
        valeur: lecture,
        squelette: const _Colonne(auBordDeDebut: true, child: Skeleton.liste()),
        onReessayer: relire,
        estVide: (List<BeneficiaireRecharge> l) => l.isEmpty,
        // Les textes des soldes vides, libelles provisoires D4.
        vide: _Colonne(
          auBordDeDebut: true,
          child: EtatSysteme(
            nature: NatureEtat.aucunResultat,
            titre: t.adulte.paiements.aucunBeneficiaireTitre,
            phrase: t.adulte.paiements.aucunBeneficiairePhrase,
          ),
        ),
        construire: (List<BeneficiaireRecharge> liste) =>
            _contenu(context, _enTete(liste), horsLigne),
      );
    }
    return _Colonne(auBordDeDebut: true, child: etat);
  }

  /// Les eleves deja choisis a l'arrivee d'abord, puis ceux qui doivent, puis
  /// les autres, chacun dans l'ordre du foyer.
  List<BeneficiaireRecharge> _enTete(List<BeneficiaireRecharge> liste) {
    if (widget.preselection.isEmpty) return liste;
    int rang(BeneficiaireRecharge b) => widget.preselection.contains(b.id)
        ? 0
        : b.montantSuggere != null
        ? 1
        : 2;
    return <BeneficiaireRecharge>[
      for (int r = 0; r < 3; r++)
        for (final BeneficiaireRecharge b in liste)
          if (rang(b) == r) b,
    ];
  }

  /// La page, une fois les profils lus : une colonne, ou les profils et le
  /// paiement cote a cote a partir de la classe large (maquette 07 ; contrat
  /// D : jamais une colonne de telephone centree sur un bureau).
  Widget _contenu(
    BuildContext context,
    List<BeneficiaireRecharge> liste,
    bool horsLigne,
  ) {
    final bool large =
        AppGabarit.classe(MediaQuery.sizeOf(context).width) ==
        ClasseLargeur.large;
    final Widget profils = _profils(context, liste, large: large);
    // La repartition : un seul paiement, chaque montant au solde de son profil,
    // jamais un solde commun. Sans objet pour un seul profil. Toujours sous le
    // total qu'elle explique, dans la colonne du paiement.
    final Widget? repartition = _unSeul(liste)
        ? null
        : _Note(
            key: RechargeFoyerPage.repartitionKey,
            texte: t.adulte.recharge.repartition,
            attenuee: true,
          );
    final Widget? bandeau = _bandeau(liste);
    final Widget? fraisDus = _carteFraisDus(liste);
    // Des frais de famille dans un paiement a verifier ne sont plus dans la
    // dette : la page dit ou ils sont, au lieu de se taire.
    final bool fraisAVerifier =
        ref.watch(detteFamilleProvider).value?.aVerifier ?? false;
    // Personne n'a rien a payer (acces offert, mois deja payes, aucun creneau)
    // et la famille ne doit rien : chaque ligne dit pourquoi, sans total, sans
    // moyen de paiement ni « Payer ».
    final bool rienAPayer =
        !_engage &&
        fraisDus == null &&
        !liste.any((BeneficiaireRecharge b) => b.payable);
    // Sur bureau, l'explication passe dans la colonne d'aide du milieu.
    final Widget? paiement = rienAPayer
        ? null
        : _paiement(
            context,
            liste,
            horsLigne,
            repartition: large ? null : repartition,
          );
    if (!large) {
      return _Colonne(
        auBordDeDebut: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (bandeau != null) ...<Widget>[bandeau, Ecart.vXl],
            if (fraisAVerifier) ...<Widget>[
              const BandeauFraisAVerifier(),
              Ecart.vXl,
            ],
            if (fraisDus != null) ...<Widget>[fraisDus, Ecart.vXl],
            profils,
            if (paiement != null) ...<Widget>[Ecart.vXl, paiement],
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (fraisAVerifier) ...<Widget>[
          const BandeauFraisAVerifier(),
          Ecart.vXl,
        ],
        if (fraisDus != null) ...<Widget>[fraisDus, Ecart.vXl],
        // Les trois colonnes de la maquette 07 : profils, aide, paiement.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(flex: 5, child: profils),
            Ecart.hXl,
            // La carte d'aide n'a pas de titre (aucun texte neuf) : une
            // reserve de la hauteur d'un titre de groupe, muette et
            // invisible, aligne son haut sur les cartes voisines.
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ExcludeSemantics(
                    child: Opacity(
                      opacity: 0,
                      child: _titreGroupe(
                        context,
                        t.adulte.recharge.recapitulatif,
                      ),
                    ),
                  ),
                  Ecart.vSm,
                  _aide(context, rienAPayer ? null : repartition),
                ],
              ),
            ),
            Ecart.hXl,
            Expanded(flex: 4, child: paiement ?? const SizedBox.shrink()),
          ],
        ),
        if (bandeau != null) ...<Widget>[Ecart.vXxl, bandeau],
      ],
    );
  }

  /// « Regler les frais dus » (PAIEMENT-SUITE, directeur 28/11/2026 : une
  /// famille endettee doit pouvoir payer) : seulement quand la famille doit
  /// des frais et qu'aucun profil n'a de mois d'avance a payer. Le montant et
  /// la dette sont ceux du serveur (`ma_dette_famille`, puis le recapitulatif).
  Widget? _carteFraisDus(List<BeneficiaireRecharge> liste) {
    final Montant? montant = ref.watch(detteFamilleProvider).value?.total;
    final DetteFamille? dette = ref.watch(detteFamilleProvider).value;
    if (montant == null || dette == null || !dette.ouverte) return null;
    final bool avancePossible = liste.any(
      (BeneficiaireRecharge b) =>
          b.options.any((OptionPaiement o) => o.nbMois > 0),
    );
    if (avancePossible || _engage) return null;
    final String somme = sansAncre(formaterMontant(montant));
    return _Carte(
      key: RechargeFoyerPage.fraisDusKey,
      lignes: <Widget>[
        _Note(
          texte: t.adulte.recharge.fraisDusPhrase(montant: somme),
          attenuee: true,
        ),
        Ecart.vMd,
        if (_detteSeule) ...<Widget>[
          _Note(texte: t.adulte.recharge.fraisDusRetenus(montant: somme)),
          Ecart.vSm,
          LienFleche(
            key: RechargeFoyerPage.fraisDusAnnulerKey,
            libelle: t.adulte.recharge.fraisDusAnnuler,
            fleche: false,
            alignerEnDebut: true,
            onPress: () => _choisir(() => _detteSeule = false),
          ),
        ] else
          LienFleche(
            key: RechargeFoyerPage.fraisDusReglerKey,
            libelle: t.adulte.recharge.fraisDusRegler(montant: somme),
            alignerEnDebut: true,
            onPress: () => _choisir(() {
              _detteSeule = true;
              _selection.clear();
            }),
          ),
      ],
    );
  }

  /// La colonne d'aide du milieu (maquette 07) : l'explication du paiement
  /// unique quand plusieurs profils sont rechargeables, puis les trois
  /// faits du bas de la fiche Finances, avec leurs icones (textes existants,
  /// aucun texte neuf ; R3-02, decide par delegation le 08/10).
  Widget _aide(BuildContext context, Widget? repartition) {
    final AppPalette palette = AppPalette.of(context);
    final TextStyle style = palette.inkMuted.applyTo(
      Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
    );
    final finances = t.ficheEleve.finances;
    final List<({AppIcon icone, String texte})> faits =
        <({AppIcon icone, String texte})>[
          (icone: AppIcons.creneaux, texte: finances.faitSeance),
          (icone: AppIcons.horloge, texte: finances.faitPeriode),
          (icone: AppIcons.historique, texte: finances.noteAbsences),
        ];
    return _Carte(
      key: RechargeFoyerPage.aideKey,
      lignes: <Widget>[
        if (repartition != null) ...<Widget>[repartition, Ecart.vLg],
        for (final (int i, ({AppIcon icone, String texte}) f)
            in faits.indexed) ...<Widget>[
          if (i > 0) Ecart.vMd,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ExcludeSemantics(
                child: IconTheme(
                  data: palette.inkMuted.asIconTheme(size: AppSpacing.xl),
                  child: Icon(f.icone.repos),
                ),
              ),
              Ecart.hSm,
              Expanded(child: Text(f.texte, style: style)),
            ],
          ),
        ],
      ],
    );
  }

  /// Le titre d'un groupe de la page.
  Widget _titreGroupe(BuildContext context, String texte) => Semantics(
    header: true,
    child: Text(
      texte,
      style: AppPalette.of(context).inkStrong.applyTo(
        Theme.of(context).textTheme.titleMedium ?? const TextStyle(),
      ),
    ),
  );

  /// « Profils a recharger » : une seule carte a lignes fines, les profils
  /// etant lies par le meme paiement (K-55). [large] : la colonne du bureau.
  Widget _profils(
    BuildContext context,
    List<BeneficiaireRecharge> liste, {
    required bool large,
  }) {
    // Le montant en bout de ligne quand la place le permet (tablette,
    // bureau, texte peu agrandi) ; sinon sous la ligne, au bord de fin.
    final bool place =
        AppGabarit.classe(MediaQuery.sizeOf(context).width) !=
            ClasseLargeur.compacte &&
        MediaQuery.textScalerOf(context).scale(1) <=
            AppGabarit.seuilTexteColonne;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        // La colonne elle-meme doit aussi avoir la place : sur bureau, la
        // moitie de la page ne fait que 430 a 1200 et 470 a 1280, et le solde,
        // serre a cote du montant, y passait sur trois lignes.
        final bool enLigne =
            place && contraintes.maxWidth >= _colonneMontantEnLigne;
        return _listeProfils(context, liste, enLigne: enLigne, large: large);
      },
    );
  }

  /// La largeur de colonne en deca de laquelle le montant passe sous
  /// l'identite : la colonne de dialogue, moins la gouttiere qui separe les
  /// deux colonnes du bureau (540). A 1440 la colonne fait 550 et garde le
  /// montant en ligne ; a 1200 et 1280 il passe dessous.
  static const double _colonneMontantEnLigne =
      AppPage.largeurDialogue - AppSpacing.xl;

  /// Le titre et la carte des profils, le montant [enLigne] ou dessous.
  Widget _listeProfils(
    BuildContext context,
    List<BeneficiaireRecharge> liste, {
    required bool enLigne,
    required bool large,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Le titre au singulier pour un seul profil.
        _titreGroupe(
          context,
          _unSeul(liste)
              ? t.adulte.recharge.profilUnique
              : t.adulte.recharge.profils,
        ),
        Ecart.vSm,
        KeyedSubtree(
          key: RechargeFoyerPage.profilsKey,
          child: CarteGroupee(
            sections: <Widget>[
              for (final BeneficiaireRecharge b in liste)
                _ligneProfil(
                  context,
                  b,
                  enLigne: enLigne,
                  large: large,
                  cases: liste.any((BeneficiaireRecharge b) => b.payable),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// « Acces a regulariser » pour chaque profil rendu a cet etat par les
  /// finances du foyer, sans croix : l'etat dure tant qu'il n'est pas regle.
  /// Rien tant que les finances ne sont pas lues, en echec ou indisponibles
  /// (production).
  Widget? _bandeau(List<BeneficiaireRecharge> liste) {
    if (!widget.regularisation) return null;
    final List<FinancesProfil> profils =
        ref.watch(financesFoyerProvider).value?.profils ??
        const <FinancesProfil>[];
    final List<(BeneficiaireRecharge, FinancesProfil)> aRegler =
        <(BeneficiaireRecharge, FinancesProfil)>[
          for (final BeneficiaireRecharge b in liste)
            for (final FinancesProfil f in profils)
              if (f.profilId == b.id && b.aVerifier == null && aRegulariser(f))
                (b, f),
        ];
    if (aRegler.isEmpty) return null;
    return Column(
      key: RechargeFoyerPage.bandeauKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final (int i, (BeneficiaireRecharge b, FinancesProfil f))
            in aRegler.indexed) ...<Widget>[
          if (i > 0) Ecart.vSm,
          BandeauAttention(
            titre: t.argent.acces.regulariserTitre,
            message: t.adulte.recharge.regularisationDe(
              prenom: b.prenom,
              message: messageRegularisation(f),
            ),
            // Un lien qui ne peut plus rien (profil deja coche ou sans rien a
            // payer, paiement parti) disparait au lieu d'etre grise (K-56).
            action: _coche(b) || !b.payable || _engage
                ? null
                : LienFleche(
                    key: RechargeFoyerPage.ajouterDe(b.id),
                    libelle: t.adulte.recharge.ajouter(prenom: b.prenom),
                    fleche: false,
                    onPress: () => _ajouter(b),
                  ),
          ),
        ],
      ],
    );
  }

  /// La ligne d'un profil : sa case, son identite (avatar, accent, prenom,
  /// solde, montant suggere) et son montant, desactive tant qu'il n'est pas
  /// coche. Un profil sans rien a payer n'a ni case ni montant ; [cases] : un
  /// autre profil en a une, sa place reste, pour que les photos s'alignent.
  Widget _ligneProfil(
    BuildContext context,
    BeneficiaireRecharge b, {
    required bool enLigne,
    required bool large,
    required bool cases,
  }) {
    final bool payable = b.payable;
    final bool coche = _coche(b);
    final String? solde = switch (b.solde) {
      final Montant m => t.adulte.recharge.soldeActuel(
        montant: formaterMontant(m),
      ),
      null => b.soldeRendu,
    };
    // Un seul choix (H22) : la ligne du montant dit deja ce qui est paye ;
    // « Montant suggere » la repetait sans rien a choisir.
    final String? suggere = switch (_unSeulChoix(b) || b.aVerifier != null
        ? null
        : b.montantSuggere) {
      final Montant m => t.adulte.recharge.montantSuggere(
        montant: libelleMontant(b, m) ?? formaterMontant(m),
      ),
      null => null,
    };
    final TextStyle styleRole = AppPalette.of(context).inkMuted
        .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle());
    final List<Widget> details = <Widget>[
      if (solde != null) Text(solde, style: styleRole),
      if (suggere != null) Text(suggere, style: styleRole),
    ];
    final Widget? blocDetails = details.isEmpty
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: details,
          );
    // La case et l'identite se lisent d'un bloc : « Mariam, Solde actuel :
    // 12 $, case cochee ». Le montant se lit a part, avec ses boutons.
    // L11 : sur telephone, le solde et le montant suggere passent SOUS la
    // ligne de la case et de la photo, sur toute la largeur. A cote d'elles,
    // a 320 px et texte x2, il ne leur restait que quelques lettres et les
    // mots se coupaient.
    final Widget identite = MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (cases) ...<Widget>[
                // Sans rien a payer : la place seule, ni vue, ni lue, ni
                // touchee.
                Visibility(
                  visible: payable,
                  maintainState: true,
                  maintainAnimation: true,
                  maintainSize: true,
                  child: Checkbox(
                    key: payable ? RechargeFoyerPage.caseDe(b.id) : null,
                    value: coche,
                    onChanged: _engage || !payable
                        ? null
                        : (bool? valeur) => _basculer(b.id, valeur ?? false),
                  ),
                ),
                Ecart.hSm,
              ],
              Expanded(
                child: AvatarNom.enLigne(
                  prenom: b.prenom,
                  avatar: PhotoEleve(
                    prenom: b.prenom,
                    cleAvatar: null,
                    personneId: b.id,
                    diametre: AppAvatar.moyen,
                  ),
                  enveloppeAvatar: BandeauProfil.enveloppe(
                    diametre: AppAvatar.moyen,
                    accent: _accent(b.id),
                  ),
                  texteEtire: true,
                  styleNom: AppPalette.of(context).inkStrong.applyTo(
                    Theme.of(context).textTheme.titleSmall ?? const TextStyle(),
                  ),
                  roleWidget: enLigne ? blocDetails : null,
                ),
              ),
            ],
          ),
          if (!enLigne && blocDetails != null) ...<Widget>[
            Ecart.vXs,
            blocDetails,
          ],
        ],
      ),
    );
    final Widget montant = _montantProfil(
      b,
      coche: coche,
      modifiable: coche && !_engage,
    );
    final Widget ligne = !payable
        ? identite
        : enLigne
        ? Row(
            children: <Widget>[
              // Sur bureau, l'identite prend les deux tiers : un partage egal
              // laissait au solde et au montant suggere une colonne de quelques
              // mots.
              Expanded(flex: large ? 2 : 1, child: identite),
              Ecart.hMd,
              Flexible(child: montant),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              identite,
              Ecart.vSm,
              Align(alignment: AlignmentDirectional.centerEnd, child: montant),
            ],
          );
    // Chaque montant a sa phrase, lue du serveur.
    final Widget? explication = _explication(b, coche: coche);
    return KeyedSubtree(
      key: RechargeFoyerPage.profilDe(b.id),
      child: explication == null
          ? ligne
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[ligne, Ecart.vSm, explication],
            ),
    );
  }

  /// Ce que le serveur dit de ce profil : la phrase de l'offre choisie et son
  /// detail (prix, remises accordees et non accordees, prorata, dette), ou la
  /// raison pour laquelle rien n'est propose. `null` quand la source ne
  /// l'explique pas (demonstration d'avant).
  Widget? _explication(BeneficiaireRecharge b, {required bool coche}) {
    // Un paiement a verifier dit tout : ni offre, ni limite, ni « rien a
    // payer ».
    if (b.aVerifier case final PaiementAVerifier p) {
      return BandeauAVerifier(
        key: RechargeFoyerPage.explicationDe(b.id),
        paiement: p,
      );
    }
    final Widget? principale = _explicationPrincipale(b, coche: coche);
    // Pourquoi les mois d'avance s'arretent (bourse) ou n'existent pas (acces
    // offert), et « un seul mois avant le debut des cours » meme quand l'offre
    // est choisie. Phrases du serveur.
    final String? limite = phraseLimite(b);
    final String? avant = coche && b.options.isNotEmpty
        ? phraseAvantPremierMois(b)
        : null;
    if (limite == null && avant == null) return principale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ?principale,
        if (avant != null && principale is! _Note) ...<Widget>[
          if (principale != null) Ecart.vSm,
          _Note(
            key: RechargeFoyerPage.avantPremierMoisDe(b.id),
            texte: avant,
            attenuee: true,
          ),
        ],
        if (limite != null) ...<Widget>[
          if (principale != null || avant != null) Ecart.vSm,
          _Note(
            key: RechargeFoyerPage.limiteDe(b.id),
            texte: limite,
            attenuee: true,
          ),
        ],
      ],
    );
  }

  Widget? _explicationPrincipale(
    BeneficiaireRecharge b, {
    required bool coche,
  }) {
    final String? vide = phraseEtat(b);
    if (vide != null) {
      return _Note(
        key: RechargeFoyerPage.explicationDe(b.id),
        texte: vide,
        attenuee: true,
      );
    }
    final Montant? m = _montantDe(b);
    final OptionPaiement? option = m == null ? null : b.optionPour(m);
    if (!coche || option == null) {
      final String? avant = phraseAvantPremierMois(b);
      return avant == null
          ? null
          : _Note(
              key: RechargeFoyerPage.explicationDe(b.id),
              texte: avant,
              attenuee: true,
            );
    }
    return _ExplicationProfil(
      key: RechargeFoyerPage.explicationDe(b.id),
      beneficiaire: b,
      option: option,
      replie: _unSeulChoix(b),
    );
  }

  /// Moins, le montant, plus. Profil non coche : le montant se lit « 0 »
  /// attenue, comme la maquette 04, sans bouton. Profil coche pendant une
  /// commande engagee ([modifiable] faux) : le montant retenu reste lu, en
  /// clair, sans bouton ; c'est celui que le recapitulatif du serveur compte
  /// (RECHARGE-CARTE, 03/11 : la carte disait « 0 $ » quand le
  /// recapitulatif disait 55 $). Un bouton qui ne
  /// peut pas aboutir n'est jamais grise (K-56) : au premier et au dernier
  /// montant, comme les fleches de `BarrePrecedentSuivant`, il disparait et
  /// sa place reste, pour que le montant ne bouge pas.
  ///
  /// Un seul choix (H22, directeur, 18/12/2026 : « par defaut, il ne peut
  /// payer qu'un seul mois ») : ni « moins » ni « plus », ni leur place ;
  /// coche, une seule ligne vraie dit le montant et ce qu'il couvre
  /// (« 75,90 $ : ce qui est du (novembre et decembre) »).
  Widget _montantProfil(
    BeneficiaireRecharge b, {
    required bool coche,
    required bool modifiable,
  }) {
    final List<Montant> proposes = b.montantsProposes;
    final Montant? choisi = _montantDe(b);
    final int i = choisi == null ? -1 : proposes.indexOf(choisi);
    final String? devise = proposes.firstOrNull?.devise;
    final Montant? zero = devise == null ? null : Montant(0, devise);
    final Montant? affiche = coche ? choisi ?? zero : zero;
    if (_unSeulChoix(b)) {
      return Semantics(
        label: t.adulte.recharge.montantPour(prenom: b.prenom),
        liveRegion: modifiable,
        child: KeyedSubtree(
          key: RechargeFoyerPage.montantDe(b.id),
          child: switch (affiche) {
            null => const SizedBox.shrink(),
            final Montant m => _montantLu(
              b,
              m,
              attenue: !coche || choisi == null,
              seul: coche && choisi != null,
            ),
          },
        ),
      );
    }
    const Widget place = SizedBox.square(dimension: AppTouchTarget.standard);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (modifiable && choisi != null)
          BoutonIcone(
            key: RechargeFoyerPage.moinsDe(b.id),
            icone: AppIcons.moins,
            libelle: t.adulte.recharge.diminuer(prenom: b.prenom),
            onPress: () => _deplacer(b, -1),
          )
        else
          place,
        // Souple : un libelle redige long (« 5,00 € (démonstration) ») passe
        // a la ligne au lieu de pousser « plus » hors de l'ecran.
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: AppSpacing.respiration),
            child: Semantics(
              label: t.adulte.recharge.montantPour(prenom: b.prenom),
              liveRegion: modifiable,
              child: Center(
                widthFactor: 1,
                child: KeyedSubtree(
                  key: RechargeFoyerPage.montantDe(b.id),
                  child: switch (affiche) {
                    null => const SizedBox.shrink(),
                    final Montant m => _montantLu(
                      b,
                      m,
                      attenue: !coche || choisi == null,
                    ),
                  },
                ),
              ),
            ),
          ),
        ),
        if (modifiable && i + 1 < proposes.length)
          BoutonIcone(
            key: RechargeFoyerPage.plusDe(b.id),
            icone: AppIcons.ajouter,
            libelle: t.adulte.recharge.augmenter(prenom: b.prenom),
            onPress: () => _deplacer(b, 1),
          )
        else
          place,
      ],
    );
  }

  /// Le montant [m] de [b] : le libelle que la source redige pour lui,
  /// tel quel (la demonstration EA le marque « (demonstration) », F12),
  /// sinon le montant formate. [seul] : la ligne du choix unique, qui dit
  /// aussi les mois couverts (H22).
  Widget _montantLu(
    BeneficiaireRecharge b,
    Montant m, {
    required bool attenue,
    bool seul = false,
  }) => switch (switch (b.optionPour(m)) {
    final OptionPaiement o when seul => libelleChoixUnique(b, o),
    _ => libelleMontant(b, m),
  }) {
    final String redige => Text(
      redige,
      textAlign: seul ? TextAlign.end : TextAlign.center,
      style:
          (attenue
                  ? AppPalette.of(context).inkMuted
                  : AppPalette.of(context).inkStrong)
              .applyTo(
                AppTypography.tabulaire(
                  Theme.of(context).textTheme.bodyLarge ?? const TextStyle(),
                ),
              ),
    ),
    null => MontantArgent(m, attenue: attenue),
  };

  /// Le recapitulatif et le total rendus, le moyen de paiement, puis
  /// « Payer {total} » (maquettes 04 et 07). [repartition] : l'explication,
  /// posee sous le total, dans la meme colonne, a toutes les largeurs.
  Widget _paiement(
    BuildContext context,
    List<BeneficiaireRecharge> liste,
    bool horsLigne, {
    required Widget? repartition,
  }) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final RecapitulatifRecharge? recapitulatif = _recapitulatif;
    final String? commande = _commande;
    final bool arrete =
        commande != null || _echecPaiement == _EchecRecharge.indisponible;
    final List<RailPaiement> rails = _rails();
    final bool aucun = !_regleFrais && !liste.any(_coche);
    // Pourquoi « Payer » attend (K-59).
    final String? raison = aucun
        ? t.adulte.recharge.raisonAucun
        : _pret(liste)
        ? null
        : t.adulte.recharge.raisonMontant;
    final Widget? echecVerif = switch (_echecVerif) {
      // Une lecture manquee : les choix restent.
      _EchecRecharge.reseau ||
      _EchecRecharge.precedentOuvert ||
      _EchecRecharge.session ||
      _EchecRecharge.titulaire ||
      _EchecRecharge.montantChange => EtatSysteme(
        nature: NatureEtat.echecServeur,
        titre: t.adulte.recharge.verificationEchecTitre,
        phrase: t.adulte.recharge.verificationEchecPhrase,
        onAction: _actualiser,
      ),
      // Le serveur refuse ce qu'il propose lui-meme : une nouvelle lecture, sur
      // un geste, peut changer la reponse.
      _EchecRecharge.refuse => EtatSysteme(
        nature: NatureEtat.echecServeur,
        titre: t.adulte.recharge.refusTitre,
        phrase: t.adulte.recharge.refusPhrase,
        libelleAction: t.adulte.recharge.montantChangeAction,
        onAction: _verifierDeNouveau,
      ),
      _EchecRecharge.indisponible => EtatSysteme(
        nature: NatureEtat.indisponible,
        titre: t.adulte.recharge.indisponibleTitre,
        phrase: t.adulte.recharge.indisponiblePhrase,
        dependance: _dependanceVerif,
      ),
      null => null,
    };
    final Widget? etatPaiement = switch ((_echecPaiement, commande)) {
      // L'ecran ne dit que ce qu'il sait, le paiement n'est pas confirme ; la
      // meme cle rend une nouvelle tentative sure.
      (_EchecRecharge.reseau, _) => EtatSysteme(
        nature: NatureEtat.echecServeur,
        titre: t.adulte.recharge.paiementEchecTitre,
        phrase: t.adulte.recharge.paiementEchecPhrase,
      ),
      // La dette ou les mois ont change depuis la verification ; rien n'est
      // parti chez le prestataire, on relit les offres et on verifie de
      // nouveau.
      (_EchecRecharge.montantChange, _) => EtatSysteme(
        key: const ValueKey<String>('recharge-montant-change'),
        nature: NatureEtat.echecServeur,
        titre: t.adulte.recharge.montantChangeTitre,
        phrase: t.adulte.recharge.montantChangePhrase,
        libelleAction: t.adulte.recharge.montantChangeAction,
        onAction: _relireApresChangement,
      ),
      // Le serveur a repondu non : ce n'est pas une coupure. Un recapitulatif perime se refait ; les deux autres causes
      // demandent une nouvelle connexion ou un autre compte.
      (
        _EchecRecharge.refuse ||
            _EchecRecharge.session ||
            _EchecRecharge.titulaire,
        _,
      ) =>
        switch (_phraseRefus(switch (_echecPaiement) {
          _EchecRecharge.session => CausePaiementRefuse.session,
          _EchecRecharge.titulaire => CausePaiementRefuse.titulaire,
          _ => CausePaiementRefuse.recapitulatif,
        })) {
          (:final String titre, :final String phrase) => EtatSysteme(
            nature: NatureEtat.echecServeur,
            titre: titre,
            phrase: phrase,
            libelleAction: _echecPaiement == _EchecRecharge.refuse
                ? t.adulte.recharge.montantChangeAction
                : null,
            onAction: _echecPaiement == _EchecRecharge.refuse
                ? _verifierDeNouveau
                : null,
          ),
        },
      // Le formulaire ouvert avant n'a pas pu etre ferme ; rien n'est paye deux
      // fois, aucun nouveau formulaire ne s'ouvre.
      (_EchecRecharge.precedentOuvert, _) => EtatSysteme(
        key: const ValueKey<String>('recharge-precedent-ouvert'),
        nature: NatureEtat.echecServeur,
        titre: t.payUx.precedentOuvertTitre,
        phrase: t.payUx.precedentOuvertPhrase,
      ),
      // L'etat honnete (F13) : le service manque, jamais « reussi ».
      (_EchecRecharge.indisponible, _) => EtatSysteme(
        nature: NatureEtat.indisponible,
        titre: t.adulte.recharge.paiementIndisponibleTitre,
        phrase: t.adulte.recharge.paiementIndisponiblePhrase,
        dependance: 'FI-BR-06',
        libelleAction:
            widget.libelleRevenirPaiements ??
            t.adulte.recharge.revenirPaiements,
        onAction: widget.onTerminee,
      ),
      // La commande est rendue : son suivi, jamais un second paiement.
      (null, String()) => _Note(texte: t.adulte.recharge.commandeRendue),
      (null, null) => null,
    };
    // Le serveur ne proposait plus le montant choisi : le total est refait, et
    // la famille lit pourquoi il n'est plus le meme.
    final Widget? avis = _montantMisAJour && recapitulatif != null
        ? BandeauAttention(
            ton: TonEtat.accent,
            titre: t.adulte.recharge.montantChangeTitre,
            message: t.adulte.recharge.montantChangeAJour,
          )
        : null;
    final Widget? etat = echecVerif ?? etatPaiement ?? avis;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Une commande suivie sans son recapitulatif (la page placee sous le
        // resultat) : aucun total vide.
        if (commande == null || recapitulatif != null) ...<Widget>[
          _titreGroupe(context, t.adulte.recharge.recapitulatif),
          Ecart.vSm,
          // Le recapitulatif par profil et le total, tels que la source les
          // arrete (ligne 16 b, FI6), et la repartition dite a cote.
          _Carte(
            key: RechargeFoyerPage.totalKey,
            lignes: <Widget>[
              if (recapitulatif != null) ...<Widget>[
                Column(
                  key: RechargeFoyerPage.recapitulatifKey,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final (int i, LigneRecapitulatif l)
                        in recapitulatif.lignes.indexed) ...<Widget>[
                      if (i > 0) Ecart.vMd,
                      _ligneRecapitulatif(context, l),
                    ],
                    // La dette de la famille se paie avec les mois d'avance, dite
                    // a part, comprise dans le total.
                    if (recapitulatif.detteFamille
                        case final String dette) ...<Widget>[
                      Ecart.vMd,
                      LigneCleValeur(
                        key: RechargeFoyerPage.detteFamilleKey,
                        cle: t.adulte.recharge.detteFamilleLigne,
                        valeur: dette,
                        chiffres: true,
                      ),
                    ],
                  ],
                ),
                Ecart.vMd,
              ],
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  Text(
                    t.adulte.recharge.total,
                    style: palette.inkStrong.applyTo(
                      textes.titleSmall ?? const TextStyle(),
                    ),
                  ),
                  if (recapitulatif != null)
                    Text(
                      recapitulatif.total,
                      style: palette.inkStrong.applyTo(
                        AppTypography.tabulaire(
                          textes.titleLarge ?? const TextStyle(),
                        ),
                      ),
                    ),
                ],
              ),
              if (recapitulatif == null && _verifEnCours) ...<Widget>[
                Ecart.vSm,
                const Skeleton.texte(lignes: 1),
              ],
              if (raison != null && !horsLigne) ...<Widget>[
                Ecart.vSm,
                _Note(
                  key: RechargeFoyerPage.raisonKey,
                  texte: raison,
                  attenuee: true,
                ),
              ],
              if (repartition != null) ...<Widget>[Ecart.vMd, repartition],
            ],
          ),
        ],
        if (etat != null) ...<Widget>[
          Ecart.vLg,
          _FocusALApparition(key: RechargeFoyerPage.focusEtatKey, child: etat),
        ],
        Ecart.vXl,
        // Le moyen de paiement : seul le paiement web.
        _titreGroupe(context, t.adulte.recharge.moyen),
        Ecart.vSm,
        Column(
          key: RechargeFoyerPage.moyenKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final (int i, RailPaiement r) in rails.indexed) ...<Widget>[
              if (i > 0) Ecart.vLg,
              LigneMoyenPaiement(
                rail: r,
                retenu: r == _rail,
                // Le rail retenu ne part pas avec le paiement : le choisir
                // reste sans effet sur une tentative en cours.
                onPress: () => setState(() => _rail = r),
              ),
            ],
          ],
        ),
        // Hors ligne : pourquoi « Payer » attend, sans jamais dire que rien
        // n'est paye (D5 : apres une coupure, l'ecran ne le sait pas).
        if (horsLigne && !arrete) ...<Widget>[
          Ecart.vLg,
          _Note(texte: t.adulte.recharge.horsLignePayer),
        ],
        // Un seul bouton dominant, 16 sous le moyen de paiement. Une fois la
        // commande rendue, le seul geste est son suivi.
        if ((commande != null || !arrete) && !_epingle(context)) ...<Widget>[
          Ecart.vLg,
          _Actions(principale: _boutonPayer(horsLigne)),
        ],
        // La famille lit les conditions de remboursement et de contestation
        // AVANT de payer, juste sous « Payer » ; sans cela, les frais d'une
        // contestation ne lui sont pas opposables.
        if (commande == null && !arrete) ...<Widget>[
          // PAIEMENT-UNIFIE P6 (directeur, 23/11/2026) : pourquoi payer avant le
          // premier cours, les jours pour annuler (lus de la politique, jamais
          // en dur), la devise et la taxe, dits avant de payer.
          Ecart.vLg,
          _Note(
            key: RechargeFoyerPage.pourquoiPayerKey,
            texte: t.adulte.recharge.pourquoiPayer,
          ),
          Ecart.vSm,
          _Note(
            key: RechargeFoyerPage.annulerKey,
            texte: _phraseAnnuler(ref.watch(delaiRetractationProvider)),
          ),
          Ecart.vSm,
          _Note(
            key: RechargeFoyerPage.prixEtTaxesKey,
            texte: t.adulte.recharge.prixEtTaxes,
            attenuee: true,
          ),
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: RechargeFoyerPage.conditionsKey,
              libelle: t.adulte.recharge.conditionsRemboursement,
              onPress: () =>
                  GoRouter.of(context).push(TexteJuridique.annulation.chemin),
            ),
          ),
          // La phrase qui rend les frais de contestation opposables : lue avant
          // de payer, sans avoir a ouvrir le texte.
          Ecart.vSm,
          _Note(
            key: RechargeFoyerPage.fraisContestationKey,
            texte: t.adulte.recharge.fraisContestation,
          ),
        ],
      ],
    );
  }

  /// La ligne d'un profil au recapitulatif : qui recoit (sa photo ou ses
  /// initiales, K-44, son accent, K-62, sans Classe, F6) et le montant paye
  /// pour lui, puis la remise seulement si la source la rend avec SON libelle
  /// (F12, ligne 16 a) et les mois couverts. Chaque valeur telle que rendue
  /// (F11, F12). La meme somme n'est plus redite sous des mots de comptable («
  /// Solde attribue », « Statut de l'attribution »).
  Widget _ligneRecapitulatif(BuildContext context, LigneRecapitulatif l) =>
      Column(
        key: RechargeFoyerPage.ligneDe(l.beneficiaireId),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          LigneCleValeur(
            meneur: BandeauProfil(
              avatar: PhotoEleve(
                prenom: l.prenom,
                cleAvatar: null,
                personneId: l.beneficiaireId,
                diametre: AppAvatar.moyen,
              ),
              diametre: AppAvatar.moyen,
              accent: _accent(l.beneficiaireId),
              remontee: LigneCleValeur.margeVerticale,
            ),
            cle: l.prenom,
            valeur: l.montantPaye,
            chiffres: true,
            valeurEnFin: true,
          ),
          if (l.remise case final RemiseRendue r)
            LigneCleValeur(cle: r.libelle, valeur: r.valeur, valeurEnFin: true),
          if (l.moisCouverts case final MoisCouverts c)
            LigneCleValeur(
              cle: t.adulte.recharge.explication.moisCouverts,
              valeur: moisCouvertsEnLettres(c),
              valeurEnFin: true,
            ),
        ],
      );
}

/// Le bloc d'explication d'un profil : la phrase de l'offre choisie, puis le
/// detail ligne par ligne (le meme mot pour le meme fait que partout, K-58).
/// Tout vient du serveur ; rien n'est calcule ici (FI6).
///
/// [replie] (H22, un seul choix) : la ligne du montant dit deja ce qui est
/// paye et pour quels mois ; le detail (prix, remise de famille, prorata)
/// reste a portee, replie sous « Voir le detail » (regle 7 : un texte long
/// se resume puis se deplie). Avant le premier mois, la phrase qui dit quand
/// le mois sera compte ouvre le detail.
class _ExplicationProfil extends StatefulWidget {
  const _ExplicationProfil({
    required this.beneficiaire,
    required this.option,
    this.replie = false,
    super.key,
  });

  final BeneficiaireRecharge beneficiaire;
  final OptionPaiement option;
  final bool replie;

  @override
  State<_ExplicationProfil> createState() => _ExplicationProfilState();
}

class _ExplicationProfilState extends State<_ExplicationProfil> {
  bool _ouvert = false;

  @override
  Widget build(BuildContext context) {
    final BeneficiaireRecharge b = widget.beneficiaire;
    final OptionPaiement o = widget.option;
    final List<Widget> detail = <Widget>[
      for (final LigneExplication l in detailOption(b, o))
        if (l.valeur == null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: _Note(texte: l.cle, attenuee: l.note),
          )
        else
          LigneCleValeur(
            cle: l.cle,
            valeur: l.valeur!,
            detailCle: l.detail,
            chiffres: true,
            valeurEnFin: true,
            valeurForte: l.fort,
          ),
    ];
    if (!widget.replie) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _Note(texte: phraseSynthese(b, o)),
          Ecart.vSm,
          ...detail,
        ],
      );
    }
    final e = t.adulte.recharge.explication;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Semantics(
            expanded: _ouvert,
            child: LienFleche(
              key: RechargeFoyerPage.detailLienDe(b.id),
              libelle: _ouvert ? e.masquerDetail : e.voirDetail,
              fleche: false,
              alignerEnDebut: true,
              onPress: () => setState(() => _ouvert = !_ouvert),
            ),
          ),
        ),
        Depliant(
          child: _ouvert
              ? Column(
                  key: RechargeFoyerPage.detailDe(b.id),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Ecart.vSm,
                    if (o.nbMois > 0 && o.moisCouverts == null) ...<Widget>[
                      _Note(texte: phraseSynthese(b, o)),
                      Ecart.vSm,
                    ],
                    ...detail,
                  ],
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}
