// Un versement : son etat en une phrase (qui, quoi, depuis quand), puis le
// geste qui lui reste. Un seul bouton plein a la fois.
//
//   a valider    : « Annuler ce versement »
//   valide       : « Faire ce virement »
//   commence     : par moi, le compte a payer puis « J'ai envoye l'argent » ;
//                  par une autre personne, « Reprendre ce virement »
//   parti        : « L'argent est revenu »
//
// Un refus du serveur : rien n'a change, l'avis en haut dit la cause et le
// versement est relu. Une reponse perdue : « Verifier » avant de recommencer.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/capacites/port_versement_ordres.dart';
import '../../../../core/fraicheur/avis_ephemere.dart';
import '../../../../core/i18n/strings.g.dart';
import '../../../../core/reseau/service_reseau.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/action_principale.dart';
import '../../../../core/widgets/bandeau_attention.dart';
import '../../../../core/widgets/champ_date.dart';
import '../../../../core/widgets/champ_etiquete.dart';
import '../../../../core/widgets/montant_argent.dart';
import '../../../../core/widgets/status_pill.dart' show TonEtat;
import 'compte_a_payer.dart';
import 'lignes_versement.dart';
import 'phrases_versement.dart';
import 'preparer_versement.dart' show motifVersementValable;
import 'resultat_inconnu.dart';
import 'tableau_versements.dart';

enum _Geste { commencer, lireCompte, envoi, retour, annulation }

/// Une reference que le serveur accepte.
final RegExp _formeReference = RegExp(r'^[A-Za-z0-9_\-:./#]{1,60}$');

/// Un versement et ses gestes.
class DetailVersement extends ConsumerStatefulWidget {
  /// Cree le detail.
  const DetailVersement({required this.ordre, super.key});

  /// Le versement ouvert.
  final OrdreVersement ordre;

  /// La cle de « Faire ce virement » et de « Reprendre ce virement ».
  static const Key cleCommencer = ValueKey<String>('versement-commencer');

  /// La cle de « Voir le compte a payer ».
  static const Key cleVoirCompte = ValueKey<String>('versement-voir-compte');

  /// La cle du champ de la reference.
  static const Key cleReference = ValueKey<String>('versement-reference');

  /// La cle de « J'ai envoye l'argent ».
  static const Key cleEnvoi = ValueKey<String>('versement-envoi');

  /// La cle de « L'argent est revenu ».
  static const Key cleRetour = ValueKey<String>('versement-revenu');

  /// La cle de « Annuler ce versement ».
  static const Key cleAnnuler = ValueKey<String>('versement-annuler');

  /// La cle du champ du motif.
  static const Key cleMotif = ValueKey<String>('versement-motif');

  /// La cle de la confirmation d'un geste a motif.
  static const Key cleConfirmer = ValueKey<String>('versement-confirmer');

  @override
  ConsumerState<DetailVersement> createState() => _DetailVersementEtat();
}

class _DetailVersementEtat extends ConsumerState<DetailVersement> {
  final TextEditingController _reference = TextEditingController();
  final TextEditingController _motif = TextEditingController();

  /// Rejouee telle quelle : « J'ai envoye l'argent » ne note jamais deux fois.
  final String _cle = const Uuid().v4();

  late OrdreVersement _ordre = widget.ordre;
  late DateTime _verseLe = ref.read(horlogeFormulairesProvider)();
  CompteAPayer? _compte;

  /// Le geste qui attend le serveur.
  _Geste? _envoi;

  /// Le geste dont on ecrit le motif.
  _Geste? _aMotiver;
  bool _inconnu = false;
  bool _verification = false;
  bool _verificationRatee = false;
  bool _rien = false;

  /// Pourquoi l'envoi n'a pas ete note, tant que la fiche reste ouverte.
  String? _envoiRefuse;
  final GlobalKey _carteRefus = GlobalKey();
  String? _erreurReference;
  String? _erreurMotif;

  @override
  void dispose() {
    _reference.dispose();
    _motif.dispose();
    super.dispose();
  }

