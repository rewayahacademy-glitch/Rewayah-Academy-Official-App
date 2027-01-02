import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Comme partout ailleurs : le type d'une famille de providers n'est pas exporte
// par l'entree principale de Riverpod 3, il vit dans `misc.dart`.
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/port_reponse_presentation.dart'
    show demandesPresentationProvider;
import '../../core/accueil/signaux_accueils.dart' show SignalAccueil;
import '../../core/accueil/signaux_famille.dart';
import '../../core/admission/profils_demande.dart';
import '../../core/appairage/service_appairage.dart';
import '../../core/capacites/consentements_supabase.dart'
    show accordsTitulaireProvider;
import '../../core/capacites/port_acces_foyer.dart';
import '../../core/capacites/port_classes_foyer.dart';
import '../../core/capacites/port_partage_pedagogique.dart'
    show CompteRenduFamille;
import '../../core/domain/enums.dart';
import '../../core/foyer/selection_eleve.dart';
import '../../core/fraicheur/ecran_garde.dart';
import '../../core/gestion_eleves/classes_attente_foyer.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/mouvement/bascule_etat.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/offres/port_suivi_demandes.dart'
    show portSuiviDemandesProvider, suiviDemandesProvider;
import '../../core/offres/service_offres.dart'
    show parcoursFoyerProvider, reglesAcademieProvider;
import '../../core/photos/photo_personne.dart' show photoPersonneProvider;
import '../../core/point_seance/lecon_du_jour.dart' show leconDuJourProvider;
import '../../core/point_seance/port_point_seance.dart';
import '../../core/presence/service_presence.dart';
import '../../core/presence/vue_presence.dart';
import '../../core/router/routes.dart';
import '../../core/salle_attente/ligne_enseignant_en_classe.dart'
    show enseignantLuEnClasse;
import '../../core/seance_famille/port_seances_famille.dart';
import '../../core/seance_famille/seance_famille.dart';
import '../../core/suivi/ma_progression.dart';
import '../../core/tc_groupe/group_home_vm.dart';
import '../../core/tc_groupe/group_summary_vm.dart' show EnseignantVM;
import '../../core/tc_horloge/avertissement_fuseau.dart';
import '../../core/tc_horloge/horloge_vivante.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/tc_horloge/session_clock_vm.dart';
import '../../core/tc_parcours/port_travail_a_venir.dart';
import '../../core/theme/app_delais.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/video/pre_vol.dart' show seuilEntreeSalle;
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/fondu_contenu_profil.dart';
import '../../core/widgets/grille_bento.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/lumiere_autour.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/selecteur_profils.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../acces_finance/acces_finance.dart'
    show
        AvecEcrireAcademie,
        BandeauPlace,
        OuvertureSeances,
        accesEleveProvider,
        ouvertureSeances;
import '../acces_finance/bandeau_paiement_attendu.dart';
import '../acces_finance/carte_acces_finance.dart';
import '../cartes_eleve/carte_chemin.dart';
import '../cartes_eleve/carte_rendez_vous.dart';
import '../cartes_eleve/ouvrir_coran.dart';
import '../classe_tuteur/rejoindre_avec_eleve.dart';
import '../foyer/bandeau_a_verifier.dart' show paiementAVerifierDe;
import '../foyer/foyer_second_adulte.dart';
import '../foyer/invitation_conjoint.dart' show invitationRecueProvider;
import '../installer/installer_page.dart' show LienInstallerApplication;
import '../point_seance/carte_lecon.dart';
import '../semaine/lien_semaine.dart';
import '../suivi_foyer/bloc_compte_rendu.dart' show compteRenduFamilleProvider;
import 'ancre_horloge_serveur.dart';
import 'bandeau_blocage.dart';
import 'bascule_serveur.dart';
import 'bloc_seance.dart';
import 'carte_choisir_classe.dart';
import 'carte_classe_attente.dart';
import 'carte_classe_seance.dart';
import 'enfant_de_l_adresse.dart';
import 'feuille_autre_appareil.dart';
import 'ligne_bibliotheque_classe.dart';
import 'ligne_derniere_seance.dart';
import 'liste_preparation.dart';
import 'parcours_du_profil_choisi.dart';
import 'pile_a_faire.dart';
import 'salle_rejoignable.dart';
import 'seances_reportees_famille.dart';

/// Le bouton « Rejoindre » de l'Accueil du parent, epingle en bas de l'ecran au
/// telephone, au-dessus de la barre basse : sous le pouce, dans la moitie
/// basse, comme le bouton « Participer » de Meet. Le corps de l'Accueil le
/// publie ; la page le pose. Rien d'autre ne change de place : l'ordre du reste
/// de l'Accueil est celui d'avant.
final Provider<ValueNotifier<Widget?>> actionEpingleeAccueilProvider =
    Provider<ValueNotifier<Widget?>>((Ref ref) {
      final ValueNotifier<Widget?> epinglee = ValueNotifier<Widget?>(null);
      ref.onDispose(epinglee.dispose);
      return epinglee;
    });

/// Pose (ou retire, avec `null`) le bouton epingle, une fois l'image dessinee :
/// jamais pendant la construction.
void publierActionEpinglee(WidgetRef ref, Widget? action) {
  final ValueNotifier<Widget?> epinglee = ref.read(
    actionEpingleeAccueilProvider,
  );
  WidgetsBinding.instance.addPostFrameCallback((Duration _) {
    if (epinglee.value != null || action != null) epinglee.value = action;
  });
}

/// La classe courante d'un eleve (contrat K6), `null` s'il n'en a pas.
///
/// Un eleve n'a qu'une classe active a la fois (`groupe_membres_actif_uidx`,
/// `0017`) : la premiere suffit.
final FutureProviderFamily<ClasseFoyer?, String> classeDeLEleveProvider =
    FutureProvider.family<ClasseFoyer?, String>((
      Ref ref,
      String eleveId,
    ) async {
      final List<ClasseFoyer> classes = await ref
          .watch(portClassesFoyerProvider)
          .classesDe(eleveId);
      return classes.isEmpty ? null : classes.first;
    });

/// La cle de lecture d'une presence : une seance, un eleve.
typedef ClePresenceEleve = ({String seanceId, String eleveId});

/// La presence d'un eleve a une seance passee, lue **une fois** (une seance
/// close ne change plus d'etat toutes les vingt secondes, contrairement a la
/// salle). `null` : presence illisible ou absente, affichee comme inconnue.
final FutureProviderFamily<PresenceParticipant?, ClePresenceEleve>
presenceEleveProvider =
    FutureProvider.family<PresenceParticipant?, ClePresenceEleve>((
      Ref ref,
      ClePresenceEleve cle,
    ) async {
      final List<PresenceParticipant>? lignes = await ref
          .watch(servicePresenceProvider)
          .presence(cle.seanceId);
      return maPresence(lignes, cle.eleveId);
    });

