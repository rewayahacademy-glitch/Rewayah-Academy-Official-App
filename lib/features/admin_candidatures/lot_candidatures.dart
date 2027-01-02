// Le traitement groupe des candidatures (LISTES-1, ex `ADM-22`) : la feuille qui
// mene la direction de la selection au rapport, sur les deux RPC de lot de
// CAND-L2A2 (`apercu_lot_candidats`, `executer_lot_candidats`).
//
// **Quatre temps, dans une seule feuille** (`AppBottomSheet`, un seul bouton
// plein) :
//
//   1. **L'apercu**, lu au serveur : les candidatures que le geste fera, celles
//      qu'il exclut avec leur raison en mots, et le nombre a confirmer. Rien
//      n'est ecrit.
//   2. **Ce que le geste exige**, une fois pour tout le lot : un motif interne,
//      un modele de message, une reprise (pause) ; puis **la saisie du nombre**
//      de candidatures concernees. Le nombre est une saisie de la direction, pas
//      un calcul du client : la feuille ne l'ecrit pas a sa place.
//   3. **L'execution**, avec une cle d'idempotence : elle est **gardee** quand le
//      serveur n'a pas repondu (« Reessayer » rejoue le meme lot, le serveur
//      rend le premier rapport, rien n'est ecrit deux fois) et **remise a
//      neuf** quand un champ change, apres un refus nomme ou un nouvel apercu.
//   4. **Le rapport ligne par ligne** : reussies, exclues, refusees par le
//      serveur. **Rien n'est dit reussi avant la reponse du serveur.**
//
// Le serveur groupe mettre en pause, lever la pause, refuser, dispenser
// d'entretien et, depuis PE-LISTE-CANDIDATURES (20/11/2026), admettre en salle
// de verification, demander un complement (un element pour tout le lot) et
// ecrire (un message dans la conversation de chaque personne) ; il plafonne a
// 200 candidatures. Les autres gestes se font un par un : la barre de la page le
// dit, la feuille n'en offre aucun. Un lot dont l'apercu a change
// (`jeton_perime`) ne part pas : il faut un nouvel apercu. C'est une action
// sensible (DECISION-FLUIDITE) : rien n'est dit fait avant le rapport du serveur.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/candidature/gestes_candidature.dart';
import '../../core/candidature/modeles_candidatures_direction.dart';
import '../../core/candidature/modeles_lot_candidatures.dart';
import '../../core/candidature/port_candidatures_direction.dart';
import '../../core/candidature/port_ma_candidature.dart'
    show nouvelleCleIdempotence;
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/permission_insuffisante.dart';
import '../../core/i18n/identifiant_insecable.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/champ_date.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/zone_saisie.dart';
import '../admin_candidature/libelles_candidature.dart';

/// Le mot du bouton d'un geste groupe : « Mettre en pause », « Lever la pause »,
/// « Refuser ».
String libelleGesteLot(GesteLot geste) => switch (geste) {
  GesteLot.mettreEnPause => libelleGeste(GesteCandidature.mettreEnPause),
  GesteLot.leverPause => libelleGeste(GesteCandidature.leverPause),
  GesteLot.refuser => t.admin.candidatures.lot.refuser,
  GesteLot.dispenserEntretien => libelleGeste(
    GesteCandidature.dispenserEntretien,
  ),
  GesteLot.admettre => libelleGeste(GesteCandidature.admettreVerifications),
  GesteLot.demanderComplement => libelleGeste(
    GesteCandidature.demanderComplement,
  ),
  GesteLot.ecrire => t.admin.candidatures.lot.ecrire,
};

/// Ce que dit la direction d'une candidature exclue d'un apercu, en mots.
String raisonExclusion(ExclusLot e, GesteLot geste) {
  final r = t.admin.candidatures.lot.feuille.raisons;
  switch (e.raison) {
    case RaisonExclusion.absente:
      return r.absente;
    case RaisonExclusion.horsPortee:
      return r.horsPortee;
    case RaisonExclusion.transitionInterdite:
      if (e.parLaPause) {
        return switch (geste) {
          GesteLot.mettreEnPause => r.dejaEnPause,
          GesteLot.leverPause => r.pasEnPause,
          GesteLot.refuser ||
          GesteLot.dispenserEntretien ||
          GesteLot.admettre ||
          GesteLot.demanderComplement => r.pause,
          GesteLot.ecrire => r.conversationPause,
        };
      }
      return r.etat(
        etat: libelleEtatCourant(
          issue: e.issue,
          enPause: e.enPause,
          etape: e.etape,
          etat: e.etat,
        ),
      );
    // Le controle d'admission faux, nomme ; la conversation impossible, et
    // pourquoi.
    case RaisonExclusion.controlesNonSatisfaits:
      return e.detail == null
          ? r.controles
          : r.controle(controle: libelleControle(e.detail!));
    case RaisonExclusion.sansConversation:
      return switch (e.detail) {
        'sans_compte' => r.sansCompte,
        'pause' => r.conversationPause,
        _ => r.conversationEtat,
      };
    case RaisonExclusion.elementNonPermis:
      return r.elementNonPermis;
    case RaisonExclusion.inconnue:
      return r.inconnue;
  }
}

