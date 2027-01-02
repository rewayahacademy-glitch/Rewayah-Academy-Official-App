// L'accueil de l'eleve adulte (EA-2, planches 1.1 et 5, UX_REVIEW_07
// lignes 2 et 3).
//
// Aucun composant neuf (K-51) : l'en-tete (`EntetePage`,
// `ClocheNotifications`), la lecture du groupe et sa carte de seance CL-4
// (`LecteurGroupe`, `LectureGroupe.carte`, donc
// `CarteSession` et `EmplacementEntree`) sont ceux de l'Espace Classe,
// extraits de `tc_espace_groupe/espace_groupe_page.dart` ; la disposition
// est la grille Bento partagee (`GrilleBento`, BENTO-3) ; « Avant le prochain cours » (`EmplacementAvantProchainCours`, R17),
// les seances passees (`GroupeReglages` : la date, puis une seule ligne, la
// plage ; une pastille pour une absence) et la Bibliotheque unique
// (`BlocBibliotheque`, trois au plus).
//
// Pas de photo de l'eleve dans l'en-tete : K-44 porte sur les ecrans ou
// l'enseignant voit l'eleve (outils/yaaden/YAADEN_RULES.md, ligne 44, « SI
// enseignant ALORS ... photo de l'eleve visible (K-44) » ; REVUE_EN-R m4),
// et ni la planche 1.1 ni 00_MAQUETTES ne la placent ici. La salutation
// tient ainsi sur une ligne a 390 (rectification C6), et passe a la ligne
// entre les mots a 200 %.
//
// Reportes, dits ici : « Voir mon historique » de « Mon parcours »
// (00_MAQUETTES 1.1, P) attend l'historique d'EA-3. La cloche ouvre ce que
// la coquille lui donne : en demonstration, le `NotificationsPage` existant,
// ou se trouve l'invitation recue par le second adulte (EA-7) ; le centre de
// notifications de l'eleve adulte reste a EA-8.
//
// Le seul provider propre a l'ecran, [accueilAdulteProvider], lit le port
// de l'eleve adulte (`port_espace_adulte.dart`), branche sur le serveur par
// `lib/main.dart` ; sans adaptateur il rend `CapaciteIndisponible`
// (EA-BR-04). La demonstration le surcharge (K-28).
//
// DASH-EA-PROD : l'ecran a une route reelle, `/eleve/adulte`
// (`routes_accueil_adulte.dart`), choisie par la capacite
// [capaciteAccueilAdulteProvider], jamais par le role. « Voir tout » des
// dernieres seances ouvre l'historique (`/eleve/adulte/seances`) ; sans
// destination, aucun lien (D9). Le chargement a la forme de la grille Bento
// (D11, revue BENTO-3-R m6).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/fraicheur/ecran_garde.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/mouvement/apparition_douce.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/offres/service_offres.dart' show parcoursFoyerProvider;
import '../../core/planning/journee.dart' show seanceAnnuleeDuJour;
import '../../core/planning/service_planning.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/seance_annulee/motif_annulation.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/suivi/ma_progression.dart';
import '../../core/tc_groupe/concierge_seance.dart' show refusEntreeProvider;
import '../../core/tc_groupe/group_home_vm.dart';
import '../../core/tc_groupe/group_summary_vm.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_horloge/cadence_seance.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bento_tile.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/entete_page.dart';
import '../../core/widgets/grille_bento.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../acces_finance/acces_finance.dart';
import '../acces_finance/bandeau_paiement_attendu.dart';
import '../acces_finance/carte_acces_finance.dart';
import '../accueil_famille/ancre_horloge_serveur.dart'
    show horlogeAppareilProvider;
import '../accueil_famille/carte_choisir_classe.dart';
import '../accueil_famille/carte_entree_espace.dart';
import '../accueil_famille/seances_reportees_famille.dart';
import '../attente_classe/carte_suivi_attente.dart';
import '../attente_classe/suivi_attente_page.dart' show CheminsAttente;
import '../cartes_eleve/carte_chemin.dart';
import '../cartes_eleve/carte_rendez_vous.dart';
import '../cartes_eleve/ouvrir_coran.dart';
import '../installer/installer_page.dart' show LienInstallerApplication;
import '../parcours_offres/libelles_parcours.dart' show detailEtape, titreEtape;
import '../placer/autre_heure_demandee.dart';
import '../point_seance/carte_lecon.dart' show CarteLecon;
import '../semaine/lien_semaine.dart';
import '../tc_espace_groupe/carte_session.dart'
    show
        EmplacementEntreeVue,
        LargeurLectureCarte,
        PartieEntree,
        RendezVousSeance;
import '../tc_espace_groupe/emplacements_groupe.dart';
import '../tc_espace_groupe/entree_groupe.dart';
import '../tc_espace_groupe/espace_groupe_page.dart'
    show LecteurGroupe, LectureGroupe;
import 'port_espace_adulte.dart';
import 'retour_accueil_famille.dart' show retourAccueilFamilleKey;

/// Une seance passee, telle que le serveur la rendrait : la seance, sa date
/// deja rendue, et l'absence seule (une presence est l'etat normal et ne
/// porte aucune pastille, 00_MAQUETTES planche 5, C5).
@immutable
class SeancePasseeAdulte {
  /// Cree la seance passee.
  const SeancePasseeAdulte({
    required this.seance,
    required this.dateRendue,
    this.absence = false,
  });

  /// La seance (plage, Classe, enseignant).
  final Seance seance;

  /// La date, deja rendue par le serveur.
  final String dateRendue;

  /// Vrai quand l'eleve etait absent.
  final bool absence;
}