/// L'Accueil du tuteur.
///
/// Ordre de lecture du mandat et des maquettes V1 / V2 : titre et notifications
/// (portes par la coquille), selecteur des profils eleves, prochaine seance du
/// profil selectionne, blocage eventuel, « Avant le prochain cours », «
/// Derniere seance ».
///
/// Une seule composition, la grille Bento partagee : une colonne sur telephone,
/// tuiles de tailles variees au-dela. Seul le format change la composition,
/// jamais le theme.
///
/// **Ce que l'ecran ne fait plus**, et ou la fonction vit desormais (une
/// fonction = un seul endroit) : « Assister » ; « Gerer le foyer » et les dates
/// d'acces ; le lien « Mes groupes » (remplace par « Voir la classe »).
class AccueilFamillePage extends ConsumerStatefulWidget {
  /// Cree l'Accueil.
  const AccueilFamillePage({
    super.key,
    this.horloge = DateTime.now,
    this.onOuvrirEspaceEleve,
    this.titulaireId,
  });

  /// La cle de la carte des finances du profil choisi.
  static const Key financesKey = Key('tuteur.accueil.finances');

  /// L'entree vers l'espace d'eleve du tuteur qui suit aussi des cours.
  static const Key espaceEleveKey = Key('tuteur.accueil.espaceEleve');

  /// Le lien discret « Utiliser un autre appareil » du titulaire sans appareil
  /// jumele (jamais une alerte).
  static const Key autreAppareilKey = Key('tuteur.accueil.autreAppareil');

  /// Le corps de l'Accueil (carte, pile « A faire », derniere seance,
  /// finances), a toute largeur : une colonne ou deux (L2).
  static const Key corpsKey = Key('tuteur.accueil.corps');

  /// Largeur minimale (texte 100 %) de la colonne de droite (pile « A faire »
  /// et « Avant le prochain cours ») pour que les deux colonnes s'ouvrent.
  static const double largeurMinColonneAFaire = 300;

  /// Le squelette de la page, tant que les lectures de la porte ne sont pas
  /// toutes arrivees.
  static const Key squeletteKey = Key('tuteur.accueil.squelette');

  /// La tuile « Rejoindre la salle avec {prenom} », salle ouverte (D6, R8).
  static const Key rejoindreKey = Key('tuteur.accueil.rejoindre');

  /// Ouvre l'espace d'eleve du tuteur qui suit aussi des cours. Nul : pas de
  /// lien (aucune action inerte, D9). Le routeur le donne quand la capacite
  /// « eleve autonome » est servie (`AccueilFamilleRelie`).
  final VoidCallback? onOuvrirEspaceEleve;

  /// L'identifiant du profil eleve du titulaire (le sien). Le lien « Ouvrir mon
  /// espace eleve » ne se montre que sous son profil, jamais sous celui d'un
  /// enfant.
  final String? titulaireId;

  /// L'horloge de l'appareil, **pour mesurer un ecoulement seulement** :
  /// l'instant affiche est l'instant serveur lu a l'ouverture, avance du
  /// temps ecoule depuis cette lecture. Injectable pour les tests.
  final DateTime Function() horloge;

  @override
  ConsumerState<AccueilFamillePage> createState() => _AccueilFamillePageEtat();
}

class _AccueilFamillePageEtat extends ConsumerState<AccueilFamillePage>
    with AncreHorlogeServeur<AccueilFamillePage> {
  @override
  DateTime Function() get horlogeAppareil => widget.horloge;

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<ProfilEleveFoyer>> profils = ref.watch(
      profilsElevesFoyerProvider,
    );
    final DateTime? maintenant = maintenantServeur();
    // L'invitation au forfait famille se glisse en tete quand elle existe :
    // elle fait partie de la meme porte que le reste (un seul squelette).
    final bool invitationArrivee = _arrivee(ref.watch(invitationRecueProvider));
    ref.listen<AsyncValue<int>>(profilsDemandeCreesProvider, (
      AsyncValue<int>? _,
      AsyncValue<int> lies,
    ) {
      if ((lies.value ?? 0) > 0) {
        ref.invalidate(elevesDuFoyerProvider);
      }
    });

    // H19-F (S1-07) : l'enfant regarde a un seul detenteur, la memoire ; une
    // ouverture de l'Accueil avec `?eleve=` le demande, un retour sur
    // l'onglet le garde, et l'adresse le dit (`EnfantDeLAdresse`).
    final Widget page = EnfantDeLAdresse(
      chemin: Routes.tuteurAccueil,
      builder: (BuildContext context, String? enfantDemande) => PageShell(
        titre: t.tuteur.accueil.titre,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // N2 (FA2) : une invitation au forfait famille attend la reponse,
            // en tete, meme quand le foyer est encore vide.
            if (invitationArrivee)
              AlertesSecondAdulte(
                aller: (String chemin) =>
                    unawaited(GoRouter.of(context).push<void>(chemin)),
                avecReprise: false,
              ),
            // L'appareil n'est pas a l'heure de la ville du foyer.
            const AvertissementFuseau(),
            BlocAsynchrone<List<ProfilEleveFoyer>>(
              // Tant que l'invitation n'est pas arrivee : l'attente, pas le vide.
              valeur: invitationArrivee
                  ? profils
                  : const AsyncValue<List<ProfilEleveFoyer>>.loading(),
              squelette: const _Squelette(),
              onReessayer: () => ref.invalidate(elevesDuFoyerProvider),
              vide: EtatSysteme(
                nature: NatureEtat.aucunResultat,
                titre: t.tuteur.accueil.foyerVideTitre,
                phrase: t.tuteur.accueil.foyerVidePhrase,
                libelleAction: t.tuteur.accueil.ajouterProfil,
                onAction: () => unawaited(
                  GoRouter.of(context).push<void>(Routes.tuteurAjouterEnfant),
                ),
              ),
              construire: (List<ProfilEleveFoyer> liste) => _Contenu(
                profils: liste,
                maintenantServeurUtc: maintenant,
                onOuvrirEspaceEleve: widget.onOuvrirEspaceEleve,
                titulaireId: widget.titulaireId,
                enfantDemande: enfantDemande,
              ),
            ),
          ],
        ),
      ),
    );
    // Le bouton « Rejoindre » epingle, s'il y en a un. Il a un fond plein et le
    // contenu lui reserve sa place en bas : rien ne passe sous lui.
    final AppPalette palette = AppPalette.of(context);
    return ValueListenableBuilder<Widget?>(
      valueListenable: ref.read(actionEpingleeAccueilProvider),
      builder: (BuildContext context, Widget? epinglee, Widget? _) {
        final double bas = MediaQuery.paddingOf(context).bottom;
        final double reserve = epinglee == null
            ? 0
            : AppTouchTarget.standard + 2 * AppSpacing.sm + AppSpacing.xs;
        return Stack(
          children: <Widget>[
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.only(bottom: reserve),
                child: page,
              ),
            ),
            if (epinglee != null)
              PositionedDirectional(
                start: 0,
                end: 0,
                // Au-dessus de la barre basse flottante et de la zone sure :
                // le corps de la page les compte deja dans son encart.
                bottom: bas,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.surfaceCanvas.background,
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.sm,
                    ),
                    child: epinglee,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// La forme de l'Accueil pendant la premiere lecture.
class _Squelette extends StatelessWidget {
  const _Squelette() : super(key: AccueilFamillePage.squeletteKey);

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Skeleton(hauteur: AppSpacing.respiration + AppSpacing.xxxl),
      Ecart.vXl,
      Skeleton(hauteur: AppSpacing.respiration * 4),
    ],
  );
}

