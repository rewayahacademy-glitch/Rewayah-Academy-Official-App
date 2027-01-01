import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/age_eleve.dart' show portAgeEleveProvider;
import '../../core/accessibilite/signaler_manque.dart';
import '../../core/capacites/port_acces_foyer.dart';
import '../../core/domain/enums.dart' show StatutSeance;
import '../../core/fraicheur/relectures_accueil.dart';
import '../../core/i18n/cle_audio.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres/moteur_livres.dart';
import '../../core/planning/cours_du_moment.dart';
import '../../core/planning/journee.dart';
import '../../core/planning/service_planning.dart';
import '../../core/point_seance/lecon_du_jour.dart';
import '../../core/priere/horaires_priere.dart';
import '../../core/priere/pause_prevue.dart';
import '../../core/priere/service_priere.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/billet_salle.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/routes.dart';
import '../../core/salle_attente/ligne_enseignant_en_classe.dart';
import '../../core/seance_annulee/motif_annulation.dart';
import '../../core/session/session_controleur.dart';
import '../../core/tc_groupe/group_summary_vm.dart' show EnseignantVM;
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_groupe/port_groupes.dart' show groupeProvider;
import '../../core/tc_groupe/rejoindre_classe.dart';
import '../../core/tc_horloge/cadence_seance.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/video/pre_vol.dart'
    show seuilOuvertureSalle, seuleAvantSalleOuverte;
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/audio_label.dart';
import '../../core/widgets/bento_tile.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/ornement_marque.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/raccourci_tactile.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../acces_finance/acces_finance.dart';
import '../accueil_famille/seances_reportees_famille.dart';
import '../attente_classe/carte_suivi_attente.dart';
import '../attente_classe/suivi_attente_page.dart' show CheminsAttente;
import '../cartes_eleve/ouvrir_coran.dart';
import '../point_seance/carte_lecon.dart';
import '../salle/annuaire_seance.dart' show AnnuaireSeance;

/// Les six etats sont ceux que la fiche produit tabule, dans son ordre : cours
/// dans plus d'une heure, cours dans moins de cinq minutes, cours en direct,
/// aucun cours aujourd'hui, seance annulee, hors ligne.
enum EtatAccueilEleve {
  /// Un cours plus tard dans la journee.
  ///
  /// La fiche nomme « plus d'une heure » et « moins de cinq minutes » : elle
  /// donne **un seul seuil**, celui de l'imminence. Cet etat couvre donc tout
  /// le reste de la journee, et non la seule tranche au-dela d'une heure.
  coursPlusTard,

  /// Le cours commence dans moins de [seuilImminence].
  coursImminent,

  /// Le cours a commence : c'est le seul etat qui porte « Rejoindre ».
  coursEnDirect,

  /// Rien aujourd'hui. Le prochain cours s'exprime en jours, jamais en date.
  aucunCoursAujourdhui,

  /// Le cours attendu n'aura pas lieu. Aucune explication technique.
  seanceAnnulee,

  /// Un cours en direct, sans reseau pour y entrer.
  ///
  /// L'ecran reste identique : le bloc « Rejoindre » dit l'attente de
  /// l'entree a l'appui (jamais grise, BOUTONS-GRISES-1) et gagne le
  /// pictogramme d'attente.
  horsLigne,
}

/// La cle du bloc qui pulse.
///
/// Le retour tactile de `Pressable` est lui aussi un `ScaleTransition` : sans
/// cette cle, un test ne distinguerait pas la pulsation du bloc imminent de
/// l'echelle d'un bouton ordinaire, et croirait mesurer l'une en mesurant
/// l'autre.
@visibleForTesting
const Key clePulsationImminente = Key('elv02-pulsation');

/// A partir de quand un cours est imminent.
///
/// Seul seuil de la fiche produit. Il vit ici et non dans l'ecran : c'est lui
/// qui fait basculer le bloc en violet, et un test doit pouvoir le nommer.
const Duration seuilImminence = Duration(minutes: 5);

/// Vrai quand la salle du cours a venir est deja ouverte : de
/// [seuilOuvertureSalle] avant le debut (le seuil unique, celui du serveur,
/// `join_window_minutes`) jusqu'au debut. « Rejoindre » parait alors sur le
/// bloc du cours a venir, sans la pastille « En direct », qui attend le debut.
bool salleOuverteAvantDebut(Seance? prochain, DateTime maintenant) =>
    prochain != null &&
    !prochain.enCoursA(maintenant) &&
    maintenant.isBefore(prochain.debut) &&
    !maintenant.isBefore(prochain.debut.subtract(seuilOuvertureSalle));

/// Vrai quand un cours du jour, ni annule ni manque, est deja passe.
bool coursDuJourPasse(List<Seance> seances, DateTime maintenant) => seances.any(
  (Seance s) =>
      _memeJour(s.debut, maintenant) &&
      !maintenant.isBefore(s.fin) &&
      ((s.statut?.seRejoint ?? false) || s.statut == StatutSeance.terminee),
);

