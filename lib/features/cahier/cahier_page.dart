import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/controle/service_controle.dart' show graceApresFin;
import '../../core/coran/service_coran.dart' show PositionLecture;
import '../../core/enseignant/cta_seance.dart';
import '../../core/enseignant/depot_cahiers.dart';
import '../../core/enseignant/modeles_enseignant.dart';
import '../../core/enseignant/service_enseignant.dart';
import '../../core/formulaires/motifs_proposes.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/page_curseur.dart' show pagesGardeesProvider;
import '../../core/i18n/dates_appareil.dart' show jourDansLaPhrase;
import '../../core/i18n/elision.dart';
import '../../core/i18n/isolat_bidi.dart' show enTeteArabe;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/journal_sorties/libelles_sorties.dart';
import '../../core/journal_sorties/port_journal_sorties.dart';
import '../../core/presence/presence_finie.dart';
import '../../core/presence/service_presence.dart'
    show EtatPresence, PresenceParticipant, PresenceTemps;
import '../../core/presence/vue_presence.dart';
import '../../core/router/billet_salle.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/suivi/texte_programme.dart';
import '../../core/tc_coran/moteur_mushaf.dart' show souratesCoranProvider;
import '../../core/tc_coran/port_corpus_coran.dart' show SourateVM;
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/tc_horloge/port_horloge_seance.dart'
    show depassementClasseProvider;
import '../../core/tc_parcours/libelles_parcours.dart' show avecDeuxPoints;
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/version/garde_saisie.dart';
import '../../core/video/pre_vol.dart' show seuilOuvertureSalle;
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_presence.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/point_rappel.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/zone_saisie.dart';
import '../fiche_groupe/etape_eleve.dart';
import '../fiche_groupe/preparation_seance.dart'
    show ProjectionEleve, projectionElevesProvider, projectionsServeurProvider;
import '../fiche_groupe/retrait_sourate.dart';
import '../fiche_groupe/sourates_classe.dart';
import '../foyer/photo_eleve.dart';
import '../presence_correction/presence_correction.dart';
import '../presence_correction/presence_correction_page.dart';
import '../salle/page_classe.dart';
import '../salle/position_reprise.dart';
import '../suivi_foyer/filtres_historique.dart'
    show StatutHistorique, libellePresenceFinie, statutPresenceFinie;
import 'emplacement_evaluation.dart';
import 'makharij.dart';
import 'selecteur_reprise.dart';
import 'vue_cahier.dart';

/// **L'ecran de sortie de seance, et le seul.** On y arrive en quittant la
/// salle, jamais depuis la barre de navigation (planche 4, R5).
///
/// **Moins de 45 secondes.** L'ecran est prerempli par `brouillon_cahier()` :
/// presence deduite, duree calculee par la base, position de lecture. Tout vaut
/// « Continuer » par defaut, et l'enseignant ne touche qu'aux exceptions.
/// L'enseignant juge, la machine ne juge jamais (K-45, point 4).
///
/// **Ordre de la planche 4** : resume et pastilles de statut, eleves (et leur
/// devoir), position de reprise, phrase d'integrite, « Valider le cahier ». Sur
/// bureau, deux colonnes : le resume et les eleves sans exception, puis les
/// exceptions et la reprise.
///
/// **Le cahier reste corrigeable apres validation** (K-45, point 5) :
/// l'enseignant ne voit que « Corrige le ... », l'historique est reserve a
/// l'academie.
class CahierPage extends ConsumerWidget {
  /// Cree le cahier d'une seance.
  const CahierPage({required this.seanceId, super.key});

  /// La seance dont on rend le cahier.
  final String seanceId;

  /// Le lien « Retourner dans la salle » (D10).
  static const Key retourSalleKey = ValueKey<String>('cahier-retour-salle');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(monHorlogeProvider);
    final AsyncValue<BrouillonCahier?> lecture = ref.watch(
      brouillonCahierProvider(seanceId),
    );

    // Doc 04 §20.8 : un cahier valide hors ligne se lit « En attente
    // d'envoi » ; il ne rouvre pas le formulaire (question §33 n. 14).
    final bool enFile =
        ref.watch(cahiersEnFileProvider).value?.contains(seanceId) ?? false;

    // La Classe se lit dans la seance ou dans la ligne « A terminer » ; pour une
    // seance plus ancienne que la premiere page, par le groupe de son brouillon.
    // Sinon, le titre generique reste.
    SeanceEnseignant? seance;
    for (final SeanceEnseignant s
        in ref.watch(seancesEnseignantProvider).value ??
            const <SeanceEnseignant>[]) {
      if (s.id == seanceId) seance = s;
    }
    final LigneATerminer? ligne = ref
        .watch(aTerminerProvider(null))
        .value
        ?.lignes
        .where((LigneATerminer l) => l.seanceId == seanceId)
        .firstOrNull;
    final String? groupeId = lecture.value?.groupeId;
    final String? classe =
        seance?.groupeLibelle ??
        ligne?.classe ??
        (ref.watch(groupesEnseignantProvider).value ??
                const <GroupeEnseignant>[])
            .where((GroupeEnseignant g) => g.id == groupeId)
            .firstOrNull
            ?.libelle;

    // Tant que la salle de cette seance est ouverte (meme calcul que la carte
    // de la Journee, sans la base locale), l'enseignant sorti y retourne d'ici.
    final SeanceEnseignant? ouverte = seance;
    final bool salleOuverte =
        ouverte != null &&
        ctaDeSeance(
              ouverte,
              DateTime.now(),
              fenetreAcces: seuilOuvertureSalle,
              graceApresFin: graceApresFin,
              graceDe: (String? g) => ref.watch(depassementClasseProvider(g)),
            ).etat ==
            EtatCtaSeance.rejoindre;

    final Map<String, PresenceParticipant> mesures =
        // Lue seulement apres la fin : rien de garde d'une lecture trop tot.
        VueCahier.seanceFinie(lecture.value, DateTime.now())
        ? ref.watch(presencesFiniesProvider(seanceId)).value ??
              const <String, PresenceParticipant>{}
        : const <String, PresenceParticipant>{};

    return _Cahier(
      retourSalle: salleOuverte
          ? () => GoRouter.of(context).go(
              Routes.salle,
              extra: BilletSalle(
                sessionId: seanceId,
                emisA: DateTime.now(),
                groupeId: ouverte.groupeId,
                retour: retourDuCahier(GoRouter.of(context)),
              ),
            )
          : null,
      seanceId: seanceId,
      mesures: mesures,
      vue: VueCahier.depuis(
        lecture: lecture,
        mesures: mesures,
        seanceConnue: seance != null || ligne != null || enFile,
      ),
      enFile: enFile,
      classe: classe == null || classe.isEmpty ? null : classe,
      debut: seance?.debut ?? ligne?.debut,
    );
  }
}

/// Le retour porte par l'adresse du cahier (`?retour=`), s'il est permis.
String? retourDuCahier(GoRouter routeur) => cheminRetourValide(
  routeur.routeInformationProvider.value.uri.queryParameters['retour'],
);

/// Le corps du cahier, qui porte les decisions en cours de saisie.
///
/// Une entree absente de la carte **est** la decision par defaut,
/// « Continuer » : le chemin nominal ne construit aucun objet.
class _Cahier extends ConsumerStatefulWidget {
  const _Cahier({
    required this.seanceId,
    required this.vue,
    required this.mesures,
    this.enFile = false,
    this.classe,
    this.debut,
    this.retourSalle,
  });

  final String seanceId;

  /// La presence mesuree de chacun, une fois la seance finie.
  final Map<String, PresenceParticipant> mesures;

  /// Retourner dans la salle, tant qu'elle est ouverte ; `null` sinon.
  final VoidCallback? retourSalle;
  final VueCahier vue;

  /// Le nom de la Classe de la seance, s'il est connu.
  final String? classe;

  /// Le debut de la seance, tant que le brouillon ne l'a pas apporte.
  final DateTime? debut;

  /// Vrai quand ce cahier, deja valide, attend le serveur dans la file locale.
  final bool enFile;

  @override
  ConsumerState<_Cahier> createState() => _CahierState();
}

class _CahierState extends ConsumerState<_Cahier> {
  final Map<String, DecisionEleve> _decisions = <String, DecisionEleve>{};
  final TextEditingController _reprise = TextEditingController();
  final FocusNode _focusReprise = FocusNode();
  final GlobalKey _cleReprise = GlobalKey();

  /// La reprise choisie au selecteur. [_reprise] garde la phrase envoyee : elle
  /// est ecrite depuis ce choix, ou tapee quand la liste des sourates est
  /// illisible.
  PositionReprise? _position;

  bool _envoiEnCours = false;
  bool _echecEnvoi = false;
  bool _repriseManquante = false;
  bool _repriseProposee = false;
  bool _enCorrection = false;

  /// Vrai quand l'enseignant corrige la page proposee par la salle (il choisit
  /// alors sourate et verset, comme avant).
  bool _corrigerPage = false;
  DateTime? _corrigeLe;
  SortCahier? _sort;

  /// Revue finale du 04/12/2026 : tant que le cahier est ouvert, aucune
  /// mise a jour ne recharge la page (le cahier non envoye serait perdu).
  late final void Function() _rendreGarde;

  @override
  void initState() {
    super.initState();
    _rendreGarde = GardeSaisie.armer();
    _focusReprise.addListener(_sortieReprise);
  }

