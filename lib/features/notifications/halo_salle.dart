// Il ne calcule rien lui-meme : il lit le calcul unique de chaque role (tuteur
// : `salleOuverteDuFoyerProvider`, celui de l'Accueil ; enseignant :
// `carteSeanceEnseignantProvider`, celui de la Journee), et son bouton appelle
// le geste du bouton de ces ecrans.

import 'dart:async' show unawaited;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/enseignant/carte_seance.dart';
import '../../core/enseignant/cta_seance.dart';
import '../../core/enseignant/modeles_enseignant.dart';
import '../../core/enseignant/service_enseignant.dart';
import '../../core/foyer/selection_eleve.dart';
import '../../core/fraicheur/ecran_garde.dart' show erreurARemplacer;
import '../../core/i18n/strings.g.dart';
import '../../core/planning/cours_du_moment.dart';
import '../../core/planning/service_planning.dart';
import '../../core/router/routes.dart';
import '../../core/tc_groupe/group_home_vm.dart' show RoleEspaceGroupe;
import '../../core/tc_horloge/cadence_seance.dart';
import '../../core/tc_horloge/emplacement_entree.dart';
import '../../core/tc_horloge/port_horloge_seance.dart'
    show classePourDepassement, depassementClasseProvider;
import '../../core/widgets/halo_compte.dart';
import '../acces_finance/acces_finance.dart';
import '../accueil_adulte/accueil_adulte_page.dart' show accueilAdulteProvider;
import '../accueil_eleve/accueil_eleve_page.dart' show entrerEnSalleEleve;
import '../accueil_famille/ancre_horloge_serveur.dart';
import '../accueil_famille/bascule_serveur.dart';
import '../accueil_famille/salle_rejoignable.dart';
import '../journee/journee_page.dart'
    show heureEnseignantProvider, rejoindreSeanceEnseignant;
import '../salle_seance/avis_salle_ouverte.dart' show coursOuvertDeLEleve;
import '../tc_espace_groupe/entree_groupe.dart';
import '../tc_mes_groupes/routes_tc_a.dart' show preparerSalleEleve;

/// Le halo du cercle Compte, vivant : il s'allume et s'eteint seul quand la
/// salle ouvre ou ferme, au meme instant que le bouton de l'ecran (tuteur :
/// l'instant serveur partage de la coquille ; enseignant : la cadence de la
/// Journee). [notifications] est le halo de la cloche (Urgent, Nouveau) ;
/// [construire] recoit le halo retenu.
///
/// Le minuteur vit dans ce widget, comme celui de l'Accueil : il s'arrete avec
/// la coquille.
/// Ou le halo vert lit « salle rejoignable » : le calcul unique de chaque
/// ecran, choisi par la coquille (jamais par un role lu ici, COM-BR-16).
enum SourceSalle {
  /// Les profils du foyer, comme l'Accueil du tuteur
  /// (`salleOuverteDuFoyerProvider`).
  foyer,

  /// La carte de la Journee de l'enseignant (`carteSeanceEnseignantProvider`).
  journee,

  /// La carte de la Classe de l'eleve adulte, celle de son Accueil.
  adulte,

  /// Le cours de l'eleve, celui de son Accueil ([coursOuvertDeLEleve]).
  eleve,
}

class HaloVivant extends ConsumerStatefulWidget {
  /// Cree le halo vivant.
  const HaloVivant({
    required this.source,
    required this.notifications,
    required this.construire,
    this.horlogeAppareil = DateTime.now,
    super.key,
  });

  /// La source du halo vert, ou `null` : pas de halo vert.
  final SourceSalle? source;

  /// Le halo tire des notifications, ou `null`.
  final EtatHaloCompte? notifications;

  /// La coquille, avec le halo retenu.
  final Widget Function(BuildContext contexte, EtatHaloCompte? halo) construire;

  /// L'horloge de l'appareil, pour mesurer un ecoulement seulement.
  final DateTime Function() horlogeAppareil;

