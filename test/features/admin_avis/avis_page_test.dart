// L'ecran de la direction (liens de collecte et moderation).
//
// Ce que le test prouve : les cinq etats de chaque section et le port absent ;
// une ligne par avis (l'auteur, le debut du texte, l'etat), sans geste ; l'avis
// ouvert se lit en entier avant de se decider, avec tous ses champs ; le texte
// n'est jamais modifiable ; publier passe par une confirmation, refuser et
// retirer demandent un motif puis redisent la consequence ; renoncer n'envoie
// rien ; chaque refus du serveur a sa phrase, en haut de l'ecran, et la liste
// est relue ; une reponse tardive n'ouvre ni ne ferme un autre avis, et ne
// retire qu'un avis du nombre ; un reseau coupe pendant l'attente ne fait jamais
// dire que rien n'est parti ; la creation d'un lien montre l'adresse complete
// une seule fois, avec un bouton pour la copier ; fermer un lien demande une
// confirmation ; 320 px, texte x2, francais et arabe, LTR et RTL.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/capacites/permission_insuffisante.dart';
import 'package:rewayah_academy/core/capacites/port_avis.dart';
import 'package:rewayah_academy/core/fraicheur/avis_flottant.dart';
import 'package:rewayah_academy/core/fraicheur/ecran_garde.dart';
import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/i18n/elision.dart';
import 'package:rewayah_academy/core/i18n/isolat_bidi.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/widgets/action_principale.dart';
import 'package:rewayah_academy/core/widgets/empty_state.dart';
import 'package:rewayah_academy/core/widgets/etat_systeme.dart';
import 'package:rewayah_academy/core/widgets/skeleton.dart';
import 'package:rewayah_academy/features/admin_avis/avis_page.dart';
import 'package:rewayah_academy/features/admin_avis/lien_avis.dart';
import 'package:rewayah_academy/features/demo/capacites/avis_demonstration.dart';

import '../../capture/outil_capture.dart' show chargerPolicesDuDepot;
import '../../support/aucun_mot_coupe.dart';
import '../../support/garde_interface.dart';
import '../../support/harnais.dart' show attendreAvisEchec;
import '../../support/listes_par_pages.dart';
import '../../support/monter_recrutement.dart';
import '../../support/navigateur_simule.dart';
import '../../support/relecture_ratee.dart' show epuiserLesRelances;

final DateTime _maintenant = DateTime(2026, 10, 19, 10);

AvisAdmin _avis({
  String id = 'a1',
  String nom = 'Awa B.',
  StatutAvis statut = StatutAvis.enAttente,
  String? titre = 'Très bien',
  String? motif,
  int note = 4,
  String texte = 'Les cours sont réguliers et les enseignants sont patients.',
}) => AvisAdmin(
  id: id,
  lienLibelle: 'Familles octobre 2026',
  nomAffiche: nom,
  qualite: QualiteAvis.parent,
  pays: 'GN',
  depuis: DateTime(2024, 3),
  note: note,
  titre: titre,
  texte: texte,
  accordPublicLe: DateTime(2026, 10, 18, 9),
  statut: statut,
  motif: motif,
  deposeLe: DateTime(2026, 10, 18, 9),
  modereLe: statut == StatutAvis.enAttente ? null : DateTime(2026, 10, 19, 8),
  publieLe: statut == StatutAvis.publie ? DateTime(2026, 10, 19, 8) : null,
);

LienAvis _lien({
  String id = 'l1',
  String libelle = 'Familles octobre 2026',
  bool ferme = false,
  bool actif = true,
  DateTime? expire,
  int recus = 12,
  int max = 200,
}) => LienAvis(
  id: id,
  libelle: libelle,
  creeLe: DateTime(2026, 10, 1),
  expireLe: expire ?? DateTime(2026, 12, 30),
  avisMax: max,
  avisRecus: recus,
  ferme: ferme,
  actif: actif,
);

AvisDemonstration _port({
  List<AvisAdmin> avis = const <AvisAdmin>[],
  List<LienAvis> liens = const <LienAvis>[],
}) =>
    AvisDemonstration(avis: avis, liens: liens, maintenant: () => _maintenant);

Future<void> _monter(
  WidgetTester tester,
  PortAvis? port, {
  bool horsLigne = false,
  ReseauQuiSeCoupe? reseau,
  String? depart,
  double largeur = 390,
  double echelle = 1,
  TextDirection? direction,
}) => monterRecrutement(
  tester,
  chemin: '/admin/operations/avis',
  ecran: (_) => AvisAdminPage(horloge: () => _maintenant),
  depart: depart,
  autres: <String>[?depart],
  surcharges: <Override>[
    if (port != null) portAvisProvider.overrideWithValue(port),
  ],
  horsLigne: horsLigne,
  reseau: reseau,
  largeur: largeur,
  echelle: echelle,
  direction: direction,
  avis: true,
);

/// Ouvre l'avis [id] depuis sa ligne.
Future<void> _ouvrir(WidgetTester tester, String id) =>
    _taper(tester, find.byKey(AvisAdminPage.ligneKey(id)));

Finder _dansLaLigne(String id, String texte) => find.descendant(
  of: find.byKey(AvisAdminPage.ligneKey(id)),
  matching: find.text(texte),
);

/// Ouvre l'avis « a1 » et demande sa publication, sans la confirmer.
Future<void> _demanderPublication(WidgetTester tester) async {
  await _ouvrir(tester, 'a1');
  await _taper(tester, find.byKey(AvisAdminPage.publierKey('a1')));
}

Future<void> _confirmerPublication(WidgetTester tester) async {
  await tester.tap(find.text(t.avis.admin.publier.action).last);
  await laisser(tester);
}

Future<void> _taper(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pump();
  await tester.tap(cible);
  await laisser(tester);
}

Future<void> _versLiens(WidgetTester tester) => _taper(
  tester,
  find.descendant(
    of: find.byKey(AvisAdminPage.sectionsKey),
    matching: find.text(t.avis.admin.sections.liens),
  ),
);

Future<void> _filtre(WidgetTester tester, StatutAvis? s) =>
    _taper(tester, find.byKey(AvisAdminPage.filtreKey(s)));

