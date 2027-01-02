// « Cours en direct », cote direction, sur ports fictifs.
//
// Ce que le test prouve :
// - la reponse du serveur se lit sans rien calculer, et chaque refus connu a sa
//   phrase ;
// - la phrase de la carte dit vrai : tenu, par la direction, par moi, a venir,
//   personne et depuis quand, qui attend, quelqu'un prevenu qui n'entre pas ;
// - la carte dit qui reste dehors et pourquoi ; aucune carte sans cours ;
// - « Rejoindre » ouvre la salle en un geste, visible ; un refus se dit sur la
//   carte ; « Regarder sans etre vu » seulement quand c'est permis ;
// - la feuille : ce cours, les prochains, les deux ; le motif propose ; l'autre
//   genre dit avant ; un enseignant present n'est remplace que confirme ; un
//   refus se dit et la liste est relue ; la moitie faite se dit et se finit ;
// - 320 px et texte a 200 %.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/cours_direct/cours_direct.dart';
import 'package:rewayah_academy/core/cours_direct/cours_direct_supabase.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';
import 'package:rewayah_academy/core/i18n/strings.g.dart';
import 'package:rewayah_academy/core/tc_groupe/libelles_tc_groupe.dart';
import 'package:rewayah_academy/core/tc_horloge/mon_horloge.dart';
import 'package:rewayah_academy/core/tc_observation/guardian_session_visit.dart';
import 'package:rewayah_academy/core/tc_observation/port_politique_observation.dart';
import 'package:rewayah_academy/features/cours_direct/feuille_remplacer.dart';
import 'package:rewayah_academy/features/cours_direct/textes_cours.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'faux_cours.dart';
import 'monde_carte.dart';

