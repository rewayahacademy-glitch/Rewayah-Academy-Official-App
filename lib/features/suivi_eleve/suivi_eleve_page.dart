import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/age_eleve.dart' show portAgeEleveProvider;
import '../../core/domain/enums.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/planning/service_planning.dart';
import '../../core/presence/service_presence.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/seance_annulee/motif_annulation.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/suivi/service_suivi.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_metriques.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/data_collection.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ligne_presence.dart';
import '../../core/widgets/nav_shell.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../pause_famille/entree_pause.dart';
import '../point_seance/historique_seances.dart';
import '../suivi_foyer/carte_messages_academie.dart';
import '../suivi_foyer/carte_suivi_pedagogique.dart';
import '../suivi_foyer/composants_historique.dart' show SuiteHistorique;
import '../suivi_foyer/filtres_historique.dart' show libelleStatut, statutDe;
import '../suivi_foyer/vue_suivi_foyer.dart';
import 'entree_bibliotheque.dart';

/// Le suivi de l'eleve : une lecture de la meme projection que `TUT-06`.
///
/// La borne d'acces vient de `mes_seances_v` et `presence_seance_v`. Cette
/// page ne filtre donc pas les eleves cote client et ne rend aucune donnee
/// d'un autre participant.
class SuiviElevePage extends ConsumerStatefulWidget {
  /// Cree le suivi de l'eleve.
  const SuiviElevePage({super.key, this.horloge = DateTime.now});

  /// Horloge injectable pour les libelles de date et les durees de presence.
  final DateTime Function() horloge;

  @override
  ConsumerState<SuiviElevePage> createState() => _SuiviElevePageEtat();
}

class _SuiviElevePageEtat extends ConsumerState<SuiviElevePage> {
  Timer? _minuteur;
  late DateTime _maintenant = widget.horloge();

  @override
  void initState() {
    super.initState();
    _minuteur = Timer.periodic(const Duration(minutes: 1), (Timer _) {
      if (mounted) {
        setState(() => _maintenant = widget.horloge());
      }
    });
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  void _relire() {
    ref
      ..invalidate(seancesDeMonSuiviProvider)
      ..invalidate(presenceDuSuiviProvider);
  }

  @override
  Widget build(BuildContext context) {
    // HEURES-PROFIL H1 (12/11/2026) : la page ecoute le fuseau du profil ;
    // quand il arrive apres son premier rendu, ses heures se redessinent.
    ref.watch(monHorlogeProvider);
    final AsyncValue<List<Seance>> seances = ref.watch(
      seancesDeMonSuiviProvider,
    );
    final AsyncValue<List<PresenceParticipant>?> presences = ref.watch(
      presenceDuSuiviProvider,
    );
    final VueSuiviFoyer vue = VueSuiviFoyer.depuis(
      seances: seances.value ?? const <Seance>[],
      presences: presences.value,
      maintenant: _maintenant,
      plafond: plafondSuiviFoyer * ref.watch(pagesSuiviProvider),
    );

    return PageShell(
      // Le titre de la page est le libelle de son onglet, lu dans la meme
      // fonction que la barre (garde-cap, 11/11/2026) : une seule source.
      titre: titreOngletSuivi(ref.watch(sessionProvider)),
      defilante: false,
      // BANDE-SUITE (11/11/2026) : la liste passe sous la barre flottante ;
      // `DataCollection` et `_VideDefilant` ajoutent l'encart a leur fin.
      encartBasDansLeCorps: true,
      // Plus d'`Expanded` ici : `PageShell` borne desormais la hauteur de son
      // contenu en mode `defilante: false`.
      child: _Corps(
        vue: vue,
        chargement: seances.isLoading,
        erreur: seances.hasError,
        // Lu seulement en echec : rien d'autre ne depend du reseau ici.
        horsLigne:
            seances.hasError && (ref.watch(horsLigneProvider).value ?? false),
        maintenant: _maintenant,
        // H26 (18/12/2026) : la raison d'une annulation, a « tu » pour
        // l'enfant (mineur ou Interface guidee), la regle de l'Accueil de
        // l'eleve (ELV-2-BIS).
        lecteur:
            AppMetriques.of(context).estEnfant ||
                ref.read(portAgeEleveProvider).ageDeLEleve().tutoiement
            ? LecteurMotif.enfant
            : LecteurMotif.famille,
        onReessayer: _relire,
      ),
    );
  }
}

/// Le libelle de l'onglet qui mene a cette page, lu dans [destinationsPour],
/// la fonction qui construit la barre (« Ma classe » pour l'eleve, « Suivi »
/// pour l'eleve adulte). Repli sur « Ma classe » hors coquille eleve.
String titreOngletSuivi(SessionState session) {
  final AppRole? role = session.role;
  if (role == null) return t.nav.eleve.maClasse;
  for (final Destination d in destinationsPour(
    role: role,
    mode: InterfaceMode.standard,
    eleveAdulte: session.barreEleveAdulte,
  )) {
    if (d.chemin == Routes.eleveSuivi) return d.libelle;
  }
  return t.nav.eleve.maClasse;
}

class _Corps extends StatelessWidget {
  const _Corps({
    required this.vue,
    required this.chargement,
    required this.erreur,
    required this.horsLigne,
    required this.maintenant,
    required this.lecteur,
    required this.onReessayer,
  });