/// L'etat du bloc principal, a un instant donne.
///
/// Fonction pure, comme `deciderRedirection` : les six etats se verifient sans
/// monter d'ecran. [prochain] vient de `coursARejoindre`, qui ecarte deja les
/// seances annulees, et [annulee] de `seanceAnnuleeDuJour`.
///
/// **Une annulation ne passe devant que si elle vient avant.** Un enfant dont le
/// cours de dix heures est annule et qui en a un autre a dix-sept heures doit
/// lire l'annulation le matin, puis son cours l'apres-midi : c'est toujours le
/// prochain rendez-vous, tenu ou non, qui occupe le bloc.
EtatAccueilEleve etatAccueilEleve({
  required Seance? prochain,
  required Seance? annulee,
  required DateTime maintenant,
  required bool horsLigne,
}) {
  if (annulee != null &&
      (prochain == null || annulee.debut.isBefore(prochain.debut))) {
    return EtatAccueilEleve.seanceAnnulee;
  }
  if (prochain == null) {
    return EtatAccueilEleve.aucunCoursAujourdhui;
  }
  if (prochain.enCoursA(maintenant)) {
    return horsLigne
        ? EtatAccueilEleve.horsLigne
        : EtatAccueilEleve.coursEnDirect;
  }
  // Un cours de 00:10 ouvre sa salle la veille a 23:50 : il est alors le
  // cours a venir, pas un cours d'un autre jour.
  if (!_memeJour(prochain.debut, maintenant) &&
      !salleOuverteAvantDebut(prochain, maintenant)) {
    return EtatAccueilEleve.aucunCoursAujourdhui;
  }
  return prochain.avantDebut(maintenant) <= seuilImminence
      ? EtatAccueilEleve.coursImminent
      : EtatAccueilEleve.coursPlusTard;
}

/// **Deux blocs, rien d'autre.** En mode enfant, aucune navigation : l'ecran
/// est le produit. Le premier bloc dit ce qui vient, dans ses six etats ; le
/// second, permanent, mene au Coran.
///
/// Les interruptions de priere prevues pendant le cours du jour sont annoncees
/// **ici, avant le cours** et non decouvertes pendant. En mode enfant par un
/// pictogramme et un libelle parle, en mode standard en clair.
class AccueilElevePage extends ConsumerStatefulWidget {
  /// Cree l'accueil de l'eleve.
  const AccueilElevePage({super.key, this.horloge = DateTime.now});

  /// D'ou vient l'instant courant.
  ///
  /// Injectable pour la meme raison que le `maintenant` de
  /// `deciderRedirection` : les six etats de cet ecran se distinguent par des
  /// minutes, et un test qui lirait l'horloge de la machine changerait de
  /// resultat selon l'heure a laquelle la CI le lance. En production, c'est
  /// `DateTime.now`.
  final DateTime Function() horloge;

  @override
  ConsumerState<AccueilElevePage> createState() => _AccueilElevePageEtat();
}

