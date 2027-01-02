import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/age_eleve.dart' show portAgeEleveProvider;
import '../../core/accessibilite/signaler_manque.dart';
import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/port_seances_reportees.dart';
import '../../core/apprendre/corps_documents.dart';
import '../../core/apprendre/document_planche.dart';
import '../../core/apprendre/documents_apprendre.dart';
import '../../core/apprendre/planche_documents.dart' show ouvrirDocument;
import '../../core/capacites/port_acces_foyer.dart';
import '../../core/domain/enums.dart' show StatutSeance;
import '../../core/fraicheur/relectures_accueil.dart';
import '../../core/i18n/cle_audio.dart';
import '../../core/i18n/dates_appareil.dart' show jourDuCours;
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres/moteur_livres.dart';
import '../../core/livres_classe/lettres_du_jeu.dart'
    show leconOuverture, leconPoints;
import '../../core/livres_classe/livre_classe.dart';
import '../../core/planning/cours_du_moment.dart';
import '../../core/planning/journee.dart';
import '../../core/planning/service_planning.dart';
import '../../core/point_seance/lecon_du_jour.dart';
import '../../core/point_seance/port_point_seance.dart';
import '../../core/priere/horaires_priere.dart';
import '../../core/priere/pause_prevue.dart';
import '../../core/priere/service_priere.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/billet_salle.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/routes.dart';
import '../../core/salle_attente/ligne_enseignant_en_classe.dart';
import '../../core/seance_annulee/motif_annulation.dart';
import '../../core/suivi/ma_progression.dart';
import '../../core/suivi/service_suivi.dart' show moisDeCoursProvider;
import '../../core/tc_groupe/group_home_vm.dart' show SlotAction;
import '../../core/tc_groupe/group_summary_vm.dart' show EnseignantVM;
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_groupe/port_groupes.dart' show groupeProvider;
import '../../core/tc_groupe/rejoindre_classe.dart';
import '../../core/tc_horloge/cadence_seance.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart' show nomFuseauClasse;
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/tc_parcours/port_travail_a_venir.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/video/pre_vol.dart'
    show seuilOuvertureSalle, seuleAvantSalleOuverte;
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/audio_label.dart';
import '../../core/widgets/avatar_compte.dart' show prenomDuCompteProvider;
import '../../core/widgets/bento_tile.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ornement_marque.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/section_header.dart' show TitreEtLien;
import '../../core/widgets/skeleton.dart';
import '../acces_finance/acces_finance.dart';
import '../accueil_famille/seances_reportees_famille.dart';
import '../attente_classe/carte_suivi_attente.dart';
import '../attente_classe/suivi_attente_page.dart' show CheminsAttente;
import '../cartes_eleve/carte_rendez_vous.dart';
import '../cartes_eleve/ouvrir_coran.dart';
import '../creneaux/plages.dart' show jourCapitalise;
import '../livres_classe/acces_livres_classe.dart';
import '../point_seance/carte_lecon.dart';
import '../salle/annuaire_seance.dart' show AnnuaireSeance;
import '../tc_catalogue/document_habille.dart';
import '../tc_catalogue/routes_tc_b.dart' show RoutesTcB;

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

  /// Le cours a commence. « Rejoindre » est la des que la salle s'ouvre
  /// ([salleOuverteAvantDebut]), donc avant cet etat.
  coursEnDirect,

  /// Rien aujourd'hui. Le prochain cours s'exprime en jours, jamais en date.
  aucunCoursAujourdhui,

  /// Le cours attendu n'aura pas lieu. Aucune explication technique.
  seanceAnnulee,

  /// Un cours commence, sans reseau pour y entrer. L'attente se lit sous
  /// « Rejoindre », comme avant l'heure.
  horsLigne,
}

/// A partir de quand un cours est imminent.
///
/// Seul seuil de la fiche produit. Il vit ici et non dans l'ecran : c'est lui
/// qui dit le cours imminent, et un test doit pouvoir le nommer.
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