  final VueSuiviFoyer vue;
  final bool chargement;
  final bool erreur;
  final bool horsLigne;
  final DateTime maintenant;
  final LecteurMotif lecteur;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) {
    // SUIVI-ELEVE (07/11/2026) : « Où j'en suis » en tete, dans tous les
    // etats de la liste des seances (un eleve sans seance passee a deja une
    // etape), puis les messages de l'academie (D1-ter). Defile avec la page.
    // La Bibliotheque passe avant tout (garde-cap, 11/11/2026).
    const Widget tete = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // La Bibliotheque en tete de « Ma classe » (garde-cap, 11/11/2026) :
        // un raccourci vers l'espace Apprendre (lot 5), qui n'a qu'une
        // Bibliotheque.
        EntreeBibliothequeMaClasse(chemin: Routes.eleveApprendre),
        CarteSuiviPedagogique(),
        // CALENDRIER-ET-PAUSES (12/11/2026) : l'eleve adulte demande sa pause ;
        // jamais rendue a un enfant.
        EntreePause(),
        // POINT-DE-SEANCE : l'historique des seances (rien pour le compte
        // d'un enfant de 6 a 9 ans : le serveur ne l'ouvre pas).
        BlocHistoriqueSeances(lignesMax: 4, seulementPoints: true),
        CarteMessagesAcademie(),
      ],
    );

    if (erreur && vue.total == 0) {
      return _VideDefilant(
        tete: tete,
        child: horsLigne
            // EA-HL-DOUBLE-1 : le bandeau dit l'absence de reseau ; le bloc
            // dit ce qui manque.
            ? EtatSansDonnees(quoi: t.eleve.suivi.erreur, onAction: onReessayer)
            : EmptyState(
                message: t.eleve.suivi.erreur,
                icone: AppIcons.avertissement,
                libelleAction: t.commun.reessayer,
                onAction: onReessayer,
              ),
      );
    }

    if (vue.total == 0 && chargement) {
      return const Skeleton.liste(lignes: 5);
    }

    if (vue.lignes.isEmpty) {
      return _VideDefilant(
        tete: tete,
        child: EmptyState(
          message: t.eleve.suivi.vide,
          invitation: t.eleve.suivi.videDetail,
          registre: RegistreVide.subi,
        ),
      );
    }

    final Widget? erreurLecture = erreur
        ? Padding(
            padding: const EdgeInsets.only(top: AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(t.eleve.suivi.erreur),
                Ecart.vSm,
                ActionPrincipale(
                  libelle: t.commun.reessayer,
                  onPress: onReessayer,
                  niveau: NiveauAction.tertiaire,
                  pleineLargeur: false,
                ),
              ],
            ),
          )
        : null;

    return DataCollection<LigneSuivi>(
      // D1-ter (03/11/2026) : « Messages de l'académie » de l'eleve qui lit,
      // s'il y en a ; le serveur ne rend rien a un mineur. SUIVI-ELEVE : le
      // bloc « Où j'en suis » au-dessus. Defile avec la liste.
      tete: tete,
      lignes: vue.lignes,
      cle: (LigneSuivi ligne) => ValueKey<String>(ligne.seance.id),
      colonnes: _colonnesSuiviEleve(maintenant: maintenant, lecteur: lecteur),
      piedDePage: erreurLecture == null
          ? _PiedDePage(vue: vue)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                erreurLecture,
                _PiedDePage(vue: vue),
              ],
            ),
    );
  }
}