  @override
  void dispose() {
    _rendreGarde();
    _focusReprise
      ..removeListener(_sortieReprise)
      ..dispose();
    _reprise.dispose();
    super.dispose();
  }

  /// A la sortie du champ, un message calme si la reprise manque (K-45,
  /// point 2). Jamais pendant la frappe.
  void _sortieReprise() {
    if (_focusReprise.hasFocus) return;
    final bool manquante = _reprise.text.trim().isEmpty;
    if (manquante != _repriseManquante) {
      setState(() => _repriseManquante = manquante);
    }
  }

  /// Preremplit la reprise une seule fois, quand le brouillon arrive : c'est
  /// une proposition que l'enseignant verifie.
  void _proposerReprise(VueCahier vue) {
    if (_repriseProposee) return;
    final BrouillonCahier? brouillon = vue.brouillon;
    if (brouillon == null) return;
    _repriseProposee = true;
    final PositionLecture? position = repriseProposee(brouillon.participants);
    if (position != null && _reprise.text.isEmpty) {
      _position = PositionReprise(
        sourate: position.sourate,
        verset: position.verset,
      );
      _reprise.text = _position!.texte;
    }
  }

  /// Les projections des eleves de la Classe de la seance, pour leur photo
  /// (E5, K-44) ; vides si la seance ne porte pas de Classe.
  Map<String, ProjectionEleve> _projections(VueCahier vue) {
    final String? groupeId = vue.brouillon?.groupeId;
    return groupeId == null
        ? const <String, ProjectionEleve>{}
        : ref.watch(projectionElevesProvider(groupeId));
  }

