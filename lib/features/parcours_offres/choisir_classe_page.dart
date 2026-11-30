// VT-F (30/11/2026) : « Choisir la classe », l'ecran de la vitrine cote famille,
// refait a l'identique de la maquette `classes.html` (6. Vitrine, v2 du 29/11).
//
// Il REMPLACE la liste des offres du parcours (`_Question.offres`) et la carte
// d'horaire de l'Accueil. Les phases : l'accueil (« Trouver les meilleurs
// creneaux »), la recherche animee, les cartes, puis « Vos choix » (le suivi du
// serveur). Ce qu'il montre vient du serveur et de lui seul : l'ordre des
// cartes, leur etat, leurs raisons (`vitrine_pour_eleve`, VT-S1). Ce fichier ne
// trie, ne filtre et ne calcule rien. Le choix ecrit une demande
// (`choisir_carte_vitrine`) : la direction place ensuite ; l'ecran ne promet
// jamais une place.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/attente_classe/modele_attente.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/i18n/villes_fuseau.dart';
import '../../core/icons/app_icons.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/offres/port_vitrine.dart';
import '../../core/offres/service_offres.dart';
import '../../core/offres/vitrine.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import 'libelles_vitrine.dart';
import 'vitrine_carte.dart';
import 'vitrine_recherche.dart';
import 'vitrine_vos_choix.dart';

/// Ce que l'ecran est en train de faire.
enum _Mode { cartes, voeu, personnalise, envoyee }

/// Les phases avant les cartes.
enum _Phase { accueil, recherche, cartes }

/// L'ecran « Choisir la classe » d'un apprenant.
class ChoisirClassePage extends ConsumerStatefulWidget {
  /// Cree l'ecran de [eleveId]. [fuseau] est celui que la famille a confirme ;
  /// [prenom] sert au titre avant la lecture ; [onRetour] ramene au pas
  /// precedent du parcours.
  const ChoisirClassePage({
    required this.eleveId,
    required this.fuseau,
    required this.prenom,
    required this.onRetour,
    this.langue,
    this.tranche,
    this.onChoisi,
    super.key,
  });

  /// L'apprenant.
  final String eleveId;

  /// Le fuseau d'affichage confirme.
  final String fuseau;

  /// Le prenom de l'apprenant.
  final String prenom;

  /// Le code de la langue du cours de l'apprenant, si la fiche le sait.
  final String? langue;

  /// La tranche d'age de l'apprenant, ecrite, si la fiche la sait.
  final String? tranche;

  /// Le retour.
  final VoidCallback onRetour;

  /// Appele quand une demande est envoyee (le parcours oublie son brouillon).
  final VoidCallback? onChoisi;

  @override
  ConsumerState<ChoisirClassePage> createState() => _ChoisirClassePageState();
}

class _ChoisirClassePageState extends ConsumerState<ChoisirClassePage> {
  _Mode _mode = _Mode.cartes;
  _Phase _phase = _Phase.accueil;
  VoeuVitrine? _voeu;
  bool _voeuDonne = false;
  bool _envoi = false;
  bool _changer = false;
  String? _refus;
  bool _erreurEnvoi = false;

  /// La carte retenue (son jeton) : un seul choix part au serveur, qui ne garde
  /// qu'une demande vivante par eleve.
  CarteVitrine? _choisie;

  /// La carte dont le detail est ouvert, dans la carte.
  String? _ouvert;

  /// Les pages suivantes, lues par curseur et ajoutees apres la premiere.
  final List<CarteVitrine> _suite = <CarteVitrine>[];
  String? _curseur;
  bool _curseurPris = false;

  /// La cle d'idempotence : gardee tant que l'envoi n'a pas de reponse
  /// definitive du serveur.
  String _cle = const Uuid().v4();

  CleVitrine get _cleLecture =>
      CleVitrine(eleveId: widget.eleveId, fuseau: widget.fuseau, voeu: _voeu);

  void _aller(_Mode mode) => setState(() => _mode = mode);

  /// Un changement d'etat demande par le corps de l'ecran.
  void maj(VoidCallback f) => setState(f);

