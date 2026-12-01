/// CY-E1 : les feuilles des gestes sur une demande de creneau (voir la demande,
/// proposer un autre creneau, fermer, inviter a choisir dans la vitrine, creer
/// la classe). Le patron des gestes de la direction (GE) : capacite lue par le
/// serveur, motif ecrit, cle d'idempotence gardee pour toutes les pressions
/// d'une feuille, refus dit en une phrase par son code ([phraseDuCode]), et
/// « non confirme » quand le serveur ne repond pas (K-59, D5).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/enseignants_classe.dart';
import '../../core/admin/service_groupes.dart' show TypePublicGroupe;
import '../../core/capacites/port_enseignants_classe.dart'
    show EnseignantPropose;
import '../../core/gestion_eleves/port_demandes_creneaux.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/offres/offre_horaire.dart' show LangueCours;
import '../../core/offres/service_offres.dart';
import '../../core/router/routes.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_heure.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/menu_filtre.dart';
import '../../core/widgets/selecteur_motif.dart';
import '../parcours_offres/libelles_vitrine.dart'
    show libelleHeureVitrine, libelleJourVitrine;
import 'libelles_demandes_creneaux.dart';

/// Le message d'un geste qui n'aboutit pas : la phrase du code, le droit
/// manquant, ou « non confirme ».
String messageEchec(Object e) => switch (e) {
  GesteRefuse(:final String code, :final Map<String, Object?> params) =>
    phraseDuCode(t, code, params),
  CapaciteManquante() => t.cy.droitGeste,
  _ => t.cy.nonConfirme,
};

/// Le texte d'une feuille : la phrase de contexte (K-58).
Widget _contexte(BuildContext context, String texte) => Text(
  texte,
  style: AppPalette.of(context).inkMuted
      .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
);

/// Le retour d'un echec, sous le bouton, lu par le lecteur d'ecran.
Widget _echec(BuildContext context, String texte, String cle) => Padding(
  padding: const EdgeInsets.only(top: AppSpacing.md),
  child: Semantics(
    liveRegion: true,
    child: Text(
      texte,
      key: ValueKey<String>(cle),
      style: AppPalette.of(context).inkAlert
          .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
    ),
  ),
);

// ---------------------------------------------------------------------------
// Voir la demande : la prise en charge, une fois
// ---------------------------------------------------------------------------

/// Ouvre la demande. Une demande « a traiter » que le serveur permet de
/// prendre est prise en charge une seule fois, a l'ouverture (§1 : « ouvrir la
/// demande suffit »).
Future<void> ouvrirDemande(
  BuildContext context, {
  required LigneDemandeCreneau ligne,
  required VoidCallback onChange,
}) => AppBottomSheet.ouvrir<void>(
  context,
  titre: t.cy.detail.titre(prenom: prenomEleve(ligne)),
  constructeur: (BuildContext _) =>
      FeuilleDetailDemande(ligne: ligne, onChange: onChange),
);

/// Le detail d'une demande.
class FeuilleDetailDemande extends ConsumerStatefulWidget {
  /// Cree le detail.
  const FeuilleDetailDemande({
    required this.ligne,
    required this.onChange,
    super.key,
  });

  /// La demande.
  final LigneDemandeCreneau ligne;

  /// La liste a relire apres la prise en charge.
  final VoidCallback onChange;

  @override
  ConsumerState<FeuilleDetailDemande> createState() => _EtatDetail();
}

class _EtatDetail extends ConsumerState<FeuilleDetailDemande> {
  final String _cle = const Uuid().v4();
  String? _retour;
  bool _echoue = false;

  @override
  void initState() {
    super.initState();
    final LigneDemandeCreneau l = widget.ligne;
    if (l.etat == EtatCycle.aTraiter && l.peut('prendre_en_charge')) {
      unawaited(_prendre());
    }
  }