  Future<void> _jouer(
    _Geste geste,
    Future<OrdreVersement> Function(PortVersementOrdres port) appel, {
    String? fait,
  }) async {
    if (_envoi != null) return;
    final v = t.admin.finance.versements;
    final ProviderContainer portee = ProviderScope.containerOf(
      context,
      listen: false,
    );
    final AvisEphemereControleur avis = portee.read(
      avisEphemereProvider.notifier,
    );
    final PortVersementOrdres port = portee.read(portVersementOrdresProvider);
    setState(() {
      _envoi = geste;
      _rien = false;
      _erreurReference = null;
      _erreurMotif = null;
    });
    try {
      final OrdreVersement rendu = await avecCodeSiDemande(
        context,
        () => appel(port),
      );
      if (fait != null) avis.reussite(fait);
      if (mounted) {
        setState(() {
          _ordre = rendu;
          _aMotiver = null;
          _motif.clear();
        });
      }
    } on RefusVersement catch (e) {
      // « Rien n'est note » serait faux si une autre personne vient de le noter.
      final bool rienNote =
          geste == _Geste.envoi && e.cle != RefusVersement.dejaParti;
      final String cause = phraseRefusVersement(
        e.cle,
        voie: _ordre.voie,
        avantVirement: geste != _Geste.envoi,
      );
      if (mounted && e.cle == RefusVersement.referenceInvalide) {
        setState(() => _erreurReference = cause);
      } else if (mounted && e.cle == RefusVersement.motifInvalide) {
        setState(() => _erreurMotif = cause);
      } else {
        avis.echec(rienNote ? v.virement.refuse(cause: cause) : cause);
        await _relire(port);
        if (mounted) {
          setState(() {
            _aMotiver = null;
            if (rienNote) _envoiRefuse = cause;
          });
          if (rienNote) _montrerLeRefus();
        }
      }
    } on Object {
      if (geste == _Geste.lireCompte) {
        avis.echec(v.virement.compteEchec);
      } else if (mounted) {
        setState(() => _inconnu = true);
      } else {
        avis.echec(v.inconnu.phrase);
      }
    } finally {
      relireVersements(portee);
      if (mounted) setState(() => _envoi = null);
    }
  }

  /// Relit ce versement. Faux si rien n'a pu etre lu.
  Future<bool> _relire(PortVersementOrdres port) async {
    try {
      final TableauVersements lu = await port.tableau(mois: _ordre.mois);
      final OrdreVersement? relu = lu.ordres
          .where((OrdreVersement o) => o.id == _ordre.id)
          .firstOrNull;
      if (mounted && relu != null) setState(() => _ordre = relu);
      return true;
    } on Object {
      return false;
    }
  }

  Future<void> _verifier() async {
    if (_verification) return;
    final OrdreVersement avant = _ordre;
    setState(() => _verification = true);
    final bool lu = await _relire(ref.read(portVersementOrdresProvider));
    if (!mounted) return;
    setState(() {
      _verification = false;
      _verificationRatee = !lu;
      if (!lu) return;
      _inconnu = false;
      _rien =
          _ordre.etat == avant.etat &&
          _ordre.commenceParMoi == avant.commenceParMoi;
      if (!_rien) _aMotiver = null;
    });
  }

  void _commencer({bool reprendre = false}) => unawaited(
    _jouer(_ordre.commenceParMoi ? _Geste.lireCompte : _Geste.commencer, (
      PortVersementOrdres port,
    ) async {
      final (OrdreVersement ordre, CompteAPayer compte) = await port.commencer(
        _ordre.id,
        reprendre: reprendre,
      );
      _compte = compte;
      return ordre;
    }),
  );

  void _noterEnvoi() {
    final String reference = _reference.text.trim();
    if (!_formeReference.hasMatch(reference)) {
      setState(
        () => _erreurReference = t.admin.finance.versements.refus.reference,
      );
      return;
    }
    unawaited(
      _jouer(
        _Geste.envoi,
        (PortVersementOrdres port) => port.noterEnvoi(
          ordreId: _ordre.id,
          verseLe: _verseLe,
          reference: reference,
          cle: _cle,
        ),
        fait: t.admin.finance.versements.virement.fait,
      ),
    );
  }

  void _confirmer(_Geste geste) {
    final v = t.admin.finance.versements;
    final String motif = _motif.text.trim();
    if (!motifVersementValable(motif)) {
      setState(() => _erreurMotif = v.refus.motif);
      return;
    }
    final bool retour = geste == _Geste.retour;
    unawaited(
      _jouer(
        geste,
        (PortVersementOrdres port) => retour
            ? port.noterRetour(ordreId: _ordre.id, motif: motif)
            : port.annuler(ordreId: _ordre.id, motif: motif),
        fait: retour ? v.retour.fait : v.annulation.fait,
      ),
    );
  }

  /// Le compte a payer est sous les yeux de la personne.
  bool get _compteAffiche =>
      _compte != null &&
      !_inconnu &&
      _aMotiver == null &&
      _ordre.etat == EtatOrdreVersement.aConfirmer &&
      _ordre.commenceParMoi;