  @override
  ConsumerState<HaloVivant> createState() => _EtatHaloVivant();
}

class _EtatHaloVivant extends ConsumerState<HaloVivant>
    with AncreHorlogeServeur<HaloVivant> {
  @override
  DateTime Function() get horlogeAppareil => widget.horlogeAppareil;

  @override
  Widget build(BuildContext context) => switch (widget.source) {
    // Le tuteur : l'instant de l'HorlogeServeurPartagee de la coquille, celui
    // de l'Accueil et de la Classe. Le cercle s'allume a T-5 pile, au meme
    // instant que le bouton de l'Accueil et de la Classe (meme minuteur unique,
    // sur l'ancre serveur).
    SourceSalle.foyer => BasculeEntreeEleves(
      eleveIds: <String>[
        for (final ProfilEleveFoyer e
            in ref.watch(profilsElevesFoyerProvider).value ??
                const <ProfilEleveFoyer>[])
          e.eleveId,
      ],
      maintenantServeurUtc: maintenantServeur(),
      constructeur: (DateTime? instant) => Consumer(
        builder: (BuildContext _, WidgetRef r, Widget? _) =>
            _avec(_haloTuteur(r, instant)),
      ),
    ),
    // L'enseignant : la cadence de la Journee (meme horloge, memes bascules a
    // l'instant exact, chaque minute pleine), jamais un autre battement. T-5 a
    // l'heure du serveur ; sans ancre, le halo reste eteint jusqu'au debut.
    SourceSalle.journee => _journee(
      ref.watch(ancreServeurMesureeProvider).value,
    ),
    SourceSalle.adulte => _avec(_haloAdulte(ref)),
    SourceSalle.eleve => _eleve(ref.watch(ancreServeurMesureeProvider).value),
    null => _avec(null),
  };

  Widget _journee(AncreServeur? ancre) {
    final List<SeanceEnseignant> seances =
        ref.watch(seancesEnseignantProvider).value ??
        const <SeanceEnseignant>[];
    return CadenceSeance(
      lire: ref.watch(heureEnseignantProvider),
      instants: <DateTime>[
        for (final SeanceEnseignant s in seances)
          ...basculesSeance(
            s.debut,
            s.fin,
            grace: ref.watch(
              depassementClasseProvider(
                classePourDepassement(s.groupeId, s.fin),
              ),
            ),
          ),
      ],
      entreesServeur: <DateTime>[
        for (final SeanceEnseignant s in seances) entreeSeance(s.debut),
      ],
      heureServeur: heureDejaServeur(ancre),
      constructeur: (DateTime maintenant) =>
          _avec(_haloEnseignant(ref, maintenant, ancre)),
    );
  }

  /// L'enfant sur son compte : l'heure du serveur, l'entree a T-5 et la fin a
  /// l'instant exact. Sans cette heure, ou l'acces ferme, aucun halo.
  Widget _eleve(AncreServeur? ancre) {
    final AsyncValue<List<Seance>> lues = ref.watch(seancesProvider);
    final ({bool ferme, bool enLecture}) acces = rejoindreSelonAcces(
      ref.watch(accesAppelantProvider),
    );
    if (erreurARemplacer(lues) || acces.ferme || acces.enLecture) {
      return _avec(null);
    }
    final List<Seance> seances = avecCoursSansSeanceEleve(
      lues.value ?? const <Seance>[],
      ref.watch(coursDuMomentProvider).value ?? const <Map<String, dynamic>>[],
    );
    return CadenceSeance(
      lire: ref.watch(horlogeAppareilProvider),
      entreesServeur: <DateTime>[
        for (final Seance s in seances) ...<DateTime>[
          entreeSeance(s.debut),
          s.fin,
        ],
      ],
      heureServeur: heureServeurParAncre(ancre),
      constructeur: (DateTime m) {
        final DateTime? serveur = serveurAuMoment(ancre, m);
        final Seance? cours = serveur == null
            ? null
            : coursOuvertDeLEleve(seances, serveur);
        return _avec(
          cours == null
              ? null
              : EtatHaloCompte.salle(
                  action: t.classe.entree.rejoindre,
                  chemin: Routes.eleve,
                  agir: (BuildContext c) =>
                      unawaited(entrerEnSalleEleve(c, cours)),
                ),
        );
      },
    );
  }

  Widget _avec(EtatHaloCompte? salle) => widget.construire(
    context,
    haloPrioritaire(notifications: widget.notifications, salle: salle),
  );
}