  @override
  Widget build(BuildContext context) {
    final VueCahier vue = widget.vue;
    final SortCahier? sort =
        _sort ?? (widget.enFile && !_enCorrection ? SortCahier.enFile : null);
    _proposerReprise(vue);
    // Les etapes des eleves se lisent des l'ouverture du cahier, pour que la
    // feuille d'un eleve propose aussitot ses objectifs.
    if (vue.brouillon?.groupeId case final String groupeId) {
      ref.watch(etapesElevesClasseProvider(groupeId));
      // SOURATES : de meme pour les sourates des bases de chaque eleve.
      ref.watch(souratesClasseProvider(groupeId));
      // Et celles que la personne connectee peut retirer.
      ref.watch(souratesRetirablesProvider(groupeId));
    }
    final String? classe = widget.classe;
    final String titre = classe == null
        ? t.enseignant.cahier.titre
        : t.enseignant.journee.cahierLigne(classe: deDevant(classe));
    final DateTime? debut = vue.brouillon?.debut ?? widget.debut;
    final String? sousTitre = debut == null ? null : _seanceDu(debut);
    final VoidCallback? retourSalle = widget.retourSalle;
    final Widget? lienSalle = retourSalle == null
        ? null
        : LienFleche(
            key: CahierPage.retourSalleKey,
            libelle: t.salle.retourner,
            onPress: retourSalle,
            alignerEnDebut: true,
          );

    if (sort != null) {
      return PageShell(
        titre: titre,
        sousTitre: sousTitre,
        onRetour: _retourJournee,
        entete: lienSalle,
        child: _ApresDepot(
          sort: sort,
          corrigeLe: _corrigeLe,
          onCorriger: sort == SortCahier.envoye ? _corriger : null,
          onRetour: _allerALaJournee,
        ),
      );
    }

    if (vue.etat == EtatCahier.introuvable) {
      return PageShell(
        titre: titre,
        onRetour: _retourJournee,
        entete: lienSalle,
        child: EmptyState(
          message: t.enseignant.cahier.introuvable,
          invitation: t.enseignant.cahier.introuvableDetail,
          icone: AppIcons.cahier,
          libelleAction: t.enseignant.cahier.retourJournee,
          onAction: _allerALaJournee,
        ),
      );
    }

    final bool lectureSeule =
        vue.etat == EtatCahier.dejaDepose && !_enCorrection;

    return PageShell(
      titre: titre,
      sousTitre: sousTitre,
      onRetour: _retourJournee,
      entete: lienSalle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Ce qu'est le cahier de transmission, et qu'il est obligatoire,
          // avant tout le reste.
          if (!lectureSeule) ...<Widget>[const _IntroCahier(), Ecart.vLg],
          if (_echecEnvoi) ...<Widget>[
            LocalFeedback(
              message: t.enseignant.cahier.echecEnvoi,
              nature: NatureAvis.echec,
            ),
            Ecart.vLg,
          ],
          switch (vue.etat) {
            EtatCahier.chargement => const Skeleton.liste(lignes: 4),
            EtatCahier.erreur => _SansConstat(
              etat: EmptyState(
                message: t.enseignant.cahier.erreur,
                invitation: t.enseignant.cahier.erreurDetail,
                icone: AppIcons.avertissement,
                libelleAction: t.commun.reessayer,
                onAction: _relire,
              ),
              // « Reessayer » est LA action pleine de l'ecran ; deposer sans le
              // constat est la sortie de secours, au second rang.
              validation: _validation(vue, large: false, secondaire: true),
            ),
            EtatCahier.vide => _SansConstat(
              etat: EmptyState(
                message: t.enseignant.cahier.vide,
                invitation: t.enseignant.cahier.videDetail,
                icone: AppIcons.cahier,
                registre: RegistreVide.subi,
              ),
              validation: _validation(vue, large: false),
            ),
            // Traite plus haut : aucun formulaire pour une seance inconnue.
            EtatCahier.introuvable => const SizedBox.shrink(),
            EtatCahier.dejaDepose || EtatCahier.constat => _Constat(
              vue: vue,
              decisions: _decisions,
              projections: _projections(vue),
              mesures: widget.mesures,
              // Les sorties de l'application de chaque eleve, lues (rien a
              // saisir) ; vide sans accord ni journal allume.
              sorties: ResumeSorties.parEleve(
                ref.watch(sortiesSeanceProvider(widget.seanceId)).value ??
                    const <SortieApp>[],
              ),
              lectureSeule: lectureSeule,
              consigne: !lectureSeule && !_enCorrection ? _consigne(vue) : null,
              onAjuster: _ajuster,
              onCorriger: _corriger,
              onRetour: _allerALaJournee,
              validation: (bool large) => _validation(vue, large: large),
            ),
          },
        ],
      ),
    );
  }

  /// La fin du cahier : la reprise obligatoire, la phrase d'integrite, puis le
  /// seul bouton dominant, 16 sous ce qu'il confirme (contrat B). La derniere
  /// page du Mushaf presentee dans la salle pour la Classe de la seance,
  /// proposee comme reprise ; `null` si rien n'a ete presente, ou si
  /// l'enseignant la corrige.
  int? get _pageProposee => _corrigerPage
      ? null
      : ref.watch(
          pageClasseProvider((
            groupeId: null,
            seanceId: widget.seanceId,
            suivreDirect: false,
          )),
        );

  /// La premiere chose a faire. Les eleves a regarder d'abord (ils demandent un
  /// regard), puis la reprise si elle manque, puis le seul bouton plein.
  String _consigne(VueCahier vue) {
    final int exceptions = vue.exceptions.length;
    if (exceptions == 1) return t.enseignant.cahier.premierException;
    if (exceptions > 1) return t.enseignant.cahier.premierExceptions;
    final bool repriseConnue =
        _pageProposee != null ||
        _position != null ||
        _reprise.text.trim().isNotEmpty;
    return repriseConnue
        ? t.enseignant.cahier.premierValider
        : t.enseignant.cahier.premierReprise;
  }

  Widget _validation(
    VueCahier vue, {
    required bool large,
    bool secondaire = false,
  }) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final int? page = _pageProposee;
    final String libelle =
        vue.etat == EtatCahier.constat || vue.etat == EtatCahier.dejaDepose
        ? t.enseignant.cahier.valider
        : t.enseignant.cahier.validerSansConstat;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Le titre nomme le champ : pas de label flottant qui le repete. Le
        // champ garde ce nom au lecteur d'ecran par sa semantique, et le titre
        // n'est donc pas relu (W-243).
        ExcludeSemantics(
          child: Text(t.enseignant.cahier.reprise, style: textes.titleSmall),
        ),
        Ecart.vSm,
        KeyedSubtree(
          key: _cleReprise,
          // La page presentee dans la salle est proposee ; l'enseignant la
          // confirme en validant, ou la corrige. Le clavier ne revient que si
          // la liste des sourates est illisible, et l'ecran le dit.
          child: page != null
              ? Column(
                  key: const ValueKey<String>('cahier-c3-page-proposee'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      LibellesGroupe.insecable(
                        t.cahierC3.arretPage(page: '$page'),
                      ),
                      style: textes.bodyLarge,
                    ),
                    Ecart.vSm,
                    Text(
                      t.cahierC3.arretAide,
                      style: palette.inkMuted.applyTo(
                        textes.bodySmall ?? const TextStyle(),
                      ),
                    ),
                    Ecart.vSm,
                    LienFleche(
                      key: const ValueKey<String>('cahier-c3-corriger'),
                      libelle: t.cahierC3.corriger,
                      alignerEnDebut: true,
                      onPress: () => setState(() => _corrigerPage = true),
                    ),
                  ],
                )
              : _sansListeDeSourates
              ? _repriseTapee(textes)
              : ChampReprise(
                  valeur: _position,
                  erreur: _repriseManquante
                      ? t.enseignant.cahier.repriseRequise
                      : null,
                  onChoix: (PositionReprise choisie) => setState(() {
                    _position = choisie;
                    _reprise.text = choisie.texte;
                    _repriseManquante = false;
                  }),
                ),
        ),
        Ecart.vXxl,
        Text(
          t.enseignant.cahier.integrite,
          key: const ValueKey<String>('cahier-integrite'),
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        Ecart.vLg,
        Align(
          alignment: AlignmentDirectional.centerEnd,
          // `ActionPrincipale` s'etire a la largeur offerte ; IntrinsicWidth
          // lui rend sa largeur naturelle sur bureau (contrat B).
          child: _Borne(
            borne: large,
            child: ActionPrincipale(
              key: const ValueKey<String>('cahier-valider'),
              libelle: libelle,
              // Le bouton principal est franc (aplat), il ne se lit pas comme
              // desactive.
              affirmee: !secondaire,
              niveau: secondaire
                  ? NiveauAction.secondaire
                  : NiveauAction.principale,
              pleineLargeur: !large,
              enCours: _envoiEnCours,
              onPress: _envoiEnCours ? null : () => unawaited(_deposer(vue)),
            ),
          ),
        ),
      ],
    );
  }

  /// Vrai quand le corpus ne rend pas la liste des sourates : seul cas ou la
  /// reprise se tape encore.
  ///
  /// Lu par `watch` pendant `build`, par `read` au moment du geste.
  bool get _sansListeDeSourates => _illisible(ref.watch(souratesCoranProvider));

  static bool _illisible(AsyncValue<List<SourateVM>> sourates) =>
      sourates.hasError && !sourates.hasValue;

  Widget _repriseTapee(TextTheme textes) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Text(
        t.enseignant.cahier.repriseSansListeDetail,
        key: const ValueKey<String>('cahier-reprise-sans-liste'),
        style: textes.bodySmall,
      ),
      Ecart.vSm,
      // Zone de saisie partagee : a 320 de large et texte x2, la position passe
      // a la ligne.
      ZoneSaisie(
        cleChamp: ChampReprise.champKey,
        controleur: _reprise,
        noeud: _focusReprise,
        libelle: t.enseignant.cahier.reprise,
        libelleVisible: false,
        explication: t.enseignant.cahier.repriseDetail,
        erreur: _repriseManquante ? t.enseignant.cahier.repriseRequise : null,
        maxLignes: 3,
        actionClavier: TextInputAction.done,
        // La consigne de tete suit la reprise (F03) : elle se relit a chaque
        // frappe.
        onChanged: (String valeur) => setState(() {
          if (_repriseManquante && valeur.trim().isNotEmpty) {
            _repriseManquante = false;
          }
        }),
      ),
    ],
  );

  /// Apres l'envoi, la page de reprise confirmee est retenue au serveur pour la
  /// Classe (jamais une page supposee : seulement celle que le cahier vient de
  /// porter), puis les lectures de la page de la classe sont relues.
  Future<void> _publierTransmission(int? page, String? groupeId) async {
    if (page != null) {
      try {
        await ref
            .read(portPositionRepriseProvider)
            .enregistrer(sessionId: widget.seanceId, page: page);
      } on Object {
        // Le cahier est parti ; la page se relit telle que le serveur l'a.
        // L'enseignant le sait, sinon le cours suivant repart de l'ancienne
        // page sans que personne ne l'ait vu.
        if (mounted) {
          ref
              .read(avisEphemereProvider.notifier)
              .echec(t.enseignant.cahier.repriseNonEnregistree);
        }
      }
    }
    if (!mounted) return;
    ref
      ..invalidate(seancesEnseignantProvider)
      ..invalidate(pageRepriseSeanceProvider(widget.seanceId));
    if (groupeId != null) ref.invalidate(pageRepriseClasseProvider(groupeId));
  }

  /// Le cahier ouvert depuis la salle revient la ou la salle avait ete ouverte
  /// (`?retour=`), sinon a la Journee.
  String _origine() =>
      retourDuCahier(GoRouter.of(context)) ?? Routes.enseignantJournee;

  /// H19-G (enseignant S2-1, S2-2) : la fleche recule d'un pas (la liste
  /// « A terminer » quand le cahier en vient), sinon l'origine ci-dessus ;
  /// jamais une entree nouvelle qui rouvrirait le cahier.
  void _retourJournee() => retourBureau(context, repli: _origine());

  /// Le bouton « Retour a la Journee » mene ou il le dit, a la place du
  /// cahier dans l'historique : le retour du navigateur ne rouvre pas le
  /// cahier envoye (H19-G, S2-1).
  void _allerALaJournee() {
    final String cible = _origine();
    sansEntreeNouvelle(context, () => GoRouter.of(context).go(cible));
  }

  void _relire() => ref.invalidate(brouillonCahierProvider(widget.seanceId));

  /// Rouvre le cahier deja valide pour le corriger (K-45, point 5).
  void _corriger() => setState(() {
    _enCorrection = true;
    _sort = null;
    _echecEnvoi = false;
  });

  /// Ouvre le reglage d'un eleve : la presence, le point phonetique,
  /// l'objectif, le devoir, la suspension du nouveau.
  Future<void> _ajuster(ParticipantBrouillon participant) async {
    final BrouillonCahier? brouillon = widget.vue.brouillon;
    if (brouillon == null) {
      return;
    }
    final String eleveId = participant.membre.studentId;

    final DecisionEleve? decision = await AppBottomSheet.ouvrir<DecisionEleve>(
      context,
      titre: t.enseignant.cahier.ajusterPour(eleve: participant.membre.libelle),
      constructeur: (BuildContext _) => FeuilleAjusterCahier(
        participant: participant,
        brouillon: brouillon,
        decision: _decisions[eleveId] ?? DecisionEleve.preremplie(participant),
        luAvecUnParent: switch (brouillon.groupeId) {
          final String groupeId =>
            ref
                    .read(projectionsServeurProvider(groupeId))
                    .value?[eleveId]
                    ?.avecUnParent ??
                false,
          null => false,
        },
        // Les objectifs de l'etape publiee de l'eleve, lus au serveur ; vide
        // quand aucune etape n'est publiee.
        objectifsEtape: switch (brouillon.groupeId) {
          final String groupeId =>
            ref
                    .read(etapesElevesClasseProvider(groupeId))
                    .value?[eleveId]
                    ?.objectifs ??
                const <String>[],
          null => const <String>[],
        },
        // SOURATES (option A) : les sourates des bases de l'eleve, lues au
        // serveur ; vide quand rien n'est lu.
        sourates: switch (brouillon.groupeId) {
          final String groupeId =>
            ref.read(souratesClasseProvider(groupeId)).value?[eleveId] ??
                const <SourateBases>[],
          null => const <SourateBases>[],
        },
        // Le serveur dit ce qui se retire, et par qui.
        retirables: switch (brouillon.groupeId) {
          final String groupeId =>
            ref.read(souratesRetirablesProvider(groupeId)).value?[eleveId] ??
                const <int, DateTime?>{},
          null => const <int, DateTime?>{},
        },
        onRetirer: switch (brouillon.groupeId) {
          final String groupeId => (int numero, String? motif) async {
            await ref
                .read(portSouratesClasseProvider)
                .retirer(eleveId: eleveId, numero: numero, motif: motif);
            ref
              ..invalidate(souratesClasseProvider(groupeId))
              ..invalidate(souratesRetirablesProvider(groupeId));
          },
          null => null,
        },
      ),
    );
    if (decision == null || !mounted) {
      return;
    }
    setState(() => _decisions[eleveId] = decision);
  }

  /// Depose le cahier : une seule ecriture, une seule cle.
  ///
  /// Sans position de reprise, rien ne part : le message calme s'affiche et
  /// le champ reprend le focus (K-45, point 2). Le bouton n'est jamais grise.
  Future<void> _deposer(VueCahier vue) async {
    if (!vue.peutDeposer && !_enCorrection) {
      return;
    }
    final int? page = _corrigerPage
        ? null
        : ref.read(
            pageClasseProvider((
              groupeId: null,
              seanceId: widget.seanceId,
              suivreDirect: false,
            )),
          );
    if (page == null && _reprise.text.trim().isEmpty) {
      setState(() => _repriseManquante = true);
      if (_illisible(ref.read(souratesCoranProvider))) {
        _focusReprise.requestFocus();
      } else {
        final BuildContext? champ = _cleReprise.currentContext;
        if (champ != null) {
          unawaited(Scrollable.ensureVisible(champ));
        }
      }
      return;
    }
    setState(() {
      _envoiEnCours = true;
      _echecEnvoi = false;
    });

    final CahierARendre cahier = CahierARendre(
      seanceId: widget.seanceId,
      decisions: <DecisionEleve>[
        for (final ParticipantBrouillon p in vue.participants)
          _decisions[p.membre.studentId] ?? DecisionEleve.preremplie(p),
      ],
      positionReprise: page == null
          ? _reprise.text.trim()
          : t.cahierC3.positionPage(page: '$page'),
      pageReprise: page,
    );

    try {
      final SortCahier sort = await ref
          .read(soumissionCahierProvider)
          .soumettre(cahier);
      if (!mounted) {
        return;
      }
      ref
        ..invalidate(pagesGardeesProvider(aTerminerProvider))
        ..invalidate(aTerminerProvider)
        ..invalidate(cahiersEnFileProvider);
      if (sort == SortCahier.envoye) {
        // Le cahier est parti ; la page de la classe le montre (la seance
        // n'attend plus son cahier) et dit la page de reprise que l'enseignant
        // vient de confirmer.
        unawaited(_publierTransmission(page, vue.brouillon?.groupeId));
      }
      final bool correction = _enCorrection;
      setState(() {
        _envoiEnCours = false;
        _sort = sort;
        _enCorrection = false;
        // « Corrige le ... » seulement quand le serveur a confirme (E7).
        if (correction && sort == SortCahier.envoye) {
          _corrigeLe = ref.read(horlogeCahierProvider)();
        }
      });
    } on Object {
      if (mounted) {
        setState(() {
          _envoiEnCours = false;
          _echecEnvoi = true;
        });
      }
    }
  }
}