Future<void> _ecrire(WidgetTester tester, Key cle, String texte) async {
  final Finder champ = find.descendant(
    of: find.byKey(cle),
    matching: find.byType(TextField),
  );
  await tester.ensureVisible(champ);
  await tester.enterText(champ, texte);
  await laisser(tester, fois: 2);
}

void main() {
  final a = t.avis.admin;

  group('avis : contenu', () {
    testWidgets('une ligne par avis : l auteur, le debut du texte, l etat ; '
        'aucun geste', (tester) async {
      await _monter(
        tester,
        _port(
          avis: <AvisAdmin>[
            _avis(),
            _avis(
              id: 'a2',
              nom: 'Ali K.',
              // Un retour a la ligne se lit comme une espace.
              texte: 'Mon fils\n\n${'lit mieux chaque semaine ' * 12}fin.',
            ),
            _avis(
              id: 'a3',
              nom: 'Sara D.',
              texte:
                  'Au début, ma fille confondait plusieurs lettres et elle '
                  "lisait sans savoir s'arrêter ; aujourd'hui elle lit seule.",
            ),
          ],
        ),
      );
      expect(_dansLaLigne('a1', isolerSens('Awa B.')), findsOneWidget);
      expect(
        _dansLaLigne(
          'a1',
          isolerSens(
            'Les cours sont réguliers et les enseignants sont patients.',
          ),
        ),
        findsOneWidget,
      );
      expect(_dansLaLigne('a1', a.statut.enAttente), findsOneWidget);
      // Un long texte est coupe entre deux mots, et le dit.
      expect(
        _dansLaLigne(
          'a2',
          isolerSens(
            'Mon fils lit mieux chaque semaine lit mieux chaque semaine lit '
            'mieux chaque semaine lit…',
          ),
        ),
        findsOneWidget,
      );
      // Jamais une ponctuation juste avant les points de suspension.
      expect(
        _dansLaLigne(
          'a3',
          isolerSens(
            'Au début, ma fille confondait plusieurs lettres et elle lisait '
            "sans savoir s'arrêter…",
          ),
        ),
        findsOneWidget,
      );
      expect(find.text(a.attente(n: 3)), findsOneWidget);
      expect(find.text(a.actions.publier), findsNothing);
      expect(find.text(a.actions.refuser), findsNothing);
      // Une liste de la direction dit toujours combien elle a de lignes.
      expect(trancheMontree(tester), '1-3 sur 3');
    });

    testWidgets('l avis ouvert : tous ses champs et son texte entier, puis les '
        'gestes', (tester) async {
      final String texte = 'Mon fils\n\n${'lit mieux ' * 60}fin.';
      await _monter(tester, _port(avis: <AvisAdmin>[_avis(texte: texte)]));
      await _ouvrir(tester, 'a1');
      expect(find.text(isolerSens('Awa B.')), findsOneWidget);
      expect(find.text(isolerSens('Très bien')), findsOneWidget);
      expect(find.text(isolerSens(texte)), findsOneWidget);
      expect(find.text(t.avis.form.qualite.parent), findsOneWidget);
      expect(find.text('Guinée'), findsOneWidget);
      expect(find.text('mars 2024'), findsOneWidget);
      expect(find.text(isolerSens('Familles octobre 2026')), findsOneWidget);
      expect(find.text(a.statut.enAttente), findsOneWidget);
      // On passe par tout le texte avant d'arriver aux gestes.
      for (final Key geste in <Key>[
        AvisAdminPage.publierKey('a1'),
        AvisAdminPage.refuserKey('a1'),
      ]) {
        expect(
          tester.getTopLeft(find.byKey(geste)).dy,
          greaterThan(tester.getBottomLeft(find.text(isolerSens(texte))).dy),
        );
      }
      expect(find.byKey(AvisAdminPage.retirerKey('a1')), findsNothing);
      verifierUnSeulBoutonPlein(tester);
    });

    testWidgets('la direction ne peut jamais modifier le texte', (
      tester,
    ) async {
      await _monter(tester, _port(avis: <AvisAdmin>[_avis()]));
      expect(find.byType(EditableText), findsNothing);
      await _ouvrir(tester, 'a1');
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(EditableText), findsNothing);
    });

    testWidgets('filtres : publies, refuses, retires, tous', (tester) async {
      await _monter(
        tester,
        _port(
          avis: <AvisAdmin>[
            _avis(),
            _avis(id: 'a2', nom: 'Bilal K.', statut: StatutAvis.publie),
            _avis(
              id: 'a3',
              nom: 'Cheikh D.',
              statut: StatutAvis.refuse,
              motif: 'Doublon',
            ),
            _avis(
              id: 'a4',
              nom: 'Dina M.',
              statut: StatutAvis.retire,
              motif: 'Demande de la personne',
            ),
          ],
        ),
      );
      expect(find.text(isolerSens('Awa B.')), findsOneWidget);
      expect(find.text(isolerSens('Bilal K.')), findsNothing);
      await _filtre(tester, StatutAvis.publie);
      expect(_dansLaLigne('a2', isolerSens('Bilal K.')), findsOneWidget);
      expect(_dansLaLigne('a2', a.statut.publie), findsOneWidget);
      await _ouvrir(tester, 'a2');
      expect(find.byKey(AvisAdminPage.retirerKey('a2')), findsOneWidget);
      expect(find.byKey(AvisAdminPage.publierKey('a2')), findsNothing);
      await revenirALaListe(tester);
      await _filtre(tester, StatutAvis.refuse);
      expect(_dansLaLigne('a3', a.statut.refuse), findsOneWidget);
      await _ouvrir(tester, 'a3');
      expect(find.text(isolerSens('Doublon')), findsOneWidget);
      expect(find.byKey(AvisAdminPage.publierKey('a3')), findsNothing);
      await revenirALaListe(tester);
      await _filtre(tester, StatutAvis.retire);
      expect(_dansLaLigne('a4', a.statut.retire), findsOneWidget);
      await _ouvrir(tester, 'a4');
      expect(find.text(isolerSens('Demande de la personne')), findsOneWidget);
      await revenirALaListe(tester);
      await _filtre(tester, null);
      expect(find.text(isolerSens('Awa B.')), findsOneWidget);
      expect(find.text(isolerSens('Dina M.')), findsOneWidget);
    });
  });

  group('avis : une page a la fois', () {
    // Le 21e et le 41e ouvrent la deuxieme et la troisieme page.
    AvisDemonstration quarantecinq() => _port(
      avis: <AvisAdmin>[
        for (int i = 1; i <= 45; i++) _avis(id: 'a$i', nom: 'Avis $i'),
      ],
    );

    testWidgets('vingt avis, le total, et ceux qui attendent sur toute la '
        'liste', (tester) async {
      await _monter(tester, quarantecinq());
      expect(trancheMontree(tester), '1-20 sur 45');
      expect(find.text(isolerSens('Avis 20')), findsOneWidget);
      expect(find.text(isolerSens('Avis 21')), findsNothing);
      expect(find.text(a.attente(n: 45)), findsOneWidget);
      await _taper(tester, pageSuivante);
      expect(trancheMontree(tester), '21-40 sur 45');
      expect(find.text(isolerSens('Avis 21')), findsOneWidget);
      expect(find.text(a.attente(n: 45)), findsOneWidget);
      await _taper(tester, pageSuivante);
      expect(trancheMontree(tester), '41-45 sur 45');
      expect(pageSuivante, findsNothing);
    });

    testWidgets('changer de filtre repart de sa premiere page', (tester) async {
      await _monter(tester, quarantecinq());
      await _taper(tester, pageSuivante);
      await _filtre(tester, null);
      expect(trancheMontree(tester), '1-20 sur 45');
      await _filtre(tester, StatutAvis.publie);
      expect(find.text(a.vide), findsOneWidget);
      expect(piedDeListe, findsNothing);
    });

    testWidgets('publier depuis la deuxieme page : on y reste, le nombre '
        'baisse', (tester) async {
      await _monter(tester, quarantecinq());
      await _taper(tester, pageSuivante);
      await _ouvrir(tester, 'a21');
      await _taper(tester, find.byKey(AvisAdminPage.publierKey('a21')));
      await _confirmerPublication(tester);
      expect(avisEnHaut(a.retour.publie), findsOneWidget);
      await revenirALaListe(tester);
      expect(trancheMontree(tester), '21-40 sur 44');
      expect(find.text(isolerSens('Avis 21')), findsNothing);
      expect(find.text(isolerSens('Avis 22')), findsOneWidget);
      expect(find.text(a.attente(n: 44)), findsOneWidget);
    });

    testWidgets('publier, puis la page suivante avant la reponse : le nombre '
        'ne baisse qu une fois', (tester) async {
      final _ReponseEnAttente p = _ReponseEnAttente(avis: quarantecinq().avis);
      await _monter(tester, p);
      await _demanderPublication(tester);
      await _confirmerPublication(tester);
      await revenirALaListe(tester);
      await _taper(tester, pageSuivante);
      // Le serveur a deja ecrit le geste : cette page le compte.
      expect(find.text(a.attente(n: 44)), findsOneWidget);
      p
        ..erreurAvis = Exception('panne')
        ..reponse.complete();
      await laisser(tester);
      expect(p.erreurAvis, isNull, reason: 'la relecture a rate');
      expect(find.text(a.attente(n: 44)), findsOneWidget);
    });
  });

  // Le serveur a peut-etre deja ecrit le geste : « rien n'est parti » serait
  // faux.
  group('le reseau se coupe pendant l attente : ce n est pas confirme', () {
    Future<void> couper(
      WidgetTester tester,
      _ReponseEnAttente p,
      ReseauQuiSeCoupe reseau,
    ) async {
      reseau.couper();
      p.reponse.completeError(Exception('coupure'));
      await laisser(tester);
      expect(find.text(a.retour.horsLigne), findsNothing);
    }

    testWidgets('publier ; a son retour, la liste se relit et dit vrai', (
      tester,
    ) async {
      final ReseauQuiSeCoupe reseau = ReseauQuiSeCoupe();
      final _ReponseEnAttente p = _ReponseEnAttente(avis: <AvisAdmin>[_avis()]);
      await _monter(tester, p, reseau: reseau);
      await _demanderPublication(tester);
      await _confirmerPublication(tester);
      p.erreurAvis = Exception('coupure');
      await couper(tester, p, reseau);
      expect(avisEnHaut(a.retour.echec), findsOneWidget);
      expect(_dansLaLigne('a1', a.statut.enAttente), findsOneWidget);
      reseau.revenir();
      await laisser(tester);
      expect(find.byKey(AvisAdminPage.ligneKey('a1')), findsNothing);
    });

    testWidgets('creer un lien', (tester) async {
      final ReseauQuiSeCoupe reseau = ReseauQuiSeCoupe();
      final _ReponseEnAttente p = _ReponseEnAttente();
      await _monter(tester, p, reseau: reseau);
      await _versLiens(tester);
      await _ecrire(tester, AvisAdminPage.libelleKey, 'Familles');
      await _taper(tester, find.byKey(AvisAdminPage.creerKey));
      await couper(tester, p, reseau);
      expect(avisEnHaut(a.liens.echecCreation), findsOneWidget);
    });

    testWidgets('fermer un lien', (tester) async {
      final ReseauQuiSeCoupe reseau = ReseauQuiSeCoupe();
      final _ReponseEnAttente p = _ReponseEnAttente(liens: <LienAvis>[_lien()]);
      await _monter(tester, p, reseau: reseau);
      await _versLiens(tester);
      await _taper(tester, find.byKey(AvisAdminPage.fermerKey('l1')));
      await tester.tap(find.text(a.liens.fermerAction).last);
      await laisser(tester);
      await couper(tester, p, reseau);
      expect(avisEnHaut(a.liens.fermeEchec), findsOneWidget);
    });
  });

  testWidgets('ouvrir un avis de la page 2 et revenir, par la fleche, le '
      'telephone ou le navigateur : la page 2, sans relire', (tester) async {
    final NavigateurSimule navigateur = NavigateurSimule.avecFeuilles(tester);
    final AvisDemonstration p = _port(
      avis: <AvisAdmin>[
        for (int i = 1; i <= 45; i++) _avis(id: 'a$i', nom: 'Avis $i'),
      ],
    );
    await _monter(tester, p, depart: '/ailleurs');
    GoRouter.of(tester.element(find.text('temoin:/ailleurs')))
        .go('/admin/operations/avis');
    await laisser(tester);
    await _taper(tester, pageSuivante);
    final int lectures = p.lecturesAvis;
    for (final Future<void> Function() revenir in <Future<void> Function()>[
      () => revenirALaListe(tester),
      tester.binding.handlePopRoute,
      navigateur.retour,
    ]) {
      await _ouvrir(tester, 'a38');
      expect(find.byKey(AvisAdminPage.publierKey('a38')), findsOneWidget);
      expect(find.byKey(AvisAdminPage.ligneKey('a38')), findsNothing);
      await revenir();
      await laisser(tester);
      expect(trancheMontree(tester), '21-40 sur 45');
      expect(find.byKey(AvisAdminPage.ligneKey('a38')), findsOneWidget);
    }
    expect(p.lecturesAvis, lectures);
  });

  group('avis : etats', () {
    testWidgets('chargement', (tester) async {
      final AvisDemonstration p = _port();
      final Completer<void> c = Completer<void>();
      await _monter(tester, _AttenteAvis(c.future, p));
      expect(find.byType(Skeleton), findsWidgets);
    });

    testWidgets('vide', (tester) async {
      await _monter(tester, _port());
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.text(a.vide), findsOneWidget);
    });

    testWidgets('port absent', (tester) async {
      await _monter(tester, null);
      expect(
        find.byKey(const ValueKey<String>('avis-admin-indisponible')),
        findsOneWidget,
      );
      expect(find.text(a.indisponiblePhrase), findsOneWidget);
    });

    testWidgets('erreur : Reessayer relit', (tester) async {
      final AvisDemonstration p = _port(avis: <AvisAdmin>[_avis()])
        ..erreurAvis = Exception('panne');
      await _monter(tester, p);
      expect(find.byType(EtatSysteme), findsOneWidget);
      expect(find.text(a.erreur), findsOneWidget);
      await tester.tap(find.text(t.commun.reessayer));
      await laisser(tester);
      expect(find.text(isolerSens('Awa B.')), findsOneWidget);
    });

    testWidgets('hors ligne : ce qui manque est dit', (tester) async {
      final AvisDemonstration p = _port()..erreurAvis = Exception('reseau');
      await _monter(tester, p, horsLigne: true);
      expect(
        find.byKey(const ValueKey<String>('avis-admin-sans-donnees')),
        findsOneWidget,
      );
      expect(find.text(a.sansDonnees), findsOneWidget);
    });

    testWidgets('lecture refusee : une phrase, aucune action', (tester) async {
      final AvisDemonstration p = _port()
        ..erreurAvis = const PermissionInsuffisante('x');
      await _monter(tester, p);
      expect(find.text(a.refuse), findsOneWidget);
      expect(find.byKey(AvisAdminPage.ligneKey('a1')), findsNothing);
    });
  });

  group('moderation', () {
    testWidgets('publier : confirmation, puis la liste est relue', (
      tester,
    ) async {
      final AvisDemonstration p = _port(avis: <AvisAdmin>[_avis()]);
      await _monter(tester, p);
      await _demanderPublication(tester);
      // La confirmation dit ce qui va se passer ; rien n'est parti.
      expect(
        find.text(a.publier.question(deNom: deDevant('Awa B.'))),
        findsWidgets,
      );
      expect(find.text(a.publier.consequence), findsOneWidget);
      expect(p.avis.single.statut, StatutAvis.enAttente);
      final int avant = p.lecturesAvis;
      await _confirmerPublication(tester);
      expect(p.avis.single.statut, StatutAvis.publie);
      expect(p.lecturesAvis, greaterThan(avant));
      expect(avisEnHaut(a.retour.publie), findsOneWidget);
      // L'avis ouvert dit son nouvel etat et ce qu'on peut encore en faire.
      expect(find.text(a.statut.publie), findsOneWidget);
      expect(find.byKey(AvisAdminPage.publierKey('a1')), findsNothing);
      expect(find.byKey(AvisAdminPage.retirerKey('a1')), findsOneWidget);
      // Il quitte la liste « en attente ».
      await revenirALaListe(tester);
      expect(find.byKey(AvisAdminPage.ligneKey('a1')), findsNothing);
      expect(find.text(a.vide), findsOneWidget);
    });

    testWidgets('publie, mais la relecture rate : la ligne dit quand meme '
        '« Publié », et l avis n attend plus', (tester) async {
      final AvisDemonstration p = _port(
        avis: <AvisAdmin>[
          _avis(),
          _avis(id: 'a2', nom: 'Ali K.'),
        ],
      );
      await _monter(tester, p);
      expect(find.text(a.attente(n: 2)), findsOneWidget);
      await _demanderPublication(tester);
      p.erreurAvis = Exception('panne');
      await _confirmerPublication(tester);
      expect(p.erreurAvis, isNull, reason: 'la relecture a rate');
      await revenirALaListe(tester);
      expect(_dansLaLigne('a1', a.statut.publie), findsOneWidget);
      expect(_dansLaLigne('a2', a.statut.enAttente), findsOneWidget);
      expect(find.text(a.attente(n: 1)), findsOneWidget);
    });

    testWidgets('publication non confirmee, et la relecture rate : l avis '
        'attend toujours', (tester) async {
      final AvisDemonstration p = _port(avis: <AvisAdmin>[_avis()]);
      await _monter(tester, p);
      await _demanderPublication(tester);
      p
        ..erreurModeration = Exception('panne')
        ..erreurAvis = Exception('panne');
      await _confirmerPublication(tester);
      attendreAvisEchec(tester, a.retour.echec);
      expect(_dansLaLigne('a1', a.statut.enAttente), findsOneWidget);
      expect(find.text(a.attente(n: 1)), findsOneWidget);
    });

    testWidgets('reponse perdue, et la liste ne se relit plus : elle dit '
        'l heure ou elle a ete lue', (tester) async {
      final _ListeMuette p = _ListeMuette(avis: <AvisAdmin>[_avis()]);
      await _monter(tester, p);
      await _demanderPublication(tester);
      expect(find.byKey(LectureAncienne.cle), findsNothing);
      p
        ..erreurModeration = Exception('panne')
        ..muette = true;
      await _confirmerPublication(tester);
      await epuiserLesRelances(tester);
      attendreAvisEchec(tester, a.retour.echec);
      expect(find.byKey(LectureAncienne.cle), findsOneWidget);
    });

    testWidgets('publier, renoncer : rien ne part', (tester) async {
      final AvisDemonstration p = _port(avis: <AvisAdmin>[_avis()]);
      await _monter(tester, p);
      await _demanderPublication(tester);
      await tester.tap(find.text(a.publier.rester).last);
      await laisser(tester);
      expect(p.avis.single.statut, StatutAvis.enAttente);
      expect(find.byType(AvisFlottant), findsNothing);
      expect(find.byKey(AvisAdminPage.publierKey('a1')), findsOneWidget);
    });

    testWidgets('retirer un avis publie, la relecture rate : sa ligne le dit, '
        'et ceux qui attendent ne changent pas', (tester) async {
      final AvisDemonstration p = _port(
        avis: <AvisAdmin>[
          _avis(statut: StatutAvis.publie),
          _avis(id: 'a2', nom: 'Ali K.'),
        ],
      );
      await _monter(tester, p);
      await _filtre(tester, null);
      await _ouvrir(tester, 'a1');
      await _taper(tester, find.byKey(AvisAdminPage.retirerKey('a1')));
      await tester.tap(find.text(a.motifs.demande));
      await laisser(tester);
      p.erreurAvis = Exception('panne');
      await tester.tap(find.byKey(AvisAdminPage.confirmerMotifKey));
      await laisser(tester);
      expect(p.erreurAvis, isNull, reason: 'la relecture a rate');
      await revenirALaListe(tester);
      expect(_dansLaLigne('a1', a.statut.retire), findsOneWidget);
      expect(find.text(a.attente(n: 1)), findsOneWidget);
    });

    for (final bool confirmee in <bool>[true, false]) {
      testWidgets(
        'ouvrir un autre avis pendant la decision : il reste ouvert, et ses '
        'gestes n attendent pas (${confirmee ? 'publie' : 'non confirme'})',
        (tester) async {
          final _ReponseEnAttente p = _ReponseEnAttente(
            avis: <AvisAdmin>[
              _avis(),
              _avis(id: 'a2', nom: 'Ali K.'),
            ],
          );
          if (!confirmee) p.erreurModeration = Exception('panne');
          await _monter(tester, p);
          await _demanderPublication(tester);
          await _confirmerPublication(tester);
          expect(_bouton(tester, 'a1').enCours, isTrue);
          await revenirALaListe(tester);
          await _ouvrir(tester, 'a2');
          expect(_bouton(tester, 'a2').enCours, isFalse);
          p.reponse.complete();
          await laisser(tester);
          expect(find.text(isolerSens('Ali K.')), findsOneWidget);
          expect(find.text(a.statut.enAttente), findsOneWidget);
          expect(
            avisEnHaut(confirmee ? a.retour.publie : a.retour.echec),
            findsOneWidget,
          );
          await revenirALaListe(tester);
          expect(
            find.byKey(AvisAdminPage.ligneKey('a1')),
            confirmee ? findsNothing : findsOneWidget,
          );
        },
      );

      testWidgets('quitter la page pendant la decision '
          '(${confirmee ? 'publie' : 'non confirme'}) : aucune erreur, le '
          'resultat se lit', (tester) async {
        final _ReponseEnAttente p = _ReponseEnAttente(
          avis: <AvisAdmin>[_avis()],
        );
        if (!confirmee) p.erreurModeration = Exception('panne');
        await monterRecrutement(
          tester,
          chemin: '/admin/operations/avis',
          ecran: (_) => AvisAdminPage(horloge: () => _maintenant),
          autres: const <String>['/ailleurs'],
          surcharges: <Override>[portAvisProvider.overrideWithValue(p)],
          avis: true,
        );
        await _demanderPublication(tester);
        await _confirmerPublication(tester);
        GoRouter.of(tester.element(find.byType(AvisAdminPage))).go('/ailleurs');
        await laisser(tester);
        expect(find.byType(AvisAdminPage), findsNothing);
        p.reponse.complete();
        await laisser(tester);
        expect(tester.takeException(), isNull);
        expect(
          avisEnHaut(confirmee ? a.retour.publie : a.retour.echec),
          findsOneWidget,
        );
      });
    }

    testWidgets('refuser : le motif est obligatoire, puis motif garde', (
      tester,
    ) async {
      final AvisDemonstration p = _port(avis: <AvisAdmin>[_avis()]);
      await _monter(tester, p);
      await _ouvrir(tester, 'a1');
      await _taper(tester, find.byKey(AvisAdminPage.refuserKey('a1')));
      expect(find.text(a.refuser.intro), findsOneWidget);
      expect(find.text(a.refuser.consequence), findsOneWidget);
      // Les motifs de la decision sont proposes.
      for (final String m in <String>[
        a.motifs.insulte,
        a.motifs.tiers,
        a.motifs.publicite,
        a.motifs.horsSujet,
        a.motifs.doublon,
      ]) {
        expect(find.text(m), findsOneWidget, reason: m);
      }
      // Sans motif, rien ne part et le manque est dit.
      await tester.tap(find.byKey(AvisAdminPage.confirmerMotifKey));
      await laisser(tester);
      expect(find.text(t.formulaire.motif.manque), findsOneWidget);
      expect(p.avis.single.statut, StatutAvis.enAttente);
      await tester.tap(find.text(a.motifs.doublon));
      await laisser(tester);
      await tester.tap(find.byKey(AvisAdminPage.confirmerMotifKey));
      await laisser(tester);
      expect(p.avis.single.statut, StatutAvis.refuse);
      expect(p.avis.single.motif, a.motifs.doublon);
      expect(avisEnHaut(a.retour.refuse), findsOneWidget);
      expect(find.text(a.statut.refuse), findsOneWidget);
      expect(find.text(isolerSens(a.motifs.doublon)), findsOneWidget);
      // Le texte n'a pas bouge.
      expect(
        p.avis.single.texte,
        'Les cours sont réguliers et les enseignants sont patients.',
      );
    });

    testWidgets('refuser, renoncer : rien ne part', (tester) async {
      final AvisDemonstration p = _port(avis: <AvisAdmin>[_avis()]);
      await _monter(tester, p);
      await _ouvrir(tester, 'a1');
      await _taper(tester, find.byKey(AvisAdminPage.refuserKey('a1')));
      await tester.tap(find.text(a.refuser.rester));
      await laisser(tester);
      expect(p.avis.single.statut, StatutAvis.enAttente);
      expect(find.byType(AvisFlottant), findsNothing);
    });

    testWidgets('retirer un avis publie : motif obligatoire', (tester) async {
      final AvisDemonstration p = _port(
        avis: <AvisAdmin>[_avis(statut: StatutAvis.publie)],
      );
      await _monter(tester, p);
      await _filtre(tester, StatutAvis.publie);
      await _ouvrir(tester, 'a1');
      await _taper(tester, find.byKey(AvisAdminPage.retirerKey('a1')));
      expect(find.text(a.retirer.consequence), findsOneWidget);
      // Le motif « demande de la personne » n'existe que pour un retrait.
      expect(find.text(a.motifs.demande), findsOneWidget);
      await tester.tap(find.byKey(AvisAdminPage.confirmerMotifKey));
      await laisser(tester);
      expect(p.avis.single.statut, StatutAvis.publie);
      await tester.tap(find.text(a.motifs.demande));
      await laisser(tester);
      await tester.tap(find.byKey(AvisAdminPage.confirmerMotifKey));
      await laisser(tester);
      expect(p.avis.single.statut, StatutAvis.retire);
      expect(p.avis.single.motif, a.motifs.demande);
      expect(avisEnHaut(a.retour.retire), findsOneWidget);
      expect(find.text(a.statut.retire), findsOneWidget);
    });

    testWidgets('hors ligne : rien ne part', (tester) async {
      final AvisDemonstration p = _port(avis: <AvisAdmin>[_avis()]);
      await _monter(tester, p, horsLigne: true);
      await _demanderPublication(tester);
      await _confirmerPublication(tester);
      expect(p.avis.single.statut, StatutAvis.enAttente);
      attendreAvisEchec(tester, a.retour.horsLigne);
      expect(find.byKey(AvisAdminPage.publierKey('a1')), findsOneWidget);
    });

    // L'avis ouvert n'est plus sur : la liste relue dit ou il en est. Un motif
    // manque : il reste ouvert, on recommence.
    for (final (RefusModeration r, String phrase, bool resteOuvert)
        in <(RefusModeration, String, bool)>[
          (RefusModeration.etatChange, a.retour.etatChange, false),
          (RefusModeration.introuvable, a.retour.introuvable, false),
          (RefusModeration.motifManquant, a.retour.motifManque, true),
        ]) {
      testWidgets('refus du serveur ${r.name} : sa phrase, liste relue', (
        tester,
      ) async {
        final AvisDemonstration p = _port(avis: <AvisAdmin>[_avis()])
          ..erreurModeration = ModerationAvisRefusee(r);
        await _monter(tester, p);
        await _demanderPublication(tester);
        final int avant = p.lecturesAvis;
        await _confirmerPublication(tester);
        attendreAvisEchec(tester, phrase);
        expect(p.lecturesAvis, greaterThan(avant));
        expect(
          find.byKey(AvisAdminPage.publierKey('a1')),
          resteOuvert ? findsOneWidget : findsNothing,
        );
      });
    }

    testWidgets('pas la direction : refus dit', (tester) async {
      final AvisDemonstration p = _port(avis: <AvisAdmin>[_avis()])
        ..erreurModeration = const PermissionInsuffisante('x');
      await _monter(tester, p);
      await _demanderPublication(tester);
      await _confirmerPublication(tester);
      attendreAvisEchec(tester, a.retour.refus);
      expect(find.byKey(AvisAdminPage.publierKey('a1')), findsOneWidget);
    });

    testWidgets('coupure : non confirme, la liste est relue', (tester) async {
      final AvisDemonstration p = _port(avis: <AvisAdmin>[_avis()])
        ..erreurModeration = Exception('coupure');
      await _monter(tester, p);
      await _demanderPublication(tester);
      final int avant = p.lecturesAvis;
      await _confirmerPublication(tester);
      attendreAvisEchec(tester, a.retour.echec);
      expect(find.text(a.retour.publie), findsNothing);
      expect(p.lecturesAvis, greaterThan(avant));
      expect(_dansLaLigne('a1', a.statut.enAttente), findsOneWidget);
    });
  });

  group('liens', () {
    testWidgets('liste : etat, recus sur max, fin, gestes', (tester) async {
      await _monter(
        tester,
        _port(
          liens: <LienAvis>[
            _lien(),
            _lien(id: 'l2', libelle: 'Ferme', ferme: true, actif: false),
            _lien(
              id: 'l3',
              libelle: 'Expire',
              actif: false,
              expire: DateTime(2026, 9, 1),
            ),
            _lien(
              id: 'l4',
              libelle: 'Complet',
              actif: false,
              recus: 200,
              max: 200,
            ),
          ],
        ),
      );
      await _versLiens(tester);
      expect(find.text(a.liens.etat.ouvert), findsOneWidget);
      expect(find.text(a.liens.etat.ferme), findsOneWidget);
      expect(find.text(a.liens.etat.expire), findsOneWidget);
      expect(find.text(a.liens.etat.plein), findsOneWidget);
      expect(find.text(a.liens.recus(recus: 12, max: 200)), findsNWidgets(3));
      // Seul un lien ouvert se ferme.
      expect(find.byKey(AvisAdminPage.fermerKey('l1')), findsOneWidget);
      expect(find.byKey(AvisAdminPage.fermerKey('l2')), findsNothing);
      expect(find.byKey(AvisAdminPage.fermerKey('l3')), findsNothing);
      expect(find.byKey(AvisAdminPage.fermerKey('l4')), findsNothing);
    });

    testWidgets('etat vide', (tester) async {
      await _monter(tester, _port());
      await _versLiens(tester);
      expect(find.text(a.liens.vide), findsOneWidget);
    });

    testWidgets('etat erreur', (tester) async {
      await _monter(tester, _port()..erreurLiens = Exception('x'));
      await _versLiens(tester);
      expect(find.text(a.liens.erreur), findsOneWidget);
    });

    testWidgets('etat hors ligne', (tester) async {
      await _monter(
        tester,
        _port()..erreurLiens = Exception('x'),
        horsLigne: true,
      );
      await _versLiens(tester);
      expect(find.text(a.liens.sansDonnees), findsOneWidget);
    });

    testWidgets('etat chargement', (tester) async {
      final Completer<void> c = Completer<void>();
      await _monter(tester, _AttenteLiens(c.future));
      await _versLiens(tester);
      expect(find.byType(Skeleton), findsWidgets);
    });

    testWidgets('port absent', (tester) async {
      await _monter(tester, null);
      await _versLiens(tester);
      expect(
        find.byKey(const ValueKey<String>('liens-indisponible')),
        findsOneWidget,
      );
    });

    testWidgets('valeurs par defaut : 90 jours, 200 avis', (tester) async {
      await _monter(tester, _port());
      await _versLiens(tester);
      expect(find.text('90'), findsOneWidget);
      expect(find.text('200'), findsOneWidget);
    });

    testWidgets('creer sans nom ou avec une duree hors borne : rien ne part', (
      tester,
    ) async {
      final AvisDemonstration p = _port();
      await _monter(tester, p);
      await _versLiens(tester);
      await _taper(tester, find.byKey(AvisAdminPage.creerKey));
      expect(find.text(a.liens.libelleErreur), findsOneWidget);
      expect(p.jetonsCrees, isEmpty);
      await _ecrire(tester, AvisAdminPage.libelleKey, 'Familles');
      await _ecrire(tester, AvisAdminPage.joursKey, '366');
      await _ecrire(tester, AvisAdminPage.maxKey, '2001');
      await _taper(tester, find.byKey(AvisAdminPage.creerKey));
      expect(find.text(a.liens.joursErreur), findsOneWidget);
      expect(find.text(a.liens.maxErreur), findsOneWidget);
      expect(p.jetonsCrees, isEmpty);
    });

    testWidgets('creer : l adresse complete est montree une seule fois', (
      tester,
    ) async {
      final AvisDemonstration p = _port();
      await _monter(tester, p);
      await _versLiens(tester);
      await _ecrire(tester, AvisAdminPage.libelleKey, '  Familles octobre  ');
      await _taper(tester, find.byKey(AvisAdminPage.creerKey));
      expect(p.jetonsCrees, <String>['jeton-l1']);
      expect(p.liens.single.libelle, 'Familles octobre');
      expect(p.liens.single.avisMax, 200);
      // L'adresse complete, une fois, avec l'avertissement.
      final String adresse = lienAvisPour('jeton-l1');
      expect(adresse, endsWith('/#/avis/jeton-l1'));
      expect(find.byKey(AvisAdminPage.creeKey), findsOneWidget);
      expect(find.text(adresse), findsOneWidget);
      expect(find.text(a.liens.creePhrase), findsOneWidget);
      // Le formulaire est vide pour le lien suivant.
      expect(
        find.text(isolerSens('Familles octobre')),
        findsOneWidget,
      ); // dans la liste
      // « Copier le lien » met l'adresse dans le presse-papiers.
      String? copie;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall appel) async {
          if (appel.method == 'Clipboard.setData') {
            copie =
                (appel.arguments as Map<Object?, Object?>)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await _taper(tester, find.byKey(AvisAdminPage.copierKey));
      expect(copie, adresse);
      expect(find.text(a.liens.copie), findsOneWidget);
      // Une fois fermee, l'adresse ne revient plus.
      await _taper(tester, find.byKey(AvisAdminPage.creeFermerKey));
      expect(find.byKey(AvisAdminPage.creeKey), findsNothing);
      expect(find.text(adresse), findsNothing);
      expect(find.textContaining('jeton-l1'), findsNothing);
      // Meme en changeant de section et en revenant.
      await _taper(
        tester,
        find.descendant(
          of: find.byKey(AvisAdminPage.sectionsKey),
          matching: find.text(a.sections.avis),
        ),
      );
      await _versLiens(tester);
      expect(find.byKey(AvisAdminPage.creeKey), findsNothing);
    });

    testWidgets('creer, coupure : non confirme, la liste est relue', (
      tester,
    ) async {
      final AvisDemonstration p = _port()..erreurCreation = Exception('x');
      await _monter(tester, p);
      await _versLiens(tester);
      await _ecrire(tester, AvisAdminPage.libelleKey, 'Familles');
      final int avant = p.lecturesLiens;
      await _taper(tester, find.byKey(AvisAdminPage.creerKey));
      attendreAvisEchec(tester, a.liens.echecCreation);
      expect(find.byKey(AvisAdminPage.creeKey), findsNothing);
      expect(p.lecturesLiens, greaterThan(avant));
    });

    testWidgets('creer hors ligne : rien ne part', (tester) async {
      final AvisDemonstration p = _port();
      await _monter(tester, p, horsLigne: true);
      await _versLiens(tester);
      await _ecrire(tester, AvisAdminPage.libelleKey, 'Familles');
      await _taper(tester, find.byKey(AvisAdminPage.creerKey));
      expect(p.jetonsCrees, isEmpty);
      attendreAvisEchec(tester, a.retour.horsLigne);
    });

    testWidgets('fermer : confirmation, puis le lien est ferme', (
      tester,
    ) async {
      final AvisDemonstration p = _port(liens: <LienAvis>[_lien()]);
      await _monter(tester, p);
      await _versLiens(tester);
      await _taper(tester, find.byKey(AvisAdminPage.fermerKey('l1')));
      expect(find.text(a.liens.fermerConsequence), findsOneWidget);
      expect(p.liens.single.ferme, isFalse);
      await tester.tap(find.text(a.liens.fermerAction).last);
      await laisser(tester);
      expect(p.liens.single.ferme, isTrue);
      expect(avisEnHaut(a.liens.fermeOk), findsOneWidget);
      expect(find.text(a.liens.etat.ferme), findsOneWidget);
      expect(find.byKey(AvisAdminPage.fermerKey('l1')), findsNothing);
    });

    for (final bool fermer in <bool>[true, false]) {
      testWidgets(
        '${fermer ? 'fermer' : 'creer'} sans reponse, et la liste des '
        'liens ne se relit plus : elle dit l heure ou elle a ete lue',
        (tester) async {
          final _ListeMuette p = _ListeMuette(liens: <LienAvis>[_lien()])
            ..erreurFermeture = Exception('x')
            ..erreurCreation = Exception('x');
          await _monter(tester, p);
          await _versLiens(tester);
          expect(find.byKey(LectureAncienne.cle), findsNothing);
          if (fermer) {
            await _taper(tester, find.byKey(AvisAdminPage.fermerKey('l1')));
            p.muette = true;
            await tester.tap(find.text(a.liens.fermerAction).last);
          } else {
            await _ecrire(tester, AvisAdminPage.libelleKey, 'Familles');
            p.muette = true;
            await _taper(tester, find.byKey(AvisAdminPage.creerKey));
          }
          await laisser(tester);
          await epuiserLesRelances(tester);
          attendreAvisEchec(
            tester,
            fermer ? a.liens.fermeEchec : a.liens.echecCreation,
          );
          expect(find.byKey(LectureAncienne.cle), findsOneWidget);
        },
      );
    }

    testWidgets('fermer, renoncer : rien ne part', (tester) async {
      final AvisDemonstration p = _port(liens: <LienAvis>[_lien()]);
      await _monter(tester, p);
      await _versLiens(tester);
      await _taper(tester, find.byKey(AvisAdminPage.fermerKey('l1')));
      await tester.tap(find.text(a.liens.fermerRester).last);
      await laisser(tester);
      expect(p.liens.single.ferme, isFalse);
    });

    testWidgets('fermer, coupure : non confirme', (tester) async {
      final AvisDemonstration p = _port(liens: <LienAvis>[_lien()])
        ..erreurFermeture = Exception('x');
      await _monter(tester, p);
      await _versLiens(tester);
      await _taper(tester, find.byKey(AvisAdminPage.fermerKey('l1')));
      await tester.tap(find.text(a.liens.fermerAction).last);
      await laisser(tester);
      attendreAvisEchec(tester, a.liens.fermeEchec);
    });
  });

  group('adresse du lien', () {
    test('web par hash, web par chemin, hors web', () {
      expect(
        lienAvisPour('abc', base: Uri.parse('https://app.exemple/#/admin/x')),
        'https://app.exemple/#/avis/abc',
      );
      expect(
        lienAvisPour('abc', base: Uri.parse('https://app.exemple/admin/x')),
        'https://app.exemple/avis/abc',
      );
      expect(
        lienAvisPour('a/b', base: Uri.parse('file:///tmp/index.html')),
        '$origineParDefaut/#/avis/a%2Fb',
      );
    });
  });

  group('gabarits', () {
    setUpAll(chargerPolicesDuDepot);
    for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
      for (final TextDirection d in TextDirection.values) {
        testWidgets('${langue.name}, 320 px, texte x2, ${d.name}', (
          tester,
        ) async {
          await tester.runAsync(() => LocaleSettings.setLocale(langue));
          addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.fr));
          final AvisDemonstration p = _port(
            avis: <AvisAdmin>[_avis()],
            liens: <LienAvis>[_lien()],
          );
          await _monter(tester, p, largeur: 320, echelle: 2, direction: d);
          expect(tester.takeException(), isNull);
          verifierEcranSansMotCoupe(tester);
          await _ouvrir(tester, 'a1');
          expect(tester.takeException(), isNull);
          verifierEcranSansMotCoupe(tester);
          await revenirALaListe(tester);
          await _versLiens(tester);
          await _ecrire(tester, AvisAdminPage.libelleKey, 'Familles');
          await _taper(tester, find.byKey(AvisAdminPage.creerKey));
          expect(tester.takeException(), isNull);
          verifierEcranSansMotCoupe(
            tester,
            // L'adresse complete est un seul mot sans espace : elle se
            // selectionne et se copie, elle ne se lit pas par mots.
            exceptions: <String>{lienAvisPour('jeton-l1')},
          );
        });
      }
    }
  });
}