/// La lecture est « arrivee » : une valeur, ou un echec. Jamais l'attente.
bool _arrivee(AsyncValue<Object?> v) => v.hasValue || v.hasError;

/// DEFAUT DU 11/11/2026 (directeur) : a la premiere arrivee ou apres un
/// rafraichissement, l'Accueil montrait un squelette, puis « aucune classe »,
/// puis les cartes de demande, puis le vrai contenu, chaque bloc rendant son
/// etat intermediaire des qu'il avait repondu.
///
/// **Une seule porte.** Tant que les lectures qui decident de la forme de
/// l'ecran pour le profil choisi ne sont pas arrivees, un seul squelette ;
/// ensuite UN rendu complet, qui apparait une seule fois en fondu court
/// (`BasculeEtat`, mouvement reduit respecte). Au changement de profil
/// l'affichage precedent reste jusqu'a l'arrivee des nouvelles lectures (le
/// selecteur, lui, suit le geste tout de suite) ; un rafraichissement qui
/// garde sa valeur ne ramene jamais le squelette. Aucune lecture de plus : ce
/// sont celles des blocs, regroupees.
class _Contenu extends ConsumerStatefulWidget {
  const _Contenu({
    required this.profils,
    required this.maintenantServeurUtc,
    required this.onOuvrirEspaceEleve,
    required this.titulaireId,
    required this.enfantDemande,
  });

  final List<ProfilEleveFoyer> profils;
  final DateTime? maintenantServeurUtc;
  final VoidCallback? onOuvrirEspaceEleve;
  final String? titulaireId;

  /// L'enfant que l'adresse vient de demander, pas encore le choix
  /// (`EnfantDeLAdresse`) ; nul : le choix de la session.
  final String? enfantDemande;

  @override
  ConsumerState<_Contenu> createState() => _ContenuEtat();
}

class _ContenuEtat extends ConsumerState<_Contenu> {
  /// Le profil dont le contenu est rendu ; nul avant la premiere ouverture.
  String? _affiche;

  /// Une lecture qui ne revient jamais ne garde pas l'ecran au squelette :
  /// passe le delai de requete, la porte s'ouvre sur ce qui est la.
  Timer? _delai;
  bool _force = false;

  @override
  void dispose() {
    _delai?.cancel();
    super.dispose();
  }

  /// Les lectures qui decident de la forme de l'ecran pour [eleveId].
  bool _lecturesPretes(String eleveId) {
    // Le selecteur montre l'etat court de chaque profil.
    for (final ProfilEleveFoyer p in widget.profils) {
      if (!_arrivee(ref.watch(prochaineSeanceProvider(p.eleveId)))) {
        return false;
      }
    }
    final AsyncValue<ClasseFoyer?> classe = ref.watch(
      classeDeLEleveProvider(eleveId),
    );
    final bool commun =
        _arrivee(classe) &&
        _arrivee(ref.watch(appareilsDuFoyerProvider)) &&
        _arrivee(ref.watch(accesEleveProvider(eleveId))) &&
        _arrivee(ref.watch(ancreServeurProvider)) &&
        _arrivee(ref.watch(parcoursFoyerProvider)) &&
        // Les cartes qui se glissent en tete quand elles ont quelque chose a
        // dire : leur arrivee ne pousse plus rien.
        _arrivee(ref.watch(demandesPresentationProvider)) &&
        _arrivee(ref.watch(accordsTitulaireProvider)) &&
        (ref.watch(portSuiviDemandesProvider) == null ||
            _arrivee(ref.watch(suiviDemandesProvider)));
    if (!commun) return false;
    final String? groupeId = classe.value?.classe.groupeId;
    if (groupeId != null &&
        !_arrivee(ref.watch(horlogeClasseVivanteProvider(groupeId)))) {
      return false;
    }
    final bool sansClasse =
        classe.value == null &&
        ref.watch(prochaineSeanceProvider(eleveId)).value == null;
    return !sansClasse || _arrivee(ref.watch(reglesAcademieProvider));
  }

  @override
  Widget build(BuildContext context) {
    // L'enfant choisi est dans l'adresse (`?eleve=`) : un rechargement le
    // garde. H19-F (S1-07) : la memoire de session est le seul detenteur du
    // choix ; l'adresse n'est lue qu'a une ouverture (`EnfantDeLAdresse`),
    // jamais a chaque redessin : le retour sur l'onglet ne defait plus le choix
    // fait dans Suivi.
    final String? memoire = ref.watch(selectionEleveProvider);
    final String? demande = widget.enfantDemande ?? memoire;
    final String choisi = profilRetenu(widget.profils, demande)!.eleveId;
    final bool pret = _force || _lecturesPretes(choisi);
    if (pret) {
      _delai?.cancel();
      _delai = null;
      _force = false;
      _affiche = choisi;
    } else {
      _delai ??= Timer(AppDelais.requeteMax, () {
        if (mounted) setState(() => _force = true);
      });
    }
    // Un profil qui n'est plus au foyer ne reste pas affiche.
    final String? montre =
        widget.profils.any((ProfilEleveFoyer p) => p.eleveId == _affiche)
        ? _affiche
        : null;
    if (montre == null) publierActionEpinglee(ref, null);
    return BasculeEtat(
      etat: montre == null,
      child: montre == null
          ? const _Squelette()
          : _CorpsAccueil(
              profils: widget.profils,
              eleveId: montre,
              selectionId: choisi,
              maintenantServeurUtc: widget.maintenantServeurUtc,
              onOuvrirEspaceEleve: widget.onOuvrirEspaceEleve,
              titulaireId: widget.titulaireId,
            ),
    );
  }
}

/// L'Accueil change a T-5 pile, pas jusqu'a 30 s plus tard (battement de
/// l'ancre). La bascule de la seance du profil (debut moins [seuilEntreeSalle],
/// comme `CadenceSeance`) arme un seul minuteur ; a son heure, le corps se
/// refait avec l'instant serveur de la bascule. Aucune lecture ajoutee.
class _CorpsAccueil extends ConsumerWidget {
  const _CorpsAccueil({
    required this.profils,
    required this.eleveId,
    required this.selectionId,
    required this.maintenantServeurUtc,
    required this.onOuvrirEspaceEleve,
    required this.titulaireId,
  });