/// Le prochain cours d'abord, dans ses six etats, avec ou l'on reprend, la
/// derniere fois et ce qu'il y a a revoir (ou, avant le premier cours, son livre
/// et son jeu) ; puis le chemin de l'enfant ; puis sa Bibliotheque, le Coran en
/// tete.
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

    final String? soi = eleveConnecte(ref);
    final String? moi = ref.watch(portLeconProvider) == null ? null : soi;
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

    // Ce qui suit l'heure du cours, des memes lectures que l'adulte et la
    // famille ; rien de lu, rien d'ecrit.
    void maClasse() => GoRouter.of(context).go(Routes.eleveSuivi);
    final LigneRendezVous? reprise = soi == null
        ? null
        : ligneReprise(
            ref.watch(maProgressionProvider(soi)).value,
            onPage: (int page) => ouvrirCoranALaPage(context, ref, page),
          );
    final String? classe =
        prochain?.groupeId ??
        toutes.map((Seance x) => x.groupeId).nonNulls.firstOrNull;
    final SlotAction? travail = classe == null
        ? null
        : premierTravail(
            ref
                .watch(
                  travailAVenirProvider((groupeId: classe, studentId: null)),
                )
                .value,
          );
    final AsyncValue<HistoriqueSeances?>? passe = soi == null
        ? null
        : ref.watch(historiqueSeancesProvider(soi));
    final HistoriqueSeances? historique = passe?.value;
    // Aucun cours encore donne : ce qui l'attend, jamais une carte vide. Tant
    // que rien n'est lu, rien ne dit « premier cours ».
    final bool debute =
        soi != null &&
        classe != null &&
        reprise == null &&
        travail == null &&
        switch (passe) {
          AsyncData<HistoriqueSeances?>(value: final HistoriqueSeances h) =>
            h.seances.isEmpty,
          // L'historique et ses points sont refuses a l'enfant de 6 a 9 ans ; le
          // mois, sans les points, lui est permis et dit le premier cours.
          AsyncData<HistoriqueSeances?>() => _aucunCoursDonne(
            ref,
            soi,
            maintenant,
          ),
          _ => false,
        };
    final List<LigneRendezVous> lignes = <LigneRendezVous>[
      ?reprise,
      ?_derniereFois(historique, maintenant: maintenant, onVoir: maClasse),
      if (travail != null) ligneTravail(travail, onReviser: maClasse),
      if (debute)
        ..._premiersPas(
          ref,
          progression: ref.watch(maProgressionProvider(soi)).value,
          suivants: toutes.where(
            (Seance s) =>
                s.id != prochain?.id &&
                (s.statut?.seRejoint ?? false) &&
                s.debut.isAfter(prochain?.debut ?? maintenant) &&
                s.debut.difference(maintenant) < const Duration(days: 7),
          ),
          onLivre: (String adresse) =>
              unawaited(GoRouter.of(context).push<void>(adresse)),
        ),
    ];
    final String? prenom = ref.watch(prenomDuCompteProvider).value;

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
        titre: prenom == null || prenom.trim().isEmpty
            ? t.adulte.nav.accueil
            : t.eleveConnexion.pin.bonjour(prenom: prenom.trim()),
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
                  : _CoursEtReports(
                      cours: _CarteCours(
                        lignes: lignes,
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
              second: const _BlocBibliotheque(),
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
  /// entre eux au telephone, en tete de la seconde colonne ensuite, la
  /// Bibliotheque dessous.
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
                Expanded(child: premier),
                Ecart.hLg,
                Expanded(child: _pile(<Widget>[milieu, second])),
              ],
            ),
    );
  }
}

/// La carte du cours, puis un cours que personne n'a donne, et sa nouvelle
/// date. Cote a cote avec la Bibliotheque et sans report dessous, la carte prend
/// la hauteur de sa rangee.
class _CoursEtReports extends ConsumerWidget {
  const _CoursEtReports({required this.cours});