  @override
  Widget build(BuildContext context) {
    final OrdreVersement o = _ordre;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            nomEtMatricule(o.nom, o.matricule),
            style: textes.titleMedium,
          ),
        ),
        Ecart.vSm,
        MontantArgent(o.montant, taille: TailleMontant.grand),
        // Apres une reponse perdue, l'etat connu n'est peut-etre plus vrai.
        if (!_inconnu) ...<Widget>[Ecart.vSm, EtatVersement(o)],
        Ecart.vMd,
        LignesVersement(o, compteAffiche: _compteAffiche),
        AVerifierVersement.ordre(o),
        ..._gestes(o, textes, palette),
      ],
    );
  }

  /// Amene ce qu'il faut faire sous les yeux : le bouton est au bas d'un long
  /// compte.
  void _montrerLeRefus() =>
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        final BuildContext? carte = _carteRefus.currentContext;
        if (carte == null || !carte.mounted) return;
        unawaited(Scrollable.ensureVisible(carte, alignment: 0.5));
      });

  /// L'argent est peut-etre parti et rien n'est note : quoi faire, pose pres du
  /// geste. Ne vaut que pour un virement encore a noter.
  List<Widget> _refus() {
    final v = t.admin.finance.versements.virement;
    final String? cause = _envoiRefuse;
    if (cause == null || _ordre.etat != EtatOrdreVersement.aConfirmer) {
      return const <Widget>[];
    }
    return <Widget>[
      BandeauAttention(
        key: _carteRefus,
        titre: v.refuseTitre,
        message: '$cause ${v.refuseSuite}',
        ton: TonEtat.alerte,
      ),
      Ecart.vLg,
    ];
  }

  /// Ce qui reste a faire ; rien pour un versement fini, ou que cette version
  /// ne sait pas lire.
  List<Widget> _gestes(OrdreVersement o, TextTheme textes, AppPalette palette) {
    final v = t.admin.finance.versements;
    final List<Widget> contenu;
    if (_inconnu) {
      contenu = <Widget>[
        ResultatInconnu(
          enCours: _verification,
          ratee: _verificationRatee,
          onVerifier: () => unawaited(_verifier()),
        ),
      ];
    } else if (o.voie == null) {
      contenu = const <Widget>[];
    } else if (_aMotiver case final _Geste geste) {
      contenu = _saisieDuMotif(geste, textes, palette);
    } else {
      contenu = switch (o.etat) {
        EtatOrdreVersement.aValider => <Widget>[_annuler()],
        EtatOrdreVersement.valide => <Widget>[
          _phrase(v.virement.fairePhrase),
          _bouton(
            DetailVersement.cleCommencer,
            v.virement.faire,
            _Geste.commencer,
            _commencer,
          ),
          _annuler(),
        ],
        EtatOrdreVersement.aConfirmer when o.commenceParMoi => _virementEnCours(
          o,
        ),
        EtatOrdreVersement.aConfirmer => <Widget>[
          ..._refus(),
          _phrase(v.virement.reprendrePhrase),
          _bouton(
            DetailVersement.cleCommencer,
            v.virement.reprendre,
            _Geste.commencer,
            () => _commencer(reprendre: true),
            niveau: NiveauAction.secondaire,
          ),
        ],
        EtatOrdreVersement.parti => <Widget>[
          _bouton(
            DetailVersement.cleRetour,
            v.retour.action,
            _Geste.retour,
            () => _ouvrirMotif(_Geste.retour),
            niveau: NiveauAction.tertiaire,
          ),
        ],
        EtatOrdreVersement.retourne ||
        EtatOrdreVersement.refuse ||
        EtatOrdreVersement.annule ||
        EtatOrdreVersement.inconnu => const <Widget>[],
      };
    }
    if (contenu.isEmpty) return contenu;
    if (!_inconnu && (ref.watch(horsLigneProvider).value ?? false)) {
      return <Widget>[
        Ecart.vXl,
        ..._refus(),
        _phrase(t.admin.finance.pai.horsLigne),
      ];
    }
    return <Widget>[Ecart.vXl, if (_rien) const RienEnregistre(), ...contenu];
  }

  /// Le compte a payer, puis la date et la reference du virement.
  List<Widget> _virementEnCours(OrdreVersement o) {
    final v = t.admin.finance.versements;
    final DateTime maintenant = ref.read(horlogeFormulairesProvider)();
    return <Widget>[
      if (_compte case final CompteAPayer compte)
        BlocCompteAPayer(compte: compte, voie: o.voie)
      else
        _bouton(
          DetailVersement.cleVoirCompte,
          v.virement.compteVoir,
          _Geste.lireCompte,
          _commencer,
          niveau: NiveauAction.secondaire,
        ),
      Ecart.vXl,
      ChampDate(
        libelle: t.admin.finance.paieWise.date,
        valeur: _verseLe,
        aujourdhui: maintenant,
        premier: o.decide?.le.toLocal() ?? maintenant,
        dernier: maintenant,
        aide: v.virement.dateAide,
        onChoix: (DateTime jour) => setState(() => _verseLe = jour),
      ),
      Ecart.vLg,
      ChampEtiquete(
        cleChamp: DetailVersement.cleReference,
        libelle: t.admin.finance.paieWise.reference,
        controller: _reference,
        aide: v.virement.referenceAide(prestataire: nomPrestataire(o.voie)),
        erreur: _erreurReference,
        obligatoire: true,
        lectureSeule: _envoi != null,
        autocorrection: false,
        directionTexte: TextDirection.ltr,
        onChanged: (String _) {
          if (_erreurReference != null) setState(() => _erreurReference = null);
        },
      ),
      Ecart.vXl,
      ..._refus(),
      _bouton(
        DetailVersement.cleEnvoi,
        v.virement.envoye,
        _Geste.envoi,
        _noterEnvoi,
      ),
      _annuler(),
    ];
  }

  List<Widget> _saisieDuMotif(
    _Geste geste,
    TextTheme textes,
    AppPalette palette,
  ) {
    final v = t.admin.finance.versements;
    final bool retour = geste == _Geste.retour;
    final bool commence = _ordre.etat == EtatOrdreVersement.aConfirmer;
    return <Widget>[
      ..._refus(),
      Semantics(
        header: true,
        child: Text(
          retour ? v.retour.action : v.annulation.action,
          style: textes.titleMedium,
        ),
      ),
      Ecart.vXs,
      _phrase(retour ? v.retour.phrase : v.annulation.phrase),
      if (!retour && commence) _phrase(v.annulation.phraseCommence),
      ChampEtiquete(
        cleChamp: DetailVersement.cleMotif,
        libelle: t.admin.groupes.champMotif,
        controller: _motif,
        aide: v.motifAide,
        erreur: _erreurMotif,
        obligatoire: true,
        maxLines: 3,
        lectureSeule: _envoi != null,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (String _) {
          if (_erreurMotif != null) setState(() => _erreurMotif = null);
        },
      ),
      Ecart.vXl,
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        alignment: WrapAlignment.end,
        children: <Widget>[
          ActionPrincipale(
            libelle: retour
                ? t.commun.etats.actions.revenir
                : v.annulation.garder,
            niveau: NiveauAction.tertiaire,
            onPress: _envoi == null
                ? () => setState(() {
                    _aMotiver = null;
                    _erreurMotif = null;
                  })
                : null,
          ),
          ActionPrincipale(
            key: DetailVersement.cleConfirmer,
            libelle: retour ? v.retour.confirmer : v.annulation.confirmer,
            enCours: _envoi == geste,
            onPress: () => _confirmer(geste),
          ),
        ],
      ),
    ];
  }

  void _ouvrirMotif(_Geste geste) => setState(() {
    _aMotiver = geste;
    _rien = false;
  });

  Widget _phrase(String texte) => Padding(
    padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.md),
    child: Text(
      texte,
      style: AppPalette.of(context).inkMuted
          .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
    ),
  );

  /// Un geste ; il montre son attente, et les autres se taisent pendant ce
  /// temps.
  Widget _bouton(
    Key cle,
    String libelle,
    _Geste geste,
    VoidCallback onPress, {
    NiveauAction niveau = NiveauAction.principale,
  }) => ActionPrincipale(
    key: cle,
    libelle: libelle,
    niveau: niveau,
    enCours: _envoi == geste,
    onPress: _envoi == null || _envoi == geste ? onPress : null,
  );

  Widget _annuler() => Padding(
    padding: const EdgeInsetsDirectional.only(top: AppSpacing.md),
    child: _bouton(
      DetailVersement.cleAnnuler,
      t.admin.finance.versements.annulation.action,
      _Geste.annulation,
      () => _ouvrirMotif(_Geste.annulation),
      niveau: NiveauAction.tertiaire,
    ),
  );
}