  final List<ProfilEleveFoyer> profils;
  final String eleveId;
  final String selectionId;
  final DateTime? maintenantServeurUtc;
  final VoidCallback? onOuvrirEspaceEleve;
  final String? titulaireId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => BasculeEntreeEleves(
    eleveIds: <String>[eleveId],
    maintenantServeurUtc: maintenantServeurUtc,
    constructeur: (DateTime? maintenant) => _CorpsAccueilA(
      profils: profils,
      eleveId: eleveId,
      selectionId: selectionId,
      maintenantServeurUtc: maintenant,
      onOuvrirEspaceEleve: onOuvrirEspaceEleve,
      titulaireId: titulaireId,
    ),
  );
}

/// Le corps de l'Accueil pour le profil [eleveId] : tout ce qu'il lit est deja
/// arrive (`_Contenu` ouvre la porte), il ne rend donc aucun etat intermediaire.
class _CorpsAccueilA extends ConsumerWidget {
  const _CorpsAccueilA({
    required this.profils,
    required this.eleveId,
    required this.selectionId,
    required this.maintenantServeurUtc,
    required this.onOuvrirEspaceEleve,
    required this.titulaireId,
  });

  final List<ProfilEleveFoyer> profils;

  /// Le profil dont le contenu s'affiche.
  final String eleveId;

  /// Le profil que le selecteur montre choisi : il suit le geste tout de
  /// suite, le contenu suit quand ses lectures sont arrivees.
  final String selectionId;
  final DateTime? maintenantServeurUtc;
  final VoidCallback? onOuvrirEspaceEleve;
  final String? titulaireId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(monHorlogeProvider);
    final Gabarit gabarit = AppGabarit.de(context);
    final bool compact = gabarit == Gabarit.mobile;
    final ProfilEleveFoyer profil = profils.firstWhere(
      (ProfilEleveFoyer p) => p.eleveId == eleveId,
    );
    final GoRouter routeur = GoRouter.of(context);

    final AsyncValue<ClasseFoyer?> classe = ref.watch(
      classeDeLEleveProvider(eleveId),
    );
    final AsyncValue<SeanceFamille?> prochaine = ref.watch(
      prochaineSeanceProvider(eleveId),
    );
    final AsyncValue<SeanceFamille?> derniere = ref.watch(
      derniereSeanceProvider(eleveId),
    );
    final AsyncValue<List<AppareilAppaire>> appareils = ref.watch(
      appareilsDuFoyerProvider,
    );
    final String? groupeId = classe.value?.classe.groupeId;
    final AsyncValue<List<SlotAction>?>? travail = groupeId == null
        ? null
        : ref.watch(
            travailAVenirProvider((groupeId: groupeId, studentId: eleveId)),
          );
    final String? derniereId = derniere.value?.seanceId;
    final AsyncValue<PresenceParticipant?>? presence = derniereId == null
        ? null
        : ref.watch(
            presenceEleveProvider((seanceId: derniereId, eleveId: eleveId)),
          );

    // Le profil choisi lit aussi l'horloge de sa classe, comme sa carte ; le
    // selecteur ne dit pas « Prévue » au-dessus de « En direct ».
    Widget selecteurAvec(SessionClockVM? horloge) => SelecteurProfils(
      profils: <ProfilSelectionnable>[
        for (final ProfilEleveFoyer p in profils)
          _selectionnable(
            ref,
            p,
            horlogeClasse: p.eleveId == eleveId ? horloge : null,
          ),
      ],
      selectionId: selectionId,
      // L'adresse suit le choix (`EnfantDeLAdresse`, H19-F S1-07) : remplacee,
      // pas de marche de retour par enfant.
      onSelection: (String id) =>
          ref.read(selectionEleveProvider.notifier).choisir(id),
      onAjouter: () =>
          unawaited(routeur.push<void>(Routes.tuteurAjouterEnfant)),
    );
    final Widget selecteur = selecteurAvec(null);