class _AccueilElevePageEtat extends ConsumerState<AccueilElevePage>
    with CadenceSeanceEtat {
  @override
  DateTime lireCadence() => widget.horloge();

  @override
  Widget build(BuildContext context) {
    ref.watch(monHorlogeProvider);
    final AsyncValue<List<Seance>> seances = ref.watch(seancesProvider);
    // Une seance prevue, les polices du Coran se prechargent avant l'appel
    // (tache de fond, appareil libre, jamais pendant l'appel).
    if (seances.value?.isNotEmpty ?? false) prechargerLivresAvantSeance(ref);
    // Defaut du 30/10/2026 : le cours du moment d'une Classe dont la seance
    // n'existe pas encore (Classe nee pendant son creneau). Une lecture
    // absente ou en echec n'ajoute rien : les seances deja creees restent.
    final List<Map<String, dynamic>> coursDuMoment =
        ref.watch(coursDuMomentProvider).value ??
        const <Map<String, dynamic>>[];
    // Le compte a rebours se lit en minutes, comme celui de `ENS-02` ; les
    // bascules (ouverture de la salle a T-20, debut, fin) se voient a
    // l'instant exact, sans recharger : un seul minuteur, rearme sur la
    // prochaine (`CadenceSeanceEtat`).
    suivreBascules(<DateTime>[
      for (final Seance s in avecCoursSansSeanceEleve(
        seances.value ?? const <Seance>[],
        coursDuMoment,
      ))
        ...basculesSeance(s.debut, s.fin),
    ]);
    final DateTime maintenant = maintenantCadence;

    // Lu par `value`, jamais par le type d'execution de l'AsyncValue : Riverpod
    // relance un provider en echec et repasse par AsyncLoading. Tant que la
    // reponse manque, l'appareil est repute en ligne.
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;

    // Pendant la relecture lancee par « Reessayer », Riverpod garde l'erreur
    // precedente (`hasError` reste vrai, `isLoading` monte) : le message et le
    // Coran restent a l'ecran, seul le bouton dit qu'il travaille.
    final bool echec = seances.hasError && !seances.hasValue;

    if (!echec && !seances.hasValue && seances.isLoading) {
      // L'attente a la forme de ce qui arrive : des 600 points, deux cartes
      // cote a cote.
      return PageShell(
        child: AppGabarit.de(context) == Gabarit.mobile
            ? const Skeleton.liste(lignes: 2)
            : const Skeleton.grille(),
      );
    }

    final List<Seance> toutes = avecCoursSansSeanceEleve(
      seances.value ?? const <Seance>[],
      coursDuMoment,
    );
    final Seance? prochain = coursARejoindre(toutes, maintenant);
    final Seance? annulee = seanceAnnuleeDuJour(toutes, maintenant);
    final EtatAccueilEleve etat = etatAccueilEleve(
      prochain: prochain,
      annulee: annulee,
      maintenant: maintenant,
      horsLigne: horsLigne,
    );

    // La pause de priere que le serveur a placee dans CE cours : une seule
    // lecture pour l'eleve, son tuteur et l'enseignant, donc la meme minute
    // (invariant I8). Aucune heure n'est calculee ici, et le lieu de
    // l'enseignant ne voyage jamais jusqu'a l'eleve.
    final AsyncValue<PausePrevue?> pause = prochain == null || prochain.aCreer
        ? const AsyncValue<PausePrevue?>.data(null)
        : ref.watch(pausePrevueProvider(prochain.id));

    // **Toujours annoncee, sans condition d'etat.** Une regle qui n'annoncerait
    // la pause que le jour du cours se lirait bien et se verifierait mal :
    // l'enfant qui ouvre son ecran la veille apprendrait la pause le lendemain,
    // ce qui est exactement la surprise que l'ADR-017 refuse.
    final List<InterruptionPriere> interruptions = interruptionsDe(pause.value);

    // L'acces de l'eleve connecte : seances ouvertes, essai ou fermees, jamais
    // une cause ni un montant. Lu borne a sa session : l'acces des freres et
    // soeurs n'est jamais charge ici. Une lecture absente ou en echec ne change
    // rien a l'ecran (port neutre en production) : Rejoindre ne disparait que
    // sur un « ferme » explicite, et jamais selon un solde, que ce port ne
    // porte pas. L'enfant ne voit que l'etat « ferme », jamais « Essai : n/2 »
    // ni « Accès actif ».
    // Lu meme sans cours prevu : une entree fermee se dit toujours (directeur,
    // 01/01/2027).
    final AsyncValue<AccesBeneficiaire?> acces = ref.watch(
      accesAppelantProvider,
    );
    final bool accesFerme =
        ouvertureSeances(acces.value) == OuvertureSeances.fermees;
    // Tant que l'acces se lit, Rejoindre reste present sans entrer : un bouton
    // actif qui disparaitrait ensuite serait une promesse retiree.
    final bool accesEnLecture = accesEnAttente(acces);

    final String? moi = ref.watch(portLeconProvider) == null
        ? null
        : ref.watch(sessionProvider).profileId;
    final AsyncValue<LeconDuJour?>? lecture = moi == null
        ? null
        : ref.watch(leconDuJourProvider(moi));
    // Illisible, la carte le dit ; sans lecon, l'accueil ne change pas.
    final Widget? lecon =
        lecture == null || (!lecture.hasError && lecture.value == null)
        ? null
        : CarteLecon(
            tutoiement:
                AppMetriques.of(context).estEnfant ||
                ref.read(portAgeEleveProvider).ageDeLEleve().tutoiement,
          );

    // Appareil d'un eleve (27/10/2026) : la veille temps reel reste la source ;
    // en secours, une relecture au retour dans l'application, puis une seule
    // programmee avant la seance connue et a son debut (aucune minuterie
    // fixe, decision du directeur du 29/10/2026).
    return RelecturesAccueil(
      relire: () => ref
        ..invalidate(seancesProvider)
        ..invalidate(coursDuMomentProvider),
      instants: prochain == null
          ? const <DateTime>[]
          : <DateTime>[...basculesSeance(prochain.debut, prochain.fin).take(3)],
      horloge: widget.horloge,
      // `PageShell` porte le fond creme, la gouttiere du gabarit courant, la
      // colonne centree et bornee a 1200 et le bandeau hors ligne. L'ecran ne
      // rend plus que ses deux blocs.
      child: PageShell(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Le suivi de l'attente de la classe en tete, silencieux sans
            // demande.
            const CarteSuiviAttente(chemins: CheminsAttente.enfant),
            // Une lecture en echec n'est jamais « pas de cours
            // aujourd'hui ». Le bloc dit que les cours manquent et
            // propose de relire ; le Coran, lu ailleurs, reste en place.
            // Une erreur apres une valeur deja lue garde cette valeur :
            // l'eleve voit encore son prochain cours plutot qu'un
            // message. Hors ligne, le bloc dit la cause par sa nature
            // (K-59, m2).
            if (accesFerme) ...<Widget>[
              BandeauAccesFerme(acces: acces.value),
              Ecart.vLg,
            ],
            _DeuxBlocs(
              premier: echec
                  ? EtatSysteme(
                      key: const ValueKey<String>('accueil-eleve-erreur'),
                      nature: horsLigne
                          ? NatureEtat.horsLigne
                          : NatureEtat.echecServeur,
                      // Hors ligne se dit une fois : le « wifi barre »
                      // est celui du bandeau de `PageShell` ; sous lui,
                      // le bloc prend l'attente (sablier).
                      icone: horsLigne ? AppIcons.attente : null,
                      // Le titre commun hors ligne vouvoie ; l'accueil
                      // eleve tutoie.
                      titre: horsLigne
                          ? t.eleve.accueil.erreurCoursHorsLigneTitre
                          : null,
                      phrase: t.eleve.accueil.erreurCours,
                      onAction: () => ref.invalidate(seancesProvider),
                      actionEnCours: seances.isLoading,
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        _BlocPrincipal(
                          etat: etat,
                          prochain: prochain,
                          // Le motif de la seance annulee du jour, a « tu »
                          // pour l'enfant (mineur ou Interface guidee, la
                          // regle de `entrerEnSalleEleve`).
                          motifAnnulee: annulee?.motifAnnulation?.phrase(
                            pour:
                                AppMetriques.of(context).estEnfant ||
                                    ref
                                        .read(portAgeEleveProvider)
                                        .ageDeLEleve()
                                        .tutoiement
                                ? LecteurMotif.enfant
                                : LecteurMotif.famille,
                          ),
                          vientDeFinir: coursDuJourPasse(toutes, maintenant),
                          interruptions: interruptions,
                          maintenant: maintenant,
                          horsLigne: horsLigne,
                          accesFerme: accesFerme,
                          accesEnLecture: accesEnLecture,
                        ),
                        // Un cours que personne n'a donne, et sa nouvelle date.
                        const BlocSeancesReporteesFamille.lesMiennes(),
                      ],
                    ),
              // La derniere lecon, a relire ou a rattraper, avant le chemin ;
              // rien sans lecon.
              milieu: switch ((lecon, enfantAvecChemin(ref))) {
                (null, null) => null,
                (null, final String e) => CheminDeLEnfant(eleveId: e),
                (final Widget l, null) => l,
                (final Widget l, final String e) => _DeuxBlocs._pile(<Widget>[
                  l,
                  CheminDeLEnfant(eleveId: e),
                ]),
              },
              second: const _BlocCoran(),
            ),
            // La signature de la marque, une fois, au pied.
            Ecart.vXxl,
            const Center(child: OrnementMarque.signature()),
          ],
        ),
      ),
    );
  }
}

