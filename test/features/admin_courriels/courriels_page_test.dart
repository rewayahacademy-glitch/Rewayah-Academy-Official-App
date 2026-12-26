// L'ecran « E-mails » de la direction.
//
// Ce que le test prouve : les cinq etats de chaque section et le port absent ;
// la validation avant tout envoi ; une mise en file dit « Envoi dans la minute
// », jamais « envoye » ; un double appui ne met qu'un e-mail en file ; un
// nouvel essai apres une reponse perdue rejoue la meme cle, une correction en
// tire une autre ; chaque refus du serveur a sa phrase ; la file se lit vingt
// e-mails a la fois avec le nombre de tous, une ligne par e-mail, et se filtre ;
// une ligne s'ouvre, et se relance seulement si l'e-mail n'est pas parti ; la
// reponse d'une relance n'ouvre ni ne ferme rien d'autre que son e-mail, et se
// lit en haut de l'ecran ; un reseau coupe pendant l'attente ne fait jamais dire
// que rien n'est parti ; le retour du navigateur referme l'e-mail ouvert ; les
// adresses d'envoi se lisent ; 320 px, texte x2, francais et arabe, LTR et RTL.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/capacites/port_courriels.dart';
import 'package:rewayah_academy/core/capacites/port_langues_communication.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/fraicheur/ecran_garde.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/navigation/retour_ferme_feuille.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/core/theme/app_mouvement.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/champ_date.dart'
    show horlogeFormulairesProvider;
import 'package:rewayah_academy/core/widgets/empty_state.dart';
import 'package:rewayah_academy/core/widgets/entete_page.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/core/widgets/status_pill.dart';
import 'package:rewayah_academy/features/admin_courriels/courriels_page.dart';
import 'package:rewayah_academy/features/demo/capacites/courriels_demonstration.dart';
import 'package:rewayah_academy/features/demo/capacites/langues_communication_demonstration.dart';
import 'package:rewayah_academy/features/salle_seance/information_controle.dart'
    show coupuresAdresse;

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../router/support_routeur.dart' show monterRouteur, sessionActive;
import '../../support/aucun_mot_coupe.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart' show FausseSourceSession, attendreAvisEchec;
import '../../support/listes_par_pages.dart';
import '../../support/monter_recrutement.dart';
import '../../support/navigateur_simule.dart';
import '../../support/relecture_ratee.dart' show epuiserLesRelances;
import '../../support/selecteur_section.dart';

final DateTime _maintenant = DateTime(2026, 10, 23, 10);

CourrielSortant _courriel({
  String id = 'c1',
  StatutCourriel statut = StatutCourriel.envoye,
  String? sujet = 'Bonjour',
  String adresse = 'awa@exemple.com',
  OrigineCourriel origine = OrigineCourriel.manuel,
  String? erreur,
  int tentatives = 1,
  String langue = 'fr',
}) => CourrielSortant(
  id: id,
  categorie: 'direction',
  modele: sujet == null ? 'invitation_foyer' : 'message_libre',
  destinataire: adresse,
  origine: origine,
  statut: statut,
  tentatives: tentatives,
  derniereErreur: erreur,
  creeLe: DateTime(2026, 10, 23, 9, 30),
  envoyeLe: statut == StatutCourriel.envoye
      ? DateTime(2026, 10, 23, 9, 31)
      : null,
  sujet: sujet,
  langue: langue,
);

CourrielsDemonstration _port({
  List<CourrielSortant> courriels = const <CourrielSortant>[],
}) =>
    CourrielsDemonstration(courriels: courriels, maintenant: () => _maintenant);

int _compteur = 0;

Future<void> _monter(
  WidgetTester tester,
  PortCourriels? port, {
  bool horsLigne = false,
  ReseauQuiSeCoupe? reseau,
  double largeur = 390,
  double echelle = 1,
  TextDirection? direction,
  PortLanguesCommunication? langues,
  DateTime? maintenant,
}) {
  _compteur = 0;
  return monterRecrutement(
    tester,
    chemin: '/admin/operations/courriels',
    ecran: (_) => CourrielsAdminPage(genererCle: () => 'cle-${++_compteur}'),
    surcharges: <Override>[
      horlogeFormulairesProvider.overrideWithValue(
        () => maintenant ?? _maintenant,
      ),
      if (port != null) portCourrielsProvider.overrideWithValue(port),
      if (langues != null)
        portLanguesCommunicationProvider.overrideWithValue(langues),
    ],
    horsLigne: horsLigne,
    reseau: reseau,
    largeur: largeur,
    echelle: echelle,
    direction: direction,
    avis: true,
  );
}

Future<void> _taper(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pump();
  await tester.tap(cible);
  await laisser(tester);
}

/// Ouvre l'e-mail [id] depuis sa ligne.
Future<void> _ouvrir(WidgetTester tester, String id) =>
    _taper(tester, find.byKey(CourrielsAdminPage.ligneKey(id)));

Finder _dansLaLigne(String id, String texte) => find.descendant(
  of: find.byKey(CourrielsAdminPage.ligneKey(id)),
  matching: find.textContaining(texte),
);

Future<void> _section(WidgetTester tester, String libelle) async {
  await choisirSection(tester, libelle);
  await laisser(tester);
}

Future<void> _ecrire(WidgetTester tester, Key cle, String texte) async {
  final Finder champ = find.descendant(
    of: find.byKey(cle),
    matching: find.byType(TextField),
  );
  await tester.ensureVisible(champ);
  await tester.enterText(champ, texte);
  await laisser(tester, fois: 2);
}

Future<void> _remplir(WidgetTester tester) async {
  await _ecrire(tester, CourrielsAdminPage.adresseKey, 'awa@exemple.com');
  await _taper(
    tester,
    find.byKey(CourrielsAdminPage.categorieCarteKey('direction')),
  );
  await _ecrire(tester, CourrielsAdminPage.sujetKey, 'Bonjour');
  await _ecrire(tester, CourrielsAdminPage.corpsKey, 'Un message.');
}