/// Un cahier sans constat (vide ou erreur) : l'etat, puis la reprise et le
/// bouton. Un cahier tardif vaut mieux qu'un cahier perdu.
class _SansConstat extends StatelessWidget {
  const _SansConstat({required this.etat, required this.validation});

  final Widget etat;
  final Widget validation;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[etat, Ecart.vXxl, validation],
  );
}

/// Le constat prerempli, dans l'ordre de la planche 4.
class _Constat extends StatelessWidget {
  const _Constat({
    required this.vue,
    required this.decisions,
    required this.projections,
    required this.lectureSeule,
    this.mesures = const <String, PresenceParticipant>{},
    this.sorties = const <String, ResumeSorties>{},
    required this.consigne,
    required this.onAjuster,
    required this.onCorriger,
    required this.onRetour,
    required this.validation,
  });

  final VueCahier vue;
  final Map<String, DecisionEleve> decisions;
  final Map<String, ProjectionEleve> projections;

  /// La presence mesuree de chacun, la meme que lit la famille.
  final Map<String, PresenceParticipant> mesures;

  /// Le resume des sorties de l'application, par eleve.
  final Map<String, ResumeSorties> sorties;
  final bool lectureSeule;

  /// Ce qu'il faut faire EN PREMIER, ou `null` en lecture seule (rien a faire).
  final String? consigne;
  final Future<void> Function(ParticipantBrouillon participant) onAjuster;
  final VoidCallback onCorriger;
  final VoidCallback onRetour;
  final Widget Function(bool large) validation;

  @override
  Widget build(BuildContext context) {
    final BrouillonCahier? brouillon = vue.brouillon;
    if (brouillon == null) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        // Deux colonnes a partir de 840 de largeur utile, divisee par le
        // facteur de texte (K-42, regle 6).
        final double texte = MediaQuery.textScalerOf(context).scale(1);
        final bool large =
            contraintes.maxWidth / texte >= AppGabarit.seuilEtendu;
        final Widget ecart = large ? Ecart.vXxxl : Ecart.vXxl;

        final Widget resume = _Resume(
          brouillon: brouillon,
          vue: vue,
          consigne: consigne,
          mesures: mesures,
        );
        final Widget? aRegarder = vue.exceptions.isEmpty
            ? null
            : _Section(
                titre: t.enseignant.cahier.exceptions,
                sousTitre: vue.exceptions.length == 1
                    ? t.enseignant.cahier.uneException
                    : t.enseignant.cahier.plusieursExceptions(
                        nombre: vue.exceptions.length,
                      ),
                eleves: <LigneRubrique>[
                  for (final ParticipantBrouillon p in vue.exceptions)
                    _ligne(p, brouillon),
                ],
              );
        final Widget? nominaux = vue.nominaux.isEmpty
            ? null
            : _Section(
                titre: t.enseignant.cahier.nominaux,
                eleves: <LigneRubrique>[
                  for (final ParticipantBrouillon p in vue.nominaux)
                    _ligne(p, brouillon),
                ],
              );
        final Widget fin = lectureSeule
            ? _DejaDepose(onCorriger: onCorriger, onRetour: onRetour)
            : validation(large);

        if (!large) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              resume,
              if (aRegarder != null) ...<Widget>[ecart, aRegarder],
              if (nominaux != null) ...<Widget>[ecart, nominaux],
              ecart,
              fin,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Meme ordre de lecture que sur mobile : « A regarder » juste
                  // apres le resume.
                  resume,
                  if (aRegarder != null) ...<Widget>[ecart, aRegarder],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xxxl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (nominaux != null) ...<Widget>[nominaux, ecart],
                  fin,
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// K-42 (style, regle 4) : une ligne par eleve dans un groupe, jamais une
  /// carte par eleve. Prenom et pastille de presence, une seule ligne douce
  /// (l'exception consignee, le devoir ou la lecture) ; le detail est dans
  /// la feuille « Ajuster ».
  LigneRubrique _ligne(ParticipantBrouillon p, BrouillonCahier brouillon) {
    final VuePresence presence = VuePresence.depuis(
      ligne: ligneDePresence(participant: p, brouillon: brouillon),
      maintenant: brouillon.fin,
    );
    final PresenceParticipant? mesure = mesures[p.membre.studentId];
    final StatutHistorique? fini =
        mesure == null || mesure.presenceTemps == PresenceTemps.inconnue
        ? null
        : statutPresenceFinie(
            mesure,
            etat: mesure.etat,
            premieresHeures: false,
          );
    final DecisionEleve? d = decisions[p.membre.studentId];
    final String? devoir = d?.travailMaison;
    final NiveauPerformance? niveau = d?.performance;
    final String? legende = d != null && !d.confirme
        ? t.enseignant.cahier.exceptionConsignee
        // K-45 : ce qui est consigne se relit avant de valider.
        : d?.pointPhonetique != null
        ? t.enseignant.cahier.pointPhonetiqueNote
        : d?.suite == SuiteEleve.renforcer
        ? t.enseignant.cahier.suiteRenforcer
        : d?.suite == SuiteEleve.suspendreNouveau
        ? t.enseignant.cahier.suspendreNouveau
        : niveau != null
        ? libelleNiveau(niveau)
        : devoir != null
        ? avecDeuxPoints(
            t.enseignant.cahier.travailMaison(
              deEleve: deDevant(p.membre.libelle),
            ),
            devoir,
          )
        : switch (p.unite) {
            final u? => texteProgramme(u.nomHumain),
            null => null,
          };
    // « 3 sorties, 4 min », une ligne lue, jamais une corvee ; seulement quand
    // le journal en a.
    final ResumeSorties? sortiesEleve = sorties[p.membre.studentId];
    final String? resumeSorties = sortiesEleve == null
        ? null
        : t.journalSorties.rapport.ligneEleve(
            resume: LibellesSorties.resume(sortiesEleve),
          );
    return LigneRubrique(
      // La photo s'affiche chez l'enseignant (E5, K-44) ; les initiales en
      // repli seulement, sans cle d'avatar.
      meneur: PhotoEleve(
        prenom: p.membre.libelle,
        personneId: p.membre.studentId,
        cleAvatar: projections[p.membre.studentId]?.cleAvatar,
        diametre: AppAvatar.petit,
      ),
      libelle: p.membre.libelle,
      legende: switch (<String>[
        ?phraseCorrection(mesure?.corrigePar),
        ?legende,
        ?resumeSorties,
      ]) {
        [] => null,
        final List<String> l => l.join('\n'),
      },
      marque: StatusPill(
        // La meme phrase que l'Historique de la famille des que la presence est
        // mesuree ; sinon, l'etat du brouillon.
        libelle: fini == null
            ? _motApresSeance(presence.etat)
            : libellePresenceFinie(fini, mesure),
        ton: tonCahier(fini?.ton ?? presence.ton),
      ),
      onPress: lectureSeule ? null : () => unawaited(onAjuster(p)),
      // Le lecteur d'ecran entend l'action, pas seulement le prenom (W-243).
      libelleSemantique: lectureSeule
          ? null
          : t.enseignant.cahier.ajusterPour(eleve: p.membre.libelle),
    );
  }
}

/// Le ton d'une presence dans le cahier.
///
/// Apres la seance, rien n'a « echoue » : une absence demande un regard, pas
/// une sanction. Le cahier lit donc le role « a surveiller » (ambre) la ou la
/// salle en direct dit « alerte » (rouge), pour la pastille « Absents » du
/// resume comme pour la pastille « Absence » de la ligne : un seul role, deja
/// dans le theme, aucune couleur creee.
@visibleForTesting
TonEtat tonCahier(TonEtat ton) =>
    ton == TonEtat.alerte ? TonEtat.avertissement : ton;

/// Le resume de la seance : le rappel s'il reste a valider, la duree, le
/// nombre d'eleves et les pastilles de statut (un mot et un nombre, jamais la
/// seule couleur).
class _Resume extends StatelessWidget {
  const _Resume({
    required this.brouillon,
    required this.vue,
    required this.consigne,
    required this.mesures,
  });

  /// Voir [_Constat.mesures].
  final Map<String, PresenceParticipant> mesures;

  final BrouillonCahier brouillon;
  final VueCahier vue;