class _PiedDePage extends ConsumerWidget {
  const _PiedDePage({required this.vue});

  final VueSuiviFoyer vue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    final TextStyle style =
        Theme.of(context).textTheme.bodySmall ?? const TextStyle();
    final AsyncValue<List<Seance>> lues = ref.watch(seancesDeMonSuiviProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          vue.tronquee
              ? t.eleve.suivi.tronquee(nombre: '${vue.total}')
              : (vue.total == 1
                    ? t.eleve.suivi.finUn
                    : t.eleve.suivi.fin(nombre: '${vue.total}')),
          style: palette.inkMuted.applyTo(style),
        ),
        SuiteHistorique(lues: lues),
      ],
    );
  }
}

List<ColonneDonnees<LigneSuivi>> _colonnesSuiviEleve({
  required DateTime maintenant,
  required LecteurMotif lecteur,
}) => <ColonneDonnees<LigneSuivi>>[
  ColonneDonnees<LigneSuivi>(
    titre: t.eleve.suivi.colonneDate,
    role: RoleColonne.identifiante,
    flex: 3,
    tabulaire: true,
    texte: (LigneSuivi ligne) => _quand(ligne.seance.debut, maintenant),
  ),
  ColonneDonnees<LigneSuivi>(
    titre: t.eleve.suivi.colonneCours,
    flex: 3,
    texte: (_) => t.eleve.suivi.cours,
  ),
  ColonneDonnees<LigneSuivi>(
    titre: t.eleve.suivi.colonneEnseignant,
    flex: 5,
    texte: _enseignant,
  ),
  // SUIVI-ELEVE (07/11/2026) : la meme regle que l'Historique du tuteur
  // (`statutDe`, `libelleStatut`) : la presence mesuree par le serveur, sinon
  // « en cours de verification » les premieres heures, puis « pas encore
  // connue ». Jamais l'etat en direct d'une salle fermee (« Lien coupe ») ;
  // l'etat en direct reste pour un cours a venir ou en cours.
  ColonneDonnees<LigneSuivi>(
    titre: t.eleve.suivi.colonneEtat,
    role: RoleColonne.aPart,
    flex: 4,
    texte: (LigneSuivi l) => _libelleEtat(l, maintenant),
    rendu: (BuildContext context, LigneSuivi ligne) {
      final Widget etat = Semantics(
        label:
            '${t.eleve.suivi.colonneEtat} : ${_libelleEtat(ligne, maintenant)}',
        excludeSemantics: true,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          // Une seance annulee se reconnait d'un coup d'oeil (ANNUL-VIS-1).
          child: ligne.sort == SortDuCours.annule
              ? PastilleEtatSeance(
                  etat: EtatPastilleSeance.annulee,
                  libelle: libelleStatut(ligne),
                )
              : _enCours(ligne, maintenant)
              ? LignePresence(
                  nom: t.eleve.suivi.moi,
                  vue: ligne.presence,
                  afficherConsolide: false,
                )
              : StatusPill(
                  libelle: libelleStatut(ligne),
                  ton: statutDe(ligne).ton,
                ),
        ),
      );
      // H26 (18/12/2026) : la raison d'une annulation sous sa pastille, la
      // meme phrase que l'Accueil (ELV-2-BIS) ; deux lignes, puis « Lire la
      // suite » (regle 7). Sans raison connue, la pastille seule.
      final String? raison = ligne.sort == SortDuCours.annule
          ? ligne.seance.motifAnnulation?.phrase(pour: lecteur)
          : null;
      if (raison == null) return etat;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          etat,
          Ecart.vXs,
          LigneRaisonSeance(
            key: cleRaisonSuiviEleve,
            raison: raison,
            repliable: true,
            lignesMax: lignesRaisonSuiviEleve,
          ),
        ],
      );
    },
  ),
];

