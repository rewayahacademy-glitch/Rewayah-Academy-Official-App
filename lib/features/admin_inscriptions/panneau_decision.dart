// GESTION-ELEVES, V1-E-BARRE-INSCRIPTIONS : le panneau de decision du dossier
// d'une demande. Il vit dans la page (jamais une feuille du bas) et ne montre
// que les gestes que la personne a le droit de faire : accepter, accepter et
// placer, placer, demander des precisions, ecrire un e-mail, WhatsApp, refuser,
// annuler un refus ou une acceptation. Le serveur decide ; chaque refus se dit
// en une phrase (K-59), chaque geste a sa cle d'idempotence, gardee pour les
// nouveaux essais.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/admission/port_admissions_direction.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/port_arrivees.dart';
import '../../core/gestion_eleves/port_placement.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/confirm_destructive.dart';
import '../../core/widgets/local_feedback.dart' show NatureAvis, RetourAvis;
import '../admin_admissions/ligne_whatsapp_direction.dart';
import 'libelles_inscriptions.dart';
import 'panneaux_groupes.dart';
import 'selecteur_classes.dart';

/// Les modeles d'un refus, dans l'ordre propose (liste fermee du serveur,
/// `private.candidature_modeles_message`).
const List<String> modelesRefus = <String>[
  'refus_general',
  'refus_besoins',
  'refus_niveau',
  'refus_sans_reponse',
];

enum _Vue {
  resume,
  accepterPlacer,
  placer,
  refuser,
  precisions,
  ecrire,
  annulerRefus,
  annulerAcceptation,
}

/// Le panneau de decision d'une demande.
class PanneauDecision extends ConsumerStatefulWidget {
  /// Cree le panneau.
  const PanneauDecision({
    required this.ligne,
    required this.capacites,
    required this.onFait,
    super.key,
  });

  /// La demande.
  final LigneArrivee ligne;

  /// Ce que la personne a le droit de faire.
  final CapacitesDirection capacites;

  /// Appele apres un geste lu du serveur : la phrase a dire et sa nature (un
  /// refus, une decision prise ailleurs, un placement partiel ne sont jamais
  /// une reussite), et la page relit la demande.
  final ValueChanged<RetourAvis> onFait;

  /// La cle de l'action principale de chaque vue (tests).
  static const ValueKey<String> cleAccepter = ValueKey<String>(
    'decision-accepter',
  );

  /// La cle de « Accepter et placer » (tests).
  static const ValueKey<String> cleAccepterPlacer = ValueKey<String>(
    'decision-accepter-placer',
  );

  @override
  ConsumerState<PanneauDecision> createState() => _EtatPanneauDecision();
}

class _EtatPanneauDecision extends ConsumerState<PanneauDecision> {
  _Vue _vue = _Vue.resume;
  String? _modele;
  final TextEditingController _motif = TextEditingController();
  final TextEditingController _sujet = TextEditingController();
  final TextEditingController _message = TextEditingController();
  final Map<_Vue, String> _cles = <_Vue, String>{};
  final Map<String, String?> _choix = <String, String?>{};
  bool _envoi = false;
  String? _erreur;
  ResultatPlacements? _resultat;

  LigneArrivee get _l => widget.ligne;
  CapacitesDirection get _cap => widget.capacites;

  @override
  void dispose() {
    _motif.dispose();
    _sujet.dispose();
    _message.dispose();
    super.dispose();
  }

  void _aller(_Vue v) => setState(() {
    _vue = v;
    _erreur = null;
    _resultat = null;
  });

  String _cle(_Vue v) => _cles.putIfAbsent(v, () => const Uuid().v4());

  bool get _annulable =>
      _l.derniereActivite != null &&
      DateTime.now().difference(_l.derniereActivite!).inDays < 7;

  bool get _peutDecider => _cap.a(CapaciteDirection.inscriptionsDecider);
  bool get _peutContacter => _cap.a(CapaciteDirection.inscriptionsContacter);
  bool get _peutPlacer => _cap.a(CapaciteDirection.classesPlacer);