  void _relire() {
    setState(() {
      _suite.clear();
      _curseur = null;
      _curseurPris = false;
    });
    ref.invalidate(vitrineProvider);
  }

  Future<void> _voirPlus(String curseur) async {
    final PortVitrine? port = ref.read(portVitrineProvider);
    if (port == null) return;
    try {
      final PageVitrine page = await port.lire(
        eleveId: widget.eleveId,
        fuseau: widget.fuseau,
        voeu: _voeu,
        curseur: curseur,
      );
      if (!mounted) return;
      setState(() {
        _suite.addAll(page.cartes);
        _curseur = page.curseurSuivant;
        _curseurPris = true;
      });
    } on Object {
      // Un curseur perime ou en echec : on relit depuis le debut.
      if (mounted) _relire();
    }
  }

  Future<void> _choisir(String carte, {VoeuVitrine? voeu}) async {
    final PortVitrine? port = ref.read(portVitrineProvider);
    if (port == null || _envoi) return;
    setState(() {
      _envoi = true;
      _refus = null;
      _erreurEnvoi = false;
    });
    try {
      final ChoixVitrine choix = await port.choisir(
        eleveId: widget.eleveId,
        carte: carte,
        fuseau: widget.fuseau,
        cle: _cle,
        voeu: voeu,
      );
      if (!mounted) return;
      _cle = const Uuid().v4();
      if (choix.reussi) {
        ref
          ..invalidate(parcoursFoyerProvider)
          ..invalidate(suivisAttenteProvider);
        widget.onChoisi?.call();
        setState(() {
          _mode = _Mode.envoyee;
          _changer = false;
        });
      } else {
        final RefusChoixVitrine refus = choix.refus!;
        final bool relire =
            refus == RefusChoixVitrine.cartePerimee ||
            refus == RefusChoixVitrine.placePrise ||
            refus == RefusChoixVitrine.autre;
        setState(() {
          _refus = phraseRefus(refus, widget.prenom);
          if (relire) {
            _mode = _Mode.cartes;
            _choisie = null;
          }
        });
        if (relire) _relire();
      }
    } on Object {
      // Pas de reponse definitive : la cle est gardee pour le nouvel essai.
      if (mounted) setState(() => _erreurEnvoi = true);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  void _appliquerVoeu(List<CreneauVoeu> creneaux) => setState(() {
    _voeu = VoeuVitrine(creneaux: creneaux, fuseau: widget.fuseau);
    _voeuDonne = true;
    _mode = _Mode.cartes;
    _phase = _Phase.accueil;
    _suite.clear();
    _curseur = null;
    _curseurPris = false;
  });

  @override
  Widget build(BuildContext context) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final bool enCartes = _mode == _Mode.cartes || _mode == _Mode.envoyee;
    return PageShell(
      titre: t.vitrine.titre,
      onRetour: enCartes ? widget.onRetour : () => _aller(_Mode.cartes),
      // La page porte son propre defilement : le resume « Envoyer mes choix »
      // reste sous le corps (SANS-BARRE-FIXE, exception des pages a defilement
      // propre).
      defilante: false,
      actions: _resume(),
      child: SingleChildScrollView(
        child: Align(
          alignment: AlignmentDirectional.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: BlocAsynchrone<PageVitrine>(
              key: const ValueKey<String>('vitrine-bloc'),
              valeur: ref.watch(vitrineProvider(_cleLecture)),
              squelette: const Skeleton.liste(lignes: 4),
              onReessayer: _relire,
              erreurVersEtat: (Object erreur, VoidCallback? reessayer) {
                if (erreur is VitrineIndisponible) {
                  return EmptyState(
                    key: const ValueKey<String>('vitrine-indisponible'),
                    message: t.vitrine.indisponible,
                    icone: AppIcons.creneaux,
                    registre: RegistreVide.subi,
                  );
                }
                return horsLigne
                    ? EtatSansDonnees(
                        key: const ValueKey<String>('vitrine-sans-donnees'),
                        quoi: t.vitrine.sansDonnees,
                        onAction: reessayer,
                      )
                    : EtatSysteme(
                        key: const ValueKey<String>('vitrine-erreur'),
                        nature: NatureEtat.echecServeur,
                        phrase: t.vitrine.erreur,
                        onAction: reessayer,
                      );
              },
              construire: (PageVitrine page) =>
                  _Corps(page: page, etat: this, horsLigne: horsLigne),
            ),
          ),
        ),
      ),
    );
  }