/// Les deux blocs de l'accueil : l'un sous l'autre au telephone, cote a cote
/// des qu'une tablette ou un ordinateur en a la place. Seul sur sa rangee, un
/// bloc de telephone s'etirait sur toute la page.
class _DeuxBlocs extends StatelessWidget {
  const _DeuxBlocs({required this.premier, required this.second, this.milieu});

  final Widget premier;
  final Widget second;

  /// La lecon et le chemin de l'enfant, bien plus hauts que les deux blocs :
  /// entre eux au telephone, seuls dans la seconde colonne ensuite.
  final Widget? milieu;

  static Widget _pile(List<Widget> cartes) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      for (final (int i, Widget c) in cartes.indexed) ...<Widget>[
        if (i > 0) Ecart.vXl,
        c,
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    final Widget? milieu = this.milieu;
    if (milieu == null) {
      return GrilleCartes(
        colonnesMax: 2,
        ecartRangees: AppSpacing.xl,
        children: <Widget>[premier, second],
      );
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints place) =>
          AppGabarit.colonnes(
                place.maxWidth,
                MediaQuery.textScalerOf(context),
              ) <
              2
          ? _pile(<Widget>[premier, milieu, second])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: _pile(<Widget>[premier, second])),
                Ecart.hLg,
                Expanded(child: milieu),
              ],
            ),
    );
  }
}

/// Le premier des deux blocs, dans l'un de ses six etats.
class _BlocPrincipal extends StatelessWidget {
  const _BlocPrincipal({
    required this.etat,
    required this.prochain,
    required this.interruptions,
    required this.maintenant,
    this.motifAnnulee,
    this.vientDeFinir = false,
    this.horsLigne = false,
    this.accesFerme = false,
    this.accesEnLecture = false,
  });

  final EtatAccueilEleve etat;
  final Seance? prochain;

  /// Pourquoi la seance annulee du jour n'a pas lieu, deja en mots, ou `null`.
  final String? motifAnnulee;

  /// Le cours du jour est passe : « Pas de cours aujourd'hui » serait faux.
  final bool vientDeFinir;
  final List<InterruptionPriere> interruptions;
  final DateTime maintenant;

  /// Sans reseau : « Rejoindre », salle ouverte avant le debut, dit l'attente.
  final bool horsLigne;

  /// Seances fermees : Rejoindre n'est pas rendu.
  final bool accesFerme;

  /// L'acces se lit encore : Rejoindre dit d'attendre un instant.
  final bool accesEnLecture;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final bool imminent = etat == EtatAccueilEleve.coursImminent;
    final bool mouvementReduit = AppMouvement.mouvementReduit(context);

    // **Une seule zone pleine par ecran** : le bloc imminent, et lui seul. Le
    // cours en direct redevient une carte normale avec sa pastille verte et son
    // bouton d'entree en `surfacePrimary`. Une paire dit sur quoi elle s'ecrit
    // : les styles des enfants la traversent par `applyTo`.
    final AppColorPair paire = imminent
        ? palette.surfacePrimary
        : palette.surfaceRaised;

    final Widget tuile = BentoTile(
      surface: imminent ? palette.surfacePrimary : null,
      // Sous mouvement reduit, la pulsation disparait et une bordure
      // `borderStrong` fixe porte a sa place l'information d'imminence.
      contourFort: imminent && mouvementReduit,
      child: switch (etat) {
        EtatAccueilEleve.coursPlusTard ||
        EtatAccueilEleve.coursImminent => _CoursAVenir(
          seance: prochain!,
          paire: paire,
          interruptions: interruptions,
          maintenant: maintenant,
          salleOuverte: salleOuverteAvantDebut(prochain, maintenant),
          joignable: !horsLigne && !accesEnLecture,
          accesFerme: accesFerme,
          accesEnLecture: accesEnLecture,
        ),
        EtatAccueilEleve.coursEnDirect ||
        EtatAccueilEleve.horsLigne => _CoursEnDirect(
          seance: prochain!,
          paire: paire,
          interruptions: interruptions,
          joignable: etat == EtatAccueilEleve.coursEnDirect && !accesEnLecture,
          accesFerme: accesFerme,
          accesEnLecture: accesEnLecture,
        ),
        EtatAccueilEleve.seanceAnnulee => _SansCoursAujourdhui(
          message: t.eleve.accueil.annulee,
          annulee: true,
          motif: motifAnnulee,
          prochain: prochain,
          interruptions: interruptions,
          paire: paire,
          maintenant: maintenant,
        ),
        EtatAccueilEleve.aucunCoursAujourdhui => _SansCoursAujourdhui(
          message: vientDeFinir
              ? t.salle.fin.titreGuidee
              : t.eleve.accueil.aucunCours,
          prochain: prochain,
          interruptions: interruptions,
          paire: paire,
          maintenant: maintenant,
        ),
      },
    );

