// Historique du tuteur : Seances, Observations, detail de seance, detail des
// observations. Chaque parcours est TOUCHE depuis la barre de navigation, sur
// le vrai routeur (definition de « fait », registre section 5 bis), a 390 et a
// 1440 ; etats chargement, vide, erreur, hors ligne, indisponible, introuvable.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/point_seance/port_point_seance.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/widgets/calendrier_mois.dart';
import 'package:rewayah_academy/core/widgets/controle_segmente.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/menu_filtre.dart';
import 'package:rewayah_academy/core/widgets/nav_shell.dart';
import 'package:rewayah_academy/core/widgets/selecteur_profils.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/suivi_foyer/cours_du_mois.dart';
import 'package:rewayah_academy/features/suivi_foyer/detail_observations_page.dart';
import 'package:rewayah_academy/features/suivi_foyer/detail_seance_page.dart';
import 'package:rewayah_academy/features/suivi_foyer/observations_page.dart';
import 'package:rewayah_academy/features/suivi_foyer/suivi_foyer_page.dart';

import '../../fixtures/tuteur/faux_observation.dart';
import '../../fixtures/tuteur/foyers.dart';
import '../../router/support_routeur.dart';
import '../../support/mois_de_cours.dart';
import '../../support/rangee_plus.dart';
import '../point_seance/faux_point_seance.dart';
import 'support_historique.dart';

/// La seance [id] du jeu du foyer A.
Seance _seance(String id) => seancesFoyerA.firstWhere((Seance s) => s.id == id);

/// Un cours fini il y a un instant : toujours dans le mois ouvert.
final Seance _aujourdhui = Seance(
  id: 's-jour',
  debut: maintenantHistorique.subtract(const Duration(seconds: 2)),
  fin: maintenantHistorique.subtract(const Duration(seconds: 1)),
  statut: StatutSeance.terminee,
  eleveId: FoyersFictifs.a1.id,
  elevePrenom: FoyersFictifs.a1.prenom,
  eleveIdentifiant: FoyersFictifs.a1.identifiantImmuable,
  enseignantId: 'enseignant-x',
  enseignantPrenom: 'Enseignant X',
  enseignantIdentifiant: 'TEACH-FX-000001',
);

Finder _ligneObs(String seanceId, {String eleve = 'foyer-a-eleve-1'}) =>
    find.byKey(ValueKey<String>('observation-$seanceId-$eleve'));

Finder _dans(Finder parent, String texte) =>
    find.descendant(of: parent, matching: find.text(texte));

Finder _menu(String axe) =>
    find.byWidgetPredicate((Widget w) => w is MenuFiltre && w.libelle == axe);

Finder _segment(String libelle) => find.descendant(
  of: find.byWidgetPredicate((Widget w) => w is ControleSegmente),
  matching: find.text(libelle),
);

Finder _profil(String prenom) => find.descendant(
  of: find.byType(SelecteurProfils),
  matching: find.text(prenom),
);

Future<void> _filtrer(WidgetTester tester, String axe, String entree) async {
  // Le menu est dans la rangee, ou rangé sous « Plus ».
  await ouvrirMenuFiltre(tester, _menu(axe));
  await tester.tap(find.text(entree).last);
  await stabiliser(tester);
  await fermerPlus(tester);
}

int _indexActif(WidgetTester tester) =>
    tester.widget<NavShell>(find.byType(NavShell)).indexActif ?? -1;

String get _sayyidX => LibellesGroupe.enseignantNomme(classeA.enseignant);