    // Sous la rangee, et seulement quand le profil choisi est celui du
    // titulaire et que la capacite est servie. La rangee reste le premier bloc,
    // a la meme place pour tous.
    final VoidCallback? ouvrirEspace = onOuvrirEspaceEleve;
    final Widget? lienEspaceEleve =
        ouvrirEspace != null && titulaireId != null && eleveId == titulaireId
        ? Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: AccueilFamillePage.espaceEleveKey,
              libelle: t.tuteur.accueil.ouvrirEspaceEleve,
              onPress: ouvrirEspace,
              alignerEnDebut: true,
              annonceLien: true,
            ),
          )
        : null;

    final bool sansClasse =
        classe.hasValue &&
        classe.value == null &&
        prochaine.hasValue &&
        prochaine.value == null;
    // Une lecture groupee pour tout le foyer, et seulement quand l'application
    // a son serveur (sinon, la page d'avant).
    final AsyncValue<List<ClasseAttenteFoyer>>? attente =
        sansClasse && ref.watch(portClassesAttenteFoyerProvider) != null
        ? ref.watch(classesAttenteFoyerProvider)
        : null;
    // L'enfant choisi a un horaire a choisir ; une seule carte le dit
    // (CarteChoisirClasse), a la place du bloc du parcours et de « Aucune
    // classe pour ... », qui disaient la meme chose.
    final ParcoursApprenant? horaireAChoisir = ref
        .watch(parcoursFoyerProvider)
        .value
        ?.where(
          (ParcoursApprenant p) =>
              p.eleveId == eleveId &&
              etapeParcours(p) == EtapeParcours.horaireAChoisir,
        )
        .firstOrNull;
    // Entre deux profils, le contenu change par un fondu court
    // (FonduContenuProfil) ; le rond choisi, lui, est pris des le toucher. La
    // porte unique de la 422 reste la regle : `eleveId` (le contenu) ne change
    // que quand les donnees sont la ; `selectionId` suit le toucher. 432 : le
    // lien discret « Utiliser un autre appareil » reste fixe avec la rangee,
    // juste apres lienEspaceEleve ; seul le contenu du profil change. «
    // Installer l'application sur ce téléphone », fixe avec la rangée comme «
    // Utiliser un autre appareil », rendu seulement sur un téléphone où
    // l'application n'est pas installée. Comme lui, il s'efface devant «
    // Rejoindre » ou une alerte, qui restent en tête (lu a l'appel).
    bool lienInstaller = true;
    Widget contenuProfil(
      Widget rangee,
      List<Widget> contenu, {
      Widget? autreAppareil,
    }) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        rangee,
        ?lienEspaceEleve,
        ?autreAppareil,
        if (lienInstaller) const LienInstallerApplication(),
        FonduContenuProfil(
          profilId: eleveId,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: contenu,
          ),
        ),
      ],
    );
    final bool titulaire = titulaireId != null && eleveId == titulaireId;
    final Widget lienAutreAppareil = Align(
      alignment: AlignmentDirectional.centerStart,
      child: LienFleche(
        key: AccueilFamillePage.autreAppareilKey,
        libelle: t.tuteur.accueil.autreAppareil,
        // Le titulaire se connecte a son propre compte sur l'autre appareil,
        // sans jumelage (le serveur refuse d'appairer un compte tuteur).
        onPress: () => unawaited(ouvrirFeuilleAutreAppareil(context)),
        alignerEnDebut: true,
      ),
    );
    // Ce qui reste à payer passe avant tout, sous le choix de l'enfant : celui
    // qu'on regarde d'abord, puis les autres, sans les choisir un à un. Un
    // seul bouton plein : le premier, sauf à l'heure du cours.
    final List<ProfilEleveFoyer> endettes = <ProfilEleveFoyer>[
      for (final ProfilEleveFoyer p in <ProfilEleveFoyer>[
        profil,
        ...profils.where((ProfilEleveFoyer p) => p.eleveId != eleveId),
      ])
        if (paiementAttenduDe(ref, p.eleveId) != null) p,
    ];
    List<Widget> aPayer({bool enSecond = false}) => <Widget>[
      for (final ProfilEleveFoyer p in endettes)
        BandeauPaiementAttendu(
          key: ValueKey<String>('paiement-attendu-${p.eleveId}'),
          eleveId: p.eleveId,
          prenom: p.eleveId == titulaireId ? null : p.prenom,
          enSecond: enSecond || p != endettes.first,
          ecartApres: Ecart.vLg,
        ),
    ];
    if (sansClasse) {
      publierActionEpinglee(ref, null);
      return contenuProfil(selecteur, <Widget>[
        Ecart.vXl,
        ...aPayer(),
        // Ce qui attend un geste (demande, presentation, accord des visites,
        // WhatsApp) vit dans la pile « A faire », jamais empile au-dessus de la
        // carte.
        const PileAFaire(),
        // Place dans une classe qui attend son enseignant, l'eleve a sa classe
        // ; « Aucune classe » serait faux. Sur ordinateur, la carte prend la
        // place de la carte de la classe (une demi-grille, meme regle que la
        // grille des inscrits), jamais toute la largeur. Une grille a une seule
        // tuile la remplirait : la largeur se pose ici.
        if (blocAttenteARendre(attente, eleveId))
          LayoutBuilder(
            builder: (BuildContext _, BoxConstraints contraintes) {
              final double demi =
                  (contraintes.maxWidth - GrilleBento.ecart) / 2;
              final bool coteACote =
                  demi >=
                  largeurMinCarteClasse *
                      math.max(1, MediaQuery.textScalerOf(context).scale(1));
              return Align(
                alignment: AlignmentDirectional.topStart,
                child: SizedBox(
                  width: coteACote ? demi : contraintes.maxWidth,
                  child: BlocClasseAttente(
                    attente: attente!,
                    eleveId: eleveId,
                    prenom: profil.prenom,
                  ),
                ),
              );
            },
          )
        // Entree transitoire du questionnaire (revue C, M3 ; demande C-7) :
        // gardee tant que Fiche > Inscription n'est pas integree. Silencieuse
        // quand aucun apprenant n'a de parcours a suivre.
        else if (horaireAChoisir != null)
          PaiementDabord(
            du: endettes.isNotEmpty,
            child: CarteChoisirClasse(apprenant: horaireAChoisir),
          )
        else ...<Widget>[
          ParcoursDuProfilChoisi(eleveId: eleveId),
          EtatSysteme(
            nature: NatureEtat.aucunResultat,
            titre: t.tuteur.accueil.sansClasseTitre(prenom: profil.prenom),
            phrase: t.tuteur.accueil.sansClassePhrase(
              quePrenom: queDevant(profil.prenom),
            ),
            // DECISION-OFFRES-GROUPES-2026-10-09 : pas de catalogue.
            libelleAction: t.parcours.voirHoraires,
            onAction: () =>
                unawaited(routeur.push<void>(Routes.parcoursPour(eleveId))),
          ),
        ],
      ], autreAppareil: titulaire ? lienAutreAppareil : null);
    }

    final bool inscrit = classe.value != null || prochaine.value != null;
    // Le titulaire, qui suit lui-meme ses cours (son id est celui du profil,
    // jamais son role), entre en salle depuis cet appareil : le serveur ne
    // demande aucun appareil jumele (`autoriser_jeton_video`). Aucune alerte,
    // aucune lumiere rouge, il n'est jamais compte parmi les bloques ; un lien
    // discret et facultatif mene a l'appairage.
    final bool sansAppareil =
        inscrit &&
        appareils.hasValue &&
        !appareils.hasError &&
        aucunAppareilPret(appareils.requireValue, eleveId);
    final bool blocage = sansAppareil && !titulaire;

    // D6 et R8 : salle ouverte ou seance en direct, la tache immediate est d'y
    // entrer ; le bouton prend la place du blocage en tete (un seul bouton
    // plein, jamais un bouton dans la carte-lien).
    final SalleDeLEleve salle = ref.watch(
      salleDeLEleveProvider((
        eleveId: eleveId,
        maintenantServeurUtc: maintenantServeurUtc,
      )),
    );
    final SeanceFamille? seanceOuverte = salle.seance;
    final AccesBeneficiaire? acces = ref
        .watch(accesEleveProvider(eleveId))
        .value;
    // 31/12/2026 : ce qui reste a payer, dit au-dessus de la seance des
    // l'affectation ; il remplace alors le bandeau de la place fermee.
    final bool paiementAttendu = paiementAttenduDe(ref, eleveId) != null;
    final BandeauPlace? bandeauPlace =
        paiementAttendu && acces?.place == EtatPlace.suspenduPaiement
        ? null
        : BandeauPlace.pour(
            acces,
            prenom: profil.prenom,
            // Lu seulement quand le bandeau inviterait a payer.
            aVerifier: acces?.place == EtatPlace.suspenduPaiement
                ? paiementAVerifierDe(ref, eleveId)
                : null,
          );
    final bool rejoindre = salle.parSeance;
    final SessionClockVM? horlogeClasse = salle.horlogeClasse;
    final SeanceFamille? coursDuMoment = coursSansSeanceAvant(
      horlogeClasse,
      prochaine: prochaine.value,
      eleveId: eleveId,
      groupeId: groupeId,
      enseignant: classe.value?.classe.enseignant,
    );
    final AsyncValue<SeanceFamille?> seanceAffichee = coursDuMoment == null
        ? prochaine
        : AsyncValue<SeanceFamille?>.data(coursDuMoment);

    // D6 et R8 (24/10/2026) : salle ouverte ou seance en direct, la tache
    // immediate est d'y entrer ; le bouton reste dans sa propre carte, au-dessus
    // de celle de la seance (jamais un bouton dans la carte-lien, DASH-TUT-CTA
    // ; L2, question ouverte F-15 du 04/12 non tranchee). L'alerte d'acces ou
    // d'appareil, elle, ouvre la pile « A faire » (L2, R2 et R9).
    final Widget? actionSeance = rejoindre
        ? AppCard(
            key: AccueilFamillePage.rejoindreKey,
            marge: compact ? AppSpacing.lg : AppSpacing.xxl,
            child: BoutonRejoindreAvecEleve(
              // `parSeance` n'est vrai qu'avec une seance.
              seance: seanceOuverte!,
              eleve: profil,
              // De T-20 a T-5, « Essayer la camera et le micro ».
              essai: !salle.reellementOuverte(maintenantServeurUtc),
            ),
          )
        : salle.parClasse
        ? AppCard(
            key: AccueilFamillePage.rejoindreKey,
            marge: compact ? AppSpacing.lg : AppSpacing.xxl,
            child: BoutonRejoindreClasseAvecEleve(
              // `parClasse` n'est vrai qu'avec une Classe et son horloge.
              groupeId: groupeId!,
              sessionId: horlogeClasse!.sessionId,
              eleve: profil,
              essai: !salle.reellementOuverte(maintenantServeurUtc),
            ),
          )
        : null;
    // À l'heure du cours, entrer reste le geste de l'écran.
    final bool auCours =
        actionSeance != null && salle.reellementOuverte(maintenantServeurUtc);
    // Lot (B), 02/11/2026 : seances fermees pour paiement, la famille lit
    // pourquoi et peut payer d'ici (bandeau existant, « Payer »).
    final Widget? alerte = actionSeance != null
        ? null
        : bandeauPlace ??
              (blocage
                  ? BandeauBlocage(
                      prenom: profil.prenom,
                      onConnecter: () => unawaited(
                        routeur.push<void>(Routes.appairerPour(eleveId)),
                      ),
                    )
                  : null);
    final Widget? bandeau = actionSeance ?? alerte;
    // Au telephone (portrait), le bouton « Rejoindre » est epingle en bas de la
    // page, sous le pouce ; la carte ne le porte plus.
    final bool epingler =
        actionSeance != null &&
        // « Essayer la caméra » n'est pas épinglé devant un paiement dû.
        (endettes.isEmpty || auCours) &&
        compact &&
        MediaQuery.sizeOf(context).height >= AppGabarit.hauteurMinEpingle;

    final MaProgression? progression = ref
        .watch(maProgressionProvider(eleveId))
        .value;
    final SlotAction? aRevoir = premierTravail(travail?.value);
    void ouvrirCoran(int page) => ouvrirCoranALaPage(context, ref, page);
    void ouvrirSeance(String seanceId) => unawaited(
      routeur.push<void>(
        Uri(
          path: Routes.seancePour(seanceId),
          queryParameters: <String, String>{'eleve': eleveId},
        ).toString(),
      ),
    );
    // Ce que l'enseignant a dit de l'enfant a la derniere seance ; sans son
    // point de fin de seance, la carte « Derniere seance » reste.
    final AsyncValue<HistoriqueSeances?> historique = ref.watch(
      historiqueSeancesProvider(eleveId),
    );
    final LigneRendezVous? derniereFois = _derniereFois(
      historique.value,
      prenom: profil.prenom,
      maintenantServeurUtc: maintenantServeurUtc,
      onVoir: ouvrirSeance,
    );
    final LigneRendezVous? reprise = ligneReprise(
      progression,
      onPage: ouvrirCoran,
    );
    // « Reviser » ouvre le travail donne, la ou il s'ouvre dans la classe.
    final VoidCallback? ouvrirTravail = groupeId == null
        ? null
        : () => unawaited(
            routeur.push<void>(
              Uri(
                path: Routes.classeSousPage(groupeId, 'travail'),
                queryParameters: <String, String>{'eleve': eleveId},
              ).toString(),
            ),
          );
    void voirHistorique() => routeur.go(
      Uri(
        path: Routes.tuteurSuivi,
        queryParameters: <String, String>{'eleve': eleveId},
      ).toString(),
    );
    final Widget carte = CarteClasseSeance(
      key: ValueKey<String>('carte-classe-$eleveId'),
      profil: profil,
      classe: classe,
      seance: seanceAffichee,
      maintenantServeurUtc: maintenantServeurUtc,
      // La meme horloge que le bouton « Rejoindre la salle avec » ; la carte ne
      // dit plus « non confirmée » sous un bouton qui ouvre.
      horlogeClasse: horlogeClasse,
      compact: compact,
      lignes: <LigneRendezVous>[
        ?derniereFois,
        ?reprise,
        if (aRevoir != null)
          ligneTravail(aRevoir, ensemble: true, onReviser: ouvrirTravail),
      ],
      onVoirHistorique: derniereFois == null ? null : voirHistorique,
      onVoirClasse: (String id) => unawaited(
        routeur.push<void>(Routes.classePour(id, eleveId: eleveId)),
      ),
      onReessayerClasse: () => ref.invalidate(classeDeLEleveProvider(eleveId)),
      onReessayerSeance: () => ref.invalidate(prochaineSeanceProvider(eleveId)),
      // « Recharger » : l'instant serveur, la seance et l'horloge de la classe
      // se relisent (ouverture non verifiee a l'heure du cours).
      onRecharger: () {
        ref.invalidate(ancreServeurMesureeProvider);
        ref.invalidate(prochaineSeanceProvider(eleveId));
        if (groupeId != null) {
          ref.invalidate(horlogeClasseVivanteProvider(groupeId));
        }
      },
    );

    // Trois lumieres, toutes tirees d'etats que le serveur rend (voir
    // `signauxFamille`) ; l'arbitre n'en fait tourner qu'une seule par ecran.
    final bool fermees =
        ouvertureSeances(ref.watch(accesEleveProvider(eleveId)).value) ==
        OuvertureSeances.fermees;
    final AsyncValue<CompteRenduFamille>? cahier = derniereId == null
        ? null
        : ref.watch(
            compteRenduFamilleProvider((
              seanceId: derniereId,
              eleveId: eleveId,
            )),
          );
    final List<SignalAccueil<MotifFamille>> signaux = signauxFamille(
      // Le blocage n'est la tuile du haut que si la salle n'est pas rejoignable
      // : sinon la tuile est le bouton « Rejoindre ». De T-20 a T-5, seul
      // l'essai est ouvert ; la lueur verte attend T-5, comme le cercle Compte
      // et la Classe.
      salleRejoignable:
          salle.rejoignable && salle.reellementOuverte(maintenantServeurUtc),
      accesBloque:
          !salle.rejoignable &&
          (fermees ? bandeauPlace != null : (bandeauPlace == null && blocage)),
      maintenantServeurUtc: maintenantServeurUtc,
      debutProchaineUtc: prochaine.value?.debutUtc,
      travailAPreparer: travail?.value?.isNotEmpty ?? false,
      etatCahier: cahier?.value?.etat,
      debutDerniereUtc: derniere.value?.debutUtc,
    );

    final Widget? autreAppareil = titulaire && bandeau == null
        ? lienAutreAppareil
        : null;

    // Le premier travail est dans la carte du rendez-vous ; les autres restent
    // ici. « Reprendre le cours a… » n'y est pas quand « On reprend » le dit
    // deja : les deux viennent de deux lectures et diraient deux endroits.
    // Quand il n'y a rien d'autre, la section disparait.
    final AsyncValue<List<SlotAction>?>? autres = travail?.whenData(
      (List<SlotAction>? actions) => actions == null
          ? null
          : <SlotAction>[
              for (final SlotAction a in actions)
                if (a != aRevoir && (reprise == null || a.intention != null)) a,
            ],
    );
    // Jamais un titre seul : sans classe connue, rien a lire ; sans travail,
    // quand la carte de la lecon dit deja quoi revoir, rien a ajouter.
    final bool aucun = autres?.value?.isEmpty ?? false;
    final bool autresTravaux =
        autres != null &&
        (aRevoir == null
            ? !(aucun && ref.watch(leconDuJourProvider(eleveId)).value != null)
            : autres.value?.isNotEmpty ?? false);
    final Widget preparation = ListePreparation(
      travail: autres,
      onVoirTout: ouvrirTravail,
    );

    final Widget derniereSeance = LigneDerniereSeance(
      derniere: derniere,
      presence: presence,
      maintenantServeurUtc: maintenantServeurUtc,
      onVoirHistorique: voirHistorique,
      onDetails: ouvrirSeance,
      onReessayer: () => ref.invalidate(derniereSeanceProvider(eleveId)),
    );

    // Les finances du profil choisi en un geste (solde, prochain debit, ce
    // qu'il reste a financer). Aucun chiffre ici : la fiche Finances est la
    // seule lecture, et dit « pas encore publie » tant que le serveur ne rend
    // rien.
    // La version des magasins n'en a pas : elle ne montre aucun montant.
    final Widget? finances = VersionMagasin.active
        ? null
        : CarteAccesFinance(
            key: AccueilFamillePage.financesKey,
            titre: t.tuteur.accueil.financesTitre(
              dePrenom: deDevant(profil.prenom),
            ),
            phrase: t.tuteur.accueil.financesPhrase,
            onPress: () => unawaited(
              routeur.push<void>(
                Routes.ficheEleveSousPage(eleveId, 'finances'),
              ),
            ),
          );

    // L2 (maquettes famille, accueil.html) : sur ordinateur, deux colonnes ; a
    // gauche la carte de la seance (qui porte le temporaire) et la
    // Bibliotheque, a droite la pile « A faire » et « Avant le prochain cours »
    // ; dessous, la derniere seance et les finances. Sur telephone, une
    // colonne, dans cet ordre. Les deux colonnes ne s'ouvrent que si la carte
    // de la classe garde [largeurMinCarteClasse] x echelle du texte ; sinon
    // tout s'empile, comme sur tablette etroite.
    final double marge = compact ? AppSpacing.lg : AppSpacing.xxl;
    final double echelle = MediaQuery.textScalerOf(context).scale(1);
    final Widget? lumiereAction = actionSeance == null
        ? null
        : LumiereAutour(
            nature:
                lumierePourFamille(signaux, MotifFamille.acces) ??
                lumierePourFamille(signaux, MotifFamille.salle),
            // Pleine largeur : sinon la lueur, calee sur la tuile, se voit a
            // cote d'une carte plus etroite.
            child: SizedBox(width: double.infinity, child: actionSeance),
          );
    publierActionEpinglee(ref, epingler ? lumiereAction : null);
    final Widget colonneSeance = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (lumiereAction != null && !epingler) ...<Widget>[
          lumiereAction,
          Ecart.vLg,
        ],
        // La lumiere d'une section que la carte remplace passe a la carte : «
        // À préparer », puis « Cahier à lire ».
        LumiereAutour(
          nature:
              (autresTravaux
                  ? null
                  : lumierePourFamille(signaux, MotifFamille.preparer)) ??
              (derniereFois == null
                  ? null
                  : lumierePourFamille(signaux, MotifFamille.cahier)),
          child: carte,
        ),
        if (groupeId != null) ...<Widget>[
          Ecart.vMd,
          LienSemaine(libelle: t.semaine.titre, chemin: Routes.tuteurSemaine),
        ],
        // Sa lecon, telle que l'enfant l'ouvre ; rien sans lecon.
        CarteLecon(
          eleveId: eleveId,
          // Le titulaire qui suit ses propres cours est l'eleve : il dit
          // lui-meme qu'il a revise.
          prenom: titulaire ? null : profil.prenom,
          ecartAvant: Ecart.vXl,
        ),
        // Une seance que personne n'a donnee, et sa nouvelle date, sous la
        // carte de la seance ; rien sinon.
        BlocSeancesReporteesFamille(eleveId: eleveId),
        // PROFILS P2 : la Bibliotheque, sous la classe du profil choisi.
        const LigneBibliothequeClasse(),
      ],
    );
    final Widget? alerteEclairee = alerte == null
        ? null
        : LumiereAutour(
            nature:
                lumierePourFamille(signaux, MotifFamille.acces) ??
                lumierePourFamille(signaux, MotifFamille.salle),
            child: SizedBox(width: double.infinity, child: alerte),
          );
    final Widget pile = PileAFaire(
      alerte: alerteEclairee != null && (bandeauPlace?.avecEcrire ?? false)
          ? AvecEcrireAcademie(bandeau: alerteEclairee)
          : alerteEclairee,
    );
    final Widget cartePreparation = LumiereAutour(
      nature: lumierePourFamille(signaux, MotifFamille.preparer),
      child: AppCard(marge: marge, child: preparation),
    );
    final Widget colonnePreparation = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[pile, if (autresTravaux) cartePreparation],
    );
    final bool avecChemin = cheminAMontrer(progression);
    Widget chemin({required bool grille}) =>
        CarteChemin(eleveId: eleveId, prenom: profil.prenom, grille: grille);
    final Widget? colonneDerniere =
        derniereFois != null ||
            (historique.isLoading &&
                !historique.hasValue &&
                !historique.hasError)
        ? null
        : LumiereAutour(
            nature: lumierePourFamille(signaux, MotifFamille.cahier),
            child: AppCard(marge: marge, child: derniereSeance),
          );
    lienInstaller = bandeau == null;
    return contenuProfil(selecteurAvec(horlogeClasse), <Widget>[
      Ecart.vXl,
      ...aPayer(enSecond: auCours),
      PaiementDabord(
        du: endettes.isNotEmpty,
        child: LayoutBuilder(
          builder: (BuildContext _, BoxConstraints contraintes) {
            // Gauche 3/5, droite 2/5 : la carte garde la plus grande place, et la
            // colonne de droite garde de quoi lire sa pile.
            final double utile = contraintes.maxWidth - GrilleBento.ecart;
            final bool colonnes =
                utile * 2 / 5 >=
                AccueilFamillePage.largeurMinColonneAFaire *
                    math.max(1, echelle);
            if (!colonnes) {
              return Column(
                key: AccueilFamillePage.corpsKey,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  colonneSeance,
                  if (avecChemin) ...<Widget>[Ecart.vXl, chemin(grille: false)],
                  Ecart.vXl,
                  colonnePreparation,
                  if (colonneDerniere != null) ...<Widget>[
                    Ecart.vXl,
                    colonneDerniere,
                  ],
                  if (finances != null) ...<Widget>[Ecart.vXl, finances],
                  // Le bouton épinglé couvre le bas de la page : la fin du
                  // contenu se lit au-dessus de lui (E06).
                  if (epingler)
                    const SizedBox(height: AppSpacing.respiration * 2),
                ],
              );
            }
            return Column(
              key: AccueilFamillePage.corpsKey,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(flex: 3, child: colonneSeance),
                    const SizedBox(width: GrilleBento.ecart),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (avecChemin) ...<Widget>[
                            chemin(grille: true),
                            Ecart.vXl,
                          ],
                          colonnePreparation,
                        ],
                      ),
                    ),
                  ],
                ),
                if (colonneDerniere != null || finances != null) ...<Widget>[
                  Ecart.vXl,
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (colonneDerniere != null)
                        Expanded(flex: 3, child: colonneDerniere)
                      else
                        Expanded(flex: 3, child: finances!),
                      const SizedBox(width: GrilleBento.ecart),
                      if (finances == null || colonneDerniere == null)
                        const Spacer(flex: 2)
                      else
                        Expanded(flex: 2, child: finances),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ),
    ], autreAppareil: autreAppareil);
  }

  /// Un profil du selecteur : prenom, portrait, et l'etat court calcule
  /// **par la meme fonction** que la carte ([AffichageSeance]).
  ProfilSelectionnable _selectionnable(
    WidgetRef ref,
    ProfilEleveFoyer p, {
    SessionClockVM? horlogeClasse,
  }) {
    final AsyncValue<SeanceFamille?> seance = ref.watch(
      prochaineSeanceProvider(p.eleveId),
    );
    final String? photo = ref.watch(photoPersonneProvider(p.eleveId)).value;
    final e = t.tuteur.accueil.etatCourt;

    // Une relecture ratee ne remplace pas un ecran deja juste ; un refus, oui.
    if (erreurARemplacer(seance)) {
      return ProfilSelectionnable(
        id: p.eleveId,
        prenom: p.prenom,
        etat: e.illisible,
        urlPhoto: photo,
      );
    }
    if (!seance.hasValue) {
      return ProfilSelectionnable(
        id: p.eleveId,
        prenom: p.prenom,
        etat: t.commun.chargement,
        urlPhoto: photo,
      );
    }
    final SeanceFamille? prochaine = seance.value;
    if (prochaine == null) {
      return ProfilSelectionnable(
        id: p.eleveId,
        prenom: p.prenom,
        etat: e.aucune,
        urlPhoto: photo,
        point: PointStatut.neutre,
      );
    }
    AffichageSeance lire({bool enseignantEnClasse = false}) =>
        AffichageSeance.depuis(
          prochaine,
          maintenantServeurUtc: maintenantServeurUtc,
          horlogeClasse: horlogeClasse,
          enseignantEnClasse: enseignantEnClasse,
        );
    final AffichageSeance affichage = lire(
      enseignantEnClasse: enseignantLuEnClasse(ref, lire().seanceASuivre),
    );
    return ProfilSelectionnable(
      id: p.eleveId,
      prenom: p.prenom,
      etat: affichage.etatCourt,
      urlPhoto: photo,
      point: affichage.point,
      enDirect: affichage.etatPastille == EtatPastilleSeance.enDirect,
      annulee: affichage.etatPastille == EtatPastilleSeance.annulee,
    );
  }
}