  /// La premiere chose a faire, dite en une phrase.
  final String? consigne;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final StatutsCahier statuts = StatutsCahier.depuis(
      brouillon.participants,
      mesures: mesures,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (consigne case final String premiere) ...<Widget>[
          Row(
            children: <Widget>[
              // « Tout est pret » n'est pas une alerte : une coche verte ; le
              // point d'attention reste pour ce qui demande un regard.
              if (premiere == t.enseignant.cahier.premierValider)
                ExcludeSemantics(
                  child: Icon(
                    AppIcons.succes.repos,
                    key: const ValueKey<String>('cahier-coche-prete'),
                    size: AppSpacing.xl,
                    color: palette.inkSuccess.asBorderSide().color,
                  ),
                )
              else
                PointRappel(
                  key: const ValueKey<String>('cahier-point-rappel'),
                  libelle: t.enseignant.classes.rappelCahier,
                ),
              Ecart.hSm,
              // « A valider » ne disait pas quoi faire ; la phrase dit la
              // premiere chose a faire, puis le seul bouton plein valide.
              Flexible(
                child: Text(
                  premiere,
                  key: const ValueKey<String>('cahier-consigne'),
                  style: palette.inkStrong.applyTo(
                    textes.labelLarge ?? const TextStyle(),
                  ),
                ),
              ),
            ],
          ),
          Ecart.vSm,
        ],
        // La duree du cahier est celle que la base a calculee, et une seule.
        Text(
          LibellesGroupe.valeurSeule(
            brouillon.minutesInterruption > 0
                ? t.enseignant.cahier.dureeEtInterruption(
                    minutes: '${brouillon.dureeMinutes}',
                    interruption: '${brouillon.minutesInterruption}',
                  )
                : t.enseignant.cahier.duree(
                    minutes: '${brouillon.dureeMinutes}',
                  ),
          ),
          style: textes.titleMedium,
        ),
        Ecart.vXs,
        Text(
          brouillon.participants.length == 1
              ? t.enseignant.cahier.unEleve
              : t.enseignant.cahier.eleves(
                  nombre: brouillon.participants.length,
                ),
          style: palette.inkMuted.applyTo(
            textes.bodySmall ?? const TextStyle(),
          ),
        ),
        Ecart.vMd,
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            StatusPill(
              libelle: t.enseignant.cahier.statutPresents(
                nombre: '${statuts.presents}',
              ),
              ton: TonEtat.neutre,
            ),
            StatusPill(
              libelle: t.enseignant.cahier.statutAbsents(
                nombre: '${statuts.absents}',
              ),
              ton: statuts.absents > 0
                  ? tonCahier(TonEtat.alerte)
                  : TonEtat.neutre,
            ),
            StatusPill(
              libelle: t.enseignant.cahier.statutEnRetard(
                nombre: '${statuts.enRetard}',
              ),
              ton: statuts.enRetard > 0
                  ? TonEtat.avertissement
                  : TonEtat.neutre,
            ),
            if (statuts.aConfirmer > 0)
              StatusPill(
                libelle: t.enseignant.cahier.statutAConfirmer(
                  nombre: '${statuts.aConfirmer}',
                ),
                ton: TonEtat.avertissement,
              ),
          ],
        ),
        if (vue.toutEstNominal) ...<Widget>[
          Ecart.vMd,
          Text(t.enseignant.cahier.toutEstNominal, style: textes.bodyMedium),
        ],
      ],
    );
  }
}

/// Une section d'eleves : un titre, une ligne douce, puis un seul groupe.
class _Section extends StatelessWidget {
  const _Section({required this.titre, required this.eleves, this.sousTitre});

  final String titre;
  final String? sousTitre;
  final List<LigneRubrique> eleves;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String? sous = sousTitre;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(header: true, child: Text(titre, style: textes.titleSmall)),
        if (sous != null) ...<Widget>[
          Ecart.vXs,
          Text(
            sous,
            style: palette.inkMuted.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
        ],
        Ecart.vSm,
        GroupeReglages(lignes: eleves),
      ],
    );
  }
}

/// Le cahier deja valide : il se lit, et il reste corrigeable (K-45, point 5).
class _DejaDepose extends StatelessWidget {
  const _DejaDepose({required this.onCorriger, required this.onRetour});

  final VoidCallback onCorriger;
  final VoidCallback onRetour;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(t.enseignant.cahier.dejaDepose, style: textes.titleMedium),
        Ecart.vLg,
        _Actions(onCorriger: onCorriger, onRetour: onRetour),
      ],
    );
  }
}

/// « Corriger le cahier » (tertiaire), puis « Retour a ma journee » au bord
/// de fin (contrat B).
class _Actions extends StatelessWidget {
  const _Actions({required this.onRetour, this.onCorriger});

  final VoidCallback? onCorriger;
  final VoidCallback onRetour;

  @override
  Widget build(BuildContext context) {
    final VoidCallback? corriger = onCorriger;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        // EN-7b (K-42, K-36) : sur telephone, les boutons pleine largeur,
        // centres, le dominant au plus pres du pouce ; sur bureau, au bord de
        // fin, le dominant en dernier. Meme seuil que les deux colonnes.
        final double texte = MediaQuery.textScalerOf(context).scale(1);
        final bool large =
            contraintes.maxWidth / texte >= AppGabarit.seuilEtendu;
        final Widget? tertiaire = corriger == null
            ? null
            : ActionPrincipale(
                key: const ValueKey<String>('cahier-corriger'),
                libelle: t.enseignant.cahier.corriger,
                niveau: NiveauAction.tertiaire,
                pleineLargeur: !large,
                onPress: corriger,
              );
        final Widget dominant = ActionPrincipale(
          key: const ValueKey<String>('cahier-retour-journee'),
          libelle: t.enseignant.cahier.retourJournee,
          pleineLargeur: !large,
          onPress: onRetour,
        );
        if (!large) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (tertiaire != null) ...<Widget>[tertiaire, Ecart.vSm],
              dominant,
            ],
          );
        }
        return Wrap(
          alignment: WrapAlignment.end,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            if (tertiaire != null) IntrinsicWidth(child: tertiaire),
            IntrinsicWidth(child: dominant),
          ],
        );
      },
    );
  }
}

/// La feuille de reglage d'un eleve.
///
/// **La correction de presence n'est pas redessinee** : c'est
/// `PresenceCorrectionPanneau`, deja teste, avec ses quatre etats de mutation
/// et sa regle de motif obligatoire, que son propre commentaire destinait « a
/// la salle enseignant ou a l'espace administration ». Le cahier le branche
/// ici.
///
/// Publique pour les tests seulement : aucune source de devoir suggere n'existe
/// encore, le cas « suggestion » ne s'atteint donc pas depuis la coquille ; il
/// se teste en montant la feuille avec une decision suggeree.
@visibleForTesting
class FeuilleAjusterCahier extends StatefulWidget {
  /// Cree la feuille d'un eleve.
  const FeuilleAjusterCahier({
    required this.participant,
    required this.brouillon,
    required this.decision,
    this.luAvecUnParent = false,
    this.objectifsEtape = const <String>[],
    this.sourates = const <SourateBases>[],
    this.retirables = const <int, DateTime?>{},
    this.onRetirer,
    super.key,
  });

  /// Vrai quand un parent lisait avec l'eleve la page que la feuille rappelle.
  final bool luAvecUnParent;

  /// Les objectifs de l'etape de l'eleve, a toucher pour un point a renforcer.
  final List<String> objectifsEtape;

  /// SOURATES (option A) : les 17 sourates des bases de l'eleve, dans
  /// l'ordre d'etude, lues au serveur ; vide sans lecture.
  final List<SourateBases> sourates;

  /// Les sourates validees de l'eleve que le serveur dit retirables par la
  /// personne connectee, par numero, avec leur limite (`null` : sans limite).
  /// Vide : aucun geste « Retirer ».
  final Map<int, DateTime?> retirables;

  /// Le retrait au serveur ; sans lui, aucun geste « Retirer ».
  final Future<void> Function(int numero, String? motif)? onRetirer;

  /// L'eleve regle.
  final ParticipantBrouillon participant;

  /// Le brouillon de la seance.
  final BrouillonCahier brouillon;

  /// La decision de depart : preremplie, ou celle deja retenue.
  final DecisionEleve decision;

  @override
  State<FeuilleAjusterCahier> createState() => _FeuilleAjusterCahierState();
}

class _FeuilleAjusterCahierState extends State<FeuilleAjusterCahier> {
  late final TextEditingController _objectif = TextEditingController(
    text: widget.decision.objectifPersonnel ?? '',
  );
  late final TextEditingController _travail = TextEditingController(
    text: widget.decision.travailMaison ?? '',
  );

  late String? _motifException = widget.decision.motifException;
  late String? _phonetique = widget.decision.pointPhonetique;
  late SuiteEleve _suite = widget.decision.suite;
  late NiveauPerformance? _performance = widget.decision.performance;
  late Set<FaiblesseRecitation> _faiblesses = widget.decision.faiblesses;
  late Set<String> _aRenforcer = widget.decision.objectifsARenforcer.toSet();
  late bool _pretBilan = widget.decision.pretBilan;
  late Set<int> _sourates = widget.decision.souratesValidees;

  /// Les sourates telles que la feuille les montre ; une sourate retiree ici
  /// redevient a valider sans attendre une relecture.
  late List<SourateBases> _vues = widget.sourates;
  late Map<int, DateTime?> _retirables = widget.retirables;

  /// Le nom de la derniere sourate retiree, pour le dire.
  String? _retireeFaite;

  /// Le devoir tel qu'il arrive dans la feuille, sans espaces de bord.
  late final String _devoirInitial =
      widget.decision.travailMaison?.trim() ?? '';

  /// Vrai quand le devoir arrive d'une vraie suggestion du systeme, a ajuster
  /// (K-57). Un devoir deja saisi par l'enseignant n'en est pas une.
  late final bool _suggestionDevoir =
      widget.decision.devoirSuggere && _devoirInitial.isNotEmpty;