/// Ce que l'accueil de l'eleve adulte lit, en une fois.
@immutable
class AccueilAdulteVM {
  /// Cree la vue.
  const AccueilAdulteVM({
    required this.prenom,
    this.groupeId,
    this.ligneParcours,
    this.dernieresSeances = const <SeancePasseeAdulte>[],
    this.notificationsNonLues,
  });

  /// Le prenom de l'eleve.
  final String prenom;

  /// Sa Classe, `null` tant qu'il n'en a aucune.
  final String? groupeId;

  /// « Mon parcours », une ligne deja rendue ; `null` : pas de section.
  final String? ligneParcours;

  /// Les dernieres seances, les plus recentes d'abord (trois montrees).
  final List<SeancePasseeAdulte> dernieresSeances;

  /// Les notifications non lues, telles que le service les rend.
  final int? notificationsNonLues;
}

/// L'accueil de l'eleve adulte, lu par [portEspaceAdulteProvider]
/// (`espace_eleve_adulte`, `seances_passees_eleve_adulte`, migration
/// 20261102700000). Sans adaptateur, ou pour un compte qui n'est pas eleve
/// autonome : `CapaciteIndisponible`, que `BlocAsynchrone` dit comme tel,
/// sans « Reessayer ». La demonstration le surcharge.
final FutureProvider<AccueilAdulteVM> accueilAdulteProvider =
    FutureProvider<AccueilAdulteVM>(
      (Ref ref) => ref
          .watch(portEspaceAdulteProvider)
          .accueil(limite: AccueilAdultePage.limite),
      // Une coupure passagere se relance seule ; une capacite absente, jamais.
      retry: relanceBornee,
    );

/// La capacite « accueil de l'eleve adulte » du compte connecte : vraie quand
/// le serveur sert `accueil_eleve_adulte` a ce compte eleve. C'est elle, et non
/// un role, qui fait ouvrir `/eleve` sur l'Accueil adulte
/// (`routes_accueil_adulte.dart`).
///
/// Une premiere lecture en echec, ou un refus du serveur, la laisse fausse : `/eleve`
/// garde l'accueil de l'eleve, rien n'est suppose. Une relecture qui tombe en
/// panne la garde vraie : « Rejoindre » ne disparait pas sur un reseau faible
/// ([erreurARemplacer]). Elle n'est lue que pour un compte « eleve autonome »
/// (`SessionState.eleveAutonome`).
final Provider<bool> capaciteAccueilAdulteProvider = Provider<bool>((Ref ref) {
  // L'adulte inscrit est un compte tuteur (`guardian`) ; c'est la capacite «
  // eleve autonome » servie (C-24), non le role, qui ouvre l'accueil adulte.
  final bool autonome = ref.watch(
    sessionProvider.select((SessionState s) => s.eleveAutonome),
  );
  if (!autonome) return false;
  final AsyncValue<AccueilAdulteVM> lecture = ref.watch(accueilAdulteProvider);
  return lecture.hasValue && !erreurARemplacer(lecture);
});

/// L'accueil de l'eleve adulte : salutation et cloche, prochaine seance, «
/// Avant le prochain cours » (s'il y a quelque chose a faire), « Mon parcours »
/// en une ligne, dernieres seances (3) et ressources de la Classe (3). Grille
/// Bento en hauteur de contenu.
class AccueilAdultePage extends ConsumerWidget {
  /// Cree l'accueil.
  const AccueilAdultePage({
    super.key,
    this.onNotifications,
    this.onRejoindre,
    this.onVoirRessources,
    this.onVoirDernieresSeances,
    this.onVoirMaClasse,
    this.onVoirTravail,
    this.onMesFinances,
    this.onRetourAccueilFamille,
    this.messagesNonLus = 0,
    this.onMessages,
  });

  /// Le nombre de conversations non lues. Sa barre n'a pas d'onglet Messages :
  /// une reponse de l'enseignant ou de la direction s'annonce ici, et
  /// seulement quand elle attend.
  final int messagesNonLus;

  /// Ouvre les conversations non lues. Nul : pas de ligne (D9).
  final VoidCallback? onMessages;

  /// La cle de la ligne des conversations non lues.
  static const Key messagesKey = Key('adulte.accueil.messages');

  /// Revient a l'Accueil famille : le tuteur qui suit aussi des cours a un
  /// foyer a retrouver. Nul : pas de carte (D9).
  final VoidCallback? onRetourAccueilFamille;

  /// Ouvre ses finances. Nul : pas de carte (D9). La carte reste sous tous les
  /// etats de l'accueil : ses finances ne dependent pas de cette lecture.
  final VoidCallback? onMesFinances;

  /// La cle de la carte « Paiements ».
  static const Key financesKey = Key('adulte.accueil.finances');

  /// Ouvre le centre de notifications. Nul : pas de cloche (aucune cloche
  /// inerte, D9).
  final VoidCallback? onNotifications;

  /// Ouvre l'historique des seances passees (« Voir tout », D6). Nul : pas
  /// de lien (D9).
  final VoidCallback? onVoirDernieresSeances;

  /// Ce que fait le bouton de l'emplacement d'entree.
  final void Function(GroupSummaryVM groupe)? onRejoindre;

  /// Ouvre la Bibliotheque de la Classe.
  final void Function(String groupeId)? onVoirRessources;

  /// Ouvre Ma classe (N2, E1 : `/eleve/adulte/classe`). Sans destination,
  /// pas de lien.
  final VoidCallback? onVoirMaClasse;

  /// Ouvre le travail a preparer (« Réviser »). Nul : pas de lien.
  final VoidCallback? onVoirTravail;

  /// Le nombre de dernieres seances et de ressources montrees.
  static const int limite = 3;

  /// La cle de « Rejoindre » epingle au-dessus de la barre du bas.
  static const Key rejoindreEpingleKey = Key('adulte.accueil.rejoindreEpingle');