  final Widget cours;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<ReportFamille>?> reports = ref.watch(
      seancesReporteesFamilleProvider,
    );
    final bool seule = !reports.hasError && (reports.value?.isEmpty ?? true);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints place) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: seule ? place.minHeight : 0),
            child: cours,
          ),
          const BlocSeancesReporteesFamille.lesMiennes(),
        ],
      ),
    );
  }
}

/// La carte du cours de l'enfant, celle de l'adulte et de la famille
/// ([EnTeteRendezVous], [LignesRendezVous]) a « tu » : l'heure en grand, avec
/// qui, « Rejoindre » plein a l'heure, puis ou l'on reprend, la derniere fois
/// et ce qu'il y a a revoir. Une ligne sans donnee n'est pas rendue.
class _CarteCours extends ConsumerWidget {
  const _CarteCours({
    required this.etat,
    required this.prochain,
    required this.interruptions,
    required this.maintenant,
    required this.lignes,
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

  /// Ce qui suit l'heure : la reprise, la derniere fois, a revoir.
  final List<LigneRendezVous> lignes;

  /// Sans reseau : « Rejoindre » dit l'attente.
  final bool horsLigne;

  /// Seances fermees : Rejoindre n'est pas rendu, le bandeau le dit.
  final bool accesFerme;

  /// L'acces se lit encore : Rejoindre dit d'attendre un instant.
  final bool accesEnLecture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Seance? cours = prochain;
    final bool enDirect =
        etat == EtatAccueilEleve.coursEnDirect ||
        etat == EtatAccueilEleve.horsLigne;
    final AppColorPair paire = AppPalette.of(context).surfaceRaised;
    final Duration reste = cours == null
        ? Duration.zero
        : cours.avantDebut(maintenant);
    final bool entree =
        cours != null &&
        !accesFerme &&
        (enDirect || salleOuverteAvantDebut(cours, maintenant));
    // « C'est l'heure » invite a entrer : jamais quand l'entree est fermee.
    final bool cestLHeure = enDirect && !accesFerme;
    final bool essai = entree && !enDirect && seuleAvantSalleOuverte(reste);

    return BentoTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (etat == EtatAccueilEleve.seanceAnnulee) ...<Widget>[
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: PastilleEtatSeance(etat: EtatPastilleSeance.annulee),
            ),
            Ecart.vSm,
            Text(
              t.eleve.accueil.annulee,
              style: paire.applyTo(
                Theme.of(context).textTheme.titleMedium ?? const TextStyle(),
              ),
            ),
            if (motifAnnulee case final String raison) ...<Widget>[
              Ecart.vSm,
              LigneRaisonSeance(
                key: const ValueKey<String>('accueil-eleve-motif'),
                raison: raison,
                repliable: true,
              ),
            ],
            if (cours != null) Ecart.vLg,
          ],
          if (cours == null) ...<Widget>[
            if (etat != EtatAccueilEleve.seanceAnnulee)
              EmptyState(
                message: vientDeFinir
                    ? t.salle.fin.titreGuidee
                    : t.eleve.accueil.aucunCours,
                // Registre **subi** : l'enfant ne peut rien y faire.
                registre: RegistreVide.subi,
                invitation: t.eleve.accueil.aucunCoursDetail,
              ),
          ] else ...<Widget>[
            if (cestLHeure) ...<Widget>[
              // La pastille verte et son mot, jamais la couleur seule.
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: PastilleEtatSeance(
                  etat: EtatPastilleSeance.enDirect,
                  libelle:
                      enseignantLuEnClasse(ref, cours.aCreer ? null : cours.id)
                      ? null
                      : t.etat.cestLHeure,
                ),
              ),
              Ecart.vSm,
            ],
            // Le haut-parleur lit la phrase : un enfant de six ans comprend cet
            // ecran sans savoir lire.
            // Cours commence, entree fermee : ni « c'est l'heure », ni
            // « prochain » ; le bandeau a dit pourquoi, la carte dit quel cours.
            if (!enDirect || cestLHeure) ...<Widget>[
              AudioLabel(
                cle: enDirect
                    ? ClesAudio.eleveAccueilCoursEnDirect
                    : ClesAudio.eleveAccueilProchainCours,
                surface: paire,
              ),
              Ecart.vSm,
            ],
            EnTeteRendezVous(
              surtitre: LibellesGroupe.joindre(
                cours.classeNom ?? '',
                _avecEnseignant(ref, cours),
              ),
              debutUtc: cours.debut.toUtc(),
              maintenantUtc: maintenant.toUtc(),
              heure: _hhmm(cours.debut),
              date: '${chezMoi(cours.debut).day}',
              lieu: switch (fuseauChezMoi(cours.debut)) {
                final String f => t.tuteur.accueil.heureDe(
                  deVille: deDevant(nomFuseauClasse(f)),
                ),
                _ => t.tuteur.accueil.heureAppareil,
              },
              finie: enDirect,
            ),
            if (entree)
              LigneEnseignantEnClasse(
                seanceId: cours.aCreer ? null : cours.id,
                entreePossible: !essai,
                tutoie: true,
              ),
            _Interruptions(interruptions: interruptions, paire: paire),
            if (entree) ...<Widget>[
              Ecart.vLg,
              // Hors ligne, le bouton reste present : une panne passagere, pas
              // une limite. La phrase dessous le dit, avant l'heure comme
              // pendant le cours.
              _Rejoindre(
                joignable: !horsLigne && !accesEnLecture,
                accesEnLecture: accesEnLecture,
                // Plein quand la classe s'ouvre ; avant, seul l'essai est
                // ouvert.
                plein: !essai,
                paire: paire,
                onRejoindre: () =>
                    unawaited(entrerEnSalleEleve(context, cours)),
              ),
              if (horsLigne && !accesEnLecture) _EntreeEnAttente(paire: paire),
            ],
          ],
          LignesRendezVous(lignes: lignes),
        ],
      ),
    );
  }
}