  /// Vrai quand le devoir arrive saisi par l'enseignant lui-meme.
  late final bool _devoirDejaSaisi =
      !widget.decision.devoirSuggere && _devoirInitial.isNotEmpty;

  @override
  void dispose() {
    _objectif.dispose();
    _travail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle discret = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final ParticipantBrouillon participant = widget.participant;
    final UniteCurriculum? unite = participant.unite;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // EN-12 (K-42, regle 4) : le detail de l'eleve, sorti de la ligne
        // du cahier, se lit ici.
        // L'identifiant de l'eleve n'est pas repete ici : le panneau de
        // presence, plus bas, le porte deja (EN-7c, une seule occurrence).
        if (unite != null) ...<Widget>[
          // Le nom humain seul fait titre ; le code technique reste un
          // sous-texte discret.
          Text(texteProgramme(unite.nomHumain), style: textes.bodyMedium),
          Text(unite.codeTechnique, style: discret),
        ],
        if (participant.position case final position?) ...<Widget>[
          Ecart.vSm,
          Text(
            <String>[
              t.enseignant.cahier.position(
                sourate: '${position.sourate}',
                verset: '${position.verset}',
              ),
              if (widget.luAvecUnParent) t.reprendre.avecUnParent,
            ].join(LibellesGroupe.separateur),
            style: discret,
          ),
        ],
        // EN-7b : le devoir de la seance precedente, prerempli (doc 04
        // §20.1) ; l'enseignant le lit, il ne le ressaisit pas.
        if (participant.devoirPrecedent case final String devoir?) ...<Widget>[
          Ecart.vMd,
          Text(
            t.enseignant.cahier.devoirPrecedent(devoir: devoir),
            key: const ValueKey<String>('cahier-devoir-precedent'),
            style: textes.bodyMedium,
          ),
        ],
        // Seulement les exceptions, par objectif de l'etape ; le reste vaut «
        // comme prevu ».
        if (widget.objectifsEtape.isNotEmpty) ...<Widget>[
          Ecart.vLg,
          Text(t.cahierC3.renforcerTitre, style: textes.titleSmall),
          Ecart.vSm,
          Text(t.cahierC3.renforcerAide, style: discret),
          Ecart.vSm,
          ChoiceCardGroup(
            key: const ValueKey<String>('cahier-c3-renforcer'),
            selectionMultiple: true,
            indicationMultiple: false,
            autoriserSaisieLibre: false,
            valeurInitiale: ReponseChoix(valeurs: _aRenforcer),
            options: <OptionChoix>[
              for (final String objectif in widget.objectifsEtape)
                OptionChoix(
                  valeur: objectif,
                  libelle: texteProgramme(objectif),
                ),
            ],
            onChange: (ReponseChoix r) =>
                setState(() => _aRenforcer = r.valeurs.toSet()),
          ),
          Ecart.vMd,
          ChoiceCardGroup(
            key: const ValueKey<String>('cahier-c3-pret-bilan'),
            selectionMultiple: true,
            indicationMultiple: false,
            autoriserSaisieLibre: false,
            valeurInitiale: ReponseChoix(
              valeurs: <String>{if (_pretBilan) 'pret'},
            ),
            options: <OptionChoix>[
              OptionChoix(
                valeur: 'pret',
                libelle: t.cahierC3.pretBilan,
                description: t.cahierC3.pretBilanDetail,
              ),
            ],
            onChange: (ReponseChoix r) =>
                setState(() => _pretBilan = r.valeurs.contains('pret')),
          ),
        ],
        // SOURATES : l'enseignant coche la sourate recitee de memoire, sans
        // erreur de mot. Seules les sourates pas encore validees se proposent ;
        // une validation n'est jamais perdue.
        if (_vues.isNotEmpty) ..._souratesAProposer(textes, discret),
        // Performance et faiblesses : preremplies depuis la seance precedente,
        // l'enseignant les confirme ou les change d'un geste.
        EmplacementEvaluation(
          key: const ValueKey<String>('cahier-emplacement-performance'),
          titre: t.enseignant.cahier.performance,
          echelle: <OptionChoix>[
            for (final NiveauPerformance n in NiveauPerformance.values)
              OptionChoix(
                valeur: n.name,
                libelle: libelleNiveau(n),
                // K-58 : une ligne courte dit quand choisir ce niveau.
                description: detailNiveau(n),
                cle: ValueKey<String>('cahier-performance-${n.name}'),
              ),
          ],
          valeursInitiales: <String>{
            if (_performance case final NiveauPerformance p) p.name,
          },
          onChange: (Set<String> valeurs) => setState(
            () => _performance = NiveauPerformance.depuisNom(
              valeurs.isEmpty ? null : valeurs.first,
            ),
          ),
        ),
        EmplacementEvaluation(
          key: const ValueKey<String>('cahier-emplacement-faiblesses'),
          titre: t.enseignant.cahier.faiblesses,
          selectionMultiple: true,
          echelle: <OptionChoix>[
            for (final FaiblesseRecitation f in FaiblesseRecitation.values)
              OptionChoix(
                valeur: f.name,
                libelle: libelleFaiblesse(f),
                description: detailFaiblesse(f),
                cle: ValueKey<String>('cahier-faiblesse-${f.name}'),
              ),
          ],
          valeursInitiales: <String>{
            for (final FaiblesseRecitation f in _faiblesses) f.name,
          },
          onChange: (Set<String> valeurs) => setState(
            () => _faiblesses = FaiblesseRecitation.depuisNoms(
              valeurs.toList(growable: false),
            ),
          ),
        ),
        Ecart.vSection,
        Text(
          t.enseignant.cahier.suite(eleve: participant.membre.libelle),
          style: textes.titleSmall,
        ),
        Ecart.vMd,
        ChoiceCardGroup(
          key: const ValueKey<String>('cahier-suite'),
          autoriserSaisieLibre: false,
          options: <OptionChoix>[
            OptionChoix(
              valeur: SuiteEleve.continuer.name,
              libelle: t.enseignant.cahier.suiteContinuer,
              cle: const ValueKey<String>('cahier-suite-continuer'),
            ),
            OptionChoix(
              valeur: SuiteEleve.renforcer.name,
              libelle: t.enseignant.cahier.suiteRenforcer,
              cle: const ValueKey<String>('cahier-suite-renforcer'),
            ),
            if (participant.suspensionPermise ||
                _suite == SuiteEleve.suspendreNouveau)
              OptionChoix(
                valeur: SuiteEleve.suspendreNouveau.name,
                libelle: t.enseignant.cahier.suspendreNouveau,
                description: t.enseignant.cahier.suspendreNouveauDetail,
                cle: const ValueKey<String>('cahier-suite-suspendre'),
              ),
          ],
          valeurInitiale: ReponseChoix(valeurs: <String>{_suite.name}),
          onChange: _choisirSuite,
        ),
        Ecart.vSection,
        PresenceCorrectionPanneau(
          cible: PresenceCorrectionCible(
            ligne: ligneDePresence(
              participant: widget.participant,
              brouillon: widget.brouillon,
            ),
            vue: VuePresence.depuis(
              ligne: ligneDePresence(
                participant: widget.participant,
                brouillon: widget.brouillon,
              ),
              maintenant: widget.brouillon.fin,
            ),
          ),
          // Des capacites, jamais un role : un `if (role == admin)` dans un
          // ecran est un defaut. L'enseignant de la seance peut signaler les
          // deux exceptions que le contrat autorise, et rien de plus.
          capacites: const PresenceCorrectionCapacites(
            peutCorriger: true,
            // « Excuser l'absence » retire : l'enseignant ne juge pas une
            // absence (planche 4, R2).
            peutExcuser: false,
          ),
          adaptateur: _AdaptateurExceptionCahier(_consigner),
          libelles: libellesCorrectionCahier(),
        ),
        Ecart.vSection,
        Text(t.enseignant.cahier.pointPhonetique, style: textes.titleSmall),
        Ecart.vXs,
        Text(t.enseignant.cahier.pointPhonetiqueDetail, style: discret),
        Ecart.vMd,
        ChoiceCardGroup(
          options: referentielMakharij(),
          valeurInitiale: _reponseInitiale(),
          onChange: _choisirPhonetique,
        ),
        Ecart.vSection,
        ExcludeSemantics(
          child: Text(
            t.enseignant.cahier.objectif(
              deEleve: deDevant(participant.membre.libelle),
            ),
            style: textes.titleSmall,
          ),
        ),
        Ecart.vXs,
        // La marge autorisee d'un objectif personnel n'existe pas encore comme
        // regle : `CleRegle` ne porte que quatre cles, toutes en minutes ou en
        // nombre d'eleves. L'ecran ne borne donc rien avec une constante
        // inventee ; il dit ce qui encadre l'objectif.
        Text(
          t.enseignant.cahier.objectifDetail(
            queEleve: queDevant(participant.membre.libelle),
          ),
          style: discret,
        ),
        Ecart.vMd,
        // Le lecteur d'ecran garde le nom par la semantique du champ. Le champ
        // grandit avec son texte : a 200 % et 320 de large, deux lignes fixes
        // cachaient la fin du devoir. Zone de saisie partagee ; le titre
        // au-dessus la nomme deja.
        ZoneSaisie(
          cleChamp: const ValueKey<String>('cahier-objectif'),
          controleur: _objectif,
          libelle: t.enseignant.cahier.objectif(
            deEleve: deDevant(participant.membre.libelle),
          ),
          libelleVisible: false,
          minLignes: 2,
        ),
        Ecart.vXl,
        ExcludeSemantics(
          child: Text(
            t.enseignant.cahier.travailMaison(
              deEleve: deDevant(participant.membre.libelle),
            ),
            style: textes.titleSmall,
          ),
        ),
        // « Ajustez la suggestion » seulement quand une vraie suggestion existe
        // : sur un champ vide, la phrase ne decrirait rien, et le texte que
        // l'enseignant a lui-meme saisi n'est pas une suggestion.
        if (_suggestionDevoir) ...<Widget>[
          Ecart.vXs,
          Text(
            t.enseignant.cahier.travailMaisonDetail,
            key: const ValueKey<String>('cahier-devoir-suggestion'),
            style: discret,
          ),
        ] else if (_devoirDejaSaisi) ...<Widget>[
          Ecart.vXs,
          Text(
            t.enseignant.cahier.travailMaisonSaisi,
            key: const ValueKey<String>('cahier-devoir-saisi'),
            style: discret,
          ),
        ],
        Ecart.vMd,
        ZoneSaisie(
          cleChamp: const ValueKey<String>('cahier-devoir'),
          controleur: _travail,
          libelle: t.enseignant.cahier.travailMaison(
            deEleve: deDevant(participant.membre.libelle),
          ),
          libelleVisible: false,
          minLignes: 2,
        ),
        Ecart.vSection,
        // Un libelle qui lui est propre, et non « Valider » : la feuille de
        // confirmation du panneau de presence porte deja ce mot, et deux boutons
        // « Valider » sur une meme surface ne se distinguent pas.
        ActionPrincipale(
          libelle: t.enseignant.cahier.ajusterValider,
          onPress: _rendre,
        ),
      ],
    );
  }

  ReponseChoix? _reponseInitiale() {
    final String? phonetique = _phonetique;
    if (phonetique == null || phonetique.isEmpty) {
      return null;
    }
    final bool connu = referentielMakharij().any(
      (OptionChoix o) => o.valeur == phonetique,
    );
    return connu
        ? ReponseChoix(valeurs: <String>{phonetique})
        : ReponseChoix(
            valeurs: const <String>{ChoiceCardGroup.valeurAutre},
            saisieLibre: phonetique,
          );
  }

  void _choisirPhonetique(ReponseChoix reponse) {
    final String? libre = reponse.saisieLibre?.trim();
    setState(() {
      if (reponse.valeurs.contains(ChoiceCardGroup.valeurAutre)) {
        _phonetique = libre == null || libre.isEmpty ? null : libre;
      } else {
        _phonetique = reponse.valeurs.isEmpty ? null : reponse.valeurs.first;
      }
    });
  }

  /// Retient la suite choisie ; sans choix, « Continuer ».
  void _choisirSuite(ReponseChoix reponse) {
    final String? valeur = reponse.valeurs.isEmpty
        ? null
        : reponse.valeurs.first;
    setState(() {
      _suite = SuiteEleve.values.firstWhere(
        (SuiteEleve s) => s.name == valeur,
        orElse: () => SuiteEleve.continuer,
      );
    });
  }

  /// Consigne l'exception signalee par le panneau partage.
  ///
  /// Elle part **dans le cahier**, pas dans une seconde ecriture : le contenu du
  /// cahier porte le motif, la file hors ligne porte la cle, et une seule
  /// ecriture atteint la base. Le serveur en tire lui-meme l'exception, dans la
  /// meme transaction : le declencheur `lesson_reports_appliquer_exceptions`
  /// (migration 20261103200000) l'ecrit dans `session_presence_override`
  /// (`corrigee_manuel`), que lisent la presence au temps reel, l'historique de
  /// la famille et la paie. L'ecrire aussi d'ici ferait deux chemins vers la
  /// meme decision.
  void _consigner(PresenceCorrectionCommande commande) =>
      setState(() => _motifException = commande.motif);

  void _rendre() {
    final String objectif = _objectif.text.trim();
    final String travail = _travail.text.trim();
    final String? motif = _motifException;

    Navigator.of(context).pop(
      DecisionEleve(
        studentId: widget.participant.membre.studentId,
        confirme: motif == null,
        motifException: motif,
        pointPhonetique: _phonetique,
        objectifPersonnel: objectif.isEmpty ? null : objectif,
        travailMaison: travail.isEmpty ? null : travail,
        // Une suggestion gardee telle quelle reste une suggestion ; des que
        // l'enseignant la modifie, le devoir est le sien.
        devoirSuggere: _suggestionDevoir && travail == _devoirInitial,
        suite: _suite,
        performance: _performance,
        faiblesses: _faiblesses,
        objectifsARenforcer: <String>[
          for (final String o in widget.objectifsEtape)
            if (_aRenforcer.contains(o)) o,
        ],
        pretBilan: _pretBilan,
        souratesValidees: <int>{
          for (final SourateBases s in _vues)
            if (!s.validee && _sourates.contains(s.numero)) s.numero,
        },
      ),
    );
  }

  /// Demande confirmation, retire [s] au serveur, puis la montre a valider de
  /// nouveau. Rien ne change avant la reponse.
  Future<void> _retirer(
    SourateBases s,
    Future<void> Function(int, String?) onRetirer,
  ) async {
    final String nom = s.nom;
    final bool fait = await confirmerRetraitSourate(
      context,
      nom: nom,
      retirer: (String? motif) => onRetirer(s.numero, motif),
    );
    if (!fait || !mounted) return;
    setState(() {
      _vues = <SourateBases>[
        for (final SourateBases v in _vues)
          if (v.numero == s.numero)
            SourateBases(ordre: v.ordre, numero: v.numero, validee: false)
          else
            v,
      ];
      _retirables = <int, DateTime?>{..._retirables}..remove(s.numero);
      _sourates = <int>{..._sourates}..remove(s.numero);
      _retireeFaite = nom;
    });
  }

  /// Le bloc des sourates : ce qui est deja valide, puis les sourates
  /// encore a valider, a cocher.
  List<Widget> _souratesAProposer(TextTheme textes, TextStyle discret) {
    final List<SourateBases> aValider = <SourateBases>[
      for (final SourateBases s in _vues)
        if (!s.validee) s,
    ];
    final int validees = _vues.length - aValider.length;
    final Future<void> Function(int, String?)? onRetirer = widget.onRetirer;
    final List<SourateBases> aRetirer = <SourateBases>[
      if (onRetirer != null)
        for (final SourateBases s in _vues)
          if (s.validee && _retirables.containsKey(s.numero)) s,
    ];
    return <Widget>[
      Ecart.vLg,
      Text(t.cahierSourates.titre, style: textes.titleSmall),
      Ecart.vSm,
      Text(
        aValider.isEmpty
            ? t.cahierSourates.toutes
            : t.cahierSourates.dejaValidees(
                n: '$validees',
                total: '${_vues.length}',
              ),
        key: const ValueKey<String>('cahier-sourates-compte'),
        style: discret,
      ),
      if (_retireeFaite case final String nom) ...<Widget>[
        Ecart.vSm,
        Text(
          t.cahierSourates.retirerFait(nom: nom),
          key: const ValueKey<String>('cahier-sourate-retiree'),
          style: discret,
        ),
      ],
      // Une sourate validee par erreur se retire, si le serveur le permet a la
      // personne connectee (capacite par ligne).
      if (onRetirer != null && aRetirer.isNotEmpty) ...<Widget>[
        Ecart.vSm,
        Text(t.cahierSourates.retirerTitre, style: textes.labelLarge),
        Text(t.cahierSourates.retirerAide, style: discret),
        for (final SourateBases s in aRetirer)
          Row(
            key: ValueKey<String>('cahier-retirable-${s.numero}'),
            children: <Widget>[
              Expanded(child: Text(s.nom)),
              ActionPrincipale(
                key: ValueKey<String>('cahier-retirer-${s.numero}'),
                libelle: t.cahierSourates.retirer,
                libelleSemantique: t.cahierSourates.retirerLibelle(nom: s.nom),
                niveau: NiveauAction.destructive,
                compacte: true,
                pleineLargeur: false,
                onPress: () => _retirer(s, onRetirer),
              ),
            ],
          ),
      ],
      if (aValider.isNotEmpty) ...<Widget>[
        Ecart.vSm,
        Text(t.cahierSourates.aide, style: discret),
        Ecart.vSm,
        // Par deux, en cartes compactes cote a cote (`enLigne`) : quatorze
        // cartes empilees faisaient une corvee de defilement. Une seule
        // selection, partagee par les rangees.
        for (int i = 0; i < aValider.length; i += 2)
          ChoiceCardGroup(
            key: ValueKey<String>('cahier-sourates-$i'),
            enLigne: true,
            selectionMultiple: true,
            indicationMultiple: false,
            autoriserSaisieLibre: false,
            valeurInitiale: ReponseChoix(
              valeurs: <String>{
                for (final SourateBases s in aValider.skip(i).take(2))
                  if (_sourates.contains(s.numero)) '${s.numero}',
              },
            ),
            options: <OptionChoix>[
              for (final SourateBases s in aValider.skip(i).take(2))
                OptionChoix(
                  valeur: '${s.numero}',
                  libelle: s.nom,
                  cle: ValueKey<String>('cahier-sourate-${s.numero}'),
                ),
            ],
            onChange: (ReponseChoix r) => setState(() {
              final Set<int> rangee = <int>{
                for (final SourateBases s in aValider.skip(i).take(2)) s.numero,
              };
              _sourates = <int>{
                ..._sourates.difference(rangee),
                for (final String v in r.valeurs)
                  if (int.tryParse(v) case final int n) n,
              };
            }),
          ),
      ],
    ];
  }
}