    // La pulsation ne bat que si le mouvement est autorise : sinon, la bordure
    // fixe posee ci-dessus l'a deja remplacee.
    return imminent && !mouvementReduit
        ? _Pulsation(key: clePulsationImminente, child: tuile)
        : tuile;
  }
}

/// Le cours du jour, pas encore commence.
class _CoursAVenir extends StatelessWidget {
  const _CoursAVenir({
    required this.seance,
    required this.paire,
    required this.interruptions,
    required this.maintenant,
    this.salleOuverte = false,
    this.joignable = true,
    this.accesFerme = false,
    this.accesEnLecture = false,
  });

  final Seance seance;
  final AppColorPair paire;
  final List<InterruptionPriere> interruptions;
  final DateTime maintenant;

  /// La salle est ouverte avant le debut (voir [salleOuverteAvantDebut]) :
  /// « Rejoindre » parait sous le compte a rebours.
  final bool salleOuverte;

  /// Faux sans reseau ou tant que l'acces se lit : l'appui dit pourquoi.
  final bool joignable;

  /// Seances fermees : le bouton est absent, jamais grise.
  final bool accesFerme;

  /// L'acces se lit encore : l'appui dit d'attendre un instant.
  final bool accesEnLecture;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final Duration reste = seance.avantDebut(maintenant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Le haut-parleur lit la phrase : un enfant de six ans comprend cet
        // ecran sans savoir lire.
        AudioLabel(cle: ClesAudio.eleveAccueilProchainCours, surface: paire),
        Ecart.vMd,
        Text(
          _compteARebours(reste, chezMoi(seance.debut)),
          style: paire.applyTo(textes.displayMedium ?? const TextStyle()),
        ),
        Ecart.vSm,
        // Le prenom de l'enseignant, jamais son nom de famille.
        _AvecEnseignant(seance: seance, paire: paire),
        if (salleOuverte && !accesFerme)
          LigneEnseignantEnClasse(
            seanceId: seance.aCreer ? null : seance.id,
            entreePossible: !seuleAvantSalleOuverte(reste),
            tutoie: true,
            encre: AppInkColor(paire.onBackground),
          ),
        _Interruptions(interruptions: interruptions, paire: paire),
        if (salleOuverte && !accesFerme) ...<Widget>[
          Ecart.vLg,
          _Rejoindre(
            joignable: joignable,
            accesEnLecture: accesEnLecture,
            paire: paire,
            onRejoindre: () => unawaited(entrerEnSalleEleve(context, seance)),
          ),
        ],
      ],
    );
  }
}

/// Entre dans la salle du cours [seance]. Le billet passe par `extra`, jamais
/// par l'URL. Un cours sans seance en base passe d'abord par le concierge, qui
/// la cree ; un refus se dit sous le bouton (K-59).
Future<void> entrerEnSalleEleve(BuildContext context, Seance seance) async {
  final GoRouter routeur = GoRouter.of(context);
  // La regle du tutoiement de l'Accueil de l'eleve (mineur ou Interface guidee)
  // passe dans le billet ; l'avant-salle tutoie comme cet ecran.
  final bool tutoiement =
      AppMetriques.of(context).estEnfant ||
      ProviderScope.containerOf(
        context,
        listen: false,
      ).read(portAgeEleveProvider).ageDeLEleve().tutoiement;
  void entrer(String id) => routeur.go(
    Routes.salle,
    extra: BilletSalle(
      sessionId: id,
      emisA: DateTime.now(),
      tutoiement: tutoiement,
      retour: cheminCourant(routeur),
    ),
  );
  final String? groupe = seance.groupeId;
  if (!seance.aCreer || groupe == null) {
    entrer(seance.id);
    return;
  }
  await rejoindreClasse(
    context,
    groupeId: groupe,
    sessionId: null,
    entrer: entrer,
    tutoiement: tutoiement,
  );
}

/// « Avec Sayyid Idris » : le titre vient de la classe de la seance, le prenom
/// de la seance, jamais le nom de famille. Une classe pas encore lue : le prenom
/// seul. Le titre n'est pose que sur la personne a qui il appartient. Quand un
/// remplacant donne la seance, c'est lui, avec son titre.
class _AvecEnseignant extends ConsumerWidget {
  const _AvecEnseignant({required this.seance, required this.paire});

  final Seance seance;
  final AppColorPair paire;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? groupe = seance.groupeId;
    final EnseignantVM? titulaire = groupe == null
        ? null
        : ref.watch(groupeProvider(groupe)).value?.enseignant;
    return Text(
      t.eleve.accueil.avec(
        prenom: AnnuaireSeance.nomEnseignant(
          seance.enseignantPrenom,
          seance.enseignantTitre ??
              (titulaire?.enseignantId == seance.enseignantId
                  ? titulaire?.titre
                  : null),
        ),
      ),
      style: paire.applyTo(
        Theme.of(context).textTheme.titleMedium ?? const TextStyle(),
      ),
    );
  }
}