/// Le bouton « Publier » de l'avis ouvert.
ActionPrincipale _bouton(WidgetTester tester, String id) =>
    tester.widget(find.byKey(AvisAdminPage.publierKey(id)));

/// Un port dont la reponse a un geste se fait attendre, ou se perd : le serveur
/// l'a deja ecrit.
class _ReponseEnAttente extends AvisDemonstration {
  _ReponseEnAttente({super.avis, super.liens})
    : super(maintenant: () => _maintenant);

  final Completer<void> reponse = Completer<void>();

  Future<T> _tenir<T>(Future<T> ecrit) async {
    ecrit.ignore();
    await reponse.future;
    return ecrit;
  }

  @override
  Future<void> moderer(String id, StatutAvis statut, {String? motif}) =>
      _tenir(super.moderer(id, statut, motif: motif));

  @override
  Future<LienAvisCree> creerLien({
    required String libelle,
    required int jours,
    required int avisMax,
  }) =>
      _tenir(super.creerLien(libelle: libelle, jours: jours, avisMax: avisMax));

  @override
  Future<void> fermerLien(String id) => _tenir(super.fermerLien(id));
}

/// Un port dont les listes ne se lisent plus, une fois [muette].
class _ListeMuette extends AvisDemonstration {
  _ListeMuette({super.avis, super.liens})
    : super(maintenant: () => _maintenant);

  bool muette = false;

  @override
  Future<PageAvecAttente<AvisAdmin>> listerAvis({
    StatutAvis? statut,
    String? curseur,
  }) => muette
      ? Future<PageAvecAttente<AvisAdmin>>.error(TimeoutException('panne'))
      : super.listerAvis(statut: statut, curseur: curseur);

  @override
  Future<List<LienAvis>> listerLiens() => muette
      ? Future<List<LienAvis>>.error(TimeoutException('panne'))
      : super.listerLiens();
}

/// Un port dont la lecture des avis attend.
class _AttenteAvis extends AvisIndisponibles {
  _AttenteAvis(this._attente, this._reel);

  final Future<void> _attente;
  final AvisDemonstration _reel;

  @override
  Future<PageAvecAttente<AvisAdmin>> listerAvis({
    StatutAvis? statut,
    String? curseur,
  }) async {
    await _attente;
    return _reel.listerAvis(statut: statut, curseur: curseur);
  }
}

/// Un port dont la lecture des liens attend.
class _AttenteLiens extends AvisIndisponibles {
  _AttenteLiens(this._attente);

  final Future<void> _attente;

  @override
  Future<List<LienAvis>> listerLiens() async {
    await _attente;
    return <LienAvis>[];
  }
}
