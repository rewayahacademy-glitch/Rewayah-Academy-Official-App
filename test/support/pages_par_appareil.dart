// Les pages reelles des lots TABLETTE-ORDINATEUR, montees dans leur vraie
// coquille a la taille d'un appareil : les quatre listes de la direction,
// Messages pour ses trois roles, les accueils, Suivi, Foyer, et les Classes de
// l'enseignant. Donnees inventees.

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show Ref, WidgetRef;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/port_classes_foyer.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/planning/service_planning.dart';
import 'package:rewayah_academy/core/router/fil_ariane.dart' show planFilPour;
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/router/routes_gestion_eleves.dart';
import 'package:rewayah_academy/core/seance_famille/port_seances_famille.dart';
import 'package:rewayah_academy/core/seance_famille/seance_famille.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/widgets/bento_tile.dart';
import 'package:rewayah_academy/core/widgets/espace_travail_adaptatif.dart';
import 'package:rewayah_academy/features/accueil_famille/carte_classe_seance.dart';
import 'package:rewayah_academy/features/admin_classes/classes_page.dart';
import 'package:rewayah_academy/features/admin_eleves/eleves_page.dart';
import 'package:rewayah_academy/features/admin_familles/familles_page.dart';
import 'package:rewayah_academy/features/admin_inscriptions/inscriptions_page.dart';
import 'package:rewayah_academy/features/com_messages/liste_fils.dart';
import 'package:rewayah_academy/features/foyer/ligne_membre.dart';
import 'package:rewayah_academy/features/tc_espace_groupe/emplacements_groupe.dart';

import '../capture/outil_capture.dart' show fixerVueCapture, hoteCapture;
import '../features/historique/support_historique.dart'
    show libellePartielle23, monterHistorique, seancesFoyerA;
import '../fixtures/tuteur/faux_classes_foyer.dart';
import '../fixtures/tuteur/faux_seances_famille.dart';
import '../router/support_routeur.dart' hide stabiliser;
import 'demo/classe_demo.dart' show EtatDemoClasse;
import 'demo/demo_adulte_page.dart';
import 'demo/demo_enseignant_page.dart';
import 'demo/enseignant_demo.dart' show EcranDemoEnseignant;
import 'ecrans_roles.dart' show monterEcranRouteur;
import 'harnais.dart' show FausseSourceSession;
import 'listes_direction_demo.dart';
import 'messages_par_role.dart';
import 'mois_de_cours.dart' show ouvrirCours;
import 'monter_admin_demo.dart';

/// Une page, et comment on l'ouvre.
enum PageParAppareil {
  eleves,
  familles,
  classes,
  inscriptions,
  messagesFamille,
  messagesEnseignant,
  messagesDirection,
  conversationFamille,
  conversationEnseignant,
  conversationDirection,
  accueilEleve,
  accueilAdulte,
  accueilFamille,
  suiviFamille,
  foyerFamille,
  classesEnseignant;

  /// Ce que la page montre quand elle est lue : la premiere ligne d'une liste,
  /// la premiere carte d'un accueil.
  Finder get temoin => switch (this) {
    eleves => find.byKey(ElevesPage.cleLigne('e0')),
    familles => find.byKey(FamillesPage.cleLigne('f0')),
    classes => find.byKey(ClassesPage.cleLigne('c0')),
    inscriptions => find.byKey(InscriptionsPage.cleLigne('CAND-00001')),
    messagesFamille ||
    messagesEnseignant ||
    messagesDirection => find.byKey(ListeFils.cleLigne(filMessagesParRole)),
    conversationFamille || conversationEnseignant || conversationDirection =>
      find.byKey(EspaceTravailAdaptatif.cleColonnePrincipale),
    accueilEleve => find.byType(BentoTile),
    accueilAdulte => find.byType(BlocBibliotheque),
    accueilFamille => find.byType(CarteClasseSeance),
    suiviFamille => find.text(libellePartielle23),
    foyerFamille => find.byType(CarteMembre),
    classesEnseignant => find.textContaining('An-Nour'),
  };