/// Hors ligne : l'attente de l'entree, dite sous le bouton des qu'il est la.
class _EntreeEnAttente extends StatelessWidget {
  const _EntreeEnAttente({required this.paire});

  final AppColorPair paire;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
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
                style: paire.applyTo(textes.titleMedium ?? const TextStyle()),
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
    );
  }
}

/// « La dernière fois, lundi · Tu as suivi ton cours », d'apres le point de fin
/// de seance ; nulle sans point, ou pour une seance manquee.
LigneRendezVous? _derniereFois(
  HistoriqueSeances? historique, {
  required DateTime maintenant,
  required VoidCallback onVoir,
}) {
  final SeancePassee? s = historique?.seances.firstOrNull;
  final ReponsePoint? reponse = s?.reponse;
  if (s == null || reponse == null) return null;
  final c = t.cartesEleve;
  final bool aRenforcer = reponse == ReponsePoint.aRenforcer;
  final DateTime le = chezMoi(s.debut);
  return LigneRendezVous(
    cle: 'derniere-fois',
    titre: c.derniereFois(
      jour: maintenant.difference(s.debut).inDays < 6
          ? t.disponibilites.joursLongs[le.weekday - 1]
          : jourDuCours(le),
    ),
    valeur: aRenforcer ? c.relisVu : c.tuAsSuivi,
    lien: c.voir,
    libelleLecteur: c.voirLecteur,
    onLien: onVoir,
  );
}

/// Le premier cours de l'eleve [eleveId] reste a venir, d'apres le mois de
/// [maintenant] ; faux tant qu'il n'est pas lu.
bool _aucunCoursDonne(WidgetRef ref, String eleveId, DateTime maintenant) {
  final DateTime ici = chezMoi(maintenant);
  return ref
          .watch(
            moisDeCoursProvider((
              eleveId: eleveId,
              annee: ici.year,
              mois: ici.month,
            )),
          )
          .value
          ?.aucunCoursDonne ??
      false;
}