/// Le cours commence, avec ou sans reseau pour y entrer.
class _CoursEnDirect extends ConsumerWidget {
  const _CoursEnDirect({
    required this.seance,
    required this.paire,
    required this.interruptions,
    required this.joignable,
    this.accesFerme = false,
    this.accesEnLecture = false,
  });

  final Seance seance;
  final AppColorPair paire;
  final List<InterruptionPriere> interruptions;
  final bool joignable;

  /// Seances fermees : une limite de droit, pas une panne. Le bouton est
  /// absent, jamais grise ; le bandeau au-dessus du bloc dit l'etat, sans
  /// cause.
  final bool accesFerme;

  /// L'acces se lit encore : le bouton est present sans entrer ([joignable] est
  /// alors faux), sans le message hors ligne, le temps que la lecture
  /// aboutisse.
  final bool accesEnLecture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;

    final String? suivie = seance.aCreer || accesFerme ? null : seance.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // La pastille verte de la fiche produit, portee par le composant d'etat
        // : une pastille pleine `surfaceSuccess` et son mot, jamais la couleur
        // seule.
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: PastilleEtatSeance(
            etat: EtatPastilleSeance.enDirect,
            libelle: enseignantLuEnClasse(ref, suivie)
                ? null
                : t.etat.cestLHeure,
          ),
        ),
        Ecart.vSm,
        AudioLabel(cle: ClesAudio.eleveAccueilCoursEnDirect, surface: paire),
        Ecart.vSm,
        _AvecEnseignant(seance: seance, paire: paire),
        LigneEnseignantEnClasse(
          seanceId: suivie,
          entreePossible: true,
          tutoie: true,
        ),
        _Interruptions(interruptions: interruptions, paire: paire),
        if (!accesFerme) ...<Widget>[
          Ecart.vLg,
          // Hors ligne, le bouton reste **present**, contrairement a la regle
          // du bouton absent qui vaut pour une limite de droit. Ce n'est pas
          // une limite, c'est une panne passagere : un bouton disparu ferait
          // croire a l'enfant que son cours n'existe plus, alors qu'il attend
          // le reseau.
          //
          // Present, mais jamais grise. Tant que l'entree ne peut pas aboutir,
          // l'appui dit pourquoi (annonce au lecteur d'ecran) au lieu de rester
          // sans reponse.
          _Rejoindre(
            joignable: joignable,
            accesEnLecture: accesEnLecture,
            paire: paire,
            onRejoindre: () => unawaited(entrerEnSalleEleve(context, seance)),
          ),
          if (!joignable && !accesEnLecture) ...<Widget>[
            Ecart.vSm,
            Row(
              children: <Widget>[
                IconTheme(
                  data: IconThemeData(
                    color: paire.onBackground,
                    size: AppSpacing.xl,
                  ),
                  // Hors ligne se dit une fois : le « wifi barre » est celui du
                  // bandeau ; ici, l'attente de l'entree.
                  child: Icon(AppIcons.attente.repos),
                ),
                Ecart.hSm,
                Flexible(
                  child: Text(
                    t.eleve.accueil.horsLigne,
                    style: paire.applyTo(
                      textes.titleMedium ?? const TextStyle(),
                    ),
                  ),
                ),
              ],
            ),
            Ecart.vXs,
            Text(
              t.eleve.accueil.horsLigneDetail,
              style: paire.applyTo(textes.bodyMedium ?? const TextStyle()),
            ),
          ],
        ],
      ],
    );
  }
}

/// « Rejoindre » du cours en direct, jamais grise.
///
/// Joignable, l'appui entre dans la salle. Sinon, il dit pourquoi : l'acces se
/// lit encore (phrase sous le bouton, annoncee), ou l'entree attend le reseau
/// (la phrase deja posee sous le bouton est annoncee).
class _Rejoindre extends StatefulWidget {
  const _Rejoindre({
    required this.joignable,
    required this.accesEnLecture,
    required this.paire,
    required this.onRejoindre,
  });

  final bool joignable;
  final bool accesEnLecture;
  final AppColorPair paire;
  final VoidCallback onRejoindre;

  @override
  State<_Rejoindre> createState() => _RejoindreEtat();
}

class _RejoindreEtat extends State<_Rejoindre> {
  bool _attenteDite = false;

