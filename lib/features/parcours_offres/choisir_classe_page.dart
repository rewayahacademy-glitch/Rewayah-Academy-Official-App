// VT-F (30/11/2026) : « Choisir la classe », l'ecran de la vitrine cote famille.
//
// Il REMPLACE la liste des offres du parcours (`_Question.offres`) et la carte
// d'horaire de l'Accueil. Ce qu'il montre vient du serveur et de lui seul :
// l'ordre des cartes, leur etat, leurs raisons (`vitrine_pour_eleve`, VT-S1).
// Ce fichier ne trie, ne filtre et ne calcule rien. Le choix ecrit une demande
// (`choisir_carte_vitrine`) : la direction place ensuite ; l'ecran ne promet
// jamais une place.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/attente_classe/modele_attente.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/offres/port_vitrine.dart';
import '../../core/offres/service_offres.dart';
import '../../core/offres/vitrine.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import 'libelles_vitrine.dart';

/// Ce que l'ecran est en train de faire.
enum _Mode { cartes, voeu, personnalise, envoyee }

/// L'ecran « Choisir la classe » d'un apprenant.
class ChoisirClassePage extends ConsumerStatefulWidget {
  /// Cree l'ecran de [eleveId]. [fuseau] est celui que la famille a confirme ;
  /// [prenom] sert au contexte avant la lecture ; [onRetour] ramene au pas
  /// precedent du parcours.
  const ChoisirClassePage({
    required this.eleveId,
    required this.fuseau,
    required this.prenom,
    required this.onRetour,
    this.onChoisi,
    super.key,
  });

  /// L'apprenant.
  final String eleveId;

  /// Le fuseau d'affichage confirme.
  final String fuseau;

  /// Le prenom de l'apprenant.
  final String prenom;

  /// Le retour.
  final VoidCallback onRetour;

  /// Appele quand une demande est envoyee (le parcours oublie son brouillon).
  final VoidCallback? onChoisi;

  @override
  ConsumerState<ChoisirClassePage> createState() => _ChoisirClassePageState();
}

class _ChoisirClassePageState extends ConsumerState<ChoisirClassePage> {
  _Mode _mode = _Mode.cartes;
  VoeuVitrine? _voeu;
  bool _voeuDonne = false;
  bool _envoi = false;
  String? _refus;
  bool _erreurEnvoi = false;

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
        setState(() => _mode = _Mode.envoyee);
      } else {
        final RefusChoixVitrine refus = choix.refus!;
        setState(() {
          _refus = phraseRefus(refus, widget.prenom);
          if (refus == RefusChoixVitrine.cartePerimee ||
              refus == RefusChoixVitrine.placePrise ||
              refus == RefusChoixVitrine.autre) {
            _mode = _Mode.cartes;
          }
        });
        if (refus == RefusChoixVitrine.cartePerimee ||
            refus == RefusChoixVitrine.placePrise ||
            refus == RefusChoixVitrine.autre) {
          _relire();
        }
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
    _suite.clear();
    _curseur = null;
    _curseurPris = false;
  });

  @override
  Widget build(BuildContext context) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    return PageShell(
      titre: t.vitrine.titre,
      sousTitre: t.vitrine.contexte(prenom: widget.prenom),
      onRetour: _mode == _Mode.cartes || _mode == _Mode.envoyee
          ? widget.onRetour
          : () => setState(() => _mode = _Mode.cartes),
      child: Align(
        alignment: AlignmentDirectional.topStart,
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
    );
  }
}