/// L'eleve qui n'a encore eu aucun cours : ses cours de la semaine, son livre et
/// un premier jeu, de son age ; son etape se lit sur son chemin. Rien que le
/// serveur ne dise : une etape ou un age inconnus, un livre ferme n'ont pas de
/// ligne.
List<LigneRendezVous> _premiersPas(
  WidgetRef ref, {
  required MaProgression? progression,
  required Iterable<Seance> suivants,
  required ValueChanged<String> onLivre,
}) {
  final c = t.cartesEleve;
  final EtapeDuCycle? etape = progression?.cycle
      .where((EtapeDuCycle e) => e.statut == StatutEtape.enCours)
      .firstOrNull;
  // « Apprendre a lire » porte les quatre etapes des bases, une par partie.
  const LivreClasse livre = LivreClasse.apprendre;
  final bool bases = etape?.code?.startsWith('BASES-') ?? false;
  final bool ouvert =
      bases && (ref.watch(accesLivreClasseProvider(livre)).value ?? false);
  // Le premier jeu des lettres : la lecon avec Bilal et Khadija pour un enfant,
  // le jeu des points, qui parle a chaque age, au-dela.
  final AgeLivre? age = AgeLivre.deCohorte(progression?.suivi?.cohorte);
  final bool enfant = age == AgeLivre.enfants;
  return <LigneRendezVous>[
    if (suivants.isNotEmpty)
      LigneRendezVous(
        cle: 'prochains-cours',
        titre: c.tesProchainsCours,
        valeur: <String>[
          for (final (int i, Seance s) in suivants.take(3).indexed)
            c.jourA(
              jour: i == 0
                  ? jourCapitalise(chezMoi(s.debut).weekday)
                  : t.disponibilites.joursLongs[chezMoi(s.debut).weekday - 1],
              heure: _hhmm(s.debut),
            ),
        ].join(c.separateur),
      ),
    if (ouvert)
      LigneRendezVous(
        cle: 'livre',
        titre: c.tonLivre,
        valeur: t.livresClasse.titres.apprendre,
        lien: c.ouvrir,
        libelleLecteur: t.livresClasse.ouvrirLivre,
        onLien: () => onLivre(RoutesTcB.versRessource(livre.ressourceId)),
      ),
    if (ouvert && etape?.code == 'BASES-1' && age != null)
      LigneRendezVous(
        cle: 'jeu',
        titre: t.livresClasse.jeu,
        valeur: enfant ? c.jeuAvec : t.livresClasse.jeuPoints.titre,
        lien: t.livresClasse.jouer,
        onLien: () => onLivre(
          RoutesTcB.versJeu(
            livre.ressourceId,
            lecon: enfant ? leconOuverture : leconPoints,
            age: age,
          ),
        ),
      ),
  ];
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

/// « Avec Sayyida Amina » : le titre vient de la classe de la seance, le prenom
/// de la seance, jamais le nom de famille. Une classe pas encore lue : le prenom
/// seul. Le titre n'est pose que sur la personne a qui il appartient. Quand un
/// remplacant donne la seance, c'est lui, avec son titre.
String _avecEnseignant(WidgetRef ref, Seance seance) {
  final String? groupe = seance.groupeId;
  final EnseignantVM? titulaire = groupe == null
      ? null
      : ref.watch(groupeProvider(groupe)).value?.enseignant;
  return t.eleve.accueil.avec(
    prenom: AnnuaireSeance.nomEnseignant(
      seance.enseignantPrenom,
      seance.enseignantTitre ??
          (titulaire?.enseignantId == seance.enseignantId
              ? titulaire?.titre
              : null),
    ),
  );
}

/// « Rejoindre », des que la salle s'ouvre, jamais grise.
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
    this.plein = false,
  });

  /// Le bouton en violet plein : la classe est ouverte.
  final bool plein;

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
        ActionPrincipale(
          libelle: t.eleve.accueil.rejoindre,
          affirmee: widget.plein,
          onPress: _appui,
        ),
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