  void _appui() {
    if (widget.joignable) {
      widget.onRejoindre();
      return;
    }
    if (widget.accesEnLecture) {
      setState(() => _attenteDite = true);
    }
    signalerManque(
      context,
      widget.accesEnLecture
          ? t.eleve.accueil.entreeSePrepare
          : t.eleve.accueil.horsLigneDetail,
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ActionPrincipale(libelle: t.eleve.accueil.rejoindre, onPress: _appui),
        if (_attenteDite &&
            widget.accesEnLecture &&
            !widget.joignable) ...<Widget>[
          Ecart.vSm,
          Semantics(
            liveRegion: true,
            child: Text(
              t.eleve.accueil.entreeSePrepare,
              style: widget.paire.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Rien a attendre aujourd'hui, que la seance ait ete annulee ou qu'il n'y en
/// ait jamais eu.
///
/// Les deux etats partagent leur forme : une illustration neutre, un message
/// court, et **le prochain cours exprime en jours**. Aucune explication
/// technique, pas de statut : l'enfant a besoin de savoir quand il revoit son
/// enseignant, pas pourquoi la base a change une ligne. Le motif ecrit par la
/// direction sur la seance annulee se lit sous la pastille, resume puis « Lire
/// la suite » ; un motif connu est dit a « tu » a l'enfant et ne parle jamais
/// d'argent.
class _SansCoursAujourdhui extends StatelessWidget {
  const _SansCoursAujourdhui({
    required this.message,
    required this.prochain,
    required this.interruptions,
    required this.paire,
    required this.maintenant,
    this.annulee = false,
    this.motif,
  });

  final String message;

  /// Pourquoi la seance annulee n'a pas lieu, deja en mots, ou `null` quand le
  /// serveur ne le dit pas.
  final String? motif;

  /// Vrai quand le message dit une seance annulee : la pastille « Annulee »
  /// ouvre le bloc, le mot ne reste pas seul dans le texte.
  final bool annulee;
  final Seance? prochain;
  final List<InterruptionPriere> interruptions;
  final AppColorPair paire;
  final DateTime maintenant;

  @override
  Widget build(BuildContext context) {
    final Seance? cours = prochain;
    final int jours = cours == null
        ? 0
        : joursCivilsEntre(maintenant, cours.debut);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (annulee) ...<Widget>[
          const Align(
            child: PastilleEtatSeance(etat: EtatPastilleSeance.annulee),
          ),
          Ecart.vSm,
          if (motif case final String raison) ...<Widget>[
            LigneRaisonSeance(
              key: const ValueKey<String>('accueil-eleve-motif'),
              raison: raison,
              repliable: true,
            ),
            Ecart.vSm,
          ],
        ],
        _etatVide(cours, jours),
        _Interruptions(interruptions: interruptions, paire: paire),
      ],
    );
  }

  Widget _etatVide(Seance? cours, int jours) {
    return EmptyState(
      message: message,
      // Registre **subi** : l'enfant ne peut rien y faire, son enseignant
      // prepare le prochain cours. Proposer un bouton ici mentirait sur ce que
      // l'enfant peut obtenir.
      registre: RegistreVide.subi,
      // Un etat vide est une invitation, pas un constat. Le prochain cours peut
      // tomber le jour meme : une seance annulee le matin n'empeche pas celle
      // de l'apres-midi, et « demain » serait alors faux.
      invitation: switch ((cours, jours)) {
        (null, _) => t.eleve.accueil.aucunCoursDetail,
        (_, <= 0) => t.eleve.accueil.prochainAujourdhui,
        (_, 1) => t.eleve.accueil.prochainDemain,
        (_, _) => LibellesGroupe.insecable(
          t.eleve.accueil.prochainDansJours(jours: jours),
        ),
      },
    );
  }
}

/// Les interruptions de priere du cours annonce.
class _Interruptions extends StatelessWidget {
  const _Interruptions({required this.interruptions, required this.paire});

  final List<InterruptionPriere> interruptions;
  final AppColorPair paire;

  @override
  Widget build(BuildContext context) {
    if (interruptions.isEmpty) {
      return const SizedBox.shrink();
    }

    final AppMetriques metriques = AppMetriques.of(context);
    final TextTheme textes = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Ecart.vMd,
        Row(
          children: <Widget>[
            IconTheme(
              data: IconThemeData(
                color: paire.onBackground,
                size: metriques.estEnfant ? AppSpacing.xxxl : AppSpacing.xxl,
              ),
              child: Icon(AppIcons.priere.repos),
            ),
            Ecart.hSm,
            // En mode enfant, le pictogramme et le libelle parle suffisent : ni
            // le nom de la priere ni son heure ne se lisent a six ans. En mode
            // standard, l'annonce est en clair, priere par priere.
            Flexible(
              child: AudioLabel(
                cle: ClesAudio.eleveAccueilPausePriere,
                surface: paire,
              ),
            ),
          ],
        ),
        if (!metriques.estEnfant)
          for (final InterruptionPriere interruption in interruptions)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                t.eleve.accueil.pausePriereDetail(
                  heure: _hhmm(interruption.debut),
                ),
                style: paire.applyTo(textes.bodyMedium ?? const TextStyle()),
              ),
            ),
      ],
    );
  }
}

/// Le second bloc, permanent : le Coran.
///
/// Deux etages, une action par zone :
/// - en-tete sans texte : le livre au bord de debut, le haut-parleur au bord de
/// fin ;
/// - une [SettingRow] nue : titre, phrase et chevron, le lien qui ouvre le
/// Coran.
///
/// Le livre ouvre aussi le Coran : c'est un [RaccourciTactile] du lien,
/// touchable au doigt et a la souris, hors du clavier et du lecteur d'ecran (un
/// seul lien « Le Coran »). La tuile ne se presse pas : les cibles sont soeurs,
/// jamais l'une dans l'autre.
///
/// Le haut-parleur dit « Le Coran » a qui ne lit pas encore ; pour le lecteur
/// d'ecran, c'est le bouton « Ecouter : Le Coran », distinct du lien.
///
/// Sur grand ecran, le contenu garde la largeur de la colonne de l'etat vide
/// ([AppPage.largeurEtatVide]), calee sur le bord de debut de la carte comme le
/// contenu des autres tuiles Bento (a gauche en LTR, a droite en RTL) : le
/// haut-parleur reste pres du titre qu'il prononce au lieu de partir au bout
/// d'une carte de 1 100 points.
///
/// Les icones gardent leur taille quand le texte est agrandi : elles vivent
/// seules sur leur ligne et grandissent avec l'Interface guidee (le mode
/// enfant), jamais avec l'echelle du texte. A 320 points et texte x2, le livre
/// et le haut-parleur gardent donc leur taille pendant que le titre et la
/// phrase doublent ; c'est voulu, ce n'est pas un oubli.
class _BlocCoran extends StatelessWidget {
  const _BlocCoran();