  /// Le resume « Vos choix · 1er : lundi 18:00 » et « Envoyer mes choix », qui
  /// reste en bas de l'ecran des cartes des qu'une carte est choisie.
  Widget? _resume() {
    final CarteVitrine? c = _choisie;
    if (c == null || _mode != _Mode.cartes || _phase != _Phase.cartes) {
      return null;
    }
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: DecoratedBox(
          key: const ValueKey<String>('vitrine-resume'),
          decoration: palette.surfaceRaised.decoration(
            borderRadius: AppRadius.arrondiLg,
            side: palette.contourCarte.asBorderSide(),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: <Widget>[
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      TextSpan(
                        text: t.vitrine.resumeChoix,
                        style: textes.titleSmall,
                      ),
                      TextSpan(
                        text:
                            ' · ${t.vitrine.resumePremier(creneau: '${joursDeCarte(c.creneaux)} ${heuresDeCarte(c.creneaux)}')}',
                        style: textes.bodyMedium,
                      ),
                    ],
                  ),
                ),
                _BoutonPlein(
                  libelle: t.vitrine.envoyerChoix,
                  onPress: () => _envoyer(c),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Envoie le choix. Si quelque chose manque (la photo, un paiement), la
  /// phrase le dit et AUCUN appel ne part : le serveur refuserait.
  void _envoyer(CarteVitrine c) {
    final PrerequisVitrine? manque = ref
        .read(vitrineProvider(_cleLecture))
        .value
        ?.sujet
        .prerequis
        .firstOrNull;
    if (manque != null) {
      setState(() => _refus = _phrasePrerequis(manque).$1);
      return;
    }
    unawaited(_choisir(c.jeton));
  }

  (String, String?, String?) _phrasePrerequis(PrerequisVitrine p) =>
      switch (p) {
        PrerequisVitrine.photoManquante => (
          t.vitrine.prerequisPhotoCarte(dePrenom: deDevant(widget.prenom)),
          t.vitrine.prerequis.photoAction,
          'informations',
        ),
        PrerequisVitrine.familleEnDette => (
          t.vitrine.prerequis.dette,
          t.vitrine.prerequis.detteAction,
          'finances',
        ),
        PrerequisVitrine.ficheACompleter => (
          t.vitrine.prerequis.fiche(prenom: widget.prenom),
          t.vitrine.prerequis.ficheAction,
          'informations',
        ),
        PrerequisVitrine.compteNonValide => (
          t.vitrine.prerequis.compte,
          null,
          null,
        ),
        PrerequisVitrine.dossierAVerifier => (
          t.vitrine.prerequis.dossier,
          null,
          null,
        ),
        PrerequisVitrine.pasEncoreAccepte => (
          t.vitrine.prerequis.nonAccepte(prenom: widget.prenom),
          null,
          null,
        ),
        PrerequisVitrine.dejaEnClasse => (
          t.vitrine.prerequis.dejaClasse(prenom: widget.prenom),
          t.vitrine.retourAccueil,
          'accueil',
        ),
        PrerequisVitrine.fuseauInconnu => (
          t.vitrine.prerequis.fuseau,
          null,
          null,
        ),
        PrerequisVitrine.autre => (t.vitrine.prerequis.autre, null, null),
      };
}

/// Le corps : l'une des phases, ou l'un des modes de l'ecran.
class _Corps extends ConsumerWidget {
  const _Corps({
    required this.page,
    required this.etat,
    required this.horsLigne,
  });

  final PageVitrine page;
  final _ChoisirClassePageState etat;
  final bool horsLigne;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final List<LangueCours> lues =
        ref.watch(languesCoursProvider).value ?? const <LangueCours>[];
    final String? langue = nomLangueVitrine(etat.widget.langue, lues);

    // Une demande vivante : « Vos choix », conduit par le suivi du serveur.
    final SuiviAttente? suivi = ref
        .watch(suivisAttenteProvider)
        .value
        ?.where(
          (SuiviAttente s) => s.eleveId == etat.widget.eleveId && !s.close,
        )
        .firstOrNull;
    if (etat._mode == _Mode.envoyee ||
        (suivi != null && !etat._changer && etat._mode == _Mode.cartes)) {
      final CarteVitrine? carte = etat._choisie;
      if (carte == null && suivi == null) {
        // Un creneau personnalise : les heures sont envoyees, rien d'autre a
        // montrer que ce qui va se passer.
        return Semantics(
          liveRegion: true,
          child: Column(
            key: const ValueKey<String>('vitrine-heures-envoyees'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(t.vitrine.envoyeeTitre, style: textes.headlineSmall),
              Ecart.vSm,
              Text(t.vitrine.envoyeeDetail, style: textes.bodyLarge),
              Ecart.vLg,
              ActionPrincipale(
                libelle: t.vitrine.envoyeeAction,
                niveau: NiveauAction.secondaire,
                pleineLargeur: false,
                onPress: () => _aller(context, 'accueil'),
              ),
            ],
          ),
        );
      }
      if (carte != null || suivi != null) {
        return VosChoixVitrine(
          suivi: suivi,
          carte: suivi != null && suivi.creneau != null
              ? carteDeSuivi(suivi)
              : carte!,
          quand: suivi?.premierCours == null
              ? null
              : MaterialLocalizations.of(context)
                    .formatFullDate(suivi!.premierCours!),
          onChanger: () => etat.maj(() {
            etat._changer = true;
            etat._mode = _Mode.cartes;
            etat._phase = _Phase.cartes;
          }),
        );
      }
    }

    // La premiere question : le serveur ne connait aucun voeu de cet eleve.
    final bool questionInitiale =
        page.sujet.modeVoeu == ModeVoeuVitrine.inconnu && !etat._voeuDonne;
    if (etat._mode == _Mode.voeu || questionInitiale) {
      return _EditeurVoeu(
        cle: const ValueKey<String>('vitrine-voeu'),
        titre: t.vitrine.voeuQuestion,
        contexte: t.vitrine.voeuContexte,
        libelleAction: t.vitrine.voeuAppliquer,
        initial: page.sujet.voeu,
        onValider: etat._appliquerVoeu,
      );
    }
    final List<CarteVitrine> cartes = <CarteVitrine>[
      ...page.cartes,
      ...etat._suite,
    ];
    if (etat._mode == _Mode.personnalise || cartes.isEmpty) {
      final bool aucune = cartes.isEmpty;
      return _EditeurVoeu(
        cle: const ValueKey<String>('vitrine-perso'),
        titre: aucune ? t.vitrine.aucuneTitre : t.vitrine.persoTitre,
        contexte: aucune ? t.vitrine.aucuneDetail : t.vitrine.persoContexte,
        libelleAction: t.vitrine.persoEnvoyer,
        initial: const <CreneauVoeu>[],
        message:
            etat._refus ?? (etat._erreurEnvoi ? t.vitrine.erreurEnvoi : null),
        onValider: (List<CreneauVoeu> c) => unawaited(
          etat._choisir(
            carteCreneauPersonnalise,
            voeu: VoeuVitrine(creneaux: c, fuseau: etat.widget.fuseau),
          ),
        ),
      );
    }

    if (etat._phase == _Phase.accueil) {
      return AccueilVitrine(
        prenom: page.sujet.prenom,
        langue: langue,
        tranche: etat.widget.tranche,
        onTrouver: () => etat.maj(() => etat._phase = _Phase.recherche),
      );
    }
    if (etat._phase == _Phase.recherche) {
      return RechercheVitrine(
        prenom: page.sujet.prenom,
        langue: langue,
        cartes: cartes,
        enseignants: _plusGrandNombre(cartes),
        onTermine: () => etat.maj(() => etat._phase = _Phase.cartes),
      );
    }

    final String? curseurSuivant = etat._curseurPris
        ? etat._curseur
        : page.curseurSuivant;
    final PrerequisVitrine? premier = page.sujet.prerequis.firstOrNull;
    final (String, String?, String?)? prerequis = premier == null
        ? null
        : etat._phrasePrerequis(premier);
    final bool peutChoisir = !horsLigne && !etat._envoi;
    // « Garcons de 10 a 13 ans, en peul · heures de Conakry » : le public
    // vient du serveur (`cote`), la ville du fuseau de la famille. Aucune
    // seconde langue n'est inventee.
    final String? public = phrasePublic(cartes.first.cote);
    final String? tranche = etat.widget.tranche;
    final String premiere = public == null
        ? (tranche ?? '')
        : tranche == null
        ? public
        : t.vitrine.publicDe(public: public, tranche: tranche);
    final String? enLangue = langue == null
        ? null
        : t.vitrine.enLangue(langue: langue);
    final List<String> sousTitre = <String>[
      if (premiere.isNotEmpty) premiere,
      if (enLangue != null)
        premiere.isEmpty
            ? enLangue
            : '${enLangue[0].toLowerCase()}${enLangue.substring(1)}',
    ];
    final String ligneSousTitre = <String>[
      sousTitre.join(', '),
      t.vitrine.heuresDe(
        deVille: deDevant(villeDuFuseauLibelle(etat.widget.fuseau)),
      ),
    ].where((String x) => x.isNotEmpty).join(' · ');
    final int n = cartes.length;

    return Column(
      key: const ValueKey<String>('vitrine-contenu'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            t.vitrine.resultatsTitre(prenom: page.sujet.prenom),
            style: textes.headlineSmall,
          ),
        ),
        Text(ligneSousTitre, style: textes.bodyMedium),
        Ecart.vMd,
        if (prerequis != null) ...<Widget>[
          _Prerequis(
            texte: prerequis.$1,
            action: prerequis.$2,
            onAction: prerequis.$3 == null
                ? null
                : () => _aller(context, prerequis.$3!),
          ),
          Ecart.vLg,
        ],
        if (etat._refus != null) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              etat._refus!,
              key: const ValueKey<String>('vitrine-refus'),
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vLg,
        ],
        if (etat._erreurEnvoi) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              t.vitrine.erreurEnvoi,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vLg,
        ],
        if (horsLigne) ...<Widget>[
          Text(
            t.vitrine.attenteReseau,
            key: const ValueKey<String>('vitrine-attente-reseau'),
            style: textes.bodyMedium,
          ),
          Ecart.vLg,
        ],
        _Grille(
          cartes: cartes,
          choisie: etat._choisie?.jeton,
          ouvert: etat._ouvert,
          peutChoisir: peutChoisir,
          onBasculer: (CarteVitrine c) => etat.maj(
            () => etat._ouvert = etat._ouvert == c.jeton ? null : c.jeton,
          ),
          onChoisir: (CarteVitrine c) => etat.maj(() {
            etat._choisie = c;
            etat._refus = null;
          }),
          onRetirer: () => etat.maj(() => etat._choisie = null),
          // La carte conseillee arrive en derniere, avec une lumiere douce ;
          // l'ordre de la grille reste celui du serveur.
          rangMonte: (CarteVitrine c, int i) => c.conseillee ? n : i,
        ),
        if (curseurSuivant != null) ...<Widget>[
          Ecart.vLg,
          LienFleche(
            libelle: t.vitrine.voirPlus,
            alignerEnDebut: true,
            onPress: () => unawaited(etat._voirPlus(curseurSuivant)),
          ),
        ],
        if (premier != PrerequisVitrine.dejaEnClasse) ...<Widget>[
          Ecart.vSm,
          ActionPrincipale(
            key: const ValueKey<String>('vitrine-aucun'),
            libelle: t.vitrine.aucunNeConvient,
            niveau: NiveauAction.tertiaire,
            pleineLargeur: false,
            onPress: () => etat._aller(_Mode.personnalise),
          ),
        ],
        Ecart.vSm,
        ActionPrincipale(
          libelle: t.vitrine.voeuChanger,
          niveau: NiveauAction.tertiaire,
          pleineLargeur: false,
          onPress: () => etat._aller(_Mode.voeu),
        ),
        Ecart.vLg,
      ],
    );
  }

  void _aller(BuildContext context, String cible) {
    final GoRouter routeur = GoRouter.of(context);
    routeur.go(
      cible == 'accueil'
          ? Routes.tuteurAccueil
          : Routes.ficheEleveSousPage(etat.widget.eleveId, cible),
    );
  }
}