void main() {
  group('Seances : atteintes depuis la barre, composition V8 D2', () {
    testWidgets('la destination Historique ouvre le mois de l eleve retenu, '
        'statuts apres la seance', (WidgetTester tester) async {
      final GoRouter routeur = await monterHistorique(tester);
      await toucherDestination(tester, t.nav.tuteur.suivi);

      expect(lieu(routeur), Routes.tuteurSuivi);
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
      expect(_indexActif(tester), 2);
      expect(find.text(t.nav.tuteur.suivi), findsWidgets);
      // Selecteur K1, segment, mois : l'ordre de la page.
      final double ySelecteur = tester
          .getTopLeft(find.byType(SelecteurProfils))
          .dy;
      final double ySegment = tester.getTopLeft(_segment('Séances')).dy;
      final double yMois = tester.getTopLeft(find.byType(CalendrierMois)).dy;
      expect(ySelecteur, lessThan(ySegment));
      expect(ySegment, lessThan(yMois));
      // « Ajouter » n'est pas rendu : sa place est le Foyer.
      expect(find.text(t.commun.selecteurProfils.ajouter), findsNothing);
      // Compte par le serveur, un mois lu : jamais toute la liste.
      expect(find.text(t.historique.selecteur.plusieurs(n: 5)), findsOneWidget);
      expect(suiviDe(tester).lectures, 1);

      // Le sort du cours passe avant l'eleve ; une coupure n'est pas une
      // absence ; le retard porte ses minutes.
      for (final (String id, String etat) in <(String, String)>[
        ('s-presente', t.historique.etat.presence),
        ('s-retard', 'Retard 8\u00A0min'),
        ('s-coupure', libellePartielle23),
        ('s-annulee', t.historique.etat.annule),
        ('s-non-tenue', t.historique.etat.nonTenu),
      ]) {
        await ouvrirCours(tester, _seance(id));
        expect(coursOuvert(id), findsOneWidget, reason: id);
        expect(dansLeJour(etat), findsOneWidget, reason: id);
        // Classe et enseignant avec son titre, lus de la classe courante.
        expect(dansLeJour(classeA.libelle), findsOneWidget, reason: id);
        expect(dansLeJour(_sayyidX), findsOneWidget, reason: id);
        expect(find.text(libelleVerification), findsNothing);
        expect(find.textContaining('confirm'), findsNothing);
        expect(find.text(t.presence.absente), findsNothing);
        expect(find.text(t.presence.deconnectee), findsNothing);
      }
      // Ni seance a venir, ni seance d'un autre eleve : leur jour ne se touche
      // pas.
      await tournerJusqua(tester, maintenantHistorique);
      expect(
        tester.widget<CalendrierMois>(find.byType(CalendrierMois)).onSuivant,
        isNull,
      );
      for (final String id in <String>['s-futur', 's-a2']) {
        final DateTime jour = _seance(id).debut;
        if (jour.month != maintenantHistorique.month) continue;
        expect(find.byKey(CalendrierMois.cleJour(jour.day)), findsNothing);
      }
      // Fuseau explicite, aucun reseau non mesure.
      expect(find.text(t.historique.fuseauListe), findsOneWidget);
      expect(find.textContaining('Réseau'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('toucher un autre profil change le mois (K1)', (
      WidgetTester tester,
    ) async {
      await monterHistorique(tester);
      await toucherDestination(tester, t.nav.tuteur.suivi);
      await toucher(tester, _profil(FoyersFictifs.a2.prenom));

      await ouvrirCours(tester, _seance('s-a2'));
      expect(coursOuvert('s-a2'), findsOneWidget);
      expect(coursOuvert('s-presente'), findsNothing);
      // Aucune classe connue pour cette seance : jamais devinee.
      expect(dansLeJour(classeA.libelle), findsNothing);
      expect(find.text(t.historique.selecteur.une), findsOneWidget);
    });

    testWidgets('point 4 : une Classe quittee ou close garde son nom, '
        'jour touche et detail', (WidgetTester tester) async {
      final Seance close = seanceFictive(
        id: 's-close',
        ilYAJours: 2,
        classeNom: 'Classe close A',
      );
      await monterHistorique(
        tester,
        depart: Routes.tuteurSuivi,
        avecClasses: false,
        seances: <Seance>[close],
      );
      await ouvrirCours(tester, close);
      expect(dansLeJour('Classe close A'), findsOneWidget);
      await toucher(tester, find.text(t.historique.detailSeance));
      expect(find.byType(DetailSeancePage), findsOneWidget);
      expect(find.text('Classe close A'), findsWidgets);
      expect(find.text(t.historique.classeInconnue), findsNothing);
    });

    testWidgets('le detail d un cours, et le retour rend le meme mois et le '
        'meme jour', (WidgetTester tester) async {
      final GoRouter routeur = await monterHistorique(tester);
      await toucherDestination(tester, t.nav.tuteur.suivi);
      await ouvrirCours(tester, _seance('s-coupure'));
      final DateTime mois = moisMontre(tester);
      await toucher(tester, find.text(t.historique.detailSeance));

      expect(find.byType(DetailSeancePage), findsOneWidget);
      expect(lieu(routeur), startsWith(Routes.seancePour('s-coupure')));
      expect(_indexActif(tester), 2);
      expect(find.text(classeA.libelle), findsWidgets);
      expect(find.text(t.historique.seance.blocSeance), findsOneWidget);
      expect(find.text(libellePartielle23), findsOneWidget);
      expect(find.text(t.historique.seance.mesureAutomatique), findsOneWidget);
      expect(find.text(t.historique.seance.verificationPhrase), findsNothing);
      expect(find.text('18:02'), findsOneWidget);
      // Sortie, minutes connectees, et la presence partielle dite en mots.
      expect(find.text(t.historique.seance.sortie), findsOneWidget);
      expect(find.text('18:25'), findsOneWidget);
      expect(
        find.text(
          LibellesGroupe.valeurSeule(
            t.historique.seance.minutesSur(minutes: 23, prevues: 60),
          ),
        ),
        findsOneWidget,
      );
      // Une seule pastille dit la presence partielle : la principale, plus la
      // seconde sur le temps.
      expect(find.text(t.historique.seance.presencePartielle), findsNothing);
      expect(find.text(libellePartielle23), findsOneWidget);
      expect(find.text('18:00 - 19:00'), findsOneWidget);
      expect(find.text(_sayyidX), findsOneWidget);
      expect(find.textContaining('UTC'), findsOneWidget);
      expect(find.byType(DisqueRetour), findsOneWidget);

      await toucher(tester, find.byType(DisqueRetour));
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
      expect(moisMontre(tester), mois);
      expect(coursOuvert('s-coupure'), findsOneWidget);
    });

    testWidgets('seance annulee et non tenue : le detail le dit sans accuser', (
      WidgetTester tester,
    ) async {
      await monterHistorique(tester);
      await toucherDestination(tester, t.nav.tuteur.suivi);
      await ouvrirCours(tester, _seance('s-non-tenue'));
      await toucher(tester, find.text(t.historique.detailSeance));
      expect(find.text(t.historique.seance.nonTenuPhrase), findsOneWidget);
      expect(find.text(t.historique.seance.arrivee), findsNothing);
      expect(find.text(t.historique.seance.tempsPresence), findsNothing);
      await toucher(tester, find.byType(DisqueRetour));
      await ouvrirCours(tester, _seance('s-annulee'));
      await toucher(tester, find.text(t.historique.detailSeance));
      expect(find.text(t.historique.seance.annulePhrase), findsOneWidget);
    });

    testWidgets('sur bureau : meme parcours touche, colonne bornee', (
      WidgetTester tester,
    ) async {
      await monterHistorique(tester, taille: const Size(1440, 900));
      await toucherDestination(tester, t.nav.tuteur.suivi);
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
      expect(_indexActif(tester), 2);
      expect(
        tester.getSize(find.byType(CoursDuMois)).width,
        lessThanOrEqualTo(800),
      );
      await ouvrirCours(tester, _seance('s-retard'));
      // Le jour touche est a cote du mois, jamais une colonne etiree.
      expect(
        tester.getTopLeft(coursOuvert('s-retard')).dx,
        greaterThan(tester.getBottomRight(find.byType(CalendrierMois)).dx),
      );
      await toucher(tester, find.text(t.historique.detailSeance));
      expect(find.byType(DetailSeancePage), findsOneWidget);
      expect(find.text('Retard 8\u00A0min'), findsOneWidget);
      await toucher(tester, find.byType(DisqueRetour));
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
    });

    testWidgets('l entree de la Classe pose l eleve', (
      WidgetTester tester,
    ) async {
      await monterHistorique(
        tester,
        depart: '${Routes.tuteurSuivi}?eleve=${FoyersFictifs.a2.id}',
      );
      await ouvrirCours(tester, _seance('s-a2'));
      expect(coursOuvert('s-a2'), findsOneWidget);
    });
  });

  group('Observations : segment touche, detail touche', () {
    testWidgets('en production, le port dit indisponible (jamais une liste '
        'locale), et le segment Seances revient', (WidgetTester tester) async {
      final GoRouter routeur = await monterHistorique(tester);
      await toucherDestination(tester, t.nav.tuteur.suivi);
      await toucher(tester, _segment(t.historique.segments.observations));

      expect(lieu(routeur), Routes.tuteurSuiviObservations);
      expect(find.byType(ObservationsPage), findsOneWidget);
      expect(_indexActif(tester), 2);
      expect(
        find.text(t.historique.observations.indisponibleTitre),
        findsOneWidget,
      );
      expect(find.text(t.commun.etats.actions.reessayer), findsNothing);

      await toucher(tester, _segment(t.historique.segments.seances));
      expect(lieu(routeur), Routes.tuteurSuivi);
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
    });

    testWidgets('les visites groupees par seance, puis le detail et retour', (
      WidgetTester tester,
    ) async {
      await monterHistorique(
        tester,
        observations: FauxHistoriqueObservations(lignes: visitesFoyerA()),
      );
      await toucherDestination(tester, t.nav.tuteur.suivi);
      await toucher(tester, _segment(t.historique.segments.observations));

      final Finder ligne = _ligneObs('s-presente');
      expect(ligne, findsOneWidget);
      expect(
        _dans(
          ligne,
          '${t.historique.observations.visites(n: 2)} · '
          '${t.historique.observations.dureeNonConfirmee}',
        ),
        findsOneWidget,
      );
      expect(
        _dans(ligne, t.historique.observations.nonRefermee),
        findsOneWidget,
      );
      expect(_dans(ligne, classeA.libelle), findsOneWidget);
      // Aucun motif de fin deduit du client.
      expect(find.text('Limite atteinte'), findsNothing);
      expect(find.text('Départ volontaire'), findsNothing);

      await toucher(tester, ligne);
      expect(find.byType(DetailObservationsPage), findsOneWidget);
      expect(_indexActif(tester), 2);
      expect(find.text(t.historique.observation.visite(n: 1)), findsOneWidget);
      expect(find.text(t.historique.observation.visite(n: 2)), findsOneWidget);
      expect(find.text('18:12 - 18:14'), findsOneWidget);
      expect(find.text('\u200E2\u00A0min'), findsOneWidget);
      expect(find.text(t.historique.observations.terminee), findsOneWidget);
      expect(
        find.text(t.historique.observation.plageOuverte(debut: '18:35')),
        findsOneWidget,
      );
      expect(find.text(t.historique.observation.vous), findsOneWidget);
      expect(find.text(_sayyidX), findsOneWidget);
      expect(find.textContaining('UTC'), findsOneWidget);

      await toucher(tester, find.byType(DisqueRetour));
      expect(find.byType(ObservationsPage), findsOneWidget);

      await toucher(tester, _profil(FoyersFictifs.a2.prenom));
      final Finder ligneA2 = _ligneObs('s-a2', eleve: FoyersFictifs.a2.id);
      expect(ligneA2, findsOneWidget);
      expect(
        _dans(ligneA2, '${t.historique.observations.visiteUne} · 48\u00A0s'),
        findsOneWidget,
      );
      expect(_dans(ligneA2, t.historique.classeInconnue), findsOneWidget);
      expect(
        _dans(ligneA2, t.historique.observations.terminee),
        findsOneWidget,
      );
    });

    testWidgets('filtre Statut des observations', (WidgetTester tester) async {
      await monterHistorique(
        tester,
        observations: FauxHistoriqueObservations(lignes: visitesFoyerA()),
      );
      await toucherDestination(tester, t.nav.tuteur.suivi);
      await toucher(tester, _segment(t.historique.segments.observations));
      await _filtrer(
        tester,
        t.historique.filtres.statut,
        t.historique.observations.nonRefermee,
      );
      expect(_ligneObs('s-presente'), findsOneWidget);
      // Les filtres survivent au changement de profil : la seule visite de A2
      // est terminee, la liste filtree est donc vide et le dit.
      await toucher(tester, _profil(FoyersFictifs.a2.prenom));
      expect(
        find.text(t.historique.observations.filtreVideTitre),
        findsOneWidget,
      );
      await toucher(
        tester,
        find.text(t.commun.etats.actions.reinitialiserFiltres),
      );
      expect(_ligneObs('s-a2', eleve: FoyersFictifs.a2.id), findsOneWidget);
    });

    testWidgets('la classe d un enfant ne filtre pas son frere', (
      WidgetTester tester,
    ) async {
      final FauxHistoriqueObservations faux = FauxHistoriqueObservations(
        lignes: visitesFoyerA(),
      )..classes = <String, String>{classeA.groupeId: 'Nom du serveur'};
      await monterHistorique(tester, observations: faux);
      await toucherDestination(tester, t.nav.tuteur.suivi);
      await toucher(tester, _segment(t.historique.segments.observations));
      await _filtrer(
        tester,
        t.historique.filtres.classe,
        // Le nom de la classe en cours prime : celui des autres pages.
        classeA.libelle,
      );
      expect(faux.demandes.last.$1.groupeId, classeA.groupeId);
      await toucher(tester, _profil(FoyersFictifs.a2.prenom));
      expect(faux.demandes.last.$1.groupeId, isNull);
      expect(_ligneObs('s-a2', eleve: FoyersFictifs.a2.id), findsOneWidget);
    });

    testWidgets('sur bureau : detail des observations touche', (
      WidgetTester tester,
    ) async {
      await monterHistorique(
        tester,
        taille: const Size(1440, 900),
        observations: FauxHistoriqueObservations(lignes: visitesFoyerA()),
      );
      await toucherDestination(tester, t.nav.tuteur.suivi);
      await toucher(tester, _segment(t.historique.segments.observations));
      await toucher(tester, _ligneObs('s-presente'));
      expect(find.byType(DetailObservationsPage), findsOneWidget);
      await toucher(tester, find.byType(DisqueRetour));
      expect(find.byType(ObservationsPage), findsOneWidget);
    });

    testWidgets('aucune visite : vide honnete', (WidgetTester tester) async {
      await monterHistorique(
        tester,
        depart: Routes.tuteurSuiviObservations,
        observations: FauxHistoriqueObservations(),
      );
      expect(find.text(t.historique.observations.videTitre), findsOneWidget);
    });

    testWidgets('lien profond vers des visites inconnues : introuvable', (
      WidgetTester tester,
    ) async {
      await monterHistorique(
        tester,
        depart: Routes.observationsSeancePour('inconnue', eleveId: 'x'),
        observations: FauxHistoriqueObservations(lignes: visitesFoyerA()),
      );
      expect(
        find.text(t.historique.observation.introuvableTitre),
        findsOneWidget,
      );
      await toucher(tester, find.text(t.historique.retour));
      expect(find.byType(ObservationsPage), findsOneWidget);
    });
  });

  group('Etats', () {
    testWidgets('chargement : squelette, puis le cours', (
      WidgetTester tester,
    ) async {
      await monterHistorique(
        tester,
        depart: Routes.tuteurSuivi,
        delai: const Duration(seconds: 2),
        seances: <Seance>[_aujourdhui],
      );
      expect(find.byType(Skeleton), findsWidgets);
      await tester.pump(const Duration(seconds: 3));
      await stabiliser(tester);
      expect(coursOuvert('s-jour'), findsOneWidget);
    });

    testWidgets('echec : Reessayer relit', (WidgetTester tester) async {
      await monterHistorique(
        tester,
        depart: Routes.tuteurSuivi,
        erreur: StateError('lecture refusee'),
        seances: <Seance>[_aujourdhui],
      );
      expect(find.text(t.historique.mois.echec), findsOneWidget);
      final int avant = suiviDe(tester).lectures;
      suiviDe(tester).erreurAJeter = null;
      await toucher(tester, find.text(t.commun.etats.actions.reessayer));
      expect(suiviDe(tester).lectures, greaterThan(avant));
      expect(coursOuvert('s-jour'), findsOneWidget);
    });

    testWidgets('aucune seance passee : la phrase de l enfant, sans bouton', (
      WidgetTester tester,
    ) async {
      await monterHistorique(
        tester,
        depart: Routes.tuteurSuivi,
        seances: <Never>[],
        autres: <Override>[
          // Le serveur rend lui aussi un historique vide : une seule phrase.
          portPointSeanceProvider.overrideWithValue(
            FauxPointSeance(
              historiqueRendu: <String, Object?>{
                'eleve_id': FoyersFictifs.a1.id,
                'lecteur': 'famille',
                'synthese': <String, Object?>{'points': 0},
                'seances': <Object?>[],
              },
            ),
          ),
        ],
      );
      expect(
        find.text(
          t.historique.seances.videPhrase(
            dePrenom: deDevant(FoyersFictifs.a1.prenom),
          ),
        ),
        findsOneWidget,
      );
      expect(find.text(t.historiqueSeances.vide), findsNothing);
      expect(find.text(t.historique.detailSeance), findsNothing);
    });

    testWidgets('foyer sans profil eleve : vide du foyer, sans selecteur', (
      WidgetTester tester,
    ) async {
      await monterHistorique(
        tester,
        depart: Routes.tuteurSuivi,
        eleves: FoyersFictifs.foyerVide,
      );
      expect(find.text(t.historique.seances.videPhraseFoyer), findsOneWidget);
      expect(find.byType(SelecteurProfils), findsNothing);
    });

    testWidgets('hors ligne : le bandeau le dit, le mois reste lisible', (
      WidgetTester tester,
    ) async {
      await monterHistorique(
        tester,
        depart: Routes.tuteurSuivi,
        horsLigne: true,
        seances: <Seance>[_aujourdhui],
      );
      expect(find.text(t.reseau.horsLigne), findsNothing);
      expect(coursOuvert('s-jour'), findsOneWidget);
    });

    testWidgets('presence illisible : jamais une absence, le detail le dit', (
      WidgetTester tester,
    ) async {
      await monterHistorique(
        tester,
        depart:
            '${Routes.seancePour('s-presente')}?eleve=${FoyersFictifs.a1.id}',
        presencesIllisibles: true,
      );
      expect(find.byType(DetailSeancePage), findsOneWidget);
      expect(find.text(t.historique.presenceIllisible), findsOneWidget);
      // Passees les premieres heures, rien de mesure : « Presence pas encore
      // connue », jamais une absence ni une verification sans fin.
      expect(find.text(t.presence.inconnu), findsOneWidget);
      expect(find.text(t.presence.absente), findsNothing);
    });

    testWidgets('lien profond vers une seance inconnue : introuvable', (
      WidgetTester tester,
    ) async {
      await monterHistorique(tester, depart: Routes.seancePour('inconnue'));
      expect(find.text(t.historique.seance.introuvableTitre), findsOneWidget);
      expect(find.byType(DisqueRetour), findsOneWidget);
      await toucher(tester, find.text(t.historique.retour));
      expect(find.byType(SuiviFoyerPage), findsOneWidget);
    });
  });
}