Future<void> _envoyer(WidgetTester tester) =>
    _taper(tester, find.byKey(CourrielsAdminPage.envoyerKey));

void main() {
  final a = t.courriels.admin;

  // Les vraies polices : sous la police de test, les mots sont trop larges et
  // le selecteur de sections passe en menu.
  setUpAll(chargerPolicesDuDepot);

  group('ecrire : contenu et validation', () {
    testWidgets(
      'les champs, les categories avec leur alias, un seul bouton plein',
      (tester) async {
        await _monter(tester, _port());
        expect(find.byKey(CourrielsAdminPage.adresseKey), findsOneWidget);
        expect(find.byKey(CourrielsAdminPage.sujetKey), findsOneWidget);
        expect(find.byKey(CourrielsAdminPage.corpsKey), findsOneWidget);
        expect(find.text('Message de la direction'), findsOneWidget);
        expect(
          find.text(
            a.ecrire.partDe(
              adresse: coupuresAdresse('invoices@rewayahacademy.com'),
            ),
          ),
          findsOneWidget,
        );
        // Une categorie facultative dit qu'elle porte un lien de desinscription.
        expect(find.text(a.ecrire.desinscription), findsOneWidget);
        // La direction ecrit une fois, le serveur traduit.
        expect(find.text(a.ecrire.traduction), findsOneWidget);
        // Choix fermes : aucune carte « Autre ».
        expect(find.text(t.choix.autre), findsNothing);
        verifierUnSeulBoutonPlein(tester);
      },
    );

    testWidgets(
      'formulaire vide : chaque champ dit ce qui manque, rien ne part',
      (tester) async {
        final CourrielsDemonstration p = _port();
        await _monter(tester, p);
        await _envoyer(tester);
        expect(find.text(a.ecrire.champ.adresse), findsOneWidget);
        expect(find.text(a.ecrire.champ.categorie), findsOneWidget);
        expect(find.text(a.ecrire.champ.sujet), findsOneWidget);
        expect(find.text(a.ecrire.champ.corps), findsOneWidget);
        expect(p.appelsEnvoi, 0);
      },
    );

    testWidgets('adresse sans arobase, sujet trop long : refus local', (
      tester,
    ) async {
      final CourrielsDemonstration p = _port();
      await _monter(tester, p);
      await _remplir(tester);
      await _ecrire(tester, CourrielsAdminPage.adresseKey, 'pas-une-adresse');
      await _ecrire(tester, CourrielsAdminPage.sujetKey, 'x' * 121);
      await _envoyer(tester);
      expect(find.text(a.ecrire.champ.adresse), findsOneWidget);
      expect(find.text(a.ecrire.champ.sujet), findsOneWidget);
      expect(find.text(a.ecrire.champ.corps), findsNothing);
      expect(p.appelsEnvoi, 0);
    });
  });

  group('ecrire : envoi', () {
    testWidgets('mise en file : « Envoi dans la minute », jamais « envoye »', (
      tester,
    ) async {
      final CourrielsDemonstration p = _port();
      await _monter(tester, p);
      await _remplir(tester);
      await _envoyer(tester);
      expect(p.envois, hasLength(1));
      expect(p.envois.single.$2, 'direction');
      expect(p.envois.single.$3, 'awa@exemple.com');
      expect(p.envois.single.$4, 'Bonjour');
      expect(p.envois.single.$5, 'Un message.');
      expect(find.text(a.ecrire.retour.misEnFile), findsOneWidget);
      expect(find.text(a.file.statut.envoye), findsNothing);
      // Le formulaire est vide : on peut ecrire le suivant.
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: find.byKey(CourrielsAdminPage.sujetKey),
                matching: find.byType(TextField),
              ),
            )
            .controller!
            .text,
        isEmpty,
      );
      // La ligne est en file, pas envoyee.
      await _taper(tester, find.byKey(CourrielsAdminPage.voirKey));
      expect(find.text(a.file.statut.enAttente), findsWidgets);
      expect(find.text(a.file.statut.envoye), findsNothing);
      expect(find.text(isolerSens('Bonjour')), findsOneWidget);
    });

    testWidgets('double appui : un seul e-mail en file', (tester) async {
      final CourrielsDemonstration p = _port();
      final Completer<void> retenue = Completer<void>();
      p.retenueEnvoi = retenue.future;
      await _monter(tester, p);
      await _remplir(tester);
      final Finder bouton = find.byKey(CourrielsAdminPage.envoyerKey);
      await tester.ensureVisible(bouton);
      await tester.tap(bouton);
      await tester.pump();
      await tester.tap(bouton, warnIfMissed: false);
      await tester.pump();
      retenue.complete();
      await laisser(tester);
      expect(p.appelsEnvoi, 1);
      expect(p.envois, hasLength(1));
    });

    testWidgets(
      'reponse perdue : le nouvel essai rejoue la meme cle, une correction en tire une autre',
      (tester) async {
        final CourrielsDemonstration p = _port()
          ..erreurEnvoi = Exception('reponse perdue');
        await _monter(tester, p);
        await _remplir(tester);
        await _envoyer(tester);
        expect(find.text(a.ecrire.retour.echec), findsOneWidget);
        expect(p.envois, isEmpty);
        await _envoyer(tester);
        expect(p.envois, hasLength(1));
        expect(p.clesVues, hasLength(2));
        expect(p.clesVues[0], p.clesVues[1]);

        // Un autre e-mail, avec une correction apres un echec : autre cle.
        p.erreurEnvoi = Exception('reponse perdue');
        await _remplir(tester);
        await _envoyer(tester);
        final String avant = p.clesVues.last;
        await _ecrire(
          tester,
          CourrielsAdminPage.corpsKey,
          'Un message corrige.',
        );
        await _envoyer(tester);
        expect(p.clesVues.last, isNot(avant));
        expect(p.envois, hasLength(2));
      },
    );

    for (final (ChampCourriel c, String Function() phrase)
        in <(ChampCourriel, String Function())>[
          (ChampCourriel.adresse, () => a.ecrire.champ.adresse),
          (ChampCourriel.categorie, () => a.ecrire.champ.categorie),
          (ChampCourriel.sujet, () => a.ecrire.champ.sujet),
          (ChampCourriel.corps, () => a.ecrire.champ.corps),
          (
            ChampCourriel.destinataireExclu,
            () => a.ecrire.champ.destinataireExclu,
          ),
        ]) {
      testWidgets('refus du serveur : ${c.name} a sa phrase', (tester) async {
        final CourrielsDemonstration p = _port()
          ..erreurEnvoi = CourrielInvalide(c);
        await _monter(tester, p);
        await _remplir(tester);
        await _envoyer(tester);
        expect(
          tester.widget<Text>(find.byKey(CourrielsAdminPage.retourKey)).data,
          phrase(),
        );
        expect(p.envois, isEmpty);
      });
    }

    testWidgets('droits refuses', (tester) async {
      final CourrielsDemonstration p = _port()
        ..erreurEnvoi = const PermissionInsuffisante('x');
      await _monter(tester, p);
      await _remplir(tester);
      await _envoyer(tester);
      expect(find.text(a.ecrire.retour.refus), findsOneWidget);
    });

    testWidgets('le reseau se coupe pendant l envoi : ce n est pas confirme, '
        'jamais « rien n est parti »', (tester) async {
      final ReseauQuiSeCoupe reseau = ReseauQuiSeCoupe();
      final Completer<void> attente = Completer<void>();
      final CourrielsDemonstration p = _port()
        ..retenueEnvoi = attente.future
        ..erreurEnvoi = Exception('coupure');
      await _monter(tester, p, reseau: reseau);
      await _remplir(tester);
      await _taper(tester, find.byKey(CourrielsAdminPage.envoyerKey));
      reseau.couper();
      attente.complete();
      await laisser(tester);
      expect(find.text(a.ecrire.retour.echec), findsOneWidget);
      expect(find.text(a.ecrire.retour.horsLigne), findsNothing);
    });

    testWidgets('hors ligne : rien ne part', (tester) async {
      final CourrielsDemonstration p = _port();
      await _monter(tester, p, horsLigne: true);
      await _remplir(tester);
      await _envoyer(tester);
      expect(find.text(a.ecrire.retour.horsLigne), findsOneWidget);
      expect(p.appelsEnvoi, 0);
    });
  });

  group('ecrire : etats des categories', () {
    testWidgets('chargement', (tester) async {
      final Completer<void> c = Completer<void>();
      await _monter(tester, _AttenteCategories(c.future));
      expect(find.byType(Skeleton), findsWidgets);
    });

    testWidgets('erreur : Reessayer relit', (tester) async {
      final CourrielsDemonstration p = _port()
        ..erreurCategories = Exception('panne');
      await _monter(tester, p);
      expect(find.text(a.ecrire.erreurCategories), findsOneWidget);
      await tester.tap(find.text(t.commun.reessayer));
      await laisser(tester);
      expect(find.text('Message de la direction'), findsOneWidget);
    });

    testWidgets('hors ligne : ce qui manque est dit', (tester) async {
      final CourrielsDemonstration p = _port()
        ..erreurCategories = Exception('reseau');
      await _monter(tester, p, horsLigne: true);
      expect(find.text(a.ecrire.sansDonneesCategories), findsOneWidget);
    });

    testWidgets('aucune categorie active : une phrase', (tester) async {
      final CourrielsDemonstration p = CourrielsDemonstration(
        categories: <CategorieCourriel>[
          for (final CategorieCourriel c
              in CourrielsDemonstration.categoriesDeDepart)
            CategorieCourriel(
              code: c.code,
              libelle: c.libelle,
              expediteurAdresse: c.expediteurAdresse,
              expediteurNom: c.expediteurNom,
              repondreA: c.repondreA,
              essentielle: c.essentielle,
              active: false,
            ),
        ],
      );
      await _monter(tester, p);
      expect(find.text(a.ecrire.pasDeCategorie), findsOneWidget);
    });

    testWidgets('port absent', (tester) async {
      await _monter(tester, null);
      expect(
        find.byKey(const ValueKey<String>('courriel-categories-indisponible')),
        findsOneWidget,
      );
      await _section(tester, a.sections.file);
      expect(
        find.byKey(const ValueKey<String>('courriels-file-indisponible')),
        findsOneWidget,
      );
      expect(find.text(a.indisponiblePhrase), findsOneWidget);
    });
  });

  group('envois', () {
    final List<CourrielSortant> file = <CourrielSortant>[
      _courriel(),
      _courriel(
        id: 'c2',
        statut: StatutCourriel.echec,
        sujet: 'Rappel',
        erreur: 'boite pleine',
        tentatives: 5,
      ),
      _courriel(id: 'c3', statut: StatutCourriel.enAttente, tentatives: 0),
      _courriel(
        id: 'c4',
        statut: StatutCourriel.annule,
        sujet: null,
        origine: OrigineCourriel.auto,
        tentatives: 0,
      ),
    ];

    testWidgets('une ligne par e-mail : de quoi, a qui, depuis quand ; une '
        'pastille seulement si l e-mail n est pas parti', (tester) async {
      await _monter(tester, _port(courriels: file));
      await _section(tester, a.sections.file);
      expect(_dansLaLigne('c1', 'Bonjour'), findsOneWidget);
      expect(_dansLaLigne('c1', 'awa@exemple.com'), findsOneWidget);
      expect(_dansLaLigne('c1', 'Aujourd\'hui, 09:31'), findsOneWidget);
      expect(_dansLaLigne('c1', a.file.statut.envoye), findsNothing);
      // Pas encore parti : l'heure de sa mise en file.
      expect(_dansLaLigne('c2', 'Aujourd\'hui, 09:30'), findsOneWidget);
      expect(_dansLaLigne('c2', a.file.statut.echec), findsOneWidget);
      expect(_dansLaLigne('c3', a.file.statut.enAttente), findsOneWidget);
      // Un message automatique ne montre pas son sujet : sa categorie.
      expect(_dansLaLigne('c4', 'Message de la direction'), findsOneWidget);
      expect(_dansLaLigne('c4', a.file.statut.annule), findsOneWidget);
      expect(find.byType(StatusPill), findsNWidgets(3));
      // Le detail attend le toucher.
      expect(find.text(isolerSens('boite pleine')), findsNothing);
      expect(find.byKey(CourrielsAdminPage.reessayerKey), findsNothing);
    });

    // Pilote, 25/12/2026 : la date entiere passait a la ligne au telephone.
    for (final (DateTime maintenant, String ligne) in <(DateTime, String)>[
      (DateTime(2026, 10, 24, 8), 'Hier, 09:31'),
      (DateTime(2026, 11, 2, 8), '23 oct., 09:31'),
      (DateTime(2027, 1, 3, 8), '23 oct. 2026, 09:31'),
    ]) {
      testWidgets(
        'la ligne dit « $ligne » ; l e-mail ouvert, la date entiere',
        (tester) async {
          await _monter(tester, _port(courriels: file), maintenant: maintenant);
          await _section(tester, a.sections.file);
          expect(_dansLaLigne('c1', ligne), findsOneWidget);
          await _ouvrir(tester, 'c1');
          expect(
            find.textContaining('23 octobre 2026 à 09:31'),
            findsOneWidget,
          );
        },
      );
    }

    testWidgets(
      'l e-mail ouvert dit tout ; la relance seulement s il n est pas '
      'parti',
      (tester) async {
        await _monter(tester, _port(courriels: file));
        await _section(tester, a.sections.file);
        await _ouvrir(tester, 'c2');
        expect(find.text(isolerSens('Rappel')), findsOneWidget);
        expect(find.text(a.file.statut.echec), findsOneWidget);
        expect(find.text(isolerSens('awa@exemple.com')), findsOneWidget);
        expect(
          find.text(isolerSens('Message de la direction')),
          findsOneWidget,
        );
        expect(find.text(a.file.origine.manuel), findsOneWidget);
        expect(find.text('5'), findsOneWidget);
        expect(find.text(isolerSens('boite pleine')), findsOneWidget);
        expect(find.byKey(CourrielsAdminPage.reessayerKey), findsOneWidget);
        for (final (String id, bool relance) in <(String, bool)>[
          ('c1', false),
          ('c3', false),
          ('c4', true),
        ]) {
          await revenirALaListe(tester);
          await _ouvrir(tester, id);
          expect(
            find.byKey(CourrielsAdminPage.reessayerKey),
            relance ? findsOneWidget : findsNothing,
            reason: id,
          );
        }
        expect(find.text(a.file.origine.auto), findsOneWidget);
      },
    );

    for (final double largeur in <double>[390, 1440]) {
      testWidgets(
        'a ${largeur.round()}, sur le vrai routeur, le retour du navigateur '
        'referme l e-mail : la page 2, a la meme place, sans relire ; le '
        'suivant quitte la page',
        (tester) async {
          // Comme `lib/main.dart` : avant le routeur.
          RetourFermeFeuille.installer();
          addTearDown(RetourFermeFeuille.desinstaller);
          final NavigateurSimule navigateur = NavigateurSimule.installer(
            tester,
          );
          final CourrielsDemonstration p = _port(
            courriels: <CourrielSortant>[
              for (int i = 1; i <= 45; i++)
                _courriel(id: 'c$i', sujet: 'Sujet $i'),
            ],
          );
          final GoRouter routeur = await monterRouteur(
            tester,
            Routes.admin,
            source: FausseSourceSession(sessionActive(AppRole.admin)),
            taille: Size(largeur, 900),
            surcharges: <Override>[portCourrielsProvider.overrideWithValue(p)],
          );
          routeur.go(Routes.adminOperationsCourriels);
          await laisser(tester);
          await _section(tester, a.sections.file);
          await _taper(tester, pageSuivante);
          final Finder ligne = find.byKey(CourrielsAdminPage.ligneKey('c38'));
          await tester.ensureVisible(ligne);
          await laisser(tester);
          final double haut = tester.getTopLeft(ligne).dy;
          final int lectures = p.lecturesFile;
          await tester.tap(ligne);
          await laisser(tester);
          expect(find.text(isolerSens('Sujet 38')), findsOneWidget);
          expect(ligne, findsNothing);

          await navigateur.retour();
          await laisser(tester);
          expect(ligne, findsOneWidget);
          expect(trancheMontree(tester), '21-40 sur 45');
          expect(tester.getTopLeft(ligne).dy, haut);
          expect(p.lecturesFile, lectures);
          expect(navigateur.courante, Routes.adminOperationsCourriels);

          await navigateur.retour();
          await laisser(tester);
          expect(routeur.state.matchedLocation, Routes.admin);
        },
      );
    }

    testWidgets(
      'ouvrir un e-mail de la page 2 et revenir, meme par le retour du '
      'telephone : la page 2, a la meme place, sans relire',
      (tester) async {
        final CourrielsDemonstration p = _port(
          courriels: <CourrielSortant>[
            for (int i = 1; i <= 45; i++)
              _courriel(id: 'c$i', sujet: 'Sujet $i'),
          ],
        );
        await _monter(tester, p);
        await _section(tester, a.sections.file);
        await _taper(tester, pageSuivante);
        final Finder ligne = find.byKey(CourrielsAdminPage.ligneKey('c38'));
        await tester.ensureVisible(ligne);
        await tester.pumpAndSettle();
        final double haut = tester.getTopLeft(ligne).dy;
        final int lectures = p.lecturesFile;
        for (final bool duTelephone in <bool>[false, true]) {
          await tester.tap(ligne);
          await tester.pumpAndSettle();
          expect(ligne, findsNothing);
          expect(find.text(isolerSens('Sujet 38')), findsOneWidget);
          if (duTelephone) {
            await tester.binding.handlePopRoute();
          } else {
            await tester.tap(find.byType(DisqueRetour));
          }
          await tester.pumpAndSettle();
          expect(trancheMontree(tester), '21-40 sur 45');
          expect(tester.getTopLeft(ligne).dy, haut);
        }
        expect(p.lecturesFile, lectures);
      },
    );

    testWidgets('la langue de chaque e-mail : son nom, ou son code', (
      tester,
    ) async {
      await _monter(
        tester,
        _port(
          courriels: <CourrielSortant>[
            _courriel(),
            _courriel(id: 'c2', langue: 'ar'),
            _courriel(id: 'c3', langue: 'zz'),
          ],
        ),
        langues: LanguesCommunicationDemonstration(),
      );
      await _section(tester, a.sections.file);
      for (final (String id, String langue) in <(String, String)>[
        ('c1', 'Français'),
        ('c2', 'العربية'),
        // Langue absente de la liste : le code, jamais une ligne vide.
        ('c3', 'zz'),
      ]) {
        await _ouvrir(tester, id);
        expect(
          find.descendant(
            of: find.byKey(CourrielsAdminPage.langueKey),
            matching: find.text(isolerSens(langue)),
          ),
          findsOneWidget,
        );
        await revenirALaListe(tester);
      }
    });

    testWidgets('liste des langues absente : le code de la langue', (
      tester,
    ) async {
      await _monter(
        tester,
        _port(courriels: <CourrielSortant>[_courriel(langue: 'en')]),
      );
      await _section(tester, a.sections.file);
      await _ouvrir(tester, 'c1');
      expect(
        find.descendant(
          of: find.byKey(CourrielsAdminPage.langueKey),
          matching: find.text(isolerSens('en')),
        ),
        findsOneWidget,
      );
    });

    testWidgets('filtres par statut', (tester) async {
      await _monter(tester, _port(courriels: file));
      await _section(tester, a.sections.file);
      await _taper(
        tester,
        find.byKey(CourrielsAdminPage.filtreKey(StatutCourriel.echec)),
      );
      expect(find.byKey(CourrielsAdminPage.ligneKey('c2')), findsOneWidget);
      expect(find.byKey(CourrielsAdminPage.ligneKey('c1')), findsNothing);
      await _taper(
        tester,
        find.byKey(CourrielsAdminPage.filtreKey(StatutCourriel.envoye)),
      );
      expect(find.byKey(CourrielsAdminPage.ligneKey('c1')), findsOneWidget);
      expect(find.byKey(CourrielsAdminPage.ligneKey('c2')), findsNothing);
    });

    // LISTES-SANS-FIN, point 6 (directeur, 25/12/2026) : cent e-mails, puis
    // plus rien, et rien ne le disait.
    testWidgets('cent vingt-trois e-mails : vingt a la fois, le nombre de '
        'tous, jusqu au plus ancien', (tester) async {
      final CourrielsDemonstration p = _port(
        courriels: <CourrielSortant>[
          for (int i = 1; i <= 123; i++) _courriel(id: 'c$i'),
        ],
      );
      await _monter(tester, p);
      await _section(tester, a.sections.file);
      expect(trancheMontree(tester), '1-20 sur 123');
      expect(find.byKey(CourrielsAdminPage.ligneKey('c20')), findsOneWidget);
      expect(find.byKey(CourrielsAdminPage.ligneKey('c21')), findsNothing);
      expect(p.lecturesFile, 1, reason: 'une page demandee, pas les sept');
      for (int page = 2; page <= 7; page++) {
        await _taper(tester, pageSuivante);
      }
      expect(trancheMontree(tester), '121-123 sur 123');
      expect(find.byKey(CourrielsAdminPage.ligneKey('c123')), findsOneWidget);
      expect(find.byKey(CourrielsAdminPage.ligneKey('c120')), findsNothing);
      expect(pageSuivante, findsNothing);
    });

    testWidgets('un filtre repart de sa premiere page, avec son nombre', (
      tester,
    ) async {
      await _monter(
        tester,
        _port(
          courriels: <CourrielSortant>[
            for (int i = 1; i <= 65; i++)
              _courriel(
                id: 'c$i',
                statut: switch (i) {
                  <= 30 => StatutCourriel.envoye,
                  <= 60 => StatutCourriel.echec,
                  _ => StatutCourriel.annule,
                },
              ),
          ],
        ),
      );
      await _section(tester, a.sections.file);
      await _taper(tester, pageSuivante);
      expect(trancheMontree(tester), '21-40 sur 65');
      await _taper(
        tester,
        find.byKey(CourrielsAdminPage.filtreKey(StatutCourriel.echec)),
      );
      expect(trancheMontree(tester), '1-20 sur 30');
      expect(find.byKey(CourrielsAdminPage.ligneKey('c31')), findsOneWidget);
      // Une liste courte dit aussi son nombre.
      await _taper(
        tester,
        find.byKey(CourrielsAdminPage.filtreKey(StatutCourriel.annule)),
      );
      expect(trancheMontree(tester), '1-5 sur 5');
    });

    testWidgets('remettre en file depuis la deuxieme page : on y reste, et la '
        'ligne dit « En file »', (tester) async {
      await _monter(
        tester,
        _port(
          courriels: <CourrielSortant>[
            for (int i = 1; i <= 30; i++)
              _courriel(
                id: 'c$i',
                statut: i == 25 ? StatutCourriel.echec : StatutCourriel.envoye,
              ),
          ],
        ),
      );
      await _section(tester, a.sections.file);
      await _taper(tester, pageSuivante);
      await _ouvrir(tester, 'c25');
      await _taper(tester, find.byKey(CourrielsAdminPage.reessayerKey));
      await revenirALaListe(tester);
      expect(trancheMontree(tester), '21-30 sur 30');
      expect(
        find.descendant(
          of: find.byKey(CourrielsAdminPage.ligneKey('c25')),
          matching: find.text(a.file.statut.enAttente),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'remettre en file : l e-mail repart en file, la file est relue',
      (tester) async {
        final CourrielsDemonstration p = _port(courriels: file);
        await _monter(tester, p);
        await _section(tester, a.sections.file);
        await _ouvrir(tester, 'c2');
        final int avant = p.lecturesFile;
        await _taper(tester, find.byKey(CourrielsAdminPage.reessayerKey));
        expect(p.relances, 1);
        expect(avisEnHaut(a.file.retour.relance), findsOneWidget);
        expect(find.text(a.file.statut.enAttente), findsOneWidget);
        expect(p.lecturesFile, greaterThan(avant));
        expect(find.byKey(CourrielsAdminPage.reessayerKey), findsNothing);
        // Le message part seul ; l'e-mail, lui, dit toujours ou il en est.
        await tester.pump(AppMouvement.avisMaintien);
        await tester.pumpAndSettle();
        expect(avisEnHaut(a.file.retour.relance), findsNothing);
        expect(find.text(a.file.statut.enAttente), findsOneWidget);
      },
    );

    testWidgets(
      'remis en file, mais la relecture rate : la ligne dit quand meme '
      '« En file »',
      (tester) async {
        final CourrielsDemonstration p = _port(courriels: file);
        await _monter(tester, p);
        await _section(tester, a.sections.file);
        await _ouvrir(tester, 'c2');
        p.erreurListe = Exception('panne');
        await _taper(tester, find.byKey(CourrielsAdminPage.reessayerKey));
        expect(p.erreurListe, isNull, reason: 'la relecture a rate');
        await revenirALaListe(tester);
        expect(_dansLaLigne('c2', a.file.statut.enAttente), findsOneWidget);
        expect(_dansLaLigne('c2', a.file.statut.echec), findsNothing);
      },
    );

    testWidgets('relance non confirmee, et la relecture rate : la ligne dit '
        'toujours « Non envoyé »', (tester) async {
      final CourrielsDemonstration p = _port(courriels: file)
        ..erreurRelance = Exception('panne');
      await _monter(tester, p);
      await _section(tester, a.sections.file);
      await _ouvrir(tester, 'c2');
      p.erreurListe = Exception('panne');
      await _taper(tester, find.byKey(CourrielsAdminPage.reessayerKey));
      expect(p.erreurListe, isNull, reason: 'la relecture a rate');
      expect(_dansLaLigne('c2', a.file.statut.echec), findsOneWidget);
    });

    // Le serveur n'a pas dit ou en est l'e-mail ouvert : la file relue le dit.
    for (final (String nom, Object erreur, String phrase)
        in <(String, Object, String)>[
          (
            'n est plus a relancer',
            const CourrielIntrouvable(),
            a.file.retour.introuvable,
          ),
          ('non confirmee', Exception('panne'), a.file.retour.echec),
        ]) {
      testWidgets('relance $nom : retour a la file relue, avec la phrase', (
        tester,
      ) async {
        final CourrielsDemonstration p = _port(courriels: file)
          ..erreurRelance = erreur;
        await _monter(tester, p);
        await _section(tester, a.sections.file);
        await _ouvrir(tester, 'c2');
        final int avant = p.lecturesFile;
        await _taper(tester, find.byKey(CourrielsAdminPage.reessayerKey));
        attendreAvisEchec(tester, phrase);
        expect(p.lecturesFile, greaterThan(avant));
        expect(_dansLaLigne('c2', a.file.statut.echec), findsOneWidget);
      });
    }

    // Rien n'a change : l'e-mail reste ouvert, on peut recommencer.
    for (final (String nom, bool horsLigne, String phrase)
        in <(String, bool, String)>[
          ('droits refuses', false, a.file.retour.refus),
          ('hors ligne, rien ne part', true, a.file.retour.horsLigne),
        ]) {
      testWidgets('relance, $nom : l e-mail reste ouvert', (tester) async {
        final CourrielsDemonstration p = _port(courriels: file)
          ..erreurRelance = const PermissionInsuffisante('reessayer');
        await _monter(tester, p, horsLigne: horsLigne);
        await _section(tester, a.sections.file);
        await _ouvrir(tester, 'c2');
        await _taper(tester, find.byKey(CourrielsAdminPage.reessayerKey));
        attendreAvisEchec(tester, phrase);
        expect(p.relances, horsLigne ? 0 : 1);
        expect(find.text(a.file.statut.echec), findsOneWidget);
        expect(find.byKey(CourrielsAdminPage.reessayerKey), findsOneWidget);
      });
    }

    for (final bool confirmee in <bool>[true, false]) {
      testWidgets(
        'revenir a la file pendant la relance : elle y reste, et le resultat '
        'se lit (${confirmee ? 'remis en file' : 'non confirme'})',
        (tester) async {
          final _RelanceEnAttente p = _RelanceEnAttente(courriels: file);
          if (!confirmee) p.erreurRelance = Exception('panne');
          await _monter(tester, p);
          await _section(tester, a.sections.file);
          await _ouvrir(tester, 'c2');
          await _taper(tester, find.byKey(CourrielsAdminPage.reessayerKey));
          await revenirALaListe(tester);
          p.reponse.complete();
          await laisser(tester);
          expect(
            _dansLaLigne(
              'c2',
              confirmee ? a.file.statut.enAttente : a.file.statut.echec,
            ),
            findsOneWidget,
          );
          expect(
            avisEnHaut(confirmee ? a.file.retour.relance : a.file.retour.echec),
            findsOneWidget,
          );
        },
      );
    }

    testWidgets(
      'le reseau se coupe pendant la relance : ce n est pas confirme, jamais '
      '« rien n est parti » ; a son retour, la file se relit et dit vrai',
      (tester) async {
        final ReseauQuiSeCoupe reseau = ReseauQuiSeCoupe();
        final _RelanceEnAttente p = _RelanceEnAttente(courriels: file);
        await _monter(tester, p, reseau: reseau);
        await _section(tester, a.sections.file);
        await _ouvrir(tester, 'c2');
        await _taper(tester, find.byKey(CourrielsAdminPage.reessayerKey));
        // La demande est arrivee, sa reponse se perd.
        reseau.couper();
        p
          ..file[1] = _courriel(id: 'c2', statut: StatutCourriel.enAttente)
          ..erreurListe = Exception('coupure')
          ..reponse.completeError(Exception('coupure'));
        await laisser(tester);
        attendreAvisEchec(tester, a.file.retour.echec);
        expect(find.text(a.file.retour.horsLigne), findsNothing);
        expect(_dansLaLigne('c2', a.file.statut.echec), findsOneWidget);
        reseau.revenir();
        await laisser(tester);
        expect(_dansLaLigne('c2', a.file.statut.enAttente), findsOneWidget);
      },
    );

    testWidgets('relance sans reponse, et la file ne se relit plus : elle dit '
        'l heure ou elle a ete lue', (tester) async {
      final _FileMuette p = _FileMuette(courriels: file)
        ..erreurRelance = Exception('panne');
      await _monter(tester, p);
      await _section(tester, a.sections.file);
      await _ouvrir(tester, 'c2');
      expect(find.byKey(LectureAncienne.cle), findsNothing);
      p.muette = true;
      await _taper(tester, find.byKey(CourrielsAdminPage.reessayerKey));
      await epuiserLesRelances(tester);
      attendreAvisEchec(tester, a.file.retour.echec);
      expect(find.byKey(LectureAncienne.cle), findsOneWidget);
    });

    testWidgets(
      'ouvrir un autre e-mail pendant la relance : il reste ouvert, et sa '
      'relance n attend pas',
      (tester) async {
        final _RelanceEnAttente p = _RelanceEnAttente(courriels: file);
        await _monter(tester, p);
        await _section(tester, a.sections.file);
        await _ouvrir(tester, 'c2');
        await _taper(tester, find.byKey(CourrielsAdminPage.reessayerKey));
        expect(_relance(tester).enCours, isTrue);
        await revenirALaListe(tester);
        await _ouvrir(tester, 'c4');
        expect(_relance(tester).enCours, isFalse);
        p.reponse.complete();
        await laisser(tester);
        expect(find.text(a.file.statut.annule), findsOneWidget);
        expect(find.byKey(CourrielsAdminPage.reessayerKey), findsOneWidget);
        await revenirALaListe(tester);
        expect(_dansLaLigne('c2', a.file.statut.enAttente), findsOneWidget);
      },
    );

    testWidgets('Actualiser relit la file ; sans reponse, elle reste, et '
        'l heure de sa lecture se dit tout de suite', (tester) async {
      final CourrielsDemonstration p = _port();
      await _monter(tester, p);
      await _section(tester, a.sections.file);
      expect(find.text(a.file.vide), findsOneWidget);
      p.file.add(_courriel());
      await _taper(tester, find.byKey(CourrielsAdminPage.actualiserKey));
      final Finder ligne = find.byKey(CourrielsAdminPage.ligneKey('c1'));
      expect(ligne, findsOneWidget);
      expect(find.byKey(LectureAncienne.cle), findsNothing);

      p.erreurListe = TimeoutException('reseau');
      await tester.tap(find.byKey(CourrielsAdminPage.actualiserKey));
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(ligne, findsOneWidget);
      expect(find.byKey(LectureAncienne.cle), findsOneWidget);
      await _taper(tester, find.byKey(CourrielsAdminPage.actualiserKey));
      await laisser(tester);
      expect(find.byKey(LectureAncienne.cle), findsNothing);
    });

    testWidgets('chargement', (tester) async {
      final Completer<void> c = Completer<void>();
      await _monter(tester, _AttenteFile(c.future));
      await _section(tester, a.sections.file);
      expect(find.byType(Skeleton), findsWidgets);
    });

    testWidgets('vide', (tester) async {
      await _monter(tester, _port());
      await _section(tester, a.sections.file);
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.text(a.file.vide), findsOneWidget);
    });

    testWidgets('erreur : Reessayer relit', (tester) async {
      final CourrielsDemonstration p = _port(courriels: file)
        ..erreurListe = Exception('panne');
      await _monter(tester, p);
      await _section(tester, a.sections.file);
      expect(find.byType(EtatSysteme), findsOneWidget);
      expect(find.text(a.file.erreur), findsOneWidget);
      await tester.tap(find.text(t.commun.reessayer));
      await laisser(tester);
      expect(find.byKey(CourrielsAdminPage.ligneKey('c1')), findsOneWidget);
    });

    testWidgets('hors ligne : ce qui manque est dit', (tester) async {
      final CourrielsDemonstration p = _port()
        ..erreurListe = Exception('reseau');
      await _monter(tester, p, horsLigne: true);
      await _section(tester, a.sections.file);
      expect(
        find.byKey(const ValueKey<String>('courriels-file-sans-donnees')),
        findsOneWidget,
      );
      expect(find.text(a.file.sansDonnees), findsOneWidget);
    });

    testWidgets('lecture refusee : une phrase, aucune action', (tester) async {
      final CourrielsDemonstration p = _port(courriels: file)
        ..erreurListe = const PermissionInsuffisante('x');
      await _monter(tester, p);
      await _section(tester, a.sections.file);
      expect(find.text(a.refuse), findsOneWidget);
      expect(find.byKey(CourrielsAdminPage.ligneKey('c2')), findsNothing);
    });
  });

  group('adresses d envoi', () {
    testWidgets('chaque categorie dit son alias, en lecture seule', (
      tester,
    ) async {
      await _monter(tester, _port());
      await _section(tester, a.sections.adresses);
      expect(
        find.byKey(CourrielsAdminPage.categorieCarteKey('direction')),
        findsOneWidget,
      );
      expect(
        find.text(isolerSens('invoices@rewayahacademy.com')),
        findsWidgets,
      );
      expect(
        find.text(isolerSens('Rewayah Academy · Facturation')),
        findsOneWidget,
      );
      expect(find.text(a.adresses.essentielle), findsWidgets);
      expect(find.text(a.adresses.facultative), findsOneWidget);
      expect(find.text(a.adresses.active), findsWidgets);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('chargement', (tester) async {
      final Completer<void> c = Completer<void>();
      await _monter(tester, _AttenteCategories(c.future));
      await _section(tester, a.sections.adresses);
      expect(find.byType(Skeleton), findsWidgets);
    });

    testWidgets('vide', (tester) async {
      await _monter(
        tester,
        CourrielsDemonstration(categories: <CategorieCourriel>[]),
      );
      await _section(tester, a.sections.adresses);
      expect(find.text(a.adresses.vide), findsOneWidget);
    });

    testWidgets('erreur', (tester) async {
      final CourrielsDemonstration p = _port()
        ..erreurCategories = Exception('panne');
      await _monter(tester, p);
      await _section(tester, a.sections.adresses);
      expect(find.text(a.adresses.erreur), findsOneWidget);
    });

    testWidgets('hors ligne : ce qui manque est dit', (tester) async {
      final CourrielsDemonstration p = _port()
        ..erreurCategories = Exception('reseau');
      await _monter(tester, p, horsLigne: true);
      await _section(tester, a.sections.adresses);
      expect(find.text(a.adresses.sansDonnees), findsOneWidget);
    });
  });

  group('gabarits', () {
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final TextDirection d in TextDirection.values) {
        testWidgets('${langue.name}, 320 px, texte x2, ${d.name}', (
          tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          await _monter(
            tester,
            _port(
              courriels: <CourrielSortant>[
                _courriel(),
                _courriel(
                  id: 'c2',
                  statut: StatutCourriel.echec,
                  erreur: 'boite pleine',
                ),
              ],
            ),
            largeur: 320,
            echelle: 2,
            direction: d,
          );
          expect(tester.takeException(), isNull);
          verifierEcranSansMotCoupe(tester);
          await _envoyer(tester);
          expect(tester.takeException(), isNull);
          verifierEcranSansMotCoupe(tester);
          await _section(tester, t.courriels.admin.sections.file);
          expect(tester.takeException(), isNull);
          verifierEcranSansMotCoupe(
            tester,
            exceptions: <String>{'awa@exemple.com'},
          );
          await _ouvrir(tester, 'c2');
          expect(tester.takeException(), isNull);
          verifierEcranSansMotCoupe(
            tester,
            exceptions: <String>{'awa@exemple.com'},
          );
          await revenirALaListe(tester);
          await _section(tester, t.courriels.admin.sections.adresses);
          expect(tester.takeException(), isNull);
          verifierEcranSansMotCoupe(
            tester,
            exceptions: <String>{
              'contact@rewayahacademy.com',
              'invoices@rewayahacademy.com',
            },
          );
        });
      }
    }
  });

  // Quitter la page pendant la relance ne leve rien (`ref` d'une page demontee
  // levait une StateError, meme en release), la file est quand meme relue a la
  // reponse, et le resultat se lit en haut de l'ecran ou l'on est.
  for (final bool confirmee in <bool>[true, false]) {
    testWidgets('quitter la page pendant la relance '
        '(${confirmee ? 'remis en file' : 'non confirme'}) : aucune erreur, le '
        'resultat se lit', (WidgetTester tester) async {
      final _RelanceEnAttente p = _RelanceEnAttente(
        courriels: <CourrielSortant>[
          _courriel(id: 'c2', statut: StatutCourriel.echec, tentatives: 5),
        ],
        maintenant: () => _maintenant,
      );
      if (!confirmee) p.erreurRelance = Exception('panne');
      await monterRecrutement(
        tester,
        chemin: '/admin/operations/courriels',
        ecran: (_) => const CourrielsAdminPage(),
        autres: const <String>['/ailleurs'],
        surcharges: <Override>[portCourrielsProvider.overrideWithValue(p)],
        avis: true,
      );
      await _section(tester, a.sections.file);
      await _ouvrir(tester, 'c2');
      await _taper(tester, find.byKey(CourrielsAdminPage.reessayerKey));
      expect(p.relances, 0, reason: 'la relance attend sa reponse');

      GoRouter.of(tester.element(find.byType(CourrielsAdminPage)))
          .go('/ailleurs');
      await laisser(tester);
      expect(find.byType(CourrielsAdminPage), findsNothing);
      final int avant = p.lecturesFile;

      p.reponse.complete();
      await laisser(tester);
      expect(tester.takeException(), isNull);
      expect(p.relances, 1);
      expect(p.lecturesFile, greaterThanOrEqualTo(avant));
      expect(
        avisEnHaut(confirmee ? a.file.retour.relance : a.file.retour.echec),
        findsOneWidget,
      );
    });
  }
}

/// Le bouton de relance de l'e-mail ouvert.
ActionPrincipale _relance(WidgetTester tester) =>
    tester.widget(find.byKey(CourrielsAdminPage.reessayerKey));

/// Un port dont la relance attend [reponse].
class _RelanceEnAttente extends CourrielsDemonstration {
  _RelanceEnAttente({super.courriels, super.maintenant});

  final Completer<void> reponse = Completer<void>();

  @override
  Future<void> reessayer(String id) async {
    await reponse.future;
    return super.reessayer(id);
  }
}

/// Un port dont la lecture des categories attend.
class _AttenteCategories extends CourrielsIndisponibles {
  _AttenteCategories(this._attente);

  final Future<void> _attente;

  @override
  Future<List<CategorieCourriel>> categories() async {
    await _attente;
    return <CategorieCourriel>[];
  }

  @override
  Future<PageCurseur<CourrielSortant>> page({
    StatutCourriel? statut,
    String? curseur,
  }) async {
    await _attente;
    return const PageCurseur<CourrielSortant>.vide();
  }
}

/// Un port dont la file ne se lit plus, une fois [muette].
class _FileMuette extends CourrielsDemonstration {
  _FileMuette({super.courriels});

  bool muette = false;

  @override
  Future<PageCurseur<CourrielSortant>> page({
    StatutCourriel? statut,
    String? curseur,
  }) => muette
      ? Future<PageCurseur<CourrielSortant>>.error(TimeoutException('panne'))
      : super.page(statut: statut, curseur: curseur);
}

/// Un port dont la lecture de la file attend.
class _AttenteFile extends CourrielsDemonstration {
  _AttenteFile(this._attente);

  final Future<void> _attente;

  @override
  Future<PageCurseur<CourrielSortant>> page({
    StatutCourriel? statut,
    String? curseur,
  }) async {
    await _attente;
    return const PageCurseur<CourrielSortant>.vide();
  }
}