/// Le second bloc, permanent : la Bibliotheque (directeur, 02/01/2027 :
/// « pourquoi pas alors bibliothèque ? »). Le Coran d'abord, qui s'ouvre d'un
/// toucher, puis les documents que l'eleve voit, dans l'ordre de sa
/// Bibliotheque, et « Voir tout ».
///
/// La meme lecture et les memes couvertures que la Bibliotheque ; le Coran
/// n'attend personne : il est la pendant la lecture, et quand elle echoue. Le
/// haut-parleur, sous son titre, dit « Le Coran » a qui ne lit pas encore.
class _BlocBibliotheque extends ConsumerStatefulWidget {
  const _BlocBibliotheque();

  @override
  ConsumerState<_BlocBibliotheque> createState() => _BlocBibliothequeEtat();
}

class _BlocBibliothequeEtat extends ConsumerState<_BlocBibliotheque> {
  String? _enOuverture;

  Future<void> _ouvrir(DocumentPlanche document) async {
    if (_enOuverture != null) return;
    await ouvrirDocument(
      context,
      ref,
      document,
      enOuverture: (String? id) => setState(() => _enOuverture = id),
      retour: Routes.eleve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<DocumentPlanche>> lus = ref.watch(
      documentsApprendreProvider,
    );
    final bool echec = lus.hasError && !lus.hasValue;
    final List<DocumentPlanche> documents = <DocumentPlanche>[
      documentCoran(),
      for (final DocumentPlanche d in lus.value ?? const <DocumentPlanche>[])
        // Un lien quitte l'application : il reste dans la Bibliotheque.
        if (d.id != idDocumentCoran &&
            d.type != TypeDocumentPlanche.lienExterne)
          d,
    ];
    final Widget titre = Semantics(
      header: true,
      child: TexteSansCoupure(
        t.tc.bibliotheque.titre,
        style: palette.inkStrong.applyTo(
          textes.titleMedium ?? const TextStyle(),
        ),
      ),
    );
    final Widget voirTout = LienFleche(
      libelle: LibellesGroupe.bibliothequeVoirTout,
      fleche: false,
      annonceLien: true,
      alignerEnFin: true,
      onPress: () => GoRouter.of(context).go(Routes.eleveApprendre),
    );
    return BentoTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Texte agrandi : le lien passe sous le titre, entier.
          if (MediaQuery.textScalerOf(context).scale(1) >=
              AppGabarit.seuilTexteColonne) ...<Widget>[
            titre,
            Align(alignment: AlignmentDirectional.centerStart, child: voirTout),
          ] else
            TitreEtLien(titre: titre, lien: voirTout),
          Ecart.vSm,
          CorpsDocuments.apercu(
            documents: <DocumentPlanche>[
              for (final DocumentPlanche d in documents)
                habillerDocument(d, null),
            ],
            rayon: 'accueil',
            attente: !lus.hasValue && !echec,
            gestes: GestesDocuments(
              ouvrir: _ouvrir,
              details: (DocumentPlanche _) {},
              enOuverture: _enOuverture,
            ),
            sousLeTitre: (DocumentPlanche d) => d.id == idDocumentCoran
                ? AudioLabel(
                    cle: ClesAudio.eleveAccueilCoran,
                    afficherTexte: false,
                    libelleSemantique: t.eleve.accueil.coranEcouter,
                  )
                : null,
          ),
          if (echec) ...<Widget>[
            Ecart.vMd,
            Text(
              t.tc.bibliotheque.indisponible.message,
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                libelle: t.commun.reessayer,
                fleche: false,
                alignerEnDebut: true,
                enCours: lus.isLoading,
                onPress: () => ref.invalidate(documentsApprendreProvider),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// L'heure d'un instant, a l'heure du profil.
String _hhmm(DateTime quand) => heureChezMoi(quand);

/// Vrai quand deux instants tombent le meme jour civil local.
bool _memeJour(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