/// La carte relit le serveur en continu : elle se demonte avant la fin.
void _essai(String nom, Future<void> Function(WidgetTester tester) corps) =>
    testWidgets(nom, (WidgetTester tester) async {
      await corps(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      // L'arret de la relecture passe par des microtaches reelles.
      for (int i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      }
    });

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.fr));
  final d = t.coursDirect;
  final f = d.feuille;

  test('la reponse du serveur se lit telle quelle', () {
    final CoursDirect c = coursDirectJson(<String, dynamic>{
      'session_id': 's',
      'classe_id': 'g',
      'classe': 'Alif',
      'debut': '2027-01-04T15:00:00Z',
      'fin': '2027-01-04T16:00:00Z',
      'maintenant': '2027-01-04T15:08:30Z',
      'commence': true,
      'tenu_par': <String, dynamic>{
        'id': 'e',
        'nom': 'Bilal D.',
        'role': 'remplacant',
        'present': false,
        'depuis': null,
        'moi': false,
      },
      'titulaire': <String, dynamic>{'id': 't', 'nom': 'Idris A.'},
      'sans_personne_depuis': '2027-01-04T15:02:00Z',
      'eleves': <dynamic>[
        <String, dynamic>{'id': '1', 'nom': 'A', 'etat': 'present'},
        <String, dynamic>{
          'id': '2',
          'nom': 'B',
          'etat': 'bloque',
          'motif': 'paiement',
        },
      ],
      'direction': <dynamic>[
        <String, dynamic>{'id': 'x'},
      ],
      'designe_le': '2027-01-04T15:03:00Z',
      'designe_entre': false,
      'proposer_autre': true,
      'peut_remplacer': true,
    });
    expect(c.role, RoleDuCours.remplacant);
    expect(c.minutesDepuis(c.personneDepuis!), 6);
    expect(c.elevesPresents, 1);
    expect(c.eleves.last.motif, MotifEleveDehors.paiement);
    expect(c.directionPresente, isTrue);
    expect(c.proposerAutre, isTrue);
    expect(c.peutRendre, isTrue);
    expect(c.peutDonner, isFalse);
  });

  test('chaque refus du serveur a sa phrase, une panne dit qu\'on ne sait '
      'pas', () {
    RefusCours? lu(String m, [String? code]) =>
        refusCoursDepuis(PostgrestException(message: m, code: code));
    expect(lu('SeanceTenue'), RefusCours.tenu);
    expect(lu('SeanceIndisponible'), RefusCours.indisponible);
    expect(lu('RemplacementSansEleve'), RefusCours.sansEleve);
    expect(lu('RemplacantIncompatible'), RefusCours.incompatible);
    expect(lu('RemplacantOccupe'), RefusCours.occupe);
    expect(lu('DirectionHorsDeLaSalle'), RefusCours.horsDeLaSalle);
    expect(lu('x', '42501'), RefusCours.interdit);
    expect(lu('x', '08006'), isNull);
    expect(<String>{
      for (final RefusCours r in RefusCours.values)
        refusDuCours(CoursRefuse(r)),
      refusDuCours(Exception('panne')),
    }, hasLength(RefusCours.values.length + 1));
  });

  test('la phrase de la carte dit vrai', () {
    final String h = heureChezMoi(debutFictif);
    expect(veriteDuCours(coursFictif()), d.tenu(nom: 'Idris A.', heure: h));
    expect(veriteDuCours(coursFictif(parMoi: true)), d.tenuMoi(heure: h));
    expect(
      veriteDuCours(coursFictif(role: RoleDuCours.direction)),
      d.tenuDirection(heure: h),
    );
    expect(
      veriteDuCours(coursFictif(minute: -10, present: false)),
      d.avantAbsent(heure: h, nom: 'Idris A.'),
    );
    expect(
      veriteDuCours(
        coursFictif(present: false, personneDepuisMinute: 6, recherche: true),
      ),
      // « 6 min » ne se coupe jamais en fin de ligne.
      '${LibellesGroupe.insecable(d.personneDepuis(n: '6'))} '
      '${d.attendent(n: 2)} ${d.recherche}',
    );
    expect(
      veriteDuCours(
        coursFictif(
          present: false,
          personneDepuisMinute: 12,
          designe: true,
          proposerAutre: true,
          eleves: const <EleveDuCours>[],
          tenuPar: const (id: 'e-b', nom: 'Bilal D.'),
        ),
      ),
      '${d.personne} ${d.proposerAutre(nom: 'Bilal D.')}',
    );
  });

  _essai('aucun cours : aucune carte', (WidgetTester tester) async {
    await monterCarte(tester, port: FauxCoursDirect());
    expect(cleCarte('cours-direct'), findsNothing);
  });

  _essai('un autre role ne voit aucune carte', (WidgetTester tester) async {
    await monterCarte(tester, role: AppRole.accountant);
    expect(cleCarte('cours-direct'), findsNothing);
  });

  _essai('la carte dit qui reste dehors et pourquoi', (
    WidgetTester tester,
  ) async {
    await monterCarte(
      tester,
      port: FauxCoursDirect(
        cours: <CoursDirect>[
          coursFictif(
            regarderPermis: false,
            eleves: const <EleveDuCours>[
              EleveDuCours(
                id: 'l-3',
                nom: 'Amina F.',
                etat: EtatEleveDuCours.bloque,
                motif: MotifEleveDehors.paiement,
              ),
            ],
          ),
        ],
      ),
    );
    expect(find.text(d.dehors.paiement(nom: 'Amina F.')), findsOneWidget);
    expect(cleCarte('cours-direct-eleve-l-3'), findsOneWidget);
    // Le cours d'une enseignante : pas de regard discret pour un homme.
    expect(cleCarte('cours-direct-regarder'), findsNothing);
    expect(cleCarte('cours-direct-rejoindre'), findsOneWidget);
  });

  _essai('« Rejoindre » ouvre la salle en un geste, visible', (
    WidgetTester tester,
  ) async {
    final MondeCarte m = await monterCarte(tester);
    await appuyerCarte(tester, cleCarte('cours-direct-rejoindre'));
    expect(m.visite.roles, <RoleObservateur>[RoleObservateur.adminVisible]);
    expect(m.salles.first.sessionId, 's-1');
    expect(m.salles.first.groupeId, 'g-s-1');
    expect(m.salles.first.retour, '/');
  });

  _essai('je tiens deja le cours : ma place existe', (
    WidgetTester tester,
  ) async {
    final MondeCarte m = await monterCarte(
      tester,
      port: FauxCoursDirect(
        cours: <CoursDirect>[
          coursFictif(role: RoleDuCours.direction, parMoi: true),
        ],
      ),
    );
    await appuyerCarte(tester, cleCarte('cours-direct-rejoindre'));
    expect(m.visite.roles, isEmpty);
    expect(m.salles, isNotEmpty);
  });

  _essai('une entree refusee se dit sur la carte', (WidgetTester tester) async {
    final MondeCarte m = await monterCarte(
      tester,
      visite: FausseVisite(refus: MotifRefusObservation.seanceNonActive),
    );
    await appuyerCarte(tester, cleCarte('cours-direct-rejoindre'));
    expect(m.salles, isEmpty);
    expect(find.text(t.tc.observation.refus.seanceNonActive), findsOneWidget);
  });

  _essai('ce cours : motif propose, enseignant present confirme', (
    WidgetTester tester,
  ) async {
    final MondeCarte m = await monterCarte(
      tester,
      port: FauxCoursDirect(
        cours: <CoursDirect>[coursFictif()],
        present: true,
        motif: MotifRemplacement.connexion,
      ),
    );
    await ouvrirFeuille(tester);
    expect(find.text(f.presentAvertissement(nom: 'Idris A.')), findsOneWidget);
    await appuyerCarte(tester, find.text('Bilal D.').last);
    await confirmerFeuille(tester, f.envoyerCours);
    final Map<String, Object?> g = m.port.gestes.single;
    expect(g['enseignant'], 'e-b');
    expect(g['motif'], MotifRemplacement.connexion);
    expect(g['precision'], isNull);
    expect(g['confirme'], isTrue);
    expect(g['horsGenre'], isFalse);
    await ditEnHaut(tester, f.faitCours(nom: 'Bilal D.'));
  });

  _essai('sans choix, la feuille le dit ; occupe ou deja en place ne se '
      'choisit pas', (WidgetTester tester) async {
    final MondeCarte m = await monterCarte(tester);
    await ouvrirFeuille(tester);
    await confirmerFeuille(tester, f.envoyerCours);
    expect(find.text(f.choixManquant), findsOneWidget);
    expect(find.textContaining(f.raisonPrevu), findsOneWidget);
    expect(find.textContaining(f.raisonOccupe), findsOneWidget);
    expect(m.port.gestes, isEmpty);
  });

  _essai('R12 : l\'autre genre est dit avant le bouton et part avec le '
      'choix explicite', (WidgetTester tester) async {
    final MondeCarte m = await monterCarte(tester);
    await ouvrirFeuille(tester);
    expect(cleCarte('remplacer-hors-genre'), findsNothing);
    await appuyerCarte(tester, find.text('Khadija S.').last);
    expect(cleCarte('remplacer-hors-genre'), findsOneWidget);
    await confirmerFeuille(tester, f.envoyerCours);
    expect(m.port.gestes.single['horsGenre'], isTrue);
    expect(m.port.gestes.single['confirme'], isFalse);
  });

  _essai('un refus se dit en phrase, la liste est relue, la cle change', (
    WidgetTester tester,
  ) async {
    final MondeCarte m = await monterCarte(tester);
    m.port.refus = RefusCours.tenu;
    await ouvrirFeuille(tester);
    final int avant = m.port.lecturesChoix;
    await appuyerCarte(tester, find.text('Bilal D.').last);
    await confirmerFeuille(tester, f.envoyerCours);
    expect(find.text(d.refus.tenu), findsOneWidget);
    expect(m.port.lecturesChoix, greaterThan(avant));
    m.port.refus = null;
    await confirmerFeuille(tester, f.envoyerCours);
    expect(m.port.gestes.first['cle'], isNot(m.port.gestes.last['cle']));
    await ditEnHaut(tester, f.faitCours(nom: 'Bilal D.'));
  });

  _essai('les prochains : le cours qui se tient ne change pas', (
    WidgetTester tester,
  ) async {
    final MondeCarte m = await monterCarte(
      tester,
      port: FauxCoursDirect(cours: <CoursDirect>[coursFictif()], present: true),
    );
    await ouvrirFeuille(tester);
    await choisirPortee(tester, f.prochains);
    expect(find.text(f.prochainsDetail(titulaire: 'Idris A.')), findsOneWidget);
    await appuyerCarte(tester, find.text('Bilal D.').last);
    await confirmerFeuille(tester, f.envoyerClasse);
    expect(m.port.gestes, isEmpty);
    expect(m.placement.gestes.single.params['classe'], 'g-s-1');
    expect(m.placement.gestes.single.params['enseignant'], 'e-b');
    await ditEnHaut(tester, f.faitClasse(nom: 'Bilal D.'));
  });

  _essai(
    'les prochains, cours sans enseignant : la feuille dit qu il le prend',
    (WidgetTester tester) async {
      await monterCarte(tester);
      await ouvrirFeuille(tester);
      await choisirPortee(tester, f.prochains);
      expect(find.text(f.prochainsSeul(titulaire: 'Idris A.')), findsOneWidget);
    },
  );

  // Le serveur dit ce que devient le cours en cours (20261226402300).
  for (final (String cas, String Function() phrase)
      in <(String, String Function())>[
        (
          'maintenant',
          () => t.admin.groupes.affecter.enCoursMaintenantLimite(
            heure: heureChezMoi(DateTime(2027, 1, 8, 18, 30)),
          ),
        ),
        ('trop_tard', () => t.admin.groupes.affecter.enCoursTropTard),
        ('tenue', () => t.admin.groupes.affecter.enCoursTenue),
        ('occupe', () => t.admin.groupes.affecter.enCoursOccupe),
      ]) {
    _essai('les prochains, cours en cours ($cas) : ce qu il devient se lit', (
      WidgetTester tester,
    ) async {
      final MondeCarte m = await monterCarte(tester);
      m.placement
        ..seanceEnCours = cas
        ..peutEntrerJusqua = cas == 'maintenant'
            ? DateTime(2027, 1, 8, 18, 30)
            : null;
      await ouvrirFeuille(tester);
      await choisirPortee(tester, f.prochains);
      await appuyerCarte(tester, find.text('Bilal D.').last);
      await confirmerFeuille(tester, f.envoyerClasse);
      await ditEnHaut(tester, phrase());
    });
  }

  _essai('les deux : la moitie faite se dit, puis se finit seule', (
    WidgetTester tester,
  ) async {
    final MondeCarte m = await monterCarte(tester);
    await ouvrirFeuille(tester);
    await choisirPortee(tester, f.lesDeux);
    // Libre a cette heure, mais pas aux horaires de la classe.
    expect(find.textContaining(f.raisonHoraires), findsOneWidget);
    await appuyerCarte(tester, find.text('Bilal D.').last);
    m.placement.erreurGeste = const GesteRefuse('enseignant_indisponible');
    await confirmerFeuille(tester, f.envoyerDeux);
    expect(m.port.gestes, hasLength(1));
    expect(cleCarte('remplacer-message'), findsOneWidget);
    m.placement.erreurGeste = null;
    await confirmerFeuille(tester, f.reprendreClasse(nom: 'Bilal D.'));
    expect(m.port.gestes, hasLength(1));
    expect(m.placement.gestes, hasLength(2));
    await ditEnHaut(tester, f.faitDeux(nom: 'Bilal D.'));
  });

  _essai('rendre le cours demande confirmation quand il est tenu', (
    WidgetTester tester,
  ) async {
    final MondeCarte m = await monterCarte(
      tester,
      port: FauxCoursDirect(
        cours: <CoursDirect>[
          coursFictif(
            role: RoleDuCours.remplacant,
            tenuPar: const (id: 'e-b', nom: 'Bilal D.'),
          ),
        ],
      ),
    );
    await appuyerCarte(tester, cleCarte('cours-direct-rendre'));
    expect(m.port.gestes, isEmpty);
    expect(find.text(d.rendreQuestion(nom: 'Idris A.')), findsOneWidget);
    await confirmerFeuille(tester, d.rendre(nom: 'Idris A.'));
    expect(m.port.gestes.single['enseignant'], 'e-a');
  });

  for (final AppLocale langue in <AppLocale>[AppLocale.fr, AppLocale.ar]) {
    _essai('320 px, texte a 200 % (${langue.languageCode}) : la carte et '
        'la feuille tiennent', (WidgetTester tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(langue));
      await monterCarte(tester, taille: const Size(320, 800), echelle: 2);
      expect(tester.takeException(), isNull);
      await ouvrirFeuille(tester);
      expect(find.byType(FeuilleRemplacer), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