  /// La cle de la seance d'aujourd'hui annulee.
  static const Key annuleeKey = Key('adulte.accueil.annulee');

  /// La cle du corps de l'accueil (une colonne, ou deux sur grand ecran).
  static const Key corpsKey = Key('adulte.accueil.corps');

  /// Largeur minimale (texte 100 %) de la colonne de droite : elle y lit ses
  /// lignes sans couper un mot (comme la pile « A faire » de l'accueil famille).
  static const double largeurMinColonneDroite = 300;

  /// La cle du bloc « rien a afficher » hors ligne.
  static const Key sansDonneesKey = Key('adulte.accueil.sansDonnees');

  /// Le lien « Voir ma classe » (N2, E1).
  static const Key voirMaClasseKey = Key('adulte.accueil.voirMaClasse');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(monHorlogeProvider);
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    // Hors ligne se dit une fois : le bandeau de `PageShell` le dit ; une
    // lecture deja faite reste affichee, et sans elle le bloc dit ce qui
    // manque. Une capacite absente reste dite indisponible. La veille relit cet
    // accueil a chaque changement de classe ou de seance : une relecture ratee
    // ne remplace jamais « Rejoindre » par un echec. Seule une capacite retiree
    // par le serveur ferme la page.
    final AsyncValue<AccueilAdulteVM> lue = ref.watch(accueilAdulteProvider);
    final AsyncValue<AccueilAdulteVM> lecture = lectureHorsLigne(
      lue,
      horsLigne: horsLigne || lue.error is! CapaciteIndisponible,
    );
    final AccueilAdulteVM? vue = lecture.value;
    void relire() => ref.invalidate(accueilAdulteProvider);
    // Son acces, borne a sa session : seances fermees, Rejoindre est retire et
    // la copie le dit ; en lecture, Rejoindre reste inerte. Production (port
    // neutre), echec : rien ne change, et jamais selon un solde.
    final ({bool ferme, bool enLecture}) acces = rejoindreSelonAcces(
      ref.watch(accesAppelantProvider),
    );
    final bool echecHorsLigne = sansDonneesHorsLigne(
      lecture,
      horsLigne: horsLigne,
    );
    // Pendant le chargement, l'en-tete garde sa place : une ligne de squelette
    // pour la salutation, et la cloche deja posee. Une lecture en echec que
    // Riverpod relance reste `isLoading` : sans `hasError`, pas de ligne de
    // squelette au-dessus d'un etat d'echec ou d'indisponibilite.
    final Widget? entete =
        vue != null || (lecture.isLoading && !lecture.hasError)
        ? _Salutation(
            prenom: vue?.prenom,
            nonLues: vue?.notificationsNonLues,
            onNotifications: onNotifications,
          )
        : null;
    final String? groupeId = erreurARemplacer(lecture) ? null : vue?.groupeId;
    final EntreeCarte? entree = groupeId == null
        ? null
        : ref.watch(
            entreeGroupeProvider((
              groupeId: groupeId,
              role: RoleEspaceGroupe.eleve,
              tutoiement: false,
              seanceParServeur: onRejoindre != null,
            )),
          );
    // Ce qui reste à payer, avant tout le reste de la page.
    final String? soi = monProfil(ref);
    final bool du = paiementAttenduDe(ref, soi) != null;
    // Au telephone, « Rejoindre » passait sous la barre du bas : il est epingle
    // juste au-dessus d'elle, comme sur l'Accueil de la famille. Rien d'autre
    // ne change de place.
    final bool epingler =
        onRejoindre != null &&
        (entree?.rejoignable ?? false) &&
        // « Essayer la caméra » n'est pas épinglé devant un paiement dû.
        (!du || (entree?.auCours ?? false)) &&
        AppGabarit.de(context) == Gabarit.mobile &&
        MediaQuery.sizeOf(context).height >= AppGabarit.hauteurMinEpingle;
    final Widget page = PageShell(
      entete: entete,
      // Sans lecture de l'accueil (indisponible, echec), la cloche reste : le
      // centre de notifications ne depend pas de cette lecture.
      actionsEntete: entete == null && onNotifications != null
          ? <Widget>[ClocheNotifications(onPress: onNotifications)]
          : const <Widget>[],
      child: PaiementDabord(
        du: du,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (du)
              BandeauPaiementAttendu(
                eleveId: soi,
                enSecond: entree?.auCours ?? false,
                ecartApres: Ecart.vLg,
              ),
            _AvecFinances(
              onMesFinances: onMesFinances,
              onRetourAccueilFamille: onRetourAccueilFamille,
              child: _AvecSuiviAttente(
                messagesNonLus: messagesNonLus,
                onMessages: onMessages,
                child: echecHorsLigne
                    ? EtatSansDonnees(
                        key: sansDonneesKey,
                        quoi: t.adulte.accueil.sansDonnees,
                        onAction: relire,
                      )
                    : BlocAsynchrone<AccueilAdulteVM>(
                        valeur: lecture,
                        squelette: const SqueletteAccueilAdulte(),
                        titreEchec: t.adulte.accueil.echec,
                        onReessayer: relire,
                        construire: (AccueilAdulteVM vue) => _Corps(
                          vue: vue,
                          acces: acces,
                          epingle: epingler,
                          onRejoindre: onRejoindre,
                          onVoirRessources: onVoirRessources,
                          onVoirDernieresSeances: onVoirDernieresSeances,
                          onVoirMaClasse: onVoirMaClasse,
                          onVoirTravail: onVoirTravail,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
    final MediaQueryData media = MediaQuery.of(context);
    // Le meme arbre avec et sans le bouton : la page garde son defilement.
    return Column(
      children: <Widget>[
        Expanded(
          child: MediaQuery(
            data: epingler ? media.removePadding(removeBottom: true) : media,
            child: page,
          ),
        ),
        if (epingler)
          ColoredBox(
            color: AppPalette.of(context).surfaceCanvas.background,
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.sm + media.padding.bottom,
              ),
              child: EmplacementEntreeVue(
                key: rejoindreEpingleKey,
                emplacement: entree!.emplacement!,
                partie: PartieEntree.bouton,
                onEntrer: () => onRejoindre!(entree.groupe),
                motifAttente: entree.enLecture
                    ? t.tc.groupe.carte.entreeSePrepare
                    : null,
                refus: ref.watch(refusEntreeProvider)[groupeId],
              ),
            ),
          ),
      ],
    );
  }
}

/// Le suivi de l'attente de la classe en tete de l'accueil, tant qu'il n'est
/// pas termine ; silencieux sans demande.
class _AvecSuiviAttente extends StatelessWidget {
  const _AvecSuiviAttente({
    required this.messagesNonLus,
    required this.onMessages,
    required this.child,
  });

  final int messagesNonLus;
  final VoidCallback? onMessages;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      if (messagesNonLus > 0 && onMessages != null) ...<Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: LienFleche(
            key: AccueilAdultePage.messagesKey,
            icone: AppIcons.discussion,
            libelle: t.com.socle.conversationsNonLues(n: messagesNonLus),
            alignerEnDebut: true,
            onPress: onMessages,
          ),
        ),
        Ecart.vMd,
      ],
      const AutresHeuresDemandees(),
      const CarteSuiviAttente(chemins: CheminsAttente.adulte),
      // Une ligne discrète sous la salutation, rendue seulement sur un
      // téléphone où l'application n'est pas installée.
      const LienInstallerApplication(ecartApres: Ecart.vSm),
      child,
    ],
  );
}

