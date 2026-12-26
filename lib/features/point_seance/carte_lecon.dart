// « Ma lecon », « La lecon de Yasmine » : la derniere lecon envoyee par
// l'enseignant, ouverte deja coloriee, sur place (cahier par eleve, maquette
// validee par le directeur le 25/12/2026). UN composant pour l'eleve a tout age
// et pour sa famille. Sans lecon, rien.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/service_coran.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/dates_appareil.dart' show jourDuCours;
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/passage/passage.dart';
import '../../core/passage/suite_reperes.dart';
import '../../core/point_seance/lecon_du_jour.dart';
import '../../core/point_seance/passage_cahier.dart';
import '../../core/point_seance/port_point_seance.dart' show ReponsePoint;
import '../../core/session/session_controleur.dart';
import '../../core/tc_coran/moteur_mushaf.dart';
import '../../core/tc_coran/page_mushaf_vm.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bento_tile.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/local_feedback.dart';
import '../passage/mots_du_passage.dart';
import '../passage/passage_coran.dart' show premiersMotsDuVerset;
import '../passage/surface_passage.dart' show MotsDuCoran;
import '../tc_mushaf/textes_lecteur_coran.dart';
import 'cartes_cahier.dart' show libelleRemarquePoint;
import 'piece_passage.dart';

/// La carte de la lecon d'un eleve.
class CarteLecon extends ConsumerStatefulWidget {
  /// Cree la carte. [prenom] : sa famille la lit ; `null` : l'eleve lui-meme.
  const CarteLecon({
    this.eleveId,
    this.prenom,
    this.tutoiement = false,
    this.ecartAvant,
    this.ecartApres,
    super.key,
  });

  /// L'eleve ; `null` : la personne connectee.
  final String? eleveId;

  /// Le prenom de l'eleve, dit a sa famille.
  final String? prenom;

  /// Vrai : l'eleve qui lit est mineur.
  final bool tutoiement;

  /// Un ecart pose seulement quand la carte montre quelque chose.
  final Widget? ecartAvant;

  /// Voir [ecartAvant].
  final Widget? ecartApres;

  /// La cle de la carte fermee.
  static const Key cleFermee = ValueKey<String>('lecon-fermee');

  /// La cle de la carte ouverte.
  static const Key cleOuverte = ValueKey<String>('lecon-ouverte');

  /// La cle du bouton qui ouvre la lecon.
  static const Key cleOuvrir = ValueKey<String>('lecon-ouvrir');

  /// La cle de « J'ai revise ».
  static const Key cleRevise = ValueKey<String>('lecon-revise');

  /// La cle de « Fermer ».
  static const Key cleFermer = ValueKey<String>('lecon-fermer');

  /// La cle d'« Annuler », a cote de cette phrase.
  static const Key cleAnnuler = ValueKey<String>('lecon-annuler');

  /// La cle de la phrase qui dit la revision.
  static const Key cleFaite = ValueKey<String>('lecon-faite');

  @override
  ConsumerState<CarteLecon> createState() => _EtatCarteLecon();
}

class _EtatCarteLecon extends ConsumerState<CarteLecon> {
  /// Ce que l'avis du haut a dit de cette lecon.
  String? _avisFaite;

  /// Le rang du passage ouvert.
  int? _ouvert;

  /// Ce qu'on vient de dire ou d'annuler, pour cette seance : le geste se voit
  /// tout de suite, le serveur suit, dans l'ordre des touchers.
  ({String seance, bool revisee})? _voulu;
  int _rang = 0;
  Future<void> _file = Future<void>.value();
  String? _echec;

  String? get _eleveId => widget.eleveId ?? ref.read(sessionProvider).profileId;