/// Ce que dit la direction d'une ligne exclue ou refusee d'un rapport, en mots.
/// [exclus] : les exclus de l'apercu, pour dire l'etat de la candidature.
String raisonLigneRapport(
  LigneRapportLot ligne,
  GesteLot geste,
  Map<String, ExclusLot> exclus,
) {
  final r = t.admin.candidatures.lot.feuille.raisons;
  final ExclusLot? e = exclus[ligne.id];
  switch (ligne.raison) {
    case 'absente':
      return r.absente;
    case 'hors_portee':
      return r.horsPortee;
    case 'transition_interdite':
      return e != null
          ? raisonExclusion(e, geste)
          : ligne.parLaPause
          ? raisonExclusion(
              ExclusLot(
                id: ligne.id,
                raison: RaisonExclusion.transitionInterdite,
                parLaPause: true,
              ),
              geste,
            )
          : r.inconnue;
    case 'conflit_candidature':
      return r.conflit;
    case 'erreur_serveur':
      return r.erreurServeur;
    case 'controles_non_satisfaits':
      return e != null ? raisonExclusion(e, geste) : r.controles;
    case 'sans_conversation':
      return e != null ? raisonExclusion(e, geste) : r.conversationEtat;
    case 'elements_invalides':
    case 'element_non_permis':
      return r.elementNonPermis;
    // Le meme texte, au meme candidat, le meme jour.
    case 'deja_envoye':
      return r.dejaEnvoye;
    default:
      return r.inconnue;
  }
}

/// Ouvre la feuille du traitement groupe de [ids] pour [geste].
///
/// [onRapport] est appele **des que le serveur a rendu son rapport**, que la
/// feuille soit encore ouverte ou non : la page relit sa liste et vide sa
/// selection, sans attendre la fermeture. La feuille rend le rapport, ou `null`
/// quand la personne y a renonce.
Future<RapportLot?> ouvrirFeuilleLot(
  BuildContext context, {
  required GesteLot geste,
  required List<String> ids,
  required CapacitesCandidatures capacites,
  required ValueChanged<RapportLot> onRapport,
  ValueChanged<List<String>>? onAucunEligible,
}) => AppBottomSheet.ouvrir<RapportLot>(
  context,
  titre: libelleGesteLot(geste),
  constructeur: (BuildContext contexte) => FeuilleLot(
    geste: geste,
    ids: ids,
    capacites: capacites,
    onRapport: onRapport,
    onAucunEligible: onAucunEligible,
    onFermer: (RapportLot? r) => Navigator.of(contexte).pop(r),
  ),
);

/// La cle d'un lot dont on n'a pas eu la reponse, par geste et personnes.
final Provider<Map<String, String>> _lotsIncertainsProvider =
    Provider<Map<String, String>>((Ref _) => <String, String>{});

/// Le corps de la feuille du traitement groupe.
class FeuilleLot extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleLot({
    required this.geste,
    required this.ids,
    required this.capacites,
    required this.onRapport,
    required this.onFermer,
    this.onAucunEligible,
    super.key,
  });

  /// Le geste du lot.
  final GesteLot geste;

  /// Les identifiants retenus (1 a [plafondLotCandidatures]).
  final List<String> ids;

  /// Les capacites lues au serveur : les listes fermees des modeles.
  final CapacitesCandidatures capacites;

  /// Le rapport est rendu par le serveur.
  final ValueChanged<RapportLot> onRapport;

  /// La feuille se ferme, avec le rapport ou `null`.
  final ValueChanged<RapportLot?> onFermer;

  /// La page passe alors ces candidatures en fin de selection, pour que le lot
  /// suivant porte sur d'autres. `null` quand il n'y a rien au-dela de ce lot :
  /// la feuille n'en dit rien.
  final ValueChanged<List<String>>? onAucunEligible;

  /// La cle de la feuille.
  static const Key cle = ValueKey<String>('feuille-lot');

  /// La cle du bouton qui lance le traitement.
  static const Key cleValider = ValueKey<String>('feuille-lot-valider');

  /// La cle du bouton qui renonce.
  static const Key cleAnnuler = ValueKey<String>('feuille-lot-annuler');

  /// La cle du bouton qui relit l'apercu.
  static const Key cleActualiser = ValueKey<String>('feuille-lot-actualiser');

  /// La cle du bouton qui termine.
  static const Key cleTerminer = ValueKey<String>('feuille-lot-terminer');

  /// La cle du champ du nombre a confirmer.
  static const Key cleNombre = ValueKey<String>('feuille-lot-nombre');

  /// La cle du champ du motif interne.
  static const Key cleMotif = ValueKey<String>('feuille-lot-motif');

  /// La cle du bandeau du refus.
  static const Key cleRefus = ValueKey<String>('feuille-lot-refus');

  /// La cle du rapport.
  static const Key cleRapport = ValueKey<String>('feuille-lot-rapport');

  /// La cle de la liste des exclus de l'apercu.
  static const Key cleExclus = ValueKey<String>('feuille-lot-exclus');

  @override
  ConsumerState<FeuilleLot> createState() => _EtatFeuilleLot();
}