  Future<void> _prendre() async {
    try {
      await ref
          .read(portDemandesCreneauxProvider)
          .prendreEnCharge(widget.ligne.id, cle: _cle);
      if (!mounted) return;
      setState(() => _retour = t.cy.detail.prise);
      widget.onChange();
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _echoue = true;
        _retour = e is GesteRefuse || e is CapaciteManquante
            ? messageEchec(e)
            : t.cy.detail.priseNonConfirmee;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final LigneDemandeCreneau l = widget.ligne;
    final List<LangueCours> lues =
        ref.watch(languesCoursProvider).value ?? const <LangueCours>[];
    final k = t.cy.ligne;
    final List<(String, String)> lignes = <(String, String)>[
      (k.eleve, nomEleve(l)),
      if (l.titulaire case final String f) (k.famille, f),
      (k.public, publicEnMots(l.public)),
      (k.langue, langueEnMots(l.langue, lues)),
      (
        k.creneau,
        l.creneauParis.isEmpty && l.creneauFamille.isEmpty
            ? k.aucunCreneau
            : creneauDeuxHeures(l.creneauParis, l.creneauFamille),
      ),
      (k.origine, sourceEnMots(l)),
      (k.attente, attenteEnMots(l.attenteMinutes)),
      if (l.priseEnCharge case final PriseEnCharge p when p.nom.isNotEmpty)
        (
          k.prisePar,
          p.le == null
              ? p.nom
              : k.priseParLe(nom: p.nom, date: dateCourte(p.le!)),
        ),
      if (l.raison case final String r when r.trim().isNotEmpty)
        (t.cy.detail.raison, r),
    ];
    return Column(
      key: ValueKey<String>('cy-detail-${l.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final (String cle, String valeur) in lignes)
          if (valeur.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: LigneCleValeur(cle: cle, valeur: valeur),
            ),
        if (_retour case final String r)
          _echoue
              ? _echec(context, r, 'cy-detail-prise-${l.id}')
              : Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      r,
                      key: ValueKey<String>('cy-detail-prise-${l.id}'),
                    ),
                  ),
                ),
        Ecart.vLg,
        LienFleche(
          key: ValueKey<String>('cy-detail-dossier-${l.id}'),
          libelle: t.cy.actions.dossier,
          onPress: () {
            final GoRouter? routeur = GoRouter.maybeOf(context);
            Navigator.of(context).pop();
            routeur?.push(Routes.adminPersonnesElevePour(l.eleveId));
          },
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Fermer, inviter : un motif ecrit
// ---------------------------------------------------------------------------

/// Le geste a motif d'une ligne.
enum GesteAMotifDemande {
  /// Fermer la demande (la famille lit la raison).
  fermer,

  /// Inviter la famille d'avant la vitrine a choisir dans la vitrine.
  inviter,
}

/// Ouvre la feuille a motif ; rend la phrase du retour, nulle si la personne
/// renonce.
Future<String?> ouvrirGesteAMotif(
  BuildContext context, {
  required LigneDemandeCreneau ligne,
  required GesteAMotifDemande geste,
}) => AppBottomSheet.ouvrir<String>(
  context,
  titre: switch (geste) {
    GesteAMotifDemande.fermer => t.cy.fermer.titre,
    GesteAMotifDemande.inviter => t.cy.inviter.titre,
  },
  constructeur: (BuildContext ctx) => FeuilleGesteAMotif(
    ligne: ligne,
    geste: geste,
    onFini: (String r) => Navigator.of(ctx).pop(r),
  ),
);

/// La feuille d'un geste a motif.
class FeuilleGesteAMotif extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleGesteAMotif({
    required this.ligne,
    required this.geste,
    required this.onFini,
    super.key,
  });

  /// La demande.
  final LigneDemandeCreneau ligne;

  /// Le geste.
  final GesteAMotifDemande geste;

  /// Le geste est fait : la phrase du retour.
  final ValueChanged<String> onFini;

  @override
  ConsumerState<FeuilleGesteAMotif> createState() => _EtatGesteAMotif();
}

class _EtatGesteAMotif extends ConsumerState<FeuilleGesteAMotif> {
  final String _cle = const Uuid().v4();
  final TextEditingController _motif = TextEditingController();
  bool _enCours = false;
  bool _tente = false;
  String? _echecTexte;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  bool get _motifValide {
    final int n = _motif.text.trim().length;
    return n >= 3 && n <= 500;
  }

  Future<void> _envoyer() async {
    if (!_motifValide) {
      setState(() => _tente = true);
      return;
    }
    setState(() {
      _enCours = true;
      _echecTexte = null;
    });
    final PortDemandesCreneaux port = ref.read(portDemandesCreneauxProvider);
    final String motif = _motif.text.trim();
    try {
      switch (widget.geste) {
        case GesteAMotifDemande.fermer:
          await port.fermer(widget.ligne.id, motif: motif, cle: _cle);
          widget.onFini(t.cy.fermer.fait);
        case GesteAMotifDemande.inviter:
          await port.inviterVitrine(widget.ligne.id, motif: motif, cle: _cle);
          widget.onFini(t.cy.inviter.fait);
      }
    } on Object catch (e) {
      if (mounted) setState(() => _echecTexte = messageEchec(e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool fermer = widget.geste == GesteAMotifDemande.fermer;
    final String id = widget.ligne.id;
    return Column(
      key: ValueKey<String>('cy-feuille-${widget.geste.name}-$id'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _contexte(
          context,
          fermer ? t.cy.fermer.contexte : t.cy.inviter.contexte,
        ),
        Ecart.vLg,
        SelecteurMotif(
          motifs: fermer ? t.cy.fermer.motifs : t.cy.inviter.motifs,
          controleur: _motif,
          libelleChamp: fermer ? t.cy.fermer.motif : t.cy.inviter.motif,
          lectureSeule: _enCours,
          erreur: _tente && !_motifValide ? t.cy.motifRequis : null,
          onChange: (String _) => setState(() {}),
        ),
        Ecart.vXxl,
        ActionPrincipale(
          key: ValueKey<String>('cy-envoyer-${widget.geste.name}-$id'),
          libelle: fermer ? t.cy.fermer.envoyer : t.cy.inviter.envoyer,
          niveau: fermer ? NiveauAction.destructive : NiveauAction.principale,
          enCours: _enCours,
          onPress: _enCours ? null : () => unawaited(_envoyer()),
        ),
        if (_echecTexte case final String e) _echec(context, e, 'cy-echec-$id'),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Proposer un autre creneau : les jours un par un, l'heure en un champ
// ---------------------------------------------------------------------------

/// Ouvre la feuille ; rend la phrase du retour, nulle si la personne renonce.
Future<String?> ouvrirContreProposer(
  BuildContext context, {
  required LigneDemandeCreneau ligne,
}) => AppBottomSheet.ouvrir<String>(
  context,
  titre: t.cy.proposer.titre,
  constructeur: (BuildContext ctx) => FeuilleContreProposer(
    ligne: ligne,
    onFini: (String r) => Navigator.of(ctx).pop(r),
  ),
);

/// La feuille « Proposer un autre creneau » (VT-STOCK-E : jamais de longues
/// listes ; les jours en touchers, un par un ; l'heure dans un seul champ).
class FeuilleContreProposer extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleContreProposer({
    required this.ligne,
    required this.onFini,
    super.key,
  });

  /// La demande.
  final LigneDemandeCreneau ligne;

  /// Le geste est fait : la phrase du retour.
  final ValueChanged<String> onFini;

  @override
  ConsumerState<FeuilleContreProposer> createState() => _EtatContreProposer();
}

class _EtatContreProposer extends ConsumerState<FeuilleContreProposer> {
  final String _cle = const Uuid().v4();
  final TextEditingController _motif = TextEditingController();
  final List<int> _jours = <int>[];
  int? _heure;
  bool _enCours = false;
  bool _tente = false;
  String? _echecTexte;

  /// Autant de jours que la demande (trois le plus souvent) : le serveur le
  /// verifie (`creneaux_invalides`).
  int get _total {
    final int n = widget.ligne.creneauFamille
        .map((JourHeure c) => c.jour)
        .toSet()
        .length;
    return n == 0 ? 3 : n;
  }

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  bool get _motifValide {
    final int n = _motif.text.trim().length;
    return n >= 3 && n <= 500;
  }

  Future<void> _envoyer() async {
    if (_jours.length != _total || _heure == null || !_motifValide) {
      setState(() => _tente = true);
      return;
    }
    setState(() {
      _enCours = true;
      _echecTexte = null;
    });
    try {
      await ref
          .read(portDemandesCreneauxProvider)
          .contreProposer(
            widget.ligne.id,
            jours: List<int>.of(_jours)..sort(),
            heure: _heure!,
            fuseau: widget.ligne.fuseauFamille,
            motif: _motif.text.trim(),
            cle: _cle,
          );
      widget.onFini(t.cy.proposer.fait);
    } on Object catch (e) {
      if (mounted) setState(() => _echecTexte = messageEchec(e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.cy.proposer;
    final String id = widget.ligne.id;
    final TextTheme textes = Theme.of(context).textTheme;
    final int rang = _jours.length;
    return Column(
      key: ValueKey<String>('cy-feuille-proposer-$id'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _contexte(
          context,
          k.contexte(
            fuseau: villeDuFuseauLibelle(widget.ligne.fuseauFamille ?? ''),
          ),
        ),
        Ecart.vLg,
        if (_jours.isNotEmpty) ...<Widget>[
          LigneCleValeur(
            key: ValueKey<String>('cy-proposer-jours-$id'),
            cle: k.joursChoisis,
            valeur: _jours.map(libelleJourVitrine).join(t.vitrine.virgule),
          ),
          Ecart.vSm,
          LienFleche(
            key: ValueKey<String>('cy-proposer-retirer-$id'),
            libelle: k.retirerJour,
            onPress: _enCours ? null : () => setState(_jours.removeLast),
          ),
          Ecart.vLg,
        ],
        if (rang < _total) ...<Widget>[
          Semantics(
            header: true,
            child: TexteSansCoupure(
              k.jourRang(rang: '${rang + 1}', total: '$_total'),
              style: textes.titleSmall,
            ),
          ),
          Ecart.vSm,
          ChoiceCardGroup(
            key: ValueKey<String>('cy-proposer-jours-$rang'),
            compacte: true,
            autoriserSaisieLibre: false,
            options: <OptionChoix>[
              for (int j = 1; j <= 7; j++)
                OptionChoix(
                  valeur: '$j',
                  libelle: libelleJourVitrine(j),
                  disponible: !_jours.contains(j),
                  raisonIndisponible: t.vitrine.jourDejaChoisi,
                  cle: ValueKey<String>('cy-proposer-jour-$j'),
                ),
            ],
            onChange: (ReponseChoix r) {
              final int? j = int.tryParse(r.valeurs.firstOrNull ?? '');
              if (j != null && !_jours.contains(j) && _jours.length < _total) {
                setState(() => _jours.add(j));
              }
            },
          ),
          Ecart.vLg,
        ],
        ChampHeure(
          key: ValueKey<String>('cy-proposer-heure-$id'),
          libelle: k.heure,
          valeur: _heure,
          indice: t.vitrine.heureIndice,
          erreurIllisible: t.vitrine.heureInvalide,
          libelleHeure: libelleHeureVitrine,
          onChange: (int? h) => setState(() => _heure = h),
        ),
        Ecart.vLg,
        SelecteurMotif(
          motifs: k.motifs,
          controleur: _motif,
          libelleChamp: k.motif,
          lectureSeule: _enCours,
          erreur: _tente && !_motifValide ? t.cy.motifRequis : null,
          onChange: (String _) => setState(() {}),
        ),
        Ecart.vMd,
        _contexte(context, k.delai),
        if (_tente && (_jours.length != _total || _heure == null))
          _echec(
            context,
            LibellesGroupe.insecable(k.incomplet(total: '$_total')),
            'cy-proposer-incomplet-$id',
          ),
        Ecart.vXxl,
        ActionPrincipale(
          key: ValueKey<String>('cy-envoyer-proposer-$id'),
          libelle: k.envoyer,
          enCours: _enCours,
          onPress: _enCours ? null : () => unawaited(_envoyer()),
        ),
        if (_echecTexte case final String e) _echec(context, e, 'cy-echec-$id'),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Creer la classe avec les demandes d'un creneau
// ---------------------------------------------------------------------------

/// Ouvre la feuille ; rend la phrase du retour, nulle si la personne renonce.
Future<String?> ouvrirCreerClasse(
  BuildContext context, {
  required GroupeCreneau groupe,
}) => AppBottomSheet.ouvrir<String>(
  context,
  titre: t.cy.creer.titre,
  constructeur: (BuildContext ctx) => FeuilleCreerClasse(
    groupe: groupe,
    onFini: (String r) => Navigator.of(ctx).pop(r),
  ),
);

/// La feuille « Creer la classe avec ces demandes ». L'enseignant est
/// facultatif : sans lui, la classe attend le sien (le serveur le dit).
class FeuilleCreerClasse extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleCreerClasse({
    required this.groupe,
    required this.onFini,
    super.key,
  });

  /// Le creneau et ses demandes.
  final GroupeCreneau groupe;

  /// Le geste est fait : la phrase du retour.
  final ValueChanged<String> onFini;

  @override
  ConsumerState<FeuilleCreerClasse> createState() => _EtatCreerClasse();
}

class _EtatCreerClasse extends ConsumerState<FeuilleCreerClasse> {
  final String _cle = const Uuid().v4();
  String? _enseignant;
  bool _enCours = false;
  String? _echecTexte;

  TypePublicGroupe get _type => widget.groupe.public.typePublic == 'adulte'
      ? TypePublicGroupe.adulte
      : TypePublicGroupe.enfant;

  Future<void> _envoyer() async {
    setState(() {
      _enCours = true;
      _echecTexte = null;
    });
    try {
      await ref
          .read(portDemandesCreneauxProvider)
          .creerClasse(
            <String>[
              for (final DemandeDuCreneau d in widget.groupe.demandes) d.id,
            ],
            enseignant: _enseignant,
            motif: t.cy.creer.motif,
            cle: _cle,
          );
      widget.onFini(t.cy.creer.fait);
    } on Object catch (e) {
      if (mounted) setState(() => _echecTexte = messageEchec(e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.cy.creer;
    final GroupeCreneau g = widget.groupe;
    final List<EnseignantPropose> enseignants =
        ref.watch(enseignantsPourClasseProvider(_type)).value ??
        const <EnseignantPropose>[];
    return Column(
      key: ValueKey<String>('cy-feuille-creer-${g.cle}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _contexte(context, k.contexte(nb: '${g.demandes.length}')),
        Ecart.vLg,
        LigneCleValeur(
          cle: t.cy.creneau.creneau,
          valeur: creneauDeuxHeures(g.creneauParis, g.creneauFamille),
        ),
        Ecart.vLg,
        if (g.enseignantsPossibles > 0) ...<Widget>[
          _contexte(context, k.possibles(nb: '${g.enseignantsPossibles}')),
          Ecart.vSm,
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: MenuFiltre<String>(
            key: ValueKey<String>('cy-creer-enseignant-${g.cle}'),
            libelle: k.enseignant,
            valeur: _enseignant,
            entrees: <EntreeFiltre<String>>[
              EntreeFiltre<String>(valeur: null, libelle: k.sansEnseignant),
              for (final EnseignantPropose e in enseignants)
                EntreeFiltre<String>(valeur: e.id, libelle: e.libelle),
            ],
            onChoix: (String? id) => setState(() => _enseignant = id),
          ),
        ),
        if (_enseignant == null) ...<Widget>[
          Ecart.vSm,
          _contexte(context, k.sansEnseignantDetail),
        ],
        Ecart.vXxl,
        ActionPrincipale(
          key: ValueKey<String>('cy-envoyer-creer-${g.cle}'),
          libelle: k.envoyer,
          enCours: _enCours,
          onPress: _enCours ? null : () => unawaited(_envoyer()),
        ),
        if (_echecTexte case final String e)
          _echec(context, e, 'cy-echec-creer-${g.cle}'),
      ],
    );
  }
}