/// L'accueil, suivi de la carte de ses finances quand elle a une
/// destination. Pleine largeur, sous la grille : jamais deux cartes de meme
/// taille cote a cote.
class _AvecFinances extends StatelessWidget {
  const _AvecFinances({
    required this.child,
    required this.onMesFinances,
    required this.onRetourAccueilFamille,
  });

  final Widget child;
  final VoidCallback? onMesFinances;
  final VoidCallback? onRetourAccueilFamille;

  @override
  Widget build(BuildContext context) {
    final VoidCallback? ouvrir = onMesFinances;
    final VoidCallback? retour = onRetourAccueilFamille;
    if (ouvrir == null && retour == null) return child;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        child,
        if (ouvrir != null) ...<Widget>[
          Ecart.vSection,
          CarteAccesFinance(
            key: AccueilAdultePage.financesKey,
            titre: t.adulte.monEspace.paiements,
            phrase: t.adulte.accueil.financesPhrase,
            onPress: ouvrir,
          ),
        ],
        if (retour != null) ...<Widget>[
          Ecart.vSection,
          CarteEntreeEspace(
            key: retourAccueilFamilleKey,
            icone: AppIcons.accueil,
            titre: t.adulte.accueil.retourFoyerTitre,
            phrase: t.adulte.accueil.retourFoyerPhrase,
            onPress: retour,
          ),
        ],
      ],
    );
  }
}

/// La salutation en une ligne et la cloche ; [prenom] `null` pendant le
/// chargement.
class _Salutation extends StatelessWidget {
  const _Salutation({
    required this.prenom,
    required this.nonLues,
    required this.onNotifications,
  });

  final String? prenom;
  final int? nonLues;
  final VoidCallback? onNotifications;

  @override
  Widget build(BuildContext context) {
    // Sans destination, pas de cloche : jamais une cloche inerte (D9).
    final VoidCallback? ouvrir = onNotifications;
    final List<Widget> cloche = ouvrir == null
        ? const <Widget>[]
        : <Widget>[ClocheNotifications(onPress: ouvrir, nonLues: nonLues)];
    final String? p = prenom;
    if (p == null) {
      return Row(
        children: <Widget>[
          const Expanded(
            child: ExcludeSemantics(child: Skeleton(hauteur: AppSpacing.xxxl)),
          ),
          if (cloche.isNotEmpty) ...<Widget>[Ecart.hXs, ...cloche],
        ],
      );
    }
    return EntetePage(
      titre: t.adulte.accueil.salutation(prenom: p),
      actions: cloche,
    );
  }
}

class _Corps extends StatelessWidget {
  const _Corps({
    required this.vue,
    required this.acces,
    required this.epingle,
    this.onRejoindre,
    this.onVoirRessources,
    this.onVoirDernieresSeances,
    this.onVoirMaClasse,
    this.onVoirTravail,
  });

  final AccueilAdulteVM vue;
  final ({bool ferme, bool enLecture}) acces;

  /// Vrai quand la page porte « Rejoindre » elle-meme, epingle.
  final bool epingle;
  final void Function(GroupSummaryVM groupe)? onRejoindre;
  final void Function(String groupeId)? onVoirRessources;

  /// Ouvre Ma classe (N2, E1 : `/eleve/adulte/classe`). Sans destination,
  /// pas de lien.
  final VoidCallback? onVoirMaClasse;

  /// Ouvre le travail a preparer (« Réviser »). Nul : pas de lien.
  final VoidCallback? onVoirTravail;
  final VoidCallback? onVoirDernieresSeances;