class _EtatFeuilleLot extends ConsumerState<FeuilleLot> {
  final TextEditingController _motif = TextEditingController();
  final TextEditingController _nombre = TextEditingController();
  String? _modele;
  DateTime? _reprise;

  ApercuLot? _apercu;
  Object? _erreurApercu;
  RapportLot? _rapport;

  bool _enCours = false;
  bool _tente = false;
  RefusGeste? _refusGeste;
  RefusLot? _refusLot;
  Object? _autre;

  /// Le serveur a refuse la cle (`cle_idempotence_reutilisee`) alors que
  /// l'essai precedent etait incertain : le premier envoi est peut-etre parti,
  /// avec le contenu d'avant. L'ecran le dit et invite a verifier avant de
  /// recommencer.
  bool _premierPeutEtreParti = false;

  /// La cle d'idempotence du lot en cours : neuve a chaque demande, gardee
  /// seulement pour rejouer un essai non confirme.
  String? _cle;

  GesteLot get _geste => widget.geste;

  /// Les lots sans reponse, gardes hors de la feuille : rouverte, elle rejoue la
  /// meme demande au lieu d'ecrire une seconde fois aux memes personnes.
  late final Map<String, String> _incertaines = ref.read(
    _lotsIncertainsProvider,
  );
  late final String _lot = <String>[
    _geste.name,
    ...(widget.ids.toList()..sort()),
  ].join(' ');

  /// La reponse est connue, ou ne l'est pas ([cle] a garder).
  void _retenir(String? cle) {
    if (!_empreinteCouvreContenu) return;
    cle == null ? _incertaines.remove(_lot) : _incertaines[_lot] = cle;
  }

  @override
  void initState() {
    super.initState();
    _lire();
  }

  @override
  void dispose() {
    _motif.dispose();
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _lire() async {
    setState(() {
      _apercu = null;
      _erreurApercu = null;
      _refusGeste = null;
      _refusLot = null;
      _autre = null;
      _cle = _incertaines[_lot];
      _incertain = _cle != null;
    });
    final PortCandidaturesDirection? port = ref.read(
      portCandidaturesDirectionProvider,
    );
    try {
      if (port == null) {
        throw const CapaciteIndisponible(dependanceGestesCandidature);
      }
      final ApercuLot apercu = await port.preparerLot(
        geste: _geste,
        ids: widget.ids,
      );
      if (!mounted) return;
      setState(() => _apercu = apercu);
      if (apercu.nombre == 0) widget.onAucunEligible?.call(widget.ids);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _erreurApercu = e);
    }
  }

  /// Vrai apres une issue incertaine (pas de reponse du serveur, panne que
  /// l'on ne sait pas dire) : le lot a pu partir. Pour les trois gestes neufs
  /// (voir [_empreinteCouvreContenu]), la cle est alors GARDEE meme si un champ
  /// change : rejouee telle quelle, le serveur rend le premier rapport ; avec
  /// un autre texte, il la refuse (`cle_idempotence_reutilisee`) au lieu
  /// d'envoyer une seconde fois.
  bool _incertain = false;

  /// Vrai quand le serveur compare aussi le contenu (motif et modele) a la cle
  /// du lot : admettre, demander un complement, ecrire. Pour mettre en pause,
  /// lever la pause, refuser et dispenser, la cle ne couvre que le geste et les
  /// candidatures : la meme cle avec un autre motif ou un autre modele rendrait
  /// en silence le premier rapport. Ces gestes gardent donc le comportement
  /// d'avant : un champ change, une cle neuve, et le serveur dit `jeton_perime`
  /// si le premier est passe.
  bool get _empreinteCouvreContenu => switch (_geste) {
    GesteLot.admettre || GesteLot.demanderComplement || GesteLot.ecrire => true,
    GesteLot.mettreEnPause ||
    GesteLot.leverPause ||
    GesteLot.refuser ||
    GesteLot.dispenserEntretien => false,
  };

  /// Un champ change : c'est une autre demande, avec une autre cle, sauf apres
  /// une issue incertaine d'un geste neuf (voir [_incertain]).
  void _modifie(VoidCallback changement) => setState(() {
    changement();
    if (!(_incertain && _empreinteCouvreContenu)) _cle = null;
    if (_refusGeste is GesteNonConfirme) {
      _refusGeste = null;
    }
  });

  // --- Les entrees du serveur --------------------------------------------

  List<String> get _modelesPermis => _geste == GesteLot.refuser
      ? widget.capacites.listes.modelesRefus
      : widget.capacites.listes.modelesPause;

  /// Un complement en lot demande UN element, choisi dans les listes fermees du
  /// serveur (les deux salles), parmi celles qui ont un mot ; la cloture n'est
  /// pas un element a demander.
  bool get _complement => _geste == GesteLot.demanderComplement;