/// Le libelle d'un niveau de l'echelle de performance (N1).
String libelleNiveau(NiveauPerformance niveau) => switch (niveau) {
  NiveauPerformance.aRevoir => t.enseignant.cahier.niveauARevoir,
  NiveauPerformance.enProgres => t.enseignant.cahier.niveauEnProgres,
  NiveauPerformance.acquis => t.enseignant.cahier.niveauAcquis,
  NiveauPerformance.maitrise => t.enseignant.cahier.niveauMaitrise,
};

/// Le libelle d'une faiblesse (N1).
String libelleFaiblesse(FaiblesseRecitation faiblesse) => switch (faiblesse) {
  FaiblesseRecitation.makharij => t.enseignant.cahier.faiblesseMakharij,
  FaiblesseRecitation.madd => t.enseignant.cahier.faiblesseMadd,
  FaiblesseRecitation.ghunna => t.enseignant.cahier.faiblesseGhunna,
  FaiblesseRecitation.waqf => t.enseignant.cahier.faiblesseWaqf,
  FaiblesseRecitation.fluidite => t.enseignant.cahier.faiblesseFluidite,
  FaiblesseRecitation.memorisation => t.enseignant.cahier.faiblesseMemorisation,
};

/// La ligne courte d'un niveau (K-58) : quand le choisir.
String detailNiveau(NiveauPerformance niveau) => switch (niveau) {
  NiveauPerformance.aRevoir => t.enseignant.cahier.niveauARevoirDetail,
  NiveauPerformance.enProgres => t.enseignant.cahier.niveauEnProgresDetail,
  NiveauPerformance.acquis => t.enseignant.cahier.niveauAcquisDetail,
  NiveauPerformance.maitrise => t.enseignant.cahier.niveauMaitriseDetail,
};