/// Le corps : l'un des quatre modes de l'ecran.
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

    if (etat._mode == _Mode.envoyee) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppPage.largeurFormulaire),
        child: Semantics(
          liveRegion: true,
          child: Column(
            key: const ValueKey<String>('vitrine-envoyee'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(t.vitrine.envoyeeTitre, style: textes.titleLarge),
              Ecart.vSm,
              Text(t.vitrine.envoyeeDetail, style: textes.bodyLarge),
              Ecart.vXl,
              _BoutonPlein(
                libelle: t.vitrine.envoyeeAction,
                onPress: () => GoRouter.of(context).go(Routes.tuteurAccueil),
              ),
            ],
          ),
        ),
      );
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
    if (etat._mode == _Mode.personnalise) {
      return _EditeurVoeu(
        cle: const ValueKey<String>('vitrine-perso'),
        titre: t.vitrine.persoTitre,
        contexte: t.vitrine.persoContexte,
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

    final List<CarteVitrine> cartes = <CarteVitrine>[
      ...page.cartes,
      ...etat._suite,
    ];
    final String? curseurSuivant = etat._curseurPris
        ? etat._curseur
        : page.curseurSuivant;
    final PrerequisVitrine? premier = page.sujet.prerequis.firstOrNull;
    final (String, String?, VoidCallback?)? prerequis = premier == null
        ? null
        : _phrasePrerequis(context, premier, page.sujet.prenom);
    final bool peutChoisir = premier == null && !horsLigne && !etat._envoi;
    final String? libelleCarte = switch (premier) {
      PrerequisVitrine.photoManquante => t.vitrine.prerequis.photoAction,
      PrerequisVitrine.familleEnDette => t.vitrine.prerequis.detteAction,
      PrerequisVitrine.ficheACompleter => t.vitrine.prerequis.ficheAction,
      _ => null,
    };

    return Column(
      key: const ValueKey<String>('vitrine-contenu'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Ce qui manque, dit une fois, en tete, avec son geste.
        if (prerequis != null) ...<Widget>[
          AppCard(
            key: const ValueKey<String>('vitrine-prerequis'),
            contourFort: true,
            largeurMax: AppPage.largeurFormulaire,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Semantics(
                  liveRegion: true,
                  child: Text(prerequis.$1, style: textes.bodyLarge),
                ),
                if (prerequis.$2 != null && prerequis.$3 != null) ...<Widget>[
                  Ecart.vSm,
                  LienFleche(
                    libelle: prerequis.$2!,
                    onPress: prerequis.$3!,
                    alignerEnDebut: true,
                  ),
                ],
              ],
            ),
          ),
          Ecart.vLg,
        ],
        if (etat._refus != null && etat._mode == _Mode.cartes) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              etat._refus!,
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
        // Les jours et l'heure que le serveur connait, et le geste pour les
        // changer (un voeu simule : rien n'est ecrit).
        if (page.sujet.voeu.isNotEmpty) ...<Widget>[
          Text(
            '${t.vitrine.voeuRappel} : ${_resumeVoeu(page.sujet.voeu)}',
            style: textes.bodyMedium,
          ),
        ],
        LienFleche(
          libelle: t.vitrine.voeuChanger,
          alignerEnDebut: true,
          onPress: () => etat._aller(_Mode.voeu),
        ),
        Ecart.vLg,
        if (horsLigne && cartes.isNotEmpty) ...<Widget>[
          Text(
            t.vitrine.attenteReseau,
            key: const ValueKey<String>('vitrine-attente-reseau'),
            style: textes.bodyMedium,
          ),
          Ecart.vLg,
        ],
        if (cartes.isEmpty)
          EmptyState(
            key: const ValueKey<String>('vitrine-vide'),
            message: t.vitrine.videTitre,
            invitation: t.vitrine.videDetail(prenom: page.sujet.prenom),
            icone: AppIcons.creneaux,
            registre: RegistreVide.subi,
          )
        else
          _Grille(
            cartes: cartes,
            peutChoisir: peutChoisir,
            libelleSansChoix: libelleCarte,
            onSansChoix: prerequis?.$3,
            onChoisir: (CarteVitrine c) => unawaited(etat._choisir(c.jeton)),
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
          LienFleche(
            key: const ValueKey<String>('vitrine-aucun'),
            libelle: t.vitrine.aucunNeConvient,
            alignerEnDebut: true,
            onPress: () => etat._aller(_Mode.personnalise),
          ),
        ],
      ],
    );
  }

  String _resumeVoeu(List<CreneauVoeu> voeu) {
    final Set<int> jours = <int>{for (final CreneauVoeu c in voeu) c.jour};
    final Set<int> heures = <int>{for (final CreneauVoeu c in voeu) c.heure};
    final List<int> j = jours.toList()..sort();
    final List<int> h = heures.toList()..sort();
    return '${j.map(libelleJourVitrine).join(', ')} '
        '${h.map(libelleHeureVitrine).join(' / ')}';
  }

  /// La phrase du premier prerequis, son geste et sa destination. Aucun appel
  /// serveur : les gestes sont des liens vers la fiche ou les paiements.
  (String, String?, VoidCallback?) _phrasePrerequis(
    BuildContext context,
    PrerequisVitrine p,
    String prenom,
  ) {
    void aller(String segment) =>
        GoRouter.of(context)
            .go(Routes.ficheEleveSousPage(etat.widget.eleveId, segment));
    return switch (p) {
      PrerequisVitrine.photoManquante => (
        t.vitrine.prerequis.photo(prenom: prenom),
        t.vitrine.prerequis.photoAction,
        () => aller('informations'),
      ),
      PrerequisVitrine.familleEnDette => (
        t.vitrine.prerequis.dette,
        t.vitrine.prerequis.detteAction,
        () => aller('finances'),
      ),
      PrerequisVitrine.ficheACompleter => (
        t.vitrine.prerequis.fiche(prenom: prenom),
        t.vitrine.prerequis.ficheAction,
        () => aller('informations'),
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
        t.vitrine.prerequis.nonAccepte(prenom: prenom),
        null,
        null,
      ),
      PrerequisVitrine.dejaEnClasse => (
        t.vitrine.prerequis.dejaClasse(prenom: prenom),
        t.vitrine.retourAccueil,
        () => GoRouter.of(context).go(Routes.tuteurAccueil),
      ),
      PrerequisVitrine.fuseauInconnu => (
        t.vitrine.prerequis.fuseau,
        null,
        null,
      ),
      PrerequisVitrine.autre => (t.vitrine.prerequis.autre, null, null),
    };
  }
}