  ///
  /// Le serveur rend, pour chaque eligible, les elements que son etape
  /// accepte : seuls ceux de TOUS les eligibles sont proposes, si bien que le
  /// nombre annonce est celui qui reussira (un autre element rend le lot
  /// perime au serveur). Un serveur qui ne les rend pas : les listes fermees.
  List<String> get _elementsPermis {
    final List<EligibleLot> eligibles =
        _apercu?.eligibles ?? const <EligibleLot>[];
    final bool parLigne =
        eligibles.isNotEmpty &&
        eligibles.every((EligibleLot e) => e.elementsPermis != null);
    final Iterable<String> codes = parLigne
        ? eligibles
              .map((EligibleLot e) => e.elementsPermis!.toSet())
              .reduce((Set<String> a, Set<String> b) => a.intersection(b))
        : <String>{
            ...widget.capacites.listes.complementSalleExamen,
            ...widget.capacites.listes.complementSalleVerification,
          };
    // L'ordre des listes fermees du serveur, pour une feuille stable.
    final List<String> ordre = <String>[
      ...widget.capacites.listes.complementSalleExamen,
      ...widget.capacites.listes.complementSalleVerification,
      ...codes,
    ];
    final Set<String> retenus = codes.toSet();
    return <String>[
      for (final String code in <String>{...ordre})
        if (retenus.contains(code) &&
            code != 'complement_clos' &&
            libelleElementComplement(code) != null)
          code,
    ];
  }

  /// Ecrire porte un message pour la personne, et non un motif interne.
  bool get _ecrire => _geste == GesteLot.ecrire;

  int? get _nombreSaisi => int.tryParse(_nombre.text.trim());

  bool get _nombreJuste => _nombreSaisi == _apercu?.nombre;

  /// BE-1g : la dispense choisit une categorie (fondateur ou autre) ; le
  /// serveur la lit dans l'argument du modele, que l'apercu ne declare pas.
  bool get _categorieRequise => _geste == GesteLot.dispenserEntretien;

  bool get _complet {
    final ApercuLot? a = _apercu;
    if (a == null || a.nombre == 0) return false;
    if (a.motifRequis && _motif.text.trim().isEmpty) return false;
    if (a.modeleRequis && _modele == null) return false;
    if (_categorieRequise && _modele == null) return false;
    if (_complement && _modele == null) return false;
    return _nombreJuste;
  }

  /// Vrai quand tout ce que le geste choisit est servi : sinon la feuille le
  /// dit et n'offre aucun bouton qui ne puisse pas aboutir.
  bool get _servi => _apercu == null
      ? false
      : !(_apercu!.modeleRequis && _modelesPermis.isEmpty) &&
            !(_complement && _elementsPermis.isEmpty);

  // --- Envoi --------------------------------------------------------------