  @override
  Widget build(BuildContext context) {
    final String? groupeId = vue.groupeId;

    // Sans Classe : la carte « Choisir un horaire » quand c'est a lui de
    // choisir, sinon un etat subi.
    if (groupeId == null) {
      return const SansClasseAdulte();
    }

    // Un adulte deja place (import, placement par la direction) peut n'avoir
    // pas termine sa fiche ; la relance de la direction lui promet le bouton :
    // il est la, sous sa seance et son chemin.
    final Widget classe = LecteurGroupe(
      groupeId: groupeId,
      seanceParServeur: onRejoindre != null,
      squelette: const SqueletteAccueilAdulte(),
      construire: (BuildContext contexte, LectureGroupe lecture) => _Sections(
        vue: vue,
        groupeId: groupeId,
        lecture: lecture,
        acces: acces,
        epingle: epingle,
        onRejoindre: onRejoindre,
        onVoirRessources: onVoirRessources,
        onVoirDernieresSeances: onVoirDernieresSeances,
        onVoirMaClasse: onVoirMaClasse,
        onVoirTravail: onVoirTravail,
      ),
    );
    return classe;
  }
}

/// Le profil de la personne connectee ; nul quand la session est illisible :
/// rien ne s'ajoute alors a l'accueil.
String? monProfil(WidgetRef ref) {
  try {
    return ref.watch(sessionProvider.select((SessionState s) => s.profileId));
  } on Object {
    return null;
  }
}

/// Le propre parcours de l'adulte connecte (`parcoursFoyerProvider`),
/// `null` tant qu'elle n'est pas lue.
/// Une lecture en echec (session ou parcours illisibles) vaut `null` : rien
/// ne s'ajoute a l'accueil, qui reste celui d'avant.
ParcoursApprenant? _monParcours(WidgetRef ref) {
  try {
    final String? soi = monProfil(ref);
    return soi == null
        ? null
        : ref
              .watch(parcoursFoyerProvider)
              .value
              ?.where((ParcoursApprenant p) => p.eleveId == soi)
              .firstOrNull;
  } on Object {
    return null;
  }
}

/// Vrai pour l'adulte deja place dont la fiche n'est pas terminee.
bool ficheATerminer(WidgetRef ref) {
  final ParcoursApprenant? moi = _monParcours(ref);
  return moi != null && etapeParcours(moi) == EtapeParcours.aPersonnaliser;
}

/// L'accueil de l'adulte sans Classe. Admis, il doit choisir un horaire dans la
/// vitrine pour que la direction le place : avant ce correctif, cet ecran
/// disait seulement « Aucune classe pour le moment » et aucun chemin ne menait
/// a la vitrine depuis l'espace de l'adulte (deux adultes admis les 1er et
/// 2/12, offres publiees dans leur langue, jamais arrives au choix). Quand son
/// propre parcours (`parcoursFoyerProvider`) en est au choix de l'horaire, la
/// carte de l'Accueil du tuteur (`CarteChoisirClasse`) le mene a
/// `Routes.parcoursPour(soi)` ; elle s'efface d'elle-meme des qu'une demande
/// vit (le suivi prend le relais). Lecture en cours, en echec ou sans parcours
/// : l'etat subi d'avant.
class SansClasseAdulte extends ConsumerWidget {
  /// Cree le bloc.
  const SansClasseAdulte({super.key});

  /// La cle de l'etat subi « Aucune classe pour le moment ».
  static const Key aucuneClasseKey = Key('adulte.accueil.aucuneClasse');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ParcoursApprenant? moi = _monParcours(ref);
    final EtapeParcours? etape = moi == null ? null : etapeParcours(moi);
    if (moi != null && etape == EtapeParcours.horaireAChoisir) {
      return CarteChoisirClasse(apprenant: moi, soi: true);
    }
    // Sa fiche d'inscription n'est pas terminee (`onboarding_fait_le` vide, le
    // manque que la direction relance) : le bouton de l'Accueil du tuteur
    // (`BlocParcours`), ici pour lui-meme.
    if (etape == EtapeParcours.aPersonnaliser) {
      return const CartePersonnaliserAdulte();
    }
    return EmptyState(
      key: aucuneClasseKey,
      message: t.adulte.accueil.aucuneClasse,
      invitation: t.adulte.accueil.aucuneClasseDetail,
      icone: AppIcons.cours,
      registre: RegistreVide.subi,
    );
  }
}

/// La carte « Parcours a personnaliser » de l'eleve adulte sans Classe dont la
/// fiche d'inscription n'est pas terminee. Les mots de l'Accueil du tuteur
/// (`BlocParcours` : titre de l'etape, sa phrase a la deuxieme personne, «
/// Personnaliser le parcours ») ; le bouton empile son propre parcours
/// (`Routes.eleveAdulteParcours`), la meme page que celle du tuteur. Ouvrir
/// n'ecrit rien : la fiche ne s'enregistre qu'a la fin des questions
/// (`enregistrer_profil_apprentissage`).
class CartePersonnaliserAdulte extends StatelessWidget {
  /// Cree la carte.
  const CartePersonnaliserAdulte({super.key});

  /// La cle de la carte.
  static const Key carteKey = ValueKey<String>('adulte.accueil.personnaliser');