  /// Fait un geste : hors ligne, refus et echec dits en une phrase.
  Future<void> _faire(
    Future<String> Function() geste, {
    required _Vue vue,
  }) async {
    if (ref.read(horsLigneProvider).value ?? false) {
      setState(() => _erreur = t.admissions.horsLigne);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      final String phrase = await geste();
      _cles.remove(vue);
      if (!mounted) return;
      widget.onFait((message: phrase, nature: NatureAvis.reussite));
      setState(() => _vue = _Vue.resume);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _erreur = phraseEchec(e));
      // Une decision prise ailleurs : la demande se relit.
      if (e is GesteAdmissionRefuse &&
          e.raison == RefusGesteAdmission.dejaTraitee) {
        widget.onFait((
          message: phraseRefusAdmission(e.raison),
          nature: NatureAvis.echec,
        ));
      }
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  Future<void> _accepter() => _faire(() async {
    await ref
        .read(portAdmissionsDirectionProvider)
        .accepter(_l.aDemande(), cle: _cle(_Vue.resume));
    return t.ge.inscriptions.gestes.fait(nom: _l.nom);
  }, vue: _Vue.resume);

  List<PlacementApprenant> get _placementsApprenants => <PlacementApprenant>[
    for (final ApprenantArrivee a in _l.apprenants)
      if (_choix[a.id] case final String classe)
        PlacementApprenant(apprenant: a.id, classe: classe),
  ];

  String _prenomApprenant(String? id) {
    for (final ApprenantArrivee a in _l.apprenants) {
      if (a.id == id || a.eleveId == id) return a.detail.prenom;
    }
    return '';
  }

  Future<void> _accepterEtPlacer() async {
    if (ref.read(horsLigneProvider).value ?? false) {
      setState(() => _erreur = t.admissions.horsLigne);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      final ResultatPlacements r = await ref
          .read(portPlacementProvider)
          .accepterEtPlacer(
            _l.id,
            _l.version,
            _placementsApprenants,
            motif: t.ge.inscriptions.gestes.motifAccepterPlacer,
            cle: _cle(_Vue.accepterPlacer),
          );
      _cles.remove(_Vue.accepterPlacer);
      if (!mounted) return;
      if (r.code == 'fait') {
        widget.onFait((
          message: t.ge.inscriptions.gestes.fait(nom: _l.nom),
          nature: NatureAvis.reussite,
        ));
        setState(() => _vue = _Vue.resume);
      } else {
        // L'acceptation est faite ; au moins un placement est refuse.
        setState(() => _resultat = r);
        // Des refus : un echec qui reste, jamais une coche.
        widget.onFait((
          message: phraseCode('fait_partiel', <String, Object?>{
            'places': r.places,
            'refuses': r.refuses,
          }),
          nature: NatureAvis.echec,
        ));
      }
    } on Object catch (e) {
      if (mounted) setState(() => _erreur = phraseEchec(e));
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  Future<void> _placer() async {
    final List<PlacementEleve> lignes = <PlacementEleve>[
      for (final ApprenantArrivee a in _l.aPlacer)
        if (_choix[a.eleveId!] case final String classe)
          PlacementEleve(eleve: a.eleveId!, classe: classe),
    ];
    if (lignes.isEmpty) {
      setState(() => _erreur = t.ge.placement.rienAChoisir);
      return;
    }
    if (ref.read(horsLigneProvider).value ?? false) {
      setState(() => _erreur = t.admissions.horsLigne);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      final ResultatPlacements r = await ref
          .read(portPlacementProvider)
          .placerPlusieurs(
            lignes,
            motif: t.ge.inscriptions.gestes.motifPlacer,
            cle: _cle(_Vue.placer),
          );
      if (!mounted) return;
      // Un refus du geste entier rend une reponse sans aucune ligne : une
      // erreur, dite par la phrase de son code.
      if (!r.ok && r.places == 0 && r.refuses == 0) {
        setState(() => _erreur = phraseCode(r.code));
        return;
      }
      if (r.code == 'fait') {
        _cles.remove(_Vue.placer);
        widget.onFait((
          message: phraseCode('fait'),
          nature: NatureAvis.reussite,
        ));
        setState(() => _vue = _Vue.resume);
      } else {
        // Aucune demande n'est acceptee ici : le partiel a sa phrase.
        final ResultatPlacements vu = r.code == 'fait_partiel'
            ? ResultatPlacements(
                ok: r.ok,
                code: 'fait_partiel_groupe',
                lignes: r.lignes,
                places: r.places,
                refuses: r.refuses,
              )
            : r;
        setState(() => _resultat = vu);
        if (r.places > 0) {
          widget.onFait((
            message: phraseCode('fait_partiel_groupe', <String, Object?>{
              'places': r.places,
              'refuses': r.refuses,
            }),
            nature: NatureAvis.echec,
          ));
        }
      }
    } on Object catch (e) {
      if (mounted) setState(() => _erreur = phraseEchec(e));
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  Future<void> _refuser() async {
    final a = t.admissions;
    final String motif = _motif.text.trim();
    if (_modele == null) return setState(() => _erreur = a.manqueModele);
    if (motif.isEmpty) return setState(() => _erreur = a.manqueMotif);
    final bool oui = await ConfirmDestructive.demander(
      context,
      question: a.refuserQuestion(deNom: deDevant(_l.nom)),
      consequence: a.refuserConsequence,
      libelleConfirmer: a.refuser,
    );
    if (!oui || !mounted) return;
    await _faire(() async {
      await ref
          .read(portAdmissionsDirectionProvider)
          .refuser(
            _l.aDemande(),
            motif: motif,
            modele: _modele!,
            cle: _cle(_Vue.refuser),
          );
      return a.faitRefusee(deNom: deDevant(_l.nom));
    }, vue: _Vue.refuser);
  }

  Future<void> _precisions() async {
    final String message = _message.text.trim();
    if (message.isEmpty) {
      return setState(() => _erreur = t.admissions.manqueMessage);
    }
    await _faire(() async {
      await ref
          .read(portAdmissionsDirectionProvider)
          .demanderPrecisions(
            _l.aDemande(),
            message: message,
            cle: _cle(_Vue.precisions),
          );
      return t.admissions.faitPrecisions(nom: _l.nom);
    }, vue: _Vue.precisions);
  }

  Future<void> _ecrire() async {
    final String sujet = _sujet.text.trim();
    final String message = _message.text.trim();
    if (sujet.isEmpty || message.isEmpty) {
      return setState(() => _erreur = t.admissions.manqueContact);
    }
    await _faire(() async {
      await ref
          .read(portAdmissionsDirectionProvider)
          .contacter(
            _l.aDemande(),
            sujet: sujet,
            message: message,
            cle: _cle(_Vue.ecrire),
          );
      return t.admissions.faitContact(nom: _l.nom);
    }, vue: _Vue.ecrire);
  }

  Future<void> _annuler(_Vue vue) async {
    final a = t.admissions;
    final String motif = _motif.text.trim();
    if (motif.isEmpty) return setState(() => _erreur = a.manqueMotif);
    final bool refus = vue == _Vue.annulerRefus;
    if (!refus) {
      final bool oui = await ConfirmDestructive.demander(
        context,
        question: a.annulerAcceptationQuestion(deNom: deDevant(_l.nom)),
        consequence: a.annulerAcceptationConsequence,
        libelleConfirmer: a.annulerAcceptation,
      );
      if (!oui || !mounted) return;
    }
    await _faire(() async {
      final PortAdmissionsDirection port = ref.read(
        portAdmissionsDirectionProvider,
      );
      if (refus) {
        await port.annulerRefus(_l.aDemande(), motif: motif, cle: _cle(vue));
        return a.faitRefusAnnule(deNom: deDevant(_l.nom));
      }
      await port.annulerAcceptation(
        _l.aDemande(),
        motif: motif,
        cle: _cle(vue),
      );
      return a.faitAcceptationAnnulee(deNom: deDevant(_l.nom));
    }, vue: vue);
  }

  // ----- les vues -----

  Widget _erreurWidget() {
    final String? e = _erreur;
    if (e == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Semantics(
        liveRegion: true,
        child: Text(
          e,
          key: const ValueKey<String>('decision-erreur'),
          style: AppPalette.of(context).inkAlert.applyTo(
            Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
          ),
        ),
      ),
    );
  }

  Widget _plein(
    Key key,
    String libelle,
    VoidCallback onPress, {
    bool enCours = false,
    NiveauAction niveau = NiveauAction.principale,
  }) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: ActionPrincipale(
      key: key,
      libelle: libelle,
      niveau: niveau,
      enCours: enCours,
      pleineLargeur: false,
      onPress: onPress,
    ),
  );

  Widget _lien(String libelle, String cle, _Vue v) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: ActionPrincipale(
      key: ValueKey<String>(cle),
      libelle: libelle,
      niveau: NiveauAction.tertiaire,
      pleineLargeur: false,
      onPress: () => _aller(v),
    ),
  );

  Widget _retour() =>
      _lien(t.admissions.retour, 'decision-retour', _Vue.resume);

  Widget _texte(String s) =>
      Text(s, style: Theme.of(context).textTheme.bodyMedium);

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final Widget corps = switch (_vue) {
      _Vue.resume => _resume(textes),
      _Vue.accepterPlacer || _Vue.placer => _placement(),
      _Vue.refuser => _refus(),
      _Vue.precisions => _formulairePrecisions(),
      _Vue.ecrire => _formulaireEmail(),
      _Vue.annulerRefus || _Vue.annulerAcceptation => _formulaireAnnulation(),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(t.ge.inscriptions.dossier.decision, style: textes.titleMedium),
        Ecart.vMd,
        corps,
      ],
    );
  }

  Widget _resume(TextTheme textes) {
    final d = t.ge.inscriptions;
    final bool traitable = _l.traitable;
    final bool acceptee = _l.acceptee;
    final bool refusee = _l.issue == 'refusee';
    final bool places = _peutPlacer && _l.apprenants.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_l.decision case final decision?) ...<Widget>[
          _texte(
            d.dossier.decidePar(
              par: decision.par,
              le: decision.le == null ? '' : dateEnMots(decision.le!.toLocal()),
            ),
          ),
          Ecart.vMd,
        ],
        if (traitable && _peutDecider) ...<Widget>[
          // Un seul bouton plein (K-56) : « Accepter et placer » quand la
          // personne peut aussi placer, sinon « Accepter ».
          if (places) ...<Widget>[
            _plein(
              PanneauDecision.cleAccepterPlacer,
              d.gestes.accepterEtPlacer,
              () => _aller(_Vue.accepterPlacer),
            ),
            Ecart.vSm,
            _plein(
              PanneauDecision.cleAccepter,
              d.gestes.accepter,
              _accepter,
              enCours: _envoi,
              niveau: NiveauAction.secondaire,
            ),
          ] else
            _plein(
              PanneauDecision.cleAccepter,
              d.gestes.accepter,
              _accepter,
              enCours: _envoi,
            ),
          Ecart.vSm,
          _texte(d.gestes.accepterConsequence),
          Ecart.vLg,
        ] else if (traitable) ...<Widget>[
          _texte(d.dossier.lectureSeule),
          Ecart.vMd,
        ],
        if (acceptee && _l.aPlacer.isNotEmpty && places) ...<Widget>[
          _plein(
            const ValueKey<String>('decision-placer'),
            d.gestes.placer,
            () => _aller(_Vue.placer),
          ),
          Ecart.vLg,
        ],
        if (refusee && _peutDecider && _annulable) ...<Widget>[
          _plein(
            const ValueKey<String>('decision-annuler-refus'),
            t.admissions.annulerRefus,
            () => _aller(_Vue.annulerRefus),
          ),
          Ecart.vSm,
          _texte(t.admissions.annulerRefusDetail),
          Ecart.vLg,
        ],
        if (_erreur != null) _erreurWidget(),
        if (traitable && _peutContacter)
          _lien(
            t.admissions.demanderPrecisions,
            'decision-precisions',
            _Vue.precisions,
          ),
        if (_peutContacter)
          _lien(d.ecrire.titre(nom: _l.nom), 'decision-ecrire', _Vue.ecrire),
        if (traitable && _peutDecider)
          _lien(t.admissions.refuser, 'decision-refuser', _Vue.refuser),
        if (acceptee && _peutDecider && _annulable)
          _lien(
            t.admissions.annulerAcceptation,
            'decision-annuler-acceptation',
            _Vue.annulerAcceptation,
          ),
        if (_peutContacter) ...<Widget>[
          Ecart.vLg,
          Text(d.whatsapp, style: textes.labelLarge),
          LigneWhatsappDirection(cible: (candidatureId: _l.id, profilId: null)),
        ],
      ],
    );
  }

  Widget _placement() {
    final bool acceptation = _vue == _Vue.accepterPlacer;
    final p = t.ge.placement;
    final List<SujetAPlacer> sujets = acceptation
        ? <SujetAPlacer>[
            for (final ApprenantArrivee a in _l.apprenants)
              SujetAPlacer(
                cle: a.id,
                prenom: a.detail.prenom,
                apprenantId: a.id,
                enfant: a.enfant,
                photo: a.photo,
              ),
          ]
        : <SujetAPlacer>[
            for (final ApprenantArrivee a in _l.aPlacer)
              SujetAPlacer(
                cle: a.eleveId!,
                prenom: a.detail.prenom,
                eleveId: a.eleveId,
                enfant: a.enfant,
                photo: a.photo,
              ),
          ];
    final ResultatPlacements? resultat = _resultat;
    if (resultat != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            phraseCode(resultat.code, <String, Object?>{
              'places': resultat.places,
              'refuses': resultat.refuses,
            }),
            key: const ValueKey<String>('decision-resultat'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Ecart.vMd,
          for (final LignePlacement l in resultat.lignes) ...<Widget>[
            // FINITIONS-MANQUES : le gabarit de la langue (en arabe, ni
            // l'espace insecable ni les deux-points a la francaise).
            Text(
              p.ligneEleve(
                prenom: _prenomApprenant(l.apprenant ?? l.eleve),
                resultat: l.ok
                    ? phraseCode('fait')
                    : p.resultatRefus(phrase: phraseCode(l.code)),
              ),
            ),
            Ecart.vSm,
          ],
          Ecart.vMd,
          if (!(resultat.code == 'aucun_place'))
            _lien(t.commun.fermer, 'decision-fermer', _Vue.resume)
          else
            _retour(),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _texte(p.contexte),
        Ecart.vLg,
        PileSelecteurs(
          sujets: sujets,
          preselection: !acceptation,
          onChange: (String cle, String? classe) =>
              setState(() => _choix[cle] = classe),
        ),
        Ecart.vXl,
        _erreurWidget(),
        _plein(
          const ValueKey<String>('decision-placement-confirmer'),
          acceptation ? p.confirmer : p.confirmerPlacer,
          acceptation ? _accepterEtPlacer : _placer,
          enCours: _envoi,
        ),
        Ecart.vSm,
        _retour(),
      ],
    );
  }

  Widget _refus() {
    final a = t.admissions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _texte(a.refuserContexte),
        Ecart.vLg,
        ChoiceCardGroup(
          key: const ValueKey<String>('decision-modele'),
          autoriserSaisieLibre: false,
          options: <OptionChoix>[
            for (final String m in modelesRefus)
              OptionChoix(
                valeur: m,
                libelle: _libelleModele(m),
                explication: _phraseModele(m),
              ),
          ],
          onChange: (ReponseChoix r) => setState(() {
            _modele = r.valeurs.isEmpty ? null : r.valeurs.first;
            _erreur = null;
          }),
        ),
        Ecart.vLg,
        ChampEtiquete(
          libelle: a.motifInterne,
          controller: _motif,
          aide: a.motifInterneAide,
          maxLines: 3,
          onChanged: (String _) => setState(() => _erreur = null),
        ),
        Ecart.vXl,
        _erreurWidget(),
        _plein(
          const ValueKey<String>('decision-refuser-envoyer'),
          a.refuser,
          _refuser,
          enCours: _envoi,
        ),
        Ecart.vSm,
        _retour(),
      ],
    );
  }

  Widget _formulairePrecisions() {
    final a = t.admissions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _texte(a.precisionsContexte),
        Ecart.vLg,
        ChampEtiquete(
          libelle: a.precisionsMessage,
          controller: _message,
          aide: a.precisionsAide,
          maxLines: 4,
          onChanged: (String _) => setState(() => _erreur = null),
        ),
        Ecart.vXl,
        _erreurWidget(),
        _plein(
          const ValueKey<String>('decision-precisions-envoyer'),
          a.precisionsEnvoyer,
          _precisions,
          enCours: _envoi,
        ),
        Ecart.vSm,
        _retour(),
      ],
    );
  }

  /// C9 : le formulaire qui ecrit a une famille dit « e-mail » dans son titre
  /// et son bouton.
  Widget _formulaireEmail() {
    final e = t.ge.inscriptions.ecrire;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          e.titre(nom: _l.nom),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        Ecart.vSm,
        _texte(e.contexte),
        Ecart.vLg,
        ChampEtiquete(
          libelle: e.sujet,
          controller: _sujet,
          onChanged: (String _) => setState(() => _erreur = null),
        ),
        Ecart.vMd,
        ChampEtiquete(
          libelle: e.message,
          controller: _message,
          maxLines: 6,
          onChanged: (String _) => setState(() => _erreur = null),
        ),
        Ecart.vXl,
        _erreurWidget(),
        _plein(
          const ValueKey<String>('decision-ecrire-envoyer'),
          e.envoyer,
          _ecrire,
          enCours: _envoi,
        ),
        Ecart.vSm,
        _retour(),
      ],
    );
  }

  Widget _formulaireAnnulation() {
    final a = t.admissions;
    final bool refus = _vue == _Vue.annulerRefus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _texte(refus ? a.annulerRefusDetail : a.annulerAcceptationDetail),
        Ecart.vLg,
        ChampEtiquete(
          libelle: a.motifInterne,
          controller: _motif,
          aide: a.motifInterneAide,
          maxLines: 3,
          onChanged: (String _) => setState(() => _erreur = null),
        ),
        Ecart.vXl,
        _erreurWidget(),
        _plein(
          const ValueKey<String>('decision-annuler-envoyer'),
          refus ? a.annulerRefus : a.annulerAcceptation,
          () => _annuler(_vue),
          enCours: _envoi,
        ),
        Ecart.vSm,
        _retour(),
      ],
    );
  }

  String _libelleModele(String m) {
    final a = t.admissions.modeles;
    return switch (m) {
      'refus_besoins' => a.besoins,
      'refus_niveau' => a.niveau,
      'refus_sans_reponse' => a.sansReponse,
      _ => a.general,
    };
  }

  String _phraseModele(String m) {
    final a = t.admissions.modeles;
    return switch (m) {
      'refus_besoins' => a.besoinsPhrase,
      'refus_niveau' => a.niveauPhrase,
      'refus_sans_reponse' => a.sansReponsePhrase,
      _ => a.generalPhrase,
    };
  }
}