  Future<void> _envoyer() async {
    if (_enCours) return;
    if (!_complet) {
      // Rien n'est envoye : chaque champ qui manque le dit, nomme.
      setState(() => _tente = true);
      return;
    }
    final ApercuLot apercu = _apercu!;
    final PortCandidaturesDirection? port = ref.read(
      portCandidaturesDirectionProvider,
    );
    setState(() {
      _enCours = true;
      _refusGeste = null;
      _refusLot = null;
      _autre = null;
    });
    final String cle = _cle ??= nouvelleCleIdempotence();
    try {
      if (port == null) {
        throw const CapaciteIndisponible(dependanceGestesCandidature);
      }
      final RapportLot rapport = await port.executerLot(
        DemandeLot(
          geste: _geste,
          ids: widget.ids,
          jeton: apercu.jeton,
          nombreConfirme: _nombreSaisi!,
          cleIdempotence: cle,
          motif: apercu.motifRequis ? _motif.text.trim() : null,
          modele: apercu.modeleRequis || _categorieRequise || _complement
              ? _modele
              : null,
          repriseLe: _geste == GesteLot.mettreEnPause ? _reprise : null,
        ),
      );
      _retenir(null);
      // La page relit sa liste, que la feuille soit encore la ou non.
      widget.onRapport(rapport);
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _incertain = false;
        _rapport = rapport;
      });
    } on GesteNonConfirme catch (e) {
      _retenir(cle);
      // La cle est gardee : « Reessayer » rejoue le meme lot.
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _incertain = true;
        _refusGeste = e;
      });
    } on RefusLot catch (e) {
      _retenir(null);
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _premierPeutEtreParti = e is CleLotReutilisee && _incertain;
        _incertain = false;
        _refusLot = e;
        // Un refus nomme n'a rien ecrit : un nouvel essai est une autre demande.
        _cle = null;
      });
    } on RefusGeste catch (e) {
      _retenir(null);
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _incertain = false;
        _refusGeste = e;
        _cle = null;
      });
    } on Object catch (e) {
      _retenir(cle);
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _incertain = true;
        _autre = e;
        // Une panne que l'on ne sait pas dire : le lot a pu partir. La meme cle
        // est gardee : si le premier est passe, le serveur rend son rapport.
      });
    }
  }

  // --- Rendu --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final RapportLot? rapport = _rapport;
    final Widget corps = Column(
      key: FeuilleLot.cle,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: rapport != null
          ? _rendreRapport(context, rapport)
          : _rendreAvant(context),
    );
    // Pendant l'envoi, rien ne ferme la feuille.
    return _enCours ? PopScope<Object?>(canPop: false, child: corps) : corps;
  }

  Widget _texte(String texte, {bool fort = false}) => TexteSansCoupure(
    texte,
    style:
        (fort
                ? AppPalette.of(context).inkStrong
                : AppPalette.of(context).inkMuted)
            .applyTo(
              (fort
                      ? Theme.of(context).textTheme.titleSmall
                      : Theme.of(context).textTheme.bodyMedium) ??
                  const TextStyle(),
            ),
  );

  Widget _titreChamp(String texte) => Semantics(
    header: true,
    child: TexteSansCoupure(
      texte,
      style: Theme.of(context).textTheme.titleMedium,
    ),
  );

  Widget _erreurChamp(String texte) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: TexteSansCoupure(
      texte,
      style: AppPalette.of(context).inkAlert
          .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
    ),
  );

  /// **L'action pleine de la feuille** : une seule a l'ecran (K-56), qu'elle
  /// lance le traitement, relise l'apercu ou termine. Les trois ne se
  /// montrent jamais ensemble.
  Widget _pleine({
    required Key cle,
    required String libelle,
    required VoidCallback onPress,
    bool enCours = false,
    Object? reussite,
    NiveauAction niveau = NiveauAction.principale,
  }) => ActionPrincipale(
    key: cle,
    libelle: libelle,
    onPress: onPress,
    enCours: enCours,
    reussite: reussite,
    niveau: niveau,
  );

  Widget _annuler() => ActionPrincipale(
    key: FeuilleLot.cleAnnuler,
    libelle: t.commun.annuler,
    onPress: () => _enCours ? null : widget.onFermer(null),
    niveau: NiveauAction.secondaire,
  );

  List<Widget> _rendreAvant(BuildContext context) {
    final f = t.admin.candidatures.lot.feuille;
    final ApercuLot? apercu = _apercu;
    final Object? erreur = _erreurApercu;
    if (erreur != null) {
      return <Widget>[
        _texte(f.sousTitre(n: widget.ids.length), fort: true),
        Ecart.vLg,
        _etatErreurApercu(erreur),
        Ecart.vXxl,
        _annuler(),
      ];
    }
    if (apercu == null) {
      return <Widget>[
        _texte(f.sousTitre(n: widget.ids.length), fort: true),
        Ecart.vSm,
        _texte(f.lecture),
        Ecart.vLg,
        const Skeleton.texte(lignes: 3),
        Ecart.vXxl,
        _annuler(),
      ];
    }

    final bool aRelire =
        _refusLot is JetonPerime ||
        _refusLot is AucunEligible ||
        _autre is CandidatureHorsPortee;
    final bool servi = _servi;
    return <Widget>[
      _texte(f.sousTitre(n: widget.ids.length), fort: true),
      Ecart.vSm,
      _texte(_effet()),
      Ecart.vLg,
      ..._rendreApercu(context, apercu),
      if (apercu.nombre == 0 && widget.onAucunEligible != null) ...<Widget>[
        Ecart.vLg,
        _texte(f.reporteesEnFin),
      ],
      if (apercu.nombre > 0 && !aRelire) ...<Widget>[
        ..._champs(context, apercu),
      ],
      if (_refusGeste != null ||
          _refusLot != null ||
          _autre != null) ...<Widget>[Ecart.vLg, _bandeauRefus()],
      Ecart.vXxl,
      if (aRelire)
        _pleine(
          cle: FeuilleLot.cleActualiser,
          libelle: f.actualiserApercu,
          onPress: _lire,
        )
      else if (apercu.nombre > 0 && servi)
        _pleine(
          cle: FeuilleLot.cleValider,
          libelle: _refusGeste is GesteNonConfirme
              ? t.commun.reessayer
              : libelleGesteLot(_geste),
          onPress: _envoyer,
          enCours: _enCours,
          niveau: _geste == GesteLot.refuser
              ? NiveauAction.destructive
              : NiveauAction.principale,
        ),
      Ecart.vMd,
      _annuler(),
    ];
  }

  String _effet() {
    final f = t.admin.candidatures.lot.feuille;
    return switch (_geste) {
      GesteLot.mettreEnPause => f.effetPause,
      GesteLot.leverPause => f.effetLever,
      GesteLot.refuser => f.effetRefuser,
      GesteLot.dispenserEntretien => f.effetDispenser,
      GesteLot.admettre => f.effetAdmettre,
      GesteLot.demanderComplement => f.effetComplement,
      GesteLot.ecrire => f.effetEcrire,
    };
  }

  Widget _etatErreurApercu(Object erreur) {
    final e = t.admin.candidatures.lot.erreurs;
    final String message;
    if (erreur is GesteNonGroupable) {
      message = e.nonGroupable;
    } else if (erreur is PermissionInsuffisante) {
      message = t.admin.candidatures.erreurs.permission;
    } else if (erreur is CapaciteIndisponible) {
      return EtatSysteme(
        nature: NatureEtat.indisponible,
        titre: t.commun.etats.branchementServeur,
        phrase: '',
      );
    } else {
      message = e.lectureApercu;
    }
    return BandeauAttention(
      key: FeuilleLot.cleRefus,
      titre: e.titre,
      message: message,
      ton: erreur is GesteNonGroupable || erreur is PermissionInsuffisante
          ? TonEtat.alerte
          : TonEtat.avertissement,
    );
  }

  /// Les candidatures que le geste fera, puis celles qu'il exclut avec leur
  /// raison : le recapitulatif avant la confirmation.
  List<Widget> _rendreApercu(BuildContext context, ApercuLot a) {
    final f = t.admin.candidatures.lot.feuille;
    const int montreesEligibles = 8;
    const int montreesExclues = 20;
    final List<Widget> sortie = <Widget>[
      Semantics(
        header: true,
        child: _texte(f.seront(n: a.eligibles.length), fort: true),
      ),
      Ecart.vSm,
      for (final EligibleLot e in a.eligibles.take(montreesEligibles))
        _LigneLot(
          nom: _nomDe(e.nomComplet, e.reference),
          reference: e.reference,
        ),
      if (a.eligibles.length > montreesEligibles)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: _texte(f.etAutres(n: a.eligibles.length - montreesEligibles)),
        ),
    ];
    if (a.exclus.isNotEmpty) {
      sortie
        ..add(Ecart.vLg)
        ..add(
          Semantics(
            header: true,
            child: _texte(f.neSeront(n: a.exclus.length), fort: true),
          ),
        )
        ..add(Ecart.vSm)
        ..add(
          Column(
            key: FeuilleLot.cleExclus,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final ExclusLot e in a.exclus.take(montreesExclues))
                _LigneLot(
                  nom: _nomDe(e.nomComplet, e.reference),
                  reference: e.reference,
                  detail: raisonExclusion(e, _geste),
                  icone: AppIcons.avertissement,
                ),
              if (a.exclus.length > montreesExclues)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: _texte(
                    f.etAutres(n: a.exclus.length - montreesExclues),
                  ),
                ),
            ],
          ),
        );
    }
    return sortie;
  }

  String _nomDe(String nom, String reference) => nom.trim().isNotEmpty
      ? nom.trim()
      : reference.isNotEmpty
      ? reference
      : t.admin.candidatures.lot.feuille.rapport.sansNom;

  /// Ce que le geste exige, une fois pour tout le lot, puis le nombre a saisir.
  List<Widget> _champs(BuildContext context, ApercuLot a) {
    final f = t.admin.candidatures.feuille;
    final l = t.admin.candidatures.lot.feuille;
    final List<String> modeles = _modelesPermis;
    return <Widget>[
      if ((a.motifRequis || a.modeleRequis) && !_ecrire) ...<Widget>[
        Ecart.vLg,
        // La dispense ne porte aucun message pour la personne : sa phrase
        // commune ne parle pas de message.
        _texte(
          _categorieRequise
              ? l.motifCommunDispense
              : _complement
              ? l.motifCommunComplement
              : l.motifCommun,
        ),
      ],
      if (_complement) ...<Widget>[
        Ecart.vLg,
        _titreChamp(l.element),
        Ecart.vSm,
        if (_elementsPermis.isEmpty)
          _texte(l.elementAucunCommun)
        else ...<Widget>[
          ChoiceCardGroup(
            autoriserSaisieLibre: false,
            options: <OptionChoix>[
              for (final String code in _elementsPermis)
                OptionChoix(
                  cle: ValueKey<String>('element-$code'),
                  valeur: code,
                  libelle: libelleElementComplement(code)!,
                ),
            ],
            valeurInitiale: _modele == null
                ? null
                : ReponseChoix(valeurs: <String>{_modele!}),
            onChange: (ReponseChoix r) => _modifie(() {
              _modele = r.valeurs.isEmpty ? null : r.valeurs.first;
            }),
          ),
          Ecart.vSm,
          _texte(l.elementAide),
          if (_tente && _modele == null) _erreurChamp(l.elementManquant),
        ],
      ],
      if (a.modeleRequis) ...<Widget>[
        Ecart.vLg,
        _titreChamp(f.modele),
        Ecart.vSm,
        if (modeles.isEmpty)
          EtatSysteme(
            nature: NatureEtat.indisponible,
            titre: t.commun.etats.branchementServeur,
            phrase: '',
          )
        else ...<Widget>[
          ChoiceCardGroup(
            autoriserSaisieLibre: false,
            options: <OptionChoix>[
              for (final String code in modeles)
                OptionChoix(
                  cle: ValueKey<String>('modele-$code'),
                  valeur: code,
                  libelle: libelleModele(code),
                ),
            ],
            valeurInitiale: _modele == null
                ? null
                : ReponseChoix(valeurs: <String>{_modele!}),
            onChange: (ReponseChoix r) => _modifie(() {
              _modele = r.valeurs.isEmpty ? null : r.valeurs.first;
            }),
          ),
          Ecart.vSm,
          _texte(f.modeleLu),
          if (_tente && _modele == null) _erreurChamp(f.modeleManquant),
        ],
      ],
      if (_categorieRequise) ...<Widget>[
        Ecart.vLg,
        _titreChamp(t.admin.candidatures.dispense.categorie),
        Ecart.vSm,
        ChoiceCardGroup(
          autoriserSaisieLibre: false,
          options: <OptionChoix>[
            OptionChoix(
              cle: const ValueKey<String>('dispense-fondateur'),
              valeur: CategorieDispense.fondateur.valeurSql,
              libelle: t.admin.candidatures.dispense.fondateur,
              explication: t.admin.candidatures.dispense.fondateurAide,
            ),
            OptionChoix(
              cle: const ValueKey<String>('dispense-autre'),
              valeur: CategorieDispense.autre.valeurSql,
              libelle: t.admin.candidatures.dispense.autre,
              explication: t.admin.candidatures.dispense.autreAide,
            ),
          ],
          valeurInitiale: _modele == null
              ? null
              : ReponseChoix(valeurs: <String>{_modele!}),
          onChange: (ReponseChoix r) => _modifie(() {
            _modele = r.valeurs.isEmpty ? null : r.valeurs.first;
          }),
        ),
        if (_tente && _modele == null)
          _erreurChamp(t.admin.candidatures.dispense.categorieManquante),
      ],
      if (a.motifRequis) ...<Widget>[
        Ecart.vLg,
        ZoneSaisie(
          cleChamp: FeuilleLot.cleMotif,
          controleur: _motif,
          libelle: _ecrire ? l.message : f.motif,
          explication: _ecrire
              ? l.messageAide
              : a.modeleRequis
              ? f.motifAide
              : f.motifSeul,
          erreur: _tente && _motif.text.trim().isEmpty
              ? (_ecrire ? l.messageManquant : f.motifManquant)
              : null,
          minLignes: 3,
          onChanged: (String _) => _modifie(() {}),
        ),
      ],
      if (_geste == GesteLot.mettreEnPause) ...<Widget>[
        Ecart.vLg,
        ChampDate(
          libelle: t.admin.candidatures.pause.reprise,
          valeur: _reprise,
          aujourdhui: _demain,
          aide: t.admin.candidatures.pause.repriseAide,
          onChoix: (DateTime jour) => _modifie(() => _reprise = jour),
        ),
        if (_reprise != null) ...<Widget>[
          Ecart.vSm,
          LienFleche(
            libelle: t.admin.candidatures.pause.effacerReprise,
            fleche: false,
            alignerEnDebut: true,
            onPress: () => _modifie(() => _reprise = null),
          ),
        ],
      ],
      Ecart.vLg,
      ChampEtiquete(
        key: FeuilleLot.cleNombre,
        libelle: l.nombre,
        controller: _nombre,
        keyboardType: TextInputType.number,
        aide: l.nombreAide(n: a.nombre),
        onChanged: (String _) => _modifie(() {}),
      ),
      if (_tente && !_nombreJuste) _erreurChamp(l.nombreFaux(n: a.nombre)),
    ];
  }

  /// Le jour d'aujourd'hui **tel que le serveur le compte** : le jour UTC
  /// (la reprise doit etre posterieure au jour UTC courant).
  DateTime get _demain {
    final DateTime u = ref.read(horlogeFormulairesProvider)().toUtc();
    return DateTime(u.year, u.month, u.day + 1);
  }

  Widget _bandeauRefus() {
    final e = t.admin.candidatures.lot.erreurs;
    final RefusGeste? geste = _refusGeste;
    final RefusLot? lot = _refusLot;
    final Object? autre = _autre;
    final String message;
    final String titre;
    if (geste != null) {
      message = messageRefus(geste);
      titre = geste is GesteNonConfirme
          ? t.admin.candidatures.erreurs.nonConfirmeTitre
          : e.titre;
    } else if (lot != null) {
      titre = e.titre;
      message = switch (lot) {
        JetonPerime() => e.jetonPerime,
        AucunEligible() => e.aucunEligible,
        NombreDiscordant(:final int? nombre) =>
          nombre == null
              ? t.admin.candidatures.lot.feuille.nombreFaux(n: 0)
              : t.admin.candidatures.lot.feuille.nombreFaux(n: nombre),
        GesteNonGroupable() => e.nonGroupable,
        CleLotReutilisee() =>
          !_premierPeutEtreParti
              ? e.cleReutilisee
              : _geste == GesteLot.ecrire
              ? e.cleReutiliseeEcrire
              : e.cleReutiliseeIncertaine,
      };
    } else if (autre is CandidatureHorsPortee) {
      titre = e.titre;
      message = e.horsPortee;
    } else if (autre is PermissionInsuffisante) {
      titre = e.titre;
      message = t.admin.candidatures.erreurs.permission;
    } else {
      titre = t.admin.candidatures.erreurs.nonConfirmeTitre;
      message = t.admin.candidatures.erreurs.generique;
    }
    return BandeauAttention(
      key: FeuilleLot.cleRefus,
      titre: titre,
      message: message,
      ton: geste is GesteNonConfirme || (geste == null && lot == null)
          ? TonEtat.avertissement
          : TonEtat.alerte,
    );
  }

  // --- Le rapport ---------------------------------------------------------

  List<Widget> _rendreRapport(BuildContext context, RapportLot r) {
    final f = t.admin.candidatures.lot.feuille;
    final p = f.rapport;
    final ApercuLot? apercu = _apercu;
    final Map<String, String> noms = <String, String>{
      for (final EligibleLot e in apercu?.eligibles ?? const <EligibleLot>[])
        e.id: _nomDe(e.nomComplet, e.reference),
      for (final ExclusLot e in apercu?.exclus ?? const <ExclusLot>[])
        e.id: _nomDe(e.nomComplet, e.reference),
    };
    final Map<String, ExclusLot> exclus = <String, ExclusLot>{
      for (final ExclusLot e in apercu?.exclus ?? const <ExclusLot>[]) e.id: e,
    };
    String nomLigne(LigneRapportLot l) => noms[l.id] ?? _nomDe('', l.reference);

    final List<LigneRapportLot> reussies = <LigneRapportLot>[
      for (final LigneRapportLot l in r.lignes)
        if (l.issue == IssueLigneLot.reussie) l,
    ];
    final List<LigneRapportLot> autres = <LigneRapportLot>[
      for (final LigneRapportLot l in r.lignes)
        if (l.issue != IssueLigneLot.reussie) l,
    ];
    const int montrees = 8;
    return <Widget>[
      Semantics(header: true, child: _texte(p.titre, fort: true)),
      Ecart.vSm,
      Column(
        key: FeuilleLot.cleRapport,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _texte(p.reussies(n: r.reussies), fort: true),
          if (r.exclues > 0) _texte(p.exclues(n: r.exclues)),
          if (r.refusees > 0) _texte(p.refusees(n: r.refusees)),
          if (r.rejoue) ...<Widget>[Ecart.vSm, _texte(p.rejoue)],
        ],
      ),
      if (autres.isNotEmpty) ...<Widget>[
        Ecart.vLg,
        for (final LigneRapportLot l in autres)
          _LigneLot(
            nom: nomLigne(l),
            reference: l.reference,
            detail: p.ligneEtRaison(
              statut: l.issue == IssueLigneLot.refusee
                  ? p.ligneRefusee
                  : p.ligneExclue,
              raison: raisonLigneRapport(l, r.geste, exclus),
            ),
            icone: AppIcons.avertissement,
          ),
      ],
      if (reussies.isNotEmpty) ...<Widget>[
        Ecart.vLg,
        for (final LigneRapportLot l in reussies.take(montrees))
          _LigneLot(
            nom: nomLigne(l),
            reference: l.reference,
            detail: p.ligneReussie,
            icone: AppIcons.succes,
          ),
        if (reussies.length > montrees)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: _texte(f.etAutres(n: reussies.length - montrees)),
          ),
      ],
      Ecart.vXxl,
      _pleine(
        cle: FeuilleLot.cleTerminer,
        libelle: f.terminer,
        onPress: () => widget.onFermer(r),
        // DECISION-FLUIDITE §2 (REPRISE-CAND-1) : la reussite se voit, une
        // fois, apres le rapport du serveur ; jamais avant.
        reussite: r.reussies > 0 && !r.rejoue ? r : null,
      ),
    ];
  }
}

/// Une ligne de la feuille : un nom, sa reference, et ce qui lui arrive.
class _LigneLot extends StatelessWidget {
  const _LigneLot({
    required this.nom,
    required this.reference,
    this.detail,
    this.icone,
  });

  final String nom;
  final String reference;
  final String? detail;
  final AppIcon? icone;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (icone != null) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Icon(
                icone!.actif,
                size: AppSpacing.lg,
                color:
                    (icone == AppIcons.succes
                            ? palette.inkSuccess
                            : palette.inkWarning)
                        .asIconTheme()
                        .color,
              ),
            ),
            Ecart.hSm,
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TexteSansCoupure(
                  isolerSens(nom),
                  style: palette.inkStrong.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                ),
                if (reference.isNotEmpty)
                  TexteSansCoupure(
                    identifiantInsecable(reference),
                    style: palette.inkMuted.applyTo(
                      textes.bodySmall ?? const TextStyle(),
                    ),
                  ),
                if (detail != null)
                  TexteSansCoupure(
                    detail!,
                    style: palette.inkMuted.applyTo(
                      textes.bodySmall ?? const TextStyle(),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