  /// Monte la page dans un ecran de [taille], au texte agrandi [echelle] fois.
  Future<void> monter(
    WidgetTester tester,
    Size taille, {
    double echelle = 1,
    AppLocale langue = AppLocale.fr,
  }) async {
    if (langue != AppLocale.fr) {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      addTearDown(
        () => tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr)),
      );
    }
    // Le reglage de l'appareil : la plupart des coquilles le lisent d'elles-memes.
    tester.platformDispatcher.textScaleFactorTestValue = echelle;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    switch (this) {
      case eleves || familles || classes || inscriptions:
        await monterAdminDemo(
          tester,
          route: switch (this) {
            eleves => RoutesGestionEleves.eleves,
            familles => RoutesGestionEleves.familles,
            classes => RoutesGestionEleves.classes,
            _ => RoutesGestionEleves.inscriptions,
          },
          taille: taille,
          echelle: echelle,
          plus: surchargesListesDirection(),
        );
      case messagesFamille ||
          messagesEnseignant ||
          messagesDirection ||
          conversationFamille ||
          conversationEnseignant ||
          conversationDirection:
        await monterMessagesPour(
          tester,
          switch (this) {
            messagesFamille || conversationFamille => RoleMessages.famille,
            messagesEnseignant ||
            conversationEnseignant => RoleMessages.enseignant,
            _ => RoleMessages.direction,
          },
          taille: taille,
          echelle: echelle,
          arabe: langue == AppLocale.ar,
          ouverte: switch (this) {
            conversationFamille ||
            conversationEnseignant ||
            conversationDirection => true,
            _ => false,
          },
        );
      case accueilEleve:
        final SessionState session = sessionActive(AppRole.student);
        await monterRouteur(
          tester,
          Routes.eleve,
          source: FausseSourceSession(session),
          taille: taille,
          echelle: echelle,
          direction: langue == AppLocale.ar ? TextDirection.rtl : null,
          planFil: planFilPour(session),
          surcharges: <Override>[
            seancesProvider.overrideWith((Ref _) async => const <Seance>[]),
          ],
        );
      case accueilAdulte:
        fixerVueCapture(tester, taille, 1);
        await monterEcranRouteur(
          tester,
          routeur: (WidgetRef _) => GoRouter(
            initialLocation: adresseDemoAdulte(
              EcranDemoAdulte.accueil,
              seance: EtatDemoClasse.fenetreOuverte,
            ),
            routes: routesDemoAdulte('dev'),
          ),
          mode: ThemeMode.light,
          echelle: echelle,
        );
      case accueilFamille || suiviFamille || foyerFamille:
        await monterHistorique(
          tester,
          depart: switch (this) {
            accueilFamille => Routes.tuteurAccueil,
            suiviFamille => Routes.tuteurSuivi,
            _ => Routes.tuteurFoyer,
          },
          taille: taille,
          plan: planFilPour(sessionActive(AppRole.guardian)),
          autres: _famille(),
        );
        // Le cours coupe en route, ouvert dans le calendrier : la presence la
        // plus longue a ecrire, quel que soit le jour de l'essai.
        if (this == suiviFamille) await ouvrirCours(tester, seancesFoyerA[2]);
      case classesEnseignant:
        fixerVueCapture(tester, taille, 1);
        await tester.pumpWidget(
          hoteCapture(
            const CoquilleEnseignantDemo(ecran: EcranDemoEnseignant.classes),
            echelleTexte: echelle,
          ),
        );
    }
    await stabiliser(tester);
  }
}

/// La famille de test : une classe, une seance a venir.
List<Override> _famille() => <Override>[
  portSeancesFamilleProvider.overrideWithValue(
    FauxSeancesFamille(
      seances: <SeanceFamille>[
        seanceFictive(
          seanceId: 's1',
          debutUtc: instantServeurFige.add(const Duration(hours: 3)),
          heureFoyer: heureRendue('Europe/Paris', 'Paris', '19:00'),
        ),
      ],
    ),
  ),
  portClassesFoyerProvider.overrideWithValue(
    FauxClassesFoyer(
      classes: <ClasseFoyer>[
        ClasseFoyer(eleveId: 'foyer-a-eleve-1', classe: classeFictive()),
      ],
    ),
  ),
];