/// H26 : la raison d'une seance annulee, sous sa pastille, dans la liste
/// « Ma classe » de l'eleve.
const Key cleRaisonSuiviEleve = ValueKey<String>('suivi-eleve-motif');

/// H26 : une ligne de liste, pas un bloc : deux lignes avant « Lire la
/// suite ».
const int lignesRaisonSuiviEleve = 2;

/// Vrai tant que le cours n'est pas fini : l'etat en direct a alors un sens
/// (« Cours à venir », « En salle »). La mesure du serveur ne vaut qu'une
/// fois le cours fini (elle rend « absente » pour un cours a venir).
bool _enCours(LigneSuivi ligne, DateTime maintenant) =>
    ligne.sort == SortDuCours.tenu && ligne.seance.fin.isAfter(maintenant);

String _libelleEtat(LigneSuivi ligne, DateTime maintenant) =>
    _enCours(ligne, maintenant)
    ? LignePresence.libelle(ligne.presence.etat)
    : libelleStatut(ligne);

String _enseignant(LigneSuivi ligne) =>
    '${ligne.seance.enseignantPrenom} · ${ligne.seance.enseignantIdentifiant}';

/// Jour et heure a l'heure du profil ([chezMoi], HEURES-PROFIL H1).
String _quand(DateTime instant, DateTime maintenantInstant) {
  final DateTime debut = chezMoi(instant);
  final DateTime maintenant = chezMoi(maintenantInstant);
  final String heure = heureChezMoi(instant);
  final DateTime jour = DateTime(debut.year, debut.month, debut.day);
  final DateTime aujourdHui = DateTime(
    maintenant.year,
    maintenant.month,
    maintenant.day,
  );
  final DateTime hier = DateTime(
    maintenant.year,
    maintenant.month,
    maintenant.day - 1,
  );

  if (jour == aujourdHui) {
    return t.eleve.suivi.aujourdhui(heure: heure);
  }
  if (jour == hier) {
    return t.eleve.suivi.hier(heure: heure);
  }
  return t.eleve.suivi.date(date: _jjmmaaaa(debut), heure: heure);
}

String _jjmmaaaa(DateTime quand) =>
    '${quand.day.toString().padLeft(2, '0')}/${quand.month.toString().padLeft(2, '0')}/${quand.year}';

/// Un etat vide centre qui defile quand il ne tient pas : la page ne defile
/// pas (`defilante: false`), et la barre du bas du Mode Accessibilite
/// (MA-CMD-1, onglets de 72) lui laisse moins de hauteur a 390.
class _VideDefilant extends StatelessWidget {
  const _VideDefilant({required this.tete, required this.child});

  /// Ce qui precede l'etat (« Où j'en suis », messages), en haut, defilant.
  final Widget tete;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        return SingleChildScrollView(
          // BANDE-SUITE : la fin s'arrete au-dessus de la barre flottante.
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: contraintes.hasBoundedHeight
                  ? contraintes.maxHeight
                  : 0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[tete, child],
            ),
          ),
        );
      },
    );
  }
}