  @override
  void didUpdateWidget(CarteLecon ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.eleveId == widget.eleveId) return;
    _ouvert = null;
    _voulu = null;
    _rang++;
    _echec = null;
  }

  void _dire(LeconDuJour lecon, String eleve, {bool revisee = true}) {
    final PortLecon? port = ref.read(portLeconProvider);
    if (port == null) return;
    final int rang = ++_rang;
    // Annule depuis la carte : l'avis qui disait le contraire part aussitot.
    if (!revisee &&
        _avisFaite != null &&
        ref.read(avisEphemereProvider) == _avisFaite) {
      ref.read(avisEphemereProvider.notifier).effacer();
    }
    setState(() {
      _voulu = (seance: lecon.seanceId, revisee: revisee);
      _echec = null;
    });
    // Meme si la personne passe a un autre enfant avant la reponse, la lecon se
    // relit.
    final ProviderContainer app = ProviderScope.containerOf(
      context,
      listen: false,
    );
    _file = _file.then((_) => _envoyer(app, port, lecon, eleve, revisee, rang));
  }

  Future<void> _envoyer(
    ProviderContainer app,
    PortLecon port,
    LeconDuJour lecon,
    String eleve,
    bool revisee,
    int rang,
  ) async {
    try {
      await port.direRevisee(lecon.seanceId, eleve, revisee: revisee);
      app.invalidate(leconDuJourProvider(eleve));
      if (!mounted || rang != _rang) return;
      if (revisee) _proposerAnnuler(port, lecon, eleve);
      await ref.read(leconDuJourProvider(eleve).future);
      if (mounted && rang == _rang) setState(() => _voulu = null);
    } on Object {
      if (!mounted || rang != _rang) return;
      setState(() {
        _voulu = null;
        _echec = _pasNote;
      });
      // La carte fermee n'a pas de place pour l'echec : l'avis du haut le dit.
      if (_ouvert == null) {
        ref.read(avisEphemereProvider.notifier).echec(_pasNote);
      }
    }
  }

  String get _pasNote =>
      widget.tutoiement ? t.lecon.pasNoteTu : t.lecon.pasNote;

  /// L'avis du haut redit l'etat, et propose « Annuler » ; il vaut encore quand
  /// la personne a quitte cette page.
  void _proposerAnnuler(PortLecon port, LeconDuJour lecon, String eleve) {
    final ProviderContainer app = ProviderScope.containerOf(
      context,
      listen: false,
    );
    final String echec = _pasNote;
    ref
        .read(avisEphemereProvider.notifier)
        .reussite(
          _avisFaite = _faiteLe(lecon, DateTime.now()),
          libelleAnnuler: t.commun.annuler,
          onAnnuler: () {
            if (mounted && _eleveId == eleve) {
              _dire(lecon, eleve, revisee: false);
              return;
            }
            unawaited(() async {
              try {
                await port.direRevisee(lecon.seanceId, eleve, revisee: false);
                app.invalidate(leconDuJourProvider(eleve));
              } on Object {
                app.read(avisEphemereProvider.notifier).echec(echec);
              }
            }());
          },
        );
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(portLeconProvider) == null) return const SizedBox.shrink();
    final String? eleve =
        widget.eleveId ?? ref.watch(sessionProvider).profileId;
    if (eleve == null) return const SizedBox.shrink();
    final AsyncValue<LeconDuJour?> lecture = ref.watch(
      leconDuJourProvider(eleve),
    );
    final Widget contenu;
    if (lecture.hasError && !lecture.hasValue) {
      contenu = GroupeReglages(
        lignes: <LigneRubrique>[
          LigneRubrique(
            cle: const ValueKey<String>('lecon-illisible'),
            icone: AppIcons.livreOuvert,
            libelle: _titre,
            legende: widget.tutoiement
                ? t.lecon.illisibleTu
                : t.lecon.illisible,
            onPress: () => ref.invalidate(leconDuJourProvider(eleve)),
          ),
        ],
      );
    } else {
      final LeconDuJour? lecon = lecture.value;
      if (lecon == null) return const SizedBox.shrink();
      final int? ouvert = _ouvert;
      contenu = ouvert != null && ouvert < lecon.passages.length
          ? _ouverte(context, lecon, lecon.passages[ouvert], eleve)
          : _fermee(context, lecon, eleve);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[?widget.ecartAvant, contenu, ?widget.ecartApres],
    );
  }

  String get _titre => switch (widget.prenom) {
    final String p => t.lecon.titreDe(dePrenom: deDevant(p)),
    null => t.lecon.titre,
  };

  /// Ce que l'enseignant en a dit, et ce qu'il reste a faire.
  String _phrase(LeconDuJour lecon) {
    if (lecon.aRattraper) return t.lecon.rattraper;
    final String? p = widget.prenom;
    final String? dit = switch (lecon.reponse) {
      ReponsePoint.aRenforcer when lecon.remarques.isEmpty => t.lecon.renforcer,
      ReponsePoint.aRenforcer => t.lecon.renforcerQuoi(
        quoi: lecon.remarques
            .map(libelleRemarquePoint)
            .join(', ')
            .toLowerCase(),
      ),
      null => null,
      _ when p != null => t.lecon.suiviDe(prenom: p),
      _ => widget.tutoiement ? t.lecon.suiviTu : t.lecon.suiviVous,
    };
    return <String>[?dit, t.lecon.relire].join(' ');
  }

  /// Quand il l'a dit, geste en cours compris ; `null` : pas encore.
  DateTime? _le(LeconDuJour lecon) {
    final ({String seance, bool revisee})? voulu = _voulu;
    return voulu == null || voulu.seance != lecon.seanceId
        ? lecon.reviseeLe
        : voulu.revisee
        ? DateTime.now()
        : null;
  }

  /// « Revise aujourd'hui ».
  String _faiteLe(LeconDuJour lecon, DateTime le) {
    final String numero = '${le.day}';
    final String mois = t.commun.dates.mois[le.month - 1];
    if (lecon.aRattraper) return t.lecon.rattrapeLe(numero: numero, mois: mois);
    final String? p = widget.prenom;
    return switch ((_ceJour(le), p)) {
      (true, null) => t.lecon.reviseAujourdhui,
      (true, final String p) => t.lecon.reviseAujourdhuiDe(prenom: p),
      (false, null) => t.lecon.reviseLe(numero: numero, mois: mois),
      (false, final String p) => t.lecon.reviseLeDe(
        prenom: p,
        numero: numero,
        mois: mois,
      ),
    };
  }

  static bool _ceJour(DateTime d) => DateUtils.isSameDay(d, DateTime.now());

  /// Le libelle du geste ; `null` quand il n'y a rien a dire : deja dit
  /// aujourd'hui, cours deja rattrape, ou la revision d'un autre.
  String? _geste(LeconDuJour lecon) {
    final DateTime? le = _le(lecon);
    final String? p = widget.prenom;
    if (lecon.aRattraper) {
      return le != null
          ? null
          : p != null
          ? t.lecon.direRattrape(prenom: p)
          : t.lecon.jaiRattrape;
    }
    return p != null || (le != null && _ceJour(le)) ? null : t.lecon.jaiRevise;
  }

  /// Vrai : la personne peut revenir sur ce qui est dit. Une revision d'un autre
  /// jour, ou celle d'un autre, ne s'annule pas d'ici.
  bool _annulable(LeconDuJour lecon, DateTime le) =>
      lecon.aRattraper || (widget.prenom == null && _ceJour(le));

  Widget _phrases(
    BuildContext context,
    LeconDuJour lecon,
    AppColorPair fond,
    String eleve,
  ) {
    final DateTime? le = _le(lecon);
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: <Widget>[
        Text(_phrase(lecon), style: fond.applyTo(textes.bodyMedium!)),
        if (le != null)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            children: <Widget>[
              Text(
                _faiteLe(lecon, le),
                key: CarteLecon.cleFaite,
                style: fond.applyTo(textes.bodyMedium!),
              ),
              if (_annulable(lecon, le))
                ActionPrincipale(
                  key: CarteLecon.cleAnnuler,
                  libelle: t.commun.annuler,
                  niveau: NiveauAction.tertiaire,
                  compacte: true,
                  pleineLargeur: false,
                  encre: fond,
                  onPress: () => _dire(lecon, eleve, revisee: false),
                ),
            ],
          ),
      ],
    );
  }

  Widget _fermee(BuildContext context, LeconDuJour lecon, String eleve) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppColorPair fond = AppPalette.of(context).surfacePrimary;
    final PassageCahier premier = lecon.passages.first;
    final Passage p = premier.passage;
    final String plage = p.plageEnMots, lieu = _lieu(p);
    final bool seule = plage.isEmpty;
    return BentoTile(
      key: CarteLecon.cleFermee,
      surface: fond,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(_titre, style: fond.applyTo(textes.bodyLarge!)),
          Ecart.vXs,
          Text(
            seule ? lieu : enTeteDePhrase(plage),
            style: fond.applyTo(textes.headlineSmall!),
          ),
          if (!seule) Text(lieu, style: fond.applyTo(textes.bodyLarge!)),
          Text(
            t.lecon.coursDu(date: jourDuCours(lecon.debut)),
            style: fond.applyTo(textes.bodyMedium!),
          ),
          _PremiersMots(passage: p, fond: fond),
          Ecart.vMd,
          _phrases(context, lecon, fond, eleve),
          if (piecePassage(p) != null) ...<Widget>[
            Ecart.vLg,
            _action(
              CarteLecon.cleOuvrir,
              premier.revision ? t.lecon.ouvrirRevision : t.lecon.ouvrir,
              () => setState(() => _ouvert = 0),
            ),
          ],
          for (final (int i, PassageCahier autre) in lecon.passages.indexed)
            if (i > 0) ...<Widget>[
              Ecart.vSm,
              if (piecePassage(autre.passage) == null)
                Text(_autre(autre), style: fond.applyTo(textes.bodyMedium!))
              else
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: LienFleche(
                    key: ValueKey<String>('lecon-ouvrir-$i'),
                    libelle: _autre(autre),
                    encre: fond.applyTo,
                    alignerEnDebut: true,
                    onPress: () => setState(() => _ouvert = i),
                  ),
                ),
            ],
        ],
      ),
    );
  }

  /// Le bouton plein de la carte, le seul : ouvrir, ou dire la revision.
  static Widget _action(Key cle, String libelle, VoidCallback geste) =>
      ActionPrincipale(key: cle, libelle: libelle, onPress: geste);

  static String _autre(PassageCahier p) => p.revision
      ? t.lecon.reviser(quoi: passageEnEntier(p.passage))
      : enTeteDePhrase(passageEnEntier(p.passage));

  static String _lieu(Passage p) => p.lieuEnMots.isEmpty
      ? t.cahierEleve.document
      : avecSonLivre(p, p.lieuEnMots);

  Widget _ouverte(
    BuildContext context,
    LeconDuJour lecon,
    PassageCahier ouvert,
    String eleve,
  ) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppColorPair fond = AppPalette.of(context).surfaceRaised;
    final bool vous = !widget.tutoiement;
    final String? geste = _geste(lecon);
    return AppCard(
      key: CarteLecon.cleOuverte,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(_titre, style: textes.bodyLarge),
          Text(
            enTeteDePhrase(passageEnEntier(ouvert.passage)),
            style: textes.titleLarge,
          ),
          Ecart.vMd,
          TextesLecteurCoran(
            vouvoiement: vous,
            pourEleve: widget.prenom == null,
            absentDetail: vous
                ? t.accessibilite.coran.absentDetailVous
                : t.eleve.coran.absentDetail,
            child: piecePassage(ouvert.passage) ?? const SizedBox.shrink(),
          ),
          Ecart.vMd,
          _phrases(context, lecon, fond, eleve),
          LocalFeedback(
            message: _echec,
            nature: NatureAvis.echec,
            persistant: true,
          ),
          if (geste != null) ...<Widget>[
            Ecart.vLg,
            _action(CarteLecon.cleRevise, geste, () => _dire(lecon, eleve)),
          ],
          Ecart.vSm,
          ActionPrincipale(
            key: CarteLecon.cleFermer,
            libelle: t.commun.fermer,
            niveau: NiveauAction.secondaire,
            onPress: () => setState(() => _ouvert = null),
          ),
        ],
      ),
    );
  }
}

/// Les premiers mots de la lecon, tels que le Mushaf les ecrit ; sa place
/// n'existe que pour le Coran, et rien ne saute quand ils arrivent.
class _PremiersMots extends ConsumerWidget {
  const _PremiersMots({required this.passage, required this.fond});

  final Passage passage;
  final AppColorPair fond;

  static const double _taille = 25;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int? sourate = int.tryParse(passage.debut.ou ?? '');
    final bool coran =
        passage.support == supportCoran ||
        LivreClasse.deRessource(passage.support) == LivreClasse.coran;
    if (!coran || sourate == null) return const SizedBox.shrink();
    final int? page = ref
        .watch(
          pageDuVersetProvider((sourate: sourate, verset: passage.debut.rang)),
        )
        .value;
    final PageMushafVM? vue = page == null
        ? null
        : ref.watch(pageMushafProvider(page)).value;
    final String? mots = vue == null
        ? null
        : premiersMotsDuVerset(vue, passage.debut, combien: 4);
    return mots == null
        ? SizedBox(
            height: MediaQuery.textScalerOf(context).scale(_taille * 1.6),
          )
        : MotsDuCoran(mots, taille: _taille, fond: fond);
  }
}