/// Les cartes, en grille : une colonne sous 600, deux jusqu'a 960, trois audela.
/// Jamais une colonne de telephone etiree sur ordinateur. L'ordre est celui du
/// serveur.
class _Grille extends StatelessWidget {
  const _Grille({
    required this.cartes,
    required this.peutChoisir,
    required this.onChoisir,
    this.libelleSansChoix,
    this.onSansChoix,
  });

  final List<CarteVitrine> cartes;
  final bool peutChoisir;
  final void Function(CarteVitrine carte) onChoisir;

  /// Le geste du prerequis, repris sur la carte quand le choix est impossible
  /// (la photo : meme libelle, meme destination, aucun appel serveur).
  final String? libelleSansChoix;
  final VoidCallback? onSansChoix;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final double largeur = c.maxWidth;
      final int colonnes = largeur < 600 ? 1 : (largeur < 960 ? 2 : 3);
      const double ecart = AppSpacing.lg;
      final double carte = (largeur - ecart * (colonnes - 1)) / colonnes;
      return Wrap(
        spacing: ecart,
        runSpacing: ecart,
        children: <Widget>[
          for (final CarteVitrine k in cartes)
            SizedBox(
              width: carte,
              child: _CarteCreneau(
                carte: k,
                peutChoisir: peutChoisir,
                libelleSansChoix: libelleSansChoix,
                onSansChoix: onSansChoix,
                onChoisir: () => onChoisir(k),
              ),
            ),
        ],
      );
    },
  );
}

/// Un creneau : jamais un chiffre, jamais un nom, jamais une classe.
class _CarteCreneau extends ConsumerWidget {
  const _CarteCreneau({
    required this.carte,
    required this.peutChoisir,
    required this.onChoisir,
    this.libelleSansChoix,
    this.onSansChoix,
  });

  final CarteVitrine carte;
  final bool peutChoisir;
  final VoidCallback onChoisir;
  final String? libelleSansChoix;
  final VoidCallback? onSansChoix;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final List<LangueCours> langues =
        ref.watch(languesCoursProvider).value ?? const <LangueCours>[];
    final String? nomLangue = carte.langue == null
        ? null
        : (langues
                  .where((LangueCours l) => l.code == carte.langue)
                  .firstOrNull
                  ?.nom ??
              carte.langue);
    final String? cote = phraseCote(carte.cote);
    final String? duree = carte.creneaux.firstOrNull?.duree == null
        ? null
        : t.vitrine.duree(duree: carte.creneaux.first.duree!);
    final bool saison = carte.creneaux.any(
      (CreneauVitrine c) => c.varieSelonSaison,
    );
    final List<String> raisons = <String>[
      for (final RaisonVitrine r in carte.raisons) ?phraseRaison(r),
    ];
    final String ligneClasse = <String>[
      ?cote,
      if (nomLangue != null) t.vitrine.langue(langue: nomLangue),
    ].join(' · ');
    final String? titre =
        carte.etat == EtatCarteVitrine.place && carte.titrePublic != null
        ? t.vitrine.avecEnseignant(titre: titrePublicEcrit(carte.titrePublic!))
        : null;

    return AppCard(
      key: ValueKey<String>('carte-${carte.jeton}'),
      selectionnee: carte.conseillee,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (carte.conseillee) ...<Widget>[
            Text(
              t.vitrine.conseillee,
              style: palette.inkAccent.applyTo(
                textes.labelLarge ?? const TextStyle(),
              ),
            ),
            Ecart.vXs,
          ],
          Text(phraseEtat(carte.etat), style: textes.titleMedium),
          Ecart.vSm,
          Text(joursDeCarte(carte.creneaux), style: textes.titleSmall),
          Text(
            '${t.vitrine.heureChezVous} : ${heuresDeCarte(carte.creneaux)}',
            style: textes.bodyMedium,
          ),
          if (duree != null) Text(duree, style: textes.bodySmall),
          if (saison) Text(t.vitrine.saison, style: textes.bodySmall),
          if (ligneClasse.isNotEmpty) ...<Widget>[
            Ecart.vSm,
            Text(ligneClasse, style: textes.bodyMedium),
          ],
          if (titre != null) Text(titre, style: textes.bodyMedium),
          if (raisons.isNotEmpty) ...<Widget>[
            Ecart.vSm,
            for (final String r in raisons) Text(r, style: textes.bodySmall),
          ],
          if (peutChoisir) ...<Widget>[
            Ecart.vLg,
            // K-56 : jamais un bouton plein dans une liste.
            ActionPrincipale(
              libelle: t.vitrine.choisir,
              niveau: NiveauAction.secondaire,
              onPress: onChoisir,
            ),
          ] else if (libelleSansChoix != null &&
              onSansChoix != null) ...<Widget>[
            Ecart.vLg,
            ActionPrincipale(
              libelle: libelleSansChoix!,
              niveau: NiveauAction.secondaire,
              onPress: onSansChoix,
            ),
          ],
        ],
      ),
    );
  }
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
          Text(widget.titre, style: textes.titleLarge),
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
    pleineLargeur: false,
    onPress: onPress,
  );
}