/// « La dernière fois, lundi · Yasmine a suivi », d'apres le point de fin de
/// seance ; nulle sans point, ou pour une seance manquee.
LigneRendezVous? _derniereFois(
  HistoriqueSeances? historique, {
  required String prenom,
  required DateTime? maintenantServeurUtc,
  required ValueChanged<String> onVoir,
}) {
  final SeancePassee? s = historique?.seances.firstOrNull;
  final ReponsePoint? reponse = s?.reponse;
  if (s == null || reponse == null) return null;
  final c = t.cartesEleve;
  final bool aRenforcer = reponse == ReponsePoint.aRenforcer;
  final DateTime le = chezMoi(s.debut);
  // L'instant du serveur, jamais celui de l'appareil ; sans lui, la date
  // entiere, toujours vraie.
  final String jour =
      maintenantServeurUtc != null &&
          maintenantServeurUtc.difference(s.debut).inDays < 6
      ? t.disponibilites.joursLongs[le.weekday - 1]
      : jourDuCours(le);
  return LigneRendezVous(
    cle: 'derniere-fois',
    titre: c.derniereFois(jour: jour),
    valeur: aRenforcer ? c.revoirVu : c.aSuivi(prenom: isolerSens(prenom)),
    pastille: aRenforcer
        ? StatusPill(
            libelle: t.pointSeance.aRenforcer,
            ton: TonEtat.avertissement,
          )
        : null,
    lien: c.voir,
    libelleLecteur: c.voirLecteur,
    onLien: () => onVoir(s.seanceId),
  );
}