/// La ligne courte d'une faiblesse (K-58) : ce qu'elle designe.
String detailFaiblesse(FaiblesseRecitation faiblesse) => switch (faiblesse) {
  FaiblesseRecitation.makharij => t.enseignant.cahier.faiblesseMakharijDetail,
  FaiblesseRecitation.madd => t.enseignant.cahier.faiblesseMaddDetail,
  FaiblesseRecitation.ghunna => t.enseignant.cahier.faiblesseGhunnaDetail,
  FaiblesseRecitation.waqf => t.enseignant.cahier.faiblesseWaqfDetail,
  FaiblesseRecitation.fluidite => t.enseignant.cahier.faiblesseFluiditeDetail,
  FaiblesseRecitation.memorisation =>
    t.enseignant.cahier.faiblesseMemorisationDetail,
};

/// L'adaptateur du panneau de correction, cote cahier.
///
/// Il n'ecrit rien tout seul : il **consigne** la decision dans le cahier en
/// cours de redaction, qui partira avec sa cle d'idempotence. C'est ce qui rend
/// l'exception aussi resistante a la coupure que le reste du cahier.
class _AdaptateurExceptionCahier implements PresenceCorrectionAdaptateur {
  const _AdaptateurExceptionCahier(this._consigner);

  final void Function(PresenceCorrectionCommande commande) _consigner;

  @override
  Future<void> appliquer(PresenceCorrectionCommande commande) async =>
      _consigner(commande);
}

/// Les libelles du panneau de correction, lus depuis l'i18n.
///
/// `PresenceCorrectionLibelles` injecte treize chaines en parametres au lieu de
/// lire `t.*` : c'est une dette de son lot d'origine, pas une liberte. Cette
/// fonction est le seul endroit du cahier ou elle se paie, et elle la paie avec
/// des cles slang.
PresenceCorrectionLibelles libellesCorrectionCahier() =>
    PresenceCorrectionLibelles(
      titre: t.enseignant.cahier.exceptionTitre,
      corriger: t.enseignant.cahier.exceptionCorriger,
      excuser: t.enseignant.cahier.exceptionExcuser,
      confirmation: t.enseignant.cahier.exceptionConfirmation,
      motif: t.enseignant.cahier.exceptionMotif,
      motifRequis: t.enseignant.cahier.exceptionMotifRequis,
      confirmer: t.commun.valider,
      annuler: t.commun.annuler,
      mutationEnCours: t.enseignant.cahier.exceptionEnCours,
      succes: t.enseignant.cahier.exceptionSucces,
      erreur: t.enseignant.cahier.exceptionErreur,
      horsLigne: t.enseignant.cahier.exceptionHorsLigne,
      motifsCorrection: MotifsProposes.presenceCorrigee(),
      motifsExcuse: MotifsProposes.presenceExcusee(),
      motifManquant: t.formulaire.motif.manque,
    );

/// Ce que l'ecran dit une fois le cahier parti.
///
/// « Cahier enregistre » seulement sur la confirmation du serveur ; en file
/// locale, « En attente d'envoi ». Aucune minuterie : rien ne se ferme seul.
class _ApresDepot extends StatelessWidget {
  const _ApresDepot({
    required this.sort,
    required this.corrigeLe,
    required this.onCorriger,
    required this.onRetour,
  });

  final SortCahier sort;
  final DateTime? corrigeLe;
  final VoidCallback? onCorriger;
  final VoidCallback onRetour;

  @override
  Widget build(BuildContext context) {
    final DateTime? corrige = corrigeLe;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Au bord de debut, comme le reste de la page, et non centre au-dessus
        // d'actions tenues au bord de fin.
        switch (sort) {
          SortCahier.envoye => _EtatDepot(
            titre: t.enseignant.cahier.depose,
            detail: corrige == null
                ? t.enseignant.cahier.deposeDetail
                : t.enseignant.cahier.corrigeLe(date: _date(corrige)),
            icone: AppIcons.succes,
            encre: AppPalette.of(context).inkSuccess,
          ),
          SortCahier.enFile => _EtatDepot(
            titre: t.enseignant.cahier.enFileTitre,
            detail: t.enseignant.cahier.enFileDetail,
            icone: AppIcons.enAttenteEnvoi,
            encre: AppPalette.of(context).inkMuted,
          ),
        },
        Ecart.vLg,
        _Actions(onCorriger: onCorriger, onRetour: onRetour),
      ],
    );
  }

  /// « lundi 28 septembre », par les libelles `commun.dates`.
  static String _date(DateTime d) => enTeteArabe(
    t.commun.dates.jourDate(
      jour: jourDansLaPhrase(d.weekday),
      numero: d.day,
      mois: t.commun.dates.mois[d.month - 1],
    ),
  );
}

/// L'etat du cahier parti, au bord de debut : l'icone du registre, le titre,
/// puis sa ligne douce. Memes textes, memes icones et memes encres que l'etat
/// vide qu'il remplace (vert pour l'enregistre, neutre pour l'attente).
class _EtatDepot extends StatelessWidget {
  const _EtatDepot({
    required this.titre,
    required this.detail,
    required this.icone,
    required this.encre,
  });

  final String titre;
  final String detail;
  final AppIcon icone;
  final AppInkColor encre;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        IconTheme(
          data: encre.asIconTheme(size: AppSpacing.section),
          child: Icon(icone.repos),
        ),
        Ecart.vLg,
        Semantics(header: true, child: Text(titre, style: textes.titleLarge)),
        Ecart.vSm,
        Text(
          detail,
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
      ],
    );
  }
}

/// Rend a un bouton sa largeur naturelle quand [borne] est vrai.
class _Borne extends StatelessWidget {
  const _Borne({required this.borne, required this.child});

  final bool borne;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      borne ? IntrinsicWidth(child: child) : child;
}

/// « Seance du {jour} {numero} {mois} a {heure} » (libelle de « A terminer »).
///
/// Jour et heure a l'heure du profil.
String _seanceDu(DateTime instant) {
  final DateTime debut = chezMoi(instant);
  return t.enseignant.journee.cahierDetail(
    jour: jourDansLaPhrase(debut.weekday),
    numero: '${debut.day}',
    mois: t.commun.dates.mois[debut.month - 1],
    heure: heureChezMoi(instant),
  );
}

/// La pastille « Obligatoire » (composant partage [StatusPill]), le sous-titre
/// et ce que le cahier de transmission sert a faire, en une phrase.
class _IntroCahier extends StatelessWidget {
  const _IntroCahier();

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      key: const ValueKey<String>('cahier-intro'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            StatusPill(
              key: const ValueKey<String>('cahier-obligatoire'),
              libelle: t.enseignant.cahier.obligatoire,
              ton: TonEtat.avertissement,
            ),
            Text(
              t.enseignant.cahier.sousTitre,
              style: textes.titleSmall ?? const TextStyle(),
            ),
          ],
        ),
        Ecart.vXs,
        Text(
          t.enseignant.cahier.description,
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
      ],
    );
  }
}

/// La seance est finie, un seul mot par etat : « Present », « Absent », « Parti
/// » ; les autres etats gardent leur mot.
String _motApresSeance(EtatPresence etat) => switch (etat) {
  EtatPresence.presente ||
  EtatPresence.reconnectee => t.salle.seance.statutFin.present,
  EtatPresence.absente => t.salle.seance.statutFin.absent,
  EtatPresence.sortie => t.salle.seance.statutFin.parti,
  _ => LignePresence.libelle(etat),
};