EtatHaloCompte? _haloTuteur(WidgetRef ref, DateTime? instant) {
  final ({ProfilEleveFoyer eleve, SalleDeLEleve salle})? ouverte = ref.watch(
    salleOuverteDuFoyerProvider(instant),
  );
  if (ouverte == null) return null;
  final ProfilEleveFoyer eleve = ouverte.eleve;
  // Le filtre de l'avant-salle (T-20 a T-5) est dans
  // `salleOuverteDuFoyerProvider`, par enfant (revue adverse, points 2 et 3).
  return EtatHaloCompte.salle(
    action: t.classe.seance.rejoindreAvec(prenom: eleve.prenom),
    chemin: Routes.tuteurAccueil,
    agir: (BuildContext contexte) => rejoindreSalleDeLEleve(
      contexte,
      eleve: eleve,
      salle: ouverte.salle,
      versAccueil: () => GoRouter.of(contexte).go(Routes.tuteurAccueil),
    ),
  );
}

EtatHaloCompte? _haloEnseignant(
  WidgetRef ref,
  DateTime instant,
  AncreServeur? ancre,
) {
  final CarteSeanceEnseignant? carte = ref.watch(
    carteSeanceEnseignantProvider(instant),
  );
  if (carte == null || carte.cta.etat != EtatCtaSeance.rejoindre) return null;
  if (ctaSelonServeur(
    carte.cta,
    debut: carte.seance.debut,
    maintenantAppareil: instant,
    maintenantServeur: instant,
  ).essaiSeulement) {
    return null;
  }
  return EtatHaloCompte.salle(
    action: t.enseignant.journee.rejoindreSalle,
    chemin: Routes.enseignantJournee,
    agir: (BuildContext contexte) =>
        rejoindreSeanceEnseignant(contexte, carte.seance),
  );
}

/// Un seul halo a la fois, le plus prioritaire l'emporte : Urgent, puis la
/// salle ouverte, puis Nouveau.
EtatHaloCompte? haloPrioritaire({
  required EtatHaloCompte? notifications,
  required EtatHaloCompte? salle,
}) => notifications?.nature == NatureHalo.urgent
    ? notifications
    : salle ?? notifications;

/// Le halo vert de l'eleve adulte : l'entree de la carte de sa Classe, lue
/// avec la cle meme de son Accueil (eleve, vouvoye, concierge branche) ; le
/// bouton reprend le libelle de la carte et son geste (`preparerSalleEleve`).
EtatHaloCompte? _haloAdulte(WidgetRef ref) {
  final String? groupeId = ref.watch(accueilAdulteProvider).value?.groupeId;
  if (groupeId == null) return null;
  final EntreeCarte? entree = ref.watch(
    entreeGroupeProvider((
      groupeId: groupeId,
      role: RoleEspaceGroupe.eleve,
      tutoiement: false,
      seanceParServeur: true,
    )),
  );
  final EmplacementEntree? emplacement = entree?.emplacement;
  if (entree == null ||
      emplacement == null ||
      !entree.rejoignable ||
      emplacement.essaiSeulement) {
    return null;
  }
  return EtatHaloCompte.salle(
    action: emplacement.libelle,
    chemin: Routes.eleveAdulte,
    agir: (BuildContext contexte) =>
        preparerSalleEleve(contexte, entree.groupe),
  );
}