/// Le cours du moment d'une Classe, tire de son horloge ([horloge], lue sur le
/// serveur par `horloge_classe`), quand sa seance n'existe pas encore et qu'il
/// passe avant [prochaine]. `null` sinon : la carte garde la prochaine seance
/// creee.
///
/// La seance rendue n'a pas d'identifiant (`seanceId` vide) : la carte ne fait
/// que l'afficher ; « Rejoindre » passe par l'horloge et le concierge
/// (`BoutonRejoindreClasseAvecEleve`).
SeanceFamille? coursSansSeanceAvant(
  SessionClockVM? horloge, {
  required SeanceFamille? prochaine,
  required String eleveId,
  required String? groupeId,
  EnseignantVM? enseignant,
}) {
  if (horloge == null || horloge.sessionId != null) return null;
  if (prochaine != null && !horloge.debutUtc.isBefore(prochaine.debutUtc)) {
    return null;
  }
  return SeanceFamille(
    seanceId: '',
    eleveId: eleveId,
    groupeId: groupeId,
    debutUtc: horloge.debutUtc,
    finPrevueUtc: horloge.finPrevueUtc,
    statutServeur: StatutSeance.planifiee,
    fenetre: FenetreSeance(
      debutUtc: horloge.debutUtc,
      finPrevueUtc: horloge.finPrevueUtc,
      fenetreAcces: horloge.fenetreAcces,
      graceApresFin: horloge.graceApresFin,
    ),
    heureFoyer: horloge.horlogeUtilisateur,
    heureGroupe: horloge.horlogeContrepartie,
    enseignant:
        prochaine?.enseignant ??
        EnseignantSeance(
          prenom: enseignant?.nomAffichage ?? '',
          titre: enseignant?.titre,
          clePhoto: enseignant?.photoUrlOuCle,
          pays: enseignant?.pays,
        ),
  );
}