  /// La cle du bouton « Personnaliser le parcours ».
  static const Key boutonKey = ValueKey<String>(
    'adulte.accueil.personnaliser.bouton',
  );

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    // R-04 : jamais une carte de telephone etiree sur toute la largeur.
    return ApparitionPresence(
      child: Align(
        alignment: AlignmentDirectional.topStart,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: CarteChoisirClasse.largeurMax,
          ),
          child: BentoTile(
            key: carteKey,
            contourFort: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  titreEtape(EtapeParcours.aPersonnaliser),
                  style: textes.titleMedium,
                ),
                Ecart.vSm,
                Text(
                  detailEtape(
                    EtapeParcours.aPersonnaliser,
                    prenom: '',
                    minimumLancement: null,
                    soi: true,
                  ),
                  style: textes.bodyMedium,
                ),
                Ecart.vMd,
                ActionPrincipale(
                  key: boutonKey,
                  libelle: t.parcours.commencer,
                  affirmee: true,
                  niveau: PaiementDabord.niveau(context),
                  onPress: () => unawaited(
                    GoRouter.of(context).push<void>(Routes.eleveAdulteParcours),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// La seance d'aujourd'hui, annulee : son heure barree, « Annulée » et
/// pourquoi. La carte de seance, elle, montre deja le cours suivant : sans ce
/// bloc, l'eleve ne savait nulle part que son cours n'aurait pas lieu. Rien
/// sinon, ni pendant la lecture, ni quand elle echoue.
class _SeanceAnnuleeAujourdhui extends ConsumerWidget {
  const _SeanceAnnuleeAujourdhui();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<Seance> annulees = <Seance>[
      for (final Seance s
          in ref.watch(seancesProvider).value ?? const <Seance>[])
        if (s.statut?.estAnnulee ?? false) s,
    ];
    if (annulees.isEmpty) return const SizedBox.shrink();
    return CadenceSeance(
      lire: ref.watch(horlogeAppareilProvider),
      instants: <DateTime>[for (final Seance s in annulees) s.fin],
      constructeur: (DateTime maintenant) {
        final Seance? annulee = seanceAnnuleeDuJour(annulees, maintenant);
        return annulee == null
            ? const SizedBox.shrink()
            : _CarteAnnulee(seance: annulee);
      },
    );
  }
}

class _CarteAnnulee extends StatelessWidget {
  const _CarteAnnulee({required this.seance});

  final Seance seance;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: LargeurLectureCarte(
        child: AppCard(
          key: AccueilAdultePage.annuleeKey,
          surface: surfaceCarteSeance(palette, annulee: true),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: PastilleEtatSeance(etat: EtatPastilleSeance.annulee),
              ),
              Ecart.vMd,
              TexteHeureSeance(
                heure: t.adulte.accueil.annuleeA(
                  heure: heureChezMoi(seance.debut),
                ),
                annulee: true,
                style: palette.inkStrong.applyTo(
                  textes.titleMedium ?? const TextStyle(),
                ),
              ),
              Ecart.vXs,
              Text(t.tuteur.accueil.seanceAnnulee, style: textes.bodyMedium),
              Ecart.vXs,
              LigneRaisonSeance(
                raison: phraseMotifAnnulation(
                  seance.motifAnnulation,
                  pour: LecteurMotif.famille,
                ),
                repliable: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Sections extends ConsumerWidget {
  const _Sections({
    required this.vue,
    required this.groupeId,
    required this.lecture,
    required this.acces,
    required this.epingle,
    this.onRejoindre,
    this.onVoirRessources,
    this.onVoirDernieresSeances,
    this.onVoirMaClasse,
    this.onVoirTravail,
  });

  final AccueilAdulteVM vue;
  final String groupeId;
  final LectureGroupe lecture;
  final ({bool ferme, bool enLecture}) acces;

  /// Vrai quand la page porte « Rejoindre » elle-meme, epingle.
  final bool epingle;
  final void Function(GroupSummaryVM groupe)? onRejoindre;
  final void Function(String groupeId)? onVoirRessources;

  /// Ouvre Ma classe (N2, E1 : `/eleve/adulte/classe`). Sans destination,
  /// pas de lien.
  final VoidCallback? onVoirMaClasse;

  /// Ouvre le travail a preparer (« Réviser »). Nul : pas de lien.
  final VoidCallback? onVoirTravail;
  final VoidCallback? onVoirDernieresSeances;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GroupHomeVM espace = lecture.espace;
    final String? soi = monProfil(ref);
    final MaProgression? progression = soi == null
        ? null
        : ref.watch(maProgressionProvider(soi)).value;
    void ouvrirCoran(int page) => ouvrirCoranALaPage(context, ref, page);
    final SlotAction? travail = lecture.portTravailBranche
        ? premierTravail(espace.avantProchainCours)
        : null;
    final LigneRendezVous? reprise = ligneReprise(
      progression,
      onPage: ouvrirCoran,
    );
    final List<SlotAction> autres = <SlotAction>[
      for (final SlotAction a in espace.avantProchainCours)
        // « Reprendre le cours a… » : la ligne « On reprend » le dit deja.
        if (a != travail && (reprise == null || a.intention != null)) a,
    ];
    final String? etape = progression?.suivi?.etapeNomAffiche;
    final EnseignantVM enseignant = espace.identite.enseignant;
    final List<SeancePasseeAdulte> passees = vue.dernieresSeances
        .take(AccueilAdultePage.limite)
        .toList();
    final String? parcours = vue.ligneParcours;

    final List<Widget> seance = <Widget>[
      if (acces.ferme && paiementAttenduDe(ref, soi) == null) ...<Widget>[
        const BandeauAccesAdulte(),
        Ecart.vLg,
      ],
      const _SeanceAnnuleeAujourdhui(),
      KeyedSubtree(
        key: const ValueKey<String>('accueil-adulte-prochaine-seance'),
        child: lecture.carte(
          onRejoindre: onRejoindre,
          boutonEpingle: epingle,
          rendezVous: RendezVousSeance(
            surtitre: LibellesGroupe.joindre(
              espace.identite.libelle,
              LibellesGroupe.enseignantNomme(enseignant),
            ),
            lignes: <LigneRendezVous>[
              ?reprise,
              if (travail != null)
                ligneTravail(
                  travail,
                  // Le travail lui-meme, comme chez le parent.
                  onReviser: onVoirTravail,
                ),
              if (reprise == null &&
                  travail == null &&
                  passees.isEmpty &&
                  etape != null &&
                  etape.isNotEmpty)
                LigneRendezVous(
                  cle: 'premier-cours',
                  titre: t.cartesEleve.premierCours,
                  valeur: t.cartesEleve.premiereEtape(etape: isolerSens(etape)),
                ),
            ],
          ),
        ),
      ),
      // Une seance que personne n'a donnee, et sa nouvelle date, sous la carte
      // de la seance ; rien sinon.
      const BlocSeancesReporteesFamille.lesMiennes(),
      Ecart.vMd,
      LienSemaine(libelle: t.semaine.mienne, chemin: Routes.eleveAdulteSemaine),
      // N2 (E1) : Ma classe, en lien sous la carte de la Classe.
      if (onVoirMaClasse != null) ...<Widget>[
        Ecart.vMd,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: LienFleche(
            key: AccueilAdultePage.voirMaClasseKey,
            libelle: t.accessibilite.accueil.voirMaClasse,
            onPress: onVoirMaClasse,
          ),
        ),
      ],
      // Sa lecon, telle que l'enseignant l'a envoyee ; rien sans lecon.
      const CarteLecon(ecartAvant: Ecart.vXl),
    ];

    // Seulement ce que les donnees demandent : sans action, pas de section.
    final List<Widget> avant = lecture.portTravailBranche && autres.isNotEmpty
        ? <Widget>[
            EmplacementAvantProchainCours(actions: autres, portBranche: true),
          ]
        : const <Widget>[];

    final List<Widget> ligneParcours = parcours == null
        ? const <Widget>[]
        : <Widget>[
            SectionHeader(titre: t.adulte.accueil.parcours),
            Ecart.vMd,
            AppCard(
              child: Text(
                parcours,
                key: const ValueKey<String>('accueil-adulte-parcours'),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ];

    // K-42 point 4 : la date, puis une seule ligne, la plage ; la Classe et
    // l'enseignant sont deja nommes par la carte au-dessus.
    final List<Widget> dernieres = passees.isEmpty
        ? const <Widget>[]
        : <Widget>[
            // « Voir tout » (D6) ouvre l'historique ; sans destination, pas
            // de lien (D9). Meme lien tertiaire, place comme celui des
            // ressources (`BlocBibliotheque`).
            EnteteVoirTout(
              titre: t.adulte.accueil.dernieresSeances,
              libelle: t.tuteur.accueil.voirTout,
              onVoirTout: onVoirDernieresSeances,
            ),
            Ecart.vMd,
            ListeSeancesPassees(
              key: const ValueKey<String>('accueil-adulte-dernieres'),
              seances: passees,
            ),
          ];

    final void Function(String groupeId)? voir = onVoirRessources;
    final Widget ressources = BlocBibliotheque(
      emplacement: espace.bibliotheque,
      titre: t.adulte.accueil.ressources,
      limite: AccueilAdultePage.limite,
      onVoirTout: voir == null ? null : () => voir(groupeId),
    );

    // Deux colonnes, la Classe a gauche (trois cinquiemes : sa seance, « Mon
    // parcours », les dernieres seances), ce qui se prepare a droite (deux
    // cinquiemes : « Avant le prochain cours », les ressources). La colonne de
    // droite exige [largeurMinColonneDroite] x echelle du texte ; dessous, une
    // seule colonne, dans l'ordre d'avant (seance, avant, parcours, dernieres
    // seances, ressources). Aucune section n'est retiree : sans « Avant », la
    // colonne de droite ne porte que les ressources.
    final double echelle = MediaQuery.textScalerOf(context).scale(1);
    Widget section(List<Widget> enfants) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: enfants,
    );
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints contraintes) {
        final double utile = contraintes.maxWidth - GrilleBento.ecart;
        final bool colonnes =
            utile * 2 / 5 >=
            AccueilAdultePage.largeurMinColonneDroite * math.max(1, echelle);
        final Widget bSeance = section(seance);
        final Widget? bChemin = soi != null && cheminAMontrer(progression)
            ? CarteChemin(eleveId: soi, grille: colonnes)
            : null;
        // La fiche a terminer passe sous la seance et le chemin.
        final Widget? bFiche = ficheATerminer(ref)
            ? const CartePersonnaliserAdulte()
            : null;
        final Widget? bAvant = avant.isEmpty ? null : section(avant);
        final Widget? bParcours = ligneParcours.isEmpty
            ? null
            : section(ligneParcours);
        final Widget? bDernieres = dernieres.isEmpty
            ? null
            : section(dernieres);
        final Widget bRessources = section(<Widget>[ressources]);
        List<Widget> pile(List<Widget?> blocs) {
          final List<Widget> presents = blocs.whereType<Widget>().toList();
          return <Widget>[
            for (final (int i, Widget bloc) in presents.indexed) ...<Widget>[
              if (i > 0) Ecart.vSection,
              bloc,
            ],
          ];
        }

        if (!colonnes) {
          return Column(
            key: AccueilAdultePage.corpsKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: pile(<Widget?>[
              bSeance,
              bChemin,
              bFiche,
              bAvant,
              bParcours,
              bDernieres,
              bRessources,
            ]),
          );
        }
        return Row(
          key: AccueilAdultePage.corpsKey,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: pile(<Widget?>[
                  bSeance,
                  bFiche,
                  bParcours,
                  bDernieres,
                ]),
              ),
            ),
            const SizedBox(width: GrilleBento.ecart),
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: pile(<Widget?>[bChemin, bAvant, bRessources]),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Un titre de section et son « Voir tout », places comme ceux des ressources
/// (`BlocBibliotheque`) : sur la ligne du titre, au bord de fin, sur mobile
/// comme sur bureau ; a grande taille de texte
/// ([AppGabarit.seuilTexteColonne]), sous le titre, au bord de debut.
/// `SectionHeader` seul passerait le lien sous le titre des 600 px de large :
/// deux « Voir tout » voisins ne seraient pas au meme endroit. Sans
/// [onVoirTout], pas de lien (D9). Le titre ne coupe aucun mot :
/// `SectionHeader` le rend en `TexteSansCoupure` des que le texte est agrandi,
/// sans le reduire en bloc.
class EnteteVoirTout extends StatelessWidget {
  /// Cree l'en-tete.
  const EnteteVoirTout({
    required this.titre,
    required this.libelle,
    super.key,
    this.onVoirTout,
  });

  /// Le titre de section.
  final String titre;

  /// Le libelle du lien.
  final String libelle;

  /// La destination du lien ; nulle : pas de lien.
  final VoidCallback? onVoirTout;

  @override
  Widget build(BuildContext context) {
    final Widget entete = SectionHeader(titre: titre);
    final VoidCallback? ouvrir = onVoirTout;
    if (ouvrir == null) return entete;
    final bool empile =
        MediaQuery.textScalerOf(context).scale(1) >=
        AppGabarit.seuilTexteColonne;
    // Des 600 points, le lien finit au bord de la carte qui suit.
    final bool auBord = !empile && AppGabarit.de(context) != Gabarit.mobile;
    final Widget lien = IntrinsicWidth(
      child: ActionPrincipale(
        libelle: libelle,
        niveau: NiveauAction.tertiaire,
        pleineLargeur: false,
        margeHorizontaleReduite: auBord,
        affleurantEnFin: auBord,
        onPress: ouvrir,
      ),
    );
    if (empile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          entete,
          Ecart.vSm,
          Align(alignment: AlignmentDirectional.centerStart, child: lien),
        ],
      );
    }
    if (auBord) return TitreEtLien(titre: entete, lien: lien);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Flexible(flex: 2, child: entete),
        Ecart.hLg,
        Flexible(child: lien),
      ],
    );
  }
}

/// Des seances passees en une carte groupee : la date, puis une seule
/// ligne, la plage ; une pastille pour une absence seulement (K-42 point 4).
/// La Classe et l'enseignant ne sont pas repetes. Partagee par l'Accueil
/// (trois seances) et l'historique (toutes).
class ListeSeancesPassees extends StatelessWidget {
  /// Cree la liste.
  const ListeSeancesPassees({required this.seances, super.key});

  /// Les seances, les plus recentes d'abord.
  final List<SeancePasseeAdulte> seances;

  @override
  Widget build(BuildContext context) {
    final MaterialLocalizations l10n = MaterialLocalizations.of(context);
    // FUSEAUX : l'heure du profil, comme la date rendue par le serveur sur la
    // meme ligne ; plus l'heure de l'appareil a cote.
    String heure(DateTime quand) => l10n.formatTimeOfDay(
      TimeOfDay.fromDateTime(chezMoi(quand)),
      alwaysUse24HourFormat: true,
    );
    return GroupeReglages(
      lignes: <LigneRubrique>[
        for (final SeancePasseeAdulte s in seances)
          LigneRubrique(
            icone: AppIcons.cours,
            libelle: s.dateRendue,
            legende: t.enseignant.journee.plage(
              debut: heure(s.seance.debut),
              fin: heure(s.seance.fin),
            ),
            marque: s.absence
                ? StatusPill(
                    libelle: t.adulte.accueil.absence,
                    ton: TonEtat.avertissement,
                  )
                : null,
          ),
      ],
    );
  }
}

/// Le chargement de l'Accueil adulte, a la forme de sa grille Bento : la
/// prochaine seance et « Avant le prochain cours » en grandes tuiles, cote a
/// cote seulement quand chaque moitie offre [largeurMinCarteClasse] x echelle
/// du texte, « Mon parcours » en large, puis dernieres seances et ressources.
/// Aucune fausse donnee : des blocs seuls.
class SqueletteAccueilAdulte extends StatelessWidget {
  /// Cree le squelette.
  const SqueletteAccueilAdulte({super.key});

  /// Hauteur d'une grande tuile qui charge, composee des jetons de ce qu'elle
  /// attend : un titre de section, son ecart, trois lignes de reglage (les
  /// trois dernieres seances ou ressources, [AccueilAdultePage.limite]) et la
  /// marge de la carte.
  static const double hauteurGrande =
      AppSpacing.xxxl +
      AppSpacing.md +
      AccueilAdultePage.limite * AppPage.hauteurReglage +
      AppSpacing.xxl;

  /// Hauteur de « Mon parcours » qui charge : un titre de section, son
  /// ecart et une seule ligne de carte.
  static const double hauteurLarge =
      AppSpacing.xxxl + AppSpacing.md + AppPage.hauteurReglage;

  @override
  Widget build(BuildContext context) {
    final double echelle = MediaQuery.textScalerOf(context).scale(1);
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (BuildContext _, BoxConstraints contraintes) {
          final bool coteACote =
              (contraintes.maxWidth - GrilleBento.ecart) / 2 >=
              largeurMinCarteClasse * math.max(1, echelle);
          TuileBento grande() => TuileBento(
            etendue: EtendueBento.grande,
            etendueLarge: coteACote ? null : const EtendueBento(4, 1),
            child: const Skeleton.tuileBento(hauteur: hauteurGrande),
          );
          return GrilleBento(
            hauteurContenu: true,
            tuiles: <TuileBento>[
              grande(),
              grande(),
              const TuileBento(
                etendue: EtendueBento.large,
                etendueLarge: EtendueBento(4, 1),
                child: Skeleton.tuileBento(hauteur: hauteurLarge),
              ),
              grande(),
              grande(),
            ],
          );
        },
      ),
    );
  }
}