/// Ce qui manque : le bandeau doux de la maquette, dit une fois, en tete.
class _Prerequis extends StatelessWidget {
  const _Prerequis({required this.texte, this.action, this.onAction});

  final String texte;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return DecoratedBox(
      key: const ValueKey<String>('vitrine-prerequis'),
      decoration: palette.washWarning.decoration(
        borderRadius: AppRadius.arrondiMd,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  texte,
                  style: palette.washWarning.applyTo(textes.bodyMedium!),
                ),
              ),
            ),
            if (action != null && onAction != null)
              ActionPrincipale(
                libelle: action!,
                niveau: NiveauAction.secondaire,
                pleineLargeur: false,
                onPress: onAction,
              ),
          ],
        ),
      ),
    );
  }
}

/// Les cartes, en grille : une colonne au telephone, deux des 600 points,
/// jamais une colonne de telephone etiree. L'ordre est celui du serveur.
class _Grille extends StatelessWidget {
  const _Grille({
    required this.cartes,
    required this.choisie,
    required this.ouvert,
    required this.peutChoisir,
    required this.onBasculer,
    required this.onChoisir,
    required this.onRetirer,
    required this.rangMonte,
  });

  final List<CarteVitrine> cartes;
  final String? choisie;
  final String? ouvert;
  final bool peutChoisir;
  final void Function(CarteVitrine carte) onBasculer;
  final void Function(CarteVitrine carte) onChoisir;
  final VoidCallback onRetirer;
  final int Function(CarteVitrine carte, int index) rangMonte;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final int colonnes = c.maxWidth < 600 ? 1 : 2;
      const double ecart = AppSpacing.lg;
      final double largeur = (c.maxWidth - ecart * (colonnes - 1)) / colonnes;
      return Wrap(
        spacing: ecart,
        runSpacing: ecart,
        children: <Widget>[
          for (int i = 0; i < cartes.length; i++)
            SizedBox(
              key: ValueKey<String>('place-${cartes[i].jeton}'),
              width: ouvert == cartes[i].jeton ? c.maxWidth : largeur,
              child: MonteVitrine(
                key: ValueKey<String>('monte-${cartes[i].jeton}'),
                delai:
                    AppMouvement.vitrineEchelonCarte * rangMonte(cartes[i], i),
                child: CarteVitrineVue(
                  key: ValueKey<String>('carte-${cartes[i].jeton}'),
                  carte: cartes[i],
                  ouvert: ouvert == cartes[i].jeton,
                  rang: choisie == cartes[i].jeton ? 0 : null,
                  onBasculer: () => onBasculer(cartes[i]),
                  onChoisir: peutChoisir && choisie != cartes[i].jeton
                      ? () => onChoisir(cartes[i])
                      : null,
                  onRetirer: choisie == cartes[i].jeton ? onRetirer : null,
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// L'editeur « jours et heure » : la question initiale, le changement de voeu
/// et le creneau personnalise. Jours et heure sont obligatoires.
class _EditeurVoeu extends StatefulWidget {
  const _EditeurVoeu({
    required this.cle,
    required this.titre,
    required this.contexte,
    required this.libelleAction,
    required this.initial,
    required this.onValider,
    this.message,
  });

  final Key cle;
  final String titre;
  final String contexte;
  final String libelleAction;
  final List<CreneauVoeu> initial;
  final String? message;
  final void Function(List<CreneauVoeu> creneaux) onValider;

  @override
  State<_EditeurVoeu> createState() => _EditeurVoeuState();
}

class _EditeurVoeuState extends State<_EditeurVoeu> {
  late Set<String> _jours = <String>{
    for (final CreneauVoeu c in widget.initial) '${c.jour}',
  };
  late String? _heure = widget.initial.isEmpty
      ? null
      : '${widget.initial.first.heure}';
  bool _manque = false;

  void _valider() {
    final String? heure = _heure;
    if (_jours.isEmpty || heure == null) {
      setState(() => _manque = true);
      return;
    }
    final int h = int.parse(heure);
    final List<int> jours = _jours.map(int.parse).toList()..sort();
    widget.onValider(<CreneauVoeu>[
      for (final int j in jours) CreneauVoeu(jour: j, heure: h),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final String? message = _manque ? t.vitrine.voeuManque : widget.message;
    return ConstrainedBox(
      key: widget.cle,
      constraints: const BoxConstraints(maxWidth: AppPage.largeurFormulaire),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(widget.titre, style: textes.titleLarge),
          ),
          Ecart.vSm,
          Text(widget.contexte, style: textes.bodyMedium),
          Ecart.vXl,
          Text(t.vitrine.jours, style: textes.titleMedium),
          Ecart.vSm,
          ChoiceCardGroup(
            selectionMultiple: true,
            autoriserSaisieLibre: false,
            compacte: true,
            valeurInitiale: ReponseChoix(valeurs: Set<String>.of(_jours)),
            options: <OptionChoix>[
              for (int j = 1; j <= 7; j++)
                OptionChoix(valeur: '$j', libelle: libelleJourVitrine(j)),
            ],
            onChange: (ReponseChoix r) => setState(() {
              _jours = Set<String>.of(r.valeurs);
              _manque = false;
            }),
          ),
          Ecart.vXl,
          Text(t.vitrine.heure, style: textes.titleMedium),
          Ecart.vSm,
          ChoiceCardGroup(
            autoriserSaisieLibre: false,
            compacte: true,
            valeurInitiale: _heure == null
                ? null
                : ReponseChoix(valeurs: <String>{_heure!}),
            options: <OptionChoix>[
              for (int h = 6; h <= 22; h++)
                OptionChoix(valeur: '$h', libelle: libelleHeureVitrine(h)),
            ],
            onChange: (ReponseChoix r) => setState(() {
              _heure = r.valeurs.firstOrNull;
              _manque = false;
            }),
          ),
          Ecart.vXl,
          if (message != null) ...<Widget>[
            Semantics(
              liveRegion: true,
              child: Text(
                message,
                style: palette.inkAlert.applyTo(
                  textes.bodyMedium ?? const TextStyle(),
                ),
              ),
            ),
            Ecart.vMd,
          ],
          _BoutonPlein(libelle: widget.libelleAction, onPress: _valider),
        ],
      ),
    );
  }
}

/// Le seul bouton plein de l'ecran (K-56), pose en bas de la confirmation ou de
/// l'editeur : jamais les deux a la fois.
class _BoutonPlein extends StatelessWidget {
  const _BoutonPlein({required this.libelle, required this.onPress});

  final String libelle;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) => ActionPrincipale(
    libelle: libelle,
    affirmee: true,
    fleche: true,
    pleineLargeur: false,
    onPress: onPress,
  );
}

/// Le plus grand nombre d'enseignants que le serveur rend pour les cartes, dit
/// en une phrase ; `null` (aucune ligne) s'il n'en rend aucun.
String? _plusGrandNombre(List<CarteVitrine> cartes) {
  int max = 0;
  for (final CarteVitrine c in cartes) {
    final int n = c.nbEnseignants ?? 0;
    if (n > max) max = n;
  }
  if (max <= 0) return null;
  return max >= 21
      ? t.vitrine.etapePlusDe20
      : t.vitrine.etapeEnseignantsSous(n: max);
}