  @override
  Widget build(BuildContext context) {
    final AppMetriques metriques = AppMetriques.of(context);
    final AppPalette palette = AppPalette.of(context);
    final double tailleLivre = metriques.estEnfant
        ? AppSpacing.xxxl
        : AppSpacing.xxl;
    // L'en-tete a la hauteur de la cible tactile, le livre y est centre, avec
    // cet air au-dessus de lui. Le meme air est rendu sous la phrase (la
    // ligne nue pose son texte en bas de sa cible), pour que la carte
    // respire autant en haut qu'en bas.
    final double airEntete = (metriques.cibleTactile - tailleLivre) / 2;
    void ouvrir() => GoRouter.of(context).go(Routes.eleveCoran);

    return BentoTile(
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppPage.largeurEtatVide),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  RaccourciTactile(
                    onPress: ouvrir,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: 1,
                      child: IconTheme(
                        data: palette.inkAccent.asIconTheme(size: tailleLivre),
                        child: Icon(AppIcons.coran.repos),
                      ),
                    ),
                  ),
                  const Spacer(),
                  AudioLabel(
                    cle: ClesAudio.eleveAccueilCoran,
                    afficherTexte: false,
                    alignerEnFin: true,
                    libelleSemantique: t.eleve.accueil.coranEcouter,
                  ),
                ],
              ),
              Ecart.vSm,
              SettingRow(
                title: t.eleve.accueil.coran,
                description: t.eleve.accueil.coranDetail,
                nue: true,
                lien: true,
                onPress: ouvrir,
              ),
              SizedBox(height: airEntete),
            ],
          ),
        ),
      ),
    );
  }
}

/// La pulsation douce du bloc imminent.
///
/// Elle joue sur l'**echelle**, jamais sur l'opacite : une opacite qui varie
/// ferait passer tout le sous-arbre sous le seuil de contraste a chaque
/// battement, defaut deja paye a l'etape 3.
///
/// Elle s'arrete quand le systeme demande de reduire les animations, ce qui
/// donne aussi aux tests une fenetre stable.
class _Pulsation extends StatefulWidget {
  const _Pulsation({required this.child, super.key});

  final Widget child;

  @override
  State<_Pulsation> createState() => _PulsationEtat();
}

class _PulsationEtat extends State<_Pulsation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controleur = AnimationController(
    vsync: this,
    duration: AppMouvement.pulsation,
  );

  // Le battement se compose des deux seules courbes du produit : l'entree a
  // l'aller, la sortie au retour. Aucune troisieme courbe n'est necessaire, et
  // le systeme de mouvement n'en autorise pas.
  late final Animation<double> _echelle = Tween<double>(begin: 1, end: 1.02)
      .animate(
        CurvedAnimation(
          parent: _controleur,
          curve: AppMouvement.entree,
          reverseCurve: AppMouvement.sortie,
        ),
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool reduite = MediaQuery.disableAnimationsOf(context);
    if (reduite && _controleur.isAnimating) {
      _controleur.stop();
      _controleur.value = 0;
    } else if (!reduite && !_controleur.isAnimating) {
      _controleur.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controleur.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _echelle, child: widget.child);
}

/// Le temps restant avant le debut, dit a un enfant.
///
/// Le formateur de `ENS-02` ([LibellesGroupe.compteAReboursAvec]), avec les
/// libelles de l'eleve : les deux ecrans ne s'adressent pas a la meme
/// personne, et « Dans 25 min » tutoie ici ce qu'il vouvoie la-bas.
String _compteARebours(Duration reste, DateTime debut) =>
    LibellesGroupe.compteAReboursAvec(
      reste,
      debut: debut,
      textes: (
        imminent: () => t.eleve.accueil.imminent,
        minutes: (int m) => LibellesGroupe.insecable(
          t.eleve.accueil.dansMinutes(minutes: '$m'),
        ),
        heures: (int h, String m) => LibellesGroupe.insecable(
          t.eleve.accueil.dansHeures(heures: '$h', minutes: m),
        ),
        demain: (String heure) => t.eleve.accueil.demainA(heure: heure),
        jours: (int j) => t.eleve.accueil.dansJours(jours: j),
      ),
    );

/// Le nombre de jours civils entre deux instants.
///
/// **Compte des dates, pas des durees.** Deux fois par an, un jour civil local
/// ne dure pas vingt-quatre heures : la nuit du passage a l'heure d'ete n'en
/// dure que vingt-trois, et un `inDays` pose sur deux minuits locaux rendrait
/// zero pour deux dates voisines, donc « demain » pour apres-demain.
///
/// Les deux dates civiles sont donc reposees **en UTC**, ou un jour dure
/// toujours vingt-quatre heures. Le calendrier est conserve, le fuseau est
/// neutralise : le compte est le meme a Paris, a Conakry et sur une machine de
/// CI. C'est la meme regle qu'a L5 pour `PrayerTimes.utc`, appliquee au
/// calendrier plutot qu'au soleil.
int joursCivilsEntre(DateTime debut, DateTime fin) =>
    LibellesGroupe.joursCivils(debut, fin);

/// L'heure d'un instant, a l'heure du profil.
String _hhmm(DateTime quand) => heureChezMoi(quand);

/// Vrai quand deux instants tombent le meme jour civil local.
bool _memeJour(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
